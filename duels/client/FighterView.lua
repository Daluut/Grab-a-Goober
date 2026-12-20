--[[
	FIGHTER VIEW  (StarterPlayerScripts.Duels.FighterView)
	Draws one fighter as an animated pixel sprite on a billboard at its body, from DuelSheet frames
	(the user's own drawings, animated by tools/duel_fighters.py).
	The sprite is snapped to the art-pixel grid so it lines up with the arena's pixels, and its feet sit
	exactly on the floor row. Fighters face the way they move, and turn to the opponent when they stop.
	Combat (phase B): the model's Action / ActionAt attributes (set by the server) pick the attack, block,
	dodge, hurt, knockback + defeat (KO) and victory animations; the attack's impact frame lands exactly when
	the server tests the hit. A hit flashes the sprite red, a blocked hit flashes it blue.

	Old (v1) and new (v2, 128 px, ART_SPEC.md) art side by side: SpriteSet picks per fighter. A v2 fighter plays
	its own animation per move and per state (jump_start -> rise, dodge_forward / dodge_back, hurt_air ...),
	flips with a negative ImageRectSize.X, is drawn at Ratio pixels per arena pixel, and its per-frame events
	(hit step swing trail_on trail_off) go to FighterView.OnEvent(model, name) if set.

	local v = FighterView.new(model)
	v:Update(now, opponentX)   every frame; returns the current state name
	v:Destroy()
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Motion = require(RS.Duels:WaitForChild("Motion"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Entrance = require(script.Parent:WaitForChild("Entrance"))
local DEPTH = 0.6 -- studs in front of the stage (so the sprite draws over the floor)

local FighterView = {}
FighterView.__index = FighterView
local P = DuelConfig.Pixel

local function animDef(ch, name)
	return ch.Anims[name] or ch.Anims.idle
end

local CB = DuelConfig.Combat
-- how long each timed action shows (held ones: block, ko, victory, last until the attribute changes)
local TIMED = {
	attack = 2, -- moves end by their own timing (Moves); this is only a safety net
	dodge = CB.Dodge.Time,
	hurt = 1.5, -- hit stun differs per move: the server clears it
	stance = DuelConfig.Stances.SwitchTime,
	throw = CB.Throw.Startup + CB.Throw.Tech + CB.Throw.Recovery,
	thrown = CB.Throw.Tech + 0.6,
	guardbreak = CB.Guard.BreakTime,
	burst = 0.4,
}
-- old (v1) art has none of the defence animations: the closest it has
local V1_ACT = { throw = "attack", thrown = "hurt", guardbreak = "hurt", burst = "dodge" }

-- the attack's frames follow the real timings: wind-up frames over Startup, the impact frame for Active,
-- the follow-through frames over Recovery
function FighterView.AttackFrame(def, t)
	local A = CB.Attack
	local n, imp = #def.Frames, def.Impact or math.ceil(#def.Frames / 2)
	local i
	if t < A.Startup then
		i = 1 + math.floor(t / A.Startup * (imp - 1))
	elseif t < A.Startup + A.Active then
		i = imp
	else
		local rest = n - imp
		i = imp + 1 + math.floor((t - A.Startup - A.Active) / A.Recovery * rest)
	end
	return def.Frames[math.clamp(i, 1, n)]
end

-- the action the model is in right now: anim name and seconds into it, or nil
function FighterView:Action()
	local m = self.Model
	local a = m:GetAttribute("Action")
	if not a or a == "" then
		return nil
	end
	local age = DuelConfig.Now() - (m:GetAttribute("ActionAt") or 0)
	if TIMED[a] and age > TIMED[a] then
		return nil
	end
	if a == "attack" then
		local mv = Moves.Get(m:GetAttribute("Move") or "")
		if mv and age > DuelConfig.MoveTime(mv) then
			return nil
		end
	end
	if a == "ko" then
		local kb = animDef(self.Char, "knockback")
		local kbT = #kb.Frames / kb.Fps
		if age < kbT then
			return "knockback", age
		end
		return "defeat", age - kbT
	end
	return a, math.max(age, 0)
end

-- frame number for an animation t seconds in (loops wrap, one-shots hold their last frame)
function FighterView.FrameAt(def, t, reverse)
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	if def.Loop then
		i = i % n + 1
	else
		i = math.min(i + 1, n)
	end
	if reverse then
		i = n + 1 - i
	end
	return def.Frames[i]
end

function FighterView.new(model)
	local self = setmetatable({}, FighterView)
	self.Model = model
	self.Root = model:WaitForChild("HumanoidRootPart")
	self.Char = Sheet.Fighters[model:GetAttribute("FighterId") or 1] or Sheet.Fighters[1]
	self.Set = SpriteSet.For(model:GetAttribute("FighterId") or 1, model:GetAttribute("Skin"))
	-- a skin is only other sheets with the same layout: swapping it mid-fight just swaps the images
	model:GetAttributeChangedSignal("Skin"):Connect(function()
		local set = SpriteSet.For(model:GetAttribute("FighterId") or 1, model:GetAttribute("Skin"))
		if set.V == self.Set.V then
			self.Set = set
		end
	end)
	local id = tonumber(DuelConfig.Art.Sheets[self.Char.Sheet]) or 0
	if id <= 0 and self.Set.V == 1 then
		warn("[Duels] DuelConfig.Art.Sheets[" .. self.Char.Sheet .. "] is 0: upload assets/duels/fighters_" .. self.Char.Sheet .. ".png and paste its id")
	end
	self.Face = model:GetAttribute("Face") or 1
	self.State = nil
	local bb = Instance.new("BillboardGui")
	bb.Name = "Sprite"
	local set = self.Set
	bb.Size = UDim2.new(set.FrameW * set.Pixel, 0, set.FrameH * set.Pixel, 0) -- studs: 1 sprite pixel = 1 art pixel
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.ClipsDescendants = false
	bb.ResetOnSpawn = false
	bb.Adornee = self.Root
	local img = Instance.new("ImageLabel")
	img.Name = "Frame"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ImageRectSize = Vector2.new(set.FrameW, set.FrameH)
	img.Image = set.Sheets[1]
	img.Parent = bb
	bb.Parent = self.Root
	self.Gui, self.Image = bb, img
	return self
end

-- v2 art: which of the fighter's own animations, and which frame, for what the body is doing now.
-- Fires the frame events it passes (FighterView.OnEvent).
function FighterView:FrameV2(act, age, st, grounded, now, pos, opponentX)
	local set, m = self.Set, self.Model
	local def, i, key, t
	if act then
		if act ~= "dodge" then
			self.Face = m:GetAttribute("Face") or self.Face
		end
	end
	local tnow = DuelConfig.Now()
	local stanceB = m:GetAttribute("Stance") == "B"
	if act == "attack" and Moves.Get(m:GetAttribute("Move") or "") then
		local move = m:GetAttribute("Move")
		def, i = SpriteSet.MoveFrame(set, move, age, m:GetAttribute("Stance"))
		key, t = "move:" .. move, age
	else
		local name
		if act == "block" then
			local since = tnow - (m:GetAttribute("BlockedAt") or -math.huge)
			local parried = tnow - (m:GetAttribute("ParryAt") or -math.huge)
			if parried >= 0 and parried < 0.25 then
				name, t = "parry", parried
			elseif since >= 0 and since < 0.25 and set.Anims.block_hit then
				name, t = "block_hit", since
			else
				name, t = "block_hold", age
			end
		elseif act == "dodge" then
			local dir = m:GetAttribute("ActionDir") or self.Face
			name, t = (dir == self.Face) and "dodge_forward" or "dodge_back", age
		elseif act == "hurt" then
			name, t = grounded and "hurt_light" or "hurt_air", age
		elseif act == "knockback" then
			name, t = "hurt_heavy", age
		elseif act == "defeat" then
			name, t = "knockdown", age -- ends lying down and holds
		elseif act == "stance" then
			name, t = "switch", age -- (ART_SPEC: one animation, A -> B; B -> A could play it reversed later)
		elseif act == "guardbreak" then
			name, t = "guard_break", age
		elseif act == "throw" then
			-- the grab whiffs unless it caught someone (ThrowAt is set when it does)
			local caught = (m:GetAttribute("ThrowAt") or -math.huge) >= (m:GetAttribute("ActionAt") or 0) - 0.05
			name, t = (caught or age < CB.Throw.Startup) and "throw" or "throw_whiff", age
		elseif act then
			name, t = act, age
		elseif grounded and m:GetAttribute("Crouch") then
			name, t = "crouch_idle", now - st.Since
		else
			self.Face = Motion.Facing(pos.X, self.Root.AssemblyLinearVelocity.X, opponentX, self.Face)
			local s = st.Name
			t = now - st.Since
			if s == "idle" then
				local hp, mx = m:GetAttribute("Health") or 1, m:GetAttribute("MaxHealth") or 1
				if hp / mx < 0.25 and set.Anims.idle_lowhp then
					name = "idle_lowhp"
				elseif (m:GetAttribute("Meter") or 0) >= CB.MeterMax and set.Anims.idle_charged then
					name = "idle_charged"
				else
					name = stanceB and "idleB" or "idleA"
				end
			elseif s == "walk" then
				name = stanceB and "walkB" or "walkA"
			elseif s == "walkback" then
				name = stanceB and "walkbackB" or "walkbackA"
			elseif s == "jump" then
				local js = SpriteSet.Def(set, "jump_start")
				local len = SpriteSet.Length(js)
				if t < len then
					name = "jump_start"
				else
					name, t = "rise", t - len
				end
			else
				name = s -- fall, land, run ...
			end
		end
		def = SpriteSet.Def(set, name)
		key = "anim:" .. name
		i = SpriteSet.Index(def, t)
	end
	-- frame events: those on frames started since last frame, in the same animation
	if FighterView.OnEvent and t then
		if self.EvKey == key and self.EvT and t > self.EvT then
			for _, e in ipairs(SpriteSet.Events(def, self.EvT, t)) do
				FighterView.OnEvent(m, e)
			end
		end
		self.EvKey, self.EvT = key, t
	end
	return def, i
end

function FighterView:Update(now, opponentX)
	local root = self.Root
	if not root.Parent then
		return nil
	end
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local feetY = pos.Y - DuelConfig.RootHeight()
	local grounded = Motion.Grounded(feetY, vel.Y)
	self.State = Motion.State(self.State, grounded, vel.X, vel.Y, now)
	local st = self.State
	local act, age = self:Action()
	local def, f, v2def, v2i
	-- ENTRANCE (round 1, as the match opens): the fighter's own arrival, played on the sprite only
	local ent = self.Set.V == 2 and not act and Entrance.For(self.Model) or nil
	if ent then
		if opponentX then
			self.Face = opponentX >= pos.X and 1 or -1
		end
		v2def = SpriteSet.Def(self.Set, ent.Anim)
		v2i = SpriteSet.Index(v2def, ent.T)
		self.EvKey = nil -- (no frame events: an entrance swings at no one)
	elseif self.Set.V == 2 then
		v2def, v2i = self:FrameV2(act, age, st, grounded, now, pos, opponentX)
	else
		if act then
			-- in an action: it points where the server says (a dodge keeps the way you faced)
			if act ~= "dodge" then
				self.Face = self.Model:GetAttribute("Face") or self.Face
			end
			local move = act == "attack" and Moves.Get(self.Model:GetAttribute("Move") or "")
			if move then
				def = animDef(self.Char, "attack")
				f = Moves.Frame(self.Char.Anims, self.Model:GetAttribute("Move"), age)
			elseif act == "stance" then
				def = animDef(self.Char, "land") -- old art has no stance switch: a quick dip and rise
				f = FighterView.FrameAt(def, age, false)
			else
				local a1 = V1_ACT[act] or act
				def = animDef(self.Char, a1)
				f = a1 == "attack" and FighterView.AttackFrame(def, age) or FighterView.FrameAt(def, age, false)
			end
		elseif grounded and self.Model:GetAttribute("Crouch") then
			def = animDef(self.Char, "land")
			f = def.Frames[1] -- the landing squat doubles as the crouch
		else
			self.Face = Motion.Facing(pos.X, vel.X, opponentX, self.Face)
			def = animDef(self.Char, st.Name)
			f = FighterView.FrameAt(def, now - st.Since, false)
		end
	end
	self.Action_ = act
	-- hit flashes
	local tnow = DuelConfig.Now()
	local hitAge = tnow - (self.Model:GetAttribute("HitAt") or -math.huge)
	local blockAge = tnow - (self.Model:GetAttribute("BlockedAt") or -math.huge)
	if hitAge >= 0 and hitAge < 0.12 then
		self.Image.ImageColor3 = Color3.fromRGB(255, 110, 110)
	elseif blockAge >= 0 and blockAge < 0.1 then
		self.Image.ImageColor3 = Color3.fromRGB(150, 200, 255)
	else
		self.Image.ImageColor3 = Color3.new(1, 1, 1)
	end
	-- HIT-STOP: on a clean hit both fighters hold their frame for a beat (heavier hits hold longer) and the
	-- one who was hit shudders; it sells the impact without slowing the game
	local stopAge = math.min(hitAge, tnow - (self.Model:GetAttribute("HitConfirmAt") or -math.huge))
	local stopLen = self.Model:GetAttribute("HitStop") or CB.HitStop
	local stopping = stopAge >= 0 and stopAge < stopLen and self.LastI ~= nil
	if self.Set.V == 2 then
		local key = v2i * 1000 + (self.Face < 0 and 1 or 0)
		if stopping and self.LastV2 then
			v2def, v2i = self.LastV2[1], self.LastV2[2]
		end
		self.LastV2 = { v2def, v2i }
		self.LastI = key
		local image, off, size = SpriteSet.Rect(self.Set, v2def, v2i, self.Face < 0)
		if ent and ent.W < 1 then -- an unseen door opening: the middle of the frame first
			off = off + Vector2.new(size.X * (1 - ent.W) / 2, 0)
			size = Vector2.new(size.X * ent.W, size.Y)
		end
		if ent and ent.H < 1 then -- rising out of the floor: the top of the frame first
			size = Vector2.new(size.X, size.Y * ent.H)
		end
		self.Image.Image = image
		self.Image.ImageRectOffset = off
		self.Image.ImageRectSize = size
	else
		local i = self.Char.Start + f - 1 + (self.Face < 0 and self.Char.Count or 0) -- mirrored copies follow the originals
		if stopping then
			i = self.LastI
		end
		self.LastI = i
		self.Image.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	end
	-- place the frame so its foot row is on the feet, snapped to the art-pixel grid
	local set = self.Set
	local SP = set.Pixel -- the fighter's own pixel (v2: half an arena pixel)
	local feetOnFloor = grounded and DuelConfig.Arena.FloorY or feetY
	-- standing still it sits exactly on the pixel grid; on the move it glides (sub-pixel), so walks, dashes,
	-- knockbacks and jumps look smooth instead of stepping a pixel at a time
	local moving = math.abs(vel.X) > CB.GlideSpeed
	local cx = moving and pos.X or math.floor(pos.X / SP + 0.5) * SP
	local cy = (not grounded and math.abs(vel.Y) > CB.GlideSpeed) and feetOnFloor or math.floor(feetOnFloor / SP + 0.5) * SP
	cy += (set.FrameH / 2 - (set.FrameH - set.FootY)) * SP
	-- a one-pixel step bob while walking or running (every fighter, so a stiff walk cycle still reads as steps)
	if not act and st.Name == "walk" and grounded then
		local phase = math.floor((now - st.Since) * 12 * math.clamp(math.abs(vel.X) / DuelConfig.Move.WalkSpeed, 0.6, 1.8))
		cy += (phase % 4 == 1 or phase % 4 == 3) and P or 0 -- one ARENA pixel (two v2 pixels)
	end
	local shudder = (hitAge >= 0 and hitAge < stopLen * 1.5) and ((math.floor(hitAge * 60) % 2 == 0) and P or -P) or 0
	-- the billboard sits DEPTH in front of the stage, which would draw it a little bigger than the stage's
	-- pixels: shrink it and pull it toward the camera's axis by the same factor (k) so its art pixels are
	-- exactly the camera's whole-number size and land on the same screen grid as the arena
	local v = CameraRig.Last
	local k = 1
	if v then
		k = (v.Distance - (pos.Z + DEPTH)) / v.Distance
		cx = v.CenterX + (cx + shudder - v.CenterX) * k
		cy = v.CenterY + (cy - v.CenterY) * k
		shudder = 0
	end
	local ew, eh = 1, 1
	if ent then
		ew, eh = math.max(ent.W, 0), math.clamp(ent.H, 0, 1)
		cx -= self.Face * ent.X * k -- X studs behind the mark, away from the opponent
		cy += ent.Y * k
		cy -= (1 - eh) * set.FrameH * SP * k / 2 -- (cut from the top: the bottom edge stays on the floor)
		self.Image.ImageTransparency = ent.Shown and math.clamp(ent.A, 0, 1) or 1
		local d = math.clamp(ent.Dark, 0, 1)
		self.Image.ImageColor3 = self.Image.ImageColor3:Lerp(Color3.new(0, 0, 0), d * 0.92)
		self.Entering = true
	elseif self.Entering then
		self.Entering = nil
		self.Image.ImageTransparency = 0
	end
	local sizeKey = k * 1e6 + ew * 1e3 + eh
	if self.K ~= sizeKey then
		self.K = sizeKey
		self.Gui.Size = UDim2.new(set.FrameW * SP * k * ew, 0, set.FrameH * SP * k * eh, 0)
	end
	self.Gui.StudsOffsetWorldSpace = Vector3.new(cx - pos.X + shudder, cy - pos.Y, DEPTH)
	self:Tag()
	if self.TagLabel then
		self.TagLabel.Visible = not ent or (ew >= 1 and eh >= 1 and ent.Shown and ent.A < 0.5) -- (no tag floating alone)
	end
	return act or st.Name
end

-- who is who: "P1" / "P2" (or "CPU") under the feet in the player's colour. The words say it, so colour is
-- never the only cue; Settings > ACCESS > PLAYER COLOURS swaps to a colour-safe pair
function FighterView:Tag()
	local m = self.Model
	local slot = m:GetAttribute("Slot")
	if not slot then
		return
	end
	local tag = self.TagLabel
	if not tag then
		local set = self.Set
		tag = Kit.text(self.Gui, {
			Name = "Tag",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, math.min(set.FootY / set.FrameH + 0.01, 0.97)),
			Size = UDim2.fromScale(0.4, 0.07),
			TextStrokeTransparency = 0,
			TextStrokeColor3 = Color3.fromRGB(14, 13, 20),
		})
		self.TagLabel = tag
	end
	-- 2V2: the side's colour (slots 3 and 4 fight with 1 and 2); a CPU always says CPU
	tag.Text = (m:GetAttribute("Partner") and "CPU") or ("P" .. slot)
	tag.TextColor3 = Kit.playerColor(DuelConfig.TeamOf(slot))
end

function FighterView:Destroy()
	if self.Gui then
		self.Gui:Destroy()
	end
end

return FighterView

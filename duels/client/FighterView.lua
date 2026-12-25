--[[
	FIGHTER VIEW  (StarterPlayerScripts.Duels.FighterView)
	Draws one fighter as an animated pixel sprite on a billboard at its body, from DuelSheet frames
	(the user's own drawings, animated by tools/duel_fighters.py).
	Movement comes from Locomotion (idle, walk, run, turn, jump, landings, crouch), attacks from the move's own
	timing. Our own fighter answers on the next frame; the others' bodies are eased, so network jitter does not show.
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
local Locomotion = require(RS.Duels:WaitForChild("Locomotion"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local NameTag = require(script.Parent:WaitForChild("NameTag"))
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local Entrance = require(script.Parent:WaitForChild("Entrance"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local SLOW = DuelConfig.Rounds.KoSlow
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
	throw = 1.4, -- a catch lasts as long as the fighter's own throw: the server ends it
	thrown = 1.4,
	guardbreak = CB.Guard.BreakTime,
	burst = 0.4,
}
-- old (v1) art has none of the defence animations: the closest it has
-- old art: the movement states it can show
local V1_MOVE = { lean = "walk", run = "walk", run_stop = "land", turn = "idle", jump_start = "jump", rise = "jump", apex = "jump", crouch_down = "land", crouch_idle = "land", crouch_up = "land" }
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

-- ONE SPRITE PER BODY. Views are kept here by body, each with its own id. Never wait in here: a body can arrive
-- before its root part, and while an earlier version waited for it, the next scan made a second view on the same
-- body (that was the KAGE who appeared twice). A second view now replaces the first, and says so.
local live = setmetatable({}, { __mode = "k" })
local nextId = 0
FighterView.Doubles = 0
function FighterView.Of(model)
	return live[model]
end

-- nil if the body has not fully arrived yet: ask again next frame
function FighterView.new(model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	if live[model] then
		FighterView.Doubles += 1
		warn("[Duels] " .. model.Name .. " already had a sprite (view " .. live[model].Id .. "): replaced")
		live[model]:Destroy()
	end
	local self = setmetatable({}, FighterView)
	nextId += 1
	self.Id = nextId
	self.Model = model
	self.Root = root
	live[model] = self
	self.Char = Sheet.Fighters[model:GetAttribute("FighterId") or 1] or Sheet.Fighters[1]
	self.Set = SpriteSet.For(model:GetAttribute("FighterId") or 1, model:GetAttribute("Skin"))
	-- a skin is only other sheets with the same layout: swapping it mid-fight just swaps the images
	self.SkinConn = model:GetAttributeChangedSignal("Skin"):Connect(function()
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
	self.Own = model == game:GetService("Players").LocalPlayer.Character
	return self
end

-- hurt because a throw let go (not because they broke free of it, and not by a later hit), and the five drawings
-- of the thrown strip are there
function FighterView:Tumbling(age, now)
	local d = self.Set.Anims.thrown
	if not (self.ThrownFor and d and #d.Frames >= 5) then
		return false
	end
	self.TumbleAt = self.TumbleAt or now - age
	if self.ThrownFor < CB.Throw.Tech + CB.Throw.Swing or math.abs(now - age - self.TumbleAt) > 0.12 then
		self.ThrownFor = nil
		return false
	end
	return true
end

-- beaten by the clock: down by the rules, but with health left (a real K.O. has none)
function FighterView:TimedOut()
	local m = self.Model
	return m:GetAttribute("Action") == "ko" and (m:GetAttribute("Health") or 0) > 0 and MatchLink.Get("DuelResult") == "TIME"
end

-- AN EMOTE WITH A BODY: a fighter with a drawn taunt acts it out as their emote's bubble pops up. Only the drawing:
-- standing still and doing nothing else; any move, step or hit ends it at once. -> seconds into it, or nil
function FighterView:Taunting(free, now)
	local n = self.Model:GetAttribute("EmoteN") or 0
	if self.EmoteN and n > self.EmoteN and free then
		self.TauntAt = now
	end
	self.EmoteN = n
	local d = self.Set.Anims.taunt
	if not (free and d and self.TauntAt and now - self.TauntAt < SpriteSet.Length(d)) then
		self.TauntAt = nil
		return nil
	end
	return now - self.TauntAt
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
	if act ~= "thrown" and act ~= "hurt" then
		self.ThrownFor = nil
	end
	local tnow = DuelConfig.Now()
	if act then
		self:Taunting(false, now)
	end
	if act == "attack" and Moves.Get(m:GetAttribute("Move") or "") then
		local move = m:GetAttribute("Move")
		def, i = SpriteSet.MoveFrame(set, move, age)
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
			elseif m:GetAttribute("Crouch") then
				name, t = "crouch_block", age
			else
				name, t = "block_hold", age
			end
		elseif act == "dodge" then
			local dir = m:GetAttribute("ActionDir") or self.Face
			name, t = (dir == self.Face) and "dodge_forward" or "dodge_back", age
		elseif act == "hurt" and self:Tumbling(age, now) then
			-- let go by a throw: the tumble goes on in the air (2, 3), hits the floor (4) and rolls up (5)
			name, t = "thrown", age
			if not grounded and not self.Floor then
				i = age < CB.Throw.Roll and 2 or 3
			else
				self.Floor = self.Floor or now
				i = now - self.Floor < CB.Throw.Slam and 4 or 5
			end
		elseif act == "hurt" then
			-- (hit while crouching or by a low attack: the low reaction)
			local flung = m:GetAttribute("HitHard") and set.Anims.knockback and not m:GetAttribute("HitLow")
			-- (flung: the little hop of a heavy blow is part of it, not a hit in the air)
			name, t = flung and "knockback" or grounded and (m:GetAttribute("HitLow") and "hurt_low" or "hurt_light") or "hurt_air", age
		elseif grounded and set.Anims.timeover and self:TimedOut() then
			-- lost on the clock, still standing: they look up, and the shoulders drop
			name, t = "timeover", tnow - (m:GetAttribute("ActionAt") or tnow)
		elseif act == "knockback" or act == "defeat" then
			-- beaten: off their feet while they fly, then down on the floor, and they stay there
			-- (never found the floor: down all the same after KoFall)
			local fell = tnow - (m:GetAttribute("ActionAt") or tnow) - DuelConfig.Rounds.KoFall
			name, t = "downed", math.max(self.KoLand and now - self.KoLand or 0, fell, 0)
		elseif act == "guardbreak" then
			name, t = "guard_break", age
		elseif act == "throw" then
			-- reach out, then either a miss or the catch and the fighter's own throw
			local T = CB.Throw
			local since = tnow - (m:GetAttribute("ThrowAt") or -math.huge)
			if since >= 0 and since <= age + 0.05 then
				if since < T.Tech then
					name, t = "grab_connect", since
				else
					name = "grab_throw"
					local d = SpriteSet.Def(set, name)
					-- its impact frame lands on the release, whatever its own timing
					local rel = DuelConfig.GrabOf(m:GetAttribute("FighterId")).Release
					local p = (since - T.Tech) / rel
					local n, imp = #d.Frames, d.Impact or #d.Frames
					i = p < 1 and math.clamp(1 + math.floor(p * (imp - 1)), 1, n) or math.min(n, imp + math.floor((p - 1) * rel / T.After * (n - imp + 1)))
				end
			elseif age < T.Startup + T.Active then
				name, t = "grab_start", age
			else
				name, t = "grab_miss", age - T.Startup - T.Active
			end
		elseif act == "cine" then -- the ultimate scene: its own animation, in time with the scene's blows
			local ult = m:GetAttribute("CineOf") or ""
			def, i = SpriteSet.CineFrame(set, ult, tnow - (m:GetAttribute("CineAt") or tnow))
			return def, i
		elseif act == "thrown" then
			name, t = age < CB.Throw.Tech and "grabbed" or "thrown", age
			self.ThrownFor, self.TumbleAt, self.Floor = age, nil, nil
			local d = name == "thrown" and set.Anims.thrown
			if d and #d.Frames >= 5 then -- held and swung: the first frame, then upside down as they are let go
				i = age < CB.Throw.Tech + CB.Throw.Swing and 1 or 2
			end
		elseif act then
			name, t = act, age
		else
			local s, taunt = st.Name, nil
			name = s
			if s == "idle" then
				local hp, mx = m:GetAttribute("Health") or 1, m:GetAttribute("MaxHealth") or 1
				if hp / mx < 0.25 and set.Anims.idle_lowhp then
					name = "idle_lowhp"
				elseif (m:GetAttribute("Meter") or 0) >= CB.MeterMax and set.Anims.idle_charged then
					name = "idle_charged"
				else
					name = "idleA"
				end
			elseif s == "walk" or s == "lean" then
				name = "walkA"
			end
			taunt = self:Taunting(s == "idle", now)
			t = s == "lean" and 0 or Locomotion.Time(st, now, SpriteSet.Length(SpriteSet.Def(set, name)))
			if taunt then
				name, t = "taunt", taunt
			end
		end
		def = SpriteSet.Def(set, name)
		key = "anim:" .. name
		i = i or SpriteSet.Index(def, t)
	end
	-- frame events: those on frames started since last frame, in the same animation
	if FighterView.OnEvent and t then
		if self.EvKey == key and self.EvT and t < self.EvT and def.Loop then
			self.EvT = -1e-3 -- the cycle came round
		end
		if self.EvKey == key and self.EvT and t > self.EvT then
			for _, e in ipairs(SpriteSet.Events(def, self.EvT, t)) do
				FighterView.OnEvent(m, e)
			end
		end
		self.EvKey, self.EvT = key, t
	end
	return def, i
end

-- THE FINAL BLOW IN SLOW MOTION (DuelConfig.Rounds.KoSlow): the server's fight goes on at full speed; what is drawn
-- runs behind it, then catches up. -> how many seconds behind (0 = none), and seconds since the blow
function FighterView.KoLag()
	if MatchLink.Get("DuelPhase") ~= "ko" then
		return 0, 0
	end
	local res = MatchLink.Get("DuelResult")
	local t = DuelConfig.Now() - (MatchLink.Get("DuelPhaseAt") or 0)
	if (res ~= "KO" and res ~= "PERFECT") or t < 0 or t >= SLOW.Until then
		return 0, t
	end
	local behind = SLOW.For * SLOW.Rate
	local shown = t < SLOW.For and t * SLOW.Rate or behind + (t - SLOW.For) / (SLOW.Until - SLOW.For) * (SLOW.Until - behind)
	return t - shown, t
end

-- where the body was `lag` seconds ago (its places since the blow are kept while it lasts)
function FighterView:Past(pos, lag, t)
	local h = self.Trail
	if lag <= 0 then
		self.Trail = nil
		return pos
	end
	if not h then
		h = {}
		self.Trail = h
	end
	table.insert(h, { t, pos })
	local want = t - lag
	while #h > 1 and h[2][1] <= want do
		table.remove(h, 1)
	end
	local a, b = h[1], h[2]
	if not b or want <= a[1] then
		return a[2]
	end
	return a[2]:Lerp(b[2], math.clamp((want - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1))
end

function FighterView:Update(now, opponentX)
	if not self.Gui then
		return -- (replaced by a newer view of the same body: one bad view must never stop the others)
	end
	local root = self.Root
	if not root.Parent then
		return nil
	end
	local real = root.Position
	local lag, koT = FighterView.KoLag()
	local pos = self:Past(real, lag, koT)
	local vel = root.AssemblyLinearVelocity
	local feetY = pos.Y - DuelConfig.RootHeight()
	local floorY = self.Model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
	local grounded = Motion.Grounded(feetY, vel.Y, floorY)
	local act, age = self:Action()
	age = act and math.max(0, age - lag) or age
	if not act then
		self.Face = Motion.Facing(pos.X, vel.X, opponentX, self.Face)
	end
	self.State = Locomotion.Step(self.State, now, {
		Grounded = grounded, Vx = vel.X, Vy = vel.Y, Face = self.Face, Fighter = self.Model:GetAttribute("FighterId"),
		Crouch = self.Model:GetAttribute("Crouch") == true and (not act or act == "block"),
	})
	local st = self.State
	local def, f, v2def, v2i
	-- ENTRANCE (round 1, as the match opens): the fighter's own arrival, played on the sprite only
	local ent = self.Set.V == 2 and not act and Entrance.For(self.Model, self.Set) or nil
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
			else
				local a1 = V1_ACT[act] or act
				def = animDef(self.Char, a1)
				f = a1 == "attack" and FighterView.AttackFrame(def, age) or FighterView.FrameAt(def, age, false)
			end
		else
			def = animDef(self.Char, V1_MOVE[st.Name] or st.Name)
			local len = #def.Frames / def.Fps
			f = st.Name:find("crouch") and def.Frames[1] or FighterView.FrameAt(def, Locomotion.Time(st, now, len), false)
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
		self.Image.ImageColor3 = self:Mirror() and Color3.fromRGB(196, 210, 255) or Color3.new(1, 1, 1)
	end
	-- an ultimate that is not theirs (2V2): they stand frozen, and dark
	if (self.Model:GetAttribute("FrozenUntil") or 0) > tnow then
		self.Image.ImageColor3 = self.Image.ImageColor3:Lerp(Color3.fromRGB(20, 13, 28), 0.7)
	end
	-- HIT-STOP: on a clean hit both fighters hold their frame for a beat (heavier hits hold longer) and the
	-- one who was hit shudders; it sells the impact without slowing the game
	local stopAge = math.min(hitAge, tnow - (self.Model:GetAttribute("HitConfirmAt") or -math.huge))
	local stopLen = self.Model:GetAttribute("HitStop") or CB.HitStop
	local stopping = stopAge >= 0 and stopAge < stopLen
	-- (the first picture of the stop is the blow itself: the impact pose, the hurt pose. That one is held)
	local stopAt = stopping and tnow - stopAge or nil
	local held = stopping and self.StopAt ~= nil and math.abs(stopAt - self.StopAt) < 1e-3 and self.LastI ~= nil
	self.StopAt = stopAt
	if self.Set.V == 2 then
		local key = v2i * 1000 + (self.Face < 0 and 1 or 0)
		if held and self.LastV2 then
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
		if held then
			i = self.LastI
		end
		self.LastI = i
		self.Image.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	end
	-- place the frame so its foot row is on the feet, snapped to the art-pixel grid
	local set = self.Set
	local SP = set.Pixel -- the fighter's own pixel (v2: half an arena pixel)
	local feetOnFloor = grounded and floorY or feetY
	-- standing still it sits exactly on the pixel grid; on the move it glides (sub-pixel), so walks, dashes,
	-- knockbacks and jumps look smooth instead of stepping a pixel at a time
	local moving = math.abs(vel.X) > CB.GlideSpeed
	-- other players' bodies are eased toward where the network says they are; ours is exact
	local px = pos.X
	if not self.Own and self.Sx and math.abs(px - self.Sx) < 3 and now > (self.SAt or 0) then
		px = self.Sx + (px - self.Sx) * math.clamp((now - self.SAt) * 28, 0, 1)
	end
	self.Sx, self.SAt = px, now
	local cx = moving and px or math.floor(px / SP + 0.5) * SP
	local cy = (not grounded and math.abs(vel.Y) > CB.GlideSpeed) and feetOnFloor or math.floor(feetOnFloor / SP + 0.5) * SP
	cy += (set.FrameH / 2 - (set.FrameH - set.FootY)) * SP
	-- a one-pixel step bob in time with the feet, for walks drawn without one (every fighter still on stand-ins)
	if not act and grounded and (st.Name == "walk" or st.Name == "run" and not set.Anims.run) then
		local q = math.floor(st.Phase % 1 * 4)
		cy += (q == 1 or q == 3) and P or 0 -- one ARENA pixel (two v2 pixels)
	end
	-- the loser hits the floor once more, lower
	if act == "ko" and grounded and age > 0.15 then
		self.KoLand = self.KoLand or now
		local p = (now - self.KoLand) / DuelConfig.Rounds.KoBounce.Time
		if p < 1 then
			cy += DuelConfig.Rounds.KoBounce.Height * 4 * p * (1 - p)
		end
	elseif act ~= "ko" then
		self.KoLand = nil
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
	-- squashed flat by something that came down on them (FxConfig.Squash): low and wide, then back up in two steps
	local flat = not ent and FxConfig.Squash[self.Model:GetAttribute("UltLook") or ""]
	local since = flat and tnow - (self.Model:GetAttribute("UltLookAt") or -math.huge)
	if flat and since >= 0 and since < flat.Time and act ~= "block" then
		local p = since < flat.Time * 0.6 and 1 or 0.5
		ew, eh = 1 + (flat.W - 1) * p, 1 - (1 - flat.H) * p
		cy -= (1 - eh) * (set.FootY - set.FrameH / 2) * SP * k -- (the soles stay where they are)
	end
	local sizeKey = k * 1e6 + ew * 1e3 + eh
	if self.K ~= sizeKey then
		self.K = sizeKey
		self.Gui.Size = UDim2.new(set.FrameW * SP * k * ew, 0, set.FrameH * SP * k * eh, 0)
	end
	self.Gui.StudsOffsetWorldSpace = Vector3.new(cx - real.X + shudder, cy - real.Y, DEPTH)
	self:Tag()
	self:Ring(math.max(0, feetOnFloor - floorY))
	if self.TagLabel then
		self.TagLabel.Visible = not ent or (ew >= 1 and eh >= 1 and ent.Shown and ent.A < 0.5) -- (no tag floating alone)
	end
	return act or st.Name
end

-- the same fighter in the same clothes twice (a mirror match): the later slot is drawn a shade cooler, so the two
-- can be told apart. Looked up twice a second
function FighterView:Mirror()
	local now = os.clock()
	if now >= (self.MirrorAt or 0) then
		self.MirrorAt = now + 0.5
		self.IsMirror = false
		local m = self.Model
		for _, o in ipairs(MatchLink.Fighters()) do
			if o ~= m and o:GetAttribute("FighterId") == m:GetAttribute("FighterId") and (o:GetAttribute("Skin") or "") == (m:GetAttribute("Skin") or "")
				and (o:GetAttribute("Slot") or 0) < (m:GetAttribute("Slot") or 0) then
				self.IsMirror = true
			end
		end
	end
	return self.IsMirror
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
	-- (in 2V2 the words say the side too, so colour is never the only cue)
	local cpu, words = m:GetAttribute("Partner"), nil
	if MatchLink.Get("Size", 2) > 2 then
		local me = game:GetService("Players").LocalPlayer
		local ally = DuelConfig.TeamOf(slot) == (me:GetAttribute("Side") or 0)
		words = self.Own and "YOU" or ((cpu and "CPU" or "") .. (ally and (cpu and " ALLY" or "ALLY") or (cpu and "" or "P" .. slot)))
	else
		words = (cpu and "CPU") or ("P" .. slot)
	end
	-- (one of the first players: OG here too, short: two fighters may stand close)
	local og = not cpu and NameTag.Is(game:GetService("Players"):GetPlayerFromCharacter(m))
	tag.Size = UDim2.fromScale(og and 0.5 or 0.4, 0.07)
	NameTag.Set(tag, words, og, "OG")
	tag.TextColor3 = Kit.playerColor(DuelConfig.TeamOf(slot))
end

function FighterView:Destroy()
	if live[self.Model] == self then
		live[self.Model] = nil
	end
	if self.SkinConn then
		self.SkinConn:Disconnect()
		self.SkinConn = nil
	end
	if self.Gui then
		self.Gui:Destroy()
		self.Gui = nil
	end
end

-- 2V2: a pixel ring on the floor in the team's colour, under everyone (it stays on the floor in a jump)
function FighterView:Ring(lift)
	local ring = self.RingBox
	local on = MatchLink.Get("Size", 2) > 2 and (self.Model:GetAttribute("Health") or 0) > 0
	if not ring then
		if not on then
			return
		end
		local set = self.Set
		ring = Instance.new("Frame")
		ring.Name = "TeamRing"
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Size = UDim2.fromScale(56 * (set.Ratio / 2) / set.FrameW, 10 * (set.Ratio / 2) / set.FrameH)
		for i, r in ipairs({ { 0.15, 0, 0.7, 0.2 }, { 0.15, 0.8, 0.7, 0.2 }, { 0.04, 0.2, 0.11, 0.2 }, { 0.85, 0.2, 0.11, 0.2 }, { 0.04, 0.6, 0.11, 0.2 }, { 0.85, 0.6, 0.11, 0.2 }, { 0, 0.4, 0.05, 0.2 }, { 0.95, 0.4, 0.05, 0.2 } }) do
			local f = Instance.new("Frame")
			f.Name = "Px" .. i
			f.BorderSizePixel = 0
			f.Position, f.Size = UDim2.fromScale(r[1], r[2]), UDim2.fromScale(r[3], r[4])
			f.ZIndex = 0
			f.Parent = ring
		end
		ring.ZIndex = 0
		ring.Parent = self.Gui
		self.RingBox = ring
	end
	ring.Visible = on
	local color = Kit.playerColor(DuelConfig.TeamOf(self.Model:GetAttribute("Slot") or 1))
	if self.RingColor ~= color then
		self.RingColor = color
		for _, f in ipairs(ring:GetChildren()) do
			f.BackgroundColor3 = color
		end
	end
	ring.Position = UDim2.fromScale(self.Set.CenterX / self.Set.FrameW, (self.Set.FootY + 1 + lift / self.Set.Pixel) / self.Set.FrameH)
end

return FighterView

--[[
	FIGHTER ART  (StarterPlayerScripts.Duels.FighterArt)   - CharacterPortraits + CharacterAnimationController
	Animated fighter pictures for the menus. They come from the detailed showcase art (assets/duels/showcase.png,
	twice the in-game resolution, its own breathing idle with flowing cloth), not from the small arena sprite:
	  whole body (kind nil), head square ("face", roster tiles) or head-to-belt ("bust").
	Until the showcase image is uploaded (DuelConfig.Art.Showcase = 0) they fall back to the in-game frames.
	A fighter whose sharp v2 sheets are uploaded (SpriteSet) uses those instead, everywhere: the same crisp frames
	as the fight, so the menus never show the old soft art.
	Every picture is a record updated each frame by FighterArt.Step; an animation can be queued to play once
	and then fall back to idle (used for the pick intro).

	FighterArt.Sprite(parent, n, props, kind, mirrored) -> rec
	FighterArt.Set(rec, n, skin?)     FighterArt.Play(rec, "jump", "land")  (one-shots in order, then idle)    FighterArt.Step(now)
	FighterArt.Preload()              loads both sheets up front so switching fighters never flashes empty
	FighterArt.MoveTo(rec, udim2)     moves a picture (it is re-placed on whole pixels every frame)
	Every picture is drawn at a whole-number scale (the biggest that fits the Size it was given) with its
	corner on a whole screen pixel, so each art pixel is the same width: see Kit.pixelPlace.
]]
local RS = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("UIKit"))
local ContentProvider = game:GetService("ContentProvider")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))

local FighterArt = {}
local recs = {}

-- the sharp in-game art (v2) once it is uploaded for this fighter: the same frames the fight uses
local function v2(n, skin)
	local set = SpriteSet.For(n, skin)
	return set.V == 2 and set or nil
end
FighterArt.V2 = v2
-- roster tiles show this many head-widths of art: the head and a bit of the shoulders
FighterArt.FaceFrame = 1.45

local function useShow(n)
	if n and v2(n) then
		return false
	end
	return (tonumber(DuelConfig.Art.Showcase) or 0) > 0
end
FighterArt.UsesShowcase = useShow

function FighterArt.ImageOf(n)
	local set = v2(n)
	if set then
		return set.Sheets[1]
	end
	if useShow(n) then
		return "rbxassetid://" .. tostring(DuelConfig.Art.Showcase)
	end
	local ch = Sheet.Fighters[n]
	return "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
end

function FighterArt.Offset(ch, frame, mirrored)
	local i = ch.Start + frame - 1 + (mirrored and ch.Count or 0)
	return Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
end

function FighterArt.Crop(ch, kind, mirrored, fw, fh, head)
	fw, fh = fw or Sheet.FrameW, fh or Sheet.FrameH
	local h = head or ch.Head
	local x, y, w = h.X, h.Y, h.Size
	if kind == "bust" then
		w = math.floor(h.Size * 1.9)
		x = math.floor(h.X + h.Size / 2 - w / 2)
		y = h.Y - 1
	elseif kind == "face" then
		-- a little wider than the head and starting just above the hair, so the face sits in the middle of
		-- the tile instead of low in it
		w = math.floor(h.Size * 1.15)
		x = math.floor(h.X + h.Size / 2 - w / 2)
		y = h.Y + math.floor(h.Size * 0.02)
	end
	x = math.clamp(x, 0, fw - w)
	y = math.clamp(y, 0, fh - w)
	if mirrored then
		x = fw - x - w
	end
	return Vector2.new(x, y), Vector2.new(w, w)
end

local function applyV2(rec, set, now)
	local anim = rec.Anim
	local t = math.max(now - rec.T0, 0)
	if rec.Still then -- a portrait holding one frame
		t = 0
	elseif Kit.StillMenus and Kit.InMenu then -- MENU MOTION STILL: every menu picture stands in its first idle frame
		anim, t = "idle", 0
	end
	-- a held pose (PlayHold, or a victory) rocks through its last frames instead of freezing, unless the
	-- picture asks to hold still (rec.NoSettle: the CHARACTERS showcase holds the pose, then idles)
	local img, off, size, def = SpriteSet.Pose(set, anim, t, false, not rec.NoSettle and (rec.HoldFor ~= nil or anim == "victory"))
	if not def.Loop and t >= SpriteSet.Length(def) + (rec.HoldFor or 0) and rec.Queue and #rec.Queue > 0 then
		rec.Anim, rec.T0, rec.HoldFor = table.remove(rec.Queue, 1), now, nil
		return applyV2(rec, set, now)
	end
	if rec.Label.Image ~= img then
		rec.Label.Image = img
	end
	local flip = rec.Mirrored or rec.Flip
	if rec.Kind then
		local c, cs = SpriteSet.Crop(set, rec.Kind)
		local fillScale
		if rec.Fill then
			-- PORTRAIT TILES: the same framing for every fighter at every screen size: the head and a bit of
			-- the shoulders (a window FaceFrame x the head wide, starting just above the hair), scaled to fill
			-- the box exactly.
			local par = rec.Label.Parent
			local box = rec.Spec.Box or UDim2.fromScale(1, 1)
			if not (par and par:IsA("GuiBase2d") and par.AbsoluteSize.X > 0) then
				rec.Label.ImageTransparency = 1 -- size unknown yet: draw nothing rather than the wrong zoom
				return
			end
			rec.Label.ImageTransparency = 0
			local bw = box.X.Scale * par.AbsoluteSize.X + box.X.Offset
			local bh = box.Y.Scale * par.AbsoluteSize.Y + box.Y.Offset
			local head = set.Head or { X = set.FrameW / 2 - 22, Y = 4, Size = 44 }
			local T = head.Size * FighterArt.FaceFrame
			-- exact fit: a whole-number scale would round some fighters to a much wider window than others
			local k = math.min(bw, bh) / T
			local w = math.min(set.FrameW, math.max(1, math.floor(bw / k)))
			local h = math.min(set.FrameH, math.max(1, math.floor(bh / k)))
			local cx = head.X + head.Size / 2
			local x = math.clamp(math.floor(cx - w / 2), 0, set.FrameW - w)
			local y = math.clamp(head.Y - math.floor(head.Size * 0.06), 0, set.FrameH - h)
			c, cs = Vector2.new(x, y), Vector2.new(w, h)
			fillScale = k
		end
		local spec = rec.Spec
		if fillScale then
			spec = table.clone(rec.Spec)
			spec.Scale = fillScale
		end
		if flip then
			c = Vector2.new(set.FrameW - c.X - cs.X, c.Y)
			rec.Label.ImageRectOffset = off + c + Vector2.new(cs.X, 0)
			rec.Label.ImageRectSize = Vector2.new(-cs.X, cs.Y)
		else
			rec.Label.ImageRectOffset = off + c
			rec.Label.ImageRectSize = cs
		end
		Kit.pixelPlace(rec.Label, cs.X, cs.Y, spec)
	else
		if flip then
			rec.Label.ImageRectOffset = off + Vector2.new(size.X, 0)
			rec.Label.ImageRectSize = Vector2.new(-size.X, size.Y)
		else
			rec.Label.ImageRectOffset = off
			rec.Label.ImageRectSize = size
		end
		Kit.pixelPlace(rec.Label, size.X, size.Y, rec.Spec)
	end
end

local function apply(rec, now)
	local ch = Sheet.Fighters[rec.Fighter]
	local set = v2(rec.Fighter, rec.Skin) -- (rec.Skin: a skin's id, shown once its sheets are uploaded)
	if set then
		return applyV2(rec, set, now)
	end
	if useShow() then
		-- detailed art: its own idle loop; one-shot intros are played by the screens as motion (a pose
		-- still counts its time, held or not, so the queue moves on to idle like the other art)
		if rec.Anim ~= "idle" and rec.Queue and #rec.Queue > 0 and now - rec.T0 >= 0.6 + (rec.HoldFor or 0) then
			rec.Anim, rec.T0, rec.HoldFor = table.remove(rec.Queue, 1), now, nil
		end
		local S = Sheet.Showcase
		local i = ch.Show.Start + (rec.Still and 0 or math.floor(math.max(now - rec.T0, 0) * S.Fps) % S.Frames)
		local base = Vector2.new((i % S.Cols) * S.W, math.floor(i / S.Cols) * S.H)
		if rec.Kind then
			local off, size = FighterArt.Crop(ch, rec.Kind, false, S.W, S.H, ch.Show.Head)
			if rec.Flip then -- a negative rect width draws the crop mirrored (P2's portrait faces the centre)
				rec.Label.ImageRectOffset = base + off + Vector2.new(size.X, 0)
				rec.Label.ImageRectSize = Vector2.new(-size.X, size.Y)
			else
				rec.Label.ImageRectOffset = base + off
				rec.Label.ImageRectSize = size
			end
			Kit.pixelPlace(rec.Label, size.X, size.Y, rec.Spec)
		else
			rec.Label.ImageRectOffset = base
			rec.Label.ImageRectSize = Vector2.new(S.W, S.H)
			Kit.pixelPlace(rec.Label, S.W, S.H, rec.Spec)
		end
		return
	end
	local def = ch.Anims[rec.Anim] or ch.Anims.idle
	local k = math.floor(math.max(now - rec.T0, 0) * def.Fps)
	if not def.Loop and k >= #def.Frames + math.floor((rec.HoldFor or 0) * def.Fps) and rec.Queue and #rec.Queue > 0 then
		rec.Anim, rec.T0, rec.HoldFor = table.remove(rec.Queue, 1), now, nil
		return apply(rec, now)
	end
	local n = #def.Frames
	local i = def.Loop and (k % n + 1) or math.min(k + 1, n)
	if not def.Loop and k >= n and not rec.NoSettle and (rec.HoldFor ~= nil or rec.Anim == "victory") then
		i = SpriteSet.Settle(n, math.max(now - rec.T0, 0) - n / def.Fps)
	end
	local f = def.Frames[i]
	local base = FighterArt.Offset(ch, f, rec.Mirrored)
	if rec.Kind then
		local off, size = FighterArt.Crop(ch, rec.Kind, rec.Mirrored)
		rec.Label.ImageRectOffset = base + off
		rec.Label.ImageRectSize = size
		Kit.pixelPlace(rec.Label, size.X, size.Y, rec.Spec)
	else
		rec.Label.ImageRectOffset = base
		rec.Label.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
		Kit.pixelPlace(rec.Label, Sheet.FrameW, Sheet.FrameH, rec.Spec)
	end
end

function FighterArt.Sprite(parent, n, props, kind, mirrored)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.ResampleMode = Enum.ResamplerMode.Pixelated -- nearest neighbour: crisp pixels at any size
	img.ScaleType = Enum.ScaleType.Stretch -- sized exactly (whole-number scale), never stretched
	img.Image = FighterArt.ImageOf(n)
	for k, v in pairs(props) do
		img[k] = v
	end
	-- where it goes: the Size given is the space it may fill; full-body art stands on its bottom centre,
	-- crops (faces, busts) sit in the middle of their space unless placed
	local spec = { Box = props.Size or UDim2.fromScale(1, 1), Pos = props.Position, Anchor = props.AnchorPoint }
	if not kind then
		spec.Anchor = Vector2.new(0.5, 1)
		spec.Pos = spec.Pos or UDim2.fromScale(0.5, 1)
	elseif not props.Position then
		spec.Pos, spec.Anchor = UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5)
		spec.Box = UDim2.fromScale(props.Size and props.Size.X.Scale or 1, props.Size and props.Size.Y.Scale or 1)
	end
	img.Parent = parent
	local rec = { Label = img, Fighter = n, Anim = "idle", Kind = kind, Mirrored = mirrored, T0 = os.clock() + n * 0.13, Spec = spec }
	table.insert(recs, rec)
	apply(rec, os.clock())
	return rec
end

function FighterArt.Set(rec, n, skin)
	rec.Fighter = n
	rec.Skin = (skin ~= nil and skin ~= "") and skin or nil -- a skin's id: drawn in its colours (uploaded skins)
	rec.Anim, rec.Queue = "idle", nil
	rec.T0 = os.clock()
	rec.Label.Image = FighterArt.ImageOf(n)
	apply(rec, os.clock())
end

function FighterArt.MoveTo(rec, pos)
	rec.Spec.Pos = pos
	apply(rec, os.clock())
end

-- play one-shot animations in order, then idle: FighterArt.Play(rec, "jump", "land")
function FighterArt.Play(rec, first, ...)
	rec.Anim, rec.T0, rec.HoldFor = first, os.clock(), nil
	rec.Queue = { ... }
	table.insert(rec.Queue, "idle")
	apply(rec, os.clock())
end

-- play one pose, hold its last frame for hold seconds, then go back to idle
function FighterArt.PlayHold(rec, anim, hold)
	FighterArt.Play(rec, anim)
	rec.HoldFor = hold
end

-- a taunt on a menu: the fighter's own, if it is drawn; else their winning pose, held a moment
function FighterArt.Taunt(rec)
	local set = SpriteSet.For(rec.Fighter)
	if set.V == 2 and set.Anims.taunt then
		FighterArt.Play(rec, "taunt")
	else
		FighterArt.PlayHold(rec, "victory", 0.6)
	end
end

-- on screen? the label and every frame above it visible (a sprite on a hidden screen costs nothing per frame);
-- the answer for each parent is remembered for the frame, so tiles sharing a screen walk up once
local shownCache, shownAt = {}, nil
local function shown(obj, now)
	if shownAt ~= now then
		shownAt = now
		table.clear(shownCache)
	end
	local p = obj
	local chain = {}
	while p and p:IsA("GuiObject") do
		local c = shownCache[p]
		if c ~= nil then
			for _, q in ipairs(chain) do
				shownCache[q] = c
			end
			return c
		end
		if not p.Visible then
			for _, q in ipairs(chain) do
				shownCache[q] = false
			end
			shownCache[p] = false
			return false
		end
		table.insert(chain, p)
		p = p.Parent
	end
	for _, q in ipairs(chain) do
		shownCache[q] = true
	end
	return true
end
FighterArt.Shown = shown

function FighterArt.Step(now)
	for i = #recs, 1, -1 do
		local rec = recs[i]
		if not rec.Label.Parent then
			table.remove(recs, i)
		elseif shown(rec.Label, now) then
			apply(rec, now)
		end
	end
end

-- the few pictures the title and the front page need at once: the logo, the faces, the stage, the bout's fighters
function FighterArt.First()
	local A = DuelConfig.Art
	local list = {}
	for _, id in ipairs({ A.Logo, A.LogoShine, A.Portraits.Id }) do
		table.insert(list, "rbxassetid://" .. tostring(id))
	end
	local function look(o) -- (what is really on the menu and the stage now)
		for _, c in ipairs(o:GetDescendants()) do
			if c:IsA("ImageLabel") and string.find(c.Image, "^rbxassetid://%d") then
				table.insert(list, c.Image)
			end
		end
	end
	local gui = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
	local main = gui and gui:FindFirstChild("DuelMenu") and gui.DuelMenu:FindFirstChild("Main", true)
	for _, o in pairs({ main or false, workspace:FindFirstChild("ArenaView") or false }) do
		if o then
			look(o)
		end
	end
	return list
end

function FighterArt.Preload()
	task.spawn(function()
		local list = {}
		for i = 1, #DuelConfig.Art.Sheets do
			table.insert(list, "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[i]))
		end
		table.insert(list, "rbxassetid://" .. tostring(DuelConfig.Art.Showcase))
		for n in pairs(Sheet.Fighters) do
			local set = v2(n)
			if set then
				for _, id in ipairs(set.Sheets) do
					table.insert(list, id)
				end
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

return FighterArt

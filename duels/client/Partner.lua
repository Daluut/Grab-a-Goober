--[[
	PARTNER  (StarterPlayerScripts.Duels.Partner)   the bodies in a fight that are nobody's: drawn from the fighter's own
	sheets, never hit, never in the way. The server knows nothing of them; its blows land by its own rules.

	A SECOND BODY (a fighter whose art has "partner": SUMI's doll ODETTE, as big as she is, in the ultimate). It has a frame
	for each frame of ult_loop and shows the one its fighter shows, on the other side of whoever is being hit, facing back.
	A GIANT HAND (art "giant_hand", over a place whose Look is GiantHand): it hangs in the air, comes down as the place goes
	live, and falls to pieces.
	Without that art (not uploaded yet) there is no second body, and the hand is drawn in code (Fx.ZoneLooks).

	Partner.Step(model, view)      every frame, for each fighter on screen
	Partner.Hand(zone, set) -> bool   a hand for this place, if its owner's art has one
	Partner.StepHands()            every frame    Partner.Clear()
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local FxPool = require(script.Parent:WaitForChild("FxPool"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local Partner = {}
local C = FxConfig.Partner
local bodies, hands = {}, {} -- [model] = { Body, X }   { Body, Set, X, Floor, At }
Partner.Bodies, Partner.Hands = bodies, hands
local GOLD = Color3.fromRGB(246, 196, 72)

-- frame i of an animation with its feet on the floor at x (lift: studs above it)
local function draw(body, set, def, i, x, floor, mirrored, scale, lift, depth)
	local image, off, size = SpriteSet.Rect(set, def, i, mirrored)
	local px = set.Pixel * scale
	FxPool.Draw(body, image, off, size, x, floor + (set.FrameH / 2 - (set.FrameH - set.FootY)) * px + lift, set.FrameW * px, set.FrameH * px, depth)
end

local function glint(x, floor)
	for k = 1, C.Glints do
		local a = k / C.Glints * math.pi * 2
		FxPool.Bit(Vector3.new(x + math.cos(a) * 0.8, floor + 3 + math.sin(a) * 1.6, 0), 2, GOLD, math.cos(a) * 7, math.sin(a) * 9, 0, 0.35)
	end
end

function Partner.Step(model, view)
	local set = view and view.Set
	local art = set and set.Anims.partner
	local b = bodies[model]
	local shown = art and view.LastV2 and view.LastV2[1] == set.Anims.ult_loop and view.Root and view.Root.Parent
	if not shown then
		if b then
			glint(b.X, b.Floor)
			FxPool.Undraw(b.Body)
			bodies[model] = nil
		end
		return
	end
	local face, x = view.Face, view.Root.Position.X
	local floor = model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
	local victim = model:GetAttribute("Action") == "cine" and MatchLink.Fighter(model:GetAttribute("CineWith") or 0)
	local new = not b
	if new then
		b = { Body = FxPool.Body() }
		bodies[model] = b
	end
	-- on the far side of the one they caught; nobody caught yet: where that would be
	b.X = victim and (victim:GetAttribute("HoldX") or x + face * DuelConfig.UltCine.Gap) + face * DuelConfig.UltCine.Gap or x + face * C.Ahead
	b.Floor = floor
	draw(b.Body, set, art, math.min(view.LastV2[2], #art.Frames), b.X, floor, face > 0, 1, 0, C.Depth)
	if new then
		glint(b.X, floor)
	end
end

function Partner.Hand(zone, set)
	local art = set and set.Anims.giant_hand
	if not art then
		return false
	end
	table.insert(hands, { Body = FxPool.Body(), Set = set, Art = art, X = zone.Position.X, Floor = zone.Position.Y - (zone:GetAttribute("Height") or 4) / 2, At = zone:GetAttribute("ArmAt") or 0, From = DuelConfig.Now() })
	return true
end

function Partner.StepHands()
	local now = DuelConfig.Now()
	for i = #hands, 1, -1 do
		local h = hands[i]
		local d, land = h.Art.Durations, h.Art.Impact or 4
		local frame, lift
		if now < h.At then -- it gathers and hangs there, then the last moments are the fall
			local left = h.At - now
			frame = left < C.Fall and land - 1 or left < C.Fall + C.Open and land - 2 or 1
			lift = left < C.Fall and C.Lift * (left / C.Fall) or C.Lift
		else
			local t = now - h.At
			frame, lift = land, 0
			while d[frame] and t >= d[frame] do
				t -= d[frame]
				frame += 1
			end
		end
		if frame > #h.Art.Frames or now - h.At > 2 then
			FxPool.Undraw(h.Body)
			table.remove(hands, i)
		else
			draw(h.Body, h.Set, h.Art, frame, h.X, h.Floor, false, C.HandScale, lift, C.HandDepth)
		end
	end
end

function Partner.Clear()
	for m, b in pairs(bodies) do
		FxPool.Undraw(b.Body)
		bodies[m] = nil
	end
	for i = #hands, 1, -1 do
		FxPool.Undraw(hands[i].Body)
		table.remove(hands, i)
	end
end

return Partner

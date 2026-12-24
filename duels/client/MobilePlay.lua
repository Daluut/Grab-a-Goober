--[[
	MOBILE PLAY  (StarterPlayerScripts.Duels.MobilePlay)   PLAY on a phone (Mobile.lua)
	Nine big tiles, three by three: the mode's name in big letters on its own colour, its fighter beside it. One tap
	plays. Under them the CPU LEVEL as three buttons (EASY / NORMAL / HARD, the chosen one lit) and the ranked REWARDS.
	A closed ranked mode is greyed and says CLOSED; tapping it says why. The mode you played last has a gold edge.
	What a tap does is PlayScreen's (screen:Activate).
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Mobile = require(script.Parent:WaitForChild("Mobile"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local RankScreen = require(script.Parent:WaitForChild("RankScreen"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local PlayScreen = require(script.Parent:WaitForChild("PlayScreen"))

local C = Kit.C
local TOP, FOOT, GAP = 56, 56, 6 -- units: the header, the row at the bottom, between tiles

local function build(P, screen, router)
	Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Size = UDim2.fromScale(1, 1) }, P.F)
	Mobile.Head(P, "PLAY", function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	local tiles = {}
	for i, m in ipairs(PlayScreen.Modes) do
		local b = Kit.make("TextButton", { Name = "Tile_" .. m.Id, Text = "", AutoButtonColor = true, BackgroundColor3 = m.Accent:Lerp(C.Navy, 0.82), ClipsDescendants = true }, P.F)
		b:SetAttribute("NoSkin", true)
		local edge = Kit.make("UIStroke", { Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		Kit.Theme.Corner(b)
		P:Put(b, function(W, H)
			local w, h = (W - 16 - GAP * 2) / 3, (H - TOP - FOOT - GAP * 2) / 3
			return 8 + (i - 1) % 3 * (w + GAP), TOP + math.floor((i - 1) / 3) * (h + GAP), w, h
		end)
		-- the fighter who stands for it, on a brighter field at the right, cut off like on a poster
		local field = Kit.make("Frame", { Name = "Field", BackgroundColor3 = m.Accent, ClipsDescendants = true }, b)
		P:Put(field, function(W, H)
			return W - 62, 0, 62, H
		end)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 170)) }) }, field)
		local face = FighterArt.Sprite(field, m.Face, { Name = "Who", Size = UDim2.fromScale(1, 1) }, "face", false)
		face.Fill, face.Still, face.Flip = true, true, true
		P:Put(Kit.make("Frame", { Name = "Bar", BackgroundColor3 = m.Accent }, b), function(_, H)
			return 0, 0, 5, H
		end)
		local a, z = m.Label:match("^(%S+) (%S+)$")
		if m.Id == "Cpu" then -- (short enough for one line)
			a, z = nil, nil
		end
		-- the two-line names all share one size; a word alone gets the biggest that fits a third of the smallest phone
		local label = P:Text(b, { Name = "Label", Text = a and a .. "\n" .. z or m.Label, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, a and 17 or 15, function(W, H)
			return 14, 0, W - 78, H
		end)
		local shut = Kit.make("Frame", { Name = "Shut", BackgroundColor3 = C.Ink, Visible = false }, b)
		P:Put(shut, function(W, H)
			return W - 98, H - 22, 98, 22
		end)
		P:Text(shut, { Name = "T", Text = "CLOSED", TextColor3 = C.Gold }, 14, function(W, H)
			return 0, 0, W, H
		end)
		b.Activated:Connect(function()
			screen:SetCursor(i, true)
			screen:Activate(i)
		end)
		tiles[i] = { B = b, Edge = edge, Shut = shut, Label = label, Field = field, M = m }
	end
	-- the bottom row
	local y = function(H)
		return H - FOOT + 4
	end
	P:Text(P.F, { Name = "LevelKey", Text = "CPU LEVEL", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, 14, function(_, H)
		return 10, y(H), 76, 48
	end)
	local levels = {}
	for i, id in ipairs(DuelConfig.Ai.Order) do
		levels[id] = P:Button(P.F, "Btn_LEVEL" .. id:upper(), id:upper(), C.Coal, function(W, H)
			local w = (W - 16 - 84 - 150 - GAP * 3) / #DuelConfig.Ai.Order
			return 92 + (i - 1) * (w + GAP), y(H), w, 48
		end, function()
			if router.CpuLevel ~= id then
				router.CpuLevel = id
				UISound.Play("Select")
				screen:ShowLevel()
			end
		end, 15)
	end
	P:Button(P.F, "Btn_REWARDS", "RANKS AND REWARDS", C.Plum, function(W, H)
		return W - 158, y(H), 150, 48
	end, function()
		UISound.Play("Select")
		RankScreen.Ladder = "One"
		router.Go("Rank", "Play")
	end, 14)

	function P.Step()
		local lock = router.RankedLock and router.RankedLock()
		for i, t in ipairs(tiles) do
			local shut = t.M.Ranked == true and lock ~= nil and lock ~= false
			t.Shut.Visible = shut
			t.Edge.Color = t.M.Id == router.LastMode and C.Gold or C.Plum
			t.B.BackgroundColor3 = t.M.Accent:Lerp(C.Navy, shut and 0.95 or 0.82)
			t.Field.BackgroundColor3 = t.M.Accent:Lerp(C.Navy, shut and 0.8 or 0.45)
			t.Label.TextColor3 = shut and C.Dim or C.Paper
		end
		for id, b in pairs(levels) do
			b.BackgroundColor3 = id == router.CpuLevel and C.Red or C.Coal
		end
	end
end

Mobile.Register("Play", build)
return build

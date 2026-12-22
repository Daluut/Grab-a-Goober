--[[
	MASTERY SCREEN  (StarterPlayerScripts.Duels.MasteryScreen)
	Every fighter with your mastery level, how far the next one is, and what the next reward is (coins at the levels
	in DuelConfig.Progression.Mastery.Coins, the title at the last one). Only shows what the server sent (Net
	"Profile" Prog.Mastery); there is nothing to press but BACK.
	MasteryScreen.Build(router, stage) -> screen object    MasteryScreen.Apply(prog)
	MasteryScreen.Next(level) -> the next level that pays, its coins, whether it gives the title
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local MasteryScreen = { Data = nil }
local C = Kit.C
local M = DuelConfig.Progression.Mastery
local COLS = 3
local ui = {}

function MasteryScreen.Next(level)
	for l = level + 1, M.Max do
		if M.Coins[l] or l == M.Max then
			return l, M.Coins[l] or 0, l == M.Max
		end
	end
	return nil
end

local function refresh()
	if not ui.Rows then
		return
	end
	local g = MasteryScreen.Data
	local total = 0
	for i, row in ipairs(ui.Rows) do
		local level, into, need = Progression.MasteryOf(g and g.Mastery[DuelConfig.Roster[i].Name] or 0)
		total += level
		row.Level.Text = "LV " .. level
		row.Level.TextColor3 = need == 0 and C.Gold or C.Paper
		row.Fill.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
		local l, coins, title = MasteryScreen.Next(level)
		row.Gift.Text = not l and "MASTERED" or "LV " .. l .. ": +" .. coins .. (Kit.Compact() and "" or " COINS") .. (title and " & TITLE" or "")
		row.Gift.TextColor3 = l and C.Dim or C.Gold
	end
	ui.Total.Text = "TOTAL " .. total .. " / " .. #DuelConfig.Roster * M.Max
end

function MasteryScreen.Apply(g)
	if type(g) == "table" and type(g.Mastery) == "table" then
		MasteryScreen.Data = g
		refresh()
	end
end

function MasteryScreen.Build(router, stage)
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.535), Size = UDim2.fromScale(0.88, 0.86) })
	Kit.headline(box, "FIGHTER MASTERY", "Medal")
	local list = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.025, 0.05), Size = UDim2.fromScale(0.95, 0.79) }, box)
	local deep = math.ceil(#DuelConfig.Roster / COLS)
	ui.Rows = {}
	for i, r in ipairs(DuelConfig.Roster) do
		local f = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Navy, BackgroundTransparency = 0.3, Position = UDim2.fromScale((i - 1) % COLS / COLS, math.floor((i - 1) / COLS) / deep), Size = UDim2.fromScale(0.96 / COLS, 0.9 / deep) }, list)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, f)
		Kit.make("Frame", { Name = "Accent", BackgroundColor3 = r.Accent, Size = UDim2.fromScale(0.015, 1) }, f)
		local face = Kit.make("Frame", { Name = "Face", BackgroundColor3 = r.Accent:Lerp(C.Ink, 0.6), ClipsDescendants = true, Position = UDim2.fromScale(0.035, 0.1), Size = UDim2.fromScale(0.24, 0.8) }, f)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, face)
		local art = FighterArt.Sprite(face, i, { Name = "Art", ZIndex = face.ZIndex + 1, Size = UDim2.fromScale(1, 1) }, "face", false)
		art.Fill, art.Still = true, true
		Kit.cap(Kit.text(f, { Name = "Who", Text = r.Name, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.29, 0.12), Size = UDim2.fromScale(0.42, 0.28) }), 22)
		local level = Kit.text(f, { Name = "Level", Text = "LV 1", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.72, 0.12), Size = UDim2.fromScale(0.25, 0.28) })
		Kit.cap(level, 22)
		local back = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.29, 0.5), Size = UDim2.fromScale(0.68, 0.12) }, f)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = r.Accent:Lerp(C.Paper, 0.2), Size = UDim2.fromScale(0, 1) }, back)
		local gift = Kit.text(f, { Name = "Gift", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.29, 0.7), Size = UDim2.fromScale(0.68, 0.2) })
		Kit.cap(gift, 16)
		ui.Rows[i] = { F = f, Level = level, Fill = fill, Gift = gift }
	end
	ui.Total = Kit.text(box, { Name = "Total", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.895), Size = UDim2.fromScale(0.3, 0.045) })
	Kit.text(box, { Name = "How", Text = "WIN: +" .. M.Win .. " MASTERY   LOSS: +" .. M.Loss, TextColor3 = C.Dim, Position = UDim2.fromScale(0.36, 0.9), Size = UDim2.fromScale(0.38, 0.035) })
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.785, 0.865), Size = UDim2.fromScale(0.19, 0.105) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.cap(Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.06, 0.25), Size = UDim2.fromScale(0.88, 0.5) }), 24)
	local function leave()
		UISound.Play("Back")
		router.Go("Progress")
	end
	back.Activated:Connect(leave)
	refresh()
	local self = {}
	function self:OnShow()
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			leave()
		end
	end
	return self
end

return MasteryScreen

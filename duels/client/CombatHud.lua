--[[
	COMBAT HUD  (StarterPlayerScripts.Duels.CombatHud)   phase B
	Health bars for both slots (name, fighter, a bar that drains with a trailing white chunk), the K.O. banner,
	a TRAINING tag when the opponent is the sparring partner, and the combat keys along the bottom.
	The full fight HUD (round pips, timer, countdown, results) is phase E.

	CombatHud.Build(hud)   once, into the in-game ScreenGui
	CombatHud.Step(now)    every frame
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local CombatHud = {}
local C = DuelConfig.Ui
local bars = {}
local ko, tag

local function bodyIn(slot)
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Fighter") and m:GetAttribute("Slot") == slot then
			return m
		end
	end
	return nil
end

function CombatHud.Build(hud)
	bars = {}
	for slot = 1, 2 do
		local right = slot == 2
		local box = Kit.make("Frame", {
			Name = "Health" .. slot,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(right and 1 or 0, 0),
			Position = right and UDim2.new(1, -136, 0, 10) or UDim2.new(0, 12, 0, 10),
			Size = UDim2.new(0.3, 0, 0, 44),
		}, hud)
		local name = Kit.text(box, {
			Name = "FighterName",
			Text = "",
			TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 14),
		})
		local frame = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Ink, Position = UDim2.new(0, 0, 0, 20), Size = UDim2.new(1, 0, 0, 20) }, box)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, frame)
		local anchor = Vector2.new(right and 1 or 0, 0)
		local pos = UDim2.fromScale(right and 1 or 0, 0)
		local drain = Kit.make("Frame", { Name = "Drain", BorderSizePixel = 0, BackgroundColor3 = C.Paper, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, frame)
		local fill = Kit.make("Frame", { Name = "Fill", BorderSizePixel = 0, BackgroundColor3 = C.Gold, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, frame)
		Kit.make("Frame", { Name = "Shine", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, Size = UDim2.new(1, 0, 0, 4) }, fill)
		bars[slot] = { Box = box, Name = name, Fill = fill, Drain = drain, Shown = 1, Trail = 1 }
	end
	ko = Kit.text(hud, {
		Name = "KO",
		Text = "K.O.",
		Visible = false,
		TextColor3 = C.Red,
		TextStrokeColor3 = C.Ink,
		TextStrokeTransparency = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromScale(0.5, 0.14),
	})
	tag = Kit.text(hud, {
		Name = "TrainingTag",
		Text = "TRAINING  /  CPU PARTNER",
		Visible = false,
		TextColor3 = C.Cyan,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.new(0.3, 0, 0, 14),
	})
	Kit.text(hud, {
		Name = "Keys",
		Text = "A D MOVE   SPACE JUMP   J ATTACK   K BLOCK   L DODGE   M MENU",
		TextColor3 = C.Paper,
		TextTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0.6, 0, 0, 12),
	})
end

function CombatHud.Step(now, dt)
	local anyKo = false
	local partner = false
	for slot, b in pairs(bars) do
		local m = bodyIn(slot)
		b.Box.Visible = m ~= nil
		if m then
			local max = m:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth
			local k = math.clamp((m:GetAttribute("Health") or max) / max, 0, 1)
			local r = DuelConfig.Roster[m:GetAttribute("FighterId") or 1]
			b.Name.Text = (r and r.Name or "?") .. (m:GetAttribute("Partner") and "  CPU" or "")
			b.Name.TextColor3 = r and r.Accent or C.Paper
			-- the bar snaps down; the white chunk behind it follows after a beat
			b.Shown = k
			if k >= b.Trail then
				b.Trail = k
			else
				b.Trail = math.max(k, b.Trail - (dt or 1 / 60) * 0.6)
			end
			b.Fill.Size = UDim2.fromScale(b.Shown, 1)
			b.Drain.Size = UDim2.fromScale(b.Trail, 1)
			b.Fill.BackgroundColor3 = k > 0.5 and C.Gold or (k > 0.25 and Color3.fromRGB(240, 140, 50) or C.Red)
			if m:GetAttribute("Action") == "ko" then
				anyKo = true
			end
			if m:GetAttribute("Partner") then
				partner = true
			end
		end
	end
	if ko then
		ko.Visible = anyKo
		ko.Rotation = anyKo and math.sin(now * 20) * 2 or 0
		tag.Visible = partner
	end
end

return CombatHud

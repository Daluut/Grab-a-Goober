--[[
	MOVE LIST  (StarterPlayerScripts.Duels.MoveList)   the right half of the pause menu
	Your fighter's eight moves with their keys, and a picture that plays the lit one over and over. It walks down the list
	by itself; pointing at a line lights that one. Under it: what the move does and its cooldown (the server's own data).
	MoveList.Build(parent)   MoveList.Step(now, fighterId, skin)   (once a frame while it shows)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local Input = require(script.Parent:WaitForChild("Input"))

local MoveList = { At = 1 }
local C = DuelConfig.Ui
local STAY = 2.4 -- seconds on one move before the next
local ui

-- the lines: the key's action, the name (nil = the fighter's own), what is said, the animations played
local ROWS = {
	{ "Light", "LIGHT ATTACK", "Quick hits. Press again to chain three.", { "move:J1", "move:J2", "move:J3" } },
	{ "Heavy", "HEAVY ATTACK", "Slow and strong. Hold UP to launch, DOWN to sweep.", { "move:Heavy" } },
	{ "Grab", "GRAB", "Goes through a block.", { "grab_start", "grab_connect" } },
	{ "Block", "BLOCK", "Hold it. Press it just in time for a perfect block.", { "block_hold" } },
	{ "Dodge", "DASH", "Slip past an attack.", { "dodge_forward" } },
	{ "Ability1", 1 }, { "Ability2", 2 }, { "Ultimate", 3 },
}

function MoveList.Build(parent)
	ui = { Rows = {} }
	local box = Kit.panel(parent, { Name = "Moves", ZIndex = 22 })
	ui.Box = box
	ui.Name = Kit.text(box, { Name = "Fighter", Text = "", ZIndex = 24, TextXAlignment = Enum.TextXAlignment.Left })
	local well = Kit.panel(box, { Name = "Well", Kind = "Inset", ClipsDescendants = true, ZIndex = 23 })
	ui.Stage = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, ZIndex = 24 }, well)
	ui.Kind = Kit.text(box, { Name = "Kind", Text = "", TextColor3 = C.Gold, ZIndex = 24, TextXAlignment = Enum.TextXAlignment.Left })
	ui.Says = Kit.prose(box, { Name = "Says", Text = "", TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 24 })
	for i, def in ipairs(ROWS) do
		local b = Kit.make("TextButton", { Name = "Move" .. i, Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = C.Plum, ZIndex = 23 }, box)
		b:SetAttribute("NoSkin", true)
		local frame = Kit.Theme.Frame(b, { Kind = "Raised", Thin = true })
		local cap = Kit.make("Frame", { Name = "Key", BackgroundColor3 = C.Paper, ZIndex = 24 }, b)
		Kit.Theme.Frame(cap, { Kind = "Raised", Thin = true })
		ui.Rows[i] = { B = b, Frame = frame, Def = def,
			Key = Kit.text(cap, { Name = "Label", Text = "", TextColor3 = C.Ink, ZIndex = 25, Position = UDim2.fromScale(0, 0.18), Size = UDim2.fromScale(1, 0.72) }),
			Name = Kit.text(b, { Name = "MoveName", Text = "", TextColor3 = i == 8 and C.Gold or C.Paper, ZIndex = 24, TextXAlignment = Enum.TextXAlignment.Left }) }
		local function point()
			MoveList.At, ui.Until, ui.Drawn = i, os.clock() + STAY * 2, nil
		end
		b.MouseEnter:Connect(point)
		b.Activated:Connect(point)
	end
	return box
end

local function show(i, n)
	local def = ROWS[i]
	local list, kind, says = def[4], "", def[3]
	if type(def[2]) == "number" then
		local id = Moves.Special(n, def[2])
		local mv = Moves.Get(id) or {}
		local _, k = Moves.Icon(id)
		kind = mv.Cooldown and string.format("%s  %ss", k, tostring(mv.Cooldown)) or k
		says = mv.Text and mv.Text .. "." or ""
		list = def[2] == 3 and { "ult_start", "ult_loop", "ult_end" } or { "move:" .. id }
		if def[2] ~= 3 and Moves.Start(id) ~= id then
			table.insert(list, 1, "move:" .. Moves.Start(id))
		end
	end
	ui.Kind.Text, ui.Says.Text = kind, says or ""
	for k, r in ipairs(ui.Rows) do
		r.Frame.SetEdge(k == i and C.Paper or C.Ink)
		r.B.BackgroundColor3 = k == i and DuelConfig.UiPlumLight or C.Plum
	end
	if FighterArt.V2(n) then
		FighterArt.Play(ui.Art, table.unpack(list))
	end
end

function MoveList.Step(now, n, skin)
	if not ui or not n then
		return
	end
	if ui.Id ~= n or ui.Skin ~= skin then
		ui.Id, ui.Skin, ui.Drawn, ui.Until = n, skin, nil, now + STAY
		MoveList.At = 1
		if not ui.Art then
			ui.Art = FighterArt.Sprite(ui.Stage, n, { Name = "Art", ZIndex = 25, Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1) }, nil, false)
		end
		FighterArt.Set(ui.Art, n, skin)
		ui.Name.Text = DuelConfig.Roster[n].Name
	end
	for _, r in ipairs(ui.Rows) do
		r.Key.Text = Input.Label(r.Def[1])
		local own = r.Def[2]
		if type(own) == "number" then
			local kit = DuelConfig.Roster[n].Kit
			own = own == 1 and kit.S1Name or own == 2 and kit.S2Name or kit.Ult
		end
		r.Name.Text = string.upper(own)
	end
	if now >= (ui.Until or 0) then
		MoveList.At, ui.Until, ui.Drawn = MoveList.At % #ROWS + 1, now + STAY, nil
	end
	if ui.Drawn ~= MoveList.At then
		ui.Drawn = MoveList.At
		show(MoveList.At, n)
	end
end

return MoveList

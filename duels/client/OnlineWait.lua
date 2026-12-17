--[[
	ONLINE WAIT  (StarterPlayerScripts.Duels.OnlineWait)   alone in an online match, waiting for someone
	You are already on the stage and can move, jump and swing while you wait. A box says how long you have
	waited, with CANCEL (back home). After DuelConfig.Online.CpuOfferAfter seconds it also offers
	FIGHT THE CPU: a VS CPU match at your chosen CPU level, clearly a CPU (never passed off as a player, and
	never in a ranked match). The box goes the moment an opponent steps in.
	OnlineWait.Build(hud, router, net)   OnlineWait.Step(now)   OnlineWait.Waiting -> seconds | nil
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local OnlineWait = { Waiting = nil }
local C = Kit.C
local box, line, cpuB, router, net
local since, matchId

local function button(parent, name, label, pos, size, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size }, parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	return b
end

function OnlineWait.Build(hud, r, remote)
	router, net = r, remote
	box = Kit.panel(hud, { Name = "OnlineWait", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.36, 0.17) })
	line = Kit.text(box, { Name = "Line", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.9, 0.22) })
	Kit.text(box, { Name = "Hint", Text = "MOVE AND PRACTISE WHILE YOU WAIT", TextColor3 = C.Dim, Position = UDim2.fromScale(0.05, 0.34), Size = UDim2.fromScale(0.9, 0.14) })
	local cancel = button(box, "Btn_CANCEL", "CANCEL", UDim2.fromScale(0.25, 0.74), UDim2.fromScale(0.36, 0.3), C.Coal)
	cancel.Activated:Connect(function()
		router.ToHome()
	end)
	cpuB = button(box, "Btn_FIGHTCPU", "FIGHT THE CPU", UDim2.fromScale(0.7, 0.74), UDim2.fromScale(0.48, 0.3), C.Red)
	cpuB.Visible = false
	cpuB.Activated:Connect(function()
		local me = Players.LocalPlayer
		UISound.Play("Confirm")
		net:FireServer("VsCpu", me:GetAttribute("Fighter") or 1, router.CpuLevel or DuelConfig.Ai.Default)
	end)
end

function OnlineWait.Step(now)
	if not box then
		return
	end
	local alone = MatchLink.Get("Kind") == "online" and #MatchLink.Fighters() <= 1 and MatchLink.Id() ~= 0
	local folder = MatchLink.Folder()
	if alone and matchId ~= folder then
		matchId, since = folder, now -- (a new match folder, a new wait: the clock starts again)
	elseif not alone then
		matchId, since = nil, nil
	end
	box.Visible = alone
	OnlineWait.Waiting = alone and (now - since) or nil
	if alone then
		local s = math.floor(now - since)
		line.Text = string.format("LOOKING FOR AN OPPONENT  %d:%02d", s // 60, s % 60)
		cpuB.Visible = now - since >= DuelConfig.Online.CpuOfferAfter
	end
end

return OnlineWait

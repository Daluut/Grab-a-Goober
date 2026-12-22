--[[
	RECORD MODE  (StarterPlayerScripts.Duels.RecordMode)   a clean picture for filming trailers and clips
	F6 turns it on and off. Only in Studio and for admins (the server's "Admin" attribute). It hides the fight HUD, the
	admin button and the notices on YOUR screen only: the fight, its effects and the cutscenes stay exactly as they are,
	and nobody else sees a difference. It changes nothing about the match.
	RecordMode.Build(playerGui)   RecordMode.Set(on)   RecordMode.On
]]
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")

local RecordMode = { On = false }
local HIDE = { "DuelHud", "DuelAdmin", "DuelOver" }
local wanted = {} -- [gui] = what the game wants its Enabled to be while the picture is clean
local watched, pg = {}, nil

local function watch(g)
	if watched[g] then
		return
	end
	watched[g] = true
	g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if RecordMode.On and g.Enabled then -- a screen was opened meanwhile: remember it, keep it out of the picture
			wanted[g] = true
			g.Enabled = false
		end
	end)
end

function RecordMode.Set(on)
	on = on == true
	if on == RecordMode.On or not pg then
		return
	end
	RecordMode.On = on
	if on then
		for _, name in ipairs(HIDE) do
			local g = pg:FindFirstChild(name)
			if g then
				watch(g)
				wanted[g] = g.Enabled
				g.Enabled = false
			end
		end
	else
		local menu = pg:FindFirstChild("DuelMenu")
		for g, was in pairs(wanted) do
			-- the fight HUD belongs to the fight: if a menu came up while filming, it stays away
			g.Enabled = was and not (g.Name == "DuelHud" and menu ~= nil and menu.Enabled)
		end
		table.clear(wanted)
	end
end

function RecordMode.Build(playerGui)
	pg = playerGui
	UIS.InputBegan:Connect(function(io, processed)
		if not processed and io.KeyCode == Enum.KeyCode.F6 and (RunService:IsStudio() or Players.LocalPlayer:GetAttribute("Admin") == true) then
			RecordMode.Set(not RecordMode.On)
		end
	end)
end

return RecordMode

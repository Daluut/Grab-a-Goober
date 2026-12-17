--[[
	UI SOUND  (StarterPlayerScripts.Duels.UISound)   - UISoundController
	Plays the interface blips (DuelConfig.Sfx: Hover, Move, Select, Confirm, Locked, Wipe, Back).
	Ids of 0 stay silent, so nothing breaks before the wavs from tools/ui_sfx.py are uploaded.
	UISound.Play(name)    UISound.Volume (0..1, the Settings screen changes it)
]]
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local UISound = { Volume = 0.6, Last = nil }
local cache = {}

function UISound.Play(name)
	UISound.Last = name
	local id = tonumber(DuelConfig.Sfx[name]) or 0
	if id <= 0 or UISound.Volume <= 0 then
		return
	end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Ui" .. name
		s.SoundId = "rbxassetid://" .. id
		s.Parent = SoundService
		cache[name] = s
	end
	s.Volume = UISound.Volume
	s:Play()
end

return UISound

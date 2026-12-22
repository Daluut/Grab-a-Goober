--[[
	UI SOUND  (StarterPlayerScripts.Duels.UISound)   - every sound effect (interface, fight, announcer)
	Plays DuelConfig.Sfx by name. Ids of 0 stay silent, so nothing breaks before the files are uploaded.
	Three volume groups, each its own slider in SETTINGS > AUDIO:
	  Ui      Hover, Move, Select, Confirm, Locked, Wipe, Back, and the big moments (LevelUp, RankUp, Mission, Buy, Claim, Found)
	  Voice   Round, Fight (the announcer)
	  Sfx     everything else (hits, blocks, parries, throws, steps, the ultimate, the K.O.)
	UISound.Play(name, pitch)   pitch (optional) plays it faster / higher, e.g. 1.05 (repeated hits vary)
	UISound.Volume = the Sfx group (0..1); UISound.Volumes = { Ui, Voice, Sfx }; UISound.Group(name)
]]
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local UISound = { Volume = 0.6, Volumes = { Ui = 0.6, Voice = 0.6 }, Last = nil, LastPitch = 1 }
local cache = {}
local GROUP = { Hover = "Ui", Move = "Ui", Select = "Ui", Confirm = "Ui", Locked = "Ui", Wipe = "Ui", Back = "Ui", Round = "Voice", Fight = "Voice",
	LevelUp = "Ui", RankUp = "Ui", Mission = "Ui", Buy = "Ui", Claim = "Ui", Found = "Ui" }

function UISound.Group(name)
	return GROUP[name] or "Sfx"
end

local function volumeOf(name)
	local g = UISound.Group(name)
	if g == "Sfx" then
		return UISound.Volume
	end
	return UISound.Volumes[g] or UISound.Volume
end

local function sound(name, id)
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Ui" .. name
		s.SoundId = "rbxassetid://" .. id
		s.Parent = SoundService
		cache[name] = s
	end
	return s
end
-- make every sound's player ahead of time (none is created in a fight)
function UISound.Warm()
	for name in pairs(DuelConfig.Sfx) do
		local id = tonumber(DuelConfig.Sfx[name]) or 0
		local other = DuelConfig.SfxStandIn[name]
		if id <= 0 and other then
			id = tonumber(DuelConfig.Sfx[other[1]]) or 0
		end
		if id > 0 then
			sound(name, id)
		end
	end
end

function UISound.Play(name, pitch)
	UISound.Last, UISound.LastPitch = name, pitch or 1
	local id = tonumber(DuelConfig.Sfx[name]) or 0
	local other = id <= 0 and DuelConfig.SfxStandIn[name]
	if other then -- (its own file is not uploaded yet)
		id, pitch = tonumber(DuelConfig.Sfx[other[1]]) or 0, (pitch or 1) * other[2]
	end
	local vol = volumeOf(name)
	if id <= 0 or vol <= 0 then
		return
	end
	local s = sound(name, id)
	s.Volume = vol
	s.PlaybackSpeed = pitch or 1
	s:Play()
end

return UISound

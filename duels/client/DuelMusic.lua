--[[
	DUEL MUSIC  (StarterPlayerScripts.Duels.DuelMusic)   - MusicController
	Picks the track for what is on screen and crossfades to it:
	  Menu     every menu (main, select, settings, play, credits, waiting)
	  Battle   in the arena (training, the tutorial, a match's rounds)
	  Victory  the results screen of a match (plays once, then silence until the rematch)
	The tracks are DuelConfig.Music ids (assets/duels/audio/music/*.ogg from tools/duel_audio.py). An id of 0
	is not uploaded yet: that track stays silent, and DuelMusic.Missing() lists it for the settings screen.
	DuelMusic.Step(screen, dt)   DuelMusic.Track (the wanted track's name)   DuelMusic.Volume (0..1)
]]
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local DuelMusic = { Track = nil, Volume = 0.5 }
local sounds = {}
local FADE = 1.2

local function sound(name)
	local id = tonumber(DuelConfig.Music[name]) or 0
	if id <= 0 then
		return nil
	end
	local s = sounds[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Music" .. name
		s.SoundId = "rbxassetid://" .. id
		s.Looped = name ~= "Victory"
		s.Volume = 0
		s.Parent = SoundService
		sounds[name] = s
	end
	return s
end

function DuelMusic.Missing()
	local out = {}
	for _, k in ipairs({ "Menu", "Battle", "Victory" }) do
		if (tonumber(DuelConfig.Music[k]) or 0) <= 0 then
			table.insert(out, k)
		end
	end
	return out
end

-- which track belongs on screen now
function DuelMusic.Want(screen)
	if screen ~= "Game" then
		return "Menu"
	end
	if MatchLink.Get("DuelPhase") == "over" then
		return "Victory"
	end
	return "Battle"
end

function DuelMusic.Step(screen, dt)
	local want = DuelMusic.Want(screen)
	if want ~= DuelMusic.Track then
		DuelMusic.Track = want
		local s = sound(want)
		if s then
			s.TimePosition = 0
			s:Play()
		end
	end
	local k = math.clamp((dt or 0) / FADE, 0, 1)
	for name, s in pairs(sounds) do
		local target = name == DuelMusic.Track and DuelMusic.Volume * 0.6 or 0
		s.Volume += (target - s.Volume) * math.min(1, k * 4)
		if target == 0 and s.Volume < 0.01 and s.IsPlaying then
			s:Stop()
		end
	end
end

return DuelMusic

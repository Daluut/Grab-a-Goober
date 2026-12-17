--[[
	DUEL MUSIC  (StarterPlayerScripts.Duels.DuelMusic)   - MusicController
	Picks the track for what is on screen and crossfades to it:
	  Menu     every menu (main, select, settings, play, credits, waiting)
	  Battle   in the arena (training, the tutorial, a match's rounds), unless the stage has its own track
	           (Maps/<Id>.lua Music): then that one ("Map:<Id>")
	  Victory  the results screen of a match (plays once, then silence until the rematch)
	Under the battle track: the DANGER layer (a heartbeat, DuelConfig.Music.Danger) fades in while your own
	fighter is under DangerAt health. While anyone's ultimate plays, the music dips to Duck of its volume.
	The tracks are DuelConfig.Music ids (assets/duels/audio/music/*.ogg from tools/duel_audio.py). An id of 0
	is not uploaded yet: that track stays silent, and DuelMusic.Missing() lists it for the settings screen.
	DuelMusic.Step(screen, dt)   DuelMusic.Track (the wanted track's name)   DuelMusic.Volume (0..1)
	DuelMusic.Ducked, DuelMusic.Danger (bools, what the last Step decided)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Maps = require(RS.Duels:WaitForChild("Maps"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local DuelMusic = { Track = nil, Volume = 0.5, Duck = 0.35, DangerAt = 0.25, Ducked = false, Danger = false }
local sounds = {}
local FADE = 1.2

local function idOf(name)
	local map = name:match("^Map:(.+)$")
	if map then
		return tonumber(Maps.Get(map).Music) or 0
	end
	return tonumber(DuelConfig.Music[name]) or 0
end

local function sound(name)
	local id = idOf(name)
	if id <= 0 then
		return nil
	end
	local s = sounds[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Music" .. name:gsub(":", "_")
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
	for _, k in ipairs({ "Menu", "Battle", "Victory", "Danger" }) do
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
	local map = MatchLink.Get("MapId")
	if map and (tonumber(Maps.Get(map).Music) or 0) > 0 then
		return "Map:" .. Maps.Get(map).Id
	end
	return "Battle"
end

-- an ultimate on screen? my own fighter in danger?
local function scene(screen)
	local duck, danger = false, false
	if screen ~= "Game" then
		return duck, danger
	end
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Action") == "attack" and m:GetAttribute("Move") == "Ult" then
			duck = true
		end
		if m == me then
			local hp, max = m:GetAttribute("Health") or 1, m:GetAttribute("MaxHealth") or 1
			danger = hp > 0 and hp / max < DuelMusic.DangerAt
		end
	end
	return duck, danger and MatchLink.Get("DuelPhase") ~= "over"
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
	local duck, danger = scene(screen)
	DuelMusic.Ducked, DuelMusic.Danger = duck, danger
	local d = danger and sound("Danger")
	if d and not d.IsPlaying then
		d:Play()
	end
	local k = math.clamp((dt or 0) / FADE, 0, 1)
	for name, s in pairs(sounds) do
		local target = 0
		if name == DuelMusic.Track then
			target = DuelMusic.Volume * 0.6 * (duck and DuelMusic.Duck or 1)
		elseif name == "Danger" and danger then
			target = DuelMusic.Volume * 0.5
		end
		s.Volume += (target - s.Volume) * math.min(1, k * 4)
		if target == 0 and s.Volume < 0.01 and s.IsPlaying then
			s:Stop()
		end
	end
end

return DuelMusic

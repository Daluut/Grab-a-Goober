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
	AMBIENCE: in the arena, the stage's own background loop (Maps/<Id>.lua Ambience: wind, rain, insects, fire,
	a forge... from tools/stage_ambience.py) plays quietly under the music at the SOUND EFFECTS volume; it fades
	out on the menus and on the results screen, and crossfades when the stage changes. DuelMusic.Ambience = the
	stage whose loop is wanted (nil: none).
	DuelMusic.Step(screen, dt)   DuelMusic.Track (the wanted track's name)   DuelMusic.Volume (0..1)
	DuelMusic.Ducked, DuelMusic.Danger (bools, what the last Step decided)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Maps = require(RS.Duels:WaitForChild("Maps"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local DuelMusic = { Track = nil, Volume = 0.5, Duck = 0.35, DangerAt = 0.25, Ducked = false, Danger = false }
local sounds = {}
local FADE = 1.2

local function idOf(name)
	local map = name:match("^Map:(.+)$")
	if map then
		return tonumber(Maps.Get(map).Music) or 0
	end
	local amb = name:match("^Amb:(.+)$")
	if amb then
		return tonumber(Maps.Get(amb).Ambience) or 0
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
		s.Name = (name:match("^Amb:") and "Ambience" or "Music") .. name:gsub("^%a+:", "_")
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
		local a = m:GetAttribute("Action")
		if (a == "attack" or a == "cine") and Moves.IsUlt(m:GetAttribute("Move")) then
			duck = true
		end
		if m == me then
			local hp, max = m:GetAttribute("Health") or 1, m:GetAttribute("MaxHealth") or 1
			danger = hp > 0 and hp / max < DuelMusic.DangerAt
		end
	end
	return duck or Cutscene.Ducked(os.clock()), danger and MatchLink.Get("DuelPhase") ~= "over"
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
	-- the stage's ambience: only in the arena, never over the results
	local map = screen == "Game" and MatchLink.Get("DuelPhase") ~= "over" and MatchLink.Get("MapId") or nil
	local amb = map and (tonumber(Maps.Get(map).Ambience) or 0) > 0 and ("Amb:" .. Maps.Get(map).Id) or nil
	if amb ~= DuelMusic.Ambience then
		DuelMusic.Ambience = amb
		local a = amb and sound(amb)
		if a then
			a.TimePosition = 0
			a:Play()
		end
	end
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
		elseif name == DuelMusic.Ambience then
			target = UISound.Volume * 0.45 * (duck and 0.5 or 1)
		end
		s.Volume += (target - s.Volume) * math.min(1, k * 4)
		if target == 0 and s.Volume < 0.01 and s.IsPlaying then
			s:Stop()
		elseif target > 0 and s.Looped and not s.IsPlaying then
			s:Play() -- (turned off in SETTINGS it was stopped; turned up again, it starts again)
		end
	end
end

return DuelMusic

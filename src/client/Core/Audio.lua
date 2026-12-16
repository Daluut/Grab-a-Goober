--[[
	AUDIO  (ModuleScript: StarterPlayerScripts.Core.Audio)
	UI + game sounds. Ids live in Config.Sounds (0 = silent until real audio is chosen).
	Volumes follow the player's Settings (Music / SFX).
]]
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Config = require(RS:WaitForChild("Config"))

local Audio = { Music = 0.6, SFX = 0.8 }
local cache, last = {}, {}
local music, musicName

local function sound(name)
	local id = Config.Sounds[name]
	if not id or id == 0 then
		return nil
	end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s.Parent = SoundService
		cache[name] = s
	end
	return s
end

function Audio.Play(name, volume, pitch)
	local t = os.clock()
	if last[name] and t - last[name] < 0.05 then
		return
	end
	last[name] = t
	local s = sound(name)
	if s then
		s.Volume = (volume or 0.5) * Audio.SFX * (Config.SoundVolume or 1)
		s.PlaybackSpeed = pitch or 1
		SoundService:PlayLocalSound(s)
	end
end

function Audio.CurrentMusic()
	return musicName
end

function Audio.PlayMusic(name)
	if musicName == name then
		return
	end
	musicName = name
	if music then
		music:Stop()
		music = nil
	end
	local s = sound(name)
	if s then
		s.Looped = true
		s.Volume = 0.35 * Audio.Music
		s:Play()
		music = s
	end
end

function Audio.Apply(settings)
	if type(settings) ~= "table" then
		return
	end
	Audio.Music = tonumber(settings.Music) or Audio.Music
	Audio.SFX = tonumber(settings.SFX) or Audio.SFX
	if music then
		music.Volume = 0.35 * Audio.Music
	end
end

return Audio

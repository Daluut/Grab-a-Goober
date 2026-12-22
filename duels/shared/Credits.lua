--[[
	CREDITS  (ReplicatedStorage.Duels.Credits)   the end-credits reel, as data (Menu.lua's CREDITS screen rolls it)
	Each entry is one block of the reel, top to bottom:
	  { Title = "...", Sub = "..." }          the big title card
	  { Line = "...", Color = "Gold" }        one centred line (Color: a UIKit colour name; default Paper)
	  { Role = "...", Names = { ... } }       a job and who did it
	  { Section = "..." }                     a heading with rules either side
	  { Cast = true }                         the roster: every fighter and their title (from DuelConfig.Roster)
	  { Stages = true }                       every fight stage (from Maps.List)
	  { Gap = n }                             n empty rows
	Only real contributors are named: the game's creator and the AI that helped build it.
]]
return {
	{ Title = "PIXEL CLASH", Sub = "THE MOONLIT SHRINE TOURNAMENT" },
	{ Gap = 1 },
	{ Line = "A FRETFLAMINGKAI PRODUCTION", Color = "Gold" },
	{ Gap = 2 },
	{ Role = "CREATED AND DIRECTED BY", Names = { "fretflamingkai" } },
	{ Role = "EXECUTIVE PRODUCER", Names = { "fretflamingkai" } },
	{ Role = "GAME DESIGN", Names = { "fretflamingkai" } },
	{ Role = "CHARACTER DESIGN AND FIGHTER ART", Names = { "fretflamingkai" } },
	{ Role = "STAGE PAINTINGS", Names = { "fretflamingkai" } },
	{ Role = "WORLD AND STORY", Names = { "fretflamingkai" } },
	{ Gap = 1 },
	{ Section = "ENGINEERING" },
	{ Role = "LEAD PROGRAMMING", Names = { "fretflamingkai", "Claude (AI pair programmer)" } },
	{ Role = "COMBAT SYSTEMS AND NETCODE", Names = { "Claude" } },
	{ Role = "PIXEL PIPELINE AND TOOLS", Names = { "Claude" } },
	{ Role = "INTERFACE AND MENUS", Names = { "fretflamingkai", "Claude" } },
	{ Gap = 1 },
	{ Section = "AUDIO" },
	{ Role = "MUSIC AND SOUND", Names = { "Original chiptune, composed in-house" } },
	{ Gap = 1 },
	{ Section = "STARRING" },
	{ Cast = true },
	{ Gap = 1 },
	{ Section = "THE STAGES" },
	{ Stages = true },
	{ Gap = 1 },
	{ Section = "QUALITY ASSURANCE" },
	{ Role = "SPARRING PARTNER", Names = { "The CPU, at every level", "(it never once complained)" } },
	{ Gap = 1 },
	{ Section = "SPECIAL THANKS" },
	{ Line = "Everyone who stepped onto the platform" },
	{ Line = "Everyone who reported a bug" },
	{ Line = "And you, for playing", Color = "Gold" },
	{ Gap = 2 },
	{ Line = "No bears were harmed", Color = "Dim" },
	{ Line = "in the making of this game.", Color = "Dim" },
	{ Line = "KODI checked.", Color = "Dim" },
	{ Gap = 1 },
	{ Line = "Every character, stage and name", Color = "Dim" },
	{ Line = "in this game is original.", Color = "Dim" },
	{ Line = "MADE WITH ROBLOX STUDIO", Color = "Cyan" },
	{ Gap = 3 },
}

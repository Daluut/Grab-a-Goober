--[[
	ANALYTICS  (ServerScriptService.Duels.Analytics)   what players do, counted on Roblox's own dashboard
	(Creator Hub > your experience > Analytics > Funnels and Custom). Counts and times only: no names, no chat, no
	ids, nothing about the person. Studio sends nothing.

	What is sent (Roblox: AnalyticsService LogOnboardingFunnelStepEvent and LogCustomEvent, three breakdowns at most):
	  Onboarding funnel   a new player joined, then each tutorial step, then the tutorial done
	  TutorialSkipped     the player skipped it                                              by step
	  ModeChosen          a queue, VS CPU, Arcade, Training, a private match                 by mode
	  QueueSeconds        how long a queue took (value = seconds)                            by mode, Found | Left
	  MatchSeconds        a finished match (value = seconds): count it for pick rates,       by mode, fighter,
	                      filter Won for win rates                                              Won | Lost | Draw
	  MatchLeft           somebody left a match early                                        by mode, reason
	  SeasonTier          a battle pass tier reached (value = the tier)                      by Free | Premium

	Analytics.Onboard(player, step, name)    Analytics.Event(player, name, value, a, b, c)
	Analytics.Sink = fn(player, kind, name, value, fields)   what sends (replaced in the tests)
	Never more than the server's share of Roblox's limit (120 a minute + 20 a player): the rest is dropped.
]]
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Analytics = { PerMinute = 40, PerPlayer = 15 }
local since, sent = 0, 0

function Analytics.Sink(player, kind, name, value, fields)
	if RunService:IsStudio() then
		return
	end
	if kind == "Onboarding" then
		AnalyticsService:LogOnboardingFunnelStepEvent(player, value, name)
	else
		AnalyticsService:LogCustomEvent(player, name, value, fields)
	end
end

local function send(player, kind, name, value, fields)
	if os.clock() - since >= 60 then
		since, sent = os.clock(), 0
	end
	if sent >= Analytics.PerMinute + Analytics.PerPlayer * #Players:GetPlayers() then
		return
	end
	sent += 1
	pcall(Analytics.Sink, player, kind, name, value, fields) -- (counting never breaks the game)
end

function Analytics.Onboard(player, step, name)
	send(player, "Onboarding", name, step)
end

function Analytics.Event(player, name, value, ...)
	local fields = {}
	for i, v in ipairs({ ... }) do
		fields[Enum.AnalyticsCustomFieldKeys["CustomField0" .. i].Name] = tostring(v)
	end
	send(player, "Custom", name, tonumber(value) or 1, fields)
end

return Analytics

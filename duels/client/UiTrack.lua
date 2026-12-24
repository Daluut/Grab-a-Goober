--[[
	UI TRACK  (StarterPlayerScripts.Duels.UiTrack)   what the screens tell the server's counting (Duels.Track)
	Only things a screen knows: it was opened, a card was looked at, a button was pressed, how smooth the game runs.
	Everything is totalled here and sent in one small message, Net "Ui": steps within a second, the rest at most every
	AnalyticsConfig.ButtonsEvery seconds. No name, text or id is ever in it, and the server checks every word against its
	lists. Nothing in the game waits for this or changes because of it, and a fault in here is swallowed.

	UiTrack.Init(playerGui, net)   before the screens are built: every button made after it is counted by its own name
	    (its number taken off: "Card12" is "Card"). Left out: the touch buttons of the fight and the admin panel.
	UiTrack.Step(flow, step, detail, more)   one step of a funnel or flow (AnalyticsConfig: the Client ones)
	UiTrack.Run(now, menu)   every frame
	UiTrack.Name(button) -> the word it is counted as, or nil
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Duels"):WaitForChild("AnalyticsConfig"))

local UiTrack = { Gap = 0.8, Sample = 10 }
local net
local steps, buttons, views, times, errors = {}, {}, {}, {}, {}
local screen, screenAt = nil, 0
local stepAt, countAt = 0, 0
local perfAt, frames, framesAt = nil, 0, nil
local perf
local home, told, seenErrors = false, false, 0
local hooked = {}

local OUT = { DuelAdmin = true, SpriteViewer = true, DuelTouch = true, Touch = true, TouchEditor = true }

function UiTrack.Name(b)
	local p = b.Parent
	while p do
		if OUT[p.Name] then
			return nil
		end
		p = p.Parent
	end
	local name = b.Name:gsub("%d+$", "")
	return name ~= "" and name or "Other"
end

function UiTrack.Step(flow, step, detail, more)
	if net and #steps < 24 then
		table.insert(steps, { flow, step, detail, more })
	end
end

local function hook(b)
	if hooked[b] or not b:IsA("GuiButton") then
		return
	end
	hooked[b] = b.Activated:Connect(function()
		local name = screen and UiTrack.Name(b)
		if name then
			local key = screen .. "/" .. name
			buttons[key] = (buttons[key] or 0) + 1
		end
	end)
	b.Destroying:Connect(function()
		hooked[b] = nil
	end)
end

local TYPES = { { "attempt to index nil", "NilIndex" }, { "attempt to index", "NilIndex" }, { "attempt to call", "NilCall" }, { "arithmetic", "Arithmetic" }, { "attempt to compare", "Compare" }, { "nvalid argument", "BadArgument" }, { "yield", "Yield" }, { "asset", "Asset" } }
function UiTrack.Error(message, from)
	if seenErrors >= Config.MaxErrors then
		return
	end
	seenErrors += 1
	local kind = "Other"
	for _, t in ipairs(TYPES) do
		if kind == "Other" and tostring(message):find(t[1], 1, true) then
			kind = t[2]
		end
	end
	table.insert(errors, { from and from.Name or "Other", kind }) -- (never the message: it could hold a name)
end

function UiTrack.Device()
	local UIS = game:GetService("UserInputService")
	local Kit = require(script.Parent:WaitForChild("UIKit"))
	local cam = workspace.CurrentCamera
	local size = cam and cam.ViewportSize or Vector2.new(0, 0)
	local ten = false
	pcall(function()
		ten = game:GetService("GuiService"):IsTenFootInterface()
	end)
	local device = ten and "Console" or Kit.TouchOnly() and (math.min(size.X, size.Y) < 600 and "Phone" or "Tablet") or "Desktop"
	local pad = ten or (UIS.GamepadEnabled and not UIS.KeyboardEnabled)
	return { device, pad and "Gamepad" or Kit.TouchOnly() and "Touch" or "Keyboard", math.floor(size.Y) }
end

local function leave(now)
	if screen then
		times[screen] = (times[screen] or 0) + (now - screenAt)
	end
	screenAt = now
end

local function run(now, menu)
	if menu.Current ~= screen and table.find(Config.Screens, menu.Current) then
		leave(now)
		screen = menu.Current
		views[screen] = (views[screen] or 0) + 1
	end
	if screen == "Main" and not home and not menu.Covered() then
		home = true
		UiTrack.Step("Onboarding", "HomeShown")
		UiTrack.Step("Session", "HomeShown")
	end
	-- the frame rate over ten seconds, now and then
	perfAt = perfAt or now + 30
	if now >= perfAt then
		framesAt = framesAt or now
		frames += 1
		if now - framesAt >= UiTrack.Sample then
			local ping = 0
			pcall(function()
				ping = Players.LocalPlayer:GetNetworkPing() * 1000
			end)
			perf = { math.floor(frames / (now - framesAt) + 0.5), math.floor(ping + 0.5) }
			perfAt, frames, framesAt = now + Config.PerformanceEvery, 0, nil
		end
	end
	local t
	if not told then
		told = true
		t = { D = UiTrack.Device() }
	end
	if #steps > 0 and now - stepAt >= UiTrack.Gap then
		stepAt = now
		t = t or {}
		t.F = {}
		for _ = 1, math.min(#steps, 12) do
			table.insert(t.F, table.remove(steps, 1))
		end
	end
	countAt = countAt == 0 and now or countAt
	if now - countAt >= Config.ButtonsEvery then
		countAt = now
		leave(now)
		t = t or {}
		t.B, t.S, t.T, t.P = next(buttons) and buttons or nil, next(views) and views or nil, next(times) and times or nil, perf
		t.E = #errors > 0 and errors or nil
		buttons, views, times, errors, perf = {}, {}, {}, {}, nil
	end
	if t and next(t) then
		net:FireServer("Ui", t)
	end
end

local broken = false
function UiTrack.Run(now, menu)
	if net and not broken then
		local ok, why = pcall(run, now, menu)
		if not ok then
			broken = true -- (once is enough: the game goes on without it)
			warn("[Duels] screen counting stopped: " .. tostring(why))
		end
	end
end

function UiTrack.Init(playerGui, remote)
	net = remote
	pcall(function()
		for _, d in ipairs(playerGui:GetDescendants()) do
			hook(d)
		end
		playerGui.DescendantAdded:Connect(hook)
	end)
	pcall(function()
		game:GetService("ScriptContext").Error:Connect(function(message, _, from)
			UiTrack.Error(message, from)
		end)
	end)
end

return UiTrack

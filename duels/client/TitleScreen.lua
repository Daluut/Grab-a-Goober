--[[
	TITLE SCREEN  (StarterPlayerScripts.Duels.TitleScreen)   the first thing anyone sees
	(after the loading screen: LoadGate.) The stage comes up out of the dark, the PIXEL CLASH logo slams in with dust, a
	gold shine crosses it, four fighters flash past as silhouettes, then PRESS ANY KEY (Scenes.Title, 2.5 s). Everyone who
	has seen it once gets the short one (Scenes.TitleShort: the logo, 1 s): the game remembers it with the settings
	(SeenTitle). A key does nothing for the first half second, then goes straight on, at any time.
	With MENU MOTION: STILL it opens on its last picture.

	TitleScreen.Play(playerGui, done) -> bool     done() runs as it closes (the wipe into the menu)
	TitleScreen.Press() -> bool                   any key, click or tap; true while the title takes it
	TitleScreen.Seen(yes)                         from the saved settings: seen before, so the short one
	TitleScreen.Playing, TitleScreen.WasSeen
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Logo = require(script.Parent:WaitForChild("Logo"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local Scenes = require(script.Parent:WaitForChild("Scenes"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local TitleScreen = { Playing = false, WasSeen = false }
local C = Kit.C
local PRESS_AFTER = 0.5 -- seconds before a key is taken
local ui, conn, after = nil, nil, nil

local function use(name, now)
	local first = ui.Scene
	if first then
		first.Root:Destroy()
	end
	ui.Def = Scenes[name]
	ui.Scene = Cutscene.Build(ui.Gui, ui.Def, 10)
	local cast = {}
	for i = 1, 4 do -- four different fighters
		local r = DuelConfig.Roster[(ui.Pick + i * 5 - 1) % #DuelConfig.Roster + 1]
		cast[i] = { Id = (ui.Pick + i * 5 - 1) % #DuelConfig.Roster + 1, Accent = r.Accent }
	end
	Cutscene.Bind(ui.Scene, { Cast = cast })
	ui.T0 = now
end

local function close()
	TitleScreen.Playing = false
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if ui then
		ui.Gui:Destroy()
		ui = nil
	end
	local f = after
	after = nil
	if f then
		f()
	end
end

function TitleScreen.Step(now)
	if not ui then
		return
	end
	local t = now - ui.T0
	Cutscene.At(ui.Scene, t)
	-- the logo: from far too big down onto the screen, then the gold shine
	local k = math.clamp((t - ui.Def.Logo) / 0.2, 0, 1)
	ui.Logo.Visible = t >= ui.Def.Logo
	local s = Kit.ReduceMotion and 1 or 2.6 - 1.6 * k * k * k
	ui.Logo.Size = UDim2.fromScale(0.62 * s, 0.42 * s)
	Logo.Step(ui.Logo, math.max(0, t - ui.Def.Logo - 0.35))
	ui.Press.Visible = t >= ui.Def.Press and (Kit.StillMenus or math.floor((t - ui.Def.Press) * 1.6) % 2 == 0)
	Kit.MenuShake = t < ui.Def.Press + 0.5 and Cutscene.Shake(now) or nil
end

function TitleScreen.Play(playerGui, done)
	if TitleScreen.Playing or not playerGui then
		return false
	end
	TitleScreen.Playing = true
	after = done
	ui = { Pick = math.random(#DuelConfig.Roster) }
	ui.Gui = Kit.make("ScreenGui", { Name = "DuelTitle", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 55 }, playerGui)
	Kit.Whole(ui.Gui, true)
	ui.Logo = Logo.Build(ui.Gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.62, 0.42), Visible = false, ZIndex = 16 }, { ZIndex = 16, Center = true })
	ui.Press = Kit.text(ui.Gui, { Name = "Press", Text = Kit.TouchOnly() and "TAP TO START" or "PRESS ANY KEY", Visible = false, TextColor3 = C.Paper, ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82), Size = UDim2.fromScale(0.6, 0.045) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, ui.Press)
	local now = os.clock()
	use(TitleScreen.WasSeen and "TitleShort" or "Title", now)
	if Kit.StillMenus then
		ui.T0 = now - ui.Def.Press
	end
	conn = RunService.RenderStepped:Connect(function()
		TitleScreen.Step(os.clock())
	end)
	TitleScreen.Step(now)
	return true
end

function TitleScreen.Seen(yes)
	TitleScreen.WasSeen = yes == true
	-- the settings came in just after it began: only a dark screen has shown yet, so change to the short one
	if ui and yes and ui.Def == Scenes.Title and os.clock() - ui.T0 < 1 then
		use("TitleShort", os.clock())
	end
end

function TitleScreen.Press()
	if not TitleScreen.Playing then
		return false
	end
	if os.clock() - ui.T0 >= PRESS_AFTER then
		UISound.Play("Confirm")
		close()
	end
	return true
end

function TitleScreen.Close() -- (a match is starting: no wipe, no menu)
	after = nil
	if TitleScreen.Playing then
		close()
	end
end

function TitleScreen.T0()
	return ui and ui.T0
end

return TitleScreen

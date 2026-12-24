--[[
	SETTINGS SCREEN  (StarterPlayerScripts.Duels.SettingsScreen)   SettingsController + KeybindController UI
	Three tabs:
	  AUDIO     menu-sound and music volume (OFF / LOW / MID / HIGH)
	  ACCESS    reduce flashes, block hold / toggle, large text, colour-safe player colours (P1 / P2 tags),
	            effects full / lite (fewer particles for older phones),
	            and ONE-HANDED KEYS (every action under the left hand; RESET DEFAULTS in CONTROLS undoes it)
	  CONTROLS  every action with its keyboard key and gamepad button. Click a key: the row says PRESS A KEY;
	            the next key becomes that action's key. A key another action already uses is NOT taken
	            silently: the row names the clash and offers SWAP (the two actions trade keys) or CANCEL.
	            RESET DEFAULTS puts every key back. Esc while waiting cancels the change.
	Every change is sent to the server (Net "SaveSettings") so it is there next time you play; saved settings
	arriving on join (Net "Settings") are applied by SettingsScreen.Apply.

	SettingsScreen.Build(router, stage, net) -> screen object (OnShow(tab), OnKey(key))
	SettingsScreen.Apply(t)   SettingsScreen.Snapshot() -> the table that is saved
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))

local SettingsScreen = { Music = 0.5 }
local C = Kit.C
local CTRL = DuelConfig.Controls
local LEVELS = { { "OFF", 0 }, { "LOW", 0.3 }, { "MID", 0.55 }, { "HIGH", 0.8 } }
local net, refresh

local function nearest(v)
	local best, bi = math.huge, 1
	for i, l in ipairs(LEVELS) do
		if math.abs(l[2] - v) < best then
			best, bi = math.abs(l[2] - v), i
		end
	end
	return bi
end

-- the audio sliders: saved key, label
local VOLUMES = { { "Music", "MUSIC" }, { "Sfx", "FIGHT SOUNDS" }, { "Voice", "ANNOUNCER" }, { "Ui", "MENU SOUNDS" } }
local function volumeOf(key)
	if key == "Music" then
		return SettingsScreen.Music
	elseif key == "Sfx" then
		return UISound.Volume
	end
	return UISound.Volumes[key]
end
local function setVolume(key, v)
	if key == "Music" then
		SettingsScreen.Music = v
	elseif key == "Sfx" then
		UISound.Volume = v
	else
		UISound.Volumes[key] = v
	end
end

function SettingsScreen.Snapshot()
	local b = Input.Binds()
	return { Keys = b.Keys, KeysVersion = CTRL.KeysVersion, Pad = b.Pad, Sfx = UISound.Volume, Music = SettingsScreen.Music, Ui = UISound.Volumes.Ui, Voice = UISound.Volumes.Voice, ReduceMotion = Kit.ReduceMotion,
		ReduceFlash = Kit.ReduceFlash, BlockToggle = Input.BlockToggle, LargeText = Kit.LargeText, SafeColors = Kit.SafeColors, StillMenus = Kit.StillMenus,
		Shake = Kit.ShakeScale, Quality = Quality.Choice, Touch = TouchControls.Snapshot(),
		Favs = SettingsScreen.FavList() }
end

-- FAVOURITE fighters (the star in CHARACTERS), saved with the settings
SettingsScreen.Favs = {}
function SettingsScreen.FavList()
	local out = {}
	for n in pairs(SettingsScreen.Favs) do
		table.insert(out, n)
	end
	table.sort(out)
	return out
end
function SettingsScreen.IsFav(n)
	return SettingsScreen.Favs[n] == true
end
function SettingsScreen.ToggleFav(n)
	SettingsScreen.Favs[n] = not SettingsScreen.Favs[n] or nil
	if net then
		net:FireServer("SaveSettings", SettingsScreen.Snapshot())
	end
	return SettingsScreen.Favs[n] == true
end

-- the ACCESS switches: saved key, label, off text, on text, read, write
local function setLargeText(on)
	Kit.LargeText = on
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
	if pg then
		Kit.applyText(pg)
	end
end
-- SCREEN SHAKE: how much of it (OFF also stills the big camera moves)
local SHAKES = { { "OFF", 0 }, { "LOW", 0.35 }, { "MID", 0.7 }, { "FULL", 1 } }
local function setShake(v)
	Kit.ShakeScale = v
	Kit.ReduceMotion = v <= 0
end
local function shakeAt()
	local at = 1
	for i, l in ipairs(SHAKES) do
		if math.abs(l[2] - (Kit.ReduceMotion and 0 or Kit.ShakeScale)) < math.abs(SHAKES[at][2] - (Kit.ReduceMotion and 0 or Kit.ShakeScale)) then
			at = i
		end
	end
	return at
end
-- the TOUCH switches, the same shape as ACCESS
local TOUCH = {
	{ "Arrows", "MOVE WITH", "JOYSTICK", "BUTTONS", function() return TouchControls.Arrows end, TouchControls.SetArrows },
	{ "Simple", "SIMPLE MODE", "OFF", "ON", function() return Input.Simple end, function(v) Input.Simple = v end },
	{ "Haptics", "VIBRATION", "OFF", "ON", function() return TouchControls.Haptics end, function(v)
		TouchControls.Haptics = v
		TouchControls.Buzz("UIClick")
	end },
}
local SAYS = {
	Music = "The songs of the menus and the stages", Sfx = "Hits, blocks and abilities", Voice = "The announcer's calls in a fight", Ui = "Clicks and chimes in the menus", Shake = "How much the camera shakes on big hits",
	ReduceFlash = "Softer flashes on ultimates and K.O.s", BlockToggle = "Hold the button, or press it once", LargeText = "Bigger letters in the menus", SafeColors = "Team colours that are easy to tell apart",
	StillMenus = "Stops moving backdrops and slides", OneHanded = "All the keys on the left side of the keyboard", Quality = "Fewer effects run faster on slow devices",
	Arrows = "How you walk on a touch screen", Simple = "Hold LIGHT for a full combo", Haptics = "A short buzz when you hit", Edit = "Move and resize the buttons of the fight",
}
local ACCESS = {
	{ "ReduceFlash", "REDUCE FLASHES", "OFF", "ON", function() return Kit.ReduceFlash end, function(v) Kit.ReduceFlash = v end },
	{ "BlockToggle", "BLOCK", "HOLD", "TOGGLE", function() return Input.BlockToggle end, function(v) Input.SetBlockToggle(v) end },
	{ "LargeText", "LARGE TEXT", "OFF", "ON", function() return Kit.LargeText end, setLargeText },
	{ "SafeColors", "PLAYER COLOURS", "STANDARD", "COLOUR-SAFE", function() return Kit.SafeColors end, function(v) Kit.SafeColors = v end },
	-- MENU MOTION: STILL turns the menus' movement off (camera drift, parallax, auras, petals in the
	-- menus, sliding and bouncing); every screen is shown settled
	{ "StillMenus", "MENU MOTION", "FULL", "STILL", function() return Kit.StillMenus end, function(v) Kit.StillMenus = v end },
}
SettingsScreen.Access = ACCESS

local function save()
	UiTrack.Step("Settings", "Changed")
	if net then
		net:FireServer("SaveSettings", SettingsScreen.Snapshot())
	end
end

function SettingsScreen.Apply(t)
	if type(t) ~= "table" then
		return
	end
	Input.LoadBinds(t)
	if type(t.Sfx) == "number" then
		UISound.Volume = math.clamp(t.Sfx, 0, 1)
	end
	-- interface and announcer volumes are newer: a saved record without them keeps its old single level
	for _, g in ipairs({ "Ui", "Voice" }) do
		local v = type(t[g]) == "number" and t[g] or (type(t.Sfx) == "number" and t.Sfx or nil)
		if v then
			UISound.Volumes[g] = math.clamp(v, 0, 1)
		end
	end
	if type(t.Music) == "number" then
		SettingsScreen.Music = math.clamp(t.Music, 0, 1)
	end
	if type(t.ReduceMotion) == "boolean" then -- (older saves: shake on or off)
		Kit.ReduceMotion = t.ReduceMotion
	end
	if type(t.Shake) == "number" then
		setShake(math.clamp(t.Shake, 0, 1))
	end
	Quality.Set(type(t.Quality) == "string" and t.Quality or (t.LiteFx == true and "Low" or Quality.Choice))
	TouchControls.Load(t.Touch)
	if type(t.Favs) == "table" then
		SettingsScreen.Favs = {}
		for _, n in ipairs(t.Favs) do
			if type(n) == "number" then
				SettingsScreen.Favs[n] = true
			end
		end
	end
	for _, a in ipairs(ACCESS) do
		if type(t[a[1]]) == "boolean" and t[a[1]] ~= a[5]() then
			a[6](t[a[1]])
		end
	end
	if refresh then
		refresh()
	end
end

local function button(parent, name, text, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = color or C.Plum }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 2 }, b)
	Kit.text(b, { Name = "Label", Text = text, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	local base = b.BackgroundColor3
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = DuelConfig.UiPlumLight
		UISound.Play("Hover")
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = b:GetAttribute("Base") or base
	end)
	return b
end

function SettingsScreen.Build(router, stage, remote)
	net = remote
	local self = { Tab = "audio", Waiting = nil, Clash = nil }
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.84) })
	Kit.header(box, { Title = "SETTINGS", Icon = "Gear", Aspect = (0.6 * 16) / (0.84 * 9) })
	local tabs = {}
	for i, t in ipairs({ { "audio", "AUDIO" }, { "access", "ACCESS" }, { "controls", "CONTROLS" }, { "touch", "TOUCH" } }) do
		local b = button(box, "Tab_" .. t[2], t[2], { Position = UDim2.fromScale(0.05 + (i - 1) * 0.2285, 0.14), Size = UDim2.fromScale(0.2145, 0.06) })
		b.Activated:Connect(function()
			UISound.Play("Select")
			UiTrack.Step("Settings", "TabOpened", t[1])
			self:SetTab(t[1])
		end)
		tabs[t[1]] = b
	end
	-- AUDIO
	local audio = Kit.make("Frame", { Name = "Audio", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.235), Size = UDim2.fromScale(0.9, 0.64) }, box)
	local volButtons = {}
	local function stripe(parent, i, y)
		Kit.make("Frame", { Name = "Stripe" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = i % 2 == 1 and 0.55 or 0.8, Position = UDim2.fromScale(-0.01, y - 0.01), Size = UDim2.fromScale(1.02, 0.115) }, parent)
	end
	-- a short line under each row's name (big screens)
	local function says(parent, id)
		Kit.prose(parent, { Name = "Says_" .. id, Text = SAYS[id] or "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0), Size = UDim2.fromScale(0.5, 0.04) })
	end
	local meters = {}
	for i, v in ipairs(VOLUMES) do
		stripe(audio, i, 0.02 + (i - 1) * 0.108)
		local m = {}
		for k = 1, #LEVELS - 1 do
			m[k] = Kit.make("Frame", { Name = "Level" .. ((i - 1) * (#LEVELS - 1) + k), BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.43 + (k - 1) * 0.055, 0.048 + (i - 1) * 0.108), Size = UDim2.fromScale(0.045, 0.016) }, audio)
		end
		meters[v[1]] = m
		Kit.text(audio, { Name = v[1] .. "Key", Text = v[2], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + (i - 1) * 0.108), Size = UDim2.fromScale(0.4, 0.05) })
		local b = button(audio, "Btn_" .. v[1], "", { Position = UDim2.fromScale(0.66, 0.02 + (i - 1) * 0.108), Size = UDim2.fromScale(0.32, 0.085) })
		b.Activated:Connect(function()
			local nxt = LEVELS[nearest(volumeOf(v[1])) % #LEVELS + 1][2]
			setVolume(v[1], nxt)
			UISound.Play("Select")
			refresh()
			save()
		end)
		volButtons[v[1]] = b
		says(audio, v[1])
	end
	-- SCREEN SHAKE: from full to off, for players who find it uncomfortable
	stripe(audio, #VOLUMES + 1, 0.02 + #VOLUMES * 0.125)
	Kit.text(audio, { Name = "ShakeKey", Text = "SCREEN SHAKE", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + #VOLUMES * 0.125), Size = UDim2.fromScale(0.4, 0.05) })
	local shakeB = button(audio, "Btn_Shake", "", { Position = UDim2.fromScale(0.66, 0.02 + #VOLUMES * 0.125), Size = UDim2.fromScale(0.32, 0.085) })
	shakeB.Activated:Connect(function()
		setShake(SHAKES[shakeAt() % #SHAKES + 1][2])
		UISound.Play("Select")
		refresh()
		save()
	end)
	volButtons.Shake = shakeB
	says(audio, "Shake")
	-- sound files that are not uploaded yet stay silent: say so instead of pretending
	local missing = {}
	for k, v in pairs(DuelConfig.Music) do
		if (tonumber(v) or 0) <= 0 then
			table.insert(missing, k)
		end
	end
	local sfxMissing = 0
	for _, v in pairs(DuelConfig.Sfx) do
		if (tonumber(v) or 0) <= 0 then
			sfxMissing += 1
		end
	end
	-- (for the owner: players do not see it)
	if #missing > 0 or sfxMissing > 0 then
		-- (a sound without an id has another one played for it: DuelConfig.SfxStandIn; a music track has not)
		local note = Kit.text(audio, { Name = "AudioNote", Text = "NOT UPLOADED YET: " .. (#missing > 0 and (#missing .. " MUSIC TRACKS (SILENT)") or "") .. (#missing > 0 and sfxMissing > 0 and ", " or "") .. (sfxMissing > 0 and (sfxMissing .. " SOUNDS (SIMILAR ONES PLAY FOR NOW)") or "") .. ".", TextColor3 = C.Dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.79), Size = UDim2.fromScale(0.97, 0.1) })
		local me = game:GetService("Players").LocalPlayer
		local function owner()
			note.Visible = me:GetAttribute("Admin") == true
		end
		me:GetAttributeChangedSignal("Admin"):Connect(owner)
		owner()
	end
	-- ACCESS
	local access = Kit.make("Frame", { Name = "Access", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.05, 0.235), Size = UDim2.fromScale(0.9, 0.64) }, box)
	local accessButtons = {}
	for i, a in ipairs(ACCESS) do
		stripe(access, i, 0.02 + (i - 1) * 0.108)
		Kit.text(access, { Name = a[1] .. "Key", Text = a[2], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + (i - 1) * 0.108), Size = UDim2.fromScale(0.5, 0.05) })
		local b = button(access, "Btn_" .. a[1], "", { Position = UDim2.fromScale(0.66, 0.02 + (i - 1) * 0.108), Size = UDim2.fromScale(0.32, 0.085) })
		b.Activated:Connect(function()
			a[6](not a[5]())
			UISound.Play("Select")
			refresh()
			save()
		end)
		accessButtons[a[1]] = b
		says(access, a[1])
	end
	-- GRAPHICS: auto, low, high (Quality.lua)
	stripe(access, #ACCESS + 2, 0.02 + (#ACCESS + 1) * 0.108)
	Kit.text(access, { Name = "QualityKey", Text = "GRAPHICS", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + (#ACCESS + 1) * 0.108), Size = UDim2.fromScale(0.5, 0.05) })
	local qualityB = button(access, "Btn_Quality", "", { Position = UDim2.fromScale(0.66, 0.02 + (#ACCESS + 1) * 0.108), Size = UDim2.fromScale(0.32, 0.085) })
	qualityB.Activated:Connect(function()
		Quality.Set(Quality.Order[(table.find(Quality.Order, Quality.Choice) or 1) % #Quality.Order + 1])
		UISound.Play("Select")
		refresh()
		save()
	end)
	stripe(access, #ACCESS + 1, 0.02 + #ACCESS * 0.108)
	Kit.text(access, { Name = "OneHandedKey", Text = "ONE-HANDED KEYS", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + #ACCESS * 0.108), Size = UDim2.fromScale(0.5, 0.05) })
	button(access, "Btn_OneHanded", "USE", { Position = UDim2.fromScale(0.66, 0.02 + #ACCESS * 0.108), Size = UDim2.fromScale(0.32, 0.085) }, C.Plum).Activated:Connect(function()
		Input.LoadBinds({ Keys = CTRL.OneHanded, Pad = Input.Binds().Pad })
		UISound.Play("Confirm")
		refresh()
		save()
	end)
	Kit.text(access, { Name = "OneHandedNote", Text = "MOVE A D   JUMP SPACE   LIGHT F   HEAVY R   BLOCK LSHIFT   GRAB C   DASH LCTRL   ABILITIES Q E   ULT G. RESET DEFAULTS IN CONTROLS PUTS THE STANDARD KEYS BACK.", TextColor3 = C.Dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.13 + (#ACCESS + 1) * 0.108), Size = UDim2.fromScale(0.97, 0.12) })
	says(access, "OneHanded")
	says(access, "Quality")
	-- TOUCH: the phone's own choices, and the button editor
	local touch = Kit.make("Frame", { Name = "TouchTab", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.05, 0.235), Size = UDim2.fromScale(0.9, 0.64) }, box)
	local touchButtons = {}
	for i, a in ipairs(TOUCH) do
		stripe(touch, i, 0.02 + (i - 1) * 0.108)
		Kit.text(touch, { Name = a[1] .. "Key", Text = a[2], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + (i - 1) * 0.108), Size = UDim2.fromScale(0.5, 0.05) })
		local b = button(touch, "Btn_" .. a[1], "", { Position = UDim2.fromScale(0.66, 0.02 + (i - 1) * 0.108), Size = UDim2.fromScale(0.32, 0.085) })
		b.Activated:Connect(function()
			a[6](not a[5]())
			UISound.Play("Select")
			refresh()
			save()
		end)
		touchButtons[a[1]] = b
		says(touch, a[1])
	end
	says(touch, "Edit")
	stripe(touch, 4, 0.02 + 3 * 0.108)
	Kit.text(touch, { Name = "EditKey", Text = "FIGHT BUTTONS", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + 3 * 0.108), Size = UDim2.fromScale(0.5, 0.05) })
	button(touch, "Btn_Edit", "EDIT", { Position = UDim2.fromScale(0.66, 0.02 + 3 * 0.108), Size = UDim2.fromScale(0.32, 0.085) }, C.Plum).Activated:Connect(function()
		UISound.Play("Confirm")
		TouchControls.Edit(router.Over or stage.Parent, function(saved)
			if saved then
				save()
				UiTrack.Step("Settings", "TouchEdited")
				router.Toast("BUTTONS SAVED")
			end
		end)
	end)
	Kit.text(touch, { Name = "TouchNote", Text = "SIMPLE MODE: HOLD LIGHT FOR A FULL COMBO, AND ABILITIES TURN TO YOUR RIVAL. SWIPE UP OR DOWN ON LIGHT AND HEAVY FOR THE UP AND LOW ATTACKS. TO RUN, PUSH THE JOYSTICK TO ITS EDGE OR TAP AN ARROW BUTTON TWICE.", TextColor3 = C.Dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.49), Size = UDim2.fromScale(0.97, 0.16) })
	-- CONTROLS
	local controls = Kit.make("Frame", { Name = "Controls", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.05, 0.225), Size = UDim2.fromScale(0.9, 0.62) }, box)
	Kit.text(controls, { Name = "HeadAction", Text = "ACTION", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.3, 0.035) })
	Kit.text(controls, { Name = "HeadKey", Text = "KEYBOARD", TextColor3 = C.Dim, Position = UDim2.fromScale(0.46, 0), Size = UDim2.fromScale(0.24, 0.035) })
	Kit.text(controls, { Name = "HeadPad", Text = "GAMEPAD", TextColor3 = C.Dim, Position = UDim2.fromScale(0.74, 0), Size = UDim2.fromScale(0.24, 0.035) })
	local rows = {}
	local n = #CTRL.Order
	local rowH = 0.93 / n
	for i, a in ipairs(CTRL.Order) do
		local y = 0.05 + (i - 1) * rowH
		if i % 2 == 0 then
			Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.6, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, rowH) }, controls)
		end
		Kit.text(controls, { Name = "Name_" .. a, Text = CTRL.Names[a], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, y + rowH * 0.25), Size = UDim2.fromScale(0.42, rowH * 0.5) })
		local key = button(controls, "Key_" .. a, "", { Position = UDim2.fromScale(0.46, y + rowH * 0.08), Size = UDim2.fromScale(0.24, rowH * 0.84) }, C.Coal)
		local pad = Kit.text(controls, { Name = "Pad_" .. a, Text = "", TextColor3 = C.Cyan, Position = UDim2.fromScale(0.74, y + rowH * 0.25), Size = UDim2.fromScale(0.24, rowH * 0.5) })
		key.Activated:Connect(function()
			self:Listen(a)
		end)
		rows[a] = { Key = key, Pad = pad }
	end
	-- the clash prompt (a key already in use)
	local clash = Kit.make("Frame", { Name = "Clash", BackgroundColor3 = C.Ink, Visible = false, Position = UDim2.fromScale(0.05, 0.855), Size = UDim2.fromScale(0.9, 0.07), ZIndex = 5 }, box)
	Kit.make("UIStroke", { Color = C.Red, Thickness = 2 }, clash)
	local clashText = Kit.text(clash, { Name = "Text", Text = "", TextColor3 = C.Gold, ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0.25), Size = UDim2.fromScale(0.6, 0.5) })
	local swapB = button(clash, "Btn_SWAP", "SWAP", { ZIndex = 6, Position = UDim2.fromScale(0.64, 0.12), Size = UDim2.fromScale(0.16, 0.76) }, C.Red)
	local cancelB = button(clash, "Btn_CANCEL", "CANCEL", { ZIndex = 6, Position = UDim2.fromScale(0.82, 0.12), Size = UDim2.fromScale(0.16, 0.76) })
	for _, d in ipairs(clash:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex = 6
		end
	end
	local reset = button(box, "Btn_RESET", "RESET DEFAULTS", { Visible = false, Position = UDim2.fromScale(0.05, 0.9), Size = UDim2.fromScale(0.34, 0.07) }, C.Coal)
	local back = button(box, "Btn_BACK", "BACK", { Position = UDim2.fromScale(0.71, 0.9), Size = UDim2.fromScale(0.24, 0.07) })
	self.Hint = Kit.text(box, { Name = "Hint", Text = "", TextColor3 = C.Dim, Position = UDim2.fromScale(0.4, 0.92), Size = UDim2.fromScale(0.3, 0.035) })

	refresh = function()
		for _, v in ipairs(VOLUMES) do
			local lv = nearest(volumeOf(v[1]))
			volButtons[v[1]].Label.Text = LEVELS[lv][1]
			for k, seg in ipairs(meters[v[1]]) do
				seg.BackgroundColor3 = k < lv and C.Cyan or C.Ink
			end
		end
		volButtons.Shake.Label.Text = SHAKES[shakeAt()][1]
		for _, a in ipairs(ACCESS) do
			accessButtons[a[1]].Label.Text = a[5]() and a[4] or a[3]
			accessButtons[a[1]].Label.TextColor3 = a[5]() and C.Gold or C.Paper
		end
		qualityB.Label.Text = string.upper(Quality.Choice) .. (Quality.Choice == "Auto" and Kit.LiteFx and " (LOW)" or "")
		for _, a in ipairs(TOUCH) do
			touchButtons[a[1]].Label.Text = a[5]() and a[4] or a[3]
			touchButtons[a[1]].Label.TextColor3 = a[5]() and C.Gold or C.Paper
		end
		for a, r in pairs(rows) do
			r.Key.Label.Text = self.Waiting == a and "PRESS A KEY" or Input.LabelOf(Input.Key(a))
			r.Key.Label.TextColor3 = self.Waiting == a and C.Gold or C.Paper
			r.Pad.Text = Input.LabelOf(Input.Pad(a))
		end
		clash.Visible = self.Clash ~= nil
		if self.Clash then
			clashText.Text = string.format("%s IS USED BY %s", Input.LabelOf(self.Clash.Key), CTRL.Names[self.Clash.Other])
		end
	end
	Input.OnChanged(function()
		refresh()
	end)

	function self:SetTab(t)
		self.Tab = t
		self.Waiting, self.Clash = nil, nil
		Input.Capture(nil)
		audio.Visible = t == "audio"
		access.Visible = t == "access"
		touch.Visible = t == "touch"
		controls.Visible = t == "controls"
		reset.Visible = t == "controls"
		self.Hint.Text = t == "controls" and "CLICK A KEY TO CHANGE IT" or ""
		for name, b in pairs(tabs) do
			b.BackgroundColor3 = name == t and C.Red or C.Plum
			b:SetAttribute("Base", b.BackgroundColor3)
		end
		refresh()
	end

	function self:Listen(a)
		UISound.Play("Select")
		self.Waiting, self.Clash = a, nil
		refresh()
		Input.Capture(function(keyName)
			self:Assign(a, keyName)
		end)
	end

	-- the next key arrived (Backspace or Esc cancels; Roblox's own keys are refused)
	function self:Assign(a, keyName)
		self.Waiting = nil
		self.AssignedAt = os.clock() -- the same key press must not also reach OnKey (Esc would leave the screen)
		if keyName == "Escape" or keyName == "Backspace" then
			refresh()
			return
		end
		if CTRL.Reserved[keyName] then
			UISound.Play("Locked")
			router.Toast(Input.LabelOf(keyName) .. " IS RESERVED BY ROBLOX")
			refresh()
			return
		end
		local ok, other = Input.SetKey(a, keyName, false)
		if ok then
			UISound.Play("Confirm")
			save()
			UiTrack.Step("Settings", "KeyChanged")
		elseif other then
			UISound.Play("Locked")
			self.Clash = { Action = a, Key = keyName, Other = other }
		end
		refresh()
	end

	swapB.Activated:Connect(function()
		local c = self.Clash
		if c then
			Input.SetKey(c.Action, c.Key, true)
			self.Clash = nil
			UISound.Play("Confirm")
			save()
			refresh()
		end
	end)
	cancelB.Activated:Connect(function()
		self.Clash = nil
		UISound.Play("Back")
		refresh()
	end)
	reset.Activated:Connect(function()
		Input.ResetBinds()
		self.Clash, self.Waiting = nil, nil
		UISound.Play("Confirm")
		save()
		refresh()
	end)
	local function leave()
		Input.Capture(nil)
		self.Waiting, self.Clash = nil, nil
		UISound.Play("Back")
		if router.ReturnTo == "Game" then
			router.ReturnTo = nil
			router.Go("Game")
			router.Pause(true, true)
		else
			router.Go("Main")
		end
	end
	back.Activated:Connect(leave)

	function self:OnShow(tab)
		UiTrack.Step("Settings", "Opened")
		self:SetTab(tab == "controls" and "controls" or "audio")
	end
	function self:OnKey(k)
		if self.Waiting or os.clock() - (self.AssignedAt or -1) < 0.1 then
			return -- the capture takes this key
		end
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			leave()
		end
	end
	self:SetTab("audio")
	return self
end

return SettingsScreen

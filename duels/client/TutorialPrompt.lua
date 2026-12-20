--[[
	TUTORIAL PROMPT  (StarterPlayerScripts.Duels.TutorialPrompt)   the first-visit question on the home page
	A new player lands on the home page first; once the boot wipe is over a window asks:
	  NEW TO PIXEL CLASH?   PLAY TUTORIAL (ENTER / A)   SKIP (BACKSPACE / B)
	Shown only while the saved profile says the tutorial is not done and was never skipped (Net "Profile":
	TutorialDone, TutorialSkipped), only on the home page, at most once a session, and never while the profile
	did not load. SKIP is saved on the server (Net "TutorialSkip"), so it is never asked again; the TUTORIAL tile
	on the home page and the PLAY screen still start it any time.
	TutorialPrompt.Build(gui, router, net)   TutorialPrompt.Apply(profile)   TutorialPrompt.Step(now)
	TutorialPrompt.OnKey(keyCode) -> true when the window took the key   TutorialPrompt.Visible
	TutorialPrompt.Delay  seconds on the home page before it opens
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local TutorialPrompt = { Visible = false, Delay = 0.9, Asked = false, Data = nil }
local C = Kit.C
local ui = {}
local router, net
local since

function TutorialPrompt.Wanted()
	local d = TutorialPrompt.Data
	return type(d) == "table" and d.DataLoaded == true and d.TutorialDone ~= true and d.TutorialSkipped ~= true and not TutorialPrompt.Asked
end

local function hide()
	TutorialPrompt.Visible = false
	if ui.Veil then
		ui.Veil.Visible = false
	end
end

function TutorialPrompt.Play()
	if not TutorialPrompt.Visible then
		return
	end
	UISound.Play("Confirm")
	hide()
	router.StartTutorial()
end

function TutorialPrompt.Skip()
	if not TutorialPrompt.Visible then
		return
	end
	UISound.Play("Back")
	hide()
	net:FireServer("TutorialSkip")
	router.Toast("THE TUTORIAL IS ALWAYS ON THE HOME PAGE", 3)
end

function TutorialPrompt.Show()
	TutorialPrompt.Asked = true
	TutorialPrompt.Visible = true
	ui.Veil.Visible = true
	UISound.Play("Select")
	Kit.enter(ui.Box)
end

function TutorialPrompt.Apply(t)
	if type(t) == "table" then
		TutorialPrompt.Data = t
		if TutorialPrompt.Visible and (t.TutorialDone or t.TutorialSkipped) then
			hide()
		end
	end
end

-- called every frame by the menu: opens once the home page has been on screen for Delay seconds
function TutorialPrompt.Step(now, onHome)
	if TutorialPrompt.Visible or not onHome or not TutorialPrompt.Wanted() then
		since = nil
		return
	end
	since = since or now
	if now - since >= TutorialPrompt.Delay then
		TutorialPrompt.Show()
	end
end

function TutorialPrompt.OnKey(k)
	if not TutorialPrompt.Visible then
		return false
	end
	if k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
		TutorialPrompt.Play()
	elseif k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
		TutorialPrompt.Skip()
	end
	return true -- the home page behind it gets no keys while it is open
end

local function button(parent, name, label, key, color, x)
	local b = Kit.make("TextButton", { Name = "Btn_" .. name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.8), Size = UDim2.fromScale(0.4, 0.2), ZIndex = 33 }, parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.make("Frame", { Name = "Lip", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), ZIndex = 34 }, b)
	Kit.text(b, { Name = "Label", Text = label, ZIndex = 34, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.24), Size = UDim2.fromScale(0.6, 0.52), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	if not Kit.TouchOnly() then
		local kc = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.95, 0.5), Size = UDim2.fromScale(0.24, 0.6), ZIndex = 34 }, b)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, kc)
		Kit.text(kc, { Name = "K", Text = key, ZIndex = 35, Position = UDim2.fromScale(0.1, 0.18), Size = UDim2.fromScale(0.8, 0.64) })
	end
	return b
end

function TutorialPrompt.Build(gui, r, remote)
	router, net = r, remote
	ui.Veil = Kit.make("TextButton", { Name = "TutorialPrompt", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 30 }, gui)
	local box = Kit.panel(ui.Veil, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.46, 0.36), ZIndex = 31 })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 2.1 }, box)
	for _, d in ipairs(box:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex = math.max(d.ZIndex, 32) -- Studio sorts ZIndex across the screen: all of it above the veil
		end
	end
	ui.Box = box
	local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.2), ZIndex = 32 }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, band)
	Kit.text(band, { Name = "Title", Text = "NEW TO PIXEL CLASH?", ZIndex = 33, Position = UDim2.fromScale(0.05, 0.16), Size = UDim2.fromScale(0.9, 0.68), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	Kit.text(box, { Name = "Line", Text = "LEARN TO MOVE, ATTACK, BLOCK AND USE YOUR ULTIMATE", TextWrapped = true, ZIndex = 32, Position = UDim2.fromScale(0.07, 0.29), Size = UDim2.fromScale(0.86, 0.14) })
	Kit.text(box, { Name = "Line2", Text = "ABOUT TWO MINUTES  /  YOU CAN PLAY IT LATER FROM THE HOME PAGE", TextWrapped = true, TextColor3 = C.Dim, ZIndex = 32, Position = UDim2.fromScale(0.07, 0.48), Size = UDim2.fromScale(0.86, 0.1) })
	ui.Play = button(box, "PLAYTUTORIAL", "PLAY TUTORIAL", "ENTER", Color3.fromRGB(64, 186, 84), 0.27)
	ui.Skip = button(box, "SKIP", "SKIP", "BKSP", C.Coal, 0.73)
	ui.Play.Activated:Connect(TutorialPrompt.Play)
	ui.Skip.Activated:Connect(TutorialPrompt.Skip)
	return ui.Veil
end

return TutorialPrompt

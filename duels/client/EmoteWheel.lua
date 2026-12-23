--[[
	EMOTE WHEEL  (StarterPlayerScripts.Duels.EmoteWheel)
	One button (the EMOTE key, T by default; D-UP on a pad; the EMOTE touch button) opens a wheel of up to
	Cosmetics.WheelSize emotes round the middle of the screen. The three free emotes are on it from the start;
	bought ones join it (SHOP > EMOTES: ADD TO WHEEL / TAKE OFF). The server sends the list as the player's
	EmoteWheel attribute and checks every emote sent (owned, how often).

	Pick one: point at it with the mouse (or scroll the mouse wheel round it) and click, press the EMOTE key
	again, or hold the key, point and let go. Touch: tap the button, then tap an emote. Empty places say where
	more emotes come from. Pausing or leaving the match closes it.

	EmoteWheel.Build(playerGui, net)    EmoteWheel.Step(now, inMatch)   every frame
	EmoteWheel.Press()                  the EMOTE key / button went down
	EmoteWheel.Open() / Close() / IsOpen() / List() / Pick(i) / Highlight(i)
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local EmoteWheel = {}
local C = Kit.C
local Cos = DuelConfig.Cosmetics
local ui = {}
local net
local state = { Open = false, At = 0, Holding = false, Hi = nil, Key = "" }
local HOLD = 0.3 -- held at least this long and let go: sends what is pointed at

-- the emotes on the wheel (ids, in order)
function EmoteWheel.List()
	local lp = Players.LocalPlayer
	local out = {}
	for id in string.gmatch(lp and lp:GetAttribute("EmoteWheel") or "", "[^,]+") do
		if DuelConfig.ShopById[id] then
			table.insert(out, id)
		end
	end
	return out
end

-- where slot i sits: the first at the top, then clockwise
local function slotAngle(i)
	return math.rad(-90 + (i - 1) * 360 / Cos.WheelSize)
end

function EmoteWheel.Build(pg, remote)
	net = remote
	local old = pg:FindFirstChild("DuelEmoteWheel")
	if old then
		old:Destroy()
	end
	ui.Gui = Kit.make("ScreenGui", { Name = "DuelEmoteWheel", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 25, Enabled = false }, pg)
	ui.Root = Kit.make("Frame", { Name = "Wheel", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.56, 0.56), SizeConstraint = Enum.SizeConstraint.RelativeYY }, ui.Gui)
	ui.Disc = Kit.make("Frame", { Name = "Disc", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, ui.Root)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ui.Disc)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 3 }, ui.Disc)
	ui.Hub = Kit.make("Frame", { Name = "Hub", BackgroundColor3 = C.Coal, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.36, 0.36) }, ui.Root)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ui.Hub)
	Kit.make("UIStroke", { Color = C.Plum, Thickness = 2 }, ui.Hub)
	ui.Name = Kit.text(ui.Hub, { Name = "EmoteName", Text = "EMOTES", TextColor3 = C.Gold, Position = UDim2.fromScale(0.08, 0.3), Size = UDim2.fromScale(0.84, 0.2) })
	ui.Hint = Kit.text(ui.Hub, { Name = "Hint", Text = "", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.55), Size = UDim2.fromScale(0.8, 0.13) })
	ui.Slots = {}
	for i = 1, Cos.WheelSize do
		local a = slotAngle(i)
		local b = Kit.make("TextButton", {
			Name = "Slot" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.cos(a) * 0.37, 0.5 + math.sin(a) * 0.37), Size = UDim2.fromScale(0.2, 0.2), ZIndex = 2,
		}, ui.Root)
		Kit.make("UICorner", { CornerRadius = UDim.new(0.2, 0) }, b)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		local empty = Kit.text(b, { Name = "Empty", Text = "+", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.5), ZIndex = 3 })
		local shop = Kit.text(b, { Name = "Shop", Text = "SHOP", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.62), Size = UDim2.fromScale(0.8, 0.22), ZIndex = 3 })
		local name = Kit.text(b, { Name = "Title", Text = "", TextColor3 = C.Paper, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.69), Size = UDim2.fromScale(0.94, 0.27), ZIndex = 5, Visible = false })
		ui.Slots[i] = { B = b, Edge = edge, Empty = empty, Shop = shop, Name = name, Id = nil }
		b.Activated:Connect(function()
			EmoteWheel.Pick(i)
		end)
		b.MouseEnter:Connect(function()
			if ui.Slots[i].Id then
				EmoteWheel.Highlight(i)
			end
		end)
	end
	-- the mouse wheel goes round the filled places
	UIS.InputChanged:Connect(function(io)
		if state.Open and io.UserInputType == Enum.UserInputType.MouseWheel then
			EmoteWheel.Scroll(io.Position.Z > 0 and -1 or 1)
		end
	end)
	return ui.Gui
end

-- fill the places from the list (only when it changed)
local function fill()
	local list = EmoteWheel.List()
	local key = table.concat(list, ",")
	if key == state.Key then
		return list
	end
	state.Key = key
	for i, s in ipairs(ui.Slots) do
		local id = list[i]
		s.Id = id
		if s.Bubble then
			s.Bubble:Destroy()
			s.Bubble = nil
		end
		local it = id and DuelConfig.ShopById[id]
		s.Empty.Visible, s.Shop.Visible = it == nil, it == nil
		s.Name.Visible = it ~= nil
		s.Name.Text = it and (string.gsub(it.Name, " ", "\n")) or "" -- (a word a line: big enough to read)
		s.B.BackgroundTransparency = it and 0 or 0.4
		if it then
			s.Bubble = CosmeticFx.Bubble(s.B, it.Sticker, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromScale(0.66, 0.52), ZIndex = 3 })
		end
	end
	return list
end

function EmoteWheel.IsOpen()
	return state.Open
end

function EmoteWheel.Highlight(i)
	local s = ui.Slots and ui.Slots[i]
	if i ~= nil and not (s and s.Id) then
		return
	end
	if state.Hi ~= i and i ~= nil then
		UISound.Play("Move")
	end
	state.Hi = i
	for k, sl in ipairs(ui.Slots or {}) do
		local on = k == i
		sl.Edge.Color = on and C.Gold or C.Plum
		sl.Edge.Thickness = on and 4 or 2
		sl.B.BackgroundColor3 = on and C.Plum or C.Coal
	end
	local it = s and DuelConfig.ShopById[s.Id]
	ui.Name.Text = it and it.Name or "EMOTES"
end

function EmoteWheel.Scroll(dir)
	local list = EmoteWheel.List()
	if #list == 0 then
		return
	end
	local i = state.Hi or (dir > 0 and 0 or 1)
	i = (i - 1 + dir) % #list + 1
	EmoteWheel.Highlight(i)
end

function EmoteWheel.Open()
	if not ui.Gui then
		return
	end
	local list = fill()
	local k = Kit.Compact() and 0.86 or 0.56 -- (a phone: bigger, so the names can be read and the places pressed)
	ui.Root.Size = UDim2.fromScale(k, k)
	state.Open, state.At, state.Hi = true, os.clock(), nil
	ui.Gui.Enabled = true
	EmoteWheel.Highlight(nil)
	ui.Hint.Text = #list > 0 and (UIS.TouchEnabled and "TAP ONE TO SEND" or "POINT + CLICK, OR SCROLL") or "NO EMOTES YET"
	UISound.Play("Select")
end

function EmoteWheel.Close()
	if ui.Gui then
		ui.Gui.Enabled = false
	end
	state.Open, state.Holding, state.Hi = false, false, nil
end

-- send emote i (it closes the wheel either way)
function EmoteWheel.Pick(i)
	local s = ui.Slots and ui.Slots[i]
	if not state.Open then
		return
	end
	if s and s.Id and net then
		net:FireServer("Emote", s.Id)
		UISound.Play("Confirm")
	end
	EmoteWheel.Close()
end

-- the EMOTE key / button: opens the wheel; pressed again, sends what is pointed at (or closes it)
function EmoteWheel.Press()
	if state.Open then
		if state.Hi then
			EmoteWheel.Pick(state.Hi)
		else
			EmoteWheel.Close()
		end
		return
	end
	EmoteWheel.Open()
	state.Holding = true
end

-- the mouse points at a place (outside the hub)
local function pointAt()
	if UIS.TouchEnabled then
		return
	end
	local ok, m = pcall(function()
		return UIS:GetMouseLocation()
	end)
	local root = ui.Root
	if not (ok and m and root and root.AbsoluteSize.X > 0) then
		return
	end
	local c = root.AbsolutePosition + root.AbsoluteSize / 2
	local d = Vector2.new(m.X, m.Y) - c
	if d.Magnitude < root.AbsoluteSize.X * 0.2 or d.Magnitude > root.AbsoluteSize.X * 0.75 then
		return
	end
	local deg = (math.deg(math.atan2(d.Y, d.X)) + 90) % 360 -- 0 = the top, clockwise
	local i = math.floor(deg / (360 / Cos.WheelSize) + 0.5) % Cos.WheelSize + 1
	if ui.Slots[i].Id and i ~= state.Hi then
		EmoteWheel.Highlight(i)
	end
end
EmoteWheel.PointAt = pointAt

-- every frame: out of a match it closes; a long hold let go sends what is pointed at
function EmoteWheel.Step(now, inMatch)
	if not state.Open then
		return
	end
	if not inMatch then
		EmoteWheel.Close()
		return
	end
	fill()
	pointAt()
	if state.Holding and not Input.Held("Emote") then
		state.Holding = false
		if os.clock() - state.At >= HOLD and state.Hi then
			EmoteWheel.Pick(state.Hi)
		end
	end
end

return EmoteWheel

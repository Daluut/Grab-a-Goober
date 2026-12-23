--[[
	MOBILE UI  (StarterPlayerScripts.Duels.Mobile)   the phone's own pages, apart from the regular UI
	A small screen (Kit.Compact) does not get the big screen's pages made smaller: HOME, PLAY and CHARACTER SELECT have
	pages of their own here (MobileHome, MobilePlay, MobileSelect), and so does the queue notice (MobileQueue). The
	fight's bars and the other pages are laid out for a phone by Phone.lua. Tablets and computers never see any of it.
	A mobile page only draws and presses: the screen it belongs to (MainMenu, PlayScreen, CharacterSelect) stays the one
	place that knows what is chosen and what a press does, so both UIs always do the same thing.

	UNITS: a page is 360 units high (more on a squarish screen) and as wide as the phone is (640 units or more). A place
	is a function of the page's size, so a part can hang on the right edge or the middle:
	  P:Put(object, function(W, H) return x, y, w, h end)      in the units of the object's own parent
	  P:Text(parent, props, size, place) -> label              size in units; never scaled to fit, so words stay even
	  P:Button(parent, name, label, color, place, fn, size) -> button
	Mobile.Register(screen name, build)     build(page, screen, router): page.Step(now), page.Show() may be set
	Mobile.Open(name, screen, router)       at every opening of a screen and a few times a second -> the page, or nil
	Mobile.HeadX(P)                         where a header may start: right of Roblox's own buttons
]]
local GuiService = game:GetService("GuiService")
local Kit = require(script.Parent:WaitForChild("UIKit"))

local Mobile = { H = 360, W = 640, Builders = {}, Pages = {} }
local C = Kit.C

local Page = {}
Page.__index = Page

function Mobile.New(parent, name)
	local P = setmetatable({ Items = {}, Of = {}, K = 1, W = Mobile.W, H = Mobile.H }, Page)
	P.F = Kit.make("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	return P
end

function Page:Put(o, place)
	table.insert(self.Items, { O = o, At = place })
	self.Laid = nil
	return o
end

function Page:Text(parent, props, size, place)
	props.TextScaled = false
	local t = Kit.text(parent, props)
	t.TextWrapped = props.TextWrapped or false
	table.insert(self.Items, { O = t, At = place, Size = size })
	self.Laid = nil
	return t
end

function Page:Resize(t, size) -- another size for a label (units)
	for _, it in ipairs(self.Items) do
		if it.O == t and it.Size ~= size then
			it.Size = size
			t.TextSize = math.floor(size * self.K)
		end
	end
end

function Page:Button(parent, name, label, color, place, fn, size)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = color }, parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	self:Put(b, place)
	b.Activated:Connect(fn)
	if label then
		self:Text(b, { Name = "Label", Text = label, TextWrapped = true }, size or 16, function(W, H)
			return 4, 0, W - 8, H
		end)
	end
	Kit.Theme.Button(b, 0.16)
	return b
end

-- everything in its place for the size the page has now (cheap when nothing changed)
function Page:Lay()
	local a = self.F.AbsoluteSize
	local head = Mobile.HeadX(self)
	if a.X < 1 or a.Y < 1 or (self.Laid == a and self.HeadAt == head) then
		return
	end
	self.Laid, self.HeadAt = a, head -- (Roblox's buttons grow and shrink while you play: the microphone, the menu)
	local k = math.min(a.X / Mobile.W, a.Y / Mobile.H)
	self.K, self.W, self.H = k, a.X / k, a.Y / k
	local size = { [self.F] = { self.W, self.H } }
	for _, it in ipairs(self.Items) do -- (a parent is always put before what it holds)
		local o = it.O
		local up = size[o.Parent] or { self.W, self.H }
		local x, y, w, h = it.At(up[1], up[2])
		size[o] = { w, h }
		local x0, y0 = math.floor(x * k + 0.5), math.floor(y * k + 0.5)
		o.AnchorPoint = Vector2.zero
		o.Position = UDim2.fromOffset(x0, y0)
		o.Size = UDim2.fromOffset(math.floor((x + w) * k + 0.5) - x0, math.floor((y + h) * k + 0.5) - y0)
		if it.Size then
			o.TextSize = math.floor(it.Size * k)
		end
	end
	Kit.refit()
	if self.OnLay then
		self.OnLay()
	end
end

-- the width Roblox's own buttons take in the top-left corner, in units
function Mobile.HeadX(P)
	local ok, inset = pcall(function()
		return GuiService.TopbarInset
	end)
	local x = ok and typeof(inset) == "Rect" and inset.Min.X - P.F.AbsolutePosition.X or 0
	return math.clamp(x / P.K + 8, 116, P.W * 0.42)
end

-- something w wide in the middle of the top edge, moved right only as far as Roblox's buttons push it
function Mobile.Middle(P, W, w)
	return math.max(Mobile.HeadX(P), (W - w) / 2)
end

-- the head of a page: its title on a red slab in the middle of the top edge, BACK in the right corner
function Mobile.Head(P, title, back)
	local slab = Kit.Theme.Slab(P.F, { Name = "TitleSlab", Color = C.Red, Lean = 0.3 })
	P:Put(slab, function(W)
		local w = 34 + #(P.TitleText or title) * 18
		local x = Mobile.Middle(P, W, w)
		return x, 7, math.min(W - 132 - x, w), 36
	end)
	local t = P:Text(slab, { Name = "Title", Text = title }, 18, function(W, H)
		return 0, 0, W, H
	end)
	function P:Title(text)
		if t.Text ~= text then
			P.TitleText, t.Text = text, text
			P.Laid = nil
		end
	end
	P:Button(P.F, "Btn_BACK", "BACK", C.Coal, function(W)
		return W - 118, 2, 110, 48
	end, back)
	return t
end

-- WHICH UI A SCREEN SHOWS ------------------------------------------------------------------------------------
function Mobile.Register(name, build)
	Mobile.Builders[name] = build
end

local hidden = setmetatable({}, { __mode = "k" }) -- [part of the regular page] = was it shown

function Mobile.Open(name, screen, router)
	local build = Mobile.Builders[name]
	if not build then
		return nil
	end
	local P = Mobile.Pages[name]
	if P and P.F.Parent ~= screen.Frame then
		P = nil -- (the menus were built again)
	end
	local on = Kit.Compact()
	if on and not P then
		P = Mobile.New(screen.Frame, "Mobile")
		build(P, screen, router)
		Mobile.Pages[name] = P
	end
	if not P then
		return nil
	end
	if P.On ~= on then
		P.On = on
		P.F.Visible = on
		for _, o in ipairs(screen.Frame:GetChildren()) do
			if o:IsA("GuiObject") and o ~= P.F then
				if on then
					hidden[o] = o.Visible
					o.Visible = false
				elseif hidden[o] ~= nil then
					o.Visible = hidden[o]
				end
			end
		end
		if on and P.Show then
			P.Show()
		end
	end
	if on then
		P:Lay()
		return P
	end
	return nil
end

return Mobile

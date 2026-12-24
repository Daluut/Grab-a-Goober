--[[
	TOASTS  (StarterPlayerScripts.Duels.Toast)   one short line that slides in at the top right and leaves by itself
	A stripe and an icon say what it is: Good (jade), Info (cyan), Warn (gold's shade), Bad (red), Reward (gold, with a few
	coins that jump). Nobody has to name the kind: without one it is read from the words. In a fight it sits under the
	health bars. MENU MOTION STILL: it just appears.
	Toast.Build(gui)   Toast.Show(text, seconds, kind, inFight)
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))

local Toast = {}
local C, Theme = Kit.C, Kit.Theme
local KINDS = {
	Good = { C.Jade, "Shield" }, Info = { C.Cyan, "Star" }, Warn = { C.Ember, "Burst" }, Bad = { C.Red, "Lock" }, Reward = { C.Gold, "Coin" },
}
local label, box, stripe, icon, hide
local count = 0

local function kindOf(text)
	if text:find("^%+%d") or text:find("COINS") and text:find("%+%d") or text:find("LEVEL %d") or text:find("ACHIEVEMENT") or text:find("DONE") then
		return "Reward"
	elseif text:find("NOT LOADED") or text:find("NOT ENOUGH") or text:find("LOCKED") then
		return "Bad"
	elseif text:find("NOT ") or text:find("NOTHING") or text:find("CANNOT") or text:find("IN USE") or text:find("RESERVED") or text:find("REFUSED") or text:find("FIRST") or text:find("AT MOST") or text:find("^NO ") then
		return "Warn"
	elseif text:find("JOINED") or text:find("SAVED") or text:find("ADDED") or text:find("THANK") then
		return "Good"
	end
	return "Info"
end
Toast.KindOf = kindOf

function Toast.Build(gui)
	box = Kit.panel(gui, { Name = "ToastBox", Visible = false, ZIndex = 70 })
	stripe = Kit.make("Frame", { Name = "Stripe", ZIndex = 71 }, box)
	icon = Kit.icon(box, "Star", C.Cyan, { Name = "Icon", ZIndex = 72 })
	label = Kit.text(gui, { Name = "Toast", Text = "", Visible = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	return label
end

local function coins(u)
	if Kit.ReduceMotion or Kit.StillMenus then
		return
	end
	for i = 1, 5 do
		local c = Kit.icon(box, "Coin", C.Gold, { Name = "Fly", ZIndex = 73, Size = UDim2.fromOffset(8 * u, 8 * u) })
		local dx, up = (i - 3) * 9 * u, (14 + i % 3 * 6) * u
		Kit.anim(0.6, function(k)
			c.Position = UDim2.fromOffset(12 * u + dx * k, 8 * u - up * math.sin(k * math.pi) + 6 * u * k)
		end, function()
			c:Destroy()
		end)
	end
end

function Toast.Show(text, seconds, kind, inFight)
	if not label then
		return
	end
	text = tostring(text)
	count += 1
	local mine = count
	local look = KINDS[kind or kindOf(text)] or KINDS.Info
	local phone = Kit.Compact()
	local u = Theme.U
	local letters = phone and 16 or 8
	local w = math.min(#text * letters + 38 + (phone and 10 or 2), phone and 420 or 340)
	local lines = #text * letters + 48 > w and 2 or 1
	local h = lines == 2 and (phone and 46 or 34) or (phone and 32 or 24)
	local screen = box.Parent.AbsoluteSize
	local x = screen.X - (w + (phone and 6 or 16)) * u
	local y = (phone and 56 or (inFight and 96 or 12)) * u
	label.Text = text
	label.TextColor3 = C.Paper
	stripe.BackgroundColor3 = look[1]
	Kit.drawIcon(icon, look[2], look[1])
	box.Size, label.Size = UDim2.fromOffset(w * u, h * u), UDim2.fromOffset((w - 34) * u, (h - 12) * u)
	stripe.Position, stripe.Size = UDim2.new(), UDim2.new(0, 4 * u, 1, 0)
	icon.Position, icon.Size = UDim2.new(0, 10 * u, 0.5, -7 * u), UDim2.fromOffset(14 * u, 14 * u)
	local function at(k)
		local dx = (1 - k) * (w + 20) * u
		box.Position, label.Position = UDim2.fromOffset(x + dx, y), UDim2.fromOffset(x + 30 * u + dx, y + 6 * u)
	end
	local fresh = not label.Visible
	label.Visible, box.Visible = true, true
	if fresh and not (Kit.ReduceMotion or Kit.StillMenus) then
		at(0)
		Kit.anim(0.18, at)
	else
		at(1)
	end
	if look == KINDS.Reward then
		coins(u)
	end
	if hide then
		task.cancel(hide)
	end
	hide = task.delay(seconds or 3, function()
		hide = nil
		if mine == count then
			label.Visible, box.Visible = false, false
		end
	end)
end

return Toast

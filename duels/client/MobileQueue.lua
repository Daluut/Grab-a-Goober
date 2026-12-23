--[[
	MOBILE QUEUE  (StarterPlayerScripts.Duels.MobileQueue)   the waiting notice on a phone (Mobile.lua, QueueBox.lua)
	One slim strip in place of the big box: what you wait for and how long, CANCEL beside it, and PLAY WITH CPUS once
	nobody has come. In a fight it hangs right under the health bars, over nobody's head and away from the thumbs; in the
	menus it lies along the bottom edge.
	MobileQueue.Build(gui, onCancel, onCpus)      MobileQueue.Draw(q or nil, inFight)
	q = { State = "looking" | "found" | "held" | "away", Top, Low, Offer }      Top, Low: its two short lines
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Mobile = require(script.Parent:WaitForChild("Mobile"))

local MobileQueue = {}
local C = Kit.C
local P, strip, top, low, cancel, cpus, dots
local seen = ""
local TEXT, BUTTON, WIDE = 28, 104, 152 -- units: where the words start, CANCEL, PLAY WITH CPUS

function MobileQueue.Build(gui, onCancel, onCpus)
	P = Mobile.New(gui, "MobileQueue")
	P.F.Visible = false
	strip = Kit.make("Frame", { Name = "Strip", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.12, ZIndex = 30 }, P.F)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, strip)
	P:Put(strip, function(W, H)
		local q = MobileQueue.Now or {}
		local words = math.max(#(q.Top or ""), #(q.Low or "")) * 14
		local w = TEXT + words + 12 + (q.State == "looking" and BUTTON or 0) + (q.Offer and WIDE + 4 or 0)
		return (W - w) / 2, MobileQueue.InFight and 104 or H - 56, w, 48
	end)
	dots = {}
	for i = 1, 3 do -- three lanterns light in turn: it is still looking
		dots[i] = Kit.make("Frame", { Name = "Dot" .. i, BackgroundColor3 = C.Gold, ZIndex = 31 }, strip)
		P:Put(dots[i], function()
			return 10, 9 + (i - 1) * 12, 7, 7
		end)
	end
	top = P:Text(strip, { Name = "Top", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31 }, 14, function(W)
		return TEXT, 7, W - TEXT, 16
	end)
	low = P:Text(strip, { Name = "Low", Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31 }, 14, function(W)
		return TEXT, 26, W - TEXT, 16
	end)
	cancel = P:Button(strip, "Btn_CANCEL", "CANCEL", C.Plum, function(W)
		return W - BUTTON, 0, BUTTON, 48
	end, onCancel, 14)
	cpus = P:Button(strip, "Btn_PLAYWITHCPUS", "PLAY WITH CPUS", C.Red, function(W)
		return W - BUTTON - WIDE - 4, 0, WIDE, 48
	end, onCpus, 14)
	Kit.raise(cancel, 31)
	Kit.raise(cpus, 31)
	return P
end

function MobileQueue.Draw(q, inFight)
	P.F.Visible = q ~= nil
	if not q then
		return
	end
	MobileQueue.Now, MobileQueue.InFight = q, inFight
	top.Text, low.Text = q.Top, q.Low
	cancel.Visible, cpus.Visible = q.State == "looking", q.Offer == true
	local key = table.concat({ q.State, #q.Top, #q.Low, tostring(q.Offer), tostring(inFight) }, "|")
	if key ~= seen then -- (only a change of shape lays it out again)
		seen = key
		P.Laid = nil
	end
	P:Lay()
	local lit = math.floor(os.clock() * 3) % 3 + 1
	for i, d in ipairs(dots) do
		d.BackgroundTransparency = (q.State ~= "looking" or i == lit or Kit.StillMenus) and 0 or 0.7
	end
end

return MobileQueue

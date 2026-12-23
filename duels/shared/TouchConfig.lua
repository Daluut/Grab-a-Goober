--[[
	TOUCH CONTROLS: the numbers  (ReplicatedStorage.Duels.TouchConfig)   phones and tablets
	Every place is counted in UNITS: one unit = the height of the fight screen (never more than MaxUnit pixels, so a
	tablet's buttons stay near the thumbs). X is counted from the button's own Side of the screen, Y from the bottom,
	both to its centre; D is its width. At the smallest unit every button is still 48 pixels wide.
	A player's own layout (SETTINGS > TOUCH > EDIT BUTTONS) is saved as { [button] = { X, Y, S } }: S = size x.
	TouchConfig.Clean(t) -> a safe copy of a saved layout (the server checks with it too)
]]
local T = {
	MinUnit = 350, -- pixels (a button is 0.15 of it or more: over 48 pixels, and its name fits)
	MaxUnit = 440,
	WideShare = 1.6, -- a narrow screen: the unit is at most its width / this
	Order = { "Pad", "Jump", "Light", "Heavy", "Block", "Dodge", "Grab", "Ability1", "Ability2", "Ultimate", "Burst", "Emote" },
	Buttons = {
		Pad = { Side = "L", X = 0.185, Y = 0.18, D = 0.3, Text = "", Color = "Paper" },
		Jump = { Side = "L", X = 0.44, Y = 0.125, D = 0.16, Text = "JUMP", Icon = "Up", Color = "Cyan" },
		Emote = { Side = "L", X = 0.095, Y = 0.42, D = 0.15, Text = "EMOTE", Icon = "Wave", Color = "Gold", Hidden = true }, -- (only with an emote equipped)
		Light = { Side = "R", X = 0.15, Y = 0.165, D = 0.22, Text = "LIGHT", Icon = "Fist", Color = "Red", Swipe = true },
		Heavy = { Side = "R", X = 0.345, Y = 0.1, D = 0.155, Text = "HEAVY", Icon = "Heavy", Color = "Gold", Swipe = true },
		Block = { Side = "R", X = 0.51, Y = 0.09, D = 0.15, Text = "BLOCK", Icon = "Shield", Color = "Cyan" },
		Dodge = { Side = "R", X = 0.315, Y = 0.265, D = 0.15, Text = "DASH", Icon = "Dash", Color = "Paper" },
		Grab = { Side = "R", X = 0.675, Y = 0.09, D = 0.15, Text = "GRAB", Icon = "Grab", Color = "Paper" },
		Ability1 = { Side = "R", X = 0.155, Y = 0.355, D = 0.15, Text = "Q", Icon = "Dash", Color = "Cyan" },
		Ability2 = { Side = "R", X = 0.31, Y = 0.42, D = 0.15, Text = "E", Icon = "Wave", Color = "Cyan" },
		Ultimate = { Side = "R", X = 0.095, Y = 0.515, D = 0.16, Text = "R", Icon = "Star", Color = "Gold" },
		Burst = { Side = "R", X = 0.485, Y = 0.255, D = 0.15, Text = "BURST", Icon = "Burst", Color = "Red", Hidden = true }, -- (only while it can be used)
	},
	Text = 0.036, -- the names, share of a unit (never under MinText pixels)
	MinText = 14,

	-- THE PAD: drag from its middle. Shares of its radius
	Pad = { Dead = 0.22, Down = 0.55, Run = 0.92, Reach = 1.4, Row = 0.08 }, -- Row: arrow BUTTONS, how far under the middle DOWN starts; Run: pushed to the edge; Reach: a thumb may start this far out
	-- SWIPES on LIGHT and HEAVY: up = the up attack, down = the low one. A press waits SwipeWait for the finger to
	-- show where it is going (lifting it, or moving far enough, answers at once)
	SwipeWait = 0.06, -- seconds
	SwipeMove = 0.06, -- units
	SwipeHold = 0.2, -- seconds the direction counts as held
	Buffer = 0.18, -- seconds a touch press is remembered (keys: 0.15)
	Repeat = 0.13, -- SIMPLE MODE: holding LIGHT presses again this often

	Opacity = { Default = 0.7, Min = 0.2, Max = 1, Step = 0.1 },
	Scale = { Min = 1, Max = 1.6, Step = 0.1 }, -- (never smaller than the default: 48 pixels is the least a thumb needs)
}

local function num(v, lo, hi)
	return type(v) == "number" and v == v and math.clamp(v, lo, hi) or nil
end

function T.Clean(t)
	local out = {}
	if type(t) ~= "table" then
		return out
	end
	for _, id in ipairs(T.Order) do
		local e = t[id]
		if type(e) == "table" then
			local x, y, s = num(e.X, 0, 3), num(e.Y, 0, 1.2), num(e.S, T.Scale.Min, T.Scale.Max)
			if x and y then
				out[id] = { X = math.floor(x * 1000 + 0.5) / 1000, Y = math.floor(y * 1000 + 0.5) / 1000, S = s and math.floor(s * 100 + 0.5) / 100 or 1 }
			end
		end
	end
	return out
end

return T

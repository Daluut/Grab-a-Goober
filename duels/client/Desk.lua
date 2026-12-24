--[[
	DESK LAYOUTS  (StarterPlayerScripts.Duels.Desk)   where every part of every screen sits on a computer or a tablet
	One table per screen, in UI PIXELS on the 640 x 360 canvas (Kit.Unit: 3 screen pixels each at 1920 x 1080). The engine
	is Phone.lua's: the same names, the same rules (Put, Kids, Pages, Away, At, Fn), nothing stretched. The screens build
	their parts and know what they do; this says where they go. The grid is 8 (4 for fine detail), margins 16, gaps 8.

	Desk.Specs[screen] = { Box = "Stage.Box", Put = { { "Name", x, y, w, h, Kids = { ... } } } }   see Phone.lua
]]
local Desk = {}

-- rows and cells: At = rows(x, y, w, h, gap) / cells(x, y, w, h, gap, columns)
local function rows(x, y, w, h, gap)
	return function(i)
		return x, y + (i - 1) * (h + gap), w, h
	end
end
local function cells(x, y, w, h, gap, cols)
	return function(i)
		return x + ((i - 1) % cols) * (w + gap), y + math.floor((i - 1) / cols) * (h + gap), w, h
	end
end
Desk.Rows, Desk.Cells = rows, cells

-- THE FIGHT: portraits in the corners, bars that run to the clock, the ultimate's four chunks and the round lanterns
-- under them. Your own abilities sit in your bottom corner; nothing lies over the floor between
local function hudSide(i)
	local r = i == 2
	local function at(x, y, w, h, kids) -- (x from the player's own edge)
		return { "", Fn = function(W, H)
			local ww = type(w) == "function" and w(W) or w
			local xx = type(x) == "function" and x(W) or x
			return r and W - xx - ww or xx, y < 0 and H + y or y, ww, h
		end, Kids = kids }
	end
	local function long(W)
		return W / 2 - 100
	end
	local list = {
		Portrait = at(10, 10, 42, 42, { CpuTag = { r and 2 or 14, 2, 26, 10 }, State = { 0, 32, 42, 9 } }),
		FighterName = at(62, 7, 120, 10),
		Bar = at(60, 20, long, 12), Ko = at(60, 4, long, 28),
		Meter = at(60, 39, 144, 6, { Label = { r and -46 or 150, -1, 40, 8 } }),
		Guard = at(60, 49, 144, 2),
		Call = at(60, 56, 170, 10),
		Combo = at(16, 128, 210, 56, { Hits = { 0, 0, 210, 26 }, Damage = { 0, 30, 210, 9 }, Callout = { 0, 44, 210, 9 } }),
	}
	for n = 1, 2 do
		list["Pip" .. i .. "_" .. n] = at(function(W)
			return 60 + long(W) - 10 - (n - 1) * 15
		end, 37, 9, 11)
	end
	for n = 1, 3 do
		list["Ability" .. n .. "_" .. i] = at(16 + (n - 1) * 48, -60, 36, 36, { Key = { -2, 30, 40, 11 } })
	end
	local out = {}
	for k, e in pairs(list) do
		e[1] = (k:find("^Pip") or k:find("^Ability")) and k or k .. i
		table.insert(out, e)
	end
	table.insert(out, { "Partner" .. (i + 2), Fn = function(W)
		return r and W - 200 or 12, 62, 188, 26
	end, Kids = { Rule = { r and 188 or -4, 0, 4, 26 }, Face = { r and 160 or 2, 0, 26, 26 }, Who = { 36, 13, 116, 9 }, Back = { 36, 3, 116, 6 }, Ready = { r and 28 or 154, 3, 6, 6 } } })
	return out
end
local HUD = {
	{ "Clock", Fn = function(W)
		return W / 2 - 28, 5, 56, 36
	end, Kids = { Timer = { 2, 6, 52, 26 }, Round = { -16, 42, 88, 9 } } },
	{ "Btn_PAUSE", Fn = function(W, H)
		return W / 2 - 14, H - 40, 28, 20
	end },
	{ "Keys", Fn = function(W, H)
		return W / 2 - 230, H - 15, 460, 11
	end },
	{ "TrainingTag", Fn = function(W, H)
		return W / 2 - 230, 60, 460, 9
	end },
}
for i = 1, 2 do
	for _, e in ipairs(hudSide(i)) do
		table.insert(HUD, e)
	end
end

Desk.Specs = {
	Hud = { Box = "", Top = true, Away = { "Plate" }, Put = HUD },
}

return Desk

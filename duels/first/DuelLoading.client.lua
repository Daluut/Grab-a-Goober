--[[
	LOADING  (ReplicatedFirst.Duels.DuelLoading, a LocalScript)   the very first thing on the screen
	It runs before anything else has arrived, so it needs nothing from the rest of the game: a dark screen, a small paper
	lantern that fills with light, a pixel bar under it and a tip that changes every few seconds.
	The light is real: the first fifth is the game itself arriving, the rest is what client/LoadGate.lua says has loaded
	(the ScreenGui's attributes Progress 0..1 and Done). When Done is set it fades and is gone. If the game never says so
	it leaves by itself after LEAVE seconds, so nobody is stuck in the dark.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local LEAVE, TIP, FADE = 45, 4, 0.35
local INK, PAPER, GOLD = Color3.fromRGB(14, 13, 20), Color3.fromRGB(240, 236, 226), Color3.fromRGB(246, 196, 72)
local COAL, WOOD, RED = Color3.fromRGB(30, 29, 38), Color3.fromRGB(92, 58, 40), Color3.fromRGB(94, 34, 40)
local TIPS = {
	"Block just before a hit lands for a perfect block.",
	"A grab goes straight through a block.",
	"Landing hits fills your ultimate bar.",
	"In TRAINING you can practise any fighter against a CPU.",
	"All 17 fighters are free to play.",
	"Make a PARTY to fight beside your friends.",
	"Finish ARCADE to see a fighter's ending.",
}
-- the lantern: o wood, p paper (dark until the light reaches it), r a rib of the paper
local ART = {
	".......oo.......",
	".......oo.......",
	"....oooooooo....",
	"...oooooooooo...",
	"...pppppppppp...",
	"..pppppppppppp..",
	".rrrrrrrrrrrrrr.",
	".pppppppppppppp.",
	"pppppppppppppppp",
	"rrrrrrrrrrrrrrrr",
	"pppppppppppppppp",
	"pppppppppppppppp",
	"rrrrrrrrrrrrrrrr",
	"pppppppppppppppp",
	".pppppppppppppp.",
	".rrrrrrrrrrrrrr.",
	"..pppppppppppp..",
	"...pppppppppp...",
	"...oooooooooo...",
	"....oooooooo....",
	".......oo.......",
	".......oo.......",
}
local FIRST, LAST = 5, 18 -- the paper's rows

local gui = Instance.new("ScreenGui")
gui.Name = "DuelLoading"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 200
pcall(function()
	gui.ScreenInsets = Enum.ScreenInsets.None
end)
local function make(class, props, parent)
	local o = Instance.new(class)
	o.BackgroundTransparency = class == "TextLabel" and 1 or 0
	o.BorderSizePixel = 0
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local back = make("Frame", { Name = "Back", BackgroundColor3 = INK, Size = UDim2.fromScale(1, 1) }, gui)
local lamp = make("Frame", { Name = "Lantern", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), ZIndex = 2 }, back)
local bar = make("Frame", { Name = "Bar", BackgroundColor3 = COAL, AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2 }, back)
local fill = make("Frame", { Name = "Fill", BackgroundColor3 = GOLD, Size = UDim2.fromScale(0, 1), ZIndex = 3 }, bar)
local tip = make("TextLabel", { Name = "Tip", Text = "", TextColor3 = PAPER, TextWrapped = true, Font = Enum.Font.GothamMedium, AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2 }, back)
local rows = {}
for y, line in ipairs(ART) do
	local a, b = string.find(line, "[opr]+")
	rows[y] = { X = a - 1, W = b - a + 1, Kind = string.sub(line, a, a), F = make("Frame", { Name = "Row" .. y, ZIndex = 3 }, lamp) }
end

local unit = 0
local function size()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local u = math.max(1, math.floor(math.min(v.X / 640, v.Y / 360) * 2) / 2)
	if u == unit then
		return
	end
	unit = u
	local px = math.max(2, math.floor(5 * u)) -- one block of the lantern
	lamp.Size = UDim2.fromOffset(16 * px, #ART * px)
	for y, r in ipairs(rows) do
		r.F.Position, r.F.Size = UDim2.fromOffset(r.X * px, (y - 1) * px), UDim2.fromOffset(r.W * px, px)
	end
	bar.Size = UDim2.fromOffset(200 * u, 8 * u)
	bar.Position = UDim2.new(0.5, 0, 0.4, #ART / 2 * px + 16 * u)
	tip.Size = UDim2.fromOffset(math.min(520 * u, v.X - 32), 40 * u)
	tip.Position = UDim2.new(0.5, 0, 0.4, #ART / 2 * px + 32 * u)
	tip.TextSize = math.max(18, math.floor(15 * u))
end

local t0 = os.clock()
local shown, doneAt, seen = 0, nil, nil
local first = math.random(#TIPS)
local conn
local function step()
	local now = os.clock()
	size()
	-- how far: the game itself, then its pictures
	local goal = gui:GetAttribute("Progress")
	goal = goal and 0.2 + 0.8 * goal or math.min(0.2, (now - t0) * 0.05) + (game:IsLoaded() and 0.02 or 0)
	local done = gui:GetAttribute("Done") == true or now - t0 > LEAVE
	shown = math.max(shown, done and 1 or shown + (goal - shown) * 0.12)
	fill.Size = UDim2.fromScale(math.floor(shown * 40 + 0.001) / 40, 1)
	local lit = math.floor(shown * (LAST - FIRST + 1) + 0.001)
	if lit ~= seen then
		seen = lit
		for y, r in ipairs(rows) do
			local on = y > LAST - lit
			r.F.BackgroundColor3 = r.Kind == "o" and WOOD or (r.Kind == "r" and (on and Color3.fromRGB(236, 130, 50) or Color3.fromRGB(70, 26, 34)) or (on and (y == LAST - lit + 1 and PAPER or GOLD) or RED))
		end
	end
	tip.Text = TIPS[(first + math.floor((now - t0) / TIP) - 1) % #TIPS + 1]
	if done then
		doneAt = doneAt or now
		local k = math.floor(math.clamp((now - doneAt) / FADE, 0, 1) * 5) / 5
		back.BackgroundTransparency, bar.BackgroundTransparency, fill.BackgroundTransparency, tip.TextTransparency = k, k, k, k
		for _, r in ipairs(rows) do
			r.F.BackgroundTransparency = k
		end
		if k >= 1 then
			conn:Disconnect()
			gui:Destroy()
		end
	end
end
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)
conn = RunService.RenderStepped:Connect(step)
step()

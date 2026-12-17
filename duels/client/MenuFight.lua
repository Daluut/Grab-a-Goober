--[[
	MENU FIGHT  (StarterPlayerScripts.Duels.MenuFight)
	The home screen's background bout: two fighters from the roster trade blows on the arena floor behind the
	menu, using their real animation frames (walk in, attack, block, dodge, hurt, a knockback finish, victory
	and defeat), with hit sparks and hit flashes. Every bout is a new random pair and a random winner; after
	you pick a fighter, the next bout stars them.

	local f = MenuFight.new(parent)    builds the scene (fighter labels "Fighter" (left) and "Rival" (right))
	f:Start(a, b)                       new bout (nil = random)
	f:Step(now)                         every frame
	f.A, f.B                            the fighters in the current bout (roster numbers)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local MenuFight = {}
MenuFight.__index = MenuFight

local H = 0.86 -- fighter height, share of the scene's height
local rng = Random.new()

-- the bout, written for the left fighter ("W") winning; mirrored when the right one wins.
-- each beat: seconds, then for W and L: animation, how far they move (share of the scene width, + = toward
-- the other fighter), and optionally Hit = seconds into the beat when a blow lands on them (they stand idle,
-- or keep their guard up, until then), Guard (it is blocked) and Arc (knocked into the air)
local IMPACT = 0.17 -- the attacker's impact frame, seconds into its attack
local BOUT = {
	{ 0.7, { "idle", 0 }, { "idle", 0 } },
	{ 0.9, { "walk", 0.16 }, { "walk", 0.16 } },
	{ 0.45, { "attack", 0 }, { "block", -0.02, Hit = IMPACT, Guard = true } },
	{ 0.45, { "dodge", -0.09 }, { "attack", 0.03 } },
	{ 0.5, { "walk", 0.08 }, { "idle", 0 } },
	{ 0.45, { "attack", 0.01 }, { "hurt", -0.04, Hit = IMPACT } },
	{ 0.45, { "block", -0.02, Hit = IMPACT, Guard = true }, { "attack", 0.02 } },
	{ 0.45, { "attack", 0.02 }, { "hurt", -0.04, Hit = IMPACT } },
	{ 0.75, { "idle", 0 }, { "knockback", -0.2, Hit = 0, Arc = 0.16 } },
	{ 1.8, { "victory", 0 }, { "defeat", 0 } },
}
local START = { 0.2, 0.8 } -- left / right starting x
local FADE = 0.35

local function frameOf(ch, anim, t)
	local def = ch.Anims[anim] or ch.Anims.idle
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	i = def.Loop and (i % n + 1) or math.min(i + 1, n)
	return def.Frames[i]
end

function MenuFight.new(parent)
	local self = setmetatable({}, MenuFight)
	self.Frame = Kit.make("Frame", { Name = "Bout", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	self.Labels = {}
	for i, name in ipairs({ "Fighter", "Rival" }) do
		-- a soft shadow under each fighter
		local sh = Kit.make("Frame", { Name = name .. "Shadow", BackgroundColor3 = DuelConfig.Ui.Ink, BackgroundTransparency = 0.45, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.13, 0.022), ZIndex = 2 }, self.Frame)
		local img = Kit.make("ImageLabel", {
			Name = name,
			BackgroundTransparency = 1,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromScale(1, H),
			ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH),
			ZIndex = 3 + i,
		}, self.Frame)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = Sheet.FrameW / Sheet.FrameH }, img)
		self.Labels[i] = { Img = img, Shadow = sh }
	end
	self.Spark = Kit.make("Frame", { Name = "Spark", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, Visible = false, ZIndex = 8 }, self.Frame)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, self.Spark)
	self:Start()
	return self
end

function MenuFight:Start(a, b)
	local n = #DuelConfig.Roster
	a = a or rng:NextInteger(1, n)
	if not b then
		b = rng:NextInteger(1, n - 1)
		if b >= a then
			b += 1
		end
	end
	self.A, self.B = a, b
	self.WinnerLeft = rng:NextNumber() < 0.5
	self.T0 = os.clock()
	self.Total = 0
	for _, beat in ipairs(BOUT) do
		self.Total += beat[1]
	end
	for i, n2 in ipairs({ a, b }) do
		local ch = Sheet.Fighters[n2]
		self.Labels[i].Ch = ch
		self.Labels[i].Img.Image = "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
	end
	if self.OnStart then
		self.OnStart(a, b)
	end
end

-- where each fighter is and what they show at t seconds into the bout
function MenuFight:Pose(t)
	local x = { START[1], START[2] }
	local out = {}
	local start = 0
	for _, beat in ipairs(BOUT) do
		local dur = beat[1]
		for side = 1, 2 do
			-- side 1 = left fighter; the winner's lines go to the winner
			local winner = (side == 1) == self.WinnerLeft
			local line = winner and beat[2] or beat[3]
			local dir = side == 1 and 1 or -1 -- toward the other fighter
			local hit = line.Hit or 0
			local age = t - start
			local k = math.clamp((age - hit) / math.max(dur - hit, 1e-3), 0, 1)
			if t >= start then
				local current = t < start + dur
				if current then
					local anim, animAge = line[1], age - hit
					if age < hit then -- waiting for the blow: guard up, or standing
						anim, animAge = line.Guard and "block" or "idle", age
					end
					out[side] = { Anim = anim, Age = animAge, X = x[side] + line[2] * dir * k, K = k, Line = line, Face = dir, SinceHit = line.Hit and age - hit or nil }
				end
				x[side] += line[2] * dir * k
			end
		end
		start += dur
	end
	return out
end

function MenuFight:Step(now)
	local t = now - self.T0
	if t > self.Total + FADE then
		self:Start()
		t = 0
	end
	local pose = self:Pose(math.min(t, self.Total - 1e-3))
	local fade = math.clamp((t - self.Total) / FADE, 0, 1)
	local spark
	for side = 1, 2 do
		local L, p = self.Labels[side], pose[side]
		if p then
			local ch = L.Ch
			local f = frameOf(ch, p.Anim, p.Age)
			local i = ch.Start + f - 1 + (p.Face < 0 and ch.Count or 0)
			L.Img.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
			local lift = p.Line.Arc and math.sin(math.min(p.K * 1.6, 1) * math.pi) * p.Line.Arc or 0
			L.Img.Position = UDim2.fromScale(p.X, 1 - lift)
			L.Img.ImageTransparency = fade
			L.Shadow.Position = UDim2.fromScale(p.X, 0.995)
			L.Shadow.BackgroundTransparency = 0.45 + 0.55 * math.max(fade, lift * 4)
			-- a hit: red flash (blue on a guard) and a spark where it lands, for the first instant
			local since = p.SinceHit
			if since and since >= 0 and since < 0.12 then
				L.Img.ImageColor3 = p.Line.Guard and Color3.fromRGB(170, 210, 255) or Color3.fromRGB(255, 110, 110)
				spark = { X = p.X + p.Face * 0.05, S = 0.07 * (1 - since / 0.12) + 0.02, Guard = p.Line.Guard }
			else
				L.Img.ImageColor3 = Color3.new(1, 1, 1)
			end
		end
	end
	self.Spark.Visible = spark ~= nil
	if spark then
		self.Spark.Position = UDim2.fromScale(spark.X, 1 - H * 0.55)
		self.Spark.Size = UDim2.fromScale(spark.S, spark.S)
		self.Spark.BackgroundColor3 = spark.Guard and Color3.fromRGB(150, 210, 255) or Color3.fromRGB(255, 236, 150)
		self.Spark.Rotation = 45 + now * 400 % 90
	end
end

return MenuFight

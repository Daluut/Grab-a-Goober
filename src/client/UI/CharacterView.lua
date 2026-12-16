--[[
	CHARACTER VIEW  (ModuleScript: StarterPlayerScripts.UI.CharacterView)
	A large animated pixel character for menus: idle breathing, blinking, an occasional stance shift,
	a flickering aura, a glowing pedestal and rising rift particles.

	local view = CharacterView.new(parent, { Size = UDim2.fromOffset(300, 390), Aura = true, Pedestal = true })
	view:Set(look, race, transformStage)   -- redraws with a new look
	view:Play(poseName, seconds)            -- e.g. "cast" for a moment
	view:Destroy()
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(RS:WaitForChild("Config"))
local Sprites = require(RS:WaitForChild("Sprites"))
local CharArt = require(RS:WaitForChild("CharArt"))
local FighterArt = require(RS:WaitForChild("FighterArt"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local CharacterView = {}
CharacterView.__index = CharacterView

local ASPECT = Sprites.W / Sprites.H

function CharacterView.new(parent, opts)
	opts = opts or {}
	local self = setmetatable({}, CharacterView)
	self.opts = opts
	local frame = Kit.new("Frame", {
		Name = opts.Name or "CharacterView", BackgroundTransparency = 1, Size = opts.Size or UDim2.fromOffset(300, 390),
		Position = opts.Position or UDim2.new(), AnchorPoint = opts.AnchorPoint or Vector2.zero, ZIndex = opts.ZIndex or 2, Parent = parent,
	})
	self.Frame = frame
	local z = opts.ZIndex or 2
	if opts.Pedestal ~= false then
		-- stacked pixel ellipse: dark top, glowing rim
		local ped = Kit.new("Frame", { Name = "Pedestal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.9, 0, 0.1, 0), ZIndex = z, Parent = frame })
		local rows = { { 0.45, 0 }, { 0.75, 0.2 }, { 1, 0.4 }, { 0.8, 0.6 }, { 0.5, 0.8 } }
		for i, r in ipairs(rows) do
			Kit.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, r[2], 0), Size = UDim2.new(r[1], 0, 0.2, 1), BackgroundColor3 = (i <= 2) and Theme.C.Cyan or Theme.C.Panel2, BackgroundTransparency = (i <= 2) and 0.35 or 0.1, ZIndex = z, Parent = ped })
		end
		self.Pedestal = ped
	end
	if opts.Particles ~= false then
		local pf = Kit.new("Frame", { Name = "Particles", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = frame })
		self.stopParticles = Kit.Particles(pf, { Count = opts.ParticleCount or 14, Color = { Theme.C.Cyan, Theme.C.Purple }, ZIndex = z, Speed = 1.4, Size = 6 })
	end
	-- the sprite keeps the 20:26 grid aspect and sits on the pedestal
	local holder = Kit.new("Frame", { Name = "Sprite", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.96, 0), Size = UDim2.fromScale(1, 0.92), ZIndex = z + 1, Parent = frame })
	Kit.new("UIAspectRatioConstraint", { AspectRatio = ASPECT, Parent = holder })
	self.Holder = holder
	self.look = opts.Look or Config.DefaultAppearance
	self.race = opts.Race
	self.stage = 0
	self.pose, self.poseUntil = nil, 0
	self.mirror = opts.Mirror == true
	self.nextBlink = os.clock() + 2
	self.nextShift = os.clock() + 5
	self.lastDraw = 0
	self:Draw()
	self.conn = RunService.Heartbeat:Connect(function()
		if not frame.Parent then
			self:Destroy()
			return
		end
		if not frame.Visible then
			return
		end
		local t = os.clock()
		if t - self.lastDraw >= 0.1 then -- 10 fps is plenty for pixel art and keeps menus cheap
			self:Draw()
		end
	end)
	return self
end

function CharacterView:Set(look, race, stage)
	self.look = look or self.look
	self.race = race
	self.stage = stage or 0
	self:Draw()
end

function CharacterView:Play(pose, seconds)
	self.pose, self.poseUntil = pose, os.clock() + (seconds or 0.6)
	self:Draw()
end

function CharacterView:Draw()
	local t = os.clock()
	self.lastDraw = t
	-- the animated fighter art (the same sprite the player has in the world)
	local layered = FighterArt.LayersReady()
	if layered or FighterArt.Ready(FighterArt.Player) then
		local anim = (self.pose and t < self.poseUntil) and self.pose or "idle"
		if anim ~= self.fAnim then
			self.fAnim, self.fStart = anim, t
		end
		local char = layered and FighterArt.Layered or FighterArt.Player
		local frame = FighterArt.Frame(char, anim, t - self.fStart)
		if layered then
			FighterArt.DrawLayered(self.Holder, self.look, frame, self.mirror)
		else
			FighterArt.Draw(self.Holder, char, frame, self.mirror)
		end
		return
	end
	-- pose: forced pose > stance shift > idle breathing
	local pose
	if self.pose and t < self.poseUntil then
		pose = self.pose
	else
		if t > self.nextShift then
			self.nextShift = t + 6 + math.random() * 4
			self.pose, self.poseUntil = "charge", t + 0.9
			pose = "charge"
		else
			pose = (math.floor(t * 2.2) % 2 == 0) and "idle1" or "idle2"
		end
	end
	local blink = false
	if t > self.nextBlink then
		blink = true
		if t > self.nextBlink + 0.14 then
			self.nextBlink = t + 2.2 + math.random() * 2.8
		end
	end
	local look = self.look
	local overrides
	local tr = self.race and self.stage > 0 and Config.Transformations[self.race] and Config.Transformations[self.race][self.stage]
	if tr and tr.Hair then
		overrides = { Hair = tr.Hair }
	end
	local opts = Sprites.Options(Config, look, self.race)
	opts.Blink = blink
	local fx = {}
	if self.opts.Aura ~= false then
		fx.Aura = (tr and tr.Aura) or Config.Palettes.Aura[look.Aura or 1] or Config.Palettes.Aura[1]
		fx.AuraTick = math.floor(t * 8)
	end
	CharArt.Paint(self.Holder, Sprites.Colors(Config, look, overrides), opts, pose, self.mirror, fx)
end

function CharacterView:Destroy()
	if self.conn then
		self.conn:Disconnect()
		self.conn = nil
	end
	if self.stopParticles then
		self.stopParticles()
		self.stopParticles = nil
	end
	if self.Frame then
		self.Frame:Destroy()
	end
end

return CharacterView

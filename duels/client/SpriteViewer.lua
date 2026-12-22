--[[
	SPRITE VIEWER  (StarterPlayerScripts.Duels.SpriteViewer)   STUDIO ONLY: look at every frame before players do
	F7 opens and closes it. Never built outside Studio (Main.client checks RunService:IsStudio()).
	  FIGHTER < >  ANIM < >   the 17 fighters and every animation they have (a name in brackets = a stand-in:
	                          that fighter has no such strip yet, and shows the one named after the arrow)
	  PLAY / PAUSE, STEP < >  one frame at a time (also the comma and period keys)
	  SPEED   the strip's own timing, or 4 / 8 / 12 / 24 frames a second
	  ONION   the frame before, faint, behind this one     FLIP  facing left
	  GUIDES  the feet line (under row 120) and the centre line (column 64)
	  BOXES   the body box (blue) and, on an impact frame, the hitbox (red) that the game uses
	  WALK TEST  the floor slides past at the fighter's real walking (or running) speed: a planted foot has to stay on
	          its floor mark. If it slides, the stride in the art and the speed disagree.
	  SHEET ID  after uploading a redrawn sheet, type "sheet number, id" and press Enter to try it at once, in this
	          session only (paste it into DuelConfig.Art.V2 to keep it).  RELOAD reads DuelSheet2 again after Rojo syncs it.
	Drawn at a whole-number scale (PixelScale), so what you see is the art, not the screen.

	SpriteViewer.Build(playerGui)   Open(on)   Step(dt)   Pick(fighter, anim)   StepFrame(n)   Names() -> { anim }
	Def() -> def, resolved name     SheetId(fighter, sheet, idText)   Reload()   State (tests read it)
]]
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local Locomotion = require(RS.Duels:WaitForChild("Locomotion"))
local PixelScale = require(RS.Duels:WaitForChild("PixelScale"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local S = { Fighter = 16, Anim = "idleA", Frame = 1, T = 0, Playing = true, Speed = DuelConfig.Move.WalkSpeed, Fps = 0, Onion = false, Guides = true, Boxes = false, Flip = false, Walk = false, Lane = 0 }
local SpriteViewer = { State = S }
local gui, ui, home = nil, {}, nil
local SPEEDS = { 0, 4, 8, 12, 24 }
local MARKS = 24
local C = Kit.C
-- the brief's full list (Part 7.5): strips a fighter still lacks are listed too, in brackets
local WANT = {
	"idleA", "walkA", "run", "turn", "jump_start", "rise", "apex", "fall", "land", "crouch_down", "crouch_idle", "block_hold",
	"crouch_block", "hurt_light", "hurt_low", "knockdown", "getup", "J1", "J2", "J3", "heavy", "grab_start", "grab_miss",
	"grab_connect", "grab_throw", "grabbed", "thrown",
}

local function set()
	return SpriteSet.For(S.Fighter)
end

function SpriteViewer.Names()
	local out, seen = {}, {}
	for _, n in ipairs(WANT) do
		table.insert(out, n)
		seen[n] = true
	end
	local more = {}
	for n in pairs(set().Anims) do
		if not seen[n] then
			table.insert(more, n)
		end
	end
	table.sort(more)
	for _, n in ipairs(more) do
		table.insert(out, n)
	end
	return out
end

function SpriteViewer.Def()
	return SpriteSet.Def(set(), S.Anim)
end

function SpriteViewer.Pick(fighter, anim)
	S.Fighter = (fighter - 1) % #DuelConfig.Roster + 1
	S.Anim = anim or S.Anim
	S.Frame, S.T = 1, 0
end

function SpriteViewer.StepFrame(n)
	S.Playing = false
	S.Frame = (S.Frame - 1 + n) % #SpriteViewer.Def().Frames + 1
end

local function nextAnim(n)
	local names = SpriteViewer.Names()
	local i = table.find(names, S.Anim) or 1
	SpriteViewer.Pick(S.Fighter, names[(i - 1 + n) % #names + 1])
end

function SpriteViewer.SheetId(fighter, sheet, text)
	local id = tonumber(tostring(text):match("%d+"))
	local e = DuelConfig.Art.V2[fighter]
	if not id or not e or sheet < 1 or sheet > #e.Sheets + 1 then
		return false
	end
	e.Sheets[sheet] = id
	SpriteSet.Reset()
	return true
end

-- read the generated sheet data again (a fresh copy of the module: require remembers the old one)
function SpriteViewer.Reload()
	local ok, fresh = pcall(function()
		local copy = RS.Duels.DuelSheet2:Clone()
		copy.Name = "DuelSheet2Fresh"
		copy.Parent = RS.Duels
		local data = require(copy)
		copy:Destroy()
		return data
	end)
	if ok and type(fresh) == "table" and type(fresh.Fighters) == "table" then
		for k, v in pairs(fresh) do
			SpriteSet.Sheet2[k] = v
		end
		SpriteSet.Reset()
		return true
	end
	return false
end

local function btn(parent, name, label, x, y, w, fn)
	local b = Kit.make("TextButton", {
		Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = C.Plum,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 30),
	}, parent)
	Kit.text(b, { Name = "Label", Text = label, TextScaled = false, TextSize = 12, Size = UDim2.fromScale(1, 1) })
	b.Activated:Connect(fn)
	return b
end

local function build()
	gui = Kit.make("ScreenGui", { Name = "SpriteViewer", DisplayOrder = 900, ResetOnSpawn = false, IgnoreGuiInset = true, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, home)
	local p = Kit.make("Frame", { Name = "Panel", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(1, 1) }, gui)
	ui.Title = Kit.text(p, { Name = "Title", TextScaled = false, TextSize = 16, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 24), Text = "" })
	ui.Info = Kit.text(p, { Name = "Info", TextScaled = false, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 0, 20), Text = "" })
	local st = Kit.make("Frame", { Name = "Stage", BackgroundColor3 = C.Coal, ClipsDescendants = true, Position = UDim2.fromOffset(16, 68), Size = UDim2.new(1, -32, 1, -190) }, p)
	ui.Stage = st
	ui.Marks = {}
	for i = 1, MARKS do
		ui.Marks[i] = Kit.make("Frame", { Name = "Mark" .. i, BackgroundColor3 = C.Paper, BackgroundTransparency = 0.6, Visible = false }, st)
	end
	local function art(name, z, tr)
		return Kit.make("ImageLabel", { Name = name, BackgroundTransparency = 1, ImageTransparency = tr, ResampleMode = Enum.ResamplerMode.Pixelated, ZIndex = z }, st)
	end
	ui.Onion, ui.Art = art("Onion", 2, 0.65), art("Art", 3, 0)
	ui.Onion.ImageColor3 = Color3.fromRGB(120, 200, 255)
	ui.Baseline = Kit.make("Frame", { Name = "Baseline", BackgroundColor3 = Color3.fromRGB(90, 255, 120), ZIndex = 4 }, st)
	ui.Centre = Kit.make("Frame", { Name = "Centre", BackgroundColor3 = Color3.fromRGB(90, 255, 120), BackgroundTransparency = 0.4, ZIndex = 4 }, st)
	ui.Hurt = Kit.make("Frame", { Name = "Hurt", BackgroundColor3 = Color3.fromRGB(80, 170, 255), BackgroundTransparency = 0.6, ZIndex = 5, Visible = false }, st)
	ui.Hit = Kit.make("Frame", { Name = "Hit", BackgroundColor3 = Color3.fromRGB(255, 60, 60), BackgroundTransparency = 0.5, ZIndex = 5, Visible = false }, st)
	local bar = Kit.make("Frame", { Name = "Bar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -12), Size = UDim2.new(1, -32, 0, 100) }, p)
	local function toggle(name, label, x, y, w, key)
		btn(bar, name, label, x, y, w, function()
			S[key] = not S[key]
		end)
	end
	btn(bar, "Btn_FIGHTERPREV", "< FIGHTER", 0, 0, 110, function() SpriteViewer.Pick(S.Fighter - 1) end)
	btn(bar, "Btn_FIGHTERNEXT", "FIGHTER >", 116, 0, 110, function() SpriteViewer.Pick(S.Fighter + 1) end)
	btn(bar, "Btn_ANIMPREV", "< ANIM", 240, 0, 90, function() nextAnim(-1) end)
	btn(bar, "Btn_ANIMNEXT", "ANIM >", 336, 0, 90, function() nextAnim(1) end)
	btn(bar, "Btn_STEPPREV", "< STEP", 440, 0, 90, function() SpriteViewer.StepFrame(-1) end)
	btn(bar, "Btn_STEPNEXT", "STEP >", 536, 0, 90, function() SpriteViewer.StepFrame(1) end)
	toggle("Btn_PLAY", "PLAY / PAUSE", 640, 0, 140, "Playing")
	btn(bar, "Btn_SPEED", "SPEED", 786, 0, 90, function()
		S.Fps = SPEEDS[(table.find(SPEEDS, S.Fps) or 1) % #SPEEDS + 1]
	end)
	toggle("Btn_ONION", "ONION", 0, 38, 90, "Onion")
	toggle("Btn_GUIDES", "GUIDES", 96, 38, 90, "Guides")
	toggle("Btn_BOXES", "BOXES", 192, 38, 90, "Boxes")
	toggle("Btn_FLIP", "FLIP", 288, 38, 80, "Flip")
	btn(bar, "Btn_WALKTEST", "WALK TEST", 382, 38, 120, function()
		S.Walk = not S.Walk
		if S.Walk then
			SpriteViewer.Pick(S.Fighter, "walkA")
			S.Playing = true
		end
	end)
	btn(bar, "Btn_RELOAD", "RELOAD", 516, 38, 100, SpriteViewer.Reload)
	local box = Kit.make("TextBox", {
		Name = "SheetId", Text = "", PlaceholderText = "SHEET, ID", TextSize = 14, Font = Enum.Font.Code, ClearTextOnFocus = true,
		BackgroundColor3 = C.Paper, TextColor3 = C.Ink, Position = UDim2.fromOffset(630, 38), Size = UDim2.fromOffset(246, 30),
	}, bar)
	box.FocusLost:Connect(function(enter)
		local n, id = tostring(box.Text):match("^%s*(%d+)%s*,%s*(%d+)")
		if enter and n then
			box.Text = SpriteViewer.SheetId(S.Fighter, tonumber(n), id) and "TRYING " .. id or "NO SUCH SHEET"
		end
	end)
	btn(bar, "Btn_CLOSE", "CLOSE (F7)", 890, 0, 120, function() SpriteViewer.Open(false) end)
end

function SpriteViewer.Open(on)
	if on and not gui then
		build()
	end
	if gui then
		gui.Enabled = on == true
		if on then
			SpriteViewer.Step(0)
		end
	end
end

function SpriteViewer.Build(playerGui)
	home = playerGui
	UIS.InputBegan:Connect(function(input, taken)
		if taken then -- (typing in a box)
			return
		end
		if input.KeyCode == Enum.KeyCode.F7 then
			SpriteViewer.Open(not (gui and gui.Enabled))
		elseif gui and gui.Enabled and input.KeyCode == Enum.KeyCode.Comma then
			SpriteViewer.StepFrame(-1)
		elseif gui and gui.Enabled and input.KeyCode == Enum.KeyCode.Period then
			SpriteViewer.StepFrame(1)
		end
	end)
end

local function put(img, st, def, i, x, y, w, h)
	local image, off, size = SpriteSet.Rect(st, def, i, S.Flip)
	img.Image, img.ImageRectOffset, img.ImageRectSize = image, off, size
	img.Position, img.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
end

function SpriteViewer.Step(dt)
	if not gui or not gui.Enabled then
		return
	end
	local st = set()
	local def, real = SpriteViewer.Def()
	local n = #def.Frames
	S.Frame = math.clamp(S.Frame, 1, n)
	local len = S.Fps > 0 and n / S.Fps or SpriteSet.Length(def)
	local run = S.Anim == "run"
	S.Speed = run and DuelConfig.Combat.RunSpeed or DuelConfig.Move.WalkSpeed
	if S.Playing then
		if S.Walk then -- exactly as in a match: the frame follows the ground covered
			S.Lane += S.Speed * dt
			S.Frame = SpriteSet.Index(def, S.Lane / Locomotion.Stride(S.Fighter, run and "run" or "walk") % 1 * SpriteSet.Length(def))
		else
			S.T = (S.T + dt) % math.max(len, 0.01)
			S.Frame = S.Fps > 0 and math.min(n, 1 + math.floor(S.T * S.Fps)) or SpriteSet.Index(def, S.T)
		end
	else
		S.T = 0
	end
	-- layout: the biggest whole-number scale, feet on a whole pixel
	local size = ui.Stage.AbsoluteSize
	local k = PixelScale.Fit(st.FrameW, st.FrameH, math.max(size.X, 1), math.max(size.Y, 1), 8)
	local w, h = st.FrameW * k, st.FrameH * k
	local x, y = PixelScale.Snap((size.X - w) / 2), PixelScale.Snap((size.Y - h) / 2)
	put(ui.Art, st, def, S.Frame, x, y, w, h)
	ui.Onion.Visible = S.Onion and n > 1
	if ui.Onion.Visible then
		put(ui.Onion, st, def, (S.Frame - 2) % n + 1, x, y, w, h)
	end
	local foot = y + (st.FootY + 1) * k
	local mid = x + (S.Flip and st.FrameW - st.CenterX or st.CenterX) * k
	ui.Baseline.Visible, ui.Centre.Visible = S.Guides, S.Guides
	ui.Baseline.Position, ui.Baseline.Size = UDim2.fromOffset(0, foot), UDim2.new(1, 0, 0, 1)
	ui.Centre.Position, ui.Centre.Size = UDim2.fromOffset(mid, y), UDim2.fromOffset(1, h)
	-- the walk lane: a floor mark every stud
	local stud = k / st.Pixel
	for i, m in ipairs(ui.Marks) do
		local mx = ((i - 1) * stud - S.Lane * stud * (S.Flip and -1 or 1)) % (MARKS * stud) - (MARKS * stud - size.X) / 2
		m.Visible = S.Walk
		m.Position, m.Size = UDim2.fromOffset(PixelScale.Snap(mx), foot), UDim2.fromOffset(2, 6 * k)
	end
	-- the boxes the game uses, straight from the sheet data
	local cell = def.Frames[S.Frame]
	local flip = S.Flip ~= (def.Flip == true)
	local function box(f, b)
		f.Visible = S.Boxes and b ~= nil and b ~= false
		if f.Visible then
			local l, r = b[1], b[3]
			if flip then
				l, r = 2 * st.CenterX - r, 2 * st.CenterX - l
			end
			f.Position, f.Size = UDim2.fromOffset(x + l * k, y + b[2] * k), UDim2.fromOffset((r - l) * k, (b[4] - b[2]) * k)
		end
	end
	box(ui.Hurt, type(cell) == "table" and st.Hurt and st.Hurt[cell[1]] and st.Hurt[cell[1]][cell[2]])
	box(ui.Hit, S.Frame == def.Impact and def.Hit)
	local who = DuelConfig.Roster[S.Fighter]
	ui.Title.Text = who.Name .. "   " .. (real == S.Anim and S.Anim or "(" .. S.Anim .. ") -> " .. real) .. "   FRAME " .. S.Frame .. " / " .. n
	local ev = def.Events and def.Events[S.Frame]
	ui.Info.Text = string.format("%dx   %s   %s%s%s", k, S.Fps > 0 and S.Fps .. " FPS" or "OWN TIMING", S.Playing and "PLAYING" or "PAUSED",
		S.Frame == def.Impact and "   IMPACT" or "", ev and "   EVENTS: " .. table.concat(ev, ", ") or "")
end

return SpriteViewer

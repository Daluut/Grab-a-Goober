-- SCREENSHOT DUMPER (tests/shots.py prepends this to the duel test bundle).
-- tests/duels.luau calls SHOT(tag, E, player) at chosen moments; this prints every visible element's real
-- on-screen rectangle (GUI layout, the arena layers and the fighter billboards projected through the
-- camera) as one JSON line, which tests/shots.py draws with the game's own art.

local function esc(s)
	return (s:gsub('[%c"\\]', function(c)
		if c == '"' then
			return '\\"'
		elseif c == "\\" then
			return "\\\\"
		end
		return " "
	end))
end
local function enc(v)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return "0"
		end
		return string.format("%.4f", v)
	elseif t == "string" then
		return '"' .. esc(v) .. '"'
	elseif t == "boolean" then
		return v and "true" or "false"
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for _, x in ipairs(v) do
				table.insert(parts, enc(x))
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, x in pairs(v) do
			table.insert(parts, '"' .. k .. '":' .. enc(x))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end
local function col(c)
	if not c then
		return { 255, 255, 255 }
	end
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, TextBox = true, CanvasGroup = true }

local function layout(o, px, py, pw, ph)
	local sz, pos, an = o.Size, o.Position, o.AnchorPoint or Vector2.new(0, 0)
	local how = tostring(o.SizeConstraint) -- (RelativeYY / XX: both sides measured by one of the parent's)
	local w = sz.X.Scale * (how:find("RelativeYY") and ph or pw) + sz.X.Offset
	local h = sz.Y.Scale * (how:find("RelativeXX") and pw or ph) + sz.Y.Offset
	for _, ch in ipairs(o:GetChildren()) do
		if ch.ClassName == "UIAspectRatioConstraint" then
			local ar = ch.AspectRatio or 1
			if w / math.max(h, 1e-6) > ar then
				w = h * ar
			else
				h = w / ar
			end
		end
	end
	return px + pos.X.Scale * pw + pos.X.Offset - an.X * w, py + pos.Y.Scale * ph + pos.Y.Offset - an.Y * h, w, h
end

local function inter(a, b)
	if not a then
		return b
	end
	local x0, y0 = math.max(a[1], b[1]), math.max(a[2], b[2])
	local x1, y1 = math.min(a[1] + a[3], b[1] + b[3]), math.min(a[2] + a[4], b[2] + b[4])
	return { x0, y0, math.max(0, x1 - x0), math.max(0, y1 - y0) }
end

local GLASS -- the phone's safe area and its whole glass, while a gui that is not clipped to it is walked
-- walk a GUI tree; map(x, y, w, h) turns GUI pixels into screen pixels (identity for a ScreenGui)
local function walk(o, rx, ry, rw, rh, map, clip, out)
	local kids = {}
	for i, ch in ipairs(o:GetChildren()) do
		if GUI[ch.ClassName] then
			table.insert(kids, { ch, i })
		end
	end
	table.sort(kids, function(a, b)
		local za, zb = a[1].ZIndex or 1, b[1].ZIndex or 1
		if za ~= zb then
			return za < zb
		end
		return a[2] < b[2]
	end)
	for _, k in ipairs(kids) do
		local ch = k[1]
		if ch.Visible ~= false then
			local x, y, w, h = layout(ch, rx, ry, rw, rh)
			local sx, sy, sw, sh = map(x, y, w, h)
			local e = { x = sx, y = sy, w = sw, h = sh, cls = ch.ClassName, name = ch.Name, rot = ch.Rotation or 0, clip = clip }
			local bt = ch.BackgroundTransparency or 0
			if bt < 1 then
				e.bg, e.bgT = col(ch.BackgroundColor3), bt
			end
			for _, s in ipairs(ch:GetChildren()) do
				if s.ClassName == "UIGradient" and s.Enabled ~= false then
					local g = { rot = s.Rotation or 0 }
					if s.Transparency and s.Transparency.Keypoints then
						g.t = {}
						for _, kp in ipairs(s.Transparency.Keypoints) do
							table.insert(g.t, { kp.Time, kp.Value })
						end
					end
					if s.Color and s.Color.Keypoints then
						g.c = {}
						for _, kp in ipairs(s.Color.Keypoints) do
							local cc = col(kp.Value)
							table.insert(g.c, { kp.Time, cc[1], cc[2], cc[3] })
						end
					end
					local off = s.Offset
					g.off = off and { off.X, off.Y } or { 0, 0 }
					e.grad = g
				end
			end
			for _, s in ipairs(ch:GetChildren()) do
				if s.ClassName == "UICorner" and s.CornerRadius then
					e.r = s.CornerRadius.Scale * math.min(sw, sh) + s.CornerRadius.Offset * (sw / math.max(w, 1e-6))
				end
				if s.ClassName == "UIStroke" and (s.Enabled ~= false) then
					e.border = tostring(s.ApplyStrokeMode):find("Border") ~= nil
					e.stroke, e.strokeW, e.strokeT = col(s.Color), (s.Thickness or 1) * (sw / math.max(w, 1e-6)), s.Transparency or 0
				end
			end
			if ch.ClassName == "ImageLabel" or ch.ClassName == "ImageButton" then
				local id = tostring(ch.Image or ""):match("%d+")
				if id and id ~= "0" then
					e.img = id
					local ro, rs = ch.ImageRectOffset, ch.ImageRectSize
					e.ro = ro and { ro.X, ro.Y } or { 0, 0 }
					e.rs = rs and { rs.X, rs.Y } or { 0, 0 }
					e.imgT = ch.ImageTransparency or 0
					e.imgC = col(ch.ImageColor3)
				end
			end
			if ch.ClassName == "TextLabel" or ch.ClassName == "TextButton" or ch.ClassName == "TextBox" then
				local txt = ch.Text
				local ph = ch.ClassName == "TextBox" and txt == "" and ch.PlaceholderText or nil
				txt = ph or txt
				if txt and txt ~= "" and (ch.TextTransparency or 0) < 1 then
					e.text = txt
					e.tc = col(ph and ch.PlaceholderColor3 or ch.TextColor3)
					e.face = ch:GetAttribute("Prose") and "prose" or ((ch:GetAttribute("Clean") or not ch:GetAttribute("Pixel")) and "ui") or nil
					e.tT = ch.TextTransparency or 0
					local okV, vis = pcall(function()
						return ch.MaxVisibleGraphemes
					end)
					if okV and type(vis) == "number" and vis >= 0 then
						e.vis = vis
					end
					e.scaled = ch.TextScaled and true or false
					e.wrap = ch.TextWrapped and true or false
					for _, s2 in ipairs(ch:GetChildren()) do
						if s2.ClassName == "UITextSizeConstraint" then
							e.maxTs = (s2.MaxTextSize or 100) * (sh / math.max(h, 1e-6))
						end
					end
					e.ts = (ch.TextSize or 14) * (sh / math.max(h, 1e-6))
					e.xa = ch.TextXAlignment and tostring(ch.TextXAlignment):match("[%w]+$") or "Center"
					e.ya = ch.TextYAlignment and tostring(ch.TextYAlignment):match("[%w]+$") or "Center"
					if (ch.TextStrokeTransparency or 1) < 1 then
						e.tsC, e.tsW, e.tsT = col(ch.TextStrokeColor3), 1, ch.TextStrokeTransparency
					end
					for _, s in ipairs(ch:GetChildren()) do
						if s.ClassName == "UIStroke" and s.Enabled ~= false and not e.border then
							e.tsC, e.tsW, e.tsT = col(s.Color), s.Thickness or 1, s.Transparency or 0
							e.stroke = nil
						end
					end
				end
			end
			-- Roblox stretches the background of what covers the safe area to the edges of the glass (Kit.Whole)
			local g = GLASS
			if g and sx <= g[1] + 1 and sy <= g[2] + 1 and sx + sw >= g[1] + g[3] - 1 and sy + sh >= g[2] + g[4] - 1 and not e.text then
				e.x, e.y = math.min(sx, 0), math.min(sy, 0)
				e.w, e.h = math.max(sx + sw, g[5]) - e.x, math.max(sy + sh, g[6]) - e.y
			end
			e.z = ch.ZIndex or 1
			table.insert(out, e)
			local cl = clip
			if ch.ClipsDescendants then
				cl = inter(clip, { sx, sy, sw, sh })
			end
			local up, low = 0, 0 -- (a button rises and sinks by its padding)
			local pad = ch.ClassName == "TextButton" and ch:FindFirstChildOfClass("UIPadding")
			if pad then
				up, low = pad.PaddingTop.Offset, pad.PaddingBottom.Offset
			end
			walk(ch, x, y + up, w, h - up - low, map, cl, out)
		end
	end
end

function SHOT(tag, E, player)
	E.__FIT()
	local cam = E.workspace.CurrentCamera
	local vp = cam.ViewportSize
	local out = {}
	-- the camera projection (z = 0 is the stage plane)
	local c = cam.CFrame.Position
	local tanH = math.tan(math.rad(cam.FieldOfView) / 2)
	local function project(x, y, z)
		local D = c.Z - z
		local k = vp.Y / (2 * D * tanH)
		return vp.X / 2 + (x - c.X) * k, vp.Y / 2 - (y - c.Y) * k, k
	end
	-- arena layers, far to near
	local av = E.workspace:FindFirstChild("ArenaView")
	if av and cam.CameraType == E.Enum.CameraType.Scriptable then
		local parts = {}
		for _, p in ipairs(av:GetChildren()) do
			if p:IsA("BasePart") and p:FindFirstChild("Canvas") then
				table.insert(parts, p)
			end
		end
		table.sort(parts, function(a, b)
			return a.Position.Z < b.Position.Z
		end)
		for _, p in ipairs(parts) do
			local g = p.Canvas
			local cw, ch = p.Size.X * g.PixelsPerStud, p.Size.Y * g.PixelsPerStud
			local lx, ly, k = project(p.Position.X - p.Size.X / 2, p.Position.Y + p.Size.Y / 2, p.Position.Z)
			local f = p.Size.X * k / cw
			local function map(x, y, w, h)
				return lx + x * f, ly + y * f, w * f, h * f
			end
			walk(g, 0, 0, cw, ch, map, { lx, ly, cw * f, ch * f }, out)
		end
	end
	-- billboards (fighters, shots), drawn over the stage
	local boards = {}
	local v2 = E.UDim2.new(0, 0, 0, 0)
	for i, bb in ipairs(E.workspace:GetDescendants()) do
		if bb.ClassName == "BillboardGui" and bb.Enabled ~= false and bb.Adornee then
			table.insert(boards, { bb, i, (bb.AlwaysOnTop and 100 or 0) + bb.Adornee.Position.Z + (bb.StudsOffsetWorldSpace or E.Vector3.new(0, 0, 0)).Z })
		end
	end
	table.sort(boards, function(a, b) -- far to near
		return a[3] == b[3] and a[2] < b[2] or a[3] ~= b[3] and a[3] < b[3]
	end)
	for _, entry in ipairs(boards) do
		local bb = entry[1]
		bb.Size = bb.Size or v2
		do
			local a = bb.Adornee
			local o = bb.StudsOffsetWorldSpace or E.Vector3.new(0, 0, 0)
			local x, y, k = project(a.Position.X + o.X, a.Position.Y + o.Y, a.Position.Z + o.Z)
			local w, h = bb.Size.X.Scale * k + bb.Size.X.Offset, bb.Size.Y.Scale * k + bb.Size.Y.Offset
			local x0, y0 = x - w / 2, y - h / 2
			local function map(gx, gy, gw, gh)
				return x0 + gx, y0 + gy, gw, gh
			end
			walk(bb, 0, 0, w, h, map, nil, out)
		end
	end
	-- screen GUIs in display order
	local guis = {}
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g.ClassName == "ScreenGui" and g.Enabled ~= false then
			E.__RESIZED(g)
			table.insert(guis, g)
		end
	end
	table.sort(guis, function(a, b)
		return (a.DisplayOrder or 0) < (b.DisplayOrder or 0)
	end)
	local function id(x, y, w, h)
		return x, y, w, h
	end
	for _, g in ipairs(guis) do
		local p, z = g.AbsolutePosition, g.AbsoluteSize
		GLASS = g.ClipToDeviceSafeArea == false and { p.X, p.Y, z.X, z.Y, vp.X, vp.Y } or nil
		local mine = {}
		walk(g, p.X, p.Y, z.X, z.Y, id, nil, mine)
		-- (a ScreenGui made by a script sorts by ZIndex over the whole gui, whatever sits in what)
		if g.ZIndexBehavior ~= E.Enum.ZIndexBehavior.Sibling then
			for i, e in ipairs(mine) do
				e.nr = i
			end
			table.sort(mine, function(a, b)
				if a.z ~= b.z then
					return a.z < b.z
				end
				return a.nr < b.nr
			end)
		end
		for _, e in ipairs(mine) do
			table.insert(out, e)
		end
		GLASS = nil
	end
	print("SHOT|" .. enc({ tag = tag, w = vp.X, h = vp.Y, els = out }))
end

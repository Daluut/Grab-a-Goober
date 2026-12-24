--[[
	UI CHECK  (StarterPlayerScripts.Duels.UiCheck)   finds buttons nobody can read or press
	Looks at what is on screen now, the way Roblox draws it (every ScreenGui here sorts by ZIndex over the whole
	screen, so a child with a lower ZIndex than the solid panel it sits in is drawn behind it and never seen).
	  BLANK      a button with no readable word and no icon
	  HIDDEN     words or an icon drawn behind the button or panel they sit in
	  FAINT      words the same colour as what is behind them
	  SMALL TEXT / SMALL BUTTON     under opts.Text / opts.Touch pixels (phones: 14 and 48)
	  OFF SCREEN a button that reaches past the edge
	UiCheck.Scan(root, opts) -> { { Kind, Path, Info } }    opts = { Text = n, Touch = n, Max = n }
	UiCheck.Report(playerGui, opts) prints them. In Studio's command bar, while playing:
	  require(game.Players.LocalPlayer.PlayerScripts.Duels.UiCheck).Report()
]]
local UiCheck = {}

local function shown(o)
	return o:IsA("GuiObject") and o.Visible
end

local function luma(c)
	return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
end

-- how tall the letters really are: the pixel font is one em wide per letter
function UiCheck.TextPixels(t)
	local w, h = t.AbsoluteSize.X, t.AbsoluteSize.Y
	local n = utf8.len(t.Text) or #t.Text
	if not t.TextScaled then
		return t.TextSize or 14
	end
	local cap = 100
	local c = t:FindFirstChildOfClass("UITextSizeConstraint")
	if c then
		cap = c.MaxTextSize
	end
	local size = math.min(h, cap, 100)
	-- (scaled text always wraps in Roblox; a word too long for the box would be broken in two)
	while size > 1 do
		local lines, at = 1, 0
		local fits = true
		for word in string.gmatch(t.Text, "%S+") do
			local len = (utf8.len(word) or #word) * size
			if len > w + 0.5 then
				fits = false
			end
			if at > 0 and at + size + len > w then
				lines += 1
				at = len
			else
				at += (at > 0 and size or 0) + len
			end
		end
		if fits and lines * size <= h + 0.5 then
			return size
		end
		size -= 0.5
	end
	return n > 0 and size or 0
end

local function pathOf(o, root)
	local parts = {}
	while o and o ~= root do
		table.insert(parts, 1, o.Name)
		o = o.Parent
	end
	return table.concat(parts, ".")
end

function UiCheck.Scan(root, opts)
	opts = opts or {}
	local out = {}
	local function add(kind, o, info)
		if #out < (opts.Max or 400) then
			table.insert(out, { Kind = kind, Path = pathOf(o, root), Info = info or "" })
		end
	end
	local view = root.AbsoluteSize
	-- the solid plate next to it that it sits on (a rank number on its medal chip), if any
	local function plate(o)
		local at, mid = nil, o.AbsolutePosition + o.AbsoluteSize / 2
		for _, s in ipairs(o.Parent and o.Parent:GetChildren() or {}) do
			if s ~= o and s:IsA("Frame") and s.Visible and s.BackgroundTransparency < 0.6 and s.ZIndex <= o.ZIndex then
				local a, b = s.AbsolutePosition, s.AbsolutePosition + s.AbsoluteSize
				if mid.X >= a.X and mid.X <= b.X and mid.Y >= a.Y and mid.Y <= b.Y then
					at = s.BackgroundColor3
				end
			end
		end
		return at
	end
	-- walk with the solid things we are inside; returns what readable things were found
	local function walk(o, solids, back, rolls)
		local seen = { Words = 0, Icon = 0, Hidden = 0 }
		if not shown(o) then
			return seen
		end
		local z = o.ZIndex
		local over
		for _, s in ipairs(solids) do
			if s.ZIndex > z then
				over = s
			end
		end
		local solid = (o.BackgroundTransparency or 0) < 0.6
		local isText = (o:IsA("TextLabel") or o:IsA("TextButton")) and #o.Text > 0 and (o.TextTransparency or 0) < 0.9
		local isImage = (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.Image ~= "rbxassetid://0" and (o.ImageTransparency or 0) < 0.9
		if isText then
			if over then
				seen.Hidden += 1
				add("HIDDEN", o, "'" .. o.Text .. "' is behind " .. over.Name)
			else
				seen.Words += 1
				local ground = solid and o.BackgroundColor3 or plate(o) or back
				if ground and math.abs(luma(ground) - luma(o.TextColor3)) < 0.1 and (o.TextStrokeTransparency or 1) > 0.5 and not o:FindFirstChildOfClass("UIStroke") then
					add("FAINT", o, "'" .. o.Text .. "'")
				end
				local px = opts.Text and UiCheck.TextPixels(o)
				if px and px < opts.Text - 0.5 then
					add("SMALL TEXT", o, string.format("%.0fpx '%s'", px, o.Text:sub(1, 40)))
				end
			end
		elseif (isImage or (solid and not o:IsA("GuiButton"))) and not over then
			seen.Icon += 1 -- (a drawn icon is made of little solid frames)
		elseif (isImage or solid) and over and not o:IsA("GuiButton") then
			seen.Hidden += 1
		end
		if solid then
			solids = table.clone(solids)
			table.insert(solids, o)
			back = o.BackgroundColor3
		end
		local slab = o:IsA("GuiButton") and o:FindFirstChild("SkinSlab") -- (Theme.Button: the button's own look, under all it holds)
		if slab then
			solids = table.clone(solids)
			table.insert(solids, slab)
			back = o.BackgroundColor3 -- (its colour is what its words lie on)
		end
		for _, c in ipairs(o:GetChildren()) do
			if c:IsA("GuiObject") and c ~= slab then
				local s = walk(c, solids, back, rolls or o:IsA("ScrollingFrame") or o:GetAttribute("Rolls") == true)
				seen.Words += s.Words
				seen.Icon += s.Icon
				seen.Hidden += s.Hidden
			end
		end
		if o:GetAttribute("Icon") and seen.Icon == 0 and seen.Hidden > 0 then
			add("HIDDEN", o, "the icon is drawn behind what it lies on")
		end
		if o:IsA("GuiButton") and o.Active ~= false then
			local a, p = o.AbsoluteSize, o.AbsolutePosition
			if seen.Words == 0 and seen.Icon == 0 and not o:GetAttribute("Cover") then
				add("BLANK", o, seen.Hidden > 0 and "its words are hidden" or "nothing on it")
			end
			if not o:GetAttribute("Cover") then
				if opts.Touch and math.min(a.X, a.Y) < opts.Touch - 0.5 then
					add("SMALL BUTTON", o, string.format("%.0f x %.0f", a.X, a.Y))
				end
				if not rolls and view.X > 0 and (p.X < root.AbsolutePosition.X - 2 or p.Y < root.AbsolutePosition.Y - 2 or p.X + a.X > root.AbsolutePosition.X + view.X + 2 or p.Y + a.Y > root.AbsolutePosition.Y + view.Y + 2) then
					add("OFF SCREEN", o, "")
				end
			end
		end
		return seen
	end
	for _, c in ipairs(root:GetChildren()) do
		if c:IsA("GuiObject") then
			walk(c, {}, nil)
		end
	end
	return out
end

function UiCheck.Report(pg, opts)
	pg = pg or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local n = 0
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled then
			for _, p in ipairs(UiCheck.Scan(g, opts)) do
				n += 1
				print(string.format("[UI CHECK] %-12s %s.%s  %s", p.Kind, g.Name, p.Path, p.Info))
			end
		end
	end
	print("[UI CHECK] " .. n .. " problem(s) on this screen")
	return n
end

return UiCheck

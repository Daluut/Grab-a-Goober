--[[
	UI THEME  (ModuleScript: StarterPlayerScripts.UI.Theme)
	One place for every colour, font and size the menus use.
	Look: chunky pixel panels in warm wood with parchment frames and brass corner rivets,
	gold for headers and premium, red / blue / green bars with brass end caps.
	Buttons are solid colour blocks with a darker "lip" underneath that presses in.
]]
local Theme = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Theme.C = {
	-- surfaces (darkest -> lightest): warm wood and parchment
	Void = rgb(22, 13, 10),
	Bg = rgb(38, 24, 19),
	Bg2 = rgb(62, 40, 31),
	Panel = rgb(118, 78, 54), -- main wood panel
	Panel2 = rgb(134, 90, 62),
	Inset = rgb(58, 36, 29), -- dark wells inside panels (bars, slots)
	Raised = rgb(156, 108, 74),
	Line = rgb(32, 19, 15), -- the dark pixel outline around everything
	Frame = rgb(228, 202, 166), -- parchment frame
	FrameD = rgb(170, 132, 98),
	-- text
	Text = rgb(255, 246, 228),
	Sub = rgb(232, 208, 174),
	Dim = rgb(168, 134, 106),
	-- accents
	Purple = rgb(168, 104, 224),
	Blue = rgb(58, 140, 236),
	Cyan = rgb(96, 214, 240),
	Gold = rgb(246, 194, 72),
	GoldD = rgb(186, 128, 40),
	Red = rgb(222, 58, 46),
	Green = rgb(96, 196, 80),
	Orange = rgb(240, 140, 48),
	Pink = rgb(240, 96, 150),
}

-- Button colours: { face, lip (darker underside), text }
Theme.Buttons = {
	Green = { rgb(96, 186, 78), rgb(48, 114, 44) },
	Gold = { rgb(236, 186, 66), rgb(160, 108, 30) },
	Blue = { rgb(58, 132, 222), rgb(32, 76, 150) },
	Red = { rgb(210, 62, 48), rgb(130, 30, 26) },
	Purple = { rgb(150, 98, 66), rgb(88, 54, 36) }, -- wood (menu buttons)
	Cyan = { rgb(70, 180, 210), rgb(32, 110, 140) },
	Dark = { rgb(98, 64, 46), rgb(56, 35, 26) },
	Disabled = { rgb(96, 84, 76), rgb(58, 50, 46) },
}

-- Rarity colours (borders, lighting, roll cards)
Theme.Rarity = {
	Common = rgb(176, 182, 204),
	Uncommon = rgb(92, 214, 116),
	Rare = rgb(70, 150, 255),
	Epic = rgb(176, 96, 255),
	Legendary = rgb(255, 190, 50),
	Mythical = rgb(255, 60, 110),
}

-- Fonts: pixel font for the whole interface; pick the first that exists on this Roblox build
local function font(...)
	for _, name in ipairs({ ... }) do
		local ok, f = pcall(function()
			return Enum.Font[name]
		end)
		if ok and f then
			return f
		end
	end
	return Enum.Font.SourceSans
end
Theme.F = {
	Pixel = font("Arcade", "Code"),
	Body = font("Arcade", "Code"),
	Fallback = font("GothamBold", "SourceSansBold"),
}

-- Type scale in px at 1080p (the App's UIScale handles other screen sizes)
Theme.T = { Hero = 72, H1 = 44, H2 = 32, H3 = 26, Body = 22, Small = 18, Tiny = 15 }

Theme.Border = 3 -- pixel outline thickness
Theme.NavHeight = 74
Theme.SideWidth = 200 -- the menu sidebar on the left
Theme.TopInset = 74 -- content starts below the nav bar

function Theme.RarityColor(name)
	return Theme.Rarity[name] or Theme.C.Sub
end

function Theme.Darker(c, f)
	f = f or 0.7
	return Color3.new(c.R * f, c.G * f, c.B * f)
end

function Theme.Lighter(c, f)
	return c:Lerp(Color3.new(1, 1, 1), f or 0.2)
end

return Theme

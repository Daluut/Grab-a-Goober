--[[
	UI THEME  (ModuleScript: StarterPlayerScripts.UI.Theme)
	One place for every colour, font and size the menus use.
	Look: chunky 16-bit pixel panels - deep indigo/navy surfaces, hard square borders with corner rivets,
	gold frames for headers and premium, purple / electric blue / cyan accents, red for danger.
	Buttons are solid colour blocks with a darker "lip" underneath that presses in.
]]
local Theme = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Theme.C = {
	-- surfaces (darkest -> lightest)
	Void = rgb(8, 7, 20),
	Bg = rgb(14, 12, 32),
	Bg2 = rgb(22, 19, 48),
	Panel = rgb(44, 36, 98), -- main indigo panel
	Panel2 = rgb(56, 46, 120),
	Inset = rgb(30, 25, 68), -- wells inside panels (bars, slots)
	Raised = rgb(72, 60, 146),
	Line = rgb(16, 12, 36), -- the dark pixel outline around everything
	Frame = rgb(255, 196, 64), -- gold frame
	FrameD = rgb(178, 118, 30),
	-- text
	Text = rgb(246, 244, 255),
	Sub = rgb(178, 170, 226),
	Dim = rgb(116, 108, 168),
	-- accents
	Purple = rgb(150, 92, 255),
	Blue = rgb(64, 132, 245),
	Cyan = rgb(70, 225, 255),
	Gold = rgb(255, 204, 72),
	GoldD = rgb(196, 140, 30),
	Red = rgb(232, 64, 76),
	Green = rgb(76, 196, 92),
	Orange = rgb(255, 140, 40),
	Pink = rgb(255, 80, 170),
}

-- Button colours: { face, lip (darker underside), text }
Theme.Buttons = {
	Green = { rgb(84, 196, 94), rgb(40, 128, 56) },
	Gold = { rgb(236, 190, 60), rgb(168, 118, 26) },
	Blue = { rgb(64, 132, 245), rgb(34, 78, 170) },
	Red = { rgb(226, 64, 76), rgb(146, 30, 44) },
	Purple = { rgb(122, 84, 230), rgb(74, 46, 160) },
	Cyan = { rgb(52, 196, 230), rgb(24, 120, 160) },
	Dark = { rgb(62, 54, 120), rgb(34, 28, 74) },
	Disabled = { rgb(70, 68, 92), rgb(42, 40, 58) },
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

--[[
	UI THEME  (ModuleScript: StarterPlayerScripts.UI.Theme)
	One place for every colour, font and size the menus use.
	Look: a dark, atmospheric pixel-art game UI - deep charcoal and dark navy surfaces, muted purple shadows,
	electric blue highlights, cyan selection, restrained red for danger and gold for rare rewards.
	Crisp 1-2 px pixel borders with corner brackets; Press Start 2P headings, Arcade for labels.
	Buttons are solid colour blocks with a darker "lip" underneath that presses in.
]]
local Theme = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Theme.C = {
	-- surfaces (darkest -> lightest): deep charcoal, dark navy, muted purple shadow
	Void = rgb(8, 8, 13),
	Bg = rgb(14, 14, 21), -- charcoal (screen background, nav bar)
	Bg2 = rgb(19, 21, 34),
	Panel = rgb(22, 27, 46), -- dark navy panel
	Panel2 = rgb(29, 35, 60),
	Inset = rgb(12, 14, 25), -- wells inside panels (bars, slots)
	Raised = rgb(38, 46, 78), -- hover / selected surface
	Line = rgb(5, 5, 10), -- the 1-2 px pixel outline around everything
	Frame = rgb(58, 66, 104), -- panel border (cool steel navy)
	FrameD = rgb(40, 32, 66), -- muted purple shadow edge
	Shadow = rgb(46, 30, 72), -- purple drop shadow under headings and panels
	-- text
	Text = rgb(232, 236, 248),
	Sub = rgb(146, 156, 190),
	Dim = rgb(86, 94, 128),
	-- accents (restrained: blue / cyan for interaction, red danger, gold rewards)
	Purple = rgb(126, 86, 214),
	Blue = rgb(62, 130, 255), -- electric blue highlight
	Cyan = rgb(86, 232, 255), -- selection
	Gold = rgb(255, 202, 86),
	GoldD = rgb(186, 128, 38),
	Red = rgb(232, 58, 74),
	Green = rgb(92, 214, 128),
	Orange = rgb(255, 146, 64),
	Pink = rgb(255, 84, 176),
}

-- Button colours: { face, lip (darker underside) }; faces stay dark, the accent is the edge and text
Theme.Buttons = {
	Green = { rgb(30, 92, 74), rgb(14, 46, 40) },
	Gold = { rgb(120, 84, 26), rgb(62, 40, 12) },
	Blue = { rgb(34, 66, 140), rgb(16, 32, 76) },
	Red = { rgb(128, 30, 44), rgb(62, 14, 24) },
	Purple = { rgb(66, 44, 120), rgb(32, 20, 62) },
	Cyan = { rgb(24, 98, 124), rgb(10, 48, 64) },
	Dark = { rgb(30, 36, 60), rgb(14, 16, 30) },
	Disabled = { rgb(30, 31, 40), rgb(16, 16, 22) },
}

Theme.ButtonEdge = {
	Green = rgb(92, 214, 128), Gold = rgb(255, 202, 86), Blue = rgb(62, 130, 255), Red = rgb(232, 58, 74),
	Purple = rgb(150, 106, 240), Cyan = rgb(86, 232, 255), Dark = rgb(70, 80, 124),
}

-- Rarity colours (borders, lighting, roll cards)
Theme.Rarity = {
	Common = rgb(160, 166, 184), -- grey
	Uncommon = rgb(92, 214, 116), -- green
	Rare = rgb(62, 140, 255), -- blue
	Epic = rgb(170, 96, 255), -- purple
	Legendary = rgb(255, 196, 60), -- gold
	Mythical = rgb(255, 64, 200), -- magenta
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
	Pixel = font("Arcade", "Code"), -- labels, buttons, numbers
	Body = font("Arcade", "Code"),
	Fallback = font("GothamBold", "SourceSansBold"),
}
-- Headings and the logo use Press Start 2P (a pixel font in Roblox's font library); Arcade for everything else.
local okHead, headFace = pcall(function()
	return Font.new("rbxasset://fonts/families/PressStart2P.json")
end)
Theme.HeadingFace = okHead and headFace or nil
-- Make a TextLabel a pixel heading (falls back to the Arcade font if the face is missing)
function Theme.Heading(label)
	if Theme.HeadingFace then
		pcall(function()
			label.FontFace = Theme.HeadingFace
		end)
	end
	return label
end

-- Type scale in px at 1080p (the App's UIScale handles other screen sizes)
Theme.T = { Hero = 72, H1 = 44, H2 = 32, H3 = 26, Body = 22, Small = 18, Tiny = 15 }

Theme.Border = 3 -- pixel outline thickness
Theme.NavHeight = 74
Theme.SideWidth = 0 -- (the menu nav is a bar across the top now)
Theme.TopInset = 112 -- the nav bar's height under Roblox's top bar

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

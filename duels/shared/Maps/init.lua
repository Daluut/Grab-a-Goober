--[[
	MAPS  (ReplicatedStorage.Duels.Maps)   every stage, one module per map (children of this module)
	Each map module returns:
	  Id, Name, Tagline, Order, Training (only for TRAINING), Home = { fighter names whose arcade stage it is }
	  Rulesets = { Duel = true, Knockout = true }
	  Art = { Atlas = image id (0 = not uploaded: flat-colour stand-ins in Palette), plus the atlas rects
	          Sky Mid Floor Cloud Fog (the shared ART_SPEC layout unless a map says otherwise) }
	  Palette = { Sky = { 6 colours, top to bottom }, Mid, Floor = { top, edge, under }, Accent, Backdrop, Underfloor }
	  Preview = { Thumb = image id (0 = drawn from the palette) }   Music, Ambience = sound ids (0 = silent)
	  Duel = { HalfWidth, FloorY, Spawns, Platforms = {} }   (Ranked duels are flat with walls)
	  Knockout = { HalfWidth, Platforms = { { X, Y, W } } }   the KNOCKOUT stage: a floor HalfWidth each side of the
	             centre with open edges, and thin platforms you can jump up through and drop down through
	  Scenery = { shapes }   what is drawn while Atlas = 0 (Duels.Scenery: Disc, Ridge, Blocks, Trees, Gate, Pagoda...)
	  Effects = { { Kind = "Petals" | "Embers" | "Glow" | "Rain" | "Snow" | "Fireflies" | "Sparks" | "Stars", ... } }
	  Hazards = {}   (off by default; Phase 7)
	The server builds collision from Duel; the client draws from Art / Palette / Effects.

	Maps.Get(id) -> map (the default for an unknown id)   Maps.Valid(id) -> bool   Maps.List(opts) -> { maps }
	  opts: { Training = true } includes the practice hall; otherwise only fight stages, by Order
	Maps.HomeOf(fighterName) -> map id   Maps.Default
]]
local Maps = { Default = "LanternShrine", ById = {} }

for _, m in ipairs(script:GetChildren()) do
	if m:IsA("ModuleScript") then
		local d = require(m)
		Maps.ById[d.Id] = d
	end
end

function Maps.Valid(id)
	return type(id) == "string" and Maps.ById[id] ~= nil
end

function Maps.Get(id)
	return Maps.ById[id] or Maps.ById[Maps.Default]
end

function Maps.List(opts)
	local out = {}
	for _, m in pairs(Maps.ById) do
		if not m.Training or (opts and opts.Training) then
			table.insert(out, m)
		end
	end
	table.sort(out, function(a, b)
		return a.Order < b.Order
	end)
	return out
end

function Maps.HomeOf(name)
	for _, m in pairs(Maps.ById) do
		for _, h in ipairs(m.Home or {}) do
			if h == name then
				return m.Id
			end
		end
	end
	return Maps.Default
end

return Maps

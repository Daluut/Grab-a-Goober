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

	PAINTED stages: Art = { Atlas, Painted = true, Sky = the whole painting, Floor = the strip under the feet, FeetRow,
	  SkyTop } and the Effects' pixel coordinates are the painting's (Maps.Layout gives the stand-in layout until uploaded)
	Maps.Get(id) -> map (the default for an unknown id)   Maps.Valid(id) -> bool   Maps.List(opts) -> { maps }
	  opts: { Training = true } includes the practice hall; otherwise only fight stages, by Order
	Maps.HomeOf(fighterName) -> map id   Maps.Default
]]
local Maps = { Default = "LanternShrine", ById = {} }
-- a PAINTED stage (Art.Painted: tools/painted_maps.py) with no atlas yet is drawn as it was before (Before = { Art,
-- Effects, Thumb }: its previous uploaded art), or else in the hand-drawn stages' layout with its Scenery stand-in
Maps.StandIn = { Atlas = 0, Sky = { 0, 0, 576, 256 }, Mid = { 0, 256, 576, 192 }, Floor = { 0, 448, 576, 64 }, Cloud = { 576, 0, 448, 40 }, Fog = { 576, 40, 448, 24 }, FeetRow = 9, SkyTop = 195 }

local function waiting(map)
	return map.Art.Painted and (tonumber(map.Art.Atlas) or 0) == 0
end

-- the art to draw a map with (its Art, or what stands in until its painting is uploaded)
function Maps.Layout(map)
	if waiting(map) then
		return map.Before and map.Before.Art or Maps.StandIn
	end
	return map.Art
end

-- the animated effects that go with that art
function Maps.EffectsOf(map)
	if waiting(map) then
		return map.Before and map.Before.Effects or {}
	end
	return map.Effects or {}
end

-- the stage-select thumbnail id (0 = none yet)
function Maps.ThumbOf(map)
	local t = tonumber(map.Preview and map.Preview.Thumb) or 0
	if t == 0 and waiting(map) and map.Before then
		return tonumber(map.Before.Thumb) or 0
	end
	return t
end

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

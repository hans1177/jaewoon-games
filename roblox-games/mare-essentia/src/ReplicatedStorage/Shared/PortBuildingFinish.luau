--!nonstrict
-- Render-only finishes for placed, registered architecture. No geometry, collision or asset-ID changes.
local BuildingFinish = {}

-- Roblox-specific color and material values come from the scene entry point.
function BuildingFinish.create(C, Material)
	local Finish = {}

	-- 원본 GLB의 재질 이름·선형 RGB를 대조한 등록 원본에만 적용한다. 기존 ColorMap이 있는 재질은 포함하지 않는다.
	local sourceProfiles = {}
	local function profile(keys, entries)
	 for _, k in keys do sourceProfiles[k] = entries end
	end
	profile({ "havana_house_1" }, {
	 window = { "window", C(255, 255, 255) },
	})
	profile({ "london_bld_tannery", "london_house_3" }, {
	 plaster = { "plaster", C(158, 154, 119) },
	 rooftiles = { "roof", C(33, 88, 96) },
	 stone = { "stone", C(79, 81, 87) },
	 stone_dark = { "stone", C(99, 107, 118) },
	 stone_light = { "stone", C(117, 127, 132) },
	 windows = { "window", C(47, 47, 47) },
	 wood = { "timber", C(98, 66, 38) },
	 wood_light = { "timber", C(127, 86, 50) },
	 wood_side = { "timber", C(151, 131, 89) },
	})
	profile({ "london_construction_kit" }, {
	 brick_wheelbarrow = { "brick", C(142, 111, 82) },
	 foundation_stone = { "stone", C(191, 182, 168) },
	 lime_mortar = { "stone", C(191, 182, 168) },
	 oak_beam_stack = { "timber", C(142, 111, 82) },
	 oak_plan_table = { "timber", C(142, 111, 82) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 three_level_oak_scaffold = { "timber", C(142, 111, 82) },
	 weathered_oak_scaffold = { "timber", C(142, 111, 82) },
	})
	profile({ "london_diplomacy_1", "london_diplomacy_2" }, {
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_flag_foot = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_diplomacy_3" }, {
	 central_stone_approach = { "stone", C(208, 197, 177) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_flag_foot = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_house_1" }, {
	 stone = { "stone", C(79, 81, 87) },
	 stone_dark = { "stone", C(99, 107, 118) },
	 stone_light = { "stone", C(117, 127, 132) },
	 wood = { "timber", C(98, 66, 38) },
	 wood_side = { "timber", C(151, 131, 89) },
	})
	profile({ "london_house_2" }, {
	 stone = { "stone", C(79, 81, 87) },
	 stone_dark = { "stone", C(99, 107, 118) },
	 stone_light = { "stone", C(117, 127, 132) },
	 wood = { "timber", C(98, 66, 38) },
	 wood_light = { "timber", C(127, 86, 50) },
	 wood_side = { "timber", C(151, 131, 89) },
	})
	profile({ "london_landmark_base" }, {
	 lightwood = { "timber", C(209, 209, 209) },
	 stone = { "stone", C(221, 242, 245) },
	})
	profile({ "london_landmark_full" }, {
	 bridge_stone_arch = { "stone", C(170, 166, 158) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 mottled_river_stone = { "stone", C(170, 166, 158) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 pier_stone_collar = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_parapet = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_palace" }, {
	 arch_springing_post = { "timber", C(208, 197, 177) },
	 black_iron = { "metal", C(68, 70, 72) },
	 ceremonial_stone_arch = { "stone", C(208, 197, 177) },
	 gatehouse_stone_lintel = { "entry", C(208, 197, 177) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 processional_stone_pavement = { "stone", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_flag_foot = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 tudor_turret_central_lead_mullion = { "window", C(68, 70, 72) },
	 tudor_turret_continuous_stone_band = { "stone", C(208, 197, 177) },
	 tudor_turret_dark_leaded_glazing = { "glass", C(115, 144, 153) },
	 tudor_turret_stone_mullion_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_scholar_3" }, {
	 copper_observatory_dome = { "metal", C(136, 160, 147) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 iron_railing_upright = { "metal", C(73, 76, 79) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_academy_approach = { "stone", C(208, 197, 177) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	 weathered_observatory_copper = { "metal", C(136, 160, 147) },
	 wrought_iron = { "metal", C(73, 76, 79) },
	})


	local function normalName(name)
		return name:gsub("(%l)(%u)", "%1_%2"):lower():gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	end

	local function contains(name, tokens)
		for _, token in tokens do
			if name:find(token, 1, true) then return true end
		end
		return false
	end

	local glassNames = { "glazing", "leaded_glass", "windowpane", "window_pane", "glass_panel", "window_glass", "glass" }
	local frameNames = { "shutter", "mullion", "window_trim", "window_frame", "window_sill", "window_leading",
		"window_surround", "door_trim", "door_jamb", "door_frame", "lintel", "sash", "louver", "jalousie" }
	local metalNames = { "hinge", "latch", "iron", "metal", "bronze", "copper", "hardware", "brass", "wrought", "doorknob" }
	local entryNames = { "door_panel", "door_leaf", "door_frame", "doorway", "entrance", "entry", "door", "gate" }
	local roofNames = { "roof_tile", "rooftile", "roof", "shingle", "terracotta", "eaves", "ridge_cap", "slate_tile" }
	local timberNames = { "timber", "wood", "plank", "beam", "oak", "railing", "rafter", "joist", "half_timber", "woodwork" }
	local stoneNames = { "stone", "masonry", "foundation", "plinth", "column", "pillar", "stair", "architrave", "arch", "granite", "marble", "quoin", "buttress" }
	local plasterNames = { "plaster", "stucco", "limewash", "wall_white", "wall_cream", "beige" }
	local brickNames = { "brick", "english_bond" }
	local windowNames = { "window" }
	local fabricNames = { "awning", "canvas", "cloth", "fabric" }

	local function roleFor(name)
		if contains(name, fabricNames) then return "fabric" end
		if contains(name, glassNames) then return "glass" end
		if contains(name, metalNames) then return "metal" end
		if contains(name, frameNames) then
			return if contains(name, stoneNames) then "stone_frame" else "frame"
		end
		-- Stone architraves/entry lintels are not wooden doors.
		if name:find("foundation", 1, true) or name:find("plinth", 1, true) then return "foundation" end
		if contains(name, roofNames) and not contains(name, timberNames) then return "roof" end
		if contains(name, plasterNames) then return "plaster" end
		if contains(name, brickNames) then return "brick" end
		if contains(name, stoneNames) and not contains(name, timberNames) then return "stone" end
		if contains(name, entryNames) then return "entry" end
		if contains(name, windowNames) then return "window" end
		if contains(name, timberNames) then return "timber" end
		if name:match("^wall_") or name:match("_wall$") or name == "wall" or name == "facade" or name == "exterior_wall" or name == "wall_panel" then return "wall" end
		return nil
	end

	function Finish.isBuilding(kind, asset)
		if kind ~= "Town" and kind ~= "Castle" then return false end
		local name = normalName(asset)
		if kind == "Castle" then
			return not contains(name, { "flag", "banner", "ground", "rock", "tree", "plant", "cargo", "cart" })
		end
		if sourceProfiles[asset] then return true end
		return contains(name, { "house", "church", "temple", "palace", "guild", "landmark", "tower", "civic", "_bld_",
			"_bank_", "_trade_", "_tavern_", "_diplomacy_", "_scholar_", "wall", "roof", "window", "door", "arch",
			"fort", "gate", "bridge", "column", "stairs", "chapel", "eastasia_", "windmill", "market_stall", "warehouse", "lighthouse", "shrine" })
	end

	local function exactEntry(profile, name)
		local base = name:gsub("_%d+$", "")
		local hit = profile[name] or profile[base]
		if hit then return hit end
		-- Importer can prefix a material name with its owning mesh/node. Only unique suffixes count.
		local found
		for alias, value in profile do
			if name:sub(-#alias - 1) == "_" .. alias or base:sub(-#alias - 1) == "_" .. alias then
				if found and found ~= value then return nil end
				found = value
			end
		end
		return found
	end

	local function resolve(model, p, asset, profile)
		local name = normalName(p.Name)
		local base = name:gsub("_%d+$", "")
		local annotated = roleFor(base)
		local entry = profile and exactEntry(profile, name)
		if entry then
			-- Explicit shape names override the surface's role, e.g. oak used by a door leaf.
			return annotated or entry[1], entry[2], true
		end
		local parent = p.Parent
		-- A name-only fallback never supplies permission to tint protected PBR.
		-- Do not treat an arbitrary part of a whole house as the same material.
		if annotated then return annotated, nil, false end
		if parent and parent ~= model then
			local partContainer = normalName(parent.Name):gsub("_%d+$", "")
			local matched = profile and exactEntry(profile, partContainer)
			-- A multi-piece parent can have inherited material names of its own. Use its name only when it owns one part.
			if matched and #parent:GetChildren() == 1 then return matched[1], matched[2], true end
		end
		if asset == "house" and (base == "house" or base == "meshpart" or base == "part") then
			return "wall", nil, false -- registered generic one-material house shell only
		end
		return nil, nil, false
	end

	local function neutral(c)
		local low = math.min(c.R, c.G, c.B)
		return low >= 0.33 and math.max(c.R, c.G, c.B) - low <= 0.11
	end

	-- These registered Kenney panels are two real masonry slots, not wood or glass.
	-- The single flat wall, recessed reveal, and projecting surround receive separate finishes.
	local kitFaces = {
		kenney_grey_wall_01 = "wall",
		kenney_grey_arch_01 = "stone_frame",
		kenney_grey_window_round_01 = "stone_frame",
		kenney_grey_window_round_long_01 = "stone_frame",
		kenney_grey_window_round_sill_01 = "stone_frame",
		kenney_grey_window_narrow_01 = "stone_frame",
		kenney_grey_window_square_01 = "stone_frame",
		kenney_grey_door_round_01 = "stone_frame",
		kenney_grey_door_square_01 = "stone_frame",
	}
	local function kitRole(asset, name)
		local role = kitFaces[asset]
		if not role then return nil end
		local part = normalName(name):gsub("_%d+$", "")
		if part == "dark_stone" or part:sub(-11) == "_dark_stone" then return "stone_reveal" end
		return role
	end

	local function finishStyle(role, original, wall, roof, climate, material)
		if role == "foundation" then
			return (original or wall):Lerp(if climate == "dry" then C(151,112,75) else C(73,78,85), 0.72), Material.Cobblestone
		elseif role == "stone_frame" or role == "stone_reveal" then
			local recessed = role == "stone_reveal"
			local stone = if climate == "dry" then C(221, 185, 140)
				elseif climate == "clay" then C(230, 210, 177) else C(204, 201, 190)
			local shade = if climate == "north" then C(101, 103, 105) else C(115, 90, 69)
			return if recessed then shade:Lerp(wall, 0.11) else stone:Lerp(wall, 0.14),
				if climate == "dry" then Material.Sandstone else Material.Limestone
		elseif role == "glass" then
			return original or C(122, 154, 164), Material.Glass
		elseif role == "window" or role == "frame" then
			-- Keep an opaque painted shutter opaque; only explicit glass/glazing uses Glass.
			return if role == "window" then (original or C(62, 77, 81)):Lerp(C(61, 85, 91), 0.48)
				else original or C(101, 71, 48):Lerp(roof, 0.36), Material.Wood
		elseif role == "entry" then
			return original or C(104, 60, 36):Lerp(roof, 0.24), Material.WoodPlanks
		elseif role == "roof" then
			local tile = if climate == "north" then C(56, 73, 86) elseif climate == "clay" then C(151, 63, 38) else C(173, 121, 79)
			return (original or roof):Lerp(roof, 0.42):Lerp(tile, if math.abs(wall.R-roof.R)+math.abs(wall.G-roof.G)+math.abs(wall.B-roof.B) < 0.36 then 0.62 else 0.12),
				if climate == "clay" then Material.ClayRoofTiles
				elseif climate == "dry" then Material.Sandstone else Material.RoofShingles
		elseif role == "timber" then
			return original or C(125, 89, 57):Lerp(wall, 0.12), Material.WoodPlanks
		elseif role == "brick" then
			return (original or C(146, 82, 60)):Lerp(C(160, 91, 67), 0.30):Lerp(wall, 0.18), Material.Brick
		elseif role == "plaster" then
			return (original or wall):Lerp(wall, 0.40), Material.Plaster
		elseif role == "stone" then
			local surrounding = if climate == "dry" then C(191, 159, 117)
				elseif climate == "clay" then C(183, 151, 115) else C(161, 139, 110)
			return (original or surrounding):Lerp(surrounding, 0.34):Lerp(wall, 0.12),
				if climate == "dry" then Material.Sandstone else Material.Limestone
		elseif role == "wall" then
			return wall, if climate == "north" then Material.Brick else Material.Plaster
		elseif role == "metal" then
			return original or C(87, 78, 66), Material.Metal
		elseif role == "fabric" then
			return original or C(174, 101, 62):Lerp(roof, 0.48), Material.Fabric
		end
		return original or wall, material
	end

	function Finish.apply(model, p, kind, asset, wall, roof, climate, assemblyTint)
		if p.Transparency >= 0.95 or p.Material == Material.Neon or p.MaterialVariant ~= "" then return false end
		if p:IsA("MeshPart") and p.TextureID ~= "" then return false end
		for _, child in p:GetChildren() do
			if (child:IsA("SpecialMesh") and child.TextureId ~= "")
				or ((child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "") then return false end
		end
		local surface = p:FindFirstChildOfClass("SurfaceAppearance")
		local role, original, exact = resolve(model, p, asset, if kind == "Town" then sourceProfiles[asset] else nil)
		-- An existing authored PBR map wins, including texture slots baked by the importer.
		local panel = if kind == "Town" and not surface then kitRole(asset, p.Name) else nil
		if panel then
			role, original = panel, nil
			wall = assemblyTint or wall
		end
		if not role then return false end
		-- If an ordinary game script cannot read a map, preserve it unless the exact registered
		-- source and exact part name prove it had no authored color map. Never remove/write a map.
		if surface then
			local ok, hasColorMap = pcall(function() return surface.ColorMap ~= "" end)
			if (ok and hasColorMap) or (not ok and not exact) or not neutral(surface.Color) then return false end
		else
			-- Named legacy parts can arrive as gray stone, slate, glass or concrete rather than plastic.
			-- Don't override an already authored brown/green/blue finish or a dark shadow lining.
			if not neutral(p.Color) and not (p.Color == wall or p.Color == roof) then
				-- 색만 남은 수입 부재는 원색과 반사율을 유지하고 바탕 재질만 복구한다.
				if p.Material ~= Material.Plastic and p.Material ~= Material.SmoothPlastic then return false end
				if role == "glass" or role == "stone_reveal" then return false end
				local _, base = finishStyle(role, original, wall, roof, climate, p.Material)
				if base == p.Material then return false end
				p.Material = base
				return true
			end
			local material = p.Material
			if material == Material.Glass and role ~= "glass" then return false end
			if material == Material.Metal and role ~= "metal" then return false end
		end
		local paint, material = finishStyle(role, original, wall, roof, climate, p.Material)
		p.Color = paint
		p.Reflectance = if material == Material.Glass then 0.035 elseif material == Material.Metal then 0.018 else 0
		if surface then
			surface.Color = paint -- all normal/roughness/metalness maps and opacity remain unchanged
		else
			p.Material = material
		end
		return true
	end

	return Finish
end

return BuildingFinish

--!nonstrict
-- Facility form is separate from residential lot selection. It never changes entry routes or progression.
local Facade = {}

-- The street is at +Z for a negative-Z lot. All three verified Istanbul trade originals
-- have the same open portico at -Z and a solid rear wall at +Z. Preserve every other
-- original's authored facing and London's existing turn.
function Facade.originalNeedsHalfTurn(portId: string, assetName: string, lotZ: number): boolean
	return lotZ < 0 and (portId == "london" or (portId == "istanbul"
		and (assetName == "istanbul_trade_1" or assetName == "istanbul_trade_2" or assetName == "istanbul_trade_3")))
end

local profiles = {
	trade = { "exchange", 1.12, 1.00, 0.77, "low", "market", 1.00 },
	board = { "inn", 1.01, 1.08, 1.06, "steep", "shuttered", 0.32 },
	route = { "harbor_office", 0.86, 0.90, 0.94, "lookout", "signal", 0.40 },
	harbor = { "bank", 0.94, 1.06, 0.92, "pediment", "tall", 0.44 },
	market = { "guild", 1.09, 1.02, 1.01, "cross", "gallery", 0.68 },
	tech = { "study", 0.83, 0.94, 1.08, "lantern", "narrow", 0.34 },
	codex = { "library", 1.20, 1.07, 0.84, "clerestory", "reading", 0.52 },
}

-- Width, sill height, opening height and distance along a side by visit role.
-- These are presentation only; the pre-existing collision slab is kept on both sides.
local sideWindows = {
	market = { 0.29, 0.28, 0.30, 0.11 },
	shuttered = { 0.20, 0.33, 0.39, -0.08 },
	signal = { 0.13, 0.45, 0.30, 0.13 },
	tall = { 0.15, 0.21, 0.50, 0.04 },
	gallery = { 0.26, 0.31, 0.40, -0.09 },
	narrow = { 0.11, 0.44, 0.43, -0.16 },
	reading = { 0.24, 0.39, 0.32, 0.00 },
}

local function archFamily(style)
	local form = (style.house or {}).form
	if style.kit == "eastasia" then return "eaved" end
	if form == "flat" or form == "courtyard" or form == "carved" then return "terraced" end
	if form == "stilt" then return "raised" end
	return "pitched"
end

function Facade.plan(tab, width, depth, floors, style)
	local role = profiles[tab]
	if not role then return nil end
	local family = archFamily(style)
	local w, d = math.clamp(width * role[2], 11, 34), math.clamp(depth * role[3], 9, 23)
	-- Village layout spec: person ~5.5 studs, visible doorway 7–8 studs.
	-- Maintain the exact lot width/depth; leave sufficient masonry for lintel/keystone.
	local h = math.clamp((6.2 + 2.38 * (floors - 1)) * role[4], 8.8, 13.5)
	local doorH = math.clamp(h * (if role[1] == "exchange" then 0.66 else 0.56), 7, 8)
	doorH = math.min(doorH, h - 0.9)
	local gap = math.clamp(w * role[7] * 0.43, 2.65, 7.8)
	local eave = if family == "eaved" then 2.0 elseif family == "raised" then 1.50 else 0.92
	local roof = role[5]
	local pitch = math.clamp(style.roofPitch or 0.75, 0.35, 1.30)
	return { role = role[1], width = w, depth = d, height = h, entry = gap, entryHeight = doorH, family = family,
		roof = roof, windows = role[6], eave = eave, rise = math.clamp(d * pitch * 0.30, 1.3, 5.8),
		lift = if family == "raised" then 2.15 else 0 }
end

-- Use the existing region palette and material. Standard Roblox surfaces remain lightweight.
-- Context parts create the actual shell; imported roofs (where appropriate) replace only their counterpart.
function Facade.build(context)
	-- Engine constructors are supplied by the live scene, like other presentation helpers.
	local platform = context.platform
	local Instance, Vector3, CFrame = platform.Instance, platform.Vector3, platform.CFrame
	local Color3, Enum = platform.Color3, platform.Enum
	local p = Facade.plan(context.tab, context.width, context.depth, context.floors, context.style)
	if not p then return nil end
	local root = Instance.new("Model")
	root.Name = "VisitFacility_" .. context.tab
	root.Parent = context.parent
	local V, F = Vector3.new, CFrame.new
	local w, d, h = p.width, p.depth, p.height
	local f, pos, lift = context.front, context.position, p.lift
	local t = context.wall
	local roofColor, street, style = context.roof, context.style.street, context.style
	local stone = style.mat or Enum.Material.Brick
	local architecture = style.house or {}
	local roofMaterial = architecture.roofMat or stone
	local trimMaterial = architecture.trimMat or stone
	local entryFrameMaterial = architecture.entryMat or stone
	local wood = Enum.Material.WoodPlanks
	local trim = t:Lerp(style.walls[2] or style.walls[1], 0.72):Lerp(Color3.fromRGB(221, 195, 154), 0.24)
	local recess = t:Lerp(Color3.fromRGB(29, 23, 19), 0.73)
	local shutter = roofColor:Lerp(Color3.fromRGB(79, 53, 39), 0.50)
	local glass = Color3.fromRGB(48, 65, 68)
	local function point(x, y, z) return pos + V(x, y, f * z) end
	local function block(name, x, y, z, sx, sy, sz, color, material, structural, roll)
		local cf = F(point(x, y, z))
		if roll then cf *= CFrame.Angles(0, 0, roll) end
		local b = context.part(root, V(sx, sy, sz), cf, color, material)
		b.Name = name
		if not structural then b.CanCollide = false; b.CanTouch = false; b.CanQuery = false end
		return b
	end
	local slab = block("FacilityFoundation", 0, lift + 0.13, 0, w + 0.48, 0.30, d + 0.48, street, stone, true)
	local wall = h - 0.18
	local sidePlan = sideWindows[p.windows] or sideWindows.reading
	for _, side in { -1, 1 } do
		local centerX = side * (w / 2 - 0.20)
		local sideWall = block("FacilitySideWall", centerX, lift + wall / 2, 0, 0.40, wall, d, t, stone, true)
		local ww = math.clamp(d * sidePlan[1], 1.15, 3.8)
		local y, hh = wall * sidePlan[2], wall * sidePlan[3]
		local z = d * sidePlan[4]
		if not context.mobile then
			-- Preserve the exact collision/touch/query volume. Segment only the rendered wall.
			sideWall.Transparency = 1
			local function panel(y0, y1, z0, z1)
				block("FacilitySideWallMasonry", centerX, lift + (y0 + y1) / 2, (z0 + z1) / 2,
					0.40, y1 - y0, z1 - z0, t, stone, false)
			end
			panel(0, wall, -d / 2, z - ww / 2)
			panel(0, wall, z + ww / 2, d / 2)
			panel(0, y, z - ww / 2, z + ww / 2)
			panel(y + hh, wall, z - ww / 2, z + ww / 2)
		end
		-- Mobile keeps its original solid wall and uses only a pane and sill.
		-- The pane fits inside the same foundation and adds no clickable or collidable geometry.
		local paneX = side * (w / 2 + (if context.mobile then 0.04 else -0.09))
		block("FacilitySideWindowInset", paneX, lift + y + hh / 2, z, 0.07, hh, ww, glass, Enum.Material.Glass, false)
		block("FacilitySideWindowSill", side * (w / 2 + 0.08), lift + y, z, 0.28, 0.21, ww + 0.24,
			trim, trimMaterial, false)
		if not context.mobile then
			block("FacilitySideWindowLintel", side * (w / 2 + 0.025), lift + y + hh, z, 0.17, 0.19, ww + 0.22,
				trim, trimMaterial, false)
			if p.windows == "shuttered" then
				for _, endSign in { -1, 1 } do
					block("FacilitySideWindowShutter", side * (w / 2 + 0.055), lift + y + hh / 2,
						z + endSign * ww * 0.65, 0.10, hh * 0.88, ww * 0.30, shutter, wood, false)
				end
			elseif p.windows ~= "market" then
				block("FacilitySideWindowMullion", side * (w / 2 - 0.015), lift + y + hh / 2, z,
					0.13, hh * 0.94, 0.11, shutter, wood, false)
			end
		end
	end
	block("FacilityRearWall", 0, lift + wall / 2, -d / 2 + 0.20, w - 0.44, wall, 0.40, t, stone, true)
	local face, half = d / 2 - 0.22, w / 2 - 0.22
	local doorH = p.entryHeight
	local doorX = if p.role == "inn" then -w * 0.115 else 0
	local doorHalf = p.entry / 2
	local windows = {}
	if p.windows == "market" then
		windows = { { -w * 0.32, 1.35, w * 0.17, math.min(2.75, h * 0.48) },
			{ w * 0.32, 1.35, w * 0.17, math.min(2.75, h * 0.48) } }
	elseif p.windows == "shuttered" then
		windows = { { -w * 0.31, h * 0.56, w * 0.126, 1.92 }, { w * 0.26, h * 0.44, w * 0.17, 2.15 } }
	elseif p.windows == "signal" then
		windows = { { -w * 0.31, h * 0.54, w * 0.105, 2.03 }, { w * 0.30, h * 0.54, w * 0.105, 2.03 } }
	elseif p.windows == "tall" then
		windows = { { -w * 0.29, h * 0.28, w * 0.125, math.min(3.08, h * 0.49) },
			{ w * 0.29, h * 0.28, w * 0.125, math.min(3.08, h * 0.49) } }
	elseif p.windows == "gallery" then
		windows = { { -w * 0.34, h * 0.40, w * 0.17, math.min(2.9, h * 0.42) },
			{ w * 0.34, h * 0.40, w * 0.17, math.min(2.9, h * 0.42) } }
	elseif p.windows == "narrow" then
		-- The study's central transom must stay beneath the same floor/roof, above the taller entrance trim.
		local sill = math.max(doorH + 0.50, h * 0.57)
		local openingHeight = math.min(1.86, h * 0.24, h - sill - 0.30)
		if openingHeight >= 0.45 then windows = { { 0, sill, w * 0.20, openingHeight } } end
	else
		for _, x in { -0.36, -0.21, 0.21, 0.36 } do
			table.insert(windows, { x * w, h * 0.40, w * 0.082, math.min(2.58, h * 0.39) })
		end
	end
	-- Cut the facade itself around the entry and windows. The inserted glazing/doors sit inside, not in front of a solid wall.
	local openings = { { doorX, 0.17, p.entry, doorH } }
	for _, v in windows do table.insert(openings, v) end
	local xs = { -half, half }
	for _, op in openings do
		table.insert(xs, op[1] - op[3] / 2)
		table.insert(xs, op[1] + op[3] / 2)
	end
	table.sort(xs)
	for ix = 2, #xs do
		local a, b = xs[ix - 1], xs[ix]
		if b - a < 0.04 then continue end
		local mid, intervals = (a + b) / 2, {}
		for _, op in openings do
			if math.abs(mid - op[1]) < op[3] / 2 then table.insert(intervals, { op[2], op[2] + op[4] }) end
		end
		table.sort(intervals, function(x, y) return x[1] < y[1] end)
		local edge = 0
		for _, op in intervals do
			if op[1] > edge + 0.04 then
				block("FacilityFacadeMasonry", mid, lift + (op[1] + edge) / 2, face, b - a, op[1] - edge, 0.44, t, stone, true)
			end
			edge = math.max(edge, op[2])
		end
		if h > edge + 0.04 then
			block("FacilityFacadeMasonry", mid, lift + (h + edge) / 2, face, b - a, h - edge, 0.44, t, stone, true)
		end
	end
	-- Structural backs limit movement; a decorative door and frame do not add an invisible collision at the prompt.
	block("FacilityEntryDoor", doorX, lift + doorH * 0.5 + 0.17, face - 0.13, p.entry - 0.06, doorH - 0.05, 0.20, recess, wood)
	local panel = p.role == "exchange" or p.role == "guild"
	for _, side in { -1, 1 } do
		block("FacilityEntryJamb", doorX + side * (doorHalf + 0.05), lift + doorH / 2 + 0.19,
			face + 0.27, 0.24, doorH + 0.16, 0.32, trim, entryFrameMaterial)
		if panel then
			block("FacilityDoubleDoorLeaves", doorX + side * p.entry * 0.25, lift + doorH * 0.5 + 0.17, face,
				p.entry * 0.47, doorH - 0.17, 0.17, shutter, wood)
		end
	end
	if p.role == "bank" or p.role == "library" or p.role == "guild" then
		-- Distinct segmental entry: rising side shoulders and a centered carved cap.
		for _, side in { -1, 1 } do
			block("FacilityEntryShoulder", doorX + side * p.entry * 0.30, lift + doorH + 0.42, face + 0.25,
				p.entry * 0.54, 0.30, 0.33, trim, entryFrameMaterial, false, -side * 0.19)
		end
		block("FacilityEntryKeystone", doorX, lift + doorH + 0.61, face + 0.28, 0.33, 0.49, 0.35, trim, entryFrameMaterial)
	else
		block("FacilityEntryLintel", doorX, lift + doorH + 0.25, face + 0.25, p.entry + 0.40, 0.37, 0.43, trim, entryFrameMaterial)
	end
	block("FacilityEntryThreshold", doorX, lift + 0.11, face + 0.55, p.entry + 0.54, 0.26, 1.15, trim, entryFrameMaterial)
	for _, win in windows do
		local x, y, ww, hh = win[1], win[2] + lift, win[3], win[4]
		if not context.mobile or p.windows ~= "reading" then
			block("FacilityWindowFrame", x, y + hh / 2, face - 0.13, ww, hh, 0.24, trim, trimMaterial)
		end
		block("FacilityWindowInset", x, y + hh / 2, face + 0.02, ww * 0.76, hh * 0.78, 0.12, glass, Enum.Material.Glass)
		if p.windows ~= "market" and (not context.mobile or p.windows == "shuttered") then
			block("FacilityWindowMullion", x, y + hh / 2, face + 0.13, 0.14, hh * 0.86, 0.17, shutter, wood)
		end
		if p.windows == "shuttered" then
			for _, side in { -1, 1 } do
				block("FacilityWindowShutter", x + side * ww * 0.51, y + hh / 2, face + 0.12, ww * 0.32, hh * 0.92, 0.23, shutter, wood)
			end
		end
	end

	local top = lift + h
	if lift > 0 then
		for _, x in { -w * 0.40, w * 0.40 } do
			for _, z in { -d * 0.39, d * 0.39 } do
				block("FacilityStiltPier", x, lift / 2, z, 0.62, lift, 0.62, shutter, wood, true)
			end
		end
		for i = 1, 3 do
			block("FacilityEntryStep", doorX, lift * i / 6, d / 2 + (4 - i) * 0.66, p.entry + 0.65,
				lift * i / 3, 0.67, trim, wood, true)
		end
	end
	local roofRise = p.rise * (if p.roof == "steep" then 1.18 elseif p.roof == "low" then 0.57 else 0.83)
	local function gable(x, y, z, ww, dd, hh, yaw)
		for _, side in { -1, 1 } do
			local cf = F(point(x, y, z)) * CFrame.Angles(0, yaw, 0)
				* F(0, hh * 0.5, side * dd * 0.25) * CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
			local wing = context.wedge(root, V(ww, hh, dd / 2), cf, roofColor, roofMaterial)
			wing.Name = "FacilityRoofSlope"
			wing.CanCollide = false; wing.CanTouch = false
		end
	end
	local imported = if p.family == "eaved" and context.regionalRoof
		then context.regionalRoof(root, point(0, top - 0.08, 0), math.max(w, d) + p.eave * 2) else nil
	if imported then
		imported.Name = "FacilityRegionalTileRoof"
		slab:SetAttribute("PortEastAsiaKitComplete", true)
	elseif p.family == "terraced" then
		block("FacilityTerraceRoof", 0, top + 0.12, 0, w + 0.63, 0.44, d + 0.60, roofColor, roofMaterial)
		for _, side in { -1, 1 } do
			block("FacilityTerraceParapet", side * (w * 0.5 + 0.14), top + 0.62, 0, 0.40, 0.68, d + 0.59, trim, stone)
		end
	else
		local yaw = if p.roof == "cross" then math.pi / 2 else 0
		local rw, rd = w + p.eave * 2, d + p.eave * 2
		gable(0, top, 0, if yaw == 0 then rw else rd, if yaw == 0 then rd else rw, roofRise, yaw)
		if p.family == "eaved" or p.family == "raised" then
			block("FacilityLayeredEaves", 0, top + 0.09, 0, rw + 0.30, 0.34, rd + 0.30, roofColor:Lerp(shutter,0.30), wood)
		end
	end
	-- Regional roof tradition stays; a second recognizable silhouette comes from the function of the building.
	if p.roof == "steep" then
		block("FacilityInnChimney", -w * 0.26, top + roofRise * 0.73, -d * 0.21, 1.18, roofRise * 1.10, 1.15, trim, stone)
	elseif p.roof == "lookout" or p.roof == "lantern" then
		local x = if p.roof == "lookout" then w * 0.31 else 0
		local tower = if p.roof == "lookout" then 4.3 else 3.1
		local y = top + roofRise * 0.31
		block("FacilityRoofLanternBody", x, y + tower / 2, -d * 0.16, w * 0.27, tower, d * 0.30, trim, stone)
		block("FacilityRoofLanternWindow", x, y + tower * 0.60, -d * 0.011, w * 0.108, tower * 0.60, 0.17, glass, Enum.Material.Glass)
		if p.family == "terraced" then
			block("FacilityRoofLanternFlatCap", x, y + tower + 0.22, -d * 0.16, w * 0.36, 0.39, d * 0.42, roofColor, roofMaterial)
		else
			gable(x, y + tower, -d * 0.16, w * 0.34, d * 0.38, math.min(1.9, roofRise), 0)
		end
	elseif p.roof == "pediment" or p.roof == "clerestory" then
		local wide = w * (if p.roof == "pediment" then 0.62 else 0.82)
		block("FacilityFrontEntablature", 0, top - 0.26, face + 0.36, wide, 0.62, 0.77, trim, stone)
		if p.family == "pitched" then
			gable(0, top + 0.15, face - 0.50, wide, d * 0.26, math.min(1.56, roofRise), 0)
		end
	elseif p.roof == "cross" or p.roof == "low" then
		block("FacilityEntryEave", doorX, lift + doorH + 0.80, face + 0.66,
			p.entry + (if p.roof == "low" then 2.88 else 1.80), 0.37, 2.04, roofColor, wood)
	end
	root:SetAttribute("FacilityIdentity", context.tab)
	root:SetAttribute("FacilityFacadeRole", p.role)
	root:SetAttribute("FacilityFacadeRoof", p.family .. ":" .. p.roof)
	root:SetAttribute("FacilityFacadeWindows", p.windows)
	root:SetAttribute("FacilityFacadeEntrances", 1)
	root:SetAttribute("FacilityFacadeEntryHeight", doorH)
	return slab, root, doorX, d * 0.5
end

return Facade

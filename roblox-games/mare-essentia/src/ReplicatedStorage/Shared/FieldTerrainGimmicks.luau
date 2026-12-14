--!strict
-- Plans at most one terrain event and one separate, player-triggered prop.
-- FieldScene owns retries, warnings, motion, damage and cleanup. This module
-- neither reads Roblox state nor invents effect assets, quest paths or encounters.
local FieldTerrainGimmicks = {}

export type Point = { x: number, z: number }
export type Ground = { x: number, y: number, z: number }
export type Sample = { y: number, walkable: boolean, water: boolean }
export type Candidate = { id: string, feature: string, a: Point, b: Point? }
export type ProtectedArea = { at: Point, radius: number }
type Shape = "roll" | "strip" | "pocket" | "prop"
type Ranked = { candidate: Candidate, order: number }
type Spec = {
	id: string, feature: string, shape: Shape, radius: number, fx: string?,
	modelKey: string?, requiresDefense: boolean?,
}
export type Zone = {
	terrain: string, encounter: string, seed: number, candidates: { Candidate },
	-- Include the spawn, required walkways/retreat, quest targets and exits.
	protected: { ProtectedArea },
	-- Resolve the current zone's actual ground (not decorative backdrop meshes).
	sample: (x: number, z: number) -> Sample?,
	-- Sweep full clearance across grounded points; reject walls, blocked routes
	-- or positions outside the playable zone. Use a point overlap if a == b.
	clear: (a: Ground, b: Ground, radius: number) -> boolean,
	hasModel: (key: string) -> boolean,
	hasEffect: (key: string) -> boolean,
}
export type Placement = {
	id: string, candidateId: string, shape: Shape, path: { Ground }, safeSide: { Ground },
	radius: number, effect: string?, modelKey: string?,
	trigger: "approach" | "telegraph" | "playerStrike",
}

local ROCK = "Town/rock-large"
local LOG = "Terrain/log-large"
local TRAP = "Terrain/trap"
local BARREL = "Naval/barrel"
local CRATE = "Naval/crate"

local function spec(id: string, feature: string, shape: Shape, radius: number, fx: string?,
	modelKey: string?, requiresDefense: boolean?): Spec
	return { id = id, feature = feature, shape = shape, radius = radius, fx = fx,
		modelKey = modelKey, requiresDefense = requiresDefense }
end

-- These are FieldQuestTerrainTheme values, not port biome or story-name guesses.
-- Feature tags describe explicitly provided local terrain, never inferred
-- from a theme alone. Glacier/volcano use their own existing cues, not fake rocks.
local profiles: { [string]: { Spec } } = {
	highland = { spec("boulder", "rockSlope", "roll", 7, "rockDust", ROCK) },
	mine = {
		spec("boulder", "rockSlope", "roll", 7, "rockDust", ROCK),
		spec("mineDebris", "unstableGallery", "pocket", 7, "envDebris"),
	},
	ruins = { spec("ruinDebris", "unstableOuterCourt", "pocket", 7, "envDebris") },
	glacier = { spec("iceCrack", "iceShelf", "strip", 5, "envIce") },
	volcanic = { spec("ventBurst", "ventShelf", "pocket", 7, "envLava") },
	coast = { spec("tideWash", "surfShelf", "strip", 5, "envWater") },
	lake = { spec("bankWash", "lakeBank", "strip", 4, "envWater") },
	swamp = { spec("mudPocket", "mudFlat", "pocket", 6, "envMud") },
	forest = {
		spec("rollingLog", "woodSlope", "roll", 6, "envVines", LOG),
		spec("woodlandSnare", "trailEdge", "pocket", 4, "envVines", TRAP),
	},
	jungle = { spec("vineSnare", "thicketEdge", "pocket", 5, "envVines", TRAP) },
	desert = { spec("sandGust", "exposedDuneEdge", "strip", 6, "envSand") },
	fort = { spec("approachTrap", "outerApproach", "pocket", 4, "envDebris", TRAP, true) },
	-- No automatic damaging gimmick in these three areas. Only designated
	-- side yards with a combat encounter can host an optional prop.
	plains = {},
	farm = {},
	archive = {},
}

local barrelYard = spec("combatBarrel", "combatStoreyard", "prop", 14, "barrelBlast", BARREL)
local coverYard = spec("breakableCover", "supplySideyard", "prop", 3, nil, CRATE)
local options: { [string]: Spec } = {
	coast = barrelYard, fort = barrelYard, mine = barrelYard, plains = barrelYard,
	farm = coverYard, archive = coverYard,
}

local function distanceSqToSegment(c: Point, a: Point, b: Point): number
	local dx, dz = b.x - a.x, b.z - a.z
	local lengthSq = dx * dx + dz * dz
	local t = if lengthSq == 0 then 0
		else math.clamp(((c.x - a.x) * dx + (c.z - a.z) * dz) / lengthSq, 0, 1)
	return (c.x - a.x - dx * t)^2 + (c.z - a.z - dz * t)^2
end

local function separates(a: Point, b: Point, r: number, protected: { ProtectedArea }): boolean
	for _, area in protected do
		if distanceSqToSegment(area.at, a, b) <= (r + area.radius)^2 then return false end
	end
	return true
end

local function grounded(zone: Zone, x: number, z: number): Ground?
	local hit = zone.sample(x, z)
	if not hit or hit.walkable ~= true or hit.water ~= false or not (math.abs(hit.y) < math.huge) then
		return nil
	end
	return { x = x, y = hit.y, z = z }
end

local function walk(zone: Zone, a: Point, b: Point, radius: number, roll: boolean?): { Ground }?
	local dx, dz = b.x - a.x, b.z - a.z
	local length = math.sqrt(dx * dx + dz * dz)
	if not (length <= 52) then return nil end
	local steps = math.max(1, math.ceil(length / 2.5))
	local path: { Ground } = {}
	for i = 0, steps do
		local at = grounded(zone, a.x + dx * i / steps, a.z + dz * i / steps)
		if not at or not zone.clear(at, at, radius) then return nil end
		local last = path[#path]
		if last then
			local height = at.y - last.y
			-- Walking can step gently up/down. Rolling must follow a continuous
			-- descent; don't reverse a caller's lane or advance over a cliff.
			if math.abs(height) > 1.8 or (roll and height > 0.12)
				or not zone.clear(last, at, radius) then return nil end
		end
		table.insert(path, at)
	end
	if roll and path[1].y - path[#path].y < math.max(3, length * 0.08) then return nil end
	return path
end

-- Fixed orientation order with a seeded first side. Probe the whole refuge
-- lane AND the lateral walk from each sampled point, not just the end position.
local function refuge(zone: Zone, path: { Ground }, dx: number, dz: number, radius: number,
	firstSide: number): { Ground }?
	for i = 1, 2 do
		local sign = if i == 1 then firstSide else -firstSide
		local ox, oz = -dz * (radius + 5) * sign, dx * (radius + 5) * sign
		local safe: { Ground } = {}
		for _, p in path do
			local sidestep = walk(zone, p, { x = p.x + ox, z = p.z + oz }, 2)
			if not sidestep then break end
			local at = sidestep[#sidestep]
			local before = safe[#safe]
			if before and not walk(zone, before, at, 2) then break end
			table.insert(safe, at)
		end
		if #safe == #path then return safe end
	end
	return nil
end

local function rank(seed: number, id: string): number
	local n = seed
	for i = 1, #id do
		n = (bit32.bxor(n, string.byte(id, i)) * 65599) % 4294967296
		n = bit32.bxor(n, bit32.rshift(n, 16))
	end
	return n
end

local function place(zone: Zone, item: Spec, candidate: Candidate, firstSide: number,
	protected: { ProtectedArea }): Placement?
	local rolling = item.shape == "roll"
	local linear = rolling or item.shape == "strip"
	local a, b = candidate.a, candidate.b
	if linear and not b then return nil end
	local tail = if linear and b then b else a
	if not separates(a, tail, item.radius + 2, protected) then return nil end

	local dx, dz = 1, 0
	if linear and b then
		dx, dz = b.x - a.x, b.z - a.z
		local length = math.sqrt(dx * dx + dz * dz)
		if not (length >= (if rolling then 12 else 8) and length <= 48) then return nil end
		dx, dz = dx / length, dz / length
	end
	local path = walk(zone, a, tail, if rolling then item.radius - 2 else 2, rolling)
	if not path then return nil end
	-- The legal footprint is wider than the center samples. Check contact
	-- and dryness on both shoulders (or all around a point) before warning.
	for _, at in path do
		local edges = if linear then 2 else 8
		for i = 1, edges do
			local heading = if linear then math.atan2(dz, dx) + (if i == 1 then math.pi/2 else -math.pi/2)
				else (i - 1) * math.pi / 4
			local r = if item.shape == "prop" then 2 else item.radius
			if not walk(zone, at, { x = at.x + math.cos(heading) * r, z = at.z + math.sin(heading) * r }, 1) then
				return nil
			end
		end
	end
	local safeSide = refuge(zone, path, dx, dz, item.radius, firstSide)
	if not safeSide then return nil end
	return {
		id = item.id, candidateId = candidate.id, shape = item.shape, path = path,
		safeSide = safeSide, radius = item.radius, effect = item.fx, modelKey = item.modelKey,
		trigger = if item.shape == "prop" then "playerStrike" elseif rolling then "approach" else "telegraph",
	}
end

local function choose(zone: Zone, seed: number, specs: { Spec }, protected: { ProtectedArea }): Placement?
	for _, item in specs do
		if item.requiresDefense and zone.encounter ~= "defense" and zone.encounter ~= "war" then continue end
		if (item.modelKey and not zone.hasModel(item.modelKey)) or (item.fx and not zone.hasEffect(item.fx)) then continue end
		local ranked: { Ranked } = {}
		for i = 1, math.min(#zone.candidates, 24) do
			local c = zone.candidates[i]
			if c.feature == item.feature then
				table.insert(ranked, { candidate = c, order = rank(seed, c.id) })
			end
		end
		table.sort(ranked, function(a: Ranked, b: Ranked)
			return if a.order == b.order then a.candidate.id < b.candidate.id else a.order < b.order
		end)
		-- Bounded geometry probes, performed on room setup only. IDs must be
		-- stable and unique within the supplied local-zone candidate list.
		for i = 1, math.min(#ranked, 4) do
			local r = ranked[i]
			local result = place(zone, item, r.candidate, if r.order % 2 == 0 then 1 else -1, protected)
			if result then return result end
		end
	end
	return nil
end

function FieldTerrainGimmicks.plan(zone: Zone): { main: Placement?, optional: Placement? }
	local profile = profiles[zone.terrain]
	if not profile or (zone.encounter ~= "combat" and zone.encounter ~= "defense" and zone.encounter ~= "war")
		or #zone.protected == 0 then return {} end
	local seed = if math.abs(zone.seed) < math.huge then math.floor(zone.seed) % 2147483647 else 0
	local main = choose(zone, seed, profile, zone.protected)
	local optional: Placement? = nil
	local extra = options[zone.terrain]
	if extra then
		local avoid = table.clone(zone.protected)
		if main then
			-- Keep the prop's whole effect away from the warning track and the
			-- validated escape. Add margin between the ground sample positions.
			for _, p in main.path do
				table.insert(avoid, { at = p, radius = main.radius + 2 })
			end
			for _, p in main.safeSide do
				table.insert(avoid, { at = p, radius = 4 })
			end
		end
		optional = choose(zone, seed, { extra }, avoid)
	end
	return { main = main, optional = optional }
end

return FieldTerrainGimmicks

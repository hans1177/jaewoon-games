-- Unmounted, deterministic primitive recipe for a future private Stockholm
-- mode. Not the roaming forest; no engine collision, result or approval.
-- Dimensions in studs, transforms local to origin. Based on exact FieldScene
-- blob e9cdc4ac409d6bd07b2acdfd4ff32f6b6e3cbf93, lines 593, 636–654,
-- 668, 742–763, 1381, 1969–70, 2071, 2155–2269, 2315.
-- Freeze that source's fallback seed 7 and danger 1, and its non-touch
-- visual tier > 2 count branch for this candidate only. Device/input cannot
-- change that choice. "군도" selects base coast size 300, Stockholm applies
-- Nordic scale 1.15, but the exact site overrides the geometry to forest.
local Layout = {}
local SEED, DANGER = 7, 1
local SOURCE_BASE_SIZE, SOURCE_NORDIC_SCALE = 300, 1.15
local RING, HILLS, RIDGES, SHELVES = 28, 11, 5, 3

local function vec(x, y, z)
	return table.freeze({x = x, y = y, z = z})
end

local function positive(n)
	return n > 0 and n < math.huge
end

local function bounded(p, limit)
	return math.abs(p.x) <= limit and math.abs(p.y) <= limit and math.abs(p.z) <= limit
end

-- Future trusted Roblox caller supplies Random.new; the shared recipe does
-- not create or replace the engine RNG, which plain Luau CI does not expose.
-- Authority must create the snapshot server-side, never accept a client RNG.
function Layout.describe(randomForSeed)
	if type(randomForSeed) ~= "function" then return nil end
	local size = math.floor(math.floor(SOURCE_BASE_SIZE * SOURCE_NORDIC_SCALE) * (1 + DANGER * 0.03))
	local half = size / 2
	local extension = math.max(0, math.max(400, half + 150) + 120 - half)
	local rng = randomForSeed(SEED * 13 + 5)
	if not rng then return nil end
	local fills = {}
	local sourceLimit = math.max(half + 23 + 2 * 41, half * 0.79 + 39, half + 40)

	local function fill(role, x, y, z, r, minRadius, maxRadius)
		local center = vec(x, y, z)
		if not positive(r) or r < minRadius or r > maxRadius or not bounded(center, sourceLimit - r) then
			return false
		end
		table.insert(fills, table.freeze({role = role, center = center, radius = r}))
		return true
	end

	for i = 0, RING - 1 do
		local angle = i / RING * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local r = rng:NextNumber(27, 41)
		local distance = half + r + rng:NextNumber(8, 23)
		if not fill("outer-ring", math.cos(angle) * distance, -r * 0.48, math.sin(angle) * distance, r, 27, 41) then return nil end
	end
	for i = 1, HILLS do
		local side = if i % 2 == 0 then -1 else 1
		local r = rng:NextNumber(29, 40)
		local x = side * (half * rng:NextNumber(0.41, 0.61))
		local z = half * (-0.75 + (i - 1) / (HILLS - 1) * 1.23) + rng:NextNumber(-8, 8)
		if not fill("inner-hill", x, -r * 0.66, z, r, 29, 40) then return nil end
	end
	for i = 1, RIDGES do
		local side = if i % 2 == 0 then -1 else 1
		local lane = math.floor((i - 1) / 2)
		local r = rng:NextNumber(29, 39)
		local x = side * half * rng:NextNumber(0.61, 0.79)
		local z = -half * 0.69 + lane * half * 0.29 + rng:NextNumber(-9, 9)
		if not fill("side-ridge", x, -r * 0.72, z, r, 29, 39) then return nil end
	end
	for i = 1, SHELVES do
		local side = if i % 2 == 0 then -1 else 1
		local r = rng:NextNumber(24, 34)
		local x = side * half * rng:NextNumber(0.54, 0.68)
		local z = -half * (0.54 - math.floor((i - 1) / 2) * 0.33)
		if not fill("terrace", x, -r * 0.78, z, r, 24, 34) then return nil end
	end

	local spawn = vec(0, 4, half - 14)
	if not positive(size) or half <= 14 or #fills ~= RING + HILLS + RIDGES + SHELVES or not bounded(spawn, half) then
		return nil
	end

	local function box(x, y, z, sx, sy, sz, queryable)
		return table.freeze({center = vec(x, y, z), size = vec(sx, sy, sz), queryable = queryable})
	end

	-- Exact selected structural prefix only. It intentionally omits later
	-- scenery, visual backdrop/skyline and any actor/obstacle authoring.
	-- FillBall descriptors are not analytic sphere collision: a future
	-- consumer must verify Terrain voxelization, ground and spawn clearance.
	return table.freeze({
		siteId = "stockholm_woods", version = "private-stockholm-primitives-v1",
		seed = SEED, danger = DANGER, branch = "non-touch-high",
		origin = vec(3000, 0, 0), span = size, nominalSpawn = spawn,
		ground = box(0, -2, -extension * 0.5, size, 4, size + extension, true),
		safetyFloor = box(0, -14, 0, size + 24, 2, size + 24, false),
		walls = table.freeze({
			box(0, 20, half, size, 50, 2, false),
			box(0, 20, -half, size, 50, 2, false),
			box(half, 20, 0, 2, 50, size, false),
			box(-half, 20, 0, 2, 50, size, false),
		}),
		-- Forest branch issues no coast water fill; not a global water test.
		forestFills = table.freeze(fills),
	})
end

return table.freeze(Layout)

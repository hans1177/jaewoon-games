-- Disabled Stockholm geometry candidate. These are exact analytic proxies
-- for the supplied frozen recipe, not Roblox Terrain voxel collision.
local Geometry = {}
local VERSION = "private-stockholm-primitives-v1"

local function finite(n)
	return type(n) == "number" and n > -math.huge and n < math.huge
end

-- A trusted scene owner supplies its server-generated descriptor. It can
-- later send this exact snapshot to the owner-only renderer. Never accept
-- the snapshot (or an allowed move) back as proof from the client.
function Geometry.compile(layout)
	if type(layout) ~= "table" or layout.version ~= VERSION or layout.siteId ~= "stockholm_woods"
		or not finite(layout.span) or layout.span ~= 355
		or type(layout.forestFills) ~= "table" or #layout.forestFills ~= 47
		or type(layout.walls) ~= "table" or type(layout.walls[1]) ~= "table"
		or type(layout.walls[1].size) ~= "table" or layout.walls[1].size.z ~= 2
		or type(layout.nominalSpawn) ~= "table" or not finite(layout.nominalSpawn.x) or not finite(layout.nominalSpawn.z) then return nil end
	local spheres = {}
	for i, ball in ipairs(layout.forestFills) do
		if type(ball) ~= "table" or type(ball.center) ~= "table" or type(ball.role) ~= "string" then return nil end
		local c, r = ball.center, ball.radius
		if not finite(c.x) or not finite(c.y) or not finite(c.z) or not finite(r) or r <= 0 then return nil end
		spheres[i] = table.freeze({id = ball.role .. ":" .. i, x = c.x, y = c.y, z = c.z, radius = r})
	end
	if #spheres ~= 47 then return nil end
	local snapshot = table.freeze({
		version = VERSION .. ":analytic-flat-1", origin = layout.origin, ground = layout.ground,
		nominalSpawn = layout.nominalSpawn, walls = layout.walls, spheres = table.freeze(spheres),
	})
	local inner = layout.span / 2 - layout.walls[1].size.z / 2

	-- Exact sweep of the horizontal body footprint against an intentionally
	-- conservative cross-section. Hills intersecting the stand plane are
	-- obstacles, not walkable slopes. No step-up, jumping, or terrain edits.
	local function allowsFlatSweep(ax, az, bx, bz, bodyRadius)
		if not finite(ax) or not finite(az) or not finite(bx) or not finite(bz)
			or not finite(bodyRadius) or bodyRadius <= 0 or bodyRadius >= inner then return false end
		local bound = inner - bodyRadius
		if math.abs(ax) >= bound or math.abs(az) >= bound or math.abs(bx) >= bound or math.abs(bz) >= bound then
			return false
		end
		local dx, dz = bx - ax, bz - az
		local len2 = dx * dx + dz * dz
		for _, ball in ipairs(spheres) do
			if ball.y + ball.radius >= 0 then
				local vertical = math.min(0, ball.y)
				local clearance = math.sqrt(math.max(0, ball.radius * ball.radius - vertical * vertical)) + bodyRadius
				local t = if len2 > 0 then math.clamp(((ball.x - ax) * dx + (ball.z - az) * dz) / len2, 0, 1) else 0
				local offsetX, offsetZ = ax + t * dx - ball.x, az + t * dz - ball.z
				if offsetX * offsetX + offsetZ * offsetZ <= clearance * clearance then return false end
			end
		end
		return true
	end

	local function spawnOnFlat(bodyRadius)
		local x, z = layout.nominalSpawn.x, layout.nominalSpawn.z
		if not allowsFlatSweep(x, z, x, z, bodyRadius) then return nil end
		return table.freeze({x = x, y = 0, z = z})
	end

	return table.freeze({snapshot = snapshot, allowsFlatSweep = allowsFlatSweep, spawnOnFlat = spawnOnFlat})
end

return table.freeze(Geometry)

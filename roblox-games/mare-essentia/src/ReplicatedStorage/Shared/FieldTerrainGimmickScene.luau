--!nonstrict
-- Client scene adapter for FieldTerrainGimmicks. No spawning, damage or quest writes.
local Scene = {}

local function point(p)
	return { x = p.X, z = p.Z }
end

-- The Roblox entry point supplies engine geometry and the pure planner.
-- This module can be analyzed and exercised by the same standalone Luau.
function Scene.new(ctx, engine)
	local workspace, Vector3, CFrame = engine.world, engine.Vector3, engine.CFrame
	local Enum, RaycastParams, OverlapParams = engine.Enum, engine.RaycastParams, engine.OverlapParams
	local function world(p)
		return Vector3.new(p.x, p.y, p.z)
	end
	local folder, origin, half = ctx.folder, ctx.origin, ctx.half
	local scope = {}
	local generation, cached = nil, nil
	local floorRay = RaycastParams.new()
	floorRay.FilterType = Enum.RaycastFilterType.Include
	floorRay.FilterDescendantsInstances = { workspace.Terrain, ctx.ground }
	floorRay.IgnoreWater = false
	local solidRay = RaycastParams.new()
	solidRay.FilterType = Enum.RaycastFilterType.Exclude
	solidRay.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1

	function scope.inside(p)
		return folder.Parent ~= nil and folder:GetAttribute("FieldStoryBossRoomActive") ~= true
			and math.abs(p.X - origin.X) <= half - 7
			and math.abs(p.Z - origin.Z) <= half - 7 and math.abs(p.Y - origin.Y) <= 96
	end

	local function refreshBlockers()
		local ignore = { ctx.ground }
		local character = ctx.character()
		if character then table.insert(ignore, character) end
		for _, enemy in ctx.enemies do
			if enemy.model then table.insert(ignore, enemy.model) end
		end
		solidRay.FilterDescendantsInstances = ignore
		overlap.FilterDescendantsInstances = ignore
	end

	local function surface(x, z)
		return workspace:Raycast(Vector3.new(x, origin.Y + 95, z), Vector3.new(0, -135, 0), floorRay)
	end

	function scope.floor(p)
		if not scope.inside(p) then return nil end
		local hit = surface(p.X, p.Z)
		return if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y >= 0.68 then hit.Position else nil
	end

	local function clear(a, b, radius)
		if not scope.inside(a) or not scope.inside(b)
			or math.max(math.abs(a.X - origin.X), math.abs(b.X - origin.X), math.abs(a.Z - origin.Z), math.abs(b.Z - origin.Z)) + radius > half - 6 then
			return false
		end
		local cube = Vector3.new(radius * 2, 3.8, radius * 2)
		local at = CFrame.new(a + Vector3.new(0, 3, 0))
		if #workspace:GetPartBoundsInBox(at, cube, overlap) > 0 then return false end
		local delta = b - a
		return delta.Magnitude < 0.03 or not workspace:Blockcast(at, cube, delta, solidRay)
	end

	function scope.hasModel(key)
		local shelf = ctx.library
		local folderName, name = string.match(key or "", "^([^/]+)/([^/]+)$")
		local group = folderName and shelf and shelf:FindFirstChild(folderName)
		local model = group and group:FindFirstChild(name)
		return if ctx.assets[key] and model and model:IsA("Model")
			and (model:FindFirstChildWhichIsA("MeshPart", true) or model:FindFirstChildWhichIsA("SpecialMesh", true))
			then model else nil
	end

	function scope.mesh(model)
		local m = model:Clone()
		for _, object in m:GetDescendants() do
			if object:IsA("BaseScript") or object:IsA("ModuleScript") then
				object:Destroy()
			elseif object:IsA("BasePart") then
				object.Anchored, object.CanCollide, object.CanTouch, object.CanQuery = true, false, false, false
			end
		end
		return m
	end

	local function chooseEncounter(hero, engaged)
		if not scope.inside(hero) or ctx.wildlife or folder:GetAttribute("FieldRescueRoute")
			or folder:GetAttribute("FieldPursuitRoute") then return nil end
		local mode = folder:GetAttribute("FieldInterceptRoute")
		local step = folder:GetAttribute("FieldRouteStep") or 0
		local anchor = folder:FindFirstChild("Discovery" .. (step + 1))
		if not anchor or not anchor:IsA("BasePart") or anchor:GetAttribute("FieldObjectiveKind") == "escape" then return nil end
		if folder:GetAttribute("FieldStrongholdRoute") or mode == "survival" then return "defense", anchor, step end
		if mode == "supply" or mode == "ambush" or mode == "reinforcement" or (not mode and engaged) then
			return "combat", anchor, step
		end
		return nil
	end

	local function getProtection(anchor)
		local areas = { { at = point(ctx.spawn), radius = 18 } }
		local function keepWay(a, b)
			local n = math.max(1, math.ceil((b - a).Magnitude / 11))
			for i = 0, n do table.insert(areas, { at = point(a:Lerp(b, i / n)), radius = 10 }) end
		end
		local prev = ctx.spawn
		for _, child in folder:GetChildren() do
			if child == anchor or (child:IsA("BasePart") and child:GetAttribute("FieldObjectiveKind")) then
				table.insert(areas, { at = point(child.Position), radius = 13 })
				if child.Name == "Discovery1" then prev = child.Position end
			end
		end
		keepWay(ctx.spawn, anchor.Position)
		if prev ~= ctx.spawn then keepWay(prev, anchor.Position) end
		local resumed = folder:GetAttribute("FieldResumeAnchor")
		if engine.isVector3(resumed) then
			table.insert(areas, { at = point(resumed), radius = 17 })
			keepWay(resumed, anchor.Position)
		end
		return areas
	end

	local function candidates(theme, anchor, step, encounter)
		local result = {}
		local z0 = math.clamp(anchor.Position.Z - origin.Z, -half * 0.48, half * 0.48)
		local function at(x, z) return origin + Vector3.new(x, 0, z) end
		local function add(id, feature, a, b)
			table.insert(result, { id = id, feature = feature, a = point(a), b = if b then point(b) else nil })
		end
		local function downhill(id, feature, a, b)
			local hi, low = scope.floor(a), scope.floor(b)
			if not hi or not low then return end
			if hi.Y < low.Y then a, b = b, a end
			add(id, feature, a, b)
		end
		local function landmark(names, cb)
			local used = 0
			for _, m in folder:GetChildren() do
				if not m:IsA("Model") or m.Name ~= "FieldTerrainLandmark" then continue end
				local kind = m:GetAttribute("TerrainFeature")
				if not table.find(names, kind) then continue end
				local p = m:GetPivot().Position
				if not scope.inside(p) or math.abs(p.Z - anchor.Position.Z) > 62 then continue end
				used += 1
				cb(p, used)
				if used >= (if ctx.mobile then 1 else 2) then break end
			end
		end
		local sideCount = if ctx.mobile then 1 else 2
		for i = 1, sideCount do
			local sign = if (ctx.seed + step + i) % 2 == 0 then 1 else -1
			local x = sign * math.max(29, half * 0.58)
			local a, b = at(x, z0 - 14), at(x, z0 + 14)
			local hit = surface(origin.X + x, origin.Z + z0)
			if theme == "highland" or theme == "mine" then
				downhill("rock" .. i, "rockSlope", a, b)
				if not ctx.mobile then downhill("rock-across" .. i, "rockSlope", at(x + sign * 14, z0), at(x - sign * 14, z0)) end
			elseif theme == "forest" then
				downhill("log" .. i, "woodSlope", a, b)
			elseif theme == "swamp" and hit and hit.Material == Enum.Material.Mud then
				add("mud" .. i, "mudFlat", at(x, z0))
			elseif theme == "desert" and hit and hit.Material == Enum.Material.Sand then
				add("dune" .. i, "exposedDuneEdge", a, b)
			elseif theme == "glacier" and hit and (hit.Material == Enum.Material.Ice or hit.Material == Enum.Material.Glacier) then
				add("ice" .. i, "iceShelf", a, b)
			elseif theme == "fort" and encounter == "defense" then
				add("outer" .. i, "outerApproach", at(x, z0 - 10))
			end
		end
		if theme == "coast" or theme == "lake" then
			-- Do not use a painted river prop as evidence of water; the outer
			-- native coast can border a dry strip inside the play boundary.
			local shoreX = origin.X + half - 24
			local outward = surface(origin.X + (if theme == "coast" then half + 17 else half - 12), origin.Z + z0)
			local land = surface(shoreX, origin.Z + z0)
			if outward and outward.Material == Enum.Material.Water and land and land.Material ~= Enum.Material.Water
				and land.Position.Y - outward.Position.Y >= -1 and land.Position.Y - outward.Position.Y <= 12 then
				add("shore", if theme == "coast" then "surfShelf" else "lakeBank",
					at(half - 24, z0 - 12), at(half - 24, z0 + 12))
			end
		elseif theme == "forest" or theme == "jungle" then
			landmark({ "east-bamboo-grove", "forest-bush-detailed", "tree-oak", "forest-bush" }, function(p, n)
				add("brush" .. n, if theme == "forest" then "trailEdge" else "thicketEdge", p + Vector3.new(0, 0, 12))
			end)
		elseif theme == "mine" or theme == "ruins" then
			landmark({ "cliff-cave-rock", "mine-support", "ruins-wall-arched", "ruins-pillar-decorated" }, function(p, n)
				add("debris" .. n, if theme == "mine" then "unstableGallery" else "unstableOuterCourt", p + Vector3.new(0, 0, 15))
			end)
		end
		-- A combat storeyard must be the current, already-real supply/fort
		-- encounter with an actual spawned crate/barrel prop. No imported
		-- background, generic barrels, indoor archives or civilian routes.
		local yard = folder:FindFirstChild("FieldZoneScenery" .. (step + 1))
		if yard and (folder:GetAttribute("FieldInterceptRoute") == "supply" or (theme == "fort" and encounter == "defense")) then
			for _, prop in yard:GetChildren() do
				if prop:IsA("Model") and prop:GetAttribute("FieldZoneProp") and table.find({ "Naval/crate", "Cargo/barrel" }, prop:GetAttribute("FieldZonePropAsset")) then
					local p = prop:GetPivot().Position
					local side = if p.X < anchor.Position.X then -1 else 1
					add("supply-court", "combatStoreyard", p + Vector3.new(side * 23, 0, 6))
					break
				end
			end
		end
		return result
	end

	function scope.plan(hero, engaged)
		local encounter, anchor, step = chooseEncounter(hero, engaged)
		if not encounter then return nil end
		local theme = folder:GetAttribute("FieldQuestTerrainTheme")
		if not theme then return nil end
		if generation == step then return cached end
		refreshBlockers()
		local floorCache, clearCache, turn = {}, {}, 0
		local function yieldSlice()
			turn += 1
			if turn % (if ctx.mobile then 28 else 52) == 0 then engine.wait() end
			return folder.Parent ~= nil and folder:GetAttribute("FieldRouteStep") == step
		end
		local function sample(x, z)
			local k = string.format("%.4f/%.4f", x, z)
			local v = floorCache[k]
			if v ~= nil then return v or nil end
			if not yieldSlice() then return nil end
			local hit = if scope.inside(Vector3.new(x, origin.Y, z)) then surface(x, z) else nil
			v = if hit then { y = hit.Position.Y, walkable = hit.Normal.Y >= 0.68, water = hit.Material == Enum.Material.Water } else false
			floorCache[k] = v
			return v or nil
		end
		local function swept(a, b, r)
			local k = string.format("%.4f/%.4f/%.4f/%.4f/%.4f/%.4f/%g", a.x, a.y, a.z, b.x, b.y, b.z, r)
			if clearCache[k] ~= nil then return clearCache[k] end
			if not yieldSlice() then return false end
			local yes = clear(world(a), world(b), r)
			clearCache[k] = yes
			return yes
		end
		local p = engine.planner.plan({
			terrain = theme, encounter = encounter, seed = ctx.seed + step * 541,
			candidates = candidates(theme, anchor, step, encounter), protected = getProtection(anchor),
			sample = sample, clear = swept,
			hasModel = function(key) return scope.hasModel(key) ~= nil end,
			hasEffect = ctx.hasEffect,
		})
		if not folder.Parent or folder:GetAttribute("FieldRouteStep") ~= step then return nil end
		p.step = step
		generation, cached = step, p
		return p
	end

	-- Fresh, bounded samples at activation and after warning. No frame-loop
	-- replanning; an obstruction causes a cancellation, not a reroll.
	function scope.recheck(placement, step)
		if not folder.Parent or folder:GetAttribute("FieldStoryBossRoomActive") == true
			or folder:GetAttribute("FieldRouteStep") ~= step or (placement.modelKey and not scope.hasModel(placement.modelKey)) then return false end
		refreshBlockers()
		local function live(p)
			local want = world(p)
			local now = scope.floor(want)
			return now and math.abs(now.Y - want.Y) <= 0.7 and now or nil
		end
		local radius = if placement.shape == "roll" then placement.radius - 2 else 2
		local previous, lastSafe
		for i, p in placement.path do
			local at, side = live(p), live(placement.safeSide[i])
			if not at or not side or not clear(at, at, radius) or not clear(side, side, 2)
				or (previous and not clear(previous, at, radius)) or (lastSafe and not clear(lastSafe, side, 2))
				or not clear(at, side, 2) then return false end
			previous, lastSafe = at, side
		end
		return true
	end
	return scope
end

return Scene

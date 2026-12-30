--!nonstrict
-- [사냥 사격 미니게임 2026-12-23 오너 "사냥은 총쏘기… 시각적 게임"]
-- 화면 연출만 담당한다. 등장 목록은 서버 토큰이 정하고, 결과(명중 번호·머리 명중)는 서버가 다시 검증한다.
-- 조작: 화면 끌기 = 조준, [쏘기], [숨 참기](흔들림↓·확대), [다가가기](천천히 전진), [피하기](돌진 회피)
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
local Visual = require(script.Parent:WaitForChild("LifeCatchPresentation"))
local AnimalAnimator = require(script.Parent:WaitForChild("AnimalAnimator"))
local SuccessFx = require(script.Parent:WaitForChild("LifeSuccessFx"))
local LifeActionHud = require(script.Parent:WaitForChild("LifeActionHud")).using({
	Instance=Instance, Vector2=Vector2, UDim2=UDim2, UDim=UDim, Enum=Enum,
})
local M = {}
-- Exact CC0 permission-proven source GLBs; only optional far silhouettes, never query geometry.
-- One generic mixed broadleaf clump (645 tris), one rare birch (1704 tris) at most.
local THRACE_RICH_FAR = { veg_forest_edge = { id = 127038959576482, maxParts = 6 },
	veg_birch_green = { id = 97994378298794, maxParts = 4 } }
-- Existing textured CC0 fern, already observed green in #5006. Only small non-query brush accents.
local THRACE_NEAR_FERN_ID = 85080052674631
-- Exact existing untextured CC0 ground-cover originals: grass-leafs (36 tris),
-- woodland understory (5 instances,160 tris). Tint only their scene clones.
local THRACE_LEAF_TINT = {
	["grass-leafs"] = { id = 119548404992738, parts = 1 },
	veg_woodland_understory = { id = 115666814864385, parts = 5 },
}
local function leafTintNeeded(key, c)
	if key == "grass-leafs" then return true end
	-- Preserve a naturally green authored material; repair neutral-white/cyan imports only.
	return not (c.G > c.R + 0.035 and c.G > c.B + 0.04 and c.B < c.G * 0.75)
end
local function leafTint(index)
	local leaves = { Color3.fromRGB(87, 117, 52), Color3.fromRGB(107, 139, 64), Color3.fromRGB(73, 102, 43) }
	return leaves[(index - 1) % #leaves + 1]
end
-- 놀라면 날아오르는 새(꿩·자고새·오리·기러기·칠면조·뿔닭·공작)
local BIRD_KEYS = { ["Animals/pheasant"] = true, ["Animals/quail"] = true, ["Animals/duck_v2"] = true, ["Animals/goose"] = true,
	["Animals/turkey"] = true, ["Animals/guinea_fowl"] = true, ["Animals/zoo_peacock"] = true, ["Animals/muscovy_duck"] = true,
	["Animals/pigeon"] = true, ["Animals/zoo_sea_eagle"] = true, ["Animals/zoo_flamingo"] = true, ["Animals/am_flamingo_carib"] = true,
	["Animals/zoo_pelican"] = true, ["Animals/am_macaw"] = true, ["Animals/am_toucan"] = true }

local function newPart(parent, size, cf, color, shape, material)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch = true, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	if shape then p.Shape = shape end
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- 등록된 짐승 모델(MareAssets/Animals)을 복제해 높이를 맞춘다. 없으면 간단한 몸통 모양.
local function animalModel(world, sp)
	local lib = ReplicatedStorage:FindFirstChild("MareAssets")
	local group = lib and lib:FindFirstChild("Animals")
	local name = string.match(sp.key, "/(.+)$")
	local src = group and name and group:FindFirstChild(name)
	local m
	if src and src:IsA("Model") and (src:FindFirstChildWhichIsA("MeshPart", true) or src:FindFirstChildWhichIsA("SpecialMesh", true)) then
		local ok = pcall(function()
			m = src:Clone()
			assert(m and m:FindFirstChildWhichIsA("BasePart",true))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = true end
				if d:IsA("LuaSourceContainer") then d:Destroy() end
			end
			local ext = m:GetExtentsSize()
			assert(ext.Y > 0.05 and ext.Y < 10000)
			m:ScaleTo(m:GetScale() * sp.h / ext.Y)
		end)
		if not ok then if m then m:Destroy() end; m = nil end
	end
	if not m then
		m = Instance.new("Model")
		local c = Color3.fromRGB(120, 86, 56)
		local body = newPart(m, Vector3.new(sp.h * 0.5, sp.h * 0.5, sp.h * 1.1), CFrame.new(0, sp.h * 0.55, 0), c)
		body.CanQuery = true
		local head = newPart(m, Vector3.new(sp.h * 0.3, sp.h * 0.3, sp.h * 0.35), CFrame.new(0, sp.h * 0.85, -sp.h * 0.6), c:Lerp(Color3.new(0, 0, 0), 0.15))
		head.CanQuery = true
		m.PrimaryPart = body
	end
	m.Parent = world
	return m
end

-- Scale-aware rest geometry: visible mesh bounds in the model's pivot frame.
-- A Roblox-imported pivot may be at the feet, torso or an arbitrary source point.
local function animalHalfExtent(axis,frame,size)
 return .5*(math.abs(frame.RightVector:Dot(axis))*size.X+
  math.abs(frame.UpVector:Dot(axis))*size.Y+math.abs(frame.LookVector:Dot(axis))*size.Z)
end

local function animalRestBounds(model)
 local pivot=model:GetPivot()
 local low,high
 for _,part in model:GetDescendants() do
  if part:IsA("BasePart") and part.Transparency<.95 and part.LocalTransparencyModifier<.95
   and ((part:IsA("MeshPart") and part.MeshId~="") or part:FindFirstChildWhichIsA("SpecialMesh")) then
   local frame=pivot:ToObjectSpace(part.CFrame)
   local half=Vector3.new(animalHalfExtent(Vector3.xAxis,frame,part.Size),
    animalHalfExtent(Vector3.yAxis,frame,part.Size),animalHalfExtent(Vector3.zAxis,frame,part.Size))
   local a,b=frame.Position-half,frame.Position+half
   low=if low then Vector3.new(math.min(low.X,a.X),math.min(low.Y,a.Y),math.min(low.Z,a.Z)) else a
   high=if high then Vector3.new(math.max(high.X,b.X),math.max(high.Y,b.Y),math.max(high.Z,b.Z)) else b
  end
 end
 if low and high then return CFrame.new((low+high)*.5),high-low end
 local box,size=model:GetBoundingBox()
 return pivot:ToObjectSpace(box),size
end

local function animalGroundPose(pos,orientation,box,size,clearance)
 local halfY=animalHalfExtent(Vector3.yAxis,orientation*box.Rotation,size)
 local centerOffset=orientation:VectorToWorldSpace(box.Position)
 -- The logical animal position stays the ground point below the visible body.
 return CFrame.new(pos+Vector3.new(0,halfY+clearance,0)-centerOffset)*orientation
end

local function cachedAnimalGroundPose(an,orientation,clearance)
 if not an.restBox then
  local ok,box,size=pcall(animalRestBounds,an.model)
  if ok and size and size.Y>.01 and size.Magnitude<10000 then
   an.restBox,an.restSize=box,size
  else
   an.restBox,an.restSize=CFrame.identity,Vector3.new(an.sp.h,an.sp.h,an.sp.h)
  end
 end
 return animalGroundPose(an.pos,orientation,an.restBox,an.restSize,clearance)
end

-- The exact registered domestic duck originals contain the same 18-joint rig but
-- only Idle/Peck/Swim/Waddle, not Fly. This is a visual-only procedural fallback
-- on the existing two wing bones, never a recovered/native animation claim.
local function duckFlightFallback(model, key)
	if key ~= "Animals/duck_v2" then return nil end
	local sourceKey, sourceId = model:GetAttribute("MareNativeSourceAssetKey"), model:GetAttribute("MareNativeSourceAssetId")
	if not ((sourceKey == "Animals/duck_v2" and sourceId == 90607300664661)
		or (sourceKey == "Animals/duck_v2_r2" and sourceId == 72830014932031)) then return nil end
	local left, right
	for _, bone in model:GetDescendants() do
		if bone:IsA("Bone") then
			if bone.Name == "Wing_L" then if left then return nil end; left = bone
			elseif bone.Name == "Wing_R" then if right then return nil end; right = bone end
		end
	end
	if not (left and right and left.Parent == right.Parent and left.Parent:IsA("Bone")
		and left.Parent.Name == "Breast") then return nil end
	local leftCF, rightCF = left.WorldCFrame, right.WorldCFrame
	local delta = rightCF.Position - leftCF.Position
	local horizontal = Vector3.new(delta.X, 0, delta.Z)
	local span = horizontal.Magnitude
	if span < .01 or math.abs(delta.Y) > span*.10 then return nil end
	local side, up = horizontal.Unit, Vector3.yAxis
	local toBreast = left.Parent.WorldCFrame.Position - (leftCF.Position + rightCF.Position)*.5
	local aft = toBreast - side*toBreast:Dot(side) - up*toBreast:Dot(up)
	-- Measure the real mirrored source rig: wing roots 0.28 apart, breast 0.096
	-- aft and 0.066 down. Ratios are independent of Studio import units/yaw.
	if math.abs(toBreast:Dot(side)) > span*.10 or aft.Magnitude < span*.24 or aft.Magnitude > span*.45
		or -toBreast.Y < span*.12 or -toBreast.Y > span*.35 then return nil end
	aft = aft.Unit
	local handedness = aft:Cross(side):Dot(up)
	if math.abs(handedness) < .95 then return nil end
	local mirror = if handedness > 0 then 1 else -1 -- preserve imported handedness without guessing axes
	local leftBase, rightBase = left.Transform, right.Transform
	local lRest, rRest = leftCF*leftBase, rightCF*rightBase
	local lSpread, rSpread = lRest:VectorToObjectSpace(up), rRest:VectorToObjectSpace(up)
	local lFlap, rFlap = lRest:VectorToObjectSpace(aft), rRest:VectorToObjectSpace(aft)
	local active, phase, blend = false, 0, 0
	local fallback = {}
	function fallback.stop()
		if not active then return end
		if left.Parent then left.Transform = leftBase end
		if right.Parent then right.Transform = rightBase end
		if RunService:IsStudio() and model.Parent then model:SetAttribute("HuntDuckFlightPresentation", nil) end
		active, phase, blend = false, 0, 0
	end
	function fallback.step(dt, rate)
		if not left.Parent or not right.Parent then fallback.stop(); return end
		if not active and RunService:IsStudio() then model:SetAttribute("HuntDuckFlightPresentation", "PROCEDURAL_SOURCE_BONES") end
		active = true
		dt = math.clamp(dt, 0, .05)
		phase = (phase + dt*math.pi*2*3.5*math.clamp(rate or 1.2,.5,2)) % (math.pi*2)
		blend = math.min(1, blend+dt*5)
		local spread = math.rad(72)*blend
		local flap = math.rad(5+45*math.sin(phase))*blend
		-- Folded wing mesh points aft. Spread about body up before flapping about aft.
		-- Convert each axis to its measured rest frame; no world-pivot motion or RNG.
		left.Transform = leftBase*CFrame.fromAxisAngle(lFlap,-flap*mirror)*CFrame.fromAxisAngle(lSpread,-spread*mirror)
		right.Transform = rightBase*CFrame.fromAxisAngle(rFlap,flap*mirror)*CFrame.fromAxisAngle(rSpread,spread*mirror)
	end
	return fallback
end

function M.run(opts)
	local Sfx = opts.Sfx
	local Species = opts.species
	local spawns = opts.spawns or {}
	local duration = opts.duration or 75
	local pg = opts.playerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "HuntShootScene"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 70
	gui.Parent = pg
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundColor3 = Color3.fromRGB(150, 190, 220)
	vp.Ambient = Color3.fromRGB(150, 150, 140)
	vp.LightColor = Color3.fromRGB(255, 240, 210)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.4)
	vp.Parent = gui
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new(Color3.fromRGB(120, 170, 215), Color3.fromRGB(215, 225, 205))
	sky.Parent = vp
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 62
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- 사냥터: 땅·나무·덤불 (seed 고정 배치)
	-- 고정 배치용 간단한 난수 (seed → 같은 숲)
	local seedX = #spawns * 131 + 7
	local rng = { NextNumber = function(_, lo, hi)
		seedX = (seedX * 48271) % 2147483647
		local u = seedX / 2147483647
		if lo == nil then return u end
		return lo + (hi - lo) * u
	end }
	-- [트라키아 숲 실물 환경] 이미 등록된 CC0 Terrain 원본을 시각 장식으로만 쓴다.
	-- 기존 장면의 위치/크기/난수/상호작용 프록시는 유지한다. 다른 지역은 원래 배치를 사용한다.
	local thraceScenery = opts.ground == "트라키아 숲"
	local sceneryQueue, sceneryStates, farScenery, nearBrushQueue = {}, {}, {}, {}
	local sceneryContent = game:GetService("ContentProvider")
	local function sourceFor(key)
		-- AssetLoader의 Terrain은 후순위이므로 한 번의 nil 조회를 영구 실패로 처리하지 않는다.
		local lib = ReplicatedStorage:FindFirstChild("MareAssets")
		local terrain = lib and lib:FindFirstChild("Terrain")
		local src = terrain and terrain:FindFirstChild(key)
		local rich = THRACE_RICH_FAR[key]
		if rich and (AssetIds["Terrain/" .. key] ~= rich.id or not src or src:GetAttribute("RobloxAiReplacement") == true) then return nil end
		local leaf = THRACE_LEAF_TINT[key]
		if leaf and (AssetIds["Terrain/" .. key] ~= leaf.id or not src or src:GetAttribute("RobloxAiReplacement") == true) then return nil end
		return if src and src:IsA("Model") then src else nil
	end
	local function sceneryClone(src, key, pos, desiredHeight, maxWidth, yaw, nearBrush)
		if not src or not src:IsA("Model") then return nil end
		if nearBrush and (key ~= "veg_fern" or AssetIds["Terrain/veg_fern"] ~= THRACE_NEAR_FERN_ID
			or src:GetAttribute("RobloxAiReplacement") == true) then return nil end
		local cloned
		local ok = pcall(function()
			assert(not src:FindFirstChildWhichIsA("LuaSourceContainer", true))
			cloned = src:Clone()
			local visibleMesh = false
			local rich = THRACE_RICH_FAR[key]
			local count, leafColor, barkColor, textured = 0, false, false, false
			local leaf = THRACE_LEAF_TINT[key]
			local leafParts = {}
			for _, part in cloned:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
					part.CastShadow = false
					if part.Transparency < 0.98 and ((part:IsA("MeshPart") and part.MeshId ~= "")
						or part:FindFirstChildWhichIsA("SpecialMesh")) then
						visibleMesh = true
						if leaf then
							assert(part.LocalTransparencyModifier < 0.98 and part.MaterialVariant == "")
							local special = part:FindFirstChildWhichIsA("SpecialMesh")
							if part:IsA("MeshPart") then
								assert(part.MeshId ~= "" and part.TextureID == "")
							else
								assert(special and special.MeshId ~= "" and special.TextureId == "")
							end
							assert(not part:FindFirstChildWhichIsA("SurfaceAppearance") and not part:FindFirstChildWhichIsA("Decal") and not part:FindFirstChildWhichIsA("Texture"))
							table.insert(leafParts, part)
						end
						if rich or nearBrush then
							local special = part:FindFirstChildWhichIsA("SpecialMesh")
							assert((part:IsA("MeshPart") and part.MeshId ~= "") or (special and special.MeshId ~= ""))
							count += 1
							local c = part.Color
							leafColor = leafColor or (c.G > c.R + 0.035 and c.G > c.B + 0.035)
							barkColor = barkColor or (c.R > c.G + 0.015 and c.G > c.B + 0.015)
								or (key == "veg_birch_green" and c.R > 0.35 and c.G > 0.35 and c.B > 0.35
									and math.max(c.R,c.G,c.B) - math.min(c.R,c.G,c.B) < 0.25)
							textured = textured or (part:IsA("MeshPart") and part.TextureID ~= "") or (special and special.TextureId ~= "")
						end
					elseif leaf and part.Transparency < 0.98 then
						-- No visible unverified proxy may pass as the expected leaf mesh.
						error("Unexpected visible leaf source part")
					end
				end
			end
			assert(visibleMesh)
			if leaf then
				-- Failed identity/layout leaves the original green procedural blades visible.
				assert(AssetIds["Terrain/" .. key] == leaf.id and src:GetAttribute("RobloxAiReplacement") ~= true)
				assert(#leafParts == leaf.parts)
				local changed = 0
				for index, part in leafParts do
					if leafTintNeeded(key, part.Color) then
						part.Color = leafTint(index)
						changed += 1
					end
				end
				cloned:SetAttribute("HuntSceneryMaterialTinted", changed)
			end
			-- A white/missing-material import does not earn the richer silhouette slot.
			if rich then assert(count <= rich.maxParts and (textured or (leafColor and barkColor))) end
			-- One actual textured fern primitive, not a white/untextured or unrelated shelf model.
			if nearBrush then assert(count == 1 and textured) end
			local _, ext = cloned:GetBoundingBox()
			assert(ext.Y > 0.05 and ext.Y < 10000 and math.max(ext.X, ext.Z) > 0.05)
			local scale = math.min(desiredHeight / ext.Y, maxWidth / math.max(ext.X, ext.Z))
			assert(scale > 0 and scale < math.huge)
			if rich then assert(ext.Y * scale >= desiredHeight * 0.5) end
			-- Source is a low, wide ground fern. Both dimensions must fit the chosen small brush slot.
			if nearBrush then assert(ext.Y * scale >= desiredHeight * 0.65 and math.max(ext.X,ext.Z) * scale >= maxWidth * 0.65) end
			cloned:ScaleTo(cloned:GetScale() * scale)
			cloned:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
			local box, size = cloned:GetBoundingBox()
			local bottom = box.Position - Vector3.new(0, size.Y / 2, 0)
			cloned:PivotTo(cloned:GetPivot() + pos - bottom)
			cloned:SetAttribute("HuntScenerySource", key)
			if nearBrush then cloned:SetAttribute("HuntSceneryNearBrush", true) end
			cloned.Parent = world
		end)
		if not ok then if cloned then cloned:Destroy() end; return nil end
		return cloned
	end
	-- 원본을 그대로 보여 주면서 기존 승인 메시의 실제 콘텐츠 요청을 제한적으로 기다린다.
	-- https://create.roblox.com/docs/reference/engine/classes/ContentProvider
	local function sourceReady(key)
		local state = sceneryStates[key]
		if state then return if state.status == "ready" then state.source else nil end
		local src = sourceFor(key)
		if not src then return nil end
		state = { status = "loading", source = src }
		sceneryStates[key] = state
		if src:FindFirstChildWhichIsA("LuaSourceContainer", true) then state.status = "failed"; return nil end
		local content, instances = {}, {}
		for _, part in src:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 0.98 then
				if part:IsA("MeshPart") and part.MeshId ~= "" then
					table.insert(instances, part)
					content[part.MeshId] = true
					if part.TextureID ~= "" then content[part.TextureID] = true end
				else
					local mesh = part:FindFirstChildWhichIsA("SpecialMesh")
					if mesh and mesh.MeshId ~= "" then
						table.insert(instances, mesh)
						content[mesh.MeshId] = true
						if mesh.TextureId ~= "" then content[mesh.TextureId] = true end
					end
				end
			end
		end
		if #instances == 0 then state.status = "failed"; return nil end
		local function allContentReady()
			for id in content do
				local ok, status = pcall(sceneryContent.GetAssetFetchStatus, sceneryContent, id)
				if not ok or status ~= Enum.AssetFetchStatus.Success then return false end
			end
			return true
		end
		if allContentReady() then state.status = "ready"; return src end
		-- 키당 한 번만 비동기 요청. 산/나무 전체 WorldModel을 사전 로드하지 않는다.
		task.spawn(function()
			local failed = false
			local ok = pcall(function()
				sceneryContent:PreloadAsync(instances, function(_, status)
					if status ~= Enum.AssetFetchStatus.Success then failed = true end
				end)
			end)
			state.status = if ok and not failed and allContentReady() then "ready" else "failed"
		end)
		return nil
	end
	local function requestScenery(key, pos, height, width, yaw, originals, queryProxy, fallbackKey, nearBrush)
		local queue = if nearBrush then nearBrushQueue else sceneryQueue
		table.insert(queue, { key = key, pos = pos, height = height, width = width,
			yaw = yaw, originals = originals, queryProxy = queryProxy, fallbackKey = fallbackKey, nearBrush = nearBrush })
	end
	local function refreshFarVisual(entry)
		-- 사냥터 진입점이 아닌 현재 카메라로 원경을 판정한다. 가까워지면 원형을 즉시 되돌린다.
		-- 원형의 CanQuery/충돌/동작에는 손대지 않는다.
		if not entry.model or not entry.model.Parent then return end
		local delta = cam.CFrame.Position - entry.pos
		local far = Vector3.new(delta.X, 0, delta.Z).Magnitude >= 140
		if entry.far ~= far then
			entry.far = far
			for _, original in entry.originals do
				if original.Parent then original.Transparency = if far then 1 else 0 end
			end
			for part, authoredTransparency in entry.visibleParts do
				if part.Parent then part.Transparency = if far then authoredTransparency else 1 end
			end
		end
	end
	local coverBushes = {}
	local inCover = false
	local coverL = nil
	local ground = newPart(world, Vector3.new(if thraceScenery then 1300 else 700, 2, if thraceScenery then 1300 else 700), CFrame.new(0, -1, 0), Color3.fromRGB(92, 118, 64), nil, Enum.Material.Grass)
	ground.CanQuery = false
	local detailedTrees = 0
	local richForest, richBirch = false, false
	for i = 1, 70 do
		local a, r = rng:NextNumber(-math.pi, math.pi), rng:NextNumber(25, 240)
		local x, z = math.sin(a) * r, -math.cos(a) * r
		local h = rng:NextNumber(10, 22)
		local trunk = newPart(world, Vector3.new(1.2, h, 1.2), CFrame.new(x, h / 2, z), Color3.fromRGB(88, 62, 40), nil, Enum.Material.Wood)
		trunk.CanQuery = true
		local crown = newPart(world, Vector3.new(h * 0.55, h * 0.55, h * 0.55), CFrame.new(x, h, z), Color3.fromRGB(52, 92, 46):Lerp(Color3.fromRGB(80, 110, 50), rng:NextNumber()), Enum.PartType.Ball, Enum.Material.Grass)
		crown.CanQuery = true
		-- 원경 기존 수목 최대 20개만 실제 승인 모델로 교체하고 원형 프록시는 그대로 둔다.
		if thraceScenery and r >= 125 and detailedTrees < 20 then
			local key = if i % 3 == 0 then "tree-detailed" elseif i % 2 == 0 then "tree-oak-dark" else "kenney_tree_defaultDark"
			local fallbackKey
			-- Thrace broadleaf woodland, one accent clump and one rare birch only. No extra slots or RNG.
			if r >= 180 and h >= 18 and not richForest and AssetIds["Terrain/veg_forest_edge"] == THRACE_RICH_FAR.veg_forest_edge.id then
				fallbackKey, key, richForest = key, "veg_forest_edge", true
			elseif r >= 155 and h >= 14 and not richBirch and AssetIds["Terrain/veg_birch_green"] == THRACE_RICH_FAR.veg_birch_green.id then
				fallbackKey, key, richBirch = key, "veg_birch_green", true
			end
			requestScenery(key, Vector3.new(x, 0, z), h * 1.25, h * 0.8, i * 1.37, { trunk, crown }, true, fallbackKey)
			detailedTrees += 1
		end
	end
	local nearFernPlanned = 0
	for i = 1, 50 do
		local a, r = rng:NextNumber(-math.pi, math.pi), rng:NextNumber(12, 160)
		local s = rng:NextNumber(2, 4.5)
		local bush = newPart(world, Vector3.new(s * 1.4, s, s * 1.4), CFrame.new(math.sin(a) * r, s * 0.35, -math.cos(a) * r), Color3.fromRGB(64, 98, 50), Enum.PartType.Ball, Enum.Material.Grass)
		bush.CanQuery = false
		table.insert(coverBushes, { pos = bush.Position, r = s * 0.9 + 1.5 })
		-- These brush proxies never participate in querying/collision; retain their exact cover center/radius.
		-- Reuse at most four actual textured fern models in small near slots; the round original remains on any failure.
		if thraceScenery and nearFernPlanned < 4 and r <= 65 and s <= 3.0
			and AssetIds["Terrain/veg_fern"] == THRACE_NEAR_FERN_ID then
			requestScenery("veg_fern", Vector3.new(bush.Position.X, 0, bush.Position.Z), s * 0.55, s * 1.4, i * 1.31, { bush }, false, nil, true)
			nearFernPlanned += 1
		end
	end
	-- [사냥 지형 2026-12-24 오너 "사냥 지형은 전혀 없어?"] 언덕·먼 산·연못·바위·쓰러진 통나무·풀숲·흙길.
	-- 짐승 동선(25~110 스터드)과 겹치지 않게 큰 언덕은 바깥쪽. 기존 숲 배치 난수 순서를 바꾸지 않도록 별도 난수 사용.
	local tr = Random.new(#spawns * 977 + 3)
	local function ring(lo, hi)
		local a, r = tr:NextNumber(-math.pi, math.pi), tr:NextNumber(lo, hi)
		return math.sin(a) * r, -math.cos(a) * r
	end
	for _ = 1, 16 do -- 완만한 언덕
		local x, z = ring(125, 320)
		local w, h = tr:NextNumber(60, 130), tr:NextNumber(12, 30)
		local hill = newPart(world, Vector3.new(w, h, w * tr:NextNumber(0.7, 1.3)), CFrame.new(x, -h * 0.3, z) * CFrame.Angles(0, tr:NextNumber(0, 3), 0),
			Color3.fromRGB(84, 112, 58):Lerp(Color3.fromRGB(120, 128, 70), tr:NextNumber()), Enum.PartType.Ball, Enum.Material.Grass)
		hill.CanQuery = false
	end
	for k = 1, 10 do -- 먼 산 능선(하늘 경계)
		local a = (k / 10) * math.pi * 2 + tr:NextNumber(-0.2, 0.2)
		local r, h = tr:NextNumber(380, 450), tr:NextNumber(60, 120)
		local m = newPart(world, Vector3.new(tr:NextNumber(160, 260), h, 60), CFrame.lookAt(Vector3.new(math.sin(a) * r, h / 2 - 8, -math.cos(a) * r), Vector3.new(0, h / 2 - 8, 0)),
			Color3.fromRGB(110, 128, 150):Lerp(Color3.fromRGB(150, 165, 180), tr:NextNumber()), nil, Enum.Material.Slate)
		local wedge = Instance.new("WedgePart") wedge.Anchored = true wedge.CanCollide = false wedge.CanQuery = false
		wedge.Size = Vector3.new(m.Size.X, h * 0.6, 40) wedge.CFrame = m.CFrame * CFrame.new(0, h * 0.8, 0) wedge.Color = m.Color wedge.Material = Enum.Material.Slate wedge.Parent = world
		m.CanQuery = false
		-- 트라키아의 보이는 산선만 기존 직육면체를 완만한 둥근 능선으로 조정.
		-- 원래 RNG/방위/기본 배치와 비상호작용 상태는 그대로 유지한다.
		if thraceScenery then
			m.Shape = Enum.PartType.Ball
			m.Size = Vector3.new(m.Size.X * 1.18, h * 0.62, 96)
			-- 산의 바닥이 확장된 비충돌 지면을 관통하고, 둥근 윗부분만 지평선 위로 보이게 한다.
			m.CFrame = m.CFrame + Vector3.new(0, -h * 0.58 + 8, 0)
			m.Color = m.Color:Lerp(Color3.fromRGB(95, 118, 97), 0.40)
			wedge.Transparency = 1
			local lower = newPart(world, Vector3.new(m.Size.X * 0.83, h * 0.44, 106),
				m.CFrame * CFrame.new(m.Size.X * 0.30, -h * 0.04, 9), m.Color:Lerp(Color3.fromRGB(106, 132, 94), 0.25),
				Enum.PartType.Ball, Enum.Material.Grass)
			lower.CanQuery = false
		end
	end
	do -- 연못 + 모래 물가 + 갈대 (짐승이 물 마시러 오는 곳)
		local px, pz = ring(45, 80)
		local pw = tr:NextNumber(22, 34)
		local shore = newPart(world, Vector3.new(0.2, pw + 6, pw + 6), CFrame.new(px, 0.04, pz) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(176, 158, 118), Enum.PartType.Cylinder, Enum.Material.Sand)
		shore.CanQuery = false
		local water = newPart(world, Vector3.new(0.2, pw, pw), CFrame.new(px, 0.1, pz) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(60, 110, 140), Enum.PartType.Cylinder, Enum.Material.Glass)
		water.Transparency = 0.15 water.Reflectance = 0.25 water.CanQuery = false
		for _ = 1, 26 do
			local a = tr:NextNumber(0, math.pi * 2)
			local rr = pw / 2 + tr:NextNumber(-0.5, 2)
			local h = tr:NextNumber(1.6, 3.2)
			local reed = newPart(world, Vector3.new(0.18, h, 0.18), CFrame.new(px + math.cos(a) * rr, h / 2, pz + math.sin(a) * rr) * CFrame.Angles(tr:NextNumber(-0.15, 0.15), 0, tr:NextNumber(-0.15, 0.15)), Color3.fromRGB(110, 130, 60), nil, Enum.Material.Grass)
			reed.CanQuery = false
		end
	end
	local scenicRocks = 0
	for i = 1, 26 do -- 바위
		local x, z = ring(14, 210)
		local s = tr:NextNumber(1.5, 6)
		local rock = newPart(world, Vector3.new(s * tr:NextNumber(1, 1.8), s * tr:NextNumber(0.6, 1), s * tr:NextNumber(1, 1.6)), CFrame.new(x, s * 0.2, z) * CFrame.Angles(tr:NextNumber(-0.3, 0.3), tr:NextNumber(0, 3), tr:NextNumber(-0.3, 0.3)),
			Color3.fromRGB(118, 116, 108):Lerp(Color3.fromRGB(90, 92, 88), tr:NextNumber()), nil, Enum.Material.Slate)
		rock.CanQuery = true
		if s > 3.5 then table.insert(coverBushes, { pos = rock.Position, r = s * 0.8 + 1 }) end
		-- 원경 바위의 기존 위치와 원형 객체를 유지하는 가벼운 승인 메시 장식.
		if thraceScenery and Vector3.new(x, 0, z).Magnitude >= 125 and scenicRocks < 8 then
			local key = if i % 2 == 0 then "kenney_rock_largeB" else "kenney_rock_largeD"
			requestScenery(key, Vector3.new(x, 0, z), rock.Size.Y, math.max(rock.Size.X, rock.Size.Z), i * 1.23, { rock }, true)
			scenicRocks += 1
		end
	end
	for _ = 1, 10 do -- 쓰러진 통나무
		local x, z = ring(18, 170)
		local l = tr:NextNumber(6, 14)
		local log = newPart(world, Vector3.new(l, 1.3, 1.3), CFrame.new(x, 0.6, z) * CFrame.Angles(0, tr:NextNumber(0, 3), 0), Color3.fromRGB(96, 70, 46), Enum.PartType.Cylinder, Enum.Material.Wood)
		log.CanQuery = true
	end
	local fernCount = 0
	for i = 1, 34 do -- 키 큰 풀숲 덩어리
		local x, z = ring(10, 150)
		local cx = Vector3.new(x, 0, z)
		local blades = {}
		for _ = 1, 6 do
			local o = Vector3.new(tr:NextNumber(-1.6, 1.6), 0, tr:NextNumber(-1.6, 1.6))
			local h = tr:NextNumber(1.4, 2.6)
			local g = newPart(world, Vector3.new(0.5, h, 0.12), CFrame.new(cx + o + Vector3.new(0, h / 2, 0)) * CFrame.Angles(tr:NextNumber(-0.25, 0.25), tr:NextNumber(0, 3), tr:NextNumber(-0.25, 0.25)),
				Color3.fromRGB(104, 136, 62):Lerp(Color3.fromRGB(150, 150, 80), tr:NextNumber()), nil, Enum.Material.Grass)
			g.CanQuery = false
			table.insert(blades, g)
		end
		-- 기존 풀숲 위치/접촉 및 난수는 보존; 실제 모델이 있으면 판 모양만 숨긴다.
		if thraceScenery then
			local fern = cx.Magnitude <= 75 and fernCount < 8
			local key = if fern then "veg_fern" elseif i % 3 == 0 then "veg_woodland_understory" else "grass-leafs"
			requestScenery(key, cx, 2.4, 5.0, i * 1.71, blades, false)
			if fern then fernCount += 1 end
		end
		table.insert(coverBushes, { pos = cx, r = 2.6 })
	end
	do -- 흙길(짐승 이동로 흔적)
		for k = 0, 9 do
			local seg = newPart(world, Vector3.new(4, 0.08, 22), CFrame.new(math.sin(k * 0.5) * 12, 0.03, -10 - k * 20) * CFrame.Angles(0, math.cos(k * 0.5) * 0.3, 0), Color3.fromRGB(124, 102, 72), nil, Enum.Material.Ground)
			seg.CanQuery = false
		end
	end

	if thraceScenery then
		-- Additional near accents follow the existing queue, never displacing its original requests.
		for _, entry in nearBrushQueue do table.insert(sceneryQueue, entry) end
		-- 원래 퀘스트/사냥 시작을 지연시키지 않고, 최대 15초·회차당 4개 장식만 복제한다.
		-- 시간 초과 또는 콘텐츠 실패는 원형 유지. 별도 등록/신규 전역 검사 없음.
		if RunService:IsStudio() then gui:SetAttribute("HuntSceneryPlanned", #sceneryQueue) end
		task.spawn(function()
			local start, applied, cloneFailures = os.clock(), 0, 0
			local richFallbacks, nearFernApplied = 0, 0
			local retryDeadline = start + 15
			local visibilityDeadline = start + duration + 3
			local function diagnostics(final)
				if not RunService:IsStudio() or not gui.Parent then return end
				local missing, loading, failed, ready = {}, {}, {}, {}
				local keys = {}
				for _, entry in sceneryQueue do keys[entry.key] = true end
				for key in keys do
					local state = sceneryStates[key]
					local list = if not state then missing elseif state.status == "loading" then loading
						elseif state.status == "failed" then failed else ready
					table.insert(list, key)
				end
				for _, list in { missing, loading, failed, ready } do table.sort(list) end
				gui:SetAttribute("HuntSceneryApplied", applied)
				gui:SetAttribute("HuntSceneryFallback", #sceneryQueue - applied)
				gui:SetAttribute("HuntSceneryCloneFailures", cloneFailures)
				gui:SetAttribute("HuntSceneryRichFallbacks", richFallbacks)
				gui:SetAttribute("HuntSceneryNearFernPlanned", nearFernPlanned)
				gui:SetAttribute("HuntSceneryNearFernApplied", nearFernApplied)
				local farVisible = 0
				for _, entry in farScenery do if entry.far then farVisible += 1 end end
				gui:SetAttribute("HuntSceneryFarVisible", farVisible)
				gui:SetAttribute("HuntSceneryMissingSources", table.concat(missing, ","))
				gui:SetAttribute("HuntSceneryLoadingSources", table.concat(loading, ","))
				gui:SetAttribute("HuntSceneryFailedSources", table.concat(failed, ","))
				gui:SetAttribute("HuntSceneryReadySources", table.concat(ready, ","))
				if final then
					print("[HuntScenery] applied=" .. applied .. "/" .. #sceneryQueue
						.. " missing=" .. table.concat(missing, ",") .. " loading=" .. table.concat(loading, ",")
						.. " failed=" .. table.concat(failed, ",") .. " ready=" .. table.concat(ready, ",")
						.. " richFallbacks=" .. richFallbacks .. " nearFern=" .. nearFernApplied .. "/" .. nearFernPlanned .. " loader=" .. tostring(ReplicatedStorage:GetAttribute("MareAssetsProgress")))
				end
			end
			-- 카메라와 원형 배치가 완료된 다음 프레임에만 시작.
			task.wait()
			while gui.Parent and world.Parent and os.clock() < retryDeadline do
				local count = 0
				for _, entry in sceneryQueue do
					if entry.done then continue end
					local src = sourceReady(entry.key)
					local state = sceneryStates[entry.key]
					if not src and entry.fallbackKey and ((state and state.status == "failed") or os.clock() - start >= 8) then
						entry.key, entry.fallbackKey = entry.fallbackKey, nil
						richFallbacks += 1
						src = sourceReady(entry.key)
					end
					if src then
						local model = sceneryClone(src, entry.key, entry.pos, entry.height, entry.width, entry.yaw, entry.nearBrush)
						if not model and entry.fallbackKey then
							entry.key, entry.fallbackKey = entry.fallbackKey, nil
							richFallbacks += 1
							count += 1
							if count >= 4 then break end
							continue
						end
						entry.done = true
						if model then
							entry.model = model
							if entry.nearBrush then nearFernApplied += 1 end
							if entry.queryProxy then
								entry.visibleParts = {}
								for _, part in model:GetDescendants() do
									if part:IsA("BasePart") then entry.visibleParts[part] = part.Transparency end
								end
								table.insert(farScenery, entry)
								refreshFarVisual(entry)
							else
								for _, original in entry.originals do if original.Parent then original.Transparency = 1 end end
							end
							applied += 1
						else
							cloneFailures += 1
						end
						count += 1
						if count >= 4 then break end
					end
				end
				for _, entry in farScenery do refreshFarVisual(entry) end
				diagnostics(false)
				if applied == #sceneryQueue then break end
				task.wait(0.25)
			end
			diagnostics(true)
			-- 원경 교체 후 플레이어가 가까워질 경우 기존 프록시가 항상 다시 보이도록 한다.
			-- 장면 종료 시 코루틴도 종료되고 새로운 자산 요청은 하지 않는다.
			while #farScenery > 0 and gui.Parent and world.Parent and os.clock() < visibilityDeadline do
				for _, entry in farScenery do refreshFarVisual(entry) end
				task.wait(0.20)
			end
		end)
	end

	-- 짐승 배치: 첫 실물 확인용 동물만 앞쪽 18~25, 나머지는 기존 부채꼴 40~110 스터드
	local animals = {}
	for i, id in spawns do
		local sp = Species[id]
		if sp then
			local a = rng:NextNumber(-1.0, 1.0)
			local r = rng:NextNumber(40, 110)
			-- Keep the same random draws and all other animals unchanged.
			local first = #animals == 0
			if first then
				a *= 0.25
				-- 첫 짐승은 화면 높이 15~25%로 보이게 키에 맞춘 거리(FOV 62 기준 약 키×4.5)
				r = math.clamp(sp.h * 4.5, 15, 26)
			end
			local pos = Vector3.new(math.sin(a) * r, 0, -math.cos(a) * r)
			local m = animalModel(world, sp)
			local okAnim, anim = pcall(AnimalAnimator.attach, m, string.match(sp.key, "/(.+)$"))
			local okDuck, duckFlight = pcall(duckFlightFallback, m, sp.key)
			local isBird = BIRD_KEYS[sp.key] == true
			table.insert(animals, { i = i, id = id, sp = sp, model = m, anim = if okAnim then anim else nil, duckFlight = if okDuck then duckFlight else nil, bird = isBird, pos = pos, yaw = rng:NextNumber(0, math.pi * 2),
				hp = sp.hp, state = "graze", t = rng:NextNumber(0, 3), dead = false, cool = 0,
				calm = if first then 8 else 0 })
		end
	end
	local dustPool = {}
	-- [보행 2026-12-24 오너 "동물이 스케이트 탄다"] 정지 메시 짐승도 걸음·뜀 리듬으로 몸을 흔든다.
	-- gait: nil=정지, "walk"=걷기(좌우 흔들·끄덕), "run"=뜀(앞뒤 출렁·튀어오름), "eat"=고개 숙여 풀 뜯기.
	local function place(an, bob, gait, dt)
		if an.duckFlight then an.duckFlight.stop() end
		local h = an.sp.h
		-- 뼈대 있는 동물은 원본 걸음/뜀/풀뜯기 동작을 재생하고 몸 흔들기 연출은 끈다.
		-- [수석코치 #8013379700] 동작 재생이 실제 성공할 때만 몸 흔들기 억제(없는 동작·뼈 불일치면 기존 리듬 유지).
		if an.anim and an.anim.play(if gait == "run" then "run" elseif gait == "walk" then "walk" elseif gait == "eat" then "eat" else "idle") then
			-- 발 미끄럼 방지: 실제 이동 속도에 맞춰 재생 속도 조절(한 주기 보폭 ≈ 몸높이×1.1(걷기)/×2.2(뛰기)).
			local clip = an.anim.clip
			if clip and (gait == "walk" or gait == "run") then
				local move = if gait == "run" then an.sp.speed else 1.2
				local stride = h * (if gait == "run" then 2.2 else 1.1)
				an.anim.speed = math.clamp(move * clip.dur / stride, 0.35, 2.2)
			elseif clip then
				an.anim.speed = 1
			end
			an.anim.step(dt or 0)
			gait = if gait == "run" then "runDust" else nil
		end
		an.phase = (an.phase or math.random() * 6) + (dt or 0) * (if gait == "run" or gait == "runDust" then 11 elseif gait == "walk" then 5.5 else 0)
		local ph = an.phase
		local lean = an.lean or 0
		local targetLean = if gait == "eat" then 0.16 else 0
		lean += (targetLean - lean) * math.min(1, (dt or 0) * 4)
		an.lean = lean
		local pitch, roll, up = lean, 0, 0
		local dusty = gait == "run" or gait == "runDust"
		if gait == "runDust" then gait = nil end
		if gait == "walk" then
			up = math.abs(math.sin(ph)) * h * 0.035
			roll = math.sin(ph) * 0.045
			pitch += math.sin(ph * 2) * 0.025
		elseif gait == "run" then
			up = math.abs(math.sin(ph)) * h * 0.16
			pitch += math.sin(ph) * 0.13
		end
		local orientation=CFrame.Angles(0,an.yaw,0)*CFrame.Angles(pitch,0,roll)
		-- Cache rest bounds once; rotate the visible envelope to preserve ground contact
		-- even when the imported pivot is not centered. Existing gait lift is unchanged.
		pcall(function() an.model:PivotTo(cachedAnimalGroundPose(an,orientation,up)) end)
		-- 뛸 때 발밑 흙먼지
		if dusty and math.sin(ph) * math.sin(ph - (dt or 0) * 11) < 0 and #dustPool < 14 then
			local d = newPart(world, Vector3.new(h * 0.25, h * 0.08, h * 0.25), CFrame.new(an.pos + Vector3.new(0, 0.1, 0)), Color3.fromRGB(150, 128, 96), Enum.PartType.Ball, Enum.Material.Sand)
			d.Transparency = 0.35
			table.insert(dustPool, d)
			TweenService:Create(d, TweenInfo.new(0.6), { Size = d.Size * 2.4, Transparency = 1 }):Play()
			task.delay(0.62, function() local i = table.find(dustPool, d) if i then table.remove(dustPool, i) end d:Destroy() end)
		end
	end
	for _, an in animals do place(an, 0, nil, 0) end
	-- 로블록스 AI 생활 소품(MareAssets/Life)이 있으면 사냥 캠프·발자국으로 놓는다. 없으면 건너뛴다.
	local lifeLib = ReplicatedStorage:FindFirstChild("MareAssets") and ReplicatedStorage.MareAssets:FindFirstChild("Life")
	local function prop(name, cf)
		local src = lifeLib and lifeLib:FindFirstChild(name)
		if not (src and src:IsA("Model")) then return end
		local m = src:Clone()
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end end
		local ok = pcall(function()
			m:PivotTo(cf)
			local c, sz = m:GetBoundingBox()
			m:PivotTo(m:GetPivot() + Vector3.new(0, sz.Y / 2 - c.Position.Y, 0))
		end)
		if not ok then m:Destroy(); return nil end
		m.Parent = world
		return m
	end
	prop("hide_rack", CFrame.new(-9, 0, 8) * CFrame.Angles(0, math.rad(30), 0))
	prop("smoking_rack", CFrame.new(8, 0, 10) * CFrame.Angles(0, math.rad(-20), 0))

	-- Tracking is physical evidence, not an animal-location radar. The approved
	-- generic footprint model is left at actual ground positions; arrows describe
	-- travel recorded there, never the current location, species or hidden animal.
	local tracks = {}
	local TRACK_LIMIT, TRACK_SPACING, TRACK_RADIUS = 16, 6, 9
	local function leaveTrack(pos, direction, age)
		local horizontal = Vector3.new(direction.X, 0, direction.Z)
		if horizontal.Magnitude < 0.01 then return end
		horizontal = horizontal.Unit
		local groundPos = Vector3.new(pos.X, 0, pos.Z)
		local model = prop("animal_tracks", CFrame.new(groundPos) * CFrame.Angles(0, math.atan2(-horizontal.X, -horizontal.Z), 0))
		if not model then return end -- no registered track model, no fictional clue
		if #tracks >= TRACK_LIMIT then
			local oldest = table.remove(tracks, 1)
			oldest.model:Destroy()
		end
		table.insert(tracks, { model=model, pos=groundPos, direction=horizontal, time=os.clock() - (age or 0) })
	end
	for k, an in animals do
		if k <= 4 then
			local outward = Vector3.new(an.pos.X, 0, an.pos.Z)
			if outward.Magnitude > 0.01 then
				local toward = outward.Unit
				-- Two older marks point along the initial approach, within the actual spawn distance.
				for j = 2, 1, -1 do
					leaveTrack(an.pos - toward * math.min(6 + j * 6, outward.Magnitude * (0.3 + j * 0.22)), toward, 16 + j * 4)
				end
			end
			an.lastTrackPos = Vector3.new(an.pos.X, 0, an.pos.Z)
		end
	end
	local function nearbyTrack(pos)
		local best, distance = nil, TRACK_RADIUS
		for _, track in tracks do
			if track.model.Parent == world then
				local gap = Vector3.new(pos.X - track.pos.X, 0, pos.Z - track.pos.Z).Magnitude
				if gap < distance then best, distance = track, gap end
			end
		end
		return best
	end

	-- 바람: 이 방향으로 분다. 사냥꾼 냄새가 바람을 타고 가면 짐승이 눈치챈다.
	local windAngle = rng:NextNumber(-math.pi, math.pi)
	local wind = Vector3.new(math.sin(windAngle), 0, -math.cos(windAngle))
	local windPower = 0.6 + (#spawns % 5) * 0.2 -- 바람 세기(탄도 흔들림)

	-- HUD
	local function label(text, size, pos, anchor, ts)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size, l.Position, l.AnchorPoint = size, pos, anchor or Vector2.zero
		l.Font = Enum.Font.GothamBold
		l.TextSize = ts or 18
		l.TextColor3 = Color3.fromRGB(255, 245, 220)
		l.TextStrokeTransparency = 0.4
		l.Text = text
		l.Parent = gui
		return l
	end
	local title = label(string.format("🏹 %s", opts.ground or "사냥터"), UDim2.new(0, 360, 0, 30), UDim2.new(0, 16, 0, 12), nil, 20)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local timerL = label("", UDim2.new(0, 220, 0, 30), UDim2.new(1, -16, 0, 12), Vector2.new(1, 0), 20)
	timerL.TextXAlignment = Enum.TextXAlignment.Right
	local infoL = label("화면 끌기: 시야 이동 · 발자국은 이동 흔적", UDim2.new(1, -40, 0, 26), UDim2.new(0.5, 0, 0, 46), Vector2.new(0.5, 0), 16)
	local windL = label("", UDim2.new(0, 200, 0, 26), UDim2.new(0.5, 0, 0, 74), Vector2.new(0.5, 0), 16)
	coverL = label("🌿 덤불 속 · 몸을 숨겼다", UDim2.new(0, 240, 0, 24), UDim2.new(0.5, 0, 0, 100), Vector2.new(0.5, 0), 15)
	coverL.TextColor3 = Color3.fromRGB(170, 230, 150)
	coverL.Visible = false
	local trackL = label("", UDim2.new(0, 238, 0, 24), UDim2.new(0.5, 0, 0, 124), Vector2.new(0.5, 0), 15)
	trackL.BackgroundColor3 = Color3.fromRGB(44, 38, 26)
	trackL.BackgroundTransparency = 0.25
	trackL.TextColor3 = Color3.fromRGB(245, 222, 166)
	trackL.Visible = false
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 6)
	trackCorner.Parent = trackL

	local hpL = label("❤❤❤", UDim2.new(0, 200, 0, 28), UDim2.new(0, 16, 0, 44), nil, 22)
	hpL.TextXAlignment = Enum.TextXAlignment.Left
	local toast = label("", UDim2.new(1, -40, 0, 36), UDim2.new(0.5, 0, 0.32, 0), Vector2.new(0.5, 0), 26)
	toast.TextColor3 = Color3.fromRGB(255, 220, 120)

	local cross = Instance.new("Frame")
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Size = UDim2.fromOffset(34, 34)
	cross.BackgroundTransparency = 1
	cross.Parent = gui
	for _, s in { { UDim2.fromOffset(2, 12), UDim2.new(0.5, -1, 0, 0) }, { UDim2.fromOffset(2, 12), UDim2.new(0.5, -1, 1, -12) },
		{ UDim2.fromOffset(12, 2), UDim2.new(0, 0, 0.5, -1) }, { UDim2.fromOffset(12, 2), UDim2.new(1, -12, 0.5, -1) } } do
		local f = Instance.new("Frame")
		f.Size, f.Position = s[1], s[2]
		f.BackgroundColor3 = Color3.fromRGB(255, 240, 200)
		f.BorderSizePixel = 0
		f.Parent = cross
	end
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 240, 200)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 5
	flash.Parent = gui
	local reloadBar = Instance.new("Frame")
	reloadBar.AnchorPoint = Vector2.new(0.5, 0)
	reloadBar.Position = UDim2.new(0.5, 0, 0.5, 26)
	reloadBar.Size = UDim2.fromOffset(0, 5)
	reloadBar.BackgroundColor3 = Color3.fromRGB(255, 210, 120)
	reloadBar.BorderSizePixel = 0
	reloadBar.Parent = gui

	-- 끌어서 조준하는 넓은 입력판 (버튼 아래)
	local pad = Instance.new("TextButton")
	pad.Text = ""
	pad.BackgroundTransparency = 1
	pad.Size = UDim2.fromScale(1, 1)
	pad.AutoButtonColor = false
	pad.Parent = gui

	local function button(text, pos, color, size)
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 1)
		b.Size = size or UDim2.fromOffset(104, 64)
		b.Position = pos
		b.BackgroundColor3 = color
		b.BackgroundTransparency = 0.1
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 18
		b.TextColor3 = Color3.fromRGB(255, 245, 225)
		b.Text = text
		b.AutoButtonColor = true
		b.ZIndex = 3
		local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 14) c.Parent = b
		b.Parent = gui
		return b
	end
	local shootB = button("쏘기", UDim2.new(1, -16, 1, -20), Color3.fromRGB(150, 50, 36), UDim2.fromOffset(120, 84))
	local breathB = button("숨 참기", UDim2.new(1, -146, 1, -20), Color3.fromRGB(60, 80, 110))
	local conns = {}
	-- [패드 2026-12-24 오너 "1인칭인데 패드로"] 왼쪽 이동 패드: 밀면 걷기, 끝까지 밀면 빨리 걷기(소리로 짐승이 눈치챔).
	local stick = Instance.new("Frame")
	stick.AnchorPoint = Vector2.new(0, 1)
	stick.Size = UDim2.fromOffset(150, 150)
	stick.Position = UDim2.new(0, 24, 1, -24)
	stick.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	stick.BackgroundTransparency = 0.65
	stick.ZIndex = 3
	local sc = Instance.new("UICorner") sc.CornerRadius = UDim.new(1, 0) sc.Parent = stick
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(62, 62)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(235, 225, 200)
	knob.BackgroundTransparency = 0.25
	knob.ZIndex = 4
	local kc = Instance.new("UICorner") kc.CornerRadius = UDim.new(1, 0) kc.Parent = knob
	knob.Parent = stick
	stick.Parent = gui
	local stickInput, stickVec = nil, Vector2.zero
	local function stickUpdate(posXY)
		local c = stick.AbsolutePosition + stick.AbsoluteSize / 2
		local d = Vector2.new(posXY.X, posXY.Y) - c
		local r = stick.AbsoluteSize.X / 2
		if d.Magnitude > r then d = d.Unit * r end
		stickVec = d / r
		knob.Position = UDim2.new(0.5, d.X, 0.5, d.Y)
	end
	table.insert(conns, stick.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			stickInput = io; stickUpdate(io.Position)
		end
	end))
	table.insert(conns, UIS.InputChanged:Connect(function(io)
		if stickInput and (io == stickInput or (io.UserInputType == Enum.UserInputType.MouseMovement and stickInput.UserInputType == Enum.UserInputType.MouseButton1)) then stickUpdate(io.Position) end
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(io)
		if stickInput and (io == stickInput or io.UserInputType == stickInput.UserInputType) then
			stickInput = nil; stickVec = Vector2.zero; knob.Position = UDim2.fromScale(0.5, 0.5)
		end
	end))
	local dodgeB = button("피하기", UDim2.new(0, 290, 1, -24), Color3.fromRGB(110, 86, 40))
	local quitB = button("돌아가기", UDim2.new(1, -16, 0, 104), Color3.fromRGB(60, 50, 44), UDim2.fromOffset(96, 40))
	quitB.AnchorPoint = Vector2.new(1, 0)
	quitB.TextSize = 15

	-- Match the field/naval right-side action arc. The left side keeps only the actual movement stick.
	local function layoutActions()
		local size = vp.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800,360) end
		local r = LifeActionHud.compute(size.X,size.Y,false)
		LifeActionHud.circle(shootB,r.primary,14,20)
		LifeActionHud.circle(dodgeB,r.dodge,12,16)
		LifeActionHud.circle(breathB,r.breath,11,16)
		LifeActionHud.place(stick,r.stick)
		knob.Size=UDim2.fromOffset(r.knob,r.knob)
		LifeActionHud.place(quitB,r.quit)
		LifeActionHud.fitText(quitB,13,16,false)
		LifeActionHud.place(title,r.title)
		LifeActionHud.fitText(title,12,20,false)
		LifeActionHud.place(timerL,r.timer)
		LifeActionHud.fitText(timerL,11,20,false)
		LifeActionHud.place(hpL,r.hp)
		LifeActionHud.fitText(hpL,12,22,false)
		LifeActionHud.place(infoL,r.info)
		LifeActionHud.fitText(infoL,11,16,true)
		LifeActionHud.place(windL,r.wind)
		LifeActionHud.fitText(windL,11,16,false)
		LifeActionHud.place(coverL,r.cover)
		LifeActionHud.fitText(coverL,11,15,false)
		LifeActionHud.place(trackL,r.track)
		LifeActionHud.fitText(trackL,11,15,false)
		LifeActionHud.place(toast,r.toast)
		LifeActionHud.fitText(toast,11,if r.compact then 16 else 26,true)
	end
	table.insert(conns,vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutActions))
	layoutActions()

	-- 상태
	local camPos = Vector3.new(0, 5, 0)
	local yaw, pitch = 0, -0.04
	local holding, stepping = false, false
	local killCam = nil
	local dodgeUntil, dodgeDir = 0, 1
	-- [손맛] 화면 흔들림·조준 확대 반동. 시스템 '모션 줄이기'면 끈다.
	local shakeT, shakeMag, fovKick = 0, 0, 0
	local hitStopUntil = 0 -- [타격감] 명중 순간 아주 짧게 멈칫(짐승·화면 시간만 느리게)
	local guiService = game:GetService("GuiService")
	local reducedMotion = true
	local visualRng = Random.new()
	local function refreshMotion()
		local ok, value = pcall(function() return guiService.ReducedMotionEnabled end)
		-- 속성을 못 읽으면 기본(움직임 연출 켬). 예전에는 못 읽으면 흔들림·반동이 모두 꺼져 타격감이 없었다.
		reducedMotion = ok and value == true
		if reducedMotion then shakeT, shakeMag, fovKick = 0, 0, 0 end
	end
	refreshMotion()
	local function shake(mag, dur)
		if reducedMotion then return end
		shakeMag, shakeT = math.max(shakeMag, mag), math.max(shakeT, dur)
	end
	local function kick(amount)
		if not reducedMotion then fovKick = amount end
	end
	-- [1인칭 무기 2026-12-24 오너 "총·활·석궁 표현 허접"] 손에 든 무기를 화면 오른쪽 아래에 보여준다(연출만).
	-- 로블 AI 생활 소품 중 화승총 → 석궁 → 활 순서로 있는 것을 쓴다.
	local weapon, weaponTurn = nil, CFrame.identity
	for _, n in { "hunting_musket", "hunting_crossbow", "hunting_bow" } do
		local src = lifeLib and lifeLib:FindFirstChild(n)
		if src and src:IsA("Model") then
			local okW = pcall(function()
				weapon = src:Clone()
				for _, d in weapon:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end end
				local ext = weapon:GetExtentsSize()
				local long = math.max(ext.X, ext.Y, ext.Z)
				weapon:ScaleTo(weapon:GetScale() * 2.6 / long)
				ext = weapon:GetExtentsSize()
				-- 가장 긴 축을 화면 안쪽(-Z)으로
				weaponTurn = if ext.X >= ext.Z and ext.X >= ext.Y then CFrame.Angles(0, math.pi / 2, 0)
					elseif ext.Y >= ext.Z then CFrame.Angles(math.pi / 2, 0, 0) else CFrame.identity
				weapon.Parent = world
			end)
			if okW and weapon then break end
			if weapon then weapon:Destroy() weapon = nil end
		end
	end
	local recoil = 0
	local reloadAt = 0
	local hp = 3
	local kills = {}
	local started = os.clock()
	local finished = false
	local swayT = 0
	local okMotionSignal, motionConnection = pcall(function()
		return guiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(refreshMotion)
	end)
	if okMotionSignal and motionConnection then table.insert(conns, motionConnection) end

	local function say(t, color)
		toast.Text = t
		toast.TextColor3 = color or Color3.fromRGB(255, 220, 120)
		toast.TextTransparency = 0
		task.delay(1.6, function() if toast.Text == t then toast.TextTransparency = 1 end end)
	end
	local function alert(an, why)
		if an.dead or an.state ~= "graze" then return end
		an.state = if an.sp.act == "charge" then "charge" else "flee"
		if why then say(an.sp.name .. (if an.state == "charge" then "이(가) 달려든다! [피하기]" else "이(가) 눈치챘다!"), Color3.fromRGB(255, 160, 120)) end
	end

	local function finish(reason)
		if finished then return end
		finished = true
		for _, an in animals do if an.duckFlight then an.duckFlight.stop() end end
		for _, c in conns do c:Disconnect() end
		say(reason or "사냥 끝")
		-- [정산 카드] 잡은 수·급소·짐승 이름(표시만, 실제 보상은 서버 정산)
		do
			local heads, names = 0, {}
			for _, k in kills do
				if k.head then heads += 1 end
				for _, an in animals do if an.i == k.i then table.insert(names, an.sp.name) break end end
			end
			local stars = if #kills >= 4 then "★★★" elseif #kills >= 2 then "★★" elseif #kills >= 1 then "★" else "—"
			pcall(SuccessFx.summary, gui.Parent, if #kills > 0 then "사냥 결과 " .. stars else "빈손으로 돌아간다",
				{ "잡은 짐승  " .. #kills .. "마리", "급소 명중  " .. heads .. "회", (if #names > 0 then table.concat(names, " · ") else "다음엔 덤불에 숨어 다가가자") }, 4)
		end
		task.delay(1.2, function()
			gui:Destroy()
			opts.onFinish(kills)
		end)
	end

	table.insert(conns, pad.InputChanged:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseMovement and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseMovement then
			local k = if holding then 0.0025 else 0.005
			yaw -= io.Delta.X * k
			pitch = math.clamp(pitch - io.Delta.Y * k, -0.5, 0.35)
		end
	end))
	table.insert(conns, breathB.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then holding = true end
	end))
	table.insert(conns, breathB.InputEnded:Connect(function() holding = false end))
	table.insert(conns, dodgeB.Activated:Connect(function()
		if os.clock() < dodgeUntil + 0.3 then return end
		dodgeUntil = os.clock() + 0.45
		dodgeDir = -dodgeDir
		if Sfx then Sfx.play("sfx_skill_evade", 0.5) end
	end))
	table.insert(conns, quitB.Activated:Connect(function() finish("사냥터를 떠난다") end))

	local function aimRay()
		local sway = if holding then 0.15 else 1
		local sx = math.sin(swayT * 1.7) * 0.012 * sway
		local sy = math.sin(swayT * 2.3 + 1) * 0.009 * sway
		local cf = CFrame.new(camPos) * CFrame.Angles(0, yaw + sx, 0) * CFrame.Angles(pitch + sy, 0, 0)
		return cf, sx, sy
	end

	table.insert(conns, shootB.Activated:Connect(function()
		if reloadAt <= os.clock() then recoil = 1 end
		if finished then return end
		local now = os.clock()
		if now < reloadAt then say("장전 중…", Color3.fromRGB(220, 220, 220)); return end
		reloadAt = now + 2.2
		local cf = aimRay()
		flash.BackgroundTransparency = 0.35
		TweenService:Create(flash, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
		if Sfx then
			Sfx.play("sfx_card_volley", 0.7, 1.15, "sfx_cannon")
			task.delay(0.9, function() if not finished then Sfx.play("sfx_cannon_reload", 0.35, 1.3) end end)
		end
		-- 연기
		local smoke = newPart(world, Vector3.new(1.5, 1.5, 1.5), cf * CFrame.new(0.6, -0.6, -3), Color3.fromRGB(230, 230, 230), Enum.PartType.Ball)
		smoke.Transparency = 0.3
		TweenService:Create(smoke, TweenInfo.new(1.2), { Size = Vector3.new(6, 6, 6), Transparency = 1, CFrame = smoke.CFrame + Vector3.new(0, 2, 0) + wind * 4 * windPower }):Play()
		task.delay(1.3, function() smoke:Destroy() end)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { ground, smoke }
		-- [바람 탄도] 바람은 탄환·화살만 옆으로 민다: 거리 100마다 바람 방향으로 약 2.4스터드 + 약간 낙하.
		local probe = world:Raycast(cf.Position, cf.LookVector * 400, params)
		local dist0 = if probe then (probe.Position - cf.Position).Magnitude else 200
		local aimPoint = cf.Position + cf.LookVector * dist0
		local drift = wind * (dist0 / 100) * 2.4 * windPower - Vector3.new(0, (dist0 / 100) ^ 2 * 0.6, 0)
		local shotDir = ((aimPoint + drift) - cf.Position).Unit
		local hit = world:Raycast(cf.Position, shotDir * 400, params)
		-- 탄도선(바람에 휘는 궤적)
		do
			local prev = cf.Position + cf.LookVector * 2 - Vector3.new(0, 0.4, 0)
			for k = 1, 6 do
				local u = k / 6
				local pt = cf.Position:Lerp(aimPoint, u) + drift * (u * u)
				local seg = newPart(world, Vector3.new(0.07, 0.07, math.max(0.1, (pt - prev).Magnitude)), CFrame.lookAt((prev + pt) / 2, pt), Color3.fromRGB(255, 236, 180), nil, Enum.Material.Neon)
				seg.Transparency = 0.2
				TweenService:Create(seg, TweenInfo.new(0.35), { Transparency = 1 }):Play()
				task.delay(0.36, function() seg:Destroy() end)
				prev = pt
			end
		end
		local target
		if hit then
			for _, an in animals do
				if hit.Instance:IsDescendantOf(an.model) then target = an; break end
			end
		end
		-- 총소리에 가까운 짐승은 놀란다
		for _, an in animals do
			if not an.dead and (an.pos - camPos).Magnitude < 90 then alert(an, false) end
		end
		if not target or target.dead then
			say("빗나갔다", Color3.fromRGB(220, 220, 220))
			return
		end
		local ok, cfb, size = pcall(function() local c, s = target.model:GetBoundingBox() return c, s end)
		local head = ok and hit.Position.Y > cfb.Position.Y + size.Y * 0.2
		target.hp -= if head then 99 else 1
		shake(if head then 0.55 else 0.3, if head then 0.35 else 0.2); kick(if head then 9 else 5) -- 명중 반동
		-- [타격감] 멈칫(히트스톱) + 충격 고리·불꽃 + 피해 숫자 + 화면 테두리 번쩍 + 큰 짐승은 묵직한 소리
		if not reducedMotion then hitStopUntil = os.clock() + (if head then 0.14 else 0.07) end
		pcall(SuccessFx.impact, world, hit.Position, if head then Color3.fromRGB(255, 120, 80) else Color3.fromRGB(255, 226, 160), head or (target.sp.h or 0) > 4)
		pcall(SuccessFx.pop, world, hit.Position + Vector3.new(0, 1, 0), if head then "급소!" elseif target.hp <= 0 then "명중!" else ("-1  (남은 " .. math.max(0, target.hp) .. ")"), if head then Color3.fromRGB(255, 130, 90) else nil)
		pcall(SuccessFx.edge, gui, if head then Color3.fromRGB(255, 110, 70) else Color3.fromRGB(255, 220, 150))
		if Sfx and (target.sp.h or 0) > 4 then Sfx.play("sfx_naval_hull_hit", 0.45, 0.7) end
		-- [타격감] 조준점 X 히트마커 + 맞은 자리에서 깃털(새)/흙먼지(짐승) 튐 + 짐승 움찔
		pcall(SuccessFx.hitMarker, gui, head)
		do
			local col = if target.bird then Color3.fromRGB(240, 236, 226) else Color3.fromRGB(150, 122, 90)
			for k = 1, 9 do
				local a = k * 0.7
				local bit = newPart(world, Vector3.new(0.25, 0.25, 0.25), CFrame.new(hit.Position), col, Enum.PartType.Ball, Enum.Material.SmoothPlastic)
				local dir = Vector3.new(math.cos(a), 0.6 + (k % 3) * 0.3, math.sin(a)) * (if target.bird then 2.2 else 1.4)
				TweenService:Create(bit, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(hit.Position + dir), Transparency = 1, Size = Vector3.new(0.1, 0.1, 0.1) }):Play()
				task.delay(0.56, function() bit:Destroy() end)
			end
			local basePv = target.model:GetPivot()
			pcall(function() target.model:PivotTo(basePv * CFrame.new(0, 0, if head then 1.0 else 0.6) * CFrame.Angles(if head then 0.35 else 0.2, 0, 0)) end)
		end
		if Sfx then Sfx.play("sfx_hit", 0.6) end
		if target.hp <= 0 then
			target.dead = true
			if target.duckFlight then target.duckFlight.stop() end
			table.insert(kills, { i = target.i, head = head })
			local loot = {}
			for g, n in target.sp.loot do table.insert(loot, (if g == "fur" then "털" else "가죽") .. " " .. (n + (if head then 1 else 0))) end
			if target.sp.food > 0 then table.insert(loot, "고기 " .. target.sp.food) end
			say((if head then "급소 명중! " else "명중! ") .. target.sp.name .. "  +" .. table.concat(loot, " · "))
			-- [성공 연출] 큰 제목·금빛 폭발·테두리 + 짐승 쪽으로 잠깐 줌(킬캠). 판정·보상 무관.
			pcall(SuccessFx.success, gui, if head then "급소 명중!" else "사냥 성공!", target.sp.name .. "  +" .. table.concat(loot, " · "),
				{ big = head, color = if head then Color3.fromRGB(255, 120, 80) else nil })
			if Sfx then task.delay(0.15, function() Sfx.play("sfx_fanfare", 0.5) end) end
			killCam = { until_ = os.clock() + 0.9, pos = target.pos + Vector3.new(0, target.sp.h * 0.6, 0) }
			-- Display only the existing session's identified creature; reward/knowledge confirmation awaits server.
			local okLink,link=pcall(Visual.links,target.sp.key,if (target.sp.food or 0)>0 then "meat" else nil)
			local linkLine=if okLink and type(link)=="string" and link~="" then "\n"..link else ""
			pcall(Visual.preview,gui,target.sp.key,target.sp.name,opts.ground,"1마리 · "..(if head then "★★★" else "★★").." · 서버 정산 전"..linkLine)
			-- 쓰러짐: 뼈대 있으면 원본 죽음 동작, 없으면 옆으로 넘어짐
			local base = target.model:GetPivot()
			if target.anim and target.anim.play("death", 1, true) then
				local an = target
				task.spawn(function()
					for _ = 1, 90 do
						if finished or not an.model.Parent then return end
						an.anim.step(1 / 30)
						if an.anim.done then return end
						task.wait(1 / 30)
					end
				end)
			else
			for k = 1, 10 do
				task.delay(k * 0.03, function() pcall(function() target.model:PivotTo(base * CFrame.Angles(0, 0, math.rad(9 * k)) - Vector3.new(0, k * 0.08, 0)) end) end)
			end
			end
		else
			say(target.sp.name .. " 부상! 한 발 더", Color3.fromRGB(255, 190, 140))
			alert(target, true)
		end
	end))

	local lastStepSound = 0
	killCam = nil
	local nextTrackUpdate = 0

	table.insert(conns, RunService.RenderStepped:Connect(function(dt)
		if finished then return end
		dt = math.min(dt, 0.05)
		if os.clock() < hitStopUntil then dt *= 0.06 end
		swayT += dt
		local left = duration - (os.clock() - started)
		timerL.Text = string.format("⏱ %d초  ·  사냥 %d", math.max(0, math.ceil(left)), #kills)
		if left <= 0 then finish("해가 진다. 사냥 끝") return end
		-- 이동
		local look = Vector3.new(math.sin(-yaw), 0, -math.cos(-yaw))
		local side = Vector3.new(math.cos(-yaw), 0, math.sin(-yaw))
		-- 패드 + 키보드(WASD) 이동
		local mv = stickVec
		if UIS.KeyboardEnabled then
			local kx = (if UIS:IsKeyDown(Enum.KeyCode.D) then 1 else 0) - (if UIS:IsKeyDown(Enum.KeyCode.A) then 1 else 0)
			local ky = (if UIS:IsKeyDown(Enum.KeyCode.S) then 1 else 0) - (if UIS:IsKeyDown(Enum.KeyCode.W) then 1 else 0)
			if kx ~= 0 or ky ~= 0 then mv = Vector2.new(kx, ky).Unit * (if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then 1 else 0.7) end
		end
		local push = mv.Magnitude
		stepping = push > 0.15
		if stepping then
			local fast = push > 0.92
			local speed = if fast then 9 else 5 * push
			camPos += (look * -mv.Y + side * mv.X) * speed * dt
			local gap = if fast then 0.32 else 0.6
			if os.clock() - lastStepSound > gap and Sfx then lastStepSound = os.clock(); Sfx.play("sfx_deck_step", if fast then 0.3 else 0.15, 0.8) end
			-- 빨리 걸으면 발소리로 가까운 짐승이 눈치챈다(잠행 손맛).
			if fast then
				for _, an in animals do
					if not an.dead and an.state == "graze" and (an.calm or 0) <= 0 and (an.pos - camPos).Magnitude < 32 then alert(an, true) end
				end
			end
		end
		local dodging = os.clock() < dodgeUntil
		local eye = camPos + (if dodging then side * dodgeDir * 5 else Vector3.zero)
		if shakeT > 0 then
			shakeT = math.max(0, shakeT - dt)
			local k = shakeMag * math.min(1, shakeT / 0.25)
			eye += Vector3.new(visualRng:NextNumber(-0.5, 0.5) * k, visualRng:NextNumber(-0.5, 0.5) * k, visualRng:NextNumber(-0.5, 0.5) * k)
			if shakeT <= 0 then shakeMag = 0 end
		end
		fovKick = math.max(0, fovKick - dt * 40)
		local fov = (if holding then 34 else 62) + fovKick
		cam.FieldOfView += (fov - cam.FieldOfView) * math.min(1, dt * 10)
		local cf, sx, sy = aimRay()
		cam.CFrame = CFrame.new(eye) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		if weapon then
			recoil = math.max(0, recoil - dt * 4)
			local walkBob = if stepping then math.sin(swayT * 9) * 0.05 else math.sin(swayT * 1.6) * 0.015
			local aimIn = if holding then 1 else 0
			local wcf = cam.CFrame * CFrame.new(0.95 - aimIn * 0.75, -0.8 + aimIn * 0.35 + walkBob, -2.1 + recoil * 0.35)
				* CFrame.Angles(recoil * 0.25, 0, 0) * weaponTurn
			pcall(function() weapon:PivotTo(wcf) end)
		end
		if killCam and os.clock() < killCam.until_ then
			-- 킬캠: 쓰러지는 짐승을 확대해 바라본다
			cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(eye, killCam.pos), 0.85)
			cam.FieldOfView += (24 - cam.FieldOfView) * math.min(1, dt * 12)
		end		-- 조준점이 흔들리는 모습 (화면 중앙 기준)
		local vs = vp.AbsoluteSize
		cross.Position = UDim2.new(0.5, sx * vs.X * 1.6, 0.5, -sy * vs.Y * 1.6)
		local r = math.clamp((reloadAt - os.clock()) / 2.2, 0, 1)
		reloadBar.Size = UDim2.fromOffset(math.floor(60 * r), 5)
		-- 바람 표시 (화면 기준 방향)
		local rel = math.deg(math.atan2(wind.X, -wind.Z) + yaw)
		local arrows = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }
		windL.Text = "바람 " .. arrows[(math.floor(((rel % 360) + 22.5) / 45) % 8) + 1] .. string.rep("·", math.floor(windPower * 3)) .. "  (탄이 바람 쪽으로 흐름)"
		-- 엄폐: 덤불·풀숲·큰 바위 곁이면 짐승이 눈치채는 거리 절반
		inCover = false
		for _, c in coverBushes do
			local d = Vector3.new(camPos.X - c.pos.X, 0, camPos.Z - c.pos.Z).Magnitude
			if d < c.r then inCover = true break end
		end
		if coverL then coverL.Visible = inCover end
		-- 5Hz (only a bounded, local trail; no visibility through distant terrain).
		local now = os.clock()
		if now >= nextTrackUpdate then
			nextTrackUpdate = now + 0.2
			for _, an in animals do
				if an.lastTrackPos and not an.dead and (an.alt or 0) < 0.2 then
					local travelled = Vector3.new(an.pos.X, 0, an.pos.Z) - an.lastTrackPos
					if travelled.Magnitude >= TRACK_SPACING then
						leaveTrack(an.pos, travelled, 0)
						an.lastTrackPos = Vector3.new(an.pos.X, 0, an.pos.Z)
					end
				end
			end
			local evidence = nearbyTrack(camPos)
			trackL.Visible = evidence ~= nil
			if evidence then
				local bearing = math.deg(math.atan2(evidence.direction.X, -evidence.direction.Z) + yaw)
				local arrow = arrows[(math.floor(((bearing % 360) + 22.5) / 45) % 8) + 1]
				local freshness = if now - evidence.time < 12 then "최근 발자국" else "오래된 발자국"
				trackL.Text = freshness .. " " .. arrow .. " · 현재 위치 아님"
			end
		end
		-- 짐승
		for _, an in animals do
			if not an.dead then
				local to = camPos - an.pos
				local dist = to.Magnitude
				if an.state == "graze" then
					an.t -= dt
					an.calm = math.max(0, (an.calm or 0) - dt)
					if an.t <= 0 then
						an.eating = not an.eating
						an.t = if an.eating then math.random() * 2.5 + 1.5 else math.random() * 3 + 1
						if not an.eating then an.yaw += (math.random() - 0.5) * 2 end
					end
					local fwd = Vector3.new(-math.sin(an.yaw), 0, -math.cos(an.yaw))
					if not an.eating then an.pos += fwd * 1.2 * dt end
					-- 냄새: 사냥꾼 → 짐승 방향으로 바람이 불면 눈치챈다. 너무 가까워도.
					local dirTo = (an.pos - camPos).Unit
					-- 첫 짐승은 처음 8초 동안 냄새·거리로는 눈치채지 않는다(쏘면 반응).
					-- [오너 2026-12-24] 바람은 화살·총탄에만 쓴다. 짐승은 눈(거리)·발소리로만 눈치챈다.
					local hide = if inCover then 0.5 else 1
					if an.calm <= 0 and dist < 22 * hide then alert(an, true) end
					place(an, 0, if an.eating then "eat" else "walk", dt)
				elseif an.state == "flee" and an.bird then
					-- [조류 2026-12-24 오너 "조류는 왜 안 나와?"] 놀라면 날갯짓하며 솟아올라 멀리 날아간다(날아가는 새도 쏠 수 있음).
					local away = Vector3.new(-to.X, 0, -to.Z)
					if away.Magnitude < 0.01 then away = Vector3.new(0, 0, -1) end
					away = away.Unit
					-- 종마다 솟는 속도·날갯짓이 다르다(작은 새 빠른 날갯짓, 수리·사다새는 느린 활공)
					local climb = an.sp.climb or 9
					an.alt = math.min((an.alt or 0) + dt * (if (an.alt or 0) < 6 then climb else climb * 0.4), 22 + (an.sp.h or 1) * 2)
					an.pos += (away * an.sp.speed * 0.9 + Vector3.new(math.sin(swayT * 3 + an.i) * 2, 0, 0)) * dt
					an.yaw = math.atan2(-away.X, -away.Z)
					local nativeFly = an.anim and an.anim.play("fly", an.sp.flap or 1.2)
					if nativeFly then
						if an.duckFlight then an.duckFlight.stop() end
						an.anim.step(dt)
					elseif an.duckFlight then
						an.duckFlight.step(dt, an.sp.flap or 1.2)
					elseif an.anim then
						an.anim.step(dt)
					end
					local orientation=CFrame.Angles(0,an.yaw,0)*CFrame.Angles(-.25,0,math.sin(swayT*2)*.2)
					local clearance=math.max(0,an.alt+math.sin(swayT*14)*.15)
					pcall(function() an.model:PivotTo(cachedAnimalGroundPose(an,orientation,clearance)) end)
					if (an.pos - camPos).Magnitude > 220 then
						an.dead = true
						if an.duckFlight then an.duckFlight.stop() end
						pcall(function() an.model:Destroy() end)
					end
				elseif an.state == "flee" then
					local away = Vector3.new(-to.X, 0, -to.Z).Unit
					an.pos += away * an.sp.speed * dt
					an.yaw = math.atan2(-away.X, -away.Z)
					place(an, 0, "run", dt)
					if dist > 220 then an.dead = true; pcall(function() an.model:Destroy() end) end
				elseif an.state == "charge" then
					an.cool -= dt
					local toward = Vector3.new(to.X, 0, to.Z)
					-- 큰 짐승이 카메라를 가득 덮지 않게 몸집만큼 앞에서 멈춘다(덮치는 판정도 같은 거리).
					local reach = 3 + an.sp.h * 0.5
					local horizontal = toward.Magnitude
					local direction = if horizontal > 1e-4 then toward.Unit else Vector3.new(-math.sin(an.yaw), 0, -math.cos(an.yaw))
					local moved=false
					if an.cool <= 0 and horizontal > reach then
						local step = math.min(an.sp.speed * dt, horizontal - reach)
						moved=step>1e-4
						an.pos += direction * step
						horizontal -= step
						an.yaw = math.atan2(-direction.X, -direction.Z)
					end
					if horizontal < reach + 1.5 and an.cool <= 0 then
						an.cool = 2.2
						an.pos -= direction * 8
						place(an, 0, "run", dt)
						if os.clock() < dodgeUntil then
							say("피했다!", Color3.fromRGB(180, 255, 180))
							kick(8) -- 아슬아슬한 회피: 시야가 넓어지는 순간
						else
							hp -= 1
							hpL.Text = string.rep("❤", hp) .. string.rep("♡", 3 - hp)
							flash.BackgroundColor3 = Color3.fromRGB(200, 30, 20)
							flash.BackgroundTransparency = 0.4
							TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
							task.delay(0.45, function() flash.BackgroundColor3 = Color3.fromRGB(255, 240, 200) end)
							if Sfx then Sfx.play("sfx_naval_hull_hit", 0.5, 1.4) end
							shake(0.6 + an.sp.h * 0.08, 0.4) -- 덮쳐질 때 큰 짐승일수록 크게 흔들림
							if hp <= 0 then finish("크게 다쳤다. 사냥을 멈춘다") return end
						end
					else
						-- During the existing attack cooldown the animal is stationary;
						-- do not run in place or kick up dust until it actually advances.
						place(an, 0, if moved then "run" else nil, dt)
					end
				end
			end
		end
	end))
	if Sfx then Sfx.play("sfx_wind", 0.3) end
	return gui
end

return M

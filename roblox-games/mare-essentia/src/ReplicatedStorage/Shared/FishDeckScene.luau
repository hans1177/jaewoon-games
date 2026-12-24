--!nonstrict
-- [조업 갑판 미니게임 2026-12-23] 화면 연출만 담당한다. 물고기 떼 목록은 서버 토큰이 정하고 결과는 서버가 다시 검증한다.
-- 흐름: 새 떼·물빛이 보이는 곳 찾기(끌어서 방향) → [그물] 꾹 눌러 힘 모아 던지기 → 가라앉는 동안 기다림
--      → 당기기 막대가 초록 칸에 올 때 [당기기] (완벽 = 전부, 어긋남 = 절반) → 갑판에 퍼덕이는 생선
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Visual = require(script.Parent:WaitForChild("LifeCatchPresentation"))
local LifeFish = require(script.Parent:WaitForChild("LifeFish"))
local AnimalAnimator = require(script.Parent:WaitForChild("AnimalAnimator"))
local AnimalProof = require(script.Parent:WaitForChild("AnimalRegisteredProof"))
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
local GuiService = game:GetService("GuiService")
local SuccessFx = require(script.Parent:WaitForChild("LifeSuccessFx"))
local LifeActionHud = require(script.Parent:WaitForChild("LifeActionHud")).using({
	Instance=Instance, Vector2=Vector2, UDim2=UDim2, UDim=UDim, Enum=Enum,
})
local M = {}
-- Exact approved original Swim_Slow clips only. Source skinning/rotation samples
-- stay within the original vertical bounds even at the existing ±.025 roll.
-- A different imported axis, rig, texture-only fallback or revision remains static.
local NATIVE_SWIM = {
 ["Animals/zoo_herring"] = {id=106273015730832,sha="5688bacc384001a186a6fd486c245d0d8d8e45425ef050a3f29d168ccf542e99",x=.198,y=.296,tail=.1304,bones=16,frames=22,duration=1.4},
 ["Animals/zoo_tuna"] = {id=115808312211849,sha="8124c0d2f4abe43fadf6e5790aecfc473716b535e2be56cfd4197a0d2f804836",x=.455,y=.476,tail=.3853,bones=8,frames=20,duration=1.233},
}
local function nativeSwimmer(visual,key)
 local spec=NATIVE_SWIM[key]
 local m,size=visual.model,visual.boundsSize
 if not spec or not m.Parent then return nil end
 local proof=AnimalProof[key]
 if AssetIds[key]~=spec.id or not proof or proof.assetId~=spec.id or proof.sourceSha256~=spec.sha
  or proof.usePermissionGranted~=true or m:GetAttribute("RobloxAiReplacement")==true
  or m:GetAttribute("MareNativeSourceAssetKey")~=key or m:GetAttribute("MareNativeSourceAssetId")~=spec.id then return nil end
 -- These exact source GLBs have the head-tail axis along Z. Verify the actual
 -- imported proportions before trusting the source vertical motion budget.
 if not (size.Z>size.X*1.15 and size.Z>size.Y*1.15)
  or math.abs(size.X/size.Z-spec.x)>.045 or math.abs(size.Y/size.Z-spec.y)>.045 then return nil end
 local ok,anim=pcall(function()
  local a=AnimalAnimator.attach(m,key:match("^Animals/(.+)$"))
  if not a then return nil end
  local clip=a.data.swim
  assert(clip and #clip.bones==spec.bones and #clip.frames==spec.frames and clip.fps==15 and math.abs(clip.dur-spec.duration)<.001)
  local body,body2=a.bones.Body1,a.bones.Body2
  local tail,tail2,tail3,fin=a.bones.Tail1,a.bones.Tail2,a.bones.Tail3,a.bones.TailFin
  assert(body and body2 and tail and tail2 and tail3 and fin)
  assert(body2.Parent==body and tail2.Parent==tail and tail3.Parent==tail2 and fin.Parent==tail3)
  for _,name in clip.bones do
   local bone=a.bones[name]
   local _,angle=bone.Transform:ToAxisAngle()
   assert(bone.Transform.Position.Magnitude<.001 and math.abs(angle)<.001)
  end
  local pivot=m:GetPivot()
  local bc,tc,fc=pivot:ToObjectSpace(body.WorldCFrame),pivot:ToObjectSpace(tail.WorldCFrame),pivot:ToObjectSpace(fin.WorldCFrame)
  local span=fc.Position-tc.Position
  assert(math.abs(span.Z/size.Z-spec.tail)<.05 and math.abs(span.X)<size.Z*.03 and math.abs(span.Y)<size.Z*.03)
  assert(bc.RightVector.X>.95)
  if key=="Animals/zoo_herring" then
   assert(bc.UpVector.Y>.95 and tc.RightVector.X>.95 and tc.UpVector.Y>.95)
  else
   assert(bc.UpVector.Z<-.95 and bc.LookVector.Y<-.95 and tc.RightVector.X<-.95 and tc.UpVector.Z>.95 and tc.LookVector.Y<-.95)
  end
  if not a.play("swim",1) then return nil end
  return a
 end)
 return if ok then anim else nil
end
-- Exact existing herring-gull Fly_Flap rotation samples, not synthetic wing motion.
-- Source GLB 1e98a2d...8561 has 28 joints, mirrored X-span wing chains, and the
-- existing generated fly clip is 17 bones / 10 frames at 15 Hz (0.633 seconds).
-- The generic/fallback discovery model, AI replacements and unverified revisions
-- keep today's static pose; no fallback clip or asset identity is inferred.
local function nativeGull(bm)
 local m,size=bm.model,bm.boundsSize
 local key,id="Animals/zoo_gull",89621591786197
 local proof=AnimalProof[key]
 if not size or not m.Parent or AssetIds[key]~=id or not proof or proof.assetId~=id
  or proof.sourceSha256~="1e98a2d83328ea3e42a127b01478b4caa25783bbc0f0c83296997ab9bbfe8561"
  or proof.usePermissionGranted~=true or m:GetAttribute("RobloxAiReplacement")==true
  or m:GetAttribute("MareNativeSourceAssetKey")~=key or m:GetAttribute("MareNativeSourceAssetId")~=id then return nil end
 -- Original mesh bounds X=4.89458, Y=1.09828, Z=2.44812, before existing clone scaling.
 if size.X<=.05 or math.abs(size.Y/size.X-.22438)>.05 or math.abs(size.Z/size.X-.50017)>.05 then return nil end
 local ok,anim=pcall(function()
  local a=AnimalAnimator.attach(m,"zoo_gull")
  if not a then return nil end
  local clip=a.data.fly
  assert(clip and #clip.bones==17 and #clip.frames==10 and clip.fps==15 and math.abs(clip.dur-.633)<.001)
  local count=0
  for _,d in m:GetDescendants() do if d:IsA("Bone") then count+=1 end end
  assert(count==28)
  local spine=m:FindFirstChild("Spine2",true)
  assert(spine and spine:IsA("Bone"))
  local pivot=m:GetPivot()
  for _,side in {"L","R"} do
   local sign=if side=="L" then -1 else 1
   local w1,w2,w3=a.bones["Wing_"..side.."1"],a.bones["Wing_"..side.."2"],a.bones["Wing_"..side.."3"]
   assert(w1 and w2 and w3 and w1.Parent==spine and w2.Parent==w1 and w3.Parent==w2)
   for i=1,3 do
    local primary=a.bones["Primary_"..side..i]
    assert(primary and primary.Parent==w3)
   end
   local f1,f3=pivot:ToObjectSpace(w1.WorldCFrame),pivot:ToObjectSpace(w3.WorldCFrame)
   local span=f3.Position-f1.Position
   -- Reject an incompatible import basis rather than applying source quaternion deltas
   -- to an arbitrary reoriented rig. The source has mirrored local X/Z wing bases.
   assert(math.abs(span.X/size.X-sign*.28172)<.045 and math.abs(span.Y/size.X)<.035 and math.abs(span.Z/size.X)<.035)
   assert(f1.UpVector.X*sign>.95 and f1.RightVector.Z*sign>.95 and f1.LookVector.Y<-.95)
  end
  for _,name in clip.bones do
   local bone=a.bones[name]
   local _,angle=bone.Transform:ToAxisAngle()
   assert(bone.Transform.Position.Magnitude<.001 and math.abs(angle)<.001)
  end
  -- Exact source flight pose also tucks the legs; Root rotation is source-local
  -- (maximum ~5 degrees), while the existing model pivot/orbit remains unchanged.
  if not a.play("fly",1,false) or a.key~="fly" then return nil end
  return a
 end)
 return if ok then anim else nil
end
-- Shared by the input release, preview, and landing check. This does not predict
-- moving schools at impact or change the original distance/quality rules.
local function castPoint(yaw, charge)
 local distance=18+charge*48
 local look=Vector3.new(-math.sin(yaw),0,-math.cos(yaw))
 return Vector3.new(0,0,3)+look*distance,distance
end
local function schoolAt(groups, land)
 for _,g in groups do
  if not g.caught and (g.pos-land).Magnitude<4+g.size then return g end
 end
 return nil
end
-- UI only: sample a copy of the swimmer's deterministic movement. The real
-- school advances only in RenderStepped below; impact still calls schoolAt.
-- 0.9 s is flight, 0.2 s allows cache age/scheduling uncertainty. No RNG.
local function previewSchoolPath(g)
 local pos,dir,wander=g.pos,g.dir,g.wander or 0
 local path={}
 local dt=.05
 for step=1,22 do
  wander+=dt
  dir+=math.sin(wander*.6+g.i*1.3)*.9*dt
  local dart=if math.sin(wander*.37+g.i)>.92 then 2.6 else 1
  local speed=(2.4+g.size*.15)*dart
  pos+=Vector3.new(math.cos(dir),0,math.sin(dir))*dt*speed
  if pos.Magnitude>62 or pos.Z>-6 then
   local home=Vector3.new(0,pos.Y,-34)-pos
   local want=math.atan2(home.Z,home.X)
   local diff=(want-dir+math.pi)%(2*math.pi)-math.pi
   dir+=math.clamp(diff,-2.5*dt,2.5*dt)
  end
  if step%3==0 or step==22 then table.insert(path,pos) end
 end
 return path
end
local function previewGuideState(groups,land,paths)
 local currentRisk,nearPath,lead=false,false,false
 -- Reserve a little room for frame-rate differences and unobserved motion
 -- between sampled points. Green is an estimate, never a catch promise.
 local margin=1.2
 for _,g in groups do
  if not g.caught then
   local radius=4+g.size
   local now=(g.pos-land).Magnitude
   local path=paths[g]
   local stable=now<=radius-margin and path~=nil and #path==8
   currentRisk=currentRisk or now<radius
   if path then
    for _,pos in path do
     local distance=(pos-land).Magnitude
     stable=stable and distance<=radius-margin
     nearPath=nearPath or distance<radius
    end
    if now>=radius and path[6] and (path[6]-land).Magnitude<=radius-margin then lead=true end
   end
   if stable then return "STABLE" end
  end
 end
 if currentRisk then return "CAUTION" end
 if lead then return "LEAD" end
 return if nearPath then "CAUTION" else "CLEAR"
end
-- Project into the actual ViewportFrame dimensions, not Workspace.CurrentCamera.
-- FOV is vertical; the camera-local forward axis is -Z.
local function projectWater(cam, viewport, point)
 local q=cam.CFrame:PointToObjectSpace(point)
 local depth=-q.Z
 if depth<=.05 or viewport.X<2 or viewport.Y<2 then return nil end
 local focal=viewport.Y/(2*math.tan(math.rad(cam.FieldOfView)*.5))
 local x=viewport.X*.5+q.X*focal/depth
 local y=viewport.Y*.5-q.Y*focal/depth
 if x<12 or x>viewport.X-12 or y<70 or y>viewport.Y-90 then return nil end
 return Vector2.new(x,y),math.clamp(3*focal/depth,18,58)
end

local function part(parent, size, cf, color, shape, material, transparency)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	if shape then p.Shape = shape end
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Parent = parent
	return p
end

function M.run(opts)
	local Sfx = opts.Sfx
	local schools = opts.schools or {}
	local duration = opts.duration or 80
	local gui = Instance.new("ScreenGui")
	gui.Name = "FishDeckScene"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 70
	gui.Parent = opts.playerGui
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	-- Use the gradient's authored colors directly, not a second blue multiplier.
	vp.BackgroundColor3 = Color3.new(1, 1, 1)
	vp.Ambient = Color3.fromRGB(150, 160, 170)
	vp.LightColor = Color3.fromRGB(255, 245, 225)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = gui
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(61, 111, 160)),
		ColorSequenceKeypoint.new(.48, Color3.fromRGB(177, 207, 223)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(133, 173, 193)),
	})
	sky.Parent = vp
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 60
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- 바다와 갑판
	local sea = part(world, Vector3.new(900, 1, 900), CFrame.new(0, -1, -200), Color3.fromRGB(29, 91, 119), nil, Enum.Material.Glass, .74)
	-- ViewportFrame cannot use Terrain's wave shader. Use a small tapered field
	-- of shallow moving crests, not brighter fish proxies or an opaque water lid.
	-- Spread the far rows wider so the field remains readable as the player pans.
	local seaRipples = {}
	for i=1,42 do
		local row, col=math.floor((i-1)/7),(i-1)%7
		local dx=(col-3)*(11+row*3)+math.sin(i*2.17)*3.4
		local dz=-7-row*17+math.cos(i*1.91)*3
		local stretch=4.4+row*1.5+math.sin(i*1.4)*1.5
		local alpha=.32+row*.045
		local crest=part(world,Vector3.new(stretch,.024,.26+row*.065),CFrame.new(dx,-.475,dz),
			Color3.fromRGB(180,219,224),nil,Enum.Material.SmoothPlastic,alpha)
		table.insert(seaRipples,{part=crest,x=dx,z=dz,phase=i*1.73,alpha=alpha})
	end
	local function schoolVisualSize(key)
		return if key=="Animals/zoo_herring" then 2.1 elseif key=="Animals/zoo_tuna" then 3.2 else 2.6
	end
	local function schoolVisualPose(size)
		-- Longest imported axis should lie along the swimming direction; a
		-- tall rotated source otherwise appears to stand on its tail.
		if size.Y>size.X*1.15 and size.Y>size.Z*1.15 then
			return CFrame.Angles(math.pi/2,0,0),size.Z
		elseif size.X>size.Z*1.15 and size.X>size.Y*1.15 then
			return CFrame.Angles(0,math.pi/2,0),size.Y
		end
		return CFrame.new(),size.Y
	end
	-- The scaled source bounding box is centered by Visual.place. Project its
	-- rotated half-extents onto world up so even a rolled fish stays underwater.
	local function shallowSchoolCenterY(surface,orientation,size,phase)
		local halfY=.5*(math.abs(orientation.RightVector.Y)*size.X
			+math.abs(orientation.UpVector.Y)*size.Y+math.abs(orientation.LookVector.Y)*size.Z)
		local clearance=.025+.025*(1+math.sin(phase))
		return surface-halfY-clearance
	end
	local deck = part(world, Vector3.new(10, 0.6, 7), CFrame.new(0, 1.2, 4), Color3.fromRGB(122, 84, 52), nil, Enum.Material.WoodPlanks)
	for _, x in { -5, 5 } do part(world, Vector3.new(0.5, 1.2, 7), CFrame.new(x, 2, 4), Color3.fromRGB(96, 64, 40), nil, Enum.Material.Wood) end
	part(world, Vector3.new(10, 1.2, 0.5), CFrame.new(0, 2, 0.6), Color3.fromRGB(96, 64, 40), nil, Enum.Material.Wood)
	local mast = part(world, Vector3.new(0.5, 9, 0.5), CFrame.new(-3.6, 6, 6), Color3.fromRGB(90, 62, 40), nil, Enum.Material.Wood)
	local lifeLib = ReplicatedStorage:FindFirstChild("MareAssets") and ReplicatedStorage.MareAssets:FindFirstChild("Life")
	local function prop(name, cf, deferTexture)
		local src = lifeLib and lifeLib:FindFirstChild(name)
		if not (src and src:IsA("Model")) then return nil end
		local m = src:Clone()
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end end
		pcall(function() m:PivotTo(cf) end)
		-- Exact existing single-mesh net bundle: the AI shelf pivot is near the
		-- model center, so Y1.6 otherwise leaves half of the bundle in the deck.
		-- The measured support adjustment does not move its X/Z or change its
		-- size; other decor remains as before (raising those can obscure fish).
		if name == "fishing_net_bundle" and m:GetAttribute("RobloxAiReplacement") == true then
			pcall(function()
				local mesh
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						if mesh or not d:IsA("MeshPart") then return end
						mesh = d
					end
				end
				if not mesh or mesh.MeshId ~= "rbxassetid://73524251877365"
					or mesh.TextureID ~= "rbxassetid://95390831681162" or not mesh.Anchored
					or mesh.CanCollide or mesh.CanQuery then return end
				local box, size = m:GetBoundingBox()
				local expected = Vector3.new(.7752, 1.2, .7657)
				if (mesh.Size-expected).Magnitude > .005 or (size-expected).Magnitude > .005
					or box.RightVector.X < .9999 or box.UpVector.Y < .9999
					or box.LookVector.Z > -.9999
					or math.abs(box.Position.X+2) > .02 or math.abs(box.Position.Z-6) > .02 then return end
				local rise = deck.Position.Y+deck.Size.Y*.5+.02-(box.Position.Y-size.Y*.5)
				if rise < .45 or rise > .59 then return end
				m:PivotTo(m:GetPivot()+Vector3.new(0,rise,0))
			end)
		end
		if deferTexture then
			local textures, targets = {}, {}
			for _, d in m:GetDescendants() do
				if d:IsA("MeshPart") and d.TextureID ~= "" then
					table.insert(textures, d.TextureID)
					table.insert(targets, d)
				end
			end
			if #textures > 0 then
				local pending = true
				task.delay(8, function()
					if pending then pending = false; m:Destroy() end
				end)
				task.spawn(function()
					local ok = pcall(function()
						ContentProvider:PreloadAsync(targets)
						for _, texture in textures do
							assert(ContentProvider:GetAssetFetchStatus(texture) == Enum.AssetFetchStatus.Success)
						end
					end)
					if not pending then return end
					pending = false
					if ok and gui.Parent and world.Parent then m.Parent = world else m:Destroy() end
				end)
				return nil
			end
		end
		m.Parent = world
		return m
	end
	prop("fish_crate", CFrame.new(-3.25, 1.6, 2.65), true) -- visible foredeck, not behind the camera flank
	prop("fishing_net_bundle", CFrame.new(-2, 1.6, 6))
	prop("salt_barrel", CFrame.new(4, 1.6, 2.5), true)

	local birdModels = {}
	local visualRng = Random.new() -- 연출 전용 난수(기존 시드 순서 보존)
	local function vrnd(lo, hi) return visualRng:NextNumber(lo, hi) end
	-- [물보라 2026-12-24 오너 "연출 디테일·시각적 재미"] 물결 고리 + 물방울 포물선. 연출 전용(판정 무관).
	local surfaceY = sea.Position.Y + sea.Size.Y / 2
	local splashCount = 0
	local function splash(pos, power)
		if splashCount > 60 or not gui.Parent or not world.Parent then return end
		power = power or 1
		local base = Vector3.new(pos.X, surfaceY + 0.05, pos.Z)
		local ring = part(world, Vector3.new(0.1, 1.2 * power, 1.2 * power), CFrame.new(base) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(235, 245, 250), Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, 0.2)
		splashCount += 1
		TweenService:Create(ring, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.1, 7 * power, 7 * power), Transparency = 1 }):Play()
		task.delay(0.92, function() ring:Destroy(); splashCount -= 1 end)
		for k = 1, math.floor(6 + 4 * power) do
			local a = k * 2.399
			local d = part(world, Vector3.new(0.28, 0.28, 0.28) * math.sqrt(power), CFrame.new(base), Color3.fromRGB(225, 240, 250), Enum.PartType.Ball, Enum.Material.Glass, 0.15)
			splashCount += 1
			local out = Vector3.new(math.cos(a), 0, math.sin(a)) * (1.2 + vrnd(0, 1.6)) * power
			local up = (2 + vrnd(0, 2.5)) * power
			task.spawn(function()
				local t0 = os.clock()
				while d.Parent do
					local u = (os.clock() - t0) / 0.7
					if u >= 1 then break end
					d.CFrame = CFrame.new(base + out * u + Vector3.new(0, up * 4 * u * (1 - u), 0))
					d.Transparency = 0.15 + u * 0.8
					task.wait()
				end
				d:Destroy(); splashCount -= 1
			end)
		end
	end
	local function flashGold()
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1); f.BorderSizePixel = 0; f.ZIndex = 9
		f.BackgroundColor3 = Color3.fromRGB(255, 226, 140); f.BackgroundTransparency = 0.45
		f.Parent = gui
		TweenService:Create(f, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		task.delay(0.52, function() f:Destroy() end)
	end
	local camKick = 0
	local jumpAt = 1.2
	-- 물고기 떼: 물속 그림자 + 위를 도는 새 떼 + 물빛 반짝임
	local seedX = #schools * 977 + 13
	local function rnd(lo, hi)
		seedX = (seedX * 48271) % 2147483647
		return lo + (hi - lo) * (seedX / 2147483647)
	end
	local groups = {}
	local previewPaths={}
	local previewAt=-math.huge
	for i, size in schools do
		local a, r = rnd(-0.9, 0.9), rnd(22, 60)
		-- 첫 물고기 떼는 갑판 가까이(실물 물고기가 보이게). 난수 호출 수는 그대로.
		if i == 1 then a, r = a * 0.15, 10 + (r - 22) * (3 / 38) end
		local pos = Vector3.new(math.sin(a) * r, -0.2, -math.cos(a) * r)
		local shadow = part(world, Vector3.new(0.1, 3 + size, 2 + size * 0.6), CFrame.new(pos), Color3.fromRGB(14, 40, 60), Enum.PartType.Cylinder, nil, 1)
		shadow.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
		local birds = {}
		-- [갈매기 2026-12-24 오너 "갈매기 제대로 자산 연결"] 등록 갈매기 실물 모델을 우선, 없으면 흰 조각.
		for b = 1, 3 do
			local gm, goff, gsize = Visual.clone("Animals/zoo_gull", world, 1.6, "max")
			if not gm then gm, goff, gsize = Visual.clone("Animals/discovery_seagull", world, 1.6, "max") end
			local fb = part(world, Vector3.new(0.9, 0.12, 0.35), CFrame.new(pos + Vector3.new(0, 6, 0)), Color3.fromRGB(240, 240, 236))
			fb.Transparency = 1 -- anchor only; a missing gull is never replaced by a white block
			birds[b] = fb
			if gm then birdModels[fb] = { model = gm, offset = goff, boundsSize = gsize } end
		end
		local glint = part(world, Vector3.new(.16,.018,1.35), CFrame.new(pos.X,sea.Position.Y+sea.Size.Y*.5+.035,pos.Z), Color3.fromRGB(207,239,244), nil, Enum.Material.SmoothPlastic,.60)
		-- Two lightweight water streaks are a location cue, not fish models.
		local wake={}
		for k=1,2 do
			wake[k]=part(world,Vector3.new(.14,.025,2.1),CFrame.new(pos),Color3.fromRGB(199,229,238),nil,Enum.Material.SmoothPlastic,.48)
		end
		local name,key=LifeFish.visualKind(opts.kinds or {},i)
		local fishVisuals={}
		-- Illustration only, does not identify the server catch. No added RNG draws.
		for n=1,math.clamp(size+1,3,6) do
			local model,offset,modelSize=Visual.clone(key,world,schoolVisualSize(key),"max")
			if model then
				local rotation,height=schoolVisualPose(modelSize)
				Visual.place(model,offset,CFrame.new(pos.X,shallowSchoolCenterY(sea.Position.Y+sea.Size.Y*.5,rotation,modelSize,0),pos.Z)*rotation)
				table.insert(fishVisuals,{model=model,offset=offset,rotation=rotation,height=height,boundsSize=modelSize})
			end
		end
		world:SetAttribute("FishVisual"..i, tostring(name)..":"..#fishVisuals)
		table.insert(groups, { i = i, size = size, pos = pos, dir = rnd(0, math.pi * 2), shadow = shadow, birds = birds, glint = glint, wake = wake, caught = false, visualName=name, visualKey=key, fishVisuals=fishVisuals, visualTarget=math.clamp(size+1,3,6) })
	end

	-- HUD
	local function label(text, size, pos, anchor, ts)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size, l.Position, l.AnchorPoint = size, pos, anchor or Vector2.zero
		l.Font = Enum.Font.GothamBold
		l.TextSize = ts or 18
		l.TextColor3 = Color3.fromRGB(255, 248, 225)
		l.TextStrokeTransparency = 0.4
		l.Text = text
		l.Parent = gui
		return l
	end
	local title = label("🎣 " .. tostring(opts.sea or "어장") .. " · " .. table.concat(opts.kinds or {}, " · "), UDim2.new(.60, -20, 0, 30), UDim2.new(0, 16, 0, 12), nil, 19)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local timerL = label("", UDim2.new(.40, -16, 0, 30), UDim2.new(1, -16, 0, 12), Vector2.new(1, 0), 15)
	timerL.TextXAlignment = Enum.TextXAlignment.Right
	timerL.TextScaled=true
	local limit=Instance.new("UITextSizeConstraint");limit.MinTextSize=11;limit.MaxTextSize=19;limit.Parent=timerL
	local hint = label("방향을 끌어 맞춘 다음 꾹 눌러 거리 조절", UDim2.new(1,-32,0,30),UDim2.new(.5,0,0,45),Vector2.new(.5,0),15)
	hint.TextWrapped=true
	hint.ZIndex=2
	local landGuide=Instance.new("Frame")
	landGuide.Name="CastLandingGuide";landGuide.AnchorPoint=Vector2.new(.5,.5)
	landGuide.BackgroundTransparency=1;landGuide.Visible=false;landGuide.Active=false;landGuide.ZIndex=2;landGuide.Parent=gui
	local guideCircle=Instance.new("UICorner");guideCircle.CornerRadius=UDim.new(1,0);guideCircle.Parent=landGuide
	local guideStroke=Instance.new("UIStroke");guideStroke.Thickness=2;guideStroke.Color=Color3.fromRGB(255,224,160);guideStroke.Transparency=.12;guideStroke.Parent=landGuide
	local guideCentre=Instance.new("Frame");guideCentre.AnchorPoint=Vector2.new(.5,.5);guideCentre.Position=UDim2.fromScale(.5,.5);guideCentre.Size=UDim2.fromOffset(5,5);guideCentre.BackgroundColor3=Color3.fromRGB(255,245,220);guideCentre.BorderSizePixel=0;guideCentre.ZIndex=2;guideCentre.Parent=landGuide
	local guideLabel=Instance.new("TextLabel");guideLabel.AnchorPoint=Vector2.new(.5,0);guideLabel.Position=UDim2.new(.5,0,1,3);guideLabel.Size=UDim2.fromOffset(180,24);guideLabel.TextSize=14;guideLabel.Font=Enum.Font.GothamBold;guideLabel.TextColor3=Color3.fromRGB(255,248,225);guideLabel.TextStrokeTransparency=.35;guideLabel.BackgroundTransparency=1;guideLabel.ZIndex=2;guideLabel.Parent=landGuide
	local toast = label("", UDim2.new(1, -40, 0, 36), UDim2.new(0.5, 0, 0.3, 0), Vector2.new(0.5, 0), 26)
	toast.TextColor3 = Color3.fromRGB(255, 222, 120)
	local powerBg = Instance.new("Frame")
	powerBg.AnchorPoint = Vector2.new(0.5, 1)
	powerBg.Position = UDim2.new(0.5, 0, 1, -110)
	powerBg.Size = UDim2.new(.70, 0, 0, 14)
	local powerLimit=Instance.new("UISizeConstraint");powerLimit.MaxSize=Vector2.new(300,14);powerLimit.Parent=powerBg
	powerBg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	powerBg.BackgroundTransparency = 0.3
	powerBg.Visible = false
	powerBg.Parent = gui
	local powerFill = Instance.new("Frame")
	powerFill.Size = UDim2.fromScale(0, 1)
	powerFill.BackgroundColor3 = Color3.fromRGB(255, 200, 90)
	powerFill.BorderSizePixel = 0
	powerFill.Parent = powerBg
	local reelBg = Instance.new("Frame")
	reelBg.AnchorPoint = Vector2.new(0.5, 1)
	reelBg.Position = UDim2.new(0.5, 0, 1, -110)
	reelBg.Size = UDim2.new(.76, 0, 0, 22)
	local reelLimit=Instance.new("UISizeConstraint");reelLimit.MaxSize=Vector2.new(300,22);reelLimit.Parent=reelBg
	reelBg.BackgroundColor3 = Color3.fromRGB(40, 30, 24)
	reelBg.Visible = false
	reelBg.Parent = gui
	local zone = Instance.new("Frame")
	zone.BackgroundColor3 = Color3.fromRGB(80, 180, 90)
	zone.BorderSizePixel = 0
	zone.Parent = reelBg
	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 6, 1, 6)
	marker.Position = UDim2.new(0, 0, 0, -3)
	marker.BackgroundColor3 = Color3.fromRGB(255, 245, 220)
	marker.BorderSizePixel = 0
	marker.Parent = reelBg

	local pad = Instance.new("TextButton")
	pad.Text = ""
	pad.BackgroundTransparency = 1
	pad.Size = UDim2.fromScale(1, 1)
	pad.AutoButtonColor = false
	pad.Parent = gui
	local function button(text, pos, color, size)
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 1)
		b.Size = size or UDim2.fromOffset(130, 84)
		b.Position = pos
		b.BackgroundColor3 = color
		b.BackgroundTransparency = 0.1
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 19
		b.TextColor3 = Color3.fromRGB(255, 248, 228)
		b.Text = text
		b.ZIndex = 3
		local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 14) c.Parent = b
		b.Parent = gui
		return b
	end
	local castB = button("그물 던지기\n(꾹 눌러 힘)", UDim2.new(1, -16, 1, -20), Color3.fromRGB(40, 90, 130))
	local reelB = button("당기기!", UDim2.new(1, -16, 1, -20), Color3.fromRGB(150, 70, 30))
	reelB.Visible = false
	local quitB = button("항구로", UDim2.new(1, -16, 0, 96), Color3.fromRGB(60, 50, 44), UDim2.fromOffset(92, 40))
	quitB.AnchorPoint = Vector2.new(1, 0)
	quitB.TextSize = 15

	local yaw = 0
	-- Look slightly farther down from the higher deck camera so the close school
	-- remains framed. castPoint still depends only on yaw and cast charge.
	local pitch = -.15 -- [위아래 2026-12-24 오너] 끌어서 위아래도 본다
	local hauls = {}
	local started = os.clock()
	local finished = false
	local phase = "aim" -- aim / charge / sink / reel
	local phaseUntil=0
	local provisionalFish=0
	-- Registered Animals shelf may still be streaming when the deck opens.
	-- Retry visual clones only, not the server catch, and never replace a different species.
	task.spawn(function()
		for _=1,12 do
			task.wait(1.5)
			if finished or not gui.Parent or not world.Parent then return end
			local waiting=false
			for _,g in groups do
				if not g.caught and g.visualKey and #g.fishVisuals<g.visualTarget then
					for _=#g.fishVisuals+1,g.visualTarget do
						local model,offset,size=Visual.clone(g.visualKey,world,schoolVisualSize(g.visualKey),"max")
						if not model then waiting=true;break end
						local rotation,height=schoolVisualPose(size)
						Visual.place(model,offset,CFrame.new(g.pos.X,shallowSchoolCenterY(sea.Position.Y+sea.Size.Y*.5,rotation,size,0),g.pos.Z)*rotation)
						table.insert(g.fishVisuals,{model=model,offset=offset,rotation=rotation,height=height,boundsSize=size})
					end
					world:SetAttribute("FishVisual"..g.i, tostring(g.visualName)..":"..#g.fishVisuals)
				end
			end
			if not waiting then return end
		end
	end)
	local charge, chargeStart = 0, 0
	local castInput = nil
	local net = nil
	local netVisual = nil
	local netRope = nil
	local function ropeTo(rope, target)
		local from=Vector3.new(0,3.1,2)
		local length=(target-from).Magnitude
		if rope and rope.Parent and length>.05 then rope.Size=Vector3.new(.065,.065,length);rope.CFrame=CFrame.lookAt((from+target)*.5,target) end
	end
	local function clearNet()
		if net then net:Destroy(); net = nil end
		if netVisual then netVisual:Destroy(); netVisual = nil end
		if netRope then netRope:Destroy(); netRope = nil end
	end
	-- Detach only this real net's visual lifetime from the next cast. Draw the 
	-- now-closed net back over the gunwale instead of deleting it at the pull click.
	local function retrieveNet()
		local proxy,model,rope=net,netVisual,netRope
		net,netVisual,netRope=nil,nil,nil
		if not proxy and not model then if rope then rope:Destroy() end; return end
		local start=if model and model.Parent then model:GetPivot() elseif proxy and proxy.Parent then proxy.CFrame else nil
		if not start then if proxy then proxy:Destroy() end; if model then model:Destroy() end; if rope then rope:Destroy() end; return end
		local scale=if model and model.Parent then model:GetScale() else 1
		local endPoint=Vector3.new(0,2.1,3.5)
		task.spawn(function()
			local startedPull=os.clock()
			while gui.Parent and ((model and model.Parent) or (proxy and proxy.Parent)) do
				local u=math.min(1,(os.clock()-startedPull)/.85)
				local arc=Vector3.new(0,math.sin(u*math.pi)*3.0,0)
				local where=start.Position:Lerp(endPoint,u)+arc
				local cf=CFrame.new(where)*start.Rotation
				if model and model.Parent then
					pcall(function() model:ScaleTo(math.max(.05,scale*(1-.64*u))); model:PivotTo(cf) end)
				elseif proxy and proxy.Parent then
					proxy.CFrame=cf;proxy.Size=Vector3.new(.15,6*(1-.64*u),6*(1-.64*u))
				end
				ropeTo(rope,where)
				if u>=1 then break end
				task.wait(.04)
			end
			if proxy then proxy:Destroy() end
			if model then model:Destroy() end
			if rope then rope:Destroy() end
		end)
	end
	local target = nil
	local reelT, reelDir = 0, 1
	local t = 0
	local conns = {}
	-- Do not add work to every school fish. Six nearest available native
	-- swimmers at 15 Hz, retaining slots until out of range/caught, and no RNG.
	local activeSwims, swimElapsed, swimLastScan = {}, 0, -math.huge
	local function stopSwim(v)
		local record=activeSwims[v]
		if not record then return end
		activeSwims[v]=nil
		pcall(record.anim.stop)
		if RunService:IsStudio() and v.model.Parent then v.model:SetAttribute("FishNativeSwimClip",nil) end
	end
	local function stopAllSwims()
		for v in activeSwims do stopSwim(v) end
		if RunService:IsStudio() and world.Parent then world:SetAttribute("FishNativeSwimActive",0) end
	end
	table.insert(conns,gui.Destroying:Connect(stopAllSwims))
	local function updateSwims(dt)
		swimElapsed+=dt
		if swimElapsed<1/15 then return end
		local elapsed=math.min(swimElapsed,.15)
		swimElapsed=0
		local accessible,reduced=pcall(function() return GuiService.ReducedMotionEnabled end)
		if not accessible or reduced~=false or not world.Parent then
			if next(activeSwims) then stopAllSwims() end
			return
		end
		local cameraPos=cam.CFrame.Position
		local count=0
		for v,record in activeSwims do
			if not v.model.Parent or record.group.caught or (record.group.pos-cameraPos).Magnitude>42 then stopSwim(v)
			else count+=1 end
		end
		if count<6 and t-swimLastScan>=.25 then
			swimLastScan=t
			local candidates={}
			for _,g in groups do
				local distance=(g.pos-cameraPos).Magnitude
				if not g.caught and NATIVE_SWIM[g.visualKey] and distance<=36 then
					for k,v in g.fishVisuals do
						if v.model.Parent and not activeSwims[v] and not v.swimRejected then
							table.insert(candidates,{visual=v,group=g,distance=distance,index=k})
						end
					end
				end
			end
			table.sort(candidates,function(a,b)
				if a.distance~=b.distance then return a.distance<b.distance end
				if a.group.i~=b.group.i then return a.group.i<b.group.i end
				return a.index<b.index
			end)
			for _,row in candidates do
				if count>=6 then break end
				local v,g=row.visual,row.group
				local anim=nativeSwimmer(v,g.visualKey)
				if anim then
					activeSwims[v]={anim=anim,group=g}
					count+=1
					-- Offset phase deterministically so siblings don't flap in sync.
					if not pcall(anim.step,(g.i*.13+row.index*.17)%anim.clip.dur) then
						stopSwim(v);v.swimRejected=true;count-=1
					elseif RunService:IsStudio() then
						v.model:SetAttribute("FishNativeSwimClip","SOURCE_SWIM")
					end
				else v.swimRejected=true end
			end
		end
		for v,record in activeSwims do
			if not pcall(record.anim.step,elapsed) then stopSwim(v);v.swimRejected=true;count-=1 end
		end
		if RunService:IsStudio() and world:GetAttribute("FishNativeSwimActive")~=count then world:SetAttribute("FishNativeSwimActive",count) end
	end
	-- At most three nearby exact native gulls at 15 Hz, independent of school RNG.
	local activeGulls,gullElapsed,gullLastScan={},0,-math.huge
	local function stopGull(bm)
		local record=activeGulls[bm]
		if not record then return end
		activeGulls[bm]=nil
		pcall(record.anim.stop)
		if RunService:IsStudio() and bm.model.Parent then bm.model:SetAttribute("FishNativeGullClip",nil) end
	end
	local function stopAllGulls()
		for bm in activeGulls do stopGull(bm) end
		if RunService:IsStudio() and world.Parent then world:SetAttribute("FishNativeGullActive",0) end
	end
	table.insert(conns,gui.Destroying:Connect(stopAllGulls))
	local function updateGulls(dt)
		gullElapsed+=dt
		if gullElapsed<1/15 then return end
		local elapsed=math.min(gullElapsed,.15)
		gullElapsed=0
		local accessible,reduced=pcall(function() return GuiService.ReducedMotionEnabled end)
		if not accessible or reduced~=false or not world.Parent then
			if next(activeGulls) then stopAllGulls() end
			return
		end
		local cameraPos=cam.CFrame.Position
		local count=0
		for bm,record in activeGulls do
			if not bm.model.Parent or record.group.caught or (record.group.pos-cameraPos).Magnitude>42 then stopGull(bm)
			else count+=1 end
		end
		if count<3 and t-gullLastScan>=.25 then
			gullLastScan=t
			local candidates={}
			for _,g in groups do
				local distance=(g.pos-cameraPos).Magnitude
				if not g.caught and distance<=36 then
					for index,bird in g.birds do
						local bm=birdModels[bird]
						if bm and bm.model.Parent and not activeGulls[bm] and not bm.gullRejected then
							table.insert(candidates,{bm=bm,group=g,index=index,distance=distance})
						end
					end
				end
			end
			table.sort(candidates,function(a,b)
				if a.distance~=b.distance then return a.distance<b.distance end
				if a.group.i~=b.group.i then return a.group.i<b.group.i end
				return a.index<b.index
			end)
			for _,row in candidates do
				if count>=3 then break end
				local bm=row.bm
				local anim=nativeGull(bm)
				if anim then
					activeGulls[bm]={anim=anim,group=row.group}
					count+=1
					if not pcall(anim.step,(row.group.i*.13+row.index*.17)%anim.clip.dur) then
						stopGull(bm);bm.gullRejected=true;count-=1
					elseif RunService:IsStudio() then
						bm.model:SetAttribute("FishNativeGullClip","SOURCE_FLY_FLAP")
					end
				else bm.gullRejected=true end
			end
		end
		for bm,record in activeGulls do
			if not pcall(record.anim.step,elapsed) then stopGull(bm);bm.gullRejected=true;count-=1 end
		end
		if RunService:IsStudio() and world:GetAttribute("FishNativeGullActive")~=count then world:SetAttribute("FishNativeGullActive",count) end
	end
	-- Same lower-right circle for mutually exclusive cast/reel phases. Gauges stay in the clear bottom band to its left.
	local function layoutActions()
		local size = vp.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800,360) end
		local r = LifeActionHud.compute(size.X,size.Y,true)
		LifeActionHud.circle(castB,r.primary,12,16)
		LifeActionHud.circle(reelB,r.primary,12,16)
		LifeActionHud.place(quitB,r.quit)
		LifeActionHud.fitText(quitB,13,16,false)
		LifeActionHud.place(title,r.title)
		LifeActionHud.fitText(title,12,19,false)
		LifeActionHud.place(timerL,r.timer)
		LifeActionHud.fitText(timerL,11,19,false)
		LifeActionHud.place(hint,r.hint)
		LifeActionHud.fitText(hint,11,15,true)
		LifeActionHud.place(toast,r.toast)
		LifeActionHud.fitText(toast,12,if r.compact then 18 else 26,true)
		LifeActionHud.place(powerBg,r.power)
		LifeActionHud.place(reelBg,r.reel)
	end
	table.insert(conns,vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutActions))
	layoutActions()
	local function say(text, color)
		toast.Text = text
		toast.TextColor3 = color or Color3.fromRGB(255, 222, 120)
		toast.TextTransparency = 0
		task.delay(1.7, function() if toast.Text == text then toast.TextTransparency = 1 end end)
	end
	local function finish(reason)
		if finished then return end
		finished = true
		stopAllSwims()
		for _, c in conns do c:Disconnect() end
		say(reason or "조업 끝")
		landGuide.Visible=false; powerBg.Visible=false; reelBg.Visible=false
		castB.Visible=false; reelB.Visible=false; quitB.Visible=false
		clearNet()
		-- [정산 카드] 건진 떼·만선 횟수(표시만, 실제 보상은 서버 정산)
		do
			local perfect = 0
			for _, h in hauls do if h.q == 1 then perfect += 1 end end
			local stars = if perfect >= 3 then "★★★" elseif #hauls >= 2 then "★★" elseif #hauls >= 1 then "★" else "—"
			pcall(SuccessFx.summary, gui.Parent, if #hauls > 0 then "조업 기록 · 정산 전 " .. stars else "빈 그물로 돌아간다",
				{ "건진 떼  " .. #hauls .. "번", "예상 생선 "..provisionalFish.."마리 · 만선 "..perfect.."번", (if #hauls == 0 then "갈매기 떼와 물빛 아래를 노려 보자" else "서버 정산 후 주점 요리에 사용") }, 4)
		end
		task.delay(1.2, function()
			gui:Destroy()
			opts.onFinish(hauls)
		end)
	end
	table.insert(conns, pad.InputChanged:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseMovement then
			if io.UserInputType == Enum.UserInputType.MouseMovement and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
			yaw = math.clamp(yaw - io.Delta.X * 0.005, -1.1, 1.1)
			pitch = math.clamp(pitch - io.Delta.Y * 0.004, -0.55, 0.18)
		end
	end))
	table.insert(conns, castB.InputBegan:Connect(function(io)
		if phase ~= "aim" then return end
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			phase, chargeStart, charge, castInput = "charge", os.clock(), 0, io
			powerFill.Size = UDim2.fromScale(0, 1)
			powerBg.Visible = true
		end
	end))
	-- Release anywhere (including outside the button), and ignore a different finger.
	table.insert(conns, UserInputService.InputEnded:Connect(function(io)
		if finished or phase ~= "charge" or not castInput then return end
		if io.UserInputType ~= castInput.UserInputType then return end
		if io.UserInputType == Enum.UserInputType.Touch and io ~= castInput then return end
		castInput = nil
		powerBg.Visible = false
		-- RenderStepped may not have run since the press/release on a slow device.
		charge = math.clamp((os.clock() - chargeStart) / 1.4, 0, 1)
		local land = castPoint(yaw,charge)
		landGuide.Visible=false
		phaseUntil=os.clock()+.9
		castB.Text="그물 비행 중"
		castB.AutoButtonColor=false
		if Sfx then Sfx.play("sfx_rope_release", 0.7) end
		net = part(world, Vector3.new(0.15, 6, 6), CFrame.new(Vector3.new(0, 4, 2)), Color3.fromRGB(210, 200, 170), Enum.PartType.Cylinder, Enum.Material.Fabric, 0.35)
		net.CFrame = CFrame.new(net.Position) * CFrame.Angles(0, 0, math.pi / 2)
		netRope=part(world,Vector3.new(.065,.065,.1),CFrame.new(0,3.1,2),Color3.fromRGB(183,150,104),nil,Enum.Material.SmoothPlastic,.12)
		-- [그물 2026-12-24 오너 "그물 표현 허접"] 실물 투망/그물 모델이 포물선으로 날아가며 활짝 펴진다(원판은 숨김·판정 그대로).
		local netSrc = lifeLib and (lifeLib:FindFirstChild("cast_net_throw") or lifeLib:FindFirstChild("fishing_net_spread"))
		if netSrc and netSrc:IsA("Model") then
			net.Transparency = 1
			local nm = netSrc:Clone()
			for _, d in nm:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end end
			pcall(function() local e = nm:GetExtentsSize(); nm:ScaleTo(nm:GetScale() * 6.5 / math.max(e.X, e.Z, 0.1)) end)
			nm.Parent = world
			netVisual = nm
			local from, to = Vector3.new(0, 4, 2), land + Vector3.new(0, 0.3, 0)
			task.spawn(function()
				local t0 = os.clock()
				while nm.Parent and not nm:GetAttribute("MareNetSinking") do
					local u = math.min(1, (os.clock() - t0) / 0.9)
					local p = from:Lerp(to, u) + Vector3.new(0, 7 * u * (1 - u), 0)
					local open = 0.25 + 0.75 * math.min(1, u * 1.6)
					pcall(function() nm:PivotTo(CFrame.new(p) * CFrame.Angles(0, u * 2.5, 0)) end)
					pcall(function() nm:ScaleTo(math.max(0.05, nm:GetScale() * (open / (nm:GetAttribute("o") or 1)))) end)
					nm:SetAttribute("o", open)
					if u >= 1 then break end
					task.wait()
				end
			end)
		end
		TweenService:Create(net, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(land + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2) }):Play()
		phase = "sink"
		task.delay(0.9, function()
			if finished then return end
			if Sfx then Sfx.play("sfx_naval_splash", 0.6, 1.3, "sfx_splash") end
			splash(land, 1.6)
			camKick = 0.45
			pcall(SuccessFx.impact, world, land + Vector3.new(0, 0.3, 0), Color3.fromRGB(210, 240, 255), false)
			target = schoolAt(groups,land)
			-- Preserve the server's minimum seconds per haul without changing its
			-- token, quantity or quality. A legitimate pull becomes available only
			-- after the existing soak and elapsed cadence; no artificial finish padding.
			local soakTime=math.max(1.5,started+(#hauls+1)*LifeFish.MIN_SECONDS_PER_HAUL-os.clock())
			phaseUntil=os.clock()+soakTime
			castB.Text="그물 잠수 중"
			-- Keep the real net visible during the soak; its proxy stays hidden.
			if net then
				TweenService:Create(net, TweenInfo.new(1.4), { Transparency = if netVisual then 1 else 0.7, CFrame = net.CFrame - Vector3.new(0, 0.6, 0) }):Play()
			end
			local soakingNet = netVisual
			if soakingNet and soakingNet.Parent then
				soakingNet:SetAttribute("MareNetSinking", true)
				local origin = CFrame.new(land + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 2.5, 0)
				soakingNet:PivotTo(origin)
				task.spawn(function()
					local began = os.clock()
					while soakingNet.Parent do
						local a = math.min(1, (os.clock() - began) / 1.4)
						soakingNet:PivotTo(origin - Vector3.new(0, 0.6 * a, 0))
						if a >= 1 then break end
						task.wait()
					end
				end)
			end
			task.delay(soakTime, function()
				if finished then return end
				if not target then
					say("빈 그물…", Color3.fromRGB(220, 220, 220))
					clearNet()
					phase = "aim"
					castB.Text="그물 던지기\n(꾹 눌러 힘)";castB.AutoButtonColor=true
					return
				end
				-- 당기기 타이밍: 큰 무리일수록 초록 칸이 좁다
				local w = math.clamp(0.34 - target.size * 0.05, 0.14, 0.3)
				local start = 0.3 + (seedX % 40) / 100
				zone.Position = UDim2.new(start, 0, 0, 0)
				zone.Size = UDim2.new(w, 0, 1, 0)
				zone:SetAttribute("lo", start)
				zone:SetAttribute("hi", start + w)
				reelT, reelDir = 0, 1
				reelBg.Visible, reelB.Visible, castB.Visible = true, true, false
				phase = "reel"
				say("물고기가 걸렸다! 초록 칸에서 당겨!")
				if Sfx then Sfx.play("sfx_rope_pull", 0.6) end
			end)
		end)
	end))
	table.insert(conns, UserInputService.WindowFocusReleased:Connect(function()
		if phase == "charge" then
			phase, castInput, charge = "aim", nil, 0
			powerBg.Visible = false
			castB.Text="그물 던지기\n(꾹 눌러 힘)";castB.AutoButtonColor=true
		end
	end))
	local function doReel()
		if phase ~= "reel" or not target then return end
		local lo, hi = zone:GetAttribute("lo"), zone:GetAttribute("hi")
		local perfect = reelT >= lo and reelT <= hi
		target.caught = true
		for _,visual in target.fishVisuals do stopSwim(visual) end
		table.insert(hauls, { i = target.i, q = if perfect then 1 else 0.5 })
		local n = math.max(1, math.floor(target.size * (if perfect then 1 else 0.5) + 0.5))
		provisionalFish+=n
		say((if perfect then "만선 그물! " else "반쯤 빠져나갔다… ") .. "예상 생선 +" .. n, if perfect then Color3.fromRGB(255, 222, 120) else Color3.fromRGB(230, 200, 160))
		if Sfx then Sfx.play(if perfect then "sfx_fanfare" else "sfx_cargo_drop", 0.45) end
		splash(target.pos, if perfect then 2 else 1.2)
		camKick = if perfect then 1.0 else 0.5
		if perfect then flashGold() end
		-- [타격감 2026-12-24 오너 "조업 타격감이 없다"] 끌어올리는 순간 물보라 충격 고리·불꽃 + 테두리 번쩍 + 묵직한 소리
		pcall(SuccessFx.impact, world, target.pos + Vector3.new(0, 0.6, 0), if perfect then Color3.fromRGB(255, 226, 140) else Color3.fromRGB(200, 236, 255), perfect)
		pcall(SuccessFx.edge, gui, if perfect then Color3.fromRGB(255, 214, 110) else Color3.fromRGB(170, 220, 255))
		if Sfx then Sfx.play("sfx_naval_hull_hit", if perfect then 0.5 else 0.3, 0.8) end
		-- [성공 연출] 큰 제목·금빛 폭발·테두리. 대어(큰 떼)는 더 크게. 판정·보상 무관.
		pcall(SuccessFx.success, gui, if perfect then (if target.size >= 4 then "대어 만선!" else "만선!") else "건졌다!",
			"예상 생선 +" .. n .. "  ·  서버 정산 전", { big = perfect and target.size >= 4,
				color = if perfect then nil else Color3.fromRGB(200, 230, 255) })
		target.shadow.Transparency, target.glint.Transparency = 1, 1
		for _,w in target.wake do w.Transparency=1 end
		for _, b in target.birds do
			b.Transparency = 1
			local bm = birdModels[b]
			if bm then stopGull(bm); if bm.model.Parent then bm.model:Destroy() end end
		end
		-- Existing RNG calls and result n unchanged. Move the actual school models aboard.
		local caughtVisuals=target.fishVisuals
		for k = 1, n do
			local landing=CFrame.new(rnd(-3, 3),1.7,rnd(2.5,6))
			local visual=caughtVisuals[k]
			if visual and visual.model.Parent then
				local start=visual.model:GetPivot()*CFrame.new(visual.offset)
				local originalScale=visual.model:GetScale()
				local finalFactor=.40
				local finalOffset=visual.offset*finalFactor
				local finalHeight=visual.height*finalFactor
				landing=(landing+Vector3.new(0,deck.Position.Y+deck.Size.Y*.5+finalHeight*.5+.03-landing.Y,0))*visual.rotation
				task.delay(k*.06,function() splash(start.Position,.7) end)
				task.spawn(function()
					local began=os.clock()
					while visual.model.Parent do
						local a=math.min(1,(os.clock()-began)/.65)
						local jump=math.sin(a*math.pi)*3.2
						local ratio=1-(1-finalFactor)*a
						pcall(function() visual.model:ScaleTo(originalScale*ratio) end)
						Visual.place(visual.model,visual.offset*ratio,start:Lerp(landing,a)+Vector3.new(0,jump,0))
						if a>=1 then break end
						task.wait(.04)
					end
					for j=1,10 do
						if not visual.model.Parent then return end
						Visual.place(visual.model,finalOffset,landing*CFrame.Angles(0,0,math.sin(j*1.7)*.5)+Vector3.new(0,math.abs(math.sin(j*1.7))*.18,0))
						task.wait(.08+k*.01)
					end
				end)
			end -- missing registered fish is not rendered as a fake metallic animal
		end
		for k=n+1,#caughtVisuals do caughtVisuals[k].model:Destroy() end
		-- Server finish still returns only aggregate fish. Never claim species/first discovery.
		local okLink,link=pcall(Visual.links,target.visualKey,"fish")
		local linkLine=if okLink and type(link)=="string" and link~="" then "\n"..link else ""
		if #caughtVisuals>0 then
			pcall(Visual.preview,gui,target.visualKey,"생선 (어종 예시: "..target.visualName..")",opts.sea,
				"예상 "..n.."마리 · "..(if perfect then "★★★" else "★★").." · 서버 정산 전"..linkLine)
			local preview=gui:FindFirstChild("LifeCatchPreview")
			if preview then preview.AnchorPoint=Vector2.new(0,0);preview.Position=UDim2.fromOffset(12,80);preview.Size=UDim2.new(.78,0,0,176) end
		else say("예상 생선 +"..n.." · 등록 모델 준비 중"..linkLine) end
		retrieveNet()
		reelBg.Visible, reelB.Visible, castB.Visible = false, false, true
		phase = "aim"
		castB.Text="그물 던지기\n(꾹 눌러 힘)";castB.AutoButtonColor=true
		target = nil
		local left = 0
		for _, g in groups do if not g.caught then left += 1 end end
		if left == 0 then finish("물고기 떼를 모두 잡았다! 만선이다") end
	end
	table.insert(conns, reelB.Activated:Connect(doReel))
	-- [Studio QA 전용] 촬영 스크립트가 포획 연출을 확인할 수 있게 첫 떼를 바로 걸어 당긴다. 실서버에서는 동작하지 않음.
	-- 서버 정산·보상은 기존 finish 경로 그대로(이 훅은 연출만 재생).
	if RunService:IsStudio() then
		table.insert(conns, gui:GetAttributeChangedSignal("QaAutoCatch"):Connect(function()
			if finished or phase ~= "aim" or gui:GetAttribute("QaAutoCatch") ~= true then return end
			for _, g in groups do if not g.caught then target = g; break end end
			if not target then return end
			zone:SetAttribute("lo", 0); zone:SetAttribute("hi", 1); reelT = 0.5
			phase = "reel"
			doReel()
			gui:SetAttribute("QaAutoCatchDone", true)
		end))
	end
	table.insert(conns, quitB.Activated:Connect(function() finish("항구로 돌아간다") end))

	table.insert(conns, RunService.RenderStepped:Connect(function(dt)
		if finished then return end
		dt = math.min(dt, 0.05)
		t += dt
		local left = duration - (os.clock() - started)
		timerL.Text = string.format("%d초 · 예상 %d마리", math.max(0, math.ceil(left)), provisionalFish)
		if left <= 0 then finish("해가 기운다. 조업 끝") return end
		-- 파도에 흔들리는 갑판 시점
		camKick = math.max(0, camKick - dt * 1.6)
		local bob = math.sin(t * 1.3) * 0.25 - math.sin(camKick * 18) * camKick * 0.5
		local roll = math.sin(t * 0.9) * 0.03 + math.sin(camKick * 23) * camKick * 0.04
		-- [물고기 튀어오름] 떼 위로 가끔 한 마리가 물 위로 뛰었다 들어간다(위치 힌트 겸 손맛).
		jumpAt -= dt
		if jumpAt <= 0 then
			jumpAt = vrnd(0.8, 1.8)
			local live = {}
			for _, g in groups do if not g.caught then table.insert(live, g) end end
			local g = live[math.random(1, math.max(1, #live))]
			if g then
				local from = g.pos + Vector3.new(vrnd(-2, 2), 0, vrnd(-2, 2))
				local dir = Vector3.new(vrnd(-1, 1), 0, vrnd(-1, 1))
				if dir.Magnitude < 0.1 then dir = Vector3.xAxis end
				dir = dir.Unit * vrnd(1.5, 3)
				local m, off = nil, nil
				if g.visualKey then m, off = Visual.clone(g.visualKey, world, 1.6, "max") end
				splash(from, 0.6) -- no substitute fish mesh when the registered asset is absent
				task.spawn(function()
					local t0 = os.clock()
					local h = vrnd(1.6, 3)
					while gui.Parent and world.Parent do
						local u = (os.clock() - t0) / 0.75
						if u >= 1 then break end
						local p = Vector3.new(from.X, surfaceY, from.Z) + dir * u + Vector3.new(0, h * 4 * u * (1 - u), 0)
						local cf = CFrame.lookAt(p, p + dir + Vector3.new(0, h * 4 * (1 - 2 * u), 0)) * CFrame.Angles(0, 0, math.sin(u * 20) * 0.3)
						if m and m.Parent then Visual.place(m, off, cf) end
						task.wait()
					end
					splash(from + dir, 0.5)
					if m then m:Destroy() end
					end)
			end
		end
		-- Clear the bow rail (top 2.6) when looking at a submerged school at
		-- about 10 studs ahead. This changes the view, not the cast or school.
		cam.CFrame = CFrame.new(0, 5.05 + bob, 6.5) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
		sea.CFrame = CFrame.new(0, -1 + math.sin(t * 0.7) * 0.15, -200)
		local crestY=sea.Position.Y+sea.Size.Y*.5+.025
		for _,r in seaRipples do
			local w=math.sin(t*.82+r.phase)
			r.part.CFrame=CFrame.new(r.x+math.sin(t*.4+r.phase)*.55,crestY,r.z+w*.8)*CFrame.Angles(0,math.sin(r.phase)*.20,0)
			r.part.Transparency=r.alpha+w*.10
		end
		if netRope then ropeTo(netRope, if netVisual and netVisual.Parent then netVisual:GetPivot().Position elseif net then net.Position else Vector3.new(0,3.1,2)) end
		if phase == "charge" then
			charge = math.clamp((os.clock() - chargeStart) / 1.4, 0, 1)
			powerFill.Size = UDim2.fromScale(charge, 1)
		end
		if phase=="aim" or phase=="charge" then
			local land,distance=castPoint(yaw,if phase=="charge" then charge else 0)
			local where,radius=projectWater(cam,vp.AbsoluteSize,Vector3.new(land.X,sea.Position.Y+sea.Size.Y*.5,land.Z))
			landGuide.Visible=where~=nil
			if where then
				-- Six schools, at most 22 copied steps each every 0.1 simulation seconds.
				-- Aim/charge moves the landing point; it never changes the copied path.
				if t-previewAt>=.1 then
					previewAt=t
					for _,g in groups do previewPaths[g]=if g.caught then nil else previewSchoolPath(g) end
				end
				local status=previewGuideState(groups,land,previewPaths)
				landGuide.Position=UDim2.fromOffset(where.X,where.Y);landGuide.Size=UDim2.fromOffset(radius*2,radius*2)
				guideStroke.Color=if status=="STABLE" then Color3.fromRGB(151,228,169)
					elseif status=="CAUTION" then Color3.fromRGB(255,169,90)
					elseif status=="LEAD" then Color3.fromRGB(151,216,233)
					else Color3.fromRGB(255,224,160)
				local caption=if status=="STABLE" then "지금 떼 근처" elseif status=="CAUTION" then "떼 이동 주의"
					elseif status=="LEAD" then "착수 방향 예상" else "낙하 예상"
				guideLabel.Text=string.format("거리 %d · %s",math.floor(distance+.5),caption)
			end
			hint.Text=if not where then "화면을 끌어 낙하지점을 보세요"
				elseif phase=="charge" then "초록은 착수 예상 · 떼 움직임을 보고 손을 떼세요"
				else "화면을 끌어 방향 조절 · 꾹 눌러 거리 조절"
		elseif phase=="sink" then
			landGuide.Visible=false
			hint.Text=string.format("그물이 이동 중 · %.1f초",math.max(0,phaseUntil-os.clock()))
		elseif phase=="reel" then
			landGuide.Visible=false
			hint.Text="표시가 녹색 구간일 때 당기면 만선"
		end
		if phase == "reel" then
			reelT += reelDir * dt * 0.9
			if reelT >= 1 then reelT, reelDir = 1, -1 elseif reelT <= 0 then reelT, reelDir = 0, 1 end
			marker.Position = UDim2.new(reelT, -3, 0, -3)
			local ready=reelT>=zone:GetAttribute("lo") and reelT<=zone:GetAttribute("hi")
			reelB.Text=if ready then "지금 당겨!\n만선" else "당기기\n절반 포획"
			reelB.BackgroundColor3=if ready then Color3.fromRGB(42,123,83) else Color3.fromRGB(150,70,30)
		end
		updateSwims(dt)
		updateGulls(dt)
		for _, g in groups do
			if not g.caught then
				-- [헤엄 2026-12-24 오너 "고기가 제자리"] 떼가 눈에 보이게 헤엄친다: 굽이치며 방향 바꾸고, 가끔 확 내달림.
				-- 그물에 걸린 떼(target)는 멈춘다. 판정은 기존처럼 착수 지점 거리만 사용.
				if g ~= target then
					g.wander = (g.wander or 0) + dt
					g.dir += math.sin(g.wander * 0.6 + g.i * 1.3) * 0.9 * dt
					local dart = if math.sin(g.wander * 0.37 + g.i) > 0.92 then 2.6 else 1
					local speed = (2.4 + g.size * 0.15) * dart
					g.pos += Vector3.new(math.cos(g.dir), 0, math.sin(g.dir)) * dt * speed
					if g.pos.Magnitude > 62 or g.pos.Z > -6 then
						local home = Vector3.new(0, g.pos.Y, -34) - g.pos
						local want = math.atan2(home.Z, home.X)
						local diff = (want - g.dir + math.pi) % (2 * math.pi) - math.pi
						g.dir += math.clamp(diff, -2.5 * dt, 2.5 * dt)
					end
				end
				g.shadow.CFrame = CFrame.new(g.pos) * CFrame.Angles(0, g.dir, math.pi / 2)
				-- Keep the collection position unchanged. Spread exact registered fish to read as a school.
				local count = #g.fishVisuals
				-- A missing model is shown only by the existing moving wake cue, not a dark disk.
				g.shadow.Transparency = 1
				for k,v in g.fishVisuals do
					if v.model.Parent then
						local a = t*1.7 + (k-1)*2*math.pi/math.max(1,count) + g.i
						local sin,cos = math.sin(a),math.cos(a)
						local surface = sea.Position.Y + sea.Size.Y/2
						-- A school stays just below the current surface, including rolled fins.
						-- Only the existing separate splash/jump effect rises above water.
						-- 떼 진행 방향으로 대형(앞뒤·좌우로 흩어짐)을 이루고 꼬리치며 헤엄.
						local fwd = Vector3.new(math.cos(g.dir),0,math.sin(g.dir))
						local side = Vector3.new(-fwd.Z,0,fwd.X)
						local lane = ((k-1)%3-1)*1.6 + sin*.5
						local back = -math.floor((k-1)/3)*1.9 + cos*.6
						local orientation=CFrame.lookAt(Vector3.zero,fwd)*CFrame.Angles(0,math.sin(t*9+k*1.3)*.12,math.sin(a*4)*.025)*v.rotation
						local y=shallowSchoolCenterY(surface,orientation,v.boundsSize,a*2)
						local p=Vector3.new(g.pos.X,y,g.pos.Z)+side*lane+fwd*back
						Visual.place(v.model,v.offset,CFrame.new(p)*orientation)
					end
				end
				local wakeForward=Vector3.new(math.cos(g.dir),0,math.sin(g.dir))
				local wakeSide=Vector3.new(-wakeForward.Z,0,wakeForward.X)
				local waterY=sea.Position.Y+sea.Size.Y*.5+.06
				for k,w in g.wake do
					local sign=if k==1 then -1 else 1
					local pos=Vector3.new(g.pos.X,waterY,g.pos.Z)-wakeForward*(2.8+math.sin(t*2+g.i)*.3)+wakeSide*(1.15*sign)
					local tangent=-wakeForward+wakeSide*.42*sign
					w.CFrame=CFrame.lookAt(pos,pos+tangent)
					w.Transparency=(if count==0 then .25 else .40)+.18*math.abs(math.sin(t*3+g.i+k))
				end
				-- An elongated reflection follows the water surface, never floats over it.
				g.glint.Transparency=.55+.22*math.abs(math.sin(t*4+g.i))
				local glintPos=Vector3.new(g.pos.X,waterY-.025,g.pos.Z)+wakeSide*math.sin(t*2+g.i)*.7
				g.glint.CFrame=CFrame.lookAt(glintPos,glintPos+wakeForward)
				for b, bird in g.birds do
					local a = t * 1.6 + b * 2.1 + g.i
					local bcf = CFrame.new(g.pos + Vector3.new(math.cos(a) * 3.5, 6 + math.sin(a * 2) * 0.6, math.sin(a) * 3.5)) * CFrame.Angles(0, -a, math.sin(t * 10 + b) * 0.4)
					bird.CFrame = bcf
					local bm = birdModels[bird]
					if bm and bm.model.Parent then
						-- 원을 따라 날며 날갯짓(몸 출렁)·가끔 물 쪽으로 급강하
						local dive = math.max(0, math.sin(t * 0.7 + b * 1.7 + g.i) - 0.85) * 22
						Visual.place(bm.model, bm.offset, CFrame.new(bcf.Position - Vector3.new(0, dive, 0)) * CFrame.Angles(0, -a - math.pi / 2, 0)
							* CFrame.Angles(math.sin(t * 12 + b) * 0.12 - dive * 0.04, 0, math.sin(a) * 0.35))
					end
				end
			end
		end
	end))
	if Sfx then Sfx.play("sfx_waves", 0.35); task.delay(0.5, function() Sfx.play("sfx_gull", 0.35) end) end
	return gui
end

return M

-- 쿼터뷰 액션 전투장: 적을 R15 사람 모양으로 소환하고 ActionCombat 규칙으로 움직인다.
-- ModuleScript 이다. 어디서도 자동으로 부르지 않는다(화면 확인 전까지 게임 흐름에 연결하지 않음).
-- 사용: local Arena = require(script.Parent.ActionArena); Arena.start(player, CFrame.new(...), { "grunt", "grunt", "archer" })
-- 주의: Studio 에서 아직 확인하지 않았다(R15 소환, 걷기 애니메이션 id, 공격 예고 표시).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Official = require(Shared:WaitForChild("OfficialAdvancedRig"))
local A = require(Shared:WaitForChild("ActionCombat"))

local Arena = {}

local COLORS = {
	grunt = Color3.fromRGB(150, 70, 55),
	archer = Color3.fromRGB(70, 110, 80),
	shield = Color3.fromRGB(80, 90, 130),
	boss = Color3.fromRGB(120, 60, 120),
}

-- R15 사람 모양을 만든다. HumanoidDescription 의 색만 바꿔서 종류를 구분한다.
local function buildR15(kind, def)
	local desc = Instance.new("HumanoidDescription")
	local c = COLORS[kind] or Color3.fromRGB(120, 120, 120)
	desc.HeadColor, desc.TorsoColor, desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = c, c, c, c, c, c
	local ok, model = pcall(function()
		local shelf = ReplicatedStorage:FindFirstChild("MareAssets")
		local people = shelf and shelf:FindFirstChild("People")
		local block = people and people:FindFirstChild(Official.blockModelName)
		if block and block:GetAttribute("MareOfficialRigJoints") == 52 and ReplicatedStorage:GetAttribute("MareBlockRigState") == "READY_52" then
			local body = Official.cloneBody(block, CFrame.identity)
			if body then
				for _, part in body:GetChildren() do
					if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then part.Color = c end
				end
			end
			return body
		end
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()
	if not ok or not model then
		warn("R15 적 소환 실패: " .. tostring(model))
		return nil
	end
	model.Name = def.name
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.MaxHealth = def.hp
		hum.Health = def.hp
		hum.WalkSpeed = def.speed
		hum.DisplayName = def.name
	end
	if def.boss then
		model:ScaleTo(2.2)
	end
	-- 공격 예고: 켜지면 몸 전체가 붉게 빛난다
	local hl = Instance.new("Highlight")
	hl.Name = "AttackAnticipation"
	hl.FillColor = if def.boss then Color3.fromRGB(238, 65, 65) else Color3.fromRGB(255, 185, 89)
	hl.FillTransparency = 0.6
	hl.OutlineTransparency = 0.1
	hl.Enabled = false
	hl.Parent = model
	return model
end

-- 적 한 무리를 소환한다. 반환: 정리 함수
function Arena.start(player, origin, kinds)
	local enemies = {}
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return function() end end
	for i, kind in kinds do
		local def = A.Enemies[kind]
		if def then
			local model = buildR15(kind, def)
			if model then
				local angle = (i / #kinds) * math.pi * 2
				model:PivotTo(origin * CFrame.new(math.cos(angle) * 22, 3, math.sin(angle) * 22))
				model.Parent = workspace
				table.insert(enemies, { state = A.newEnemy(kind), model = model })
			end
		end
	end
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not player.Parent or not root.Parent then
			conn:Disconnect()
			return
		end
		local now = os.clock()
		for _, en in enemies do
			local e, model = en.state, en.model
			local hum = model:FindFirstChildOfClass("Humanoid")
			local eroot = model:FindFirstChild("HumanoidRootPart")
			if e.dead or not hum or not eroot then
				continue
			end
			local dist = (eroot.Position - root.Position).Magnitude
			local event, hit = A.stepEnemy(e, dt, dist)
			local hl = model:FindFirstChild("AttackAnticipation")
			if hl then hl.Enabled = e.state == "windup" end
			if event == "strike" and hit then
				local pHum = char:FindFirstChildOfClass("Humanoid")
				if pHum then pHum:TakeDamage(e.def.dmg) end
			end
			local wish = A.moveWish(e, dist)
			if wish ~= 0 then
				local dir = (root.Position - eroot.Position) * Vector3.new(1, 0, 1)
				if dir.Magnitude > 0.1 then hum:Move(dir.Unit * wish) end
			else
				hum:Move(Vector3.zero)
			end
			-- 방향은 항상 주인공 쪽을 본다 (공격 중에는 고정)
			if e.state ~= "windup" and e.state ~= "active" then
				local look = Vector3.new(root.Position.X, eroot.Position.Y, root.Position.Z)
				if (look - eroot.Position).Magnitude > 0.1 then
					eroot.CFrame = CFrame.lookAt(eroot.Position, look)
				end
			end
		end
	end)
	return function()
		if conn then conn:Disconnect() end
		for _, en in enemies do en.model:Destroy() end
	end
end

-- 주인공이 쓴 동작을 맞은 적에게 적용한다. 반환: 맞은 적 수
function Arena.applyMove(player, enemies, moveId, mult, mv, now)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return 0 end
	local hits = 0
	for _, en in enemies do
		local eroot = en.model:FindFirstChild("HumanoidRootPart")
		if eroot and not en.state.dead then
			local to = eroot.Position - root.Position
			local dist = to.Magnitude
			local flat = Vector3.new(to.X, 0, to.Z)
			local angle = 0
			if flat.Magnitude > 0.01 then
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
				angle = math.deg(math.acos(math.clamp(look.Unit:Dot(flat.Unit), -1, 1)))
			end
			if A.inReach(mv.range, mv.arc, dist, angle) then
				-- 적이 주인공을 보고 있으면 앞에서 친 것
				local eLook = eroot.CFrame.LookVector
				local fromFront = eLook:Dot(-flat.Unit) > 0.3
				A.damageEnemy(en.state, 10, mult, fromFront, mv.stagger)
				hits += 1
				local hum = en.model:FindFirstChildOfClass("Humanoid")
				if hum then hum.Health = en.state.hp end
				if en.state.dead then en.model:Destroy() end
			end
		end
	end
	return hits
end

-- Staging only: not an ActionArena.start route, spawn authority or a hunt
-- outcome. Retain the exact imported meshes, bones, textures and attachments.
local STOCKHOLM_ACTOR = table.freeze({group = "Animals", name = "am_moose", id = 119371467872322,
	sourceSha256 = "5e52a85831bf081f669adcf3d4e988dc10934dd1193b64c6f0a6c77bea639104"})
local STOCKHOLM_TERRAIN = table.freeze({group = "Terrain", name = "field_stockholm_woods", id = 94035123259140})
local stockholmStaged = {}

local function stockholmSource(spec, ids)
	local key = spec.group .. "/" .. spec.name
	local library = ReplicatedStorage:FindFirstChild("MareAssets")
	local group = library and library:FindFirstChild(spec.group)
	local model = group and group:FindFirstChild(spec.name)
	if ids[key] ~= spec.id or not model or not model:IsA("Model") or not model.Archivable
		or model:GetAttribute("MareStockholmHuntAssetKey") ~= key
		or model:GetAttribute("MareStockholmHuntAssetId") ~= spec.id then return nil end
	local mesh
	for _, part in model:GetDescendants() do
		if part:IsA("LuaSourceContainer") or part:IsA("RemoteEvent") or part:IsA("UnreliableRemoteEvent")
			or part:IsA("RemoteFunction") or part:IsA("BindableEvent") or part:IsA("BindableFunction")
			or part:IsA("ProximityPrompt") or part:IsA("ClickDetector") then return nil end
		if part:IsA("MeshPart") and part.MeshId ~= "" and part.Archivable then mesh = true end
	end
	if not mesh then return nil end
	local _, size = model:GetBoundingBox()
	return if size.X > 0 and size.Y > 0 and size.Z > 0
		and size.X < math.huge and size.Y < math.huge and size.Z < math.huge then model else nil
end

-- A server-native scene owner may prepare one real asset pair per exact
-- player and encounter. This never parents to Workspace, moves a player,
-- declares a private encounter started, detects a hit or issues a reward.
function Arena.stageStockholmHunt(owner, encounterId)
	if typeof(owner) ~= "Instance" or not owner:IsA("Player") or owner.Parent ~= Players
		or type(encounterId) ~= "string" or #encounterId ~= 36
		or not encounterId:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") then return nil end
	local existing = stockholmStaged[owner]
	if existing then
		return if existing.encounterId == encounterId and existing.staged and existing.staged.isCurrent()
			then existing.staged else nil
	end
	local lease = {encounterId = encounterId}
	stockholmStaged[owner] = lease
	local folder, leaving
	local function close()
		if stockholmStaged[owner] ~= lease then return true end
		if leaving then leaving:Disconnect(); leaving = nil end
		if folder then folder:Destroy(); folder = nil end
		stockholmStaged[owner] = nil
		return true
	end
	leaving = Players.PlayerRemoving:Connect(function(player)
		if player == owner then close() end
	end)
	local ok, prepared = pcall(function()
		local ids = require(Shared.AssetIds)
		local receipt = require(Shared.AnimalRegisteredProof)["Animals/am_moose"]
		if not receipt or receipt.assetId ~= STOCKHOLM_ACTOR.id or receipt.usePermissionGranted ~= true
			or receipt.sourceSha256 ~= STOCKHOLM_ACTOR.sourceSha256 then return nil end
		local animal = stockholmSource(STOCKHOLM_ACTOR, ids)
		local terrain = stockholmSource(STOCKHOLM_TERRAIN, ids)
		if not animal or not terrain or stockholmStaged[owner] ~= lease or owner.Parent ~= Players then return nil end
		local storage = game:GetService("ServerStorage")
		local name = "MareStockholmHuntStaging_" .. encounterId
		if storage:FindFirstChild(name) then return nil end
		folder = Instance.new("Folder")
		folder.Name = name
		folder:SetAttribute("MareStockholmHuntStagingOnly", true)
		folder:SetAttribute("EncounterId", encounterId)
		folder:SetAttribute("OwnerUserId", owner.UserId)
		local moose = animal:Clone()
		moose.Parent = folder
		local woods = terrain:Clone()
		woods.Parent = folder
		folder.Parent = storage
		-- The scene may clone these source models. Moving them out of the
		-- lease or losing their staging identity invalidates the proof input.
		local function isCurrent()
			return stockholmStaged[owner] == lease and owner.Parent == Players
				and folder ~= nil and folder.Parent == storage
				and folder:GetAttribute("MareStockholmHuntStagingOnly") == true
				and folder:GetAttribute("EncounterId") == encounterId
				and folder:GetAttribute("OwnerUserId") == owner.UserId
				and moose.Parent == folder and woods.Parent == folder
				and moose:GetAttribute("MareStockholmHuntAssetKey") == "Animals/am_moose"
				and moose:GetAttribute("MareStockholmHuntAssetId") == STOCKHOLM_ACTOR.id
				and woods:GetAttribute("MareStockholmHuntAssetKey") == "Terrain/field_stockholm_woods"
				and woods:GetAttribute("MareStockholmHuntAssetId") == STOCKHOLM_TERRAIN.id
		end
		return table.freeze({folder = folder, moose = moose, terrain = woods, clear = close, isCurrent = isCurrent})
	end)
	if not ok or not prepared then close(); return nil end
	lease.staged = prepared
	task.delay(180, close)
	return prepared
end

-- Private playable scene using the exact staged moose and server-generated
-- board. Preview stays Studio-only. A production caller must already have
-- the exact independently approved encounter and remains responsible for its
-- native result receipt, durable settlement and cleanup.
function Arena.stageStockholmHuntScene(owner,encounterId)
	local primitives=require(Shared.StockholmPrivatePrimitives)
	local geometry=require(Shared.StockholmPrivateGeometry)
	local rules=require(script.Parent.Services.StockholmPrivateHuntPlay)
	local layout=primitives.describe(Random.new)
	local compiled=layout and geometry.compile(layout)
	if not compiled then return nil end
	local stage=Arena.stageStockholmHunt(owner,encounterId)
	if not stage then return nil end
	local screen,gameplay,shown,live
	local function authorized(requester,id)
		local lease=stockholmStaged[owner]
		return requester==owner and id==encounterId and owner.Parent==Players
			and lease and lease.staged==stage and stage.isCurrent()
	end
	local function present(requester,id,approved)
		if not authorized(requester,id) or shown then return false end
		-- A preview cannot mint production results. The production path is
		-- only callable inside the trusted server provider after exact approval.
		if approved then
			if type(approved)~="table" or approved.siteId~="stockholm_woods" or approved.cardId~="zoo_elk"
				or approved.species~="alces_alces" or approved.sceneId~="stockholm_woods_elk"
				or approved.arenaId~="stockholm_woods_elk_rare" or approved.arenaMode~="private_1v1"
				or approved.animalId~=STOCKHOLM_ACTOR.id or approved.terrainId~=STOCKHOLM_TERRAIN.id
				or approved.sourceSha256~=STOCKHOLM_ACTOR.sourceSha256
				or approved.usePermissionGranted~=true or approved.nativeArenaVerified~=true
				or approved.nativeEncounterVerified~=true then return false end
		elseif not RunService:IsStudio() then return false end
		local gui=owner:FindFirstChildOfClass("PlayerGui")
		local body=owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
		if not gui or not body or not body:IsA("BasePart") then return false end
		local radius=math.sqrt(body.Size.X^2+body.Size.Z^2)/2
		local _,size=stage.moose:GetBoundingBox()
		local actorRadius=math.sqrt(size.X^2+size.Z^2)/2
		local play=rules.new(compiled,radius,actorRadius,os.clock())
		if not play then return false end
		local root=Instance.new("ScreenGui")
		root.Name="StockholmPrivateHuntScene"
		root:SetAttribute("HuntEncounterId",encounterId)
		root:SetAttribute("HuntNativePresentation",approved~=nil)
		root.ResetOnSpawn=true
		local ok=pcall(function()
			local viewport=Instance.new("ViewportFrame")
			viewport.Size,viewport.Position=UDim2.fromScale(.94,.72),UDim2.fromScale(.03,.03)
			viewport.BackgroundColor3=Color3.fromRGB(84,106,120)
			viewport.Parent=root
			local world=Instance.new("WorldModel"); world.Parent=viewport
			local function proxy(name,shape,x,y,z,sx,sy,sz,color)
				local part=Instance.new("Part")
				part.Name,part.Shape=name,shape
				part.Anchored,part.CanCollide,part.CanQuery,part.CanTouch=true,false,false,false
				part.Size,part.Position,part.Color=Vector3.new(sx,sy,sz),Vector3.new(x,y,z),color
				part.Parent=world
				return part
			end
			local snapshot=compiled.snapshot
			local g,v=snapshot.ground.center,snapshot.ground.size
			proxy("ground",Enum.PartType.Block,g.x,g.y,g.z,v.x,v.y,v.z,Color3.fromRGB(174,184,172))
			for _,ball in ipairs(snapshot.spheres) do
				local d=ball.radius*2
				proxy(ball.id,Enum.PartType.Ball,ball.x,ball.y,ball.z,d,d,d,Color3.fromRGB(106,131,112))
			end
			local moose=stage.moose:Clone(); moose.Parent=world
			for _,part in moose:GetDescendants() do
				if part:IsA("BaseScript") then part:Destroy()
				elseif part:IsA("BasePart") then part.Anchored=true;part.CanCollide=false;part.CanTouch=false end
			end
			local marker=proxy("PlayerMarker",Enum.PartType.Ball,0,radius,0,radius*2,radius*2,radius*2,Color3.fromRGB(253,210,97))
			local clue=proxy("TrackMarker",Enum.PartType.Cylinder,0,.35,0,.4,1.8,1.8,Color3.fromRGB(119,218,180))
			clue.CFrame *= CFrame.Angles(0,0,math.pi/2)
			local cam=Instance.new("Camera");cam.FieldOfView=52;cam.Parent=viewport;viewport.CurrentCamera=cam
			local label=Instance.new("TextLabel")
			label.Size, label.Position=UDim2.fromScale(.94,.07),UDim2.fromScale(.03,.76)
			label.BackgroundColor3,label.TextColor3=Color3.fromRGB(26,34,40),Color3.fromRGB(237,242,236)
			label.TextScaled=true;label.Parent=root
			local labelPrefix=if approved then "개인 사냥" else "시험 장면 · 보상 없음"
			local pivot=moose:GetPivot()
			local box=moose:GetBoundingBox()
			local shift=pivot.Position-box.Position
			local markerColor=Color3.fromRGB(253,210,97)
			local function draw()
				local state=play.view(os.clock())
				if not state then return false end
				marker.Position=Vector3.new(state.player.x,radius,state.player.z)
				marker.Color=if state.phase=="success" then Color3.fromRGB(91,210,131) else markerColor
				moose:PivotTo(pivot+(Vector3.new(state.actor.x,size.Y/2,state.actor.z)+shift-pivot.Position))
				local target=Vector3.new(state.player.x,2,state.player.z-5)
				cam.CFrame=CFrame.lookAt(target+Vector3.new(13,17,20),target)
				clue.Transparency=if state.clue then .15 else 1
				if state.clue then clue.Position=Vector3.new(state.clue.x,.35,state.clue.z) end
				local phrase=if state.phase=="tracks" then "흔적 찾기 "..state.cluesFound.."/2"
					elseif state.phase=="challenge" then (if state.canSecure then "포획 기회 · 버튼을 누르세요" else "표적 근처 표시를 따라가세요")
					elseif state.phase=="success" then "게임 과제 성공" else "시간 종료"
				label.Text=labelPrefix.." · "..phrase.." · "..state.remaining.."초"
				root:SetAttribute("HuntPlayPhase",state.phase)
				return state.phase~="success" and state.phase~="expired"
			end
			local move=Instance.new("RemoteEvent");move.Name="StockholmPrivateHuntInput";move.Parent=root
			move.OnServerEvent:Connect(function(player,command)
				if root.Parent~=gui or not authorized(player,id) or type(command)~="string" then return end
				if command=="ExitPreview" then
					if not approved then stage.clear() end
					return
				end
				play.input(command,os.clock());draw()
			end)
			if not authorized(requester,id) or gui.Parent~=owner then return end
			draw();root.Parent=gui
			task.spawn(function()
				while root.Parent==gui and authorized(owner,id) do
					if not draw() then break end
					task.wait(.15)
				end
			end)
		end)
		if not ok or root.Parent~=gui then root:Destroy();return false end
		screen,gameplay,shown,live=root,play,true,approved~=nil
		stage.folder.Destroying:Once(function() root:Destroy() end)
		return true
	end
	local function current()
		return stage.isCurrent() and (not shown or (screen and screen.Parent==owner:FindFirstChildOfClass("PlayerGui")))
	end
	return table.freeze({
		folder=stage.folder,moose=stage.moose,terrain=stage.terrain,clear=stage.clear,isCurrent=current,
		presentPreview=function(requester,id) return present(requester,id,nil) end,
		presentVerified=function(requester,id,approved) if approved==nil then return false end;return present(requester,id,approved) end,
		-- Abstract success evidence is not the exact native capture receipt.
		-- Only an independently approved server provider may convert it into
		-- the existing LandHuntOperations result and settlement contract.
		playSucceeded=function(requester,id)
			return live==true and authorized(requester,id) and current() and gameplay and gameplay.succeeded()==true
		end,
	})
end
return Arena

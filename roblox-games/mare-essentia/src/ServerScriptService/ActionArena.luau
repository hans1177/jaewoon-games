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
local STOCKHOLM_ACTOR = table.freeze({group = "Animals", name = "am_moose", id = 120974461884533,
	sourceSha256 = "5e52a85831bf081f669adcf3d4e988dc10934dd1193b64c6f0a6c77bea639104"})
local STOCKHOLM_TERRAIN = table.freeze({group = "Terrain", name = "field_stockholm_woods", id = 140008174830480})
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

-- Disabled composition entry for Hunt.stockholmStagedHost's injected
-- stage callback. Creates no player event, Workspace model or native receipt.
function Arena.stageStockholmHuntScene(owner, encounterId)
	local primitives = require(Shared.StockholmPrivatePrimitives)
	local geometry = require(Shared.StockholmPrivateGeometry)
	local layout = primitives.describe(Random.new)
	local compiled = layout and geometry.compile(layout)
	if not compiled then return nil end
	local stage = Arena.stageStockholmHunt(owner, encounterId)
	if not stage then return nil end

	local function authorized(requester, id)
		local lease = stockholmStaged[owner]
		return requester == owner and id == encounterId and owner.Parent == Players
			and lease ~= nil and lease.staged == stage and stage.folder.Parent == game:GetService("ServerStorage")
	end

	local preview
	local function presentPreview(requester, id)
		if not authorized(requester, id) then return false end
		local playerGui = owner:FindFirstChildOfClass("PlayerGui")
		if not playerGui then return false end
		if preview and preview.Parent == playerGui then return true end

		local screen = Instance.new("ScreenGui")
		local ok = pcall(function()
			screen.Name = "StockholmPrivateHuntPreview"
			screen.ResetOnSpawn = true
			local viewport = Instance.new("ViewportFrame")
			viewport.Size = UDim2.fromScale(0.8, 0.68)
			viewport.Position = UDim2.fromScale(0.1, 0.12)
			viewport.BackgroundColor3 = Color3.fromRGB(84, 106, 120)
			viewport.Parent = screen
			local world = Instance.new("WorldModel")
			world.Parent = viewport
			local function proxy(name, shape, x, y, z, sx, sy, sz, color)
				local part = Instance.new("Part")
				part.Name, part.Shape = name, shape
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
				part.Size, part.Position, part.Color = Vector3.new(sx, sy, sz), Vector3.new(x, y, z), color
				part.Parent = world
			end
			local snapshot = compiled.snapshot
			local g, v = snapshot.ground.center, snapshot.ground.size
			proxy("ground", Enum.PartType.Block, g.x, g.y, g.z, v.x, v.y, v.z, Color3.fromRGB(174, 184, 172))
			for _, ball in ipairs(snapshot.spheres) do
				local d = ball.radius * 2
				proxy(ball.id, Enum.PartType.Ball, ball.x, ball.y, ball.z, d, d, d, Color3.fromRGB(106, 131, 112))
			end
			local moose = stage.moose:Clone()
			moose.Parent = world
			local box, size = moose:GetBoundingBox()
			local spawnZ = snapshot.nominalSpawn.z
			local actorZ = spawnZ - 12
			-- Candidate visual spawn uses the same conservative world geometry
			-- as future server movement; size comes from the exact staged model.
			-- This does not approve a private encounter or an outcome.
			local actorRadius = math.sqrt(size.X * size.X + size.Z * size.Z) / 2
			if not compiled.allowsFlatSweep(0, actorZ, 0, actorZ, actorRadius) then return end
			local target = Vector3.new(0, size.Y / 2, actorZ)
			moose:PivotTo(moose:GetPivot() + (target - box.Position))
			local function movementPreview()
				if not RunService:IsStudio() then return end
				local body = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
				if not body or not body:IsA("BasePart") then return end
				local radius = math.sqrt(body.Size.X * body.Size.X + body.Size.Z * body.Size.Z) / 2
				local start = compiled.spawnOnFlat(radius)
				if not start then return end
				local x, z = start.x, start.z
				proxy("PreviewPlayer", Enum.PartType.Ball, x, radius, z, radius*2, radius*2, radius*2, Color3.fromRGB(253, 210, 97))
				local marker = world:FindFirstChild("PreviewPlayer")
				local move = Instance.new("RemoteEvent")
				move.Name, move.Parent = "StockholmPrivatePreviewMove", screen
				local directions = { North={0,-1}, South={0,1}, West={-1,0}, East={1,0} }
				local lastStep = -math.huge
				move.OnServerEvent:Connect(function(player, command)
					if screen.Parent ~= playerGui or not authorized(player, id) or type(command) ~= "string" then return end
					local d = directions[command]
					local now = os.clock()
					if not d or now - lastStep < 0.2 then return end
					lastStep = now
					local nx, nz = x + d[1]*1.5, z + d[2]*1.5
					local dx, dz = nx - x, nz - z
					local nearest = math.clamp((-x*dx + (actorZ-z)*dz)/(dx*dx+dz*dz), 0, 1)
					local ax, az = x + nearest*dx, z + nearest*dz - actorZ
					if ax*ax + az*az <= (radius + actorRadius)^2
						or not compiled.allowsFlatSweep(x, z, nx, nz, radius) then return end
					x, z = nx, nz
					marker.Position = Vector3.new(x, radius, z)
				end)
			end
			movementPreview()
			local camera = Instance.new("Camera")
			camera.CFrame = CFrame.lookAt(Vector3.new(20, math.max(12, size.Y * 2), spawnZ + 13), target)
			camera.Parent = viewport
			viewport.CurrentCamera = camera
			local label = Instance.new("TextLabel")
			label.Size, label.Position = UDim2.fromScale(0.8, 0.07), UDim2.fromScale(0.1, 0.81)
			label.BackgroundColor3, label.TextColor3 = Color3.fromRGB(26, 34, 40), Color3.fromRGB(237, 242, 236)
			label.Text = "스톡홀름 개인 장면 미리보기 · 사냥 미개방"
			label.TextScaled = true
			label.Parent = screen
			if not authorized(requester, id) or playerGui.Parent ~= owner then return end
			screen.Parent = playerGui
		end)
		if not ok or screen.Parent ~= playerGui then screen:Destroy(); return false end
		preview = screen
		stage.folder.Destroying:Once(function()
			if preview == screen then preview = nil end
			screen:Destroy()
		end)
		return true
	end

	return table.freeze({
		folder = stage.folder, moose = stage.moose, terrain = stage.terrain, clear = stage.clear,
		presentPreview = presentPreview,
		spawnFor = function(requester, id, bodyRadius)
			return if authorized(requester, id) then compiled.spawnOnFlat(bodyRadius) else nil
		end,
		-- A future owner-only transport can request this from code that gets
		-- requester from Roblox, not from a payload. No Instance is exposed.
		snapshotFor = function(requester, id)
			return if authorized(requester, id) then compiled.snapshot else nil
		end,
		-- Only the trusted scene simulation chooses these frame endpoints.
		allowsServerSweep = function(requester, id, ax, az, bx, bz, bodyRadius)
			return authorized(requester, id) and compiled.allowsFlatSweep(ax, az, bx, bz, bodyRadius)
		end,
	})
end

return Arena

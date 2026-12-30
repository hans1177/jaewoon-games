--!nonstrict
-- 파일명: Pose.luau
-- 뼈대가 있는 사람 모델의 T자 자세를 풀어 팔을 내린다 (클라이언트 전용).
-- 팔 방향을 월드 좌표로 계산해서, 뼈의 로컬 축 방향과 상관없이 아래쪽으로 돌린다.

local Pose = {}

-- [비주얼 래더] 자동개발 루프가 올려 주는 NPC 디테일 단계(tools/vibe-visual-ladder.mjs 생성). 읽기 실패 시 1단계로 동작한다.
local ladderNpcTier = 1
do
	local module = script.Parent:FindFirstChild("VisualLadderState")
	if module then
		local ok, data = pcall(require, module)
		if ok and type(data) == "table" and type(data.Tier) == "table" then
			ladderNpcTier = tonumber(data.Tier.npc) or 1
		end
	end
end

-- [게임 스크립트 권한] SurfaceAppearance의 ColorMap 등 맵 속성은 플러그인 권한에서만 읽힌다.
-- 게임에서 읽으면 "lacking capability Plugin" 오류로 함수가 중단된다(Studio 실행 44894900062 콘솔 오류).
-- 읽을 수 없으면 등록된 PBR 원본(SurfaceAppearance 자체가 있음)으로 보고 원본 재질을 보존한다.
local function surfaceHasMaps(sa: Instance?): boolean
	if not sa then return false end
	local ok, mapped = pcall(function()
		local s = sa :: any
		return s.ColorMap ~= "" or s.MetalnessMap ~= "" or s.RoughnessMap ~= "" or s.NormalMap ~= ""
	end)
	return (not ok) or mapped == true
end
local function surfaceHasColorMap(sa: Instance?): boolean
	if not sa then return false end
	local ok, mapped = pcall(function() return (sa :: any).ColorMap ~= "" end)
	return (not ok) or mapped == true
end

local function findBone(model, pattern)
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") and string.find(string.lower(d.Name), pattern) then
			return d
		end
	end
	return nil
end

local function lowerArm(upper, lower)
	if not upper or not lower then
		return
	end
	local a = upper.TransformedWorldCFrame
	local b = lower.TransformedWorldCFrame
	local dir = b.Position - a.Position
	if dir.Magnitude < 1e-4 then
		return
	end
	dir = dir.Unit
	local down = Vector3.new(0, -1, 0)
	local dot = math.clamp(dir:Dot(down), -1, 1)
	local angle = math.acos(dot)
	if angle < 0.15 then
		return -- 이미 내려가 있다
	end
	-- [R15 자동 보정] 팔뼈가 정확히 위를 향하면 외적이 0이 된다. 안정적인 직교축으로 뒤집힘을 복구한다.
	local axis = dir:Cross(down)
	if axis.Magnitude < 1e-4 then
		axis = Vector3.new(1, 0, 0)
	else
		axis = axis.Unit
	end
	local turn = CFrame.fromAxisAngle(axis, angle * 0.88)
	local rot = a.Rotation
	upper.Transform = rot:Inverse() * turn * rot
end

function Pose.relaxArms(model)
	pcall(function()
		for _, side in { "l", "r" } do
			local upper = findBone(model, "upperarm[%._]" .. side)
			local lower = findBone(model, "lowerarm[%._]" .. side)
			lowerArm(upper, lower)
		end
	end)
end


-- 실제 Roblox R15 리그: 기본 도형으로 NPC를 만드는 대신 15관절 Humanoid를 생성한다.
-- 장면별 모든 인간 NPC는 이 원본을 복제하므로 뼈대 없는 정적 메시를 NPC로 사용하지 않는다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
-- [로블록스 AI 동작 2026-12-23] 제자리 일 동작에 맞는 생성 애니메이션이 있으면 Animator 로 재생한다(없거나 실패하면 기존 관절 동작).
local AiMotionIds = require(script.Parent:WaitForChild("RobloxAiMotionIds"))
local AI_WORK_MOTION: { [string]: string } = {
	hammer = "hammer_anvil", forge = "hammer_anvil", hoe = "hoe_till", mend_net = "net_throw",
	saw = "saw_wood", wave = "wave", bargain = "haggle", water = "water_plants", lift = "carry_crate",
	fish = "rod_cast", stretch = "idle",
}
local aiWorkTracks = setmetatable({}, { __mode = "k" })
local function releaseAiWork(model, cur)
	if cur and cur.track then
		local track, animation = cur.track, cur.animation
		pcall(function() track:Stop(0.2) end)
		task.delay(0.25, function()
			pcall(function() track:Destroy() end)
			if animation then animation:Destroy() end
		end)
	end
	aiWorkTracks[model] = nil
	if model:GetAttribute("RobloxAiWorkMotion") then model:SetAttribute("RobloxAiWorkMotion", nil) end
end
local function playAiWork(model, kind, moving)
	local cur = aiWorkTracks[model]
	local name = AI_WORK_MOTION[kind]
	local id = name and (AiMotionIds :: any)[name]
	if cur and (moving or cur.kind ~= kind or cur.id ~= id or not model:IsDescendantOf(workspace)) then
		releaseAiWork(model, cur)
		cur = nil
	end
	if moving or not id or not model:IsDescendantOf(workspace) then return false end
	local now = os.clock()
	if cur and cur.retryAt then
		if now < cur.retryAt then return false end
		cur = nil
	end
	if not cur then
		local hum = model:FindFirstChildOfClass("Humanoid")
		local animator = hum and (hum:FindFirstChildOfClass("Animator") or (function()
			local a = Instance.new("Animator") a.Parent = hum return a end)())
		if not animator then return false end
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. tostring(id)
		local ok, track = pcall(animator.LoadAnimation, animator, anim)
		if not ok or not track then
			anim:Destroy()
			aiWorkTracks[model] = { kind = kind, id = id, retryAt = now + 30 }
			return false
		end
		cur = { kind = kind, id = id, track = track, animation = anim, requestedAt = now }
		aiWorkTracks[model] = cur
	end
	local track = cur.track
	if track.Length <= 0 then
		if now - cur.requestedAt >= 5 then
			releaseAiWork(model, cur)
			aiWorkTracks[model] = { kind = kind, id = id, retryAt = now + 30 }
		end
		return false -- 기존 관절 동작은 비동기 로드 완료까지 유지
	end
	if not track.IsPlaying then
		local ok = pcall(function()
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0.25)
		end)
		if not ok or not track.IsPlaying then
			releaseAiWork(model, cur)
			aiWorkTracks[model] = { kind = kind, id = id, retryAt = now + 30 }
			return false
		end
	end
	model:SetAttribute("RobloxAiWorkMotion", name)
	return true
end
Pose.ResidentHeadwear = require(script.Parent:WaitForChild("ResidentHeadwear"))(Vector3, Color3, Enum.Material.SmoothPlastic)
local r15Template = nil
local r15TemplateCaptain = nil -- 기존 Animate ID가 준비되는 시점만 다시 확인
local r15RetryAt = 0 -- 일시적인 아바타 생성 실패 후 재시도. 영구적으로 모든 동료를 숨기지 않는다.
local r15BlockProbe = { source = nil, nextAt = 0 }
local rigMotors = setmetatable({}, { __mode = "k" })
-- R15 모션 전환: 게임 데이터에 저장하지 않는 NPC별 관절 보간 상태.
local r15ActionBlends = setmetatable({}, { __mode = "k" })
-- 공식 고급 R15 손가락 매핑과 입체 얼굴만 구동한다. 메시나 뼈가 없는 모델에 임의 관절을 추가하지 않는다.
local articulation = setmetatable({}, { __mode = "k" })
local digitNames = { "Thumb", "Index", "Middle", "Ring", "Pinky" }
-- The original mapped joint chain can be present without usable native solver metadata.
-- Roblox uses Size for chain/contact scale and Range for motion; zero or non-finite
-- values cannot drive this solver. Preserve the existing Animator/rest-pose fallback.
local function finiteDigitNumber(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end
local function usableNativeDigit(rig, digit)
	local size, range = rig[digit .. "Size"], rig[digit .. "Range"]
	return finiteDigitNumber(size) and size > 0 and typeof(range) == "Vector3"
		and finiteDigitNumber(range.X) and finiteDigitNumber(range.Y) and finiteDigitNumber(range.Z)
		and (range.X ~= 0 or range.Y ~= 0 or range.Z ~= 0)
end
local function articulate(model, state, t)
	local data = articulation[model]
	if not data then return end
	local now = os.clock()
	local updateFace = data.state ~= state or now - (data.at or 0) >= 0.05
	if updateFace then data.state, data.at = state, now end
	local talking = state == "talk" or state == "stall"
	local hurt = state == "hurt" or state == "die"
	local fighting = state == "attack" or state == "shoot" or state == "guard" or state == "reload"
	local nativeLocomotion = state == "idle" or state == "walk" or state == "run"
	local active = r15ActionBlends[model]
	local nativeFingers = nativeLocomotion and active and active.nativeTrack and active.nativeTrack.IsPlaying
	local grip = fighting or state == "carry" or state == "hammer" or state == "hoe" or state == "fish"
		or state == "sweep" or state == "stir" or state == "push_cart" or state == "bell"
	local time = tonumber(t) or now
	local blink = math.max(0, 1 - math.abs((now + data.phase) % 4.7 - 4.5) / 0.12)
	local face = data.face
	if face and updateFace then
		face.LeftEyeClosed = if state == "die" then 1 else math.max(blink, if hurt then 0.65 else 0)
		face.RightEyeClosed = face.LeftEyeClosed
		face.JawDrop = if talking then 0.12 + 0.23 * math.abs(math.sin(time * 7)) elseif hurt then 0.32 else 0
		face.LeftLipCornerPuller = if talking or state == "cheer" then 0.35 else 0
		face.RightLipCornerPuller = face.LeftLipCornerPuller
		face.LeftBrowLowerer = if fighting or hurt then 0.55 else 0
		face.RightBrowLowerer = face.LeftBrowLowerer
	end
	-- 공식 기본 애니메이션의 손가락 동작은 원본 Animator에 맡긴다.
	if nativeFingers then return end
	for _, hand in data.hands do
		for index, digit in digitNames do
			if not hand.complete[index] then continue end
			local extension = if grip then (if digit == "Thumb" then 0.48 else 0.25)
				elseif talking and index == 2 then 0.94
				elseif state == "die" then 0.85 else 0.75
			-- 공식 손가락 제어: 0은 굽힘, 1은 폄. 실제 원본의 3관절 체인을 사용한다.
			-- PreSimulation에서 매번 적용해 Animator가 새로 평가한 관절을 덮어쓰는 문제를 방지한다.
			-- 실제 원본 제어가 실패하면 해당 손가락만 미지원으로 기록하고 반복 오류를 차단한다.
			local ok = pcall(hand.rig.SetFingerControl, hand.rig, index, Vector3.new(extension, 0, 0))
			if not ok then
				hand.complete[index] = nil
				model:SetAttribute("NpcFingerRigReady", false)
				model:SetAttribute("NpcFingerControlFailed", true)
				model:SetAttribute("NpcAdvanced52Ready", false)
				model:SetAttribute("NpcFingerNativeSolverReady", false)
				model:SetAttribute("NpcFingerNativeSolverCount", math.max(0, (model:GetAttribute("NpcFingerNativeSolverCount") or 0) - 1))
			end
		end
	end
end
-- [공통 실측 그래픽 예산] 기존 Pose 생명주기에서 렌더 프레임을 한 번만 수집.
-- 2초 표본, 하향 1회 / 상향 3회 연속으로 품질 왕복을 억제한다.
local mobileDetailFps = 48
local visualTier = if UserInputService.TouchEnabled then 2 else 3
local stableSamples = 0
-- [주민 원본 스킨] 실제 GLB 팔·다리 뼈대와 기존 R15 표시 관절의 대응만 보관한다.
local residentSkinBones = setmetatable({}, { __mode = "k" })
local RunService = game:GetService("RunService")
function Pose.nextVisualTier(tier, fps, stable)
	local down = if tier == 4 then 50 elseif tier == 3 then 40 elseif tier == 2 then 27 else 0
	local up = if tier == 1 then 34 elseif tier == 2 then 48 else 56
	if tier > 1 and fps < down then
		return tier - 1, 0
	elseif tier < 4 and fps >= up then
		stable += 1
		if stable >= 3 then return tier + 1, 0 end
		return tier, stable
	end
	return tier, 0
end
function Pose.visualTier()
	return visualTier
end
function Pose.visualScale()
	return if visualTier == 4 then 1 elseif visualTier == 3 then 0.85 elseif visualTier == 2 then 0.65 else 0.45
end
if RunService:IsClient() then
	local fpsTime, fpsFrames = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		if dt <= 0 then return end
		-- 기존 표시 프레임에서 실제 관절 위치와 방향을 맞춘다. 원본 가중치와 R15 모션은 보존한다.
		for skin, bindings in residentSkinBones do
			if not skin.Parent then
				residentSkinBones[skin] = nil
			elseif skin.Parent.Parent and (not workspace.CurrentCamera or skin.Parent.Parent:IsA("WorldModel")
				or (bindings[1][2].Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 105) then
				for _, binding in bindings do
					local bone, limb, direction, attachment, endpoint, localAxis, mesh = binding[1], binding[2], binding[3], binding[4], binding[5], binding[6], binding[7]
					local parent = bone.Parent
					-- 숨긴 원본의 관절은 계산하지 않고 거리 복귀 시 같은 가중치로 즉시 갱신한다.
					if parent and limb.Parent and mesh.Parent and mesh.Transparency < 0.95
						and mesh.LocalTransparencyModifier < 0.95 and (parent:IsA("Bone") or parent:IsA("BasePart")) then
						local rest = (if parent:IsA("Bone") then parent.TransformedWorldCFrame else parent.CFrame) * bone.CFrame
						local worldDirection = limb.CFrame:VectorToWorldSpace(localAxis)
						if attachment and endpoint and attachment.Parent and endpoint.Parent then
							local span = endpoint.WorldPosition - attachment.WorldPosition
							if span.Magnitude > 0.0001 then worldDirection = span.Unit end
						end
						local wanted = rest:VectorToObjectSpace(worldDirection)
						local dot = math.clamp(direction:Dot(wanted), -1, 1)
						local axis = direction:Cross(wanted)
						if axis.Magnitude < 0.0001 and dot < 0 then
							axis = direction:Cross(if math.abs(direction.X) < 0.9 then Vector3.xAxis else Vector3.yAxis)
						end
						local rotation = if axis.Magnitude > 0.0001 then CFrame.fromAxisAngle(axis.Unit, math.acos(dot)) else CFrame.identity
						local shift = if attachment and attachment.Parent then rest:PointToObjectSpace(attachment.WorldPosition) else Vector3.zero
						bone.Transform = CFrame.new(shift) * rotation
					end
				end
			end
		end
		if dt > 1 then fpsTime, fpsFrames, stableSamples = 0, 0, 0; return end
		fpsTime += dt
		fpsFrames += 1
		if fpsTime >= 2 then
			local fps = fpsFrames / fpsTime
			mobileDetailFps = mobileDetailFps * 0.35 + fps * 0.65
			visualTier, stableSamples = Pose.nextVisualTier(visualTier, mobileDetailFps, stableSamples)
			fpsTime, fpsFrames = 0, 0
		end
	end)
end

-- 주민 얼굴은 머리 메시의 원본 데칼을 사용한다.
local function drawFace(head, nativeFace)
	local residentFace = head:GetAttribute("MareResidentFaceLayer") == true
	-- [실제 얼굴 가시성] 주민 복제 머리만 복원하며 카메라 미리보기와 전투 리그는 건드리지 않는다.
	if residentFace then
		if head:IsA("MeshPart") and head.MeshId == "" then error("RESIDENT_HEAD_MESH_EMPTY") end
		head.Transparency = 0
		head.LocalTransparencyModifier = 0
	end
	-- 빈 기본 머리의 FaceControls만으로 입체 얼굴을 인정하지 않는다.
	-- 실제 주인공의 입체 머리 원본이 생성된 경우에는 주민·인간형 적도 같은 얼굴 리그를 사용한다.
	-- Residents use the platform's default head/face, never inherited custom captain face assets.
	if residentFace then
		head:SetAttribute("NpcCaptainFaceTexture", nil)
		head:SetAttribute("NpcCaptainFaceAsset", nil)
	end
	nativeFace = not residentFace and (head:GetAttribute("NpcCaptainDynamicHead") == true or nativeFace)
	if nativeFace and not (head:IsA("MeshPart") and head.MeshId ~= "") then
		error("RESIDENT_NATIVE_FACE_MESH_INVALID")
	end
	-- The shared block head already has a UV face. Keep the source texture instead
	-- of projecting a classic decal across its skinned geometry. Compare the
	-- actual registered template, not a hardcoded image or a different head.
	if residentFace and not nativeFace and head:IsA("MeshPart") then
		local model = head.Parent
		local sourceName = "official_hip_to_be_square_hiptobesquare_211e9bb3"
		local assets = ReplicatedStorage:FindFirstChild("MareAssets")
		local people = assets and assets:FindFirstChild("People")
		local template = people and people:FindFirstChild(sourceName)
		local sourceHead = template and template:FindFirstChild("Head", true)
		local faceOverride = head:GetAttribute("NpcCaptainFaceTexture")
		local sourceTexture = sourceHead and sourceHead:IsA("MeshPart") and sourceHead.TextureID
		local currentTexture = head.TextureID
		if model and model:GetAttribute("MareOfficialRigSource") == sourceName
			and sourceHead and sourceHead:IsA("MeshPart") and head.MeshId == sourceHead.MeshId
			and type(sourceTexture) == "string" and sourceTexture ~= "" and currentTexture == sourceTexture
			and (faceOverride == nil or faceOverride == "") then
			for _, child in head:GetChildren() do
				if child:IsA("Decal") and child.Face == Enum.NormalId.Front then
					child.Transparency = 1
				end
			end
			head:SetAttribute("NpcFaceMode", "official_uv")
			return
		end
	end
	-- 입체 얼굴은 플랫폼 원본 메시와 맵을 유지한다. 고전 평면 데칼을 덧씌우지 않는다.
	if nativeFace then
		for _, child in head:GetChildren() do
			if child:IsA("Decal") and child.Face == Enum.NormalId.Front then
				child.Transparency = 1
			end
		end
		head:SetAttribute("NpcFaceMode", "native_dynamic")
		return
	end
	-- 고전 얼굴을 실제로 선택한 주민만 빈 머리 메시로 정리한다.
	-- FaceControls가 있어도 이 경로에서는 원본 이미지와 정면 표정을 겹치지 않는다.
	if residentFace and head:IsA("MeshPart") then
		head.TextureID = ""
		head.DoubleSided = false
	end
	-- [얼굴 단일 레이어] 머리의 임의 데칼을 정면으로 돌리지 않는다.
	local decal = nil
	for _, child in head:GetChildren() do
		if child:IsA("Decal") and child.Face == Enum.NormalId.Front then
			if (not residentFace or child.ClassName == "Decal") and (not decal or child.Name:lower() == "face") then
				decal = child
			end
		end
	end
	if not decal then
		decal = Instance.new("Decal")
		decal.Name = "face"
		decal.Parent = head
	end
	decal.Face = Enum.NormalId.Front
	-- [기본 얼굴] 빈 HumanoidDescription 리그에서 온 미확인 데칼의 검은 영역을 피한다.
	-- 주민 기본 얼굴은 내장 텍스처만 사용한다. 신규 외부 자산·표정 변경 없음.
	local captainTexture = head:GetAttribute("NpcCaptainFaceTexture")
	if residentFace then
		-- When the exact native default UV face is unavailable, use Roblox's standard classic face.
		decal.Texture = "rbxasset://textures/face.png"
	elseif type(captainTexture) == "string" and captainTexture ~= "" then
		decal.Texture = captainTexture
	else
		-- [지역 얼굴] 문화권·성별 기본 얼굴(등록 전이면 기존 기본 얼굴). 표정은 머리 이름 해시로 고정.
		local model = head.Parent
		local culture = model and model:GetAttribute("AppearanceCulture")
		local female = model ~= nil and model:GetAttribute("AppearanceGender") == "female"
		local okF, Faces = pcall(require, script.Parent:WaitForChild("MareFaces", 2))
		local h = 0
		for i = 1, #(model and model.Name or "") do h = (h * 31 + string.byte(model.Name, i)) % 1000003 end
		local texture = okF and Faces and Faces.texture(AssetIds, if type(culture) == "string" then culture else nil, female, h % 3 == 0)
		decal.Texture = "rbxasset://textures/face.png"
		if texture then decal.Texture = texture end
	end
	decal.Color3 = Color3.new(1, 1, 1)
	decal.Transparency = 0
	head:SetAttribute("NpcFaceMode", "classic_decal")
	if residentFace then
		-- 기존 얼굴 하나를 최상위에 고정하고 표면과 같은 깊이의 잔여 투영을 방지한다.
		decal.ZIndex = 5
		for _, layer in head:GetChildren() do
			if layer:IsA("Texture") and layer.Face == Enum.NormalId.Front then
				layer.Transparency = 1
				-- The front decal is an overlay; retain the underlying mesh and its PBR maps.
			end
		end
	end
	-- 정면 중복 데칼만 숨긴다. 옆면 장식은 보존하며 기본 머리 텍스처 처리는 생성 단계에서만 수행한다.
	for _, child in head:GetChildren() do
		if child ~= decal and child:IsA("Decal") and child.Face == Enum.NormalId.Front then
			child.Transparency = 1
		end
	end
end


-- 지역 복식: 머리에 간단한 모자를 얹는다 (부품 몇 개로 만든 모자: 챙 넓은 모자, 모자(캡), 삼각모, 털모자, 깃털 모자, 터번, 밀짚모자)
local function addHat(model, kind, color)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart") and kind) then
		return
	end
	local h = head.Size
	local function piece(shape, size, offset, rot, mat)
		local q = Instance.new("Part")
		q.Name = "Hat"
		q.Shape = shape
		q.Size = size
		q.Color = color
		q.Material = mat or (if kind == "straw" or kind == "kasa" then Enum.Material.Wood
			elseif kind == "turban" or kind == "bonnet" or kind == "beret" or kind == "sailorcap"
				or kind == "tricorn" or kind == "bicorne" or kind == "wide" or kind == "plume"
				or kind == "knit" or kind == "kofia" or kind == "fez" then Enum.Material.SmoothPlastic
			else Enum.Material.Leather)
		q.Reflectance = 0
		q.CanCollide, q.CanTouch, q.CanQuery, q.Massless = false, false, false, true
		q.CFrame = head.CFrame * CFrame.new(offset) * (rot or CFrame.identity)
		q.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = head, q
		w.Parent = q
		return q
	end
	local flat = CFrame.Angles(0, 0, math.pi / 2) -- 원기둥(축이 X)을 눕혀 가로로 놓는다
	if kind == "wide" or kind == "plume" or kind == "straw" then
		piece(Enum.PartType.Cylinder, Vector3.new(0.1, h.X * 1.9, h.X * 1.9), Vector3.new(0, h.Y * 0.5, 0), flat)
		-- [모자 안감] 기존 모자 윗면을 재사용한다. 실물 깃털모자의 뚫린 정수리를 가리는 용도이며 새 메시를 만들지 않는다.
		local crown = piece(Enum.PartType.Cylinder, Vector3.new(h.Y * 0.55, h.X * 1.05, h.X * 1.05), Vector3.new(0, h.Y * 0.78, 0), flat)
		if kind == "wide" or kind == "plume" then crown:SetAttribute("NpcHatCrown", true) end
		if kind == "plume" then
			piece(Enum.PartType.Block, Vector3.new(0.08, h.Y * 0.9, h.X * 0.25), Vector3.new(h.X * 0.45, h.Y * 1.0, 0), CFrame.Angles(0, 0, -0.7)).Color = Color3.fromRGB(240, 236, 226)
		end
	elseif kind == "cap" or kind == "sailorcap" then
		piece(Enum.PartType.Ball, Vector3.new(h.X * 1.23, h.Y * 0.70, h.Z * 1.22), Vector3.new(0, h.Y * 0.40, 0))
		piece(Enum.PartType.Block, Vector3.new(h.X * 0.91, h.Y * 0.07, h.Z * 0.43), Vector3.new(0, h.Y * 0.34, -h.Z * 0.66), nil, Enum.Material.Leather)
		if kind == "sailorcap" then
			piece(Enum.PartType.Cylinder, Vector3.new(h.Y * 0.12, h.X * 1.05, h.Z * 1.05), Vector3.new(0, h.Y * 0.64, 0), flat).Color = color:Lerp(Color3.fromRGB(237, 225, 197), 0.5)
		end
	elseif kind == "bonnet" or kind == "beret" then
		piece(Enum.PartType.Ball, Vector3.new(h.X * (if kind == "beret" then 1.40 else 1.22), h.Y * 0.52, h.Z * 1.25), Vector3.new(0, h.Y * 0.51, 0))
		piece(Enum.PartType.Cylinder, Vector3.new(h.Y * 0.08, h.X * 1.10, h.Z * 1.09), Vector3.new(0, h.Y * 0.36, 0), flat).Color = color:Lerp(Color3.fromRGB(46, 39, 38), 0.28)
	elseif kind == "bicorne" then
		piece(Enum.PartType.Ball, Vector3.new(h.X * 1.26, h.Y * 0.44, h.Z * 1.12), Vector3.new(0, h.Y * 0.54, 0), nil, Enum.Material.SmoothPlastic)
		for _, side in { -1, 1 } do
			piece(Enum.PartType.Block, Vector3.new(h.X * 0.15, h.Y * 0.60, h.Z * 0.91), Vector3.new(side * h.X * 0.56, h.Y * 0.75, 0), CFrame.Angles(0, 0, side * -0.27), Enum.Material.SmoothPlastic)
		end
	elseif kind == "tricorn" then
		for i = 0, 2 do
			piece(Enum.PartType.Block, Vector3.new(h.X * 1.9, 0.1, h.X * 0.7), Vector3.new(0, h.Y * 0.55, 0), CFrame.Angles(0, math.rad(60 * i), 0))
		end
		piece(Enum.PartType.Cylinder, Vector3.new(h.Y * 0.4, h.X * 0.95, h.X * 0.95), Vector3.new(0, h.Y * 0.72, 0), flat)
	elseif kind == "knit" then
		piece(Enum.PartType.Ball, Vector3.new(h.X * 1.15, h.Y * 0.95, h.X * 1.15), Vector3.new(0, h.Y * 0.42, 0))
		piece(Enum.PartType.Ball, Vector3.new(h.X * 0.3, h.X * 0.3, h.X * 0.3), Vector3.new(0, h.Y * 0.95, 0)).Color = Color3.fromRGB(236, 232, 220)
	elseif kind == "turban" then
		local size, offset
		if model:GetAttribute("AppearanceCulture") == "ottoman" then
			size, offset = Pose.ottomanFallbackTurbanEnvelope(h)
		end
		if size and offset then
			local turban = piece(Enum.PartType.Ball, size, offset)
			turban:SetAttribute("MareOttomanFallbackTurban", true)
			Pose.coverOttomanFallbackTurbanHair(model)
		else
			piece(Enum.PartType.Ball, Vector3.new(h.X * 1.3, h.Y * 1.0, h.X * 1.3), Vector3.new(0, h.Y * 0.45, 0))
		end
	elseif kind == "fez" then
		-- 페즈: 위가 좁은 붉은 원통 + 검은 술
		piece(Enum.PartType.Cylinder, Vector3.new(h.Y * 0.75, h.X * 0.95, h.X * 0.95), Vector3.new(0, h.Y * 0.72, 0), CFrame.Angles(0, 0, math.pi / 2))
		piece(Enum.PartType.Block, Vector3.new(0.06, h.Y * 0.4, 0.06), Vector3.new(h.X * 0.4, h.Y * 0.8, 0)).Color = Color3.fromRGB(30, 30, 34)
	elseif kind == "kofia" then
		-- 코피아: 스와힐리 해안의 둥글고 납작한 수놓은 모자
		piece(Enum.PartType.Cylinder, Vector3.new(h.Y * 0.5, h.X * 1.02, h.X * 1.02), Vector3.new(0, h.Y * 0.62, 0), CFrame.Angles(0, 0, math.pi / 2))
	elseif kind == "kasa" then
		-- 삿갓: 넓고 납작한 원뿔 (원기둥 세 겹을 쌓아 만든다)
		piece(Enum.PartType.Cylinder, Vector3.new(0.08, h.X * 2.2, h.X * 2.2), Vector3.new(0, h.Y * 0.5, 0), CFrame.Angles(0, 0, math.pi / 2), Enum.Material.Wood)
		piece(Enum.PartType.Cylinder, Vector3.new(0.1, h.X * 1.5, h.X * 1.5), Vector3.new(0, h.Y * 0.62, 0), CFrame.Angles(0, 0, math.pi / 2), Enum.Material.Wood)
		piece(Enum.PartType.Cylinder, Vector3.new(0.12, h.X * 0.8, h.X * 0.8), Vector3.new(0, h.Y * 0.74, 0), CFrame.Angles(0, 0, math.pi / 2), Enum.Material.Wood)
	end
end

-- [Istanbul Studio 51514553320] the single generated turban sat at eye level.
-- Reuse the registered Ottoman source envelope/seam instead of a universal ball fit.
function Pose.ottomanFallbackTurbanEnvelope(headSize)
	local fit = Pose.ResidentHeadwear and Pose.ResidentHeadwear.get("acc_ottoman_turban")
	if not fit or not fit.dimensions then return nil end
	local size = fit.dimensions * Pose.ResidentHeadwear.hatRatio(fit, headSize, fit.dimensions)
	return size, Pose.ResidentHeadwear.offset(fit, headSize, size)
end
function Pose.ottomanFallbackTurban(model)
	if model:GetAttribute("AppearanceCulture") ~= "ottoman" then return nil end
	local hat = model:FindFirstChild("Hat")
	local head = model:FindFirstChild("Head")
	local weld = hat and hat:FindFirstChildOfClass("WeldConstraint")
	if not (hat and hat:IsA("BasePart") and hat:GetAttribute("MareOttomanFallbackTurban") == true
		and head and head:IsA("BasePart") and weld and weld.Enabled and weld.Part0 == head and weld.Part1 == hat) then return nil end
	return hat
end
function Pose.coverOttomanFallbackTurbanHair(model)
	local hat = Pose.ottomanFallbackTurban(model)
	if not hat or hat.Transparency >= 0.95 or hat.LocalTransparencyModifier >= 0.95 then return end
	-- Only generated scalp/temple pieces. The real registered hair, beard and female nape survive.
	-- The existing appearance recovery loop restores the pieces when the cover is gone.
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and (child.Name == "Hair" or child.Name == "HairScalp" or child.Name == "HairScalpSide") then
			child.Transparency = 1
		end
	end
end

-- [R15 머리 표현] 등록 GLB를 우선 사용하고, 미등록/지연 로드 중에는 매끄러운 모발 실루엣으로 빈틈을 채운다.
-- 실물 헤어가 장착되면 Hair 이름의 보조 헤어만 숨기고 HairScalp 두피는 유지한다.
local function addHair(model, kind, color)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart") and kind) then
		return
	end
	local h = head.Size
	local function piece(shape, size, offset)
		local q = Instance.new("Part")
		q.Name = "Hair"
		q.Shape = shape
		q.Size = size
		q.Color = color
		q.Material = Enum.Material.SmoothPlastic
		q.CanCollide, q.CanTouch, q.CanQuery, q.Massless = false, false, false, true
		q.CFrame = head.CFrame * CFrame.new(offset)
		q.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = head, q
		w.Parent = q
		return q
	end
	-- [주민 실제 두피] 등록 헤어가 부분 메시여도 머리가 대머리처럼 드러나지 않게 머리 윗부분은 유지한다.
	-- 기존 Hair 장식은 등록 메시가 로드되면 숨기되, 얇은 모발 베이스는 관절에 계속 붙인다.
	-- [얼굴 보존] 머리 윗부분은 두껍게, 앞뒤 깊이는 얼굴 데칼보다 뒤로 빼서 표정을 가리지 않는다.
	local scalp = piece(Enum.PartType.Ball, Vector3.new(h.X * 1.08, h.Y * 0.65, h.Z * 0.84),
		Vector3.new(0, h.Y * 0.31, h.Z * 0.11))
	scalp.Name = "HairScalp"
	-- The backup scalp ends inside the temples instead of bulging under the brim.
	for _, side in { -1, 1 } do
		local temple = piece(Enum.PartType.Ball, Vector3.new(h.X * 0.14, h.Y * 0.36, h.Z * 0.65),
			Vector3.new(side * h.X * 0.43, h.Y * 0.10, h.Z * 0.09))
		temple.Name = "HairScalpSide"
	end
	-- [머리 실루엣] 실제 미로드 때도 짧은 앞머리·긴 옆머리·쪽머리가 서로 다른 형태로 보인다.
	-- 부품은 정지 후 Weld만 쓰고 매 프레임 갱신하지 않아 모바일에서 비용을 제한한다.
	local variation = tonumber(model:GetAttribute("NpcHairVariant")) or 1
	if kind == "long" then
		for _, side in { -1, 1 } do
			-- [사진 보정] 뒤쪽 머리숱은 원본 헤어가 부분 메시여도 없애지 않는다.
			local rearLock = piece(Enum.PartType.Ball, Vector3.new(h.X * 0.33, h.Y * (if variation % 2 == 0 then 1.25 else 1.02), h.Z * 0.34),
				Vector3.new(side * h.X * 0.37, -h.Y * 0.35, h.Z * 0.35))
			rearLock.Name = "HairBack"
		end
		local nape = piece(Enum.PartType.Ball, Vector3.new(h.X * 0.72, h.Y * 0.92, h.Z * 0.26),
			Vector3.new(0, -h.Y * 0.29, h.Z * 0.48))
		nape.Name = "HairBack"
	elseif kind == "bun" then
		local knot = piece(Enum.PartType.Ball, Vector3.new(h.X * (if variation % 2 == 0 then 0.59 else 0.46),
			h.Y * 0.40, h.Z * 0.49), Vector3.new(0, h.Y * 0.57, h.Z * 0.32))
		knot.Name = "HairBack"
		piece(Enum.PartType.Ball, Vector3.new(h.X * 0.73, h.Y * 0.18, h.Z * 0.23),
			Vector3.new(0, h.Y * 0.27, -h.Z * 0.47))
	elseif kind == "short" then
		piece(Enum.PartType.Ball, Vector3.new(h.X * (if variation % 2 == 0 then 0.78 else 0.56),
			h.Y * 0.19, h.Z * 0.28), Vector3.new(if variation % 2 == 0 then h.X * 0.08 else -h.X * 0.13,
			h.Y * 0.31, -h.Z * 0.46))
		if variation % 3 == 0 then
			piece(Enum.PartType.Ball, Vector3.new(h.X * 0.35, h.Y * 0.22, h.Z * 0.20),
				Vector3.new(h.X * 0.32, h.Y * 0.19, -h.Z * 0.38))
		end
	end
end

-- 치마·앞치마: 허리 아래를 감싸는 통(여성 복식, 요리사 앞치마)
local function addSkirt(model, color, long)
	local lower = model:FindFirstChild("LowerTorso")
	if not (lower and lower:IsA("BasePart")) then
		return
	end
	-- [치마 링 방지] 허리 둘레만 두른 납작한 원판처럼 보이지 않도록 길이를 몸 폭 기준(무릎 부근)으로 잡는다.
	-- 기존 원통 치마를 유지하되 길이만 늘리고 지름은 허리 폭 안쪽으로 줄여 다리를 감싸는 실루엣으로 만든다.
	local len = lower.Size.X * (if long then 0.95 else 0.66)
	local q = Instance.new("Part")
	q.Name = "Skirt"
	q.Shape = Enum.PartType.Cylinder
	q.Size = Vector3.new(len, lower.Size.X * 1.10, lower.Size.X * 1.04)
	q.Color = color
	-- [기존 치맛자락] 별도 새 장식 대신 원형을 유지하고 무광 천 재질로 조정한다.
	q.Material, q.Reflectance = Enum.Material.SmoothPlastic, 0
	q.CanCollide, q.CanTouch, q.CanQuery, q.Massless = false, false, false, true
	q.CFrame = lower.CFrame * CFrame.new(0, -len * 0.43, 0) * CFrame.Angles(0, 0, math.pi / 2)
	q.Parent = model
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = lower, q
	w.Parent = q
end

-- [직업별 실제 복식] 주민 직군만 외형 분류한다. 경제 직업·게임 저장·전투 판정은 원본 그대로다.
local NPC_PROFESSION_LOOK = {
	-- [1차 산업/도시 장인/해양직] 기존 직업 ID만 외형 분류한다. 수익·생산량·저장값 불변.
	farmer = "worker", docker = "worker", herder = "worker", laborer = "worker", construction_worker = "worker",
	royal_stablehand = "worker", royal_gardener = "worker",
	craftsman = "artisan", carpenter = "artisan", smith = "artisan", tailor = "artisan", baker = "artisan",
	shipwright = "artisan", industry_artisan = "artisan",
	fisher = "sailor", sailor = "sailor", boatswain = "sailor",
	guard = "guard", royal_guard = "guard", royal_gate_guard = "guard",
	royal_ceremonial_guard = "guard", royal_light_cavalry = "guard",
	official = "official", clergy = "official", merchant = "official", banker = "official", clerk = "official", teacher = "official",
	royal_scholar = "official", royal_scribe = "official", royal_archivist = "official",
	royal_administrator = "official", royal_court_officer = "official", royal_servant = "official",
	royal_messenger = "official",
}
-- [지역/시대] 서유럽 근세 재단복만 적용하고 비유럽·중세 복식은 그대로 보존한다.
local EUROPEAN_DETAIL_CULTURES = {
	north = true, med = true, brick = true, nordic = true, stone = true,
	iberia = true, italy = true, france = true, britain = true,
	england = true, portugal = true, spain = true, netherlands = true,
}
-- outfit 추가 필드: age("child"|"adult"|"elder"), hair("short"|"bun"|"long"), hairColor, skirt(Color3), skirtLong
local OfficialAdvancedRig = require(script.Parent.OfficialAdvancedRig)
function Pose.createR15(parent, bottomPosition, facing, coat, rng, role, height, outfit)
	-- 주인공과 같은 공식 고급 블록형 신체. 실제 52관절 원본이 준비되지 않으면 기존 신체를 보존한다.
	local shelf = ReplicatedStorage:FindFirstChild("MareAssets")
	local people = shelf and shelf:FindFirstChild("People")
	local block = people and people:FindFirstChild(OfficialAdvancedRig.blockModelName)
	local now = os.clock()
	local templateUsesBlock = r15Template and r15Template:GetAttribute("MareOfficialRigJoints") == 52
		and r15Template:GetAttribute("MareOfficialRigSource") == OfficialAdvancedRig.blockModelName
	local blockId = AssetIds["People/" .. OfficialAdvancedRig.blockModelName]
	local blockCandidate = type(blockId) == "number" and blockId > 0
		and block and block:IsA("Model") and block.Archivable and block:GetAttribute("MareOfficialRigJoints") == 52
	local readyBlockBody
	if blockCandidate and not templateUsesBlock
		and (r15BlockProbe.source ~= block or now >= r15BlockProbe.nextAt) then
		-- Replicated attributes can precede the final body descendants. A failed clone does
		-- not clear the original spawn backoff; recheck this exact source at most once a second.
		r15BlockProbe.source, r15BlockProbe.nextAt = block, now + 1
		local ok, body = pcall(OfficialAdvancedRig.cloneBody, block, CFrame.identity)
		if ok and body then
			readyBlockBody = body
			r15RetryAt = 0
		end
	end
	local blockReady = blockCandidate and (templateUsesBlock or readyBlockBody ~= nil)
	local captain = Players.LocalPlayer and Players.LocalPlayer.Character
	local captainHumanoid = captain and captain:FindFirstChildOfClass("Humanoid")
	local captainReady = captainHumanoid and captainHumanoid.RigType == Enum.HumanoidRigType.R15
		and captain:FindFirstChild("Head") and captain:FindFirstChild("LeftHand")
		and captain:FindFirstChild("RightHand") and captain:FindFirstChild("LeftFoot") and captain:FindFirstChild("RightFoot")
	if not r15Template or readyBlockBody or (now >= r15RetryAt and captainReady and r15TemplateCaptain ~= captain) then
		if now < r15RetryAt then return nil end
		local description = Instance.new("HumanoidDescription")
		local motionIds = {}
		if captainReady then
			-- 주인공 모션 ID는 기존대로 보존하고, 몸체는 공용 공식 원본에서 생성한다.
			local readOk, applied = pcall(captainHumanoid.GetAppliedDescription, captainHumanoid)
			local animate = captain:FindFirstChild("Animate")
			for state, property in { idle = "IdleAnimation", walk = "WalkAnimation", run = "RunAnimation" } do
				local slot = animate and animate:FindFirstChild(state)
				local clip = slot and (if slot:IsA("Animation") then slot else slot:FindFirstChildWhichIsA("Animation", true))
				local id = if clip then clip.AnimationId
					elseif readOk and applied and applied[property] > 0 then "rbxassetid://" .. tostring(applied[property]) else nil
				if id and id ~= "" then motionIds[state] = id end
			end
			if readOk and applied then applied:Destroy() end
		end
		local ok, result = pcall(function()
			if readyBlockBody then return readyBlockBody end
			if blockReady then return OfficialAdvancedRig.cloneBody(block, CFrame.identity) end
			return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		end)
		description:Destroy()
		if not ok or not result then
			warn("[MareEssentia] R15 모델 생성 실패", result)
			r15RetryAt = os.clock() + 8
			return nil
		end
		local humanoid = result:FindFirstChildOfClass("Humanoid")
		local LINKS = {
			{ "Root", "HumanoidRootPart", "LowerTorso" }, { "Waist", "LowerTorso", "UpperTorso" }, { "Neck", "UpperTorso", "Head" },
			{ "LeftShoulder", "UpperTorso", "LeftUpperArm" }, { "LeftElbow", "LeftUpperArm", "LeftLowerArm" }, { "LeftWrist", "LeftLowerArm", "LeftHand" },
			{ "RightShoulder", "UpperTorso", "RightUpperArm" }, { "RightElbow", "RightUpperArm", "RightLowerArm" }, { "RightWrist", "RightLowerArm", "RightHand" },
			{ "LeftHip", "LowerTorso", "LeftUpperLeg" }, { "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" }, { "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
			{ "RightHip", "LowerTorso", "RightUpperLeg" }, { "RightKnee", "RightUpperLeg", "RightLowerLeg" }, { "RightAnkle", "RightLowerLeg", "RightFoot" },
		}
		-- 공식 15개 연결만 센다. 손가락·장비·중복 제약은 기본 관절 누락을 가릴 수 없다.
		local function countJoints()
			local connected, hasNativeConstraints = {}, false
			for _, joint in result:GetDescendants() do
				if joint:IsA("AnimationConstraint") then hasNativeConstraints = true end
				if not (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then continue end
				if not joint.Part0 or not joint.Part1 then continue end
				for _, link in LINKS do
					if joint.Name == link[1] and joint.Part0 == result:FindFirstChild(link[2])
						and joint.Part1 == result:FindFirstChild(link[3]) then
						connected[link[1]] = true
						break
					end
				end
			end
			local n = 0
			for _ in connected do n += 1 end
			return n, connected, hasNativeConstraints
		end
		local joints, connected, hasNativeConstraints = countJoints()
		-- 공식 업그레이드 관절은 원본을 보존한다. 기존 구형 리그의 누락 연결만 기존 방식으로 복구한다.
		if joints < 15 and humanoid and not hasNativeConstraints then
			for _, link in LINKS do
				local p0, p1 = result:FindFirstChild(link[2]), result:FindFirstChild(link[3])
				local a0 = p0 and p0:FindFirstChild(link[1] .. "RigAttachment")
				local a1 = p1 and p1:FindFirstChild(link[1] .. "RigAttachment")
				if p0 and p1 and a0 and a1 and not connected[link[1]] and not p1:FindFirstChild(link[1]) then
					local m = Instance.new("Motor6D")
					m.Name = link[1]
					m.Part0, m.Part1 = p0, p1
					m.C0, m.C1 = a0.CFrame, a1.CFrame
					m.Parent = p1
				end
			end
			joints = countJoints()
		end
		-- 기본 아바타의 새 관절도 실제 공식 매핑이 제공되는 경우 동일하게 검증한다.
		local bodyRig = result:FindFirstChildWhichIsA("HumanoidRigDescription", true)
		local mappedStandard = 0
		if bodyRig then
			for _, name in bodyRig:GetR15JointNames() do
				local joint = bodyRig:GetJointFromName(name)
				if joint and joint:IsDescendantOf(result) then mappedStandard += 1 end
			end
		end
		if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 or (joints < 12 and mappedStandard ~= 15) or not result:FindFirstChild("HumanoidRootPart") then
			warn("[MareEssentia] 불완전한 R15 리그", joints)
			result:Destroy()
			r15RetryAt = os.clock() + 8
			return nil
		end
		result:SetAttribute("NpcCaptainRigSource", if blockReady then "mare_advanced_block" else "mare_classic")
		for state, id in motionIds do result:SetAttribute("NpcCaptainAnimation_" .. state, id) end
		if r15Template then r15Template:Destroy() end
		r15Template = result
		r15TemplateCaptain = if captainReady then captain else nil
		r15RetryAt = if captainReady then 0 else os.clock() + 8
	end

	local model = r15Template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then model:Destroy(); return nil end
	-- 주인공의 실제 손·발 메시만 복사한다. 기존 주민 크기와 손목·발목 관절은 그대로 쓴다.
	-- Preserve the previous rigid-hand/foot fitting without copying a sample limb.
	if captainReady and model:GetAttribute("MareOfficialRigJoints") ~= 52 and captain:GetAttribute("MareOfficialRigJoints") ~= 52 then
		local copied = 0
		for _, name in { "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
			local source = captain:FindFirstChild(name)
			local target = model:FindFirstChild(name)
			if source and source:IsA("MeshPart") and source.MeshId ~= ""
				and target and target:IsA("MeshPart") and target.Transparency < 0.95
				and not source:FindFirstChildWhichIsA("Bone", true) then
				local originalSize = target.Size
				local originalTexture = target.TextureContent
				local applied = pcall(target.ApplyMesh, target, source)
				if applied then
					target.Size = originalSize
					target.TextureContent = originalTexture
					copied += 1
				end
			end
		end
		model:SetAttribute("NpcCaptainLimbMeshCount", copied)
	end
	local skins = { Color3.fromRGB(242, 205, 170), Color3.fromRGB(214, 165, 125), Color3.fromRGB(176, 125, 90), Color3.fromRGB(128, 88, 62) }
	local skin = skins[rng:NextInteger(1, #skins)]
	local trousers = (outfit and outfit.trousers) or Color3.fromRGB(rng:NextInteger(70, 120), rng:NextInteger(62, 105), rng:NextInteger(55, 95))
	local coats = {
		Knight = Color3.fromRGB(110, 120, 142), Barbarian = Color3.fromRGB(128, 88, 62),
		Mage = Color3.fromRGB(102, 80, 144), Rogue = Color3.fromRGB(92, 108, 78),
		Rogue_Hooded = Color3.fromRGB(80, 90, 106),
	}
	local jacket = coat or coats[role] or Color3.fromRGB(140, 108, 80)
	-- [직업별 대비색] 실물 원본을 유지하고 장식에만 쓰는 표시 색상.
	local accentTint = if outfit and (outfit.profession == "guard" or string.find(outfit.profession or "", "royal_guard", 1, true)) then Color3.fromRGB(185, 147, 63)
		elseif outfit and (outfit.profession == "sailor" or outfit.profession == "fisher" or outfit.profession == "boatswain") then Color3.fromRGB(80, 126, 154)
		elseif outfit and (outfit.profession == "merchant" or outfit.profession == "banker" or outfit.profession == "official") then Color3.fromRGB(158, 91, 78)
		else jacket:Lerp(Color3.fromRGB(211, 174, 117), 0.26)
	model:SetAttribute("NpcAccentTint", accentTint)
	-- [주민 복식 재질] 실물 모델 로드 전에도 기본 R15 옷과 피부를 서로 다른 재질로 구분한다.
	local citizenCloth = outfit and (outfit.gender == "female" or outfit.gender == "male")
	-- [동아시아 주민 기본복] 직업용 기사/도적 리그의 금속 갑옷과 장갑이
	-- 미등록 지역 복장을 대신하지 않도록 기본 천옷의 재질과 맨손을 유지한다.
	local resident = citizenCloth and not outfit.companion
	local eastCitizen = resident
		and (outfit.culture == "korea" or outfit.culture == "china" or outfit.culture == "japan")
	-- 생활복과 전투용 리그의 직업을 분리한다.
	local civilianCloth = resident and NPC_PROFESSION_LOOK[outfit.profession] ~= "guard"
	-- [개인 복식 팔레트] 문화권에서 결정된 옷색·바지색을 이미 있는 실물 재단복에 전달한다.
	-- NPC 표시 전용 속성이며 경제·저장·전투 능력치는 바꾸지 않는다.
	if outfit and (outfit.gender == "female" or outfit.gender == "male") then
		model:SetAttribute("NpcClothTint", jacket)
		model:SetAttribute("NpcTrouserTint", trousers)
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = descendant == root
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.Massless = descendant ~= root
			local n = descendant.Name
			if descendant == root then
				descendant.Transparency = 1
			elseif n == "Head" then
				descendant.Color = skin
				if resident then
					descendant.Transparency, descendant.LocalTransparencyModifier = 0, 0
				end
				descendant.Material = Enum.Material.SmoothPlastic
			elseif string.find(n, "Hand") then
				-- 손: 기사·도적은 가죽 장갑, 나머지는 맨손
				local gloved = not eastCitizen and not civilianCloth and (role == "Knight" or role == "Rogue" or role == "Rogue_Hooded")
				descendant.Color = if gloved then trousers:Lerp(Color3.new(0, 0, 0), 0.25) else skin
				descendant.Material = if gloved then Enum.Material.Leather else Enum.Material.SmoothPlastic
			elseif string.find(n, "Arm") then
				if eastCitizen or civilianCloth then
					descendant.Color = if resident and n:find("LowerArm") then jacket:Lerp(accentTint, 0.34) else jacket
					descendant.Material = Enum.Material.SmoothPlastic
				elseif role == "Knight" then
					descendant.Color = jacket
					descendant.Material = Enum.Material.Metal
				elseif role == "Barbarian" then
					descendant.Color = skin
					descendant.Material = Enum.Material.SmoothPlastic
				else
					descendant.Color = jacket
					descendant.Material = Enum.Material.SmoothPlastic
				end
			elseif string.find(n, "Foot") then
				descendant.Color = if citizenCloth then trousers:Lerp(Color3.fromRGB(49, 34, 27), 0.72)
					else trousers:Lerp(Color3.new(0, 0, 0), 0.4)
				descendant.Material = if role == "Knight" and not citizenCloth and not eastCitizen then Enum.Material.Metal else Enum.Material.Leather
			elseif string.find(n, "Leg") then
				descendant.Color = trousers
				descendant.Material = if role == "Knight" and not eastCitizen and not civilianCloth then Enum.Material.Metal else Enum.Material.SmoothPlastic
			elseif string.find(n, "Torso") then
				-- 윗몸은 겉옷 색, 아랫몸은 조금 어둡게 (허리띠 느낌)
				descendant.Color = if resident and n == "LowerTorso" then trousers:Lerp(Color3.fromRGB(70, 41, 24), 0.68)
					elseif n == "LowerTorso" then jacket:Lerp(Color3.new(0, 0, 0), 0.22) else jacket
				descendant.Material = if resident and n == "LowerTorso" then Enum.Material.Leather elseif eastCitizen or civilianCloth then Enum.Material.SmoothPlastic elseif role == "Knight" then Enum.Material.Metal elseif role == "Barbarian" then Enum.Material.Leather else Enum.Material.SmoothPlastic
			end
		end
	end
	-- 어린이: 머리를 크게 하고 목 관절을 올려 머리가 몸에 파묻히지 않게 한다 (모자·머리카락보다 먼저)
	if outfit and outfit.age == "child" then
		pcall(function()
			local head = model:FindFirstChild("Head")
			local neck = model:FindFirstChild("Neck", true)
			if head and head:IsA("BasePart") and neck and (neck:IsA("Motor6D") or neck:IsA("AnimationConstraint")) then
				local delta = head.Size.Y * 0.3
				head.Size = head.Size * 1.3
				neck.C1 = neck.C1 * CFrame.new(0, -delta / 2, 0)
			end
		end)
	end
	if outfit and outfit.age then
		model:SetAttribute("Age", outfit.age)
	end
	-- [인물별 머리 변형] 기존 마을 좌표/성격으로 결정하므로 난수 호출 및 배치·경제 시드는 유지한다.
	-- 1~8 변형은 저장하지 않는 R15 외형 속성이다. 재호출·자산 지연 로드 뒤에도 같은 모델을 선택한다.
	if outfit and outfit.hair then
		local coordinate = if typeof(bottomPosition) == "Vector3" then math.abs(math.floor(bottomPosition.X * 13 + bottomPosition.Z * 19)) else 0
		-- [개인 식별 해시] 직업/항구/이름 기반 ID를 받았으면 좌표만이 아닌 해당 주민의 고정 변형을 우선한다.
		local identity = outfit.identity
		if type(identity) == "string" and #identity > 0 then
			coordinate = 17
			for i = 1, #identity do coordinate = (coordinate * 33 + string.byte(identity, i)) % 2147483647 end
		end
		local variant = (coordinate + (tonumber(outfit.persona) or 1) * 3) % 8 + 1
		model:SetAttribute("NpcHairVariant", variant)
	end
	-- [시대·문화·직업] 비주얼 메타데이터는 게임 세이브·경제·판정에 기록하지 않는다.
	if outfit then
		if type(outfit.year) == "number" then model:SetAttribute("AppearanceYear", outfit.year) end
		if type(outfit.culture) == "string" then model:SetAttribute("AppearanceCulture", outfit.culture) end
		if type(outfit.portId) == "string" then model:SetAttribute("AppearancePortId", outfit.portId) end
		if typeof(outfit.nationCloth) == "Color3" then model:SetAttribute("NpcNationCloth", outfit.nationCloth) end
		if type(outfit.nationAttire) == "string" then model:SetAttribute("NpcNationAttire", outfit.nationAttire) end
		if outfit.suppressHeadwear == true then model:SetAttribute("NpcSuppressHeadwear", true) end
		if type(outfit.profession) == "string" then model:SetAttribute("AppearanceProfession", outfit.profession) end
		-- Scheduled subjob is available before the first outfit mount, not only after villager() returns.
		if type(outfit.residentSubjobId) == "string" then model:SetAttribute("ResidentSubjobId", outfit.residentSubjobId) end
		if outfit.weatherLayer == "outer_coat" then model:SetAttribute("NpcWeatherLayer", "outer_coat") end
		if outfit.gender == "female" or outfit.gender == "male" then model:SetAttribute("AppearanceGender", outfit.gender) end
		-- [머리 종류 확장] 해당 시대·문화권의 일부 선원은 묶은 머리, 주민은 짧은 머리도 선택한다.
		-- 새 저장/랜덤 시드 없이 기존 원본 헤어 ID와 직업 프로필에서 고른다.
		local variant = tonumber(model:GetAttribute("NpcHairVariant")) or 1
		if EUROPEAN_DETAIL_CULTURES[outfit.culture] then
			if outfit.gender == "female" and variant == 8 and outfit.hair == "long" and not outfit.hat then
				outfit.hair = "short"
			elseif outfit.gender == "male" and variant == 7 and outfit.hair == "short"
				and (outfit.profession == "sailor" or outfit.profession == "boatswain") then
				outfit.hair = "long"
			end
		end
		-- [실물 머리 맞춤] 기존 머리/연령 선택을 다시 뽑지 않고 3D 머리 메시와 같은 값으로 묶는다.
		if outfit.hair == "short" or outfit.hair == "bun" or outfit.hair == "long" then
			model:SetAttribute("NpcHairStyle", outfit.hair)
		end
		if (outfit.hair == "short" or outfit.hair == "bun" or outfit.hair == "long") and typeof(outfit.hairColor) ~= "Color3" then
			-- [머리색] 실제 설정이 없는 인물만 기존 난수를 이용해 자연색·노년 회백색을 적용한다.
			local hairPalette = { Color3.fromRGB(33, 28, 27), Color3.fromRGB(65, 44, 32),
				Color3.fromRGB(110, 76, 44), Color3.fromRGB(164, 115, 63),
				Color3.fromRGB(199, 166, 101), Color3.fromRGB(102, 49, 36) }
			-- [문화권 머리색] 유럽 문화권만 금발·적갈색까지, 그 외(동아시아·이슬람·아프리카·인도·열대)는 검은~짙은 갈색.
			-- 난수 소비 횟수는 그대로(한 번) 유지해 다른 외형 선택을 흔들지 않는다.
			local darkPalette = { Color3.fromRGB(22, 19, 19), Color3.fromRGB(33, 28, 27), Color3.fromRGB(45, 34, 29),
				Color3.fromRGB(28, 24, 24), Color3.fromRGB(52, 38, 30), Color3.fromRGB(38, 30, 27) }
			local palette = if EUROPEAN_DETAIL_CULTURES[outfit.culture] then hairPalette else darkPalette
			outfit.hairColor = if outfit.age == "elder" then Color3.fromRGB(179, 174, 163)
				else palette[rng:NextInteger(1, #palette)]
		end
		-- [머리색 다양성] 항구에서 받은 원래 색과 문화권은 보존하고 자연스러운 금발·적갈색·갈색 차이만 보완한다.
		-- 노년 회백색과 비유럽 지역의 원래 팔레트는 변경하지 않는다.
		if outfit.age ~= "elder" and EUROPEAN_DETAIL_CULTURES[outfit.culture]
			and typeof(outfit.hairColor) == "Color3" and variant >= 4 then
			local regionalHairDyes = { Color3.fromRGB(58, 39, 30), Color3.fromRGB(131, 74, 47),
				Color3.fromRGB(185, 145, 87), Color3.fromRGB(92, 52, 39),
				Color3.fromRGB(208, 173, 116) }
			outfit.hairColor = outfit.hairColor:Lerp(regionalHairDyes[(variant - 4) % #regionalHairDyes + 1], 0.53)
		end
		if typeof(outfit.hairColor) == "Color3" then model:SetAttribute("NpcHairTint", outfit.hairColor) end
		-- [직업 모자] 해당 연도·문화권에서 허용된 기본 cap만 모양을 바꾼다.
		if outfit.hat == "cap" and EUROPEAN_DETAIL_CULTURES[outfit.culture] then
			if outfit.profession == "sailor" or outfit.profession == "boatswain" or outfit.profession == "fisher" then
				outfit.hat = "sailorcap"
			elseif outfit.profession == "tailor" or outfit.profession == "baker" then
				outfit.hat = "bonnet"
			elseif outfit.profession == "merchant" or outfit.profession == "official" or outfit.profession == "banker" then
				outfit.hat = if (outfit.year or 1700) >= 1780 then "bicorne" elseif (outfit.year or 1700) >= 1680 then "tricorn" else "beret"
			elseif outfit.profession == "craftsman" or outfit.profession == "carpenter" then
				outfit.hat = "beret"
			end
		end
	end
	if outfit and outfit.hair then
		pcall(addHair, model, outfit.hair, outfit.hairColor or Color3.fromRGB(60, 42, 30))
	end
	-- 주민은 원통형 대용 치마 대신 기존 R15 하의와 등록 전신복을 보존한다.
	if outfit and outfit.skirt and not resident then
		pcall(addSkirt, model, outfit.skirt, outfit.skirtLong)
	end
	if outfit and outfit.hat then
		local eastAsia = not outfit.companion and (outfit.culture == "korea" or outfit.culture == "china" or outfit.culture == "japan")
		if not eastAsia or outfit.hat == "kasa" then
			pcall(addHat, model, outfit.hat, outfit.hatColor or jacket)
		end
	end
	-- 어린이는 머리가 크고 키가 작다, 노인은 조금 작다
	if outfit and outfit.age == "child" then
		height = (height or 5.8) * 0.62
	elseif outfit and outfit.age == "elder" then
		height = (height or 5.8) * 0.95
	end
	local headPart = model:FindFirstChild("Head")
	if headPart and headPart:IsA("BasePart") and not parent:IsA("WorldModel") then
		if citizenCloth and not outfit.companion then headPart:SetAttribute("MareResidentFaceLayer", true) end
		local faceOk = pcall(drawFace, headPart, citizenCloth and headPart:FindFirstChildWhichIsA("FaceControls", true) ~= nil)
		if not faceOk then
			-- 실패한 얼굴을 정상 표현으로 기록하지 않는다. 기존 모델·관절·저장은 보존한다.
			headPart:SetAttribute("NpcFaceMode", "face_repair_required")
		end
	end
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model.Name = "R15NPC"
	-- [공통 R15 외형] 직업·나이에 따라 실루엣과 몸짓을 부여한다. 게임 수치·저장은 변경하지 않는다.
	local physique = if outfit and type(outfit.bodyType) == "string" then outfit.bodyType
		elseif outfit and outfit.age == "elder" then "elder"
		elseif outfit and outfit.gender == "female" then "slim"
		elseif role == "Barbarian" then "heavy" elseif role == "Rogue" or role == "Rogue_Hooded" then "slim"
		elseif role == "Knight" then "athletic" else "average"
	local style = if outfit and type(outfit.motionStyle) == "string" then outfit.motionStyle
		elseif outfit and outfit.age == "elder" then "elder"
		elseif role == "Knight" then "disciplined" elseif role == "Barbarian" then "heavy"
		elseif role == "Mage" then "scholar" elseif role == "Rogue" or role == "Rogue_Hooded" then "nimble" else "civilian"
	local personality = if outfit and type(outfit.persona) == "number" then math.clamp(math.floor(outfit.persona), 1, 3) else rng:NextInteger(1, 3)
	model:SetAttribute("AppearancePhysique", physique)
	model:SetAttribute("MotionStyle", style)
	model:SetAttribute("MotionPersonality", personality)
	model.Parent = parent
	-- [비주얼 래더] 승인된 2단계 안에서 R15 체형만 바꿔 복제 인간 느낌을 줄인다.
	if ladderNpcTier >= 2 and humanoid.AutomaticScalingEnabled ~= false then
		local function vary(name, lo, hi)
			local value = humanoid:FindFirstChild(name)
			if value and value:IsA("NumberValue") then value.Value = lo + rng:NextNumber() * (hi - lo) end
		end
		if physique == "heavy" then
			vary("BodyWidthScale", 1.08, 1.17); vary("BodyDepthScale", 1.05, 1.13); vary("HeadScale", 0.96, 1.02)
		elseif physique == "slim" then
			vary("BodyWidthScale", 0.85, 0.94); vary("BodyDepthScale", 0.88, 0.98); vary("HeadScale", 0.98, 1.08)
		elseif physique == "athletic" then
			vary("BodyWidthScale", 1.01, 1.10); vary("BodyDepthScale", 0.98, 1.07); vary("HeadScale", 0.95, 1.04)
		elseif physique == "elder" then
			vary("BodyWidthScale", 0.91, 1.02); vary("BodyDepthScale", 0.93, 1.04); vary("HeadScale", 1.01, 1.1)
		else
			vary("BodyWidthScale", 0.94, 1.08); vary("BodyDepthScale", 0.94, 1.07); vary("HeadScale", 0.97, 1.07)
		end
	end
	local currentHeight = model:GetExtentsSize().Y
	if currentHeight < 0.01 then model:Destroy(); return nil end
	model:ScaleTo((height or 5.8) / currentHeight)
	local bounds, size = model:GetBoundingBox()
	local bottom = bounds.Position - Vector3.new(0, size.Y / 2, 0)
	-- [주민·동료 발바닥 접지] 머리/모자/루트 외곽 상자 대신 실제 R15 두 발의
	-- 지면 접촉 높이를 쓴다. 지면에 파묻히거나 공중에 뜨는 초기 오프셋을 같이 없앤다.
	-- 기존 키·신장·장비·부품 구성은 그대로 두고 최초 배치 Y만 교정한다.
	if not parent:IsA("WorldModel") or (outfit and outfit.companion) then
		local leftFoot = model:FindFirstChild("LeftFoot")
		local rightFoot = model:FindFirstChild("RightFoot")
		if leftFoot and rightFoot and leftFoot:IsA("BasePart") and rightFoot:IsA("BasePart") then
			bottom = Vector3.new(bottom.X,
				math.min(leftFoot.Position.Y - leftFoot.Size.Y * 0.5, rightFoot.Position.Y - rightFoot.Size.Y * 0.5), bottom.Z)
		end
	end
	model:PivotTo(CFrame.new(bottomPosition - bottom) * model:GetPivot())
	local placed = model:GetPivot()
	model:PivotTo(CFrame.new(placed.Position) * CFrame.Angles(0, facing or 0, 0))
	-- [R15 머리 전후 검사] 표준 Head/UpperTorso 실제 전방(-Z) 벡터로 뒤집힌 목 연결만 판별한다.
	-- Motor6D.C1/AnimationConstraint.Attachment는 변경하지 않고 기존 목 Transform에 한 번 보정한다.
	local faceHead, faceTorso = model:FindFirstChild("Head"), model:FindFirstChild("UpperTorso")
	local visibleResidentFace = faceHead and faceHead:GetAttribute("MareResidentFaceLayer") == true
		and faceHead:GetAttribute("NpcFaceMode") ~= "native_dynamic"
	if not visibleResidentFace then
		model:SetAttribute("NpcFaceReversed", faceHead ~= nil and faceTorso ~= nil
			and faceHead.CFrame.LookVector:Dot(faceTorso.CFrame.LookVector) < -0.35)
	end
	model:SetAttribute("RigType", "R15")
	rigMotors[model] = {
		leftArm = model:FindFirstChild("LeftShoulder", true),
		rightArm = model:FindFirstChild("RightShoulder", true),
		leftLeg = model:FindFirstChild("LeftHip", true),
		rightLeg = model:FindFirstChild("RightHip", true),
		leftKnee = model:FindFirstChild("LeftKnee", true),
		rightKnee = model:FindFirstChild("RightKnee", true),
		leftAnkle = model:FindFirstChild("LeftAnkle", true),
		rightAnkle = model:FindFirstChild("RightAnkle", true),
		leftElbow = model:FindFirstChild("LeftElbow", true),
		rightElbow = model:FindFirstChild("RightElbow", true),
		leftWrist = model:FindFirstChild("LeftWrist", true),
		rightWrist = model:FindFirstChild("RightWrist", true),
		waist = model:FindFirstChild("Waist", true),
		neck = model:FindFirstChild("Neck", true),
		root = model:FindFirstChild("Root", true),
	}
	-- 주인공 FieldMotion과 동일하게 실제 연결된 관절만 읽고 새 아바타의 AnimationConstraint를 우선한다.
	local channels = rigMotors[model]
	local jointKeys = { Root = "root", Waist = "waist", Neck = "neck", LeftShoulder = "leftArm", RightShoulder = "rightArm",
		LeftElbow = "leftElbow", RightElbow = "rightElbow", LeftWrist = "leftWrist", RightWrist = "rightWrist",
		LeftHip = "leftLeg", RightHip = "rightLeg", LeftKnee = "leftKnee", RightKnee = "rightKnee",
		LeftAnkle = "leftAnkle", RightAnkle = "rightAnkle" }
	table.clear(channels)
	for _, joint in model:GetDescendants() do
		local key = jointKeys[joint.Name]
		if key and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint"))
			and joint.Part0 ~= nil and joint.Part1 ~= nil
			and (not channels[key] or joint:IsA("AnimationConstraint")) then
			channels[key] = joint
		end
	end
	local mappedRig = model:FindFirstChildWhichIsA("HumanoidRigDescription", true)
	if mappedRig then
		for name, key in jointKeys do
			local joint = mappedRig:GetJointFromName(name)
			if joint and joint:IsDescendantOf(model) and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
				channels[key] = joint
			end
		end
	end
	-- A just-parented R15 rig has not necessarily settled. Use actual neutral Neck attachment
	-- frames, not the current pose, and map a needed yaw into the native joint's own basis.
	if visibleResidentFace then
		local neck = channels.neck
		local correction = nil
		if neck and faceTorso and neck.Part0 == faceTorso and neck.Part1 == faceHead then
			local a0, a1
			if neck:IsA("Motor6D") then
				a0, a1 = neck.C0, neck.C1
			elseif neck.Attachment0 and neck.Attachment1 then
				a0, a1 = neck.Attachment0.CFrame, neck.Attachment1.CFrame
			end
			if a0 and a1 then
				correction = Pose.ResidentHeadwear.neckRestCorrection(a0, a1, CFrame.Angles(0, math.pi, 0))
			end
		end
		model:SetAttribute("NpcFaceReversed", correction ~= nil)
		model:SetAttribute("NpcFaceRestCorrection", correction)
		if correction and neck then neck.Transform = correction end
	end
	local channelCount = 0
	for _ in channels do channelCount += 1 end
	model:SetAttribute("NpcJointChannels", channelCount)
	model:SetAttribute("NpcJointReady", channelCount == 15)
	-- [52관절 실측] 공식 매핑에서 서로 다른 실제 관절만 센다. 복수 MeshPart의 매핑도 합친다.
	local mapped, used = {}, {}
	local function validJoint(joint)
		return joint and joint:IsDescendantOf(model)
			and ((joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) and joint.Part0 ~= nil and joint.Part1 ~= nil
				or joint:IsA("Bone") and joint.Parent ~= nil)
	end
	local extraBodyJoints, mappedBodyJoints = 0, 0
	for _, rig in model:GetDescendants() do
		if rig:IsA("HumanoidRigDescription") then
			for _, name in rig:GetJointNames() do
				local joint = rig:GetJointFromName(name)
				if validJoint(joint) and not mapped[name] and not used[joint] then
					mapped[name], used[joint] = joint, true
					mappedBodyJoints += 1
				end
			end
		end
	end
	for _, name in { "Spine", "Chest", "HeadBase", "LeftClavicle", "RightClavicle", "LeftToeBase", "RightToeBase" } do
		if mapped[name] then extraBodyJoints += 1 end
	end
	model:SetAttribute("NpcExtraBodyJointCount", extraBodyJoints)
	model:SetAttribute("NpcMappedBodyJointCount", mappedBodyJoints)
	local hands, fingerCount, fingerJoints = {}, 0, 0
	local nativeSolverCount, missingNativeMetadata = 0, 0
	local seenSides = {}
	for _, rig in model:GetDescendants() do
		if rig:IsA("DigitsRigDescription") and rig.Side ~= Enum.DigitsRigDescriptionSide.None and not seenSides[rig.Side] then
			local complete = {}
			for index, digit in digitNames do
				local count = 0
				for segment = 1, 3 do
					local joint = rig[digit .. segment]
					if validJoint(joint) and not used[joint] then
						used[joint] = true
						count += 1
					end
				end
				fingerJoints += count
				if count == 3 then
					fingerCount += 1
					-- A call may return successfully while the engine logs "missing some data".
					-- Decide once at actual rig mapping, not on every PreSimulation frame.
					if usableNativeDigit(rig, digit) then
						complete[index] = true
						nativeSolverCount += 1
					else
						missingNativeMetadata += 1
					end
				end
			end
			seenSides[rig.Side] = true
			table.insert(hands, { rig = rig, complete = complete })
		end
	end
	model:SetAttribute("NpcMappedJointCount", mappedBodyJoints + fingerJoints)
	model:SetAttribute("NpcAdvanced52Ready", mappedBodyJoints == 22 and extraBodyJoints == 7 and fingerJoints == 30 and fingerCount == 10)
	local face = if faceHead and faceHead:GetAttribute("NpcFaceMode") == "native_dynamic"
		then faceHead:FindFirstChildWhichIsA("FaceControls", true) else nil
	model:SetAttribute("NpcFingerJointCount", fingerJoints)
	model:SetAttribute("NpcArticulatedFingerCount", fingerCount)
	model:SetAttribute("NpcFingerRigReady", fingerCount == 10)
	-- Mapping/52-joint readiness is distinct from the optional native finger solver.
	model:SetAttribute("NpcFingerNativeSolverCount", nativeSolverCount)
	model:SetAttribute("NpcFingerNativeSolverReady", nativeSolverCount == 10)
	model:SetAttribute("NpcFingerNativeMetadataMissingCount", missingNativeMetadata)
	model:SetAttribute("NpcDynamicFaceReady", face ~= nil)
	if nativeSolverCount > 0 or face then
		articulation[model] = { hands = hands, face = face, phase = personality * 1.3 }
	else
		articulation[model] = nil
	end
	-- [실제 R15 관절 보정] 몸의 전방(-Z)과 실제 어깨/골반/무릎의 부착 축을 비교해
	-- 주민마다 회전 방향을 한 번만 결정한다. 기존 C0/C1/Attachment는 수정하지 않는다.
	-- 양팔과 양다리는 서로 거울 축일 수 있으므로 고정 부호 보정보다 실제 축을 우선한다.
	for _, key in { "leftArm", "rightArm", "leftElbow", "rightElbow",
		"leftLeg", "rightLeg", "leftKnee", "rightKnee" } do
		local joint = rigMotors[model][key]
		if joint then
			local ok, axisScore = pcall(function()
				local part0, part1, c0, c1
				if joint:IsA("Motor6D") then
					part0, part1, c0, c1 = joint.Part0, joint.Part1, joint.C0, joint.C1
				elseif joint:IsA("AnimationConstraint") then
					local a0, a1 = joint.Attachment0, joint.Attachment1
					if not a0 or not a1 then return 0 end
					part0, part1, c0, c1 = a0.Parent, a1.Parent, a0.CFrame, a1.CFrame
				end
				if not part0 or not part1 or not part0:IsA("BasePart") or not part1:IsA("BasePart") then return 0 end
				local torso = model:FindFirstChild("UpperTorso")
				local forward = if torso then torso.CFrame.LookVector else part0.CFrame.LookVector
				local origin = part0.CFrame * c0
				local limbDown = Vector3.new(0, -1, 0)
				local plus = origin * CFrame.Angles(0.32, 0, 0) * c1:Inverse()
				local minus = origin * CFrame.Angles(-0.32, 0, 0) * c1:Inverse()
				return (plus:VectorToWorldSpace(limbDown) - minus:VectorToWorldSpace(limbDown)):Dot(forward)
			end)
			if ok and type(axisScore) == "number" and math.abs(axisScore) > 0.04 then
				-- 팔꿈치는 음의 X 동작을 가슴 앞으로 접고, 무릎은 음의 X를 뒤로 접는다.
				local sign = if axisScore > 0 then 1 else -1
				if key == "leftElbow" or key == "rightElbow" then sign = -sign end
				joint:SetAttribute("NpcPitchSign", sign)
			end
		end
	end
	-- [주민·동료 3D 복식] 원본 R15 15관절과 스케일을 보존한 채 승인된 People 메시를 장착한다.
	-- 외형 전용 속성만 사용한다. 미로드 시 항구 자산 인입 이벤트에서 원래 장착 함수를 재호출한다.
	if outfit and (outfit.gender == "female" or outfit.gender == "male") then
		local look = if outfit.companion then "companion" else "citizen"
		if outfit.companion then
			if outfit.profession == "성직자" or outfit.profession == "수녀" or outfit.profession == "승려"
				or outfit.profession == "비구니" or outfit.profession == "순례자" then
				look = "companion_clergy"
			end
		else
			-- [항구 성직자] 직업 수치는 그대로 두고 기존 동료 성직 복식 메시만 공유한다.
			if outfit.profession == "clergy" then
				-- 지역 성직자는 기존 official 직업 외형과 지역 복식 선택 경로를 사용한다.
				if eastCitizen then
					look = "citizen_" .. NPC_PROFESSION_LOOK.clergy
				else
					look = "companion_clergy"
				end
			else
				-- 공사 연출 역할은 기존 35개 경제 직업 및 장비 표에 추가하지 않는다.
				local jobLook = NPC_PROFESSION_LOOK[outfit.profession]
				if outfit.portId == "veracruz" then
					if outfit.profession == "construction_foreman" or outfit.profession == "construction_carpenter" then
						jobLook = NPC_PROFESSION_LOOK.carpenter
					elseif outfit.profession == "construction_mason" or outfit.profession == "construction_porter" then
						jobLook = NPC_PROFESSION_LOOK.construction_worker
					end
				end
				if jobLook then look = "citizen_" .. jobLook end
			end
		end
		model:SetAttribute("NpcAssetProfile", look .. "_" .. outfit.gender)
		Pose.applyRegisteredMobOutfit(model)
	end
	return model
end


-- [R15 몹 실물 외형] 기존 승인된 People 조각만 표준 R15 몸통·머리·어깨에 붙인다.
-- 통짜 스킨을 정적 몸체로 덮지 않는다. 모터 15관절·피격·공격·저장·속도는 그대로 유지한다.
-- 이름 / 대상 R15 부위 / 가로·세로·두께 / 높이 오프셋. 기존 AssetIds와 MareAssets를 재사용한다.
local MOB_OUTFIT_PARTS = {
	-- [지상 두목 실물 복식] 기존 승인 원본의 역할별 재단·머리·장식 슬롯. 최대 5개, 기존 용접 경로 사용.
	boss_pirate = {
		{ "male_peasant_body", "UpperTorso", 1.21, 1.55, 1.26, -0.1 },
		{ "hair_beard", "Head", 0.76, 0.58, 0.74, -0.29, 0, -0.42 },
		{ "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
		{ "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 },
		{ "outfit_sash", "LowerTorso", 1.2, 1.16, 1.22, 0.02 },
	},
	boss_bandit = {
		{ "male_ranger_body", "UpperTorso", 1.16, 1.5, 1.22, -0.1 },
		{ "male_ranger_head_hood", "Head", 1.23, 1.31, 1.21, 0.16 },
		{ "outfit_belt", "LowerTorso", 1.04, 0.38, 1.04, 0.02 },
		{ "cc0_pouch", "LowerTorso", 0.47, 0.46, 0.45, -0.32, 0.47, -0.28 },
	},
	boss_hunter = {
		{ "male_ranger_body", "UpperTorso", 1.16, 1.5, 1.22, -0.1 },
		{ "hair_sailor_ponytail", "Head", 1.15, 1.45, 1.18, 0.13 },
		{ "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
		{ "cc0_satchel", "LowerTorso", 0.49, 0.52, 0.51, -0.34, 0.46, -0.22 },
	},
	boss_warden = {
		{ "male_ranger_body", "UpperTorso", 1.22, 1.56, 1.27, -0.1 },
		{ "female_ranger_acc_pauldrons", "UpperTorso", 1.52, 1.1, 1.48, 0.3 },
		{ "hair_court_curls", "Head", 1.15, 1.23, 1.18, 0.13 },
		{ "outfit_guard", "UpperTorso", 1.22, 1.51, 1.22, 0 },
		{ "outfit_belt", "LowerTorso", 1.04, 0.38, 1.04, 0.02 },
	},
	boss_looter = {
		{ "male_ranger_body", "UpperTorso", 1.22, 1.56, 1.27, -0.1 },
		{ "male_ranger_acc_pauldron", "RightUpperArm", 1.35, 1.15, 1.36, 0.3 },
		{ "hair_simpleparted", "Head", 1.15, 1.23, 1.18, 0.13 },
		{ "cc0_satchel", "LowerTorso", 0.49, 0.52, 0.51, -0.34, 0.46, -0.22 },
	},
	boss_caravan = {
		{ "male_peasant_body", "UpperTorso", 1.21, 1.55, 1.26, -0.1 },
		{ "male_ranger_head_hood", "Head", 1.23, 1.31, 1.21, 0.16 },
		{ "outfit_sash", "LowerTorso", 1.2, 1.16, 1.22, 0.02 },
		{ "hair_beard", "Head", 0.76, 0.58, 0.74, -0.29, 0, -0.42 },
	},
	boss_mine = {
		{ "male_peasant_body", "UpperTorso", 1.23, 1.57, 1.27, -0.1 },
		{ "hair_buzzed", "Head", 1.14, 1.22, 1.17, 0.12 },
		{ "hair_beard", "Head", 0.76, 0.58, 0.74, -0.29, 0, -0.42 },
		{ "outfit_apron", "UpperTorso", 1.18, 1.49, 1.22, -0.04 },
		{ "cc0_pouch", "LowerTorso", 0.47, 0.46, 0.45, -0.32, 0.47, -0.28 },
	},
	boss_mountain = {
		{ "male_ranger_body", "UpperTorso", 1.27, 1.61, 1.32, -0.12 },
		{ "male_ranger_acc_pauldron", "RightUpperArm", 1.35, 1.15, 1.36, 0.3 },
		{ "hair_long", "Head", 1.16, 1.6, 1.18, 0.12 },
		{ "hair_beard", "Head", 0.76, 0.58, 0.74, -0.29, 0, -0.42 },
		{ "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 },
	},
	knight = {
		{ "male_ranger_body", "UpperTorso", 1.22, 1.56, 1.27, -0.10 },
		{ "female_ranger_acc_pauldrons", "UpperTorso", 1.52, 1.10, 1.48, 0.30 },
		-- [대머리 몹 보정] 투구·두건이 없는 기사에 등록 실물 헤어를 씌운다(전투 판정 불변).
		{ "hair_court_curls", "Head", 1.15, 1.23, 1.18, 0.13 },
	},
	rogue = {
		{ "male_ranger_body", "UpperTorso", 1.16, 1.50, 1.22, -0.10 },
		{ "male_ranger_head_hood", "Head", 1.23, 1.31, 1.21, 0.16 },
	},
	ranger = {
		{ "male_ranger_body", "UpperTorso", 1.17, 1.52, 1.23, -0.10 },
		{ "female_ranger_head_hood", "Head", 1.24, 1.32, 1.22, 0.16 },
	},
	pirate = {
		{ "male_peasant_body", "UpperTorso", 1.21, 1.55, 1.26, -0.10 },
		{ "hair_beard", "Head", 1.14, 1.25, 1.15, 0.18 },
	},
	pirate_female = {
		{ "male_peasant_body", "UpperTorso", 1.19, 1.53, 1.26, -0.10 },
		{ "hair_buns", "Head", 1.17, 1.26, 1.17, 0.19 },
	},
	brute = {
		{ "male_peasant_body", "UpperTorso", 1.23, 1.57, 1.27, -0.10 },
		{ "male_ranger_acc_pauldron", "RightUpperArm", 1.35, 1.15, 1.36, 0.30 },
		-- [대머리 몹 보정] 등록 짧은 머리 + 수염.
		{ "hair_buzzed", "Head", 1.14, 1.22, 1.17, 0.12 },
		{ "hair_beard", "Head", 1.14, 1.25, 1.15, 0.18 },
	},
	bombard = {
		{ "male_peasant_body", "UpperTorso", 1.19, 1.51, 1.22, -0.10 },
		{ "male_ranger_head_hood", "Head", 1.24, 1.30, 1.23, 0.16 },
	},
	-- [대항해시대 복식 4종] 기등록 GLB 실물 메시로 주민/동료의 남녀 복장을 분리한다.
	-- 각 부위는 본체 R15 관절에 용접되며 전투/이동 관절 자체는 대체하지 않는다.
	citizen_male = {
		{ "male_peasant_body", "UpperTorso", 1.18, 1.52, 1.25, -0.08 },
		{ "hair_simpleparted", "Head", 1.15, 1.23, 1.18, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_vest", "UpperTorso", 1.18, 1.49, 1.22, -0.04 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	citizen_female = {
		{ "male_peasant_body", "UpperTorso", 1.16, 1.50, 1.22, -0.08 },
		{ "hair_buns", "Head", 1.16, 1.24, 1.18, 0.14 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_vest", "UpperTorso", 1.18, 1.49, 1.22, -0.04 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	-- [항구 주민 2차 복식] 중노동·궁정 경비·상점/행정 구분. 등록된 소형 People 메시만 쓴다.
	citizen_worker_male = {
		{ "male_peasant_body", "UpperTorso", 1.20, 1.52, 1.25, -0.08 },
		{ "hair_buzzed", "Head", 1.14, 1.22, 1.17, 0.12 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_apron", "LowerTorso", 1.20, 1.49, 1.21, -0.08 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	citizen_worker_female = {
		{ "male_peasant_body", "UpperTorso", 1.18, 1.50, 1.22, -0.08 },
		{ "hair_buzzedfemale", "Head", 1.15, 1.23, 1.18, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_apron", "LowerTorso", 1.20, 1.49, 1.21, -0.08 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	citizen_guard_male = {
		{ "male_ranger_body", "UpperTorso", 1.22, 1.55, 1.25, -0.10 },
		{ "male_ranger_acc_pauldron", "RightUpperArm", 1.30, 1.12, 1.29, 0.25 },
		{ "hair_simpleparted", "Head", 1.15, 1.23, 1.18, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_guard", "UpperTorso", 1.22, 1.51, 1.22, 0.00 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
	},
	citizen_guard_female = {
		{ "male_ranger_body", "UpperTorso", 1.18, 1.53, 1.23, -0.10 },
		{ "female_ranger_acc_pauldrons", "UpperTorso", 1.48, 1.08, 1.45, 0.29 },
		{ "hair_buns", "Head", 1.16, 1.24, 1.18, 0.14 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_guard", "UpperTorso", 1.22, 1.51, 1.22, 0.00 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
	},
	citizen_official_male = {
		{ "male_peasant_body", "UpperTorso", 1.19, 1.53, 1.25, -0.08 },
		{ "hair_simpleparted", "Head", 1.15, 1.23, 1.18, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	citizen_official_female = {
		{ "male_peasant_body", "UpperTorso", 1.17, 1.51, 1.22, -0.08 },
		{ "hair_long", "Head", 1.16, 1.26, 1.18, 0.12 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	-- [3차 직능 복식] 선원은 활동복, 장인은 생활복으로 구분한다. 신규 자산/파트 생성 없음.
	citizen_sailor_male = {
		{ "male_ranger_body", "UpperTorso", 1.18, 1.54, 1.24, -0.08 },
		{ "hair_simpleparted", "Head", 1.14, 1.22, 1.17, 0.12 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_sash", "LowerTorso", 1.20, 1.16, 1.22, 0.02 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
	},
	citizen_sailor_female = {
		{ "male_ranger_body", "UpperTorso", 1.17, 1.52, 1.22, -0.08 },
		{ "hair_buns", "Head", 1.15, 1.23, 1.17, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_sash", "LowerTorso", 1.20, 1.16, 1.22, 0.02 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
	},
	citizen_artisan_male = {
		{ "male_peasant_body", "UpperTorso", 1.19, 1.52, 1.24, -0.08 },
		{ "hair_simpleparted", "Head", 1.15, 1.23, 1.18, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_vest", "UpperTorso", 1.18, 1.49, 1.22, -0.04 },
		{ "outfit_apron", "LowerTorso", 1.20, 1.49, 1.21, -0.08 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	citizen_artisan_female = {
		{ "male_peasant_body", "UpperTorso", 1.17, 1.50, 1.22, -0.08 },
		{ "hair_buns", "Head", 1.16, 1.24, 1.18, 0.14 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_vest", "UpperTorso", 1.18, 1.49, 1.22, -0.04 },
		{ "outfit_apron", "LowerTorso", 1.20, 1.49, 1.21, -0.08 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	-- [성직 동료] 금속 갑옷 대신 승인된 생활복·후드를 써 직책을 시각적으로 구별한다.
	companion_clergy_male = {
		{ "male_peasant_body", "UpperTorso", 1.18, 1.53, 1.23, -0.08 },
		{ "male_ranger_head_hood", "Head", 1.22, 1.29, 1.21, 0.15 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_stole", "UpperTorso", 1.19, 1.45, 1.21, -0.05 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	companion_clergy_female = {
		{ "male_peasant_body", "UpperTorso", 1.16, 1.51, 1.22, -0.08 },
		{ "female_ranger_head_hood", "Head", 1.22, 1.29, 1.21, 0.15 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_stole", "UpperTorso", 1.19, 1.45, 1.21, -0.05 },
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
	},
	companion_male = {
		{ "male_ranger_body", "UpperTorso", 1.23, 1.56, 1.26, -0.10 },
		{ "male_ranger_acc_pauldron", "RightUpperArm", 1.27, 1.13, 1.29, 0.25 },
		{ "hair_simpleparted", "Head", 1.15, 1.23, 1.18, 0.13 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 },
		{ "outfit_sash", "LowerTorso", 1.20, 1.16, 1.22, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
	},
	companion_female = {
		{ "male_ranger_body", "UpperTorso", 1.18, 1.52, 1.23, -0.10 },
		{ "female_ranger_acc_pauldrons", "UpperTorso", 1.48, 1.08, 1.45, 0.29 },
		{ "hair_long", "Head", 1.16, 1.26, 1.18, 0.12 },
		-- [입체 재단복] 기본 R15 관절을 보존하는 직업별 착용 메시.
		{ "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 },
		{ "outfit_sash", "LowerTorso", 1.20, 1.16, 1.22, 0.02 },
		{ "outfit_boot", "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_boot", "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 },
		{ "outfit_cuff", "LeftLowerArm", 1.21, 0.85, 1.25, -0.01 },
		{ "outfit_cuff", "RightLowerArm", 1.21, 0.85, 1.25, -0.01 },
		-- [등록 3D 복장] 직업·성별에 맞는 기존 소매·장화·허리띠만 추가.
		{ "outfit_belt", "LowerTorso", 1.22, 0.90, 1.23, 0.02 },
	},
	warlord = {
		{ "male_ranger_body", "UpperTorso", 1.27, 1.61, 1.32, -0.12 },
		{ "female_ranger_acc_pauldrons", "UpperTorso", 1.64, 1.16, 1.57, 0.33 },
		-- [대머리 몹 보정] 등록 짧은 머리 + 수염.
		{ "hair_buzzed", "Head", 1.14, 1.22, 1.17, 0.12 },
		{ "hair_beard", "Head", 1.14, 1.25, 1.15, 0.18 },
	},
}

-- [주민·동료 추가 실물 헤어 6종] 기등록 모델을 먼저 유지하고 등록된 원본 번호가 있을 때만 전환한다.
-- 주민 역할/성별/머리색 결정은 기존 R15에서 가져오고 저장·전투·직업 수치는 변경하지 않는다.
-- [공유 문화권 헤어] 오너 중복 제작 금지 지시: 동일 실루엣은 기존 원본 키를 직접 공유한다.
-- 각 항목은 기존 자산 이름과 장착 높이 분류만 가진다. 번호·복제 파일·추가 로더는 만들지 않는다.
local NPC_SHARED_CULTURE_HAIR = {
	creole = { male = { "hair_swahili_male", "short" }, female = { "hair_swahili_female", "bun" } },
	pacific = { male = { "hair_hanse_male", "long" }, female = { "hair_hanse_male", "long" } },
	stone = { male = { "hair_hanse_male", "long" }, female = { "hair_colonial_female", "long" } },
	tropic = { male = { "hair_seasia_male", "short" }, female = { "hair_med_female", "bun" } },
}

-- [주민 수염] 공용 원본을 문화권별 후보로 공유한다. 개인별 변형값과 기존 머리색 유지.
-- 폭·높이·깊이 상한, 윗경계 Y, 전면 Z. 기존 공용 수염의 부착 방식은 보존한다.
local NPC_BEARD_FIT = {
	hair_beard = { 0.76, 0.58, 0.74, -0.29, -0.42 },
	hair_mustache = { 0.58, 0.18, 0.19, -0.13, -0.438 },
	hair_goatee = { 0.34, 0.42, 0.24, -0.35, -0.46 },
	hair_beard_long = { 0.76, 0.94, 0.35, -0.17, -0.41 },
	hair_beard_curly = { 0.86, 0.72, 0.55, -0.12, -0.36 },
	hair_beard_split = { 0.50, 0.88, 0.22, -0.27, -0.46 },
	hair_beard_coiled = { 0.82, 0.48, 0.36, -0.17, -0.43 },
}
local NPC_CULTURE_BEARD = {
	desert = { "hair_beard_curly", "hair_beard_coiled", "hair_mustache" },
	ottoman = { "hair_mustache", "hair_beard_curly", "hair_goatee" },
	china = { "hair_beard_split", "hair_goatee", "hair_mustache" },
	korea = { "hair_beard_long", "hair_beard_split", "hair_goatee" },
	japan = { "hair_goatee", "hair_mustache" },
	malabar = { "hair_mustache", "hair_beard_curly", "hair_goatee" },
	seasia = { "hair_mustache", "hair_goatee" },
	wafrica = { "hair_beard_coiled", "hair_beard_curly", "hair_goatee" },
	swahili = { "hair_beard_coiled", "hair_beard_curly", "hair_mustache" },
	creole = { "hair_beard_coiled", "hair_goatee", "hair_mustache" },
	pacific = { "hair_goatee", "hair_beard_coiled" },
	tropic = { "hair_mustache", "hair_goatee", "hair_beard_coiled" },
	med = { "hair_beard_curly", "hair_goatee", "hair_mustache" },
	iberia = { "hair_goatee", "hair_mustache", "hair_beard_long" },
	italy = { "hair_goatee", "hair_mustache", "hair_beard_curly" },
	france = { "hair_mustache", "hair_goatee" },
	britain = { "hair_goatee", "hair_mustache", "hair_beard_long" },
	hanse = { "hair_beard_long", "hair_mustache", "hair_goatee" },
	nordic = { "hair_beard_long", "hair_beard_curly", "hair_mustache" },
	stone = { "hair_beard_long", "hair_beard_curly", "hair_mustache" },
	brick = { "hair_goatee", "hair_mustache", "hair_beard_long" },
	colonial = { "hair_mustache", "hair_goatee", "hair_beard_coiled" },
}
local NPC_REGISTERED_HAIR = {
	-- [개성별 실물 헤어] AssetIds에 있는 등록 모델만. R15의 직업·성별·연대 스타일로 구분한다.
	-- 모든 후보가 실물 로드되지 않으면 기존 메시/두피를 보존한다. 허가되지 않은 번호를 만들지 않는다.
	citizen_male = { short = { "hair_simpleparted", "hair_court_curls", "hair_buzzed" } },
	citizen_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_shoulder_waves", "hair_side_braid", "hair_long", "hair_sailor_ponytail" },
		bun = { "hair_low_bun", "hair_braided_crown", "hair_buns", "hair_side_braid" },
	},
	citizen_worker_male = { short = { "hair_buzzed", "hair_simpleparted", "hair_court_curls" } },
	citizen_worker_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_side_braid", "hair_shoulder_waves", "hair_long" },
		bun = { "hair_low_bun", "hair_buns", "hair_braided_crown" },
	},
	citizen_guard_male = { short = { "hair_simpleparted", "hair_court_curls", "hair_buzzed" } },
	citizen_guard_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_side_braid", "hair_shoulder_waves", "hair_long" },
		bun = { "hair_braided_crown", "hair_low_bun", "hair_buns" },
	},
	citizen_official_male = { short = { "hair_court_curls", "hair_simpleparted", "hair_buzzed" } },
	citizen_official_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_shoulder_waves", "hair_side_braid", "hair_long" },
		bun = { "hair_braided_crown", "hair_low_bun", "hair_buns" },
	},
	citizen_sailor_male = {
		short = { "hair_simpleparted", "hair_buzzed", "hair_court_curls" },
		long = { "hair_sailor_ponytail", "hair_long", "hair_side_braid" },
	},
	citizen_sailor_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_sailor_ponytail", "hair_side_braid", "hair_shoulder_waves", "hair_long" },
		bun = { "hair_low_bun", "hair_braided_crown", "hair_buns" },
	},
	citizen_artisan_male = { short = { "hair_simpleparted", "hair_buzzed", "hair_court_curls" } },
	citizen_artisan_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_side_braid", "hair_shoulder_waves", "hair_long" },
		bun = { "hair_low_bun", "hair_braided_crown", "hair_buns" },
	},
	companion_male = { short = { "hair_simpleparted", "hair_court_curls", "hair_buzzed" } },
	companion_female = {
		short = { "hair_buzzedfemale", "hair_simpleparted" },
		long = { "hair_side_braid", "hair_shoulder_waves", "hair_long" },
		bun = { "hair_braided_crown", "hair_low_bun", "hair_buns" },
	},
}
-- [직업별 실물 헤어] 지역 머리 대신 임의의 현대/타문화 머리를 강제하지 않는다.
-- 성년 서유럽 직군의 기존 공유 머리만 직업 실루엣을 구분한다. 아동/노년/비유럽은 지역 머리를 유지.
-- 8번 변형은 지역 기본 머리, 1~5번은 직업 대표, 6~7번은 다음 공유 변형. 추가 RNG 없음.
function Pose.residentJobHairChoices(culture, year, age, profile, hairstyle, variant)
	if age ~= "adult" or type(year) ~= "number" or year < 1500 or year >= 1800
		or not (EUROPEAN_DETAIL_CULTURES[culture] or culture == "hanse")
		or type(profile) ~= "string" or not profile:match("^citizen_%a+_%a+$") then return nil end
	local row = NPC_REGISTERED_HAIR[profile]
	local choices = row and row[hairstyle]
	if not choices or #choices == 0 then return nil end
	local v = math.clamp(math.floor(tonumber(variant) or 1), 1, 8)
	if v == 8 then return nil end
	local filtered = {}
	for _, key in choices do
		-- 1517 시작 시대에는 후기 궁정 곱슬형 공유 헤어를 기본 직업 머리로 쓰지 않는다.
		if key ~= "hair_court_curls" or year >= 1650 then table.insert(filtered, key) end
	end
	if #filtered == 0 then return nil end
	local first = if v <= 5 then 1 else math.min(v - 4, #filtered)
	local ordered = {}
	for offset = 0, #filtered - 1 do
		table.insert(ordered, filtered[(first - 1 + offset) % #filtered + 1])
	end
	return ordered
end
-- 기존 문화별 허용 수염을 교집합으로 사용한다. 직업별 손질/길이만 선호하고 타문화 형상을 추가하지 않는다.
local NPC_ROLE_BEARD_ORDER = {
	worker = { "hair_beard_coiled", "hair_beard_curly", "hair_mustache", "hair_goatee", "hair_beard_long", "hair_beard_split" },
	artisan = { "hair_goatee", "hair_mustache", "hair_beard_curly", "hair_beard_coiled", "hair_beard_split", "hair_beard_long" },
	sailor = { "hair_mustache", "hair_goatee", "hair_beard_coiled", "hair_beard_curly", "hair_beard_long", "hair_beard_split" },
	guard = { "hair_mustache", "hair_goatee", "hair_beard_curly", "hair_beard_coiled", "hair_beard_long", "hair_beard_split" },
	official = { "hair_beard_split", "hair_beard_long", "hair_goatee", "hair_mustache", "hair_beard_curly", "hair_beard_coiled" },
}
function Pose.residentJobBeardChoices(culture, profile, age, variant)
	if age == "child" or type(profile) ~= "string" or not profile:match("_male$") then return nil end
	local options = NPC_CULTURE_BEARD[culture]
	if not options then return nil end
	local v = math.clamp(math.floor(tonumber(variant) or 1), 1, 8)
	local role = profile:match("^citizen_(%a+)_male$")
	local preferred = age == "adult" and v <= 5 and role and NPC_ROLE_BEARD_ORDER[role]
	local ordered = {}
	if preferred then
		for _, key in preferred do
			if table.find(options, key) and not table.find(ordered, key) then table.insert(ordered, key) end
		end
	end
	-- 노년·일반 변형 및 지연 로드에서는 원래 지역 순환 후보를 유지한다.
	for offset = 0, #options - 1 do
		local key = options[((v - 1 + offset) % #options) + 1]
		if not table.find(ordered, key) then table.insert(ordered, key) end
	end
	return ordered
end
-- [승인된 헤드·몸통 액세서리 5종] 추가 요소만 분리한다. 위치는 R15 부위의 상대 좌표.
-- 배열 7/8열: 기존 Y 오프셋 뒤의 X/Z 배율(미지정이면 0). 금속 배지는 겉옷 바깥쪽에 보이게 장착한다.
local NPC_REGISTERED_ACCESSORY = {
	citizen_female = { "acc_ribbon_bow", "Head", 0.56, 0.58, 0.57, 0.38, 0.29, 0.27 },
	citizen_official_male = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	citizen_official_female = { "acc_pearl_hairpin", "Head", 0.36, 0.39, 0.40, 0.32, 0.36, -0.12 },
	citizen_sailor_male = { "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
	citizen_sailor_female = { "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
	citizen_guard_male = { "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
	citizen_guard_female = { "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
	citizen_worker_female = { "acc_ribbon_bow", "Head", 0.56, 0.58, 0.57, 0.38, 0.29, 0.27 },
	citizen_artisan_male = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	citizen_artisan_female = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	companion_male = { "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
	companion_female = { "acc_pearl_hairpin", "Head", 0.36, 0.39, 0.40, 0.32, 0.36, -0.12 },
}

-- [직업별 장신구] 기존 등록·승인된 메시만. 비유럽·중세 복장은 보존한다.
local NPC_PROFESSION_ACCESSORY = {
	fisher = { "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
	docker = { "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
	boatswain = { "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
	sailor = { "acc_sailor_headband", "Head", 1.12, 1.12, 1.13, 0.14 },
	royal_guard = { "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
	royal_gate_guard = { "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
	royal_ceremonial_guard = { "acc_feather_hat", "Head", 1.22, 1.26, 1.22, 0.37 },
	shipwright = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	carpenter = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	smith = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	tailor = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	merchant = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	banker = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	royal_scribe = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
	royal_archivist = { "acc_guild_badge", "UpperTorso", 0.36, 0.38, 0.38, 0.17, -0.31, -0.66 },
}
-- [무료 R15 장신구 25종] 실제 CC0 모델 원본·라이선스·해시가 있는 후보만 기등록 People 장착 경로에 연결한다.
-- 왕관은 왕/왕비 역할 전용이며 아직 왕/왕비 NPC를 임의 생성하지 않는다. 갑옷은 궁정 경비에게만.
-- 실제 Roblox 자산 ID가 발급되기 전에는 선택되지 않고, 기존 직업 장신구가 그대로 표시된다.
-- 중립 가죽 허리 소품: 유럽 전용 장식 대신 현지 상인·운반 직군에 기존 등록 원본만 연결.
local RESIDENT_PORT_BELT = {
	merchant = { "cc0_pouch", "LowerTorso", 0.47, 0.50, 0.45, -0.33, 0.46, -0.25 },
	docker = { "cc0_satchel", "LowerTorso", 0.48, 0.51, 0.48, -0.33, 0.46, -0.26 },
	boatswain = { "cc0_pouch", "LowerTorso", 0.47, 0.50, 0.45, -0.33, 0.46, -0.25 },
	farmer = { "cc0_pouch", "LowerTorso", 0.42, 0.44, 0.40, -0.32, 0.45, -0.25 },
	craftsman = { "cc0_pouch", "LowerTorso", 0.42, 0.44, 0.40, -0.32, 0.45, -0.25 },
	carpenter = { "cc0_pouch", "LowerTorso", 0.42, 0.44, 0.40, -0.32, 0.45, -0.25 },
	laborer = { "cc0_satchel", "LowerTorso", 0.43, 0.47, 0.43, -0.33, 0.46, -0.26 },
	teacher = { "cc0_satchel", "LowerTorso", 0.42, 0.46, 0.42, -0.33, 0.46, -0.26 },
	royal_scholar = { "cc0_satchel", "LowerTorso", 0.42, 0.46, 0.42, -0.33, 0.46, -0.26 },
}

local NPC_CC0_WARDROBE = {
	royal_ruler = {
		{ "cc0_crown", "Head", 1.02, 0.50, 1.02, 0.51 },
		{ "cc0_crown_ornate", "Head", 1.03, 0.53, 1.03, 0.48 },
	},
	royal_consort = {
		{ "cc0_crown_ornate", "Head", 1.01, 0.50, 1.01, 0.50 },
		{ "cc0_crown", "Head", 1.02, 0.49, 1.02, 0.51 },
	},
	royal_court_officer = {
		{ "cc0_necklace", "UpperTorso", 0.38, 0.42, 0.38, 0.14, 0, -0.64 },
		{ "cc0_necklace_2", "UpperTorso", 0.37, 0.42, 0.38, 0.15, 0, -0.65 },
		{ "cc0_necklace_3", "UpperTorso", 0.38, 0.42, 0.39, 0.15, 0, -0.65 },
	},
	royal_administrator = {
		{ "cc0_necklace_3", "UpperTorso", 0.34, 0.38, 0.35, 0.15, 0, -0.63 },
		{ "cc0_ring_1", "RightHand", 0.28, 0.22, 0.27, -0.12, 0.38, -0.15 },
		{ "cc0_key_2", "LowerTorso", 0.37, 0.47, 0.37, -0.30, 0.43, -0.32 },
	},
	merchant = {
		{ "cc0_pouch", "LowerTorso", 0.47, 0.50, 0.45, -0.33, 0.46, -0.25 },
		{ "cc0_satchel", "LowerTorso", 0.48, 0.54, 0.50, -0.33, 0.45, -0.25 },
		{ "cc0_coin_star", "UpperTorso", 0.24, 0.25, 0.25, 0.18, -0.34, -0.64 },
		{ "cc0_coin", "UpperTorso", 0.23, 0.25, 0.25, 0.18, -0.32, -0.63 },
	},
	banker = {
		{ "cc0_ring_1", "RightHand", 0.30, 0.23, 0.27, -0.10, 0.34, -0.16 },
		{ "cc0_ring_2", "RightHand", 0.29, 0.23, 0.27, -0.10, 0.34, -0.16 },
		{ "cc0_ring_3", "RightHand", 0.28, 0.22, 0.26, -0.10, 0.34, -0.16 },
		{ "cc0_padlock", "LowerTorso", 0.35, 0.44, 0.36, -0.32, 0.45, -0.26 },
		{ "cc0_key_1", "LowerTorso", 0.38, 0.49, 0.38, -0.32, 0.45, -0.32 },
	},
	official = {
		{ "cc0_necklace_2", "UpperTorso", 0.34, 0.38, 0.36, 0.13, 0, -0.62 },
		{ "cc0_parchment", "LowerTorso", 0.41, 0.40, 0.42, -0.35, 0.47, -0.25 },
	},
	royal_scholar = {
		{ "cc0_book_1", "LeftHand", 0.62, 0.69, 0.61, -0.16, 0, -0.50 },
		{ "cc0_scroll", "LeftHand", 0.62, 0.72, 0.62, -0.12, 0, -0.50 },
	},
	royal_scribe = {
		{ "cc0_parchment", "UpperTorso", 0.30, 0.33, 0.29, 0.03, -0.41, -0.59 },
		{ "cc0_book_2", "LowerTorso", 0.44, 0.47, 0.45, -0.35, 0.43, -0.31 },
	},
	royal_archivist = {
		{ "cc0_book_2", "LowerTorso", 0.40, 0.43, 0.41, -0.35, 0.45, -0.31 },
		{ "cc0_scroll", "LowerTorso", 0.43, 0.44, 0.42, -0.32, 0.46, -0.30 },
	},
	royal_messenger = {
		{ "cc0_satchel", "LowerTorso", 0.49, 0.52, 0.51, -0.34, 0.46, -0.22 },
		{ "cc0_pouch", "LowerTorso", 0.45, 0.50, 0.45, -0.32, 0.46, -0.26 },
	},
	royal_servant = {
		{ "cc0_pouch", "LowerTorso", 0.42, 0.45, 0.42, -0.32, 0.43, -0.26 },
		{ "cc0_satchel", "LowerTorso", 0.44, 0.45, 0.44, -0.33, 0.45, -0.26 },
	},
	royal_guard = {
		{ "cc0_leather_armor", "UpperTorso", 1.03, 1.08, 1.05, 0.00 },
		{ "cc0_metal_armor", "UpperTorso", 1.04, 1.11, 1.05, 0.00 },
		{ "cc0_glove", "RightHand", 0.70, 0.72, 0.70, -0.11 },
	},
	royal_gate_guard = {
		{ "cc0_metal_armor_2", "UpperTorso", 1.06, 1.10, 1.06, 0.00 },
		{ "cc0_glove", "RightHand", 0.68, 0.74, 0.70, -0.11 },
	},
	royal_ceremonial_guard = {
		{ "cc0_black_armor", "UpperTorso", 1.07, 1.13, 1.07, 0.00 },
		{ "cc0_metal_armor_2", "UpperTorso", 1.05, 1.12, 1.06, 0.00 },
	},
	clergy = {
		{ "cc0_necklace", "UpperTorso", 0.32, 0.36, 0.34, 0.14, 0, -0.63 },
		{ "cc0_chalice", "RightHand", 0.64, 0.73, 0.64, -0.11 },
	},
	royal_stablehand = {
		{ "cc0_pouch", "LowerTorso", 0.47, 0.46, 0.45, -0.32, 0.47, -0.28 },
		{ "cc0_glove", "RightHand", 0.71, 0.73, 0.70, -0.12 },
	},
	tailor = {
		{ "cc0_glove", "RightHand", 0.68, 0.70, 0.67, -0.12 },
		{ "cc0_pouch", "LowerTorso", 0.44, 0.43, 0.43, -0.32, 0.45, -0.27 },
	},
}
-- [직업별 실물 휴대품 35종] 기존 등록된 CC0 Relics/Cargo 자산을 주민 R15 관절에만 부착한다.
-- 각 직업은 독립된 도구·소지품과 착용 위치를 가진다. 공격 판정·경제·저장 속성은 변경하지 않는다.
-- 표: 원본 자산 키/관절/크기 XYZ/위치 YXZ/기울기 X(도). 미등록 자산은 장착하지 않는다.
local NPC_PROFESSION_GEAR = {
	farmer = { "Cargo/corn", "LeftHand", 0.72, 0.76, 0.72, -0.12, 0, -0.55, 12 },
	docker = { "Relics/rope-bundle-b", "LowerTorso", 0.58, 0.60, 0.60, -0.31, 0.44, 0.10, 0 },
	herder = { "Relics/rope-bundle-a", "LowerTorso", 0.55, 0.58, 0.55, -0.27, -0.46, 0.14, 0 },
	laborer = { "Cargo/bag", "LeftHand", 0.82, 0.78, 0.80, -0.18, 0, -0.48, 0 },
	construction_worker = { "Relics/hammer", "RightHand", 0.72, 0.84, 0.71, -0.20, 0, -0.55, 0 },
	royal_stablehand = { "Cargo/bucket", "RightHand", 0.66, 0.72, 0.67, -0.26, 0, -0.48, 0 },
	royal_gardener = { "Cargo/bucket", "LeftHand", 0.60, 0.68, 0.60, -0.25, 0, -0.44, 0 },
	craftsman = { "Relics/drafting-compass", "RightHand", 0.68, 0.78, 0.68, -0.13, 0, -0.55, 0 },
	carpenter = { "Relics/handplane", "RightHand", 0.75, 0.82, 0.74, -0.24, 0, -0.58, 20 },
	smith = { "Relics/hammer", "RightHand", 0.75, 0.86, 0.74, -0.18, 0, -0.58, 0 },
	tailor = { "Cargo/linen", "LeftHand", 0.66, 0.62, 0.66, -0.16, 0, -0.55, 0 },
	baker = { "Cargo/bread", "LeftHand", 0.74, 0.72, 0.75, -0.08, 0, -0.54, 0 },
	shipwright = { "Relics/saw", "RightHand", 0.75, 0.88, 0.75, -0.24, 0, -0.60, 24 },
	industry_artisan = { "Relics/chisel", "RightHand", 0.65, 0.82, 0.66, -0.16, 0, -0.57, -15 },
	fisher = { "Cargo/fish", "RightHand", 0.70, 0.78, 0.72, -0.21, 0, -0.55, 0 },
	sailor = { "Relics/compass-base", "LowerTorso", 0.42, 0.49, 0.43, -0.23, 0.44, -0.32, 0 },
	boatswain = { "Relics/rope-bundle-a", "LowerTorso", 0.55, 0.58, 0.55, -0.27, 0.45, 0.17, 0 },
	guard = { "Relics/weapon-spear", "RightHand", 0.56, 0.88, 0.56, -0.26, 0, -0.54, 0 },
	royal_guard = { "Relics/weapon-sword", "LowerTorso", 0.48, 0.76, 0.47, -0.32, 0.54, 0.05, 0 },
	royal_gate_guard = { "Relics/weapon-spear", "RightHand", 0.56, 0.88, 0.56, -0.26, 0, -0.54, 0 },
	royal_ceremonial_guard = { "Relics/weapon-sword", "LowerTorso", 0.52, 0.80, 0.50, -0.29, 0.52, -0.05, 0 },
	royal_light_cavalry = { "Relics/weapon-sword", "LowerTorso", 0.50, 0.73, 0.47, -0.35, 0.55, 0.03, 0 },
	official = { "Relics/journal-closed", "LeftHand", 0.64, 0.72, 0.65, -0.09, 0, -0.51, 0 },
	clergy = { "Relics/journal-open", "LeftHand", 0.60, 0.69, 0.61, -0.12, 0, -0.52, 0 },
	merchant = { "Relics/journal-open", "LeftHand", 0.67, 0.75, 0.66, -0.08, 0, -0.52, 0 },
	banker = { "Relics/key", "LowerTorso", 0.38, 0.51, 0.38, -0.27, 0.46, -0.35, 0 },
	clerk = { "Relics/journal-closed", "LeftHand", 0.64, 0.72, 0.65, -0.10, 0, -0.52, 0 },
	teacher = { "Relics/journal-open", "LeftHand", 0.65, 0.77, 0.65, -0.07, 0, -0.52, 0 },
	royal_scholar = { "Relics/magnifying-glass", "RightHand", 0.61, 0.75, 0.61, -0.12, 0, -0.55, 0 },
	royal_scribe = { "Relics/journal-open", "LeftHand", 0.62, 0.73, 0.64, -0.10, 0, -0.54, 0 },
	royal_archivist = { "Relics/journal-closed", "LeftHand", 0.62, 0.72, 0.64, -0.10, 0, -0.50, 0 },
	royal_administrator = { "Relics/key", "LowerTorso", 0.40, 0.50, 0.39, -0.24, 0.46, -0.34, 0 },
	royal_court_officer = { "Relics/map-rolled", "LeftHand", 0.64, 0.75, 0.65, -0.13, 0, -0.56, 0 },
	royal_servant = { "Cargo/plate", "LeftHand", 0.68, 0.62, 0.70, -0.08, 0, -0.55, 0 },
	royal_messenger = { "Relics/map-rolled", "LowerTorso", 0.42, 0.58, 0.40, -0.28, 0.47, -0.30, 0 },
}

-- Live scheduled subjobs, not new economic roles. Stage 1 deckhands carry rope;
-- stage 3 navigators carry their compass and stage 4 cartographers a rolled map.
-- Reuse the already approved waist fits and keep both hands free for actual phase props.
local NPC_NAVAL_SUBJOB_GEAR = {
	deckhand = { profession = "sailor", id = 81930740990671, gear = NPC_PROFESSION_GEAR.boatswain },
	navigator = { profession = "boatswain", id = 88297083920014, gear = NPC_PROFESSION_GEAR.sailor },
	cartographer = { profession = "clerk", id = 77152238638834, gear = NPC_PROFESSION_GEAR.royal_messenger },
}
local function navalSubjobGear(subjob, profession, ids, ready)
	local row = NPC_NAVAL_SUBJOB_GEAR[subjob]
	if row and profession == row.profession and ids[row.gear[1]] == row.id and ready(row.gear) then
		return row.gear
	end
	return nil
end

-- [원본 GLB 재질] 복식 9종의 glTF 원색과 금속·가죽 구분을 유지한다.
-- [의상 표면 보정] 텍스처 없는 직물에만 과한 기본 Fabric 반복 무늬 대신 균일한 무광 표면을 쓴다.
-- 실제 ColorMap/SurfaceAppearance/MaterialVariant는 우선 보존하고, 누락된 색만 원본 기준으로 복원한다.
local OUTFIT_SOURCE_MATERIALS = {
	{ Color3.new(0.14, 0.21, 0.28), Enum.Material.SmoothPlastic, Color3.new(0.4100, 0.4956, 0.5657) },
	{ Color3.new(0.58, 0.42, 0.26), Enum.Material.SmoothPlastic, Color3.new(0.7858, 0.6800, 0.5469) },
	{ Color3.new(0.88, 0.79, 0.65), Enum.Material.SmoothPlastic, Color3.new(0.9453, 0.9013, 0.8267) },
	{ Color3.new(0.72, 0.49, 0.19), Enum.Material.Metal, Color3.new(0.8650, 0.7287, 0.4731) },
	{ Color3.new(0.32, 0.18, 0.11), Enum.Material.Leather, Color3.new(0.6012, 0.4614, 0.3656) },
	{ Color3.new(0.44, 0.16, 0.18), Enum.Material.SmoothPlastic, Color3.new(0.6944, 0.4366, 0.4614) },
	{ Color3.new(0.47, 0.53, 0.57), Enum.Material.Metal, Color3.new(0.7152, 0.7548, 0.7797) },
	{ Color3.new(0.23, 0.27, 0.31), Enum.Material.Metal, Color3.new(0.5169, 0.5564, 0.5926) },
	{ Color3.new(0.25, 0.36, 0.31), Enum.Material.SmoothPlastic, Color3.new(0.5371, 0.6343, 0.5926) },
	{ Color3.new(0.78, 0.76, 0.70), Enum.Material.SmoothPlastic, Color3.new(0.8962, 0.8860, 0.8543) },
	{ Color3.new(0.09, 0.11, 0.15), Enum.Material.SmoothPlastic, Color3.new(0.3318, 0.3656, 0.4236) },
	{ Color3.new(0.83, 0.66, 0.34), Enum.Material.Metal, Color3.new(0.9212, 0.8323, 0.6180) },
}
-- [GLB 무채색 가져오기 보정] 인덱스를 잃어버린 메시만 역할별 원본 주재질 사용.
-- 장착용 공용 농민 겉천만 문화권별로 분리한다. 실제 지역 모델은 원본 유지.
local RESIDENT_SHARED_CLOTH_COLORS = {
	china = Color3.fromRGB(56, 75, 105),
	korea = Color3.fromRGB(126, 168, 149),
	colonial = Color3.fromRGB(167, 101, 77),
	nordic = Color3.fromRGB(132, 66, 68),
}
-- Exact starting ports with the existing assigned national cloth palette but
-- no shared-torso regional dye. Preserve existing regional garments/underlayers.
do
	local plainNationPorts = {
		london = { "england", "britain" },
		amsterdam = { "netherlands", "brick" },
		rouen = { "france", "france" },
		venice = { "venice", "italy" },
		istanbul = { "ottoman", "ottoman" },
		zanzibar = { "swahili", "swahili" },
		calicut = { "malabar", "malabar" },
		nagasaki = { "japan", "japan" },
		lisbon = { "portugal", "iberia" },
	}
	function Pose.plainNationFallbackAllowed(model, culture, specs, cultureSlots)
		local port = model:GetAttribute("AppearancePortId")
		local rule = plainNationPorts[port]
		if not rule or culture ~= rule[2] or model:GetAttribute("NpcNationAttire") ~= rule[1] then return false end
		-- Zanzibar's exact existing gray repair is unchanged.
		if port == "zanzibar" then return true end
		if type(specs) ~= "table" or type(cultureSlots) ~= "table" then return false end
		for _, item in specs do
			if item[2] == "UpperTorso" and cultureSlots[item[1]] then return false end
		end
		return true
	end
end
local OUTFIT_PRIMARY_MATERIALS = {
	outfit_vest = { Color3.new(0.14, 0.21, 0.28), Enum.Material.SmoothPlastic },
	outfit_coat = { Color3.new(0.14, 0.21, 0.28), Enum.Material.SmoothPlastic },
	outfit_guard = { Color3.new(0.47, 0.53, 0.57), Enum.Material.Metal },
	outfit_apron = { Color3.new(0.58, 0.42, 0.26), Enum.Material.SmoothPlastic },
	outfit_sash = { Color3.new(0.25, 0.36, 0.31), Enum.Material.SmoothPlastic },
	outfit_belt = { Color3.new(0.32, 0.18, 0.11), Enum.Material.Leather },
	outfit_cuff = { Color3.new(0.88, 0.79, 0.65), Enum.Material.SmoothPlastic },
	outfit_boot = { Color3.new(0.32, 0.18, 0.11), Enum.Material.Leather },
	outfit_stole = { Color3.new(0.78, 0.76, 0.70), Enum.Material.SmoothPlastic },
}

-- [문화권 염료 2026-12-23 오너 "복장은 지역별 주민 대륙별 특징 명확하게"]
-- 같은 문화권 주민이 모두 같은 색이면 구분도 생기도 없다. 그 지역에서 흔히 쓰던 염료·천 색 중 하나를
-- 주민마다(이름 기준 고정) 골라 겉옷 몸판에만 입힌다. 깃·고름·띠·장식은 원본색 유지. 0번은 원본색 그대로.
local CULTURE_DYES = {
	korea = { Color3.fromRGB(226, 222, 206), Color3.fromRGB(214, 210, 192), Color3.fromRGB(120, 150, 180), Color3.fromRGB(160, 180, 150) }, -- 백의·옥색·쪽빛
	japan = { Color3.fromRGB(44, 58, 98), Color3.fromRGB(98, 72, 50), Color3.fromRGB(160, 84, 52), Color3.fromRGB(86, 98, 82) }, -- 쪽·다갈·감물·쑥
	china = { Color3.fromRGB(40, 56, 104), Color3.fromRGB(58, 98, 110), Color3.fromRGB(120, 56, 48), Color3.fromRGB(90, 84, 70) }, -- 남색·청록·주홍갈
	britain = { Color3.fromRGB(104, 84, 62), Color3.fromRGB(96, 96, 92), Color3.fromRGB(52, 74, 58), Color3.fromRGB(46, 52, 78) }, -- 모직 갈·회·녹·남
	hanse = { Color3.fromRGB(88, 84, 80), Color3.fromRGB(110, 80, 56), Color3.fromRGB(110, 42, 40) },
	france = { Color3.fromRGB(60, 78, 128), Color3.fromRGB(110, 40, 52), Color3.fromRGB(196, 184, 150) },
	iberia = { Color3.fromRGB(30, 28, 30), Color3.fromRGB(72, 50, 38), Color3.fromRGB(120, 32, 34) }, -- 검정 위주
	med = { Color3.fromRGB(170, 96, 64), Color3.fromRGB(184, 150, 84), Color3.fromRGB(104, 110, 70) }, -- 테라코타·황토·올리브
	nordic = { Color3.fromRGB(110, 108, 100), Color3.fromRGB(60, 80, 120), Color3.fromRGB(130, 44, 40) },
	ottoman = { Color3.fromRGB(150, 32, 36), Color3.fromRGB(40, 50, 100), Color3.fromRGB(196, 140, 52) }, -- 진홍·남·사프란
	desert = { Color3.fromRGB(214, 204, 178), Color3.fromRGB(190, 160, 116), Color3.fromRGB(44, 54, 98) },
	swahili = { Color3.fromRGB(232, 228, 214), Color3.fromRGB(210, 196, 160), Color3.fromRGB(180, 110, 50) },
	wafrica = { Color3.fromRGB(210, 120, 40), Color3.fromRGB(40, 54, 110), Color3.fromRGB(46, 110, 70), Color3.fromRGB(190, 150, 40) },
	malabar = { Color3.fromRGB(232, 226, 206), Color3.fromRGB(214, 150, 50), Color3.fromRGB(120, 36, 44) },
	seasia = { Color3.fromRGB(110, 74, 44), Color3.fromRGB(48, 60, 100), Color3.fromRGB(70, 110, 70) },
	pacific = { Color3.fromRGB(150, 110, 72), Color3.fromRGB(196, 170, 120) },
	tropic = { Color3.fromRGB(226, 220, 196), Color3.fromRGB(196, 92, 60), Color3.fromRGB(70, 120, 110) },
	creole = { Color3.fromRGB(200, 70, 60), Color3.fromRGB(230, 200, 90), Color3.fromRGB(60, 90, 150) },
	colonial = { Color3.fromRGB(90, 70, 52), Color3.fromRGB(70, 82, 100), Color3.fromRGB(196, 186, 160) },
	stone = { Color3.fromRGB(130, 50, 44), Color3.fromRGB(60, 70, 110), Color3.fromRGB(110, 100, 80) },
	brick = { Color3.fromRGB(120, 70, 50), Color3.fromRGB(90, 90, 86), Color3.fromRGB(60, 74, 60) },
}
local function cultureDye(assetName, partName, modelName, nationCloth)
	local culture = string.match(assetName, "^outfit_(.-)_vest_")
	local dyes = culture and CULTURE_DYES[culture]
	if not dyes then return nil end
	local n = string.lower(partName)
	if not (n:find("tailored", 1, true) or n:find("cotton", 1, true) or n:find("panel", 1, true)
		or n:find("shell", 1, true) or n:find("robe", 1, true) or n:find("tunic", 1, true)) then return nil end
	-- [나라별 팔레트] PortScene이 나라 고증색을 정했으면 겉옷 몸판은 그 색을 쓴다(깃·띠·장식은 원본색).
	if typeof(nationCloth) == "Color3" then return nationCloth end
	local h = 0
	for i = 1, #modelName do h = (h * 31 + string.byte(modelName, i)) % 100003 end
	local k = h % (#dyes + 1)
	return if k == 0 then nil else dyes[k]
end

-- [원본 색상] assets/people의 등록 GLB 10종에서 실제 baseColorTexture 픽셀 평균을 추출했다.
-- 텍스처 자체를 대체하지 않는다. 맵 없는 기본 회백색 수입본의 정확히 일치하는 메시 이름에만 사용.
-- 원본 텍스처의 무늬/색 편차는 RGB 평균으로 복원할 수 없으므로 실제 맵이 있으면 변경 금지.
local RESIDENT_SOURCE_COLORS = {
	outfit_korea_vest_male = {
		jeogori_tailored_cotton = Color3.fromRGB(39, 61, 97),
		left_crossover_facing = Color3.fromRGB(74, 100, 135),
		right_inner_facing = Color3.fromRGB(74, 100, 135),
		goreum_folded_knot = Color3.fromRGB(74, 100, 135),
		goreum_left_loop = Color3.fromRGB(74, 100, 135),
		goreum_right_loop = Color3.fromRGB(74, 100, 135),
		goreum_long_tail = Color3.fromRGB(74, 100, 135),
		goreum_short_tail = Color3.fromRGB(74, 100, 135),
		ivory_dongjeong_left = Color3.fromRGB(186, 183, 168),
		ivory_dongjeong_right = Color3.fromRGB(186, 183, 168),
		nape_collar = Color3.fromRGB(186, 183, 168),
		turned_hem = Color3.fromRGB(28, 44, 73),
	},
	outfit_korea_vest_female = {
		jeogori_tailored_cotton = Color3.fromRGB(55, 84, 72),
		left_crossover_facing = Color3.fromRGB(115, 53, 57),
		right_inner_facing = Color3.fromRGB(115, 53, 57),
		goreum_folded_knot = Color3.fromRGB(115, 53, 57),
		goreum_left_loop = Color3.fromRGB(115, 53, 57),
		goreum_right_loop = Color3.fromRGB(115, 53, 57),
		goreum_long_tail = Color3.fromRGB(115, 53, 57),
		goreum_short_tail = Color3.fromRGB(115, 53, 57),
		ivory_dongjeong_left = Color3.fromRGB(184, 181, 167),
		ivory_dongjeong_right = Color3.fromRGB(184, 181, 167),
		nape_collar = Color3.fromRGB(184, 181, 167),
		turned_hem = Color3.fromRGB(46, 66, 56),
	},
	outfit_japan_vest_male = {
		tailored_kosode_cotton_panels = Color3.fromRGB(54, 70, 120),
		inner_crossed_collar = Color3.fromRGB(210, 190, 130),
		outer_left_over_right_collar = Color3.fromRGB(41, 52, 89),
		rear_neck_facing = Color3.fromRGB(41, 52, 89),
		lower_overlap_seam = Color3.fromRGB(41, 52, 89),
		narrow_kaku_obi = Color3.fromRGB(70, 100, 80),
	},
	outfit_japan_vest_female = {
		tailored_kosode_cotton_panels = Color3.fromRGB(150, 52, 60),
		inner_crossed_collar = Color3.fromRGB(210, 190, 130),
		outer_left_over_right_collar = Color3.fromRGB(111, 39, 48),
		rear_neck_facing = Color3.fromRGB(111, 39, 48),
		lower_overlap_seam = Color3.fromRGB(111, 39, 48),
		wide_obi = Color3.fromRGB(203, 178, 113),
	},
	outfit_china_vest_male = {
		male_tailored_cotton_shell = Color3.fromRGB(53, 59, 89),
		low_standing_neck_band = Color3.fromRGB(32, 34, 44),
		asymmetric_side_fastening_facing = Color3.fromRGB(32, 34, 44),
		bound_long_hem = Color3.fromRGB(32, 34, 44),
		inner_placket_edge = Color3.fromRGB(180, 172, 144),
		cloth_knot_0 = Color3.fromRGB(102, 46, 39),
		cloth_knot_1 = Color3.fromRGB(102, 46, 39),
		cloth_knot_2 = Color3.fromRGB(102, 46, 39),
		cloth_knot_3 = Color3.fromRGB(102, 46, 39),
	},
	outfit_china_vest_female = {
		female_tailored_cotton_shell = Color3.fromRGB(45, 95, 109),
		crossed_red_facing = Color3.fromRGB(175, 47, 43),
		short_jacket_woven_hem = Color3.fromRGB(175, 47, 43),
		fine_woven_collar_border = Color3.fromRGB(177, 143, 73),
		small_fabric_fastener_0 = Color3.fromRGB(177, 143, 73),
		small_fabric_fastener_1 = Color3.fromRGB(177, 143, 73),
		small_fabric_fastener_2 = Color3.fromRGB(177, 143, 73),
		inner_left_collar = Color3.fromRGB(180, 172, 144),
	},
	hair_korea_female = {
		hair_trim_0_wood_binyeo = Color3.fromRGB(82, 50, 30),
		hair_fiber_1_nape_chignon = Color3.fromRGB(212, 212, 212),
		hair_fiber_2_swept_scalp = Color3.fromRGB(212, 212, 212),
	},
	hair_korea_male = {
		hair_fiber_0_sangtu = Color3.fromRGB(212, 212, 212),
		hair_fiber_1_swept_scalp = Color3.fromRGB(212, 212, 212),
	},
	acc_korea_gat = {
		gat_woven_crown = Color3.fromRGB(39, 36, 35),
		gat_curved_brim = Color3.fromRGB(39, 36, 35),
		gat_silk_rim = Color3.fromRGB(30, 27, 26),
		gat_crown_binding = Color3.fromRGB(30, 27, 26),
	},
	acc_korea_sakkat = {
		sakkat_bamboo_shell = Color3.fromRGB(160, 129, 75),
		sakkat_bound_bamboo_rim = Color3.fromRGB(114, 84, 48),
		sakkat_woven_cap_binding = Color3.fromRGB(114, 84, 48),
	},
}

-- 등록 번호와 복제 셸만으로는 착용 준비가 끝난 것이 아니다.
local function residentWearableReady(candidate, forHead)
	if not candidate or not (candidate:IsA("Model") or candidate:IsA("Accessory")) then return false end
	local count, visible = 0, false
	for _, part in candidate:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
			if count > 12 then return false end
			if forHead then
				if Pose.ResidentHeadwear.visibleGeometry(part) then visible = true end
			elseif part.Transparency < 0.95 and part.LocalTransparencyModifier < 0.95 then visible = true end
		end
	end
	if not visible then return false end
	-- 등록 자산의 빈 경계·비정상 배율은 선택 전에 제외한다. 기존 문화권/성별 공용 복식이
	-- 살아 있는 경우 그대로 유지되고 불량 후보로 교체하지 않는다.
	if candidate:IsA("Accessory") then
		local handle = candidate:FindFirstChild("Handle")
		return handle ~= nil and handle:IsA("BasePart") and count == 1
			and handle.Size.X >= 0.01 and handle.Size.Y >= 0.01 and handle.Size.Z >= 0.01
	end
	local _, ext = candidate:GetBoundingBox()
	local scale = candidate:GetScale()
	return ext.X >= 0.01 and ext.Y >= 0.01 and ext.Z >= 0.01
		and ext.X < math.huge and ext.Y < math.huge and ext.Z < math.huge
		and scale > 0 and scale < math.huge
end

-- [Osaka run 51515662060] Native male chonmage is authored about the head origin.
-- Source hair_japan_male 104774819832100 / SHA256 25cbc2733b6d3a0c18212b7dc34411ebd129410508c14d7144bb1aa1c80b560b.
-- Generic bun crown alignment plus 10% overfill intersects the face plane; fit this exact
-- four-part source about its temple envelope instead. Never move an unknown imported model.
function Pose.osakaMaleHairApplicable(model, assetName, assetId)
	local age = model:GetAttribute("Age")
	return assetName == "hair_japan_male" and assetId == 104774819832100
		and model:GetAttribute("AppearancePortId") == "osaka" and model:GetAttribute("AppearanceCulture") == "japan"
		and model:GetAttribute("AppearanceGender") == "male" and (age == "adult" or age == "elder")
		and model:GetAttribute("MareOfficialRigJoints") == 52
end
-- PortScene.villager also creates ordinary male residents with no Age attribute.
-- The exact wrong import is invalid on either rig: its ID/mesh/texture identity does
-- not depend on body scale. Keep the four-part authored geometry fit above restricted
-- to known adult/elder 52-joint residents; only rejection gets the missing-age scope.
function Pose.osakaWrongHairScope(model, assetName, assetId)
	local age = model:GetAttribute("Age")
	return assetName == "hair_japan_male" and assetId == 104774819832100
		and model:GetAttribute("AppearancePortId") == "osaka" and model:GetAttribute("AppearanceCulture") == "japan"
		and model:GetAttribute("AppearanceGender") == "male" and (age == nil or age == "adult" or age == "elder")
end
-- Studio run 51519960567 step 61: an imported single white wrap, not the authored four-part chonmage.
-- Reject only the observed exact mesh/texture pair, never a corrected import carrying the same model ID.
function Pose.osakaWrongHairImport(candidate)
	if not candidate then return false end
	local found = nil
	for _, part in candidate:GetDescendants() do
		if part:IsA("MeshPart") then
			if found then return false end
			found = part
		end
	end
	return found ~= nil and found.Name == "AiPart1"
		and found.MeshId:match("(%d+)$") == "98723606038292"
		and found.TextureID:match("(%d+)$") == "131139081056317"
end
function Pose.osakaHairFallbackAttached(model)
	local head = model:FindFirstChild("Head")
	local scalp = model:FindFirstChild("HairScalp")
	if not (head and head:IsA("BasePart") and scalp and scalp:IsA("BasePart")) then return false end
	for _, joint in scalp:GetChildren() do
		if joint:IsA("WeldConstraint") and joint.Enabled and joint.Part0 == head and joint.Part1 == scalp then
			return true
		end
	end
	return false
end
function Pose.fitOsakaMaleHair(skin, parts, head)
	if #parts ~= 4 then return nil end
	-- Source part extents and centers normalized by the exact temple/nape extent.
	local expected = {
		hair_trim_0_hair_tie = { { .17349233, .08342658, .03658472 }, { -.00696501, .60796761, .13837824 } },
		hair_fiber_1_gathered_root = { { .16195154, .24494522, .28483130 }, { -.00514390, .54814379, .16289053 } },
		hair_fiber_2_folded_mage = { { .23478447, .44209432, .43122234 }, { -.00043214, .51676261, .07040566 } },
		hair_fiber_3_temple_nape_hair = { { 1, 1, 1 }, { 0, 0, 0 } },
	}
	local named = {}
	for _, part in parts do
		if not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= 0.95
			or part.LocalTransparencyModifier >= 0.95 or not expected[part.Name] or named[part.Name] then return nil end
		named[part.Name] = part
	end
	local temple = named.hair_fiber_3_temple_nape_hair
	local tie = named.hair_trim_0_hair_tie
	if not temple or not tie then return nil end
	local function headBounds(part)
		local cf = head.CFrame:ToObjectSpace(part.CFrame)
		local s = part.Size
		return cf.Position, Vector3.new(
			math.abs(cf.RightVector.X)*s.X + math.abs(cf.UpVector.X)*s.Y + math.abs(cf.LookVector.X)*s.Z,
			math.abs(cf.RightVector.Y)*s.X + math.abs(cf.UpVector.Y)*s.Y + math.abs(cf.LookVector.Y)*s.Z,
			math.abs(cf.RightVector.Z)*s.X + math.abs(cf.UpVector.Z)*s.Y + math.abs(cf.LookVector.Z)*s.Z)
	end
	local center, extent = headBounds(temple)
	if not (extent.X > .001 and extent.Y > .001 and extent.Z > .001)
		or math.abs(extent.Y/extent.X - .76604) > .04 or math.abs(extent.Z/extent.X - .91794) > .04 then return nil end
	local tieCenter = headBounds(tie)
	local direction = if tieCenter.Z-center.Z > 0 then 1 else -1
	-- Exact source tie is rear (+Z); all three relatives must match either authored or 180-degree import.
	for name, rule in expected do
		local p = named[name]
		if not p then return nil end
		local pos, size = headBounds(p)
		local delta = pos-center
		for index, axis in { "X", "Y", "Z" } do
			local observedSize = size[axis]/extent[axis]
			local observedCenter = delta[axis]/extent[axis]
			local expCenter = rule[2][index] * (if axis == "Y" then 1 else direction)
			if math.abs(observedSize-rule[1][index]) > .02 + rule[1][index]*.06
				or math.abs(observedCenter-expCenter) > .035 then return nil end
		end
	end
	local ratio = math.min(head.Size.X*1.02/extent.X, head.Size.Z*1.02/extent.Z)
	if not (ratio > .1 and ratio < 3) then return nil end
	if direction == -1 then skin:PivotTo(head.CFrame*CFrame.Angles(0, math.pi, 0)*head.CFrame:ToObjectSpace(skin:GetPivot())) end
	skin:ScaleTo(skin:GetScale()*ratio)
	center, extent = headBounds(temple)
	-- Restore original head-centered temple offset, not the topknot's overall bounding-box height.
	local desired = Vector3.new(extent.X*.00696779, extent.Y*.09663857, extent.Z*.01840395)
	skin:PivotTo(skin:GetPivot()+head.CFrame:VectorToWorldSpace(desired-center))
	local finalCenter, finalSize = headBounds(temple)
	tieCenter = headBounds(tie)
	if not (finalSize.X <= head.Size.X*1.025 and finalSize.Z <= head.Size.Z*1.025
		and tieCenter.Z-finalCenter.Z >= finalSize.Z*.08) then error("Osaka male hair exact fit failed") end
	return if direction == -1 then "source_centered_yaw180" else "source_centered"
end

-- Studio: 이 두 수입본의 뒤쪽 매듭/꼬리가 주민의 얼굴 정면으로 향했다.
-- 공용 원본과 다른 헤어를 건드리지 않고 주민 착용 좌표에서만 반전한다.
local RESIDENT_BACK_HAIR_YAW = {
	hair_sailor_ponytail = math.pi,
	-- hair_low_bun: 회전하면 얼굴 앞에 붙음(2026-12-24 실기기·Studio run 51478776093) → 회전 없음
}

local function residentOuterLayer(assetName)
	-- 공용·문화권·성별 재단의 겉조끼·외투·경비복은 한 상의 슬롯이다.
	-- 기본 전신복과 실제 어깨 갑옷은 별도 유지한다.
	for _, category in { "vest", "coat", "guard" } do
		if assetName == "outfit_" .. category
			or string.match(assetName, "^outfit_[%w]+_" .. category .. "$")
			or string.match(assetName, "^outfit_[%w]+_" .. category .. "_male$")
			or string.match(assetName, "^outfit_[%w]+_" .. category .. "_female$") then return true end
	end
	return false
end

-- 이미 생성된 R15 몹에 승인 실물 외형을 적용한다. People 지연 로드·거리 갱신을 같은 함수에서 처리한다.
-- 기존 R15 관절의 양쪽 부착점은 같은 관절을 나타낸다. 일부 수입 리그는 한 쪽만 남긴다.
-- 새 부착점/관절을 만들지 말고 정확한 이웃 부위에 달린 기존 부착점을 사용한다.
function Pose.residentJointAttachment(part, joint, other)
	for _, owner in { part, other } do
		if owner and owner:IsA("BasePart") then
			for _, child in owner:GetChildren() do
				if child.Name == joint .. "RigAttachment" and child.ClassName == "Attachment" then return child end
			end
		end
	end
	return nil
end

function Pose.residentNamedBone(parent, name, recursive)
	local found = nil
	for _, item in (if recursive then parent:GetDescendants() else parent:GetChildren()) do
		if item:IsA("Bone") and item.Name:lower() == name then
			if found then return nil, true end -- 정확한 이름도 중복이면 임의 선택하지 않는다.
			found = item
		end
	end
	return found, false
end

-- 등록 소매 원본의 정확한 같은 쪽 팔 관절만 쓴다. 수입된 중간 Bone은
-- 생략하지 않고 실제 휴식 좌표를 상위 Bone 로컬로 변환한다.
function Pose.residentSleeveDirection(assetId, bone, endpointName)
	if assetId ~= 85384087978869 and assetId ~= 98467700526160
		and assetId ~= 117971706311272 and assetId ~= 120732745103032 then return nil end
	if not bone or not bone:IsA("Bone") then return nil end
	local endpoint = Pose.residentNamedBone(bone, endpointName, true)
	if not endpoint then return nil end
	local owner = endpoint.Parent
	while owner and owner ~= bone and owner:IsA("Bone") do owner = owner.Parent end
	if owner ~= bone then return nil end
	local offset = bone.WorldCFrame:PointToObjectSpace(endpoint.WorldPosition)
	return if offset.Magnitude > 0.0001 then offset.Unit else nil
end

function Pose.residentHeadAttachmentReady(worn, head, ignoreLod)
	if not Pose.ResidentHeadwear.hasVisibleGeometry(worn, ignoreLod) then return false end
	if not worn:IsA("Accessory") then return true end
	local handle = worn:FindFirstChild("Handle")
	local weld = handle and handle:FindFirstChild("AccessoryWeld")
	return head ~= nil and weld ~= nil and weld:IsA("Weld") and weld.Enabled
		and ((weld.Part0 == handle and weld.Part1 == head) or (weld.Part0 == head and weld.Part1 == handle))
end

function Pose.residentSectionFit(skin, model, section, registeredId)
	local arms = section == "arms"
	if not arms and section ~= "legs" then return nil, "modular section unknown" end
	local leftName, rightName = if arms then "upperarm_l" else "thigh_l", if arms then "upperarm_r" else "thigh_r"
	local torso = model:FindFirstChild(if arms then "UpperTorso" else "LowerTorso")
	local leftPart = model:FindFirstChild(if arms then "LeftUpperArm" else "LeftUpperLeg")
	local rightPart = model:FindFirstChild(if arms then "RightUpperArm" else "RightUpperLeg")
	if not (torso and torso:IsA("BasePart") and leftPart and leftPart:IsA("BasePart")
		and rightPart and rightPart:IsA("BasePart")) then return nil, "modular " .. section .. " R15 parts missing" end
	local left = Pose.residentJointAttachment(leftPart, if arms then "LeftShoulder" else "LeftHip", torso)
	local right = Pose.residentJointAttachment(rightPart, if arms then "RightShoulder" else "RightHip", torso)
	if not left or not right then
		return nil, "modular " .. section .. (if not left then " R15 left attachment missing" else " R15 right attachment missing")
	end
	local targetSpan = right.WorldPosition - left.WorldPosition
	if targetSpan.Magnitude < 0.0001 or targetSpan.Unit:Cross(torso.CFrame.UpVector).Magnitude < 0.001 then
		return nil, "modular " .. section .. " R15 span invalid"
	end
	local foundPair = false
	-- 등록 원본 소매 4종만 동일 골격이 여러 MeshPart로 나뉜 경우를 검사한다.
	-- 원본 관절, 직접 연결된 팔꿈치, 공통 골격 위치와 방향이 모두 일치해야 한다.
	local splitSleeve = arms and (registeredId == 85384087978869 or registeredId == 98467700526160
		or registeredId == 117971706311272 or registeredId == 120732745103032)
	local splitLeft, splitRight = {}, {}
	for _, mesh in skin:GetDescendants() do
		if mesh:IsA("MeshPart") and mesh.Transparency < 0.95 and mesh.LocalTransparencyModifier < 0.95 then
			local source = {}
			for _, bone in mesh:GetDescendants() do
				if bone:IsA("Bone") then
					local key = bone.Name:lower()
					-- 같은 이름이 섞인 관계없는 뼈를 접합 기준으로 선택하지 않는다.
					if source[key] == nil then source[key] = bone else source[key] = false end
				end
			end
			local a, b = source[leftName], source[rightName]
			local pelvis, spine, root = source.pelvis, source.spine_03, source.root
			-- The four registered sleeves weight spine_02 and spine_03, but not pelvis.
			-- Use the actual surviving spine chain if import omitted the unweighted pelvis.
			local base = pelvis
			if splitSleeve and source.pelvis == nil and spine and source.spine_02 and spine.Parent == source.spine_02 then
				base = source.spine_02
			end
			local up = if base and spine then spine.WorldPosition - base.WorldPosition
				elseif pelvis and root then pelvis.WorldPosition - root.WorldPosition else Vector3.zero
			if a and b then
				foundPair = true
				local axis = b.WorldPosition - a.WorldPosition
				if axis.Magnitude >= 0.0001 and up.Magnitude >= 0.001 and axis.Unit:Cross(up.Unit).Magnitude >= 0.001 then
					return { left = a, right = b, up = up.Unit, targetLeft = left, targetRight = right,
						targetUp = torso.CFrame.UpVector, ratio = targetSpan.Magnitude / axis.Magnitude }
				end
			elseif splitSleeve and base and spine and up.Magnitude >= 0.001 then
				-- 뼈 이름만 맞는 관계없는 메시를 합치지 않는다. 말단은 이후 기존 바인딩에서도 확인한다.
				if a and source[rightName] == nil and source.lowerarm_l
					and Pose.residentSleeveDirection(registeredId, a, "lowerarm_l") then
					table.insert(splitLeft, { shoulder = a, base = base, spine = spine })
				elseif b and source[leftName] == nil and source.lowerarm_r
					and Pose.residentSleeveDirection(registeredId, b, "lowerarm_r") then
					table.insert(splitRight, { shoulder = b, base = base, spine = spine })
				end
			end
		end
	end
	if not foundPair and #splitLeft == 1 and #splitRight == 1 then
		local l, r = splitLeft[1], splitRight[1]
		local up = l.spine.WorldPosition - l.base.WorldPosition
		local axis = r.shoulder.WorldPosition - l.shoulder.WorldPosition
		local tolerance = math.max(0.00001, up.Magnitude * 0.001)
		local sameRig = (l.base.WorldPosition - r.base.WorldPosition).Magnitude <= tolerance
			and (l.spine.WorldPosition - r.spine.WorldPosition).Magnitude <= tolerance
			and l.base.WorldCFrame.UpVector:Dot(r.base.WorldCFrame.UpVector) >= 0.999
			and l.base.WorldCFrame.RightVector:Dot(r.base.WorldCFrame.RightVector) >= 0.999
			and l.spine.WorldCFrame.UpVector:Dot(r.spine.WorldCFrame.UpVector) >= 0.999
			and l.spine.WorldCFrame.RightVector:Dot(r.spine.WorldCFrame.RightVector) >= 0.999
		if sameRig and axis.Magnitude >= 0.0001 and up.Magnitude >= 0.001
			and axis.Unit:Cross(up.Unit).Magnitude >= 0.001 then
			return { left = l.shoulder, right = r.shoulder, up = up.Unit, targetLeft = left, targetRight = right,
				targetUp = torso.CFrame.UpVector, ratio = targetSpan.Magnitude / axis.Magnitude }
		end
	end
	return nil, "modular " .. section .. (if foundPair then " source orientation invalid" else " source joint pair missing")
end

-- Studio Osaka/Istanbul showed the same exact common skinned trouser cutting through
-- the dyed R15 trousers (run 51532906352). The complete dyed base is a safer fallback
-- until the native national garment is ready. Do not touch skirts or other sources.
function Pose.osakaIstanbulFallbackTrouser(model)
	local port = model:GetAttribute("AppearancePortId")
	local year, age = model:GetAttribute("AppearanceYear"), model:GetAttribute("Age")
	if (port ~= "osaka" and port ~= "istanbul") or type(year) ~= "number" or year < 1500 or year >= 1800
		or age == "child" or AssetIds["People/male_peasant_legs"] ~= 82904893362507 then return nil end
	if model:FindFirstChild("ResidentSkinGarment") then return nil end
	local layer = model:FindFirstChild("R15Asset_male_peasant_legs_UpperTorso")
	if not layer then return nil end
	local mesh
	for _, piece in layer:GetDescendants() do
		if piece:IsA("MeshPart") and piece.MeshId ~= "" then
			if mesh or piece.Name ~= "Male_Peasant_Legs" then return nil end
			mesh = piece
		end
	end
	return if mesh and mesh:FindFirstChildWhichIsA("Bone", true) then mesh else nil
end

function Pose.restoreOsakaIstanbulTrouser(model)
	local mesh = Pose.osakaIstanbulFallbackTrouser(model)
	local previous = mesh and mesh:GetAttribute("MareBeforeOsakaIstanbulTrouser")
	if mesh and type(previous) == "number" then
		if mesh.LocalTransparencyModifier == 1 then mesh.LocalTransparencyModifier = previous end
		mesh:SetAttribute("MareBeforeOsakaIstanbulTrouser", nil)
	end
end

function Pose.suppressOsakaIstanbulTrouser(model)
	local mesh = Pose.osakaIstanbulFallbackTrouser(model)
	if not mesh or mesh.Transparency >= 0.95 or mesh.LocalTransparencyModifier >= 0.95 then return end
	local tint = model:GetAttribute("NpcTrouserTint")
	if typeof(tint) ~= "Color3" then return end
	for _, name in { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg", "LowerTorso" } do
		local limb = model:FindFirstChild(name)
		local expected = if name == "LowerTorso" then tint:Lerp(Color3.fromRGB(70, 41, 24), 0.68) else tint
		if not limb or not limb:IsA("MeshPart") or limb.MeshId == "" or limb.Color ~= expected
			or limb.Transparency >= 0.95 or limb.LocalTransparencyModifier >= 0.95 then return end
	end
	mesh:SetAttribute("MareBeforeOsakaIstanbulTrouser", mesh.LocalTransparencyModifier)
	mesh.LocalTransparencyModifier = 1
end

-- [등록 원본 확인] 이 네 바지의 calf에는 실제 가중치가 있지만 foot에는 없다.
-- 원본의 좌우 foot 오프셋은 모두 calf 로컬 +Y다. 수입에서 쓰지 않는 foot만
-- 빠진 경우에 한해, 실제 thigh→calf 방향과도 맞는 동일한 축을 사용한다.
function Pose.residentPantsRestDirection(assetId, bone, child)
	local approved = assetId == 82904893362507 or assetId == 135589231106399
		or assetId == 119198444947608 or assetId == 108322761624993
	if not bone or not bone:IsA("Bone") then return nil end
	-- 등록 바지의 실제 같은 쪽 하위 관절을 사용한다. 중간 Bone이 남은 수입본도
	-- 실재하는 후손의 월드 휴식 좌표를 상위 Bone 로컬 좌표로 변환한다.
	local name = bone.Name:lower()
	local thighSide, calfSide = name:match("^thigh_([lr])$"), name:match("^calf_([lr])$")
	if approved and (thighSide or calfSide) then
		local endpointName = if thighSide then "calf_" .. thighSide else "foot_" .. calfSide
		local endpoint, ambiguous = Pose.residentNamedBone(bone, endpointName, true)
		if ambiguous then return nil end
		if endpoint then
			local owner = endpoint.Parent
			while owner and owner ~= bone and owner:IsA("Bone") do owner = owner.Parent end
			if owner ~= bone then return nil end
			local offset = bone.WorldCFrame:PointToObjectSpace(endpoint.WorldPosition)
			return if offset.Magnitude > 0.0001 then offset.Unit else nil
		end
		-- 실제 말단 이름이 하나도 없을 때만 기존 원본 축 보정을 검토한다.
		child = nil
	end
	if child then
		return if child:IsA("Bone") and child.CFrame.Position.Magnitude > 0.0001 then child.CFrame.Position.Unit else nil
	end
	if not approved then return nil end
	local side = calfSide
	if not side then return nil end
	local parent = bone.Parent
	-- 승인 원본에서만 보조 Bone을 지나 실제로 이어지는 허벅지를 찾는다.
	while parent and parent:IsA("Bone") and parent.Name:lower() ~= "thigh_" .. side do
		if parent.Name:lower():match("^thigh_[lr]$") then return nil end
		parent = parent.Parent
	end
	if not parent or not parent:IsA("Bone") then return nil end
	local shin = bone.WorldPosition - parent.WorldPosition
	if shin.Magnitude < 0.0001 or shin.Unit:Dot(bone.WorldCFrame.UpVector) < 0.9 then return nil end
	return Vector3.yAxis
end

function Pose.residentSectionFrame(left, right, up)
	local x = (right - left).Unit
	local z = x:Cross(up).Unit
	return CFrame.fromMatrix((left + right) * 0.5, x, z:Cross(x), z)
end

-- Only the exact port/culture combinations approved for national resident shoes.
function Pose.residentExactShoeNation(portId, culture, year)
	if type(portId) ~= "string" or type(year) ~= "number" or year < 1500 or year >= 1800
		or (culture ~= "iberia" and culture ~= "nordic" and culture ~= "colonial") then return nil end
	local port = require(script.Parent.Ports).Ports[portId]
	local country = port and port.country
	-- Madeira and the Azores have distinct Ports entries under Portugal in Nations.
	if culture == "iberia" and (country == "portugal" or country == "madeira" or country == "azores") then
		return "portugal"
	elseif culture == "nordic" and (country == "denmark" or country == "sweden") then
		return country
	elseif culture == "colonial" and country == "new_spain" then
		return country
	end
	return nil
end

-- Exact start-port footwear: never borrow a neighboring nation when the port is known.
local RESIDENT_SHOE_COUNTRIES = { england=true, france=true, netherlands=true, portugal=true, spain=true,
 venice=true, sweden=true, denmark=true, ottoman=true, swahili=true, malabar=true, china=true,
 korea=true, japan=true, new_spain=true }
local RESIDENT_WESTERN_BOOT_COUNTRIES = { england=true, france=true, netherlands=true, portugal=true,
 spain=true, venice=true, sweden=true, denmark=true }
function Pose.residentShoeNation(country, culture, year)
 if type(year) ~= "number" or year < 1500 or year >= 1800 then return nil end
 if country == "madeira" or country == "azores" then country = "portugal" end
 if country ~= nil then return if RESIDENT_SHOE_COUNTRIES[country] then country else nil end
 return ({ britain="england", france="france", hanse="netherlands", iberia="spain", italy="venice",
  ottoman="ottoman", malabar="malabar", swahili="swahili", china="china", korea="korea", japan="japan" })[culture]
end
function Pose.residentWesternWorkBoots(nation, profile, profession)
 return RESIDENT_WESTERN_BOOT_COUNTRIES[nation] == true and
  (string.find(profile, "citizen_guard_", 1, true) == 1 or profession == "guard" or profession == "royal_guard"
   or profession == "royal_gate_guard" or profession == "royal_ceremonial_guard" or profession == "royal_light_cavalry")
end

-- These national extras were authored as one rigid GLB per foot. A combined
-- skinned pair (or an empty imported shell) must never enter this fitting path.
function Pose.residentRigidNationalShoeReady(source, foot)
	if not (foot and foot:IsA("BasePart") and source and source:IsA("Model") and source.Archivable
		and residentWearableReady(source)) then return false end
	local realMesh = false
	for _, item in source:GetDescendants() do
		if item:IsA("Bone") or item:IsA("Accessory") then return false end
		if item:IsA("MeshPart") and item.MeshId ~= "" and item.Transparency < 0.95 and item.LocalTransparencyModifier < 0.95 then
			realMesh = true
		end
	end
	return realMesh
end

-- Exact approved Japanese sandal GLBs (four unique source slots per foot).
-- Their material factors are warm brown; the Studio import lost them to engine grey.
-- Do not reclassify other shoes or recolor authored maps/variants.
function Pose.restoreResidentJapaneseShoeColors(assetName, registeredId, boneName, parts)
	local left = assetName == "captain_source_captain_japan_shoe_left" and registeredId == 94496862499408 and boneName == "LeftLowerLeg"
	local right = assetName == "captain_source_captain_japan_shoe_right" and registeredId == 88174656520582 and boneName == "RightLowerLeg"
	if not (left or right) then return end
	local slots = {
		{ node = "Footwear sole", mesh = if left then "Footwear sole.022" else "Footwear sole.023", rgb = {143, 121, 86} },
		{ node = "Footwear upper", mesh = if left then "Footwear upper.022" else "Footwear upper.023", rgb = {177, 151, 108} },
		{ node = "Woven instep binding", mesh = if left then "Woven instep binding.026" else "Woven instep binding.028", rgb = {189, 162, 116} },
		{ node = "Woven instep binding.001", mesh = if left then "Woven instep binding.027" else "Woven instep binding.029", rgb = {143, 121, 86} },
	}
	local identified = {}
	for _, piece in parts do
		if not (piece:IsA("MeshPart") and piece.MeshId ~= "") then continue end
		local found = false
		for i, slot in slots do
			if piece.Name == slot.node or piece.Name == slot.mesh then
				if identified[i] then return end
				identified[i], found = piece, true
				break
			end
		end
		if not found then return end
	end
	for i = 1, #slots do if not identified[i] then return end end
	for i, piece in identified do
		local raw = piece.Color
		local gray = math.abs(raw.R - 163/255) <= 1/255 and math.abs(raw.G - 162/255) <= 1/255 and math.abs(raw.B - 165/255) <= 1/255
		local white = raw.R >= .94 and raw.G >= .94 and raw.B >= .94
		if not (gray or white) or piece.TextureID ~= "" or piece.MaterialVariant ~= ""
			or piece:FindFirstChildOfClass("SurfaceAppearance") then continue end
		local textured = false
		for _, child in piece:GetChildren() do
			if (child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "" then textured = true; break end
			if child:IsA("SpecialMesh") and child.TextureId ~= "" then textured = true; break end
		end
		if not textured then
			local rgb = slots[i].rgb
			piece.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
	end
end

-- Istanbul #4997: the exact four-piece v2 slippers were gray and smaller than
-- the unchanged native foot. Both original GLBs share SHA256 b715ff9d...becd75.
-- Keep the toe curl, vertical seat and native feet; only the known shoe's
-- horizontal footprint is fitted, and only unmapped default gray is restored.
function Pose.residentOttomanShoeSlots(assetName, registeredId, boneName)
	local left = assetName == "captain_source_captain_ottoman_shoe_left_v2" and registeredId == 80393399446575 and boneName == "LeftLowerLeg"
	local right = assetName == "captain_source_captain_ottoman_shoe_right_v2" and registeredId == 117217714025488 and boneName == "RightLowerLeg"
	if not (left or right) then return nil end
	return {
		["Sole"] = { if left then "107790477365654" else "86467594022098", {162, 142, 76}, {.164,.016,.304} },
		["Upper"] = { if left then "126694563194665" else "73422785122182", {231, 203, 111}, {.160,.069,.300} },
		["Upturned toe"] = { if left then "124779554459314" else "86848595925233", {231, 203, 111}, {.044,.08140854,.07961233} },
		["Toe stitch"] = { if left then "79178588901045" else "78712621954840", {239, 218, 144}, {.10617395,.02141161,.04113829} },
	}
end
function Pose.fitResidentOttomanShoe(assetName, registeredId, boneName, foot, parts, clearance)
	local slots = Pose.residentOttomanShoeSlots(assetName,registeredId,boneName)
	if not slots or not foot or not foot:IsA("BasePart") or #parts ~= 4 then return end
	local identified = {}
	for _, part in parts do
		if not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= .95 then return end
		local slot = slots[part.Name]
		local meshId = tostring(part.MeshId):match("^rbxassetid://(%d+)$") or tostring(part.MeshId):match("[?&]id=(%d+)")
		if not slot or meshId ~= slot[1] or identified[part.Name] then return end
		identified[part.Name] = part
	end
	-- Use the sole footprint, not the longer upturned toe's full envelope.
	-- #4997 sole was .594 x 1.101 versus native foot 1.014 x 1.534.
	local sole = identified.Sole
	local soleFrame = foot.CFrame:ToObjectSpace(sole.CFrame)
	local frames, aligned = {}, true
	for _, part in identified do
		local frame = foot.CFrame:ToObjectSpace(part.CFrame)
		if math.abs(frame.RightVector.X) < .999 or math.abs(frame.UpVector.Y) < .999
			or math.abs(frame.LookVector.Z) < .999 then aligned = false end
		frames[part] = frame
	end
	local fitted = false
	if aligned and sole.Size.X > 0 and sole.Size.Z > 0 then
		local sx = math.max(1, foot.Size.X * (clearance or 1.04) / sole.Size.X)
		local sz = math.max(1, foot.Size.Z * (clearance or 1.02) / sole.Size.Z)
		-- Bound measured stretch; very different imports keep the original fit.
		if sx <= 1.85 and sz <= 1.85 and math.max(sx,sz) / math.min(sx,sz) <= 1.30 then
			for part, frame in frames do
				local p = frame.Position
				part.Size = Vector3.new(part.Size.X * sx, part.Size.Y, part.Size.Z * sz)
				part.CFrame = foot.CFrame * CFrame.new((p.X-soleFrame.Position.X)*sx, p.Y, (p.Z-soleFrame.Position.Z)*sz) * frame.Rotation
			end
			sole:SetAttribute("MareOttomanFootprintFitted", true)
			fitted = true
		end
	end
	-- The source's linear material factors converted to sRGB; preserve existing
	-- authored colors, texture maps, decals, material variants and any custom dye.
	for name, part in identified do
		local raw = part.Color
		local gray = math.abs(raw.R - 163/255) <= 1/255 and math.abs(raw.G - 162/255) <= 1/255 and math.abs(raw.B - 165/255) <= 1/255
		if not gray or part.TextureID ~= "" or part.MaterialVariant ~= "" or part:FindFirstChildOfClass("SurfaceAppearance") then continue end
		local textured = false
		for _, child in part:GetChildren() do
			if (child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "" then textured = true; break end
			if child:IsA("SpecialMesh") and child.TextureId ~= "" then textured = true; break end
		end
		if not textured then
			local rgb = slots[name][2]
			part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
	end
	return fitted
end

-- #5005: BodyWidth/DepthScale settled after the original slipper mount.
-- Only the exact already-complete female Istanbul pair is considered during an
-- existing outfit refresh. Confirm the live foot size twice; never move a welded
-- shoe, the foot itself or the previous pair while preparing both replacements.
function Pose.refitResidentOttomanShoePair(model)
	if model:GetAttribute("AppearancePortId") ~= "istanbul" or model:GetAttribute("AppearanceCulture") ~= "ottoman"
		or model:GetAttribute("AppearanceGender") ~= "female" or model:GetAttribute("Age") ~= "adult"
		or model:GetAttribute("MareOfficialRigJoints") ~= 52 then return end
	local sides = {
		{ asset="captain_source_captain_ottoman_shoe_left_v2", id=80393399446575, limb="LeftLowerLeg", foot="LeftFoot" },
		{ asset="captain_source_captain_ottoman_shoe_right_v2", id=117217714025488, limb="RightLowerLeg", foot="RightFoot" },
	}
	local function mountedParts(worn, foot, slots)
		if not (worn and worn:IsA("Model") and worn.Archivable and foot and foot:IsA("BasePart")) then return nil end
		local parts, seen, weldCount = {}, {}, 0
		for _, node in worn:GetDescendants() do
			if node:IsA("BasePart") then
				local spec = slots[node.Name]
				local meshId = node:IsA("MeshPart") and (tostring(node.MeshId):match("^rbxassetid://(%d+)$") or tostring(node.MeshId):match("[?&]id=(%d+)"))
				if not (spec and meshId == spec[1] and not seen[node.Name] and node.Archivable
					and node.Transparency < .95 and not node.Anchored and node.Massless
					and not node.CanCollide and not node.CanTouch and not node.CanQuery) then return nil end
				local aligned = foot.CFrame:ToObjectSpace(node.CFrame)
				if math.abs(aligned.RightVector.X) < .999 or math.abs(aligned.UpVector.Y) < .999
					or math.abs(aligned.LookVector.Z) < .999 then return nil end
				seen[node.Name] = node
				table.insert(parts,node)
			elseif node:IsA("WeldConstraint") then
				if not node.Enabled or node.Part0 ~= foot or node.Part1 ~= node.Parent
					or not node.Part1 or not node.Part1:IsDescendantOf(worn) then return nil end
				weldCount += 1
			elseif node:IsA("JointInstance") or node:IsA("Constraint") or node:IsA("Bone") then
				return nil
			end
		end
		if #parts ~= 4 or weldCount ~= 4 then return nil end
		for _, p in parts do
			local count = 0
			for _, node in p:GetChildren() do
				if node:IsA("WeldConstraint") and node.Enabled and node.Part0 == foot and node.Part1 == p then count += 1 end
			end
			if count ~= 1 then return nil end
		end
		local sole = seen.Sole
		if not sole or sole:GetAttribute("MareOttomanFootprintFitted") ~= true then return nil end
		return parts, sole
	end
	local observed, needs = {}, false
	for _, side in sides do
		if AssetIds["People/"..side.asset] ~= side.id then return end
		local name = "R15Asset_"..side.asset.."_"..side.limb
		local old = model:FindFirstChild(name)
		local foot = model:FindFirstChild(side.foot)
		local slots = Pose.residentOttomanShoeSlots(side.asset,side.id,side.limb)
		local parts, sole = mountedParts(old,foot,slots)
		if not parts or not sole or not foot or not foot:IsA("BasePart") then return end
		if sole.Size.X <= 0 or sole.Size.Y <= 0 or sole.Size.Z <= 0 then return end
		-- Original authored sole is .164 x .016 x .304. Its unchanged vertical
		-- scale yields the cumulative horizontal shape limit, not a fresh budget.
		local scale = sole.Size.Y/.016
		local sx = math.max(1,foot.Size.X*1.02/sole.Size.X)
		local sz = math.max(1,foot.Size.Z*1.02/sole.Size.Z)
		local totalX = sole.Size.X*sx/(.164*scale)
		local totalZ = sole.Size.Z*sz/(.304*scale)
		if sx > 1.12 or sz > 1.12 or totalX > 1.85 or totalZ > 1.85
			or math.max(totalX,totalZ)/math.min(totalX,totalZ) > 1.30 then return end
		-- Confirm the same authored horizontal and vertical proportions after the
		-- first fit. Do not amplify an already deformed or substituted mesh.
		for _, p in parts do
			local dims = slots[p.Name][3]
			if math.abs((p.Size.X/sole.Size.X)/(dims[1]/.164)-1) > .035
				or math.abs((p.Size.Y/sole.Size.Y)/(dims[2]/.016)-1) > .035
				or math.abs((p.Size.Z/sole.Size.Z)/(dims[3]/.304)-1) > .035 then return end
		end
		needs = needs or sole.Size.X < foot.Size.X*.99 or sole.Size.Z < foot.Size.Z*.99
		table.insert(observed,string.format("%.3f/%.3f/%.3f:%.3f/%.3f/%.3f",
			foot.Size.X,foot.Size.Y,foot.Size.Z,sole.Size.X,sole.Size.Y,sole.Size.Z))
		side.name,side.old,side.currentFoot,side.slots = name,old,foot,slots
	end
	if not needs then return end
	local signature = table.concat(observed,";")
	if model:GetAttribute("NpcOttomanShoeRefitAttempt") == signature then return end
	local at = os.clock()
	if model:GetAttribute("NpcOttomanShoeRefitProbe") ~= signature then
		model:SetAttribute("NpcOttomanShoeRefitProbe",signature)
		model:SetAttribute("NpcOttomanShoeRefitProbeAt",at)
		return
	end
	local seenAt = model:GetAttribute("NpcOttomanShoeRefitProbeAt")
	if type(seenAt) ~= "number" or at-seenAt < .20 then return end
	-- No timed loop: a normal subsequent outfit refresh provides the second
	-- observation. Only one attempt is made for each exact measured pair.
	model:SetAttribute("NpcOttomanShoeRefitAttempt",signature)
	local staged = {}
	local ok, completed = pcall(function()
		for _, side in sides do
			local copy = side.old:Clone()
			copy.Name = side.name.."_PendingLiveFit"
			table.insert(staged,copy)
			local pieces = {}
			for _, node in copy:GetDescendants() do
				if node:IsA("WeldConstraint") then node:Destroy()
				elseif node:IsA("BasePart") then table.insert(pieces,node) end
			end
			-- Clone remains outside the scene while coordinates are changed.
			if not Pose.fitResidentOttomanShoe(side.asset,side.id,side.limb,side.currentFoot,pieces,1.02) then return false end
			for _, p in pieces do
				local weld = Instance.new("WeldConstraint")
				weld.Part0,weld.Part1,weld.Parent = side.currentFoot,p,p
			end
		end
		-- Recheck both originals/feet before mounting either candidate.
		for i, side in sides do
			if side.old.Parent ~= model or side.currentFoot.Parent ~= model
				or model:FindFirstChild(side.name) ~= side.old then return false end
			local copy = staged[i]
			copy.Parent = model
			if not mountedParts(copy,side.currentFoot,side.slots) then return false end
		end
		return true
	end)
	if not ok or not completed then
		for _, copy in staged do copy:Destroy() end
		model:SetAttribute("NpcOttomanShoeRefitResult","previous_pair_retained")
		return
	end
	for i, side in sides do
		side.old:Destroy()
		staged[i].Name = side.name
	end
	model:SetAttribute("NpcOttomanShoeRefitResult","paired_v2_live_fit")
end

-- Keep a rigid common boot in the same foot-local frame even when a template arrives mid-stride.
-- The two authored ankle attachments give the neutral shin frame without moving the rig.
function Pose.residentBootRestLegFrame(lowerLeg, foot)
	local ankle = if lowerLeg.Name == "LeftLowerLeg" and foot.Name == "LeftFoot" then "LeftAnkle"
		elseif lowerLeg.Name == "RightLowerLeg" and foot.Name == "RightFoot" then "RightAnkle" else nil
	if not ankle then return lowerLeg.CFrame end
	local legJoint = Pose.residentJointAttachment(lowerLeg, ankle)
	local footJoint = Pose.residentJointAttachment(foot, ankle)
	if not legJoint or not footJoint then return lowerLeg.CFrame end
	return foot.CFrame * footJoint.CFrame * legJoint.CFrame:Inverse()
end

-- Register the already-fitted garment with the same local frame driver used
-- when it is first mounted. This does not clone parts or alter the R15 rig.
function Pose.bindResidentSkin(skin, model, parts, section, sectionFit, rigFit, registeredId)
	local bindings, bound = {}, {}
	for _, names in {
		{ "upperarm_l", "lowerarm_l", "LeftUpperArm", "LeftShoulder", "LeftElbow" },
		{ "lowerarm_l", "hand_l", "LeftLowerArm", "LeftElbow", "LeftWrist" },
		{ "hand_l", "middle_01_l", "LeftHand", "LeftWrist" },
		{ "upperarm_r", "lowerarm_r", "RightUpperArm", "RightShoulder", "RightElbow" },
		{ "lowerarm_r", "hand_r", "RightLowerArm", "RightElbow", "RightWrist" },
		{ "hand_r", "middle_01_r", "RightHand", "RightWrist" },
		{ "thigh_l", "calf_l", "LeftUpperLeg", "LeftHip", "LeftKnee" },
		{ "calf_l", "foot_l", "LeftLowerLeg", "LeftKnee", "LeftAnkle" },
		{ "foot_l", "ball_l", "LeftFoot", "LeftAnkle", nil, -Vector3.zAxis },
		{ "thigh_r", "calf_r", "RightUpperLeg", "RightHip", "RightKnee" },
		{ "calf_r", "foot_r", "RightLowerLeg", "RightKnee", "RightAnkle" },
		{ "foot_r", "ball_r", "RightFoot", "RightAnkle", nil, -Vector3.zAxis },
	} do
		-- 분리 소매/바지는 실제 옷을 움직이는 자기 부위만 연결한다.
		if section == "arms" and (string.find(names[3], "Leg", 1, true) or string.find(names[3], "Foot", 1, true))
			or section == "legs" and (string.find(names[3], "Arm", 1, true) or string.find(names[3], "Hand", 1, true)) then continue end
		for _, mesh in parts do
			local bone = if sectionFit then Pose.residentNamedBone(mesh, names[1], true) else mesh:FindFirstChild(names[1], true)
			local child = bone and (if sectionFit then Pose.residentNamedBone(bone, names[2], false) else bone:FindFirstChild(names[2]))
			local limb = model:FindFirstChild(names[3])
			local direction = if sectionFit and section == "legs" then Pose.residentPantsRestDirection(registeredId, bone, child)
				elseif child and child:IsA("Bone") and child.CFrame.Position.Magnitude > 0.0001 then child.CFrame.Position.Unit
				elseif sectionFit and section == "arms" then Pose.residentSleeveDirection(registeredId, bone, names[2]) else nil
			if bone and bone:IsA("Bone") and direction and limb and limb:IsA("BasePart")
				and (bone.Parent:IsA("Bone") or bone.Parent:IsA("BasePart")) then
				local attachment = limb:FindFirstChild(names[4] .. "RigAttachment")
				local endpoint = names[5] and limb:FindFirstChild(names[5] .. "RigAttachment")
				if sectionFit then
					local side = string.match(names[3], "^Left") and "Left" or "Right"
					local upper = model:FindFirstChild(side .. (if section == "arms" then "UpperArm" else "UpperLeg"))
					local lower = model:FindFirstChild(side .. (if section == "arms" then "LowerArm" else "LowerLeg"))
					local tip = model:FindFirstChild(side .. (if section == "arms" then "Hand" else "Foot"))
					local proximal = if limb == upper then model:FindFirstChild(if section == "arms" then "UpperTorso" else "LowerTorso")
						elseif limb == lower then upper else lower
					local distal = if limb == upper then lower else tip
					attachment = Pose.residentJointAttachment(limb, names[4], proximal)
					endpoint = if names[5] then Pose.residentJointAttachment(limb, names[5], distal) else nil
					if not attachment or (names[5] and not endpoint) then continue end
					if mesh.Transparency < 0.95 and mesh.LocalTransparencyModifier < 0.95 then bound[names[3]] = true end
				end
				-- 위치 이동은 실제 어깨/골반 맞춤을 완료한 원본에만 적용한다.
				table.insert(bindings, { bone, limb, direction,
					if (sectionFit or rigFit) and attachment and attachment:IsA("Attachment") then attachment else nil,
					if endpoint and endpoint:IsA("Attachment") then endpoint else nil,
					names[6] or -Vector3.yAxis, mesh })
			end
		end
	end
	if sectionFit then
		local part = if section == "arms" then "Arm" else "Leg"
		for _, name in { "LeftUpper", "LeftLower", "RightUpper", "RightLower" } do
			if not bound[name .. part] then error("modular " .. section .. " unbound " .. name .. part) end
		end
	end
	if #bindings > 0 then residentSkinBones[skin] = bindings end
end

-- These exact registered common arm sources include duplicate hand/finger geometry.
-- Keep the original library assets intact; omit only worn copies until a sleeves-only source is approved.
function Pose.isUnsafeCommonSleeve(assetName)
	return assetName == "male_peasant_arms" or assetName == "female_peasant_arms"
		or assetName == "male_ranger_arms" or assetName == "female_ranger_arms"
end

function Pose.suppressUnsafeCommonSleeves(model)
	if not model then return end
	for _, worn in model:GetChildren() do
		local assetName = worn.Name:match("^R15Asset_(.+)_UpperTorso$")
		if assetName and Pose.isUnsafeCommonSleeve(assetName)
			and (worn:IsA("Model") or worn:IsA("Accessory")) then
			residentSkinBones[worn] = nil
			worn:Destroy()
		end
	end
	-- The official R15 arms are the fallback sleeve surfaces, not a registered 3D clothing mesh.
	if model:GetAttribute("MareCommonSleeveMode") ~= "R15_BASE_FALLBACK" then
		model:SetAttribute("MareCommonSleeveMode", "R15_BASE_FALLBACK")
	end
end

-- Preserve authored color/texture/PBR/variant. Replace only the rough engine base Fabric.
function Pose.matteCommonCloth(part)
	if part:IsA("BasePart") and part.Material == Enum.Material.Fabric and part.MaterialVariant == "" then
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0
	end
end

-- Fit the back of the exact Seville bonnet while preserving the face opening.
function Pose.fitSevilleBonnetRear(skin, head)
	local cap = skin:FindFirstChild("bonnet_gathered_linen_cap", true)
	if not cap or not cap:IsA("MeshPart") or cap.MeshId == "" then return end
	local frame = head.CFrame:ToObjectSpace(cap.CFrame)
	local axes = { frame.RightVector, frame.UpVector, frame.LookVector }
	local dimensions = { cap.Size.X, cap.Size.Y, cap.Size.Z }
	local depth, width
	for axis, basis in axes do
		if math.abs(basis.Z) > 0.999 then depth = axis end
		if math.abs(basis.X) > 0.999 then width = axis end
	end
	if not depth or not width or depth == width then return end
	local extension = head.Size.Z * 0.50
	dimensions[depth] += extension
	dimensions[width] *= 1.11
	cap.Size = Vector3.new(dimensions[1], dimensions[2], dimensions[3])
	cap.CFrame += head.CFrame:VectorToWorldSpace(Vector3.new(0, 0, extension * 0.5))
	cap:SetAttribute("MareSevilleBonnetRearFit", true)
end

-- [감는 모자 아래 머리 2026-12-23 Studio 착용 검사] 터번·코피아·보닛·페즈 같은 감는 모자를 쓴 주민은
-- 머리카락 조각이 모자 꼭대기보다 0.1 이상 위로 나오면 그 조각만 화면에서 숨긴다(원본·저장 그대로, 모자를 벗으면 되돌림).
-- 회전된 부품의 실제 위 끝: 8꼭짓점을 머리 기준 좌표로 재서 가장 높은 값(ChatGPT 검수 #20966)
local function topInHead(head, part)
	local cf, half, top = part.CFrame, part.Size / 2, -math.huge
	for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
		top = math.max(top, head.CFrame:PointToObjectSpace(cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)).Y)
	end end end
	return top
end
local WRAP_WORDS = { "turban", "kofia", "bonnet", "fez", "wrap", "kerchief", "veil", "hood" }
function Pose.coverHairUnderWrap(model)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end
	local hatTop = -math.huge
	local hairs = {}
	local function attached(worn)
		if not Pose.residentHeadAttachmentReady(worn,head) then return false end
		for _,j in worn:GetDescendants() do
			if j:IsA("Weld") or j:IsA("WeldConstraint") or j:IsA("Motor6D") or j:IsA("ManualWeld") then
				local other=if j.Part0==head then j.Part1 elseif j.Part1==head then j.Part0 else nil
				if other and other:IsDescendantOf(worn) and j.Enabled then return true end
			end
		end
		return false
	end
	for _, worn in model:GetChildren() do
		local key=worn.Name:match("^R15Asset_(.+)_Head$")
		if key and (worn:IsA("Model") or worn:IsA("Accessory")) then
			if key:match("^hair_") and not NPC_BEARD_FIT[key] then
				for _,piece in worn:GetDescendants() do if piece:IsA("BasePart") then hairs[piece]=true end end
			elseif attached(worn) then
				local wrap = false
				for _,word in WRAP_WORDS do if key:lower():find(word,1,true) then wrap=true; break end end
				for _,piece in worn:GetDescendants() do
					if piece:IsA("BasePart") and Pose.ResidentHeadwear.visibleGeometry(piece) then
						local wrapPiece=wrap
						for _,word in WRAP_WORDS do if piece.Name:lower():find(word,1,true) then wrapPiece=true; break end end
						if wrapPiece then hatTop=math.max(hatTop,topInHead(head,piece)) end
					end
				end
			end
		end
	end
	-- Also restore any marks from the old broader matcher (including beard pieces).
	for _, h in model:GetDescendants() do
		if not h:IsA("BasePart") then continue end
		local prev=h:GetAttribute("MareBeforeWrap")
		if not hairs[h] and prev==nil then continue end
		local over=hairs[h] and hatTop>-math.huge and topInHead(head,h)>hatTop+0.1
		if over and prev==nil and h.LocalTransparencyModifier<.95 and h:GetAttribute("MareBeforeBonnet")==nil then
			h:SetAttribute("MareBeforeWrap",h.LocalTransparencyModifier);h.LocalTransparencyModifier=1
		elseif not over and type(prev)=="number" then
			if h.LocalTransparencyModifier==1 and h:GetAttribute("MareBeforeBonnet")==nil then h.LocalTransparencyModifier=prev end
			h:SetAttribute("MareBeforeWrap",nil)
		end
	end
end

function Pose.coverSevilleBonnetHair(model, covered)
	local hair = model:FindFirstChild("R15Asset_hair_iberia_female_Head")
	local fiber = hair and hair:FindFirstChild("hair_fiber_0_hair_iberia_female", true)
	if not fiber or not fiber:IsA("MeshPart") then return end
	local previous = fiber:GetAttribute("MareBeforeBonnet")
	if not covered then
		if type(previous) == "number" then
			if fiber.LocalTransparencyModifier==1 and fiber:GetAttribute("MareBeforeWrap")==nil then fiber.LocalTransparencyModifier=previous end
			fiber:SetAttribute("MareBeforeBonnet", nil)
		end
		return
	end
	local bonnet = model:FindFirstChild("R15Asset_acc_europe_bonnet_Head")
	local cap = bonnet and bonnet:FindFirstChild("bonnet_gathered_linen_cap", true)
	local head = model:FindFirstChild("Head")
	local weld = cap and cap:FindFirstChildWhichIsA("WeldConstraint")
	if not head or not weld or not weld.Enabled or weld.Part0 ~= head or weld.Part1 ~= cap or not cap or cap:GetAttribute("MareSevilleBonnetRearFit") ~= true
		or not Pose.ResidentHeadwear.visibleGeometry(cap) or not Pose.ResidentHeadwear.visibleGeometry(fiber) then return end
	for _, name in { "bonnet_pleated_face_frill", "bonnet_tie_-1", "bonnet_tie_1" } do
		local part = bonnet:FindFirstChild(name, true)
		if not part or not Pose.ResidentHeadwear.visibleGeometry(part) then return end
	end
	-- The fitted linen covers this particular outer hair shell; keep the
	-- head, hair ornament, source mesh and unbonneted hairstyle intact.
	if type(previous)~="number" and fiber:GetAttribute("MareBeforeWrap")==nil then
		fiber:SetAttribute("MareBeforeBonnet",fiber.LocalTransparencyModifier)
	end
	if type(previous)=="number" or fiber:GetAttribute("MareBeforeWrap")==nil then fiber.LocalTransparencyModifier=1 end
end

-- 역사적으로 조끼(서양식 vest/doublet)를 입지 않던 주민 문화권.
local NO_VEST_CULTURES = { korea = true, china = true, japan = true, malabar = true, seasia = true,
	pacific = true, tropic = true, swahili = true, wafrica = true, desert = true }

function Pose.applyRegisteredMobOutfit(model, throttled, captainGender)
	-- Common captain trial uses the existing resident fitter, not a second garment solver.
	if captainGender ~= "male" and captainGender ~= "female" then captainGender = nil end
	if not model or not model.Parent then return false end
	if captainGender then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then return false end
	elseif model:GetAttribute("RigType") ~= "R15" then return false end
	-- [기존 모션 루프 재사용] 모바일의 거리별 복식 갱신은 인물마다 2초 이상 간격을 둔다.
	-- 최초 장착·자산 도착 이벤트는 throttled=false라서 기다리지 않고 바로 갱신된다.
	if throttled then
		if not UserInputService.TouchEnabled or not model:GetAttribute("NpcAssetProfile") then return true end
		local now = os.clock()
		if now < (model:GetAttribute("NpcOutfitNextCheckAt") or 0) then return true end
		model:SetAttribute("NpcOutfitNextCheckAt", now + 2.4 + (tonumber(model:GetAttribute("MotionPersonality")) or 1) * 0.17
			+ (math.floor(tonumber(model:GetAttribute("NpcHairVariant")) or 1) % 8) * 0.07)
	end
	local npcProfile = if captainGender then "citizen_" .. captainGender else model:GetAttribute("NpcAssetProfile")
	local profile = if captainGender then npcProfile else model:GetAttribute("MobAssetProfile") or npcProfile
	local npcOutfit = captainGender ~= nil or (npcProfile ~= nil and model:GetAttribute("MobAssetProfile") == nil)
	-- [시대·문화권 보존] 기존 근세 서유럽만 상세 재단복을 착용한다.
	local year = if captainGender then nil else model:GetAttribute("AppearanceYear")
	local culture = if captainGender then nil else model:GetAttribute("AppearanceCulture")
	local citizenResident = npcOutfit and string.find(tostring(profile), "citizen_", 1, true) == 1
	if npcOutfit then Pose.suppressUnsafeCommonSleeves(model) end
	if citizenResident then Pose.restoreOsakaIstanbulTrouser(model) end
	-- Preserve the fallback through the ordinary fit/LOD pass; suppress only after
	-- the exact replacement layers have been confirmed below.
	local sevilleTorso = if not captainGender and citizenResident and model:GetAttribute("AppearancePortId") == "seville"
		then model:FindFirstChild("UpperTorso") else nil
	if sevilleTorso then Pose.coverSevilleBonnetHair(model, false) end
	local sevilleTrouserAsset, sevilleTrouserMesh
	local sevilleAge = sevilleTorso and model:GetAttribute("Age")
	local sevilleAdultPeasantLayers = sevilleAge == "adult" and (profile == "citizen_artisan_male" or profile == "citizen_worker_male" or profile == "citizen_official_male" or profile == "citizen_male")
		and model:GetAttribute("AppearanceGender") == "male"
	local sevilleRangerUnderlayers = sevilleAge == "adult"
		and (profile == "citizen_sailor_male" or profile == "citizen_guard_male")
	if sevilleRangerUnderlayers and AssetIds["People/male_ranger_legs"] == 119198444947608 then
		sevilleTrouserAsset, sevilleTrouserMesh = "male_ranger_legs", "Male_Ranger_Legs"
	elseif sevilleAge == "child" or sevilleAge == "adult" or sevilleAge == "elder" then
		local gender = model:GetAttribute("AppearanceGender")
		if gender == "female" and AssetIds["People/female_peasant_legs"] == 135589231106399 then
			sevilleTrouserAsset, sevilleTrouserMesh = "female_peasant_legs", "Female_Peasant_Legs"
		elseif gender == "male" and (sevilleAge ~= "adult" or sevilleAdultPeasantLayers) and AssetIds["People/male_peasant_legs"] == 82904893362507 then
			sevilleTrouserAsset, sevilleTrouserMesh = "male_peasant_legs", "Male_Peasant_Legs"
		end
	end
	local sevilleFemaleGuard = sevilleAge == "adult" and profile == "citizen_guard_female"
		and model:GetAttribute("AppearanceGender") == "female"
	local sevilleFemaleSailor = sevilleAge == "adult" and profile == "citizen_sailor_female"
		and model:GetAttribute("AppearanceGender") == "female"
	local sevilleFemaleShirtAsset = if sevilleFemaleSailor or sevilleFemaleGuard then "male_ranger_body" else "male_peasant_body" -- [단정] 여성 몸통 원본 대신 공용 재단
	local sevilleFemaleShirtName = if sevilleFemaleSailor or sevilleFemaleGuard then "Female_Ranger_Body" else "Female_Peasant_Body"
	local sevilleUnderlayer = sevilleTorso and model:FindFirstChild("R15Asset_" .. sevilleFemaleShirtAsset .. "_UpperTorso")
	local sevilleShirt = sevilleUnderlayer and sevilleUnderlayer:FindFirstChild(sevilleFemaleShirtName, true)
	local sevilleElder = sevilleAge == "elder" and profile == "citizen_male"
		and sevilleTrouserAsset == "male_peasant_legs"
	local sevillePeasantMale = (sevilleAge == "child" or sevilleElder or sevilleAdultPeasantLayers) and sevilleTrouserAsset == "male_peasant_legs"
		and AssetIds["People/male_peasant_body"] == 111459640947428
	local sevilleMaleShirtAsset, sevilleMaleShirtMesh
	if sevillePeasantMale then
		sevilleMaleShirtAsset, sevilleMaleShirtMesh = "male_peasant_body", "Male_Peasant_Body"
	elseif sevilleRangerUnderlayers and AssetIds["People/male_ranger_body"] == 137620380271760 then
		sevilleMaleShirtAsset, sevilleMaleShirtMesh = "male_ranger_body", "Male_Ranger_Body"
	end
	local sevilleMaleShirtSlot = sevilleMaleShirtAsset and model:FindFirstChild("R15Asset_" .. sevilleMaleShirtAsset .. "_UpperTorso")
	local sevilleMaleShirt = sevilleMaleShirtSlot and sevilleMaleShirtMesh
		and sevilleMaleShirtSlot:FindFirstChild(sevilleMaleShirtMesh, true)
	local guardPauldron
	if sevilleFemaleGuard and AssetIds["People/female_ranger_acc_pauldrons"] == 121846280677816 then
		local layer = model:FindFirstChild("R15Asset_female_ranger_acc_pauldrons_UpperTorso")
		guardPauldron = layer and layer:FindFirstChild("Female_Ranger_Acc_Pauldrons", true)
	end
	for _, part in { sevilleTorso, sevilleShirt, sevilleMaleShirt, guardPauldron } do
		if part and part:IsA("BasePart") then
			local original = part:GetAttribute("MareBeforeSevilleVest")
			if type(original) == "number" then
				part.LocalTransparencyModifier = original
				part:SetAttribute("MareBeforeSevilleVest", nil)
			end
		end
	end
	local eastResident = citizenResident and (culture == "korea" or culture == "china" or culture == "japan")
	local profession = not captainGender and npcOutfit and model:GetAttribute("AppearanceProfession")
	local suppressHeadwear = not captainGender and npcOutfit and model:GetAttribute("NpcSuppressHeadwear") == true
	-- 식민지 전체가 아니라 베라크루스의 네 공사 직군에만 기존 근세 작업복을 사용한다.
	local detailAllowed = npcOutfit and type(year) == "number" and year >= 1500 and year < 1800
		and (EUROPEAN_DETAIL_CULTURES[culture] == true
			or (culture == "colonial" and model:GetAttribute("AppearancePortId") == "veracruz"
				and (profession == "construction_foreman" or profession == "construction_carpenter"
					or profession == "construction_mason" or profession == "construction_porter")))
	-- [염색과 마감] 개인별 기존 외투·바지 팔레트와 체격 개성만 쓰며 새 파츠/자산을 만들지 않는다.
	local npcClothTint = if detailAllowed then model:GetAttribute("NpcClothTint") else nil
	local npcTrouserTint = if detailAllowed then model:GetAttribute("NpcTrouserTint") else nil
	local clothPersonality = math.clamp(tonumber(model:GetAttribute("MotionPersonality")) or 1, 1, 3)
	local finishing = if clothPersonality == 1 then 0.88 elseif clothPersonality == 3 then 1.12 else 1
	local detailLimit = 99 -- PC는 기존 등록 복식 전체. 모바일은 거리·실제 FPS에 맞춰 조절.
	local detailOrder = {}
	local detailKinds = 0
	local bossRole = not npcOutfit and model:GetAttribute("FieldBossRole")
	local bossSpecs = if type(bossRole) == "string" then MOB_OUTFIT_PARTS["boss_" .. bossRole] else nil
	local specs = bossSpecs or MOB_OUTFIT_PARTS[profile]
	if captainGender then
		-- Plain existing peasant body + modular legs (added below); official R15 arms are the temporary sleeves.
		-- The existing boot fitter supplies one pair, hair remains the captain hair slot.
		specs = if captainGender == "female" then {
			{ "male_peasant_body", "UpperTorso", 1.16, 1.50, 1.22, -0.08 },
			{ "acc_europe_bonnet", "Head", 1.65, 1.35, 1.65, 0.35 },
		} else {
			{ "male_peasant_body", "UpperTorso", 1.18, 1.52, 1.25, -0.08 },
			{ "captain_source_captain_spain_hat", "Head", 1.38, 1.10, 1.38, 0.25 },
		}
	end
	if not specs then return false end
	if npcOutfit then
		specs = table.clone(specs)
		for i = #specs, 1, -1 do
			if Pose.isUnsafeCommonSleeve(specs[i][1]) then table.remove(specs, i) end
		end
	end
	local shelfNow = ReplicatedStorage:FindFirstChild("MareAssets")
	local peopleNow = shelfNow and shelfNow:FindFirstChild("People")
	-- [지역 복장 대기] 승인된 기본 천옷은 보존하되 서양 기사 견갑을 지역 주민에게 붙이지 않는다.
	if eastResident then
		specs = table.clone(specs)
		for i = #specs, 1, -1 do
			local item = specs[i]
			if item[1] == "male_ranger_acc_pauldron" or item[1] == "female_ranger_acc_pauldrons" then
				table.remove(specs, i)
			elseif item[1] == "male_ranger_body" or item[1] == "female_ranger_body" then
				local plain = "male_peasant_body" -- [단정] 공용 재단 몸통
				if AssetIds["People/" .. plain] and residentWearableReady(peopleNow and peopleNow:FindFirstChild(plain)) then
					local replacement = table.clone(item)
					replacement[1] = plain
					specs[i] = replacement
				end
			end
		end
	end
	-- 몸통·다리·신발은 원본 등록 메시를 유지한다. 손가락을 포함한 네 팔 원본은 안전한 소매가 준비될 때까지 장착하지 않는다.
	if citizenResident then
		local bodyPrefix
		for _, item in specs do
			bodyPrefix = string.match(item[1], "^(%a+_peasant)_body$") or string.match(item[1], "^(%a+_ranger)_body$")
			if bodyPrefix then break end
		end
		if bodyPrefix then
			specs = table.clone(specs)
			for _, suffix in { "_legs" } do
				-- Captain female shares the male modest torso, but CommonWardrobe
				-- preloads and verifies her own registered leg slot.
				local name = if captainGender then captainGender .. "_peasant" .. suffix else bodyPrefix .. suffix
				-- This exact Ranger original has no weighted calf bones. Keep the registered
				-- moving trousers for Seville guards and sailors while retaining their original top.
				if sevilleTorso and name == "female_ranger_legs"
					and (profile == "citizen_guard_female" or profile == "citizen_sailor_female")
					and AssetIds["People/female_ranger_legs"] == 108322761624993
					and AssetIds["People/female_peasant_legs"] == 135589231106399 then
					local basicLegs = peopleNow and peopleNow:FindFirstChild("female_peasant_legs")
					if residentWearableReady(basicLegs) then
						name = "female_peasant_legs"
						sevilleTrouserAsset, sevilleTrouserMesh = name, "Female_Peasant_Legs"
					end
				end
				-- 무관절로 수입된 등록 부위도 생략하지 않고 실제 맞춤 실패로 기록한다.
				if AssetIds["People/" .. name] then
					table.insert(specs, { name, "UpperTorso", 1.18, 1.52, 1.25, -0.08 })
				end
			end
		end
	end
	local coatReady = AssetIds["People/outfit_coat"] ~= nil
		and residentWearableReady(peopleNow and peopleNow:FindFirstChild("outfit_coat"))
	-- [비·겨울 외투] 승인 등록된 서유럽 외투 메시로 기존 조끼 슬롯만 대체한다.
	-- 새 의상 부품을 생성하거나 중복 상의를 장착하지 않는다. 비유럽·중세 복식은 그대로.
	if detailAllowed and model:GetAttribute("NpcWeatherLayer") == "outer_coat"
		and coatReady then
		for index, garment in specs do
			if garment[1] == "outfit_vest" then
				specs = table.clone(specs)
				specs[index] = { "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 }
				break
			end
		end
	end
	-- [계절 복식] 추운 항구의 근세 유럽 시민·장인에게 기존 승인 외투를 조끼 대신 입힌다.
	-- 부위·복식 개수·직업·R15 리그는 그대로이며 지역/시대 조건이 없으면 원본 조끼를 보존한다.
	local winterWardrobe = detailAllowed and (profile == "citizen_male" or profile == "citizen_female"
		or profile == "citizen_artisan_male" or profile == "citizen_artisan_female")
	local winterCoat = winterWardrobe and model.Parent and model.Parent:GetAttribute("PortWinterCoat") == true
		and coatReady
	if winterCoat then
		specs = table.clone(specs)
		for index, item in specs do
			if item[1] == "outfit_vest" and item[2] == "UpperTorso" then
				specs[index] = { "outfit_coat", "UpperTorso", 1.21, 1.53, 1.23, -0.04 }
			end
		end
	end
	-- [문화권 전용 실물 복식] 정확한 등록 ID와 로드된 모델만 사용한다.
	-- 기존 서유럽 제한은 일반 복장에 유지하고, 승인된 지역 전용 모델만 별도로 허용한다.
	local cultureSlots = {}
	local cultureHair, professionHair = nil, nil
	local missing = {}
	-- 복장과 머리쓰개는 같은 주민 성별을 사용한다.
	local gender = captainGender or (npcOutfit and model:GetAttribute("AppearanceGender"))
	if npcOutfit and gender ~= "male" and gender ~= "female" then
		gender = string.match(tostring(npcProfile), "_(%a+)$")
	end
	local sharedCultureHairStyle = nil
	if npcOutfit and type(culture) == "string" and culture ~= "" and type(year) == "number" and year >= 1500 and year < 1800 then
		local function loadedGarment(slot)
			-- [Studio run 51410594164 조선 주민 근접 8명] outfit_korea_vest_male 원본은 가슴판이 돌출된 갑옷 모양 → 조선 주민은 조끼 없이 흰 바지저고리(기본 전신복)만.
			-- [오너 2026-12-24] 조끼를 입지 않던 문화권(동아시아·인도·동남아·태평양·아프리카·아랍)은 조끼를 입히지 않는다.
			if slot == "vest" and NO_VEST_CULTURES[culture] then return nil end
			local name = "outfit_" .. culture .. "_" .. slot
			if (slot == "vest" or slot == "coat") and (gender == "male" or gender == "female") then
				-- [단정 2026-12-24 Studio run 51407248692 조선 주민 근접] 여성 조끼 원본은 가슴이 돌출된 갑옷 모양 → 조끼는 공용 재단(남성 원본)만 쓴다.
				local variant = name .. "_" .. (if slot == "vest" then "male" else gender)
				if AssetIds["People/" .. variant] and residentWearableReady(peopleNow and peopleNow:FindFirstChild(variant)) then
					return variant
				elseif citizenResident and AssetIds["People/" .. variant] and not (peopleNow and peopleNow:FindFirstChild(variant)) then
					-- 공용 상의를 유지하되 성별 전용 원본이 도착하면 기존 갱신에서 교체한다.
					table.insert(missing, variant .. ":pending")
				end
			end
			if AssetIds["People/" .. name] and residentWearableReady(peopleNow and peopleNow:FindFirstChild(name)) then
				return name
			end
			return nil
		end
		local swapped = nil
		for index, item in specs do
			local name = item[1]
			local slot = string.match(name, "^outfit_(%a+)$")
			local alt = nil
			if slot then
				alt = loadedGarment(slot)
				-- Cold/rain must not force a Western coat over an available regional basic top.
				if not alt and (slot == "coat" or (slot == "guard" and citizenResident)) then
					alt = loadedGarment("vest")
				end
			elseif string.sub(name, 1, 5) == "hair_" and name ~= "hair_beard" and not NPC_BEARD_FIT[name] and (gender == "male" or gender == "female") then
				alt = "hair_" .. culture .. "_" .. gender
				local age = model:GetAttribute("Age")
				local suffix = if age == "elder" then "_old" elseif age == "child" then "_child" else nil
				if suffix then
					local variant = alt .. suffix
					local loaded = peopleNow and peopleNow:FindFirstChild(variant)
					if citizenResident and AssetIds["People/" .. variant] and not loaded then
						table.insert(missing, variant .. ":pending")
					end
					if AssetIds["People/" .. variant] and residentWearableReady(loaded, true) then alt = variant end
				end
				-- [기존 원본 재사용] 문화권 자체의 나이별/기본 모델이 준비되지 않았을 때만 공유한다.
				-- 노년 색상과 어린이 두상 크기는 이미 정한 주민의 값을 그대로 쓴다.
				local ownHair = peopleNow and peopleNow:FindFirstChild(alt)
				if not (AssetIds["People/" .. alt] and residentWearableReady(ownHair, true)) then
					local shared = NPC_SHARED_CULTURE_HAIR[culture]
					local choice = shared and shared[gender]
					local sharedModel = choice and peopleNow and peopleNow:FindFirstChild(choice[1])
					if choice and AssetIds["People/" .. choice[1]] and residentWearableReady(sharedModel, true) then
						if citizenResident and not ownHair and AssetIds["People/" .. alt] then
							table.insert(missing, alt .. ":pending")
						end
						alt = choice[1]
						sharedCultureHairStyle = choice[2]
					end
				end
				-- 지역형이 필요한 비유럽과 세비야 여성 보닛 실측은 기존 머리를 유지한다.
				-- 직업 공유형은 성년 근세 유럽에서만, 실제 등록·로드 완료 모델로 선택한다.
				if citizenResident and not (sevilleTorso and gender == "female") then
					local roleChoices = Pose.residentJobHairChoices(culture, year, age, profile,
						model:GetAttribute("NpcHairStyle"), model:GetAttribute("NpcHairVariant"))
					for _, choice in roleChoices or {} do
						if AssetIds["People/" .. choice] and residentWearableReady(peopleNow and peopleNow:FindFirstChild(choice), true) then
							alt, professionHair, sharedCultureHairStyle = choice, choice, nil
							break
						end
					end
				end
			end
			local loaded = alt and peopleNow and peopleNow:FindFirstChild(alt)
			if alt and AssetIds["People/" .. alt] and residentWearableReady(loaded, slot == nil) then
				swapped = swapped or table.clone(specs)
				local replacement = table.clone(item)
				replacement[1] = alt
				swapped[index] = replacement
				if slot then cultureSlots[alt] = name elseif alt ~= professionHair then cultureHair = alt end
			end
		end
		-- [전 문화권 노동·선원] 기존 직업 프로필에는 지역 상의를 받을 슬롯 자체가 없었다.
		-- 승인·로드된 해당 문화권 남녀 상의만 기존 겉옷 착용 루프에 추가한다.
		local hasRegionalTorso = false
		if citizenResident then
			for _, item in (swapped or specs) do
				if item[2] == "UpperTorso" and cultureSlots[item[1]] then hasRegionalTorso = true; break end
			end
		end
		if citizenResident and not hasRegionalTorso then
			local alt = loadedGarment("vest")
			if alt then
				swapped = swapped or table.clone(specs)
				table.insert(swapped, 2, { alt, "UpperTorso", 1.18, 1.49, 1.22, -0.04 })
				cultureSlots[alt] = "outfit_vest"
			end
		end
		if swapped then specs = swapped end
		if citizenResident and swapped then
			-- 같은 지역 조끼로 대체된 중복 상의만 제거한다. 양발·소매는 유지한다.
			local tops = {}
			for index, item in specs do
				if item[2] == "UpperTorso" and cultureSlots[item[1]] and not tops[item[1]] then tops[item[1]] = index end
			end
			for index = #specs, 1, -1 do
				local item = specs[index]
				if item[2] == "UpperTorso" and cultureSlots[item[1]] then
					if tops[item[1]] ~= index then table.remove(specs, index) end
				end
			end
		end
		-- 지역 상의의 실루엣은 장식·소매보다 먼저 표시한다. 기존 부품 수 예산은 바꾸지 않는다.
		if citizenResident then
			for index, item in specs do
				if item[2] == "UpperTorso" and cultureSlots[item[1]] then
					if index > 1 then
						specs = table.clone(specs)
						table.remove(specs, index)
						table.insert(specs, 1, item)
					end
					break
				end
			end
		end
	end
	-- [단정 몸통 2026-12-24 오너: 가슴 튀어나온 옷] 공용 몸통 원본의 가슴 돌출·허리 다이아·견갑을 다듬은 판이
	-- 등록·로드됐으면 전 문화권 주민·선장에서 그 판을 쓴다. 미준비면 기존 원본 유지.
	do
		local plain = peopleNow and peopleNow:FindFirstChild("male_peasant_plain_body")
		if AssetIds["People/male_peasant_plain_body"] and plain then
			for index, item in specs do
				if item[1] == "male_peasant_body" then
					specs = table.clone(specs)
					local replacement = table.clone(item)
					replacement[1] = "male_peasant_plain_body"
					specs[index] = replacement
				end
			end
		end
	end
	-- A national shoe is one transaction: choose V2 only when both exact registered assets are ready.
	local residentShoePair, priorShoePair, residentShoeNation = nil, nil, nil
	if citizenResident or not npcOutfit then
		local left, right
		if citizenResident then
			local portId = model:GetAttribute("AppearancePortId")
			local port = type(portId) == "string" and require(script.Parent.Ports).Ports[portId]
			residentShoeNation = Pose.residentShoeNation(if port then port.country else nil, culture, year)
			local function wornPair(a,b)
				return residentWearableReady(model:FindFirstChild("R15Asset_" .. a .. "_LeftLowerLeg"))
					and residentWearableReady(model:FindFirstChild("R15Asset_" .. b .. "_RightLowerLeg"))
			end
			if residentShoeNation then
				local prefix = "captain_source_captain_" .. residentShoeNation .. "_shoe_"
				for _, suffix in { "_v2", "" } do
					local a,b = prefix .. "left" .. suffix, prefix .. "right" .. suffix
					local aId,bId = AssetIds["People/" .. a], AssetIds["People/" .. b]
					if aId and bId and aId ~= bId then
						local worn = wornPair(a,b)
						if worn and not priorShoePair then priorShoePair = { LeftLowerLeg=a, RightLowerLeg=b } end
						if not left and not Pose.residentWesternWorkBoots(residentShoeNation, profile, profession)
							and (worn or (peopleNow and Pose.residentRigidNationalShoeReady(peopleNow:FindFirstChild(a), model:FindFirstChild("LeftFoot"))
								and Pose.residentRigidNationalShoeReady(peopleNow:FindFirstChild(b), model:FindFirstChild("RightFoot")))) then
							left,right = a,b
						end
					end
				end
			end
			if not priorShoePair and wornPair("outfit_boot","outfit_boot") then
				priorShoePair = { LeftLowerLeg="outfit_boot", RightLowerLeg="outfit_boot" }
			end
		end
		local rebuilt = {}
		for _, spec in specs do
			if (cultureSlots[spec[1]] or spec[1]) ~= "outfit_boot" then table.insert(rebuilt, spec) end
		end
		local leftAsset,rightAsset = left or "outfit_boot",right or "outfit_boot"
		if left and right then cultureSlots[left], cultureSlots[right] = "outfit_boot", "outfit_boot" end
		if citizenResident then residentShoePair = { LeftLowerLeg=leftAsset, RightLowerLeg=rightAsset } end
		table.insert(rebuilt, { leftAsset, "LeftLowerLeg", 1.24, 1.36, 1.25, -0.04 })
		table.insert(rebuilt, { rightAsset, "RightLowerLeg", 1.24, 1.36, 1.25, -0.04 })
		specs = rebuilt
	end
	local mobileEssentials = nil
	if UserInputService.TouchEnabled and (detailAllowed or next(cultureSlots) ~= nil) then
		local camera, torso = workspace.CurrentCamera, model:FindFirstChild("UpperTorso")
		-- [초상화 보호] WorldModel의 로컬 좌표를 월드 카메라 거리로 오인해
		-- 동료 상세 복식이 2종으로 줄어드는 일을 막는다.
		local distance = if model.Parent:IsA("WorldModel") then 0
			elseif camera and torso then (camera.CFrame.Position - torso.Position).Magnitude else 0
		local previous = model:GetAttribute("NpcOutfitDetailLimit") or 4
		-- 실제 단계(3/4/99)로 진입·복귀 경계를 분리해 복장 갱신 떨림을 줄인다.
		if model.Parent:IsA("WorldModel") then
			detailLimit = 99 -- 초상화/상세보기는 월드 주민 밀집도와 별개로 전체 복식 유지.
		elseif distance > (if previous == 3 then 70 else 85)
			or (visualTier <= 2 and distance > (if previous == 3 then 38 else 48)) then
			-- [원거리·저사양] 주요 직업 실루엣을 구별하는 복식 3종까지 유지하되 관절·머리·저장은 보존한다.
			detailLimit = 3
		elseif visualTier >= 3 and distance <= (if previous == 99 then 36 else 26) then
			-- [실측 고성능 근거리] 재단복 전체 표시(장식·소매·허리띠·장화).
			detailLimit = 99
		else
			-- [모바일 기본] 최소 4종을 유지한다. 프레임이 낮아도 근거리 외형은 보호.
			detailLimit = 4
		end
		if detailLimit == 3 then
			if string.find(profile, "citizen_guard_", 1, true) == 1 then
				mobileEssentials = { outfit_guard = true, outfit_boot = true, outfit_cuff = true }
			elseif string.find(profile, "citizen_worker_", 1, true) == 1 then
				-- 원거리에서도 작업복의 앞치마를 우선 보존한다. 지역 상의는 아래 기존 경로에서 추가 허용한다.
				mobileEssentials = { outfit_apron = true, outfit_belt = true, outfit_cuff = true }
			elseif string.find(profile, "citizen_official_", 1, true) == 1 then
				mobileEssentials = { outfit_coat = true, outfit_cuff = true, outfit_belt = true }
			elseif string.find(profile, "citizen_sailor_", 1, true) == 1 then
				mobileEssentials = { outfit_sash = true, outfit_boot = true, outfit_cuff = true, outfit_vest = true }
			elseif string.find(profile, "citizen_artisan_", 1, true) == 1 then
				-- [거리 LOD] 여름에는 기존 필수 조끼, 겨울에는 같은 슬롯의 승인 외투만 표시한다.
				if winterCoat then
					mobileEssentials = { outfit_coat = true, outfit_apron = true, outfit_cuff = true }
				else
					mobileEssentials = { outfit_vest = true, outfit_apron = true, outfit_cuff = true }
				end
			elseif string.find(profile, "companion_clergy_", 1, true) == 1 then
				mobileEssentials = { outfit_stole = true, outfit_belt = true, outfit_cuff = true }
			elseif string.find(profile, "companion_", 1, true) == 1 then
				mobileEssentials = { outfit_coat = true, outfit_boot = true, outfit_sash = true }
			elseif winterCoat then
				mobileEssentials = { outfit_coat = true, outfit_boot = true, outfit_belt = true }
			end
		end
		if mobileEssentials and coatReady and model:GetAttribute("NpcWeatherLayer") == "outer_coat"
			and mobileEssentials.outfit_vest then
			mobileEssentials.outfit_coat = true
			mobileEssentials.outfit_vest = nil
		end
		-- 지역 상의는 원거리에서도 핵심 실루엣으로 유지한다. 기존 3종 예산은 그대로 적용한다.
		if citizenResident and mobileEssentials then
			for _, spec in specs do
				if spec[2] == "UpperTorso" and cultureSlots[spec[1]] then
					mobileEssentials[cultureSlots[spec[1]]] = true
				end
			end
		end
		if previous ~= detailLimit then model:SetAttribute("NpcOutfitDetailLimit", detailLimit) end
	end
	-- Veracruz construction roles already carry dedicated PortScene props.
	local gearRole = ({ shopkeeper="merchant", artisan="craftsman", scholar="royal_scholar" })[profession] or profession
	local jobGear = detailAllowed and profession and (NPC_PROFESSION_GEAR[profession] or NPC_PROFESSION_GEAR[gearRole])
	local previousJobGear = jobGear
	local function readyJobGear(item)
		if not item or not AssetIds[item[1]] then return false end
		local slot = "R15Asset_" .. string.gsub(item[1], "/", "_") .. "_" .. item[2]
		if residentWearableReady(model:FindFirstChild(slot)) then return true end
		local group,name = item[1]:match("^(%w+)/(.+)$")
		local folder = group and shelfNow and shelfNow:FindFirstChild(group)
		return folder ~= nil and residentWearableReady(folder:FindFirstChild(name))
	end
	-- Rope, compass and rolled charts are portable maritime tools in the existing
	-- 1500–1800 setting; do not apply European-only clothing/armor rules to them.
	local scheduledGear
	if citizenResident and type(year) == "number" and year >= 1500 and year < 1800
		and model:GetAttribute("Age") ~= "child" then
		scheduledGear = navalSubjobGear(model:GetAttribute("ResidentSubjobId"), profession, AssetIds, readyJobGear)
	end
	if scheduledGear then jobGear = scheduledGear end
	local jobGearBone
	if jobGear and AssetIds[jobGear[1]] and shelfNow then
		local group,name = jobGear[1]:match("^(%w+)/(.+)$")
		local folder = group and shelfNow:FindFirstChild(group)
		if folder and residentWearableReady(folder:FindFirstChild(name)) then jobGearBone = jobGear[2] end
	end
	if scheduledGear and readyJobGear(scheduledGear) then jobGearBone = scheduledGear[2] end
	local function accessorySlotFree(item)
		return item and (not jobGearBone or item[2] ~= jobGearBone)
	end
	-- [등록·사용 권한 관문] 기존 AssetIds에 등록된 추가 액세서리만 장착 시도한다.
	-- 등록 전에는 기등록 복식만 사용한다. 기존 프로필 표는 수정하지 않는다.
	-- [기존 문화권 보존] 프로필 기본 장신구도 근세 유럽 범위에서만 선택한다.
	-- 한자 동맹 문화권은 기존 복장 정책과 분리하여 유럽 장신구의 허용 범위에만 포함한다.
	local accessoryAllowed = npcOutfit and type(year) == "number" and year >= 1500 and year < 1800
		and (EUROPEAN_DETAIL_CULTURES[culture] == true or culture == "hanse")
	local professionAccessory = accessoryAllowed and profession and NPC_PROFESSION_ACCESSORY[profession]
	local professionModel = professionAccessory and peopleNow and peopleNow:FindFirstChild(professionAccessory[1])
	local accessory = professionAccessory and AssetIds["People/" .. professionAccessory[1]]
		and residentWearableReady(professionModel, professionAccessory[2] == "Head")
		and professionAccessory or (accessoryAllowed and NPC_REGISTERED_ACCESSORY[profile])
	-- [기등록 액세서리 개성] 머리핀과 리본은 성별/직업을 보존하며 기존 실물 중 한 가지를 선택한다.
	-- 신규 자산 번호 없이 개인 해시의 머리 변형만 사용해 같은 마을 주민의 반복을 줄인다.
	if accessoryAllowed and not professionAccessory and (profile == "citizen_female"
		or profile == "citizen_official_female" or profile == "citizen_worker_female")
		and (tonumber(model:GetAttribute("NpcHairVariant")) or 1) % 2 == 0 then
		local alternate = if profile == "citizen_official_female" then NPC_REGISTERED_ACCESSORY.citizen_female
			else NPC_REGISTERED_ACCESSORY.citizen_official_female
		local loaded = alternate and peopleNow and peopleNow:FindFirstChild(alternate[1])
		if alternate and AssetIds["People/" .. alternate[1]] and residentWearableReady(loaded, alternate[2] == "Head") then accessory = alternate end
	end
	-- [직업·신분·문화권 기반 무료 복식] 개인별 헤어 해시로 등록 완료된 실물 후보를 1개만 선택한다.
	-- 모바일 원거리에서는 추가 후보를 포기하고 기존 복식을 보존한다. 번호 미발급 시 기존 장신구 유지.
	local cc0Choices = accessoryAllowed and profession and (NPC_CC0_WARDROBE[profession] or NPC_CC0_WARDROBE[gearRole])
	if cc0Choices and #cc0Choices > 0 and detailLimit > 3 then
		local variant = math.floor(tonumber(model:GetAttribute("NpcHairVariant")) or 1)
		for offset = 0, #cc0Choices - 1 do
			local selected = cc0Choices[((variant + offset - 1) % #cc0Choices) + 1]
			local loaded = peopleNow and peopleNow:FindFirstChild(selected[1])
			if accessorySlotFree(selected) and AssetIds["People/" .. selected[1]] and residentWearableReady(loaded, selected[2] == "Head") then
				accessory = selected
				break
			end
		end
	end
	-- [문화권 머리쓰개] 기존 장신구 한 슬롯과 실제 등록/로드 관문만 재사용한다.
	-- 직업·성별·시대에 맞는 실물만 선택하고 미등록/미로딩이면 원래 외형을 유지한다.
	if npcOutfit and not accessoryAllowed and not accessory and detailLimit > 3
		and type(year) == "number" and year >= 1500 and year < 1800 and model:GetAttribute("Age") ~= "child"
		and type(model:GetAttribute("AppearancePortId")) == "string" then
		local portBelt = RESIDENT_PORT_BELT[gearRole]
		local loaded = portBelt and peopleNow and peopleNow:FindFirstChild(portBelt[1])
		if accessorySlotFree(portBelt) and AssetIds["People/" .. portBelt[1]] and residentWearableReady(loaded) then
			accessory = portBelt
		end
	end
	-- 머리 및 허리/가슴은 독립 착용 슬롯이다. 이미 선택한 실물 몸 장식은 지역 모자와 같이 유지한다.
	if not accessorySlotFree(accessory) then accessory = nil end
	local bodyAccessory = if citizenResident and accessory and accessory[2] ~= "Head" then accessory else nil
	if citizenResident and not bodyAccessory and detailLimit > 3 and model:GetAttribute("Age") ~= "child" then
		local belt = RESIDENT_PORT_BELT[gearRole]
		if accessorySlotFree(belt) and AssetIds["People/" .. belt[1]] and residentWearableReady(peopleNow and peopleNow:FindFirstChild(belt[1])) then
			bodyAccessory = belt
		end
	end
	local regionalHeadwear = nil
	local regionalHeadwearExpected = nil
	local clearNordicFurHat = false
	if npcOutfit and not suppressHeadwear and type(year) == "number" and year >= 1500 and year < 1800
		and model:GetAttribute("Age") ~= "child" then
		local adultMale = gender == "male"
		local adultFemale = gender == "female"
		local worker = string.find(profile, "citizen_worker_", 1, true) == 1
			or string.find(profile, "citizen_artisan_", 1, true) == 1
			or profession == "farmer" or profession == "fisher" or profession == "docker"
			or profession == "construction_worker"
		local official = string.find(profile, "citizen_official_", 1, true) == 1
			or profession == "official" or profession == "royal_scribe"
			or profession == "royal_archivist"
		local sailor = string.find(profile, "citizen_sailor_", 1, true) == 1 or NPC_PROFESSION_LOOK[profession] == "sailor"
		local guard = string.find(profile, "citizen_guard_", 1, true) == 1 or NPC_PROFESSION_LOOK[profession] == "guard"
		local variant = math.floor(tonumber(model:GetAttribute("NpcHairVariant")) or 1)
		local merchant = profession == "merchant" or profession == "banker"
		local nordicFurHat = false
		if culture == "nordic" then
			local season = model.Parent:GetAttribute("CitySeasonIndex")
			local weather = model.Parent:GetAttribute("PortVisualWeather")
			-- NpcWeatherLayer is only a spawn snapshot; follow the live port for this hat.
			local adverse = if citizenResident and (season ~= nil or weather ~= nil)
				then weather == "snow" or weather == "rain" or weather == "storm"
				else model:GetAttribute("NpcWeatherLayer") == "outer_coat"
			nordicFurHat = season == 1 or adverse
			clearNordicFurHat = citizenResident and not nordicFurHat
		end
		if culture == "korea" then
			if worker or sailor then regionalHeadwear = "acc_korea_sakkat"
			elseif adultMale and (official or merchant or variant % 3 == 0) then regionalHeadwear = "acc_korea_gat" end
		elseif culture == "japan" and (worker or sailor) then regionalHeadwear = "acc_japan_kasa"
		elseif culture == "china" and adultMale and official and year < 1645 then regionalHeadwear = "acc_china_guanmao"
		elseif culture == "ottoman" and adultMale and (official or merchant or variant % 2 == 0 or Pose.ottomanFallbackTurban(model) ~= nil) then regionalHeadwear = "acc_ottoman_turban"
		elseif culture == "desert" and (worker or sailor or variant % 2 == 0) then regionalHeadwear = "acc_desert_headscarf"
		elseif culture == "swahili" and adultMale and (merchant or variant % 2 == 0) then regionalHeadwear = "acc_swahili_kofia"
		elseif culture == "wafrica" and adultFemale then regionalHeadwear = "acc_wafrica_gele"
		elseif culture == "malabar" and adultMale and (worker or merchant) then regionalHeadwear = "acc_malabar_turban"
		elseif culture == "seasia" and adultMale and (worker or sailor) then regionalHeadwear = "acc_seasia_headcloth"
		elseif nordicFurHat then regionalHeadwear = "acc_nordic_furhat"
		elseif culture == "stone" and adultFemale and model:GetAttribute("AppearancePortId") == "st_petersburg"
			and (official or merchant or variant % 3 == 0) then regionalHeadwear = "acc_stone_kokoshnik"
		elseif accessoryAllowed then
			if adultFemale and not guard and not sailor then regionalHeadwear = "acc_europe_bonnet"
			elseif adultMale and year >= 1680 and (official or guard or merchant or sailor) then regionalHeadwear = "acc_europe_tricorn" end
		end
		regionalHeadwearExpected = regionalHeadwear
		local loaded = regionalHeadwear and peopleNow and peopleNow:FindFirstChild(regionalHeadwear)
		if regionalHeadwear and AssetIds["People/" .. regionalHeadwear] and residentWearableReady(loaded, true) then
			-- 초기 착용 비율은 기존 실물 모자 슬롯을 따른다. 실제 화면 적합성은 기존 Studio 검사로 확인한다.
			accessory = { regionalHeadwear, "Head", 1.65, 1.35, 1.65, 0.35 }
		else
			regionalHeadwear = nil
		end
	end
	if suppressHeadwear and accessory and accessory[2] == "Head" then accessory = nil end
	if accessory and AssetIds["People/" .. accessory[1]] then
		specs = table.clone(specs)
		table.insert(specs, accessory)
	end
	if bodyAccessory and bodyAccessory ~= accessory and (not accessory or accessory[2] == "Head") then
		specs = table.clone(specs)
		table.insert(specs, bodyAccessory)
	end
	-- [실제 직업 소품] 35개 직업별 기존 Relics/Cargo 등록 모델을 동일한 R15 착용 루프에 넣는다.
	-- 사람/몬스터/장비의 원본 메시를 복제해서 붙일 뿐 물리·관절·게임 규칙은 바꾸지 않는다.
	if jobGear and AssetIds[jobGear[1]] then
		if specs == MOB_OUTFIT_PARTS[profile] then specs = table.clone(specs) end
		table.insert(specs, jobGear)
	end
	-- [얼굴 다양화] 같은 남성 주민 얼굴 반복을 줄이려 성격 값 3인 남성(두건 없는 직업)에 등록 수염을 더한다.
	-- 수염은 헤어 교체·높이 보정·헤어 슬롯 정리·예비 머리 숨김 대상이 아니다. 직업·저장·전투 불변.
	local beardPersona = math.floor(math.clamp(tonumber(model:GetAttribute("MotionPersonality")) or 1, 1, 3))
	local noBeard = gender == "female" or model:GetAttribute("Age") == "child"
	local beardEligible = npcOutfit and not noBeard and type(year) == "number" and year >= 1500 and year < 1800
		and (beardPersona == 3 or (citizenResident and model:GetAttribute("Age") == "elder" and beardPersona == 2))
		and string.sub(profile, -5) == "_male"
		and model:GetAttribute("Age") ~= "child"
		and profession ~= "clergy" and string.find(profile, "clergy", 1, true) == nil
	if npcOutfit and (noBeard or (citizenResident and not captainGender and not beardEligible)) then
		-- A recycled resident must not retain the previous adult man's beard.
		-- Only exact locally cloned beard slots are removed; all other head/hair/accessories remain.
		for _, worn in model:GetChildren() do
			local asset=worn.Name:match("^R15Asset_(hair_[%w_]+)_Head$")
			if asset and NPC_BEARD_FIT[asset] and (worn:IsA("Model") or worn:IsA("Accessory")) then worn:Destroy() end
		end
		model:SetAttribute("NpcVisibleBeardMesh", nil)
	end
	local shelf = ReplicatedStorage:FindFirstChild("MareAssets")
	local people = shelf and shelf:FindFirstChild("People")
	if beardEligible then
		local options = Pose.residentJobBeardChoices(culture, profile, model:GetAttribute("Age"), model:GetAttribute("NpcHairVariant"))
		local selected = nil
		for _, choice in options or {} do
			local loaded = people and people:FindFirstChild(choice)
			if AssetIds["People/" .. choice] and residentWearableReady(loaded, true) then
				selected = choice
				break
			end
		end
		-- 기존 공용 등록 수염은 지역 후보가 아직 로드되지 않을 때 대체 후보로 유지한다.
		if not selected and detailAllowed and AssetIds["People/hair_beard"] then selected = "hair_beard" end
		if selected and residentWearableReady(people and people:FindFirstChild(selected), true) then
			specs = table.clone(specs)
			table.insert(specs, { selected, "Head", 1.14, 1.25, 1.15, 0.18 })
		elseif selected then
			-- 등록/로드를 구분하고 기존 정상 수염은 교체 성공 전까지 보존한다.
			table.insert(missing, selected .. ":pending")
		end
	end

	-- [주민 기본복 유지] 원본 peasant/ranger 몸체 GLB는 팔 소매와 등·옆면까지 포함한다.
	-- 조끼/외투/경비복은 장식적 부분 외피라서 기본 몸체를 지우면 R15 기본 팔이 드러난다.
	-- 기존 기본복 위에 등록 겉옷을 착용하고 계절별 겉옷끼리만 정리한다.

	-- [기본 복식 재질] 실제 GLB가 지연될 때도 병종별 실루엣·소재가 다르게 보인다.
	-- 얼굴·피부·R15 관절은 원본 그대로, 몸통·장갑·장화의 표시용 재질만 한 번 교정한다.
	if not npcOutfit and model:GetAttribute("MobMaterialProfileApplied") ~= profile then
		local armored = profile == "knight" or profile == "warlord"
		local leather = profile == "brute" or profile == "rogue" or profile == "ranger"
		local cloth = if armored then Color3.fromRGB(59, 68, 79)
			elseif profile == "bombard" then Color3.fromRGB(100, 75, 59)
			elseif profile == "pirate_female" then Color3.fromRGB(103, 83, 69)
			elseif leather then Color3.fromRGB(81, 89, 77)
			else Color3.fromRGB(114, 89, 70)
		local steel = if profile == "warlord" then Color3.fromRGB(80, 93, 105) else Color3.fromRGB(115, 123, 131)
		-- [두목 소재] 등록 원본 PBR은 보존하고 노출된 R15 기본복만 역할별 색·표면을 정한다.
		if bossSpecs then
			cloth = if bossRole == "pirate" then Color3.fromRGB(43, 65, 92)
				elseif bossRole == "bandit" then Color3.fromRGB(73, 58, 46)
				elseif bossRole == "hunter" then Color3.fromRGB(61, 78, 49)
				elseif bossRole == "warden" then Color3.fromRGB(60, 66, 75)
				elseif bossRole == "looter" then Color3.fromRGB(91, 74, 54)
				elseif bossRole == "caravan" then Color3.fromRGB(139, 104, 65)
				elseif bossRole == "mine" then Color3.fromRGB(91, 63, 46)
				else Color3.fromRGB(65, 78, 96)
			steel = if bossRole == "looter" then Color3.fromRGB(95, 83, 67) else Color3.fromRGB(116, 128, 141)
		end
		local head = model:FindFirstChild("Head")
		for _, part in model:GetChildren() do
			if not part:IsA("BasePart") or part.Name == "HumanoidRootPart" or part.Name == "Head" then continue end
			local n = part.Name
			-- [원본 재질 보존] 이미 텍스처가 있는 리그 표면은 덧칠하지 않는다.
			local textured = surfaceHasMaps(part:FindFirstChildOfClass("SurfaceAppearance")) or part.MaterialVariant ~= ""
				or (part:IsA("MeshPart") and part.TextureID ~= "")
			if not textured then
				for _, child in part:GetChildren() do
					if (child:IsA("SpecialMesh") and child.TextureId ~= "")
						or ((child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "") then
						textured = true
						break
					end
				end
			end
			if textured then continue end
			-- 기존 리그의 맨손·맨팔은 피부 그대로 두고 가죽 장갑과 구별한다.
			if (n:find("Hand", 1, true) or n:find("Arm", 1, true))
				and head and head:IsA("BasePart") and part.Color == head.Color
				and part.Material == Enum.Material.SmoothPlastic then continue end
			if n:find("Hand", 1, true) or n:find("Foot", 1, true) then
				if part.Material ~= Enum.Material.Metal then
					part.Material = Enum.Material.Leather
					part.Color = part.Color:Lerp(Color3.fromRGB(53, 42, 36), 0.52)
					part.Reflectance = 0
				end
			elseif armored and (n:find("Arm", 1, true) or n:find("Leg", 1, true) or n == "UpperTorso") then
				part.Material = Enum.Material.Metal
				part.Color = part.Color:Lerp(steel, 0.64)
				part.Reflectance = 0.025
			elseif n:find("Torso", 1, true) or n:find("Arm", 1, true) then
				part.Material = if leather then Enum.Material.Leather else Enum.Material.Fabric
				part.Color = part.Color:Lerp(cloth, 0.56)
				part.Reflectance = 0
			elseif n:find("Leg", 1, true) then
				part.Material = Enum.Material.Fabric
				part.Color = part.Color:Lerp(cloth:Lerp(Color3.new(0, 0, 0), 0.24), 0.45)
				part.Reflectance = 0
			end
		end
		model:SetAttribute("MobMaterialProfileApplied", profile)
	end

	-- [승인 메시 부착] 천/가죽/강철/머리카락을 부위별로 구분하며 실제 원본 텍스처와 PBR 맵은 보존한다.
	local attached = 0
	-- [외형 상태 분리] 실제 표시·의도적 원거리 생략·통합 제거·근거리 실패를 따로 센다.
	-- 숨긴 메시를 "표시됨"으로 세지 않고, 실패한 필수 복장은 이름과 원인을 남긴다.
	local visibleCount, lodHidden, merged = 0, 0, 0
	local garmentVisible, accessoryVisible = 0, 0
	local residentBoots = if citizenResident or not npcOutfit then {} else nil
	if citizenResident then
		for _, spec in specs do
			if (cultureSlots[spec[1]] or spec[1]) == "outfit_boot" and (detailAllowed or cultureSlots[spec[1]]) then
				detailKinds = 1 -- 한 벌을 먼저 예약하고 기존 3/4/99종 예산 안에서 나머지를 선택.
				break
			end
		end
	end
	local cultureVisible = false
	local bootStatus, officialBootPair
	if citizenResident and profession == "docker" and RESIDENT_WESTERN_BOOT_COUNTRIES[residentShoeNation] then
		if AssetIds["People/" .. OfficialAdvancedRig.workBoots] then
			officialBootPair, bootStatus = OfficialAdvancedRig.tryWorkBoots(model, peopleNow, Instance.new, Enum.AccessoryType)
		else
			bootStatus = "REGISTRATION_PENDING"
		end
		model:SetAttribute("NpcOfficialWorkBootStatus", bootStatus)
	end
	local emittedOfficialBoots = {}

	-- The actual registered low-bun import contains an unwanted baked face overlay.
	-- Remove only that exact local hair slot; the existing resident fallback reconciliation
	-- restores Hair/Scalp, never the Head or a real face decal.
	if citizenResident then
		model:SetAttribute("NpcLowBunImportStatus", nil)
		local wrong = model:FindFirstChild("R15Asset_hair_low_bun_Head")
		if wrong and require(script.Parent.MareWardrobe).knownWrongLowBunImport(wrong, AssetIds["People/hair_low_bun"]) then
			wrong:Destroy()
			merged += 1
			model:SetAttribute("NpcLowBunImportStatus", "known_wrong_import_removed")
		end
	end

	for _, spec in specs do
		local assetName, boneName = spec[1], spec[2]
		local beardFit = NPC_BEARD_FIT[assetName]
		-- The shared R15 beard has a measured face anchor. Leave any explicit mob offset alone.
		local measuredMobBeard = not npcOutfit and boneName == "Head" and assetName == "hair_beard" and spec[8] == nil
		local residentHeadFit = (citizenResident or measuredMobBeard) and boneName == "Head" and Pose.ResidentHeadwear.get(assetName)
		local checkHeadGeometry = boneName == "Head" and (npcOutfit or measuredMobBeard)
		local baseSlot = cultureSlots[assetName] or assetName
		local residentBoot = residentBoots ~= nil and baseSlot == "outfit_boot"
		if residentBoot and officialBootPair and (boneName == "LeftLowerLeg" or boneName == "RightLowerLeg") then
			local old = model:FindFirstChild("R15Asset_" .. assetName .. "_" .. boneName)
			if old then old:Destroy() end
			residentBoots[boneName] = true
			attached += 1
			if not emittedOfficialBoots[boneName] then visibleCount += 1; emittedOfficialBoots[boneName] = true end
			continue
		end
		local propGroup, propName = string.match(assetName, "^(Relics)/(.+)$")
		if not propGroup then propGroup, propName = string.match(assetName, "^(Cargo)/(.+)$") end
		local jobProp = propGroup ~= nil
		local slotName = "R15Asset_" .. string.gsub(assetName, "/", "_") .. "_" .. boneName
		if suppressHeadwear and boneName == "Head" and (string.sub(assetName, 1, 4) == "acc_"
			or string.sub(assetName, 1, 4) == "cc0_") then
			continue
		end
		-- [기존 고밀도 모자] 원본 증빙 7696 삼각형: 원거리 표시 부담이 큰 개별 장신구다.
		-- 기존 모자가 있는 모바일 원거리 주민만 실물 깃털모자를 숨긴다. 근거리에서 같은 슬롯을 복원한다.
		if npcOutfit and assetName == "acc_feather_hat" and UserInputService.TouchEnabled
			and detailLimit == 3 and model:FindFirstChild("Hat") then
			local inactive = model:FindFirstChild(slotName)
			if inactive then
				for _, part in inactive:GetDescendants() do
					if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
				end
			end
			lodHidden += 1
			continue
		end
		-- [모바일 원거리] 소형 직업 도구는 렌더링에서만 제외한다.
		-- 기존 소품은 보관해 가까워질 때 재복제 없이 복구한다.
		if jobProp and UserInputService.TouchEnabled and detailLimit == 3 then
			local inactive = model:FindFirstChild(slotName)
			if inactive then
				for _, part in inactive:GetDescendants() do
					if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
				end
			end
			-- [거리 숨김] 표시 생략과 실제 부착은 별도로 집계한다.
			lodHidden += 1
			continue
		end
		-- [입체 복식 거리 제어] 근접 시 추가 메시를 장착하고 멀어지면 보이는 부품만 숨긴다.
		-- 이미 생성된 원본은 재복제하지 않으므로 LOD 왕복 시 메시/메모리가 중복되지 않는다.
		if string.sub(assetName, 1, 7) == "outfit_" then
			local allowed = residentBoot or ((detailAllowed or cultureSlots[assetName] ~= nil) and (residentBoot or not mobileEssentials or mobileEssentials[baseSlot] == true
				or (citizenResident and boneName == "UpperTorso" and cultureSlots[assetName] ~= nil and residentOuterLayer(assetName))))
				or (bossSpecs ~= nil and type(year) == "number" and year >= 1500 and year < 1800)
			if allowed and not residentBoot and not detailOrder[assetName] then
				detailKinds += 1
				detailOrder[assetName] = detailKinds
			end
			-- A boot pair is part of the base resident silhouette, not optional trim.
			if not allowed or (not residentBoot and detailOrder[assetName] > detailLimit) then
				local inactive = model:FindFirstChild("R15Asset_" .. assetName .. "_" .. boneName)
				if inactive then
					for _, part in inactive:GetDescendants() do
						if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
					end
				end
				-- [거리 숨김] 표시 생략과 실제 부착은 별도로 집계한다.
				lodHidden += 1
				continue
			end
		end
		-- [신규 메시 자동 선택] 실제로 등록된 머리만 기존 스타일·성별·직업에 맞춰 교체한다.
		-- 신규 등록이 없으면 기등록 긴머리/올림머리/짧은머리를 정확히 보존한다.
		if npcOutfit and string.sub(assetName, 1, 5) == "hair_" and assetName ~= "hair_beard" and not beardFit and assetName ~= cultureHair and assetName ~= professionHair then
			local hairstyle = model:GetAttribute("NpcHairStyle")
			local femaleLong = profile == "citizen_female" or profile == "citizen_official_female"
				or profile == "citizen_sailor_female" or profile == "citizen_artisan_female"
				or profile == "companion_female"
			local preferred = NPC_REGISTERED_HAIR[profile]
			local options = preferred and preferred[hairstyle or "short"]
			-- 지역 원본을 기다리는 동안 기등록 일반 머리만 사용한다. 서양 궁정 곱슬/왕관형
			-- 땋은 머리를 동아시아 전통 헤어로 오인하지 않도록 후보를 제한한다.
			if eastResident then
				options = if hairstyle == "bun" then { "hair_low_bun", "hair_buns" }
					elseif hairstyle == "long" then { "hair_long", "hair_side_braid" }
					elseif model:GetAttribute("AppearanceGender") == "female" then { "hair_simpleparted", "hair_buzzedfemale" }
					else { "hair_simpleparted", "hair_buzzed" }
			end
			-- [실물 등록/로드 전수] 3가지 성격만으로 머리를 고르던 제한을 제거한다.
			-- 머리 후보 중 실제 등록되고 로드된 모델을 변형 번호 순서로 찾는다.
			local variation = math.clamp(math.floor(tonumber(model:GetAttribute("NpcHairVariant")) or 1), 1, 8)
			local candidate = nil
			if type(options) == "table" and #options > 0 then
				for offset = 0, #options - 1 do
					local choice = options[((variation - 1 + offset) % #options) + 1]
					local loaded = people and people:FindFirstChild(choice)
					local periodOk = not citizenResident or choice ~= "hair_court_curls" or (type(year) == "number" and year >= 1650
						and (EUROPEAN_DETAIL_CULTURES[culture] or culture == "hanse"))
					if periodOk and AssetIds["People/" .. choice] and residentWearableReady(loaded, true) then
						candidate = choice
						break
					end
				end
			end
			if candidate and AssetIds["People/" .. candidate] and people and people:FindFirstChild(candidate) then
				assetName = candidate
			elseif femaleLong and hairstyle == "long" then
				if AssetIds["People/hair_long"] and residentWearableReady(people and people:FindFirstChild("hair_long"), true) then assetName = "hair_long" end
			elseif femaleLong and hairstyle == "bun" then
				if AssetIds["People/hair_buns"] and residentWearableReady(people and people:FindFirstChild("hair_buns"), true) then assetName = "hair_buns" end
			end
			-- [실제 헤어 슬롯] 교체 확정된 메시 이름으로 슬롯을 찾고 중복 머리 장착을 방지한다.
			slotName = "R15Asset_" .. string.gsub(assetName, "/", "_") .. "_" .. boneName
		end
		if citizenResident and boneName == "Head" and assetName == "hair_low_bun"
			and require(script.Parent.MareWardrobe).knownWrongLowBunImport(people and people:FindFirstChild(assetName), AssetIds["People/" .. assetName]) then
			model:SetAttribute("NpcLowBunImportStatus", "known_wrong_import_fallback")
			table.insert(missing, assetName .. ":known_wrong_import")
			continue
		end
		local equipped = model:FindFirstChild(slotName)
		if equipped and sevilleTrouserAsset and sevilleTrouserMesh and assetName == sevilleTrouserAsset then
			local overlay = equipped:FindFirstChild(sevilleTrouserMesh, true)
			local saved = overlay and overlay:GetAttribute("MareBeforeSevilleTrouser")
			if overlay and overlay:IsA("MeshPart") and type(saved) == "number" then
				overlay.LocalTransparencyModifier = saved
				overlay:SetAttribute("MareBeforeSevilleTrouser", nil)
			end
		end
		local previousHead = nil
		-- The exact observed wrong upload must not conceal the already attached backup scalp.
		-- Retry normally when the registered import has been corrected, preserving the transactional path.
		if citizenResident and Pose.osakaWrongHairScope(model, assetName, AssetIds["People/" .. assetName]) then
			local source = people and people:FindFirstChild(assetName)
			local badSource = Pose.osakaWrongHairImport(source)
			local badWorn = Pose.osakaWrongHairImport(equipped)
			if Pose.osakaHairFallbackAttached(model) and (badSource or (badWorn and not source)) then
				if badWorn then equipped:Destroy(); merged += 1 end
				model:SetAttribute("NpcOsakaHairImportStatus", "known_wrong_import_fallback")
				table.insert(missing, assetName .. ":known_wrong_import")
				continue
			elseif badWorn and residentWearableReady(source, true) and not badSource then
				previousHead = equipped
				equipped = nil
			end
			model:SetAttribute("NpcOsakaHairImportStatus", if badWorn or badSource then "known_wrong_import_no_fallback" else nil)
		end
		-- Ignore intentional distance hiding here: a sound worn mesh must
		-- take the existing LOD restore path instead of being cloned again.
		if equipped and checkHeadGeometry
			and not Pose.residentHeadAttachmentReady(equipped, model:FindFirstChild("Head"), true) then
			previousHead = equipped
			equipped = nil
		end
		if equipped and citizenResident and Pose.osakaMaleHairApplicable(model, assetName, AssetIds["People/" .. assetName])
			and equipped:GetAttribute("NpcOsakaMaleHairFit") == nil
			and residentWearableReady(people and people:FindFirstChild(assetName), true) then
			previousHead = equipped
			equipped = nil
		end
		-- [기등록 수염 재정렬] 이전 버전의 머리 중앙 부착 수염만, 원본이 준비됐을 때 다시 장착한다.
		-- 자산 로드 실패 시 기존 수염을 보존하고 새 메시를 임의 생성하지 않는다.
		if equipped and npcOutfit and assetName == "hair_beard"
			and equipped:GetAttribute("NpcBeardFitVersion") ~= 1
			and AssetIds["People/hair_beard"] and people and people:FindFirstChild("hair_beard") then
			-- 새 수염의 장착이 성공할 때까지 기존 슬롯을 보존한다.
			previousHead = equipped
			equipped = nil
		end
		-- Refit a worn older version once, while keeping it if the source or weld fails.
		if equipped and residentHeadFit
			and equipped:GetAttribute("NpcResidentHeadFit") ~= Pose.ResidentHeadwear.fitVersion
			and AssetIds["People/" .. assetName]
			and residentWearableReady(people and people:FindFirstChild(assetName), true) then
			previousHead = equipped
			equipped = nil
		end
		if equipped then
			if npcOutfit and assetName == regionalHeadwear and boneName == "Head" then
				equipped:SetAttribute("ResidentRegionalHeadwear", true)
			end
			-- [거리 복귀] 기존 메시를 재생성하지 않고 의복·헤어·장신구의 숨김만 복원한다.
			if string.sub(assetName, 1, 7) == "outfit_" or string.sub(assetName, 1, 4) == "cc0_"
				or string.sub(assetName, 1, 4) == "acc_" or string.sub(assetName, 1, 5) == "hair_" or jobProp then
				for _, part in equipped:GetDescendants() do
					if part:IsA("BasePart") then part.LocalTransparencyModifier = 0 end
				end
			end
			-- [실물 장착 판정] 기존 슬롯의 모든 부품이 투명하면 성공으로 계산하지 않는다.
			local equippedVisible = false
			for _, part in equipped:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 0.95 and part.LocalTransparencyModifier < 0.95
					and (not checkHeadGeometry or Pose.ResidentHeadwear.visibleGeometry(part)) then
					equippedVisible = true
					break
				end
			end
			if not equippedVisible then
				table.insert(missing, assetName .. ":invisible")
				continue
			end
			-- Existing worn copies also get the new matte base; never touch prop or hair materials.
			if npcOutfit and not jobProp and string.sub(assetName, 1, 5) ~= "hair_" then
				for _, part in equipped:GetDescendants() do Pose.matteCommonCloth(part) end
			end
			if cultureSlots[assetName] and cultureSlots[assetName] ~= assetName
				and not (residentShoePair and residentShoePair[boneName] == assetName) then
				local previous = model:FindFirstChild("R15Asset_" .. cultureSlots[assetName] .. "_" .. boneName)
				if previous then previous:Destroy(); merged += 1 end
			end
			if residentBoot then residentBoots[boneName] = true end
			attached += 1
			visibleCount += 1
			if cultureSlots[assetName] or assetName == cultureHair then cultureVisible = true end
			if string.sub(assetName, 1, 7) == "outfit_" then garmentVisible += 1 end
			if beardFit or string.sub(assetName, 1, 4) == "acc_"
				or string.sub(assetName, 1, 4) == "cc0_" then accessoryVisible += 1 end
			continue
		end
		local assetKey = if jobProp then assetName else "People/" .. assetName
		local registeredId = AssetIds[assetKey]
		local sourceGroup = if jobProp then shelf and shelf:FindFirstChild(propGroup) else people
		local source = registeredId and sourceGroup and sourceGroup:FindFirstChild(if jobProp then propName else assetName)
		local target = model:FindFirstChild(boneName)
		local acceptableSource = source and (source:IsA("Model") or (not jobProp and source:IsA("Accessory")))
		if not (acceptableSource and target and target:IsA("BasePart")) then
			table.insert(missing, assetName .. ":" .. (if not registeredId then "unregistered"
				elseif not source then "not_loaded" elseif not target then "no_bone" else "bad_source"))
			continue
		end
		local skin = source:Clone()
		skin.Name = slotName
		local parts = {}
		local visibleHeadwearParts = 0
		for _, item in skin:GetDescendants() do
			if item:IsA("Script") or item:IsA("LocalScript") or item:IsA("ModuleScript")
				or item:IsA("Humanoid") or item:IsA("Animator") or item:IsA("Motor6D")
				or item:IsA("WeldConstraint") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				table.insert(parts, item)
				if item.Transparency < 0.95 and item.LocalTransparencyModifier < 0.95
					and (not checkHeadGeometry or Pose.ResidentHeadwear.visibleGeometry(item)) then
					visibleHeadwearParts += 1
				end
			end
		end
		-- [사진 보정] 투명한 실물 헤어·깃털모자는 정식 장착으로 세지 않는다.
		-- 예비 모발과 모자가 숨겨져 빈 두피/정수리가 나타나는 상황을 방지한다.
		-- [원본 가시성] 머리·장신구뿐 아니라 투명 복장도 실제 장착으로 인정하지 않는다.
		if visibleHeadwearParts == 0 then
			table.insert(missing, assetName .. ":invisible")
			skin:Destroy()
			continue
		end
		-- [모바일·리그 안전] 통짜 다관절 인물이나 과도한 메시 파츠는 덧씌우지 않는다.
		if #parts < 1 or #parts > 12 then
			table.insert(missing, assetName .. ":parts_" .. #parts)
			skin:Destroy(); continue
		end
		-- [착용 실패 원인 보존] 외형만 실패해도 NPC 전체를 끊지 않고 원인을 OutfitMissing에 남긴다.
		local ok, fitError = pcall(function()
			-- [Roblox 공식 착용] 등록 원본이 Accessory 규격일 때만 네이티브 장착을 사용한다.
			-- 기존 GLB 모델에 가짜 케이지나 장착점을 만들지 않는다.
			local footName = if residentBoot and boneName == "LeftLowerLeg" then "LeftFoot"
				elseif residentBoot and boneName == "RightLowerLeg" then "RightFoot" else nil
			local foot = footName and model:FindFirstChild(footName)
			if foot and not foot:IsA("BasePart") then foot = nil end
			local native = not jobProp and (if skin:IsA("Accessory") then skin else skin:FindFirstChildWhichIsA("Accessory", true))
			if native then
				local handle = native:FindFirstChild("Handle")
				local humanoid = model:FindFirstChildOfClass("Humanoid")
				if not humanoid or not handle or not handle:IsA("BasePart") or #parts ~= 1
					or parts[1] ~= handle then error("invalid native accessory") end
				-- 등록 신발의 장착점은 같은 쪽 발에서 먼저 찾는다.
				local mountPart = foot or target
				local attachment, bodyAttachment
				for _, point in handle:GetChildren() do
					if point:IsA("Attachment") then
						local match = mountPart:FindFirstChild(point.Name)
						if match and match:IsA("Attachment") then attachment, bodyAttachment = point, match; break end
					end
				end
				if not attachment or not bodyAttachment then error("native attachment missing") end
				local layer = handle:FindFirstChildOfClass("WrapLayer")
				if layer then
					if not handle:IsA("MeshPart") or not layer.Enabled or not mountPart:FindFirstChildOfClass("WrapTarget") then
						error("native cage missing")
					end
					-- 신발은 부착되는 발의 케이지가 필요하다. 전신복은 기존 몸 케이지 확인을 유지한다.
					if not residentBoot then
						for _, name in { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
							"LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" } do
							local limb = model:FindFirstChild(name)
							if not limb or not limb:FindFirstChildOfClass("WrapTarget") then error("native body cage missing") end
						end
					end
				end
				-- 원본 장착점·케이지·재질을 보존하고, 원본에 남은 이전 연결만 제거한다.
				for _, joint in handle:GetChildren() do
					if joint:IsA("JointInstance") then joint:Destroy() end
				end
				handle.Anchored, handle.CanCollide, handle.CanTouch, handle.CanQuery = false, false, false, false
				handle.Massless = true
				if native ~= skin then
					native.Parent = nil
					skin:Destroy()
					skin = native
				end
				skin.Name = slotName
				humanoid:AddAccessory(native)
				-- 클라이언트 생성 주민에서 AddAccessory가 용접을 만들지 못할 수 있다.
				-- 공식 Attachment 좌표로 동일한 연결만 만든다(메시 크기·피벗 추측 없음).
				local weld = handle:FindFirstChild("AccessoryWeld")
				if weld and (not weld:IsA("Weld") or not weld.Enabled or weld.Part0 ~= handle or weld.Part1 ~= mountPart) then
					weld:Destroy()
					weld = nil
				end
				if not weld then
					handle.CFrame = bodyAttachment.WorldCFrame * attachment.CFrame:Inverse()
					weld = Instance.new("Weld")
					weld.Name = "AccessoryWeld"
					weld.Part0, weld.Part1 = handle, mountPart
					weld.C0, weld.C1 = attachment.CFrame, bodyAttachment.CFrame
					weld.Parent = handle
				end
				if native.Parent ~= model or not weld.Enabled or weld.Part0 ~= handle or weld.Part1 ~= mountPart then
					error("native attachment failed")
				end
				if checkHeadGeometry and not Pose.residentHeadAttachmentReady(native, mountPart) then
					error("native head geometry hidden")
				end
				skin:SetAttribute("NpcNativeWearMode", if layer then "layered" else "rigid")
				if residentHeadFit then skin:SetAttribute("NpcResidentHeadFit", Pose.ResidentHeadwear.fitVersion) end
				if beardFit then skin:SetAttribute("NpcBeardFitVersion", 1) end
				if assetName == regionalHeadwear and boneName == "Head" then skin:SetAttribute("ResidentRegionalHeadwear", true) end
				return
			end
			local bounds, ext = skin:GetBoundingBox()
			if ext.X < 0.01 or ext.Y < 0.01 or ext.Z < 0.01 then error("empty mesh") end
			-- [소매·장화 실물 맞춤] 흰 띠처럼 과대 출력되던 커프/장화의 R15 관절 대비 높이를 줄인다.
			-- 기존 메시·관절·피부/복장 색상과 직업별 착용 슬롯은 그대로 사용한다.
			local belt = npcOutfit and baseSlot == "outfit_belt"
			local cuff = npcOutfit and baseSlot == "outfit_cuff"
			local boot = npcOutfit and baseSlot == "outfit_boot" or residentBoot
			local beard = npcOutfit and beardFit ~= nil
			local modular = citizenResident and (string.match(assetName, "^%a+_peasant_") or string.match(assetName, "^%a+_ranger_"))
				and (assetName:match("_body$") or assetName:match("_arms$") or assetName:match("_legs$") or assetName:match("_feet$") or assetName:match("_feet_boots$"))
			local section = if modular and assetName:match("_arms$") then "arms"
				elseif modular and assetName:match("_legs$") then "legs" else nil
			local sectionFit, sectionError
			if section then
				sectionFit, sectionError = Pose.residentSectionFit(skin, model, section, registeredId)
				if not sectionFit then error(sectionError) end
			end
			local sourceLeft = modular and skin:FindFirstChild("upperarm_l", true)
			local sourceRight = modular and skin:FindFirstChild("upperarm_r", true)
			local sourceHipL = modular and skin:FindFirstChild("thigh_l", true)
			local sourceHipR = modular and skin:FindFirstChild("thigh_r", true)
			local left = modular and model:FindFirstChild("LeftUpperArm")
			local right = modular and model:FindFirstChild("RightUpperArm")
			local leftHip = modular and model:FindFirstChild("LeftUpperLeg")
			local rightHip = modular and model:FindFirstChild("RightUpperLeg")
			local sl = left and left:FindFirstChild("LeftShoulderRigAttachment")
			local sr = right and right:FindFirstChild("RightShoulderRigAttachment")
			local hl = leftHip and leftHip:FindFirstChild("LeftHipRigAttachment")
			local hr = rightHip and rightHip:FindFirstChild("RightHipRigAttachment")
			local rigFit = sourceLeft and sourceLeft:IsA("Bone") and sourceRight and sourceRight:IsA("Bone")
				and sourceHipL and sourceHipL:IsA("Bone") and sourceHipR and sourceHipR:IsA("Bone")
				and sl and sl:IsA("Attachment") and sr and sr:IsA("Attachment")
				and hl and hl:IsA("Attachment") and hr and hr:IsA("Attachment")
			if modular and not sectionFit and not rigFit and not assetName:match("_body$") then error("modular rig missing") end
			-- [수염 전용 크기] 얼굴용 실물 수염을 머리카락 크기(가로 114%, 높이 125%)로 늘리지 않는다.
			-- 다른 헤어·소매·장화·모자는 원래 비율을 유지한다.
			local ratio = math.min(
				target.Size.X * (if belt then 1.04 elseif cuff then 1.02 elseif boot then 1.05 elseif beard then beardFit[1] else spec[3]) / ext.X,
				target.Size.Y * (if belt then 0.38 elseif cuff then 0.36 elseif boot then 0.94 elseif beard then beardFit[2] else spec[4]) / ext.Y,
				target.Size.Z * (if belt then 1.04 elseif cuff then 1.08 elseif boot then 1.07 elseif beard then beardFit[3] else spec[5]) / ext.Z
			)
			-- 분리 복식은 메시 전체 경계가 아니라 동일 원본의 어깨·골반 거리로 배율을 계산한다.
			if sectionFit then
				ratio = sectionFit.ratio
			elseif rigFit then
				local sourceSpan = (sourceRight.WorldPosition - sourceLeft.WorldPosition).Magnitude
				local targetSpan = (sr.WorldPosition - sl.WorldPosition).Magnitude
				if sourceSpan < 0.0001 or targetSpan < 0.0001 then error("invalid modular shoulder span") end
				ratio = targetSpan / sourceSpan
			end
			-- [지역 상의 맞춤] 원본 전신복을 통째로 숨기지 않고 몸통 피복을 확보한다.
			if citizenResident and boneName == "UpperTorso" and cultureSlots[assetName] and (residentOuterLayer(assetName) or cultureSlots[assetName] == "outfit_guard") then
				local cover = math.max((target.Size.X + 0.06) / ext.X, (target.Size.Z + 0.06) / ext.Z)
				local ceiling = math.min(target.Size.X * 1.30 / ext.X, target.Size.Y * 1.60 / ext.Y, target.Size.Z * 1.35 / ext.Z)
				ratio = math.max(ratio, math.min(cover, ceiling))
			end
			-- [헤어 장착 비율] 긴 머리를 머리 높이 한 칸에 압축하면 숱과 폭이 사라진다.
			-- 실물 헤어는 R15 두상 폭·깊이를 우선 맞추고 머리형에 필요한 아래쪽 길이를 허용한다.
			-- 원본 메시·R15 관절·모자 부착점은 바꾸지 않고 과도한 머리 길이는 제한한다.
			if npcOutfit and string.sub(assetName, 1, 5) == "hair_" and assetName ~= "hair_beard" and not beardFit then
				local hairStyle = model:GetAttribute("NpcHairStyle")
				if assetName == cultureHair and sharedCultureHairStyle then hairStyle = sharedCultureHairStyle end
				local hairHeightAllowance = if hairStyle == "long" then 2.20
					elseif hairStyle == "bun" then 1.68 else 1.42
				ratio = math.min(target.Size.X * spec[3] / ext.X,
					target.Size.Y * hairHeightAllowance / ext.Y,
					target.Size.Z * spec[5] / ext.Z)
				-- [숱 2026-12-24 오너 실게임: 주민·주인공 모두 대머리처럼 얇다] 두상에 딱 붙인 얇은 캡 → 10% 풍성하게.
				ratio *= 1.10
			end
			if residentHeadFit and residentHeadFit.dimensions then
				ratio = Pose.ResidentHeadwear.hatRatio(residentHeadFit, target.Size, ext)
			end
			if foot and boot and assetName ~= "outfit_boot" then
				ratio = math.min(foot.Size.X * 1.12 / ext.X, foot.Size.Y * 1.25 / ext.Y, foot.Size.Z * 1.18 / ext.Z)
			end
			-- [주민 복식 절대 배율] 경계 크기로 구한 값은 현재 모델에 대한 상대 배율이다.
			-- ScaleTo는 절대 배율이므로 기존 수입 배율을 반영해 소매·겉옷·헤어의 과대/과소 장착을 방지한다.
			-- 전투 몬스터와 직업 도구의 기존 크기는 보존한다.
			if residentBoot and not npcOutfit then ratio *= skin:GetScale() end
			if npcOutfit and not jobProp then ratio *= skin:GetScale() end
			if ratio <= 0 or ratio ~= ratio or ratio > 100 then error("invalid scale") end
			skin:ScaleTo(ratio)
			-- [Roblox API] GetBoundingBox() 첫 반환값은 CFrame, 둘째 반환값이 Vector3 크기다.
			-- 이전에는 CFrame.Size를 읽어 헤어 장착이 항상 fit_failed로 떨어졌다.
			bounds, ext = skin:GetBoundingBox()
			-- [직업 도구 자연스러운 고정] 기존 부착 좌표에 필요한 도구 기울기만 적용한다.
			-- 근접 보행·망치질에는 손/허리 R15 관절을 따라가며 접지/충돌 판정이 없다.
			-- [헤어 두상 정렬] 긴 머리는 메시 전체 중심이 아니라 정수리 윗선을 기준으로 맞춘다.
			-- 기존 헤어 크기·리그·장착 대상은 유지하고 뒤쪽 긴 머리의 공중부양만 방지한다.
			local hairOffsetY = spec[6]
			local hairOffsetZ = spec[8] or 0
			local hairYaw = if npcOutfit and boneName == "Head" and not beardFit
				then RESIDENT_BACK_HAIR_YAW[assetName] or 0 else 0
			if bossSpecs and string.sub(assetName, 1, 5) == "hair_" and assetName ~= "hair_beard" and not beardFit then
				-- 기존 원본 머리의 윗선을 두상에 맞춰 얼굴 가림을 줄인다.
				hairOffsetY = 0.67 - ext.Y * 0.5 / target.Size.Y
			elseif npcOutfit and string.sub(assetName, 1, 5) == "hair_" and assetName ~= "hair_beard" and not beardFit then
				local hairStyle = model:GetAttribute("NpcHairStyle")
				if assetName == cultureHair and sharedCultureHairStyle then hairStyle = sharedCultureHairStyle end
				local crownY = if hairStyle == "bun" then 0.79 elseif hairStyle == "long" then 0.67 else 0.65
				hairOffsetY = crownY - ext.Y * 0.5 / target.Size.Y
					hairOffsetY = math.min(hairOffsetY, 0.44 + ext.Y * 0.5 / target.Size.Y)
				-- [짧은 머리 얼굴 간섭] 눈높이까지 내려온 넓은 머리만 제한적으로 뒤로 이동한다.
				-- 긴 머리·쪽머리·수염은 원본 위치를 유지하고 정수리 높이는 바꾸지 않는다.
				if hairStyle == "short" and crownY - ext.Y / target.Size.Y < 0.20 then
					local frontOverlap = ext.Z * 0.5 / target.Size.Z - hairOffsetZ - 0.42
					hairOffsetZ += math.clamp(frontOverlap, 0, 0.18)
				end
			elseif (npcOutfit or bossSpecs ~= nil) and boneName == "Head" then
				-- 실제 확대 후 경계 하단을 이마 위로 제한한다. 고정 중심 높이만으로는 큰 모자가 얼굴을 가린다.
				if assetName == "acc_sailor_headband" or assetName == "acc_feather_hat"
					or assetName == regionalHeadwear or assetName == "cc0_crown" or assetName == "cc0_crown_ornate" then
					hairOffsetY = math.max(hairOffsetY, 0.30 + ext.Y * 0.5 / target.Size.Y)
					if npcOutfit and assetName == "acc_sailor_headband" then
						hairOffsetY = math.max(hairOffsetY, 0.38 + ext.Y * 0.5 / target.Size.Y)
					end
				elseif (assetName == "acc_pearl_hairpin" or assetName == "acc_ribbon_bow")
					and hairOffsetZ - ext.Z * 0.5 / target.Size.Z < -0.35 then
					-- 앞쪽으로 돌출되는 머리 장식만 얼굴 위로 올리고 뒤쪽 리본은 원래 위치를 유지한다.
					hairOffsetY = math.clamp(hairOffsetY - ext.Y * 0.5 / target.Size.Y, 0.20, 0.42) + ext.Y * 0.5 / target.Size.Y
				end
			elseif npcOutfit and assetName == "acc_guild_badge" and boneName == "UpperTorso" then
				-- 몸통 앞면과 배지 뒷면 사이의 최소 간격. 원래 더 바깥에 있으면 이동하지 않는다.
				hairOffsetZ = math.min(hairOffsetZ, -0.5 - (ext.Z * 0.5 + 0.02) / target.Size.Z)
			end
			-- [수염·소매·장화 부착 위치] 수염은 얼굴 앞면(-Z)과 턱 아래(-Y)에 맞춘다.
			-- 실제 R15 Head 관절을 따라가는 용접은 유지하고 피부/얼굴 데칼을 가리지 않게 크기를 제한한다.
			if sectionFit then
				local sourceFrame = Pose.residentSectionFrame(sectionFit.left.WorldPosition, sectionFit.right.WorldPosition, sectionFit.up)
				local targetFrame = Pose.residentSectionFrame(sectionFit.targetLeft.WorldPosition, sectionFit.targetRight.WorldPosition, sectionFit.targetUp)
				skin:PivotTo(targetFrame * sourceFrame:ToObjectSpace(skin:GetPivot()))
			elseif residentHeadFit then
				local offset = Pose.ResidentHeadwear.offset(residentHeadFit, target.Size, ext)
				local headFrame = target.CFrame
				-- This registered bonnet imports with its face frill and ties pointing back.
				-- Turn the entire fit around the measured head, not around the mesh center.
				local sevilleBonnet = sevilleTorso and assetName == "acc_europe_bonnet" and registeredId == 88850741157403
				if sevilleBonnet then headFrame *= CFrame.Angles(0, math.pi, 0) end
				skin:PivotTo(headFrame * CFrame.new(offset) * bounds:ToObjectSpace(skin:GetPivot()))
				if sevilleBonnet and cultureHair == "hair_iberia_female" then Pose.fitSevilleBonnetRear(skin, target) end
			elseif foot and boot and assetName ~= "outfit_boot" then
				-- 좌우 전용 신발은 종아리가 아닌 실제 발의 회전축에 맞춘다.
				skin:PivotTo(foot.CFrame * bounds:ToObjectSpace(skin:GetPivot()))
			else
				-- This exact approved boot is a rigid overlay. Scale as before, but do not bake
				-- the live calf/foot bend into its weld when the asset finishes loading.
				local mountFrame = if citizenResident and foot and boot and assetName == "outfit_boot"
					and registeredId == 130487743781954 and not skin:FindFirstChildWhichIsA("Bone", true)
					then Pose.residentBootRestLegFrame(target, foot) else target.CFrame
				skin:PivotTo((mountFrame * CFrame.new(target.Size.X * (spec[7] or 0),
					target.Size.Y * (if cuff then -0.36 elseif boot then -0.15 elseif beard then (if assetName == "hair_beard" then beardFit[4] else beardFit[4] - ext.Y * 0.5 / target.Size.Y) else hairOffsetY),
					target.Size.Z * (if beard then beardFit[5] else hairOffsetZ))
					* CFrame.Angles(0, hairYaw, 0) * CFrame.Angles(math.rad(spec[9] or 0), 0, 0)) * bounds:ToObjectSpace(skin:GetPivot()))
			end
			-- 등록 장화의 배율·원본은 유지하고 발 좌표계의 실제 보이는 메시 경계를 사용한다.
			if foot and boot then
				local minX, minY, minZ = math.huge, math.huge, math.huge
				local maxX, maxZ = -math.huge, -math.huge
				for _, piece in parts do
					if piece.Transparency < 0.95 and piece.LocalTransparencyModifier < 0.95 then
						local localCF = foot.CFrame:ToObjectSpace(piece.CFrame)
						local center, half = localCF.Position, piece.Size * 0.5
						local x, y, z = localCF.RightVector, localCF.UpVector, localCF.LookVector
						local hx = math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z
						local hy = math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z
						local hz = math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
						minX, maxX = math.min(minX, center.X - hx), math.max(maxX, center.X + hx)
						minY = math.min(minY, center.Y - hy)
						minZ, maxZ = math.min(minZ, center.Z - hz), math.max(maxZ, center.Z + hz)
					end
				end
				if minY == math.huge then error("invisible footwear") end
				local offset = -foot.Size.Y * 0.5 - minY
				local shift = Vector3.new(0, offset, 0)
				if assetName ~= "outfit_boot" then
					shift = Vector3.new(-(minX + maxX) * 0.5, offset, -(minZ + maxZ) * 0.5)
				end
				skin:PivotTo(skin:GetPivot() + foot.CFrame:VectorToWorldSpace(shift))
			end
			-- 같은 스킨의 모든 부위는 어깨·골반 기준 좌표계로 맞춰 팔과 바지가 몸통 중앙에 몰리지 않게 한다.
			if rigFit and not sectionFit then
				local sCenter = (sourceLeft.WorldPosition + sourceRight.WorldPosition) * 0.5
				local sHip = (sourceHipL.WorldPosition + sourceHipR.WorldPosition) * 0.5
				local tCenter = (sl.WorldPosition + sr.WorldPosition) * 0.5
				local tHip = (hl.WorldPosition + hr.WorldPosition) * 0.5
				if (sCenter - sHip).Magnitude < 0.001 or (tCenter - tHip).Magnitude < 0.001 then error("invalid torso span") end
				local sx, sy = (sourceRight.WorldPosition - sourceLeft.WorldPosition).Unit, (sCenter - sHip).Unit
				local tx, ty = (sr.WorldPosition - sl.WorldPosition).Unit, (tCenter - tHip).Unit
				local sz, tz = sx:Cross(sy), tx:Cross(ty)
				if sz.Magnitude < 0.001 or tz.Magnitude < 0.001 then error("invalid modular axes") end
				local sourceFrame = CFrame.fromMatrix(sCenter, sx, sz.Unit:Cross(sx), sz.Unit)
				local targetFrame = CFrame.fromMatrix(tCenter, tx, tz.Unit:Cross(tx), tz.Unit)
				skin:PivotTo(targetFrame * sourceFrame:ToObjectSpace(skin:GetPivot()))
			end
			if citizenResident and Pose.osakaMaleHairApplicable(model, assetName, registeredId) then
				local exactFit = Pose.fitOsakaMaleHair(skin, parts, target)
				skin:SetAttribute("NpcOsakaMaleHairFit", exactFit or "source_unverified")
			end
			-- [얼굴 보호] 분리된 얇은 앞머리판도 눈을 가릴 수 있다. 홈이 있는 통짜 두피나
			-- 잘 맞는 머리 전체를 이동시키지 않고 실제 앞얼굴을 가로지르는 메시만 보정한다.
			if npcOutfit and boneName == "Head" and not beardFit
				and string.sub(assetName, 1, 5) == "hair_" then
				local shiftZ = 0
				for _, part in parts do
					if part.Transparency >= 0.95 or part.LocalTransparencyModifier >= 0.95 then continue end
					local cf = target.CFrame:ToObjectSpace(part.CFrame)
					local half = part.Size * 0.5
					local extent = Vector3.new(
						math.abs(cf.XVector.X)*half.X + math.abs(cf.YVector.X)*half.Y + math.abs(cf.ZVector.X)*half.Z,
						math.abs(cf.XVector.Y)*half.X + math.abs(cf.YVector.Y)*half.Y + math.abs(cf.ZVector.Y)*half.Z,
						math.abs(cf.XVector.Z)*half.X + math.abs(cf.YVector.Z)*half.Y + math.abs(cf.ZVector.Z)*half.Z)
					local pos = cf.Position
					local rise, back = Pose.ResidentHeadwear.fringeClearance(target.Size, pos, extent)
					if rise > 0 or back > 0 then
						part.CFrame += target.CFrame:VectorToWorldSpace(Vector3.new(0, rise, back))
						shiftZ = math.max(shiftZ, back)
					end
				end
				skin:SetAttribute("NpcFaceClearanceShift", shiftZ)
				-- Keep both original Iberian hair meshes, but point the rear loop away from the face.
				if sevilleTorso and model:GetAttribute("Age") == "child" and not regionalHeadwear
					and assetName == "hair_iberia_female" and registeredId == 118174031499271 then
					local fiber = skin:FindFirstChild("hair_fiber_0_hair_iberia_female", true)
					local trim = skin:FindFirstChild("hair_trim_1_hair_iberia_female", true)
					if fiber and fiber:IsA("MeshPart") and fiber.MeshId ~= ""
						and trim and trim:IsA("MeshPart") and trim.MeshId ~= "" then
						local center = target.CFrame:PointToObjectSpace(fiber.Position)
						local turn = CFrame.new(0, target.Size.Y * 0.04, 2 * center.Z)
							* CFrame.Angles(0, math.pi, 0)
						skin:PivotTo(target.CFrame * turn * target.CFrame:ToObjectSpace(skin:GetPivot()))
					end
				end
			end
			-- [기존 장신구 층 간격] 이미 착용된 가시 헤어·허리 복장의 실제 경계를 관절 좌표에서 비교한다.
			-- 모자 전체를 머리 위로 띄우거나 원본 머리를 숨기지 않고 작은 장식만 제한적으로 바깥으로 이동한다.
			if npcOutfit and ((boneName == "Head" and (assetName == "acc_pearl_hairpin" or assetName == "acc_ribbon_bow"))
				or (boneName == "LowerTorso" and string.sub(assetName, 1, 4) == "cc0_")) then
				local skinCf, skinSize = skin:GetBoundingBox()
				local localSkin = target.CFrame:ToObjectSpace(skinCf)
				local skinHalf = skinSize * 0.5
				local skinExtent = Vector3.new(
					math.abs(localSkin.XVector.X) * skinHalf.X + math.abs(localSkin.YVector.X) * skinHalf.Y + math.abs(localSkin.ZVector.X) * skinHalf.Z,
					math.abs(localSkin.XVector.Y) * skinHalf.X + math.abs(localSkin.YVector.Y) * skinHalf.Y + math.abs(localSkin.ZVector.Y) * skinHalf.Z,
					math.abs(localSkin.XVector.Z) * skinHalf.X + math.abs(localSkin.YVector.Z) * skinHalf.Y + math.abs(localSkin.ZVector.Z) * skinHalf.Z)
				local center = localSkin.Position
				-- 머리핀은 옆면, 뒤쪽 리본은 원래 후두부 방향을 유지한다.
				local axisX = assetName == "acc_pearl_hairpin"
					or math.abs(center.X) / target.Size.X >= math.abs(center.Z) / target.Size.Z
				local direction = if (if axisX then center.X else center.Z) < 0 then -1 else 1
				local displacement = 0
				for _, layer in model:GetChildren() do
					local eligible = (layer:IsA("Model") or layer:IsA("Accessory")) and (if boneName == "Head"
						then string.match(layer.Name, "^R15Asset_hair_.+_Head$") ~= nil and not NPC_BEARD_FIT[string.match(layer.Name, "^R15Asset_(hair_[%w_]+)_Head$") or ""]
						else string.match(layer.Name, "^R15Asset_outfit_.+_LowerTorso$") ~= nil)
					if not eligible then continue end
					-- 숨은 루트나 떨어진 다른 머리 가닥을 포함한 전체 경계 대신
					-- 장식과 실제로 겹치는 개별 가시 부품만 관절 좌표에서 비교한다.
					for _, mesh in layer:GetDescendants() do
						if not mesh:IsA("BasePart") or mesh.Transparency >= 0.95 or mesh.LocalTransparencyModifier >= 0.95 then continue end
						local localLayer = target.CFrame:ToObjectSpace(mesh.CFrame)
						local half = mesh.Size * 0.5
						local extent = Vector3.new(
							math.abs(localLayer.XVector.X) * half.X + math.abs(localLayer.YVector.X) * half.Y + math.abs(localLayer.ZVector.X) * half.Z,
							math.abs(localLayer.XVector.Y) * half.X + math.abs(localLayer.YVector.Y) * half.Y + math.abs(localLayer.ZVector.Y) * half.Z,
							math.abs(localLayer.XVector.Z) * half.X + math.abs(localLayer.YVector.Z) * half.Y + math.abs(localLayer.ZVector.Z) * half.Z)
						local delta = center - localLayer.Position
						if math.abs(delta.X) < skinExtent.X + extent.X and math.abs(delta.Y) < skinExtent.Y + extent.Y
							and math.abs(delta.Z) < skinExtent.Z + extent.Z then
							local penetration = if axisX then skinExtent.X + extent.X - delta.X * direction
								else skinExtent.Z + extent.Z - delta.Z * direction
							-- 기존 이동 상한은 그대로. 실제 메시 관통이 아닌 경계 교차의 보정이다.
							displacement = math.max(displacement, penetration + 0.02)
						end
					end
				end
				local axisSize = if axisX then target.Size.X else target.Size.Z
				displacement = math.min(displacement, axisSize * (if boneName == "Head" then 0.08 else 0.18))
				if displacement > 0 then
					local shift = if axisX then Vector3.new(direction * displacement, 0, 0) else Vector3.new(0, 0, direction * displacement)
					skin:PivotTo(skin:GetPivot() + target.CFrame:VectorToWorldSpace(shift))
				end
			end
			if citizenResident and residentBoot and residentShoeNation == "japan" then
				Pose.restoreResidentJapaneseShoeColors(assetName, registeredId, boneName, parts)
			end
			if citizenResident and residentBoot and residentShoeNation == "ottoman" and gender == "female"
				and model:GetAttribute("Age") == "adult" and model:GetAttribute("AppearancePortId") == "istanbul" then
				Pose.fitResidentOttomanShoe(assetName, registeredId, boneName, foot, parts)
			end
			for _, part in parts do
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = false, false, false, false
				part.Massless = true
				local surface = part:FindFirstChildOfClass("SurfaceAppearance")
				local textured = surfaceHasMaps(surface) or part.MaterialVariant ~= ""
					or (part:IsA("MeshPart") and part.TextureID ~= "")
				-- 원본 특수 메시·데칼·텍스처도 무텍스처 복원 대상에서 제외한다.
				if not textured then
					for _, child in part:GetChildren() do
						if (child:IsA("SpecialMesh") and child.TextureId ~= "")
							or ((child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "") then
							textured = true
							break
						end
					end
				end
				-- Roblox 수입 기본 회색(163,162,165)만 식별한다. 정상 회색 원본 재질은 보호한다.
				local defaultImportGray = npcOutfit and not textured
					and (part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic)
					and math.abs(part.Color.R - 163 / 255) <= 1 / 255
					and math.abs(part.Color.G - 162 / 255) <= 1 / 255
					and math.abs(part.Color.B - 165 / 255) <= 1 / 255
				-- 원본 맵과 착색이 없는 등록 부위만 일반 재질 보정 뒤에 복원한다.
				local sourceColors = npcOutfit and not textured and RESIDENT_SOURCE_COLORS[assetName]
				local sourceColor = sourceColors and (defaultImportGray or
					((part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic)
						and part.Color == Color3.new(1, 1, 1))) and sourceColors[part.Name:lower()]
				-- [주민 헤어·수염 공통 색] 동일 인물의 색상값을 한 번 읽고 머리카락 재질에만 적용한다.
				-- 새 문화권 GLB는 밝은 머릿결 컬러맵과 별도 hair_fiber_/hair_trim_ 메시로 제작한다.
				-- 원본에 색이 섞인 미분리 지역 헤어는 장식과 머릿결 보호를 위해 원본을 유지한다.
				local hairAsset = string.sub(assetName, 1, 5) == "hair_"
				local hairPartName = part.Name:lower()
				-- The registered beard family contains fiber only, even if import renames the MeshPart.
				local explicitHairFiber = hairAsset and (beardFit ~= nil or hairPartName:find("hair_fiber_", 1, true) ~= nil)
				local protectedHairPart = hairAsset and (
					hairPartName:find("hair_trim_", 1, true) ~= nil
					or hairPartName:find("hairpin", 1, true) ~= nil
					or hairPartName:find("binyeo", 1, true) ~= nil
					or hairPartName:find("comb_", 1, true) ~= nil
					or hairPartName:find("ribbon", 1, true) ~= nil
					or hairPartName:find("hair_tie", 1, true) ~= nil
					or hairPartName:find("braid_tie", 1, true) ~= nil
					or hairPartName:find("jade_tip", 1, true) ~= nil
					or hairPartName:find("jasmine", 1, true) ~= nil
					or hairPartName:find("flower", 1, true) ~= nil
					or part.Material == Enum.Material.Metal
					or (assetName == cultureHair and not explicitHairFiber))
				-- [색상 지도 없는 경우] TextureID만 가져온 헤어는 SurfaceAppearance 경로를
				-- 지나지 않는다. 머리카락 메시의 원본 TextureID를 유지한 채 색상 배율만 적용한다.
				-- PBR SurfaceAppearance가 있는 모델은 아래 기존 PBR 분기에서 처리한다.
				if npcOutfit and not surface and part:IsA("MeshPart") and part.TextureID ~= ""
					and part.MaterialVariant == "" and string.sub(assetName, 1, 5) == "hair_" then
					local hairTint = model:GetAttribute("NpcHairTint")
					if typeof(hairTint) == "Color3" and not protectedHairPart then
						-- [원본 머리색 보호] 이미 색이 있는 텍스처에는 어두운 배율을 중복 적용하지 않는다.
						local pale = part.Color.R >= 0.90 and part.Color.G >= 0.90 and part.Color.B >= 0.90
							and math.max(part.Color.R, part.Color.G, part.Color.B)
								- math.min(part.Color.R, part.Color.G, part.Color.B) <= 0.08
						if explicitHairFiber or pale then
							-- [흰 머리 문제 · 2026-11-29 오너: "주민 헤어 색은 왜 다 흰색이냐"] 흰 텍스처는 색을 입혀 쓰라고
							-- 만든 원본이다. 예전엔 15%만 섞어 거의 흰색으로 남았다. 이제 정한 머리색을 그대로 곱한다.
							part.Color = hairTint:Lerp(Color3.new(1, 1, 1), 0.12)
						end
					end
				end
				-- [실물 헤어·직업 복식 구분] PBR 원본 ColorMap/Normal/Roughness는 그대로 두고,
				-- 수입된 SurfaceAppearance의 보조 색상만 약하게 조절해 헤어색과 직군별 천을 구분한다.
				-- 장식 금속·진주·장화의 원본 광택 및 원형은 절대 변경하지 않는다.
				if npcOutfit and surface and surfaceHasColorMap(surface) then
					-- [복장 PBR] 컬러맵에는 원본 색이 이미 포함되어 있다. 흰 중립 배율에만 약한 개인색을 섞고 기존 유색/어두운 배율은 보존한다.
					local sourceTint = surface.Color
					local paleOutfitSurface = sourceTint.R >= 0.90 and sourceTint.G >= 0.90 and sourceTint.B >= 0.90
						and math.max(sourceTint.R, sourceTint.G, sourceTint.B) - math.min(sourceTint.R, sourceTint.G, sourceTint.B) <= 0.08
					if hairAsset and not protectedHairPart then
						local hairTint = model:GetAttribute("NpcHairTint")
						if typeof(hairTint) == "Color3" then
							-- [PBR 헤어] 컬러맵 자체의 머리색을 살리고 밝은 무채색 배율에만 약한 개인색을 섞는다.
							-- 검거나 이미 염색된 부위는 원본 배율 그대로 유지한다.
							local base = surface.Color
							local pale = base.R >= 0.90 and base.G >= 0.90 and base.B >= 0.90
								and math.max(base.R, base.G, base.B)
									- math.min(base.R, base.G, base.B) <= 0.08
							if explicitHairFiber or pale then
								surface.Color = hairTint:Lerp(Color3.new(1, 1, 1), 0.12) -- 흰 PBR 헤어도 정한 색을 그대로
							end
						end
					elseif detailAllowed and assetName == "outfit_cuff" and typeof(npcClothTint) == "Color3"
						and paleOutfitSurface then
						-- [원본 6부위 재질] 커프 GLB는 금속 단추와 직물 레이스가 같은 이름으로 수입된다.
						-- 이름에 "metal"/"button"이 있는지로 판단하면 황동 버튼까지 천색으로 덮일 수 있다.
						-- 기등록 원본 glTF의 선형색과 감마색 중 가까운 재질만 선정해 밝은 레이스만 염색한다.
						local bestError, linenOnly = math.huge, false
						local sourceColor = part.Color
						for _, candidate in OUTFIT_SOURCE_MATERIALS do
							for colorIndex = 1, 3, 2 do
								local original = candidate[colorIndex]
								local err = (sourceColor.R - original.R) ^ 2
									+ (sourceColor.G - original.G) ^ 2 + (sourceColor.B - original.B) ^ 2
								if err < bestError then
									bestError = err
									local base = candidate[1]
									linenOnly = candidate[2] ~= Enum.Material.Metal
										and base.R > 0.70 and base.G > 0.70 and base.B > 0.60
								end
							end
						end
						-- [흰 소매 복구] 원본 린넨은 부드럽게 염색하고, 기본 흰색으로 로드된 무채색
						-- 메시만 더 강하게 주변 상의 색에 맞춘다. 단추·금속/기존 PBR 맵은 그대로 둔다.
						if part.Material ~= Enum.Material.Metal then
							local linen = npcClothTint:Lerp(Color3.fromRGB(205, 192, 169), 0.42)
							if bestError < 0.0064 and linenOnly then
								surface.Color = surface.Color:Lerp(linen:Lerp(Color3.new(1, 1, 1), 0.70), 0.47)
							elseif sourceColor.R > 0.83 and sourceColor.G > 0.81 and sourceColor.B > 0.77
								and math.max(sourceColor.R, sourceColor.G, sourceColor.B)
									- math.min(sourceColor.R, sourceColor.G, sourceColor.B) < 0.12 then
								surface.Color = surface.Color:Lerp(linen:Lerp(Color3.new(1, 1, 1), 0.70), 0.78)
							end
						end
					elseif detailAllowed and assetName == "outfit_boot" and typeof(npcTrouserTint) == "Color3"
						and paleOutfitSurface then
						-- [흰 장화 복구] 수입 시 기본 흰색으로 떨어진 가죽에만 바지색 기반 어두운 가죽톤을 입힌다.
						-- 버클·리벳·금속 장식, 컬러맵 원본은 교체하지 않고 보조 색상만 조절한다.
						local trim = part.Name:lower()
						local metalTrim = part.Material == Enum.Material.Metal
							or trim:find("buckle", 1, true) or trim:find("metal", 1, true)
							or trim:find("stud", 1, true) or trim:find("rivet", 1, true)
						local pale = part.Color.R > 0.78 and part.Color.G > 0.77 and part.Color.B > 0.74
							and math.max(part.Color.R, part.Color.G, part.Color.B)
								- math.min(part.Color.R, part.Color.G, part.Color.B) < 0.12
						if not metalTrim and pale then
							local leather = npcTrouserTint:Lerp(Color3.fromRGB(56, 43, 34), 0.67)
							surface.Color = surface.Color:Lerp(leather:Lerp(Color3.new(1, 1, 1), 0.70), 0.83)
						end
					elseif detailAllowed and paleOutfitSurface and (assetName == "outfit_vest" or assetName == "outfit_coat"
						or assetName == "outfit_guard" or assetName == "outfit_apron"
						or assetName == "outfit_sash" or assetName == "outfit_stole") then
						-- [원본 재질별 복장 보정] GLB의 섬유·피혁·황동 단추는 같은 outfit 메시라도 별도 재질이다.
						-- 이전의 파스텔 일괄 염색은 금속 장식까지 밝게 만들었으므로 원본 선형/감마색으로 분리한다.
						local bestMaterial, bestError = nil, math.huge
						for _, candidate in OUTFIT_SOURCE_MATERIALS do
							for colorIndex = 1, 3, 2 do
								local original = candidate[colorIndex]
								local err = (part.Color.R - original.R) ^ 2
									+ (part.Color.G - original.G) ^ 2 + (part.Color.B - original.B) ^ 2
								if err < bestError then
									bestError, bestMaterial = err, candidate[2]
								end
							end
						end
						local name = part.Name:lower()
						local metalTrim = part.Material == Enum.Material.Metal
							or name:find("button", 1, true) or name:find("buckle", 1, true)
							or name:find("stud", 1, true) or name:find("rivet", 1, true)
							or name:find("metal", 1, true)
							or (bestError < 0.0064 and bestMaterial == Enum.Material.Metal)
						local leatherTrim = part.Material == Enum.Material.Leather
							or (bestError < 0.0064 and bestMaterial == Enum.Material.Leather)
						local pale = part.Color.R > 0.88 and part.Color.G > 0.87 and part.Color.B > 0.84
							and math.max(part.Color.R, part.Color.G, part.Color.B)
								- math.min(part.Color.R, part.Color.G, part.Color.B) < 0.10
						-- 경비병의 갑옷은 흰색 기본색이 섞여도 금속 판단이 불명확해 임의 천색으로 덮지 않는다.
						if not metalTrim and not leatherTrim then
							local dye = if typeof(npcClothTint) == "Color3" then npcClothTint else part.Color
							if assetName == "outfit_sash" and typeof(npcTrouserTint) == "Color3" then
								dye = npcTrouserTint:Lerp(dye, 0.36)
							elseif assetName == "outfit_stole" then
								dye = dye:Lerp(Color3.fromRGB(210, 200, 178), 0.58)
							elseif assetName == "outfit_apron" then
								dye = dye:Lerp(Color3.fromRGB(161, 130, 92), 0.38)
							end
							if bestError < 0.0064 and bestMaterial == Enum.Material.SmoothPlastic then
								-- [실제 PBR 천] ColorMap/Normal/Roughness를 그대로 사용하며 옷색만 약하게 반영한다.
								surface.Color = surface.Color:Lerp(dye:Lerp(Color3.new(1, 1, 1), 0.70), if assetName == "outfit_stole" then 0.16 else 0.27)
							elseif pale and assetName ~= "outfit_guard" then
								-- [수입 흰 옷 복구] 실제 GLB 원색에 없는 순백 기본 배율만 본래 직물 톤으로 되돌린다.
								surface.Color = surface.Color:Lerp(dye:Lerp(Color3.new(1, 1, 1), 0.70), 0.75)
							end
						end
					elseif paleOutfitSurface and (assetName == "acc_ribbon_bow" or assetName == "acc_sailor_headband"
						or assetName == "acc_feather_hat") then
						-- [장신구 원본 보존] 밝은 중립 배율의 확인된 직물만 개인색을 반영한다.
						-- 깃털·금속·가죽·진주 및 소재가 불명확한 원본 PBR은 그대로 둔다.
						local name = part.Name:lower()
						local fixedTrim = name:find("feather", 1, true) or name:find("metal", 1, true)
							or name:find("buckle", 1, true) or name:find("button", 1, true)
							or name:find("stud", 1, true) or name:find("rivet", 1, true)
							or name:find("pearl", 1, true) or name:find("leather", 1, true)
						local accent = model:GetAttribute("NpcAccentTint")
						if not fixedTrim and part.Material == Enum.Material.Fabric
							and part.MaterialVariant == "" and typeof(accent) == "Color3" then
							surface.Color = surface.Color:Lerp(accent:Lerp(Color3.new(1, 1, 1), 0.5), 0.28)
						end
					end
				end
				-- [원본 재질 복원] 9개 복식 GLB는 ColorMap 없이 glTF baseColorFactor로
				-- 금속·가죽·직물을 나눴다. 텍스처가 없다는 이유로 Roblox의 기본 플라스틱을
				-- 방치하지 않고 실제 GLB 주재질에 가까운 색·표면으로 복원한다.
				if not textured and string.sub(assetName, 1, 7) == "outfit_" then
					local color = part.Color
					local bestMaterial, bestError = nil, math.huge
					for _, candidate in OUTFIT_SOURCE_MATERIALS do
						-- [GLB 원색] Blender/glTF의 선형색과 Roblox 수입기의 감마색을
						-- 모두 비교한다. 비슷한 녹색 천을 녹슨 금속으로 오분류하지 않는다.
						-- [모바일 CPU] 색상 비교 중 임시 배열을 매번 만들지 않는다.
						for colorIndex = 1, 3, 2 do
							local sourceColor = candidate[colorIndex]
							local err = (color.R - sourceColor.R) ^ 2
								+ (color.G - sourceColor.G) ^ 2 + (color.B - sourceColor.B) ^ 2
							if err < bestError then
								bestMaterial, bestError = candidate[2], err
							end
						end
					end
					local fallback = OUTFIT_PRIMARY_MATERIALS[assetName]
					-- [재질 원본 존중] 일치도가 높은 원본 재단 색상만 정확하게 대응시킨다.
					-- 애매한 수입 모델까지 대표색 하나로 덮지 않아 소매·안감·단추를 보존한다.
					-- 이미 지정된 천·가죽·금속 등은 색상 유사도만으로 재분류하지 않는다.
					if part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic then
						if bestError < 0.0064 then
							part.Material = bestMaterial
						elseif fallback and (defaultImportGray or (color.R > 0.80 and color.G > 0.80 and color.B > 0.80
							and math.max(color.R, color.G, color.B) - math.min(color.R, color.G, color.B) < 0.09)) then
							-- [수입기 무채색 복구] 미지의 회백색 기본 재질만 승인 GLB 주색으로 되돌린다.
							-- 실제 색차가 큰 원본 소매·안감·단추 및 PBR 텍스처는 보호한다.
							part.Material = fallback[2]
							part.Color = fallback[1]
						end
					end
					-- [무텍스처 직물 복원] 원본 GLB의 천 계열만 무광으로, 금속·피혁은 구분해 남긴다.
					local plainCloth = part.Material == Enum.Material.Fabric
					-- 아머의 천 안감과 단추를 뒤섞지 않고 기존 모델을 그대로 사용한다.
					if npcOutfit and (baseSlot == "outfit_vest" or baseSlot == "outfit_coat"
						or baseSlot == "outfit_guard" or baseSlot == "outfit_apron" or baseSlot == "outfit_sash"
						or assetName == "outfit_stole" or assetName == "outfit_cuff")
						and (part.Material == Enum.Material.SmoothPlastic or part.Material == Enum.Material.Plastic) then
						local trim = part.Name:lower()
						if not trim:find("button", 1, true) and not trim:find("buckle", 1, true)
							and not trim:find("metal", 1, true) and not trim:find("stud", 1, true)
							and not trim:find("rivet", 1, true) then
							part.Material = Enum.Material.SmoothPlastic
							plainCloth = true
						end
					end
					-- [가죽 신발·벨트] 기본 플라스틱으로 들어온 단색 가죽만 복원한다.
					-- 버클·리벳 등 별도 금속 파츠와 원본 텍스처/PBR 맵은 변경하지 않는다.
					if npcOutfit and (assetName == "outfit_boot" or assetName == "outfit_belt")
						and (part.Material == Enum.Material.SmoothPlastic or part.Material == Enum.Material.Plastic) then
						local trim = part.Name:lower()
						if not trim:find("buckle", 1, true) and not trim:find("metal", 1, true)
							and not trim:find("stud", 1, true) and not trim:find("rivets", 1, true) then
							part.Material = Enum.Material.Leather
						end
					end
					-- [개인별 천·피혁 마감] 원본 표면 재질과 금속 장식·봉제선은 그대로 둔다.
					-- 텍스처 없는 이미 분류된 직물만 지역 고유 옷색을 부드럽게 섞는다.
					if npcOutfit and detailAllowed and plainCloth
						and part.Material ~= Enum.Material.Leather and part.Material ~= Enum.Material.Metal
						and typeof(npcClothTint) == "Color3" then
						local tint = if assetName == "outfit_cuff" then npcClothTint:Lerp(Color3.fromRGB(205, 192, 169), 0.42)
						elseif assetName == "outfit_stole" then npcClothTint:Lerp(Color3.fromRGB(210, 185, 137), 0.58)
						elseif assetName == "outfit_sash" then npcClothTint:Lerp(
							if typeof(npcTrouserTint) == "Color3" then npcTrouserTint else npcClothTint, 0.45)
							elseif assetName == "outfit_apron" then npcClothTint:Lerp(Color3.fromRGB(177, 148, 113), 0.48)
							else npcClothTint
						-- 무채색으로 유실된 복식에서 색조를 조금 더 복원한다.
						local neutral = math.max(part.Color.R, part.Color.G, part.Color.B)
							- math.min(part.Color.R, part.Color.G, part.Color.B) < 0.11
						-- [무텍스처 흰 소매] 린넨 본색은 보존하고 무채색 커프만 상의에 가까운 색으로 복구한다.
						part.Color = part.Color:Lerp(tint, (if assetName == "outfit_cuff" and neutral then 0.83 elseif neutral then 0.39 else 0.18) * finishing)
					end
					-- [무텍스처 장화] 흰색 무채색 가죽은 본래 장화색으로 확실히 복원한다.
					-- 정상 착색된 원본 가죽·금속·기존 개인별 바지 염색은 유지한다.
					if npcOutfit and assetName == "outfit_boot" and part.Material == Enum.Material.Leather
						and typeof(npcTrouserTint) == "Color3" then
						local bright = part.Color.R > 0.76 and part.Color.G > 0.75 and part.Color.B > 0.73
							and math.max(part.Color.R, part.Color.G, part.Color.B)
								- math.min(part.Color.R, part.Color.G, part.Color.B) < 0.12
						local leather = npcTrouserTint:Lerp(if part.Name:lower():find("sole", 1, true) then Color3.fromRGB(32,27,25) else Color3.fromRGB(79,49,30), 0.75)
						part.Color = part.Color:Lerp(leather, if bright then 0.86 else 0.20)
					end
					-- 원본 금속광을 유지하되 플라스틱 같은 과한 반사는 억제한다.
					if part.Material == Enum.Material.Metal then
						part.Reflectance = math.min(part.Reflectance, 0.025)
					elseif part.Material == Enum.Material.Leather then
						-- [가죽] 원래 버클 금속을 보존하면서 부드러운 피혁광만 남긴다.
						part.Reflectance = math.min(part.Reflectance, 0.012)
					elseif plainCloth then
						-- [직물] 재단선과 색상은 원본 그대로, 무광 산란만 보정한다.
						part.Reflectance = 0
					end
				-- [직업 실물 도구] Cargo/Relics 원본 금속·목재·직물과 PBR을 보존한다.
				-- 기존 People 보조 스킨용 무채색 보정은 작업 도구에는 적용하지 않는다.
				elseif protectedHairPart then
					-- 명시적 장식 및 미분리 문화권 헤어는 원본 재질을 유지한다.
				elseif not textured and not jobProp and string.sub(assetName, 1, 4) ~= "cc0_" then
					local meshName = (assetName .. "_" .. part.Name):lower()
					local armor = meshName:find("pauldron", 1, true) or meshName:find("plate", 1, true)
					local hair = meshName:find("hair_", 1, true)
					local hood = meshName:find("hood", 1, true)
					local tunic = meshName:find("peasant", 1, true)
					local badge = meshName:find("acc_guild_badge", 1, true) or (npcOutfit and (meshName:find("buckle", 1, true) or meshName:find("brooch", 1, true)))
					local pearl = meshName:find("acc_pearl_hairpin", 1, true)
					local ribbon = meshName:find("acc_ribbon_bow", 1, true)
					local headwear = (npcOutfit and assetName == regionalHeadwear) or meshName:find("acc_feather_hat", 1, true)
						or meshName:find("acc_sailor_headband", 1, true)
					local pearlWhite = pearl and part.Color.R > 0.72 and part.Color.G > 0.70
					-- [머리·진주·장식] 머리는 직물 무늬가 아닌 매끈한 섬유광,
					-- 진주 부분은 금속광이 아닌 무광 유백색. 금속 부위만 Metal로 표시.
					-- 기존 장신구·헤어 원본의 명시적 재질과 광택은 보존하고 수입 기본 플라스틱만 복원한다.
					local recoverMaterial = part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic
					if recoverMaterial then
						part.Material = if armor or badge or (pearl and not pearlWhite) then Enum.Material.Metal
							elseif hair or pearlWhite then Enum.Material.SmoothPlastic
							elseif hood or tunic or ribbon or headwear then (if npcOutfit then Enum.Material.SmoothPlastic else Enum.Material.Fabric)
							else Enum.Material.Leather
					end
					local tint = if armor then Color3.fromRGB(108, 117, 124)
						elseif badge then Color3.fromRGB(188, 151, 80)
						elseif pearlWhite then Color3.fromRGB(235, 226, 211)
						elseif pearl then Color3.fromRGB(188, 151, 80)
						elseif ribbon then (model:GetAttribute("NpcAccentTint") or Color3.fromRGB(137, 66, 79))
						elseif headwear then (model:GetAttribute("NpcAccentTint") or Color3.fromRGB(91, 78, 64))
						elseif hair then (if npcOutfit then model:GetAttribute("NpcHairTint") else nil)
							or Color3.fromRGB(69, 52, 41)
						elseif hood then Color3.fromRGB(71, 78, 71)
						elseif npcOutfit and (tunic or meshName:find("ranger_body", 1, true)) then target.Color
						elseif tunic then Color3.fromRGB(126, 108, 86)
						else target.Color
					local neutral = math.max(part.Color.R, part.Color.G, part.Color.B)
						- math.min(part.Color.R, part.Color.G, part.Color.B) < 0.11
					local faded = (neutral and part.Color.R > 0.87) or (hair and defaultImportGray)
					-- [기존 채색 보존] 이미 컬러가 들어간 메시를 황토색으로 몰아넣지 않는다.
					-- 원본 색상 누락만 복구한다. 무텍스처라도 이미 유색인 주민 머리는 다시 어둡게 하지 않는다.
					if npcOutfit and explicitHairFiber and hair then
						local hairTint = model:GetAttribute("NpcHairTint")
						if typeof(hairTint) == "Color3" then part.Color = hairTint:Lerp(Color3.new(1, 1, 1), 0.12) end
					elseif faded or (npcOutfit and not hair and (ribbon or headwear)) then
						part.Color = part.Color:Lerp(tint,
							if hair and faded then 0.90
							elseif ribbon or headwear then 0.38 else 0.78)
					end
					if recoverMaterial then
						part.Reflectance = if part.Material == Enum.Material.Metal then 0.025 else 0
					end
				end
				if sourceColor then
					part.Color = cultureDye(assetName, part.Name, (function()
						local t = model:GetAttribute("NpcClothTint")
						return if typeof(t) == "Color3" then string.format("%d%d%d", math.floor(t.R * 255), math.floor(t.G * 255), math.floor(t.B * 255)) else model:GetFullName()
					end)(), model:GetAttribute("NpcNationCloth")) or sourceColor
				elseif residentHeadFit and defaultImportGray then
					Pose.ResidentHeadwear.restoreUnmapped(residentHeadFit, part)
				end
				-- The common pilot deliberately uses a plain cloth palette only when the
				-- imported peasant fabric has no material maps and is engine-default gray.
				-- Preserve any authored color/texture and never tint skin, hands or metal.
				if captainGender and not textured and defaultImportGray
					and assetName:match("^" .. captainGender .. "_peasant_") then
					local piece = part.Name:lower()
					if not piece:find("skin", 1, true) and not piece:find("regular", 1, true)
						and not piece:find("hand", 1, true) and not piece:find("metal", 1, true)
						and not piece:find("leather", 1, true) and (not assetName:match("_arms$") or piece:find("peasant", 1, true)) then
						part.Material = Enum.Material.SmoothPlastic
						part.Color = if assetName:match("_legs$") then Color3.fromRGB(100, 78, 58)
							elseif captainGender == "female" then Color3.fromRGB(173, 145, 113) else Color3.fromRGB(190, 166, 131)
						part.Reflectance = 0
					end
				end
				-- The modest female common torso intentionally uses the male-named plain
				-- source. Its exact GLB has one uncolored MI_Peasant material; the older
				-- decorated torso is not eligible. Restore only the existing female neutral tint.
				if captainGender == "female" and model:GetAttribute("MareCommonCaptainGender") == "female"
					and model:GetAttribute("MareWardrobeEquipped") == nil
					and (model:GetAttribute("MareOutfitDye") == nil or model:GetAttribute("MareOutfitDye") == "")
					and boneName == "UpperTorso" and assetName == "male_peasant_plain_body"
					and registeredId == 105933050752249 and source:GetAttribute("RobloxAiReplacement") ~= true
					and part:IsA("MeshPart") and part.Name == "Male_Peasant_Body" and part.MeshId ~= ""
					and part.Transparency < 0.95 and not textured and not surface and sourceColor == nil
					and defaultImportGray and part.Color == Color3.fromRGB(163, 162, 165)
					and (part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic) then
					part.Material = Enum.Material.SmoothPlastic
					part.Color = Color3.fromRGB(173, 145, 113)
					part.Reflectance = 0
				end
				if captainGender and assetName == "captain_source_captain_spain_hat" and not textured and defaultImportGray then
					part.Color = Color3.fromRGB(93, 70, 49)
					part.Material = Enum.Material.SmoothPlastic
					part.Reflectance = 0
				end
				if npcOutfit and not jobProp and not hairAsset then Pose.matteCommonCloth(part) end
				-- 원본 재질과 기본 회색을 먼저 판별한 뒤 천에만 지역·개인별 색을 섞는다.
				if npcOutfit and boneName == "UpperTorso" and string.find(profile, "citizen_", 1, true) == 1
					and (assetName == "male_peasant_body" or assetName == "male_peasant_plain_body" or assetName == "female_peasant_body") then
					local regionalDye = RESIDENT_SHARED_CLOTH_COLORS[culture]
					local dye = if regionalDye and typeof(npcClothTint) == "Color3"
						then regionalDye:Lerp(npcClothTint, 0.28) else regionalDye
					local meshName = part.Name:lower()
					if dye and not meshName:find("skin", 1, true) and not meshName:find("metal", 1, true)
						and not meshName:find("leather", 1, true) and not meshName:find("buckle", 1, true)
						and not meshName:find("button", 1, true) and part.Material ~= Enum.Material.Metal
						and part.Material ~= Enum.Material.Leather then
						if surface and surfaceHasColorMap(surface) then
							surface.Color = surface.Color:Lerp(dye:Lerp(Color3.new(1, 1, 1), 0.35), 0.65)
						else
							part.Color = part.Color:Lerp(dye, 0.48)
						end
					elseif not captainGender and citizenResident and year == 1517 and regionalDye == nil
						and Pose.plainNationFallbackAllowed(model, culture, specs, cultureSlots)
						and assetName == "male_peasant_plain_body" and registeredId == 105933050752249
						and source:GetAttribute("RobloxAiReplacement") ~= true
						and part:IsA("MeshPart") and part.Name == "Male_Peasant_Body" and part.MeshId ~= ""
						and part.Transparency < 0.95 and not textured and not surface and sourceColor == nil
						and defaultImportGray and part.Color == Color3.fromRGB(163, 162, 165)
						and (part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic) then
						-- PortScene already chooses the exact nation/profession/individual palette;
						-- keep fixed-coat residents and all other authors' colors unchanged.
						local nationCloth = model:GetAttribute("NpcNationCloth")
						if typeof(nationCloth) == "Color3" and nationCloth == model:GetAttribute("NpcClothTint") then
							part.Color = part.Color:Lerp(nationCloth, 0.48)
						end
					end
				end
				-- Preserve the exact original Seville vest neckline; tuck its lower edge under the sash.
				-- These verified resident profiles use two registered vest models.
				local tuckSevilleLinen = (sevilleAge == "adult" or (sevilleAge == "elder" and (profile == "citizen_official_female" or profile == "citizen_female"))) and (
					((profile == "citizen_male" or profile == "citizen_artisan_male" or profile == "citizen_official_male" or profile == "citizen_guard_male")
						and assetName == "outfit_iberia_vest_male" and registeredId == 135686973945499)
					or ((profile == "citizen_female" or profile == "citizen_official_female")
						and assetName == "outfit_iberia_vest_female" and registeredId == 86653349922419))
				if tuckSevilleLinen
					and part:IsA("MeshPart") and part.Name == "Undyed linen"
					and part.MeshId ~= "" and not part:FindFirstChildWhichIsA("Bone", true) then
					local up = part.CFrame.UpVector
					local alignment = up:Dot(target.CFrame.UpVector)
					if math.abs(alignment) >= 0.99 then
						local tuck = math.min(target.Size.Y * 0.09, part.Size.Y * 0.13)
						part.Size = (part.Size - Vector3.new(0, tuck, 0)) * (if profile == "citizen_male" then Vector3.one else Vector3.new(0.95, 1, 0.95))
						part.CFrame += up * (math.sign(alignment) * tuck * 0.5)
					end
				end
				local weld = Instance.new("WeldConstraint")
				if foot then
					weld.Part0, weld.Part1, weld.Parent = foot, part, part
				else
					weld.Part0, weld.Part1, weld.Parent = target, part, part
				end
			end
			if residentHeadFit then skin:SetAttribute("NpcResidentHeadFit", Pose.ResidentHeadwear.fitVersion) end
			-- [수염 중복 방지] 부착 완료된 메시만 새 위치 버전을 기록한다.
			if beard then skin:SetAttribute("NpcBeardFitVersion", 1) end
			if npcOutfit and assetName == regionalHeadwear and boneName == "Head" then
				skin:SetAttribute("ResidentRegionalHeadwear", true)
			end
			skin.Parent = model
			-- 기존 실측 위치에서 단일 고정형 헤어·모자·장신구를 공식 부착점 구조로 변환한다.
			-- 여러 메시/스킨/케이지 미완성 의상은 기존 표시를 보존한다.
			if not jobProp and not foot then
				local converted = OfficialAdvancedRig.convertWearable(skin, assetName, target, model, Instance.new, Enum.AccessoryType)
				if converted then
					-- 실제 머리와 연결된 가시 메시만 교체본으로 채택한다.
					-- 변환 실패 시 이미 맞춘 원본 모델과 기존 보조 외형을 유지한다.
					if not checkHeadGeometry or (converted.Parent == model and Pose.residentHeadAttachmentReady(converted, target)) then
						converted:SetAttribute("NpcNativeWearMode", "rigid")
						skin:Destroy()
						skin = converted
					else
						converted:Destroy()
					end
				end
			end
			-- 등록 전신복과 지역 복식의 실제 스킨 뼈대만 연결한다. 무관절 재단복은 기존 용접을 유지한다.
			if citizenResident and (modular or (boneName == "UpperTorso" and string.sub(assetName, 1, 7) == "outfit_")) and skin:FindFirstChildWhichIsA("Bone", true) then
				Pose.bindResidentSkin(skin, model, parts, section, sectionFit, rigFit, registeredId)
			end
		end)
		if ok then
			-- 같은 부위의 교체본이 붙은 뒤에만 이전 직업복을 정리한다. 장화는 양발 슬롯을 유지한다.
			if citizenResident and boneName == "UpperTorso" then
				local slot = assetName:match("^%a+_peasant_(%a+)$") or assetName:match("^%a+_ranger_(%a+)$")
				if slot == "body" or slot == "arms" or slot == "legs" then
					for _, worn in model:GetChildren() do
						if worn ~= skin and (worn:IsA("Model") or worn:IsA("Accessory")) and (worn.Name:match("^R15Asset_%a+_peasant_" .. slot .. "_UpperTorso$")
							or worn.Name:match("^R15Asset_%a+_ranger_" .. slot .. "_UpperTorso$")) then
							worn:Destroy()
							merged += 1
						end
					end
				end
			end
			if previousHead then previousHead:Destroy(); merged += 1 end
			if residentBoot then residentBoots[boneName] = true end
			attached += 1
			visibleCount += 1
			if cultureSlots[assetName] or assetName == cultureHair then cultureVisible = true end
			if cultureSlots[assetName] and not (residentShoePair and residentShoePair[boneName] == assetName) then
				local previous = model:FindFirstChild("R15Asset_" .. cultureSlots[assetName] .. "_" .. boneName)
				if previous then previous:Destroy(); merged += 1 end
				local common = string.gsub(assetName, "_female$", "")
				common = string.gsub(common, "_male$", "")
				if common ~= assetName then
					local old = model:FindFirstChild("R15Asset_" .. common .. "_" .. boneName)
					if old then old:Destroy(); merged += 1 end
				end
			end
			if string.sub(assetName, 1, 7) == "outfit_" then garmentVisible += 1 end
			if beardFit or string.sub(assetName, 1, 4) == "acc_"
				or string.sub(assetName, 1, 4) == "cc0_" then accessoryVisible += 1 end
			-- [실물 확인] 실제 장착된 메시 종류를 읽을 수 있게 남긴다. 저장·경제 데이터와 무관하다.
			if npcOutfit and string.sub(assetName, 1, 5) == "hair_" and assetName ~= "hair_beard" and not beardFit then
				-- [교체 헤어 정리] 새 머리 장착을 확인한 뒤에만 기존 실물 헤어 슬롯을 제거한다.
				-- 로드 실패 시 기존 머리를 보존한다.
				for _, previous in model:GetChildren() do
					if (previous:IsA("Model") or previous:IsA("Accessory")) and string.sub(previous.Name, 1, 14) == "R15Asset_hair_"
						and string.find(previous.Name, "hair_beard", 1, true) == nil
						and not NPC_BEARD_FIT[string.match(previous.Name, "^R15Asset_(hair_[%w_]+)_Head$") or ""] and previous.Name ~= slotName then previous:Destroy() end
				end
				model:SetAttribute("NpcVisibleHairMesh", assetName)
			elseif npcOutfit and beardFit then
				-- 새 수염의 실제 장착 성공 후에만 기존 수염 슬롯을 정리한다.
				for _, previous in model:GetChildren() do
					if (previous:IsA("Model") or previous:IsA("Accessory")) and previous.Name ~= slotName
						and NPC_BEARD_FIT[string.match(previous.Name, "^R15Asset_(hair_[%w_]+)_Head$") or ""] then previous:Destroy() end
				end
				model:SetAttribute("NpcVisibleBeardMesh", assetName)
			end
		else
			-- [진단] 예전에는 어떤 런타임 오류든 fit_failed 한 단어로 숨겼다.
			-- 검증 가능한 72자 오류만 기존 OutfitMissing에 기록하며 출력/새 테이블은 만들지 않는다.
			local reason = tostring(fitError):match(":%d+:%s*(.+)$") or tostring(fitError)
			table.insert(missing, assetName .. ":fit_failed:" .. string.sub(reason, 1, 72))
			skin:Destroy()
		end
	end
	if captainGender then
		-- Return before any resident accessory cleanup / fallback-body visibility changes.
		model:SetAttribute("OutfitMissing", if #missing > 0 then table.concat(missing, ",") else nil)
		return attached == #specs and #missing == 0
	end
	if npcOutfit then
		if cultureVisible then model:SetAttribute("NpcCultureOutfit", culture)
		else model:SetAttribute("NpcCultureOutfit", nil) end
	end
	-- [헤어 겹침/대머리 복구] 실물 등록 머리의 실제 표시 여부를 기준으로 보조 헤어를 정리한다.
	-- 2차 호출에서 이미 장착된 머리도 동일하게 처리하며, 에셋 로드 실패 때는 예비 헤어를 되살린다.
	-- 원본 머리 메시와 남녀/직업별 스타일·수염은 그대로 두고 새 Part는 만들지 않는다.
	if npcOutfit and model:GetAttribute("NpcHairStyle") then
		local wornHair = nil
		for _, worn in model:GetChildren() do
			if (worn:IsA("Model") or worn:IsA("Accessory")) and string.sub(worn.Name, 1, 14) == "R15Asset_hair_"
				and not string.find(worn.Name, "hair_beard", 1, true)
				and not NPC_BEARD_FIT[string.match(worn.Name, "^R15Asset_(hair_[%w_]+)_Head$") or ""]
				and Pose.residentHeadAttachmentReady(worn, model:FindFirstChild("Head")) then
				wornHair = worn
				break
			end
		end
		-- [성직자 두건] 실물 두건이 보일 때만 기본 예비 머리·두피를 숨긴다.
		-- 두건 로드 실패나 거리 숨김에는 예비 머리를 되살려 대머리·중복을 동시에 막는다.
		local hoodVisible = false
		if profile == "companion_clergy_male" or profile == "companion_clergy_female" then
			local hoodName = if profile == "companion_clergy_male"
				then "R15Asset_male_ranger_head_hood_Head" else "R15Asset_female_ranger_head_hood_Head"
			local hood = model:FindFirstChild(hoodName)
			hoodVisible = Pose.ResidentHeadwear.hasVisibleGeometry(hood)
		end
		local fullCrown = false
		if wornHair then
			local head = model:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				local handle = wornHair:IsA("Accessory") and wornHair:FindFirstChild("Handle")
				local hairBounds = if handle and handle:IsA("BasePart") then handle.Size
					elseif wornHair:IsA("Model") then wornHair:GetExtentsSize() else nil
				fullCrown = hairBounds ~= nil and hairBounds.X >= head.Size.X * 0.82
					and hairBounds.Z >= head.Size.Z * 0.68
			end
		end
		for _, piece in model:GetChildren() do
			if piece:IsA("BasePart") then
				if piece.Name == "Hair" or piece.Name == "HairBack" then
					piece.Transparency = if wornHair or hoodVisible then 1 else 0
				elseif piece.Name == "HairScalp" or piece.Name == "HairScalpSide" then
					-- 작은 부분 메시에는 두피 보조를 남기되 정상 실물 머리 아래에서 공 모양이 튀어나오지 않게 한다.
					piece.Transparency = if fullCrown or hoodVisible then 1 else 0
				end
			end
		end
		-- The fallback cover may be the only available hat while the registered model is loading.
		Pose.coverOttomanFallbackTurbanHair(model)
		model:SetAttribute("NpcHairMeshReady", wornHair ~= nil)
		model:SetAttribute("NpcVisibleHairMesh", if wornHair then string.match(wornHair.Name, "^R15Asset_(hair_[%w_]+)_Head$") else nil)
	end
	-- [복식 레이어] 원본 전신복은 소매·등판·다리천을 담당한다.
	-- 겉조끼·외투·경비복이 추가되어도 전신복을 지우지 않는다. 계절 상의끼리만 중복 정리한다.

	-- [계절·날씨 상의 정리] 새 상의가 부착되어 보일 때만 같은 슬롯의 이전 상의를 정리한다.
	-- 복제 지연, 실패, 원거리 숨김이면 기존 옷을 먼저 지우지 않는다.
	if npcOutfit then
		local wanted = nil
		for _, spec in specs do
			if spec[2] == "UpperTorso" and residentOuterLayer(spec[1]) then
				wanted = "R15Asset_" .. spec[1] .. "_UpperTorso"
				break
			end
		end
		if wanted and residentWearableReady(model:FindFirstChild(wanted)) then
			for _, worn in model:GetChildren() do
				local key = string.match(worn.Name, "^R15Asset_(outfit_[%w_]+)_UpperTorso$")
				if (worn:IsA("Model") or worn:IsA("Accessory")) and worn.Name ~= wanted and key and residentOuterLayer(key) then
					worn:Destroy()
					merged += 1
				end
			end
		end
	end
	-- [직업 표시 복식] 앞치마·허리천의 지역 원본과 공용 원본은 같은 종류끼리만 교체한다.
	-- 허리띠·상의·도구는 별도 부위로 유지하고 새 실물이 보이지 않으면 기존 것을 보존한다.
	if citizenResident then
		for _, spec in specs do
			local category = cultureSlots[spec[1]] or spec[1]
			if spec[2] ~= "LowerTorso" or (category ~= "outfit_apron" and category ~= "outfit_sash") then continue end
			local wantedSlot = "R15Asset_" .. spec[1] .. "_LowerTorso"
			if not residentWearableReady(model:FindFirstChild(wantedSlot)) then continue end
			local suffix = if category == "outfit_apron" then "apron" else "sash"
			for _, worn in model:GetChildren() do
				if worn.Name == wantedSlot or not (worn:IsA("Model") or worn:IsA("Accessory")) then continue end
				local key = worn.Name:match("^R15Asset_(outfit_[%w_]+)_LowerTorso$")
				if key and (key == category or key:match("^outfit_[%w]+_" .. suffix .. "$")) then
					worn:Destroy()
					merged += 1
				end
			end
		end
	end
	-- 같은 장착 부위에서만 중복 교체한다. 머리쓰개가 허리낭·길드 배지를 지우지 않는다.
	local function removeSupersededAccessory(candidate)
		if not (candidate and AssetIds["People/" .. candidate[1]]) then return end
		local selectedSlot = "R15Asset_" .. candidate[1] .. "_" .. candidate[2]
		local selected = model:FindFirstChild(selectedSlot)
		if not residentWearableReady(selected, candidate[2] == "Head") then return end
		local function coversHead(item)
			return item:GetAttribute("ResidentRegionalHeadwear") == true
				or item.Name == "R15Asset_acc_feather_hat_Head" or item.Name == "R15Asset_acc_sailor_headband_Head"
				or item.Name == "R15Asset_cc0_crown_Head" or item.Name == "R15Asset_cc0_crown_ornate_Head"
		end
		for _, worn in model:GetChildren() do
			local bone = string.match(worn.Name, "^R15Asset_acc_.+_(%w+)$")
				or string.match(worn.Name, "^R15Asset_cc0_.+_(%w+)$")
			if (worn:IsA("Model") or worn:IsA("Accessory")) and worn.Name ~= selectedSlot and bone == candidate[2]
				and (bone ~= "Head" or coversHead(worn) == coversHead(selected))
				and not (UserInputService.TouchEnabled and detailLimit == 3 and string.sub(worn.Name, 1, 13) == "R15Asset_cc0_") then
				worn:Destroy()
				merged += 1
			end
		end
	end
	if npcOutfit then
		removeSupersededAccessory(accessory)
		if bodyAccessory ~= accessory then removeSupersededAccessory(bodyAccessory) end
		if jobGearBone and jobGear then
			local gearSlot = "R15Asset_" .. string.gsub(jobGear[1], "/", "_") .. "_" .. jobGearBone
			if residentWearableReady(model:FindFirstChild(gearSlot)) then
				-- Replace only the exact old persistent prop after the new one is actually visible.
				-- ResidentLife's separate work-phase hand props and every other gear slot are untouched.
				if scheduledGear == jobGear and previousJobGear and previousJobGear ~= jobGear then
					local oldSlot = "R15Asset_" .. string.gsub(previousJobGear[1], "/", "_") .. "_" .. previousJobGear[2]
					local old = model:FindFirstChild(oldSlot)
					if old and oldSlot ~= gearSlot and (old:IsA("Model") or old:IsA("Accessory")) then
						old:Destroy(); merged += 1
					end
				end
				if scheduledGear == jobGear and model:GetAttribute("NpcVisibleSubjobGear") ~= jobGear[1] then
					model:SetAttribute("NpcVisibleSubjobGear", jobGear[1])
				end
				for _, worn in model:GetChildren() do
					local bone = worn.Name:match("^R15Asset_acc_.+_(%w+)$") or worn.Name:match("^R15Asset_cc0_.+_(%w+)$")
					if bone == jobGearBone and (worn:IsA("Model") or worn:IsA("Accessory")) then worn:Destroy(); merged += 1 end
				end
			end
		end
	end
	if citizenResident then
		local visible = scheduledGear and jobGear == scheduledGear and residentWearableReady(
			model:FindFirstChild("R15Asset_" .. string.gsub(scheduledGear[1], "/", "_") .. "_" .. scheduledGear[2]))
		if not visible and model:GetAttribute("NpcVisibleSubjobGear") ~= nil then model:SetAttribute("NpcVisibleSubjobGear", nil) end
	end
	if npcOutfit and UserInputService.TouchEnabled and detailLimit == 3 then
		for _, worn in model:GetChildren() do
			if (worn:IsA("Model") or worn:IsA("Accessory")) and string.sub(worn.Name, 1, 13) == "R15Asset_cc0_" then
				for _, mesh in worn:GetDescendants() do
					if mesh:IsA("BasePart") then mesh.LocalTransparencyModifier = 1 end
				end
			end
		end
	end
	-- [모자 표시 상태] 신규 복제·기존 슬롯 재사용·거리 복귀·장신구 교체 모두 실제 가시 상태로 판정한다.
	-- 등록 깃털모자가 보이면 기존 챙만 숨기고 안감을 유지하며, 사라지면 원래 모자를 복구한다.
	if npcOutfit then
		if suppressHeadwear then
			for _, worn in model:GetChildren() do
				if (worn:IsA("Model") or worn:IsA("Accessory")) and (string.match(worn.Name, "^R15Asset_acc_.+_Head$")
					or string.match(worn.Name, "^R15Asset_cc0_.+_Head$")) then worn:Destroy() end
			end
		end
		-- In fair weather the fur hat is no longer selected, not an asset waiting to load.
		-- Clear only this retired slot so generic regional recovery cannot rediscover it.
		if clearNordicFurHat then
			local oldFurHat = model:FindFirstChild("R15Asset_acc_nordic_furhat_Head")
			if oldFurHat and (oldFurHat:IsA("Model") or oldFurHat:IsA("Accessory")) then
				oldFurHat:Destroy()
				merged += 1
			end
		end
		local featherHat = model:FindFirstChild("R15Asset_acc_feather_hat_Head")
		local featherVisible = Pose.ResidentHeadwear.hasVisibleGeometry(featherHat)
		-- 로딩/거리 갱신 중 선택 이름이 일시적으로 사라져도 실제 착용 중인 지역 모자와 예비 모자를 겹치지 않는다.
		local regionalHat = regionalHeadwear and model:FindFirstChild("R15Asset_" .. regionalHeadwear .. "_Head")
		if not residentWearableReady(regionalHat, true) then
			for _, worn in model:GetChildren() do
				if worn:GetAttribute("ResidentRegionalHeadwear") == true and residentWearableReady(worn, true) then
					regionalHat = worn
					break
				end
			end
		end
		local regionalVisible = Pose.ResidentHeadwear.hasVisibleGeometry(regionalHat)
		if regionalVisible then
			model:SetAttribute("NpcCultureOutfit", culture)
			-- Only a visible registered replacement can clear old overlapping hats.
			-- Do not remove the resident's hair, beard or body-worn accessories.
			for _, previous in model:GetChildren() do
				if (previous:IsA("Model") or previous:IsA("Accessory")) and previous ~= regionalHat and (previous:GetAttribute("ResidentRegionalHeadwear") == true
					or previous.Name == "R15Asset_acc_feather_hat_Head" or previous.Name == "R15Asset_acc_sailor_headband_Head") then
					previous:Destroy()
				end
			end
		end
		local crownVisible = false
		for _, name in { "R15Asset_cc0_crown_Head", "R15Asset_cc0_crown_ornate_Head" } do
			if Pose.ResidentHeadwear.hasVisibleGeometry(model:FindFirstChild(name)) then crownVisible = true; break end
		end
		local registeredCover = crownVisible or regionalVisible or featherVisible
		local headbandVisible = residentWearableReady(model:FindFirstChild("R15Asset_acc_sailor_headband_Head"), true)
		local backupCover = false
		for _, piece in model:GetChildren() do
			if piece:IsA("BasePart") and piece.Name == "Hat" then
				piece.Transparency = if registeredCover or headbandVisible or suppressHeadwear then 1 else 0
				backupCover = backupCover or piece.Transparency < 0.95
			end
		end
		if registeredCover or backupCover then
			-- Cover the backup scalp/temples beneath a real hat without hiding registered hair
			-- or a legitimate long nape. When the hat disappears the existing recovery restores them.
			for _, piece in model:GetChildren() do
				if piece:IsA("BasePart") and (piece.Name == "HairScalp" or piece.Name == "HairScalpSide" or piece.Name == "Hair") then
					piece.Transparency = 1
				end
			end
		end
	end
	-- [기존 장신구 실측] 교체/거리 숨김이 끝난 뒤 살아 있는 가시 슬롯만 다시 집계한다.
	-- 선택 시점이나 신규 복제 결과만 기록하면 기존 슬롯 복귀와 실패 시 이전 이름이 남는다.
	if npcOutfit then
		accessoryVisible = 0
		local visibleAccessory, visibleBeard = nil, nil
		local selectedSlot = accessory and ("R15Asset_" .. accessory[1] .. "_" .. accessory[2])
		local preferredVisible = false
		for _, worn in model:GetChildren() do
			if (worn:IsA("Model") or worn:IsA("Accessory")) then
				local wornAsset = string.match(worn.Name, "^R15Asset_(.+)_[^_]+$")
				local isAccessory = wornAsset and (string.sub(wornAsset, 1, 4) == "acc_"
					or string.sub(wornAsset, 1, 4) == "cc0_")
				if isAccessory or NPC_BEARD_FIT[wornAsset or ""] then
					for _, part in worn:GetDescendants() do
						if part:IsA("BasePart") and part.Transparency < 0.95 and part.LocalTransparencyModifier < 0.95
							and (not worn.Name:match("_Head$") or Pose.ResidentHeadwear.visibleGeometry(part)) then
							accessoryVisible += 1
							if not isAccessory then visibleBeard = wornAsset end
							if isAccessory and (worn.Name == selectedSlot or not preferredVisible
								and (not visibleAccessory or wornAsset < visibleAccessory)) then
								visibleAccessory = wornAsset
								preferredVisible = worn.Name == selectedSlot
							end
							break
						end
					end
				end
			end
		end
		model:SetAttribute("NpcVisibleAccessoryMesh", visibleAccessory)
		model:SetAttribute("NpcVisibleBeardMesh", visibleBeard)
		model:SetAttribute("NpcExternalAccessorySelected", if visibleAccessory
			and string.sub(visibleAccessory, 1, 4) == "cc0_" then visibleAccessory else nil)
	end
	-- [검증용 진단] 저장·경제와 무관한 표시 상태. 근거리(detailLimit 99) 생략은 0이어야 한다.
	-- A compatible official woodland top is only used when a woodland worker has no fitted garment.
	local top = model:FindFirstChild("MareOfficialWoodlandTop")
	local lacksRangerUpper = not npcOutfit and profile == "ranger"
		and not model:FindFirstChild("R15Asset_male_ranger_body_UpperTorso")
		and not model:FindFirstChild("R15Asset_female_ranger_body_UpperTorso")
	if (npcOutfit and (profession == "hunter" or profession == "forester" or profession == "royal_gardener") and garmentVisible == 0)
		or lacksRangerUpper then
		if OfficialAdvancedRig.tryWoodlandTop(model, peopleNow, Instance.new, Enum.AccessoryType.Shirt) then
			visibleCount += 1
			garmentVisible += 1
		end
	elseif top then
		top:Destroy()
	end
	-- Keep the exact Seville vest check, but the official visible R15 arms are now the fallback sleeves.
	-- Guard parts can have been attached just above on the first outfit pass.
	if sevilleFemaleGuard then
		sevilleUnderlayer = model:FindFirstChild("R15Asset_" .. sevilleFemaleShirtAsset .. "_UpperTorso")
		sevilleShirt = sevilleUnderlayer and sevilleUnderlayer:FindFirstChild(sevilleFemaleShirtName, true)
		if AssetIds["People/female_ranger_acc_pauldrons"] == 121846280677816 then
			local layer = model:FindFirstChild("R15Asset_female_ranger_acc_pauldrons_UpperTorso")
			guardPauldron = layer and layer:FindFirstChild("Female_Ranger_Acc_Pauldrons", true)
		end
	end
	-- Never hide torso/shirt until all four real sleeve surfaces and all registered vest pieces are visible.
	if sevilleTorso and sevilleTorso:IsA("BasePart") and sevilleShirt and sevilleShirt:IsA("MeshPart")
		and AssetIds["People/outfit_iberia_vest_female"] == 86653349922419
		and AssetIds["People/" .. sevilleFemaleShirtAsset] == (if sevilleFemaleSailor or sevilleFemaleGuard then 91333282396735 else 90508787956881) then
		local vest = model:FindFirstChild("R15Asset_outfit_iberia_vest_female_UpperTorso")
		local cleanVest = vest ~= nil
		for _, limbName in { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
			local limb = model:FindFirstChild(limbName)
			if not limb or not limb:IsA("BasePart") or limb.Transparency >= 0.95 or limb.LocalTransparencyModifier >= 0.95 then
				cleanVest = false
				break
			end
		end
		if cleanVest and vest then
			for _, name in { "Undyed linen", "Wine wool bodice", "Black embroidered lace", "Gold woven braid", "Aged brass" } do
				local part = vest:FindFirstChild(name, true)
				local joint = part and part:FindFirstChildWhichIsA("WeldConstraint")
				if not part or not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= 0.95
					or part.LocalTransparencyModifier >= 0.95 or not joint or not joint.Enabled
					or joint.Part0 ~= sevilleTorso or joint.Part1 ~= part then
					cleanVest = false
					break
				end
			end
		end
		if cleanVest then
			for _, part in { sevilleTorso, sevilleShirt, guardPauldron } do
				if part and part:IsA("BasePart") then
					part:SetAttribute("MareBeforeSevilleVest", part.LocalTransparencyModifier)
					part.LocalTransparencyModifier = 1
				end
			end
		end
	end
	-- Preserve the boy and sailor block torso, and never suppress belt pieces.
	-- The exact elder, worker and official layers yield only when all sleeves and the original vest are attached.
	if sevilleMaleShirtAsset and sevilleMaleShirtMesh and sevilleTorso and sevilleTorso:IsA("BasePart")
		and sevilleTorso.Transparency < 0.95 and sevilleTorso.LocalTransparencyModifier < 0.95
		and AssetIds["People/outfit_iberia_vest_male"] == 135686973945499 then
		local layer = model:FindFirstChild("R15Asset_" .. sevilleMaleShirtAsset .. "_UpperTorso")
		local shirt = layer and layer:FindFirstChild(sevilleMaleShirtMesh, true)
		local vest = model:FindFirstChild("R15Asset_outfit_iberia_vest_male_UpperTorso")
		if shirt and shirt:IsA("MeshPart") and shirt.MeshId ~= "" and vest then
			local readyVest = true
			for _, name in { "Undyed linen", "Charcoal wool", "Gold woven braid", "Crimson wool", "Aged brass" } do
				local piece = vest:FindFirstChild(name, true)
				local joint = piece and piece:FindFirstChildWhichIsA("WeldConstraint")
				if not piece or not piece:IsA("MeshPart") or piece.MeshId == "" or piece.Transparency >= 0.95
					or piece.LocalTransparencyModifier >= 0.95 or not joint or not joint.Enabled
					or joint.Part0 ~= sevilleTorso or joint.Part1 ~= piece then
					readyVest = false
					break
				end
			end
			local yieldBlockTorso = sevilleElder or sevilleAdultPeasantLayers or (sevilleRangerUnderlayers and profile == "citizen_guard_male")
			if readyVest and yieldBlockTorso then
				for _, limbName in { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
					local limb = model:FindFirstChild(limbName)
					if not limb or not limb:IsA("BasePart") or limb.Transparency >= 0.95
						or limb.LocalTransparencyModifier >= 0.95 then
						readyVest = false
						break
					end
				end
			end
			if readyVest then
				shirt:SetAttribute("MareBeforeSevilleVest", shirt.LocalTransparencyModifier)
				shirt.LocalTransparencyModifier = 1
				if yieldBlockTorso then
					sevilleTorso:SetAttribute("MareBeforeSevilleVest", sevilleTorso.LocalTransparencyModifier)
					sevilleTorso.LocalTransparencyModifier = 1
				end
			end
		end
	end
	-- Commit only a complete pair. A failed half must never delete the last intact pair.
	if residentShoePair and residentBoots and not officialBootPair then
		local ready = residentBoots.LeftLowerLeg == true and residentBoots.RightLowerLeg == true
		for limb, asset in residentShoePair do
			if not residentWearableReady(model:FindFirstChild("R15Asset_" .. asset .. "_" .. limb)) then ready = false end
		end
		if not ready then
			local rollback = priorShoePair ~= nil
			if rollback then
				for limb, asset in priorShoePair do
					if not residentWearableReady(model:FindFirstChild("R15Asset_" .. asset .. "_" .. limb)) then rollback = false end
				end
			end
			for limb, asset in residentShoePair do
				if not rollback or priorShoePair[limb] ~= asset then
					local partial = model:FindFirstChild("R15Asset_" .. asset .. "_" .. limb)
					if partial then partial:Destroy() end
				end
				if residentBoots[limb] then attached -= 1; visibleCount -= 1 end
				residentBoots[limb] = rollback
				if rollback then attached += 1; visibleCount += 1 end
			end
			residentShoePair = if rollback then priorShoePair else nil
			table.insert(missing, "regional_shoe_pair:pending")
		end
	end
	model:SetAttribute("OutfitVisibleCount", visibleCount)
	-- [실제 장착 판단] R15 기본 리그나 숨겨진 옷을 실물 의상으로 오보고하지 않는다.
	model:SetAttribute("NpcR15GarmentVisible", garmentVisible)
	if residentBoots then
		if residentBoots.LeftLowerLeg == true and residentBoots.RightLowerLeg == true then
			for _, worn in model:GetChildren() do
				local side = worn.Name:match("^R15Asset_captain_source_captain_.+_shoe_.+_(%a+)$")
					or worn.Name:match("^R15Asset_outfit_boot_(%a+)$")
				if side == "LeftLowerLeg" or side == "RightLowerLeg" then
					local asset = residentShoePair and residentShoePair[side]
					if officialBootPair or (asset and worn.Name ~= "R15Asset_" .. asset .. "_" .. side) then worn:Destroy(); merged += 1 end
				end
			end
		end
		if not officialBootPair and residentBoots.LeftLowerLeg == true and residentBoots.RightLowerLeg == true then
			for _, name in { "MareOfficialWorkBootLeft", "MareOfficialWorkBootRight" } do
				local old = model:FindFirstChild(name)
				if old then old:Destroy(); merged += 1 end
			end
		end
		if citizenResident and residentShoeNation == "ottoman" and gender == "female"
			and not officialBootPair and residentBoots.LeftLowerLeg == true and residentBoots.RightLowerLeg == true
			and residentShoePair and residentShoePair.LeftLowerLeg == "captain_source_captain_ottoman_shoe_left_v2"
			and residentShoePair.RightLowerLeg == "captain_source_captain_ottoman_shoe_right_v2" then
			Pose.refitResidentOttomanShoePair(model)
		end
		model:SetAttribute("NpcVisibleBootPair", residentBoots.LeftLowerLeg == true and residentBoots.RightLowerLeg == true)
	end
	model:SetAttribute("NpcR15AccessoryVisible", accessoryVisible)
	model:SetAttribute("OutfitLodHiddenCount", lodHidden)
	model:SetAttribute("OutfitMergedCount", merged)
	model:SetAttribute("OutfitRequiredCount", #specs)
	-- 머리·모자만 일치해도 지역 복식이 완성된 것처럼 기록하지 않는다.
	-- 미등록/지연 상태의 기본복은 보존하고 기존 진단에서 지역 상의 부족을 드러낸다.
	if citizenResident and type(culture) == "string" and culture ~= "" and type(year) == "number" and year >= 1500 and year < 1800 then
		-- 모든 문화권 주민에서 머리·장신구만 일치한 경우 지역 상의 착용으로 기록하지 않는다.
		local expectedHair = professionHair or cultureHair
		if not expectedHair or not residentWearableReady(model:FindFirstChild("R15Asset_" .. expectedHair .. "_Head")) then
			table.insert(missing, "regional_hair_" .. culture .. ":pending")
		end
		if regionalHeadwearExpected and not residentWearableReady(model:FindFirstChild("R15Asset_" .. regionalHeadwearExpected .. "_Head")) then
			table.insert(missing, regionalHeadwearExpected .. ":pending")
		end
		local regionalTop = false
		for _, spec in specs do
			if spec[2] == "UpperTorso" and cultureSlots[spec[1]]
				and residentWearableReady(model:FindFirstChild("R15Asset_" .. spec[1] .. "_UpperTorso")) then
				regionalTop = true; break
			end
		end
		if not regionalTop then
			model:SetAttribute("NpcCultureOutfit", nil)
			table.insert(missing, "regional_upper_" .. culture .. ":pending")
		else
			model:SetAttribute("NpcCultureOutfit", culture)
		end
	end
	if sevilleTorso then Pose.coverSevilleBonnetHair(model, true) end
	if citizenResident then Pose.coverHairUnderWrap(model) end
	if citizenResident then Pose.suppressOsakaIstanbulTrouser(model) end
	-- Leave the dyed block trousers visible when the exact duplicate lower-body layer cuts through them.
	if sevilleTrouserAsset and sevilleTrouserMesh then
		local layer = model:FindFirstChild("R15Asset_" .. sevilleTrouserAsset .. "_UpperTorso")
		local mesh = layer and layer:FindFirstChild(sevilleTrouserMesh, true)
		if mesh and mesh:IsA("MeshPart") and mesh.MeshId ~= "" then
			local previous = mesh:GetAttribute("MareBeforeSevilleTrouser")
			local tint = model:GetAttribute("NpcTrouserTint")
			local dyedBase = typeof(tint) == "Color3"
			for _, name in { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" } do
				local limb = model:FindFirstChild(name)
				if not limb or not limb:IsA("MeshPart") or limb.MeshId == "" or limb.Color ~= tint
					or limb.Transparency >= 0.95 or limb.LocalTransparencyModifier >= 0.95 then
					dyedBase = false
					break
				end
			end
			if dyedBase then
				if type(previous) ~= "number" then
					mesh:SetAttribute("MareBeforeSevilleTrouser", mesh.LocalTransparencyModifier)
				end
				mesh.LocalTransparencyModifier = 1
			elseif type(previous) == "number" then
				mesh.LocalTransparencyModifier = previous
				mesh:SetAttribute("MareBeforeSevilleTrouser", nil)
			end
		end
	end
	model:SetAttribute("OutfitMissing", if #missing > 0 then table.concat(missing, ",") else nil)
	-- [착용 상태] 거리/시대 때문에 숨긴 부품은 제외하고 실제 표시해야 하는 부품만 판정한다.
	-- 예전 ready 상태가 에셋 지연 로드를 가리는 일을 막고, 원거리 생략은 기존 LOD로 유지한다.
	local activeRequired = #specs - lodHidden
	local fullyMounted = attached == activeRequired and #missing == 0
	model:SetAttribute(if npcOutfit then "NpcAppearanceState" else "MobAppearanceState",
		if npcOutfit and detailAllowed and garmentVisible == 0 then "asset_pending"
		elseif fullyMounted then "ready" elseif attached > 0 then "partial" else "asset_pending")
	return fullyMounted
end

function Pose.walkR15(model, phase, moving)
	local motors = rigMotors[model]
	if not motors then return end
	local stride = if moving then math.sin(phase) * 0.48 else 0
	if motors.leftArm then motors.leftArm.Transform = CFrame.Angles(-stride, 0, 0) end
	if motors.rightArm then motors.rightArm.Transform = CFrame.Angles(stride, 0, 0) end
	if motors.leftLeg then motors.leftLeg.Transform = CFrame.Angles(stride, 0, 0) end
	if motors.rightLeg then motors.rightLeg.Transform = CFrame.Angles(-stride, 0, 0) end
end

-- 마을 주민의 일 모션. kind 에 따라 관절을 직접 놓는다 (t = 초, 제자리 일), 또는 걷기 위에 덧씌운다.
-- 제자리: hammer(망치질) hoe(괭이질) stir(젓기) sit(앉아 쉼) fish(낚시) talk(대화) sweep(쓸기) stall(손님 부름) bell(종 치기)
-- 걷기 위 덧씌움: carry(짐 들기) look(두리번) stoop(굽은 등)
-- [주민 R15 통합 모션] 기존 제자리 일·보행·관절 보간을 한 책임 함수에서 처리한다. 중복 함수/래퍼 없음.
local workSmooth = setmetatable({}, { __mode = "k" }) -- NPC 모델이 사라지면 보간 상태도 정리한다.
function Pose.work(model, kind, t, moving)
	local m = rigMotors[model]
	if not m then return end
	if UserInputService.TouchEnabled and model:GetAttribute("NpcAssetProfile") then
		Pose.applyRegisteredMobOutfit(model, true)
	end
	if playAiWork(model, kind, moving) then
		local actionBlend = r15ActionBlends[model]
		if actionBlend and actionBlend.nativeTrack then
			actionBlend.nativeTrack:Stop(0.12)
			actionBlend.nativeTrack, actionBlend.nativeSpeed = nil, nil
			model:SetAttribute("NpcCaptainPlayingAnimation", nil)
		end
		return
	end
	articulate(model, kind, t)
	-- [관절 모션 전환] 실제 마지막 화면 자세에서 시작한다. 오래된 직업 자세로 되돌아가는 튐을 제거한다.
	local now = os.clock()
	local st = workSmooth[model]
	if not st then
		st = { at = now, prev = {}, touched = {} }
		workSmooth[model] = st
	end
	local interval = now - st.at
	local actionBlend = r15ActionBlends[model]
	if actionBlend and actionBlend.nativeTrack and not moving then
		if kind == "idle" and actionBlend.state == "idle" then return end
		-- 실제 작업은 기본 보행·대기 위에 기존 직업 포즈를 적용한다. 이동을 멈추면 달리기 트랙은 종료한다.
		if actionBlend.state ~= "idle" then
			actionBlend.nativeTrack:Stop(0.12)
			actionBlend.nativeTrack, actionBlend.nativeSpeed = nil, nil
			model:SetAttribute("NpcCaptainPlayingAnimation", nil)
		end
	end
	local fromWalk = not moving and actionBlend and actionBlend.initialized and actionBlend.state == "walk" and model.Name == "Villager"
	local changing = st.kind ~= kind or st.moving ~= (moving == true) or interval > 0.3 or fromWalk
	-- 제자리 작업이 보행을 끝냈으면 같은 보행 상태로 돌아와도 이전 작업 자세에서 새로 전환한다.
	if fromWalk then actionBlend.initialized = false end
	if changing then
		for _, joint in m do
			if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
				st.prev[joint] = joint.Transform
			end
		end
	end
	st.kind = kind
	st.moving = moving == true
	st.at = now
	local dt = math.clamp(interval, 0, 1 / 20)
	-- [모바일 성능] 인물별 관절 표시 표를 재사용해 매 프레임 새 테이블을 만들지 않는다.
	-- [보행 관절 보호] 실제 바뀐 관절만 보간하고 보행 발걸음은 그대로 둔다.
	local touched = st.touched
	table.clear(touched)
	local function set(motor, cf)
		if not motor then return end
		-- 이동 업무의 손·허리만 바꾸며 이미 계산한 지지발과 무릎은 덮어쓰지 않는다.
		if moving and (motor == m.leftLeg or motor == m.rightLeg or motor == m.leftKnee
			or motor == m.rightKnee or motor == m.leftAnkle or motor == m.rightAnkle or motor == m.root) then return end
		if motor == m.leftArm or motor == m.rightArm then
			-- [연속 관절 회전] 후방(-X)으로 작성된 작업 팔 모션을 전방(+X)으로 매끄럽게 매핑한다.
			-- 음수 -0.30에서만 갑자기 0.60rad 뛰던 임계값 반전을 제거한다.
			local pitch, yaw, roll = cf:ToEulerAnglesXYZ()
			if pitch < 0 then cf = CFrame.Angles(-pitch, yaw, roll) end
		elseif motor == m.neck and model:GetAttribute("NpcFaceReversed") then
			cf = (model:GetAttribute("NpcFaceRestCorrection") or CFrame.Angles(0, math.pi, 0)) * cf
		end
		-- [관절 실축] 실제 리그의 앞/뒤 부호를 적용해 반대 방향으로 굽는 팔·다리를 방지한다.
		if motor:GetAttribute("NpcPitchSign") == -1 then
			local pitch, yaw, roll = cf:ToEulerAnglesXYZ()
			cf = CFrame.Angles(-pitch, yaw, roll)
		end
		motor.Transform = cf
		touched[motor] = true
	end
	local A = CFrame.Angles
	-- [주민 동작 전환] 정지 자세만 초기화한다. 이동 중에는 보행의 반대 팔·접지 관절을 유지한다.
	if not moving then
		set(m.leftLeg, CFrame.identity); set(m.rightLeg, CFrame.identity)
		set(m.leftKnee, CFrame.identity); set(m.rightKnee, CFrame.identity)
		set(m.leftAnkle, CFrame.identity); set(m.rightAnkle, CFrame.identity)
		set(m.root, CFrame.identity)
		set(m.leftArm, A(-0.12, 0, 0.08)); set(m.rightArm, A(-0.12, 0, -0.08))
		set(m.leftElbow, A(-0.15, 0, 0)); set(m.rightElbow, A(-0.15, 0, 0))
		set(m.leftWrist, CFrame.identity); set(m.rightWrist, CFrame.identity)
		set(m.waist, CFrame.identity); set(m.neck, CFrame.identity)
	end
	if kind == "carry" then
		-- 짐을 든 채 앞으로 걷는 주민: 양팔을 가슴 앞쪽으로 뻗는다.
		-- 뒤로 -1.25rad 젖혀 두던 어깨를 전방으로 교정하고 보행 다리는 유지한다.
		set(m.leftArm, A(0.95, 0, 0.12)); set(m.rightArm, A(0.95, 0, -0.12))
		set(m.leftElbow, A(-0.38, 0, 0)); set(m.rightElbow, A(-0.38, 0, 0))
		-- [하역꾼·짐꾼] 상체만 짐의 무게를 받는 자세로 숙이고 보행·발 접지는 유지한다.
		local burden = if model:GetAttribute("LogisticsLoaded") == true then 1 elseif model:GetAttribute("MotionStyle") == "heavy" then 0.8 else 0.45
		set(m.waist, A((if moving then 0.10 else 0.06) + burden * 0.10, 0, 0))
		set(m.neck, A(-(if moving then 0.04 else 0.02) - burden * 0.05, 0, 0))
	elseif kind == "look" then
		-- 손을 흔들다 둘러보기로 돌아왔을 때 팔이 허공에 남지 않도록 중립으로 복귀.
		if not moving then
			set(m.leftArm, A(-0.12, 0, 0.08)); set(m.rightArm, A(-0.12, 0, -0.08))
			set(m.leftElbow, A(-0.15, 0, 0)); set(m.rightElbow, A(-0.15, 0, 0))
		end
		-- [주민 시선] 주기적으로 둘러보다가 시선을 안정적으로 고정한다.
		local glance = (t * 0.65 + (model:GetAttribute("MotionPersonality") or 1) * 2.1) % 12
		local angle = if glance < 3 then math.sin(glance / 3 * math.pi) * 0.34
			elseif glance < 6.5 then -math.sin((glance - 3) / 3.5 * math.pi) * 0.27 else 0
		set(m.neck, A(-0.025, angle, 0))
	elseif kind == "stoop" then
		set(m.waist, A(0.28, 0, 0))
		set(m.neck, A(-0.25, 0, 0))
	end
	-- [주민 R15] 이동 작업은 실제 걷기 포즈 위에 필요한 관절만 겹쳐 반대 팔 교차를 보존한다.
	if kind ~= "carry" and kind ~= "look" and kind ~= "stoop" then
	local elder = model:GetAttribute("Age") == "elder"
	if kind == "hammer" then
		local beat = (t * 0.94) % 1
		local s = if beat < 0.55 then math.sin(beat / 0.55 * math.pi * 0.5)
			elseif beat < 0.72 then math.max(0, 1 - (beat - 0.55) / 0.17) else 0
		set(m.rightArm, A(-1.5 - s * 1.0, 0, -0.1)); set(m.rightElbow, A(-0.6 - s * 0.5, 0, 0))
		set(m.leftArm, A(-0.9, 0, 0.2)); set(m.waist, A(0.12 + s * 0.15, 0, 0))
	elseif kind == "hoe" then
		local s = math.sin(t * 2.2)
		set(m.waist, A(0.55 + s * 0.3, 0, 0))
		set(m.leftArm, A(-1.0 - s * 0.5, 0, 0.1)); set(m.rightArm, A(-1.0 - s * 0.5, 0, -0.1))
		set(m.leftKnee, A(-0.15, 0, 0)); set(m.rightKnee, A(-0.15, 0, 0))
	elseif kind == "stir" then
		-- [양손 조리] 왼손의 그릇을 받치는 자세와 오른손의 젓는 궤도를 분리한다.
		local stir = t * 3
		set(m.rightArm, A(-1.0 + math.sin(stir) * 0.15, 0, -0.16 + 0.10 * math.cos(stir)))
		set(m.rightElbow, A(-0.8 + math.sin(stir) * 0.08, 0, 0))
		set(m.leftArm, A(-0.82, 0, 0.18)); set(m.leftElbow, A(-0.98, 0, 0))
		set(m.waist, A(0.18, 0, 0))
	elseif kind == "sit" or kind == "fish" then
		set(m.root, CFrame.new(0, -1.1, 0))
		set(m.leftLeg, A(1.45, 0, 0.05)); set(m.rightLeg, A(1.45, 0, -0.05))
		set(m.leftKnee, A(-1.45, 0, 0)); set(m.rightKnee, A(-1.45, 0, 0))
		set(m.leftArm, A(-0.45, 0, 0.1)); set(m.rightArm, A(-0.45, 0, -0.1))
		set(m.waist, A(0.08, 0, 0))
		if kind == "fish" then
			local cast = math.max(0, math.sin(t * 0.6))
			set(m.rightArm, A(-1.0 - cast * 1.1, 0, -0.1)); set(m.rightElbow, A(-0.9, 0, 0))
			set(m.leftArm, A(-1.0, 0, 0.15)); set(m.neck, A(0.2, 0, 0))
		end
	elseif kind == "talk" then
		-- [대화] 손짓 사이의 자연스러운 멈춤.
		local gesture = (t * 0.82 + (model:GetAttribute("MotionPersonality") or 1) * 0.4) % 7
		local g = if gesture < 2.8 then math.sin(gesture / 2.8 * math.pi) else 0
		set(m.rightArm, A(-0.68 - g * 0.5, 0, -0.24)); set(m.rightElbow, A(-0.9, 0, 0))
		set(m.leftArm, A(-0.4 - g * 0.2, 0, 0.3)); set(m.neck, A(math.sin(t * 1.7) * 0.12, math.sin(t * 0.8) * 0.25, 0))
	elseif kind == "sweep" then
		local s = math.sin(t * 3)
		set(m.waist, A(0.22, 0, 0))
		set(m.leftArm, A(-0.9, 0, 0.1 + s * 0.15)); set(m.rightArm, A(-1.0, 0, -0.1 + s * 0.2))
	elseif kind == "stall" then
		local g = math.max(0, math.sin(t * 1.4))
		set(m.rightArm, A(-0.5 - g * 1.2, 0, -0.5)); set(m.rightElbow, A(-0.5, 0, 0))
		set(m.leftArm, A(-0.3, 0, 0.25)); set(m.neck, A(0, math.sin(t * 0.7) * 0.4, 0))
	elseif kind == "write" then
		-- 장부 쓰기: 고개를 숙이고 오른손이 작게 움직인다
		set(m.waist, A(0.2, 0, 0)); set(m.neck, A(0.3, 0, 0))
		set(m.leftArm, A(-0.9, 0, 0.25)); set(m.leftElbow, A(-1.0, 0, 0))
		set(m.rightArm, A(-1.0, 0, -0.1)); set(m.rightElbow, A(-1.1 + math.sin(t * 6) * 0.08, 0, 0))
	elseif kind == "lift" then
		-- 짐 들었다 놓기: 허리 숙여 들어올림
		local s = (math.sin(t * 1.3) + 1) / 2
		set(m.waist, A(0.6 - s * 0.55, 0, 0))
		set(m.leftArm, A(-0.4 - s * 1.0, 0, 0.1)); set(m.rightArm, A(-0.4 - s * 1.0, 0, -0.1))
		set(m.leftElbow, A(-0.3 - s * 0.8, 0, 0)); set(m.rightElbow, A(-0.3 - s * 0.8, 0, 0))
		set(m.leftKnee, A(-0.5 + s * 0.4, 0, 0)); set(m.rightKnee, A(-0.5 + s * 0.4, 0, 0))
		set(m.leftLeg, A(0.35 - s * 0.3, 0, 0)); set(m.rightLeg, A(0.35 - s * 0.3, 0, 0))
	elseif kind == "wave" then
		-- 멀리 인사
		local g = math.sin(t * 5)
		set(m.rightArm, A(-2.5, 0, -0.35 + g * 0.3)); set(m.rightElbow, A(-0.5 + g * 0.2, 0, 0))
		set(m.neck, A(0, 0.15, 0))
	elseif kind == "point" then
		-- 손가락으로 가리키며 설명
		local g = math.max(0, math.sin(t * 0.8))
		set(m.rightArm, A(-1.5 * (0.3 + g * 0.7), 0, -0.5 * g)); set(m.rightElbow, A(-0.1, 0, 0))
		set(m.neck, A(0, math.sin(t * 0.4) * 0.4, 0)); set(m.leftArm, A(-0.2, 0, 0.3))
	elseif kind == "lean" then
		-- 벽에 기대 쉼: 팔짱
		set(m.waist, A(-0.1, 0.1, 0)); set(m.root, CFrame.new(0, 0, 0.15) * A(-0.08, 0, 0))
		set(m.leftArm, A(-0.8, 0, -0.5)); set(m.rightArm, A(-0.8, 0, 0.5))
		set(m.leftElbow, A(-1.5, 0, 0)); set(m.rightElbow, A(-1.5, 0, 0))
		set(m.neck, A(0, math.sin(t * 0.5) * 0.35, 0)); set(m.leftLeg, A(0.1, 0, 0.05)); set(m.rightLeg, A(-0.15, 0, -0.05))
	elseif kind == "pray" then
		set(m.waist, A(0.18, 0, 0)); set(m.neck, A(0.35, 0, 0))
		set(m.leftArm, A(-1.0, 0, -0.15)); set(m.rightArm, A(-1.0, 0, 0.15))
		set(m.leftElbow, A(-1.5, 0, 0)); set(m.rightElbow, A(-1.5, 0, 0))
	elseif kind == "harvest" then
		-- [수확] 허리를 굽혀 이삭을 잡고 바구니 쪽으로 천천히 옮긴다.
		local s = (math.sin(t * 1.75) + 1) * 0.5
		set(m.waist, A(0.46 + s * 0.22, math.sin(t * 0.7) * 0.12, 0))
		set(m.leftArm, A(-0.75 - s * 0.36, 0, 0.18))
		set(m.rightArm, A(-1.05 + s * 0.3, 0, -0.22))
		set(m.leftElbow, A(-0.68, 0, 0)); set(m.rightElbow, A(-0.85, 0, 0))
		set(m.leftKnee, A(-0.22 - s * 0.12, 0, 0))
	elseif kind == "weigh" then
		-- [상인 계량] 양손에 저울과 물품을 들고 균형을 맞춘다.
		local s = math.sin(t * 1.55)
		set(m.leftArm, A(-1.15 + s * 0.12, 0, 0.27))
		set(m.rightArm, A(-0.98 - s * 0.13, 0, -0.27))
		set(m.leftElbow, A(-0.86, 0, 0)); set(m.rightElbow, A(-0.92, 0, 0))
		set(m.neck, A(0.12, s * 0.14, 0))
	elseif kind == "milk" then
		-- [낙농] 무릎을 굽혀 한 손으로 통을 받치고 다른 손으로 착유한다.
		local beat = math.sin(t * 3.1)
		set(m.root, CFrame.new(0, -0.42, 0))
		set(m.waist, A(0.38, 0.1, 0))
		set(m.leftLeg, A(0.3, 0, 0)); set(m.rightKnee, A(-0.75, 0, 0))
		set(m.leftArm, A(-0.9, 0, 0.32))
		set(m.rightArm, A(-0.98 + beat * 0.13, 0, -0.2))
		set(m.rightElbow, A(-1.05 - beat * 0.18, 0, 0))
	elseif kind == "kneel" then
		-- [종교·의례] 기도 중 한쪽 무릎을 굽히고 양손을 모은다.
		set(m.root, CFrame.new(0, -0.34, 0))
		set(m.leftKnee, A(-0.84, 0, 0)); set(m.rightLeg, A(0.4, 0, 0))
		set(m.waist, A(0.25, 0, 0)); set(m.neck, A(0.32, 0, 0))
		set(m.leftArm, A(-1.0, 0, -0.18)); set(m.rightArm, A(-1.0, 0, 0.18))
		set(m.leftElbow, A(-1.35, 0, 0)); set(m.rightElbow, A(-1.35, 0, 0))
	elseif kind == "fold" then
		-- [재단] 두 손으로 천을 펼쳤다가 접는다.
		local s = math.sin(t * 2.3)
		set(m.waist, A(0.18 + s * 0.06, 0, 0))
		set(m.leftArm, A(-0.86, 0, 0.28 - s * 0.17))
		set(m.rightArm, A(-0.86, 0, -0.28 + s * 0.17))
		set(m.leftElbow, A(-0.88, 0, 0)); set(m.rightElbow, A(-0.88, 0, 0))
	elseif kind == "knead" then
		-- 제빵사: 양손으로 반죽을 밀고 접으며 허리 무게중심을 움직인다.
		local beat = math.sin(t * 2.7)
		set(m.waist, A(0.27 + beat * 0.12, 0, 0))
		set(m.leftArm, A(-1.0 - beat * 0.28, 0, 0.18))
		set(m.rightArm, A(-1.05 + beat * 0.28, 0, -0.18))
		set(m.leftElbow, A(-0.9, 0, 0)); set(m.rightElbow, A(-0.9, 0, 0))
		set(m.neck, A(0.2, 0, 0))
	elseif kind == "knit" then
		-- [뜨개·실 작업] 받치는 손과 실을 거는 손이 엇갈려 움직인다. 기존 R15 관절과 보간만 사용한다.
		local phase = t * 3.15
		local stitch, tension = math.sin(phase), math.cos(phase)
		set(m.leftArm, A(0.83 + stitch * 0.07, -0.10, 0.20))
		set(m.rightArm, A(0.96 - stitch * 0.09, 0.09, -0.23))
		set(m.leftElbow, A(-1.10 - stitch * 0.08, 0.025 * tension, 0))
		set(m.rightElbow, A(-1.18 + stitch * 0.14, -0.035 * tension, 0))
		set(m.leftWrist, A(0.035 + tension * 0.065, 0.055 * stitch, -0.07))
		set(m.rightWrist, A(-0.025 - tension * 0.10, -0.07 * stitch, 0.10))
		set(m.waist, A(0.11 + stitch * 0.025, 0, 0))
		set(m.neck, A(0.29, tension * 0.045, 0))
	elseif kind == "sew" then
		-- 재단사: 천을 잡고 바늘을 내미는 손과 고개가 함께 움직인다.
		local beat = math.sin(t * 3.4)
		set(m.leftArm, A(-0.95, 0, 0.25))
		set(m.rightArm, A(-1.1 - beat * 0.2, 0, -0.23))
		set(m.rightElbow, A(-1.15 + beat * 0.18, 0, 0))
		set(m.neck, A(0.25, beat * 0.06, 0))
	elseif kind == "forge" then
		-- 대장장이: 일정한 간격으로 망치를 내리치고 작업물을 확인한다.
		local beat = (t * 1.5) % 1
		local strike = if beat < 0.4 then beat / 0.4 elseif beat < 0.7 then (0.7 - beat) / 0.3 else 0
		set(m.rightArm, A(-2.3 + strike * 1.65, 0, -0.2))
		set(m.rightElbow, A(-0.65 - strike * 0.35, 0, 0))
		set(m.leftArm, A(-0.8, 0, 0.22))
		set(m.waist, A(0.18 + strike * 0.22, 0, 0))
	elseif kind == "read" then
		-- 학자·서기: 책을 잡고 페이지를 넘기는 동작.
		local page = math.max(0, math.sin(t * 1.15))
		set(m.leftArm, A(-1.15, 0, 0.16))
		set(m.leftElbow, A(-1.25, 0, 0))
		set(m.rightArm, A(-1.0 - page * 0.24, 0, -0.18))
		set(m.rightElbow, A(-1.15 + page * 0.28, 0, 0))
		set(m.neck, A(0.21, math.sin(t * 0.45) * 0.09, 0))
	elseif kind == "dance" then
		-- 축제의 손짓과 체중 이동: 공격/보행 모션과 충돌하지 않는다.
		local beat = math.sin(t * 2.5)
		set(m.leftArm, A(-1.4 + beat * 0.35, 0, 0.45))
		set(m.rightArm, A(-1.4 - beat * 0.35, 0, -0.45))
		set(m.waist, A(0, beat * 0.18, beat * 0.09))
		set(m.leftLeg, A(0.12 * beat, 0, 0)); set(m.rightLeg, A(-0.12 * beat, 0, 0))
	elseif kind == "polish" then
		-- 궁정 시종·관리인: 천으로 난간을 천천히 닦는다.
		local beat = math.sin(t * 2.1)
		set(m.rightArm, A(-1.0, beat * 0.27, -0.22))
		set(m.leftArm, A(-0.45, 0, 0.18))
		set(m.waist, A(0.27, beat * 0.13, 0))
	elseif kind == "inspect" then
		-- 상인·학자: 물건을 들여다보고 손끝으로 살핀다.
		local s = math.sin(t * 1.8)
		set(m.waist, A(0.16 + s * 0.045, 0, 0)); set(m.neck, A(0.22, s * 0.14, 0))
		set(m.leftArm, A(-0.85, 0, 0.24)); set(m.rightArm, A(-1.1 + s * 0.18, 0, -0.22))
		set(m.leftElbow, A(-0.8, 0, 0)); set(m.rightElbow, A(-0.95, 0, 0))
	elseif kind == "count" then
		-- 장부·재고 확인: 한 손으로 세고 다른 손으로 받친다.
		local s = math.sin(t * 3.1)
		set(m.leftArm, A(-0.9, 0, 0.18)); set(m.rightArm, A(-0.8 + s * 0.24, 0, -0.16))
		set(m.leftElbow, A(-1.05, 0, 0)); set(m.rightElbow, A(-0.85, 0, 0))
		set(m.neck, A(0.14, math.sin(t * 0.55) * 0.15, 0))
	elseif kind == "salute" then
		-- 경비병·항해사: 짧게 경례하고 주변을 확인한다.
		local s = math.max(0, math.sin(t * 1.3))
		set(m.rightArm, A(-1.5 - s * 0.75, 0, -0.4))
		set(m.rightElbow, A(-0.95 - s * 0.35, 0, 0))
		set(m.neck, A(0, math.sin(t * 0.4) * 0.18, 0))
	elseif kind == "stretch" then
		-- 일하다 쉬는 주민: 어깨와 등을 느리게 펴고 내린다.
		local s = (math.sin(t * 1.1) + 1) * 0.5
		set(m.leftArm, A(-0.35 - s * 1.65, 0, 0.25))
		set(m.rightArm, A(-0.35 - s * 1.65, 0, -0.25))
		set(m.waist, A(-s * 0.14, 0, 0))
	elseif kind == "offer" then
		-- 상인이 물건을 내미는 몸짓. 실제 소유권·교역 판정과 무관한 연출이다.
		local s = (math.sin(t * 2.0) + 1) * 0.5
		set(m.rightArm, A(-0.75 - s * 0.72, 0, -0.25))
		set(m.rightElbow, A(-0.65 + s * 0.32, 0, 0))
		set(m.leftArm, A(-0.48, 0, 0.18))
		set(m.neck, A(0.12, math.sin(t * 0.5) * 0.1, 0))
	elseif kind == "receive" then
		-- 상대가 내민 물건을 두 손으로 받아 확인하는 몸짓.
		local s = (math.sin(t * 2.0) + 1) * 0.5
		set(m.leftArm, A(-0.6 - s * 0.52, 0, 0.2))
		set(m.rightArm, A(-0.65 - s * 0.5, 0, -0.2))
		set(m.leftElbow, A(-0.78, 0, 0)); set(m.rightElbow, A(-0.78, 0, 0))
		set(m.neck, A(0.16, 0, 0))
	elseif kind == "nod" then
		-- 상대가 말하는 동안 고개를 끄덕이며 듣는다.
		set(m.neck, A(0.07 + math.sin(t * 3.1) * 0.12, math.sin(t * 0.6) * 0.1, 0))
		set(m.leftArm, A(-0.22, 0, 0.12)); set(m.rightArm, A(-0.22, 0, -0.12))
	elseif kind == "drink" then
		-- 선술집 손님: 천천히 잔을 입에 가져가는 몸짓.
		-- 잔을 올리고 잠깐 머문 뒤 내리는 한 모금. 기존 손·소품 범위 유지.
		local phase = (t % 3.6) / 3.6
		local x = if phase < 0.28 then phase / 0.28 elseif phase < 0.54 then 1 elseif phase < 0.82 then (0.82 - phase) / 0.28 else 0
		local s = x * x * (3 - 2 * x)
		set(m.rightArm, A(-0.65 - s * 1.15, 0, -0.16))
		set(m.rightElbow, A(-0.8 - s * 0.65, 0, 0))
		set(m.leftArm, A(-0.35, 0, 0.16)); set(m.neck, A(-s * 0.10, 0, 0))
	elseif kind == "listen" then
		-- 대화 듣기: 고개를 기울이고 자세를 낮춘다.
		local s = math.sin(t * 0.75)
		set(m.neck, A(0.05, s * 0.30, s * 0.07))
		set(m.waist, A(0, s * 0.08, 0))
		set(m.leftArm, A(-0.25, 0, 0.2)); set(m.rightArm, A(-0.25, 0, -0.2))

	-- [직업 생태계] 농업·어업·수공업·상업·항만·경비·학문·사교의 추가 R15 몸짓.
	elseif kind == "sow" then
		local s = math.sin(t * 2.15)
		set(m.waist, A(0.46 + s * 0.10, 0.13, 0))
		set(m.rightArm, A(-0.85 - s * 0.35, 0.15, -0.25)); set(m.rightElbow, A(-0.8, 0, 0))
		set(m.leftArm, A(-0.72, 0, 0.20)); set(m.leftKnee, A(-0.22, 0, 0))
	elseif kind == "weed" then
		local s = (math.sin(t * 1.75) + 1) * 0.5
		set(m.root, CFrame.new(0, -0.33, 0)); set(m.waist, A(0.48 + s * 0.17, 0, 0))
		set(m.leftKnee, A(-0.73, 0, 0)); set(m.rightKnee, A(-0.58, 0, 0))
		set(m.rightArm, A(-0.6 - s * 0.48, 0, -0.24)); set(m.leftArm, A(-0.72, 0, 0.24))
	elseif kind == "net" then
		local s = math.sin(t * 1.6)
		set(m.waist, A(0.16 + s * 0.12, 0, 0))
		set(m.leftArm, A(-1.30 + s * 0.42, 0, 0.42)); set(m.rightArm, A(-1.30 + s * 0.42, 0, -0.42))
		set(m.leftElbow, A(-0.68, 0, 0)); set(m.rightElbow, A(-0.68, 0, 0))
	elseif kind == "reel" then
		local s = math.sin(t * 3.0)
		set(m.rightArm, A(-1.02 + s * 0.15, 0, -0.19)); set(m.rightElbow, A(-1.02 - s * 0.24, 0, 0))
		set(m.leftArm, A(-0.88, 0, 0.25)); set(m.neck, A(0.17, s * 0.09, 0))
	elseif kind == "saw" then
		local s = math.sin(t * 3.1)
		set(m.waist, A(0.24 + s * 0.09, 0, 0))
		set(m.rightArm, A(-1.15 + s * 0.38, 0, -0.16))
		set(m.rightElbow, A(-0.68 - s * 0.18, 0, 0)); set(m.leftArm, A(-0.85, 0, 0.22))
	elseif kind == "plane" then
		local s = math.sin(t * 2.3)
		set(m.waist, A(0.28 + s * 0.10, 0, 0))
		set(m.leftArm, A(-1.03 + s * 0.27, 0, 0.19)); set(m.rightArm, A(-1.03 + s * 0.27, 0, -0.19))
		set(m.leftElbow, A(-0.85, 0, 0)); set(m.rightElbow, A(-0.85, 0, 0))
	elseif kind == "carve" then
		local s = math.sin(t * 3.8)
		set(m.neck, A(0.24, 0, 0)); set(m.waist, A(0.21, 0, 0))
		set(m.leftArm, A(-1.06, 0, 0.26)); set(m.rightArm, A(-1.12 + s * 0.12, 0, -0.20))
		set(m.rightElbow, A(-1.22 + s * 0.13, 0, 0))
	elseif kind == "bargain" then
		local s = math.sin(t * 1.65)
		set(m.rightArm, A(-0.85 - math.max(0, s) * 0.62, 0, -0.32))
		set(m.leftArm, A(-0.62 - math.max(0, -s) * 0.58, 0, 0.30))
		set(m.neck, A(0.03, s * 0.16, 0))
	elseif kind == "pack" then
		local s = math.sin(t * 2.4)
		set(m.waist, A(0.22, 0, 0)); set(m.neck, A(0.16, 0, 0))
		set(m.leftArm, A(-1.12, 0, 0.15 + s * 0.12)); set(m.rightArm, A(-1.12, 0, -0.15 - s * 0.12))
		set(m.leftElbow, A(-1.0, 0, 0)); set(m.rightElbow, A(-1.0, 0, 0))
	elseif kind == "chart" then
		local s = math.sin(t * 1.2)
		set(m.leftArm, A(-1.2, 0, 0.35)); set(m.rightArm, A(-1.15, 0, -0.30))
		set(m.leftElbow, A(-1.05, 0, 0)); set(m.rightElbow, A(-0.95 + s * 0.18, 0, 0))
		set(m.neck, A(0.15, s * 0.16, 0))
	elseif kind == "knot" then
		local s = math.sin(t * 3.3)
		set(m.leftArm, A(-1.1, 0, 0.18 + s * 0.08)); set(m.rightArm, A(-1.1, 0, -0.18 - s * 0.08))
		set(m.leftElbow, A(-1.10 + s * 0.2, 0, 0)); set(m.rightElbow, A(-1.10 - s * 0.2, 0, 0))
		set(m.neck, A(0.22, 0, 0))
	elseif kind == "scrub" then
		local s = math.sin(t * 3)
		set(m.waist, A(0.33, 0.12 * s, 0)); set(m.root, CFrame.new(0, -0.08, 0))
		set(m.rightArm, A(-0.97 + s * 0.25, 0, -0.18)); set(m.leftArm, A(-0.85, 0, 0.2))
	elseif kind == "patrol" then
		local s = math.sin(t * 0.85)
		set(m.rightArm, A(-0.25, 0, -0.10)); set(m.leftArm, A(-0.25, 0, 0.10))
		set(m.waist, A(0, s * 0.11, 0)); set(m.neck, A(0, -s * 0.36, 0))
	elseif kind == "scan" then
		local s = math.sin(t * 1.15)
		set(m.rightArm, A(-1.55, 0, -0.28)); set(m.rightElbow, A(-1.10, 0, 0))
		set(m.leftArm, A(-0.25, 0, 0.14)); set(m.neck, A(-0.10, s * 0.48, 0))
	elseif kind == "seal" then
		local s = math.max(0, math.sin(t * 2))
		set(m.waist, A(0.25, 0, 0)); set(m.leftArm, A(-0.95, 0, 0.2))
		set(m.rightArm, A(-0.8 - s * 0.65, 0, -0.14)); set(m.rightElbow, A(-0.9, 0, 0))
	elseif kind == "guide" then
		local s = math.sin(t * 1.1)
		set(m.rightArm, A(-1.0 - s * 0.32, 0, -0.60)); set(m.leftArm, A(-0.55, 0, 0.22))
		set(m.neck, A(0.03, s * 0.26, 0)); set(m.waist, A(0, s * 0.08, 0))
	elseif kind == "teach" then
		local s = math.sin(t * 1.8)
		set(m.leftArm, A(-0.95, 0, 0.23)); set(m.rightArm, A(-1.35 - s * 0.38, 0, -0.28))
		set(m.neck, A(0.05, s * 0.18, 0)); set(m.waist, A(0.05, 0, 0))
	elseif kind == "bless" then
		local s = (math.sin(t * 1.05) + 1) * 0.5
		set(m.leftArm, A(-1.4 - s * 0.25, 0, 0.30)); set(m.rightArm, A(-1.4 - s * 0.25, 0, -0.30))
		set(m.neck, A(0.14, 0, 0)); set(m.waist, A(0.12, 0, 0))
	elseif kind == "cheer" then
		local s = math.sin(t * 2.5)
		set(m.leftArm, A(-1.8 - s * 0.3, 0, 0.37)); set(m.rightArm, A(-1.8 + s * 0.3, 0, -0.37))
		set(m.waist, A(0, s * 0.12, 0)); set(m.root, CFrame.new(0, math.abs(s) * 0.06, 0))
	elseif kind == "gossip" then
		local s = math.sin(t * 1.4)
		set(m.rightArm, A(-0.92, 0, -0.16)); set(m.rightElbow, A(-1.12, 0, 0))
		set(m.leftArm, A(-0.3 + s * 0.18, 0, 0.18)); set(m.neck, A(0.07, s * 0.23, 0))
	elseif kind == "yawn" then
		local s = math.max(0, math.sin(t * 0.82))
		set(m.rightArm, A(-0.3 - s * 1.28, 0, -0.22)); set(m.rightElbow, A(-0.6 - s * 0.4, 0, 0))
		set(m.neck, A(-s * 0.15, 0, 0)); set(m.waist, A(-s * 0.10, 0, 0))
	elseif kind == "warm" then
		local s = math.sin(t * 2)
		set(m.leftArm, A(-0.63, 0, -0.32)); set(m.rightArm, A(-0.63, 0, 0.32))
		set(m.leftElbow, A(-1.35 + s * 0.12, 0, 0)); set(m.rightElbow, A(-1.35 - s * 0.12, 0, 0))
		set(m.waist, A(0.08, s * 0.07, 0))
	elseif kind == "clap" then
		local s = math.sin(t * 3.7)
		set(m.leftArm, A(-1.24, 0, 0.26 + s * 0.16)); set(m.rightArm, A(-1.24, 0, -0.26 - s * 0.16))
		set(m.leftElbow, A(-1.12, 0, 0)); set(m.rightElbow, A(-1.12, 0, 0))
	elseif kind == "drill" then
		local s = math.sin(t * 1.8)
		set(m.rightArm, A(-1.05 - s * 0.45, 0, -0.2)); set(m.leftArm, A(-0.30, 0, 0.12))
		set(m.waist, A(0.05, s * 0.12, 0)); set(m.leftKnee, A(-math.max(0, s) * 0.18, 0, 0))
	elseif kind == "unload" then
		local s = (math.sin(t * 1.45) + 1) * 0.5
		set(m.waist, A(0.55 - s * 0.43, 0, 0)); set(m.root, CFrame.new(0, -0.16 + s * 0.14, 0))
		set(m.leftArm, A(-0.42 - s * 0.78, 0, 0.18)); set(m.rightArm, A(-0.42 - s * 0.78, 0, -0.18))
		set(m.leftKnee, A(-0.4 + s * 0.28, 0, 0)); set(m.rightKnee, A(-0.4 + s * 0.28, 0, 0))
	-- [직업별 28종 행동] R15 관절 중심. 경제·물리·저장은 변경하지 않는다.
	elseif kind == "plant" then
		local beat = math.sin(t * 1.9)
		set(m.leftArm, A(0.92 + beat * 0.18, 0, 0.22))
		set(m.rightArm, A(1.05 + beat * -0.24, 0, -0.22))
		set(m.rightElbow, A(-0.55 + beat * 0.12, 0, 0))
		set(m.waist, A(0.58 + beat * 0.06, beat * 0.08, 0))
		set(m.neck, A(0.2, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.5, 0, 0))
	elseif kind == "water" then
		local beat = math.sin(t * 1.7)
		set(m.leftArm, A(0.94 + beat * 0.05, 0, 0.22))
		set(m.rightArm, A(1.28 + beat * 0.28, 0, -0.22))
		set(m.rightElbow, A(-0.8 + beat * 0.12, 0, 0))
		set(m.waist, A(0.2 + beat * 0.06, beat * 0.12, 0))
		set(m.neck, A(0.12, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.12, 0, 0))
	elseif kind == "sort_crop" then
		local beat = math.sin(t * 2.5)
		set(m.leftArm, A(0.9 + beat * -0.27, 0, 0.22))
		set(m.rightArm, A(0.95 + beat * 0.27, 0, -0.22))
		set(m.rightElbow, A(-0.65 + beat * 0.12, 0, 0))
		set(m.waist, A(0.35 + beat * 0.06, beat * 0.13, 0))
		set(m.neck, A(0.22, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.12, 0, 0))
	elseif kind == "mend_net" then
		local beat = math.sin(t * 3)
		set(m.leftArm, A(0.98 + beat * 0.12, 0, 0.22))
		set(m.rightArm, A(1.1 + beat * 0.15, 0, -0.22))
		set(m.rightElbow, A(-1.1 + beat * 0.12, 0, 0))
		set(m.waist, A(0.28 + beat * 0.06, beat * 0.06, 0))
		set(m.neck, A(0.25, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.16, 0, 0))
	elseif kind == "haul_rope" then
		local beat = math.sin(t * 1.7)
		set(m.leftArm, A(1.15 + beat * -0.55, 0, 0.22))
		set(m.rightArm, A(1.15 + beat * -0.55, 0, -0.22))
		set(m.rightElbow, A(-1.15 + beat * 0.12, 0, 0))
		set(m.waist, A(-0.2 + beat * 0.06, beat * 0.05, 0))
		set(m.neck, A(-0.15, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.24, 0, 0))
	elseif kind == "scrub_deck" then
		local beat = math.sin(t * 3.4)
		set(m.leftArm, A(1 + beat * 0.14, 0, 0.22))
		set(m.rightArm, A(1 + beat * -0.14, 0, -0.22))
		set(m.rightElbow, A(-0.7 + beat * 0.12, 0, 0))
		set(m.waist, A(0.42 + beat * 0.06, beat * 0.2, 0))
		set(m.neck, A(0.18, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.21, 0, 0))
	elseif kind == "check_compass" then
		local beat = math.sin(t * 0.65)
		set(m.leftArm, A(1.19 + beat * 0, 0, 0.22))
		set(m.rightArm, A(0.78 + beat * 0.06, 0, -0.22))
		set(m.rightElbow, A(-1.1 + beat * 0.12, 0, 0))
		set(m.waist, A(0.04 + beat * 0.06, beat * 0.06, 0))
		set(m.neck, A(0.25, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "sharpen" then
		local beat = math.sin(t * 4.1)
		set(m.leftArm, A(0.82 + beat * 0.02, 0, 0.22))
		set(m.rightArm, A(1.05 + beat * 0.23, 0, -0.22))
		set(m.rightElbow, A(-1.05 + beat * 0.12, 0, 0))
		set(m.waist, A(0.25 + beat * 0.06, beat * 0.08, 0))
		set(m.neck, A(0.2, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.08, 0, 0))
	elseif kind == "plane_wood" then
		local beat = math.sin(t * 2.5)
		set(m.leftArm, A(1.1 + beat * 0.3, 0, 0.22))
		set(m.rightArm, A(1.1 + beat * 0.3, 0, -0.22))
		set(m.rightElbow, A(-0.65 + beat * 0.12, 0, 0))
		set(m.waist, A(0.33 + beat * 0.06, beat * 0.03, 0))
		set(m.neck, A(0.12, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.17, 0, 0))
	elseif kind == "measure" then
		local beat = math.sin(t * 1.8)
		set(m.leftArm, A(1.1 + beat * 0.04, 0, 0.22))
		set(m.rightArm, A(1.1 + beat * -0.04, 0, -0.22))
		set(m.rightElbow, A(-0.5 + beat * 0.12, 0, 0))
		set(m.waist, A(0.08 + beat * 0.06, beat * 0.04, 0))
		set(m.neck, A(0.2, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "serve" then
		local beat = math.sin(t * 2.1)
		set(m.leftArm, A(0.94 + beat * 0, 0, 0.22))
		set(m.rightArm, A(0.9 + beat * 0.38, 0, -0.22))
		set(m.rightElbow, A(-0.81 + beat * 0.12, 0, 0))
		set(m.waist, A(0.14 + beat * 0.06, beat * 0.08, 0))
		set(m.neck, A(0.08, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "taste" then
		-- 한 입 가져가기 → 잠깐 머물기 → 손 내리기 → 씹는 시간.
		local phase = (t % 4.2) / 4.2
		local x = if phase < 0.24 then phase / 0.24 elseif phase < 0.42 then 1 elseif phase < 0.66 then (0.66 - phase) / 0.24 else 0
		local beat = 2 * x * x * (3 - 2 * x) - 1
		set(m.leftArm, A(0.65 + beat * 0.05, 0, 0.22))
		set(m.rightArm, A(1.35 + beat * 0.5, 0, -0.22))
		set(m.rightElbow, A(-1.25 + beat * 0.12, 0, 0))
		set(m.waist, A(0.04 + beat * 0.06, beat * 0.02, 0))
		set(m.neck, A(-0.08, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "ledger" then
		local beat = math.sin(t * 4)
		set(m.leftArm, A(1.13 + beat * 0.04, 0, 0.22))
		set(m.rightArm, A(1.08 + beat * 0.12, 0, -0.22))
		set(m.rightElbow, A(-0.9 + beat * 0.12, 0, 0))
		set(m.waist, A(0.1 + beat * 0.06, beat * 0.02, 0))
		set(m.neck, A(0.25, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "scan_horizon" then
		local beat = math.sin(t * 0.58)
		set(m.leftArm, A(0.3 + beat * 0.02, 0, 0.22))
		set(m.rightArm, A(1.2 + beat * 0.04, 0, -0.22))
		set(m.rightElbow, A(-1.48 + beat * 0.12, 0, 0))
		set(m.waist, A(0 + beat * 0.06, beat * 0.12, 0))
		set(m.neck, A(-0.08, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "lock_gate" then
		local beat = math.sin(t * 2.4)
		set(m.leftArm, A(0.65 + beat * 0.02, 0, 0.22))
		set(m.rightArm, A(1.25 + beat * 0.22, 0, -0.22))
		set(m.rightElbow, A(-0.85 + beat * 0.12, 0, 0))
		set(m.waist, A(0.14 + beat * 0.06, beat * -0.11, 0))
		set(m.neck, A(0.12, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "roll_call" then
		local beat = math.sin(t * 1.5)
		set(m.leftArm, A(1 + beat * 0.04, 0, 0.22))
		set(m.rightArm, A(0.83 + beat * 0.62, 0, -0.22))
		set(m.rightElbow, A(-1.17 + beat * 0.12, 0, 0))
		set(m.waist, A(0.03 + beat * 0.06, beat * 0.08, 0))
		set(m.neck, A(0.1, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "stack" then
		local beat = math.sin(t * 1.6)
		set(m.leftArm, A(0.72 + beat * 0.58, 0, 0.22))
		set(m.rightArm, A(0.72 + beat * 0.58, 0, -0.22))
		set(m.rightElbow, A(-0.75 + beat * 0.12, 0, 0))
		set(m.waist, A(0.58 + beat * 0.06, beat * -0.04, 0))
		set(m.neck, A(0.13, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.35, 0, 0))
	elseif kind == "push_cart" then
		local beat = math.sin(t * 1.6)
		-- [양손 수레] 동일한 팔꿈치 하중으로 손잡이를 받치는 자세를 유지한다.
		local cartElbow = -0.85 + beat * 0.035
		set(m.leftArm, A(1.08, 0, 0.22))
		set(m.rightArm, A(1.08, 0, -0.22))
		set(m.leftElbow, A(cartElbow, 0, 0)); set(m.rightElbow, A(cartElbow, 0, 0))
		set(m.waist, A(0.24 + beat * 0.06, beat * 0.06, 0))
		set(m.neck, A(0.1, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.13, 0, 0))
	elseif kind == "feed" then
		local beat = math.sin(t * 1.6)
		set(m.leftArm, A(0.68 + beat * 0.02, 0, 0.22))
		set(m.rightArm, A(1.12 + beat * 0.44, 0, -0.22))
		set(m.rightElbow, A(-0.6 + beat * 0.12, 0, 0))
		set(m.waist, A(0.25 + beat * 0.06, beat * 0.04, 0))
		set(m.neck, A(0.1, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.1, 0, 0))
	elseif kind == "repair" then
		local beat = math.sin(t * 2.7)
		set(m.leftArm, A(1.04 + beat * 0.03, 0, 0.22))
		set(m.rightArm, A(1.28 + beat * 0.38, 0, -0.22))
		set(m.rightElbow, A(-0.75 + beat * 0.12, 0, 0))
		set(m.waist, A(0.3 + beat * 0.06, beat * 0.16, 0))
		set(m.neck, A(0.13, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(-0.2, 0, 0))
	elseif kind == "watch" then
		local beat = math.sin(t * 0.42)
		set(m.leftArm, A(0.3 + beat * 0, 0, 0.22))
		set(m.rightArm, A(0.7 + beat * 0.04, 0, -0.22))
		set(m.rightElbow, A(-0.3 + beat * 0.12, 0, 0))
		set(m.waist, A(0 + beat * 0.06, beat * -0.12, 0))
		set(m.neck, A(-0.05, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "wipe_brow" then
		local beat = math.sin(t * 1.1)
		set(m.leftArm, A(0.3 + beat * 0.04, 0, 0.22))
		set(m.rightArm, A(1.3 + beat * 0.46, 0, -0.22))
		set(m.rightElbow, A(-1.25 + beat * 0.12, 0, 0))
		set(m.waist, A(0.03 + beat * 0.06, beat * 0.04, 0))
		set(m.neck, A(0.04, math.sin(t * 0.65) * 0.11, 0))
		set(m.leftKnee, A(0, 0, 0))
	elseif kind == "bell" then
		local s = math.max(0, math.sin(t * 1.2))
		set(m.rightArm, A(-2.2 + s * 0.6, 0, -0.1)); set(m.leftArm, A(-2.2 + s * 0.6, 0, 0.1))
	end
	-- 노인은 어떤 일을 해도 등이 조금 굽는다
	if elder and m.waist and kind ~= "sit" then
		m.waist.Transform = m.waist.Transform * A(0.2, 0, 0)
	end
	end -- [직업 동작] 걷는 동안은 기존 보행 관절을 보존한다.
	-- [전신 보간] 몸통의 호흡·하체 체중 이동·직업 동작을 실제 관절의 현재 자세로 연결한다.
	-- [이동-발걸음 동기화] 이동 중에는 초 단위 흔들림을 더하지 않고 거리 기반 체중 이동만 사용한다.
	if not moving and m.root and kind ~= "sit" and kind ~= "fish" then
		m.root.Transform = m.root.Transform * CFrame.new(0, math.sin(t * 1.9) * 0.05, 0) * CFrame.Angles(0, math.sin(t * 0.7) * 0.05, math.sin(t * 0.8) * 0.035)
		touched[m.root] = true
	end
	if m.neck and kind ~= "look" and kind ~= "stoop" and kind ~= "carry" then
		m.neck.Transform = m.neck.Transform * CFrame.Angles(math.sin(t * 0.6) * 0.06, math.sin(t * 0.45) * 0.22, 0)
		touched[m.neck] = true
	end
	-- 온몸 거들기: 팔만 움직이지 않고 무릎·허리·체중도 일에 맞춰 같이 움직인다(더해서 곱한다)
	local function add(motor, cf)
		if moving and (motor == m.leftLeg or motor == m.rightLeg or motor == m.leftKnee
			or motor == m.rightKnee or motor == m.leftAnkle or motor == m.rightAnkle or motor == m.root) then return end
		if motor then
			motor.Transform = motor.Transform * cf
			touched[motor] = true
		end
	end
	local A = CFrame.Angles
	local standing = not moving and kind ~= "sit" and kind ~= "fish" and kind ~= "carry" and kind ~= "look" and kind ~= "stoop"
	if kind == "hammer" then
		local beat = (t * 0.94) % 1
		local s = if beat < 0.55 then math.sin(beat / 0.55 * math.pi * 0.5)
			elseif beat < 0.72 then math.max(0, 1 - (beat - 0.55) / 0.17) else 0
		add(m.root, CFrame.new(0, -0.14 * s, 0)); add(m.leftKnee, A(-0.3 * s, 0, 0)); add(m.rightKnee, A(-0.3 * s, 0, 0))
		add(m.waist, A(0, math.sin(t * 2.5) * 0.1, 0)); add(m.leftLeg, A(0.15 * s, 0, 0)); add(m.rightLeg, A(0.15 * s, 0, 0))
	elseif kind == "hoe" then
		local s = (math.sin(t * 2.2) + 1) / 2
		add(m.root, CFrame.new(0, -0.1 * s, -0.12 * s)); add(m.leftKnee, A(-0.3 * s, 0, 0)); add(m.rightKnee, A(-0.3 * s, 0, 0))
		add(m.waist, A(0, math.sin(t * 1.1) * 0.12, 0)); add(m.leftLeg, A(0.2 * s, 0, 0)); add(m.rightLeg, A(-0.1 * s, 0, 0))
	elseif kind == "sweep" then
		local s = math.sin(t * 3)
		add(m.waist, A(0, 0.22 * s, 0)); add(m.root, CFrame.new(0.07 * s, 0, 0)); add(m.leftLeg, A(0.1 * s, 0, 0)); add(m.rightLeg, A(-0.1 * s, 0, 0))
	elseif kind == "stir" then
		add(m.waist, A(0, math.sin(t * 3) * 0.14, math.cos(t * 3) * 0.04))
	elseif kind == "lift" or kind == "bell" then
		add(m.waist, A(0, math.sin(t * 0.9) * 0.06, 0))
	end
	-- [직업 작업의 마무리 디테일] 기존 R15 관절만 움직이고 보행 관절의 접지 주기는 유지한다.
	-- 팔, 허리, 시선, 무릎이 함께 움직여 도구를 든 주민의 동작이 고립되지 않는다.
	local profession = model:GetAttribute("AppearanceProfession")
	local busy = kind == "hammer" or kind == "forge" or kind == "saw" or kind == "plane"
		or kind == "knead" or kind == "sew" or kind == "haul_rope" or kind == "unload"
		or kind == "weigh" or kind == "pack" or kind == "mend_net" or kind == "harvest"
		or kind == "water" or kind == "sort_crop" or kind == "seal" or kind == "write"
	if not moving and busy then
		local tempo = if profession == "smith" or profession == "carpenter" or profession == "shipwright" then 2.5
			elseif profession == "tailor" or profession == "clerk" or profession == "royal_scribe" then 1.65
			elseif profession == "fisher" or profession == "docker" then 1.9 else 2.05
		local persona = math.clamp(tonumber(model:GetAttribute("MotionPersonality")) or 1, 1, 3)
		local beat = math.sin(t * tempo * (0.92 + persona * 0.04) + persona * 0.8)
		-- 손은 직업의 원래 주기를 유지하고 체중 이동만 개인별 강도로 표현한다.
		local settle = math.max(0, beat) * (0.82 + persona * 0.06)
		add(m.root, CFrame.new(0, -0.025 * settle, 0.015 * beat))
		add(m.waist, A(0.035 * settle, 0.035 * beat, 0))
		add(m.neck, A(-0.035 * settle, 0.045 * beat, 0))
		add(m.leftKnee, A(-0.05 * settle, 0, 0))
		add(m.rightKnee, A(-0.07 * (1 - settle), 0, 0))
		if profession == "tailor" or profession == "royal_scribe" or profession == "clerk" then
			add(m.leftElbow, A(-0.12 * settle, 0, 0))
			add(m.rightElbow, A(-0.16 * settle, 0, 0))
		elseif profession == "smith" or profession == "carpenter" or profession == "shipwright" then
			add(m.rightElbow, A(-0.18 * settle, 0, 0))
			add(m.leftArm, A(0, 0, 0.055 * beat))
		end
	elseif not moving and (kind == "talk" or kind == "listen" or kind == "gossip"
		or kind == "offer" or kind == "receive" or kind == "bargain") then
		-- [대화] 숨쉬기·끄덕이기·미세 회전을 기존 제스처에 얹는다.
		local breath = math.sin(t * 1.15 + (model:GetAttribute("MotionPersonality") or 1))
		add(m.waist, A(0, 0.025 * breath, 0))
		add(m.neck, A(-0.018 * breath, 0.035 * breath, 0))
	elseif not moving and (kind == "patrol" or kind == "scan" or kind == "watch"
		or kind == "scan_horizon" or kind == "guard") then
		-- [초병] 머리 탐색과 몸통의 느린 관성 차이.
		local scan = math.sin(t * 0.60 + (model:GetAttribute("MotionPersonality") or 1))
		add(m.neck, A(-0.025, scan * 0.10, 0))
		add(m.waist, A(0, scan * 0.035, 0))
	end
	if standing then
		-- 체중을 이쪽저쪽 발로 옮기며 선다
		local w = math.sin(t * 0.8 + 1.3)
		add(m.leftLeg, A(w * 0.05, 0, -w * 0.03)); add(m.rightLeg, A(-w * 0.05, 0, -w * 0.03))
		add(m.root, CFrame.new(w * 0.05, 0, 0))
		add(m.waist, A(0, 0, -w * 0.025))
	end
	-- 손목은 도구를 쥔 자세, 힘을 쓰는 순간, 대화 제스처에 따라 팔꿈치보다 늦게 반응한다.
	local handBeat = math.sin(t * 2.1 - 0.45)
	if kind == "carry" or kind == "push_cart" then
		set(m.leftWrist, A(0.08, 0, -0.04)); set(m.rightWrist, A(0.08, 0, 0.04))
	elseif kind == "stir" then
		-- 받침 손은 고정하고 실제 젓는 손만 같은 동작 주기로 회전한다.
		set(m.leftWrist, A(0.04, 0, -0.035))
		set(m.rightWrist, A(math.sin(t * 3 - 0.35) * 0.10, math.cos(t * 3) * 0.06, 0.035))
	elseif kind == "read" or kind == "chart" or kind == "write" then
		local page = if kind == "read" then math.max(0, math.sin(t * 1.15))
			elseif kind == "chart" then math.sin(t * 1.2) else math.sin(t * 6)
		set(m.leftWrist, A(0.04, 0, -0.035))
		set(m.rightWrist, A(page * 0.07, page * 0.035, 0.035))
	elseif kind == "hammer" or kind == "hoe" or kind == "saw" or kind == "forge" then
		set(m.leftWrist, A(0.035 * handBeat, 0, -0.035))
		set(m.rightWrist, A(0.13 * handBeat, 0.045 * handBeat, 0.035))
	elseif kind == "pack" or kind == "unload" or kind == "lift" or kind == "stack" then
		set(m.leftWrist, A(0.08 * handBeat, 0, -0.04)); set(m.rightWrist, A(0.08 * handBeat, 0, 0.04))
	elseif kind == "talk" or kind == "offer" or kind == "wave" or kind == "bargain" then
		if not moving or touched[m.rightArm] then set(m.rightWrist, A(0.12 * handBeat, 0.06 * handBeat, 0.05)) end
	elseif not moving and busy then
		set(m.leftWrist, A(0.045 * handBeat, 0, -0.025)); set(m.rightWrist, A(-0.075 * handBeat, 0, 0.025))
	end
	-- [관절별 감쇠] 큰 각도 변화는 회전 속도를 제한하고, 작은 변위는 프레임 독립 지수보간한다.
	-- 시선은 천천히, 팔과 무릎은 빠르게 반응하며 보행 중 발목·무릎은 원래 접지 주기를 보존한다.
	for _, joint in m do
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			local prev = st.prev[joint]
			local target = joint.Transform
			local gaitJoint = moving and (joint == m.leftLeg or joint == m.rightLeg
				or joint == m.leftKnee or joint == m.rightKnee
				or joint == m.leftAnkle or joint == m.rightAnkle)
			if prev and not gaitJoint and (not moving or touched[joint]) then
				local head = joint == m.neck
				local body = joint == m.waist or joint == m.root
				local rate = if head then 17 elseif body then 15
					elseif joint == m.leftWrist or joint == m.rightWrist then 28
					elseif joint == m.leftElbow or joint == m.rightElbow then 25
					elseif joint == m.leftArm or joint == m.rightArm then 22 else 15
				local maxTurnPerSecond = if head then 4.5 elseif body then 5.5 else 9
				local alpha = 1 - math.exp(-rate * dt)
				local _, angle = (prev:ToObjectSpace(target)):ToAxisAngle()
				if math.abs(angle) > 0.0001 then
					alpha = math.min(alpha, maxTurnPerSecond * dt / math.abs(angle))
				end
				target = prev:Lerp(target, alpha)
				joint.Transform = target
			end
			st.prev[joint] = target
		end
	end
end

-- 전투용 모션: 걷기(무릎·팔꿈치·몸 흔들림), 숨쉬기, 공격 휘두르기, 맞아서 휘청임
-- st = { phase, moving, t, attack = 0..1 (휘두르는 진행도, 0이면 안 함), hurt = 0..1 }
function Pose.animateR15(model, st)
	local m = rigMotors[model]
	if not m then
		return
	end
	local moving = st.moving
	local sw = if moving then math.sin(st.phase) else 0
	local atk = st.attack or 0
	local hurt = st.hurt or 0
	local swing = if atk > 0 then math.sin(math.min(atk, 1) * math.pi) else 0
	local breathe = math.sin((st.t or 0) * 2.2) * 0.025
	local bob = if moving then math.abs(math.cos(st.phase)) * 0.24 else 0
	if m.root then
		m.root.Transform = CFrame.new(0, bob, 0) * CFrame.Angles(if moving then -0.1 else 0, if moving then sw * 0.07 else 0, 0)
	end
	if m.waist then
		m.waist.Transform = CFrame.Angles(breathe + swing * 0.35 - hurt * 0.4, -swing * 0.5 + (if moving then -sw * 0.12 else 0), 0)
	end
	if m.neck then
		m.neck.Transform = CFrame.Angles(hurt * 0.3 - swing * 0.1, 0, 0)
	end
	local armA = -sw * 0.85
	if m.leftArm then
		m.leftArm.Transform = CFrame.Angles(armA - hurt * 0.5, 0, 0.08 + hurt * 0.2)
	end
	if m.rightArm then
		local raise = -swing * 2.4
		m.rightArm.Transform = CFrame.Angles(-armA + raise - hurt * 0.5, 0, -0.08 - hurt * 0.2)
	end
	if m.leftElbow then
		m.leftElbow.Transform = CFrame.Angles(-(if moving then math.max(0, -sw) * 0.5 else 0.12) - hurt * 0.3, 0, 0)
	end
	if m.rightElbow then
		m.rightElbow.Transform = CFrame.Angles(-(if moving then math.max(0, sw) * 0.5 else 0.12) - swing * 0.7, 0, 0)
	end
	if m.leftLeg then
		m.leftLeg.Transform = CFrame.Angles(sw * 0.9, 0, 0)
	end
	if m.rightLeg then
		m.rightLeg.Transform = CFrame.Angles(-sw * 0.9, 0, 0)
	end
	if m.leftKnee then
		m.leftKnee.Transform = CFrame.Angles(if moving then -math.max(0, -sw) * 0.9 else 0, 0, 0)
	end
	if m.rightKnee then
		m.rightKnee.Transform = CFrame.Angles(if moving then -math.max(0, sw) * 0.9 else 0, 0, 0)
	end
end

-- [로블록스 전용 R15 모션 제작기] 기존 NPC 관절을 사용해 직업/스킬별 액션을 실시간 합성한다.
-- 게임의 공격 판정·스킬 수치·저장 구조는 변경하지 않는다.
-- state: idle, walk, run, attack, shoot, reload, guard, hurt, cheer, talk
-- progress: 동작 진행률(0~1), t: 누적 시간(초)
function Pose.makeR15Action(model, state, progress, t, moveEffort, gazeLead, nativeOnly, allowNative)
	local m = rigMotors[model]
	if not m then return false end
	if UserInputService.TouchEnabled and model:GetAttribute("NpcAssetProfile") then
		Pose.applyRegisteredMobOutfit(model, true)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then return false end
	-- 잘못된 동작 요청이 들어와도 기존 관절 자세를 지우지 않는다.
	if state ~= "idle" and state ~= "walk" and state ~= "run" and state ~= "attack"
		and state ~= "shoot" and state ~= "reload" and state ~= "guard"
		and state ~= "hurt" and state ~= "cheer" and state ~= "talk" then
		return false
	end
	articulate(model, state, t)
	local p = math.clamp(tonumber(progress) or 0, 0, 1)
	local time = tonumber(t) or 0
	local motionStyle = model:GetAttribute("MotionStyle") or "civilian"
	local personality = model:GetAttribute("MotionPersonality") or 1
	-- t는 걸음거리/동작 위상일 수도 있으므로 실제 경과시간으로 보간한다.
	local blendTime = os.clock()
	local blend = r15ActionBlends[model]
	if not blend then
		blend = { state = state, applied = {}, previous = {} }
		r15ActionBlends[model] = blend
	end
	-- [공식 Animator] 주인공과 같은 애니메이션 자산을 직접 재생한다. 작업·전투 전용 동작은 기존 처리로 복귀한다.
	local id = model:GetAttribute("NpcCaptainAnimation_" .. state)
	if allowNative ~= false and type(id) == "string" and id ~= "" and model:IsDescendantOf(workspace) then
		blend.nativeTracks = blend.nativeTracks or {}
		local track = blend.nativeTracks[id]
		if track == nil then
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if not animator then animator = Instance.new("Animator"); animator.Parent = humanoid end
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			animation.Parent = animator
			local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
			if not ok then animation:Destroy() end
			track = if ok then loaded else false
			blend.nativeTracks[id] = track
			if track then
				track.Looped = true
				track.Priority = if state == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			end
		end
		if track then
			if blend.nativeTrack ~= track or not track.IsPlaying then
				if blend.nativeTrack and blend.nativeTrack ~= track then blend.nativeTrack:Stop(0.12) end
				blend.nativeTrack = track
				blend.nativeSpeed = nil
				-- [자연스러움] 같은 클립을 쓰는 주민들이 동시에 똑같이 움직이지 않게 시작 위상과 속도를 개체별로 흩뜨린다.
				track:Play(if state == "idle" then 0.35 else 0.18)
				if track.Length > 0 then
					track.TimePosition = (blend.phaseSeed or 0) * track.Length
				end
				model:SetAttribute("NpcCaptainPlayingAnimation", id)
			end
			if not blend.phaseSeed then
				local rng = Random.new((#model.Name * 7919 + math.floor((model:GetPivot().Position.X + model:GetPivot().Position.Z) * 13)) % 2147483647)
				blend.phaseSeed, blend.speedJitter = rng:NextNumber(), rng:NextNumber(0.92, 1.08)
			end
			local speed = (if state == "idle" then 1 else math.clamp(tonumber(moveEffort) or 1, 0.18, 1.25)) * (blend.speedJitter or 1)
			if blend.nativeSpeed ~= speed then track:AdjustSpeed(speed); blend.nativeSpeed = speed end
			blend.state, blend.lastPoseTime, blend.initialized = state, blendTime, false
			-- 아직 로드되지 않은 공식 클립은 기존 관절 모션으로 표시한다.
			return not nativeOnly or track.Length > 0
		end
	end
	if blend.nativeTrack then
		blend.nativeTrack:Stop(0.12)
		blend.nativeTrack, blend.nativeSpeed = nil, nil
		model:SetAttribute("NpcCaptainPlayingAnimation", nil)
	end
	if nativeOnly then return false end
	-- [주민/동료 실관절 연결] 작업 포즈가 방금 적용됐어도 실제 보이는 관절에서 이어받는다.
	-- 프레임마다 테이블을 새로 만들지 않고 주민별 재사용 캐시에 현재 관절 상태를 기록한다.
	local previousPose = blend.previous
	if not previousPose then
		previousPose = {}
		blend.previous = previousPose
	end
	for _, joint in m do
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			previousPose[joint] = joint.Transform
		end
	end
	if blend.state ~= state or not blend.initialized or (model.Name == "Villager" and blend.lastPoseTime and blendTime - blend.lastPoseTime > 0.3) then
		-- [일·보행 연속성] 이전 액션 캐시가 아닌 현재 실제 관절 자세를 기준으로 전환한다.
		-- 직전 프레임에 작업 모션이 겹쳐도 팔과 발목이 과거 자세로 되튀지 않는다.
		local from = {}
		for _, joint in m do
			if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
				from[joint] = joint.Transform
			end
		end
		blend.from = from
		blend.changedAt = blendTime
		blend.state = state
		blend.initialized = true
	end
	-- [R15 회전 고도화] 이동 방향을 바꾸면 시선·가슴·발이 몸보다 조금 늦게 따라온다.
	local facing = model:GetPivot().LookVector
	local previous = blend.lastFacing
	local rawTurn = if previous then math.atan2(previous:Cross(facing).Y, previous:Dot(facing)) else 0
	local turnDt = math.clamp(blendTime - (blend.lastPoseTime or blendTime), 0, 0.1)
	local turnAlpha = 1 - math.exp(-14 * turnDt)
	blend.turn = (blend.turn or 0) + (math.clamp(rawTurn * 3, -0.42, 0.42) - (blend.turn or 0)) * turnAlpha
	blend.lastPoseTime = blendTime
	blend.lastFacing = facing
	local A = CFrame.Angles
	local wave = math.sin(p * math.pi)
	local function set(joint, cf)
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			-- [전방 제스처] 작업 포즈와 같은 연속 어깨 부호를 사용해 상태 전환의 팔 튐을 방지한다.
			-- 보행의 짧은 후방 팔 스윙은 그대로 보존한다.
			if model.Name == "Villager" and state ~= "walk" and state ~= "run"
				and (joint == m.leftArm or joint == m.rightArm) then
				local pitch, yaw, roll = cf:ToEulerAnglesXYZ()
				if pitch < 0 then cf = CFrame.Angles(-pitch, yaw, roll) end
			elseif joint == m.neck and model:GetAttribute("NpcFaceReversed") then
				cf = (model:GetAttribute("NpcFaceRestCorrection") or CFrame.Angles(0, math.pi, 0)) * cf
			end
			-- [실제 관절 부호] 주행·작업 시 같은 R15 전방을 바라보도록 정렬한다.
			if joint:GetAttribute("NpcPitchSign") == -1 then
				local pitch, yaw, roll = cf:ToEulerAnglesXYZ()
				cf = CFrame.Angles(-pitch, yaw, roll)
			end
			joint.Transform = cf
		end
	end
	-- 모든 관절을 초기화해 이전 동작이 다음 동작에 남지 않도록 한다.
	for _, joint in m do set(joint, CFrame.identity) end
	if state == "idle" then
		-- 숨쉬기 + 체중 이동 + 가끔 두리번: 가만히 서 있어도 살아 있게
		local weight = if motionStyle == "heavy" then 0.65 elseif motionStyle == "nimble" then 1.16 else 0.9
		local lean = if motionStyle == "elder" then 0.13 elseif motionStyle == "scholar" then 0.06 else 0
		local gaze = if motionStyle == "nimble" or motionStyle == "scholar" then 0.17 else 0.09
		set(m.waist, A(lean + math.sin(time * 1.7) * 0.028, math.sin(time * 0.5 + personality) * gaze, 0))
		set(m.root, CFrame.new(math.sin(time * 0.45) * 0.052 * weight, math.sin(time * 1.7) * 0.019, 0) * A(0, 0, math.sin(time * 0.45) * 0.025 * weight))
		set(m.neck, A(math.sin(time * 0.9) * 0.045 - lean * 0.4, math.sin(time * 0.37 + personality) * gaze, 0))
		set(m.leftArm, A(math.sin(time * 1.1) * 0.07, 0, 0.1)); set(m.rightArm, A(-math.sin(time * 1.1) * 0.07, 0, -0.1))
		set(m.leftElbow, A(-0.15, 0, 0)); set(m.rightElbow, A(-0.15, 0, 0))
	elseif state == "walk" or state == "run" then
		-- 걸음 주기: 발 앞으로(무릎 굽힘) → 딛기 → 뒤로 밀기. 반대 팔이 같이 흔들리고 몸이 위아래·좌우로 자연스럽게 흔들린다.
		local run = state == "run"
		local companionMove = model:GetAttribute("CompanionId") ~= nil
		local companionRun = run and companionMove
		-- [실제 이동 연동] 느리게 접근하면 팔·발걸음이 줄고 전속력에서만 크게 뛴다.
		local speedStride = if companionMove then 0.42 + 0.58 * math.clamp(tonumber(moveEffort) or 1, 0.12, 1) else 1
		if not companionMove and moveEffort ~= nil then
			local wanted = math.clamp(tonumber(moveEffort) or 1, 0.12, 1)
			blend.gaitEffort = (blend.gaitEffort or wanted) + (wanted - (blend.gaitEffort or wanted)) * (1 - math.exp(-12 * turnDt))
			speedStride = 0.42 + 0.58 * blend.gaitEffort
		end
		-- [발걸음] 걷기·달리기 모두 이동거리로 받은 위상을 사용한다.
		local w = time
		local s, c = math.sin(w), math.cos(w)
		local stride = if motionStyle == "heavy" then 0.84 elseif motionStyle == "elder" then 0.7 elseif motionStyle == "nimble" then 1.1 else 1
		local amp = (if run then 0.96 else 0.66) * stride * (if companionRun then 1.17 else 1) * speedStride
		local kneeAmp = (if run then 1.22 else 0.84) * stride * (if companionRun then 1.15 else 1) * speedStride
		-- [동료 축발] 관절 각도를 일정하게 왕복시키는 인형식 보행 대신 착지-밀기-들기 위상을 나눈다.
		local pushL, pushR = math.max(0, -s), math.max(0, s)
		-- [주민 지지발] 발 들기(sin)와 다리 전후 이동(-cos)을 분리한다.
		-- 들린 발은 뒤에서 앞으로, 지지발은 앞에서 뒤로만 이동하며 기존 거리 기반 주기를 유지한다.
		local residentWalk = model.Name == "Villager" and not companionMove and not run and moveEffort ~= nil
		local hipSwing = if residentWalk then -c else s
		set(m.leftLeg, A(hipSwing * amp + (if companionRun then -pushL * 0.10 else 0), 0, 0))
		set(m.rightLeg, A(-hipSwing * amp + (if companionRun then -pushR * 0.10 else 0), 0, 0))
		-- 무릎은 다리가 앞으로 나올 때 접힌다 (R15 무릎은 음수 방향이 접힘)
		-- [실제 발 내딛기] 다리가 전방으로 스윙할 때만 무릎이 접히고
		-- 착지·후방 밀기 때는 펴진다. 독립 코사인 위상으로 생기던 역관절을 방지한다.
		local liftL, liftR = math.max(0, s), math.max(0, -s)
		set(m.leftKnee, A(-(0.06 + liftL * kneeAmp * 0.78), 0, 0))
		set(m.rightKnee, A(-(0.06 + liftR * kneeAmp * 0.78), 0, 0))
		-- [주민 발 하중] 기존 거리 기반 위상에서 뒤꿈치 착지와 발끝 밀기를 분리한다.
		-- 전방 스윙 종료/시작에 각각 부드러운 회전 봉우리를 두고 중간 지지에서는 기존 자세를 보존한다.
		-- 실제 위치·충돌 판정·동료 및 전투 캐릭터의 보행은 변경하지 않는다.
		local residentRoll = if model.Name == "Villager" and not companionMove then stride * speedStride * (if run then 0.65 else 1) else 0
		local heelL, toeL = math.max(0, -c)^4, math.max(0, c)^4
		local rollL = (toeL * 0.16 - heelL * 0.10) * residentRoll
		local rollR = (heelL * 0.16 - toeL * 0.10) * residentRoll
		set(m.leftAnkle, A(-s * 0.13 + liftL * 0.19 + (if companionRun then pushL * 0.12 else 0) + rollL, 0, 0))
		set(m.rightAnkle, A(s * 0.13 + liftR * 0.19 + (if companionRun then pushR * 0.12 else 0) + rollR, 0, 0))
		-- 반대 다리와 교차하는 팔. 앞팔은 충분히 나가되 뒤팔은 짧게 흔들어
		-- 뒤로 과하게 꺾이거나 등 뒤에 고정돼 보이지 않게 한다 (R15 전방 = 양의 X 회전).
		-- [팔-다리 역위상] 짧은 후방 스윙 때문에 교차가 사라진 회귀 수정. 팔 전후 비대칭은 유지한다.
		-- [실제 스튜디오 회귀] 노인·중갑병의 짧은 보폭에서도 팔·반대 다리 교차가 식별되도록 조절한다.
		local armForward = (if run then 0.90 else 0.68) * stride * (if companionRun then 1.18 else 1) * speedStride
		local armBack = (if run then 0.49 else 0.42) * stride * (if companionRun then 1.1 else 1) * speedStride
		local leftForward, rightForward = math.max(0, -hipSwing), math.max(0, hipSwing)
		local leftBack, rightBack = math.max(0, hipSwing), math.max(0, -hipSwing)
		set(m.leftArm, A(leftForward * armForward - leftBack * armBack, 0, 0.06))
		set(m.rightArm, A(rightForward * armForward - rightBack * armBack, 0, -0.06))
		-- 팔꿈치는 앞에 나오는 팔만 확실히 접고 뒤팔은 가볍게 구부린다.
		local elbowFront = if run then 0.95 else 0.36
		local elbowBack = if run then 0.38 else 0.15
		set(m.leftElbow, A(-(elbowBack + (elbowFront - elbowBack) * leftForward), 0, 0))
		set(m.rightElbow, A(-(elbowBack + (elbowFront - elbowBack) * rightForward), 0, 0))
		-- 팔꿈치보다 늦게 따라오는 손목과 뒤꿈치-발끝의 하중 전달. 실제 루트 이동은 그대로 둔다.
		local wristLag = math.sin(w - 0.45) * 0.085 * stride * speedStride
		set(m.leftWrist, A(wristLag, 0, -0.025)); set(m.rightWrist, A(-wristLag, 0, 0.025))
		-- [지면 접지] 과도한 수직 바운스를 줄이고 하중 이동은 무릎·발목에 분산한다.
		local bob = (math.cos(2 * w) * 0.5 + 0.5)
			* (if companionMove then 0.022 elseif run then 0.095 else 0.04) * stride * speedStride
		-- 동료는 착지 순간 골반을 높이 띄우지 않는다. 비주얼 요철은 무릎·발목이 담당한다.
		local lean = if motionStyle == "elder" then 0.12 elseif motionStyle == "nimble" then -0.06 else 0
		-- [유기적 질주] 발이 지면을 차는 순간 골반 회전·어깨 반작용·시선 안정화를 각기 다른 위상으로 준다.
		local pelvisShift = if companionRun then s * 0.055 * stride else s * 0.025 * stride * speedStride
		set(m.root, CFrame.new(pelvisShift, bob, 0) * A((if companionRun then -0.20 elseif run then -0.13 else -0.03) + lean,
			s * (if companionRun then 0.12 else 0.08), s * (if companionRun then 0.06 else 0.03)))
		set(m.waist, A((if companionRun then -0.10 elseif run then -0.04 else 0) - lean * 0.4,
			-s * (if companionRun then 0.20 else 0.13), s * (if companionRun then 0.055 else 0)))
		set(m.neck, A(if run then 0.085 else 0, s * (if companionRun then 0.052 else 0.035), -s * (if companionRun then 0.028 else 0)))
		-- [주민 경사지] 기존 보행 자세에만 제한된 지지발 회전과 무릎·골반 보정을 적용한다.
		-- 이동 경로/물리 루트/동료 및 전투 자세는 건드리지 않는다.
		if model.Name == "Villager" and not companionMove and not run and moveEffort ~= nil then
			local normalL = model:GetAttribute("ResidentGroundLeft")
			local normalR = model:GetAttribute("ResidentGroundRight")
			local difference = model:GetAttribute("ResidentGroundDifference")
			local hasGround = typeof(normalL) == "Vector3" and typeof(normalR) == "Vector3" and type(difference) == "number"
			if hasGround or blend.groundLeft then
				local alphaGround = 1 - math.exp(-10 * turnDt)
				blend.groundLeft = (blend.groundLeft or Vector3.yAxis):Lerp(if hasGround then normalL else Vector3.yAxis, alphaGround)
				blend.groundRight = (blend.groundRight or Vector3.yAxis):Lerp(if hasGround then normalR else Vector3.yAxis, alphaGround)
				blend.groundDifference = (blend.groundDifference or 0) + ((if hasGround then math.clamp(difference, -0.5, 0.5) else 0) - (blend.groundDifference or 0)) * alphaGround
				local frame = model:GetPivot()
				local nl = frame:VectorToObjectSpace(blend.groundLeft)
				local nr = frame:VectorToObjectSpace(blend.groundRight)
				local plantL, plantR = 1 - liftL, 1 - liftR
				local pitchL = math.clamp(math.atan2(nl.Z, math.max(nl.Y, 0.7)), -0.22, 0.22) * plantL
				local pitchR = math.clamp(math.atan2(nr.Z, math.max(nr.Y, 0.7)), -0.22, 0.22) * plantR
				local rollL = math.clamp(math.atan2(-nl.X, math.max(nl.Y, 0.7)), -0.18, 0.18) * plantL
				local rollR = math.clamp(math.atan2(-nr.X, math.max(nr.Y, 0.7)), -0.18, 0.18) * plantR
				local stepDelta = blend.groundDifference
				local kneeL = math.max(0, stepDelta) * 0.28 * plantL
				local kneeR = math.max(0, -stepDelta) * 0.28 * plantR
				if m.leftAnkle then m.leftAnkle.Transform *= A(pitchL * (if m.leftAnkle:GetAttribute("NpcPitchSign") == -1 then -1 else 1), 0, rollL) end
				if m.rightAnkle then m.rightAnkle.Transform *= A(pitchR * (if m.rightAnkle:GetAttribute("NpcPitchSign") == -1 then -1 else 1), 0, rollR) end
				if m.leftKnee then m.leftKnee.Transform *= A(-kneeL * (if m.leftKnee:GetAttribute("NpcPitchSign") == -1 then -1 else 1), 0, 0) end
				if m.rightKnee then m.rightKnee.Transform *= A(-kneeR * (if m.rightKnee:GetAttribute("NpcPitchSign") == -1 then -1 else 1), 0, 0) end
				if m.root then m.root.Transform *= CFrame.new(0, -math.max(kneeL, kneeR) * 0.35, 0) * A(0, 0, math.clamp(stepDelta * 0.12, -0.06, 0.06)) end
			end
		end
		-- [몸 좌우 기울기] 착지한 쪽에 허리 힘을 싣고 목으로 균형을 잡는다.
		if m.waist then m.waist.Transform = m.waist.Transform * A(0, 0, -s * 0.024) end
		if m.neck then m.neck.Transform = m.neck.Transform * A(0, 0, s * 0.014) end
	elseif state == "attack" then
		-- [전투 전신 반작용] 기존 공격 진행률을 유지하고 반대 팔·허리·무릎으로 타격 하중을 전달한다.
		set(m.rightArm, A(-0.7 - wave * 2.1, 0, -0.3))
		set(m.rightElbow, A(-0.4 - wave * 0.5, 0, 0))
		set(m.leftArm, A(-0.3 - wave * 0.35, 0, 0.22))
		set(m.leftElbow, A(-0.28 - wave * 0.15, 0, 0))
		set(m.waist, A(wave * 0.2, -wave * 0.4, wave * 0.07))
		set(m.leftKnee, A(-wave * 0.16, 0, 0)); set(m.rightKnee, A(-wave * 0.22, 0, 0))
		set(m.neck, A(-wave * 0.07, wave * 0.12, 0))
	elseif state == "shoot" then
		set(m.rightArm, A(-1.5 - wave * 0.2, 0, -0.15))
		set(m.rightElbow, A(-0.2, 0, 0))
		set(m.leftArm, A(-1.2, 0, 0.3))
		set(m.waist, A(-wave * 0.08, -wave * 0.15, 0))
	elseif state == "reload" then
		set(m.leftArm, A(-1.2, 0, 0.3)); set(m.rightArm, A(-1.1, 0, -0.2))
		set(m.leftElbow, A(-0.7 - wave * 0.3, 0, 0))
		set(m.rightElbow, A(-0.8 + wave * 0.3, 0, 0))
	elseif state == "guard" then
		-- [방어 자세] 두 팔만 고정하지 않고 하체를 낮춰 받치는 자세로 연결한다.
		set(m.leftArm, A(-1.1, 0, 0.45)); set(m.rightArm, A(-1.2, 0, -0.4))
		set(m.leftElbow, A(-0.8, 0, 0)); set(m.rightElbow, A(-0.8, 0, 0))
		set(m.leftKnee, A(-0.16, 0, 0)); set(m.rightKnee, A(-0.19, 0, 0))
		set(m.waist, A(0.08, 0, -0.035))
	elseif state == "hurt" then
		-- [피격 흡수] 판정과 무관한 시각 반응으로 상체 충격에 무릎 굽힘을 동기화한다.
		set(m.waist, A(-wave * 0.35, 0, wave * 0.18))
		set(m.leftArm, A(-wave * 0.65, 0, 0.2))
		set(m.rightArm, A(-wave * 0.65, 0, -0.2))
		set(m.leftKnee, A(-wave * 0.25, 0, 0)); set(m.rightKnee, A(-wave * 0.18, 0, 0))
		set(m.neck, A(wave * 0.14, -wave * 0.1, 0))
	elseif state == "cheer" then
		set(m.leftArm, A(-2.3 + wave * 0.2, 0, 0.25))
		set(m.rightArm, A(-2.3 + wave * 0.2, 0, -0.25))
		set(m.waist, A(-wave * 0.12, 0, 0))
	elseif state == "talk" then
		set(m.rightArm, A(-0.7 + math.sin(time * 3) * 0.3, 0, -0.2))
		set(m.rightElbow, A(-0.6, 0, 0))
		set(m.neck, A(0, math.sin(time) * 0.16, 0))
	end
	-- [선행 시선·후행 상체] 역할과 관계없이 기존 이동·대기 자세 위에 작은 회전 반작용만 합성한다.
	if state == "idle" or state == "walk" or state == "run" then
		local turn = blend.turn or 0
		if state == "idle" then
			set(m.leftWrist, A(math.sin(time * 0.9 - 0.45) * 0.025, 0, -0.02))
			set(m.rightWrist, A(-math.sin(time * 0.9 - 0.45) * 0.025, 0, 0.02))
		end
		-- [주민 선행 시선] 다음 승인된 경로 구간을 바라보되 기존 몸통 회전과 발 접지는 그대로 둔다.
		-- 선택 인자이므로 다른 호출자와 전투 자세에는 영향을 주지 않는다.
		local lead = if state == "walk" and model.Name == "Villager" then math.clamp(tonumber(gazeLead) or 0, -0.45, 0.45) else 0
		if m.neck then m.neck.Transform = m.neck.Transform * A(0, math.clamp(-turn * 0.85 + lead, -0.55, 0.55), 0) end
		if m.waist then m.waist.Transform = m.waist.Transform * A(0, math.clamp(-turn * 0.42 + lead * 0.25, -0.30, 0.30), 0) end
		if m.leftLeg then m.leftLeg.Transform = m.leftLeg.Transform * A(0, turn * 0.14, 0) end
		if m.rightLeg then m.rightLeg.Transform = m.rightLeg.Transform * A(0, turn * 0.14, 0) end
	end
	-- [관절별 가속·감속] 일반 보행과 일상 동작의 목/허리/어깨를 실제 직전 자세에서 보간한다.
	-- 달리기·걷기 다리/무릎/발목은 거리 기반 접지 위상을 잃지 않도록 바로 적용한다.
	-- 공격·피격은 원래의 빠른 반응을 보존한다.
	local duration = if state == "attack" or state == "hurt" then 0.10 else 0.26
	local elapsed = if blend.from then math.clamp((blendTime - blend.changedAt) / duration, 0, 1) else 1
	local eased = elapsed * elapsed * (3 - 2 * elapsed)
	local locomotion = state == "walk" or state == "run"
	local reaction = state == "attack" or state == "hurt" or state == "shoot"
	local poseDt = math.clamp(turnDt, 0, 1 / 20)
	-- [모바일 관절 보간] 같은 프레임·같은 속도의 지수 계산은 관절 간 재사용한다.
	-- 실제 보간이 필요한 속도만 계산하고 공격·전환 중에는 기존 분기를 그대로 따른다.
	local alphaHead, alphaBody, alphaArm, alphaOther, alphaElbow, alphaWrist
	for _, joint in m do
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			local target = joint.Transform
			if blend.from then
				target = (blend.from[joint] or previousPose[joint] or CFrame.identity):Lerp(target, eased)
			elseif not reaction then
				local groundJoint = locomotion and (joint == m.leftLeg or joint == m.rightLeg
					or joint == m.leftKnee or joint == m.rightKnee
					or joint == m.leftAnkle or joint == m.rightAnkle or joint == m.root)
				local prev = previousPose[joint]
				if prev and not groundJoint then
					local head = joint == m.neck
					local body = joint == m.waist
					local alpha
					if head then
						alphaHead = alphaHead or (1 - math.exp(-17 * poseDt))
						alpha = alphaHead
					elseif body then
						alphaBody = alphaBody or (1 - math.exp(-15 * poseDt))
						alpha = alphaBody
					elseif joint == m.leftArm or joint == m.rightArm then
						alphaArm = alphaArm or (1 - math.exp(-22 * poseDt))
						alpha = alphaArm
					elseif joint == m.leftElbow or joint == m.rightElbow then
						alphaElbow = alphaElbow or (1 - math.exp(-25 * poseDt))
						alpha = alphaElbow
					elseif joint == m.leftWrist or joint == m.rightWrist then
						alphaWrist = alphaWrist or (1 - math.exp(-28 * poseDt))
						alpha = alphaWrist
					else
						alphaOther = alphaOther or (1 - math.exp(-17 * poseDt))
						alpha = alphaOther
					end
					if head or body then
						local _, angle = (prev:ToObjectSpace(target)):ToAxisAngle()
						if math.abs(angle) > 0.0001 then
							alpha = math.min(alpha, (if head then 4.5 else 5.5) * poseDt / math.abs(angle))
						end
					end
					target = prev:Lerp(target, alpha)
				end
			end
			joint.Transform = target
			blend.applied[joint] = target
		end
	end
	if elapsed >= 1 then blend.from = nil end
	return true
end

-- [사망 3종 R15 관절] 후방 주저앉기·전방 붕괴·측면 구르기. 메시/시체 오브젝트를 새로 만들지 않는다.
-- 임팩트→무릎 붕괴→바닥 착지→마지막 짧은 페이드 순서로 연결하며 피통/전리품 판정은 호출자 소유다.
function Pose.dieR15(model, alpha, variant)
	articulate(model, "die", alpha)
	local blend = r15ActionBlends[model]
	if blend and blend.nativeTrack then
		blend.nativeTrack:Stop(0)
		blend.nativeTrack, blend.nativeSpeed = nil, nil
		model:SetAttribute("NpcCaptainPlayingAnimation", nil)
	end
	local a = math.clamp(alpha, 0, 1)
	local style = math.clamp(math.floor(tonumber(variant) or 1), 1, 3)
	local fall = math.clamp((a - 0.04) / 0.54, 0, 1)
	fall = fall * fall * (3 - 2 * fall)
	local flinch = math.sin(math.clamp(a / 0.30, 0, 1) * math.pi)
	local lastBreath = math.sin(math.clamp((a - 0.55) / 0.28, 0, 1) * math.pi) * 0.05
	local m = rigMotors[model]
	if m then
		local A = CFrame.Angles
		if m.root then
			m.root.Transform = CFrame.new(0, -fall * 1.10, fall * (if style == 2 then -0.45 else 0.65))
				* A((if style == 2 then 1.42 else -1.44) * fall, 0, (if style == 3 then 1.22 else 0.16) * fall)
		end
		if m.waist then m.waist.Transform = A(-0.36 * flinch + 0.22 * fall, 0.15 * (if style == 3 then 1 else -1) * fall, 0.15 * fall) end
		if m.neck then m.neck.Transform = A(0.28 * flinch - 0.15 * fall + lastBreath, 0.16 * fall, 0.13 * fall) end
		if m.leftArm then m.leftArm.Transform = A(-0.55 * fall - 0.30 * flinch, 0, -0.45 * fall) end
		if m.rightArm then m.rightArm.Transform = A(-1.05 * fall - 0.22 * flinch, 0, 0.52 * fall) end
		if m.leftElbow then m.leftElbow.Transform = A(-0.70 * fall, 0, 0) end
		if m.rightElbow then m.rightElbow.Transform = A(-0.90 * fall, 0, 0) end
		if m.leftLeg then m.leftLeg.Transform = A(0.45 * fall, 0, -0.20 * fall) end
		if m.rightLeg then m.rightLeg.Transform = A(0.25 * fall, 0, 0.23 * fall) end
		if m.leftKnee then m.leftKnee.Transform = A(-0.83 * fall, 0, 0) end
		if m.rightKnee then m.rightKnee.Transform = A(-1.06 * fall, 0, 0) end
	end
	-- 즉시 사라지는 종이 인형 방지: 쓰러진 상태로 잠시 남고 마지막 22%에서만 페이드한다.
	local fade = math.clamp((a - 0.78) / 0.22, 0, 1)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.Transparency = fade
		end
	end
end

-- [복장 단정 2026-12-24 오너 실게임 사진: 여성 선장·주민 가슴이 맨살처럼 보임, 보닛이 투명한 공처럼 보임]
-- female_peasant_body 원본 질감은 가슴이 트인 코르셋(살색)이라 1517 복식에 맞지 않는다.
-- 질감을 빼고 겉옷 단색(나라 천 색 → 없으면 짙은 올리브)으로 덮는다. 보닛은 불투명 아이보리 리넨으로.
local function coverModesty(model)
	if not model then return end
	for _, slot in model:GetChildren() do
		local name = slot.Name
		if string.sub(name, 1, 29) == "R15Asset_female_peasant_body_" then
			local cloth = model:GetAttribute("NpcNationCloth")
			local color = if typeof(cloth) == "Color3" then cloth else Color3.fromRGB(74, 86, 66)
			for _, part in slot:GetDescendants() do
				if part:IsA("MeshPart") and part:GetAttribute("MareModestyCovered") ~= true then
					part.TextureID = ""
					part.Color = color
					part.Material = Enum.Material.Fabric
					part:SetAttribute("MareModestyCovered", true)
				end
			end
		elseif string.sub(name, 1, 27) == "R15Asset_acc_europe_bonnet_" then
			for _, part in slot:GetDescendants() do
				if part:IsA("MeshPart") and part:GetAttribute("MareModestyCovered") ~= true then
					part.TextureID = ""
					part.Color = Color3.fromRGB(232, 224, 208)
					part.Material = Enum.Material.Fabric
					part.Transparency = 0
					part:SetAttribute("MareModestyCovered", true)
				end
			end
		end
	end
end
Pose.coverModesty = coverModesty
local applyRegisteredMobOutfitBase = Pose.applyRegisteredMobOutfit
function Pose.applyRegisteredMobOutfit(model, throttled, captainGender)
	local results = table.pack(applyRegisteredMobOutfitBase(model, throttled, captainGender))
	pcall(coverModesty, model)
	return table.unpack(results, 1, results.n)
end

return Pose
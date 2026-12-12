--!nonstrict
-- 기존 등록 몬스터가 실제 재생 가능한 Bone을 포함할 때만 탐험 모델로 붙인다.
-- 기존 적 R15는 위치/공격/보상 프록시로 남고, 원본 실물과 동작 채널을 분리한다.
local RS = game:GetService("ReplicatedStorage")
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
local CM = require(script.Parent:WaitForChild("CommonMotion"))
local V = {}

local profiles = {
	boss_g16 = { label = "화산재 거상", form = "GIANT", height = 8.5 },
	boss_g42 = { label = "맹그로브 악어", form = "QUADRUPED", height = 3.0 },
	giant_chief = { label = "거인 두목", form = "GIANT", height = 7.8 },
	ruin_guardian = { label = "유적 수호자", form = "GIANT", height = 7.2 },
	boss_g27 = { label = "서리 늑대", form = "QUADRUPED", height = 4.9 },
	boss_g32 = { label = "설원 곰", form = "QUADRUPED", height = 5.5 },
	jungle_beast = { label = "정글 짐승 왕", form = "QUADRUPED", height = 5.3 },
}
local giant = {
	Spine = "LowerTorso", Chest = "UpperTorso", Head = "Head",
	UpperArmL = "LeftUpperArm", UpperArmR = "RightUpperArm",
	ForearmL = "LeftLowerArm", ForearmR = "RightLowerArm", HandL = "LeftHand", HandR = "RightHand",
	ThighL = "LeftUpperLeg", ThighR = "RightUpperLeg", ShinL = "LeftLowerLeg", ShinR = "RightLowerLeg",
	FootL = "LeftFoot", FootR = "RightFoot",
}
local four = {
	Spine = "Spine1", Chest = "Spine3", Neck = "Neck1", Head = "Head", Jaw = "Jaw", Tail = "Tail1",
	FLHip = "FrontLeg_L_Upper", FLKnee = "FrontLeg_L_Lower", FLAnkle = "FrontLeg_L_Foot",
	FRHip = "FrontLeg_R_Upper", FRKnee = "FrontLeg_R_Lower", FRAnkle = "FrontLeg_R_Foot",
	BLHip = "BackLeg_L_Upper", BLKnee = "BackLeg_L_Lower", BLAnkle = "BackLeg_L_Foot",
	BRHip = "BackLeg_R_Upper", BRKnee = "BackLeg_R_Lower", BRAnkle = "BackLeg_R_Foot",
}

function V.pick(role, terrain, port, card, danger, wildlife, siteId)
	if wildlife then return nil end
	if port == "naples" and card and card.id == "site_pompeii" then return "boss_g16" end
	if siteId == "zanzibar_mangrove" and port == "zanzibar" and terrain == "swamp" and danger >= 4 then
		return "boss_g42"
	end
	local cold = terrain == "glacier" or terrain == "highland"
	local optional = not card or card.field == "Mystery"
	-- 북방 유적 의뢰는 해당 전승의 원본만 도입하고 다른 의뢰 담당자를 바꾸지 않는다.
	if cold and port == "oslo" and (optional or (card and card.id == "relic_thor_hammer")) then return "boss_g27" end
	if cold and port == "quebec" and optional then return "boss_g32" end
	if optional and danger >= 4 then
		if terrain == "jungle" then return "jungle_beast" end
		if terrain == "ruins" then return "ruin_guardian" end
	end
	if role == "giant" then return "giant_chief" end
	return nil
end

function V.mount(proxy, root, name, groundOffset)
	local profile = profiles[name]
	local shelf = RS:FindFirstChild("MareAssets")
	local group = shelf and shelf:FindFirstChild("Monsters")
	local source = group and group:FindFirstChild(name)
	if not profile or not AssetIds["Monsters/" .. name] or not source or not source:IsA("Model") then return nil end
	local shell = source:Clone()
	local names = if profile.form == "QUADRUPED" then four else giant
	local boneMap, available = {}, {}
	for channel, boneName in names do
		local bone = shell:FindFirstChild(boneName, true)
		if bone and bone:IsA("Bone") then
			boneMap[channel], available[channel] = bone, true
		end
	end
	local properRig = boneMap.Head and boneMap.Spine and (if profile.form == "QUADRUPED"
		then boneMap.FLHip and boneMap.FRHip and boneMap.BLHip and boneMap.BRHip
		else boneMap.UpperArmL and boneMap.UpperArmR and boneMap.ThighL and boneMap.ThighR)
	local hasMesh = shell:FindFirstChildWhichIsA("MeshPart", true)
	local _, pre = shell:GetBoundingBox()
	if not properRig or not hasMesh or pre.Y < 0.01 then shell:Destroy(); return nil end
	shell.Name = "FieldMonsterOriginal"
	for _, part in shell:GetDescendants() do
		if part:IsA("BaseScript") or part:IsA("ModuleScript") or part:IsA("Humanoid") then part:Destroy()
		elseif part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch, part.Anchored = false, false, false, true
		end
	end
	shell:ScaleTo(shell:GetScale() * math.clamp(profile.height / pre.Y, 0.03, 15))
	local current = shell:GetPivot()
	local box, size = shell:GetBoundingBox()
	local center = current:PointToObjectSpace(box.Position)
	local foot = root.CFrame * CFrame.new(0, -(groundOffset or 0), 0)
	shell:PivotTo(foot * CFrame.new(-center.X, -center.Y + size.Y * 0.5, -center.Z))
	local restAxes = {}
	for channel, bone in boneMap do
		restAxes[channel] = shell:GetPivot():ToObjectSpace(bone.WorldCFrame).Rotation
	end
	-- 보이는 원본 몸통만 바꾼다. 원래 피격 판정 파츠, 이름표, 공격권과 전투값은 유지.
	for _, part in proxy:GetDescendants() do
		if part:IsA("BasePart") then part.LocalTransparencyModifier = 1
		elseif part:IsA("Decal") then part.Transparency = 1 end
	end
	shell.Parent = proxy
	proxy:SetAttribute("FieldOriginalMonsterAsset", name)
	proxy:SetAttribute("FieldOriginalMonsterBodyPlan", profile.form)
	return { model = shell, bones = boneMap, axes = restAxes, label = profile.label, key = name,
		options = { bodyPlan = profile.form, actorClass = "BOSS", secondary = 0.62, availableJoints = available },
		poses = {} }
end

function V.step(h, state, phase, dt, canon, skill)
	if not h or not h.model.Parent then return end
	local mode = if state == "KNOCKDOWN" then "HIT" elseif state == "GETUP" then "RECOVERY"
		elseif state == "EVADE" then "RUN" elseif state == "BLOCK" or state == "PARRY" then "ANTICIPATION" else state
	local poses = if h.options.bodyPlan == "GIANT" and canon and mode ~= "DEATH" then canon else h.poses
	if poses == h.poses then
		CM.SampleProceduralActorMotion(mode, phase, h.options, poses)
	end
	if h.key == "boss_g42" then
		local amount = if mode == "ANTICIPATION" then phase * 0.55
			elseif mode == "ATTACK" then math.sin(math.clamp((phase - 0.18) / 0.65, 0, 1) * math.pi)
			elseif mode == "RECOVERY" then (1 - phase) * 0.15 else 0
		if amount > 0 then
			if skill == "sweep" or skill == "frenzy" then
				poses.Tail = CFrame.Angles(0, -0.62 * amount, 0)
				poses.Chest = (poses.Chest or CFrame.identity) * CFrame.Angles(0, 0, 0.38 * amount)
			elseif skill == "ambush" then
				poses.Head = (poses.Head or CFrame.identity) * CFrame.Angles(-0.22 * amount, 0, 0)
			else
				poses.Jaw = (poses.Jaw or CFrame.identity) * CFrame.Angles(0.42 * amount, 0, 0)
			end
		end
	end
	local blend = 1 - math.exp(-(if mode == "ATTACK" then 22 else 14) * math.clamp(dt, 0, 0.15))
	for channel, bone in h.bones do
		local rotation = poses[channel] or CFrame.identity
		local basis = h.axes[channel]
		bone.Transform = bone.Transform:Lerp(basis:Inverse() * rotation.Rotation * basis, blend)
	end
end

return V

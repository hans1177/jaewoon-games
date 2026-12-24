--!nonstrict
-- One Roblox-authored R15+ body. Never treat a partially mapped rig as 52 joints.
local Official = {}
Official.modelName = "rig_r15_advanced" -- 인체형 참고 원본
Official.blockModelName = "official_hip_to_be_square_hiptobesquare_211e9bb3"

local EXTRA = { "Spine", "Chest", "HeadBase", "LeftClavicle", "RightClavicle", "LeftToeBase", "RightToeBase" }
local DIGITS = { "Thumb", "Index", "Middle", "Ring", "Pinky" }

function Official.isComplete(model)
	if not model or not model:IsA("Model") then return false end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.RigType.Name ~= "R15" or not root or not root:IsA("BasePart") then return false end
	local body = model:FindFirstChildWhichIsA("HumanoidRigDescription", true)
	if not body then return false end
	local used = {}
	local function add(joint, expectedClass, ancestor)
		if not joint or not joint:IsA(expectedClass) or not joint:IsDescendantOf(ancestor) or used[joint] then return false end
		used[joint] = true
		return true
	end
	local basic = body:GetR15JointNames()
	if #basic ~= 15 then return false end
	for _, name in basic do
		local joint = body:GetJointFromName(name)
		if not joint or (not joint:IsA("AnimationConstraint") and not joint:IsA("Motor6D"))
			or not joint.Part0 or not joint.Part1
			or not joint.Part0:IsDescendantOf(model) or not joint.Part1:IsDescendantOf(model)
			or not add(joint, "Instance", model) then return false end
	end
	for _, name in EXTRA do
		if not add(body:GetJointFromName(name), "Bone", model) then return false end
	end
	local hands = {}
	for _, node in model:GetDescendants() do
		if not node:IsA("DigitsRigDescription") then continue end
		local first = node.Thumb1
		local left, right = model:FindFirstChild("LeftHand"), model:FindFirstChild("RightHand")
		local hand = if first and left and first:IsDescendantOf(left) then left
			elseif first and right and first:IsDescendantOf(right) then right else nil
		if not hand or not hand:IsA("MeshPart") or hands[hand] then return false end
		for _, digit in DIGITS do
			for segment = 1, 3 do
				if not add(node[digit .. segment], "Bone", hand) then return false end
			end
		end
		hands[hand] = true
	end
	return hands[model:FindFirstChild("LeftHand")] == true and hands[model:FindFirstChild("RightHand")] == true
end

-- 실제 52관절 원본에서 공용 신체만 복제한다. 복장과 장식은 기존 착용 슬롯에서 선택한다.
function Official.cloneBody(source, identity)
	if not Official.isComplete(source) then return nil, "INCOMPLETE_ORIGINAL" end
	local template = source:Clone()
	if not template then return nil, "CLONE_FAILED" end
	for _, item in template:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("Accessory") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = false
		elseif item:IsA("AnimationConstraint") then
			item.Transform = identity
			item.IsKinematic = true
		elseif item:IsA("Bone") or item:IsA("Motor6D") then
			item.Transform = identity
		end
	end
	if not Official.isComplete(template) then template:Destroy(); return nil, "CLONE_INCOMPLETE" end
	template.PrimaryPart = template:FindFirstChild("HumanoidRootPart")
	template:SetAttribute("MareOfficialRigJoints", 52)
	template:SetAttribute("MareOfficialRigSource", source.Name)
	return template, "READY_52"
end

function Official.installStarter(source, starterPlayer, identity)
	if starterPlayer:FindFirstChild("StarterCharacter") then return "EXISTING_STARTER_PRESERVED" end
	local template, status = Official.cloneBody(source, identity)
	if not template then return status end
	template.Name = "StarterCharacter"
	-- 기존 접속자는 강제 재소환하지 않는다. 이후 정상 생성부터 공용 신체를 사용한다.
	template.Parent = starterPlayer
	return status
end

-- Official woodland shirt is a scoped fallback, never an override for regional or job clothes.
-- Contract: real native cage and matching attachment; a catalog Model alone is insufficient.

local function wrappedMesh(part)
	if not part or not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= 0.95 then return nil end
	local layer = part:FindFirstChildOfClass("WrapLayer")
	if layer and layer.Enabled and layer.CageMeshId ~= "" and layer.ReferenceMeshId ~= "" then return layer end
	return nil
end

local function normalizedName(name)
	return name:lower():gsub("[^a-z0-9]", "")
end

-- 기존 실물 원본의 단일 메시를 공식 Accessory/Handle/Attachment 구조로 변환한다.
-- 원본 부착점이나 이미 맞춘 실제 R15 좌표만 사용하고 새 케이지·메시를 합성하지 않는다.
-- 의상/신발은 실제 WrapLayer가 있을 때만 레이어드 변환한다.
function Official.convertWearable(source, assetName, fittedPart, wearer, create, types)
	if not source or not source:IsA("Model") or source:FindFirstChildWhichIsA("Accessory", true) then return nil end
	local name = assetName:lower()
	local category, attachmentName, layered
	if name:match("^hair_beard") or name == "hair_mustache" or name == "hair_goatee" then
		category, attachmentName = types.Face, "FaceFrontAttachment"
	elseif name:match("^hair_") then
		category, attachmentName = types.Hair, "HairAttachment"
	elseif name == "acc_guild_badge" then
		category, attachmentName = types.Front, "BodyFrontAttachment"
	elseif name == "outfit_belt" then
		category, attachmentName = types.Waist, "WaistFrontAttachment"
	elseif name:match("^acc_") or name == "cc0_crown" or name == "cc0_crown_ornate" or name:match("^captain_.+_hat$") then
		category, attachmentName = types.Hat, "HatAttachment"
	elseif name:match("^captain_.+_accessory$") then
		if not fittedPart then return nil end
		if fittedPart.Name == "UpperTorso" then
			category, attachmentName = types.Front, "BodyFrontAttachment"
		elseif fittedPart.Name == "LowerTorso" then
			category, attachmentName = types.Waist, "WaistFrontAttachment"
		else return nil end
	elseif name:match("^captain_.+_shoe_left$") then
		category, attachmentName, layered = types.LeftShoe, "LeftFootAttachment", true
	elseif name:match("^captain_.+_shoe_right$") then
		category, attachmentName, layered = types.RightShoe, "RightFootAttachment", true
	elseif name:match("^outfit_captain_") or name:match("^outfit_.+_vest") or name == "outfit_vest" or name == "outfit_coat" then
		category, attachmentName, layered = types.Jacket, "BodyFrontAttachment", true
	else return nil end
	local mesh
	for _, part in source:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 then
			if mesh or not part:IsA("MeshPart") or part.MeshId == "" then return nil end
			mesh = part
		end
	end
	if not mesh then return nil end
	local layer = mesh:FindFirstChildOfClass("WrapLayer")
	if layered then
		if fittedPart or not wrappedMesh(mesh) then return nil end
	elseif layer or mesh:FindFirstChildWhichIsA("Bone", true) then
		-- 스킨 변형을 고정형으로 바꾸거나 케이지를 제거하지 않는다.
		return nil
	end
	local frame
	local bodyPoint
	if fittedPart then
		if not wearer or fittedPart.Parent ~= wearer then return nil end
		bodyPoint = fittedPart:FindFirstChild(attachmentName)
		if not bodyPoint or not bodyPoint:IsA("Attachment") then return nil end
		frame = mesh.CFrame:ToObjectSpace(bodyPoint.WorldCFrame)
	else
		local point = mesh:FindFirstChild(attachmentName)
		if not point or not point:IsA("Attachment") then return nil end
		frame = point.CFrame
	end
	local accessory = create("Accessory")
	local ok, result = pcall(function()
		accessory.Name = source.Name
		accessory.AccessoryType = category
		for key, value in source:GetAttributes() do accessory:SetAttribute(key, value) end
		local handle = mesh:Clone()
		handle.Name = "Handle"
		handle.Parent = accessory
		for _, item in handle:GetDescendants() do
			if item:IsA("LuaSourceContainer") or item:IsA("JointInstance") or item:IsA("Constraint")
				or (item:IsA("Attachment") and not item:IsA("Bone")) then item:Destroy() end
		end
		local point = create("Attachment")
		point.Name, point.CFrame, point.Parent = attachmentName, frame, handle
		handle.Anchored, handle.CanCollide, handle.CanTouch, handle.CanQuery = false, false, false, false
		handle.Massless = true
		accessory:SetAttribute("MareWearableConversion", if layered then "AUTHORED_LAYERED" elseif fittedPart then "FITTED_RIGID" else "AUTHORED_RIGID")
		if fittedPart then
			local humanoid = wearer:FindFirstChildOfClass("Humanoid")
			if not humanoid then return false end
			humanoid:AddAccessory(accessory)
			if accessory.Parent ~= wearer then return false end
			local weld = handle:FindFirstChild("AccessoryWeld")
			if weld and (not weld:IsA("Weld") or weld.Part0 ~= handle or weld.Part1 ~= fittedPart) then
				weld:Destroy()
				weld = nil
			end
			if not weld then
				-- 기존 주민의 공식 부착점 용접 방식과 동일하다.
				handle.CFrame = bodyPoint.WorldCFrame * point.CFrame:Inverse()
				weld = create("Weld")
				weld.Name = "AccessoryWeld"
				weld.Part0, weld.Part1, weld.C0, weld.C1 = handle, fittedPart, point.CFrame, bodyPoint.CFrame
				weld.Parent = handle
			end
			-- AddAccessory의 자동 스케일로 이미 맞춘 원본 크기가 달라지면 기존 모델을 보존한다.
			if (handle.Size - mesh.Size).Magnitude > 0.005 then return false end
		end
		return true
	end)
	if not ok or not result then accessory:Destroy(); return nil end
	return accessory
end

-- Studio Importer folds authored cages into WrapLayer and may convert _Att geometry into Attachment.
-- Clone the exact imported mesh and existing cage maps rather than inventing cages or changing the library model.
local function importedWrapAccessory(part, category, bodyPart, attachName, pointAliases, root, create)
	local layer = wrappedMesh(part)
	local target = bodyPart and bodyPart:FindFirstChildOfClass("WrapTarget")
	local bodyPoint = bodyPart and bodyPart:FindFirstChild(attachName)
	if not (layer and target and bodyPoint and bodyPoint:IsA("Attachment")) then return nil end
	local authored = nil
	for _, point in root:GetDescendants() do
		if point:IsA("Attachment") and pointAliases[normalizedName(point.Name)] then
			-- Prefer a direct authored attachment; never use an attachment owned by the other shoe.
			local owner = point:FindFirstAncestorWhichIsA("MeshPart")
			if owner == part or not owner then
				if authored then return nil end
				authored = point
			end
		end
	end
	local acc = create("Accessory")
	local ok = pcall(function()
		acc.AccessoryType = category
		local handle = part:Clone()
		handle.Name = "Handle"
		handle.Parent = acc
		for _, child in handle:GetChildren() do
			if child:IsA("Attachment") and not child:IsA("Bone") then child:Destroy() end
		end
		local mount = create("Attachment")
		mount.Name = attachName
		-- No imported locator on the shirt: match the two existing cage origins,
		-- then express the rig attachment in the garment's own reference frame.
		mount.CFrame = if authored then part.CFrame:ToObjectSpace(authored.WorldCFrame)
			else layer.ReferenceOrigin * target.CageOrigin:Inverse() * bodyPoint.CFrame
		mount.Parent = handle
	end)
	if not ok then acc:Destroy(); return nil end
	return acc
end

Official.woodlandTop = "official_nature_archer_naturearchergirl_shirt_97e5c748"

-- Like the official paired boots, an existing Accessory is not proof of a mounted garment.
-- Keep the source mesh/cage/texture untouched; only accept a visible native wrap and live same-torso weld.
local function woodlandIsMounted(acc, model, torso)
	if not (acc and acc:IsA("Accessory") and acc.Parent == model and torso and torso:IsA("BasePart")) then return false end
	local handle = acc:FindFirstChild("Handle")
	if not wrappedMesh(handle) or handle.LocalTransparencyModifier >= 0.95 then return false end
	local weld = handle:FindFirstChild("AccessoryWeld")
	if not (weld and weld:IsA("Weld") and weld.Enabled
		and ((weld.Part0 == handle and weld.Part1 == torso) or (weld.Part0 == torso and weld.Part1 == handle))) then return false end
	for _, point in handle:GetChildren() do
		if point:IsA("Attachment") and not point:IsA("Bone") then
			local match = torso:FindFirstChild(point.Name)
			if match and match:IsA("Attachment") and not match:IsA("Bone") then return true end
		end
	end
	return false
end

function Official.tryWoodlandTop(model, people, createInstance, shirtCategory)
	if not people or model:GetAttribute("MareOfficialRigJoints") ~= 52 then return false end
	local torso = model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then return false end
	for _, partName in { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
		local part = model:FindFirstChild(partName)
		if not part or not part:IsA("BasePart") or not part:FindFirstChildOfClass("WrapTarget") then return false end
	end
	local existing = model:FindFirstChild("MareOfficialWoodlandTop")
	if woodlandIsMounted(existing, model, torso) then return true end
	if existing and not existing:IsA("Accessory") then return false end
	-- A broken prior accessory does not count as coverage. Stage a replacement before retiring it.
	local garment = people:FindFirstChild(Official.woodlandTop)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local source = garment and (if garment:IsA("Accessory") then garment else garment:FindFirstChildWhichIsA("Accessory", true))
	if not (humanoid and garment) then return false end
	-- Official advanced R15 places this endpoint under Spine/Chest, not directly on the MeshPart.
	-- Resolve only its authored rest transform; never use animated Bone.Transform or invent a cage.
	local derived
	if not torso:FindFirstChild("BodyFrontAttachment") and Official.isComplete(model) then
		local original
		for _, point in torso:GetDescendants() do
			if point.Name == "BodyFrontAttachment" and point:IsA("Attachment") and not point:IsA("Bone") then
				if original then return false end
				original = point
			end
		end
		if original then
			local frame, parent = original.CFrame, original.Parent
			while parent and parent ~= torso do
				if not parent:IsA("Bone") then return false end
				frame, parent = parent.CFrame * frame, parent.Parent
			end
			if parent ~= torso then return false end
			derived = createInstance("Attachment")
			derived.Name, derived.CFrame, derived.Parent = "BodyFrontAttachment", frame, torso
		end
	end
	local function discard()
		if derived then derived:Destroy() end
		return false
	end
	local clone
	if source and wrappedMesh(source:FindFirstChild("Handle")) then
		clone = source:Clone()
	elseif not source then
		local imported
		for _, part in garment:GetDescendants() do
			if wrappedMesh(part) then
				if imported then return discard() end
				imported = part
			end
		end
		if imported and shirtCategory then
			clone = importedWrapAccessory(imported, shirtCategory, torso, "BodyFrontAttachment",
				{ bodyfrontattachment = true, bodyfrontatt = true }, garment, createInstance)
		end
	end
	if not clone then return discard() end
	local newHandle = clone:FindFirstChild("Handle")
	if not wrappedMesh(newHandle) then clone:Destroy(); return discard() end
	local attach, matching
	for _, point in newHandle:GetChildren() do
		if point:IsA("Attachment") and not point:IsA("Bone") then
			local match = torso:FindFirstChild(point.Name)
			if match and match:IsA("Attachment") and not match:IsA("Bone") then attach, matching = point, match; break end
		end
	end
	if not attach then clone:Destroy(); return discard() end
	for _, item in clone:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("JointInstance") or item:IsA("WeldConstraint") then item:Destroy() end
	end
	clone.Name = "MareOfficialWoodlandTopCandidate"
	newHandle.Anchored, newHandle.CanCollide, newHandle.CanTouch, newHandle.CanQuery = false, false, false, false
	newHandle.Massless = true
	newHandle.LocalTransparencyModifier = 0
	local ok = pcall(humanoid.AddAccessory, humanoid, clone)
	if not ok or clone.Parent ~= model then clone:Destroy(); return discard() end
	local weld = newHandle:FindFirstChild("AccessoryWeld")
	if weld and (not weld:IsA("Weld") or weld.Part0 ~= newHandle or weld.Part1 ~= torso
		or (derived and matching == derived and ((weld.C1.Position - matching.CFrame.Position).Magnitude > 0.001
			or (weld.C1.LookVector - matching.CFrame.LookVector).Magnitude > 0.001
			or (weld.C1.UpVector - matching.CFrame.UpVector).Magnitude > 0.001))) then weld:Destroy(); weld = nil end
	if not weld then
		newHandle.CFrame = matching.WorldCFrame * attach.CFrame:Inverse()
		weld = createInstance("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0, weld.Part1, weld.C0, weld.C1 = newHandle, torso, attach.CFrame, matching.CFrame
		weld.Parent = newHandle
	end
	if not woodlandIsMounted(clone, model, torso) then clone:Destroy(); return discard() end
	-- Only now retire the stale previous clone; an unsuccessfully fitted candidate is never counted.
	if existing then existing:Destroy() end
	clone.Name = "MareOfficialWoodlandTop"
	return true
end
-- Construct only from the official model's real authored parts. Never synthesize cages.
Official.workBoots = "official_clothing_examples_lcl_shoes_workboots_001_779c0829"
local bootSlot = "MareOfficialWorkBoot"

local function findByName(model, name, class)
	local match
	for _, item in model:GetDescendants() do
		if item.Name:lower():gsub("[^a-z0-9]", "") == name and item:IsA(class) then
			if match then return nil end
			match = item
		end
	end
	return match
end

local function bootSource(garment, foot, side, category, create)
	local authored = nil
	for _, node in garment:GetDescendants() do
		if node:IsA("Accessory") and node.AccessoryType == category then
			if authored then return nil, "AMBIGUOUS_NATIVE_ACCESSORY" end
			authored = node
		end
	end
	if authored then return authored:Clone() end
	local stem = side:lower() .. "shoesworkboot001"
	local shell = findByName(garment, stem, "MeshPart")
	local inner = findByName(garment, stem .. "innercage", "MeshPart")
	local outer = findByName(garment, stem .. "outercage", "MeshPart")
	local point = findByName(garment, side:lower() .. "footatt", "BasePart")
	if wrappedMesh(shell) then
		local shortPoint = side:lower() .. "footatt"
		local fullPoint = side:lower() .. "footattachment"
		local imported = importedWrapAccessory(shell, category, foot, side .. "FootAttachment",
			{ [shortPoint] = true, [fullPoint] = true }, garment, create)
		if imported then return imported end
	end
	if not (shell and inner and outer and point) then return nil, "AUTHORED_PARTS_MISSING" end
	if shell.MeshId == "" or inner.MeshId == "" or outer.MeshId == "" then return nil, "MESH_IDS_MISSING" end
	local acc = create("Accessory")
	local built = pcall(function()
		acc.AccessoryType = category
		local handle = shell:Clone()
		handle.Name = "Handle"
		handle.Parent = acc
		for _, child in handle:GetChildren() do
			if not child:IsA("SurfaceAppearance") and not child:IsA("Bone") and not child:IsA("Decal") and not child:IsA("Texture") then child:Destroy() end
		end
		local mount = create("Attachment")
		mount.Name = side .. "FootAttachment"
		mount.CFrame = shell.CFrame:ToObjectSpace(point.CFrame)
		mount.Parent = handle
		local layer = create("WrapLayer")
		layer.CageMeshId, layer.ReferenceMeshId = outer.MeshId, inner.MeshId
		layer.CageOrigin = shell.CFrame:ToObjectSpace(outer.CFrame)
		layer.ReferenceOrigin = shell.CFrame:ToObjectSpace(inner.CFrame)
		layer.Order = 1
		layer.Parent = handle
	end)
	if not built then acc:Destroy(); return nil, "STUDIO_NATIVE_FITTING_REQUIRED" end
	return acc
end

-- An Accessory can stay parented without a working joint. Keep the previous resident
-- fallback eligible until both exact handles have valid cages and a same-side weld.
local function bootIsMounted(acc, model, foot, side)
	if not (acc and acc:IsA("Accessory") and acc.Parent == model and foot and foot:IsA("BasePart")) then return false end
	local handle = acc:FindFirstChild("Handle")
	if not wrappedMesh(handle) or handle.LocalTransparencyModifier >= 0.95 then return false end
	local joint = handle:FindFirstChild("AccessoryWeld")
	local pointName = side .. "FootAttachment"
	local bodyPoint = foot:FindFirstChild(pointName)
	local handlePoint = handle:FindFirstChild(pointName)
	return joint ~= nil and joint:IsA("Weld") and joint.Enabled
		and bodyPoint ~= nil and bodyPoint:IsA("Attachment")
		and handlePoint ~= nil and handlePoint:IsA("Attachment")
		and ((joint.Part0 == handle and joint.Part1 == foot) or (joint.Part1 == handle and joint.Part0 == foot))
end

local function mountBoot(acc, model, foot, side, create)
	local handle = acc:FindFirstChild("Handle")
	local pointName = side .. "FootAttachment"
	local bodyPoint = foot:FindFirstChild(pointName)
	local point = handle and handle:FindFirstChild(pointName)
	local layer = handle and handle:FindFirstChildOfClass("WrapLayer")
	local human = model:FindFirstChildOfClass("Humanoid")
	if not (human and handle and handle:IsA("MeshPart") and handle.MeshId ~= "" and handle.Transparency < 0.95
		and point and point:IsA("Attachment") and bodyPoint and bodyPoint:IsA("Attachment")
		and layer and layer.Enabled and layer.CageMeshId ~= "" and layer.ReferenceMeshId ~= "") then return false end
	for _, object in acc:GetDescendants() do
		if object:IsA("LuaSourceContainer") or object:IsA("JointInstance") or object:IsA("WeldConstraint") then object:Destroy() end
	end
	acc.Name = bootSlot .. side
	handle.Anchored, handle.CanCollide, handle.CanTouch, handle.CanQuery = false, false, false, false
	handle.Massless = true
	handle.LocalTransparencyModifier = 0
	local ok = pcall(human.AddAccessory, human, acc)
	if not ok or acc.Parent ~= model then return false end
	local weld = handle:FindFirstChild("AccessoryWeld")
	if weld and (not weld:IsA("Weld") or weld.Part0 ~= handle or weld.Part1 ~= foot) then weld:Destroy(); weld = nil end
	if not weld then
		handle.CFrame = bodyPoint.WorldCFrame * point.CFrame:Inverse()
		weld = create("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0, weld.Part1, weld.C0, weld.C1 = handle, foot, point.CFrame, bodyPoint.CFrame
		weld.Parent = handle
	end
	return bootIsMounted(acc, model, foot, side)
end

function Official.tryWorkBoots(model, people, create, accessoryType)
	if model:GetAttribute("MareOfficialRigJoints") ~= 52 then return false, "RIG_PENDING" end
	local garment = people and people:FindFirstChild(Official.workBoots)
	if not garment then return false, "MODEL_NOT_LOADED" end
	local left = model:FindFirstChild(bootSlot .. "Left")
	local right = model:FindFirstChild(bootSlot .. "Right")
	if bootIsMounted(left, model, model:FindFirstChild("LeftFoot"), "Left")
		and bootIsMounted(right, model, model:FindFirstChild("RightFoot"), "Right") then return true, "PAIRED" end
	if left then left:Destroy() end
	if right then right:Destroy() end
	local staged = {}
	local function discard(reason)
		for _, item in staged do item:Destroy() end
		return false, reason
	end
	for _, side in { "Left", "Right" } do
		local foot = model:FindFirstChild(side .. "Foot")
		if not foot or not foot:FindFirstChildOfClass("WrapTarget") then return discard("FOOT_CAGE_MISSING") end
		local item, reason = bootSource(garment, foot, side, accessoryType[side .. "Shoe"], create)
		if not item then return discard(reason) end
		table.insert(staged, item)
		local ok, mounted = pcall(mountBoot, item, model, foot, side, create)
		if not ok or not mounted then return discard("NATIVE_MOUNT_FAILED") end
	end
	return true, "PAIRED"
end

return Official

--!nonstrict
-- One Roblox-authored R15+ body. Never treat a partially mapped rig as 52 joints.
local Official = {}
Official.modelName = "rig_r15_advanced"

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

function Official.installStarter(source, starterPlayer, identity)
	if not Official.isComplete(source) then return "INCOMPLETE_ORIGINAL" end
	if starterPlayer:FindFirstChild("StarterCharacter") then return "EXISTING_STARTER_PRESERVED" end
	local template = source:Clone()
	if not template then return "CLONE_FAILED" end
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
	if not Official.isComplete(template) then template:Destroy(); return "CLONE_INCOMPLETE" end
	template.Name = "StarterCharacter"
	template.PrimaryPart = template:FindFirstChild("HumanoidRootPart")
	template:SetAttribute("MareOfficialRigJoints", 52)
	-- Only future normal spawns. Do not reset players or overwrite authored StarterCharacters.
	template.Parent = starterPlayer
	return "READY_52"
end

-- Official woodland shirt is a scoped fallback, never an override for regional or job clothes.
-- Contract: real native cage and matching attachment; a catalog Model alone is insufficient.
Official.woodlandTop = "official_nature_archer_naturearchergirl_shirt_97e5c748"
function Official.tryWoodlandTop(model, people, createInstance)
	if not people or model:GetAttribute("MareOfficialRigJoints") ~= 52 then return false end
	local existing = model:FindFirstChild("MareOfficialWoodlandTop")
	if existing then return existing:IsA("Accessory") end
	local garment = people:FindFirstChild(Official.woodlandTop)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local source = garment and (if garment:IsA("Accessory") then garment else garment:FindFirstChildWhichIsA("Accessory", true))
	local handle = source and source:FindFirstChild("Handle")
	local cage = handle and handle:FindFirstChildOfClass("WrapLayer")
	if not (humanoid and handle and handle:IsA("MeshPart") and handle.MeshId ~= "" and handle.Transparency < 0.95
		and cage and cage.Enabled and cage.CageMeshId ~= "" and cage.ReferenceMeshId ~= "") then return false end
	for _, partName in { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
		local part = model:FindFirstChild(partName)
		if not part or not part:FindFirstChildOfClass("WrapTarget") then return false end
	end
	local torso = model:FindFirstChild("UpperTorso")
	local attach, matching
	for _, point in handle:GetChildren() do
		if point:IsA("Attachment") then
			local match = torso:FindFirstChild(point.Name)
			if match and match:IsA("Attachment") then attach, matching = point, match; break end
		end
	end
	if not attach then return false end
	local clone = source:Clone()
	if not clone then return false end
	local newHandle = clone:FindFirstChild("Handle")
	for _, item in clone:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("JointInstance") or item:IsA("WeldConstraint") then item:Destroy() end
	end
	clone.Name = "MareOfficialWoodlandTop"
	newHandle.Anchored, newHandle.CanCollide, newHandle.CanTouch, newHandle.CanQuery = false, false, false, false
	newHandle.Massless = true
	local ok = pcall(humanoid.AddAccessory, humanoid, clone)
	if not ok or clone.Parent ~= model then clone:Destroy(); return false end
	local weld = newHandle:FindFirstChild("AccessoryWeld")
	if weld and (not weld:IsA("Weld") or weld.Part0 ~= newHandle or weld.Part1 ~= torso) then weld:Destroy(); weld = nil end
	if not weld then
		newHandle.CFrame = matching.WorldCFrame * attach.CFrame:Inverse()
		weld = createInstance("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0, weld.Part1, weld.C0, weld.C1 = newHandle, torso, attach.CFrame, matching.CFrame
		weld.Parent = newHandle
	end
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

local function bootSource(garment, side, category, create)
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
	return true
end

function Official.tryWorkBoots(model, people, create, accessoryType)
	if model:GetAttribute("MareOfficialRigJoints") ~= 52 then return false, "RIG_PENDING" end
	local garment = people and people:FindFirstChild(Official.workBoots)
	if not garment then return false, "MODEL_NOT_LOADED" end
	local left = model:FindFirstChild(bootSlot .. "Left")
	local right = model:FindFirstChild(bootSlot .. "Right")
	if left and right then return true, "PAIRED" end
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
		local item, reason = bootSource(garment, side, accessoryType[side .. "Shoe"], create)
		if not item then return discard(reason) end
		table.insert(staged, item)
		local ok, mounted = pcall(mountBoot, item, model, foot, side, create)
		if not ok or not mounted then return discard("NATIVE_MOUNT_FAILED") end
	end
	return true, "PAIRED"
end

return Official

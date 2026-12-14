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
return Official

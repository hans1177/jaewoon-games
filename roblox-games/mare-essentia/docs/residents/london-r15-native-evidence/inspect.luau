-- Mare Essentia: read-only London R15 source/rig evidence for a running Studio client.
-- Use the live Player/client Command Bar after an authorized London port scene exists.
-- No debug toggles, loads, clones, writes, Scene rebuilds, render hooks, or photo calls.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient(), "LONDON_R15_PROBE_STUDIO_CLIENT_ONLY")
local rs = game:GetService("ReplicatedStorage")
local shared = rs:FindFirstChild("Shared")
assert(shared, "LONDON_R15_PROBE_SHARED_MISSING")
local scene = workspace:FindFirstChild("PortScene")
assert(scene and scene:GetAttribute("CityPortVisualIdentity") == "london" and scene:GetAttribute("PortSceneActive") == true,
	"LONDON_R15_PROBE_WRONG_OR_INACTIVE_SCENE")
local ids = require(shared.AssetIds)
local P = require(shared.Pose)
local http = game:GetService("HttpService")
local shelf = rs:FindFirstChild("MareAssets")
local people = shelf and shelf:FindFirstChild("People")
local settled = rs:GetAttribute("MareAssetsSettled") == true
local CASES = {
	{ "outfit_britain_vest_male", 98269885612291, "top", "male" },
	{ "outfit_britain_vest_female", 78463695918620, "top", "female" },
	{ "male_peasant_arms", 118468524438785, "arms", "citizen_male" },
	{ "male_ranger_arms", 106530919132699, "arms", "citizen_guard_male" },
	{ "female_ranger_arms", 123093022773623, "arms", "citizen_guard_female" },
	{ "female_ranger_legs", 108485734659615, "legs", "citizen_guard_female" },
}
local skeleton = {
	upperarm_l=true, upperarm_r=true, lowerarm_l=true, lowerarm_r=true,
	thigh_l=true, thigh_r=true, calf_l=true, calf_r=true, foot_l=true, foot_r=true,
	pelvis=true, spine_03=true, root=true,
}
local MAX_MESH_ROWS, MAX_BONE_NAMES, MAX_R15_SAMPLES = 32, 32, 3
local function namesOf(bones)
	local names = {}
	for name in bones do table.insert(names,name) end
	table.sort(names)
	local total=#names
	while #names>MAX_BONE_NAMES do table.remove(names) end
	return names,total>#names
end
local function visible(part)
	return part:IsA("BasePart") and part.Transparency<0.95 and part.LocalTransparencyModifier<0.95
end
local function byCount(map,name)
	map[name]=(map[name] or 0)+1
end
local function inspectedMesh(mesh, role)
	local names, exact, near = {}, {}, {}
	for _, item in mesh:GetDescendants() do
		if item:IsA("Bone") then
			local name=item.Name:lower()
			byCount(names,item.Name)
			if skeleton[name] then byCount(exact,name) end
			local compact=name:gsub("[^%w]", "")
			if compact:match("^upperarm") or compact:match("^lowerarm") or compact:match("^thigh")
				or compact:match("^calf") or compact:match("^pelvis") or compact:match("^spine") or compact:match("^root") then
				byCount(near,item.Name)
			end
		end
	end
	local printed, truncated=namesOf(names)
	local nearNames,nearTruncated=namesOf(near)
	local pair = if role=="arms" then exact.upperarm_l==1 and exact.upperarm_r==1
		elseif role=="legs" then exact.thigh_l==1 and exact.thigh_r==1 else nil
	return {
		name=mesh.Name, visible=visible(mesh), meshContent=mesh.MeshId~="", exact=exact,
		uniqueSameMeshPair=pair, originalBoneNames=printed, boneNamesTruncated=truncated,
		jointLikeNames=nearNames, jointLikeNamesTruncated=nearTruncated,
	}
end
local function inspectSource(obj, role)
	local out={baseParts=0,visibleParts=0,renderableMeshParts=0,meshes={},sourceBones={},bytesOrRightsNotTested=true}
	if not obj then
		out.status=if settled then "MISSING_AFTER_LOADER_SETTLED" else "NOT_REPLICATED_YET"
		return out
	end
	out.class=obj.ClassName
	local named={}
	for _, child in obj:GetDescendants() do
		if child:IsA("BasePart") then
			out.baseParts+=1
			if visible(child) then out.visibleParts+=1 end
			if child:IsA("MeshPart") then
				if visible(child) and child.MeshId~="" then out.renderableMeshParts+=1 end
				if #out.meshes<MAX_MESH_ROWS then table.insert(out.meshes,inspectedMesh(child,role))
				else out.meshRowsTruncated=true end
			end
		elseif child:IsA("Bone") then byCount(named,child.Name) end
	end
	out.sourceBones,out.sourceBoneNamesTruncated=namesOf(named)
	if not (obj:IsA("Model") or obj:IsA("Accessory")) then out.status="UNSUPPORTED_TEMPLATE_CLASS"
	elseif out.baseParts>12 then out.status="NATIVE_SOURCE_OVER_12_PARTS"
	elseif out.visibleParts==0 then out.status="NO_VISIBLE_TEMPLATE_PARTS"
	elseif obj:IsA("Accessory") then
		local h=obj:FindFirstChild("Handle")
		out.status=if h and h:IsA("BasePart") and out.baseParts==1 and math.min(h.Size.X,h.Size.Y,h.Size.Z)>=0.01
			then "SOURCE_GEOMETRY_ONLY" else "NATIVE_ACCESSORY_HANDLE_INVALID"
	else
		local _,bounds=obj:GetBoundingBox()
		local scale=obj:GetScale()
		out.bounds={bounds.X,bounds.Y,bounds.Z}
		out.status=if math.min(bounds.X,bounds.Y,bounds.Z)>=0.01 and math.max(bounds.X,bounds.Y,bounds.Z)<math.huge
			and scale>0 and scale<math.huge then "SOURCE_GEOMETRY_ONLY" else "NATIVE_MODEL_BOUNDS_INVALID"
	end
	return out
end
local function matches(model, spec)
	local profile=tostring(model:GetAttribute("NpcAssetProfile") or "")
	if spec[3]=="top" then
		return model:GetAttribute("AppearanceGender")==spec[4] or profile:match("_(%a+)$")==spec[4]
	end
	if spec[2]==118468524438785 then
		-- The peasant sleeve source is shared by the equivalent male resident profiles.
		return profile=="citizen_male" or profile=="citizen_worker_male"
			or profile=="citizen_official_male" or profile=="citizen_artisan_male"
	elseif spec[3]=="arms" then
		-- These two ranger sources are used by both the guard and sailor variants.
		return profile==spec[4] or profile==spec[4]:gsub("_guard_","_sailor_")
	end
	return profile==spec[4] or profile==spec[4]:gsub("_guard_","_sailor_")
end
local function matchReason(model,spec)
	local issue=tostring(model:GetAttribute("OutfitMissing") or "")
	local target=if spec[3]=="top" then "regional_upper_britain:" else spec[1]..":"
	for reason in issue:gmatch("[^,]+") do if reason:sub(1,#target)==target then return reason end end
	return nil
end
local function qualifiedResidents(spec)
	local hits, others, total = {}, {}, 0
	for _,m in scene:GetDescendants() do
		if m:IsA("Model") and not m:GetAttribute("AnimalSpecies") and m:GetAttribute("AppearanceCulture")=="britain"
			and m:GetAttribute("RigType")=="R15" and m:FindFirstChildOfClass("Humanoid") and (matchReason(m,spec) or matches(m,spec)) then
			total+=1
			if matchReason(m,spec) then table.insert(hits,m) else table.insert(others,m) end
		end
	end
	for _,m in others do if #hits>=MAX_R15_SAMPLES then break end; table.insert(hits,m) end
	while #hits>MAX_R15_SAMPLES do table.remove(hits) end
	return hits,total
end
local function jointOwner(attachment)
	return attachment and attachment.Parent and attachment.Parent.Name or nil
end
local function inspectLegPath(source,model,activeId)
	local rows={}
	local thigh=model:FindFirstChild("LeftUpperLeg")
	local calf=model:FindFirstChild("LeftLowerLeg")
	local hips=model:FindFirstChild("LowerTorso")
	for _,mesh in source:GetDescendants() do
		if mesh:IsA("MeshPart") and visible(mesh) and #rows<MAX_MESH_ROWS then
			local srcThigh=P.residentNamedBone(mesh,"thigh_l",true)
			local direct=srcThigh and P.residentNamedBone(srcThigh,"calf_l",false)
			local nested=srcThigh and P.residentNamedBone(srcThigh,"calf_l",true)
			local direction=srcThigh and P.residentPantsRestDirection(activeId,srcThigh,direct)
			table.insert(rows,{
				mesh=mesh.Name, exactThigh=srcThigh~=nil, thighParentClass=srcThigh and srcThigh.Parent and srcThigh.Parent.ClassName,
				directCalf=direct~=nil, nestedCalf=nested~=nil, usableRestDirection=direction~=nil,
				leftHipOwner=jointOwner(P.residentJointAttachment(thigh,"LeftHip",hips)),
				leftKneeOwner=jointOwner(P.residentJointAttachment(thigh,"LeftKnee",calf)),
			})
		end
	end
	return rows
end
local report={
	status="OBSERVATION_ONLY_NOT_NATIVE_FIT_PASS", port="london", loaderSettled=settled, peopleTemplates=people and #people:GetChildren() or 0,
	tier=scene:GetAttribute("CityDisplayTier"), cases={},
}
for _,spec in CASES do
	local key,resolved=spec[1],ids["People/"..spec[1]]
	local row={key=key,expectedId=spec[2],activeId=resolved or false,role=spec[3],samples={}}
	local sample,total=qualifiedResidents(spec)
	row.matchingResidents=total
	if resolved~=spec[2] then row.source={status="EXACT_REGISTERED_ID_CHANGED"}
	else
		local source=people and people:FindFirstChild(key)
		row.source=inspectSource(source,spec[3])
		for _,m in sample do
			local mounted=m:FindFirstChild("R15Asset_"..key.."_UpperTorso")
			local sampleRow={profile=m:GetAttribute("NpcAssetProfile"),profession=m:GetAttribute("AppearanceProfession"),
				reportedIssue=matchReason(m,spec),mountedExactSlot=mounted~=nil}
			if mounted then sampleRow.mountedSource=inspectSource(mounted,spec[3]).status end
			if source and source:IsA("Model") and spec[3]~="top" then
				-- These production functions only read; do not mount or reposition either model.
				local fit, reason=P.residentSectionFit(source,m,spec[3])
				sampleRow.sectionFrame=if fit then "FRAME_PRECONDITION_ONLY" else reason
				if spec[3]=="legs" then sampleRow.leftLeg=inspectLegPath(source,m,resolved) end
			end
			table.insert(row.samples,sampleRow)
		end
	end
	table.insert(report.cases,row)
end
local result="LONDON_R15_SOURCE_AND_JOINT_EVIDENCE "..http:JSONEncode(report)
print(result)
return result

-- Shared rendering-side retargeter for skinned captain garments.
-- Callers own the approved asset, model fit, lifetime and visible coverage decisions.
-- Capture only after aligning the garment. Apply on the viewing client.
local Skin = {}
local targets = {
		Root = "HumanoidRootPart", LowerTorso = "LowerTorso", UpperTorso = "UpperTorso", Head = "Head", CaptainSpainWardrobe_Root = "HumanoidRootPart",
 LeftUpperArm = "LeftUpperArm", LeftLowerArm = "LeftLowerArm", RightUpperArm = "RightUpperArm", RightLowerArm = "RightLowerArm",
 LeftUpperLeg = "LeftUpperLeg", LeftLowerLeg = "LeftLowerLeg", RightUpperLeg = "RightUpperLeg", RightLowerLeg = "RightLowerLeg",
}
local elbows = {LeftElbowCorrective = "LeftUpperArm", RightElbowCorrective = "RightUpperArm"}
targets.LeftElbowCorrective = "LeftLowerArm"
targets.RightElbowCorrective = "RightLowerArm"
local nativePivot={
 LeftUpperArm="LeftShoulderRigAttachment", RightUpperArm="RightShoulderRigAttachment",
 LeftLowerArm="LeftElbowRigAttachment", RightLowerArm="RightElbowRigAttachment",
 LeftUpperLeg="LeftHipRigAttachment", RightUpperLeg="RightHipRigAttachment",
 LeftLowerLeg="LeftKneeRigAttachment", RightLowerLeg="RightKneeRigAttachment",
}
local motionTargets = {LeftLowerArm=true, RightLowerArm=true, LeftLowerLeg=true, RightLowerLeg=true}
-- The garment is already aligned and root-welded; do not weld individual sleeves to limbs as well.
-- neutral maps body parts to their rest frames relative to HumanoidRootPart.
function Skin.capture(garment, character, neutral, useNativePivots)
 local root = character:FindFirstChild("HumanoidRootPart")
 if not root or not root:IsA("BasePart") then return nil, "missing root" end
 local rows, byBone, seen = {}, {}, {}
 for _, bone in garment:GetDescendants() do
  if not bone:IsA("Bone") then continue end
  local name = targets[bone.Name]
  local body = name and character:FindFirstChild(name)
  if not body or not body:IsA("BasePart") or neutral[body] == nil then return nil, "missing rest target " .. bone.Name end
  local parent, frame, depth = bone.Parent, bone.CFrame, 0
  while parent and parent:IsA("Bone") do
   frame = parent.CFrame * frame
   depth += 1
   parent = parent.Parent
  end
  if not parent or not parent:IsA("BasePart") then return nil, "bone " .. bone.Name .. " parent=" .. (parent and (parent.ClassName .. ":" .. parent.Name) or "nil") end
  local offset = neutral[body]:ToObjectSpace(root.CFrame:ToObjectSpace(parent.CFrame * frame))
  local row = {bone = bone, mesh = parent, body = body, offset = offset, depth = depth}
  local upperName = elbows[bone.Name]
  if upperName then
   local upper = character:FindFirstChild(upperName)
   if not upper or neutral[upper] == nil then return nil, "missing elbow corrective upper arm" end
   row.upper = upper
   row.upperOffset = neutral[upper]:ToObjectSpace(root.CFrame:ToObjectSpace(parent.CFrame * frame))
  end
  if useNativePivots then
   local pivotName = nativePivot[name]
   if pivotName then
    local joint = body:FindFirstChild(pivotName)
    if not joint or not joint:IsA("Attachment") then return nil, "missing official pivot " .. pivotName end
    row.joint = joint
   end
   row.useNativePivots = true
  end
  byBone[bone] = row
  seen[name] = true
  table.insert(rows, row)
 end
 for name in motionTargets do if not seen[name] then return nil, "missing articulation " .. name end end
 table.sort(rows, function(a, b) return a.depth < b.depth end)
 for _, row in rows do
  row.parent = byBone[row.bone.Parent]
  if row.depth > 0 and not row.parent then return nil, "missing parent bone" end
 end
 return rows
end
-- Invoke on each viewing client after body animation. Roblox does not replicate Bone.Transform.
function Skin.apply(rows, frameAt)
 for _, row in rows do
  row.world = nil
  local bone = row.bone
  if not bone.Parent or not row.body.Parent then continue end
  local frame = if row.parent then row.parent.world else row.mesh.CFrame
  if not frame then continue end
  row.world = row.body.CFrame * row.offset
  if row.upper and row.upper.Parent then
   row.world = (row.upper.CFrame * row.upperOffset):Lerp(row.world, 0.5)
  end
  local bindWorld = frame * bone.CFrame
  if row.useNativePivots then
   local goal = bindWorld
   if row.joint then
    local delta = row.joint.WorldPosition - bindWorld.Position
    if delta.Magnitude > 1.25 then delta = delta.Unit * 1.25 end
    goal = frameAt(bindWorld.Position + delta) * row.world.Rotation
    if row.cuffLocal and row.wrist and row.wrist.Parent and row.joint.Parent then
     local axis = row.wrist.WorldPosition - row.joint.WorldPosition
     if axis.Magnitude > 0.05 then
      local target = row.wrist.WorldPosition - axis.Unit * 0.18
      local gap = target - goal:PointToWorldSpace(row.cuffLocal)
      if gap.Magnitude > 0.55 then gap = gap.Unit * 0.55 end
      goal = frameAt(goal.Position + gap) * goal.Rotation
     end
    end
    bone.Transform = bindWorld:ToObjectSpace(goal)
   else
    bone.Transform = bindWorld:ToObjectSpace(row.world).Rotation
   end
   row.world = bindWorld * bone.Transform
  else
   bone.Transform = bindWorld:ToObjectSpace(row.world)
  end
 end
end
-- The caller supplies an already approved, aligned clone, not an AssetId sent by a player.
-- A native import must keep the single carrier and its original piece-to-carrier Motor6Ds.
-- The caller owns preload, Skin.capture, parenting, playback and fallback visibility.
function Skin.attachNativeImport(garment, avatarRoot, expectedMeshCount, create)
 if not garment:IsA("Model") or garment.Parent or not avatarRoot:IsA("BasePart") or not avatarRoot.Parent then
  return nil, "missing detached garment or avatar root"
 end
 local carrier = garment.PrimaryPart
 if not carrier or carrier.Name ~= "RootPart" or carrier:IsA("MeshPart") or carrier.Transparency < 0.99 then
  return nil, "missing invisible native carrier"
 end
 local rootBone = carrier:FindFirstChild("Root")
 if not rootBone or not rootBone:IsA("Bone") then return nil, "missing native root bone" end

 local pieces, links, pieceCount = {}, {}, 0
 for _, node in garment:GetDescendants() do
  if node:IsA("MeshPart") then
   if not node.HasSkinnedMesh or node.MeshId == "" or node.Transparency >= 0.99 then
    return nil, "missing active skinned geometry"
   end
   pieces[node] = true
   pieceCount += 1
  elseif node:IsA("Motor6D") then
   local part = node.Part1
   if node.Part0 ~= carrier or not part or not part:IsA("MeshPart") or not part:IsDescendantOf(garment) or links[part] then
    return nil, "invalid native garment joint"
   end
   links[part] = node
  elseif node:IsA("BasePart") and node ~= carrier
   or node:IsA("LuaSourceContainer") or node:IsA("JointInstance") or node:IsA("Constraint")
   or node:IsA("WeldConstraint") or node:IsA("Humanoid") or node:IsA("Animator") then
   return nil, "unexpected garment object"
  end
 end
 if pieceCount == 0 or pieceCount ~= expectedMeshCount then return nil, "unexpected skinned piece count" end
 for piece in pieces do
  if not links[piece] then return nil, "missing imported garment joint" end
 end

 -- Preserve the imported joint graph and C1. Rebase C0 after the caller's fit adjustment.
 for piece, joint in links do
  joint.C0 = carrier.CFrame:ToObjectSpace(piece.CFrame) * joint.C1
 end
 local weld = create("Weld")
 weld.Part0, weld.Part1 = avatarRoot, carrier
 weld.C0 = avatarRoot.CFrame:ToObjectSpace(carrier.CFrame)
 weld.Parent = carrier
 local function prepare(part)
  part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
  part.Massless = true
  part.Anchored = false
 end
 prepare(carrier)
 for piece in pieces do prepare(piece) end
 return weld
end

return Skin

local Skin = {}
local targets = {
 Root = "HumanoidRootPart", LowerTorso = "LowerTorso", UpperTorso = "UpperTorso", Head = "Head",
 LeftUpperArm = "LeftUpperArm", LeftLowerArm = "LeftLowerArm", RightUpperArm = "RightUpperArm", RightLowerArm = "RightLowerArm",
 LeftUpperLeg = "LeftUpperLeg", LeftLowerLeg = "LeftLowerLeg", RightUpperLeg = "RightUpperLeg", RightLowerLeg = "RightLowerLeg",
}
local motionTargets = {LeftLowerArm=true, RightLowerArm=true, LeftLowerLeg=true, RightLowerLeg=true}
-- The garment is already aligned and root-welded; do not weld individual sleeves to limbs as well.
-- neutral maps body parts to their rest frames relative to HumanoidRootPart.
function Skin.capture(garment, character, neutral)
 local root = character:FindFirstChild("HumanoidRootPart")
 if not root or not root:IsA("BasePart") then return nil, "missing root" end
 local rows, byBone, seen = {}, {}, {}
 for _, bone in garment:GetDescendants() do
  if not bone:IsA("Bone") then continue end
  local name = targets[bone.Name]
  local body = name and character:FindFirstChild(name)
  if not body or not body:IsA("BasePart") or typeof(neutral[body]) ~= "CFrame" then return nil, "missing rest target " .. bone.Name end
  local parent, frame, depth = bone.Parent, bone.CFrame, 0
  while parent and parent:IsA("Bone") do
   frame = parent.CFrame * frame
   depth += 1
   parent = parent.Parent
  end
  if not parent or not parent:IsA("BasePart") then return nil, "bone " .. bone.Name .. " parent=" .. (parent and (parent.ClassName .. ":" .. parent.Name) or "nil") end
  local offset = neutral[body]:ToObjectSpace(root.CFrame:ToObjectSpace(parent.CFrame * frame))
  local row = {bone = bone, mesh = parent, body = body, offset = offset, depth = depth}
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
function Skin.apply(rows)
 for _, row in rows do
  row.world = nil
  local bone = row.bone
  if not bone.Parent or not row.body.Parent then continue end
  local frame = if row.parent then row.parent.world else row.mesh.CFrame
  if not frame then continue end
  row.world = row.body.CFrame * row.offset
  bone.Transform = (frame * bone.CFrame):ToObjectSpace(row.world)
 end
end
return Skin


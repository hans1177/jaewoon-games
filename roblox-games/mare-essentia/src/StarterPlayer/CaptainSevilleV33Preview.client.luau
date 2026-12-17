-- Scoped Seville V37 starter outfit for the verified Roblox experience. Existing game apparel is the fallback.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() and not (game.GameId == 10775310508 and game.PlaceId == 73607605986189) then return end
local Skin = (function()
local Skin = {}
local targets = {
		Root = "HumanoidRootPart", LowerTorso = "LowerTorso", UpperTorso = "UpperTorso", Head = "Head", CaptainSpainWardrobe_Root = "HumanoidRootPart",
 LeftUpperArm = "LeftUpperArm", LeftLowerArm = "LeftLowerArm", RightUpperArm = "RightUpperArm", RightLowerArm = "RightLowerArm",
 LeftUpperLeg = "LeftUpperLeg", LeftLowerLeg = "LeftLowerLeg", RightUpperLeg = "RightUpperLeg", RightLowerLeg = "RightLowerLeg",
}
local elbows = {LeftElbowCorrective = "LeftUpperArm", RightElbowCorrective = "RightUpperArm"}
targets.LeftElbowCorrective = "LeftLowerArm"
targets.RightElbowCorrective = "RightLowerArm"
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
  local upperName = elbows[bone.Name]
  if upperName then
   local upper = character:FindFirstChild(upperName)
   if not upper or typeof(neutral[upper]) ~= "CFrame" then return nil, "missing elbow corrective upper arm" end
   row.upper = upper
   row.upperOffset = neutral[upper]:ToObjectSpace(root.CFrame:ToObjectSpace(parent.CFrame * frame))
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
function Skin.apply(rows)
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
  bone.Transform = (frame * bone.CFrame):ToObjectSpace(row.world)
 end
end
return Skin

end)()
local rest = {
 Head = CFrame.new(-4.294514670429428e-05, 1.5612288748999998, -0.015792727500000003),
 LeftFoot = CFrame.new(-0.411422252785, -2.8693815430000003, -0.0493353),
 LeftHand = CFrame.new(-1.3410141464, -1.0296796374700001, 0.032271116970000006),
 LeftLowerArm = CFrame.new(-1.3570096489, -0.48867070347000013, 0.028783442470000007),
 LeftLowerLeg = CFrame.new(-0.411454200785, -2.186102506, -0.013410448999999998),
 LeftUpperArm = CFrame.new(-1.3739213940000001, 0.46948826652999986, 0.028783800100000003),
 LeftUpperLeg = CFrame.new(-0.411454141185, -1.390620287, -0.0134103),
 LowerTorso = CFrame.new(-0.0006837844849999916, -0.807924475, -0.0308887959),
 RightFoot = CFrame.new(0.41155070081499995, -2.8693815440000003, -0.0493361941),
 RightHand = CFrame.new(1.3410141479, -1.02967966028, 0.03227111319999999),
 RightLowerArm = CFrame.new(1.3568009149, -0.4885566792800001, 0.028783483399999997),
 RightLowerLeg = CFrame.new(0.41145420081499995, -2.186102506, -0.013410329800000002),
 RightUpperArm = CFrame.new(1.37371266, 0.4696023497199999, 0.028783498299999995),
 RightUpperLeg = CFrame.new(0.41145414121499996, -1.390620287, -0.0134102404),
 UpperTorso = CFrame.new(-3.962559095461306e-17, 0.2211115399, -0.0244092345),
 HumanoidRootPart = CFrame.new(0.0, 0.0, 0.0),
}


local player = game:GetService("Players").LocalPlayer
local rs = game:GetService("ReplicatedStorage")
local provider = game:GetService("ContentProvider")
local assets = rs:WaitForChild("MareAssets")
local people = assets:WaitForChild("People")
local assetIds = require(rs.Shared.AssetIds)
local sourceKey = "captain_source_spain_v37"
local registeredId = assetIds["People/" .. sourceKey]
-- Coverage is valid only for this exact garment and matching registered footwear.
if registeredId ~= 87425917944754 then return end
local coveredBodyParts = {
 "UpperTorso", "LowerTorso",
 "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
 "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
 "LeftFoot", "RightFoot",
}
local shoeDefinitions = {
 {name = "CaptainLeftShoe", key = "captain_spain_shoe_left", id = 123382888297287},
 {name = "CaptainRightShoe", key = "captain_spain_shoe_right", id = 119558713041527},
}
local requiredShoePieces = {["Footwear upper"] = true, ["Footwear sole"] = true, ["Woven instep binding"] = true}
local function readShoes(character)
 local instances, meshes = {}, {}
 for i, spec in ipairs(shoeDefinitions) do
  local shoe = character:FindFirstChild(spec.name)
  if not shoe or shoe:GetAttribute("CaptainSlotKey") ~= spec.key
   or shoe:GetAttribute("RegisteredAssetId") ~= spec.id then return nil end
  local found = {}
  for _, piece in ipairs(shoe:GetDescendants()) do
   if piece:IsA("MeshPart") and piece.MeshId ~= "" and piece.Transparency < 1 and requiredShoePieces[piece.Name] then
    if found[piece.Name] then return nil end
    found[piece.Name] = true
    table.insert(meshes, piece)
   end
  end
  for name in requiredShoePieces do if not found[name] then return nil end end
  instances[i] = shoe
 end
 return instances, meshes
end
local function restoreCoverage(under)
 for part, previous in under do
  if part.Parent and part.Transparency == 1 then part.Transparency = previous end
 end
 table.clear(under)
end
local live, pending, lastAttempt

local function eligible(character, old)
 return character and player.Character == character and character.Parent and old and old.Parent == character
  and character:GetAttribute("CaptainSevilleV33Pilot") == true
  and character:GetAttribute("MareOfficialRigJoints") == 52
  and old:GetAttribute("CaptainSourceKey") == "captain_source_spain"
  and old:GetAttribute("RegisteredAssetId") == 70900542964633
end

local function release()
 if not live then return end
 live.frame:Disconnect()
 restoreCoverage(live.under)
 for part, transparency in live.hidden do
  if part.Parent and part.LocalTransparencyModifier == 1 then part.LocalTransparencyModifier = transparency end
 end
 live.garment:Destroy()
 live = nil
end

local function mount(character, old, source)
 local root = character:FindFirstChild("HumanoidRootPart")
 local human = character:FindFirstChildOfClass("Humanoid")
 if not root or not root:IsA("BasePart") or not human then return end
 local garment = source:Clone()
 garment.Name = "CaptainSevilleV33Preview"
 local pieces, parts, hidden, neutral, welds, under = {}, {}, {}, {}, {}, {}
 local covered = {}
 for _, name in ipairs(coveredBodyParts) do
  local body = character:FindFirstChild(name)
  if not body or not body:IsA("BasePart") then garment:Destroy(); return end
  table.insert(covered, body)
 end
 for name, restFrame in rest do
  local part = character:FindFirstChild(name)
  if not part or not part:IsA("BasePart") then garment:Destroy(); return end
  neutral[part] = restFrame
 end
 for _, node in garment:GetDescendants() do
  if node:IsA("LuaSourceContainer") or node:IsA("JointInstance") or node:IsA("Constraint")
   or node:IsA("Humanoid") or node:IsA("Animator") then
   node:Destroy()
  elseif node:IsA("BasePart") then
   node.Anchored = true
   node.Massless = true
   table.insert(parts, node)
   node.CanCollide, node.CanTouch, node.CanQuery = false, false, false
   if node:IsA("MeshPart") and node.MeshId ~= "" then
    local name = node.Name:lower()
    node.Color = if name:find("tailored linen front", 1, true) then Color3.fromRGB(223,208,179)
     elseif name:find("facing",1,true) or name:find("sphere",1,true) or name:find("shoulder wing",1,true) then Color3.fromRGB(211,173,124)
     else Color3.fromRGB(124,61,72)
    node.TextureID = ""
    for _, child in node:GetChildren() do if child:IsA("SurfaceAppearance") then child:Destroy() end end
    table.insert(pieces, node)
   end
  end
 end
 if #pieces ~= 15 then garment:Destroy(); return end
 local shoes, shoeMeshes = readShoes(character)
 if not shoes or not shoeMeshes then garment:Destroy(); return end
 local preload = table.clone(pieces)
 for _, shoeMesh in ipairs(shoeMeshes) do table.insert(preload, shoeMesh) end
 local function hasSameShoes()
  return shoes[1].Parent == character and shoes[2].Parent == character
 end
 local failed, loaded = false, 0
 local ok = pcall(provider.PreloadAsync, provider, preload, function(_, status)
  if status == Enum.AssetFetchStatus.Success then loaded += 1 else failed = true end
 end)
 if not ok or failed or loaded == 0 or not eligible(character, old) or not hasSameShoes() then garment:Destroy(); return end
 garment:ScaleTo(garment:GetScale() * 0.9927473900224172)
 -- The shelf may wrap the Model. Align by the shared skeleton base, not the container pivot.
 local skeleton, silhouette
 for _, node in garment:GetDescendants() do
  if node:IsA("Bone") and node.Name == "Root" and node.Parent:IsA("BasePart") then
   if skeleton then garment:Destroy(); return end
   skeleton = node.Parent
  elseif node:IsA("MeshPart") and node.Name:lower() == "spain silhouette" then
   silhouette = node
  end
 end
 if not skeleton or not silhouette then garment:Destroy(); return end
 local rootOffset = garment:GetPivot():ToObjectSpace(skeleton.CFrame)
 local function align() garment:PivotTo(root.CFrame * rootOffset:Inverse()) end
 align()
 local rows = Skin.capture(garment, character, neutral)
 if not rows or #rows ~= 11 then garment:Destroy(); return end
 local enteredAt, resetAt
 local function update()
  if not eligible(character, old) or not root.Parent or not hasSameShoes() then
   release()
   lastAttempt = nil
   return
  end
  local camera = workspace.CurrentCamera
  local walking = camera and camera.CameraType == Enum.CameraType.Custom
   and camera.CameraSubject == human and not root.Anchored
  if not walking then
   enteredAt, resetAt = nil, nil
   if garment.Parent then
    restoreCoverage(under)
    garment.Parent = nil
    for _, weld in welds do weld:Destroy() end
    table.clear(welds)
    for _, part in parts do part.Anchored = true end
    for part, transparency in hidden do if part.Parent then part.LocalTransparencyModifier = transparency end end
    table.clear(hidden)
   end
   return
  end
  local now = os.clock()
  enteredAt = enteredAt or now
  if now - enteredAt < 0.5 then return end
  if not resetAt then
   align()
   resetAt = now
   for _, row in rows do row.bone.Transform = CFrame.identity end
   local torso = character:FindFirstChild("UpperTorso")
   if not torso or (torso.Position - silhouette.Position).Magnitude > 1.5 then
    warn("CaptainSevilleV33Preview: registered torso is not aligned")
    release()
    return
   end
   -- One rigid connection to the avatar root for positioning; bones deform the cloth locally.
   -- Do not independently weld sleeves to moving limbs or reposition the model each frame.
   for _, part in parts do
    local weld = Instance.new("WeldConstraint")
    weld.Part0, weld.Part1 = root, part
    weld.Parent = part
    table.insert(welds, weld)
    part.Anchored = false
   end
   garment.Parent = character
   -- Leave hands, face, accessories, joints, and collision unchanged.
   -- Mask only redundant visible body surfaces covered in this specific V37 outfit.
   for _, body in ipairs(covered) do
    under[body] = body.Transparency
    body.Transparency = 1
   end
   for _, part in old:GetDescendants() do
    if part:IsA("MeshPart") then
     hidden[part] = part.LocalTransparencyModifier
     part.LocalTransparencyModifier = 1
    end
   end
  elseif now - resetAt >= 0.45 then
   Skin.apply(rows)
  end
 end
 -- Read the solved AnimationConstraint body poses, not the previous positions.
 live = {garment = garment, hidden = hidden, under = under, frame = RunService.PostSimulation:Connect(update)}
end

while script.Parent do
 local character = player.Character
 local old = character and character:FindFirstChild("CaptainOutfit")
 local source = people:FindFirstChild(sourceKey)
 if not eligible(character, old) then lastAttempt = nil end
 if not live and not pending and old ~= lastAttempt and eligible(character, old) and source and source:IsA("Model") and readShoes(character) then
  lastAttempt, pending = old, true
  task.spawn(function()
   local ok, problem = pcall(mount, character, old, source)
   pending = false
   if not ok then warn("CaptainSevilleV33Preview", problem) end
  end)
 end
 task.wait(0.5)
end
release()

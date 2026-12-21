-- Scoped Seville V37 starter outfit for the verified Roblox experience. Existing game apparel is the fallback.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() and not (game.GameId == 10775310508 and game.PlaceId == 73607605986189) then return end
local Skin = require(game:GetService("ReplicatedStorage").Shared.CaptainGarmentSkin)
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
local softKey = "captain_source_spain_v37_soft_motion"
local verifiedSoftId = 109728262550467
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
  local foot = character:FindFirstChild(if i == 1 then "LeftFoot" else "RightFoot")
  if not foot or not foot:IsA("BasePart") then return nil end
  local found = {}
  for _, piece in ipairs(shoe:GetDescendants()) do
   if piece:IsA("MeshPart") and piece.MeshId ~= "" and piece.Transparency < 1 and requiredShoePieces[piece.Name] then
    local joint = piece:FindFirstChildWhichIsA("WeldConstraint")
     or piece:FindFirstChildWhichIsA("Weld") or piece:FindFirstChildWhichIsA("Motor6D")
    if not joint or joint.Part0 ~= foot or joint.Part1 ~= piece or not joint.Enabled then return nil end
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
local function finishShoeLeather(meshes, snapshots)
 for _, piece in ipairs(meshes) do
  if piece.Name == "Footwear upper" and piece.Material == Enum.Material.Plastic
   and piece.TextureID == "" and not piece:FindFirstChildWhichIsA("SurfaceAppearance")
   and piece.Color == Color3.fromRGB(173,129,93) then
   local previous = piece.Color
   local tinted = previous:Lerp(Color3.fromRGB(85,54,35), 0.54)
   snapshots[piece] = {previous, tinted}
   piece.Color = tinted
  end
 end
end

local function restoreShoeLeather(snapshots)
 for piece, colors in snapshots do
  if piece.Parent and piece.Color == colors[2] then piece.Color = colors[1] end
 end
 table.clear(snapshots)
end

local live, pending, lastAttempt

local function eligible(character, old)
 local portrait = character and character:GetAttribute("CaptainDesiredPortrait")
 return character and player.Character == character and character.Parent and old and old.Parent == character
  and character:GetAttribute("CaptainSevilleV33Pilot") == true
  and type(portrait) == "string" and portrait:match("^hv2:spain:0[1-6]$")
  and character:GetAttribute("MareOfficialRigJoints") == 52
  and old:GetAttribute("CaptainSourceKey") == "captain_source_spain"
  and old:GetAttribute("RegisteredAssetId") == 70900542964633
end

local function release()
 if not live then return end
 live.frame:Disconnect()
 live.releaseSoft()
 restoreCoverage(live.under)
 restoreCoverage(live.hidden)
 restoreShoeLeather(live.shoeColors)
 live.character:SetAttribute("MareSevilleRegionalShoesReady", nil)
 live.character:SetAttribute("MareSevilleRegionalBodyReady", nil)
 live.garment:Destroy()
 live = nil
end

-- The registered V37 source uses these three standalone TextureIDs (not SurfaceAppearance).
local originalMapIds = {
 ["rbxassetid://135672695749624"] = true, -- dyed garment
 ["rbxassetid://107420948245456"] = true, -- linen
 ["rbxassetid://123573054866078"] = true, -- trim
}
local function fetchOriginalMaps()
 local probes, seen = {}, {}
 local failed = false
 local ok = pcall(function()
  for uri in originalMapIds do
   local probe = Instance.new("Decal")
   table.insert(probes, probe)
   probe.ColorMapContent = Content.fromUri(uri)
  end
  provider:PreloadAsync(probes, function(contentId, status)
   local id = tostring(contentId):match("^rbxassetid://(%d+)$") or tostring(contentId):match("[?&]id=(%d+)")
   if id then seen["rbxassetid://" .. id] = status end
   if status ~= Enum.AssetFetchStatus.Success then failed = true end
  end)
 end)
 for _, probe in probes do probe:Destroy() end
 if not ok or failed then return false end
 for uri in originalMapIds do
  if seen[uri] ~= Enum.AssetFetchStatus.Success then return false end
 end
 return true
end

local function mount(character, old, source)
 local root = character:FindFirstChild("HumanoidRootPart")
 local human = character:FindFirstChildOfClass("Humanoid")
 if not root or not root:IsA("BasePart") or not human then return end
 local garment = source:Clone()
 garment.Name = "CaptainSevilleV33Preview"
 local pieces, parts, hidden, neutral, welds, under = {}, {}, {}, {}, {}, {}
 local covered = {}
 local originalMaterials, sourceMaps = {}, {}
 local compatibleMaps = true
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
    local uri = node.TextureID
    if originalMapIds[uri] and not node:FindFirstChildOfClass("SurfaceAppearance") then
     originalMaterials[node] = { uri = uri, color = node.Color,
      material = if node.Material == Enum.Material.Fabric then Enum.Material.SmoothPlastic else node.Material }
     sourceMaps[uri] = true
    else
     compatibleMaps = false
    end
    if node.Material == Enum.Material.Fabric then node.Material = Enum.Material.SmoothPlastic end
    local name = node.Name:lower()
    node.Color = if name:find("tailored linen front", 1, true) then Color3.fromRGB(223,208,179)
     elseif name:find("facing",1,true) or name:find("sphere",1,true) then Color3.fromRGB(211,173,124)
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
 local shoeReady = {}
 for _, piece in shoeMeshes do shoeReady[piece.MeshId] = false end
 local ok = pcall(provider.PreloadAsync, provider, preload, function(uri, status)
  local id = tostring(uri):match("^rbxassetid://(%d+)$") or tostring(uri):match("[?&]id=(%d+)")
  local key = id and "rbxassetid://" .. id
  if key and shoeReady[key] ~= nil then shoeReady[key] = status == Enum.AssetFetchStatus.Success end
  if status == Enum.AssetFetchStatus.Success then loaded += 1 else failed = true end
 end)
 if not ok or failed or loaded == 0 or not eligible(character, old) or not hasSameShoes() then garment:Destroy(); return end
 for _, ready in shoeReady do if not ready then garment:Destroy(); return end end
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
 local mapsReady, mapsApplied = false, false
 if compatibleMaps and sourceMaps["rbxassetid://135672695749624"]
  and sourceMaps["rbxassetid://107420948245456"] and sourceMaps["rbxassetid://123573054866078"] then
  local requestedAt = os.clock()
  task.spawn(function()
   -- Do not block the already colored garment or apply a long-stale result.
   mapsReady = fetchOriginalMaps() and os.clock() - requestedAt <= 8
  end)
 end
 local shoeColors = {}
 local enteredAt, resetAt
 local coveredReady=false
 local soft, softAttempt, softGeneration = nil, nil, 0
 local function releaseSoft()
  softGeneration += 1
  softAttempt = nil
  if not soft then return end
  local current = soft
  soft = nil
  current.model:Destroy()
  restoreCoverage(current.hidden)
 end

 local function softMotionPortrait()
  local portrait = character:GetAttribute("CaptainDesiredPortrait")
  return portrait == "hv2:spain:01" or portrait == "hv2:spain:02" or portrait == "hv2:spain:03"
 end

 local function trySoft()
  if not verifiedSoftId or assetIds["People/" .. softKey] ~= verifiedSoftId
   or not softMotionPortrait() then return end
  local approved = people:FindFirstChild(softKey)
  if not approved or not approved:IsA("Model") or approved == softAttempt then return end
  softAttempt = approved
  local generation = softGeneration
  task.spawn(function()
   local revised = approved:Clone()
   local accepted = false
   local ok, reason = pcall(function()
    local revisedCarrier, revisedSilhouette
    local meshes = {}
    for _, node in revised:GetDescendants() do
     if node:IsA("Bone") and node.Name == "Root" and node.Parent:IsA("BasePart") then
      assert(not revisedCarrier, "duplicate native carrier")
      revisedCarrier = node.Parent
     elseif node:IsA("MeshPart") then
      table.insert(meshes, node)
      if node.Name:lower() == "spain silhouette" then revisedSilhouette = node end
      if node.Material == Enum.Material.Fabric then node.Material = Enum.Material.SmoothPlastic end
     elseif node:IsA("LuaSourceContainer") or node:IsA("AnimationController")
      or node:IsA("Animator") or node:IsA("Humanoid") then
      node:Destroy()
     end
    end
    assert(revisedCarrier and revisedSilhouette and #meshes == 15, "incomplete native garment")
    revised.PrimaryPart = revisedCarrier
    local requiredContent, readyContent = {}, {}
    local function requiredId(uri)
     return tostring(uri):match("^rbxassetid://(%d+)$") or tostring(uri):match("[?&]id=(%d+)")
    end
    for _, mesh in ipairs(meshes) do
     local meshId = requiredId(mesh.MeshId)
     assert(meshId, "native garment mesh lacks a Roblox content ID")
     requiredContent[meshId] = true
     local textureId = requiredId(mesh.TextureID)
     if textureId then requiredContent[textureId] = true end
    end
    local failed = false
    provider:PreloadAsync(meshes, function(uri, status)
     local id = requiredId(uri)
     if status ~= Enum.AssetFetchStatus.Success then failed = true
     elseif id then readyContent[id] = true end
    end)
    for id in requiredContent do
     assert(readyContent[id], "native garment content did not finish loading: " .. id)
    end
    assert(not failed, "native garment content did not load")
    if generation ~= softGeneration or not coveredReady or not live or live.garment ~= garment
     or garment.Parent ~= character or not eligible(character, old) or not hasSameShoes()
     or not softMotionPortrait() then return end
    local scale = silhouette.Size.Y / revisedSilhouette.Size.Y
    assert(scale > .8 and scale < 1.2, "native garment scale mismatch")
    revised:ScaleTo(revised:GetScale() * scale)
    revised:PivotTo(skeleton.CFrame * revisedCarrier.CFrame:ToObjectSpace(revised:GetPivot()))
    assert((revisedSilhouette.Position - silhouette.Position).Magnitude < .25, "native garment fit mismatch")
    local revisedRows = Skin.capture(revised, character, neutral)
    assert(revisedRows and #revisedRows == 11, "incomplete native garment bones")
    local joint, issue = Skin.attachNativeImport(revised, root, 15, Instance.new)
    assert(joint, issue)
    Skin.apply(revisedRows)
    local shoulderPortrait = character:GetAttribute("CaptainDesiredPortrait")
    if shoulderPortrait == "hv2:spain:02" then
     -- InitialPoses repeats the mesh names. Use only the actual rendered MeshParts.
     for _, wing in ipairs(meshes) do
      if wing.Name == "Separate doublet shoulder wing" or wing.Name == "Separate doublet shoulder wing.001" then
       local finish = wing:FindFirstChildOfClass("SurfaceAppearance")
       if finish then
        local tone = finish.Color
        finish.Color = Color3.new(tone.R * .81, tone.G * .76, tone.B * .71)
       elseif requiredId(wing.TextureID) == "123573054866078" then
        -- This legacy texture overrides MeshPart.Color. Use an antique-gold finish
        -- only on the two F02 clone pieces; leave the registered source untouched.
        wing.TextureID = ""
        wing.Color = Color3.fromRGB(142, 102, 54)
       end
      end
     end
    elseif shoulderPortrait == "hv2:spain:03" then
     local left = revised:FindFirstChild("Separate doublet shoulder wing", true)
     local right = revised:FindFirstChild("Separate doublet shoulder wing.001", true)
     if left and right and left:IsA("MeshPart") and right:IsA("MeshPart") then
      -- Keep the authored gold texture and geometry; reduce only the broad shoulder highlight.
      for _, wing in {left, right} do
       local tint = wing.Color
       wing.Color = Color3.new(tint.R * .81, tint.G * .76, tint.B * .71)
      end
     end
    end
    local previous = {}
    revised.Name = "CaptainSevilleSoftMotion"
    revised.Parent = character
    for _, item in pieces do
     previous[item] = item.Transparency
     item.Transparency = 1
    end
    soft = {model = revised, rows = revisedRows, hidden = previous}
    accepted = true
    print("[CaptainSevilleV37] SOFT_MOTION_READY", verifiedSoftId, #meshes)
   end)
   if not accepted then revised:Destroy() end
   if not ok then warn("[CaptainSevilleV37] SOFT_MOTION_FALLBACK", verifiedSoftId, reason) end
  end)
 end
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
   if coveredReady or softAttempt then releaseSoft() end
   enteredAt, resetAt, coveredReady = nil, nil, false
   if garment.Parent then
    restoreCoverage(under)
    restoreCoverage(hidden)
    restoreShoeLeather(shoeColors)
    character:SetAttribute("MareSevilleRegionalShoesReady", nil)
    character:SetAttribute("MareSevilleRegionalBodyReady", nil)
    garment.Parent = nil
    for _, weld in welds do weld:Destroy() end
    table.clear(welds)
    for _, part in parts do part.Anchored = true end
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
  elseif now - resetAt >= 0.45 then
   if soft and not softMotionPortrait() then releaseSoft() end
   if soft and (soft.model.Parent ~= character or not pcall(Skin.apply, soft.rows)) then
    local attempted = softAttempt
    releaseSoft()
    softAttempt = attempted
   end
   if not soft and not pcall(Skin.apply, rows) then release();return end
   if not coveredReady then
    for _, part in pieces do
     if not part:IsDescendantOf(garment) or part.Transparency>=.95 or part.LocalTransparencyModifier>=.95
      or (part.Position-root.Position).Magnitude>12 then
      warn("[CaptainSevilleV37] FIT_REJECTED",part.Name)
      release()
      return
     end
    end
    -- Common owns LocalTransparencyModifier of the old outfit; this preview owns Transparency.
    -- The common torso/legs remain mounted for rollback; shoes, bonnet, hair and hands are untouched.
    for _, body in covered do under[body]=body.Transparency;body.Transparency=1 end
    for _, part in old:GetDescendants() do
     if part:IsA("MeshPart") then hidden[part]=part.Transparency;part.Transparency=1 end
    end
    finishShoeLeather(shoeMeshes, shoeColors)
    coveredReady=true
    -- The two exact original shoes were successfully prefetched and are still attached.
    character:SetAttribute("MareSevilleRegionalShoesReady", true)
    character:SetAttribute("MareSevilleRegionalBodyReady",true)
    print("[CaptainSevilleV37] REGIONAL_BODY_READY",registeredId,#pieces)
   end
   trySoft()
   if mapsReady and not mapsApplied and garment.Parent == character then
    for part in originalMaterials do
     if not part:IsDescendantOf(garment) then return end
    end
    for part, appearance in originalMaterials do
     part.Color, part.Material, part.TextureID = appearance.color, appearance.material, appearance.uri
    end
    mapsApplied = true
   end
  end
 end
 -- Read the solved AnimationConstraint body poses, not the previous positions.
 live = { shoeColors = shoeColors,character = character, garment = garment, hidden = hidden, under = under, releaseSoft = releaseSoft, frame = RunService.PostSimulation:Connect(update)}
end

-- Reuse the registered Iberia mesh on the existing block head when no native hair was mounted.
local officialRig = require(rs.Shared.OfficialAdvancedRig)
local hairProfiles = {
 female = {gender="female", key="hair_iberia_female", asset=132316894346623,
  meshes={["114271127334171"]=true, ["119440878473437"]=true}, count=2, y=1.05, tint=Color3.fromRGB(72,46,32)},
 male = {gender="male", key="hair_iberia_male", asset=115578014520134,
  meshes={["104182882972157"]=true}, count=1, y=.90, tint=Color3.fromRGB(57,38,27)},
}
local function hairContentId(value)
 return tostring(value):match("^rbxassetid://(%d+)$") or tostring(value):match("[?&]id=(%d+)")
end
local hair, hairPending, hairRetryAt = nil, false, 0
local observedHairCharacter, observedHairProfile
local function hairHead(character, old)
 if not eligible(character, old) or character:FindFirstChild("CaptainHair") then return nil end
 local profile = hairProfiles[character:GetAttribute("MareCommonCaptainGender")]
 if not profile or character:GetAttribute("MareCommonCaptainGender") ~= profile.gender
  or character:GetAttribute("MareSharedHairKey") ~= profile.key
  or assetIds["People/" .. profile.key] ~= profile.asset then return nil end
 local head = character:FindFirstChild("Head")
 if head and head:IsA("MeshPart") and officialRig.isComplete(character) then return head, profile end
 return nil
end
local function updateHair(character, old)
 local head, profile = hairHead(character, old)
 if hair and (not head or hair.head ~= head or hair.profile ~= profile or hair.model.Parent ~= character) then
  hair.model:Destroy()
  hair = nil
 end
 if observedHairCharacter ~= character or observedHairProfile ~= profile then
  observedHairCharacter, observedHairProfile, hairRetryAt = character, profile, 0
 end
 if not head or hair or hairPending or os.clock() < hairRetryAt then return end
 local source = people:FindFirstChild(profile.key)
 if not source or not source:IsA("Model") then return end
 hairPending, hairRetryAt = true, os.clock() + 12
 task.spawn(function()
  local copy
  local ok, reason = pcall(function()
   copy = source:Clone()
   copy.Name = "CaptainSevilleRegionalHair"
   local parts, seen = {}, {}
   for _, node in copy:GetDescendants() do
    if node:IsA("LuaSourceContainer") or node:IsA("JointInstance") or node:IsA("Constraint")
     or node:IsA("WeldConstraint") or node:IsA("AnimationController") then
     node:Destroy()
    elseif node:IsA("BasePart") then
     assert(node:IsA("MeshPart"), "unexpected hair part")
     local id = hairContentId(node.MeshId)
     assert(id and profile.meshes[id] and not seen[id] and node.Transparency < .95, "unexpected hair mesh")
     seen[id] = true
     table.insert(parts, node)
    end
   end
   assert(#parts == profile.count, "incomplete hair mesh")
   local ready, failed, started = {}, false, os.clock()
   provider:PreloadAsync(parts, function(uri, status)
    local id = hairContentId(uri)
    if id and profile.meshes[id] then ready[id] = status end
    if status ~= Enum.AssetFetchStatus.Success then failed = true end
   end)
   assert(not failed and os.clock() - started <= 8, "hair fetch failed or expired")
   for id in profile.meshes do assert(ready[id] == Enum.AssetFetchStatus.Success, "hair mesh not ready: " .. id) end
   local currentHead, currentProfile = hairHead(character, old)
   if not script.Parent or currentHead ~= head or currentProfile ~= profile then copy:Destroy(); return end
   local _, size = copy:GetBoundingBox()
   assert(math.min(size.X, size.Y, size.Z) > .001, "invalid hair bounds")
   local ratio = math.min(head.Size.X * 1.14 / size.X, head.Size.Y * profile.y / size.Y, head.Size.Z * 1.15 / size.Z)
   assert(ratio > 0 and ratio < 20, "invalid hair scale")
   copy:ScaleTo(copy:GetScale() * ratio)
   local frame, fitted = copy:GetBoundingBox()
   local offset = Vector3.new(0, head.Size.Y * .66 - fitted.Y * .5, .05 * head.Size.Z)
   copy:PivotTo(head.CFrame * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0) * frame:ToObjectSpace(copy:GetPivot()))
   for _, part in parts do
    if profile.gender == "female" then
     -- Fit the two original Iberia hair meshes around the existing block forehead and bonnet.
     local envelope = Vector3.new(1.13, 1.07, 1.10)
     local relative = head.CFrame:ToObjectSpace(part.CFrame)
     local center = relative.Position * envelope + Vector3.new(0, head.Size.Y * .018, 0)
     part.Size *= envelope
     part.CFrame = head.CFrame * CFrame.new(center) * relative.Rotation
    end
    part.Anchored, part.Massless = false, true
    part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
    if part.Material == Enum.Material.Fabric then part.Material = Enum.Material.SmoothPlastic end
    if part.Name:find("hair_fiber", 1, true) then
     local tint = profile.tint
     part.Color = tint
     local finish = part:FindFirstChildOfClass("SurfaceAppearance")
     if finish then finish.Color = tint end
    end
    local weld = Instance.new("WeldConstraint")
    weld.Part0, weld.Part1, weld.Parent = head, part, part
   end
   copy.Parent = character
   hair = {head = head, profile = profile, model = copy}
   print("[CaptainSevilleV37] REGIONAL_HAIR_READY", profile.asset, #parts)
  end)
  if not ok then
   if copy then copy:Destroy() end
   warn("[CaptainSevilleV37] REGIONAL_HAIR_FALLBACK", profile.asset, reason)
  end
  hairPending = false
 end)
end

-- This common slot uses the original registered Spanish hat. Seat its brim above the eyes.
local seatedHat
local function moveHat(state, displacement)
 for weld in state.welds do if weld.Parent then weld.Enabled = false end end
 for part, offset in state.parts do
  if part.Parent then part.CFrame = state.head.CFrame * CFrame.new(0, displacement, 0) * offset end
 end
 for weld in state.welds do if weld.Parent then weld.Enabled = true end end
end
local function releaseHat()
 if not seatedHat then return end
 local state = seatedHat
 seatedHat = nil
 if state.head.Parent and state.hat.Parent == state.head.Parent then moveHat(state, 0) end
end
local function seatMaleHat(character, old)
 local male = eligible(character, old) and character:GetAttribute("MareCommonCaptainGender") == "male"
 local head = male and character:FindFirstChild("Head")
 local hat = head and character:FindFirstChild("R15Asset_captain_source_captain_spain_hat_Head")
 if seatedHat and (seatedHat.hat ~= hat or seatedHat.head ~= head) then releaseHat() end
 if seatedHat or not head or not head:IsA("MeshPart") or not hat or not hat:IsA("Model")
  or assetIds["People/captain_source_captain_spain_hat"] ~= 128462357218052 then return end
 local parts, welds = {}, {}
 local low = math.huge
 for _, part in hat:GetDescendants() do
  if not part:IsA("BasePart") then continue end
  if not part:IsA("MeshPart") or part.MeshId == "" then return end
  local weld = part:FindFirstChildOfClass("WeldConstraint")
  if not weld or not weld.Enabled or weld.Part0 ~= head or weld.Part1 ~= part then return end
  local offset = head.CFrame:ToObjectSpace(part.CFrame)
  local dy = .5 * (math.abs(offset.RightVector.Y) * part.Size.X
   + math.abs(offset.UpVector.Y) * part.Size.Y + math.abs(offset.LookVector.Y) * part.Size.Z)
  low = math.min(low, offset.Position.Y - dy)
  parts[part], welds[weld] = offset, true
 end
 if not next(parts) then return end
 local lift = math.clamp(head.Size.Y * .43 - low, 0, head.Size.Y * .70)
 if lift < .01 then return end
 local state = {hat=hat, head=head, parts=parts, welds=welds}
 local ok = pcall(moveHat, state, lift)
 if not ok then pcall(moveHat, state, 0);return end
 seatedHat = state
 print("[CaptainSevilleV37] REGIONAL_HAT_SEATED", lift)
end

-- Keep the face silhouette specific to the chosen Seville portrait.
local residentHeadwear = require(rs.Shared.ResidentHeadwear)(Vector3, Color3, Enum.Material.SmoothPlastic)
local facialProfiles = {
 ["hv2:spain:04"] = {key="hair_mustache", asset=75727312883022, mesh="119623211582055",
  fit=Vector3.new(.58,.18,.19), lift=.19, forward=0, tint=hairProfiles.male.tint},
 ["hv2:spain:05"] = {key="hair_beard_long", asset=130955439204554, mesh="126684571945710",
  fit=Vector3.new(.68,.43,.28), lift=.21, forward=.08, tint=Color3.fromRGB(123,110,95)},
 ["hv2:spain:06"] = {key="hair_goatee", asset=129933152719914, mesh="128111933571340",
  fit=Vector3.new(.43,.32,.22), lift=.15, forward=.075, tint=hairProfiles.male.tint},
}
local facialHair, facialPending, attemptedFaceHead, attemptedFaceProfile
local function facialTarget(character, old)
 if not eligible(character, old) or character:GetAttribute("MareCommonCaptainGender") ~= "male" then return nil end
 local profile = facialProfiles[character:GetAttribute("CaptainDesiredPortrait")]
 if not profile or assetIds["People/" .. profile.key] ~= profile.asset
  or character:FindFirstChild("R15Asset_" .. profile.key .. "_Head") then return nil end
 local head = character:FindFirstChild("Head")
 if head and head:IsA("MeshPart") and officialRig.isComplete(character) then return head, profile end
 return nil
end
local function updateFacialHair(character, old)
 local head, profile = facialTarget(character, old)
 if facialHair and (facialHair.head ~= head or facialHair.profile ~= profile or facialHair.model.Parent ~= character) then
  facialHair.model:Destroy(); facialHair = nil
 end
 if not head then attemptedFaceHead, attemptedFaceProfile = nil, nil; return end
 if facialHair or facialPending or (attemptedFaceHead == head and attemptedFaceProfile == profile) then return end
 local source = people:FindFirstChild(profile.key)
 if not source or not source:IsA("Model") then return end
 facialPending, attemptedFaceHead, attemptedFaceProfile = true, head, profile
 task.spawn(function()
  local copy
  local ok, reason = pcall(function()
   copy = source:Clone()
   copy.Name = if profile.key == "hair_mustache" then "CaptainSevilleRegionalMustache" else "CaptainSevilleRegionalBeard"
   local part
   for _, node in copy:GetDescendants() do
    if node:IsA("LuaSourceContainer") or node:IsA("JointInstance") or node:IsA("Constraint")
     or node:IsA("WeldConstraint") or node:IsA("Clothing") or node:IsA("ClickDetector") or node:IsA("ProximityPrompt") then
     node:Destroy()
    elseif node:IsA("BasePart") then
     assert(not part and node:IsA("MeshPart") and hairContentId(node.MeshId) == profile.mesh
      and node.Transparency < .95, "unexpected facial hair mesh")
     part = node
    end
   end
   assert(part, "missing facial hair mesh")
   local ready, failed, started = false, false, os.clock()
   provider:PreloadAsync({part}, function(uri, status)
    if hairContentId(uri) == profile.mesh and status == Enum.AssetFetchStatus.Success then ready = true end
    if status ~= Enum.AssetFetchStatus.Success then failed = true end
   end)
   assert(ready and not failed and os.clock() - started <= 8, "facial hair content not ready")
   local latestHead, latestProfile = facialTarget(character, old)
   if not script.Parent or latestHead ~= head or latestProfile ~= profile then copy:Destroy(); return end
   local _, size = copy:GetBoundingBox()
   assert(math.min(size.X, size.Y, size.Z) > .001, "facial hair bounds")
   local desired = head.Size * profile.fit
   local ratio = math.min(desired.X / size.X, desired.Y / size.Y, desired.Z / size.Z)
   assert(ratio > 0 and ratio < 20, "facial hair scale")
   copy:ScaleTo(copy:GetScale() * ratio)
   local frame, fitted = copy:GetBoundingBox()
   local offset = residentHeadwear.offset(residentHeadwear.get(profile.key), head.Size, fitted)
   copy:PivotTo(head.CFrame * CFrame.new(offset + Vector3.new(0, head.Size.Y * profile.lift, -head.Size.Z * profile.forward)) * frame:ToObjectSpace(copy:GetPivot()))
   part.Anchored, part.Massless = false, true
   part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
   if part.Material == Enum.Material.Fabric then part.Material = Enum.Material.SmoothPlastic end
   part.Color = profile.tint
   local finish = part:FindFirstChildOfClass("SurfaceAppearance")
   if finish then finish.Color = profile.tint end
   local weld = Instance.new("WeldConstraint")
   weld.Part0, weld.Part1, weld.Parent = head, part, part
   copy.Parent = character
   facialHair = {head=head, profile=profile, model=copy}
   print("[CaptainSevilleV37] REGIONAL_FACIAL_HAIR_READY", profile.key, profile.asset)
  end)
  if not ok then
   if copy then copy:Destroy() end
   warn("[CaptainSevilleV37] REGIONAL_FACIAL_HAIR_FALLBACK", profile.key, profile.asset, reason)
  end
  facialPending = false
 end)
end

while script.Parent do
 local character = player.Character
 local old = character and character:FindFirstChild("CaptainOutfit")
 updateHair(character, old)
 updateFacialHair(character, old)
 seatMaleHat(character, old)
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
if hair then hair.model:Destroy() end
if facialHair then facialHair.model:Destroy() end
releaseHat()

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

-- West source mesh counts verified from exact registered source SHA256s at 11:29 KST.
-- Historical IDs retained for existing published versions; never assume a new ID has the same graph.
local WEST = {
 [95726694731589] = { key = "captain_source_denmark_skin_f", meshes = 9 }, -- 81d063605df37037e84c7ba66bad4f42106f932e1b35bf5d4e62a895f9bedf9b
 [115728989230464] = { key = "captain_source_denmark_skin_f", meshes = 12 }, -- c967c689d936d2c60db449770d83d07396b54b4c70943b58b7808ceb97efe389
 [83524392392040] = { key = "captain_source_denmark_skin_m", meshes = 15 }, -- 8e8c393bfa73794d21413d90bfb918f6da3a6a7f56e3f9732251dc10780a551d
 [136254631649091] = { key = "captain_source_denmark_skin_m", meshes = 12 }, -- 0f33136f22b8008035d50b4d505258fa2507a9008ee9db8d07b79d206859e312
 [76007469713892] = { key = "captain_source_denmark_skin2_f", meshes = 12 }, -- c967c689d936d2c60db449770d83d07396b54b4c70943b58b7808ceb97efe389
 [124150750752359] = { key = "captain_source_denmark_skin2_m", meshes = 12 }, -- 0f33136f22b8008035d50b4d505258fa2507a9008ee9db8d07b79d206859e312
 [108877467377375] = { key = "captain_source_england_skin_f", meshes = 9 }, -- 1a083641deebe2d3a39b12a5fd662ef8d07d0d8584b82c815f08eda8d2b68534
 [117254445346358] = { key = "captain_source_england_skin_f", meshes = 14 }, -- 9454005682d37cb52e80656b1ce74eb6ac6fd327cd6afe138ed1de91077fc1b8
 [86840720189313] = { key = "captain_source_england_skin_m", meshes = 15 }, -- a8e7942c33233d012b7d7d307d59866fe67311c354ae85711e22a544e1c69e9f
 [87231757137303] = { key = "captain_source_england_skin_m", meshes = 14 }, -- 49eb6d2f90d2fe829191a644c35390ce83a3953c3291e5c8ad1d9cccb426e2f2
 [92168994141939] = { key = "captain_source_england_skin2_f", meshes = 17 }, -- c48d581dbf87297a21c760973f1b535a3d714404c606fce7937eecb422ac57b5
 [84460223000571] = { key = "captain_source_england_skin2_m", meshes = 18 }, -- 0672ee486ac073d06f54294bb4621ca82dec7eca4f6eae2665de0288432d2ded
 [75117159120770] = { key = "captain_source_france_skin_f", meshes = 11 }, -- c591c98c44c12537439e65fcf58dd0d124b273b334794027c53a88b6e372d77f
 [86977400071674] = { key = "captain_source_france_skin_f", meshes = 9 }, -- 0588e5d605580834fa27d3bdad38819899c39d7ea7d38be7fabe43701aeb6629
 [70967880630771] = { key = "captain_source_france_skin_m", meshes = 15 }, -- d2ee5fa4f5c58412751305a57fcb4a2e2994233c023e53dcd4626fde85a281ee
 [97174713011534] = { key = "captain_source_france_skin_m", meshes = 13 }, -- cef4eee1315cd57b4fed0d3e317193c23f2d41510472e5f7fe3c0dfdacb5d2be
 [112310790738869] = { key = "captain_source_france_skin2_f", meshes = 14 }, -- b0bbd1d73500b5b820eb27ccc72db00ebaea4b9bedf2bf9003fd4a4c0b1dc805
 [125454514249272] = { key = "captain_source_france_skin2_m", meshes = 17 }, -- 542973cf78221d7d0980846f7cbc3832abf682a77d164335aaf96fd1be0bf11f
 [74159925670742] = { key = "captain_source_malabar_skin_f", meshes = 10 }, -- 16b8e723816e572dae6aec78e7807160e47e15e63b55e8280d9e7b19eba6f17f
 [134579405809449] = { key = "captain_source_malabar_skin_f", meshes = 8 }, -- 3b72e649f3fd7ca3389afe85ce37c86cea5a980d98f1720675d60f5f0ea86b83
 [112430576263625] = { key = "captain_source_malabar_skin_m", meshes = 13 }, -- d1f7c2b5f8b57dff46245818cff17d90a9dd218a22a2a0fb3592333664456d56
 [125197299107110] = { key = "captain_source_malabar_skin_m", meshes = 14 }, -- c68484fc73b1e334fa3cb91b25d4765692ae7636f64dfaf3efb6f0ad8eb8fa2a
 [117267629298222] = { key = "captain_source_malabar_skin2_f", meshes = 11 }, -- 5db29054c8ccf7774111be7e748385b48cc7e84d97e50ec9d156076a21c6a848
 [134356947762534] = { key = "captain_source_malabar_skin2_m", meshes = 13 }, -- d1f7c2b5f8b57dff46245818cff17d90a9dd218a22a2a0fb3592333664456d56
 [83603014915642] = { key = "captain_source_netherlands_skin_f", meshes = 9 }, -- 9aacb59a0b1158682cb6cf44311b61bca19f59185aeb094db367083a63132900
 [85729781450675] = { key = "captain_source_netherlands_skin_f", meshes = 8 }, -- 52b777b822c7b7ac419e2ab676f1d173f348beced8d69ba526ac70cf11f900e0
 [112269602327103] = { key = "captain_source_netherlands_skin_m", meshes = 14 }, -- 223a8b58592bf09b248c2ea78111999f8fd483c07d41bd26329cc12520417bf0
 [137486701711166] = { key = "captain_source_netherlands_skin_m", meshes = 10 }, -- 2546c8a1a8093e1b5cd5eb13b47ba77ba3e1c02954c443efd8b494e79b769eed
 [89502879866688] = { key = "captain_source_netherlands_skin2_f", meshes = 10 }, -- f8407156a731e72c9b6af36c1f32b0fcb0ac6ab96f9abc414510288bce1fda7f
 [95553605718403] = { key = "captain_source_netherlands_skin2_m", meshes = 11 }, -- e18750e93a21e7fc110a0de9faec5348272b88fd2987fbfedb3f05d10f0ad9c0
 [86099388933581] = { key = "captain_source_new_spain_skin_f", meshes = 11 }, -- ec7cd0422e5776232adcd8b98faf6de1ab3c7f96bd9354e3519212fc2ee3e21b
 [137607865528605] = { key = "captain_source_new_spain_skin_f", meshes = 8 }, -- f21e3836c661a14ec1a58ed96988fe56f63bfd31e0cc44ba0f89de5034c9f6c4
 [103854917118316] = { key = "captain_source_new_spain_skin_m", meshes = 13 }, -- 0eb5cec45db69f2dc8aa93b81cd2689dd9bf6ef80f00176d16337cb02410d416
 [118864063453931] = { key = "captain_source_new_spain_skin_m", meshes = 14 }, -- baf7d8f0b9d075842da57b6d2a61a518c288143616365f5ceb8d234a0447b5ad
 [73233685085195] = { key = "captain_source_new_spain_skin2_f", meshes = 11 }, -- ec7cd0422e5776232adcd8b98faf6de1ab3c7f96bd9354e3519212fc2ee3e21b
 [128032940391450] = { key = "captain_source_new_spain_skin2_m", meshes = 13 }, -- 0eb5cec45db69f2dc8aa93b81cd2689dd9bf6ef80f00176d16337cb02410d416
 [111874648779714] = { key = "captain_source_ottoman_skin_f", meshes = 8 }, -- f08852ea59b9ecdf8fee66774130ae01159676dc9aab6c725a2818f8b1e98b9f
 [124531499469979] = { key = "captain_source_ottoman_skin_f", meshes = 9 }, -- 9b6e7b9ea1c1f58c3195eb821b49ca0208cf3afc05e4ff6036e1342b716b97e3
 [76692799804150] = { key = "captain_source_ottoman_skin_m", meshes = 14 }, -- 3d808d30878f49ae2c3b05919a6ee36263dc924b5b956a5e7b11eabcd79153fe
 [111654943494095] = { key = "captain_source_ottoman_skin_m", meshes = 12 }, -- 9041a52ab60cac85d57deee3017b20105f1a01756d027e4d091d25022d666694
 [77950170183965] = { key = "captain_source_ottoman_skin2_f", meshes = 10 }, -- 85f3ab8d9c24b188124e2ba9af21b7f19f878be618a784adcb16533af724eb86
 [118166465251657] = { key = "captain_source_ottoman_skin2_m", meshes = 13 }, -- 6534fe973fb228dd426a1dc1637fc4ddaf5264742278186ed9d44f41e4b327c3
 [72025668177771] = { key = "captain_source_portugal_skin_f", meshes = 11 }, -- f5be89ffc7ace71cee3f85a169abbc38deee16542d06d9558e0b47247e71f9eb
 [130381209599976] = { key = "captain_source_portugal_skin_f", meshes = 9 }, -- 747a65747d1a9c683d548ff1befb6ab781b9ac8a126c90995eadc8b22af7fcf3
 [104151340592068] = { key = "captain_source_portugal_skin_m", meshes = 15 }, -- 0ac954940c067d44a1de9868510bdbbf45648bf520e13f30d3382bcf1dcd8f40
 [125645190987868] = { key = "captain_source_portugal_skin_m", meshes = 13 }, -- 441cb07e89f65c212124d0047320fe2e843d6586df908ffe6409002a09b57ee3
 [123583996601486] = { key = "captain_source_portugal_skin2_f", meshes = 12 }, -- 1f9082c61db71d3b3849fc777f9e588e906442441a3858cb3575585276fd4f35
 [96721507701367] = { key = "captain_source_portugal_skin2_m", meshes = 13 }, -- 441cb07e89f65c212124d0047320fe2e843d6586df908ffe6409002a09b57ee3
 [86636573468948] = { key = "captain_source_spain_skin_f", meshes = 8 }, -- a022d59dba7f24a48de58145bf663feb967eb21642a365b0d1638fcc46966604
 [115626759313405] = { key = "captain_source_spain_skin_f", meshes = 10 }, -- 333f299b96e217de88b047a361ff6bd36cedcf1e41500afb2f36fadf3e51e049
 [95356794028359] = { key = "captain_source_spain_skin_m", meshes = 14 }, -- 7f5bb66a56515beaa97ac9b4b7ed87ba90b5c164784f285ed73f20b5c9da9436
 [103856340246828] = { key = "captain_source_spain_skin_m", meshes = 12 }, -- 355b98600a431dc8a39f1fc6205eef7f637ab202c1bcf7209da4fe6afc689123
 [71296882282567] = { key = "captain_source_spain_skin2_f", meshes = 14 }, -- 11193efaa4e19309b8ab0f330c726bbe967b31c89eaeceecdf37f8a7f935d579
 [139897819973973] = { key = "captain_source_spain_skin2_m", meshes = 17 }, -- f94fc1c920f1672e3a6a1882979bebcbb42a2d0d9da253fe563049a9a4a1f5da
 [79526892180225] = { key = "captain_source_swahili_skin_f", meshes = 11 }, -- a7c5f76c4d76f310ffa2d49b05582815ede16fafd848f13d55451f105fc46073
 [94241563413514] = { key = "captain_source_swahili_skin_f", meshes = 8 }, -- f99cc41eda6957cfef1ec7fce1533f6111bce821b8c4b6092f127efff0e35c69
 [72122389905530] = { key = "captain_source_swahili_skin_m", meshes = 14 }, -- b1c4da69128f2791677df4d4b4d0127cfb32403938d79fd7aaa23af8ff8524aa
 [99696716818316] = { key = "captain_source_swahili_skin_m", meshes = 14 }, -- b39c26ba2e593b43eb06c79eeb6ef211be9c04a7647237a310fa5e7e0ad0cab6
 [135521666641819] = { key = "captain_source_swahili_skin2_f", meshes = 11 }, -- a7c5f76c4d76f310ffa2d49b05582815ede16fafd848f13d55451f105fc46073
 [83141641458127] = { key = "captain_source_swahili_skin2_m", meshes = 14 }, -- cc1df7e28a4aa8f343b793ad9f33d5bb5054a584f6c53960b2d861b25fb2ae96
 [107326555595499] = { key = "captain_source_sweden_skin_f", meshes = 12 }, -- 6c168e0990fd3a00ccb0956b492eec20fd3d6310bff2fb719522d133dd1533aa
 [107420196857476] = { key = "captain_source_sweden_skin_f", meshes = 9 }, -- 938f98a4fd22edaa488f5f2b6a592e2df91f04f619ee73e91c5966b5b12559c5
 [73006011835894] = { key = "captain_source_sweden_skin_m", meshes = 12 }, -- 293c8f627d8e9d3e622fd55c25e15b8fbd40fe9bf399cc28fea3f29a9ec48354
 [93134741105262] = { key = "captain_source_sweden_skin_m", meshes = 15 }, -- 1941bafaf79de93cc2f24014b19fad1de189fccb776a72dd4c8cb1e2b63affac
 [91068248801810] = { key = "captain_source_sweden_skin2_f", meshes = 12 }, -- 6c168e0990fd3a00ccb0956b492eec20fd3d6310bff2fb719522d133dd1533aa
 [87533027240677] = { key = "captain_source_sweden_skin2_m", meshes = 12 }, -- 293c8f627d8e9d3e622fd55c25e15b8fbd40fe9bf399cc28fea3f29a9ec48354
 [77970735458318] = { key = "captain_source_venice_skin_f", meshes = 12 }, -- 7c71cffdc1889641fcea844e959f4216ecc1f563fcdf8b81feeb441b66c2e89c
 [140667634000192] = { key = "captain_source_venice_skin_f", meshes = 9 }, -- c1adc9eed9555e32d110780c57d3aef84ae800d1a8ad46363e74fe572789915e
 [105019228995384] = { key = "captain_source_venice_skin_m", meshes = 12 }, -- aee514734014ce2fa84300b80a8648f347d4e5db3372f12c4ed6194fac5a3f76
 [105602843582051] = { key = "captain_source_venice_skin_m", meshes = 15 }, -- 51b30577b7b85017a449850bb51c84264a7a4393209074c14116b41e5892b64b
 [98522909745560] = { key = "captain_source_venice_skin2_f", meshes = 13 }, -- 448faffdf8edfcb46273c2a7e68b24d96b77c976233d12f730bc525487925423
 [99302878673162] = { key = "captain_source_venice_skin2_m", meshes = 13 }, -- 573f8745a5309755b0b2367df6805a079c875fdcb24fb67eb0db70170b7ef3ef
 [128129470543248] = { key = "captain_source_denmark_skin3_f", meshes = 12 }, -- fee3077e6ad33b265d135a154aa7ce77301acc92820088131d9fd11e282dd1fd
 [116954977218256] = { key = "captain_source_denmark_skin3_m", meshes = 12 }, -- 89288c24149ea7cff01e6374d188eaccfbc88f9fc3974d0d54b1a3b046032ee6
 [76239741059490] = { key = "captain_source_england_skin3_f", meshes = 17 }, -- 0feb26d0ae13990106454a447c811d97f50e480dd07bfea04eece27f1bde0384
 [83464791700372] = { key = "captain_source_england_skin3_m", meshes = 18 }, -- d40830c95c8d9e06fa393b661e4e0cfb4942d304ef0e04fbf67d420f08888956
 [91339084838616] = { key = "captain_source_france_skin3_f", meshes = 14 }, -- f55c920f417091dccd2ced04a503e7636c7a4b00d11b26fad679230aa30b7374
 [115580028032405] = { key = "captain_source_france_skin3_m", meshes = 17 }, -- 0cb2111cd750a24b785eb920930d53ea13d607f58c94aeebd1570b4fcc0bc8ab
 [109190394550377] = { key = "captain_source_malabar_skin3_f", meshes = 11 }, -- 44597dfbe3576f00684770ab24bc71a8c56c62b3ba606110e3fcb70f06f274a4
 [118668080041415] = { key = "captain_source_malabar_skin3_m", meshes = 13 }, -- bc397a745626af336234e046de8337a021eee15d004904b6a2f0163718a40c4e
 [82112905210894] = { key = "captain_source_netherlands_skin3_f", meshes = 10 }, -- 76cd1128fbda517792cb708d1ae9c19cc06749810e09aa145c4055b831a99825
 [137256388568458] = { key = "captain_source_netherlands_skin3_m", meshes = 11 }, -- 316a206643923700bfdd8ef653f31a7db66cc8e36fd08c99d6dd6b40d0b732bc
 [88278498849891] = { key = "captain_source_new_spain_skin3_f", meshes = 11 }, -- 62591995cc543fa2d71927380c6c95d9ba991a46421a2a87849a753aff0ae85a
 [105969597837211] = { key = "captain_source_new_spain_skin3_m", meshes = 13 }, -- 4ef4ca609d80b6b3af7679caf3d7fa60ce0f65c8363e309c8b10df827140b40f
 [78171995593794] = { key = "captain_source_ottoman_skin3_f", meshes = 10 }, -- 75114d844dcdac97472d289ef5ccf8d3b4aa1bf1558bea7dd8dbfbcff344abd2
 [114464367942426] = { key = "captain_source_ottoman_skin3_m", meshes = 13 }, -- 2c5c25fd1193c212355b2dd3d91ed581644e429bcb28e4a726c33f52b6c323f2
 [102545104545141] = { key = "captain_source_portugal_skin3_f", meshes = 12 }, -- e9d4e8519d0a12df8c4f7ae76d70ce148e11281e38300cc580194240d1eea8c1
 [101815547796823] = { key = "captain_source_portugal_skin3_m", meshes = 13 }, -- 32f3cfbfb41a910a7e101d8a25c09ff315b2a319013007b9823a82bb5f0995a4
 [71592807634432] = { key = "captain_source_spain_skin3_f", meshes = 14 }, -- 63ab17237b514dab5b5c5165bd4fda85266c1fa7e1e0411eb5fcf39e7280ccde
 [99104699000426] = { key = "captain_source_spain_skin3_m", meshes = 17 }, -- a7a4f546a98a8ea90d3a7c81926feca74884d3835917c82b33c41eb0e3853b4c
 [81412730477131] = { key = "captain_source_swahili_skin3_f", meshes = 11 }, -- cf04ba33591f5848ba253ef95f949c6f0114b65a40201c6d46dfa8c2a1afaa1f
 [134776836310975] = { key = "captain_source_swahili_skin3_m", meshes = 14 }, -- 7c805c177ab6afa47fde8df270530d546d0fa897c0682d0d7afdf5868e0e17ce
 [72813395938135] = { key = "captain_source_sweden_skin3_f", meshes = 12 }, -- 56428491ae5dfcd40ca61af5ac77f77ddf9ef77bc21f8657bac2c6385e9bd71f
 [89892844595193] = { key = "captain_source_sweden_skin3_m", meshes = 12 }, -- 37395e4e6935d74e6459b712b6c5fffcab3902d3b8484e70af285065a2b115cc
 [83402869775962] = { key = "captain_source_venice_skin3_f", meshes = 13 }, -- 8f5140db7f525cb28db85d47930ef45281667c9de5098a2271ac795268f9b44c
 [132379700591679] = { key = "captain_source_venice_skin3_m", meshes = 13 }, -- 996d61a607a0d898a36a4b8f55a38fc2ad9233fec8451d9fef7f050b74842ba9
}
function Skin.westProfile(sourceKey, id)
 local p = WEST[id]
 if not p or p.key ~= sourceKey then return nil end
 local nation, gender = sourceKey:match("^captain_source_([%a_]+)_skin[23]?_([mf])$")
 if not nation then return nil end
 return { id = id, meshes = p.meshes, torso = "cut garment body " .. nation .. "-" .. gender, skirt = gender == "f" or nil, skirtPiece = if gender == "f" then "long skirt " .. nation .. "-f" else nil }
end

-- The raw native graph must have the exact registered source's active visible mesh count.
-- This is a read-only selection check; client fitting/content checks still own the final swap.
function Skin.westSourceReady(source, profile)
 if not source or not source:IsA("Model") or not profile then return false,nil end
 local carrier
 for _, node in source:GetDescendants() do
  if node:IsA("Bone") and node.Name == "Root" and node.Parent and node.Parent:IsA("BasePart") then
   if carrier then return false,nil end
   carrier = node.Parent
  end
 end
 local owner = carrier and carrier:FindFirstAncestorOfClass("Model")
 if not owner or (owner ~= source and not owner:IsDescendantOf(source)) or carrier.Name ~= "RootPart" or carrier:IsA("MeshPart") then return false,nil end
 local count = 0
 for _, node in owner:GetDescendants() do
  if node:IsA("MeshPart") and node.MeshId ~= "" and node.Transparency < 0.99 then count += 1 end
 end
 return count == profile.meshes, count
end

return Skin

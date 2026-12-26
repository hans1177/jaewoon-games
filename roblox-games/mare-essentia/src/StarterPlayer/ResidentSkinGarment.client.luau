-- 파일명: ResidentSkinGarment.client.luau
-- [주민 스킨 의상 2026-12-24 오너 "주민 옷 튀어나옴·블록 팔 그대로"] 항구 주민(클라이언트 전용 장면)에게
-- 선장과 같은 '몸 따라 움직이는 옷'(12국 west-twelve skin3/2/1, 조선·명·에도 원본)을 입힌다.
-- 가까운 주민만(최대 MAX명) 입히고 멀어지면 벗긴다. 실패하면 기존 주민 옷을 그대로 둔다(되돌림).
-- 판정·저장·경제와 무관한 화면 연출이다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local shared = rs:WaitForChild("Shared")
local okS, Skin = pcall(require, shared:WaitForChild("CaptainGarmentSkin"))
local okA, Appearance = pcall(require, shared:WaitForChild("CaptainSpawnAppearance"))
local okI, AssetIds = pcall(require, shared:WaitForChild("AssetIds"))
local okP, Ports = pcall(require, shared:WaitForChild("Ports"))
if not (okS and okA and okI and okP) then return end
-- 실서버 적용은 Studio 녹화로 주민 착용 확인 후(선장 12국 스킨과 같은 단계).
if not RunService:IsStudio() then return end

local MAX, NEAR, FAR = 10, 60, 90
-- 선장 블록 몸(공식 R15 블록) 기준 자세. 주민은 키에 따라 모델 배율이 달라 GetScale() 로 곱한다.
local REST = {
 Head = Vector3.new(0, 1.5612, -0.0158), UpperTorso = Vector3.new(0, 0.2211, -0.0244), LowerTorso = Vector3.new(-0.0007, -0.8079, -0.0309),
 LeftUpperArm = Vector3.new(-1.3739, 0.4695, 0.0288), RightUpperArm = Vector3.new(1.3737, 0.4696, 0.0288),
 LeftLowerArm = Vector3.new(-1.3570, -0.4887, 0.0288), RightLowerArm = Vector3.new(1.3568, -0.4886, 0.0288),
 LeftHand = Vector3.new(-1.3410, -1.0297, 0.0323), RightHand = Vector3.new(1.3410, -1.0297, 0.0323),
 LeftUpperLeg = Vector3.new(-0.4115, -1.3906, -0.0134), RightUpperLeg = Vector3.new(0.4115, -1.3906, -0.0134),
 LeftLowerLeg = Vector3.new(-0.4115, -2.1861, -0.0134), RightLowerLeg = Vector3.new(0.4115, -2.1861, -0.0134),
 LeftFoot = Vector3.new(-0.4114, -2.8694, -0.0493), RightFoot = Vector3.new(0.4116, -2.8694, -0.0493),
 HumanoidRootPart = Vector3.zero,
}
local CULTURE_NATION = {
 britain = "england", france = "france", hanse = "netherlands", brick = "netherlands", nordic = "sweden", stone = "denmark",
 iberia = "spain", colonial = "new_spain", creole = "new_spain", italy = "venice", med = "venice",
 ottoman = "ottoman", desert = "ottoman", swahili = "swahili", wafrica = "swahili", malabar = "malabar", seasia = "malabar",
}
local EAST = { korea = "joseon", china = "ming", japan = "edo" }
local EAST_COUNTS = { joseon_m=12,joseon_f=9,ming_m=9,ming_f=10,edo_m=10,edo_f=11 }

local function shelf()
 local lib = rs:FindFirstChild("MareAssets")
 return lib and lib:FindFirstChild("People")
end

local SUPPORTED = { england=true, netherlands=true, france=true, denmark=true, sweden=true, venice=true,
 spain=true, portugal=true, new_spain=true, ottoman=true, swahili=true, malabar=true, korea=true, china=true, japan=true }
-- The existing Pose already records AppearancePortId and uses Ports.Ports.country for shoes.
-- Do not dress Lisbon as Spain, Copenhagen as Sweden or unsupported ports as a random neighbor.
local function exactNation(model, culture)
 local portId = model:GetAttribute("AppearancePortId")
 local port = type(portId) == "string" and Ports.Ports[portId]
 if port then
  local country = port.country
  if country == "madeira" or country == "azores" then country = "portugal" end
  return if SUPPORTED[country] then country else nil
 end
 return if EAST[culture] then culture else CULTURE_NATION[culture]
end

-- Studio-only per-resident state; write on changed stages, never print per frame.
local function edoStage(model, stage)
 local culture = model:GetAttribute("AppearanceCulture")
 local gender = model:GetAttribute("AppearanceGender")
 local nation = type(culture)=="string" and exactNation(model,culture)
 if (gender=="female" or gender=="male") and (nation=="japan" or nation=="ottoman")
  and model:GetAttribute("ResidentSkinGarmentStage")~=stage then
  model:SetAttribute("ResidentSkinGarmentStage",stage)
 end
end
local function sourceFor(model)
 local culture = model:GetAttribute("AppearanceCulture")
 local gender = model:GetAttribute("AppearanceGender")
 if type(culture) ~= "string" or (gender ~= "male" and gender ~= "female") then return nil end
 local g = if gender == "female" then "f" else "m"
 local nation = exactNation(model, culture)
 local people = shelf()
 if not people then edoStage(model,"SOURCE_SHELF_MISSING"); return nil end
 local east = nation and EAST[nation]
 if east then
  local key = "captain_source_" .. east .. "_" .. g
  local count=EAST_COUNTS[east.."_"..g]
  local id=AssetIds["People/"..key]
  local source=people:FindFirstChild(key)
  -- Exact registered female overlapping kosode only; still Studio-only. No alternate gender/source.
  if key == "captain_source_edo_f" and id ~= 74431032609272 then edoStage(model,"SOURCE_ID_MISMATCH"); return nil end
  if count and type(id)=="number" and Skin.westSourceReady(source,{meshes=count}) then
   edoStage(model,"SOURCE_READY")
   return key, "cut garment body "..east.."-"..g, g, count
  end
  edoStage(model, if source then "SOURCE_GRAPH_NOT_READY" else "SOURCE_NOT_LOADED")
  return nil
 end
 if not nation then return nil end
 for _, ver in { "skin3", "skin2", "skin" } do
  local key = "captain_source_" .. nation .. "_" .. ver .. "_" .. g
  local id=AssetIds["People/"..key]
  local profile=type(id)=="number" and Skin.westProfile(key,id)
  if profile and Skin.westSourceReady(people:FindFirstChild(key),profile) then
   edoStage(model,"SOURCE_READY:"..key)
   return key,profile.torso,g,profile.meshes
  end
 end
 edoStage(model,"WEST_SOURCE_NOT_READY")
 return nil
end


local active = {} -- model -> state

local function restore(st)
 for p, v in st.hidden do if p.Parent and p.LocalTransparencyModifier == 1 then p.LocalTransparencyModifier = v end end
 for p, pair in st.tinted do
  if p.Parent == st.model and p.Color == pair.applied then p.Color = pair.prior end
 end
 if st.garment then st.garment:Destroy() end
 st.hidden, st.tinted = {}, {}
 st.rows = nil
end

local BODY = {}
for k in REST do BODY[k] = true end
local KEEP_WORDS = { "hair", "hat", "beard", "helmet", "turban", "bonnet", "acc_", "gat", "hood", "veil", "scarf", "kofia",
 "shoe", "boot", "sandal", "geta", "zori", "belt", "sash", "apron", "cc0_" }
local function hideLegacy(name, nativeWaist)
 local key, limb = name:match("^R15Asset_(.+)_(%w+)$")
 if not key or limb == "Head" or limb == "LeftFoot" or limb == "RightFoot" or limb == "LeftHand" or limb == "RightHand" then return false end
 key = key:lower()
 -- Existing neutral accessory/gear stays. Only an exact duplicate waist cloth may be hidden
 -- when the loaded native Ottoman garment already supplies its own belt/sash at LowerTorso.
 if nativeWaist and limb == "LowerTorso" and (key == "outfit_belt" or key == "outfit_sash") then return true end
 for _, w in KEEP_WORDS do if key:find(w, 1, true) then return false end end
 -- Only the existing replaceable clothing slots, never every R15Asset_* prop.
 return key:match("^outfit_") ~= nil or key:match("^%a+_peasant_.*body$") ~= nil
  or key:match("^%a+_ranger_body$") ~= nil or key:match("^%a+_peasant_arms$") ~= nil
  or key:match("^%a+_ranger_arms$") ~= nil or key:match("^%a+_peasant_legs$") ~= nil
  or key:match("^%a+_ranger_legs$") ~= nil
end

-- Recover the real pose-independent rest relation of the resident. Motor6D.C0/C1
-- or the official AnimationConstraint attachments are measured from this model,
-- not a guessed global ScaleTo value. Never alter the rig or the joints themselves.
local REST_LINKS = {
 {"Root","HumanoidRootPart","LowerTorso"},{"Waist","LowerTorso","UpperTorso"},{"Neck","UpperTorso","Head"},
 {"LeftShoulder","UpperTorso","LeftUpperArm"},{"LeftElbow","LeftUpperArm","LeftLowerArm"},{"LeftWrist","LeftLowerArm","LeftHand"},
 {"RightShoulder","UpperTorso","RightUpperArm"},{"RightElbow","RightUpperArm","RightLowerArm"},{"RightWrist","RightLowerArm","RightHand"},
 {"LeftHip","LowerTorso","LeftUpperLeg"},{"LeftKnee","LeftUpperLeg","LeftLowerLeg"},{"LeftAnkle","LeftLowerLeg","LeftFoot"},
 {"RightHip","LowerTorso","RightUpperLeg"},{"RightKnee","RightUpperLeg","RightLowerLeg"},{"RightAnkle","RightLowerLeg","RightFoot"},
}
local function residentNeutral(model, root)
 -- Same actual authored-rest attachment composition already used by
 -- CaptainNeutralGarmentFit. The official avatar has 52 joints; R15 endpoint
 -- attachments may sit under Spine/Chest bones. Never read animated Transform.
 local function authoredAttachment(attachment)
  if not attachment or not attachment:IsA("Attachment") then return nil,nil end
  local frame,parent=attachment.CFrame,attachment.Parent
  while parent and parent:IsA("Bone") do
   frame=parent.CFrame*frame
   parent=parent.Parent
  end
  if parent and parent:IsA("BasePart") and parent.Parent==model then return parent,frame end
  return nil,nil
 end
 local function validKind(joint)
  return joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) and joint:IsDescendantOf(model)
 end
 local function endpoints(joint,p0,p1)
  return validKind(joint) and ((joint.Part0==p0 and joint.Part1==p1) or (joint.Part0==p1 and joint.Part1==p0))
 end
 local function endpointLabel(joint)
  if not joint then return "nil" end
  return joint.Name..":"..tostring(joint.Part0 and joint.Part0.Name)..">"..tostring(joint.Part1 and joint.Part1.Name)
 end
 local named, wanted = {}, {}
 for _,link in REST_LINKS do wanted[link[1]]=true end
 for _,joint in model:GetDescendants() do
  if wanted[joint.Name] and validKind(joint) then
   named[joint.Name]=named[joint.Name] or {}
   table.insert(named[joint.Name],joint)
  end
 end
 -- Pose already uses this authoritative map for the resident's animated
 -- channels; OfficialAdvancedRig verifies all 15 mapped standard joints.
 local map=model:FindFirstChildWhichIsA("HumanoidRigDescription",true)
 local neutral = {[root]=root.CFrame:ToObjectSpace(root.CFrame)}
 local used={}
 for _,link in REST_LINKS do
  local name=link[1]
  local p0,p1=model:FindFirstChild(link[2]),model:FindFirstChild(link[3])
  if not (p0 and p0:IsA("BasePart") and p1 and p1:IsA("BasePart") and neutral[p0]) then return nil,name..":BODY_OR_PARENT" end
  local joint
  if map then
   local mapped=map:GetJointFromName(name)
   if mapped then
    if not endpoints(mapped,p0,p1) then return nil,name..":MAPPED_ENDPOINT:"..(validKind(mapped) and endpointLabel(mapped) or mapped.Name) end
    joint=mapped
   end
  end
  local foundWrong
  for _,candidate in named[name] or {} do
   if endpoints(candidate,p0,p1) then
    if joint and joint~=candidate then return nil,name..":DUPLICATE_CONNECTION" end
    joint=candidate
   else foundWrong=endpointLabel(candidate) end
  end
  if not joint then return nil,name..":NO_EXACT_CONNECTION:"..(foundWrong or "none") end
  if used[joint] then return nil,name..":REUSED_JOINT" end
  used[joint]=true
  local c0,c1
  if joint:IsA("Motor6D") then
   c0,c1=joint.C0,joint.C1
  else
   local owner0,frame0=authoredAttachment(joint.Attachment0)
   local owner1,frame1=authoredAttachment(joint.Attachment1)
   if owner0~=joint.Part0 or owner1~=joint.Part1 or not frame0 or not frame1 then
    return nil,name..":ATTACHMENT_OWNER:"..tostring(owner0 and owner0.Name)..">"..tostring(owner1 and owner1.Name)
   end
   c0,c1=frame0,frame1
  end
  -- Some legal mapped constraints can store the same verified edge in
  -- reversed order; invert only that exact connection, never infer a new link.
  if joint.Part0==p1 then c0,c1=c1,c0 end
  neutral[p1]=neutral[p0]*c0*c1:Inverse()
 end
 return neutral
end

local function wear(model)
 local key, torsoName, g, expectedMeshes = sourceFor(model)
 if not key then return nil end
 local root = model:FindFirstChild("HumanoidRootPart")
 local upper = model:FindFirstChild("UpperTorso")
 if not (root and upper and root:IsA("BasePart") and upper:IsA("BasePart")) then edoStage(model,"BODY_NOT_READY"); return nil end
 local people = shelf()
 local source = people and people:FindFirstChild(key)
 if not (source and source:IsA("Model") and source.Archivable) then edoStage(model,"SOURCE_CLONE_NOT_READY"); return nil end
 local carrierSrc
 for _, node in source:GetDescendants() do
  if node:IsA("Bone") and node.Name == "Root" and node.Parent and node.Parent:IsA("BasePart") then
   if carrierSrc then edoStage(model,"SOURCE_DUPLICATE_ROOT"); return nil end
   carrierSrc = node.Parent
  end
 end
 local owner = carrierSrc and carrierSrc:FindFirstAncestorOfClass("Model")
 if not owner or (owner ~= source and not owner:IsDescendantOf(source)) or carrierSrc.Name ~= "RootPart" then edoStage(model,"SOURCE_OWNER_NOT_READY"); return nil end
 local m = owner:Clone()
 local cloth, carrier = {}, nil
 local ottomanSkin3 = (key == "captain_source_ottoman_skin3_m" and AssetIds["People/"..key] == 114464367942426)
  or (key == "captain_source_ottoman_skin3_f" and AssetIds["People/"..key] == 78171995593794)
 local edoFemale = key == "captain_source_edo_f" and AssetIds["People/"..key] == 74431032609272
 local edoMale = key == "captain_source_edo_m" and AssetIds["People/"..key] == 122527791720580
 local nativeWaist = false
 -- All scheduled models have Name="Villager"; never hash that constant for outfit colors.
 -- The same national/job palette selected at spawn feeds the existing registered skinned cloth.
 local tint = model:GetAttribute("NpcNationCloth")
 if typeof(tint) ~= "Color3" then tint = model:GetAttribute("NpcClothTint") end
 if typeof(tint) ~= "Color3" then tint = nil end
 local lowerTint = model:GetAttribute("NpcTrouserTint")
 if typeof(lowerTint) ~= "Color3" then lowerTint = tint end
 for _, node in m:GetDescendants() do
  if node:IsA("LuaSourceContainer") or node:IsA("Humanoid") or node:IsA("Animator") then node:Destroy()
  elseif node:IsA("BasePart") then
   node.Anchored = true
   node.CanCollide, node.CanTouch, node.CanQuery, node.Massless = false, false, false, true
   if node:IsA("MeshPart") and node.MeshId ~= "" and node.Transparency < 0.99 then
    Appearance.restoreFlatColor(node, key, AssetIds["People/" .. key], Color3.fromRGB)
    local name = node.Name:lower()
    if ottomanSkin3 and (name == "waist belt ottoman-m" or name == "wide sash ottoman-m" or name == "waist sash ottoman-f") then nativeWaist = true end
    if tint then
     local lower = name:find("breeches", 1, true) or name:find("trouser", 1, true)
      or name:find("skirt", 1, true) or name:find("chima", 1, true) or name:find("baji", 1, true)
      or (edoMale and (name == "hakama divided pleats" or name == "hakama divided pleats.001"))
     local decor = name:find("trim", 1, true) or name:find("collar", 1, true)
      or name:find("facing", 1, true) or name:find("cuff", 1, true) or name:find("belt", 1, true)
      or name:find("sash", 1, true) or name:find("roll", 1, true) or name:find("puff", 1, true)
      or name:find("closure", 1, true) or name:find("button", 1, true) or name:find("lining", 1, true)
      -- Exact male skin3 GLB: the gold inner panel is an authored lining, not green outer cloth.
      -- Both registered node/mesh names are "Coat inner panel ottoman-m" (239,218,144 sRGB).
      or (ottomanSkin3 and key == "captain_source_ottoman_skin3_m" and name == "coat inner panel ottoman-m")
      or (edoFemale and (name == "woven obi broad sash" or name == "obi back knot" or name == "kosode front overlap"))
     local outer = name:find("garment body", 1, true) or name:find("cut sleeve", 1, true)
      or name:find("coat", 1, true) or name:find("jeogori", 1, true) or name:find("kosode", 1, true)
     if not decor and (outer or lower) then
      local lowerCloth = lower and not name:find("coat", 1, true)
      -- The registered Ottoman lower cloth is ivory by default; let the actual national/job dye
      -- dominate this underlayer while keeping source color contrast and decoration untouched.
      node.Color = node.Color:Lerp(if lowerCloth then lowerTint else tint, if ottomanSkin3 and lowerCloth then 0.72 else 0.44)
     end
    end
    table.insert(cloth, node)
   elseif node.Name == "RootPart" and not node:IsA("MeshPart") then carrier = node end
  end
 end
 if not carrier or #cloth ~= expectedMeshes then edoStage(model,"CLONE_MESH_COUNT:"..#cloth); m:Destroy(); return nil end
 m.PrimaryPart = carrier
 local torso
 for _, p in cloth do if p.Name:lower() == torsoName then torso = p break end end
 if not torso then edoStage(model,"TORSO_MISSING"); m:Destroy(); return nil end
 local function bounds(sel)
  local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
  for _, a in sel do
   for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
    local v = a.CFrame:PointToWorldSpace(a.Size * Vector3.new(x, y, z) * 0.5)
    mn = Vector3.new(math.min(mn.X, v.X), math.min(mn.Y, v.Y), math.min(mn.Z, v.Z))
    mx = Vector3.new(math.max(mx.X, v.X), math.max(mx.Y, v.Y), math.max(mx.Z, v.Z))
   end end end
  end
  return (mn + mx) * 0.5, mx - mn
 end
 local bodyScale = model:GetScale()
 local _, chest = bounds({ torso })
 local scale = 1.647110104560852 * bodyScale / chest.X
 if scale < 0.05 or scale > 30 then edoStage(model,"SCALE_OUT_OF_RANGE"); m:Destroy(); return nil end
 m:ScaleTo(m:GetScale() * scale)
 local tc, ts = bounds({ torso })
 local rawX, rawZ = (upper.Size.X + 0.08) / ts.X, (upper.Size.Z + 0.08) / ts.Z
 -- The female pilot uses the same fail-closed torso limits as the captain.
 if edoFemale and (rawX < 1 or rawX > 1.30 or rawZ < 1 or rawZ > 1.90) then
  -- The measured 1.321/1.870 failure must not relax the existing cap. Record
  -- exact imported geometry and this resident's neutral rig before falling back.
  -- A uniform scale candidate could lengthen the actual robe beyond its feet.
  local ok, probe = pcall(function()
   local rest, reason = residentNeutral(model, root)
   local robe, cuffA, cuffB
   for _, piece in cloth do
    local name=piece.Name:lower()
    if name=="straight overlapping kosode" then robe=piece
    elseif name=="sleeve facing -1" or name=="sleeve facing -1.002" then cuffA=piece
    elseif name=="sleeve facing 1" or name=="sleeve facing 1.002" then cuffB=piece end
   end
   local function vec(v)
    return string.format("%.3f/%.3f/%.3f",v.X,v.Y,v.Z)
   end
   local scaleFactor=math.max(1,rawX/1.30,rawZ/1.90)
   local info=string.format("ms=%.3f scale=%.3f U=%s T=%s factor=%.4f",bodyScale,scale,vec(upper.Size),vec(ts),scaleFactor)
   if not rest or not rest[upper] then return info.." neutral="..tostring(reason) end
   local floor=math.huge
   for _, name in {"LeftFoot","RightFoot"} do
    local foot=model:FindFirstChild(name)
    local cf=foot and rest[foot]
    if not cf or not foot:IsA("BasePart") then return info.." footMissing="..name end
    local ext=(math.abs(cf.RightVector.Y)*foot.Size.X+math.abs(cf.UpVector.Y)*foot.Size.Y+math.abs(cf.LookVector.Y)*foot.Size.Z)*.5
    floor=math.min(floor,cf.Y-ext)
   end
   local y=rest[upper].Y
   if robe then
    local rc,rs=bounds({robe})
    local rel=rc.Y-rs.Y*.5-tc.Y
    info..=string.format(" torsoY=%.3f floor=%.3f robeRel=%.3f gap0=%.3f gap1=%.3f",y,floor,rel,y+rel-floor,y+rel*scaleFactor-floor)
   else info..=" robeMissing" end
   if cuffA and cuffB then
    info..=" cuffA="..vec(cuffA.Position-tc).." cuffB="..vec(cuffB.Position-tc)
   end
   for _, side in {"Left","Right"} do
    local arm=model:FindFirstChild(side.."LowerArm")
    local wrist=arm and arm:FindFirstChild(side.."WristRigAttachment")
    if arm and rest[arm] and wrist and wrist:IsA("Attachment") then
     info..=" wrist"..side.."="..vec((rest[arm]*wrist.CFrame).Position-rest[upper].Position)
    else info..=" wrist"..side.."=missing" end
   end
   return info
  end)
  local value=if ok then probe else "probe_error:"..tostring(probe):sub(1,120)
  if model:GetAttribute("ResidentEdoFitProbe")~=value then model:SetAttribute("ResidentEdoFitProbe",value) end
  edoStage(model,string.format("FIT_RATIO:%.3f/%.3f",rawX,rawZ)); m:Destroy(); return nil
 end
 if edoFemale and model:GetAttribute("ResidentEdoFitProbe")~=nil then model:SetAttribute("ResidentEdoFitProbe",nil) end
 local fitX, fitZ = math.clamp(rawX, 1, 1.3), math.clamp(rawZ, 1, 1.9)
 local cf = torso.CFrame
 local function lf(d)
  local x, y, z = math.abs(d.X), math.abs(d.Y), math.abs(d.Z)
  return x * fitX + y + z * fitZ
 end
 torso.Size = torso.Size * Vector3.new(lf(cf.RightVector), lf(cf.UpVector), lf(cf.LookVector))
 -- Exact Edo collar mesh strips share 100% UpperTorso weights; preserve their
 -- shell-relative clearance when expanding only the torso. Other sources unchanged.
 if edoMale or edoFemale then
  local outer,inner
  local duplicate=false
  for _,piece in cloth do
   local name=piece.Name:lower()
   if name=="cloth collar line" or (edoFemale and name=="cloth collar line.001") then
    if outer then duplicate=true else outer=piece end
   elseif name=="inner collar" or (edoFemale and name=="inner collar.001") then
    if inner then duplicate=true else inner=piece end
   end
  end
  local function aligned(piece)
   local frame=piece.CFrame
   local function axis(v) return math.max(math.abs(v.X),math.abs(v.Y),math.abs(v.Z))>=.999 end
   return axis(frame.RightVector) and axis(frame.UpVector) and axis(frame.LookVector)
  end
  if outer and inner and not duplicate and aligned(outer) and aligned(inner) then
   local factors=Vector3.new(fitX,1,fitZ)
   for _,piece in {outer,inner} do
    local frame=piece.CFrame
    piece.Size=piece.Size*Vector3.new(lf(frame.RightVector),lf(frame.UpVector),lf(frame.LookVector))
    piece.CFrame=CFrame.new(tc+(frame.Position-tc)*factors)*frame.Rotation
   end
  end
 end
 local cuffs = {}
 if edoFemale then
  edoStage(model,"CUFF_GEOMETRY")
  local robe, overlap
  local facingNeg, facingPos
  for _, piece in cloth do
   local name = piece.Name:lower()
   if name == "straight overlapping kosode" then robe=piece
   elseif name == "kosode front overlap" then overlap=piece
   elseif name == "sleeve facing -1" or name == "sleeve facing -1.002"
    or name == "sleeve facing 1" or name == "sleeve facing 1.002" then
    -- Exact female registered node/mesh aliases; require one of each side.
    if name == "sleeve facing -1" or name == "sleeve facing -1.002" then
     if facingNeg then edoStage(model,"CUFF_DUPLICATE_NEG"); m:Destroy(); return nil end
     facingNeg=piece
    else
     if facingPos then edoStage(model,"CUFF_DUPLICATE_POS"); m:Destroy(); return nil end
     facingPos=piece
    end
    table.insert(cuffs,piece)
    local frame = piece.CFrame
    local function across(v) return 1 + 0.13*(math.abs(v.X)^2 + math.abs(v.Z)^2) end
    piece.Size=piece.Size*Vector3.new(across(frame.RightVector),across(frame.UpVector),across(frame.LookVector))
   end
  end
  if not robe or not overlap or not facingNeg or not facingPos or #cuffs~=2 then edoStage(model,"CUFF_OR_ROBE_MISSING:"..#cuffs); m:Destroy(); return nil end
  -- Exact captain kosode shell clearance: no rig, authored height, or mesh-count changes.
  -- Keep the underlying legs and tint them to the robe; moving skirt openings remain opaque.
  local robeCenter=bounds({robe})
  for _,piece in {robe,overlap} do
   local frame=piece.CFrame
   local function factor(v) return 1+0.15*math.abs(v.X)^2+0.13*math.abs(v.Z)^2 end
   local offset=frame.Position-robeCenter
   piece.Size=piece.Size*Vector3.new(factor(frame.RightVector),factor(frame.UpVector),factor(frame.LookVector))
   piece.CFrame=CFrame.new(robeCenter+offset*Vector3.new(1.15,1,1.13))*frame.Rotation
  end
 end
 local pvt = m:GetPivot()
 local post = bounds({ torso })
 local relative = CFrame.new(pvt.Position - Vector3.new(post.X, tc.Y, post.Z)) * pvt.Rotation
 local measured, neutralReason
 if ottomanSkin3 or edoFemale then
  local ok, rest, reason = pcall(residentNeutral, model, root)
  if ok then measured,neutralReason=rest,reason
  else neutralReason="READ_ERROR:"..tostring(rest):sub(1,110) end
 end
 if edoFemale and not measured then edoStage(model,"NEUTRAL_GRAPH_NOT_READY:"..tostring(neutralReason)); m:Destroy(); return nil end
 local directTorsoFit = measured ~= nil
 local bodyTorso = if measured then measured[upper].Position else REST.UpperTorso * bodyScale
 local neutral = measured or {}
 if not measured then
  for name, pos in REST do
   local part = model:FindFirstChild(name)
   if part and part:IsA("BasePart") then neutral[part] = CFrame.new(pos * bodyScale) end
  end
 end
 m:PivotTo(root.CFrame * CFrame.new(bodyTorso) * relative)
 local rows, mapError = Skin.capture(m, model, neutral, true)
 if not rows or #rows ~= 11 then edoStage(model,"BONE_MAP:"..tostring(mapError or (rows and #rows) or "missing")..(if ottomanSkin3 and not measured then ":NEUTRAL:"..tostring(neutralReason) else "")); m:Destroy(); return nil end
 if directTorsoFit then
  local torsoRows = 0
  for _, row in rows do
   -- Native shoulder/elbow/hip/knee pivots remain exact. Torso rows have no such
   -- pivot and formerly discarded translation, dragging the entire garment with the
   -- chest to compensate. Each torso now follows its own measured rest delta instead.
   if row.bone.Name == "LowerTorso" or row.bone.Name == "UpperTorso" then
    row.useNativePivots = false
    torsoRows += 1
   end
  end
  if torsoRows ~= 2 then
   edoStage(model,"TORSO_BONE_MAP:"..torsoRows)
   m:Destroy()
   return nil
  end
 end
 if edoFemale then
  -- Pair the two real source sleeve-opening meshes to the measured R15 wrists, not sides by name.
  -- Same per-frame bounded cuff target in CaptainGarmentSkin as the existing captain kosode.
  local left,right
  for _,row in rows do
   if row.body.Name=="LeftLowerArm" then left=row elseif row.body.Name=="RightLowerArm" then right=row end
  end
  if not left or not right then edoStage(model,"CUFF_ARM_MAP"); m:Destroy(); return nil end
  local lw=left.body:FindFirstChild("LeftWristRigAttachment")
  local rw=right.body:FindFirstChild("RightWristRigAttachment")
  if not lw or not lw:IsA("Attachment") or not rw or not rw:IsA("Attachment") then edoStage(model,"CUFF_WRIST_ATTACHMENTS"); m:Destroy(); return nil end
  local function worldBind(row)
   local frame=row.bone.CFrame
   local parent=row.bone.Parent
   while parent and parent:IsA("Bone") do frame=parent.CFrame*frame; parent=parent.Parent end
   return row.mesh.CFrame*frame
  end
  local lRest=root.CFrame*neutral[left.body]*lw.CFrame
  local rRest=root.CFrame*neutral[right.body]*rw.CFrame
  local first,second=cuffs[1],cuffs[2]
  local function cost(x,y) return (lRest.Position-x.Position).Magnitude+(rRest.Position-y.Position).Magnitude end
  if cost(second,first)<cost(first,second) then first,second=second,first end
  left.cuffLocal=worldBind(left):PointToObjectSpace(first.Position)
  right.cuffLocal=worldBind(right):PointToObjectSpace(second.Position)
  left.wrist,right.wrist=lw,rw
 end
 local weld, weldError = Skin.attachNativeImport(m, root, expectedMeshes, Instance.new)
 if not weld then edoStage(model,"WELD:"..tostring(weldError)); m:Destroy(); return nil end
 local st = { model=model, garment=m, rows=rows, weld=weld, base=weld.C0, root=root, upper=upper,
  bodyTorso=bodyTorso, hidden={}, tinted={}, cloth=cloth, key=key, torsoName=torsoName, gender=g, readyFrames=0,
  directTorsoFit=directTorsoFit, nativeWaist=nativeWaist, edoFemale=edoFemale }
 local attached=pcall(function()
  Skin.apply(rows, CFrame.new)
  m.Name = "ResidentSkinGarment"
  m:SetAttribute("ResidentSkinGarmentSourceKey",key)
  m:SetAttribute("RegisteredAssetId",AssetIds["People/"..key])
  m.Parent = model
 end)
 if not attached then edoStage(model,"ATTACH_FAILED"); restore(st); return nil end
 edoStage(model,"ATTACHED_PENDING_MASK")
 return st
end

-- Wait through two valid simulation frames before replacing the visible old layers.
local function mask(st)
 local model, m, cloth, g = st.model, st.garment, st.cloth, st.gender
 local function hide(p)
  if st.hidden[p] == nil then st.hidden[p] = p.LocalTransparencyModifier end
  p.LocalTransparencyModifier = 1
 end
 -- 기존 딱딱한 주민 옷(몸통·바지 조각)과 블록 몸을 숨긴다. 머리·모자·신발·직업 장식은 남긴다.
 local covered = { UpperTorso = true, LowerTorso = true, LeftUpperArm = true, RightUpperArm = true, LeftLowerArm = true, RightLowerArm = true }
 if g == "m" then
  covered.LeftUpperLeg, covered.RightUpperLeg, covered.LeftLowerLeg, covered.RightLowerLeg = true, true, true, true
 end
 local skirtTone
 if g == "f" then
  local exact = st.torsoName:gsub("^cut garment body ", "long skirt ")
  for _, p in cloth do if p.Name:lower() == exact then skirtTone = p.Color; break end end
  if not skirtTone then
   for _, p in cloth do
    local n=p.Name:lower()
    if n:find("chima",1,true) or n:find("skirt",1,true) or (st.edoFemale and n=="straight overlapping kosode") then skirtTone=p.Color; break end
   end
  end
 end
 for _, child in model:GetChildren() do
  if child:IsA("BasePart") and covered[child.Name] then
   hide(child)
  elseif child:IsA("BasePart") and skirtTone and (child.Name == "LeftUpperLeg" or child.Name == "RightUpperLeg" or child.Name == "LeftLowerLeg" or child.Name == "RightLowerLeg") then
   if child.Color ~= skirtTone then
    if not st.tinted[child] then st.tinted[child] = { prior=child.Color, applied=skirtTone } end
    child.Color=skirtTone
   end
  elseif (child:IsA("Model") or child:IsA("Accessory")) and child ~= m and hideLegacy(child.Name, st.nativeWaist) then
   for _, p in child:GetDescendants() do
    if p:IsA("BasePart") then hide(p) end
   end
  end
 end
 if not st.masked then edoStage(model,"READY") end
 st.masked=true
end

local function candidates()
 local cam = workspace.CurrentCamera
 if not cam then return {} end
 local scene = workspace:FindFirstChild("PortScene")
 if not scene then return {} end
 local list = {}
 for _, d in scene:GetDescendants() do
  if d:IsA("Model") and d:GetAttribute("AppearanceCulture") and d:FindFirstChildOfClass("Humanoid") then
   local r = d:FindFirstChild("HumanoidRootPart")
   if r and r:IsA("BasePart") then
    table.insert(list, { model = d, dist = (r.Position - cam.CFrame.Position).Magnitude })
   end
  end
 end
 table.sort(list, function(a, b) return a.dist < b.dist end)
 return list
end

-- Retain a small hysteresis margin for ordinary crowd movements. The first
-- two nearest residents must not starve solely because older fits filled MAX.
local function fartherActive(activeSet, candidateDistance, rank, distanceOf)
 local margin = if rank <= 2 then .05 else 3
 local victim, farthest = nil, candidateDistance + margin
 for model, st in activeSet do
  local d = distanceOf(st)
  if d > farthest then victim, farthest = model, d end
 end
 return victim
end

local failed = setmetatable({}, { __mode = "k" })
local nextScan = 0
RunService.PostSimulation:Connect(function()
 local now = os.clock()
 if now >= nextScan then
  nextScan = now + 1
  local count = 0
  for _ in active do count += 1 end
  local cam = workspace.CurrentCamera
  for model, st in active do
   local r = st.root
   if not model.Parent or not r.Parent or not cam or (r.Position - cam.CFrame.Position).Magnitude > FAR then
    if model.Parent then edoStage(model,"CULLED") end
    restore(st); active[model] = nil; count -= 1
   elseif st.masked and (st.nativeWaist or st.edoFemale) and st.garment.Parent == model then
    -- Reapply only the proven replaceable clothing mask at the existing one-second scan.
    -- Late-loaded legacy pieces must not overlap an already fitted native garment.
    local ok = pcall(mask, st)
    if not ok then edoStage(model,"MASK_REFRESH_FAILED"); restore(st); active[model] = nil; count -= 1; failed[model] = now + 5 end
   end
  end
  local attempted, replaced = 0, false
  for rank, c in candidates() do
   if c.dist > NEAR or attempted >= 2 then break end
   if not active[c.model] and (failed[c.model] or 0) <= now then
    if count >= MAX then
     -- One priority replacement per scan, never mount an eleventh garment.
     -- The former resident returns to its original visible outfit before the
     -- new fit is attempted. Failed newcomers keep the existing five-second retry.
     if replaced or not cam then break end
     local victim = fartherActive(active, c.dist, rank, function(st)
      return (st.root.Position - cam.CFrame.Position).Magnitude
     end)
     if not victim then break end
     -- A missing/ineligible source must not displace a working native fit.
     local sourceOk, key = pcall(sourceFor, c.model)
     if not sourceOk or not key then
      attempted += 1
      if not sourceOk then edoStage(c.model,"SOURCE_PREFLIGHT_ERROR:"..tostring(key):sub(1,100)) end
      failed[c.model] = now + 5
      continue
     end
     restore(active[victim]); active[victim] = nil; count -= 1
     if victim.Parent then edoStage(victim,"CULLED_NEAR_PRIORITY") end
     replaced = true
    end
    attempted += 1
    local ok, st = pcall(wear, c.model)
    if not ok then edoStage(c.model,"WEAR_ERROR:"..tostring(st):sub(1,100)) end
    if ok and st then active[c.model] = st; count += 1; failed[c.model] = nil else failed[c.model] = now + 5 end
   end
  end
 end
 for model, st in active do
  local ok, runtimeError = pcall(function()
   if st.garment.Parent ~= model or st.weld.Parent == nil or st.root.Parent ~= model or st.upper.Parent ~= model then error("lost") end
   for _, piece in st.cloth do
    if not piece:IsDescendantOf(st.garment) or piece.Anchored or piece.Transparency >= .95 or piece.LocalTransparencyModifier >= .95
     or not ((piece.Position-st.root.Position).Magnitude < 12 * model:GetScale()) then error("incomplete garment") end
   end
   for _, row in st.rows do
    if row.body.Parent ~= model or not row.bone:IsDescendantOf(st.garment) or not row.mesh:IsDescendantOf(st.garment) then error("lost bone graph") end
   end
   if st.directTorsoFit then
    st.weld.C0 = st.base -- root stays fixed; the independently translated torso bones carry the coat and waist
   else
    local delta = st.root.CFrame:PointToObjectSpace(st.upper.Position) - st.bodyTorso
    st.weld.C0 = CFrame.new(math.clamp(delta.X, -0.75, 0.75), math.clamp(delta.Y, -0.75, 0.75), math.clamp(delta.Z, -0.75, 0.75)) * st.base
   end
   Skin.apply(st.rows, CFrame.new)
   if not st.masked then
    st.readyFrames += 1
    if st.readyFrames >= 2 then mask(st) end
   end
  end)
  if not ok then edoStage(model,"RUNTIME_FIT_LOST:"..tostring(runtimeError):sub(1,100)); restore(st); active[model] = nil; failed[model] = now + 5 end
 end
end)

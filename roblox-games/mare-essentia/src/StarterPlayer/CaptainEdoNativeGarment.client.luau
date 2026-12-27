-- Exact registered Edo costumes; retain the existing outfit until ready.
script:SetAttribute("MareEdoBoot", "STARTED")
print("[CaptainWear][Client] BOOT",script:GetFullName())
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local rs = game:GetService("ReplicatedStorage")
local function child(parent, name)
 local item=parent:WaitForChild(name,8)
 if not item then
  script:SetAttribute("MareEdoBoot", "WAIT: " .. name)
  warn("[CaptainWear][Client] BOOT_WAIT",name,parent:GetFullName())
  item=parent:WaitForChild(name)
 end
 return item
end

local shared=child(rs,"Shared")
local function module(name)
 local ok,result=pcall(require,child(shared,name))
 if not ok then
  script:SetAttribute("MareEdoBootError", name)
  warn("[CaptainWear][Client] BOOT_FAILED",name,tostring(result)); return nil
 end
 return result
end
local Skin=module("CaptainGarmentSkin")
local Appearance=module("CaptainSpawnAppearance")
local AssetIds=module("AssetIds")
if not Skin or not Appearance or not AssetIds then return end
local profiles = {
 captain_source_edo_m = { id = 122527791720580, meshes = 10, torso = "cut garment body edo-m" },
 captain_source_edo_f = { id = 74431032609272, meshes = 11, torso = "cut garment body edo-f", kosode = true },
 -- [복장 2단계 조선 2026-12-23] Studio 실측(run 51328842181): 에도와 같은 스킨 구조(뼈 11·Motor6D·cut garment body).
 captain_source_joseon_m = { id = 78314310193844, meshes = 12, torso = "cut garment body joseon-m" },
 captain_source_joseon_f = { id = 92763089687628, meshes = 9, torso = "cut garment body joseon-f", skirt = true },
 -- [복장 2단계 명] Studio 실측(mare-captain-native-probe): 에도·조선과 같은 스킨 구조(뼈 11).
 captain_source_ming_m = { id = 81093976476253, meshes = 9, torso = "cut garment body ming-m" },
 captain_source_ming_f = { id = 138723677109704, meshes = 10, torso = "cut garment body ming-f", skirt = true },
}
-- [12국 스킨 의상 2026-12-24] west-twelve/build.py 산출(몸판 이름 'Cut garment body <나라>-<m|f>', 조각 수 고정).
-- 등록 번호가 생긴 것만 켠다(번호는 AssetIds 에서 읽어 위 고정 번호들과 같은 검증을 받는다).
do
 -- Shared exact registered source-ID profile, including all 24 current skin3 assets.
 for _, ver in { "skin", "skin2", "skin3" } do
  for _, nation in { "england", "netherlands", "france", "denmark", "sweden", "venice", "spain", "portugal", "new_spain", "ottoman", "swahili", "malabar" } do
   for _, g in { "m", "f" } do
    local key = "captain_source_" .. nation .. "_" .. ver .. "_" .. g
    local id = AssetIds["People/" .. key]
    local profile = type(id) == "number" and id > 0 and Skin.westProfile(key, id)
    if profile then profiles[key] = profile end
   end
  end
 end
end
local people=child(child(rs,"MareAssets"),"People")
local player=Players.LocalPlayer
script:SetAttribute("MareEdoBoot", "READY")
print("[CaptainWear][Client] BOOT_READY")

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

local coverage = {"UpperTorso","LowerTorso","LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm",
 "LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"}
local function eligible(char, old, sourceKey, profile)
 return char and player.Character == char and char.Parent and char:GetAttribute("MareOfficialRigJoints") == 52
  and not char:GetAttribute("MareCommonCaptainGender")
  and old and old.Parent == char and old.Name == "CaptainOutfit"
  and profile and old:GetAttribute("CaptainSourceKey") == sourceKey
  and (not char:GetAttribute("CaptainDesiredPortrait") or old:GetAttribute("PortraitId") == char:GetAttribute("CaptainDesiredPortrait"))
  and old:GetAttribute("RegisteredAssetId") == profile.id and AssetIds["People/" .. sourceKey] == profile.id
end

local function bodyReady(char)
 if not char:FindFirstChildOfClass("Humanoid") then return false end
 for name in rest do
  local part = char:FindFirstChild(name)
  if not part or not part:IsA("BasePart") then return false end
 end
 return true
end

local function traceSwap(char, stage, detail)
 if char and player.Character == char then
  local label = stage .. " | " .. tostring(detail):sub(1, 90)
  if char:GetAttribute("MareEdoSwap") ~= label then char:SetAttribute("MareEdoSwap", label) end
 end
end

local function wearLog(phase, old, profile, source, detail)
 local stage = if phase == "FALLBACK" then "SWAP_FAIL" elseif phase == "SWAP_READY" then "SWAP_DONE" else "SWAP_PENDING"
 traceSwap(old.Parent, stage, if phase == "FALLBACK" then detail else phase .. ": " .. tostring(detail))
 local log = if phase == "FALLBACK" then warn else print
 log("[CaptainWear][Client]", phase, "version", game.PlaceVersion, "portraitKey", old:GetAttribute("PortraitId"),
  "assetId", profile.id, "model", source and source.Name, "detail", detail)
end

local runtimeClosed = false
local function prepare(char, old, source, sourceKey, profile)
 local function fallback(stage)
  wearLog("FALLBACK",old,profile,source,stage)
 end
 local registeredId = profile.id
 local neutral = {}
 for name, frame in rest do
  local body = char:FindFirstChild(name)
  if not body or not body:IsA("BasePart") then return end
  neutral[body] = frame
 end
 local root = char.HumanoidRootPart
 local upper = char.UpperTorso
 local human = char:FindFirstChildOfClass("Humanoid")
 if not human then return end
 -- Use the carrier's container just as the exact registered Studio import did.
 local originalCarrier
 for _, node in source:GetDescendants() do
  if node:IsA("Bone") and node.Name == "Root" and node.Parent:IsA("BasePart") then
   if originalCarrier then fallback("GRAPH: duplicate Root Bone"); return end
   originalCarrier = node.Parent
  end
 end
 local owner = originalCarrier and originalCarrier:FindFirstAncestorOfClass("Model")
 if not owner or (owner ~= source and not owner:IsDescendantOf(source)) or originalCarrier.Name ~= "RootPart" then
  fallback("GRAPH: missing RootPart/Root Bone"); return
 end
 local m = owner:Clone()
 if not m then return end
 m.Name = "CaptainEdoNativeGarment"
 local parts, cloth = {}, {}
 local carrier
 for _, node in m:GetDescendants() do
  if node:IsA("LuaSourceContainer") or node:IsA("Humanoid") or node:IsA("Animator") then
   node:Destroy()
  elseif node:IsA("BasePart") then
   table.insert(parts, node)
   node.Anchored = true
   node.CanCollide, node.CanTouch, node.CanQuery, node.Massless = false, false, false, true
   if node:IsA("MeshPart") and node.MeshId ~= "" and node.Transparency < 0.99 then
    Appearance.restoreFlatColor(node, sourceKey, registeredId, Color3.fromRGB)
    table.insert(cloth, node)
   elseif node.Name == "RootPart" and not node:IsA("MeshPart") then
    if carrier then m:Destroy(); return end
    carrier = node
   end
  end
 end
 if not carrier or #cloth ~= profile.meshes then fallback("MESH_COUNT: " .. #cloth); m:Destroy(); return end
 m.PrimaryPart = carrier

 local function bounds(selected)
  local mn=Vector3.new(math.huge,math.huge,math.huge)
  local mx=-mn
  for _,a in (selected or cloth) do
   for x=-1,1,2 do for y=-1,1,2 do for z=-1,1,2 do
    local v=a.CFrame:PointToWorldSpace(a.Size*Vector3.new(x,y,z)*0.5)
    mn=Vector3.new(math.min(mn.X,v.X),math.min(mn.Y,v.Y),math.min(mn.Z,v.Z))
    mx=Vector3.new(math.max(mx.X,v.X),math.max(mx.Y,v.Y),math.max(mx.Z,v.Z))
   end end end
  end
  return (mn+mx)*0.5,mx-mn
 end
 -- Request actual garment instances, not standalone MeshId strings. Roblox resolves each
 -- Instance's linked content and reports the final fetch result in the callback.
 -- This is still fail-closed: do not hide the old outfit or the body on failed/unknown content.
 local ids, expected, callbackStatus, callbackRaw = {}, {}, {}, {}
 local function contentKey(id)
  local raw=tostring(id)
  return raw:match("^rbxassetid://(%d+)$") or raw:match("[?&][iI][dD]=(%d+)") or raw
 end
 for _, mesh in cloth do
  for _, field in {"MeshId","TextureID"} do
   local id=mesh[field]
   if id~="" then
    local key=contentKey(id)
    if not expected[key] then
     expected[key]={id=id,part=mesh.Name,field=field}
     table.insert(ids,key)
    end
   end
  end
 end
 local done, ok, loadError = false, false, nil
 task.spawn(function()
  ok,loadError = pcall(ContentProvider.PreloadAsync,ContentProvider,cloth,function(id,status)
   local key=contentKey(id)
   callbackRaw[key]=tostring(id)
   callbackStatus[key]=status
  end)
  done=true
 end)
 local deadline=os.clock()+15
 while not done and os.clock()<deadline do
  if not eligible(char,old,sourceKey,profile) or source.Parent~=people then m:Destroy(); return end
  task.wait(0.1)
 end
 if not done then fallback("CONTENT_TIMEOUT (instance)"); m:Destroy(); return nil,true end
 if not ok then fallback("CONTENT_ERROR: " .. tostring(loadError)); m:Destroy(); return nil,true end
 local failed, firstFailure = 0, nil
 for _, key in ids do
  local item=expected[key]
  local status=callbackStatus[key]
  if not status then
   local got,query = pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,item.id)
   if got then status=query end
  end
  if status~=Enum.AssetFetchStatus.Success then
   failed+=1
   firstFailure=firstFailure or (item.id .. " " .. item.part)
   warn("[CaptainWear][Client] INSTANCE_FETCH_FAIL",item.id,item.part,item.field,tostring(status),callbackStatus[key] and "callback" or "query")
  end
 end
 -- Any additional linked content explicitly reported as failed is also a blocker.
 for key,status in callbackStatus do
  if not expected[key] and status~=Enum.AssetFetchStatus.Success then
   failed+=1
   firstFailure=firstFailure or callbackRaw[key]
   warn("[CaptainWear][Client] INSTANCE_EXTRA_FETCH_FAIL",callbackRaw[key],tostring(status))
  end
 end
 if failed>0 then
  fallback("INSTANCE_FETCH_FAIL " .. failed .. "/" .. #ids .. ": " .. tostring(firstFailure))
  m:Destroy(); return nil,true
 end
 for _,piece in cloth do
  if not piece.HasSkinnedMesh then fallback("SKIN_DATA: " .. piece.Name); m:Destroy(); return nil,true end
 end
 wearLog("CONTENT_OK",old,profile,source,#ids)
 local neutralTorso
 for _,p in cloth do if p.Name:lower()==profile.torso then neutralTorso=p break end end
 if not neutralTorso then warn("[CaptainEdoNativeGarment] missing authored torso"); m:Destroy(); return end
 local _,baseChest=bounds({neutralTorso})
 local scale=1.647110104560852/baseChest.X
 if scale<0.05 or scale>30 then warn("[CaptainEdoNativeGarment] unexpected garment scale", scale) m:Destroy() return end
 m:ScaleTo(m:GetScale()*scale)
 local torso=neutralTorso
 local torsoCenter,torsoSize=bounds({torso})
 local garmentAnchor=torsoCenter
 -- Same torso clearance as the local Edo harbor review; no change to the rig.
 local fitX=(upper.Size.X+0.08)/torsoSize.X
 local fitZ=(upper.Size.Z+0.08)/torsoSize.Z
 if fitX<1 or fitX>1.30 or fitZ<1 or fitZ>1.90 then
  warn("[CaptainEdoNativeGarment] torso fit outside approved range", fitX, fitZ) m:Destroy() return
 end
 local factors=Vector3.new(fitX,1,fitZ)
 local function localFactor(direction)
  local x,y,z=math.abs(direction.X),math.abs(direction.Y),math.abs(direction.Z)
  if math.max(x,y,z)<.999 then return nil end
  return direction.Magnitude>0 and (x*fitX+y+z*fitZ) or nil
 end
 local pvt=m:GetPivot()
 -- Expand the cut torso. Exact Edo collar pieces are 100% UpperTorso-weighted,
 -- just like this torso. Leaving them at the old depth buries both collar strips
 -- when torso clearance expands. Apply the identical affine fit, never to limbs/sash.
 local torsoFitParts = {torso}
 local edoMale = sourceKey == "captain_source_edo_m" and registeredId == 122527791720580
 local edoFemale = sourceKey == "captain_source_edo_f" and registeredId == 74431032609272
 if edoMale or edoFemale then
  local outer, inner
  local duplicate = false
  for _,piece in cloth do
   local name=piece.Name:lower()
   if name=="cloth collar line" or (edoFemale and name=="cloth collar line.001") then
    if outer then duplicate=true else outer=piece end
   elseif name=="inner collar" or (edoFemale and name=="inner collar.001") then
    if inner then duplicate=true else inner=piece end
   end
  end
  if outer and inner and not duplicate then
   local function aligned(piece)
    local cf=piece.CFrame
    return localFactor(cf.RightVector) and localFactor(cf.UpVector) and localFactor(cf.LookVector)
   end
   if aligned(outer) and aligned(inner) then
    table.insert(torsoFitParts,outer)
    table.insert(torsoFitParts,inner)
   end
  end
 end
 -- The exact registered Joseon and Ming originals also bind their collar/ribbon
 -- trim solely to UpperTorso. The torso-only expansion occludes their authored
 -- layers; preserve the original relative fit with the same affine as the body.
 -- Require the complete exact named set and aligned axes, never fit loose trim.
 local trimGroups
 if sourceKey=="captain_source_joseon_m" and registeredId==78314310193844 then
  trimGroups={{"jeogori folded collar"},{"goreum ribbon"},{"goreum second tail"}}
 elseif sourceKey=="captain_source_joseon_f" and registeredId==92763089687628 then
  trimGroups={{"jeogori folded collar","jeogori folded collar.001"},{"goreum ribbon","goreum ribbon.001"},{"goreum second tail","goreum second tail.001"}}
 elseif sourceKey=="captain_source_ming_m" and registeredId==81093976476253 then
  trimGroups={{"round-collar yuanlingpao"},{"discreet wrap seam"}}
 elseif sourceKey=="captain_source_ming_f" and registeredId==138723677109704 then
  trimGroups={{"cloth collar line","cloth collar line.002"},{"inner collar","inner collar.002"}}
 end
 if trimGroups then
  local exactTrim={}
  local valid=true
  for _,aliases in trimGroups do
   local found
   for _,piece in cloth do
    if table.find(aliases,piece.Name:lower()) then
     if found then valid=false; break end
     found=piece
    end
   end
   if not found then valid=false; break end
   local cf=found.CFrame
   if not (localFactor(cf.RightVector) and localFactor(cf.UpVector) and localFactor(cf.LookVector)) then
    valid=false; break
   end
   table.insert(exactTrim,found)
  end
  if valid and #exactTrim==#trimGroups then
   for _,piece in exactTrim do table.insert(torsoFitParts,piece) end
  end
 end
 for _,a in torsoFitParts do
  local cf=a.CFrame
  local sx,sy,sz=localFactor(cf.RightVector),localFactor(cf.UpVector),localFactor(cf.LookVector)
  if not sx or not sy or not sz then warn("[CaptainEdoNativeGarment] unexpected torso axes", a.Name) m:Destroy() return end
  local pos=garmentAnchor+(cf.Position-garmentAnchor)*factors
  a.Size=a.Size*Vector3.new(sx,sy,sz)
  a.CFrame=CFrame.new(pos)*cf.Rotation
 end
 local robe
 if profile.kosode then
 local overlap
 for _, piece in cloth do
  local name=piece.Name:lower()
  if name=="straight overlapping kosode" then robe=piece
  elseif name=="kosode front overlap" then overlap=piece
  elseif name:find("sleeve facing",1,true) then
   local cf=piece.CFrame
   local function across(v)
    return 1 + 0.13*(math.abs(v.X)^2 + math.abs(v.Z)^2)
   end
   piece.Size=piece.Size*Vector3.new(across(cf.RightVector),across(cf.UpVector),across(cf.LookVector))
  end
 end
 if not robe or not overlap then m:Destroy(); return end
 -- Give the lower shell clearance across the legs, keeping authored height and separation.
 local robeCenter=bounds({robe})
 for _,piece in {robe, overlap} do
  local cf=piece.CFrame
  local function factor(v)
   return 1+0.15*math.abs(v.X)^2+0.13*math.abs(v.Z)^2
  end
  local offset=cf.Position-robeCenter
  piece.Size=piece.Size*Vector3.new(factor(cf.RightVector),factor(cf.UpVector),factor(cf.LookVector))
  piece.CFrame=CFrame.new(robeCenter+offset*Vector3.new(1.15,1,1.13))*cf.Rotation
 end
 end
 local postCenter=bounds({torso})
 local targetAnchor=Vector3.new(postCenter.X,garmentAnchor.Y,postCenter.Z)
 local relative=CFrame.new(pvt.Position-targetAnchor)*pvt.Rotation


 if not eligible(char, old, sourceKey, profile) or source.Parent ~= people then m:Destroy(); return end
 local bodyTorso = rest.UpperTorso.Position
 local selectedCoverage = coverage
 -- [치마 2026-12-24 오너 실게임 영상] 치마는 얇은 겉면이라 움직이면 안이 보인다 → 다리를 숨기면 투명해 보임.
 -- 치마 원본은 몸통·팔만 가리고 다리(바지·버선 색으로 칠해진 몸)는 그대로 둔다.
 if profile.skirt then selectedCoverage = {"UpperTorso","LowerTorso","LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm"} end
 if profile.kosode then
 local actualRobeCenter, robeSize=bounds({robe})
 local hemAtRest=bodyTorso.Y+actualRobeCenter.Y-robeSize.Y*0.5-garmentAnchor.Y
 local calfLowerAtRest=math.min(rest.LeftLowerLeg.Y-char.LeftLowerLeg.Size.Y*0.5,
  rest.RightLowerLeg.Y-char.RightLowerLeg.Size.Y*0.5)
 -- Never hide feet or hands; calves are hidden only when the measured hem actually covers them.
 local coversCalves=hemAtRest <= calfLowerAtRest-0.04
 if not coversCalves then
  selectedCoverage = table.clone(coverage)
  table.remove(selectedCoverage)
  table.remove(selectedCoverage)
 end
 end
 local hidden, covered, tintedLegs = {}, {}, {}
 local weld, base, rows, conn, renderConn
 local frames, swapped = 0, false
 local function restore()
  for part, prior in hidden do
   if part.Parent and part.Transparency == 1 then part.Transparency = prior end
  end
  for part, prior in covered do
   if part.Parent == char and part.Transparency == 1 then part.Transparency = prior end
  end
  -- Restore only a tint this swap still owns; a newer gameplay/appearance update wins.
  for part, change in tintedLegs do
   if part.Parent == char and part.Color == change.applied then part.Color = change.prior end
  end
  table.clear(tintedLegs)
  table.clear(hidden)
  table.clear(covered)
  if m.Parent then m.Parent = nil end
  if weld then weld:Destroy(); weld = nil end
  for _, part in parts do
   if part:IsDescendantOf(m) then part.Anchored = true end
  end
  rows = nil
  frames,swapped=0,false
 end
 local closed = false
 local function close(reason)
  if closed then return end
  closed = true
  if conn then conn:Disconnect() end
  if renderConn then renderConn:Disconnect() end
  restore()
  m:Destroy()
  if reason then fallback(reason) else traceSwap(char, "SWAP_PENDING", "PREVIOUS_SWAP_CLEARED") end
  -- [실행 중 끊김 복구 2026-12-23] 순간이동·장면 전환으로 한 프레임 위치가 튀어 닫힌 경우는 다시 입힐 수 있게 알린다.
  if reason and (string.sub(reason, 1, 4) == "POSE" or string.sub(reason, 1, 8) == "POSITION" or string.sub(reason, 1, 8) == "GEOMETRY") then runtimeClosed = true end
 end
 local function pairOpenings(candidate)
  local cuffs={}
  for _,piece in cloth do
   if piece.Name:lower():find("sleeve facing",1,true) then table.insert(cuffs,piece) end
  end
  if #cuffs~=2 then return 0 end
  local left,right
  for _,row in candidate do
   if row.body.Name=="LeftLowerArm" then left=row
   elseif row.body.Name=="RightLowerArm" then right=row end
  end
  if not left or not right then return 0 end
  local function worldBind(row)
   local frame=row.bone.CFrame
   local parent=row.bone.Parent
   while parent and parent:IsA("Bone") do
    frame=parent.CFrame*frame
    parent=parent.Parent
   end
   return row.mesh.CFrame*frame
  end
  local lw=left.body:FindFirstChild("LeftWristRigAttachment")
  local rw=right.body:FindFirstChild("RightWristRigAttachment")
  if not lw or not lw:IsA("Attachment") or not rw or not rw:IsA("Attachment") then return 0 end
  local lRest=root.CFrame*neutral[left.body]*lw.CFrame
  local rRest=root.CFrame*neutral[right.body]*rw.CFrame
  local function cost(a,b)
   return (lRest.Position-a.Position).Magnitude+(rRest.Position-b.Position).Magnitude
  end
  local a,b=cuffs[1],cuffs[2]
  if cost(b,a)<cost(a,b) then a,b=b,a end
  left.cuffLocal=worldBind(left):PointToObjectSpace(a.Position)
  right.cuffLocal=worldBind(right):PointToObjectSpace(b.Position)
  left.wrist,right.wrist=lw,rw
  return 2
 end
 local lastCameraBlock
 local function update()
  if not eligible(char, old, sourceKey, profile) or source.Parent ~= people or root.Parent ~= char or human.Parent ~= char
   or upper.Parent ~= char or (rows and m.Parent ~= char) then close(); return end
  local cam = workspace.CurrentCamera
  -- Worn in every view: the harbour overview (Scriptable camera, anchored root), story shots and the
  -- walking camera. Gating on the walking camera left the captain in the bare grey body elsewhere.
  local wearing = cam ~= nil
  if not wearing then
   if rows then restore() end
   local reason = if not cam then "NO_CAMERA" elseif cam.CameraType ~= Enum.CameraType.Custom then "CAMERA_" .. cam.CameraType.Name
    elseif cam.CameraSubject ~= human then "CAMERA_SUBJECT" else "ROOT_ANCHORED"
   if lastCameraBlock ~= reason then
    lastCameraBlock=reason
    wearLog("WAIT_VIEW",old,profile,source,reason)
   end
   return
  end
  lastCameraBlock=nil
  if not rows then
   m:PivotTo(root.CFrame * CFrame.new(bodyTorso) * relative)
   local candidate,mapError = Skin.capture(m, char, neutral, true)
   if not candidate or #candidate ~= 11 then close("BONE_MAP: " .. tostring(mapError or #candidate)); return end
   if profile.kosode and pairOpenings(candidate) ~= 2 then close("BONE_MAP: cuffs"); return end
   local weldError
   weld,weldError = Skin.attachNativeImport(m, root, profile.meshes, Instance.new)
   if not weld then close("WELD: " .. tostring(weldError)); return end
   base = weld.C0
   Skin.apply(candidate, CFrame.new)
   rows = candidate
   m.Parent = char
  end
  if not weld or weld.Parent~=carrier or weld.Part0~=root or weld.Part1~=carrier then close("WELD: endpoints changed"); return end
  for _,row in rows do
   if row.body.Parent~=char or not row.bone:IsDescendantOf(m) or not row.mesh:IsDescendantOf(m)
    or (row.joint and not row.joint:IsDescendantOf(row.body))
    or (row.upper and row.upper.Parent~=char) then close("BONE_MAP: graph changed"); return end
  end
  local delta = root.CFrame:PointToObjectSpace(upper.Position) - bodyTorso
  weld.C0 = CFrame.new(math.clamp(delta.X,-0.75,0.75),math.clamp(delta.Y,-0.75,0.75),math.clamp(delta.Z,-0.75,0.75)) * base
  Skin.apply(rows, CFrame.new)
 end
 conn = RunService.PostSimulation:Connect(function()
  local valid,err=pcall(update)
  if not valid then close("POSE_ERROR: " .. tostring(err)) end
 end)
 renderConn = RunService.PreRender:Connect(function()
  if closed or not rows or not m:IsDescendantOf(workspace) then return end
  if not eligible(char,old,sourceKey,profile) then close(); return end
  local camera=workspace.CurrentCamera
  if not camera then restore(); return end
  if not ((torso.Position-upper.Position).Magnitude<2.5) then close("POSITION: torso misaligned"); return end
  for _,piece in cloth do
   if not piece:IsDescendantOf(m) or piece.Anchored or piece.Transparency>=0.95
    or not ((piece.Position-root.Position).Magnitude<12) then close("GEOMETRY: " .. piece.Name); return end
  end
  for _,row in rows do
   if not row.world or not ((row.world.Position-root.Position).Magnitude<12) then close("POSE: outside rig bounds"); return end
  end
  if swapped then return end
  frames+=1
  -- Leave the old outfit visible through a full render interval. This checks readiness, not final pixels or PBR maps.
  if frames<2 then return end
  for _,piece in cloth do
   if piece.LocalTransparencyModifier>=0.95 then close("GEOMETRY: local transparency " .. piece.Name); return end
  end
  for _,node in old:GetDescendants() do
   if node:IsA("MeshPart") then hidden[node]=node.Transparency; node.Transparency=1 end
  end
  for _,name in selectedCoverage do
   local body=char:FindFirstChild(name)
   if body and neutral[body] then covered[body]=body.Transparency; body.Transparency=1 end
  end
  -- [치마·바지 2026-12-24 오너 "바지 오류, 치마"] 치마는 다리를 숨기지 않으므로(투명해 보임 방지) 블록 다리가 치마 틈으로 보일 때
  -- 흰 다리 대신 치마·바지 색으로 보이게 다리 몸판을 그 색으로 칠한다(발은 신발 색 유지).
  if profile.skirt then
   local tone
   for _,piece in cloth do
    local n=piece.Name:lower()
    -- Western authored palettes have an exact long-skirt mesh, never select a belt/trim.
    if (profile.skirtPiece and n == profile.skirtPiece)
     or (not profile.skirtPiece and (n:find("skirt",1,true) or n:find("chima",1,true) or n:find("kosode",1,true))) then
     tone=piece.Color; break
    end
   end
   if tone then
    for _,name in {"LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"} do
     local leg=char:FindFirstChild(name)
     if leg and leg:IsA("BasePart") and leg.Color ~= tone then
      tintedLegs[leg] = { prior = leg.Color, applied = tone }
      leg.Color = tone
     end
    end
   end
  end
  -- Repair only the original untextured official hands if they still carry source-default gray.
  -- The actual native garment and its gold cuff facings are not modified.
  if sourceKey=="captain_source_ottoman_skin3_m" and profile.id==114464367942426 then
   local changed,receipt=Appearance.restoreOttomanNativeBareHands(char,people,AssetIds,Color3.fromRGB)
   print("[CaptainWear][Client] OTTOMAN_BARE_HAND_COLOR",changed,receipt)
  end
  swapped=true
  wearLog("SWAP_READY",old,profile,source,#cloth)
 end)
 return close
end

local attemptedOutfit, attemptedSource, release
local recoveries = 0
local attempts, retryAt = 0, 0
local pendingOutfit, pendingSince, pendingWarned
local lastCharacter, lastTrace
while script.Parent do
 local char = player.Character
 if char~=lastCharacter then lastCharacter,lastTrace=char,nil end
 local desired = char and char:GetAttribute("CaptainDesiredPortrait")
 local loaded = char and char:GetAttribute("CaptainLoadedPortrait")
 local desiredSource = char and char:GetAttribute("CaptainDesiredSource")
 local desiredId = char and char:GetAttribute("CaptainDesiredAsset")
 local old = char and char:FindFirstChild("CaptainOutfit")
 -- A former fallback can briefly coexist during replacement. Prefer the exact current
 -- registered model rather than whichever instance arrived first on the client.
 if char and profiles[desiredSource] then
  for _, childModel in char:GetChildren() do
   if childModel.Name=="CaptainOutfit" and childModel:GetAttribute("PortraitId")==desired
    and childModel:GetAttribute("CaptainSourceKey")==desiredSource and childModel:GetAttribute("RegisteredAssetId")==desiredId then
    old=childModel
    break
   end
  end
 end
 local sourceKey = old and old:GetAttribute("CaptainSourceKey")
 local profile = type(sourceKey) == "string" and profiles[sourceKey]
 local source = profile and people:FindFirstChild(sourceKey)
 if char and (profile or (type(desired)=="string" and desired:match("^hv2:japan:"))) then
  local mounted = old and old:GetAttribute("PortraitId")
  local joints = char:GetAttribute("MareOfficialRigJoints")
  local status = if not old then "OUTFIT_MISSING" elseif not profile then "PROFILE_MISSING"
   elseif desired and desired~=mounted then "OUTFIT_PENDING" elseif not source then "SOURCE_NOT_REPLICATED"
   elseif joints~=52 then "RIG_NOT_READY" elseif not bodyReady(char) then "BODY_NOT_READY" else "READY_TO_PREPARE"
  local key=table.concat({status,tostring(loaded),tostring(desired),tostring(desiredId),tostring(mounted),tostring(sourceKey)},"|")
  if key~=lastTrace then
   if status~="READY_TO_PREPARE" then
    traceSwap(char, "SWAP_PENDING", status .. " / joints=" .. tostring(joints))
   end
   lastTrace=key
   print("[CaptainWear][Client] OUTFIT_STATE",status,"rawSavedPortrait",loaded,"activePortrait",desired,"assetId",desiredId,
    "mountedPortrait",mounted,"sourceKey",sourceKey,"joints",joints)
  end
 end
 if old ~= attemptedOutfit or source ~= attemptedSource then
  if release then release(); release=nil end
  attemptedOutfit,attemptedSource,attempts,retryAt,recoveries=old,source,0,0,0
  runtimeClosed = false
 end
 if runtimeClosed then
  runtimeClosed = false
  release = nil
  if recoveries < 3 then
   recoveries += 1
   attempts, retryAt = 0, os.clock() + 2.5
   traceSwap(char, "SWAP_PENDING", "RECOVER " .. recoveries)
  end
 end
 if pendingOutfit~=old then pendingOutfit,pendingSince,pendingWarned=old,os.clock(),false end
 if profile and old then
  local ready=eligible(char,old,sourceKey,profile) and source and source:IsA("Model") and bodyReady(char)
  if not ready then
   if release then release(); release=nil; attempts,retryAt=0,0 end
   if not pendingWarned and os.clock()-pendingSince>=8 then
    pendingWarned=true
    local reason=if not source then "SOURCE_NOT_REPLICATED" elseif not source:IsA("Model") then "SOURCE_NOT_MODEL"
      elseif char:GetAttribute("MareOfficialRigJoints")~=52 then "RIG_NOT_READY: joints=" .. tostring(char:GetAttribute("MareOfficialRigJoints"))
      elseif not bodyReady(char) then "BODY_NOT_READY" else "MOUNT_ATTRIBUTES_NOT_READY"
     wearLog("FALLBACK",old,profile,source,reason)
   end
  elseif not release and attempts<2 and os.clock()>=retryAt then
   attempts+=1
   traceSwap(char, "SWAP_PENDING", "PREPARE " .. attempts)
   local ok,result,retryable=pcall(prepare,char,old,source,sourceKey,profile)
   if ok then
    release=result
    if not retryable then attempts=2 end
   else
    wearLog("FALLBACK",old,profile,source,"PREPARE_ERROR: " .. tostring(result))
    attempts=2
   end
   retryAt=os.clock()+2
  end
 end
 task.wait(0.5)
end
if release then release() end

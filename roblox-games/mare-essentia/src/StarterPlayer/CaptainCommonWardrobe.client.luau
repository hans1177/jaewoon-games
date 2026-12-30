-- Plain, common captain pair. Use the existing registered resident fit; no saved state changes.
script:SetAttribute("MareCommonBoot", "STARTED")
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local rs = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local shared = rs:WaitForChild("Shared")
local Pose = require(shared:WaitForChild("Pose"))
local AssetIds = require(shared:WaitForChild("AssetIds"))
local people = rs:WaitForChild("MareAssets"):WaitForChild("People")
script:SetAttribute("MareCommonBoot", "READY")
local oldSlots = {"CaptainOutfit","CaptainHat","CaptainLeftShoe","CaptainRightShoe","CaptainAccessory"}
local COMMON_BODY_OLD,COMMON_BODY_PLAIN="male_peasant_body","male_peasant_plain_body"
local function bodySlotName(body)
 return "R15Asset_"..body.."_UpperTorso"
end
-- Pose already substitutes this exact plain upper-body source when its shelf arrives.
-- Preload the same approved source, rather than requiring an unrelated old torso slot.
local function preferredBody()
 local source=people:FindFirstChild(COMMON_BODY_PLAIN)
 if AssetIds["People/"..COMMON_BODY_PLAIN]==105933050752249 and source and source:IsA("Model")
  and source:GetAttribute("RobloxAiReplacement")~=true then return COMMON_BODY_PLAIN end
 return COMMON_BODY_OLD
end
local function assetsFor(gender,body)
 local prefix = gender .. "_peasant"
 -- The four combined arm sources include duplicate hands. Never preload/fit them.
 -- [단정] 여성 몸통 원본(female_peasant_body)은 가슴 모양이 도드라진 코르셋 → 공용 몸통(남녀 공통 재단)만 쓴다.
 return {body or preferredBody(),prefix .. "_legs","outfit_boot",
  if gender == "female" then "acc_europe_bonnet" else "captain_source_captain_spain_hat"}
end
local function slotsFor(gender,body)
 local a=assetsFor(gender,body or COMMON_BODY_OLD)
 return {"R15Asset_"..a[1].."_UpperTorso","R15Asset_"..a[2].."_UpperTorso",
  "R15Asset_outfit_boot_LeftLowerLeg","R15Asset_outfit_boot_RightLowerLeg","R15Asset_"..a[4].."_Head"}
end
local function report(char, status)
 char:SetAttribute("MareCommonCaptainStatus",status)
 print("[CaptainCommon]",status,game.PlaceVersion,char:GetAttribute("MareCommonCaptainGender"))
end
local function commonGender(char)
 local g=char and char:GetAttribute("MareCommonCaptainGender")
 -- Never mount over a successfully selected registered wardrobe, including while preloading.
 local selected=char and char:GetAttribute("MareWardrobeEquipped")
 local selectedOutfit=char and char:FindFirstChild("CaptainOutfit")
 if selected~=nil and selectedOutfit and selectedOutfit:GetAttribute("MareWardrobeId")==selected
  and type(selectedOutfit:GetAttribute("RegisteredAssetId"))=="number" then return nil end
 return if g=="male" or g=="female" then g else nil
end
local function valid(char,g)
 return char.Parent and player.Character == char and commonGender(char) == g
end
local function restore(hidden)
 for p,t in hidden do if p.Parent then p.LocalTransparencyModifier=t end end
 table.clear(hidden)
end
local hidden={}
-- Korea first: reuse the server's existing regional hat and paired shoes only after
-- the exact original, mesh content and live attachment are present. The common
-- body stays mounted; no rigid full-garment swap and no candidate asset promotion.
local function koreanSlotReady(char,name,suffix,bodyName)
 if not char or char:GetAttribute("CaptainDesiredSource")~="captain_source_joseon_m"
  or char:GetAttribute("MareCommonCaptainGender")~="male" then return false end
 local key="captain_korea_"..suffix
 local expected=AssetIds["People/captain_source_"..key]
 local item=char:FindFirstChild(name)
 -- Exact registered Joseon gat also uses the existing mounted-room-model path.
 if suffix=="hat" and item and item:GetAttribute("MareCaptainRoomModel")==true
  and item:GetAttribute("CaptainSlotKey")=="acc_korea_gat" and AssetIds["People/acc_korea_gat"]==124934367570685 then
  key,expected="acc_korea_gat",124934367570685
 end
 local target=char:FindFirstChild(bodyName)
 if not expected or not item or not target or not target:IsA("BasePart")
  or item:GetAttribute("MareCaptainSlot")~=true or item:GetAttribute("CaptainSlotKey")~=key
  or item:GetAttribute("RegisteredAssetId")~=expected then return false end
 local count,anchor,lo=0,false,math.huge
 for _,p in item:GetDescendants() do
  if p:IsA("MeshPart") and p.MeshId~="" and p.Transparency<0.95 then
   if p.LocalTransparencyModifier>=0.95 and (hidden[p]==nil or hidden[p]>=0.95) then return false end
   local ok,status=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,p.MeshId)
   if not ok or status~=Enum.AssetFetchStatus.Success then return false end
   if p.TextureID~="" then
    local texOk,texStatus=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,p.TextureID)
    if not texOk or texStatus~=Enum.AssetFetchStatus.Success then return false end
   end
   count+=1
   if bodyName=="Head" then
    local cf,half=p.CFrame,p.Size/2
    for _,sx in {-1,1} do for _,sy in {-1,1} do for _,sz in {-1,1} do
     lo=math.min(lo,target.CFrame:PointToObjectSpace(cf*Vector3.new(sx*half.X,sy*half.Y,sz*half.Z)).Y)
    end end end
   end
  elseif p:IsA("JointInstance") or p:IsA("WeldConstraint") then
   if p.Enabled and p.Active then
    local other=if p.Part0==target then p.Part1 elseif p.Part1==target then p.Part0 else nil
    if other and other:IsDescendantOf(item) then anchor=true end
   end
  end
 end
 if count==0 or not anchor then return false end
 if bodyName=="Head" then
  -- Existing server hat-height convention: no brow clipping or floating.
  return lo>=target.Size.Y*0.15-0.03 and lo<=target.Size.Y/2+0.25
 end
 return true
end
local function koreanHatReady(char)
 return koreanSlotReady(char,"CaptainHat","hat","Head")
end
local function koreanShoesReady(char)
 return koreanSlotReady(char,"CaptainLeftShoe","shoe_left","LeftFoot")
  and koreanSlotReady(char,"CaptainRightShoe","shoe_right","RightFoot")
end
-- Keep only exact mounted national hats while the common body is in use.
-- These source GLBs have distinct headwear meshes; the stock Spain hat is fallback
-- until the server's registered country slot, original meshes and live welds are ready.
local southernHats={
 captain_source_ottoman={key="captain_ottoman_hat",id=120766763715264,names={
  ["Turban wrap"]=true,["Turban fold 0"]=true,["Turban fold 1"]=true,["Turban fold 2"]=true,
  ["Turban fold 3"]=true,["Inner cap"]=true,["Sorguc plume"]=true,["Plume jewel"]=true,["Jewel mount"]=true}},
 captain_source_swahili={key="captain_swahili_hat",id=128092536629953,names={
  ["Kofia cap"]=true,["Kofia embroidery 0"]=true,["Kofia embroidery 1"]=true,["Kofia embroidery 2"]=true}},
 captain_source_malabar={key="captain_malabar_hat",id=132603647728230,names={
  ["Head wrap"]=true,["Wrap end"]=true,["Wrap border"]=true}},
}
-- Ottoman women's scarf is the exact existing separate female source. Its cap
-- seats independently of the hanging drape; never substitute the men's wrap.
local ottomanFemaleHat={key="captain_ottoman_hat",id=92302894934339,seat="Head scarf",rim=0.14,names={
 ["Head scarf"]=true,["Scarf drape"]=true,["Scarf band"]=true}}
-- This exact Swahili female portrait depicts its head wrap; keep only its already fitted scarf.
local swahiliFemaleHat02={key="captain_swahili_hat",id=77406765638502,seat="Head scarf",rim=0.14,names={
 ["Head scarf"]=true,["Scarf drape"]=true,["Scarf band"]=true}}
local function southernHatReady(char)
 if not char then return false end
 local gender=char:GetAttribute("MareCommonCaptainGender")
 if gender~=char:GetAttribute("CaptainResolvedGender") then return false end
 local desired=char:GetAttribute("CaptainDesiredSource")
 local rule=if gender=="male" then southernHats[desired]
  elseif gender=="female" and desired=="captain_source_ottoman" then ottomanFemaleHat
  elseif gender=="female" and desired=="captain_source_swahili" and char:GetAttribute("CaptainDesiredPortrait")=="hv2:swahili:02" then swahiliFemaleHat02 else nil
 if not rule then return false end
 local sourceKey="captain_source_"..rule.key..(if rule.seat then "_f_v2" else "_v2")
 local item,head=char:FindFirstChild("CaptainHat"),char:FindFirstChild("Head")
 local source=people:FindFirstChild(sourceKey)
 if AssetIds["People/"..sourceKey]~=rule.id or not source or not source:IsA("Model")
  or source:GetAttribute("RobloxAiReplacement")==true or not item or not item:IsA("Model")
  or item:GetAttribute("RobloxAiReplacement")==true
  or not head or not head:IsA("BasePart") or item:GetAttribute("MareCaptainSlot")~=true
  or item:GetAttribute("MareCaptainRoomModel")==true or item:GetAttribute("CaptainSlotKey")~=rule.key
  or item:GetAttribute("CaptainVisualSourceKey")~=sourceKey or item:GetAttribute("RegisteredAssetId")~=rule.id
  or (rule.seat and item:GetAttribute("MareCaptainHatSeat")~=true) then return false end
 local original,seen,attached={},{},{}
 local lo=math.huge
 for _,p in source:GetDescendants() do
  if p:IsA("MeshPart") and p.Transparency<0.95 then
   if not rule.names[p.Name] or original[p.Name] or p.MeshId=="" then return false end
   original[p.Name]=p
  end
 end
 for _,p in item:GetDescendants() do
  if p:IsA("MeshPart") and p.Transparency<0.95 then
   local src=original[p.Name]
   if not src or seen[p.Name] or p.MeshId~=src.MeshId or p.TextureID~=src.TextureID or p.Anchored
    or p:FindFirstChildOfClass("SurfaceAppearance") then return false end
   if p.LocalTransparencyModifier>=0.95 and (hidden[p]==nil or hidden[p]>=0.95) then return false end
   local ok,status=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,p.MeshId)
   if not ok or status~=Enum.AssetFetchStatus.Success then return false end
   if p.TextureID~="" then
    local texOk,texStatus=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,p.TextureID)
    if not texOk or texStatus~=Enum.AssetFetchStatus.Success then return false end
   end
   seen[p.Name]=p
   if not rule.seat or p.Name==rule.seat then
    local cf,half=p.CFrame,p.Size/2
    for _,sx in {-1,1} do for _,sy in {-1,1} do for _,sz in {-1,1} do
     lo=math.min(lo,head.CFrame:PointToObjectSpace(cf*Vector3.new(sx*half.X,sy*half.Y,sz*half.Z)).Y)
    end end end
   end
  elseif p:IsA("BasePart") and p.Transparency<0.95 then return false
  elseif p:IsA("JointInstance") or p:IsA("WeldConstraint") then
   if p.Enabled and p.Active then
    local other=if p.Part0==head then p.Part1 elseif p.Part1==head then p.Part0 else nil
    if other and other:IsDescendantOf(item) then attached[other]=true end
   end
  end
 end
 for name in rule.names do
  if not seen[name] or not attached[seen[name]] then return false end
 end
 -- The existing female fit stamps this exact scarf cap at 0.14 of head height.
 -- Its drape can legitimately hang lower; all three parts still require their own live weld.
 if rule.seat then return math.abs(lo-head.Size.Y*rule.rim)<=0.03 end
 -- Existing common fallback brow/crown bounds for the three male hats.
 return lo>=head.Size.Y*0.15-0.03 and lo<=head.Size.Y/2+0.25
end
local function regionalHatReady(char)
 return koreanHatReady(char) or southernHatReady(char)
end
local function hideOld(char,hidden,regionalShoes)
 local regionalHat,koreanShoes=regionalHatReady(char),koreanShoesReady(char)
 for _,name in oldSlots do
  local item=char:FindFirstChild(name)
  if item then
   for _,p in item:GetDescendants() do
    if p:IsA("BasePart") then
     if ((regionalShoes or koreanShoes) and (name=="CaptainLeftShoe" or name=="CaptainRightShoe"))
      or (regionalHat and name=="CaptainHat") then
      if hidden[p]~=nil then p.LocalTransparencyModifier=hidden[p];hidden[p]=nil end
     else
      if hidden[p]==nil then hidden[p]=p.LocalTransparencyModifier end
      p.LocalTransparencyModifier=1
     end
    end
   end
  end
 end
end
local contentJob
-- task.cancel closes a scheduled coroutine; a failed cancellation is not completion.
-- Roblox may still fetch cached content internally; abandoned callbacks cannot publish results.
local function retireContentJob(job)
 if not job or job.done then return true end
 job.abandoned=true
 if not job.thread then return false end
 if coroutine.status(job.thread)=="dead" then job.done=true;return true end
 local cancelled=pcall(task.cancel,job.thread)
 if cancelled and coroutine.status(job.thread)=="dead" then job.done=true;return true end
 return false
end
local function preload(char,g,body)
 local deadline=os.clock()+60
 local items={}
 for _,key in assetsFor(g,body) do
  if not AssetIds["People/"..key] then return false,"UNREGISTERED "..key end
  local source=people:FindFirstChild(key)
  while not source and valid(char,g) and os.clock()<deadline do task.wait(0.5); source=people:FindFirstChild(key) end
  if not source then return false,"PENDING "..key end
  local count=0
  for _,part in source:GetDescendants() do
   if part:IsA("MeshPart") and part.MeshId~="" then count+=1; table.insert(items,part) end
  end
  if count==0 then return false,"NO_MESH "..key end
 end
 if not valid(char,g) then return false,"CHANGED" end
 local done, failure=false,nil
 local job={char=char,gender=g,done=false}
 contentJob=job
 local states={}
 local function idKey(id) return tostring(id):match('^rbxassetid://(%d+)$') or tostring(id):match('[?&]id=(%d+)') or tostring(id) end
 job.thread=task.spawn(function()
  local ok,err=pcall(function()
   ContentProvider:PreloadAsync(items,function(id,status)
    if job.abandoned then return end
    states[idKey(id)]=status
    if status~=Enum.AssetFetchStatus.Success and not failure then failure=tostring(id).." "..tostring(status) end
   end)
  end)
  if not ok then failure=tostring(err) end
  done=true; job.done=true
 end)
 deadline=os.clock()+15
 while not done and valid(char,g) and os.clock()<deadline do task.wait(0.1) end
 if not valid(char,g) then
  retireContentJob(job)
  return false,"CHANGED"
 end
 if not done then
  return false,if retireContentJob(job) then "CONTENT_TIMEOUT" else "CONTENT_HOLD"
 end
 if failure then return false,"CONTENT_FAIL "..failure end
 for _,mesh in items do
  local state=states[idKey(mesh.MeshId)]
  if not state then local ok,result=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,mesh.MeshId); if ok then state=result end end
  if state~=Enum.AssetFetchStatus.Success then return false,"CONTENT_FAIL "..mesh.Name.." "..tostring(mesh.MeshId).." "..tostring(state) end
 end
 return true
end
local function regionalBodyReady(char)
 local portrait=char:GetAttribute("CaptainDesiredPortrait")
 local garment=char:FindFirstChild("CaptainSevilleV33Preview")
 return char:GetAttribute("CaptainSevilleV33Pilot")==true
  and type(portrait)=="string" and portrait:match("^hv2:spain:0[1-6]$")
  and char:GetAttribute("MareSevilleRegionalBodyReady")==true
  and garment and garment:IsA("Model")
end
local commonBodyHidden={}
-- The only accepted alternate torso is the exact already-registered plain source
-- chosen by Pose. Its original GLB contains one Male_Peasant_Body mesh (no images).
-- Do not mistake a shelf name or a leftover/duplicate torso for a mounted replacement.
local function mountedBody(char)
 local item,body,count=nil,nil,0
 for _,child in char:GetChildren() do
  if child.Name==bodySlotName(COMMON_BODY_OLD) or child.Name==bodySlotName(COMMON_BODY_PLAIN) then
   item,body,count=child,if child.Name==bodySlotName(COMMON_BODY_PLAIN) then COMMON_BODY_PLAIN else COMMON_BODY_OLD,count+1
  end
 end
 if count~=1 then return nil,"BODY_SLOT_COUNT" end
 if body==COMMON_BODY_OLD then return body end -- keep prior old-body readiness behavior
 local source=people:FindFirstChild(body)
 local torso=char:FindFirstChild("UpperTorso")
 if not source or not torso then return nil,"BODY_PENDING" end
 if AssetIds["People/"..body]~=105933050752249 or not source:IsA("Model")
  or source:GetAttribute("RobloxAiReplacement")==true or not item:IsA("Model")
  or item:GetAttribute("RobloxAiReplacement")==true or item:GetAttribute("MareWardrobeId")~=nil
  or item:GetAttribute("MareCaptainSlot")==true or not torso:IsA("BasePart") then return nil,"BODY_SOURCE" end
 local function oneMesh(container)
  local mesh
  for _,p in container:GetDescendants() do
   if p:IsA("BasePart") and p.Transparency<0.95 then
    if mesh or not p:IsA("MeshPart") or p.Name~="Male_Peasant_Body" or p.MeshId==""
     or p:FindFirstChildOfClass("SurfaceAppearance") then return nil end
    mesh=p
   end
  end
  return mesh
 end
 local original,mesh=oneMesh(source),oneMesh(item)
 if not original or not mesh or original.MeshId~=mesh.MeshId or original.TextureID~=mesh.TextureID
  or mesh.Anchored then return nil,"BODY_SOURCE" end
 if mesh.LocalTransparencyModifier>=0.95 and (commonBodyHidden[mesh]==nil or commonBodyHidden[mesh]>=0.95) then
  return nil,"BODY_PENDING"
 end
 local ok,status=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,mesh.MeshId)
 if not ok or status~=Enum.AssetFetchStatus.Success then return nil,"BODY_PENDING" end
 if mesh.TextureID~="" then
  local tx,ts=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,mesh.TextureID)
  if not tx or ts~=Enum.AssetFetchStatus.Success then return nil,"BODY_PENDING" end
 end
 for _,joint in item:GetDescendants() do
  if (joint:IsA("JointInstance") or joint:IsA("WeldConstraint")) and joint.Enabled and joint.Active
   and ((joint.Part0==torso and joint.Part1==mesh) or (joint.Part1==torso and joint.Part0==mesh)) then return body end
 end
 return nil,"BODY_PENDING"
end
local function regionalShoesReady(char)
 return regionalBodyReady(char) and char:GetAttribute("MareSevilleRegionalShoesReady")==true
end
local function coveredSlot(i,char)
 return (i<=2 and regionalBodyReady(char)) or ((i==3 or i==4) and (regionalShoesReady(char) or koreanShoesReady(char)))
  or (i==5 and regionalHatReady(char))
end
local function syncRegionalBody(char,g)
 local active=regionalBodyReady(char) or koreanShoesReady(char) or regionalHatReady(char)
 if not active then restore(commonBodyHidden);return end
 local body=mountedBody(char)
 local slots=slotsFor(g,body)
 for i=1,5 do
  if i==1 and not body then continue end
  local replace=coveredSlot(i,char)
  local item=char:FindFirstChild(slots[i])
  if item then
   for _,part in item:GetDescendants() do
    if part:IsA("MeshPart") and part.Transparency<0.95 then
     if replace then
      if commonBodyHidden[part]==nil and part.LocalTransparencyModifier<0.95 then
       commonBodyHidden[part]=part.LocalTransparencyModifier
      end
      if commonBodyHidden[part]~=nil then part.LocalTransparencyModifier=1 end
     elseif commonBodyHidden[part]~=nil then
      part.LocalTransparencyModifier=commonBodyHidden[part];commonBodyHidden[part]=nil
     end
    end
   end
  end
 end
end
local function worn(char,g)
 local body=mountedBody(char)
 if not body then return false end
 for i,name in slotsFor(g,body) do
  local item=char:FindFirstChild(name)
  if not item then return false end
  local visible=false
  for _,p in item:GetDescendants() do
   if p:IsA("MeshPart") and p.MeshId~="" and p.Transparency<0.95
    and (p.LocalTransparencyModifier<0.95 or (commonBodyHidden[p]~=nil and coveredSlot(i,char))) then visible=true; break end
  end
  if not visible then return false end
 end
 return true
end
local function clear(char,g)
 if char and g then
  Pose.suppressUnsafeCommonSleeves(char)
  -- Both exact client common torso slot names belong to this fitter. A selected
  -- server CaptainOutfit is a separate slot and is never touched here.
  for _,item in char:GetChildren() do
   if (item.Name==bodySlotName(COMMON_BODY_OLD) or item.Name==bodySlotName(COMMON_BODY_PLAIN))
    and (item:IsA("Model") or item:IsA("Accessory")) and item:GetAttribute("MareWardrobeId")==nil
    and item:GetAttribute("MareCaptainSlot")~=true then item:Destroy() end
  end
  local slots=slotsFor(g,COMMON_BODY_OLD)
  for i=2,5 do local item=char:FindFirstChild(slots[i]); if item then item:Destroy() end end
 end
end
local tracked,gender=nil,nil
local mounted=false
local regionalConnection
-- Limit retries to transient material readiness and lost previously mounted common slots.
-- Retire an expired/invalidated preload before starting a new job. An uncancellable
-- thread keeps its explicit HOLD status, rather than silently blocking retries.
local MAX_RETRIES=3
local retryCount,retryAt=0,nil
local function scheduleRetry()
 if retryCount<MAX_RETRIES then retryAt=os.clock()+5*2^retryCount end
end
local function tryMount(char,g)
 retryAt=nil
 if not valid(char,g) then return end
 if not retireContentJob(contentJob) then
  report(char,"COMMON_CONTENT_HOLD");scheduleRetry();return
 end
 local rig=char:GetAttribute("MareOfficialRigJoints")
 if rig~=52 then
  report(char,"COMMON_RIG_FALLBACK")
  if rig==nil then scheduleRetry() end
  return
 end
 if not regionalConnection then
  regionalConnection=char:GetAttributeChangedSignal("MareSevilleRegionalBodyReady"):Connect(function()
   if valid(char,g) then
    if mounted then hideOld(char,hidden,regionalShoesReady(char)) end
    syncRegionalBody(char,g)
   end
  end)
 end
 Pose.suppressUnsafeCommonSleeves(char)
 report(char,"COMMON_PENDING")
 local chosenBody=preferredBody()
 local ok,reason=preload(char,g,chosenBody)
 if valid(char,g) and ok then
  if preferredBody()~=chosenBody then report(char,"COMMON_BODY_CHANGED");scheduleRetry();return end
  local fitted,result=pcall(Pose.applyRegisteredMobOutfit,char,false,g)
  if fitted and result then syncRegionalBody(char,g) end
  if fitted and result and worn(char,g) then
   mounted=true; hideOld(char,hidden,regionalShoesReady(char)); report(char,"COMMON_MOUNTED_BASE_SLEEVES")
  else
   local _,bodyReason=mountedBody(char)
   restore(commonBodyHidden);clear(char,g)
   report(char,"COMMON_FIT_FAIL "..tostring(if fitted then (char:GetAttribute("OutfitMissing") or bodyReason) else result))
   if fitted and result and bodyReason=="BODY_PENDING" then scheduleRetry() end
  end
 elseif valid(char,g) then
  report(char,"COMMON_"..tostring(reason))
  if reason=="CONTENT_TIMEOUT" or reason=="CONTENT_HOLD" or (type(reason)=="string" and (reason:match("^PENDING ") or reason:match("^CONTENT_FAIL "))) then scheduleRetry() end
 end
end
while true do
 local char=player.Character
 local g=commonGender(char)
 if tracked~=char or gender~=g then
  if regionalConnection then regionalConnection:Disconnect();regionalConnection=nil end
  restore(commonBodyHidden);restore(hidden);clear(tracked,gender)
  tracked,gender,mounted=char,g,false
  retryCount,retryAt=0,nil
  if char and g then tryMount(char,g) end
 elseif mounted and char and g then
  Pose.suppressUnsafeCommonSleeves(char)
  syncRegionalBody(char,g)
  if worn(char,g) then hideOld(char,hidden,regionalShoesReady(char))
  else restore(commonBodyHidden);restore(hidden);clear(char,g);mounted=false;report(char,"COMMON_LOST");scheduleRetry() end
 elseif char and g and retryAt and os.clock()>=retryAt then
  retryCount+=1
  tryMount(char,g)
 end
 task.wait(1)
end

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
local function assetsFor(gender)
 local prefix = gender .. "_peasant"
 -- The four combined arm sources include duplicate hands. Never preload/fit them.
 return {prefix .. "_body",prefix .. "_legs","outfit_boot",
  if gender == "female" then "acc_europe_bonnet" else "captain_source_captain_spain_hat"}
end
local function slotsFor(gender)
 local a=assetsFor(gender)
 return {"R15Asset_"..a[1].."_UpperTorso","R15Asset_"..a[2].."_UpperTorso",
  "R15Asset_outfit_boot_LeftLowerLeg","R15Asset_outfit_boot_RightLowerLeg","R15Asset_"..a[4].."_Head"}
end
local function report(char, status)
 char:SetAttribute("MareCommonCaptainStatus",status)
 print("[CaptainCommon]",status,game.PlaceVersion,char:GetAttribute("MareCommonCaptainGender"))
end
local function valid(char,g)
 return char.Parent and player.Character == char and char:GetAttribute("MareCommonCaptainGender") == g
end
local function restore(hidden)
 for p,t in hidden do if p.Parent then p.LocalTransparencyModifier=t end end
 table.clear(hidden)
end
local function hideOld(char,hidden,replacement)
 for _,name in oldSlots do
  local item=char:FindFirstChild(name)
  if item and not (replacement and (item==replacement[1] or item==replacement[2])) then
   for _,p in item:GetDescendants() do
    if p:IsA("BasePart") then
     if hidden[p]==nil then hidden[p]=p.LocalTransparencyModifier end
     p.LocalTransparencyModifier=1
    end
   end
  end
 end
end
local function preload(char,g)
 local deadline=os.clock()+60
 local items={}
 for _,key in assetsFor(g) do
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
 local done, failure=false,nil
 local states={}
 local function idKey(id) return tostring(id):match('^rbxassetid://(%d+)$') or tostring(id):match('[?&]id=(%d+)') or tostring(id) end
 task.spawn(function()
  local ok,err=pcall(function()
   ContentProvider:PreloadAsync(items,function(id,status)
    states[idKey(id)]=status
    if status~=Enum.AssetFetchStatus.Success and not failure then failure=tostring(id).." "..tostring(status) end
   end)
  end)
  if not ok then failure=tostring(err) end
  done=true
 end)
 deadline=os.clock()+15
 while not done and valid(char,g) and os.clock()<deadline do task.wait(0.1) end
 if not valid(char,g) then return false,"CHANGED" end
 if not done then return false,"CONTENT_TIMEOUT" end
 if failure then return false,"CONTENT_FAIL "..failure end
 for _,mesh in items do
  local state=states[idKey(mesh.MeshId)]
  if not state then local ok,result=pcall(ContentProvider.GetAssetFetchStatus,ContentProvider,mesh.MeshId); if ok then state=result end end
  if state~=Enum.AssetFetchStatus.Success then return false,"CONTENT_FAIL "..mesh.Name.." "..tostring(mesh.MeshId).." "..tostring(state) end
 end
 return true
end
local function regionalBodyReady(char,g)
 local picture = char:GetAttribute("CaptainDesiredPortrait")
 local expectedKey = if g=="male" and picture=="hv2:japan:02" then "captain_source_edo_m"
  elseif g=="female" and picture=="hv2:japan:01" then "captain_source_edo_f" else nil
 if not expectedKey then return false end
 local regional=char:FindFirstChild("CaptainEdoNativeGarment")
 if not (regional and regional:IsA("Model") and regional:GetAttribute("MareRegionalBodyReady")==true
  and regional:GetAttribute("MareRegionalPortrait")==picture
  and regional:GetAttribute("MareRegionalAssetId")==AssetIds["People/"..expectedKey]) then return false end
 for _,part in regional:GetDescendants() do
  if part:IsA("MeshPart") and part.MeshId~="" and part.Transparency<0.95 and part.LocalTransparencyModifier<0.95 then return true end
 end
 return false
end
-- Edo has dedicated low footwear. Keep both common boots until both exact
-- registered regional models are attached, fetched and can be shown together.
local edoShoes = {
 {"CaptainLeftShoe","LeftFoot","captain_japan_shoe_left",135289647278037},
 {"CaptainRightShoe","RightFoot","captain_japan_shoe_right",93438665865155},
}
local shoeState, hiddenCommonShoes
hiddenCommonShoes={}
local function edoShoeParts(char)
 local shoes, meshes = {}, {}
 for i, spec in edoShoes do
  local name, footName, key, assetId=table.unpack(spec)
  local item, foot=char:FindFirstChild(name),char:FindFirstChild(footName)
  if not (item and item:IsA("Model") and foot and foot:IsA("BasePart")
   and item:GetAttribute("MareCaptainSlot")==true and item:GetAttribute("CaptainSlotKey")==key
   and item:GetAttribute("RegisteredAssetId")==assetId
   and AssetIds["People/captain_source_"..key]==assetId) then return end
  local count, sole=0,false
  for _,part in item:GetDescendants() do
   if not part:IsA("MeshPart") then continue end
   local w=part:FindFirstChildOfClass("WeldConstraint")
   if not (w and w.Enabled and w.Part0==foot and w.Part1==part and part.MeshId~=""
    and not part.Anchored and part.Transparency<.95
    and (part.Position-foot.Position).Magnitude<2) then return end
   count+=1; sole=sole or part.Name=="Footwear sole"; table.insert(meshes,part)
  end
  if count~=4 or not sole then return end
  shoes[i]=item
 end
 return shoes,meshes
end
local function readyEdoShoes(char,g)
 if not regionalBodyReady(char,g) then shoeState=nil; return nil end
 local shoes, meshes=edoShoeParts(char)
 if not shoes then shoeState=nil; return nil end
 if not shoeState or shoeState.left~=shoes[1] or shoeState.right~=shoes[2] then
  local request={left=shoes[1],right=shoes[2],ready=false}
  shoeState=request
  task.spawn(function()
   local failed=false
   local ok=pcall(function()
    ContentProvider:PreloadAsync(meshes,function(_,status)
     if status~=Enum.AssetFetchStatus.Success then failed=true end
    end)
    for _,mesh in meshes do
     if ContentProvider:GetAssetFetchStatus(mesh.MeshId)~=Enum.AssetFetchStatus.Success then failed=true end
    end
   end)
   request.ready=ok and not failed
  end)
 end
 if shoeState.ready then return shoes end
end
local function syncShoeVisibility(char,hidden,replacement)
 if not replacement then restore(hiddenCommonShoes); return false end
 local pair={}
 for index=3,4 do
  local name=if index==3 then "R15Asset_outfit_boot_LeftLowerLeg" else "R15Asset_outfit_boot_RightLowerLeg"
  local common=char:FindFirstChild(name)
  if not common then restore(hiddenCommonShoes); return false end
  pair[index]=common
 end
 -- Restore the two regional models before hiding any common shoe mesh.
 local visible={}
 for i,item in replacement do
  for _,part in item:GetDescendants() do
   if part:IsA("MeshPart") then
    if hidden[part]~=nil then part.LocalTransparencyModifier=hidden[part]; hidden[part]=nil end
    if part.Transparency<.95 and part.LocalTransparencyModifier<.95 then visible[i]=true end
   end
  end
 end
 if not (visible[1] and visible[2]) then restore(hiddenCommonShoes); return false end
 for _,common in pair do
  for _,part in common:GetDescendants() do
   if part:IsA("MeshPart") then
    if hiddenCommonShoes[part]==nil then hiddenCommonShoes[part]=part.LocalTransparencyModifier end
    part.LocalTransparencyModifier=1
   end
  end
 end
 return true
end
local function worn(char,g,regionalShoes)
 local regional=regionalBodyReady(char,g)
 for slot,name in slotsFor(g) do
  local item=char:FindFirstChild(name)
  if not item then return false end
  local visible=false
  for _,p in item:GetDescendants() do
   if p:IsA("MeshPart") and p.MeshId~="" and p.Transparency<0.95 and (p.LocalTransparencyModifier<0.95 or (regional and slot<=2) or (regionalShoes and (slot==3 or slot==4))) then visible=true; break end
  end
  if not visible then return false end
 end
 return true
end
local function clear(char,g)
 if char and g then
  Pose.suppressUnsafeCommonSleeves(char)
  for _,name in slotsFor(g) do local item=char:FindFirstChild(name); if item then item:Destroy() end end
 end
end
local tracked,gender=nil,nil
local hidden={}
local mounted=false
while true do
 local char=player.Character
 local g=char and char:GetAttribute("MareCommonCaptainGender")
 if g~="male" and g~="female" then g=nil end
 if tracked~=char or gender~=g then
  restore(hiddenCommonShoes); shoeState=nil
  restore(hidden); clear(tracked,gender)
  tracked,gender,mounted=char,g,false
  if char and g then
   if char:GetAttribute("MareOfficialRigJoints") ~= 52 then
    report(char,"COMMON_RIG_FALLBACK")
    continue
   end
   Pose.suppressUnsafeCommonSleeves(char)
   report(char,"COMMON_PENDING")
   local ok,reason=preload(char,g)
   if valid(char,g) and ok then
    local fitted,result=pcall(Pose.applyRegisteredMobOutfit,char,false,g)
    if fitted and result and worn(char,g) then
     mounted=true; hideOld(char,hidden); report(char,"COMMON_MOUNTED_BASE_SLEEVES")
    else
     clear(char,g)
     report(char,"COMMON_FIT_FAIL "..tostring(if fitted then char:GetAttribute("OutfitMissing") else result))
    end
   elseif valid(char,g) then report(char,"COMMON_"..tostring(reason)) end
  end
 elseif mounted and char and g then
  Pose.suppressUnsafeCommonSleeves(char)
  local replacement=readyEdoShoes(char,g)
  local regionalShoes=syncShoeVisibility(char,hidden,replacement)
  if worn(char,g,regionalShoes) then hideOld(char,hidden,if regionalShoes then replacement else nil)
  else restore(hiddenCommonShoes); shoeState=nil; restore(hidden); clear(char,g); mounted=false; report(char,"COMMON_LOST") end
 end
 task.wait(1)
end
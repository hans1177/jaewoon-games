-- The exact registered Edo men's costume; retain the existing outfit until ready.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local shared = rs:WaitForChild("Shared")
local Skin = require(shared:WaitForChild("CaptainGarmentSkin"))
local Appearance = require(shared:WaitForChild("CaptainSpawnAppearance"))
local AssetIds = require(shared:WaitForChild("AssetIds"))
local sourceKey = "captain_source_edo_m"
local registeredId = 114182035150475
if AssetIds["People/" .. sourceKey] ~= registeredId then return end
local people = rs:WaitForChild("MareAssets"):WaitForChild("People")
local player = Players.LocalPlayer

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
local function eligible(char, old)
 return char and player.Character == char and char.Parent and char:GetAttribute("MareOfficialRigJoints") == 52
  and old and old.Parent == char and old.Name == "CaptainOutfit"
  and old:GetAttribute("CaptainSourceKey") == sourceKey and old:GetAttribute("RegisteredAssetId") == registeredId
end

local function bodyReady(char)
 if not char:FindFirstChildOfClass("Humanoid") then return false end
 for name in rest do
  local part = char:FindFirstChild(name)
  if not part or not part:IsA("BasePart") then return false end
 end
 return true
end

local function prepare(char, old, source)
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
   if originalCarrier then return end
   originalCarrier = node.Parent
  end
 end
 local owner = originalCarrier and originalCarrier:FindFirstAncestorOfClass("Model")
 if not owner or (owner ~= source and not owner:IsDescendantOf(source)) or originalCarrier.Name ~= "RootPart" then return end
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
   if node:IsA("MeshPart") and node.MeshId ~= "" and node.HasSkinnedMesh and node.Transparency < 0.99 then
    Appearance.restoreFlatColor(node, sourceKey, registeredId, Color3.fromRGB)
    table.insert(cloth, node)
   elseif node.Name == "RootPart" and not node:IsA("MeshPart") then
    if carrier then m:Destroy(); return end
    carrier = node
   end
  end
 end
 if not carrier or #cloth ~= 10 then m:Destroy(); return end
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
 local n=0
 local failed=false
 local ok=pcall(game.ContentProvider.PreloadAsync,game.ContentProvider,cloth,function(_,s)
  if s==Enum.AssetFetchStatus.Success then n+=1 else failed=true end
 end)
 if #cloth~=10 or not ok or failed or n==0 then warn("[CaptainEdoNativeGarment] meshes unavailable", #cloth, n) m:Destroy() return end
 local neutralTorso
 for _,p in cloth do if p.Name:lower()=="cut garment body edo-m" then neutralTorso=p break end end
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
 -- Expand the cut torso only. Preserve the imported mesh-to-bone coordinate space for limbs.
 for _,a in {torso} do
  local cf=a.CFrame
  local sx,sy,sz=localFactor(cf.RightVector),localFactor(cf.UpVector),localFactor(cf.LookVector)
  if not sx or not sy or not sz then warn("[CaptainEdoNativeGarment] unexpected torso axes", a.Name) m:Destroy() return end
  local pos=garmentAnchor+(cf.Position-garmentAnchor)*factors
  a.Size=a.Size*Vector3.new(sx,sy,sz)
  a.CFrame=CFrame.new(pos)*cf.Rotation
 end
 local postCenter=bounds({torso})
 local targetAnchor=Vector3.new(postCenter.X,garmentAnchor.Y,postCenter.Z)
 local relative=CFrame.new(pvt.Position-targetAnchor)*pvt.Rotation


 if not eligible(char, old) or source.Parent ~= people then m:Destroy(); return end
 local bodyTorso = rest.UpperTorso.Position
 local hidden, covered = {}, {}
 local weld, base, rows, conn
 local function restore()
  for part, prior in hidden do
   if part.Parent and part.Transparency == 1 then part.Transparency = prior end
  end
  for part, prior in covered do
   if part.Parent == char and part.Transparency == 1 then part.Transparency = prior end
  end
  table.clear(hidden)
  table.clear(covered)
  if m.Parent then m.Parent = nil end
  if weld then weld:Destroy(); weld = nil end
  for _, part in parts do
   if part:IsDescendantOf(m) then part.Anchored = true end
  end
  rows = nil
 end
 local closed = false
 local function close()
  if closed then return end
  closed = true
  if conn then conn:Disconnect() end
  restore()
  m:Destroy()
 end
 local function update()
  if not eligible(char, old) or source.Parent ~= people or root.Parent ~= char or human.Parent ~= char
   or upper.Parent ~= char or (rows and m.Parent ~= char) then close(); return end
  local cam = workspace.CurrentCamera
  local wearing = cam and cam.CameraType == Enum.CameraType.Custom and cam.CameraSubject == human and not root.Anchored
  if not wearing then
   if rows then restore() end
   return
  end
  if not rows then
   m:PivotTo(root.CFrame * CFrame.new(bodyTorso) * relative)
   local candidate = Skin.capture(m, char, neutral, true)
   if not candidate or #candidate ~= 11 then close(); return end
   weld = Skin.attachNativeImport(m, root, 10, Instance.new)
   if not weld then close(); return end
   base = weld.C0
   Skin.apply(candidate, CFrame.new)
   rows = candidate
   m.Parent = char
   for _, node in old:GetDescendants() do
    if node:IsA("MeshPart") then hidden[node] = node.Transparency; node.Transparency = 1 end
   end
   for _, name in coverage do
    local body = char:FindFirstChild(name)
    if body and neutral[body] then covered[body] = body.Transparency; body.Transparency = 1 end
   end
  end
  local delta = root.CFrame:PointToObjectSpace(upper.Position) - bodyTorso
  weld.C0 = CFrame.new(math.clamp(delta.X,-0.75,0.75),math.clamp(delta.Y,-0.75,0.75),math.clamp(delta.Z,-0.75,0.75)) * base
  Skin.apply(rows, CFrame.new)
 end
 conn = RunService.PostSimulation:Connect(update)
 return close
end

local attemptedOutfit, attemptedSource, release
while script.Parent do
 local char = player.Character
 local old = char and char:FindFirstChild("CaptainOutfit")
 local source = people:FindFirstChild(sourceKey)
 if old ~= attemptedOutfit or source ~= attemptedSource or not eligible(char, old) then
  if release then release(); release = nil end
  attemptedOutfit, attemptedSource = nil, nil
  if eligible(char, old) and source and source:IsA("Model")
   and bodyReady(char) then
   attemptedOutfit, attemptedSource = old, source
   release = prepare(char, old, source)
  end
 end
 task.wait(0.5)
end
if release then release() end

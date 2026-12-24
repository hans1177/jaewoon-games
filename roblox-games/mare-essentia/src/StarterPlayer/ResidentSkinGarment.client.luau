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
if not (okS and okA and okI) then return end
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
local TINTS = { -- 주민마다 같은 옷이라도 색을 조금씩 다르게(원색 그대로 / 흙빛 / 회색빛 / 진하게)
 nil, Color3.fromRGB(120, 92, 64), Color3.fromRGB(128, 128, 122), Color3.fromRGB(40, 36, 44),
}

local function shelf()
 local lib = rs:FindFirstChild("MareAssets")
 return lib and lib:FindFirstChild("People")
end

local function sourceFor(model)
 local culture = model:GetAttribute("AppearanceCulture")
 local gender = model:GetAttribute("AppearanceGender")
 if type(culture) ~= "string" or (gender ~= "male" and gender ~= "female") then return nil end
 local g = if gender == "female" then "f" else "m"
 local people = shelf()
 if not people then return nil end
 local east = EAST[culture]
 if east then
  if east == "edo" and g == "f" then return nil end -- 겹 고소데는 선장 전용 보정이 필요해 주민은 제외
  local key = "captain_source_" .. east .. "_" .. g
  if type(AssetIds["People/" .. key]) == "number" and people:FindFirstChild(key) then return key, "cut garment body " .. east .. "-" .. g, g end
  return nil
 end
 local nation = CULTURE_NATION[culture]
 if not nation then return nil end
 for _, ver in { "skin3", "skin2", "skin" } do
  local key = "captain_source_" .. nation .. "_" .. ver .. "_" .. g
  if type(AssetIds["People/" .. key]) == "number" and people:FindFirstChild(key) then return key, "cut garment body " .. nation .. "-" .. g, g end
 end
 return nil
end

local function hash(s)
 local h = 0
 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 1000003 end
 return h
end

local active = {} -- model -> state

local function restore(st)
 for p, v in st.hidden do if p.Parent then p.LocalTransparencyModifier = v end end
 if st.garment then st.garment:Destroy() end
 st.hidden = {}
 st.rows = nil
end

local BODY = {}
for k in REST do BODY[k] = true end
local KEEP_WORDS = { "hair", "hat", "beard", "cap", "helmet", "turban", "bonnet", "acc_", "gat", "hood", "veil", "scarf", "kofia" }

local function wear(model)
 local key, torsoName, g = sourceFor(model)
 if not key then return nil end
 local root = model:FindFirstChild("HumanoidRootPart")
 local upper = model:FindFirstChild("UpperTorso")
 if not (root and upper and root:IsA("BasePart") and upper:IsA("BasePart")) then return nil end
 local source = shelf():FindFirstChild(key)
 local carrierSrc
 for _, node in source:GetDescendants() do
  if node:IsA("Bone") and node.Name == "Root" and node.Parent and node.Parent:IsA("BasePart") then carrierSrc = node.Parent break end
 end
 local owner = carrierSrc and carrierSrc:FindFirstAncestorOfClass("Model")
 if not owner or carrierSrc.Name ~= "RootPart" then return nil end
 local m = owner:Clone()
 local cloth, carrier = {}, nil
 local tint = TINTS[(hash(model.Name) % #TINTS) + 1]
 for _, node in m:GetDescendants() do
  if node:IsA("LuaSourceContainer") or node:IsA("Humanoid") or node:IsA("Animator") then node:Destroy()
  elseif node:IsA("BasePart") then
   node.Anchored = true
   node.CanCollide, node.CanTouch, node.CanQuery, node.Massless = false, false, false, true
   if node:IsA("MeshPart") and node.MeshId ~= "" and node.Transparency < 0.99 then
    Appearance.restoreFlatColor(node, key, AssetIds["People/" .. key], Color3.fromRGB)
    if tint and not node.Name:lower():find("trim", 1, true) then node.Color = node.Color:Lerp(tint, 0.35) end
    table.insert(cloth, node)
   elseif node.Name == "RootPart" and not node:IsA("MeshPart") then carrier = node end
  end
 end
 if not carrier or #cloth == 0 then m:Destroy() return nil end
 m.PrimaryPart = carrier
 local torso
 for _, p in cloth do if p.Name:lower() == torsoName then torso = p break end end
 if not torso then m:Destroy() return nil end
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
 if scale < 0.05 or scale > 30 then m:Destroy() return nil end
 m:ScaleTo(m:GetScale() * scale)
 local tc, ts = bounds({ torso })
 local fitX, fitZ = math.clamp((upper.Size.X + 0.08) / ts.X, 1, 1.3), math.clamp((upper.Size.Z + 0.08) / ts.Z, 1, 1.9)
 local cf = torso.CFrame
 local function lf(d)
  local x, y, z = math.abs(d.X), math.abs(d.Y), math.abs(d.Z)
  return x * fitX + y + z * fitZ
 end
 torso.Size = torso.Size * Vector3.new(lf(cf.RightVector), lf(cf.UpVector), lf(cf.LookVector))
 local pvt = m:GetPivot()
 local post = bounds({ torso })
 local relative = CFrame.new(pvt.Position - Vector3.new(post.X, tc.Y, post.Z)) * pvt.Rotation
 local bodyTorso = REST.UpperTorso * bodyScale
 local neutral = {}
 for name, pos in REST do
  local part = model:FindFirstChild(name)
  if part and part:IsA("BasePart") then neutral[part] = CFrame.new(pos * bodyScale) end
 end
 m:PivotTo(root.CFrame * CFrame.new(bodyTorso) * relative)
 local rows = Skin.capture(m, model, neutral, true)
 if not rows or #rows ~= 11 then m:Destroy() return nil end
 local weld = Skin.attachNativeImport(m, root, #cloth, Instance.new)
 if not weld then m:Destroy() return nil end
 local st = { garment = m, rows = rows, weld = weld, base = weld.C0, root = root, upper = upper, bodyTorso = bodyTorso, hidden = {} }
 Skin.apply(rows, CFrame.new)
 m.Name = "ResidentSkinGarment"
 m.Parent = model
 -- 기존 딱딱한 주민 옷(몸통·바지 조각)과 블록 몸을 숨긴다. 머리카락·모자·수염·장신구는 남긴다.
 local covered = { UpperTorso = true, LowerTorso = true, LeftUpperArm = true, RightUpperArm = true, LeftLowerArm = true, RightLowerArm = true }
 if g == "m" then
  covered.LeftUpperLeg, covered.RightUpperLeg, covered.LeftLowerLeg, covered.RightLowerLeg = true, true, true, true
 end
 local skirtTone
 for _, p in cloth do
  local n = p.Name:lower()
  if n:find("skirt", 1, true) or n:find("chima", 1, true) then skirtTone = p.Color break end
 end
 for _, child in model:GetChildren() do
  if child:IsA("BasePart") and covered[child.Name] then
   st.hidden[child] = child.LocalTransparencyModifier
   child.LocalTransparencyModifier = 1
  elseif child:IsA("BasePart") and skirtTone and (child.Name == "LeftUpperLeg" or child.Name == "RightUpperLeg" or child.Name == "LeftLowerLeg" or child.Name == "RightLowerLeg") then
   child.Color = skirtTone
  elseif (child:IsA("Model") or child:IsA("Accessory")) and child ~= m and string.sub(child.Name, 1, 9) == "R15Asset_" then
   local lname = child.Name:lower()
   local keep = false
   for _, w in KEEP_WORDS do if lname:find(w, 1, true) then keep = true break end end
   if not keep then
    for _, p in child:GetDescendants() do
     if p:IsA("BasePart") then st.hidden[p] = p.LocalTransparencyModifier; p.LocalTransparencyModifier = 1 end
    end
   end
  end
 end
 return st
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
    restore(st); active[model] = nil; count -= 1
   end
  end
  for _, c in candidates() do
   if count >= MAX or c.dist > NEAR then break end
   if not active[c.model] and not failed[c.model] then
    local ok, st = pcall(wear, c.model)
    if ok and st then active[c.model] = st; count += 1 else failed[c.model] = true end
   end
  end
 end
 for model, st in active do
  local ok = pcall(function()
   if not st.garment.Parent or st.weld.Parent == nil then error("lost") end
   local delta = st.root.CFrame:PointToObjectSpace(st.upper.Position) - st.bodyTorso
   st.weld.C0 = CFrame.new(math.clamp(delta.X, -0.75, 0.75), math.clamp(delta.Y, -0.75, 0.75), math.clamp(delta.Z, -0.75, 0.75)) * st.base
   Skin.apply(st.rows, CFrame.new)
  end)
  if not ok then restore(st); active[model] = nil; failed[model] = true end
 end
end)

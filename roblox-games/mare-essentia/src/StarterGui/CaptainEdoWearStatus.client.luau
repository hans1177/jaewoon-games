-- Independent local status; no dependency on the wardrobe script, camera or outfit.
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui, panel, summary, cloneRow, bootRow, swapRow
local collapsed = false
local diagnosticKey = "MareWardrobeDiagnostics"
local studio = game:GetService("RunService"):IsStudio()

-- Per-client, opt-in display only. Wardrobe attributes and console logs keep running.
local function diagnosticsEnabled()
 local requested = player:GetAttribute(diagnosticKey)
 if requested ~= nil then return requested == true end
 return studio and workspace:GetAttribute(diagnosticKey) == true
end

local function row(parent, y, height)
 local label = Instance.new("TextLabel")
 label.BackgroundTransparency = 1
 label.Position = UDim2.fromOffset(7, y)
 label.Size = UDim2.new(1, -14, 0, height)
 label.Font = Enum.Font.Gotham
 label.TextSize = 12
 label.TextColor3 = Color3.fromRGB(240, 241, 244)
 label.TextXAlignment = Enum.TextXAlignment.Left
 label.TextWrapped = true
 label.Parent = parent
 return label
end

local function createPanel()
 gui = Instance.new("ScreenGui")
 gui.Name = "MareEdoWardrobeStatus"
 gui.DisplayOrder = 90
 gui.ResetOnSpawn = false
 panel = Instance.new("Frame")
 panel.BackgroundColor3 = Color3.fromRGB(26, 29, 40)
 panel.BackgroundTransparency = 0.12
 panel.BorderSizePixel = 0
 panel.AnchorPoint = Vector2.new(0.5, 0)
 panel.Position = UDim2.new(0.5, 0, 0, 44)
 panel.Size = UDim2.new(0.86, 0, 0, 112)
 panel.Parent = gui
 local constraint = Instance.new("UISizeConstraint")
 constraint.MaxSize = Vector2.new(340, 112)
 constraint.Parent = panel
 summary = row(panel, 3, 20)
 summary.Size = UDim2.new(1, -119, 0, 20)
 cloneRow = row(panel, 25, 16)
 bootRow = row(panel, 43, 18)
 swapRow = row(panel, 61, 43)

 local toggle = Instance.new("TextButton")
 toggle.AnchorPoint = Vector2.new(1, 0)
 toggle.Position = UDim2.new(1, -47, 0, 1)
 toggle.Size = UDim2.fromOffset(64, 44)
 toggle.BackgroundTransparency = 1
 toggle.TextColor3 = Color3.fromRGB(204, 221, 250)
 toggle.TextSize = 12
 toggle.Text = "접기"
 toggle.Parent = panel
 toggle.Activated:Connect(function()
  collapsed = not collapsed
  panel.Size = if collapsed then UDim2.fromOffset(116, 46) else UDim2.new(0.86, 0, 0, 112)
  toggle.Text = if collapsed then "복장 진단" else "접기"
  summary.Visible = not collapsed
  cloneRow.Visible = not collapsed
  bootRow.Visible = not collapsed
  swapRow.Visible = not collapsed
 end)
 local close = Instance.new("TextButton")
 close.AnchorPoint = Vector2.new(1, 0)
 close.Position = UDim2.new(1, -2, 0, 1)
 close.Size = UDim2.fromOffset(44, 44)
 close.BackgroundTransparency = 1
 close.TextColor3 = Color3.fromRGB(204, 221, 250)
 close.TextSize = 16
 close.Text = "×"
 close.Parent = panel
 close.Activated:Connect(function()
  player:SetAttribute(diagnosticKey, false)
  gui.Enabled = false
 end)
 gui.Enabled = diagnosticsEnabled()
 gui.Parent = playerGui
end

local priorCharacter, entered
while script.Parent do
 local char = player.Character
 if char ~= priorCharacter then priorCharacter, entered = char, nil end
 local portrait = char and char:GetAttribute("CaptainDesiredPortrait")
 local outfit = char and char:FindFirstChild("CaptainOutfit")
 local mounted = outfit and outfit:GetAttribute("PortraitId")
 local isEdo = type(portrait) == "string" and portrait:match("^hv2:japan:")
  or type(mounted) == "string" and mounted:match("^hv2:japan:")
 local commonGender = char and char:GetAttribute("MareCommonCaptainGender")
 local isCommon = commonGender == "male" or commonGender == "female"
 if isEdo or isCommon then
  if not entered then entered = os.clock() end
 end
 if (isEdo or isCommon) and diagnosticsEnabled() then
  if not gui then createPanel() end
  gui.Enabled = true
  local scripts = player:FindFirstChild("PlayerScripts")
  local folder = scripts and scripts:FindFirstChild("Client")
  local wear = folder and folder:FindFirstChild(if isCommon then "CaptainCommonWardrobe" else "CaptainEdoNativeGarment")
  local limit = os.clock() - entered >= 10
  local cloned = if wear then "CLONED" elseif limit then "NOT_CLONED" else "CLONE_PENDING"
  local boot = wear and wear:GetAttribute(if isCommon then "MareCommonBoot" else "MareEdoBoot")
  local bootError = wear and wear:GetAttribute("MareEdoBootError")
  local started = if wear and not wear:IsA("LocalScript") then "WRONG_CLASS"
   elseif wear and wear.Disabled then "DISABLED"
   elseif bootError then "BOOT_FAIL: " .. bootError
   elseif boot == "READY" then "STARTED / BOOT_READY"
   elseif boot then "STARTED / " .. boot
   elseif wear and limit then "NOT_STARTED" else "BOOT_PENDING"
  local swap = char:GetAttribute(if isCommon then "MareCommonCaptainStatus" else "MareEdoSwap")
  local serverAsset = outfit and outfit:GetAttribute("RegisteredAssetId")
  summary.Text = (if isCommon then "공용복장 " .. (if commonGender == "male" then "남" else "여") else "복장 진단") .. " · v" .. game.PlaceVersion .. " · " .. tostring(portrait or mounted)
  cloneRow.Text = "1  " .. cloned
  bootRow.Text = "2  " .. started
  swapRow.Text = "3  " .. (if not wear or not boot or bootError or not swap then
   "SWAP_PENDING | " .. (if serverAsset then "서버 부착 " .. tostring(serverAsset) else "서버 부착 대기")
   else swap)
 elseif gui then
  gui.Enabled = false
 end
 task.wait(0.5)
end
if gui then gui:Destroy() end

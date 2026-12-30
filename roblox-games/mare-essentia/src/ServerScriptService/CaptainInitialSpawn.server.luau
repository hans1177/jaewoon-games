-- The approved 52-joint StarterCharacter is inserted asynchronously by AssetLoader.
-- Do not let the first platform avatar spawn before that template exists.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local rs = game:GetService("ReplicatedStorage")
local states = {}
-- The resident renderer explicitly colors its official block body before fitting
-- any mesh clothing. Mirror that fallback on the captain; never hide geometry,
-- alter the rig, overwrite authored texture maps, or report a 3D mount here.
local bodyGroups = {
 Head = "skin", LeftHand = "skin", RightHand = "skin",
 UpperTorso = "top", LowerTorso = "waist",
 LeftUpperArm = "sleeve", LeftLowerArm = "sleeve", RightUpperArm = "sleeve", RightLowerArm = "sleeve",
 LeftUpperLeg = "trousers", LeftLowerLeg = "trousers", RightUpperLeg = "trousers", RightLowerLeg = "trousers",
 LeftFoot = "boots", RightFoot = "boots",
}
local palettes = {
 male = {top=Color3.fromRGB(108,81,56),sleeve=Color3.fromRGB(190,166,131),waist=Color3.fromRGB(70,48,31),trousers=Color3.fromRGB(75,61,48),boots=Color3.fromRGB(48,34,27)},
 female = {top=Color3.fromRGB(112,79,54),sleeve=Color3.fromRGB(173,145,113),waist=Color3.fromRGB(70,48,31),trousers=Color3.fromRGB(83,65,51),boots=Color3.fromRGB(48,34,27)},
}
local function paintCommonBase(char)
 if char:GetAttribute("MareOfficialRigJoints") ~= 52 then return end
 local g=char:GetAttribute("MareCommonCaptainGender")
 local palette=palettes[g]
 if not palette then return end
 for name,group in bodyGroups do
  local part=char:FindFirstChild(name)
  if not part or not part:IsA("BasePart") then continue end
  -- The known official sample Head/Hands keep their authored maps/decals.
  -- Like the resident renderer, tint only those exact body parts; the original
  -- arms are also the temporary sleeve surfaces while the unsafe meshes are excluded.
  if group~="skin" and group~="sleeve" and part:IsA("MeshPart") and
   (part.TextureID ~= "" or part:FindFirstChildOfClass("SurfaceAppearance")) then continue end
  local color=if group=="skin" then Color3.fromRGB(214,165,125) else palette[group]
  local material=if group=="boots" or group=="waist" then Enum.Material.Leather else Enum.Material.SmoothPlastic
  part.Color=color
  if part.MaterialVariant=="" then part.Material=material; part.Reflectance=0 end
 end
 char:SetAttribute("MareCommonBaseColor",g)
end
local function spawn(player, state)
 if states[player] ~= state or state.loading or player.Parent ~= Players then return end
 state.loading = true
 local deadline = os.clock() + 30
 while player.Parent == Players and os.clock() < deadline do
  local template = StarterPlayer:FindFirstChild("StarterCharacter")
  if template and template:GetAttribute("MareOfficialRigJoints") == 52 then break end
  local rigState = rs:GetAttribute("MareBlockRigState")
  if rigState and rigState ~= "PENDING" then break end
  task.wait(0.2)
 end
 if states[player] ~= state or player.Parent ~= Players then state.loading = false; return end
 local template = StarterPlayer:FindFirstChild("StarterCharacter")
 local ready = template and template:GetAttribute("MareOfficialRigJoints") == 52
 if not ready then warn("[CaptainSpawn] RIG_FALLBACK", tostring(rs:GetAttribute("MareBlockRigState"))) end
 local ok, err = pcall(player.LoadCharacterAsync, player)
 state.loading = false
 if states[player] ~= state then return end
 if not ok then
  warn("[CaptainSpawn] LOAD_FAILED", tostring(err))
  if not player.Character then task.delay(Players.RespawnTime, spawn, player, state) end
 elseif player.Character then
  print("[CaptainSpawn]", if player.Character:GetAttribute("MareOfficialRigJoints") == 52 then "READY_52" else "RIG_FALLBACK", player.Character.Name)
 end
end
local function setup(player)
 if states[player] then return end
 local state = {loading = false}
 states[player] = state
 local function characterAdded(char)
  local human = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
  if not human or states[player] ~= state or player.Character ~= char then return end
  char:GetAttributeChangedSignal("MareCommonCaptainGender"):Connect(function()
   if player.Character == char then paintCommonBase(char) end
  end)
  paintCommonBase(char)
  local scheduled = false
  local function died()
   if scheduled then return end
   scheduled = true
   task.delay(Players.RespawnTime, function()
    if states[player] == state and (player.Character == char or not player.Character) then
     spawn(player, state)
    end
   end)
  end
  human.Died:Connect(died)
  if human.Health <= 0 then died() end
 end
 player.CharacterAdded:Connect(characterAdded)
 if player.Character then task.spawn(characterAdded, player.Character)
 else task.spawn(spawn, player, state) end
end
Players.PlayerRemoving:Connect(function(player) states[player] = nil end)
Players.PlayerAdded:Connect(setup)
for _, player in Players:GetPlayers() do setup(player) end
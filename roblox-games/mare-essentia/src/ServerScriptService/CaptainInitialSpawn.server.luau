-- The approved 52-joint StarterCharacter is inserted asynchronously by AssetLoader.
-- Do not let the first platform avatar spawn before that template exists.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local rs = game:GetService("ReplicatedStorage")
local states = {}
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

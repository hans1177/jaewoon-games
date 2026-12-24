-- 파일명: roblox-games/lost-island/server/Main.server.luau
-- 서버: 지형 생성, 개별 발견 기록, 귀환 판정
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

-- 기존 엔진의 지형만 사용하며 임의 모델이나 파츠는 생성하지 않는다.
local function buildTerrain()
    local terrain = workspace.Terrain
    local region = Region3.new(Vector3.new(-192,-24,-192),Vector3.new(192,64,192)):ExpandToGrid(4)
    local materials, occupancy = {}, {}
    for ix=1,96 do
        materials[ix], occupancy[ix] = {}, {}
        for iy=1,22 do
            materials[ix][iy], occupancy[ix][iy] = {}, {}
            local y = -24+(iy-1)*4
            for iz=1,96 do
                local x,z = -192+(ix-0.5)*4,-192+(iz-0.5)*4
                local h = Config.height(x,z)
                local fill = math.clamp((h-y)/4,0,1)
                local material = Enum.Material.Air
                if fill > 0 then
                    material = if h < 6 then Enum.Material.Sand elseif y < h-7 then Enum.Material.Rock else Enum.Material.Grass
                elseif y < 0 then
                    material = Enum.Material.Water
                    fill = 1
                end
                materials[ix][iy][iz] = material
                occupancy[ix][iy][iz] = fill
            end
        end
    end
    terrain:WriteVoxels(region,4,materials,occupancy)
    terrain.WaterColor = Color3.fromRGB(33,112,141)
    terrain.WaterWaveSize = 0.12
    Lighting.ClockTime = 8
    Lighting.Brightness = 2
    Lighting.FogColor = Color3.fromRGB(173,209,221)
    Lighting.FogEnd = 350
end

local function spawnAtCamp(character)
    local root = character:WaitForChild("HumanoidRootPart",10)
    if root and character.Parent then
        character:PivotTo(CFrame.new(Config.Camp.X,Config.surface(Config.Camp)+5,Config.Camp.Y))
    end
end
local function setupPlayer(player)
    if player:GetAttribute("ExpeditionReady") then return end
    player:SetAttribute("DiscoveryCount",0)
    player:SetAttribute("ExpeditionComplete",false)
    player:SetAttribute("LastDiscovery","")
    for _,site in ipairs(Config.Discoveries) do
        player:SetAttribute("Found_"..site.Id,false)
    end
    player.CharacterAdded:Connect(spawnAtCamp)
    if player.Character then task.spawn(spawnAtCamp,player.Character) end
    player:SetAttribute("ExpeditionReady",true)
end
local function near(position, site, radius)
    local horizontal = Vector2.new(position.X,position.Z)-site
    return horizontal.Magnitude <= radius and math.abs(position.Y-Config.surface(site)) <= 12
end
local function updatePlayer(player)
    if not player:GetAttribute("ExpeditionReady") or player:GetAttribute("ExpeditionComplete") then return end
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid or humanoid.Health <= 0 then return end
    local p = root.Position
    if p.Y < -15 or math.abs(p.X)>180 or math.abs(p.Z)>180 then
        spawnAtCamp(char)
        return
    end
    local count = player:GetAttribute("DiscoveryCount") or 0
    for _,site in ipairs(Config.Discoveries) do
        if not player:GetAttribute("Found_"..site.Id) and near(p,site.Position,Config.DiscoverRadius) then
            count += 1
            player:SetAttribute("Found_"..site.Id,true)
            player:SetAttribute("DiscoveryCount",count)
            player:SetAttribute("LastDiscovery",site.Id)
        end
    end
    if count == #Config.Discoveries and near(p,Config.Camp,Config.CampRadius) then
        player:SetAttribute("ExpeditionComplete",true)
    end
end

buildTerrain()
game:SetAttribute("JaewoonPlatform","ROBLOX")
game:SetAttribute("JaewoonServerRuntime",true)
game:SetAttribute("JaewoonStudioRuntime",RunService:IsStudio())
Players.PlayerAdded:Connect(setupPlayer)
for _,player in ipairs(Players:GetPlayers()) do setupPlayer(player) end
while true do
    for _,player in ipairs(Players:GetPlayers()) do updatePlayer(player) end
    Lighting.ClockTime = (Lighting.ClockTime+0.005)%24
    task.wait(0.25)
end

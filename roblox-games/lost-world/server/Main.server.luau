-- 파일명: server/Main.server.luau
-- 임포트
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local DataStoreService=game:GetService("DataStoreService")
local Lighting=game:GetService("Lighting")
local RunService=game:GetService("RunService")
local Config=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local store=DataStoreService:GetDataStore("LostWorldDiscovery_v1")
local sessions={}
local remote=Instance.new("RemoteEvent")
remote.Name="ExpeditionTravel"
remote.Parent=ReplicatedStorage
game:SetAttribute("JaewoonPlatform","ROBLOX")
game:SetAttribute("JaewoonServerRuntime",true)
game:SetAttribute("JaewoonStudioRuntime",RunService:IsStudio())
Players.CharacterAutoLoads=false

-- 지형: 엔진 지형만 사용, 임시 도형 모델 및 외부 에셋 없음
local terrain=workspace.Terrain
terrain:FillBlock(CFrame.new(480,-9,160),Vector3.new(1320,18,820),Enum.Material.Water)
for i,r in ipairs(Config.Regions) do
    for dx=-96,96,16 do
        for dz=-96,96,16 do
            if dx*dx+dz*dz <= 105*105 then
                local x,z=r.x+dx,r.z+dz
                local y=Config.height(r,x,z)
                local bottom=i==7 and r.y-28 or -20
                terrain:FillBlock(CFrame.new(x,(y+bottom)/2,z),Vector3.new(16,y-bottom,16),r.material)
            end
        end
    end
end
Lighting.ClockTime=9
Lighting.Brightness=2
Lighting.OutdoorAmbient=Color3.fromRGB(128,140,155)

-- 저장 및 진행도: 발견 목록의 합집합으로 중복 보상 방지
local function key(i,j) return tostring(i)..":"..tostring(j) end
local function normalize(raw)
    local result={}
    if type(raw)=="table" and type(raw.found)=="table" then
        for i=1,#Config.Regions do
            for j=1,#Config.Offsets do
                local k=key(i,j)
                if raw.found[k]==true then result[k]=true end
            end
        end
    end
    return result
end
local function count(found,i)
    local n=0
    for j=1,#Config.Offsets do if found[key(i,j)] then n+=1 end end
    return n
end
local function unlocked(found)
    local n=1
    while n<#Config.Regions and count(found,n)>=2 do n+=1 end
    return n
end
local function sync(player,s)
    local total=0
    for i=1,#Config.Regions do
        local n=count(s.found,i)
        total+=n
        player:SetAttribute("RegionFound"..i,n)
        for j=1,#Config.Offsets do
            player:SetAttribute("Discovery_"..i.."_"..j,s.found[key(i,j)]==true)
        end
    end
    player:SetAttribute("Discoveries",total)
    player:SetAttribute("Level",1+math.floor(total/3))
    player:SetAttribute("Treasure",total*25)
    player:SetAttribute("UnlockedRegion",unlocked(s.found))
    player:SetAttribute("ActiveRegion",s.region)
end
local function save(player,s)
    if not s or not s.ready or s.saving or not s.dirty then return end
    s.saving=true
    local revision=s.revision
    local snapshot=table.clone(s.found)
    local ok,err=pcall(function()
        store:UpdateAsync("u:"..player.UserId,function(old)
            local merged=normalize(old)
            for k in pairs(snapshot) do merged[k]=true end
            return {version=1,found=merged}
        end)
    end)
    s.saving=false
    if ok then
        if revision==s.revision then s.dirty=false end
        if player.Parent==Players then player:SetAttribute("SaveStatus","저장됨") end
    else
        if player.Parent==Players then player:SetAttribute("SaveStatus","저장 재시도") end
        if not s.warned then warn("LostWorld save failed",player.UserId); s.warned=true end
    end
end
local function travel(player,s,i)
    local character=player.Character
    local root=character and character:FindFirstChild("HumanoidRootPart")
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid or humanoid.Health<=0 then return end
    local r=Config.Regions[i]
    if not r then return end
    s.region=i
    character:PivotTo(CFrame.new(r.x,Config.height(r,r.x,r.z)+6,r.z))
    root.AssemblyLinearVelocity=Vector3.zero
    sync(player,s)
end
local function spawn(player,s)
    if player.Parent~=Players or s.spawning then return end
    s.spawning=true
    local ok=pcall(function() player:LoadCharacter() end)
    s.spawning=false
    if not ok or player.Parent~=Players then return end
    local character=player.Character
    if not character then return end
    local root=character:WaitForChild("HumanoidRootPart",10)
    local humanoid=character:WaitForChild("Humanoid",10)
    if not root or not humanoid then return end
    travel(player,s,s.region)
    humanoid.Died:Once(function()
        task.delay(3,function() if sessions[player]==s then spawn(player,s) end end)
    end)
end
local function join(player)
    if sessions[player] then return end
    local s={found={},region=1,ready=false,dirty=false,revision=0,lastTravel=0,lastDiscovery=0}
    sessions[player]=s
    player:SetAttribute("SaveStatus","불러오는 중")
    local ok,raw
    for attempt=1,3 do
        ok,raw=pcall(function() return store:GetAsync("u:"..player.UserId) end)
        if ok then break end
        task.wait(attempt)
        if player.Parent~=Players then return end
    end
    if sessions[player]~=s or player.Parent~=Players then return end
    if not ok then
        player:SetAttribute("SaveStatus","불러오기 실패")
        player:Kick("탐험 기록을 불러오지 못했어. 잠시 후 다시 접속해 줘.")
        return
    end
    s.found=normalize(raw)
    s.ready=true
    player:SetAttribute("SaveStatus","불러오기 완료")
    sync(player,s)
    spawn(player,s)
end
Players.PlayerAdded:Connect(join)
for _,p in ipairs(Players:GetPlayers()) do task.spawn(join,p) end
Players.PlayerRemoving:Connect(function(player)
    local s=sessions[player]
    if not s then return end
    sessions[player]=nil
    local deadline=os.clock()+8
    while s.saving and os.clock()<deadline do task.wait(0.1) end
    save(player,s)
end)
remote.OnServerEvent:Connect(function(player,i)
    local s=sessions[player]
    if not s or not s.ready or typeof(i)~="number" or i~=math.floor(i) or i<1 or i>unlocked(s.found) then return end
    local now=os.clock()
    if now-s.lastTravel<2 then return end
    s.lastTravel=now
    travel(player,s,i)
end)

-- 서버 위치 기반 발견, 개인별 진행 및 구조
task.spawn(function()
    while true do
        task.wait(0.5)
        for player,s in pairs(sessions) do
            if s.ready then
                local char=player.Character
                local root=char and char:FindFirstChild("HumanoidRootPart")
                local humanoid=char and char:FindFirstChildOfClass("Humanoid")
                if root and humanoid and humanoid.Health>0 then
                    local r=Config.Regions[s.region]
                    local delta=root.Position-Vector3.new(r.x,r.y,r.z)
                    if root.Position.Y<r.y-35 or Vector3.new(delta.X,0,delta.Z).Magnitude>140 then
                        travel(player,s,s.region)
                    elseif os.clock()-s.lastDiscovery>=1 then
                        for j=1,#Config.Offsets do
                            local k=key(s.region,j)
                            if not s.found[k] and (root.Position-Config.sitePosition(s.region,j)).Magnitude<=12 then
                                s.found[k]=true
                                s.dirty=true
                                s.revision+=1
                                s.lastDiscovery=os.clock()
                                player:SetAttribute("LastDiscovery",r.sites[j])
                                player:SetAttribute("SaveStatus","저장 예정")
                                sync(player,s)
                                break
                            end
                        end
                    end
                end
            end
        end
    end
end)
task.spawn(function()
    while true do
        task.wait(2)
        Lighting.ClockTime=(Lighting.ClockTime+0.08)%24
    end
end)
task.spawn(function()
    while true do
        task.wait(60)
        for player,s in pairs(sessions) do task.spawn(save,player,s) end
    end
end)
game:BindToClose(function()
    local pending=0
    for player,s in pairs(sessions) do
        pending+=1
        task.spawn(function()
            local deadline=os.clock()+15
            while s.saving and os.clock()<deadline do task.wait(0.1) end
            save(player,s)
            pending-=1
        end)
    end
    local deadline=os.clock()+25
    while pending>0 and os.clock()<deadline do task.wait(0.1) end
end)

-- 파일명: server/Main.server.luau
-- 임포트
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local DataStoreService=game:GetService("DataStoreService")
local Lighting=game:GetService("Lighting")
local RunService=game:GetService("RunService")
local ServerStorage=game:GetService("ServerStorage")
local Config=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local store=DataStoreService:GetDataStore("LostWorldDiscovery_v1")
local sessions={}
local remote=Instance.new("RemoteEvent")
remote.Name="ExpeditionTravel"
remote.Parent=ReplicatedStorage
local action=Instance.new("RemoteEvent")
action.Name="ExpeditionAction"
action.Parent=ReplicatedStorage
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
    -- 자연 지형으로만 동굴과 점프 구간을 만든다.
    local cx,cz=r.x+24,r.z+56
    local rock=r.material==Enum.Material.Snow and Enum.Material.Ice or Enum.Material.Rock
    terrain:FillBall(Vector3.new(cx,r.y+6,cz),26,rock)
    -- 바닥을 먼저 만들고 내부와 북쪽 입구를 연결해 실제 통과 가능한 공간 확보.
    terrain:FillBlock(CFrame.new(cx,r.y-2,cz-12),Vector3.new(24,4,48),rock)
    terrain:FillBlock(CFrame.new(cx,r.y+8,cz),Vector3.new(24,16,20),Enum.Material.Air)
    terrain:FillBlock(CFrame.new(cx,r.y+8,cz-22),Vector3.new(12,16,32),Enum.Material.Air)
    -- 두 번째 발견물 주변의 폭 8스터드 도랑. 점프하거나 낮은 바닥을 우회한다.
    local px,pz=r.x+48,r.z-32
    local py=Config.height(r,px,pz)
    terrain:FillBlock(CFrame.new(px,py-2,pz),Vector3.new(24,4,24),rock)
    for _,sign in ipairs({-1,1}) do
        terrain:FillBlock(CFrame.new(px+sign*16,py+1,pz),Vector3.new(8,14,40),Enum.Material.Air)
        terrain:FillBlock(CFrame.new(px,py+1,pz+sign*16),Vector3.new(24,14,8),Enum.Material.Air)
    end
end
Lighting.ClockTime=9
Lighting.Brightness=2
Lighting.OutdoorAmbient=Color3.fromRGB(128,140,155)

-- 저장 및 진행도: 발견 목록의 합집합으로 중복 보상 방지
local function key(i,j) return tostring(i)..":"..tostring(j) end
local function bonusKey(kind,i) return kind..":"..tostring(i) end
local function normalize(raw)
    local result={}
    if type(raw)=="table" and type(raw.found)=="table" then
        for i=1,#Config.Regions do
            for j=1,#Config.Offsets do
                local k=key(i,j)
                if raw.found[k]==true then result[k]=true end
            end
            for _,kind in ipairs({"chest","monster"}) do
                local k=bonusKey(kind,i)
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
    local total,opened,wins=0,0,0
    for i=1,#Config.Regions do
        local chest=s.found[bonusKey("chest",i)]==true
        local win=s.found[bonusKey("monster",i)]==true
        if chest then opened+=1 end
        if win then wins+=1 end
        player:SetAttribute("ChestOpened"..i,chest)
        local n=count(s.found,i)
        total+=n
        player:SetAttribute("RegionFound"..i,n)
        for j=1,#Config.Offsets do
            player:SetAttribute("Discovery_"..i.."_"..j,s.found[key(i,j)]==true)
        end
    end
    player:SetAttribute("Discoveries",total)
    player:SetAttribute("Level",1+math.floor(total/3))
    player:SetAttribute("Treasure",total*25+opened*Config.Chest.Reward+wins*Config.Combat.FirstWinReward)
    player:SetAttribute("Chests",opened)
    player:SetAttribute("MonsterWins",wins)
    player:SetAttribute("UnlockedRegion",unlocked(s.found))
    player:SetAttribute("ActiveRegion",s.region)
end
local function save(player,s)
    if not s or not s.ready or s.persistent==false or s.saving or not s.dirty then return end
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
-- 전투·상자: 서버 저장소에 소유자가 검증해 배치한 실물 모델만 사용한다.
-- 모델이 없거나 해당 게임 권한 표기가 없으면 생성하지 않는다.
local templates=ServerStorage:FindFirstChild("LostWorldApprovedAssets")
local encounters={}
local function approvedTemplate(name)
    local model=templates and templates:FindFirstChild(name)
    if not model or not model:IsA("Model") or not model:FindFirstChildWhichIsA("BasePart",true) then return nil end
    if model:GetAttribute("ApprovedUniverseId")~=tostring(game.GameId) or game.GameId==0 then return nil end
    if type(model:GetAttribute("SourceDigest"))~="string" or #model:GetAttribute("SourceDigest")<40 then return nil end
    for _,node in ipairs(model:GetDescendants()) do
        if node:IsA("LuaSourceContainer") then return nil end
    end
    return model
end
local monsterTemplate=approvedTemplate("Monster")
local chestTemplate=approvedTemplate("Chest")
local function visibleBetween(a,b)
    local delta=b-a
    if delta.Magnitude<0.1 then return true end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances={terrain}
    return workspace:Raycast(a,delta,params)==nil
end
local function spawnMonster(e)
    if not monsterTemplate then return end
    local model=monsterTemplate:Clone()
    local hum=model:FindFirstChildOfClass("Humanoid")
    local root=model:FindFirstChild("HumanoidRootPart")
    if not hum or not root or not root:IsA("BasePart") or root.Anchored then model:Destroy(); return end
    model.Name="ExpeditionMonster_"..e.index
    hum.MaxHealth=Config.Combat.EnemyHealth
    hum.Health=hum.MaxHealth
    hum.WalkSpeed=10
    model:PivotTo(CFrame.new(e.home))
    model.Parent=workspace
    for _,part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart") and not part.Anchored and part:CanSetNetworkOwnership() then part:SetNetworkOwner(nil) end
    end
    e.monster,e.hum,e.root=model,hum,root
    e.lastHit=0
end
for i,r in ipairs(Config.Regions) do
    local x,z=r.x-28,r.z+12
    local e={index=i,home=Vector3.new(x,Config.height(r,x,z)+4,z)}
    encounters[i]=e
    spawnMonster(e)
    if chestTemplate then
        local model=chestTemplate:Clone()
        model.Name="ExpeditionChest_"..i
        for _,part in ipairs(model:GetDescendants()) do
            if part:IsA("BasePart") then part.Anchored=true end
        end
        local pos=Config.sitePosition(i,3)+Vector3.new(6,-2,5)
        model:PivotTo(CFrame.new(pos))
        model.Parent=workspace
        e.chest=model
    end
end
local function reward(player,s,kind,amount,message)
    local k=bonusKey(kind,s.region)
    if s.found[k] then return false end
    s.found[k]=true
    s.dirty=true
    s.revision+=1
    player:SetAttribute("SaveStatus",s.persistent and "저장 예정" or "연습 모드 · 저장 안 됨")
    player:SetAttribute("ActionNotice",message.." +"..amount.." 보물")
    player:SetAttribute("ActionNoticeSeq",(player:GetAttribute("ActionNoticeSeq") or 0)+1)
    sync(player,s)
    return true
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
    player:SetAttribute("CanAttack",false)
    player:SetAttribute("CanOpenChest",false)
    player:SetAttribute("EnemyHP",0)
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
    if not ok and not RunService:IsStudio() then
        player:SetAttribute("SaveStatus","불러오기 실패")
        player:Kick("탐험 기록을 불러오지 못했어. 잠시 후 다시 접속해 줘.")
        return
    end
    -- 스튜디오에서만 저장소 미연결 시 테스트 세션을 허용한다. 영구 저장은 금지.
    s.persistent=ok==true
    s.found=normalize(ok and raw or nil)
    s.ready=true
    player:SetAttribute("SaveStatus",s.persistent and "불러오기 완료" or "연습 모드 · 저장 안 됨")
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

-- 모바일 공격 및 상자 입력: 서버가 실제 모델·거리·시야·쿨타임·개봉 이력을 검사한다.
action.OnServerEvent:Connect(function(player,kind)
    local s=sessions[player]
    if not s or not s.ready or (kind~="attack" and kind~="chest") then return end
    local now=os.clock()
    if now-(s.lastAction or 0)<0.2 then return end
    s.lastAction=now
    local char=player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health<=0 then return end
    local e=encounters[s.region]
    if kind=="attack" then
        if now-(s.lastAttack or -10)<Config.Combat.Cooldown or not e.hum or not e.root or not e.monster or not e.monster.Parent or e.hum.Health<=0 then return end
        if (root.Position-e.root.Position).Magnitude>Config.Combat.Range or not visibleBetween(root.Position,e.root.Position) then return end
        s.lastAttack=now
        e.hum:TakeDamage(Config.Combat.Damage)
        if e.hum.Health<=0 then
            reward(player,s,"monster",Config.Combat.FirstWinReward,"첫 몬스터 격파!")
            e.respawnAt=now+Config.Combat.Respawn
            e.monster:Destroy()
            e.monster,e.hum,e.root=nil,nil,nil
        else
            player:SetAttribute("ActionNotice","명중! "..Config.Combat.Damage.." 피해")
            player:SetAttribute("ActionNoticeSeq",(player:GetAttribute("ActionNoticeSeq") or 0)+1)
        end
    elseif e.chest and e.chest.Parent and not s.found[bonusKey("chest",s.region)] then
        local position=e.chest:GetPivot().Position
        if (root.Position-position).Magnitude<=Config.Chest.Range and visibleBetween(root.Position,position) then
            reward(player,s,"chest",Config.Chest.Reward,"보물상자 개봉!")
        end
    end
end)

-- 서버 위치 기반 발견, 개인별 진행 및 구조
task.spawn(function()
    while true do
        task.wait(0.5)
        local regionCounts={}
        local now=os.clock()
        local targets={}
        for _,e in ipairs(encounters) do
            if e.respawnAt and now>=e.respawnAt then e.respawnAt=nil; spawnMonster(e) end
            if e.hum and e.root and e.hum.Health>0 and (e.root.Position-e.home).Magnitude>50 then
                e.monster:PivotTo(CFrame.new(e.home))
                e.root.AssemblyLinearVelocity=Vector3.zero
            end
        end
        for _,other in pairs(sessions) do
            if other.ready then regionCounts[other.region]=(regionCounts[other.region] or 0)+1 end
        end
        for player,s in pairs(sessions) do
            if s.ready then
                player:SetAttribute("NearbyExplorers",math.max(0,(regionCounts[s.region] or 1)-1))
                local char=player.Character
                local root=char and char:FindFirstChild("HumanoidRootPart")
                local humanoid=char and char:FindFirstChildOfClass("Humanoid")
                if root and humanoid and humanoid.Health>0 then
                    local e=encounters[s.region]
                    local enemyDistance=e.root and (root.Position-e.root.Position).Magnitude or math.huge
                    local alive=e.hum~=nil and e.hum.Health>0
                    local enemyVisible=alive and enemyDistance<=34 and visibleBetween(root.Position,e.root.Position)
                    player:SetAttribute("CanAttack",enemyVisible and enemyDistance<=Config.Combat.Range)
                    player:SetAttribute("EnemyHP",enemyVisible and e.hum.Health or 0)
                    local chestPos=e.chest and e.chest.Parent and e.chest:GetPivot().Position
                    player:SetAttribute("CanOpenChest",chestPos~=nil and chestPos~=false and not s.found[bonusKey("chest",s.region)] and (root.Position-chestPos).Magnitude<=Config.Chest.Range and visibleBetween(root.Position,chestPos) or false)
                    if enemyVisible and (root.Position-e.home).Magnitude<=45 then
                        local old=targets[e]
                        if not old or enemyDistance<old.distance then targets[e]={root=root,hum=humanoid,distance=enemyDistance} end
                    end
                    local r=Config.Regions[s.region]
                    local delta=root.Position-Vector3.new(r.x,r.y,r.z)
                    if root.Position.Y<r.y-35 or Vector3.new(delta.X,0,delta.Z).Magnitude>140 then
                        travel(player,s,s.region)
                    elseif os.clock()-s.lastDiscovery>=1 then
                        for j=1,#Config.Offsets do
                            local k=key(s.region,j)
                            local target=Config.sitePosition(s.region,j)
                            local difference=target-root.Position
                            local visible=false
                            if not s.found[k] and difference.Magnitude<=10 then
                                local params=RaycastParams.new()
                                params.FilterType=Enum.RaycastFilterType.Include
                                params.FilterDescendantsInstances={terrain}
                                visible=difference.Magnitude<0.1 or workspace:Raycast(root.Position,difference,params)==nil
                            end
                            if visible then
                                s.found[k]=true
                                s.dirty=true
                                s.revision+=1
                                s.lastDiscovery=os.clock()
                                player:SetAttribute("LastDiscovery",r.sites[j])
                                player:SetAttribute("SaveStatus",s.persistent and "저장 예정" or "연습 모드 · 저장 안 됨")
                                sync(player,s)
                                break
                            end
                        end
                    end
                else
                    player:SetAttribute("CanAttack",false)
                    player:SetAttribute("CanOpenChest",false)
                    player:SetAttribute("EnemyHP",0)
                end
            end
        end
        for _,e in ipairs(encounters) do
            if e.hum and e.root and e.hum.Health>0 then
                local target=targets[e]
                if target then
                    e.hum:MoveTo(target.root.Position)
                    if target.distance<=5 and now-e.lastHit>=Config.Combat.EnemyCooldown then
                        e.lastHit=now
                        target.hum:TakeDamage(Config.Combat.EnemyDamage)
                    end
                elseif (e.root.Position-e.home).Magnitude>4 then
                    e.hum:MoveTo(e.home)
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

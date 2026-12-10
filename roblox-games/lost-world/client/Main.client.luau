-- 파일명: client/Main.client.luau
-- 모바일 우선 탐험 안내·지도, 보상은 서버 전용
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local player=Players.LocalPlayer
local Config=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remote=ReplicatedStorage:WaitForChild("ExpeditionTravel")
local action=ReplicatedStorage:WaitForChild("ExpeditionAction")
local gui=Instance.new("ScreenGui")
gui.Name="LostWorld"
gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")
local function label(parent,text,size,pos,background)
    local l=Instance.new("TextLabel")
    l.Size=size
    l.Position=pos
    l.BackgroundColor3=Color3.fromRGB(18,32,38)
    l.BackgroundTransparency=background and 0.12 or 1
    l.TextColor3=Color3.fromRGB(240,242,226)
    l.Font=Enum.Font.GothamBold
    l.TextScaled=true
    l.TextWrapped=true
    l.Text=text
    l.Parent=parent
    local cap=Instance.new("UITextSizeConstraint")
    cap.MaxTextSize=21
    cap.Parent=l
    return l
end
local function button(parent,text,size,pos)
    local b=Instance.new("TextButton")
    b.Size=size
    b.Position=pos
    b.BackgroundColor3=Color3.fromRGB(32,84,77)
    b.TextColor3=Color3.fromRGB(255,249,220)
    b.Font=Enum.Font.GothamBold
    b.TextScaled=true
    b.TextWrapped=true
    b.Text=text
    b.Parent=parent
    local c=Instance.new("UICorner")
    c.CornerRadius=UDim.new(0,10)
    c.Parent=b
    local cap=Instance.new("UITextSizeConstraint")
    cap.MaxTextSize=21
    cap.Parent=b
    return b
end
local top=label(gui,"잃어버린 세계",UDim2.new(0.76,0,0,50),UDim2.new(0.02,0,0,4),true)
local map=button(gui,"지도",UDim2.new(0.18,0,0,50),UDim2.new(0.8,0,0,4))
local stats=label(gui,"탐험 준비 중",UDim2.new(0.96,0,0,42),UDim2.new(0.02,0,0,60),true)
local hint=label(gui,"발견 지점을 찾아 이동해",UDim2.new(0.96,0,0,50),UDim2.new(0.02,0,0,106),true)
local notice=label(gui,"",UDim2.new(0.76,0,0,45),UDim2.new(0.12,0,0.32,0),true)
notice.Visible=false
local attack=button(gui,"공격",UDim2.fromOffset(108,52),UDim2.new(1,-120,1,-145))
local chest=button(gui,"상자 열기",UDim2.fromOffset(120,52),UDim2.new(0.5,-60,1,-110))
attack.Visible=false
chest.Visible=false
attack.Activated:Connect(function() action:FireServer("attack") end)
chest.Activated:Connect(function() action:FireServer("chest") end)
local panel=Instance.new("Frame")
panel.AnchorPoint=Vector2.new(0.5,0.5)
panel.Position=UDim2.fromScale(0.5,0.54)
panel.Size=UDim2.fromScale(0.84,0.76)
panel.BackgroundColor3=Color3.fromRGB(16,35,40)
panel.Visible=false
panel.Parent=gui
local constraint=Instance.new("UISizeConstraint")
constraint.MaxSize=Vector2.new(500,600)
constraint.Parent=panel
local title=label(panel,"탐험 지도 · 발견 2개면 다음 지역 해금",UDim2.new(0.82,0,0,52),UDim2.new(0,0,0,0),false)
local close=button(panel,"닫기",UDim2.new(0.18,0,0,52),UDim2.new(0.82,0,0,0))
local scroll=Instance.new("ScrollingFrame")
scroll.Size=UDim2.new(1,-16,1,-60)
scroll.Position=UDim2.fromOffset(8,56)
scroll.BackgroundTransparency=1
scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
scroll.CanvasSize=UDim2.fromOffset(0,0)
scroll.ScrollBarThickness=5
scroll.Parent=panel
local layout=Instance.new("UIListLayout")
layout.Padding=UDim.new(0,6)
layout.Parent=scroll
local buttons={}
for i,r in ipairs(Config.Regions) do
    local b=button(scroll,r.name,UDim2.new(1,-8,0,54),UDim2.fromOffset(0,0))
    buttons[i]=b
    b.Activated:Connect(function()
        if i<=(player:GetAttribute("UnlockedRegion") or 1) then
            remote:FireServer(i)
            panel.Visible=false
        end
    end)
end
map.Activated:Connect(function() panel.Visible=not panel.Visible end)
close.Activated:Connect(function() panel.Visible=false end)
local function update()
    local i=player:GetAttribute("ActiveRegion") or 1
    top.Text="잃어버린 세계 · "..Config.Regions[i].name
    stats.Text=string.format("보물 %d  |  발견 %d/%d  |  동행 %d",player:GetAttribute("Treasure") or 0,player:GetAttribute("Discoveries") or 0,#Config.Regions*#Config.Offsets,player:GetAttribute("NearbyExplorers") or 0)
    local unlocked=player:GetAttribute("UnlockedRegion") or 1
    for j,b in ipairs(buttons) do
        b.Text=Config.Regions[j].name.."  "..tostring(player:GetAttribute("RegionFound"..j) or 0).."/3"..(player:GetAttribute("ChestOpened"..j) and " · 상자 완료" or "")..(j>unlocked and " · 잠금" or " · 이동")
        b.BackgroundColor3=j>unlocked and Color3.fromRGB(54,59,64) or Color3.fromRGB(32,84,77)
    end
end
for _,name in ipairs({"ActiveRegion","Discoveries","UnlockedRegion","Level","Treasure","NearbyExplorers"}) do
    player:GetAttributeChangedSignal(name):Connect(update)
end
for i=1,#Config.Regions do
    player:GetAttributeChangedSignal("RegionFound"..i):Connect(update)
    player:GetAttributeChangedSignal("ChestOpened"..i):Connect(update)
end
local function updateActions()
    attack.Visible=not panel.Visible and player:GetAttribute("CanAttack")==true
    chest.Visible=not panel.Visible and player:GetAttribute("CanOpenChest")==true
    attack.Text="공격 · "..math.ceil(player:GetAttribute("EnemyHP") or 0)
end
for _,name in ipairs({"CanAttack","CanOpenChest","EnemyHP"}) do player:GetAttributeChangedSignal(name):Connect(updateActions) end
panel:GetPropertyChangedSignal("Visible"):Connect(updateActions)
updateActions()
local noticeVersion=0
player:GetAttributeChangedSignal("LastDiscovery"):Connect(function()
    noticeVersion+=1
    local version=noticeVersion
    notice.Text="발견! "..tostring(player:GetAttribute("LastDiscovery")).."  +25 보물"
    notice.Visible=true
    task.delay(3,function() if noticeVersion==version then notice.Visible=false end end)
end)
player:GetAttributeChangedSignal("ActionNoticeSeq"):Connect(function()
    noticeVersion+=1
    local version=noticeVersion
    notice.Text=player:GetAttribute("ActionNotice") or ""
    notice.Visible=true
    task.delay(2,function() if noticeVersion==version then notice.Visible=false end end)
end)
update()
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
    elapsed+=dt
    if elapsed<0.25 then return end
    elapsed=0
    local i=player:GetAttribute("ActiveRegion") or 1
    local char=player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    if not root then hint.Text=player:GetAttribute("SaveStatus") or "탐험 준비 중"; return end
    local best,bestDelta,bestDistance
    local r=Config.Regions[i]
    for j=1,#Config.Offsets do
        if not player:GetAttribute("Discovery_"..i.."_"..j) then
            local target=Config.sitePosition(i,j)
            if j==3 then
                local rel=root.Position-Vector3.new(r.x+24,r.y,r.z)
                local inTunnel=math.abs(rel.X)<=7 and rel.Z>=18 and rel.Z<=52 and rel.Y>=-2 and rel.Y<=16
                local inChamber=math.abs(rel.X)<=12 and rel.Z>=46 and rel.Z<=66 and rel.Y>=-2 and rel.Y<=16
                if not inTunnel and not inChamber then target=Config.caveEntrance(i) end
            end
            local d=target-root.Position
            if not bestDistance or d.Magnitude<bestDistance then best=j;bestDelta=d;bestDistance=d.Magnitude end
        end
    end
    if not best then
        hint.Text="지역 탐험 완료! 지도로 이동 · "..(player:GetAttribute("SaveStatus") or "")
        return
    end
    local direction=math.abs(bestDelta.X)>math.abs(bestDelta.Z) and (bestDelta.X>0 and "동쪽" or "서쪽") or (bestDelta.Z>0 and "남쪽" or "북쪽")
    local camera=workspace.CurrentCamera
    local arrow=""
    if camera then
        local relative=camera.CFrame:VectorToObjectSpace(bestDelta)
        arrow=math.abs(relative.X)>math.abs(relative.Z) and (relative.X>0 and "→ " or "← ") or (relative.Z>0 and "↓ " or "↑ ")
    end
    local objective=best==3 and "비밀 동굴" or (best==2 and "점프 구간" or Config.Regions[i].sites[best])
    hint.Text=arrow..objective.." · "..direction.." "..math.floor(bestDistance).."스터드"
end)

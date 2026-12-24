-- 파일명: roblox-games/lost-island/client/Main.client.luau
-- 모바일 우선 탐험 일지와 목적지 안내
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer
player:SetAttribute("JaewoonTouchEnabled",UserInputService.TouchEnabled)

local gui = Instance.new("ScreenGui")
gui.Name = "Expedition"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5,0)
panel.Position = UDim2.new(0.5,0,0,10)
panel.Size = UDim2.new(0.94,0,0,176)
panel.BackgroundColor3 = Color3.fromRGB(17,38,48)
panel.BackgroundTransparency = 0.13
panel.BorderSizePixel = 0
panel.Parent = gui
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(480,176)
limit.Parent = panel
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0,12)
round.Parent = panel

local function label(name,y,height,size,color)
    local item = Instance.new("TextLabel")
    item.Name = name
    item.Position = UDim2.new(0,12,0,y)
    item.Size = UDim2.new(1,-24,0,height)
    item.BackgroundTransparency = 1
    item.TextColor3 = color
    item.TextSize = size
    item.Font = Enum.Font.GothamMedium
    item.TextWrapped = true
    item.Parent = panel
    return item
end
local title = label("Title",8,26,22,Color3.fromRGB(246,221,149))
title.Text = "미지의 섬"
local objective = label("Objective",38,43,18,Color3.fromRGB(255,255,255))
local journal = label("Journal",84,44,15,Color3.fromRGB(197,225,231))
local notice = label("Notice",132,34,15,Color3.fromRGB(251,222,156))
notice.Text = "섬을 걸어서 탐험하고 네 장소를 발견해."
local lastId = ""

local function direction(delta)
    local camera = workspace.CurrentCamera
    if not camera then return "목적지 탐색 중" end
    local forward = Vector2.new(camera.CFrame.LookVector.X,camera.CFrame.LookVector.Z)
    if forward.Magnitude < 0.01 or delta.Magnitude < 0.01 then return "가까이" end
    forward = forward.Unit
    local right = Vector2.new(-forward.Y,forward.X)
    local a = delta.Unit:Dot(forward)
    local b = delta.Unit:Dot(right)
    if a > 0.7 then return "앞쪽" elseif a < -0.7 then return "뒤쪽" elseif b > 0 then return "오른쪽" else return "왼쪽" end
end

local function refresh()
    local count = player:GetAttribute("DiscoveryCount") or 0
    local rows = {}
    for _,site in ipairs(Config.Discoveries) do
        table.insert(rows,(player:GetAttribute("Found_"..site.Id) and "완료 " or "미발견 ")..site.Name)
    end
    journal.Text = table.concat(rows,"  ·  ")
    local found = player:GetAttribute("LastDiscovery") or ""
    if found ~= "" and found ~= lastId then
        lastId = found
        for _,site in ipairs(Config.Discoveries) do
            if site.Id == found then notice.Text = site.Note end
        end
    end
    if player:GetAttribute("ExpeditionComplete") then
        objective.Text = "탐험 완료! 4곳 발견 · 캠프 귀환 성공"
        notice.Text = "모든 발견 기록을 완성했어."
        return
    end
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not root then objective.Text = "탐험 준비 중"; return end
    local current = Vector2.new(root.Position.X,root.Position.Z)
    local target,name,distance = Config.Camp,"캠프",(Config.Camp-current).Magnitude
    if count < #Config.Discoveries then
        distance = math.huge
        for _,site in ipairs(Config.Discoveries) do
            if not player:GetAttribute("Found_"..site.Id) then
                local d = (site.Position-current).Magnitude
                if d < distance then target,name,distance = site.Position,site.Name,d end
            end
        end
    end
    objective.Text = string.format("발견 %d/%d | %s\n%s · %d 스터드",count,#Config.Discoveries,name,direction(target-current),math.floor(distance))
end
while gui.Parent do
    refresh()
    task.wait(0.2)
end

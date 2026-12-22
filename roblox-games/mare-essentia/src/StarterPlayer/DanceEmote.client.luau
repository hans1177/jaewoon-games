--!nonstrict
-- 파일명: DanceEmote.client.luau
-- [모션·춤·파티클] 2026-12-22 오너 "모션 액션 춤출 수 있을 정도, 다양한 모션 액션 제작기, 파티클 효과 포함".
-- 안무표(Shared/DanceMoves)를 내 캐릭터 R15 관절(Motor6D)에 매 프레임 얹고, 박자마다 지역 효과 파티클을 터뜨린다.
-- 표시 전용: 이동·저장·서버 권한·게임 규칙 무관. 움직이면(이동 입력·점프) 바로 멈춘다.
-- Studio 검사: LocalPlayer 속성 MareDanceRequest = "<춤 id>" 를 넣으면 재생, "" 면 정지. 상태는 MareDanceState 속성.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local okMoves, Moves = pcall(require, Shared:WaitForChild("DanceMoves", 20))
if not okMoves or type(Moves) ~= "table" then return end

-- R15 관절 이름 → 안무 칸(그 관절이 움직이는 부위)
local JOINT_SLOT = { Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head", LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand", RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm",
	RightWrist = "RightHand", LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot" }
-- R6 캐릭터(Studio 기본·옛 아바타)는 관절 6개가 Torso 안에 있다. 각 관절이 움직이는 부위(Part1) 이름으로 R15 안무 칸에 대응시킨다.
local R6_ALIAS = { Torso = "LowerTorso", Head = "Head", ["Left Arm"] = "LeftUpperArm", ["Right Arm"] = "RightUpperArm",
	["Left Leg"] = "LeftUpperLeg", ["Right Leg"] = "RightUpperLeg" }
local rad = math.rad

-- 지역 효과(엔진 내장 입자 텍스처만 사용: 외부 이미지 등록 불필요)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local EFFECTS = {
	notes = { tex = SPARK, colors = { Color3.fromRGB(255, 230, 140), Color3.fromRGB(160, 220, 255) }, size = 0.5, speed = 4, life = 1.4, up = 6, burst = 6 },
	confetti = { tex = SPARK, colors = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 200, 120),
		Color3.fromRGB(80, 140, 255), Color3.fromRGB(220, 110, 255) }, size = 0.35, speed = 10, life = 2.2, up = 14, burst = 18, spin = true },
	petals_red = { tex = SPARK, colors = { Color3.fromRGB(200, 30, 40), Color3.fromRGB(240, 70, 60) }, size = 0.4, speed = 3, life = 2.5, up = 2, burst = 5, spin = true },
	petals_pink = { tex = SPARK, colors = { Color3.fromRGB(255, 190, 210), Color3.fromRGB(255, 230, 240) }, size = 0.4, speed = 2, life = 3, up = 1, burst = 4, spin = true },
	whirl = { tex = SMOKE, colors = { Color3.fromRGB(240, 236, 226) }, size = 1.2, speed = 6, life = 1.2, up = 0, burst = 4, ring = true },
	lanterns = { tex = FIRE, colors = { Color3.fromRGB(255, 170, 70), Color3.fromRGB(255, 110, 60) }, size = 0.6, speed = 1.5, life = 3, up = 3, burst = 2, light = true },
	sparkle = { tex = SPARK, colors = { Color3.fromRGB(255, 240, 180) }, size = 0.45, speed = 2, life = 1.2, up = 3, burst = 5 },
	dust = { tex = SMOKE, colors = { Color3.fromRGB(170, 150, 120) }, size = 1.6, speed = 4, life = 0.9, up = 1, burst = 6, ground = true },
}

local state = { dance = nil, t = 0, joints = nil, base = nil, emitter = nil, light = nil, lastBeat = -1, conn = nil }

local function seq(colors)
	local kps = {}
	for i, col in colors do
		table.insert(kps, ColorSequenceKeypoint.new(if #colors == 1 then 0 else (i - 1) / (#colors - 1), col))
	end
	if #kps == 1 then table.insert(kps, ColorSequenceKeypoint.new(1, colors[1])) end
	return ColorSequence.new(kps)
end

local function stop(reason)
	if state.conn then state.conn:Disconnect() end
	if state.joints then
		for name, m in state.joints do
			if m.Parent then m.Transform = state.base[name] or CFrame.identity end
		end
	end
	if state.emitter then state.emitter.Parent:Destroy() end
	state.dance, state.joints, state.base, state.emitter, state.conn = nil, nil, nil, nil, nil
	player:SetAttribute("MareDanceState", reason or "idle")
end

local function effectFor(root, id)
	local e = EFFECTS[id or ""]
	if not e then return nil end
	local att = Instance.new("Attachment")
	att.Name = "MareDanceFx"
	att.Position = Vector3.new(0, if e.ground then -2.8 else 1.2, 0)
	att.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = e.tex
	pe.Color = seq(e.colors)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, e.size), NumberSequenceKeypoint.new(1, e.size * 0.4) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(e.life * 0.7, e.life)
	pe.Speed = NumberRange.new(e.speed * 0.6, e.speed)
	pe.SpreadAngle = if e.ring then Vector2.new(5, 180) else Vector2.new(35, 35)
	pe.Acceleration = Vector3.new(0, if e.up > 2 then -6 else -1, 0)
	pe.EmissionDirection = if e.ring then Enum.NormalId.Front else Enum.NormalId.Top
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = if e.spin then NumberRange.new(-180, 180) else NumberRange.new(0, 0)
	pe.LightEmission = if e.light then 0.8 else 0.3
	pe.Rate = 0
	pe.Parent = att
	if e.light then
		local l = Instance.new("PointLight")
		l.Color = e.colors[1]
		l.Range = 10
		l.Brightness = 0.8
		l.Parent = att
	end
	return pe, e.burst
end

local function play(id)
	stop("switch")
	local dance = Moves.byId[id]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (dance and root and hum) then
		player:SetAttribute("MareDanceState", "unavailable:" .. tostring(id))
		return
	end
	local joints, base = {}, {}
	local count = 0
	-- 관절은 이름으로 찾는다(Pose.luau와 같은 방식). 새 아바타는 Motor6D 대신 AnimationConstraint로 이어져 있고(우선 사용),
	-- 둘 다 Transform을 갖는다. Studio 실측: Motor6D만 찾던 예전 방식은 주인공에서 관절 0개(no_r15_joints:0).
	for _, joint in char:GetDescendants() do
		local slot = JOINT_SLOT[joint.Name]
		if slot and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint"))
			and (not joints[slot] or joint:IsA("AnimationConstraint")) then
			if not joints[slot] then count += 1 end
			joints[slot] = joint
			base[slot] = joint.Transform
		end
	end
	local r6 = false
	if count == 0 then
		for _, motor in char:GetDescendants() do
			local slot = motor:IsA("Motor6D") and motor.Part1 and R6_ALIAS[motor.Part1.Name]
			if slot and not joints[slot] then
				joints[slot] = motor
				base[slot] = motor.Transform
				count += 1
			end
		end
		r6 = count >= 5
	end
	if count < 8 and not r6 then   -- R15·R6 관절이 없으면(뼈 리그 등) 조용히 멈춘다
		player:SetAttribute("MareDanceState", "no_r15_joints:" .. count)
		return
	end
	local applied = {}
	state.dance, state.t, state.joints, state.base, state.lastBeat = dance, 0, joints, base, -1
	local burst
	state.emitter, burst = effectFor(root, dance.effect)
	player:SetAttribute("MareDanceState", "playing:" .. id .. ":joints=" .. count .. (if r6 then ":r6" else ""))
	state.conn = RunService.PreSimulation:Connect(function(dt)
		if hum.MoveDirection.Magnitude > 0.1 or hum.Jump or not root.Parent then
			stop("moved")
			return
		end
		state.t += dt
		local pose = Moves.sample(dance, state.t)
		if not pose then
			stop("finished:" .. id)
			return
		end
		for name, motor in joints do
			local v = pose[name]
			local target = if v then CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0) * CFrame.Angles(rad(v[1] or 0), rad(v[2] or 0), rad(v[3] or 0))
				else CFrame.identity
			-- 안무는 몸 기준 축으로 적혀 있다. 관절 기준 방향(C0)이 돌아가 있는 리그(R6 어깨·엉덩이)는 그 축으로 옮긴다(R15는 회전 없음 → 그대로).
			local frame = if motor:IsA("Motor6D") then motor.C0.Rotation else CFrame.identity
			if frame ~= CFrame.identity then target = frame:Inverse() * target * frame end
			-- Animator가 이번 프레임에 쓴 대기 자세 위에 얹는다(덮어쓰기 대신 층). 안 썼으면 저장한 바탕 자세로(누적 방지).
			if motor.Transform ~= applied[name] then base[name] = motor.Transform end
			motor.Transform = target * base[name]
			applied[name] = motor.Transform
		end
		local beat = Moves.beatIndex(dance, state.t)
		if beat ~= state.lastBeat then
			state.lastBeat = beat
			if state.emitter and (beat % 2 == 0 or (burst or 0) <= 4) then state.emitter:Emit(burst or 4) end
		end
	end)
end

-- UI: 작은 "춤" 버튼 → 지역 춤·감정표현 목록(모바일 44px 이상)
local gui = Instance.new("ScreenGui")
gui.Name = "MareDanceUI"
gui.ResetOnSpawn = false
-- Keep the feature available for a future menu, but never overlay the walking HUD.
gui.Enabled = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local open = Instance.new("TextButton")
open.Name = "DanceOpen"
open.Size = UDim2.fromOffset(52, 52)
open.Position = UDim2.new(0, 12, 1, -230)
open.BackgroundColor3 = Color3.fromRGB(40, 52, 78)
open.TextColor3 = Color3.fromRGB(255, 236, 190)
open.Text = "춤"
open.TextScaled = true
open.Font = Enum.Font.GothamBold
open.Parent = gui
Instance.new("UICorner", open).CornerRadius = UDim.new(1, 0)

local panel = Instance.new("ScrollingFrame")
panel.Name = "DancePanel"
panel.Visible = false
panel.Size = UDim2.fromOffset(250, 260)
panel.Position = UDim2.new(0, 70, 1, -330)
panel.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
panel.BackgroundTransparency = 0.1
panel.ScrollBarThickness = 6
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(115, 44)
grid.CellPadding = UDim2.fromOffset(6, 6)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = panel
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingTop, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
pad.Parent = panel

for i, d in Moves.Dances do
	local b = Instance.new("TextButton")
	b.Name = "Dance_" .. d.id
	b.LayoutOrder = (if d.kind == "dance" then 0 else 100) + i
	b.Text = d.name
	b.TextScaled = true
	b.Font = Enum.Font.Gotham
	b.TextColor3 = Color3.fromRGB(240, 236, 226)
	b.BackgroundColor3 = if d.kind == "dance" then Color3.fromRGB(70, 52, 90) else Color3.fromRGB(40, 70, 80)
	b.Parent = panel
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	b.Activated:Connect(function()
		panel.Visible = false
		play(d.id)
	end)
end
local stopBtn = Instance.new("TextButton")
stopBtn.Name = "DanceStop"
stopBtn.LayoutOrder = 999
stopBtn.Text = "그만"
stopBtn.TextScaled = true
stopBtn.Font = Enum.Font.GothamBold
stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
stopBtn.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
stopBtn.Parent = panel
Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 8)
stopBtn.Activated:Connect(function()
	panel.Visible = false
	stop("stopped")
end)
open.Activated:Connect(function() panel.Visible = not panel.Visible end)

player:GetAttributeChangedSignal("MareDanceRequest"):Connect(function()
	local id = player:GetAttribute("MareDanceRequest")
	if type(id) == "string" and id ~= "" then play(id) else stop("stopped") end
end)
player.CharacterAdded:Connect(function() stop("respawn") end)
player:SetAttribute("MareDanceState", "ready:" .. #Moves.Dances)

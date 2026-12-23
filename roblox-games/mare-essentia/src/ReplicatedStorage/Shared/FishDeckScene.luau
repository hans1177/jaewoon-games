--!nonstrict
-- [조업 갑판 미니게임 2026-12-23] 화면 연출만 담당한다. 물고기 떼 목록은 서버 토큰이 정하고 결과는 서버가 다시 검증한다.
-- 흐름: 새 떼·물빛이 보이는 곳 찾기(끌어서 방향) → [그물] 꾹 눌러 힘 모아 던지기 → 가라앉는 동안 기다림
--      → 당기기 막대가 초록 칸에 올 때 [당기기] (완벽 = 전부, 어긋남 = 절반) → 갑판에 퍼덕이는 생선
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = {}

local function part(parent, size, cf, color, shape, material, transparency)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	if shape then p.Shape = shape end
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Parent = parent
	return p
end

function M.run(opts)
	local Sfx = opts.Sfx
	local schools = opts.schools or {}
	local duration = opts.duration or 80
	local gui = Instance.new("ScreenGui")
	gui.Name = "FishDeckScene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 70
	gui.Parent = opts.playerGui
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundColor3 = Color3.fromRGB(140, 185, 220)
	vp.Ambient = Color3.fromRGB(150, 160, 170)
	vp.LightColor = Color3.fromRGB(255, 245, 225)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = gui
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new(Color3.fromRGB(110, 160, 215), Color3.fromRGB(205, 225, 235))
	sky.Parent = vp
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 60
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- 바다와 갑판
	local sea = part(world, Vector3.new(900, 1, 900), CFrame.new(0, -1, -200), Color3.fromRGB(38, 92, 128), nil, Enum.Material.Glass, 0.05)
	local deck = part(world, Vector3.new(10, 0.6, 7), CFrame.new(0, 1.2, 4), Color3.fromRGB(122, 84, 52), nil, Enum.Material.WoodPlanks)
	for _, x in { -5, 5 } do part(world, Vector3.new(0.5, 1.2, 7), CFrame.new(x, 2, 4), Color3.fromRGB(96, 64, 40), nil, Enum.Material.Wood) end
	part(world, Vector3.new(10, 1.2, 0.5), CFrame.new(0, 2, 0.6), Color3.fromRGB(96, 64, 40), nil, Enum.Material.Wood)
	local mast = part(world, Vector3.new(0.5, 9, 0.5), CFrame.new(-3.6, 6, 6), Color3.fromRGB(90, 62, 40), nil, Enum.Material.Wood)
	local lifeLib = ReplicatedStorage:FindFirstChild("MareAssets") and ReplicatedStorage.MareAssets:FindFirstChild("Life")
	local function prop(name, cf)
		local src = lifeLib and lifeLib:FindFirstChild(name)
		if not (src and src:IsA("Model")) then return nil end
		local m = src:Clone()
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end end
		pcall(function() m:PivotTo(cf) end)
		m.Parent = world
		return m
	end
	prop("fish_crate", CFrame.new(3, 1.6, 5.5))
	prop("fishing_net_bundle", CFrame.new(-2, 1.6, 6))
	prop("salt_barrel", CFrame.new(4, 1.6, 2.5))

	-- 물고기 떼: 물속 그림자 + 위를 도는 새 떼 + 물빛 반짝임
	local seedX = #schools * 977 + 13
	local function rnd(lo, hi)
		seedX = (seedX * 48271) % 2147483647
		return lo + (hi - lo) * (seedX / 2147483647)
	end
	local groups = {}
	for i, size in schools do
		local a, r = rnd(-0.9, 0.9), rnd(22, 60)
		local pos = Vector3.new(math.sin(a) * r, -0.2, -math.cos(a) * r)
		local shadow = part(world, Vector3.new(3 + size, 0.1, 2 + size * 0.6), CFrame.new(pos), Color3.fromRGB(14, 40, 60), Enum.PartType.Cylinder, nil, 0.35)
		shadow.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
		local birds = {}
		for b = 1, 3 do birds[b] = part(world, Vector3.new(0.9, 0.12, 0.35), CFrame.new(pos + Vector3.new(0, 6, 0)), Color3.fromRGB(240, 240, 236)) end
		local glint = part(world, Vector3.new(1.4, 0.05, 1.4), CFrame.new(pos + Vector3.new(0, 0.6, 0)), Color3.fromRGB(255, 250, 220), Enum.PartType.Ball, Enum.Material.Neon, 0.4)
		table.insert(groups, { i = i, size = size, pos = pos, dir = rnd(0, math.pi * 2), shadow = shadow, birds = birds, glint = glint, caught = false })
	end

	-- HUD
	local function label(text, size, pos, anchor, ts)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size, l.Position, l.AnchorPoint = size, pos, anchor or Vector2.zero
		l.Font = Enum.Font.GothamBold
		l.TextSize = ts or 18
		l.TextColor3 = Color3.fromRGB(255, 248, 225)
		l.TextStrokeTransparency = 0.4
		l.Text = text
		l.Parent = gui
		return l
	end
	local title = label("🎣 " .. tostring(opts.sea or "어장") .. " · " .. table.concat(opts.kinds or {}, " · "), UDim2.new(0, 520, 0, 30), UDim2.new(0, 16, 0, 12), nil, 19)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local timerL = label("", UDim2.new(0, 240, 0, 30), UDim2.new(1, -16, 0, 12), Vector2.new(1, 0), 19)
	timerL.TextXAlignment = Enum.TextXAlignment.Right
	label("화면을 끌어 방향 · 새 떼와 물빛 아래 물고기 떼", UDim2.new(1, -40, 0, 24), UDim2.new(0.5, 0, 0, 44), Vector2.new(0.5, 0), 15)
	local toast = label("", UDim2.new(1, -40, 0, 36), UDim2.new(0.5, 0, 0.3, 0), Vector2.new(0.5, 0), 26)
	toast.TextColor3 = Color3.fromRGB(255, 222, 120)
	local powerBg = Instance.new("Frame")
	powerBg.AnchorPoint = Vector2.new(0.5, 1)
	powerBg.Position = UDim2.new(0.5, 0, 1, -110)
	powerBg.Size = UDim2.fromOffset(240, 14)
	powerBg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	powerBg.BackgroundTransparency = 0.3
	powerBg.Visible = false
	powerBg.Parent = gui
	local powerFill = Instance.new("Frame")
	powerFill.Size = UDim2.fromScale(0, 1)
	powerFill.BackgroundColor3 = Color3.fromRGB(255, 200, 90)
	powerFill.BorderSizePixel = 0
	powerFill.Parent = powerBg
	local reelBg = Instance.new("Frame")
	reelBg.AnchorPoint = Vector2.new(0.5, 1)
	reelBg.Position = UDim2.new(0.5, 0, 1, -110)
	reelBg.Size = UDim2.fromOffset(300, 22)
	reelBg.BackgroundColor3 = Color3.fromRGB(40, 30, 24)
	reelBg.Visible = false
	reelBg.Parent = gui
	local zone = Instance.new("Frame")
	zone.BackgroundColor3 = Color3.fromRGB(80, 180, 90)
	zone.BorderSizePixel = 0
	zone.Parent = reelBg
	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 6, 1, 6)
	marker.Position = UDim2.new(0, 0, 0, -3)
	marker.BackgroundColor3 = Color3.fromRGB(255, 245, 220)
	marker.BorderSizePixel = 0
	marker.Parent = reelBg

	local pad = Instance.new("TextButton")
	pad.Text = ""
	pad.BackgroundTransparency = 1
	pad.Size = UDim2.fromScale(1, 1)
	pad.AutoButtonColor = false
	pad.Parent = gui
	local function button(text, pos, color, size)
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 1)
		b.Size = size or UDim2.fromOffset(130, 84)
		b.Position = pos
		b.BackgroundColor3 = color
		b.BackgroundTransparency = 0.1
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 19
		b.TextColor3 = Color3.fromRGB(255, 248, 228)
		b.Text = text
		b.ZIndex = 3
		local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 14) c.Parent = b
		b.Parent = gui
		return b
	end
	local castB = button("그물 던지기\n(꾹 눌러 힘)", UDim2.new(1, -16, 1, -20), Color3.fromRGB(40, 90, 130))
	local reelB = button("당기기!", UDim2.new(1, -16, 1, -20), Color3.fromRGB(150, 70, 30))
	reelB.Visible = false
	local quitB = button("항구로", UDim2.new(1, -16, 0, 96), Color3.fromRGB(60, 50, 44), UDim2.fromOffset(92, 40))
	quitB.AnchorPoint = Vector2.new(1, 0)
	quitB.TextSize = 15

	local yaw = 0
	local hauls = {}
	local started = os.clock()
	local finished = false
	local phase = "aim" -- aim / charge / sink / reel
	local charge, chargeStart = 0, 0
	local net = nil
	local target = nil
	local reelT, reelDir = 0, 1
	local t = 0
	local conns = {}
	local function say(text, color)
		toast.Text = text
		toast.TextColor3 = color or Color3.fromRGB(255, 222, 120)
		toast.TextTransparency = 0
		task.delay(1.7, function() if toast.Text == text then toast.TextTransparency = 1 end end)
	end
	local function finish(reason)
		if finished then return end
		finished = true
		for _, c in conns do c:Disconnect() end
		say(reason or "조업 끝")
		task.delay(1.2, function()
			gui:Destroy()
			opts.onFinish(hauls)
		end)
	end
	table.insert(conns, pad.InputChanged:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseMovement then
			if io.UserInputType == Enum.UserInputType.MouseMovement and not game:GetService("UserInputService"):IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
			yaw = math.clamp(yaw - io.Delta.X * 0.005, -1.1, 1.1)
		end
	end))
	table.insert(conns, castB.InputBegan:Connect(function(io)
		if phase ~= "aim" then return end
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			phase, chargeStart = "charge", os.clock()
			powerBg.Visible = true
		end
	end))
	table.insert(conns, castB.InputEnded:Connect(function()
		if phase ~= "charge" then return end
		powerBg.Visible = false
		local dist = 18 + charge * 48
		local look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local land = Vector3.new(0, 0, 3) + look * dist
		if Sfx then Sfx.play("sfx_rope_release", 0.7) end
		net = part(world, Vector3.new(6, 0.15, 6), CFrame.new(Vector3.new(0, 4, 2)), Color3.fromRGB(210, 200, 170), Enum.PartType.Cylinder, Enum.Material.Fabric, 0.35)
		net.CFrame = CFrame.new(net.Position) * CFrame.Angles(0, 0, math.pi / 2)
		TweenService:Create(net, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(land + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2) }):Play()
		phase = "sink"
		task.delay(0.9, function()
			if finished then return end
			if Sfx then Sfx.play("sfx_naval_splash", 0.6, 1.3, "sfx_splash") end
			target = nil
			for _, g in groups do
				if not g.caught and (g.pos - land).Magnitude < 4 + g.size then target = g; break end
			end
			if net then TweenService:Create(net, TweenInfo.new(1.4), { Transparency = 0.7, CFrame = net.CFrame - Vector3.new(0, 0.6, 0) }):Play() end
			task.delay(1.5, function()
				if finished then return end
				if not target then
					say("빈 그물…", Color3.fromRGB(220, 220, 220))
					if net then net:Destroy(); net = nil end
					phase = "aim"
					return
				end
				-- 당기기 타이밍: 큰 무리일수록 초록 칸이 좁다
				local w = math.clamp(0.34 - target.size * 0.05, 0.14, 0.3)
				local start = 0.3 + (seedX % 40) / 100
				zone.Position = UDim2.new(start, 0, 0, 0)
				zone.Size = UDim2.new(w, 0, 1, 0)
				zone:SetAttribute("lo", start)
				zone:SetAttribute("hi", start + w)
				reelT, reelDir = 0, 1
				reelBg.Visible, reelB.Visible, castB.Visible = true, true, false
				phase = "reel"
				say("물고기가 걸렸다! 초록 칸에서 당겨!")
				if Sfx then Sfx.play("sfx_rope_pull", 0.6) end
			end)
		end)
	end))
	table.insert(conns, reelB.Activated:Connect(function()
		if phase ~= "reel" or not target then return end
		local lo, hi = zone:GetAttribute("lo"), zone:GetAttribute("hi")
		local perfect = reelT >= lo and reelT <= hi
		target.caught = true
		table.insert(hauls, { i = target.i, q = if perfect then 1 else 0.5 })
		local n = math.max(1, math.floor(target.size * (if perfect then 1 else 0.5) + 0.5))
		say((if perfect then "만선 그물! " else "반쯤 빠져나갔다… ") .. "생선 +" .. n, if perfect then Color3.fromRGB(255, 222, 120) else Color3.fromRGB(230, 200, 160))
		if Sfx then Sfx.play(if perfect then "sfx_fanfare" else "sfx_cargo_drop", 0.45) end
		target.shadow.Transparency, target.glint.Transparency = 1, 1
		for _, b in target.birds do b.Transparency = 1 end
		-- 갑판에 퍼덕이는 생선
		for k = 1, n do
			local f = part(world, Vector3.new(0.9, 0.25, 0.35), CFrame.new(rnd(-3, 3), 1.7, rnd(2.5, 6)), Color3.fromRGB(170, 180, 190), nil, Enum.Material.Metal)
			task.spawn(function()
				for j = 1, 10 do
					if not f.Parent then return end
					f.CFrame = f.CFrame * CFrame.Angles(0, 0, if j % 2 == 0 then 0.5 else -0.5) + Vector3.new(0, if j % 2 == 0 then 0.15 else -0.15, 0)
					task.wait(0.08 + k * 0.01)
				end
			end)
		end
		if net then net:Destroy(); net = nil end
		reelBg.Visible, reelB.Visible, castB.Visible = false, false, true
		phase = "aim"
		target = nil
		local left = 0
		for _, g in groups do if not g.caught then left += 1 end end
		if left == 0 then finish("물고기 떼를 모두 잡았다! 만선이다") end
	end))
	table.insert(conns, quitB.Activated:Connect(function() finish("항구로 돌아간다") end))

	table.insert(conns, RunService.RenderStepped:Connect(function(dt)
		if finished then return end
		dt = math.min(dt, 0.05)
		t += dt
		local left = duration - (os.clock() - started)
		timerL.Text = string.format("⏱ %d초 · 그물질 %d", math.max(0, math.ceil(left)), #hauls)
		if left <= 0 then finish("해가 기운다. 조업 끝") return end
		-- 파도에 흔들리는 갑판 시점
		local bob = math.sin(t * 1.3) * 0.25
		local roll = math.sin(t * 0.9) * 0.03
		cam.CFrame = CFrame.new(0, 4.6 + bob, 6.5) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-0.12, 0, roll)
		sea.CFrame = CFrame.new(0, -1 + math.sin(t * 0.7) * 0.15, -200)
		if phase == "charge" then
			charge = math.clamp((os.clock() - chargeStart) / 1.4, 0, 1)
			powerFill.Size = UDim2.fromScale(charge, 1)
		end
		if phase == "reel" then
			reelT += reelDir * dt * 0.9
			if reelT >= 1 then reelT, reelDir = 1, -1 elseif reelT <= 0 then reelT, reelDir = 0, 1 end
			marker.Position = UDim2.new(reelT, -3, 0, -3)
		end
		for _, g in groups do
			if not g.caught then
				g.pos += Vector3.new(math.cos(g.dir), 0, math.sin(g.dir)) * dt * 1.2
				if g.pos.Magnitude > 70 or g.pos.Z > 0 then g.dir += math.pi end
				g.shadow.CFrame = CFrame.new(g.pos) * CFrame.Angles(0, g.dir, math.pi / 2)
				g.glint.Transparency = 0.35 + math.abs(math.sin(t * 4 + g.i)) * 0.5
				g.glint.CFrame = CFrame.new(g.pos + Vector3.new(math.sin(t * 2 + g.i) * 1.5, 0.6, 0))
				for b, bird in g.birds do
					local a = t * 1.6 + b * 2.1 + g.i
					bird.CFrame = CFrame.new(g.pos + Vector3.new(math.cos(a) * 3.5, 6 + math.sin(a * 2) * 0.6, math.sin(a) * 3.5)) * CFrame.Angles(0, -a, math.sin(t * 10 + b) * 0.4)
				end
			end
		end
	end))
	if Sfx then Sfx.play("sfx_waves", 0.35); task.delay(0.5, function() Sfx.play("sfx_gull", 0.35) end) end
	return gui
end

return M

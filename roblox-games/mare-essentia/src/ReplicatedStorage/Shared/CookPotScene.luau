--!nonstrict
-- [주점 요리 미니게임 2026-12-23] 화면 연출만 담당한다. 재료 소모·요리 완성·경험치는 기존 TavernCook 서버 장부가 정한다.
-- 성공해야 서버에 조리를 요청하고, 실패(태움·포기)하면 재료를 쓰지 않은 채 다시 할 수 있다(새 소모/환급 규칙 없음).
-- 흐름: ① 레시피 순서대로 재료 넣기 → ② 불 세기를 초록 칸에 유지하며 저어 주기 → ③ 그릇에 담기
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

local GOOD_COLORS = {
	fish = Color3.fromRGB(170, 182, 192), milk = Color3.fromRGB(245, 243, 232), cheese = Color3.fromRGB(236, 196, 92),
	salt = Color3.fromRGB(236, 236, 236), olive_oil = Color3.fromRGB(150, 150, 50), wine = Color3.fromRGB(110, 30, 44),
	rice = Color3.fromRGB(240, 236, 220), pepper = Color3.fromRGB(40, 34, 30), meat = Color3.fromRGB(160, 70, 60),
	spice = Color3.fromRGB(190, 110, 40), tea = Color3.fromRGB(90, 110, 60), sugar = Color3.fromRGB(250, 248, 240),
}

function M.run(opts)
	local Sfx = opts.Sfx
	local items = opts.ingredients or {} -- { {id=, name=}, ... } 레시피 순서
	local gui = Instance.new("ScreenGui")
	gui.Name = "CookPotScene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 70
	gui.Parent = opts.playerGui
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundColor3 = Color3.fromRGB(40, 28, 20)
	vp.Ambient = Color3.fromRGB(120, 90, 70)
	vp.LightColor = Color3.fromRGB(255, 210, 160)
	vp.LightDirection = Vector3.new(0.3, -1, -0.4)
	vp.Parent = gui
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 50
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 7.5, 8), Vector3.new(0, 2, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- 주방: 화덕·솥·도마·벽
	part(world, Vector3.new(30, 1, 20), CFrame.new(0, -0.5, 0), Color3.fromRGB(96, 70, 50), nil, Enum.Material.WoodPlanks)
	part(world, Vector3.new(30, 14, 1), CFrame.new(0, 6, -6), Color3.fromRGB(120, 100, 84), nil, Enum.Material.Brick)
	part(world, Vector3.new(4.2, 1.6, 4.2), CFrame.new(0, 0.8, 0), Color3.fromRGB(90, 84, 78), nil, Enum.Material.Cobblestone)
	local fire = part(world, Vector3.new(2.2, 0.8, 2.2), CFrame.new(0, 1.9, 0), Color3.fromRGB(255, 140, 40), Enum.PartType.Ball, Enum.Material.Neon, 0.25)
	local pot = part(world, Vector3.new(2.6, 3, 3), CFrame.new(0, 3.4, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(46, 42, 40), Enum.PartType.Cylinder, Enum.Material.Metal)
	local soup = part(world, Vector3.new(0.2, 2.6, 2.6), CFrame.new(0, 4.85, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(120, 90, 60), Enum.PartType.Cylinder, Enum.Material.Glass, 0.15)
	local spoon = part(world, Vector3.new(0.18, 3.2, 0.18), CFrame.new(0.6, 5.6, 0) * CFrame.Angles(0, 0, 0.4), Color3.fromRGB(150, 110, 70), nil, Enum.Material.Wood)
	part(world, Vector3.new(4, 0.3, 2.4), CFrame.new(-4.6, 0.15, 1.5), Color3.fromRGB(170, 130, 86), nil, Enum.Material.Wood)
	local lifeLib = ReplicatedStorage:FindFirstChild("MareAssets") and ReplicatedStorage.MareAssets:FindFirstChild("Life")
	for _, spec in { { "cooking_pot_hearth", CFrame.new(5, 0, -3) }, { "spice_jars", CFrame.new(-5, 0.4, -3) }, { "bread_basket", CFrame.new(5, 0.3, 2) } } do
		local src = lifeLib and lifeLib:FindFirstChild(spec[1])
		if src and src:IsA("Model") then
			local m = src:Clone()
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false end end
			pcall(function() m:PivotTo(spec[2]) end)
			m.Parent = world
		end
	end
	local steam = {}
	for i = 1, 6 do steam[i] = part(world, Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 5, 0), Color3.fromRGB(240, 240, 240), Enum.PartType.Ball, nil, 1) end

	-- HUD
	local function label(text, size, pos, anchor, ts)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size, l.Position, l.AnchorPoint = size, pos, anchor or Vector2.zero
		l.Font = Enum.Font.GothamBold
		l.TextSize = ts or 18
		l.TextColor3 = Color3.fromRGB(255, 244, 222)
		l.TextStrokeTransparency = 0.4
		l.TextWrapped = true
		l.Text = text
		l.Parent = gui
		return l
	end
	local title = label("🍲 " .. tostring(opts.dishName or "한 그릇"), UDim2.new(0, 420, 0, 30), UDim2.new(0, 16, 0, 12), nil, 20)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local guide = label("", UDim2.new(1, -40, 0, 48), UDim2.new(0.5, 0, 0, 46), Vector2.new(0.5, 0), 16)
	local toast = label("", UDim2.new(1, -40, 0, 36), UDim2.new(0.5, 0, 0.32, 0), Vector2.new(0.5, 0), 26)
	toast.TextColor3 = Color3.fromRGB(255, 222, 120)
	local function say(text, color)
		toast.Text = text
		toast.TextColor3 = color or Color3.fromRGB(255, 222, 120)
		toast.TextTransparency = 0
		task.delay(1.6, function() if toast.Text == text then toast.TextTransparency = 1 end end)
	end
	local function button(text, pos, color, size, anchor)
		local b = Instance.new("TextButton")
		b.AnchorPoint = anchor or Vector2.new(1, 1)
		b.Size = size or UDim2.fromOffset(130, 80)
		b.Position = pos
		b.BackgroundColor3 = color
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 18
		b.TextColor3 = Color3.fromRGB(255, 248, 228)
		b.TextWrapped = true
		b.Text = text
		b.ZIndex = 3
		local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 14) c.Parent = b
		b.Parent = gui
		return b
	end
	local quitB = button("그만두기", UDim2.new(1, -16, 0, 12), Color3.fromRGB(60, 50, 44), UDim2.fromOffset(96, 40), Vector2.new(1, 0))
	quitB.TextSize = 15

	local finished = false
	local conns = {}
	local mistakes = 0
	local function finish(success, stars, text)
		if finished then return end
		finished = true
		for _, c in conns do c:Disconnect() end
		say(text, if success then Color3.fromRGB(255, 222, 120) else Color3.fromRGB(230, 170, 150))
		task.delay(1.4, function()
			gui:Destroy()
			opts.onFinish(success, stars)
		end)
	end
	table.insert(conns, quitB.Activated:Connect(function() finish(false, 0, "불을 껐다. 재료는 그대로야.") end))

	-- ① 재료 넣기: 레시피 순서 표시, 섞인 카드 중 차례에 맞는 것을 누른다
	local order = {}
	for i, it in items do order[i] = it end
	local nextIdx = 1
	local cards = {}
	local shuffled = table.clone(order)
	if #shuffled >= 2 then shuffled[1], shuffled[#shuffled] = shuffled[#shuffled], shuffled[1] end
	local function recipeLine()
		local parts = {}
		for i, it in order do table.insert(parts, (if i < nextIdx then "✔ " elseif i == nextIdx then "▶ " else "") .. it.name) end
		return "레시피 순서대로 재료를 넣어: " .. table.concat(parts, " → ")
	end
	guide.Text = recipeLine()
	local stage2
	for k, it in shuffled do
		local b = button(it.name, UDim2.new(0.5, (k - (#shuffled + 1) / 2) * 140, 1, -20), Color3.fromRGB(110, 80, 50), UDim2.fromOffset(126, 70), Vector2.new(0.5, 1))
		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.new(1, -16, 0, 6)
		swatch.Position = UDim2.new(0, 8, 1, -12)
		swatch.BackgroundColor3 = GOOD_COLORS[it.id] or Color3.fromRGB(200, 180, 140)
		swatch.BorderSizePixel = 0
		swatch.ZIndex = 4
		swatch.Parent = b
		cards[k] = b
		table.insert(conns, b.Activated:Connect(function()
			if finished or not b.Visible then return end
			if order[nextIdx] and order[nextIdx].id == it.id then
				b.Visible = false
				if Sfx then Sfx.play(if nextIdx == 1 then "sfx_workshop_chop" else "sfx_cargo_drop", 0.5) end
				local drop = part(world, Vector3.new(0.7, 0.7, 0.7), CFrame.new(-4.6, 1, 1.5), GOOD_COLORS[it.id] or Color3.fromRGB(200, 180, 140), Enum.PartType.Ball)
				TweenService:Create(drop, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(0, 4.9, 0) }):Play()
				task.delay(0.55, function() drop:Destroy() end)
				soup.Color = soup.Color:Lerp(GOOD_COLORS[it.id] or soup.Color, 0.45)
				nextIdx += 1
				guide.Text = recipeLine()
				if nextIdx > #order then task.delay(0.6, function() if not finished then stage2() end end) end
			else
				mistakes += 1
				say("순서가 달라! " .. order[nextIdx].name .. " 먼저", Color3.fromRGB(240, 180, 150))
				if Sfx then Sfx.play("sfx_error", 0.4) end
			end
		end))
	end
	if #order == 0 then task.defer(function() stage2() end) end

	-- ② 불 조절 + 젓기: [불 키우기]를 누르면 불이 세지고 떼면 약해진다. 초록 칸 유지 + 화면을 둥글게 문질러 젓기.
	stage2 = function()
		guide.Text = "불을 초록 칸에 유지하면서 솥 위를 둥글게 문질러 저어 줘 (너무 세면 탄다)"
		local barBg = Instance.new("Frame")
		barBg.AnchorPoint = Vector2.new(0, 0.5)
		barBg.Position = UDim2.new(0, 24, 0.55, 0)
		barBg.Size = UDim2.fromOffset(26, 220)
		barBg.BackgroundColor3 = Color3.fromRGB(30, 24, 20)
		barBg.Parent = gui
		local zone = Instance.new("Frame")
		zone.Position = UDim2.fromScale(0, 0.3)
		zone.Size = UDim2.fromScale(1, 0.28)
		zone.BackgroundColor3 = Color3.fromRGB(80, 170, 90)
		zone.BorderSizePixel = 0
		zone.Parent = barBg
		local mark = Instance.new("Frame")
		mark.Size = UDim2.new(1, 8, 0, 6)
		mark.Position = UDim2.new(0, -4, 1, -3)
		mark.BackgroundColor3 = Color3.fromRGB(255, 240, 210)
		mark.BorderSizePixel = 0
		mark.Parent = barBg
		local heatL = label("불", UDim2.fromOffset(40, 20), UDim2.new(0, 17, 0.55, 118), nil, 14)
		heatL.TextXAlignment = Enum.TextXAlignment.Left
		local progBg = Instance.new("Frame")
		progBg.AnchorPoint = Vector2.new(0.5, 1)
		progBg.Position = UDim2.new(0.5, 0, 1, -112)
		progBg.Size = UDim2.fromOffset(280, 14)
		progBg.BackgroundColor3 = Color3.fromRGB(30, 24, 20)
		progBg.Parent = gui
		local prog = Instance.new("Frame")
		prog.Size = UDim2.fromScale(0, 1)
		prog.BackgroundColor3 = Color3.fromRGB(240, 190, 90)
		prog.BorderSizePixel = 0
		prog.Parent = progBg
		local heatB = button("불 키우기\n(꾹 누르기)", UDim2.new(1, -16, 1, -20), Color3.fromRGB(170, 70, 30))
		local pad = Instance.new("TextButton")
		pad.Text = ""
		pad.BackgroundTransparency = 1
		pad.AnchorPoint = Vector2.new(0.5, 0.5)
		pad.Position = UDim2.fromScale(0.5, 0.55)
		pad.Size = UDim2.fromScale(0.5, 0.45)
		pad.ZIndex = 2
		pad.Parent = gui
		local heat, holding, stir, cooked, burn, t = 0.2, false, 0.6, 0, 0, 0
		local lastAngle, spoonA = nil, 0
		table.insert(conns, heatB.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then holding = true end
		end))
		table.insert(conns, heatB.InputEnded:Connect(function() holding = false end))
		table.insert(conns, pad.InputChanged:Connect(function(io)
			if io.UserInputType ~= Enum.UserInputType.Touch and io.UserInputType ~= Enum.UserInputType.MouseMovement then return end
			local center = pad.AbsolutePosition + pad.AbsoluteSize / 2
			local v = Vector2.new(io.Position.X, io.Position.Y) - center
			if v.Magnitude < 10 then return end
			local a = math.atan2(v.Y, v.X)
			if lastAngle then
				local d = a - lastAngle
				if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
				stir = math.min(1, stir + math.abs(d) * 0.06)
				spoonA += d
			end
			lastAngle = a
		end))
		if Sfx then Sfx.play("sfx_story_tavern", 0.3) end
		table.insert(conns, RunService.RenderStepped:Connect(function(dt)
			if finished then return end
			dt = math.min(dt, 0.05)
			t += dt
			heat = math.clamp(heat + (if holding then 0.42 else -0.22) * dt, 0, 1)
			stir = math.max(0, stir - 0.12 * dt)
			mark.Position = UDim2.new(0, -4, 1 - heat, -3)
			local good = heat >= 0.42 and heat <= 0.7
			if good and stir > 0.15 then cooked += dt / 14 end
			if heat > 0.85 or stir <= 0 then burn += dt else burn = math.max(0, burn - dt * 0.5) end
			prog.Size = UDim2.fromScale(math.min(1, cooked), 1)
			fire.Size = Vector3.new(1.4 + heat * 1.6, 0.5 + heat * 1.2, 1.4 + heat * 1.6)
			fire.Color = Color3.fromRGB(255, 120 + math.floor(heat * 80), 30)
			fire.Transparency = 0.45 - heat * 0.3 + math.sin(t * 20) * 0.05
			spoon.CFrame = CFrame.new(math.cos(spoonA) * 0.7, 5.6, math.sin(spoonA) * 0.7) * CFrame.Angles(math.sin(spoonA) * 0.4, 0, math.cos(spoonA) * 0.4)
			soup.Color = soup.Color:Lerp(if burn > 1.5 then Color3.fromRGB(50, 34, 24) else Color3.fromRGB(170, 120, 70), dt * 0.15)
			for i, s in steam do
				local life = (t * 0.6 + i / #steam) % 1
				s.CFrame = CFrame.new(math.sin(i * 2 + t) * 0.6, 5 + life * 3, math.cos(i * 3 + t) * 0.4)
				s.Transparency = if cooked > 0.1 then 0.55 + life * 0.45 else 1
				s.Color = if burn > 1 then Color3.fromRGB(90, 80, 74) else Color3.fromRGB(240, 240, 240)
			end
			guide.Text = if heat > 0.85 then "🔥 너무 세! 불 키우기에서 손을 떼"
				elseif stir < 0.2 then "바닥에 눌어붙어! 솥 위를 둥글게 저어"
				elseif heat < 0.42 then "불이 약해. 불 키우기를 꾹" else "좋아, 이대로 저어 줘"
			if burn >= 4 then finish(false, 0, "앗, 탔다… 재료는 아직 안 썼어. 다시 해 보자") return end
			if cooked >= 1 then
				-- ③ 담기
				local stars = math.clamp(3 - mistakes - (if burn > 1 then 1 else 0), 1, 3)
				local bowl = part(world, Vector3.new(1.6, 0.7, 1.6), CFrame.new(3.2, 0.4, 2.2), Color3.fromRGB(230, 222, 200), Enum.PartType.Cylinder, Enum.Material.SmoothPlastic)
				bowl.CFrame = CFrame.new(3.2, 0.4, 2.2) * CFrame.Angles(0, 0, math.pi / 2)
				if Sfx then Sfx.play("sfx_card_place", 0.5); task.delay(0.3, function() Sfx.play("sfx_fanfare", 0.4) end) end
				finish(true, stars, string.rep("★", stars) .. string.rep("☆", 3 - stars) .. "  " .. tostring(opts.dishName or "한 그릇") .. " 완성!")
			end
		end))
	end
	return gui
end

return M

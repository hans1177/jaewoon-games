--!nonstrict
-- [생활 성공 연출 2026-12-24 오너 "사냥·조업 성공 연출이 전혀 없다 · 재미 부족"]
-- 화면 연출만: 큰 글자 쾅 등장 + 금빛 별 폭발 + 테두리 번쩍 + 숫자 올라가기. 판정·보상과 무관.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local M = {}

local function reduced()
	local ok, v = pcall(function() return GuiService.ReducedMotionEnabled end)
	return ok and v == true
end

-- 큰 제목이 화면 가운데에 쾅 하고 박힌 뒤 사라진다.
function M.banner(gui, title, sub, color, hold)
	color = color or Color3.fromRGB(255, 214, 110)
	local root = Instance.new("Frame")
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.36)
	root.Size = UDim2.fromOffset(620, 150)
	root.BackgroundTransparency = 1
	root.ZIndex = 20
	local scale = Instance.new("UIScale")
	scale.Scale = if reduced() then 1 else 2.4
	scale.Parent = root
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, 92)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Text = title
	t.TextColor3 = color
	t.ZIndex = 21
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Color = Color3.fromRGB(60, 30, 10)
	st.Parent = t
	t.Parent = root
	local s
	if sub and sub ~= "" then
		s = Instance.new("TextLabel")
		s.Position = UDim2.fromOffset(0, 94)
		s.Size = UDim2.new(1, 0, 0, 40)
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.Text = sub
		s.TextColor3 = Color3.fromRGB(255, 248, 230)
		s.ZIndex = 21
		local st2 = Instance.new("UIStroke")
		st2.Thickness = 2.5
		st2.Color = Color3.fromRGB(40, 24, 10)
		st2.Parent = s
		s.Parent = root
	end
	root.Parent = gui
	TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(hold or 1.7, function()
		if not root.Parent then return end
		TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(st, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		if s then TweenService:Create(s, TweenInfo.new(0.4), { TextTransparency = 1 }):Play() end
		TweenService:Create(scale, TweenInfo.new(0.4), { Scale = 0.85 }):Play()
		task.delay(0.42, function() root:Destroy() end)
	end)
	return root
end

-- 화면 가운데(또는 지정 위치)에서 금빛 조각이 사방으로 튄다.
function M.burst(gui, count, color, at)
	if reduced() then count = math.min(count or 18, 6) end
	color = color or Color3.fromRGB(255, 214, 110)
	local rng = Random.new()
	local origin = at or UDim2.fromScale(0.5, 0.4)
	for i = 1, count or 18 do
		local f = Instance.new("Frame")
		local sz = rng:NextInteger(8, 18)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(sz, sz)
		f.Position = origin
		f.Rotation = rng:NextNumber(0, 90)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = if i % 3 == 0 then Color3.fromRGB(255, 255, 240) else color
		f.ZIndex = 19
		f.Parent = gui
		local a = (i / (count or 18)) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local d = rng:NextNumber(140, 340)
		local dest = origin + UDim2.fromOffset(math.cos(a) * d, math.sin(a) * d * 0.75 + 60)
		TweenService:Create(f, TweenInfo.new(rng:NextNumber(0.6, 1.0), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = dest, Rotation = f.Rotation + rng:NextNumber(180, 540), BackgroundTransparency = 1, Size = UDim2.fromOffset(sz * 0.4, sz * 0.4) }):Play()
		task.delay(1.05, function() f:Destroy() end)
	end
end

-- 화면 테두리가 금빛으로 한 번 번쩍.
function M.edge(gui, color)
	color = color or Color3.fromRGB(255, 200, 90)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.ZIndex = 18
	local st = Instance.new("UIStroke")
	st.Thickness = 26
	st.Color = color
	st.Transparency = 0.15
	st.Parent = f
	f.Parent = gui
	TweenService:Create(st, TweenInfo.new(0.7), { Transparency = 1, Thickness = 6 }):Play()
	task.delay(0.72, function() f:Destroy() end)
end

-- 숫자가 0부터 올라가며 보상을 보여준다(표시만).
function M.countUp(label, prefix, n, suffix)
	if not label then return end
	local steps = math.clamp(n, 1, 20)
	for k = 1, steps do
		task.delay(k * 0.05, function()
			if label.Parent then label.Text = prefix .. math.floor(n * k / steps + 0.5) .. (suffix or "") end
		end)
	end
end

-- 한 번에: 제목 + 별 폭발 + 테두리.
function M.success(gui, title, sub, opts)
	opts = opts or {}
	M.edge(gui, opts.color)
	M.burst(gui, opts.count or (if opts.big then 30 else 18), opts.color)
	return M.banner(gui, title, sub, opts.color, opts.hold)
end

-- 조준점에 X 히트마커(급소면 빨강·크게).
function M.hitMarker(gui, head)
	local root = Instance.new("Frame")
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(head and 46 or 34, head and 46 or 34)
	root.BackgroundTransparency = 1
	root.ZIndex = 22
	root.Parent = gui
	local col = if head then Color3.fromRGB(255, 80, 60) else Color3.fromRGB(255, 255, 255)
	for _, r in { 45, -45 } do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.new(1, 0, 0, head and 5 or 3)
		f.Rotation = r
		f.BorderSizePixel = 0
		f.BackgroundColor3 = col
		f.ZIndex = 22
		f.Parent = root
		TweenService:Create(f, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
	end
	local sc = Instance.new("UIScale") sc.Scale = 1.5 sc.Parent = root
	TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.5, function() root:Destroy() end)
end

-- 종료 정산 카드(표시만). 장면 GUI가 사라진 뒤에도 잠깐 남도록 PlayerGui 에 별도 화면으로 띄운다.
function M.summary(playerGui, title, rows, seconds)
	if not playerGui then return end
	local sg = Instance.new("ScreenGui")
	sg.Name = "LifeSummaryCard"
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 60
	sg.ResetOnSpawn = false
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.45)
	card.Size = UDim2.fromOffset(420, 90 + 34 * #rows)
	card.BackgroundColor3 = Color3.fromRGB(46, 32, 22)
	card.BackgroundTransparency = 0.05
	local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 16) c.Parent = card
	local st = Instance.new("UIStroke") st.Color = Color3.fromRGB(230, 190, 110) st.Thickness = 3 st.Parent = card
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -24, 0, 48) t.Position = UDim2.fromOffset(12, 10)
	t.BackgroundTransparency = 1 t.Font = Enum.Font.GothamBlack t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 214, 110) t.Text = title t.Parent = card
	for i, row in rows do
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -40, 0, 28) l.Position = UDim2.fromOffset(20, 60 + (i - 1) * 34)
		l.BackgroundTransparency = 1 l.Font = Enum.Font.GothamBold l.TextSize = 20
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = Color3.fromRGB(250, 240, 220) l.Text = row
		l.TextTransparency = 1 l.Parent = card
		task.delay(0.15 * i, function() if l.Parent then TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0 }):Play() end end)
	end
	local sc = Instance.new("UIScale") sc.Scale = 0.6 sc.Parent = card
	card.Parent = sg
	sg.Parent = playerGui
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds or 4, function()
		if not sg.Parent then return end
		TweenService:Create(sc, TweenInfo.new(0.25), { Scale = 0.8 }):Play()
		task.delay(0.26, function() sg:Destroy() end)
	end)
	return sg
end

-- [타격감 2026-12-24 오너 "사냥 조업 타격감이 없다"] 맞은 자리 충격 고리 + 불꽃 + 피해 숫자(월드). 표시만.
function M.impact(world, pos, color, big)
	color = color or Color3.fromRGB(255, 230, 170)
	local size = if big then 1.6 else 1
	local ring = Instance.new("Part")
	ring.Anchored, ring.CanCollide, ring.CanTouch, ring.CanQuery = true, false, false, false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Size = Vector3.new(0.08, 0.6 * size, 0.6 * size)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Transparency = 0.15
	ring.Parent = world
	TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.02, 4.5 * size, 4.5 * size), Transparency = 1 }):Play()
	task.delay(0.34, function() ring:Destroy() end)
	local core = Instance.new("Part")
	core.Anchored, core.CanCollide, core.CanTouch, core.CanQuery = true, false, false, false
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(255, 255, 240)
	core.Size = Vector3.new(0.9, 0.9, 0.9) * size
	core.CFrame = CFrame.new(pos)
	core.Parent = world
	TweenService:Create(core, TweenInfo.new(0.12), { Size = Vector3.new(2.2, 2.2, 2.2) * size, Transparency = 1 }):Play()
	task.delay(0.14, function() core:Destroy() end)
	for k = 1, (if big then 14 else 8) do
		local a = k * 2.399
		local sp = Instance.new("Part")
		sp.Anchored, sp.CanCollide, sp.CanTouch, sp.CanQuery = true, false, false, false
		sp.Material = Enum.Material.Neon
		sp.Color = color
		sp.Size = Vector3.new(0.08, 0.08, 0.7)
		local dir = Vector3.new(math.cos(a), 0.4 + (k % 4) * 0.25, math.sin(a)).Unit
		sp.CFrame = CFrame.lookAt(pos, pos + dir)
		sp.Parent = world
		TweenService:Create(sp, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = CFrame.lookAt(pos + dir * 2.6 * size, pos + dir * 3.6 * size), Transparency = 1, Size = Vector3.new(0.03, 0.03, 0.2) }):Play()
		task.delay(0.3, function() sp:Destroy() end)
	end
end

function M.pop(world, pos, text, color)
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.CFrame = CFrame.new(pos)
	anchor.Parent = world
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 54)
	bb.AlwaysOnTop = true
	bb.Adornee = anchor
	bb.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color or Color3.fromRGB(255, 236, 170)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = 1.8
	sc.Parent = t
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(anchor, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) }):Play()
	task.delay(0.55, function() TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end)
	task.delay(0.95, function() anchor:Destroy() end)
end

return M

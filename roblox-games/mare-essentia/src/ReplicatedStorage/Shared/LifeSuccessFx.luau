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

return M

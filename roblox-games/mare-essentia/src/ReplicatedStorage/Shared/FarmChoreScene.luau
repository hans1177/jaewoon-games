--!nonstrict
-- [농사·목장·과수 미니게임 2026-12-24 오너 "손맛·쾌감"] 화면 연출만 — 원격 호출·수확량·보상·저장 없음.
-- 성공하면 호출자가 기존 농장 행동(FarmTend/FarmHarvest)을 그대로 제출한다. 실패·중단은 제출하지 않는다.
-- mode: shear(양털 깎기) / milk(젖 짜기 리듬) / scythe(낫 베기 콤보) / pick(익은 과일만 따기) / crows(까마귀 쫓기)
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local Fx = require(script.Parent:WaitForChild("LifeSuccessFx"))
local M = {}

local BG = Color3.fromRGB(58, 74, 44)
local PAPER = Color3.fromRGB(250, 238, 210)
local INK = Color3.fromRGB(60, 40, 20)
local GOLD = Color3.fromRGB(255, 206, 92)

local function new(class, parent, props)
	local x = Instance.new(class)
	for k, v in props do x[k] = v end
	x.Parent = parent
	return x
end
local function round(x, r) new("UICorner", x, { CornerRadius = UDim.new(0, r or 8) }) end
local function label(parent, s, size, color)
	return new("TextLabel", parent, { BackgroundTransparency = 1, Text = s, TextSize = size, TextColor3 = color or PAPER, Font = Enum.Font.GothamBold, TextWrapped = true, TextStrokeTransparency = 0.5 })
end

M.TITLES = {
	shear = { "양털 깎기", "손가락으로 양을 쓱쓱 밀어 털을 깎아요. 맨살이 드러날수록 시원!" },
	milk = { "젖 짜기", "원이 고리에 겹칠 때 톡! 리듬을 맞추면 통이 차올라요." },
	scythe = { "낫으로 베기", "밀 이삭을 한 번에 길게 스와이프! 연속으로 벨수록 콤보." },
	pick = { "잘 익은 열매 따기", "빨갛게 익은 것만 톡톡. 덜 익은 초록 열매는 따지 마세요." },
	crows = { "까마귀 쫓기", "밭을 노리는 까마귀가 튀어나오면 재빨리 톡!" },
}

function M.modeFor(action: string, specialty: string?, orchard: boolean?, product: string?): string
	if specialty == "livestock" then
		if product == "milk" or product == "cheese" then return "milk" end
		return if action == "FarmHarvest" then "shear" else "milk"
	end
	if orchard then return if action == "FarmHarvest" then "pick" else "crows" end
	return if action == "FarmHarvest" then "scythe" else "crows"
end

-- opts: { playerGui, mode, Sfx, onFinish(success, grade) }  grade: 1 보통 / 2 상품 / 3 최상품
function M.run(opts)
	local pg = opts.playerGui
	if not pg or pg:FindFirstChild("FarmChoreScene") then return end
	local mode = opts.mode
	local info = M.TITLES[mode] or M.TITLES.crows
	local gui = new("ScreenGui", pg, { Name = "FarmChoreScene", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 72, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local function sfx(n, v) if opts.Sfx then pcall(opts.Sfx.play, n, v or 0.5) end end
	local root = new("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BG, BorderSizePixel = 0 })
	local safe = new("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local title = label(safe, info[1], 26)
	title.Position, title.Size = UDim2.fromOffset(120, 10), UDim2.new(1, -250, 0, 34) -- 왼쪽 위 로블록스 버튼(약 110px) 피함
	title.TextXAlignment = Enum.TextXAlignment.Left
	local hint = label(safe, info[2], 15, Color3.fromRGB(230, 225, 200))
	hint.Position, hint.Size = UDim2.fromOffset(120, 44), UDim2.new(1, -250, 0, 36)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	local quit = new("TextButton", safe, { Text = "그만두기", TextSize = 16, Font = Enum.Font.GothamBold, TextColor3 = PAPER, BackgroundColor3 = Color3.fromRGB(91, 67, 47),
		Position = UDim2.new(1, -116, 0, 12), Size = UDim2.fromOffset(104, 42) })
	round(quit, 8)
	local bar = new("Frame", safe, { Position = UDim2.new(0, 16, 0, 86), Size = UDim2.new(1, -32, 0, 14), BackgroundColor3 = Color3.fromRGB(30, 36, 24), BorderSizePixel = 0 })
	round(bar, 7)
	local fill = new("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0 })
	round(fill, 7)
	local timeL = label(safe, "", 18)
	timeL.Position, timeL.Size = UDim2.new(1, -120, 0, 102), UDim2.fromOffset(104, 26)
	local comboL = label(safe, "", 30, GOLD)
	comboL.AnchorPoint, comboL.Position, comboL.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.16), UDim2.fromOffset(300, 40)
	local area = new("Frame", safe, { Position = UDim2.new(0, 16, 0, 132), Size = UDim2.new(1, -32, 1, -148), BackgroundColor3 = Color3.fromRGB(96, 122, 66), BorderSizePixel = 0, ClipsDescendants = true })
	round(area, 14)

	local conns = {}
	local finished = false
	local progress, mistakes, combo, best = 0, 0, 0, 0
	local duration = if mode == "milk" then 14 else 12
	local t0 = os.clock()
	local function setProgress(p)
		progress = math.clamp(p, 0, 1)
		TS:Create(fill, TweenInfo.new(0.12), { Size = UDim2.fromScale(progress, 1) }):Play()
	end
	local function bumpCombo()
		combo += 1
		best = math.max(best, combo)
		if combo >= 3 then
			comboL.Text = combo .. " 콤보!"
			comboL.TextSize = 54
			TS:Create(comboL, TweenInfo.new(0.15, Enum.EasingStyle.Back), { TextSize = 30 }):Play()
		end
	end
	local function breakCombo() combo = 0; comboL.Text = "" end
	local function pop(at, color, n) pcall(Fx.burst, gui, n or 6, color or GOLD, at) end
	local function finish(success)
		if finished then return end
		finished = true
		for _, c in conns do c:Disconnect() end
		local grade = if not success then 0 elseif mistakes == 0 and best >= 6 then 3 elseif mistakes <= 2 then 2 else 1
		if success then
			sfx("sfx_fanfare", 0.6)
			local names = { "보통", "상품", "최상품" }
			pcall(Fx.success, gui, info[1] .. " 성공!", "품질: " .. names[grade] .. (if best >= 3 then string.format(" · 최고 %d 콤보", best) else ""), { big = grade == 3 })
			task.delay(2.2, function() if gui.Parent then gui:Destroy() end; task.defer(opts.onFinish, true, grade) end)
		else
			gui:Destroy()
			task.defer(opts.onFinish, false, 0)
		end
	end
	table.insert(conns, quit.Activated:Connect(function() finish(false) end))
	local function areaPoint(pos)
		local ap, as = area.AbsolutePosition, area.AbsoluteSize
		return Vector2.new(pos.X - ap.X, pos.Y - ap.Y), as
	end
	local function isPointer(io)
		return io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch
	end

	if mode == "shear" then
		-- 양 몸통 위 털 뭉치(격자). 누른 채 지나가면 털이 뭉텅 떨어진다.
		local body = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.62, 0.62), BackgroundColor3 = Color3.fromRGB(236, 196, 180) })
		new("UIAspectRatioConstraint", body, { AspectRatio = 1.6 }) -- 화면이 넓어도 양 몸통 비율 유지
		round(body, 80)
		local head = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.16, 0.42), Size = UDim2.fromScale(0.13, 0.22), BackgroundColor3 = Color3.fromRGB(70, 56, 48) })
		round(head, 30)
		local tufts, left = {}, 0
		for gx = 1, 7 do for gy = 1, 5 do
			local t = new("Frame", body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((gx - 0.5) / 7, (gy - 0.5) / 5), Size = UDim2.fromScale(0.2, 0.3), BackgroundColor3 = Color3.fromRGB(248, 246, 236) })
			round(t, 40)
			table.insert(tufts, t); left += 1
		end end
		local total = left
		local down = false
		table.insert(conns, area.InputBegan:Connect(function(io) if isPointer(io) then down = true end end))
		table.insert(conns, UIS.InputEnded:Connect(function(io) if isPointer(io) then down = false; breakCombo() end end))
		local lastCut = 0
		table.insert(conns, UIS.InputChanged:Connect(function(io)
			if not down or finished then return end
			if io.UserInputType ~= Enum.UserInputType.MouseMovement and io.UserInputType ~= Enum.UserInputType.Touch then return end
			local p = Vector2.new(io.Position.X, io.Position.Y)
			for i = #tufts, 1, -1 do
				local t = tufts[i]
				local c = t.AbsolutePosition + t.AbsoluteSize / 2
				if (c - p).Magnitude < math.max(t.AbsoluteSize.X, t.AbsoluteSize.Y) * 0.6 then
					table.remove(tufts, i); left -= 1
					TS:Create(t, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Position = t.Position + UDim2.fromScale(0, 0.9), Rotation = math.random(-90, 90), BackgroundTransparency = 1 }):Play()
					task.delay(0.5, function() t:Destroy() end)
					if os.clock() - lastCut > 0.08 then sfx("sfx_sail_fabric", 0.35); lastCut = os.clock() end
					bumpCombo()
					setProgress((total - left) / total)
					if left <= 0 then pop(UDim2.fromScale(0.5, 0.55), Color3.new(1, 1, 1), 24); finish(true) end
				end
			end
		end))
	elseif mode == "milk" then
		-- 리듬: 줄어드는 원이 고리에 겹칠 때 탭. 8박 중 6박 이상.
		local ring = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(110, 110), BackgroundTransparency = 1 })
		new("UIStroke", ring, { Thickness = 6, Color = PAPER })
		round(ring, 55)
		local pail = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.85, 0.92), Size = UDim2.fromOffset(70, 90), BackgroundColor3 = Color3.fromRGB(120, 100, 80) })
		round(pail, 10)
		local milkF = new("Frame", pail, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(1, 1, 1) })
		round(milkF, 10)
		local beats, hits, cur, curStart = 8, 0, nil, 0
		local function spawnBeat(k)
			if finished then return end
			local c = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300), BackgroundColor3 = GOLD, BackgroundTransparency = 0.55 })
			round(c, 150)
			cur, curStart = c, os.clock()
			TS:Create(c, TweenInfo.new(1.1, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(40, 40) }):Play()
			task.delay(1.25, function()
				if cur == c then cur = nil; mistakes += 1; breakCombo(); c:Destroy() end
				if k < beats then spawnBeat(k + 1) else task.delay(0.3, function() if not finished then finish(hits >= 6) end end) end
			end)
		end
		table.insert(conns, area.InputBegan:Connect(function(io)
			if not isPointer(io) or not cur then return end
			local c = cur; cur = nil
			local dt = math.abs((os.clock() - curStart) - 0.85) -- 110px 고리에 겹치는 시점
			if dt < 0.2 then
				hits += 1; bumpCombo(); sfx("sfx_splash", 0.4)
				pop(UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 8)
				TS:Create(milkF, TweenInfo.new(0.2), { Size = UDim2.fromScale(1, hits / beats) }):Play()
				setProgress(hits / 6)
			else mistakes += 1; breakCombo(); sfx("sfx_error", 0.3) end
			c:Destroy()
		end))
		task.delay(0.6, function() spawnBeat(1) end)
	elseif mode == "scythe" then
		-- 이삭 줄. 누른 채 스와이프로 베기, 한 번의 스와이프로 많이 벨수록 콤보.
		local stalks, total = {}, 0
		for row = 1, 3 do for i = 1, 12 do
			local s = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale((i - 0.5) / 12, 0.32 + row * 0.2), Size = UDim2.fromOffset(14, 70), BackgroundColor3 = Color3.fromRGB(226, 190, 90) })
			round(s, 6)
			table.insert(stalks, s); total += 1
		end end
		local left, down = total, false
		table.insert(conns, area.InputBegan:Connect(function(io) if isPointer(io) then down = true end end))
		table.insert(conns, UIS.InputEnded:Connect(function(io) if isPointer(io) then down = false; breakCombo() end end))
		table.insert(conns, UIS.InputChanged:Connect(function(io)
			if not down or finished then return end
			if io.UserInputType ~= Enum.UserInputType.MouseMovement and io.UserInputType ~= Enum.UserInputType.Touch then return end
			local p = Vector2.new(io.Position.X, io.Position.Y)
			for i = #stalks, 1, -1 do
				local s = stalks[i]
				local a, sz = s.AbsolutePosition, s.AbsoluteSize
				if p.X > a.X - 14 and p.X < a.X + sz.X + 14 and p.Y > a.Y and p.Y < a.Y + sz.Y then
					table.remove(stalks, i); left -= 1
					TS:Create(s, TweenInfo.new(0.35), { Rotation = 80, BackgroundTransparency = 1, Size = UDim2.fromOffset(14, 30) }):Play()
					task.delay(0.4, function() s:Destroy() end)
					sfx("sfx_workshop_chop", 0.3)
					bumpCombo()
					setProgress((total - left) / total)
					if combo % 6 == 0 then pop(UDim2.fromOffset(p.X - area.AbsolutePosition.X, p.Y - area.AbsolutePosition.Y), GOLD, 8) end
					if left <= 0 then finish(true) end
				end
			end
		end))
	else
		-- pick / crows: 튀어나오는 대상 탭. pick 은 초록(덜 익음) 함정 포함.
		local need, got = if mode == "pick" then 10 else 9, 0
		local function spawn()
			if finished then return end
			local bad = mode == "pick" and math.random() < 0.3
			local x, y = math.random(8, 92) / 100, math.random(15, 85) / 100
			local b = new("TextButton", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(10, 10), Text = if mode == "crows" then "까악" else "",
				TextSize = 16, Font = Enum.Font.GothamBold, TextColor3 = PAPER,
				BackgroundColor3 = if mode == "crows" then Color3.fromRGB(30, 30, 36) elseif bad then Color3.fromRGB(120, 170, 60) else Color3.fromRGB(210, 40, 40), AutoButtonColor = false })
			round(b, 30)
			TS:Create(b, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(62, 62) }):Play()
			local alive = true
			b.Activated:Connect(function()
				if not alive or finished then return end
				alive = false
				if bad then
					mistakes += 1; breakCombo(); sfx("sfx_error", 0.35)
					TS:Create(b, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
				else
					got += 1; bumpCombo(); sfx(if mode == "crows" then "sfx_hit" else "sfx_coin", 0.4)
					pop(b.Position, if mode == "crows" then Color3.fromRGB(40, 40, 46) else Color3.fromRGB(255, 90, 70), 7)
					TS:Create(b, TweenInfo.new(0.25), { Size = UDim2.fromOffset(90, 90), BackgroundTransparency = 1, TextTransparency = 1 }):Play()
					setProgress(got / need)
					if got >= need then finish(true) end
				end
				task.delay(0.3, function() b:Destroy() end)
			end)
			task.delay(if mode == "crows" then 1.0 else 1.4, function()
				if alive then
					alive = false
					if not bad then breakCombo(); if mode == "crows" then mistakes += 1 end end
					if b.Parent then b:Destroy() end
				end
			end)
			task.delay(if mode == "crows" then 0.55 else 0.45, spawn)
		end
		task.delay(0.4, spawn)
	end
	-- 제한 시간
	task.spawn(function()
		while not finished and gui.Parent do
			local leftT = duration - (os.clock() - t0)
			timeL.Text = string.format("%.0f초", math.max(0, leftT))
			if leftT <= 0 then
				if mode == "milk" then break end
				finish(progress >= 0.8)
				break
			end
			task.wait(0.2)
		end
	end)
	table.insert(conns, gui.Destroying:Connect(function() if not finished then finished = true; for _, c in conns do c:Disconnect() end; task.defer(opts.onFinish, false, 0) end end))
	return gui
end

return M

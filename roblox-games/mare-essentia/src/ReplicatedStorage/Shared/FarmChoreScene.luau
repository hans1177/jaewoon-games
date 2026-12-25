--!nonstrict
-- [농사·목장·과수 미니게임 2026-12-24 오너 "손맛·쾌감"] 화면 연출만 — 원격 호출·수확량·보상·저장 없음.
-- 성공하면 호출자가 기존 농장 행동(FarmTend/FarmHarvest)을 그대로 제출한다. 실패·중단은 제출하지 않는다.
-- mode: shear(양털 깎기) / milk(젖 짜기 리듬) / scythe(낫 베기 콤보) / pick(익은 과일만 따기) / crows(까마귀 쫓기)
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local AssetIds = require(script.Parent.AssetIds)
local Visual = require(script.Parent.LifeCatchPresentation)
local Fx = require(script.Parent:WaitForChild("LifeSuccessFx"))
local LifeDetail = require(script.Parent:WaitForChild("LifeDetail"))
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

-- One read-only contextual model at a time, not one ViewportFrame per hit target.
-- A missing/late model never blocks the existing interaction or impersonates an actual sheep/crop.
local function chorePreview(area, key, pos, size)
	local host = new("Frame", area, { Position = pos, Size = size, BackgroundTransparency = 1, Active = false })
	local vp = new("ViewportFrame", host, { Size = UDim2.fromScale(1, .82), BackgroundTransparency = 1, Active = false,
		Ambient = Color3.fromRGB(155, 155, 145), LightColor = Color3.fromRGB(255, 239, 213), LightDirection = Vector3.new(-.5, -1, -.5) })
	local world = new("WorldModel", vp, {})
	local cam = new("Camera", vp, { FieldOfView = 42 })
	vp.CurrentCamera = cam
	local status = label(host, "등록 원본 로딩 중", 12)
	status.Position, status.Size = UDim2.fromScale(0,.82), UDim2.fromScale(1,.18)
	status.TextScaled = true
	new("UITextSizeConstraint", status, { MaxTextSize = 13, MinTextSize = 9 })
	task.spawn(function()
		for attempt = 1, 4 do
			if not host.Parent then return end
			local model, offset, extent
			if key == "Animals/sheep" and AssetIds[key] then
				model, offset, extent = Visual.clone(key, world, 2, "max")
				if model then
					local visible = false
					for _, part in model:GetDescendants() do
						if part:IsA("BasePart") and part.Transparency < .98 and ((part:IsA("MeshPart") and part.MeshId ~= "") or part:FindFirstChildWhichIsA("SpecialMesh")) then visible = true; break end
					end
					if not visible then model:Destroy(); model = nil end
				end
			elseif key == "Terrain/veg_farm_wheat" and AssetIds[key] then
				local shelf = RS:FindFirstChild("MareAssets")
				local terrain = shelf and shelf:FindFirstChild("Terrain")
				local source = terrain and terrain:FindFirstChild("veg_farm_wheat")
				if source and source:IsA("Model") and not source:FindFirstChildWhichIsA("LuaSourceContainer", true) then
					local ok = pcall(function()
						assert(#source:GetDescendants() <= 500)
						model = source:Clone()
						local visible = false
						for _, d in model:GetDescendants() do
							if d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then d:Destroy()
							elseif d:IsA("BasePart") then
								d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
								if d.Transparency < .98 and ((d:IsA("MeshPart") and d.MeshId ~= "") or d:FindFirstChildWhichIsA("SpecialMesh")) then visible = true end
							end
						end
						assert(visible)
						model:PivotTo(CFrame.new())
						local _, before = model:GetBoundingBox()
						local longest = math.max(before.X, before.Y, before.Z)
						assert(longest > .05 and longest < 10000)
						model:ScaleTo(model:GetScale() * 2 / longest)
						local box
						box, extent = model:GetBoundingBox()
						offset = model:GetPivot():PointToObjectSpace(box.Position)
						model.Parent = world
					end)
					if not ok then if model then model:Destroy() end; model = nil end
				end
			end
			if model and extent and host.Parent then
				Visual.place(model, offset, CFrame.new())
				local d = math.max(4, extent.Magnitude * 1.8)
				-- View the sheep perpendicular to its longest horizontal axis (side silhouette).
				if key == "Animals/sheep" and extent.Z > extent.X then
					cam.CFrame = CFrame.lookAt(Vector3.new(d, d*.22, -d*.25), Vector3.zero)
				else
					cam.CFrame = CFrame.lookAt(Vector3.new(d*.25, d*.30, -d), Vector3.zero)
				end
				status.Text = "등록 원본 미리보기"
				return
			end
			task.wait(.75)
		end
		if host.Parent then status.Text = "등록 모델 미표시" end
	end)
end

local function detail(parent, pos, size, color, radius, rotation)
	local d = new("Frame", parent, { Position = pos, Size = size, BackgroundColor3 = color, BorderSizePixel = 0, Rotation = rotation or 0, Active = false })
	round(d, radius)
	return d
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
			local praise = LifeDetail.rhythmPraise(combo)
			comboL.Text = combo .. " 콤보!" .. (if praise then "  " .. praise else "")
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
		if success then grade = math.max(grade, opts.minGrade or 1) end -- 생활 숙련(장인 이상) 품질 하한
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
		-- One actual registered sheep in the empty right strip, clearly separated from the wool interaction diagram.
		chorePreview(area, "Animals/sheep", UDim2.fromScale(.835,.30), UDim2.fromScale(.155,.48))
		-- Decorative legs are outside the wool hit grid and do not receive pointer input.
		for _, x in { .28, .37, .64, .73 } do
			local leg = detail(area, UDim2.fromScale(x,.77), UDim2.fromScale(.035,.16), Color3.fromRGB(126,99,83), 10)
			detail(leg, UDim2.fromScale(0,.72), UDim2.fromScale(1,.28), Color3.fromRGB(64,48,39), 5)
		end
		local body = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.62, 0.62), BackgroundColor3 = Color3.fromRGB(236, 196, 180) })
		new("UIAspectRatioConstraint", body, { AspectRatio = 1.6 }) -- 화면이 넓어도 양 몸통 비율 유지
		round(body, 80)
		new("UIStroke", body, { Color = Color3.fromRGB(185,143,125), Thickness = 2 })
		local head = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.16, 0.42), Size = UDim2.fromScale(0.13, 0.22), BackgroundColor3 = Color3.fromRGB(70, 56, 48) })
		round(head, 30)
		-- Distinct ear, muzzle and eye; the raw rectangular game target is unchanged.
		detail(head, UDim2.fromScale(.57,-.25), UDim2.fromScale(.34,.53), Color3.fromRGB(98,76,62), 25, -24)
		detail(head, UDim2.fromScale(-.03,.52), UDim2.fromScale(.48,.43), Color3.fromRGB(154,118,99), 18)
		detail(head, UDim2.fromScale(.22,.28), UDim2.fromScale(.10,.12), Color3.fromRGB(25,22,20), 10)
		detail(head, UDim2.fromScale(.25,.29), UDim2.fromScale(.035,.035), PAPER, 6)
		local tufts, left = {}, 0
		for gx = 1, 7 do for gy = 1, 5 do
			local t = new("Frame", body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((gx - 0.5) / 7, (gy - 0.5) / 5), Size = UDim2.fromScale(0.2, 0.3), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false })
			-- Art is inset in the original invisible hit frame so adjoining tufts remain individually legible.
			local fleece = detail(t, UDim2.fromScale(.18,.16), UDim2.fromScale(.69,.65),
				if (gx+gy)%2 == 0 then Color3.fromRGB(245,237,216) else Color3.fromRGB(231,220,193), 40)
			new("UIStroke", fleece, { Color = Color3.fromRGB(190,177,150), Thickness = 1.5 })
			detail(fleece, UDim2.fromScale(.19,.14), UDim2.fromScale(.63,.27), Color3.fromRGB(255,249,232), 25, -8)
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
					for _, d in t:GetDescendants() do
						if d:IsA("Frame") then TS:Create(d, TweenInfo.new(.5), {BackgroundTransparency=1}):Play()
						elseif d:IsA("UIStroke") then TS:Create(d, TweenInfo.new(.5), {Transparency=1}):Play() end
					end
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
		-- Exact registered wheat is context only; one preview instead of 36 3-D clones.
		chorePreview(area, "Terrain/veg_farm_wheat", UDim2.fromScale(.40,.01), UDim2.fromScale(.20,.26))
		local stalks, total = {}, 0
		for row = 1, 3 do for i = 1, 12 do
			local s = new("Frame", area, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale((i - 0.5) / 12, 0.32 + row * 0.2), Size = UDim2.fromOffset(14, 70), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false })
			detail(s, UDim2.fromScale(.41,.22), UDim2.fromScale(.21,.78), Color3.fromRGB(179,141,61), 3)
			for grain = 0, 2 do
				local y = .04 + grain*.16
				detail(s, UDim2.fromScale(.10,y), UDim2.fromScale(.40,.17), Color3.fromRGB(233,196,94), 5, -25)
				detail(s, UDim2.fromScale(.50,y), UDim2.fromScale(.40,.17), Color3.fromRGB(250,216,120), 5, 25)
			end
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
					for _, d in s:GetDescendants() do
						if d:IsA("Frame") then TS:Create(d, TweenInfo.new(.35), {BackgroundTransparency=1}):Play() end
					end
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

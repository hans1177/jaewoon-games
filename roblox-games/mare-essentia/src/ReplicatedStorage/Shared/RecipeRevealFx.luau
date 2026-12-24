--!nonstrict
-- [요리 개발 연출 2026-12-24 오너 "재미 + 시각적 극적 효과 · 쾌감"] 화면 연출만 — 판정·저장과 무관.
-- 1 재료 투하(포물선·퐁·물보라) → 2 솥이 끓어오름(흔들림·거품·빛) → 3 펑! 황금 김 기둥/검은 연기
-- → 4 요리 이름 쾅 + 별 하나씩 도장 → 5 레시피 카드가 요리책으로 날아감(귀한 레시피는 보랏빛 도감 등록)
-- 실패: 솥이 붉게 달아오름 → 검은 연기 폭발 → '실패' 붉은 도장 → 실패 노트 한 장.
local TS = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Fx = require(script.Parent:WaitForChild("LifeSuccessFx"))
local M = {}

local GOLD = Color3.fromRGB(255, 206, 92)
local SMOKE = Color3.fromRGB(26, 24, 22)
local RARE = Color3.fromRGB(196, 120, 255)

local function reduced()
	local ok, v = pcall(function() return GuiService.ReducedMotionEnabled end)
	return ok and v == true
end
local function new(class, parent, props)
	local x = Instance.new(class)
	for k, v in props do x[k] = v end
	x.Parent = parent
	return x
end
local function round(x, r) new("UICorner", x, { CornerRadius = UDim.new(0, r or 8) }) end
local function tween(x, t, props, style, dir)
	local tw = TS:Create(x, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function text(parent, s, size, color, bold)
	return new("TextLabel", parent, { BackgroundTransparency = 1, Text = s, TextSize = size, TextColor3 = color or Color3.new(1, 1, 1),
		Font = if bold then Enum.Font.GothamBlack else Enum.Font.GothamMedium, TextStrokeTransparency = 0.4, TextWrapped = true })
end

-- opts: { ok, name, stars, reason, ings = {이름}, rare = bool, Sfx, firstOfBase = bool }
function M.play(playerGui, opts)
	if not playerGui then return end
	local old = playerGui:FindFirstChild("RecipeReveal")
	if old then old:Destroy() end
	local calm = reduced()
	local gui = new("ScreenGui", playerGui, { Name = "RecipeReveal", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 97, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local function sfx(name, vol) if opts.Sfx then pcall(opts.Sfx.play, name, vol or 0.6) end end
	local dim = new("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0 })
	tween(dim, 0.3, { BackgroundTransparency = 0.35 })
	-- 흔들 무대(화면 흔들림은 이 프레임만 움직인다)
	local stage = new("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local function shake(power, times)
		if calm then return end
		task.spawn(function()
			for i = 1, times do
				if not stage.Parent then return end
				stage.Position = UDim2.fromOffset(math.random(-power, power), math.random(-power, power))
				task.wait(0.03)
			end
			if stage.Parent then stage.Position = UDim2.new() end
		end)
	end
	-- 솥(그림 솥: 몸통 + 테 + 불)
	local pot = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(190, 120),
		BackgroundColor3 = Color3.fromRGB(46, 40, 36), BorderSizePixel = 0 })
	round(pot, 50)
	new("UIStroke", pot, { Thickness = 4, Color = Color3.fromRGB(120, 96, 70) })
	local brew = new("Frame", pot, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.new(0.86, 0, 0, 22),
		BackgroundColor3 = Color3.fromRGB(150, 110, 60), BorderSizePixel = 0 })
	round(brew, 11)
	local fire = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.62) + UDim2.fromOffset(0, 58), Size = UDim2.fromOffset(150, 26),
		BackgroundColor3 = Color3.fromRGB(255, 120, 30), BackgroundTransparency = 0.15, BorderSizePixel = 0 })
	round(fire, 13)
	if not calm then
		task.spawn(function()
			while fire.Parent do
				tween(fire, 0.12, { Size = UDim2.fromOffset(140 + math.random(0, 30), 22 + math.random(0, 12)), BackgroundColor3 = Color3.fromRGB(255, 90 + math.random(0, 80), 20) })
				task.wait(0.12)
			end
		end)
	end
	-- 1. 재료 투하
	local ings = opts.ings or {}
	for i, nm in ings do
		local chip = new("TextLabel", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(110, 34), BackgroundColor3 = Color3.fromRGB(250, 236, 205),
			Text = nm, TextSize = 15, Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(60, 40, 20), TextWrapped = true,
			Position = UDim2.new(if i % 2 == 1 then 0.18 else 0.82, 0, 0.18 + (i % 3) * 0.06, 0) })
		round(chip, 10)
		task.delay((i - 1) * 0.28, function()
			if not chip.Parent then return end
			tween(chip, 0.16, { Position = chip.Position - UDim2.fromOffset(0, 40) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.wait(0.16)
			if not chip.Parent then return end
			tween(chip, 0.22, { Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromOffset(40, 14), Rotation = math.random(-180, 180) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.22)
			if chip.Parent then chip:Destroy() end
			sfx("sfx_splash", 0.45)
			Fx.burst(gui, 5, Color3.fromRGB(180, 210, 235), UDim2.fromScale(0.5, 0.56))
			shake(3, 3)
			brew.BackgroundColor3 = brew.BackgroundColor3:Lerp(if opts.ok then GOLD else Color3.fromRGB(90, 30, 20), 0.25)
		end)
	end
	local t0 = #ings * 0.28 + 0.45
	-- 2. 끓어오름: 거품·흔들림·빛
	task.delay(t0, function()
		if not gui.Parent then return end
		sfx("sfx_creak", 0.5)
		for k = 1, (if calm then 3 else 14) do
			task.delay(k * 0.06, function()
				if not gui.Parent then return end
				local b = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10),
					Position = UDim2.fromScale(0.5, 0.56) + UDim2.fromOffset(math.random(-70, 70), 0),
					BackgroundColor3 = if opts.ok then Color3.fromRGB(255, 236, 170) else Color3.fromRGB(120, 60, 40), BorderSizePixel = 0 })
				round(b, 5)
				tween(b, 0.5, { Position = b.Position - UDim2.fromOffset(0, math.random(30, 70)), BackgroundTransparency = 1, Size = UDim2.fromOffset(18, 18) })
				task.delay(0.55, function() b:Destroy() end)
			end)
		end
		if not calm then
			for k = 1, 8 do task.delay(k * 0.08, function() if pot.Parent then pot.Rotation = (k % 2 == 0 and 1 or -1) * k * 0.6 end end) end
			task.delay(0.7, function() if pot.Parent then pot.Rotation = 0 end end)
		end
		tween(pot, 0.7, { BackgroundColor3 = if opts.ok then Color3.fromRGB(120, 86, 40) else Color3.fromRGB(150, 40, 25) })
	end)
	-- 3. 펑!
	local t1 = t0 + 0.85
	task.delay(t1, function()
		if not gui.Parent then return end
		shake(if opts.ok then 10 else 14, 10)
		local pillar = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromOffset(120, 0),
			BackgroundColor3 = if opts.ok then GOLD else SMOKE, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
		round(pillar, 60)
		tween(pillar, 0.35, { Size = UDim2.fromOffset(if opts.ok then 160 else 260, 520) }, Enum.EasingStyle.Back)
		task.delay(0.45, function() if pillar.Parent then tween(pillar, 0.8, { BackgroundTransparency = 1, Size = UDim2.fromOffset(420, 640) }) end end)
		if opts.ok then
			sfx("sfx_card_magic", 0.7)
			Fx.edge(gui, if opts.rare then RARE else GOLD)
			Fx.burst(gui, if opts.stars == 3 then 40 else 24, if opts.rare then RARE else GOLD, UDim2.fromScale(0.5, 0.45))
		else
			sfx("sfx_naval_hull_hit", 0.7)
			Fx.edge(gui, Color3.fromRGB(160, 30, 20))
			Fx.burst(gui, 26, SMOKE, UDim2.fromScale(0.5, 0.45))
			tween(dim, 0.4, { BackgroundTransparency = 0.15 })
		end
	end)
	-- 4. 이름 쾅 + 별 도장 / 실패 도장
	local t2 = t1 + 0.7
	task.delay(t2, function()
		if not gui.Parent then return end
		if opts.ok then
			sfx("sfx_fanfare", 0.6)
			Fx.banner(gui, opts.name or "새 요리", if opts.legend then "전설의 레시피 발견! 소문이 사실이었다" elseif opts.firstOfBase then "첫 개발자 — 당신의 이름이 요리책에 남았다" else "새 레시피 개발!", if opts.rare or opts.legend then RARE else GOLD, 2.4)
			if opts.localHit then
				task.delay(0.9, function()
					if not gui.Parent then return end
					local lh = text(stage, "현지인이 반했다!  ★+1", 30, Color3.fromRGB(255, 160, 90), true)
					lh.AnchorPoint, lh.Position, lh.Size, lh.Rotation = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.74), UDim2.fromOffset(420, 50), 4
					lh.TextSize = 70
					tween(lh, 0.22, { TextSize = 30 }, Enum.EasingStyle.Back)
					sfx("sfx_coin_pouch", 0.6)
					task.delay(1.6, function() if lh.Parent then tween(lh, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 }) end end)
				end)
			end
			if opts.legend then
				Fx.burst(gui, 36, RARE, UDim2.fromScale(0.5, 0.36))
				sfx("sfx_event_discovery", 0.6)
			end
			local starRow = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(240, 70), BackgroundTransparency = 1 })
			for s = 1, 3 do
				local on = s <= (opts.stars or 1)
				local st = text(starRow, "★", 64, if on then GOLD else Color3.fromRGB(90, 80, 70), true)
				st.AnchorPoint, st.Position, st.Size = Vector2.new(0.5, 0.5), UDim2.new((s - 0.5) / 3, 0, 0.5, 0), UDim2.fromOffset(70, 70)
				st.TextTransparency = 1
				task.delay(0.35 * s, function()
					if not st.Parent then return end
					st.TextTransparency = 0
					st.TextSize = 150
					tween(st, 0.18, { TextSize = 64 }, Enum.EasingStyle.Back)
					if on then
						sfx("sfx_contract_stamp", 0.7)
						shake(5, 4)
						Fx.burst(gui, 8, GOLD, UDim2.new(0.5, ((s - 2) * 80), 0.52, 0))
					end
				end)
			end
			if (opts.stars or 1) >= 3 then
				task.delay(1.25, function()
					if not gui.Parent then return end
					local mw = text(stage, "걸 작 !", 54, Color3.fromRGB(255, 240, 200), true)
					mw.AnchorPoint, mw.Position, mw.Size, mw.Rotation = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.66), UDim2.fromOffset(320, 70), -6
					new("UIStroke", mw, { Thickness = 3, Color = Color3.fromRGB(150, 80, 10) })
					mw.TextSize = 120
					tween(mw, 0.25, { TextSize = 54 }, Enum.EasingStyle.Back)
					sfx("sfx_bell", 0.7)
				end)
			end
			-- 5. 레시피 카드가 요리책으로
			task.delay(1.9, function()
				if not gui.Parent then return end
				local card = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromOffset(200, 120),
					BackgroundColor3 = Color3.fromRGB(242, 226, 186), Rotation = -8, BorderSizePixel = 0 })
				round(card, 8)
				new("UIStroke", card, { Thickness = 3, Color = if opts.rare then RARE else Color3.fromRGB(160, 120, 60) })
				local ct = text(card, (if opts.rare then "◆ 귀한 레시피\n" else "레시피 카드\n") .. (opts.name or ""), 16, Color3.fromRGB(70, 45, 20), true)
				ct.Size = UDim2.fromScale(1, 1)
				ct.TextStrokeTransparency = 1
				sfx("sfx_card_page", 0.6)
				task.wait(0.6)
				if not card.Parent then return end
				tween(card, 0.55, { Position = UDim2.new(1, -60, 0, 60), Size = UDim2.fromOffset(40, 24), Rotation = 20 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.wait(0.55)
				if card.Parent then card:Destroy() end
				sfx("sfx_book_turn", 0.6)
				local book = text(stage, if opts.rare then "도감 등록 · 요리책 +1" else "요리책 +1", 26, if opts.rare then RARE else GOLD, true)
				book.AnchorPoint, book.Position, book.Size = Vector2.new(1, 0), UDim2.new(1, -20, 0, 80), UDim2.fromOffset(280, 40)
				book.TextXAlignment = Enum.TextXAlignment.Right
				tween(book, 1.2, { Position = UDim2.new(1, -20, 0, 50), TextTransparency = 1 })
			end)
		else
			sfx("sfx_error", 0.6)
			local stamp = text(stage, "실 패", 80, Color3.fromRGB(220, 50, 40), true)
			stamp.AnchorPoint, stamp.Position, stamp.Size, stamp.Rotation = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.34), UDim2.fromOffset(340, 110), -14
			new("UIStroke", stamp, { Thickness = 5, Color = Color3.fromRGB(110, 15, 10) })
			stamp.TextSize = 200
			tween(stamp, 0.2, { TextSize = 80 }, Enum.EasingStyle.Back)
			shake(8, 6)
			local why = text(stage, opts.reason or "", 20, Color3.fromRGB(240, 225, 205), true)
			why.AnchorPoint, why.Position, why.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.47), UDim2.new(0.8, 0, 0, 60)
			why.TextTransparency = 1
			tween(why, 0.4, { TextTransparency = 0 })
			task.delay(1.2, function()
				if not gui.Parent then return end
				local note = new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1.2, 0), Size = UDim2.fromOffset(220, 60),
					BackgroundColor3 = Color3.fromRGB(230, 214, 180), Rotation = 4, BorderSizePixel = 0 })
				round(note, 6)
				local nt = text(note, "실패 노트 +1\n같은 실수는 이제 안 한다", 15, Color3.fromRGB(80, 40, 30), true)
				nt.Size, nt.TextStrokeTransparency = UDim2.fromScale(1, 1), 1
				tween(note, 0.4, { Position = UDim2.fromScale(0.5, 0.8) }, Enum.EasingStyle.Back)
				sfx("sfx_card_page", 0.5)
			end)
		end
	end)
	-- 닫기: 눌러서 넘기거나 자동
	local skip = new("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 50 })
	local canSkip = false
	task.delay(t2 + 1.2, function() canSkip = true end)
	skip.Activated:Connect(function() if canSkip and gui.Parent then gui:Destroy() end end)
	task.delay(t2 + 4.8, function() if gui.Parent then gui:Destroy() end end)
	return gui
end

return M

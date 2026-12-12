--!nonstrict
-- 내 카드와 함대 편성: 넓은 원화 목록을 쓰고, 누른 카드의 상세만 기존 모달로 연다.
-- 규칙·저장은 CardBook/서버가 그대로 맡고, 여기서는 보여 주고 누르는 일만 한다 (ctx 로 동작을 받는다).
--   탭 = 상세 · 길게 눌러 끌기 = 추가/교체/같은 열 순서 변경 · 덱 저장 = 서버 검증 유지.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local CardTheme = require(script.Parent:WaitForChild("CardTheme"))
local CardSymbols = require(script.Parent:WaitForChild("CardSymbols"))
local Gallery = require(script.Parent:WaitForChild("CardGallery"))
local UIS = game:GetService("UserInputService")

local DeckBuilder = {}

local INK = CardTheme.cream
local GOLD = CardTheme.gold
local PANEL = CardTheme.leather
local PANEL2 = CardTheme.panel
local BINDING = CardTheme.brass
local PAPER = CardTheme.parchment
local SEPIA = CardTheme.ink
local ADD = CardTheme.confirm
local REMOVE = CardTheme.danger
local SAVE = Color3.fromRGB(32, 44, 78)
local TIER_COLOR = { Color3.fromRGB(176, 112, 62), Color3.fromRGB(196, 202, 212), Color3.fromRGB(238, 196, 84) }
local ROW_COLOR = { melee = Color3.fromRGB(190, 84, 62), ranged = Color3.fromRGB(96, 150, 84), cannon = Color3.fromRGB(84, 124, 176) }
local ROW_SHORT = { melee = "근", ranged = "사", cannon = "포" }
local FELT = CardTheme.allied
local FORMATION = { { "melee", "전열" }, { "ranged", "후열" }, { "special", "전술" } }
-- [카드 원화] 지역별 박물관 테두리는 카드 ID만 읽으며 카드 수치와 저장에는 관여하지 않는다.
local REGION_FRAME = CardTheme.regionFrames
local FILTERS = {
	{ id = "owned", text = "보유" }, { id = "all", text = "전체" }, { id = "combo", text = "대표 조합" },
	{ id = "melee", text = "전열" }, { id = "ranged", text = "후열" }, { id = "special", text = "전술" },
	{ id = "lo", text = "중립" }, { id = "hero", text = "영웅" },
	{ id = "eu", text = "유럽" }, { id = "ea", text = "동아시아" }, { id = "me", text = "중동" }, { id = "nw", text = "신대륙" },
	{ id = "af", text = "아프리카" }, { id = "sa", text = "동남아" },
	{ id = "crew", text = "동료" },
}
local PAGE = 60

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
	if o:IsA("TextButton") or o:IsA("Frame") then
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = BINDING
		edge.Transparency = 0.2
		edge.Parent = o
	end
end

local function text(parent, str, size, color, bold)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = str
	l.TextSize = if size >= 14 then math.max(13, math.floor(size * 0.90 + 0.5)) else size
	l.TextColor3 = color or INK
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function button(parent, str, color, size, fn)
	local b = Instance.new("TextButton")
	b.Text = str
	b.BackgroundColor3 = color
	b.TextColor3 = INK
	b.Font = Enum.Font.GothamBold
	b.TextSize = math.max(12, math.floor((size or 16) * 0.90 + 0.5))
	b.TextWrapped = true
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 8)
	if fn then b.Activated:Connect(fn) end
	return b
end

-- One drag owner per editor; ordinary finger movement remains native scrolling.
local function createFormationDrag(root, targets, commit, invalid)
	local held, ghost, scroller, oldScrolling
	local suppressed = setmetatable({}, { __mode = "k" })
	local outlines = {}
	local function clearOutlines()
		for widget, stroke in outlines do
			stroke:Destroy()
			outlines[widget] = nil
		end
	end
	local function visible(widget)
		local node = widget
		while node and node ~= root do
			if node:IsA("GuiObject") and not node.Visible then return false end
			node = node.Parent
		end
		return node == root
	end
	local function at(widget, v)
		if not visible(widget) then return false end
		local p, s = widget.AbsolutePosition, widget.AbsoluteSize
		if v.X < p.X or v.Y < p.Y or v.X > p.X + s.X or v.Y > p.Y + s.Y then return false end
		local clip = widget:FindFirstAncestorWhichIsA("ScrollingFrame")
		if clip then
			local cp, cs = clip.AbsolutePosition, clip.AbsoluteWindowSize
			if v.X < cp.X or v.Y < cp.Y or v.X > cp.X + cs.X or v.Y > cp.Y + cs.Y then return false end
		end
		return true
	end
	local function findAt(v, highlight)
		local picked
		for _, target in targets(held.data) do
			local widget = target.widget
			if visible(widget) then
				local inside = at(widget, v)
				if not picked and inside then picked = target end
				if highlight then
					local outline = outlines[widget]
					if not outline then
						outline = Instance.new("UIStroke")
						outline.Name = "FormationDropOutline"
						outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						outline.Parent = widget
						outlines[widget] = outline
					end
					outline.Color = if inside then Color3.fromRGB(255, 224, 142) else Color3.fromRGB(144, 211, 153)
					outline.Thickness = if inside then 3 else 2
				end
			end
		end
		return picked
	end
	local function finish(v)
		if not held then return end
		local previous = held
		local target = if ghost and v and visible(previous.widget) then findAt(v, false) else nil
		local dragged = ghost ~= nil
		if ghost then ghost:Destroy(); ghost = nil end
		clearOutlines()
		if scroller and scroller.Parent then scroller.ScrollingEnabled = oldScrolling end
		scroller, held = nil, nil
		if dragged then
			suppressed[previous.widget] = os.clock() + 0.35
			if target then commit(previous.data, target) elseif v then invalid() end
		end
	end
	local moveConn = UIS.InputChanged:Connect(function(input)
		if not held then return end
		if input ~= held.input and (held.touch or input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
		if not visible(held.widget) then finish(nil); return end
		local v = Vector2.new(input.Position.X, input.Position.Y)
		if not ghost then
			local dist = (v - held.start).Magnitude
			-- Before a touch hold has elapsed, movement belongs to the list.
			if held.touch and os.clock() - held.at < 0.28 then
				if dist > 9 then finish(nil) end
				return
			end
			if dist < 9 then return end
			scroller = held.widget:FindFirstAncestorWhichIsA("ScrollingFrame")
			if scroller then oldScrolling = scroller.ScrollingEnabled; scroller.ScrollingEnabled = false end
			ghost = Instance.new("ImageLabel")
			ghost.Name = "FormationDraggedCard"
			ghost.Active, ghost.Interactable = false, false
			ghost.AnchorPoint = Vector2.new(0.5, 0.5)
			ghost.Size = UDim2.fromOffset(78, 111)
			ghost.BackgroundColor3 = Color3.fromRGB(28, 40, 48)
			ghost.Image = held.image
			ghost.ScaleType = Enum.ScaleType.Fit
			ghost.ZIndex = 48
			ghost.Parent = root
			local border = Instance.new("UIStroke")
			border.Color = Color3.fromRGB(231, 189, 109)
			border.Thickness = 2
			border.Parent = ghost
		end
		local relative = v - root.AbsolutePosition
		ghost.Position = UDim2.fromOffset(relative.X, relative.Y)
		findAt(v, true)
	end)
	local upConn = UIS.InputEnded:Connect(function(input)
		if not held or (input ~= held.input and (held.touch or input.UserInputType ~= Enum.UserInputType.MouseButton1)) then return end
		finish(if input.UserInputState == Enum.UserInputState.Cancel then nil else Vector2.new(input.Position.X, input.Position.Y))
	end)
	local focusConn = UIS.WindowFocusReleased:Connect(function() finish(nil) end)
	root.Destroying:Connect(function()
		finish(nil)
		moveConn:Disconnect()
		upConn:Disconnect()
		focusConn:Disconnect()
	end)
	return {
		bind = function(widget, data, image)
			widget.InputBegan:Connect(function(input)
				local touch = input.UserInputType == Enum.UserInputType.Touch
				if held or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
				held = { input = input, widget = widget, data = data, image = image,
					start = Vector2.new(input.Position.X, input.Position.Y), at = os.clock(), touch = touch }
			end)
			widget.Destroying:Connect(function()
				if held and held.widget == widget then finish(nil) end
			end)
		end,
		suppresses = function(widget) return (held and held.widget == widget and ghost ~= nil) or os.clock() < (suppressed[widget] or 0) end,
	}
end

local function inFilter(ctx, id, d, f, owned)
	if f == "owned" then return owned > 0 end
	if f == "all" then return true end
	if f == "hero" then return d.hero == true end
	if f == "special" then return ctx.BC.Specials[id] ~= nil end
	if f == "melee" or f == "ranged" then return not d.special and d.row ~= nil and ctx.BC.lane(d) == f end
	if f == "combo" then
		local opening = ctx.BC.PracticeOpening[ctx.getBook().faction]
		return opening ~= nil and table.find(opening, id) ~= nil
	end
	return ctx.BC.cardRegionPrefix(id) == f
end

-- parent(창) 전체를 쓰는 화면을 만든다. 반환: { refresh = 다시 그리기 }
function DeckBuilder.build(parent, ctx)
	local CB, BC = ctx.CB, ctx.BC
	local state = { filter = "owned", page = 1 }
	local cur = { ids = {}, okDeck = false, slots = {}, saveMode = false, leaderStep = nil, power = { melee = 0, ranged = 0 }, savedPower = { melee = 0, ranged = 0 } }
	local recPop -- 추천 덱 선택 창 (아래에서 만든다)
	local root = Instance.new("Frame")
	root.Name = "DeckBuilder"
	root.BackgroundColor3 = CardTheme.leather
	root.BorderSizePixel = 0
	root.AutoLocalize = true
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = parent
	-- [배경] 오늘 만든 양피지 원화를 등록된 ID가 있을 때만 표시한다.
	local parchmentAsset = ctx.AssetIds["CardArt/ui_parchment"] or ctx.AssetIds["CardArt/battle_parchment"]
	if parchmentAsset then
		local parchment = Instance.new("ImageLabel")
		parchment.Name = "CardDeckParchment"
		parchment.Size = UDim2.fromScale(1, 1)
		parchment.BackgroundTransparency = 1
		parchment.ScaleType = Enum.ScaleType.Crop
		parchment.Image = "rbxassetid://" .. tostring(parchmentAsset)
		parchment.ImageTransparency = 0
		parchment.Parent = root
	end

	-- ── 위 상태줄 ──
	local top = Instance.new("Frame")
	top.Size = UDim2.new(1, -16, 0, 52)
	top.Position = UDim2.fromOffset(8, 6)
	top.BackgroundTransparency = 1
	top.BorderSizePixel = 0
	top.ZIndex = 2
	top.Parent = root

	local barId = ctx.AssetIds["CardArt/ui_ops_status_bar"]
	local plateId = ctx.AssetIds["CardArt/ui_ops_status_plate"]
	local function statusArt(parent, assetId, slice, layer)
		local art = Instance.new("ImageLabel")
		art.Size = UDim2.fromScale(1, 1)
		art.BackgroundTransparency = 1
		art.Image = "rbxassetid://" .. tostring(assetId)
		art.ScaleType = Enum.ScaleType.Slice
		art.SliceCenter = slice
		art.SliceScale = 0.14
		art.ZIndex = layer
		art.Parent = parent
	end

	if barId then
		statusArt(top, barId, Rect.new(84, 16, 2068, 123), 2)
	else
		top.BackgroundColor3 = SAVE
		top.BackgroundTransparency = 0.15
		corner(top, 8)
	end

	local title = text(top, "해상 작전실", 21, INK, true)
	title.Font = Enum.Font.Antique
	title.ZIndex = 4
	local plates = {}
	for index = 1, 3 do
		local plate = Instance.new("Frame")
		plate.BackgroundColor3 = PANEL2
		plate.BackgroundTransparency = if plateId then 1 else 0
		plate.BorderSizePixel = 0
		plate.ZIndex = 3
		plate.Parent = top
		if plateId then
			statusArt(plate, plateId, Rect.new(180, 26, 1908, 322), 3)
		else
			corner(plate, 6)
		end
		plates[index] = plate
	end
	local collect = text(plates[1], "", 15, INK, true)
	local provBack = Instance.new("Frame")
	provBack.Position = UDim2.fromScale(0.06, 0.17)
	provBack.Size = UDim2.fromScale(0.88, 0.66)
	provBack.BackgroundTransparency = 1
	provBack.ClipsDescendants = true
	provBack.ZIndex = 4
	provBack.Parent = plates[2]
	local provFill = Instance.new("Frame")
	provFill.Size = UDim2.fromScale(0, 1)
	provFill.BackgroundColor3 = Color3.fromRGB(110, 180, 110)
	provFill.BackgroundTransparency = 0.28
	provFill.BorderSizePixel = 0
	provFill.ZIndex = 4
	provFill.Parent = provBack
	local provText = text(plates[2], "", 15, INK, true)
	local countPill = text(plates[3], "", 15, INK, true)
	for _, label in { collect, provText, countPill } do
		label.Size = UDim2.fromScale(1, 1)
		label.ZIndex = 5
	end
	local closeBtn = button(top, "←", SAVE, 20)
	closeBtn.ZIndex = 5
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -7, 0, 4)
	closeBtn.Size = UDim2.fromOffset(44, 44)
	local function layoutHeader()
		local width = top.AbsoluteSize.X
		if width <= 0 then return end
		local compact = width < 440
		local usable = math.max(1, width - 66)
		local titleWidth = if compact then usable else math.floor(usable * 0.29)
		local statsLeft = if compact then 8 else 8 + titleWidth
		local plateWidth = math.max(1, math.floor((usable - (if compact then 0 else titleWidth) - 8) / 3))
		top.Size = UDim2.new(1, -16, 0, if compact then 64 else 52)
		title.Position = UDim2.fromOffset(8, 4)
		title.Size = UDim2.fromOffset(titleWidth, if compact then 26 else 44)
		for index, plate in plates do
			plate.Position = UDim2.fromOffset(statsLeft + (index - 1) * (plateWidth + 4), if compact then 34 else 8)
			plate.Size = UDim2.fromOffset(plateWidth, if compact then 24 else 36)
		end
		for _, label in { title, collect, provText, countPill } do
			label.TextScaled = true
			local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
			limit.MinTextSize = 9
			limit.MaxTextSize = if compact then math.min(label.TextSize, 14) else label.TextSize
			limit.Parent = label
		end
	end
	top:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutHeader)
	layoutHeader()

	-- ── 아래 행동 버튼 ──
	local bottom = Instance.new("Frame")
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.new(0, 8, 1, -6)
	bottom.Size = UDim2.new(1, -16, 0, 44)
	bottom.BackgroundTransparency = 1
	bottom.Parent = root
	local bl = Instance.new("UIListLayout")
	bl.FillDirection = Enum.FillDirection.Horizontal
	bl.Padding = UDim.new(0, 8)
	bl.HorizontalFlex = Enum.UIFlexAlignment.Fill
	bl.Parent = bottom
	local practicePanel
	local management
	local tavernBtn = button(bottom, "용병 고용 180", Color3.fromRGB(176, 136, 52), 16, function() ctx.act("CardTavern") end)
	tavernBtn.LayoutOrder = 6
	bl.SortOrder = Enum.SortOrder.LayoutOrder

	-- [연습게임 창] 실제 카드 규칙을 바꾸지 않는 터치 안내·시작 확인 UI.
	practicePanel = Instance.new("Frame")
	practicePanel.Name = "CardPracticeWindow"
	practicePanel.Size = UDim2.fromScale(1, 1)
	practicePanel.Active = true
	practicePanel.BackgroundColor3 = PAPER
	practicePanel.BorderSizePixel = 0
	practicePanel.Visible = false
	practicePanel.ZIndex = 35
	practicePanel.Parent = root
	local practiceArtId = ctx.AssetIds["CardArt/ui_parchment"]
	if practiceArtId then
		local practiceArt = Instance.new("ImageLabel")
		practiceArt.Name = "PracticeParchment"
		practiceArt.Size = UDim2.fromScale(1, 1)
		practiceArt.BackgroundTransparency = 1
		practiceArt.Image = "rbxassetid://" .. tostring(practiceArtId)
		practiceArt.ScaleType = Enum.ScaleType.Crop
		practiceArt.ImageTransparency = 0.1
		practiceArt.ZIndex = 35
		practiceArt.Parent = practicePanel
	end
	local practiceTitle = text(practicePanel, "카드배틀 연습전", 23, SEPIA, true)
	practiceTitle.Font = Enum.Font.Antique
	practiceTitle.Position = UDim2.fromScale(0.05, 0.065)
	practiceTitle.Size = UDim2.fromScale(0.9, 0.15)
	practiceTitle.ZIndex = 37
	local practiceHelp = text(practicePanel, "① 내 손패를 누르면 카드 설명을 볼 수 있어요.\n② 다시 눌러 근접·사격 줄에 카드를 놓아요.\n③ 점수와 상대 카드를 보고 '멈추기'를 선택해요.\n④ 3판 중 2판을 먼저 이기면 승리해요.", 17, SEPIA, false)
	practiceHelp.Position = UDim2.fromScale(0.07, 0.25)
	practiceHelp.Size = UDim2.fromScale(0.86, 0.48)
	practiceHelp.TextXAlignment = Enum.TextXAlignment.Left
	practiceHelp.TextYAlignment = Enum.TextYAlignment.Center
	practiceHelp.TextWrapped = true
	practiceHelp.TextScaled = true
	local helpLimit = Instance.new("UITextSizeConstraint")
	helpLimit.MaxTextSize = 25
	helpLimit.Parent = practiceHelp
	practiceHelp.ZIndex = 37
	local practiceCancel = button(practicePanel, "돌아가기", REMOVE, 16, function() practicePanel.Visible = false end)
	practiceCancel.Position = UDim2.fromScale(0.07, 0.79)
	practiceCancel.Size = UDim2.fromScale(0.37, 0.15)
	practiceCancel.ZIndex = 38
	local practiceGo = button(practicePanel, "연습전 시작", ADD, 17, function()
		practicePanel.Visible = false
		ctx.startPractice()
	end)
	practiceGo.Position = UDim2.fromScale(0.52, 0.79)
	practiceGo.Size = UDim2.fromScale(0.41, 0.15)
	practiceGo.ZIndex = 38
	-- [원화 버튼] 텍스트와 터치 동작은 기존 버튼이 맡는다.
	local function buttonArt(target, key)
		local asset = ctx.AssetIds["CardArt/" .. key]
		if not asset then return nil end
		local art = Instance.new("ImageLabel")
		art.Name = "ButtonArtwork"
		art.BackgroundTransparency = 1
		art.Size = UDim2.fromScale(1, 1)
		art.Image = "rbxassetid://" .. tostring(asset)
		art.ScaleType = Enum.ScaleType.Stretch
		art.ZIndex = math.max(1, target.ZIndex - 1)
		art.Parent = target
		target.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				art.ImageColor3 = Color3.fromRGB(208, 192, 161)
			end
		end)
		target.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				art.ImageColor3 = Color3.new(1, 1, 1)
			end
		end)
		target.BackgroundTransparency = 1
		local outline = target:FindFirstChildOfClass("UIStroke")
		if outline then outline:Destroy() end
		local rounded = target:FindFirstChildOfClass("UICorner")
		if rounded then rounded:Destroy() end
		return art
	end
	-- In Sibling Z-order the artwork child can hide the button's native text.
	local function captionAboveArt(control, art)
		if not art then return end
		local label = text(control, control.Text, control.TextSize, control.TextColor3, true)
		label.Name = "ReadableButtonCaption"
		label.Position = UDim2.fromOffset(6, 0)
		label.Size = UDim2.new(1, -12, 1, 0)
		label.Font, label.TextSize = control.Font, control.TextSize
		label.ZIndex = art.ZIndex + 2
		label.Active = false
		control.TextTransparency = 1
		control:GetPropertyChangedSignal("Text"):Connect(function() label.Text = control.Text end)
		control:GetPropertyChangedSignal("TextColor3"):Connect(function() label.TextColor3 = control.TextColor3 end)
	end
	-- 안내 하단은 장식보다 문구가 먼저 보이게 한다.
	practiceGo.TextColor3 = Color3.fromRGB(255, 246, 227)
	practiceCancel.TextColor3 = Color3.fromRGB(255, 246, 227)

	-- ── 가운데: 왼쪽 컬렉션 / 오른쪽 덱 ──
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(8, 60)
	body.Size = UDim2.new(1, -16, 1, -60 - 56)
	body.Parent = root
	local screen = root:FindFirstAncestorOfClass("ScreenGui")
	local function layoutBodyBounds()
		-- Compare both inset rectangles in the same coordinate space. Keep the full-width
		-- strip directly below Roblox controls without adding the device inset twice.
		local safeTop = 0
		if screen then
			local core = GuiService:GetInsetArea(Enum.ScreenInsets.CoreUISafeInsets)
			local current = GuiService:GetInsetArea(screen.ScreenInsets)
			safeTop = math.max(0, core.Min.Y - current.Min.Y)
		end
		top.Position = UDim2.fromOffset(8, safeTop + 2)
		local contentTop = safeTop + top.Size.Y.Offset + 6
		body.Position = UDim2.fromOffset(8, contentTop)
		body.Size = UDim2.new(1, -16, 1, -contentTop - (if bottom.Visible then 56 else 8))
	end
	bottom:GetPropertyChangedSignal("Visible"):Connect(layoutBodyBounds)
	top:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutBodyBounds)
	root:GetPropertyChangedSignal("AbsolutePosition"):Connect(layoutBodyBounds)
	local insetConnection = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layoutBodyBounds)
	root.Destroying:Connect(function() insetConnection:Disconnect() end)
	layoutBodyBounds()

	local left = Instance.new("Frame")
	left.BackgroundColor3 = PANEL
	left.BorderSizePixel = 0
	left.Size = UDim2.fromScale(0.6, 1)
	left.Parent = body
	corner(left, 10)
	local right = Instance.new("Frame")
	right.BackgroundColor3 = PANEL
	right.BorderSizePixel = 0
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.fromScale(1, 0)
	right.Size = UDim2.new(0.4, -8, 1, 0)
	right.Parent = body
	corner(right, 10)

	-- [작전실] 현재 덱을 보고 출항하거나 목적에 맞는 화면으로 이동한다.
	local selectedTab = ctx.initialTab or "hub"
	local addingToFormation = false
	local formationLane = "melee"
	local replaceId, replaceSeat
	local openPicker
	local pickerLane = nil
	local layoutPicker
	local hub = Instance.new("Frame")
	hub.Name = "OperationsRoom"
	hub.BackgroundTransparency = 1
	hub.Size = UDim2.fromScale(1, 1)
	hub.Parent = body

	local coverCard = Instance.new("TextButton")
	coverCard.Text = ""
	coverCard.AutoButtonColor = false
	coverCard.Active = false
	coverCard.Activated:Connect(function()
		if coverCard.Active and cur.leaderStep then cur.leaderStep(1) end
	end)
	coverCard.Name = "OperationsLeaderCard"
	coverCard.AnchorPoint = Vector2.new(0.5, 0)
	coverCard.Position = UDim2.fromScale(0.5, 0.02)
	coverCard.Size = UDim2.fromScale(0.38, 0.58)
	coverCard.BackgroundColor3 = PANEL
	coverCard.BorderSizePixel = 0
	coverCard.Parent = hub
	corner(coverCard, 8)
	local coverRatio = Instance.new("UIAspectRatioConstraint")
	coverRatio.AspectRatio = 0.7
	coverRatio.AspectType = Enum.AspectType.FitWithinMaxSize
	coverRatio.Parent = coverCard
	local deckCover = Instance.new("ImageLabel")
	deckCover.Name = "ActiveDeckCover"
	deckCover.Position = UDim2.fromScale(0.05, 0.04)
	deckCover.Size = UDim2.fromScale(0.90, 0.78)
	deckCover.BackgroundTransparency = 1
	deckCover.ScaleType = Enum.ScaleType.Fit
	deckCover.ZIndex = 3
	deckCover.Parent = coverCard
	local leaderFrameId = ctx.AssetIds["CardArt/ui_ops_leader_frame"]
	if leaderFrameId then
		local frameArt = Instance.new("ImageLabel")
		frameArt.Size = UDim2.fromScale(1, 1)
		frameArt.BackgroundTransparency = 1
		frameArt.Image = "rbxassetid://" .. tostring(leaderFrameId)
		frameArt.ZIndex = 2
		frameArt.Parent = coverCard
		deckCover.Position = UDim2.fromScale(0.06, 0.04)
		deckCover.Size = UDim2.fromScale(0.88, 0.75)
		coverCard.BackgroundTransparency = 1
		coverCard:FindFirstChildOfClass("UIStroke"):Destroy()
	end
	local coverName = text(coverCard, "", 17, GOLD, true)
	coverName.Position = UDim2.fromScale(0.06, 0.79)
	coverName.Size = UDim2.fromScale(0.88, 0.19)
	coverName.Font = Enum.Font.Antique
	coverName.TextScaled = true
	coverName.ZIndex = 4
	local coverNameLimit = Instance.new("UITextSizeConstraint")
	coverNameLimit.MaxTextSize = 18
	coverNameLimit.Parent = coverName

	local deckSummary = text(hub, "", 15, INK, true)
	deckSummary.BackgroundColor3 = SAVE
	deckSummary.BackgroundTransparency = 0
	corner(deckSummary, 6)
	-- [작전실 정리] 가운데 칸(지도자·덱 요약·출항)은 양옆 버튼(0.025~0.275, 0.725~0.975)과 겹치지 않게 0.30~0.70 안에 둔다.
	deckSummary.Position = UDim2.fromScale(0.34, 0.63)
	deckSummary.Size = UDim2.fromScale(0.32, 0.09)
	local chartId = ctx.AssetIds["CardArt/ui_ops_chart"]
	local albumId = ctx.AssetIds["CardArt/ui_card_vault_album"]
	local tableId = ctx.AssetIds["CardArt/ui_fleet_table"]
	local chart = Instance.new("ImageLabel")
	chart.Name = "OperationsChart"
	chart.Size = UDim2.fromScale(1, 1)
	chart.BackgroundTransparency = 1
	chart.ScaleType = Enum.ScaleType.Crop
	chart.Image = if chartId then "rbxassetid://" .. tostring(chartId) else ""
	chart.Parent = root
	if chartId or tableId or albumId then
		top.ZIndex, body.ZIndex = 2, 2
	end
	local battle = Instance.new("Frame")
	battle.Name = "Departure"
	battle.BackgroundTransparency = 1
	battle.Size = UDim2.fromScale(1, 1)
	battle.Parent = body
	local mode = "practice"
	local modeCards = {}
	local deckLabel = ""
	local modeHint = text(battle, "", 14, INK, true)
	modeHint.Position = UDim2.fromScale(0.08, 0.77)
	modeHint.Size = UDim2.new(0.84, 0, 0.10, 0)
	local departureSummary = text(battle, "", 15, INK, true)
	departureSummary.Position = UDim2.fromScale(0.05, 0.88)
	departureSummary.Size = UDim2.new(0.59, 0, 0.12, 0)
	departureSummary.BackgroundColor3 = PANEL
	departureSummary.BackgroundTransparency = 0.12
	local start = button(battle, "시작", SAVE, 19, function()
		if mode == "practice" then
			practicePanel.Visible = true
		elseif cur.okDeck and not cur.dirty then
			ctx.startDuel()
		end
	end)
	start.AnchorPoint = Vector2.new(0, 1)
	start.Position = UDim2.fromScale(0.68, 1)
	start.Size = UDim2.new(0.27, 0, 0, 44)
	local startArt = buttonArt(start, "ui_button_ink")
	local startCaption
	if startArt then
		start.TextTransparency = 1
		startCaption = text(start, "", 18, Color3.fromRGB(255, 246, 227), true)
		startCaption.Name = "DepartureStartCaption"
		startCaption.Size = UDim2.fromScale(1, 1)
		startCaption.ZIndex = start.ZIndex + 2
	else
		start.TextColor3 = Color3.fromRGB(255, 246, 227)
	end

	local function updateDeparture()
		local book = ctx.getBook()
		local blocked = mode == "duel" and (not cur.okDeck or cur.dirty)
		start.Text = if mode == "practice" then "연습전 시작" else "대결 시작"
		if startCaption then startCaption.Text = start.Text end
		for key, card in modeCards do
			local selected = key == mode
			card.stroke.Color = if selected then GOLD else BINDING
			card.stroke.Thickness = if selected then 3 else 1
			card.art.ImageColor3 = if selected then Color3.new(1, 1, 1) else Color3.fromRGB(182, 182, 182)
			card.button.Position = UDim2.fromScale(card.x, if selected then 0.02 else 0.055)
		end
		modeHint.Text = if mode == "practice" then (if book.practiceDone then "연습전 보상 받음" else "규칙 배우기")
			elseif cur.dirty then "덱을 저장한 뒤 대결할 수 있어요"
			elseif not cur.okDeck then "덱 편성을 확인해 주세요"
			else string.format("대결 보상 %d회", book.duelLeft or 0)
		departureSummary.Text = if mode == "practice" then string.format("연습용 덱 · %d장", #(book.practiceIds or {}))
			else "사용할 덱  |  " .. deckLabel
		start.Active = not blocked
		start.Interactable = not blocked
		start.AutoButtonColor = not blocked
		if startArt then startArt.ImageTransparency = if blocked then 0.55 else 0 end
	end
	for index, option in { { "practice", "연습전", "ui_departure_practice" }, { "duel", "대결", "ui_departure_duel" } } do
		local key = option[1]
		local control = button(battle, "", PAPER, 16, function()
			mode = key
			updateDeparture()
		end)
		control.AnchorPoint = Vector2.new(0.5, 0)
		control.Size = UDim2.fromScale(0.36, 0.70)
		control.Rotation = 0
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 7 / 10 -- [카드 모드] 세로 카드
		aspect.AspectType = Enum.AspectType.FitWithinMaxSize
		aspect.Parent = control
		local art = Instance.new("ImageLabel")
		art.BackgroundTransparency = 1
		art.Size = UDim2.new(1, 0, 1, -28)
		art.ScaleType = Enum.ScaleType.Fit
		local asset = ctx.AssetIds["CardArt/" .. option[3]]
		art.Image = if asset then "rbxassetid://" .. tostring(asset) else ""
		art.Parent = control
		local label = text(control, option[2], 17, SEPIA, true)
		label.Position = UDim2.new(0, 0, 1, -28)
		label.Size = UDim2.new(1, 0, 0, 28)
		local stroke = control:FindFirstChildOfClass("UIStroke")
		modeCards[key] = { button = control, stroke = stroke, art = art, x = if index == 1 then 0.30 else 0.70 }
	end

	local function layoutBody()
		hub.Visible = selectedTab == "hub"
		local vault = selectedTab == "collection" and not addingToFormation
		local surface = if vault then albumId elseif selectedTab == "deck" or selectedTab == "battle" then tableId
			elseif hub.Visible or addingToFormation then chartId else nil
		chart.ScaleType = if vault then Enum.ScaleType.Stretch else Enum.ScaleType.Crop
		chart.Visible = surface ~= nil
		chart.Image = if surface then "rbxassetid://" .. tostring(surface) else ""
		left.Visible = selectedTab == "collection"
		right.Visible = selectedTab == "deck"
		if management then management.Visible = false end
		right.BackgroundColor3 = FELT
		right.BackgroundTransparency = if tableId then 1 else 0
		battle.Visible = selectedTab == "battle"
		if battle.Visible then updateDeparture() end
		bottom.Visible = selectedTab == "deck"
		title.Text = if hub.Visible then "해상 작전실" elseif left.Visible then "내 카드"
			elseif right.Visible then "함대 편성" else "출항 준비"
		if addingToFormation then title.Text = ({ melee = "전열", ranged = "후열", special = "전술" })[pickerLane]
			.. (if replaceId then " 카드 교체" else " 카드 추가") end
		if layoutPicker then layoutPicker() end
		closeBtn.Text = "←"
		if recPop then recPop.Visible = false end
	end
	closeBtn.Activated:Connect(function()
		if management and management.Visible then management.Visible = false; return end
		if selectedTab == "hub" then
			ctx.onClose()
		else
			selectedTab = if addingToFormation then "deck" else "hub"
			addingToFormation = false
			replaceId = nil
			practicePanel.Visible = false
			layoutBody()
		end
	end)
	for _, action in {
		{ "함대 편성", "deck", 0.025, 0.45, 0.25, "ui_ops_formation", 420 / 311 },
		{ "내 카드", "collection", 0.725, 0.45, 0.25, "ui_ops_vault", 420 / 311 },
		{ "출항", "battle", 0.32, 0.96, 0.36, "ui_ops_depart", 550 / 202 },
	} do
		local control = button(hub, action[1], SAVE, if action[2] == "battle" then 21 else 16, function()
			selectedTab = action[2]
			Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
			layoutBody()
		end)
		control.Size = UDim2.new(action[5], 0, 0, 44)
		local art = buttonArt(control, action[6])
		if art then
			local isDeparture = action[2] == "battle"
			control.AnchorPoint = Vector2.new(if isDeparture then 0.5 else 0, if isDeparture then 1 else 0)
			control.Position = UDim2.fromScale(if isDeparture then 0.5 else action[3], action[4])
			control.Size = UDim2.fromScale(action[5], if isDeparture then 0.22 else 0.40)
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = action[7]
			aspect.AspectType = Enum.AspectType.FitWithinMaxSize
			aspect.Parent = control
			local label = text(control, action[1], if isDeparture then 23 else 16, INK, true)
			label.Name = "ActionLabel"
			label.Font = Enum.Font.Antique
			label.ZIndex = art.ZIndex + 1
			label.Position = if isDeparture then UDim2.fromScale(0.23, 0.13) else UDim2.fromScale(0.06, 0.74)
			label.Size = if isDeparture then UDim2.fromScale(0.61, 0.70) else UDim2.fromScale(0.88, 0.21)
			control.TextTransparency = 1
		else
			control.Position = UDim2.fromScale(action[3], if action[2] == "battle" then 0.79 else 0.39)
			buttonArt(control, "ui_button_ink")
		end
	end
	left.Size = UDim2.fromScale(1, 1)
	right.Size = left.Size
	layoutBody()


	-- 왼쪽: 필터 칩 + 격자
	local chips = Instance.new("ScrollingFrame")
	chips.BackgroundTransparency = 1
	chips.BorderSizePixel = 0
	chips.Position = UDim2.fromOffset(6, 6)
	chips.Size = UDim2.new(1, -12, 0, 48)
	chips.ScrollingDirection = Enum.ScrollingDirection.X
	chips.AutomaticCanvasSize = Enum.AutomaticSize.X
	chips.CanvasSize = UDim2.new()
	chips.ScrollBarThickness = 0
	chips.Parent = left
	local cl = Instance.new("UIListLayout")
	cl.FillDirection = Enum.FillDirection.Horizontal
	cl.Padding = UDim.new(0, 6)
	cl.Parent = chips
	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "CollectionVerticalScroll"
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.Position = UDim2.fromOffset(6, 50)
	gridScroll.Size = UDim2.new(1, -12, 1, -56)
	gridScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	gridScroll.ScrollBarThickness = 5
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new()
	gridScroll.Parent = left
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(100, 143)
	gl.CellPadding = UDim2.fromOffset(8, 12)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.Parent = gridScroll
	local function layoutCardGrid()
		local width = math.max(1, gridScroll.AbsoluteSize.X - gridScroll.ScrollBarThickness)
		local columns = CardTheme.collectionColumns(width, true)
		local availableHeight = gridScroll.AbsoluteSize.Y
		local rowFit = if availableHeight > 110 then (availableHeight - 8) * CardTheme.cardRatio else 236
		local cell = math.max(1, math.floor(math.min(236, rowFit, (width - (columns - 1) * 8) / columns)))
		gl.FillDirectionMaxCells = columns
		gl.CellSize = UDim2.fromOffset(cell, math.floor(cell / CardTheme.cardRatio))
	end
	gridScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutCardGrid)
	layoutCardGrid()

	local extra = Instance.new("ScrollingFrame") -- 동료 카드 칸 (필터 '동료')
	extra.BackgroundTransparency = 1
	extra.BorderSizePixel = 0
	extra.Position = gridScroll.Position
	extra.Size = gridScroll.Size
	extra.ScrollingDirection = Enum.ScrollingDirection.Y
	extra.ScrollBarThickness = 5
	extra.AutomaticCanvasSize = Enum.AutomaticSize.Y
	extra.CanvasSize = UDim2.new()
	extra.Visible = false
	extra.Parent = left

	-- [지도자 카드] 일반 카드와 동일한 100×138 도판·이름 띠. 별도 얼굴 아이콘은 사용하지 않는다.
	local leaderBox = Instance.new("Frame")
	leaderBox.Position = UDim2.fromOffset(6, 6)
	leaderBox.Size = UDim2.new(1, -12, 0, 150)
	leaderBox.BackgroundColor3 = CardTheme.panel
	leaderBox.BorderSizePixel = 0
	leaderBox.Parent = right
	corner(leaderBox, 8)
	local leaderCard = button(leaderBox, "", Color3.fromRGB(58, 44, 32), 14, nil)
	leaderCard.Name = "FullBodyLeaderCard"
	leaderCard.Size = UDim2.fromOffset(100, 143)
	leaderCard.Position = UDim2.fromOffset(6, 6)
	local leaderImage = Instance.new("ImageLabel")
	leaderImage.Name = "LeaderPainting"
	leaderImage.Position = UDim2.fromOffset(4, 4)
	leaderImage.Size = UDim2.new(1, -8, 0.7, -4)
	leaderImage.BackgroundColor3 = Color3.fromRGB(88, 67, 46)
	leaderImage.BorderSizePixel = 0
	leaderImage.ScaleType = Enum.ScaleType.Fit -- 전신 절단 방지
	leaderImage.Parent = leaderCard
	corner(leaderImage, 6)
	local formationLeaderFrame = ctx.AssetIds["CardArt/ui_ops_leader_frame"]
	if formationLeaderFrame then
		local art = Instance.new("ImageLabel")
		art.Size = UDim2.fromScale(1, 1)
		art.BackgroundTransparency = 1
		art.Image = "rbxassetid://" .. tostring(formationLeaderFrame)
		art.ZIndex = 2
		art.Parent = leaderCard
		leaderImage.BackgroundTransparency = 1
	end
	local leaderCardName = text(leaderCard, "", 13, INK, true)
	leaderCardName.ZIndex = 3
	leaderCardName.Position = UDim2.new(0, 3, 0.72, 0)
	leaderCardName.Size = UDim2.new(1, -6, 0.28, 0)
	leaderCardName.TextScaled = true
	leaderCardName.Font = Enum.Font.Antique
	local leaderCardNameLimit = Instance.new("UITextSizeConstraint")
	leaderCardNameLimit.MaxTextSize = 15
	leaderCardNameLimit.MinTextSize = 9
	leaderCardNameLimit.Parent = leaderCardName
	local leaderName = text(leaderBox, "", 16, GOLD, true)
	leaderName.Position = UDim2.fromOffset(114, 7)
	leaderName.Size = UDim2.new(1, -120, 0, 30)
	leaderName.TextXAlignment = Enum.TextXAlignment.Left
	leaderName.Font = Enum.Font.Antique
	local leaderText = text(leaderBox, "", 12, INK, false)
	leaderText.Position = UDim2.fromOffset(114, 40)
	leaderText.Size = UDim2.new(1, -120, 0, 62)
	leaderText.TextXAlignment = Enum.TextXAlignment.Left
	leaderText.TextYAlignment = Enum.TextYAlignment.Top
	local prevLeader = button(leaderBox, "◀", Color3.fromRGB(90, 72, 52), 16, function() if cur.leaderStep then cur.leaderStep(-1) end end)
	prevLeader.Position = UDim2.fromOffset(114, 108)
	prevLeader.Size = UDim2.fromOffset(36, 34)
	local nextLeader = button(leaderBox, "▶", Color3.fromRGB(90, 72, 52), 16, function() if cur.leaderStep then cur.leaderStep(1) end end)
	nextLeader.AnchorPoint = Vector2.new(1, 0)
	nextLeader.Position = UDim2.new(1, -6, 0, 108)
	nextLeader.Size = UDim2.fromOffset(36, 34)
	for _, nav in { prevLeader, nextLeader } do
		local art = buttonArt(nav, "ui_formation_round")
		if art then
			local arrow = text(art, nav.Text, 17, INK, true)
			arrow.Size = UDim2.fromScale(1, 1)
			arrow.ZIndex = art.ZIndex + 1
			nav.TextTransparency = 1
		end
	end

	-- [전신 확대] 작은 모바일 화면에서도 기존 카드 비율과 원화 전체를 확인한다.
	local leaderPreview = Instance.new("TextButton")
	leaderPreview.Name = "LeaderCardDetail"
	leaderPreview.Size = UDim2.fromScale(1, 1)
	leaderPreview.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	leaderPreview.BackgroundTransparency = 0.3
	leaderPreview.Text = ""
	leaderPreview.AutoButtonColor = false
	leaderPreview.Visible = false
	leaderPreview.ZIndex = 40
	leaderPreview.Parent = root
	leaderPreview.Activated:Connect(function() leaderPreview.Visible = false end)
	local leaderFull = Instance.new("TextButton")
	leaderFull.Name = "EnlargedLeaderCard"
	leaderFull.AnchorPoint = Vector2.new(0.5, 0.5)
	leaderFull.Position = UDim2.fromScale(0.5, 0.5)
	leaderFull.BackgroundColor3 = CardTheme.leather
	leaderFull.BorderSizePixel = 0
	leaderFull.Text = ""
	leaderFull.ZIndex = 41
	leaderFull.Parent = leaderPreview
	corner(leaderFull, 8)
	local leaderFullImage = Instance.new("ImageLabel")
	leaderFullImage.Position = UDim2.fromScale(0.03, 0.03)
	leaderFullImage.Size = UDim2.fromScale(0.94, 0.68)
	leaderFullImage.BackgroundTransparency = 1
	leaderFullImage.ScaleType = Enum.ScaleType.Fit
	leaderFullImage.ZIndex = 42
	leaderFullImage.Parent = leaderFull
	local leaderFullName = text(leaderFull, "", 20, GOLD, true)
	leaderFullName.Position = UDim2.fromScale(0.04, 0.72)
	leaderFullName.Size = UDim2.fromScale(0.92, 0.09)
	leaderFullName.Font = Enum.Font.Antique
	leaderFullName.TextScaled = true
	leaderFullName.ZIndex = 42
	local leaderFullText = text(leaderFull, "", 14, INK, false)
	leaderFullText.Position = UDim2.fromScale(0.05, 0.82)
	leaderFullText.Size = UDim2.fromScale(0.90, 0.16)
	leaderFullText.TextScaled = true
	leaderFullText.ZIndex = 42
	local leaderFullQuote = text(leaderFull, "", 13, Color3.fromRGB(204, 174, 127), false)
	leaderFullQuote.Name = "LeaderFocusSpokenLine"
	leaderFullQuote.RichText = true
	leaderFullQuote.Position = UDim2.fromScale(0.05, 0.91)
	leaderFullQuote.Size = UDim2.fromScale(0.90, 0.08)
	leaderFullQuote.TextScaled = true
	leaderFullQuote.ZIndex = 42
	leaderFullQuote.Visible = false
	local quoteLimit = Instance.new("UITextSizeConstraint")
	quoteLimit.MinTextSize, quoteLimit.MaxTextSize = 10, 14
	quoteLimit.Parent = leaderFullQuote
	for _, spec in { { "◀", -1 }, { "▶", 1 } } do
		local step = button(leaderFull, spec[1], SAVE, 18, function()
			if cur.leaderStep then cur.leaderStep(spec[2]) end
		end)
		step.AnchorPoint = Vector2.new(if spec[2] < 0 then 0 else 1, 1)
		step.Position = UDim2.new(if spec[2] < 0 then 0 else 1, if spec[2] < 0 then 4 else -4, 0.72, -6)
		step.Size = UDim2.fromOffset(44, 44)
		step.ZIndex = 44
	end
	local leaderClose = button(leaderFull, "×", REMOVE, 20, function() leaderPreview.Visible = false end)
	leaderClose.AnchorPoint = Vector2.new(1, 0)
	leaderClose.Position = UDim2.new(1, -5, 0, 5)
	leaderClose.Size = UDim2.fromOffset(34, 34)
	leaderClose.ZIndex = 43
	local function layoutLeaderPreview()
		local size = root.AbsoluteSize
		local height = math.floor(math.max(156, math.min(size.Y * 0.81, size.X * 0.78 / 0.69, 480)))
		leaderFull.Size = UDim2.fromOffset(math.floor(height * 0.69), height)
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutLeaderPreview)
	layoutLeaderPreview()
	leaderCard.Activated:Connect(function()
		Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
		leaderPreview.Visible = true
	end)

	local balance = Instance.new("Frame") -- 전열·후열·전술·중립 요약
	balance.Position = UDim2.fromOffset(6, 56)
	balance.Size = UDim2.new(1, -12, 0, 20)
	balance.BackgroundTransparency = 1
	balance.Parent = right
	local balLayout = Instance.new("UIListLayout")
	balLayout.FillDirection = Enum.FillDirection.Horizontal
	balLayout.Padding = UDim.new(0, 6)
	balLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	balLayout.Parent = balance
	local balLabels = {}
	local rebuildDeckList
	for index, group in FORMATION do
		local row = group[1]
		local l = button(balance, group[2], ROW_COLOR[row] or PANEL2, 14, function()
			formationLane = row
			replaceId = nil
			if layoutPicker then layoutPicker() end
			if rebuildDeckList then rebuildDeckList() end
		end)
		l.LayoutOrder = index
		l.BackgroundTransparency = 0
		l.TextTransparency = 1
		l.Size = UDim2.new(0, 42, 1, 0)
		-- 원화 등록 여부와 관계없이 동일한 글자 영역을 사용한다.
		local label = text(l, group[2], 14, INK, true)
		label.Name = "FormationTabLabel"
		label.Position = UDim2.fromOffset(4, 0)
		label.Size = UDim2.new(1, -8, 1, 0)
		label.TextScaled = true
		label.ZIndex = l.ZIndex + 2
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 13
		limit.Parent = label
		balLabels[row] = l
	end

	local comboButton = button(right, "", PANEL2, 13)
	comboButton.Size = UDim2.new(1, -12, 0, 23)
	comboButton.TextXAlignment = Enum.TextXAlignment.Left
	local comboInset = Instance.new("UIPadding")
	comboInset.PaddingLeft = UDim.new(0, 6)
	comboInset.Parent = comboButton

	local formationPanelId = ctx.AssetIds["CardArt/ui_formation_panel"]

	local deckScroll = Instance.new("Frame")
	deckScroll.BackgroundTransparency = 1
	deckScroll.BorderSizePixel = 0
	deckScroll.Position = UDim2.fromOffset(6, 182)
	deckScroll.Size = UDim2.new(1, -12, 1, -182 - 64)
	deckScroll.Parent = right

	local tools = Instance.new("Frame")
	tools.AnchorPoint = Vector2.new(0, 1)
	tools.Position = UDim2.new(0, 6, 1, -6)
	tools.Size = UDim2.new(1, -12, 0, 18)
	tools.BackgroundTransparency = 1
	tools.Parent = right
	local statusLine = text(tools, "", 14, Color3.fromRGB(150, 225, 150), true)
	statusLine.Size = UDim2.new(1, 0, 0, 18)
	statusLine.TextTruncate = Enum.TextTruncate.AtEnd
	statusLine.TextWrapped = false
	statusLine.TextXAlignment = Enum.TextXAlignment.Left
	statusLine.TextYAlignment = Enum.TextYAlignment.Top
	local saveBtn = button(bottom, "덱 저장", SAVE, 15, function()
		if cur.okDeck then
			Sfx.play("sfx_ui_confirm", 0.5, 1, "sfx_click")
			ctx.act("CardSetDeck", { ids = cur.ids })
		else
			Sfx.play("sfx_error", 0.4, 1)
		end
	end)
	local autoBtn = button(bottom, "기본덱", Color3.fromRGB(60, 96, 140), 15, function()
		selectedTab = "deck"
		layoutBody()
		ctx.onReplace(CB.autoDeck(ctx.getBook()))
	end)
	local recBtn = button(bottom, "추천 덱", Color3.fromRGB(110, 90, 60), 15, function()
		management.Visible = false
		recPop.Visible = not recPop.Visible
	end)
	local addLaneBtn = button(bottom, "＋ 전열 카드 추가", ADD, 15, function()
		if openPicker then openPicker(formationLane) end
	end)
	addLaneBtn.Name = "FormationAddCard"
	addLaneBtn.LayoutOrder = 1
	saveBtn.LayoutOrder = 2
	local manageBtn = button(bottom, "덱 관리", PANEL2, 15, function()
		if recPop then recPop.Visible = false end
		management.Visible = not management.Visible
	end)
	manageBtn.LayoutOrder = 3
	for _, b in { saveBtn, addLaneBtn, manageBtn } do b.Size = UDim2.new(0, 0, 1, 0) end
	local saveArt = buttonArt(saveBtn, if ctx.AssetIds["CardArt/ui_button_gold"] then "ui_button_gold" else "ui_button_ink")
	buttonArt(manageBtn, "ui_button_ink")
	local function layoutFooter()
		local compact = bottom.AbsoluteSize.X < 490
		bl.Padding = UDim.new(0, if compact then 4 else 8)
		for _, b in { saveBtn, addLaneBtn, manageBtn } do b.TextSize = if compact then 12 else 15 end
	end
	bottom:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutFooter)
	layoutFooter()

	-- 슬롯·추천·지도자 등은 요구할 때만 여는 관리 창에 둔다.
	management = Instance.new("Frame")
	management.Name = "FormationManageDeck"
	management.Active = true
	management.AnchorPoint = Vector2.new(0.5, 1)
	management.Position = UDim2.new(0.5, 0, 1, -55)
	management.Size = UDim2.new(1, -20, 0, 160)
	management.BackgroundColor3 = CardTheme.leather
	management.BorderSizePixel = 0
	management.Visible = false
	management.ZIndex = 30
	management.Parent = root
	corner(management, 10)
	local manageSize = Instance.new("UISizeConstraint")
	manageSize.MaxSize = Vector2.new(720, 160)
	manageSize.Parent = management
	local manageHeading = text(management, "저장한 편성", 15, GOLD, true)
	manageHeading.Position = UDim2.fromOffset(12, 8)
	manageHeading.Size = UDim2.new(1, -66, 0, 34)
	manageHeading.TextXAlignment = Enum.TextXAlignment.Left
	manageHeading.ZIndex = 31
	local closeManagement = button(management, "X", PANEL2, 17, function() management.Visible = false end)
	closeManagement.AnchorPoint = Vector2.new(1, 0)
	closeManagement.Position = UDim2.new(1, -7, 0, 5)
	closeManagement.Size = UDim2.fromOffset(44, 40)
	closeManagement.ZIndex = 33
	local row2 = Instance.new("Frame")
	row2.BackgroundTransparency = 1
	row2.Position = UDim2.fromOffset(8, 48)
	row2.Size = UDim2.new(1, -16, 0, 44)
	row2.ZIndex = 31
	row2.Parent = management
	local r2 = Instance.new("UIListLayout")
	r2.FillDirection = Enum.FillDirection.Horizontal
	r2.Padding = UDim.new(0, 5)
	r2.HorizontalFlex = Enum.UIFlexAlignment.Fill
	r2.Parent = row2
	local slotBtns = {}
	for slot = 1, CB.SLOTS do
		local b = button(row2, "", Color3.fromRGB(70, 66, 84), 14, nil)
		b.Size = UDim2.new(0, 0, 1, 0)
		b.ZIndex = 32
		slotBtns[slot] = b
	end
	local slotSaveBtn = button(row2, "칸에 저장", Color3.fromRGB(52, 100, 70), 14, nil)
	slotSaveBtn.Size = UDim2.new(0, 0, 1, 0)
	slotSaveBtn.ZIndex = 32
	local manageActions = Instance.new("ScrollingFrame")
	manageActions.ScrollingDirection = Enum.ScrollingDirection.X
	manageActions.AutomaticCanvasSize = Enum.AutomaticSize.X
	manageActions.ScrollBarThickness = 3
	manageActions.CanvasSize = UDim2.new()
	manageActions.BackgroundTransparency = 1
	manageActions.BorderSizePixel = 0
	manageActions.Position = UDim2.fromOffset(8, 105)
	manageActions.Size = UDim2.new(1, -16, 0, 48)
	manageActions.ZIndex = 31
	manageActions.Parent = management
	local manageFlow = Instance.new("UIListLayout")
	manageFlow.FillDirection = Enum.FillDirection.Horizontal
	manageFlow.Padding = UDim.new(0, 5)
	manageFlow.SortOrder = Enum.SortOrder.LayoutOrder
	manageFlow.Parent = manageActions
	local leaderShortcut = button(manageActions, "지도자", PANEL2, 14, function()
		management.Visible = false
		leaderPreview.Visible = true
	end)
	for i, b in { autoBtn, recBtn, tavernBtn, comboButton, leaderShortcut } do
		b.Parent = manageActions
		b.Size = UDim2.fromOffset(if b == comboButton then 166 else 102, 44)
		b.LayoutOrder = i
		b.ZIndex = 32
	end
	-- 추천 덱 선택 (눌렀을 때만 뜨는 작은 창)
	recPop = Instance.new("Frame")
	recPop.AnchorPoint = Vector2.new(0.5, 1)
	recPop.Position = UDim2.new(0.5, 0, 1, -54)
	recPop.Size = UDim2.new(1, -16, 0, 44)
	local recSize = Instance.new("UISizeConstraint")
	recSize.MaxSize = Vector2.new(480, 44)
	recSize.Parent = recPop
	recPop.BackgroundColor3 = CardTheme.inset
	recPop.BorderSizePixel = 0
	recPop.Visible = false
	recPop.ZIndex = 30
	recPop.Parent = root
	corner(recPop, 8)
	local rpl = Instance.new("UIListLayout")
	rpl.FillDirection = Enum.FillDirection.Horizontal
	rpl.Padding = UDim.new(0, 6)
	rpl.HorizontalFlex = Enum.UIFlexAlignment.Fill
	rpl.VerticalAlignment = Enum.VerticalAlignment.Center
	rpl.Parent = recPop
	for _, r in { { "rush", "돌격(근접)", Color3.fromRGB(176, 62, 52) }, { "gun", "포격(사격·포)", Color3.fromRGB(60, 96, 140) }, { "balance", "운영(균형)", Color3.fromRGB(70, 130, 84) } } do
		local b = button(recPop, r[2], r[3], 14, function()
			recPop.Visible = false
			local ids = CB.recommend(ctx.getBook(), r[1])
			if ids then
				selectedTab = "deck"
				layoutBody()
				ctx.onReplace(ids)
			end
		end)
		b.Size = UDim2.new(0, 60, 0, 34)
		b.ZIndex = 31
	end

	local refresh
	for slot = 1, CB.SLOTS do
		slotBtns[slot].Activated:Connect(function()
			if cur.saveMode then
				if cur.okDeck then
					Sfx.play("sfx_ui_confirm", 0.5, 1, "sfx_click")
					cur.saveMode = false
					management.Visible = false
					ctx.act("CardSlotSave", { slot = slot, ids = cur.ids, name = string.format("덱 %d", slot) })
				else
					Sfx.play("sfx_error", 0.4, 1)
				end
			elseif cur.slots[slot] then
				Sfx.play("sfx_card_deal", 0.5, 1, "sfx_book_turn")
				management.Visible = false
				ctx.act("CardSlotUse", { slot = slot })
			else
				cur.saveMode = true
				refresh(true)
			end
		end)
	end
	slotSaveBtn.Activated:Connect(function()
		cur.saveMode = not cur.saveMode
		refresh(true)
	end)
	local chipBtns = {}
	local rebuildGrid, rebuildDropSlots
	local vaultQuery, pickerQuery = "", ""
	local search = Instance.new("TextBox")
	search.Name = "CollectionSearch"
	search.Position = UDim2.fromOffset(6, 58)
	search.Size = UDim2.new(1, -12, 0, 44)
	search.BackgroundColor3 = CardTheme.inset
	search.TextColor3 = INK
	search.PlaceholderColor3 = Color3.fromRGB(183, 173, 152)
	search.PlaceholderText = "카드 이름 검색"
	search.Text = ""
	search.Font = Enum.Font.Gotham
	search.TextSize = 15
	search.ClearTextOnFocus = false
	search.Parent = left
	corner(search, 6)
	-- [보관함] 기존 반응형 상단 상태판은 그대로 두고 검색줄에 덱 이동 버튼을 배치한다.
	local vaultDeckButton = button(left, "내 덱", CardTheme.panel, 13, function()
		selectedTab = "deck"
		addingToFormation = false
		replaceId = nil
		Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
		layoutBody()
	end)
	vaultDeckButton.Name = "CollectionDeckShortcut"
	vaultDeckButton.Visible = false
	vaultDeckButton.ZIndex = 3
	captionAboveArt(vaultDeckButton, buttonArt(vaultDeckButton, "ui_frame_collection_tab"))
	search.ZIndex = 3
	-- Keep the native input and placeholder above decorative panel art.
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if selectedTab ~= "collection" or not rebuildGrid then return end
		if addingToFormation then pickerQuery = search.Text else vaultQuery = search.Text end
		state.page = 1
		rebuildGrid()
		gridScroll.CanvasPosition = Vector2.zero
	end)

	local order = table.clone(ctx.getBook().ids or {})
	local savedOrderKey = table.concat(order, "|")
	local function wantIds()
		local saved = ctx.getBook().ids or {}
		local savedKey = table.concat(saved, "|")
		if savedKey ~= savedOrderKey then order, savedOrderKey = table.clone(saved), savedKey end
		local remaining = table.clone(ctx.getWant())
		local ids, append = {}, {}
		for _, id in order do
			local copies = remaining[id] or 0
			if copies > 0 then
				table.insert(ids, id)
				remaining[id] = copies - 1
			end
		end
		for id, copies in remaining do if copies > 0 then table.insert(append, id) end end
		table.sort(append) -- 새 카드만 순서의 뒤에 붙인다. 기존 저장 순서는 보존한다.
		for _, id in append do
			for _ = 1, remaining[id] do table.insert(ids, id) end
		end
		order = ids
		return table.clone(ids)
	end

	local function laneOf(id)
		if not id then return nil end
		local card = CB.def(id)
		if not card then return nil end
		return if BC.Specials[id] then "special" else BC.lane(card)
	end

	local function canPick(id)
		local d = CB.def(id)
		local owned, used = ctx.getBook().owned[id] or 0, ctx.getWant()[id] or 0
		return d and id ~= replaceId and not d.archiveOnly and owned > used
			and used < (d.maxCopies or CB.MAX_COPIES) and laneOf(id) == pickerLane
	end

	local function candidate(id, seat)
		if not canPick(id) then return nil end
		local ids = wantIds()
		if seat then
			if not ids[seat] or ids[seat] == id or laneOf(ids[seat]) ~= pickerLane then return nil end
			ids[seat] = id
		else
			table.insert(ids, id)
		end
		local book = ctx.getBook()
		if #ids >= CB.MIN_DECK then
			if not CB.validateDeck(book, ids) then return nil end
		else
			-- Build-up drafts may be below minimum, but all other existing limits still apply.
			local own = CB.continentOf((BC.Factions[book.faction or ""] and BC.Factions[book.faction].roster[1]) or "")
			local hero, special, lost = 0, 0, 0
			for _, existing in ids do
				local continent = CB.continentOf(existing)
				if continent and continent ~= "lost" and own and continent ~= own then return nil end
				if continent == "lost" then lost += 1 end
				if CB.isHero(existing) then hero += 1 end
				if CB.isSpecial(existing) then special += 1 end
			end
			if hero > CB.MAX_HEROES or special > CB.MAX_SPECIALS or lost > CB.LOST_MAX
				or CB.deckCost(ids) > CB.provisionLimit(book.faction, book.leader) then return nil end
		end
		return ids
	end

	local pickerStatus = text(left, "", 12, GOLD, true)
	pickerStatus.Name = "FormationDragHint"
	pickerStatus.Position = UDim2.fromOffset(8, 52)
	pickerStatus.Size = UDim2.new(1, -16, 0, 16)
	pickerStatus.TextXAlignment = Enum.TextXAlignment.Left
	pickerStatus.TextWrapped = false
	pickerStatus.TextTruncate = Enum.TextTruncate.AtEnd
	local slotTray = Instance.new("Frame")
	slotTray.Name = "FormationDropTray"
	slotTray.BackgroundColor3 = CardTheme.inset
	slotTray.BorderSizePixel = 0
	slotTray.Position = UDim2.fromOffset(6, 70)
	slotTray.Size = UDim2.new(1, -12, 0, 50)
	slotTray.Parent = left
	corner(slotTray, 6)
	local slotScroll = Instance.new("ScrollingFrame")
	slotScroll.Name = "FormationOccupiedTargets"
	slotScroll.BackgroundTransparency = 1
	slotScroll.BorderSizePixel = 0
	slotScroll.Position = UDim2.fromOffset(4, 2)
	slotScroll.Size = UDim2.new(1, -97, 1, -3)
	slotScroll.ScrollingDirection = Enum.ScrollingDirection.X
	slotScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	slotScroll.CanvasSize = UDim2.new()
	slotScroll.ScrollBarThickness = 3
	slotScroll.Parent = slotTray
	local slotLayout = Instance.new("UIListLayout")
	slotLayout.FillDirection = Enum.FillDirection.Horizontal
	slotLayout.Padding = UDim.new(0, 5)
	slotLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotLayout.Parent = slotScroll
	local freeSlot = button(slotTray, "＋ 빈칸", ADD, 14, nil)
	freeSlot.Name = "FormationEmptyTarget"
	freeSlot.AnchorPoint = Vector2.new(1, 0)
	freeSlot.Position = UDim2.new(1, -3, 0, 3)
	freeSlot.Size = UDim2.fromOffset(87, 44)
	local pickerTargets, laneTargets = {}, {}
	local targetVersion, bridgeData, bridgeVersion, legalTargets = 0, nil, -1, {}
	local function hint(clear)
		if not addingToFormation then return end
		pickerStatus.Text = if clear then "길게 눌러 끌기 · 빈칸 추가 / 기존 카드 교체" else "유효하지 않은 슬롯 · 기존 편성 유지"
	end
	hint(true)

	local function pickCard(id, seat)
		local ids = candidate(id, seat)
		if not ids then Sfx.play("sfx_error", 0.4, 1); hint(false); return end
		order = ids
		if seat then
			selectedTab, addingToFormation, replaceId, replaceSeat = "deck", false, nil, nil
			layoutBody()
		end
		Sfx.play("sfx_card_place", 0.5, 1.1, "sfx_click")
		ctx.onReplace(ids)
		hint(true)
	end

	rebuildDropSlots = function()
		if not addingToFormation then return end
		targetVersion += 1
		table.clear(pickerTargets)
		for _, child in slotScroll:GetChildren() do
			if child:IsA("GuiButton") then child:Destroy() end
		end
		if not replaceId then table.insert(pickerTargets, { widget = freeSlot }) end
		freeSlot.Visible = not replaceId
		for seat, id in wantIds() do
			if laneOf(id) == pickerLane and (not replaceSeat or replaceSeat == seat) then
				local d = CB.def(id)
				local target = button(slotScroll, d.name, PANEL2, 12, nil)
				target.Size = UDim2.fromOffset(108, 44)
				target.LayoutOrder = seat
				target.Name = "FormationSwapTarget"
				local artId = ctx.AssetIds[ctx.artKey(d)]
				if artId then
					local art = Instance.new("ImageLabel")
					art.BackgroundTransparency = 1
					art.Position = UDim2.fromOffset(2, 1)
					art.Size = UDim2.fromOffset(28, 41)
					art.Image = "rbxassetid://" .. tostring(artId)
					art.ScaleType = Enum.ScaleType.Fit
					art.Parent = target
					target.Text = ""
					local caption = text(target, d.name, 12, INK, true)
					caption.Position = UDim2.fromOffset(30, 2)
					caption.Size = UDim2.new(1, -33, 1, -4)
					caption.TextTruncate = Enum.TextTruncate.AtEnd
				end
				table.insert(pickerTargets, { widget = target, seat = seat })
			end
		end
	end

	local editorDrag = createFormationDrag(root, function(data)
		if data.pool and addingToFormation then
			if bridgeData ~= data or bridgeVersion ~= targetVersion then
				bridgeData, bridgeVersion = data, targetVersion
				table.clear(legalTargets)
				for _, drop in pickerTargets do
					if candidate(data.id, drop.seat) then table.insert(legalTargets, drop) end
				end
			end
			return legalTargets
		elseif not data.pool and selectedTab == "deck" then
			local legal = {}
			for _, drop in laneTargets do
				if data.seat ~= drop.seat then table.insert(legal, drop) end
			end
			return legal
		end
		return {}
	end, function(data, target)
		if data.pool then pickCard(data.id, target.seat); return end
		local ids = wantIds()
		if ids[data.seat] ~= data.id or laneOf(ids[target.seat]) ~= laneOf(data.id) then return end
		local indexes, cards, from, to = {}, {}, nil, nil
		for i, id in ids do
			if laneOf(id) == laneOf(data.id) then
				table.insert(indexes, i)
				table.insert(cards, id)
				if i == data.seat then from = #indexes elseif i == target.seat then to = #indexes end
			end
		end
		if from and to then
			table.insert(cards, to, table.remove(cards, from))
			for i, global in indexes do ids[global] = cards[i] end
			order = ids
			Sfx.play("sfx_card_place", 0.5, 1.1, "sfx_click")
			refresh(true)
		end
	end, function()
		if addingToFormation then hint(false)
		else statusLine.Text = "같은 열만 이동 가능 · 기존 순서 유지" end
		Sfx.play("sfx_error", 0.4, 1)
	end)

	layoutPicker = function()
		local viewport = body.AbsoluteSize
		local formation = selectedTab == "deck"
		local vault = selectedTab == "collection" and not addingToFormation
		local showAlbum = vault and albumId ~= nil
		left.BackgroundColor3 = CardTheme.leather
		left.BackgroundTransparency = if showAlbum then 0.18 else 0
		local edge = left:FindFirstChildOfClass("UIStroke")
		if edge then edge.Enabled = not showAlbum end
		search.Visible = selectedTab == "collection" and state.filter ~= "crew"
		if search.Visible then
			local query = if addingToFormation then pickerQuery else vaultQuery
			if search.Text ~= query then search.Text = query end
		end
		vaultDeckButton.Visible = vault and search.Visible
		local wideFilters = viewport.X >= 550 and search.Visible
		local filterHeight = 42
		local shortcutW = if vaultDeckButton.Visible then 80 else 0
		local searchW = math.clamp(math.floor(viewport.X * 0.24), 152, 224)
		local inputY = if wideFilters then 5 else 51
		local filterGutter = if wideFilters then searchW + shortcutW + 10 else 0
		chips.Size = UDim2.new(1, -12 - filterGutter, 0, filterHeight)
		search.Position = if wideFilters then UDim2.new(1, -searchW - shortcutW - 7, 0, inputY) else UDim2.fromOffset(6, inputY)
		search.Size = if wideFilters then UDim2.fromOffset(searchW, 44) else UDim2.new(1, -12 - shortcutW, 0, 44)
		vaultDeckButton.Position = UDim2.new(1, -80, 0, inputY)
		vaultDeckButton.Size = UDim2.fromOffset(74, 44)
		local controlsEnd = if not search.Visible or wideFilters then 54 else 101
		pickerStatus.Visible, slotTray.Visible = addingToFormation, addingToFormation
		pickerStatus.Position = UDim2.fromOffset(8, controlsEnd)
		slotTray.Position = UDim2.fromOffset(6, controlsEnd + 19)
		local gridTop = controlsEnd + (if addingToFormation then 74 else 0)
		gridScroll.Position = UDim2.fromOffset(6, gridTop)
		gridScroll.Size = UDim2.new(1, -12, 1, -gridTop - 5)
		extra.Position, extra.Size = gridScroll.Position, gridScroll.Size

		-- 함대의 카드 구역은 1행 탐색만 오버레이하지 않고, 전열·후열·전술은 고정된다.
		local inlineLeader = viewport.X >= 550
		local leaderWidth = if inlineLeader then math.clamp(math.floor(viewport.X * 0.27), 155, 262) else 0
		leaderBox.Visible = formation and inlineLeader
		leaderBox.Position = UDim2.new(1, -leaderWidth - 6, 0, 3)
		leaderBox.Size = UDim2.fromOffset(leaderWidth, 46)
		leaderCard.Position = UDim2.fromOffset(4, 3)
		leaderCard.Size = UDim2.fromOffset(31, 40)
		leaderCardName.Visible = false
		leaderName.Visible = true
		leaderName.Position = UDim2.fromOffset(42, 3)
		leaderName.Size = UDim2.new(1, -137, 0, 20)
		leaderName.TextTruncate = Enum.TextTruncate.AtEnd
		leaderText.Position = UDim2.fromOffset(42, 23)
		leaderText.Size = UDim2.new(1, -137, 0, 18)
		leaderText.TextTruncate = Enum.TextTruncate.AtEnd
		prevLeader.Position = UDim2.new(1, -96, 0, 1)
		nextLeader.Position = UDim2.new(1, -3, 0, 1)
		prevLeader.Size, nextLeader.Size = UDim2.fromOffset(44, 44), UDim2.fromOffset(44, 44)
		balance.Position = UDim2.fromOffset(6, 4)
		balance.Size = UDim2.new(1, -12 - (if inlineLeader then leaderWidth + 7 else 0), 0, 44)
		deckScroll.Position = UDim2.fromOffset(6, 54)
		deckScroll.Size = UDim2.new(1, -12, 1, -80)
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPicker)
	layoutPicker()

	local function makeTile(id, order)
		local book, want = ctx.getBook(), ctx.getWant()
		local d = CB.def(id)
		local owned = book.owned[id] or 0
		local tier = book.tier[id] or 1
		local tile = Instance.new("TextButton")
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.LayoutOrder = order
		tile.BackgroundColor3 = CardTheme.inset
		tile.BorderSizePixel = 0
		tile.Parent = gridScroll
		corner(tile, 8)
		local st = Instance.new("UIStroke")
		st.Color = if owned > 0 then TIER_COLOR[tier] else Color3.fromRGB(80, 74, 70)
		st.Thickness = if owned > 0 and tier == 3 then 3 else 2
		st.Parent = tile
		local img = Instance.new("ImageLabel")
		img.Position = UDim2.fromOffset(4, 4)
		img.Size = UDim2.new(1, -8, 0.81, -4)
		img.BackgroundColor3 = Color3.fromRGB(88, 67, 46)
		img.ScaleType = if CardTheme.useApertureCrop(id) then Enum.ScaleType.Crop else Enum.ScaleType.Fit
		local key = ctx.artKey(d)
		local original = ctx.AssetIds[key]
		local fallback = ctx.AssetIds["CardArt/ui_card_back_decks"] or ctx.AssetIds["CardArt/battle_card_back"]
		img.Image = if original or fallback then "rbxassetid://" .. tostring(original or fallback) else ""
		if not original then
			local pending = text(img, if owned > 0 then "원화 준비 중" else "미획득", 13, INK, true)
			pending.Size = UDim2.fromScale(1, 1)
			pending.ZIndex = 4
		end
		img.ImageColor3 = if owned > 0 then Color3.new(1, 1, 1) else Color3.fromRGB(55, 55, 65)
		img.Parent = tile
		corner(img, 6)
		-- [6대륙 카드 테두리] 보유 카드 원화 위에 투명 프레임만 얹는다.
		local tierRim = CardTheme.applyTierFrame(tile, ctx.AssetIds, if owned > 0 then tier else nil, 2)
		local regionPrefix = ctx.BC.cardRegionPrefix(id)
		local collectionFrameKey = regionPrefix and CardTheme.collectionFrames[regionPrefix]
		local frameId = (collectionFrameKey and ctx.AssetIds[collectionFrameKey])
			or (regionPrefix and REGION_FRAME[regionPrefix] and ctx.AssetIds[REGION_FRAME[regionPrefix]]) or ctx.AssetIds["CardArt/ui_frame_card"]
		if frameId then
			local borderArt = Instance.new("ImageLabel")
			borderArt.Name = "RegionCardFrame"
			local inset = if tierRim then 0.018 else 0
			borderArt.Position = UDim2.fromScale(inset, inset)
			borderArt.Size = UDim2.fromScale(1 - inset * 2, 1 - inset * 2)
			borderArt.BackgroundTransparency = 1
			borderArt.Image = "rbxassetid://" .. tostring(frameId)
			borderArt.ScaleType = Enum.ScaleType.Stretch
			borderArt.ZIndex = 3
			borderArt.Parent = tile
		end
		local nm = text(tile, if owned > 0 then d.name else "???", 16, Color3.fromRGB(255, 237, 188), true)
		nm.Position = UDim2.new(0, 7, 0.77, 0)
		nm.Size = UDim2.new(1, -14, 0.115, 0)
		nm.BackgroundColor3 = CardTheme.inset
		nm.BackgroundTransparency = 0.32
		nm.TextStrokeTransparency = 0.35
		nm.ZIndex = 5
		nm.TextScaled = true
		local lim = Instance.new("UITextSizeConstraint")
		lim.MaxTextSize = 18
		lim.MinTextSize = 12
		lim.Parent = nm
		local ability = BC.cardAbilitySymbol(d)
		if owned > 0 and ability then
			local abilityMark = text(tile, ability, 13, Color3.fromRGB(255, 239, 204), true)
			abilityMark.AnchorPoint = Vector2.new(0.5, 1)
			abilityMark.Position = UDim2.new(0.5, 0, 1, -6)
			abilityMark.Size = UDim2.new(0.28, 0, 0.105, 0)
			abilityMark.BackgroundColor3 = Color3.fromRGB(32, 24, 18)
			abilityMark.BackgroundTransparency = 0.15
			abilityMark.ZIndex = 5
			corner(abilityMark, 5)
			buttonArt(abilityMark, "ui_frame_ability")
			CardSymbols.apply(abilityMark, ability)
		end
		if owned > 0 then
			local preview = BC.playerDeck(nil, BC.seeded(1), book.faction, { ids = { id }, tier = book.tier, leader = book.leader })
			local card = preview[1]
			local knowledge = if card and not card.hero and not card.special then ((book.bonus or {})[card.row] or 0) else 0
			local badge = text(tile, tostring(if BC.Specials[id] then "★" else (card and card.power or 0) + knowledge), 17, Color3.fromRGB(255, 232, 170), true)
			badge.Name = "CardPowerBadge"
			badge.Position = UDim2.fromOffset(5, 5)
			badge.Size = UDim2.fromOffset(27, 27)
			badge.TextScaled = true
			badge.ZIndex = 6
			badge.BackgroundColor3 = CardTheme.inset
			local badgeFrame = ctx.AssetIds["CardArt/ui_frame_row_score"]
			if badgeFrame then
				local rim = Instance.new("ImageLabel")
				rim.Name = "PowerBadgeArtwork"
				rim.Position, rim.Size = badge.Position, badge.Size
				rim.BackgroundTransparency = 1
				rim.Image = "rbxassetid://" .. tostring(badgeFrame)
				rim.ScaleType = Enum.ScaleType.Fit
				rim.ZIndex = 5
				rim.Parent = tile
			else
				badge.BackgroundTransparency = 0
				corner(badge, 14)
				local rim = Instance.new("UIStroke")
				rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				rim.Color = CardTheme.brass
				rim.Parent = badge
			end
			if d.row and ROW_SHORT[d.row] then
				local rowTag = text(tile, ROW_SHORT[d.row], 13, Color3.new(1, 1, 1), true)
				rowTag.AnchorPoint = Vector2.new(0, 1)
				rowTag.Position = UDim2.new(0, 6, 1, -6)
				rowTag.Size = UDim2.fromOffset(18, 18)
				rowTag.ZIndex = 5
				rowTag.BackgroundTransparency = 0
				rowTag.BackgroundColor3 = ROW_COLOR[d.row]
				corner(rowTag, 11)
			end
			local own = text(tile, "×" .. owned, 13, Color3.fromRGB(250, 240, 215), true)
			own.AnchorPoint = Vector2.new(1, 1)
			own.Position = UDim2.new(1, -6, 1, -6)
			own.Size = UDim2.fromOffset(24, 18)
			own.ZIndex = 5
			own.BackgroundTransparency = 0.15
			own.BackgroundColor3 = Color3.fromRGB(32, 24, 18)
			corner(own, 6)
			local deckCopies = want[id] or 0
			if deckCopies > 0 then
				local deckCount = text(tile, "편성 " .. deckCopies, 12, CardTheme.cream, true)
				deckCount.AnchorPoint = Vector2.new(1, 0)
				deckCount.Position = UDim2.new(1, -5, 0, 5)
				deckCount.Size = UDim2.fromOffset(52, 20)
				deckCount.BackgroundTransparency = 0.42
				deckCount.TextStrokeTransparency = 0.42
				deckCount.BackgroundColor3 = CardTheme.allied
				deckCount.ZIndex = 5
				corner(deckCount, 5)
			end
			if tier == 3 then
				local shine = Instance.new("UIGradient")
				shine.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
				shine.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1),
					NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
				})
				shine.Rotation = 25
				shine.Offset = Vector2.new(-1, 0)
				shine.Parent = img
				TweenService:Create(shine, TweenInfo.new(2.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1, false, 1.2), { Offset = Vector2.new(1, 0) }):Play()
			end
		end
		if addingToFormation and canPick(id) then editorDrag.bind(tile, { pool = true, id = id }, img.Image) end
		if addingToFormation and canPick(id) and not replaceId then
			local add = button(tile, "+", ADD, 20, function() pickCard(id) end)
			add.Name = "QuickAdd"
			add.AnchorPoint = Vector2.new(1, 1)
			add.Position = UDim2.new(1, -4, 0.75, -4)
			add.Size = UDim2.fromOffset(44, 44)
			add.ZIndex = 7
		end
		tile.Activated:Connect(function()
			if editorDrag.suppresses(tile) then return end
			Sfx.play("sfx_ui_select", 0.5, 1, "sfx_click")
			if addingToFormation and canPick(id) then
				local seat = replaceSeat
				local route = { enabled = candidate(id, seat) ~= nil, run = function() pickCard(id, seat) end }
				if seat then
					Gallery.showDetail(ctx.galleryCtx, id, false, { add = { enabled = false }, extra = {
						{ label = "이 카드로 교체", color = ADD, enabled = route.enabled, run = route.run },
					} })
				else
					Gallery.showDetail(ctx.galleryCtx, id, false, { add = route })
				end
			else
				Gallery.showDetail(ctx.galleryCtx, id)
			end
		end)
		return tile
	end

	rebuildGrid = function()
		local lastY = gridScroll.CanvasPosition.Y
		if addingToFormation then rebuildDropSlots() end
		for _, ch in gridScroll:GetChildren() do
			if not ch:IsA("UIGridLayout") then ch:Destroy() end
		end
		local isCrew = state.filter == "crew"
		gridScroll.Visible = not isCrew
		extra.Visible = isCrew
		if isCrew then
			for _, ch in extra:GetChildren() do ch:Destroy() end
			ctx.buildExtra(extra)
			return
		end
		local book = ctx.getBook()
		local query = if search.Visible then string.lower((search.Text:match("^%s*(.-)%s*$") or "")) else ""
		local shown, n = 0, 0
		for _, id in ctx.catalog do
			local d = CB.def(id)
			local owned = book.owned[id] or 0
			local matches = query == "" or (d and
				(string.find(string.lower(d.name), query, 1, true) or string.find(string.lower(d.nameEn or ""), query, 1, true)))
			if d and matches and inFilter(ctx, id, d, state.filter, owned) and (not addingToFormation or canPick(id)) then
				n += 1
				if n <= state.page * PAGE then
					shown += 1
					makeTile(id, shown)
				end
			end
		end
		if n > state.page * PAGE then
			local more = button(gridScroll, string.format("더 보기 (%d장)", n - state.page * PAGE), Color3.fromRGB(60, 80, 100), 15, function()
				state.page += 1
				rebuildGrid()
			end)
			more.LayoutOrder = 100000
		elseif n == 0 then
			local e = text(gridScroll, if query ~= "" then "검색 결과 없음" elseif addingToFormation then "편성 가능 카드 없음" else "분류에 해당하는 카드 없음", 15, INK, false)
			e.Size = UDim2.fromOffset(240, 30)
		end
		gridScroll.CanvasPosition = Vector2.new(0, lastY)
	end

	local function paintChips()
		for fid, b in chipBtns do
			b.BackgroundColor3 = if fid == state.filter then PAPER else PANEL2
			local art = b:FindFirstChild("ButtonArtwork")
			b.TextColor3 = if not art and fid == state.filter then Color3.fromRGB(40, 28, 18) else INK
			if art then art.ImageColor3 = if fid == state.filter then Color3.new(1, 1, 1) else Color3.fromRGB(160, 166, 169) end
		end
	end
	for i, f in FILTERS do
		local b = button(chips, f.text, Color3.fromRGB(70, 60, 66), 15, function()
			Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
			if addingToFormation and f.id ~= pickerLane and f.id ~= "lo" and f.id ~= "owned" then return end
			state.filter, state.page = f.id, 1
			layoutPicker()
			paintChips()
			rebuildGrid()
			gridScroll.CanvasPosition = Vector2.zero
		end)
		b.Size = UDim2.new(0, 16 * utf8.len(f.text) + 28, 1, -4)
		b.LayoutOrder = i
		b.ZIndex = 3
		captionAboveArt(b, buttonArt(b, "ui_frame_collection_filter"))
		chipBtns[f.id] = b
	end

	comboButton.Activated:Connect(function()
		selectedTab = "collection"
		addingToFormation = false
		state.filter, state.page = "combo", 1
		layoutBody()
		paintChips()
		rebuildGrid()
	end)

	openPicker = function(lane, sourceCard, sourceSeat)
		selectedTab, addingToFormation, pickerLane, replaceId, replaceSeat = "collection", true, lane, sourceCard, sourceSeat
		hint(true)
		pickerQuery = ""
		state.filter, state.page = lane, 1
		layoutBody()
		paintChips()
		rebuildGrid()
		gridScroll.CanvasPosition = Vector2.zero
	end

	-- 함대의 선택한 열만 가로로 넘긴다. 카드 원화 클릭은 공통 상세를 연다.
	local laneScrollX = {}
	local lastLaneTab
	rebuildDeckList = function()
		table.clear(laneTargets)
		local previous = deckScroll:FindFirstChild("FormationLane")
		local oldStrip = previous and previous:FindFirstChild("FormationCardStrip")
		if oldStrip and lastLaneTab then laneScrollX[lastLaneTab] = oldStrip.CanvasPosition.X end
		if previous then previous:Destroy() end
		local lane = formationLane
		lastLaneTab = lane
		local oldX = laneScrollX[lane] or 0
		local name = ""
		for _, group in FORMATION do
			local active = group[1] == lane
			local tab = balLabels[group[1]]
			tab.BackgroundColor3 = if active then (ROW_COLOR[group[1]] or BINDING) else PANEL2
			local art = tab:FindFirstChild("FormationTabArt")
			local tabId = ctx.AssetIds[if active then "CardArt/ui_frame_tab_on" else "CardArt/ui_frame_tab_off"]
			if tabId then
				if not art then
					art = Instance.new("ImageLabel")
					art.Name = "FormationTabArt"
					art.BackgroundTransparency = 1
					art.Size = UDim2.fromScale(1, 1)
					art.ZIndex = tab.ZIndex + 1
					art.Parent = tab
				end
				art.Image = "rbxassetid://" .. tostring(tabId)
				art.Visible = true
			elseif art then
				art.Visible = false
			end
			local power, savedPower = cur.power[group[1]], cur.savedPower[group[1]]
			local label = tab:FindFirstChild("FormationTabLabel")
			label.Size = UDim2.new(1, -8, 1, if power ~= nil then -9 else 0)
			label.Text = tab.Text
			if power ~= nil then
				local maximum = math.max(1, cur.power.melee, cur.power.ranged, cur.savedPower.melee, cur.savedPower.ranged)
				for i, value in { savedPower, power } do
					local trackName = if i == 1 then "SavedDeckPower" else "EditedDeckPower"
					local track = tab:FindFirstChild(trackName)
					if not track then
						track = Instance.new("Frame")
						track.Name = trackName
						track.Position = UDim2.new(0, 6, 1, -12 + (i - 1) * 5)
						track.Size = UDim2.new(1, -12, 0, 4)
						track.BackgroundColor3 = Color3.fromRGB(65, 59, 52)
						track.BorderSizePixel = 0
						track.ZIndex = tab.ZIndex + 2
						track.Parent = tab
						local fill = Instance.new("Frame")
						fill.Name = "Fill"
						fill.BorderSizePixel = 0
						fill.ZIndex = track.ZIndex + 1
						fill.Parent = track
					end
					track.Fill.Size = UDim2.fromScale(math.clamp(value / maximum, 0, 1), 1)
					track.Fill.BackgroundColor3 = if i == 1 then BINDING else (if power < savedPower then REMOVE else ADD)
				end
			end
			if active then name = group[2] end
		end
		addLaneBtn.Text = "＋ " .. name .. " 카드 추가"
		local list = {}
		for seat, id in wantIds() do
			if laneOf(id) == lane then
				table.insert(list, { id = id, card = CB.def(id), seat = seat })
			end
		end

		local panel = Instance.new("Frame")
		panel.Name = "FormationLane"
		panel:SetAttribute("Lane", lane)
		panel.BackgroundTransparency = 1
		panel.Size = UDim2.fromScale(1, 1)
		panel.Parent = deckScroll
		-- The existing artwork borders only the card viewport, not the selector or add action.
		local frame = Instance.new("ImageLabel")
		frame.Name = "FormationPanel"
		frame.BackgroundTransparency = 1
		frame.ZIndex = 1
		frame.Image = if formationPanelId then "rbxassetid://" .. tostring(formationPanelId) else ""
		frame.Parent = panel
		local strip = Instance.new("ScrollingFrame")
		strip.Name = "FormationCardStrip"
		strip.ZIndex = 2
		strip.BackgroundTransparency = 1
		strip.BorderSizePixel = 0
		strip.ScrollingDirection = Enum.ScrollingDirection.X
		strip.Position = UDim2.fromOffset(2, 0)
		strip.Size = UDim2.new(1, -4, 1, -58)
		strip.ScrollBarThickness = 5
		strip.Parent = panel
		local trackId = ctx.AssetIds["CardArt/ui_formation_scroll_track"]
		local thumbId = ctx.AssetIds["CardArt/ui_formation_scroll_thumb"]
		local track = Instance.new("ImageLabel")
		track.BackgroundTransparency = 1
		track.Size = UDim2.new(1, -8, 0, 8)
		track.Position = UDim2.new(0, 7, 1, -7)
		track.Image = if trackId then "rbxassetid://" .. tostring(trackId) else ""
		track.Visible = false
		track.Parent = panel
		local thumb = Instance.new("ImageLabel")
		thumb.BackgroundTransparency = 1
		thumb.Image = if thumbId then "rbxassetid://" .. tostring(thumbId) else ""
		thumb.ZIndex = 2
		thumb.Parent = track
		if trackId and thumbId then strip.ScrollBarThickness = 0 end
		local function updateScroll()
			local content, visible = strip.AbsoluteCanvasSize.X, strip.AbsoluteWindowSize.X
			local travel = content - visible
			track.Visible = trackId ~= nil and thumbId ~= nil and travel > 0 and visible > 0
			if not track.Visible then return end
			local ratio = math.clamp(visible / content, 0.08, 1)
			thumb.Size = UDim2.fromScale(ratio, 1)
			thumb.Position = UDim2.fromScale(math.clamp(strip.CanvasPosition.X / travel, 0, 1) * (1 - ratio), 0)
		end
		strip:GetPropertyChangedSignal("CanvasPosition"):Connect(updateScroll)
		strip:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updateScroll)
		strip:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateScroll)

		local cards = {}
		for index, e in list do
			local tile = button(strip, "", PANEL2, 14, nil)
			tile.Activated:Connect(function()
				if editorDrag.suppresses(tile) then return end
				Sfx.play("sfx_ui_select", 0.5, 1, "sfx_click")
				Gallery.showDetail(ctx.galleryCtx, e.id, false, { extra = {
					{ label = "같은 열 카드로 교체", color = ADD, run = function() openPicker(lane, e.id, e.seat) end },
				} })
			end)
			cards[index] = tile
			local artId = ctx.AssetIds[ctx.artKey(e.card)]
			local image = Instance.new("ImageLabel")
			image.BackgroundTransparency = 1
			image.Position = UDim2.fromScale(0.04, 0.03)
			image.Size = UDim2.fromScale(0.92, 0.78)
			local fallback = ctx.AssetIds["CardArt/ui_card_back_decks"] or ctx.AssetIds["CardArt/battle_card_back"]
			image.Image = if artId or fallback then "rbxassetid://" .. tostring(artId or fallback) else ""
			image.ScaleType = if CardTheme.useApertureCrop(e.id) then Enum.ScaleType.Crop else Enum.ScaleType.Fit
			image.Parent = tile
			if not artId then
				local pending = text(image, "원화 준비 중", 12, INK, true)
				pending.Size = UDim2.fromScale(1, 1)
				pending.ZIndex = 4
			end
			editorDrag.bind(tile, { id = e.id, seat = e.seat }, image.Image)
			table.insert(laneTargets, { seat = e.seat, widget = tile })
			local tier = ctx.getBook().tier[e.id] or 1
			local tierRim = CardTheme.applyTierFrame(tile, ctx.AssetIds, tier, 2)
			local edge = tile:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Color = TIER_COLOR[tier]
				edge.Thickness = if tier == 3 then 2.5 else 1.5
			end
			local prefix = BC.cardRegionPrefix(e.id)
			local collectionFrame = prefix and CardTheme.collectionFrames[prefix]
			local fieldFrame = prefix and REGION_FRAME[prefix]
			local frameId = (collectionFrame and ctx.AssetIds[collectionFrame])
				or (fieldFrame and ctx.AssetIds[fieldFrame]) or ctx.AssetIds["CardArt/ui_frame_card"]
			if frameId then
				local frame = Instance.new("ImageLabel")
				frame.BackgroundTransparency = 1
				local inset = if tierRim then 0.018 else 0
				frame.Position = UDim2.fromScale(inset, inset)
				frame.Size = UDim2.fromScale(1 - inset * 2, 1 - inset * 2)
				frame.Image = "rbxassetid://" .. tostring(frameId)
				frame.ZIndex = 3
				frame.Parent = tile
			end
			local caption = text(tile, e.card.name, 16, INK, true)
			caption.Position = UDim2.fromScale(0.04, 0.79)
			caption.Size = UDim2.fromScale(0.92, 0.105)
			caption.TextScaled = true
			caption.ZIndex = 4
			local line = text(tile, CardTheme.cardLine(e.card, lane, e.card.power), 12, CardTheme.cream, true)
			line.Position = UDim2.fromScale(0.04, 0.90)
			line.Size = UDim2.fromScale(0.92, 0.085)
			line.TextScaled = true
			line.ZIndex = 4
		end
		if #list == 0 then
			local empty = text(strip, "편성 카드 없음", 14, INK, true)
			empty.Size = UDim2.fromScale(1, 1)
		end
		frame.Position = UDim2.fromOffset(1, 0)
		frame.Size = UDim2.new(1, -2, 1, 0)
		strip.Position = UDim2.fromOffset(5, 4)
		strip.Size = UDim2.new(1, -10, 1, -13)
		track.ZIndex = 3
		track.Size = UDim2.new(1, -14, 0, 5)
		local function layoutStrip()
			local height = math.max(1, math.min(300, strip.AbsoluteSize.Y - 6))
			local width = math.max(1, math.floor(height * CardTheme.cardRatio))
			for index, tile in cards do
				tile.Position = UDim2.fromOffset((index - 1) * (width + 7) + 2, 2)
				tile.Size = UDim2.fromOffset(width, height)
			end
			strip.CanvasSize = UDim2.fromOffset(#cards * (width + 7), 0)
			updateScroll()
		end
		strip:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutStrip)
		layoutStrip()
		strip.CanvasPosition = Vector2.new(oldX, 0)
	end

	-- 전체 다시 그리기. keepGrid=true 면 격자는 그대로 두고 숫자·덱만 갱신한다 (스크롤 위치 보존)
	refresh = function(keepGrid)
		local book = ctx.getBook()
		local ids = wantIds()
		local okDeck, why = CB.validateDeck(book, ids)
		local summary = CB.deckOverview(ids, book.faction)
		local saved = table.clone(book.ids or {})
		local dirty = #saved ~= #ids
		if not dirty then
			for i, id in ids do if saved[i] ~= id then dirty = true; break end end
		end
		cur.dirty = dirty
		-- [편성 비교] 실제 카드 생성기의 강화·진영 효과를 사용한다.
		-- 학문 보너스까지 반영한 편성 카드의 기초 점수이며 전투 중 점수는 아니다.
		cur.power, cur.savedPower = { melee = 0, ranged = 0 }, { melee = 0, ranged = 0 }
		for _, spec in { { ids, cur.power }, { saved, cur.savedPower } } do
			local preview = BC.playerDeck(nil, BC.seeded(1), book.faction, { ids = spec[1], tier = book.tier, leader = book.leader })
			for _, card in preview do
				if card.power and not card.special then
					local lane = BC.lane(card)
					local knowledge = if not card.hero then ((book.bonus or {})[card.row] or 0) else 0
					spec[2][lane] += card.power + knowledge
				end
			end
		end
		local have, total = 0, 0
		for _, id in ctx.catalog do
			total += 1
			if (book.owned[id] or 0) > 0 then have += 1 end
		end
		collect.Text = string.format("수집 %d/%d", have, total)
		local cost, limit = CB.deckCost(ids), CB.provisionLimit(book.faction, book.leader)
		provFill.Size = UDim2.fromScale(math.clamp(cost / math.max(1, limit), 0, 1), 1)
		provFill.BackgroundColor3 = if cost > limit then Color3.fromRGB(200, 90, 70) else Color3.fromRGB(110, 180, 110)
		provText.Text = string.format("보급 %d/%d", cost, limit)
		countPill.Text = string.format("덱 %d/%d", #ids, CB.MAX_DECK)
		local countOk = #ids >= CB.MIN_DECK and #ids <= CB.MAX_DECK
		countPill.TextColor3 = if countOk then INK else Color3.fromRGB(255, 184, 137)
		balLabels.melee.Text = string.format("전열 %d장 · %d점", summary.melee, cur.power.melee)
		balLabels.ranged.Text = string.format("후열 %d장 · %d점", summary.ranged, cur.power.ranged)
		balLabels.special.Text = "전술 " .. summary.special .. "/" .. CB.MAX_SPECIALS
		comboButton.Visible = summary.comboTotal > 0
		comboButton.Text = string.format("대표 조합 %d/%d · 카드 보기", summary.combo, summary.comboTotal)
		comboButton.TextColor3 = if summary.combo == summary.comboTotal then Color3.fromRGB(158, 231, 175) else GOLD
		statusLine.Text = if okDeck then string.format("%s · 영웅 %d/%d · 기초 %d점 (%+d)", if dirty then "저장 전" else "전투 가능", summary.heroes, CB.MAX_HEROES, cur.power.melee + cur.power.ranged, cur.power.melee + cur.power.ranged - cur.savedPower.melee - cur.savedPower.ranged)
			else "덱을 고쳐 주세요: " .. tostring(why)
		statusLine.TextColor3 = if okDeck then Color3.fromRGB(150, 225, 150) else Color3.fromRGB(245, 160, 130)

		saveBtn.BackgroundTransparency = if saveArt then 1 elseif okDeck then 0 else 0.6
		if saveArt then saveArt.ImageTransparency = if okDeck then 0 else 0.55 end
		saveBtn.Text = if okDeck and not dirty then "저장됨" else "덱 저장"
		saveBtn.Active = okDeck
		saveBtn.AutoButtonColor = okDeck
		local view = ctx.getView()

		-- 지도자
		local fac = BC.Factions[book.faction or ""]
		if fac and fac.leaders then
			local curLeader = book.leader or fac.leader
			local cd = BC.Leaders[curLeader]
			leaderName.Text = "지도자 · " .. (cd and cd.name or "?")
			leaderText.Text = string.format("%s%s · 보급 +%d", if cd then (BC.cardAbilitySymbol(cd) or "◆") .. " " else "", cd and cd.text or "", cd and cd.provision or 0)
			leaderCardName.Text = cd and cd.name or "지도자"
			leaderFullName.Text = leaderName.Text
			leaderFullText.Text = leaderText.Text
			local line = BC.CardLines[curLeader]
			local spoken = line and line[1]
			leaderFullQuote.Visible = spoken ~= nil and spoken ~= ""
			leaderFullQuote.Text = if leaderFullQuote.Visible
				then "<i>“" .. spoken:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;") .. "”</i>" else ""
			leaderFullText.Size = UDim2.fromScale(0.90, if leaderFullQuote.Visible then 0.08 else 0.16)
			-- 등록된 지도자 전신 원화를 절단하지 않고 일반 카드의 70% 그림 영역에 표시한다.
			local artId = ctx.leaderArtKey and ctx.AssetIds[ctx.leaderArtKey(curLeader)] or ctx.AssetIds["CardArt/leader_" .. curLeader]
			local coverId = artId or ctx.AssetIds["CardArt/ui_card_back_decks"] or ctx.AssetIds["CardArt/battle_card_back"]
			deckCover.Image = if coverId then "rbxassetid://" .. tostring(coverId) else ""
			leaderImage.Image = deckCover.Image
			leaderFullImage.Image = deckCover.Image
			local label = string.format("%s · %d장 · 기초 %d점", cd and cd.name or "지도자", #saved, cur.savedPower.melee + cur.savedPower.ranged)
			coverCard.Active = #fac.leaders > 1
			coverCard.Selectable = coverCard.Active
			coverName.Text = (if cd then cd.name else "지도자") .. (if coverCard.Active then "\n지도자 변경" else "")
			deckSummary.Text = if dirty then "저장 전" elseif okDeck then "출항 가능" else "편성 필요"
			deckLabel = label
			local idx = table.find(fac.leaders, curLeader) or 1
			cur.leaderStep = function(delta)
				local nxt = fac.leaders[((idx - 1 + delta) % #fac.leaders) + 1]
				Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
				ctx.act("CardSetLeader", { id = nxt })
			end
			prevLeader.Visible = #fac.leaders > 1
			nextLeader.Visible = #fac.leaders > 1
		end

		-- 저장 칸
		local slots = (view and view.slots) or {}
		for slot = 1, CB.SLOTS do
			local sl = slots[slot]
			slotBtns[slot].Text = if sl then string.format("편성 %d · %d장", slot, #sl.ids) else string.format("편성 %d · 빈칸", slot)
			slotBtns[slot].BackgroundColor3 = if sl then Color3.fromRGB(70, 96, 130) else Color3.fromRGB(70, 66, 84)
		end
		cur.ids, cur.okDeck, cur.slots = ids, okDeck, slots
		updateDeparture()
		slotSaveBtn.Text = if cur.saveMode then "취소" else "칸에 저장"
		manageHeading.Text = if cur.saveMode then "저장할 편성 칸을 선택하세요" else "저장한 편성"
		slotSaveBtn.BackgroundColor3 = if cur.saveMode then Color3.fromRGB(176, 120, 52) else Color3.fromRGB(52, 100, 70)
		if cur.saveMode then statusLine.Text = "저장할 칸을 누르세요"; statusLine.TextColor3 = GOLD end

		if not keepGrid then rebuildGrid() end
		rebuildDeckList()
	end

	paintChips()
	refresh(false)
	return { refresh = refresh, root = root }
end

return DeckBuilder

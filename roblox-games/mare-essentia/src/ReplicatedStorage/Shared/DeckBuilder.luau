--!nonstrict
-- 내 카드와 카드 편성: 큰 실제 원화, 세로 목록 및 한 덱 드롭 영역.
-- 규칙·저장은 CardBook/서버가 그대로 맡고, 여기서는 보여 주고 누르는 일만 한다 (ctx 로 동작을 받는다).
--   탭 = 상세 · 길게 눌러 끌기 = 추가/교체/덱 순서 변경 · 덱 저장 = 서버 검증 유지.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local CardTheme = require(script.Parent:WaitForChild("CardTheme"))
local Gallery = require(script.Parent:WaitForChild("CardGallery"))
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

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
local VAULT_GROUPS = {
	{ key = "culture", title = "문화권", options = { { "", "전체" }, { "eu", "유럽" }, { "ea", "동아시아" },
		{ "me", "중동" }, { "af", "아프리카" }, { "nw", "신대륙" }, { "sa", "동남아" }, { "lo", "중립" } } },
	{ key = "kind", title = "카드 종류", options = { { "", "전체" }, { "unit", "유닛" }, { "tactic", "전술" }, { "leader", "지도자" } } },
	{ key = "lane", title = "배치 줄", options = { { "", "전체" }, { "melee", "전열" }, { "ranged", "후열" } } },
}
local PAGE = 24
local OWNERSHIP = { { "all", "전체" }, { "owned", "보유" }, { "missing", "미보유" } }

local function newFilter()
	return { culture = "", kind = "", lane = "" }
end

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
local function createFormationDrag(root, targets, commit, invalid, scrollDropList)
	local held, ghost, scroller, oldScrolling, cursor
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
		scroller, held, cursor = nil, nil, nil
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
		cursor = v
		local relative = v - root.AbsolutePosition
		ghost.Position = UDim2.fromOffset(relative.X, relative.Y)
		findAt(v, true)
	end)
	local upConn = UIS.InputEnded:Connect(function(input)
		if not held or (input ~= held.input and (held.touch or input.UserInputType ~= Enum.UserInputType.MouseButton1)) then return end
		finish(if input.UserInputState == Enum.UserInputState.Cancel then nil else Vector2.new(input.Position.X, input.Position.Y))
	end)
	local focusConn = UIS.WindowFocusReleased:Connect(function() finish(nil) end)
	local scrollConn = RunService.RenderStepped:Connect(function(dt)
		if ghost and held and cursor and scrollDropList(cursor, dt) then findAt(cursor, true) end
	end)
	root.Destroying:Connect(function()
		finish(nil)
		moveConn:Disconnect()
		upConn:Disconnect()
		focusConn:Disconnect()
		scrollConn:Disconnect()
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

-- parent(창) 전체를 쓰는 화면을 만든다. 반환: { refresh = 다시 그리기 }
function DeckBuilder.build(parent, ctx)
	local CB, BC = ctx.CB, ctx.BC
	local selections = { collection = newFilter(), deck = newFilter() }
	local vaultOwnership = "all"
	local selectedTab = ctx.initialTab or "hub"
	local auxView, replaceSeat, comboOnly, collectionBack
	local renderCollection, filterOpen, filterShade, layoutPicker
	ctx.galleryCtx.leaderArtKey = ctx.leaderArtKey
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
	local parchment
	if parchmentAsset then
		parchment = Instance.new("ImageLabel")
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
	top.Active, top.ClipsDescendants = false, false
	top.Parent = root

	local title = text(top, "", 21, INK, true)
	title.Font, title.TextXAlignment, title.ZIndex = Enum.Font.Antique, Enum.TextXAlignment.Left, 4
	local topDivider = Instance.new("Frame")
	topDivider.BorderSizePixel, topDivider.BackgroundTransparency = 0, 0.45
	topDivider.BackgroundColor3 = BINDING
	topDivider.Position, topDivider.Size = UDim2.new(0, 7, 1, -1), UDim2.new(1, -14, 0, 1)
	topDivider.Visible, topDivider.ZIndex, topDivider.Parent = false, 2, top
	local collectionCount = text(top, "", 13, GOLD, true)
	collectionCount.AnchorPoint, collectionCount.Position = Vector2.new(1, 0), UDim2.new(1, -85, 0, 8)
	collectionCount.Size, collectionCount.ZIndex = UDim2.fromOffset(95, 36), 4
	collectionCount.TextXAlignment, collectionCount.Visible = Enum.TextXAlignment.Right, false
	local closeBtn = button(top, "←", SAVE, 20)
	closeBtn.Name, closeBtn.ZIndex = "DeckWindowClose", 9
	closeBtn.Active, closeBtn.Interactable, closeBtn.Selectable = true, true, true
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -7, 0, 4)
	closeBtn.Size = UDim2.fromOffset(44, 44)
	local function layoutHeader()
		local width = top.AbsoluteSize.X
		if width <= 0 then return end
		local vault = selectedTab == "collection" and auxView ~= "crew"
		local edited = selectedTab == "collection" or selectedTab == "deck"
		title.Position = UDim2.fromOffset(8, 0)
		title.Size = UDim2.new(1, -100, 1, 0)
		local home = selectedTab == "hub"
		title.TextSize = if edited then (if width < 520 then 19 else 27) else 15
		title.TextXAlignment = if home then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		if home then title.Size = UDim2.new(1, -16, 1, 0) end
		local closeWidth = if vault then 84 elseif edited then 70 else 44
		closeBtn.Size = UDim2.fromOffset(closeWidth, 44)
		closeBtn.Position = UDim2.new(1, -4, 0, if edited and not vault then 4 else 0)
		collectionCount.Position = UDim2.new(1, -closeWidth - 14, 0, if vault then 4 else 8)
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
	local practicePanel, openPracticePanel
	local management
	local tavernBtn = button(bottom, "물품 상자·보상", Color3.fromRGB(176, 136, 52), 16, function() ctx.act("CardTavern") end)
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
	local practiceHelp = text(practicePanel, "① 내 손패를 누르면 카드 설명을 볼 수 있어요.\n② 다시 눌러 근접·사격 줄에 카드를 놓아요.\n③ 점수와 상대 카드를 보고 '멈추기'를 선택해요.\n④ 3판 중 2판을 먼저 이기면 승리해요.\n연습 덱은 대여품이라 내 카드로 저장되지 않아요.", 17, SEPIA, false)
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
		if ctx.getBook().starterLoanReview then ctx.act("CardStarterLoanReview")
		else ctx.startPractice() end
	end)
	openPracticePanel = function()
		practiceGo.Text = if ctx.getBook().starterLoanReview then "대여 덱 확인" else "연습전 시작"
		practicePanel.Visible = true
	end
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
		return label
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
		local vault = selectedTab == "collection" and auxView ~= "crew"
		local edited = selectedTab == "collection" or selectedTab == "deck"
		local margin = if vault then 4 else 8
		local headHeight = if vault then 44 elseif edited then 52 else 38
		local safeTop, compactBar = 0, nil
		if screen then
			-- GetInsetArea rectangles share the CoreUISafeInsets coordinate space.
			local core = GuiService:GetInsetArea(Enum.ScreenInsets.CoreUISafeInsets)
			local current = GuiService:GetInsetArea(screen.ScreenInsets)
			safeTop = math.max(0, core.Min.Y - current.Min.Y)
			if vault and safeTop >= headHeight then
				local free = GuiService:GetInsetArea(Enum.ScreenInsets.TopbarSafeInsets)
				local leftX = math.max(margin, free.Min.X - current.Min.X + 3)
				local rightX = math.min(root.AbsoluteSize.X - margin, free.Max.X - current.Min.X - 3)
				local topY = math.max(0, free.Min.Y - current.Min.Y)
				local height = math.min(safeTop, free.Max.Y - current.Min.Y) - topY
				-- Use only the unoccupied right-hand part of the top bar when it fits;
				-- keep a full-size touch target below core controls on smaller viewports.
				if rightX - leftX >= 204 and height >= headHeight then
					compactBar = { x = leftX, y = topY + math.floor((height - headHeight) / 2), width = rightX - leftX }
				end
			end
		end
		local contentTop
		if compactBar then
			top.Position, top.Size = UDim2.fromOffset(compactBar.x, compactBar.y), UDim2.fromOffset(compactBar.width, headHeight)
			contentTop = safeTop + 2
		else
			top.Position, top.Size = UDim2.fromOffset(margin, safeTop + 2), UDim2.new(1, -margin * 2, 0, headHeight)
			contentTop = safeTop + (if selectedTab == "hub" then 1 else headHeight + 6)
		end
		body.Position = UDim2.fromOffset(margin, contentTop)
		body.Size = UDim2.new(1, -margin * 2, 1, -contentTop - (if bottom.Visible then 56 else margin))
	end
	bottom:GetPropertyChangedSignal("Visible"):Connect(layoutBodyBounds)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutBodyBounds)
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
	deckSummary.Visible = false
	-- [작전실 정리] 가운데 칸(지도자·덱 요약·출항)은 양옆 버튼(0.025~0.275, 0.725~0.975)과 겹치지 않게 0.30~0.70 안에 둔다.
	deckSummary.Position = UDim2.fromScale(0.31, 0.962)
	deckSummary.Size = UDim2.fromScale(0.38, 0.035)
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
			openPracticePanel()
		elseif (cur.okDeck and not cur.dirty) or (ctx.getBook().introLoanDuel and #(ctx.getBook().ids or {}) < CB.MIN_DECK) then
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
		local introLoan = book.introLoanDuel and #(book.ids or {}) < CB.MIN_DECK
		local blocked = mode == "duel" and not introLoan and (not cur.okDeck or cur.dirty)
		start.Text = if mode == "practice" then (if book.starterLoanReview then "대여 덱 확인" else "연습전 시작") elseif introLoan then "입문 대결" else "대결 시작"
		if startCaption then startCaption.Text = start.Text end
		for key, card in modeCards do
			local selected = key == mode
			card.stroke.Color = if selected then GOLD else BINDING
			card.stroke.Thickness = if selected then 3 else 1
			card.art.ImageColor3 = if selected then Color3.new(1, 1, 1) else Color3.fromRGB(182, 182, 182)
			card.button.Position = UDim2.fromScale(card.x, if selected then 0.02 else 0.055)
		end
		local ledger = book.routine or {}
		modeHint.Text = if mode == "practice" then (if book.starterLoanReview then "대여 덱의 구성과 규칙을 먼저 확인하세요"
			elseif ledger.practiceCredit then "첫 승리 보상 선택 가능"
			elseif book.practiceDone then "연습전 보상 받음" else "첫 승리 한 번만 보상")
			elseif introLoan then "입문 의뢰 한정 대여 · 소장/일반 판승 보상 없음"
			elseif cur.dirty then "덱을 저장한 뒤 대결할 수 있어요"
			elseif not cur.okDeck then "일반 대결은 소장 덱이 필요해요 · 이야기에서 카드를 모으세요"
			else string.format("판승 %d/%d · 오늘 %d회 남음", ledger.rounds or 0, ledger.roundsPerCard or 3, ledger.duelLeft or 0)
		departureSummary.Text = if mode == "practice" then string.format("연습용 덱 · %d장", #(book.practiceIds or {}))
			elseif introLoan then "입문 대여 덱" else "사용할 덱  |  " .. deckLabel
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

	local closeArt = buttonArt(closeBtn, "ui_button_grey")
	local closeCaption = captionAboveArt(closeBtn, closeArt)
	if closeArt then
		closeArt.Active, closeArt.Interactable = false, false
		closeCaption.Active, closeCaption.Interactable = false, false
		corner(closeBtn, 8)
	end
	local closeOutline = closeBtn:FindFirstChildOfClass("UIStroke")
	local function layoutBody()
		local collection = selectedTab == "collection"
		local vault = collection and auxView ~= "crew"
		local formation = selectedTab == "deck"
		hub.Visible = selectedTab == "hub"
		root.BackgroundColor3 = if vault then CardTheme.inset else CardTheme.leather
		if parchment then parchment.Visible = not vault end
		local surface = if (collection and not vault) or formation then albumId elseif selectedTab == "battle" then tableId elseif hub.Visible then chartId else nil
		chart.ScaleType = if (collection and not vault) or formation then Enum.ScaleType.Stretch else Enum.ScaleType.Crop
		chart.Visible = surface ~= nil
		chart.Image = if surface then "rbxassetid://" .. tostring(surface) else ""
		left.Visible = collection or formation
		right.Visible = formation
		if management then management.Visible = false end
		battle.Visible = selectedTab == "battle"
		if battle.Visible then updateDeparture() end
		bottom.Visible = formation
		top.ZIndex = if vault then 6 else 2
		topDivider.Visible = (collection and not vault) or formation
		collectionCount.Visible = vault
		title.Visible = not hub.Visible and not vault
		title.Text = if hub.Visible or vault then "" elseif collection then "동료·발견"
			elseif formation then "카드 편성" else "출항 준비"
		closeBtn.Text = if vault then (if collectionBack then "뒤로" else "닫기") elseif collection or formation then "닫기" else "←"
		closeBtn.BackgroundColor3 = if vault then Color3.fromRGB(40, 69, 77) else SAVE
		closeBtn.BackgroundTransparency = if vault or not closeArt then 0 else 1
		closeBtn.TextTransparency = if vault or not closeArt then 0 else 1
		if closeArt then
			closeArt.Visible, closeCaption.Visible = not vault, not vault
			local face = ctx.AssetIds[if closeBtn.Text == "←" then "CardArt/ui_formation_round" else "CardArt/ui_button_grey"]
			if face then closeArt.Image = "rbxassetid://" .. tostring(face) end
		end
		if closeOutline then closeOutline.Enabled = vault or not closeArt end
		layoutHeader()
		layoutBodyBounds()
		if layoutPicker then layoutPicker() end
		if recPop then recPop.Visible = false end
	end
	closeBtn.Activated:Connect(function()
		if filterShade and filterShade.Visible then filterOpen(false); return end
		if management and management.Visible then management.Visible = false; return end
		if selectedTab == "hub" or (selectedTab == "collection" and not auxView and not collectionBack) then
			ctx.onClose()
			return
		end
		selectedTab = if auxView then "deck" elseif selectedTab == "collection" and collectionBack then collectionBack else "hub"
		auxView, replaceSeat, comboOnly, collectionBack = nil, nil, false, nil
		practicePanel.Visible = false
		layoutBody()
		if renderCollection then renderCollection() end
	end)
	for _, action in {
		{ "카드 편성", "deck", 0.025, 0.45, 0.25, "ui_ops_formation", 420 / 311 },
		{ "내 카드", "collection", 0.725, 0.45, 0.25, "ui_ops_vault", 420 / 311 },
		{ "출항", "battle", 0.32, 0.96, 0.36, "ui_ops_depart", 550 / 202 },
	} do
		local control = button(hub, action[1], SAVE, if action[2] == "battle" then 21 else 16, function()
			selectedTab = action[2]
			collectionBack = if selectedTab == "collection" then "hub" else nil
			auxView, replaceSeat, comboOnly = nil, nil, false
			Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
			layoutBody()
			if renderCollection then renderCollection() end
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


	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "CollectionVerticalScroll"
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	gridScroll.ScrollBarThickness = 5
	gridScroll.ScrollBarImageColor3 = BINDING
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new()
	gridScroll.Parent = left
	local gl = Instance.new("UIGridLayout")
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.Parent = gridScroll
	local gridPadding = Instance.new("UIPadding")
	gridPadding.PaddingTop, gridPadding.PaddingBottom = UDim.new(0, 6), UDim.new(0, 10)
	gridPadding.Parent = gridScroll
	local function layoutCardGrid()
		local width = math.max(1, gridScroll.AbsoluteWindowSize.X - gridScroll.ScrollBarThickness - 12)
		local height = gridScroll.AbsoluteWindowSize.Y
		local columns = if selectedTab == "deck" then (if width >= 355 then 3 elseif width >= 185 then 2 else 1)
			elseif width >= 1040 then 5 elseif width >= 655 then 4 elseif width >= 390 then 3 elseif width >= 190 then 2 else 1
		local gap = if width >= 520 then 14 else 7
		local maxCardWidth = if selectedTab == "deck" then 205 else 256
		local cardWidth = math.min(math.floor((width - gap * (columns - 1)) / columns), maxCardWidth)
		if height >= 120 then cardWidth = math.min(cardWidth, math.floor((height - 40) * CardTheme.cardRatio)) end
		cardWidth = math.max(1, cardWidth)
		gl.CellSize = UDim2.fromOffset(cardWidth, math.ceil(cardWidth / CardTheme.cardRatio) + 38)
		gl.CellPadding = UDim2.fromOffset(gap, if selectedTab == "deck" then 14 else 20)
	end
	gridScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(layoutCardGrid)

	local extra = Instance.new("ScrollingFrame")
	extra.BackgroundTransparency = 1
	extra.BorderSizePixel = 0
	extra.ScrollingDirection = Enum.ScrollingDirection.Y
	extra.ScrollBarThickness = 5
	extra.AutomaticCanvasSize = Enum.AutomaticSize.Y
	extra.CanvasSize = UDim2.new()
	extra.Visible = false
	extra.Parent = left

	local leaderBox = Instance.new("Frame")
	leaderBox.Name, leaderBox.BackgroundTransparency, leaderBox.Parent = "FormationLeader", 1, right
	local leaderCard = button(leaderBox, "", CardTheme.inset, 14, nil)
	leaderCard.Name, leaderCard.ClipsDescendants = "FormationLeaderFace", true
	local leaderFace = Instance.new("Frame")
	leaderFace.BackgroundTransparency, leaderFace.Size, leaderFace.Parent = 1, UDim2.fromScale(1, 1), leaderCard
	local leaderName = text(leaderBox, "", 16, GOLD, true)
	leaderName.TextTruncate, leaderName.TextWrapped = Enum.TextTruncate.AtEnd, false
	local leaderCurrent, leaderInfo, leaderCulture
	local function showFormationLeader()
		if not leaderCurrent or not leaderInfo then return end
		Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
		Gallery.showDetail(ctx.galleryCtx, leaderCurrent, true, { leader = { def = leaderInfo, culture = leaderCulture } })
	end
	leaderCard.Activated:Connect(showFormationLeader)

	local comboButton = button(right, "", PANEL2, 13)
	comboButton.Size = UDim2.new(1, -12, 0, 23)
	comboButton.TextXAlignment = Enum.TextXAlignment.Left
	local comboInset = Instance.new("UIPadding")
	comboInset.PaddingLeft = UDim.new(0, 6)
	comboInset.Parent = comboButton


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
	local saveBtn = button(bottom, "편성 저장", SAVE, 15, function()
		if cur.okDeck then
			Sfx.play("sfx_ui_confirm", 0.5, 1, "sfx_click")
			ctx.act("CardSetDeck", { ids = cur.ids })
		elseif ctx.getBook().starterLoanReview then
			openPracticePanel()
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
	saveBtn.LayoutOrder = 2
	local manageBtn = button(bottom, "덱 관리", PANEL2, 15, function()
		if recPop then recPop.Visible = false end
		management.Visible = not management.Visible
	end)
	manageBtn.LayoutOrder = 3
	for _, b in { saveBtn, manageBtn } do b.Size = UDim2.new(0, 0, 1, 0) end
	local saveArt = buttonArt(saveBtn, "ui_button_green")
	captionAboveArt(saveBtn, saveArt)
	captionAboveArt(manageBtn, buttonArt(manageBtn, "ui_button_ink"))
	bl:Destroy() -- editor controls occupy only their own corners, not the whole footer
	local function layoutFooter()
		local compact = bottom.AbsoluteSize.X < 490
		manageBtn.Position = UDim2.fromOffset(0, 0)
		manageBtn.Size = UDim2.fromOffset(if compact then 95 else 117, 44)
		saveBtn.AnchorPoint = Vector2.new(1, 0)
		saveBtn.Position = UDim2.fromScale(1, 0)
		saveBtn.Size = UDim2.fromOffset(if compact then 124 else 177, 44)
		for _, b in { saveBtn, manageBtn } do b.TextSize = if compact then 13 else 16 end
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
	local crewShortcut = button(manageActions, "동료·발견", PANEL2, 14, function()
		selectedTab, auxView = "collection", "crew"
		layoutBody()
		if renderCollection then renderCollection() end
	end)
	local leaderShortcut = button(manageActions, "지도자", PANEL2, 14, function()
		management.Visible = false
		showFormationLeader()
	end)
	local leaderCycle = button(manageActions, "지도자 변경", PANEL2, 14, function()
		if cur.leaderStep then cur.leaderStep(1) end
	end)
	captionAboveArt(leaderCycle, buttonArt(leaderCycle, "ui_button_ink"))
	for i, b in { autoBtn, recBtn, tavernBtn, comboButton, leaderShortcut, leaderCycle, crewShortcut } do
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

	local function laneOf(d)
		return if d and d.row and not d.special then BC.lane(d) else nil
	end
	local function availableLeader(id, book)
		local fac = BC.Factions[book.faction or ""]
		if fac and fac.leaders then return table.find(fac.leaders, id) ~= nil end
		-- Without a faction, the battle builder uses this fallback leader; no faction-only leaders are unlocked.
		return not fac and id == "draw"
	end
	local leaderRegion = {}
	for _, fac in BC.Factions do
		local prefix = BC.cardRegionPrefix(fac.roster[1] or "")
		for _, id in fac.leaders or {} do
			if prefix then
				if leaderRegion[id] == nil then leaderRegion[id] = prefix
				elseif leaderRegion[id] ~= prefix then leaderRegion[id] = false end
			end
		end
	end
	local leaderIds = {}
	for id in BC.Leaders do table.insert(leaderIds, id) end
	table.sort(leaderIds, function(a, b) return BC.Leaders[a].name < BC.Leaders[b].name end)
	local battleOnly = { boss_kraken = true, boss_serpent = true, boss_siren = true }
	local function battleCatalogCard(d)
		return d and not d.knowledge and not d.archiveOnly
	end
	local function canPick(id)
		local book = ctx.getBook()
		local d = CB.def(id)
		local owned, used = book.owned[id] or 0, ctx.getWant()[id] or 0
		local fac = BC.Factions[book.faction or ""]
		local own = CB.continentOf((fac and fac.roster[1]) or "")
		local continent = CB.continentOf(id)
		return battleCatalogCard(d) and not battleOnly[id] and owned > used and used < (d.maxCopies or CB.MAX_COPIES)
			and (not continent or not own or continent == own or continent == "neutral")
	end
	local function candidate(id, seat, current)
		if not canPick(id) then return nil end
		local ids = if current then table.clone(current) else wantIds()
		if seat then
			if not ids[seat] or ids[seat] == id then return nil end
			ids[seat] = id
		else
			table.insert(ids, id)
		end
		local book = ctx.getBook()
		if #ids >= CB.MIN_DECK then
			if not CB.validateDeck(book, ids) then return nil end
		else
			-- CardBook reports the minimum first; incomplete drafts still enforce all other existing rules.
			local fac = BC.Factions[book.faction or ""]
			local own = CB.continentOf((fac and fac.roster[1]) or "")
			local hero, special, lost, used = 0, 0, 0, {}
			for _, existing in ids do
				local def = CB.def(existing)
				if not def or def.archiveOnly then return nil end
				used[existing] = (used[existing] or 0) + 1
				if used[existing] > math.min(book.owned[existing] or 0, def.maxCopies or CB.MAX_COPIES) then return nil end
				local continent = CB.continentOf(existing)
				if continent and continent ~= "neutral" and own and continent ~= own then return nil end
				if continent == "neutral" then lost += 1 end
				if CB.isHero(existing) then hero += 1 end
				if CB.isSpecial(existing) then special += 1 end
			end
			if hero > CB.MAX_HEROES or special > CB.MAX_SPECIALS or lost > CB.NEUTRAL_MAX
				or CB.deckCost(ids) > CB.provisionLimit(book.faction, book.leader) then return nil end
		end
		return ids
	end

	local deckHeading = text(right, "내 덱", 23, INK, true)
	deckHeading.TextXAlignment = Enum.TextXAlignment.Left
	local factionName = text(top, "", 15, GOLD, false)
	factionName.Visible = false
	factionName.Position, factionName.Size = UDim2.fromOffset(122, 6), UDim2.fromOffset(140, 40)
	factionName.TextXAlignment = Enum.TextXAlignment.Left
	factionName.ZIndex = 5
	local deckCount = text(right, "", 15, INK, true)
	local deckSupply = text(right, "", 13, GOLD, false)
	deckCount.TextXAlignment, deckSupply.TextXAlignment = Enum.TextXAlignment.Right, Enum.TextXAlignment.Right
	local supplyBar = Instance.new("Frame")
	supplyBar.BackgroundColor3 = CardTheme.inset
	supplyBar.BorderSizePixel = 0
	supplyBar.Parent = right
	corner(supplyBar, 3)
	local supplyFill = Instance.new("Frame")
	supplyFill.BackgroundColor3 = Color3.fromRGB(126, 180, 137)
	supplyFill.BorderSizePixel = 0
	supplyFill.Parent = supplyBar
	corner(supplyFill, 3)

	local poolHeading = text(left, "보유 카드", 23, INK, true)
	poolHeading.TextXAlignment = Enum.TextXAlignment.Left
	local search = Instance.new("TextBox")
	search.Name = "CollectionSearch"
	search.BackgroundColor3 = CardTheme.inset
	search.TextColor3 = INK
	search.PlaceholderColor3 = Color3.fromRGB(183, 173, 152)
	search.PlaceholderText = "카드 이름 검색"
	search.Text, search.ClearTextOnFocus = "", false
	search.Font, search.TextSize = Enum.Font.Gotham, 15
	search.TextXAlignment = Enum.TextXAlignment.Left
	search.ZIndex, search.Parent = 3, left
	corner(search, 6)
	local searchPadding = Instance.new("UIPadding")
	searchPadding.PaddingLeft, searchPadding.PaddingRight = UDim.new(0, 12), UDim.new(0, 9)
	searchPadding.Parent = search
	local filterButton = button(left, "필터", ADD, 15, function() filterOpen(true) end)
	filterButton.Name = "OpenCardFilters"
	filterButton.ZIndex = 4
	captionAboveArt(filterButton, buttonArt(filterButton, "ui_button_gold"))

	local ownershipStrip = Instance.new("Frame")
	ownershipStrip.Name, ownershipStrip.BackgroundTransparency = "VaultOwnershipFilter", 1
	ownershipStrip.ZIndex, ownershipStrip.Parent = 4, left
	local ownershipFlow = Instance.new("UIListLayout")
	ownershipFlow.FillDirection, ownershipFlow.HorizontalFlex = Enum.FillDirection.Horizontal, Enum.UIFlexAlignment.Fill
	ownershipFlow.SortOrder, ownershipFlow.Padding, ownershipFlow.Parent = Enum.SortOrder.LayoutOrder, UDim.new(0, 5), ownershipStrip
	local ownershipControls = {}
	local function paintOwnership()
		for key, option in ownershipControls do
			local active = vaultOwnership == key
			local id = ctx.AssetIds[if active then "CardArt/ui_frame_tab_on" else "CardArt/ui_frame_tab_off"]
			if id and option.art then option.art.Image = "rbxassetid://" .. tostring(id)
			else option.button.BackgroundColor3 = if active then ADD else PANEL2 end
		end
	end
	for i, option in OWNERSHIP do
		local key, label = option[1], option[2]
		local b = button(ownershipStrip, label, PANEL2, 14, function()
			if vaultOwnership == key then return end
			vaultOwnership = key
			gridScroll.CanvasPosition = Vector2.zero
			paintOwnership()
			renderCollection()
		end)
		b.Name, b.ZIndex, b.LayoutOrder = "VaultOwnership_" .. key, 5, i
		b.Size = UDim2.new(0, 0, 1, 0)
		local base = buttonArt(b, "ui_frame_tab_off")
		captionAboveArt(b, base)
		ownershipControls[key] = { button = b, art = base }
	end
	paintOwnership()
	filterShade = Instance.new("TextButton")
	filterShade.Name, filterShade.Text = "CardFilterBackdrop", ""
	filterShade.BackgroundColor3, filterShade.BackgroundTransparency = Color3.fromRGB(0, 0, 0), 0.37
	filterShade.AutoButtonColor, filterShade.Visible = false, false
	filterShade.Size, filterShade.ZIndex, filterShade.Parent = UDim2.fromScale(1, 1), 30, root
	filterShade.Activated:Connect(function() filterOpen(false) end)
	local filters = Instance.new("Frame")
	filters.Name, filters.Active = "CardFilterDialog", true
	filters.BackgroundColor3, filters.BorderSizePixel = CardTheme.leather, 0
	filters.ZIndex, filters.Parent = 31, filterShade
	corner(filters, 10)
	local filterTitle = text(filters, "필터", 22, INK, true)
	filterTitle.TextXAlignment, filterTitle.ZIndex = Enum.TextXAlignment.Left, 32
	filterTitle.Position, filterTitle.Size = UDim2.fromOffset(13, 5), UDim2.new(1, -76, 0, 39)
	local filterClose = button(filters, "×", PANEL2, 21, function() filterOpen(false) end)
	filterClose.Position, filterClose.Size = UDim2.new(1, -49, 0, 4), UDim2.fromOffset(44, 40)
	filterClose.ZIndex = 33
	captionAboveArt(filterClose, buttonArt(filterClose, "ui_button_grey"))
	local filterScroll = Instance.new("ScrollingFrame")
	filterScroll.BackgroundTransparency, filterScroll.BorderSizePixel = 1, 0
	filterScroll.AutomaticCanvasSize, filterScroll.ScrollingDirection = Enum.AutomaticSize.Y, Enum.ScrollingDirection.Y
	filterScroll.CanvasSize, filterScroll.ScrollBarThickness = UDim2.new(), 4
	filterScroll.Position, filterScroll.Size = UDim2.fromOffset(9, 47), UDim2.new(1, -18, 1, -102)
	filterScroll.ZIndex, filterScroll.Parent = 32, filters
	local filterFlow = Instance.new("UIListLayout")
	filterFlow.Padding, filterFlow.SortOrder, filterFlow.Parent = UDim.new(0, 5), Enum.SortOrder.LayoutOrder, filterScroll
	local draft, moreCultures = newFilter(), false
	local filterRows = {}
	local paintFilter, resizeFilter
	local function filterGrid(frame, count, showMore, grid, caption)
		local width = frame.AbsoluteSize.X
		local labelsInRow = width > 420
		local gutter = if labelsInRow then 91 else 0
		local top = if labelsInRow then 3 else 26
		caption.Size = UDim2.fromOffset(if labelsInRow then 88 else 130, 24)
		caption.Position = UDim2.fromOffset(0, if labelsInRow then 10 else 0)
		local columns = if width - gutter >= 255 then 4 else 3
		local rows = math.max(1, math.ceil(count / columns))
		local chipsHeight = rows * 37 - 3
		grid.Position, grid.Size = UDim2.fromOffset(gutter, top), UDim2.new(1, -gutter - 2, 0, chipsHeight)
		grid.UIGridLayout.CellSize = UDim2.new(1 / columns, -5, 0, 34)
		frame.Size = UDim2.new(1, -8, 0, top + chipsHeight + (if showMore then 4 else 0))
	end
	for index, spec in VAULT_GROUPS do
		local r = Instance.new("Frame")
		r.BackgroundTransparency, r.LayoutOrder, r.ZIndex, r.Parent = 1, index, 32, filterScroll
		local l = text(r, spec.title, 15, INK, true)
		l.TextXAlignment, l.ZIndex = Enum.TextXAlignment.Left, 33
		local ct = Instance.new("Frame")
		ct.BackgroundTransparency, ct.ZIndex, ct.Parent = 1, 33, r
		local grid = Instance.new("UIGridLayout")
		grid.CellPadding, grid.SortOrder, grid.Parent = UDim2.fromOffset(5, 3), Enum.SortOrder.LayoutOrder, ct
		local controls = {}
		for i, option in spec.options do
			local c = button(ct, option[2], PANEL2, 14, function()
				draft[spec.key] = option[1]
				paintFilter()
			end)
			c.ZIndex, c.LayoutOrder = 34, i
			local art = buttonArt(c, "ui_frame_tab_off")
			captionAboveArt(c, art)
			controls[i] = { c, art, option[1] }
		end
		local more
		if spec.key == "culture" then
			more = button(ct, "더 보기", PANEL2, 14, function() moreCultures = not moreCultures; resizeFilter() end)
			more.ZIndex = 34
			captionAboveArt(more, buttonArt(more, "ui_frame_tab_off"))
		end
		local entry = { r = r, l = l, ct = ct, controls = controls, more = more, key = spec.key }
		filterRows[index] = entry
		r:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if filterShade.Visible then
				local total = 0
				for _, c in entry.controls do if c[1].Visible then total += 1 end end
				filterGrid(r, total + (if more and more.Visible then 1 else 0), moreCultures, ct, l)
			end
		end)
	end
	paintFilter = function()
		for _, item in filterRows do
			local total = 0
			for i, fill in item.controls do
				local c, art, v = fill[1], fill[2], fill[3]
				local on = v == draft[item.key]
				c.Visible = (item.key ~= "culture" or moreCultures or i <= 3) and not (item.key == "kind" and v == "leader" and selectedTab == "deck")
				if c.Visible then total += 1 end
				local asset = ctx.AssetIds[if on then "CardArt/ui_frame_tab_on" else "CardArt/ui_frame_tab_off"]
				if art and asset then art.Image = "rbxassetid://" .. tostring(asset)
				else c.BackgroundColor3 = if on then ADD else PANEL2 end
			end
			if item.more then
				item.more.Text, item.more.LayoutOrder = if moreCultures then "접기" else "더 보기", if moreCultures then #item.controls + 1 else 4
				total += 1
			end
			filterGrid(item.r, total, moreCultures, item.ct, item.l)
		end
	end
	local resetFilter = button(filters, "초기화", PANEL2, 15, function() draft, moreCultures = newFilter(), false; resizeFilter() end)
	resetFilter.ZIndex = 33
	resetFilter.Size, resetFilter.Position = UDim2.new(0.42, -9, 0, 44), UDim2.new(0.1, 0, 1, -51)
	captionAboveArt(resetFilter, buttonArt(resetFilter, "ui_button_grey"))
	local applyFilter = button(filters, "적용", ADD, 15, function()
		selections[selectedTab] = table.clone(draft)
		comboOnly = false
		filterOpen(false)
		gridScroll.CanvasPosition = Vector2.zero
		renderCollection()
	end)
	applyFilter.ZIndex = 33
	applyFilter.Size, applyFilter.Position = UDim2.new(0.42, -9, 0, 44), UDim2.new(0.52, 0, 1, -51)
	captionAboveArt(applyFilter, buttonArt(applyFilter, "ui_button_green"))
	resizeFilter = function()
		local size = root.AbsoluteSize
		local w, h = math.min(size.X - 16, 670), math.min(size.Y - 18, if moreCultures then 420 else 335)
		filters.Size = UDim2.fromOffset(math.max(1, w), math.max(1, h))
		filters.Position = UDim2.fromOffset(if selectedTab == "deck" then math.max(8, size.X - w - 11) else 8,
			math.max(8, math.min(top.Position.Y.Offset + top.Size.Y.Offset + 5, size.Y - h - 8)))
		if filterShade.Visible then paintFilter() end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeFilter)
	filterOpen = function(open)
		filterShade.Visible = open
		if open then
			draft = table.clone(selections[selectedTab] or newFilter())
			moreCultures = draft.culture ~= "" and draft.culture ~= "eu" and draft.culture ~= "ea"
			filterScroll.CanvasPosition = Vector2.zero
			resizeFilter()
		end
	end

	local freeSlot = button(deckScroll, "", Color3.fromRGB(39, 71, 59), 17)
	local addBadge = text(freeSlot, "＋", 27, INK, true)
	addBadge.AnchorPoint, addBadge.Position, addBadge.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42), UDim2.fromOffset(28, 28)
	local iconPlate = ctx.AssetIds["CardArt/ui_formation_round"]
	if iconPlate then
		local circle = Instance.new("ImageLabel")
		circle.BackgroundTransparency, circle.ScaleType = 1, Enum.ScaleType.Fit
		circle.AnchorPoint, circle.Position = addBadge.AnchorPoint, addBadge.Position
		circle.Size, circle.Image = UDim2.fromOffset(36, 36), "rbxassetid://" .. tostring(iconPlate)
		circle.Parent = freeSlot
		addBadge.ZIndex = circle.ZIndex + 1
	end
	local addCaption = text(freeSlot, "덱에 추가", 15, INK, true)
	addCaption.Position, addCaption.Size = UDim2.fromScale(0.06, 0.64), UDim2.fromScale(0.88, 0.26)
	freeSlot.Name = "DeckAddDropTarget"
	local freeOutline = freeSlot:FindFirstChildOfClass("UIStroke")
	if freeOutline then freeOutline.Color, freeOutline.Thickness = Color3.fromRGB(193, 203, 145), 2 end
	local deckStrip = Instance.new("ScrollingFrame")
	deckStrip.Name = "ContinuousDeckDropStrip"
	deckStrip.BackgroundTransparency, deckStrip.BorderSizePixel = 1, 0
	deckStrip.ScrollingDirection = Enum.ScrollingDirection.X
	deckStrip.ScrollBarThickness, deckStrip.ScrollBarImageColor3 = 5, BINDING
	deckStrip.Parent = deckScroll
	local deckFlow = Instance.new("UIListLayout")
	deckFlow.FillDirection, deckFlow.SortOrder = Enum.FillDirection.Horizontal, Enum.SortOrder.LayoutOrder
	deckFlow.Parent = deckStrip
	local deckTargets, deckTiles = {}, {}
	local targetVersion, prevData, prevVersion, legal = 0, nil, -1, {}
	local function invalidDrop()
		statusLine.Text = "이곳에는 놓을 수 없습니다."
		statusLine.TextColor3 = Color3.fromRGB(235, 161, 125)
		Sfx.play("sfx_error", 0.4, 1)
	end
	local function pickCard(id, target)
		local ids = candidate(id, target)
		if not ids then invalidDrop(); return end
		order, replaceSeat = ids, nil
		Sfx.play("sfx_card_place", 0.5, 1.1, "sfx_click")
		ctx.onReplace(ids)
	end
	local editorDrag = createFormationDrag(root, function(data)
		if selectedTab ~= "deck" then return {} end
		if prevData ~= data or prevVersion ~= targetVersion then
			prevData, prevVersion = data, targetVersion
			table.clear(legal)
			local current = wantIds()
			if data.pool then
				for _, drop in deckTargets do
					if candidate(data.id, drop.seat, current) then table.insert(legal, drop) end
				end
			elseif current[data.seat] == data.id then
				for _, drop in deckTargets do
					if data.seat ~= drop.seat then table.insert(legal, drop) end
				end
			end
		end
		return legal
	end, function(data, drop)
		if data.pool then pickCard(data.id, drop.seat); return end
		local ids = wantIds()
		if ids[data.seat] ~= data.id then return end
		local finish = drop.seat or #ids
		if finish == data.seat then return end
		table.insert(ids, finish, table.remove(ids, data.seat))
		order, replaceSeat = ids, nil
		Sfx.play("sfx_card_place", 0.5, 1.1, "sfx_click")
		refresh(true)
	end, invalidDrop, function(v, dt)
		local pos, view = deckStrip.AbsolutePosition, deckStrip.AbsoluteWindowSize
		if selectedTab ~= "deck" or v.Y < pos.Y or v.Y > pos.Y + view.Y
			or v.X < pos.X or v.X > pos.X + view.X then return false end
		local x, edge = v.X - pos.X, math.min(24, view.X * 0.24)
		local dir = if x < edge then -1 elseif x > view.X - edge then 1 else 0
		if dir == 0 then return false end
		local current = deckStrip.CanvasPosition.X
		local target = math.clamp(current + 260 * math.min(dt, 0.05) * dir, 0, math.max(0, deckStrip.AbsoluteCanvasSize.X - view.X))
		if current == target then return false end
		deckStrip.CanvasPosition = Vector2.new(target, 0)
		return true
	end)

	local vaultQuery = ""
	local function showCrew()
		if auxView == "crew" then
			for _, node in extra:GetChildren() do node:Destroy() end
			ctx.buildExtra(extra)
		end
	end
	local function divider(parent)
		local line = Instance.new("Frame")
		line.BackgroundColor3, line.BackgroundTransparency = BINDING, 0.46
		line.BorderSizePixel, line.Parent = 0, parent
		return line
	end
	local deckLine, poolLine, leaderLine = divider(right), divider(left), divider(right)
	local leaderHeading = text(leaderBox, "지도자", 15, GOLD, true)
	local function layoutDeckCards()
		local avail = deckScroll.AbsoluteSize
		if avail.X < 10 or avail.Y < 10 then return end
		local w = math.max(35, math.min(math.floor((avail.Y - 38) * CardTheme.cardRatio), math.floor(avail.X * 0.33), 158))
		local h = math.ceil(w / CardTheme.cardRatio)
		local top = math.max(1, math.min(18, math.floor((avail.Y - h - 30) * 0.22)))
		for _, tile in deckTiles do tile.Size = UDim2.fromOffset(w, h + 38) end
		local gap = if avail.X >= 420 then 14 else 7
		deckFlow.Padding = UDim.new(0, gap)
		freeSlot.Position, freeSlot.Size = UDim2.new(1, -w - 4, 0, top), UDim2.fromOffset(w, h)
		deckStrip.Position, deckStrip.Size = UDim2.fromOffset(3, top), UDim2.new(1, -w - 12, 0, math.min(h + 43, avail.Y - top))
		deckStrip.CanvasSize = UDim2.fromOffset(#deckTiles * (w + gap), 0)
	end
	deckScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutDeckCards)

	layoutPicker = function()
		local viewport = body.AbsoluteSize
		local formation, vault = selectedTab == "deck", selectedTab == "collection"
		left.BackgroundColor3, right.BackgroundColor3 = Color3.fromRGB(20, 35, 38), Color3.fromRGB(24, 39, 41)
		left.BackgroundTransparency, right.BackgroundTransparency = 0.04, 0.06
		local sideBySide = viewport.X >= 510
		if formation and sideBySide then
			right.Position, right.Size = UDim2.fromOffset(0, 0), UDim2.new(0.51, -4, 1, 0)
			left.Position, left.Size = UDim2.new(0.51, 4, 0, 0), UDim2.new(0.49, -4, 1, 0)
		elseif formation then
			right.Position, right.Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0.49, -4)
			left.Position, left.Size = UDim2.new(0, 0, 0.49, 4), UDim2.new(1, 0, 0.51, -4)
		else
			left.Position, left.Size = UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1)
		end
		right.AnchorPoint = Vector2.zero
		poolHeading.Visible, poolLine.Visible, factionName.Visible = formation, formation, formation and viewport.X >= 500
		poolHeading.Position, poolHeading.Size = UDim2.fromOffset(12, 2), UDim2.new(1, -104, 0, 42)
		poolLine.Position, poolLine.Size = UDim2.fromOffset(12, 48), UDim2.new(1, -24, 0, 1)
		local crew = vault and auxView == "crew"
		search.Visible, filterButton.Visible = vault and not crew, (vault and not crew) or formation
		filterButton.Position = if formation then UDim2.new(1, -95, 0, 4) else UDim2.fromOffset(11, 4)
		filterButton.Size = UDim2.fromOffset(84, 42)
		search.Position, search.Size = UDim2.fromOffset(104, 5), UDim2.new(0.43, -27, 0, 40)
		local stackedOwnership = viewport.X < 570
		ownershipStrip.Visible = vault and not crew
		if stackedOwnership then
			search.Size = UDim2.new(1, -115, 0, 40)
			ownershipStrip.Position, ownershipStrip.Size = UDim2.fromOffset(11, 52), UDim2.fromOffset(math.max(65, math.min(247, viewport.X - 22)), 35)
		else
			ownershipStrip.Position, ownershipStrip.Size = UDim2.new(1, -247, 0, 6), UDim2.fromOffset(235, 40)
		end
		local gridTop = if vault and not crew and stackedOwnership then 93 elseif formation or vault and not crew then 53 else 4
		gridScroll.Position, gridScroll.Size = UDim2.fromOffset(8, gridTop), UDim2.new(1, -16, 1, -gridTop - 7)
		gridScroll.Visible, extra.Visible = (vault and not crew) or formation, crew
		extra.Position, extra.Size = gridScroll.Position, gridScroll.Size
		layoutCardGrid()

		local deckWidth, deckHeight = right.AbsoluteSize.X, right.AbsoluteSize.Y
		local compact = deckWidth < 340
		local headerLine = if compact then 51 else 64
		deckHeading.Position, deckHeading.Size = UDim2.fromOffset(12, 2), UDim2.new(0.40, 0, 0, 37)
		deckCount.Position, deckCount.Size = UDim2.new(0.40, 0, 0, 4), UDim2.new(0.60, -12, 0, 20)
		deckSupply.Position, deckSupply.Size = UDim2.new(0.40, 0, 0, 25), UDim2.new(0.60, -12, 0, 18)
		supplyBar.Position, supplyBar.Size = UDim2.new(1, -113, 0, if compact then 45 else 50), UDim2.fromOffset(100, 4)
		deckLine.Position, deckLine.Size = UDim2.fromOffset(12, headerLine), UDim2.new(1, -24, 0, 1)
		local leaderWidth = math.max(64, math.min(math.floor(deckWidth * 0.25), 142))
		leaderBox.Position, leaderBox.Size = UDim2.fromOffset(8, headerLine + 4), UDim2.new(0, leaderWidth, 1, -headerLine - 8)
		leaderBox.BackgroundTransparency = 1
		local leaderEdge = leaderBox:FindFirstChildOfClass("UIStroke")
		if leaderEdge then leaderEdge.Enabled = false end
		leaderHeading.Size = UDim2.new(1, 0, 0, 24)
		local leaderW = math.max(25, math.min(leaderWidth - 13, math.floor(math.max(deckHeight - headerLine - 72, 43) * CardTheme.cardRatio), 110))
		local leaderH = math.ceil(leaderW / CardTheme.cardRatio)
		leaderCard.AnchorPoint, leaderCard.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 26)
		leaderCard.Size = UDim2.fromOffset(leaderW, leaderH)
		leaderName.Position, leaderName.Size = UDim2.new(0, 1, 0, 29 + leaderH), UDim2.new(1, -2, 0, 22)
		leaderName.TextXAlignment, leaderName.TextScaled = Enum.TextXAlignment.Center, true
		leaderLine.Position, leaderLine.Size = UDim2.fromOffset(leaderWidth + 13, headerLine + 9), UDim2.new(0, 1, 1, -headerLine - 35)
		deckScroll.Position, deckScroll.Size = UDim2.fromOffset(leaderWidth + 18, headerLine + 12), UDim2.new(1, -leaderWidth - 23, 1, -headerLine - 39)
		tools.Position, tools.Size = UDim2.new(0, 12, 1, -4), UDim2.new(1, -24, 0, 17)
		layoutDeckCards()
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPicker)
	right:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPicker)

	-- Paginated result tiles bind sheet URIs only when visible or just beyond the viewport.
	-- Opening a single detail always loads that card's sheet directly in CardGallery.
	local lazyGreyFaces = setmetatable({}, { __mode = "k" })
	local lazyBindScheduled = false
	local function scheduleGrayBindings()
		if lazyBindScheduled then return end
		lazyBindScheduled = true
		task.defer(function()
			lazyBindScheduled = false
			if selectedTab ~= "collection" or not gridScroll.Parent or not gridScroll.Visible then return end
			local actual = gridScroll.AbsoluteWindowSize.Y
			if actual <= 1 then return end
			local extra = math.clamp(actual * 0.25, 24, 112)
			local low, high = gridScroll.AbsolutePosition.Y - extra, gridScroll.AbsolutePosition.Y + actual + extra
			for face in lazyGreyFaces do
				if face.Parent and face.AbsoluteSize.Y > 1 and face.AbsolutePosition.Y + face.AbsoluteSize.Y >= low and face.AbsolutePosition.Y <= high then
					for _, layer in face:GetChildren() do
						if layer:IsA("ImageLabel") then
							local uri = layer:GetAttribute("MareGrayscaleAssetUri")
							if type(uri) == "string" and layer.Image == "" then layer.Image = uri end
						end
					end
					lazyGreyFaces[face] = nil
				end
			end
		end)
	end
	gridScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(scheduleGrayBindings)
	gl:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(scheduleGrayBindings)

	local function createPaintedTile(host, name, painting, culture, tier, power, copies, mono)
		local tile = Instance.new("Frame")
		tile.BackgroundTransparency, tile.Parent = 1, host
		local face = button(tile, "", CardTheme.inset, 14, nil)
		face.Name = "OriginalCardFace"
		face.Size, face.ClipsDescendants = UDim2.new(1, 0, 1, -38), true
		local art
		if mono then
			face.BackgroundColor3 = Color3.fromRGB(29, 29, 29)
			local edge = face:FindFirstChildOfClass("UIStroke")
			if edge then edge.Color = Color3.fromRGB(161, 161, 161) end
			art = CardTheme.addMonochromeFace(face, ctx.AssetIds, mono.kind, mono.id, mono.source, culture, power, 2, true)
			lazyGreyFaces[face] = true
		else
			art = CardTheme.addOriginalFace(face, ctx.AssetIds, painting, culture, tier, power, 2)
			if not painting then
				local pending = text(face, "원화 준비 중", 13, INK, true)
				pending.Size, pending.ZIndex = UDim2.fromScale(1, 1), 6
			end
		end
		local titleLabel = text(tile, name, 16, if mono then Color3.fromRGB(230, 230, 230) else INK, true)
		titleLabel.Position, titleLabel.Size = UDim2.new(0, 1, 1, -37), UDim2.new(1, -2, 0, 20)
		titleLabel.TextTruncate, titleLabel.TextWrapped = Enum.TextTruncate.AtEnd, false
		if copies then
			local qty = text(tile, copies, 13, if mono then Color3.fromRGB(192, 192, 192) else GOLD, false)
			qty.Position, qty.Size = UDim2.new(0, 0, 1, -17), UDim2.new(1, 0, 0, 16)
		end
		return tile, face, art
	end
	local function makeTile(entry, index)
		local id, leader = entry.id, entry.leader
		local book, d = ctx.getBook(), entry.def
		local culture = entry.culture
		local sourceKey = if leader then (ctx.leaderArtKey and ctx.leaderArtKey(id) or "CardArt/leader_" .. id) else ctx.artKey(d)
		local artId = ctx.AssetIds[sourceKey]
		local stateText = if battleOnly[id] then "전투 전용" elseif not entry.owned then "미보유"
			elseif leader then "지도자 · 사용 가능" else "보유 " .. tostring(book.owned[id] or 0)
		local power = if leader or d.special then nil elseif entry.owned then CardTheme.displayedPower(BC, book, id, d) else d.power
		local mono = if entry.owned then nil else { kind = if leader then "leader" elseif d.special then "tactic" else "unit", id = id, source = sourceKey }
		local tile, face, art = createPaintedTile(gridScroll, d.name, artId, culture, if leader or mono then nil else book.tier[id] or 1, power, stateText, mono)
		tile.LayoutOrder = index
		if selectedTab == "deck" and not leader then
			editorDrag.bind(face, { pool = true, id = id }, if art then art.Image else "")
		end
		face.Activated:Connect(function()
			if editorDrag.suppresses(face) then return end
			Sfx.play("sfx_ui_select", 0.5, 1, "sfx_click")
			if leader then
				Gallery.showDetail(ctx.galleryCtx, id, true, { leader = { def = d, culture = culture },
					presentation = { unowned = not entry.owned, status = stateText } })
			elseif not entry.owned then
				Gallery.showDetail(ctx.galleryCtx, id, true, { presentation = { unowned = true, status = stateText } })
			elseif selectedTab == "deck" then
				local target = replaceSeat
				local valid = candidate(id, target) ~= nil
				local route = { enabled = valid, run = function() pickCard(id, target) end }
				local edit = if target then { quick = true, add = { enabled = false }, extra = {
					{ label = "이 카드로 교체", color = ADD, enabled = valid, run = route.run },
				} } else { quick = true, add = route }
				Gallery.showDetail(ctx.galleryCtx, id, false, edit)
			else
				Gallery.showDetail(ctx.galleryCtx, id, false, { add = { enabled = candidate(id, nil) ~= nil,
					run = function() pickCard(id, nil) end } })
			end
		end)
	end

	local entries, rendered, rendering = {}, 0, false
	local lastView, scrollMemo = nil, {}
	local emptyGrid = text(left, "", 16, GOLD, false)
	emptyGrid.Position, emptyGrid.Size = UDim2.fromOffset(0, 59), UDim2.new(1, 0, 0, 52)
	emptyGrid.Visible = false
	local function appendPage()
		if rendering then return end
		rendering = true
		local limit = math.min(rendered + PAGE, #entries)
		for i = rendered + 1, limit do makeTile(entries[i], i) end
		rendered, rendering = limit, false
	end
	gridScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scheduleGrayBindings()
		if gridScroll.Visible and rendered < #entries and gridScroll.CanvasPosition.Y + gridScroll.AbsoluteWindowSize.Y >= gridScroll.AbsoluteCanvasSize.Y - 120 then
			appendPage()
		end
	end)
	renderCollection = function()
		if selectedTab ~= "deck" and selectedTab ~= "collection" then return end
		if auxView == "crew" then showCrew(); return end
		local oldPos = gridScroll.CanvasPosition
		if selectedTab ~= lastView then
			if lastView then scrollMemo[lastView] = oldPos end
			lastView, oldPos = selectedTab, scrollMemo[selectedTab] or Vector2.zero
		end
		rendering = true
		for _, child in gridScroll:GetChildren() do if child:IsA("Frame") then child:Destroy() end end
		entries, rendered = {}, 0
		local book = ctx.getBook()
		local f = selections[selectedTab]
		local query = if selectedTab == "collection" then string.lower((vaultQuery:match("^%s*(.-)%s*$") or "")) else ""
		local inDeck = selectedTab == "deck"
		local function add(id, d, leader, region, owned)
			if not d or not d.name then return end
			local kind = if leader then "leader" elseif d.special then "tactic" else "unit"
			if f.kind ~= "" and f.kind ~= kind or f.culture ~= "" and f.culture ~= region
				or f.lane ~= "" and f.lane ~= laneOf(d) then return end
			if not inDeck and ((vaultOwnership == "owned" and not owned) or (vaultOwnership == "missing" and owned)) then return end
			if query ~= "" and not string.find(string.lower(d.name), query, 1, true)
				and not string.find(string.lower(d.nameEn or ""), query, 1, true) then return end
			table.insert(entries, { id = id, def = d, leader = leader, culture = region, owned = owned })
		end
		local current = if inDeck then wantIds() else nil
		for _, id in ctx.catalog do
			local d = CB.def(id)
			local opening = comboOnly and BC.PracticeOpening[book.faction]
			local owned = not battleOnly[id] and (book.owned[id] or 0) > 0
			if battleCatalogCard(d) and (not comboOnly or opening and table.find(opening, id)) and (not inDeck or owned) then
				local eligible = not inDeck
				if inDeck and canPick(id) then
					eligible = candidate(id, replaceSeat, current) ~= nil
					if not eligible and not replaceSeat then
						for seat in current do
							if candidate(id, seat, current) then eligible = true; break end
						end
					end
				end
				if eligible then add(id, d, false, BC.cardRegionPrefix(id), owned) end
			end
		end
		if not inDeck and not comboOnly then
			for _, id in leaderIds do
				add(id, BC.Leaders[id], true, leaderRegion[id] or nil, availableLeader(id, book))
			end
			if vaultOwnership == "all" then
				for i, entry in entries do entry.rank = i end
				table.sort(entries, function(x, y)
					if x.owned ~= y.owned then return x.owned end
					return x.rank < y.rank
				end)
			end
		end
		emptyGrid.Text = if query ~= "" then "검색 결과 없음" elseif inDeck then "편성 가능한 보유 카드 없음" else "해당하는 카드 없음"
		emptyGrid.Visible = #entries == 0
		local rowHeight = math.max(1, gl.CellSize.Y.Offset + gl.CellPadding.Y.Offset)
		local widthFit = math.max(1, math.floor(gridScroll.AbsoluteWindowSize.X / math.max(1, gl.CellSize.X.Offset + gl.CellPadding.X.Offset)))
		local desired = math.min(#entries, math.max(PAGE, (math.ceil((oldPos.Y + gridScroll.AbsoluteWindowSize.Y) / rowHeight) + 1) * widthFit))
		for i = 1, desired do makeTile(entries[i], i) end
		rendered, rendering = desired, false
		gridScroll.CanvasPosition = oldPos
		scheduleGrayBindings()
	end
	local queryGeneration = 0
	search:GetPropertyChangedSignal("Text"):Connect(function()
		vaultQuery = search.Text
		queryGeneration += 1
		local item = queryGeneration
		task.delay(0.14, function()
			if item ~= queryGeneration or selectedTab ~= "collection" or not search.Parent then return end
			gridScroll.CanvasPosition = Vector2.zero
			renderCollection()
		end)
	end)

	comboButton.Activated:Connect(function()
		selectedTab, replaceSeat, auxView, comboOnly, collectionBack = "collection", nil, nil, true, "deck"
		selections.collection = newFilter()
		layoutBody()
		gridScroll.CanvasPosition = Vector2.zero
		renderCollection()
	end)
	local function rebuildDeckList()
		targetVersion += 1
		table.clear(deckTargets)
		table.clear(deckTiles)
		local old = deckStrip.CanvasPosition
		for _, child in deckStrip:GetChildren() do if child:IsA("Frame") then child:Destroy() end end
		local book = ctx.getBook()
		local ordered = wantIds()
		if replaceSeat and not ordered[replaceSeat] then replaceSeat = nil end
		addCaption.Text = if replaceSeat then "선택 해제" else "덱에 추가"
		poolHeading.Text = if replaceSeat then "교체할 카드" else "보유 카드"
		for seat, id in ordered do
			local d = CB.def(id)
			if d then
				local artId = ctx.AssetIds[ctx.artKey(d)]
				local tile, face, image = createPaintedTile(deckStrip, d.name, artId, BC.cardRegionPrefix(id),
					book.tier[id] or 1, CardTheme.displayedPower(BC, book, id, d), nil)
				tile.LayoutOrder = seat
				table.insert(deckTiles, tile)
				table.insert(deckTargets, { seat = seat, widget = face })
				if replaceSeat == seat then
					local border = face:FindFirstChildOfClass("UIStroke")
					if border then border.Color, border.Thickness = Color3.fromRGB(160, 218, 169), 3 end
				end
				editorDrag.bind(face, { seat = seat, id = id }, image.Image)
				face.Activated:Connect(function()
					if editorDrag.suppresses(face) then return end
					Sfx.play("sfx_ui_select", 0.5, 1, "sfx_click")
					Gallery.showDetail(ctx.galleryCtx, id, false, { quick = true, extra = {
						{ label = if replaceSeat == seat then "교체 취소" else "교체할 카드 선택", color = ADD, run = function()
							replaceSeat = if replaceSeat == seat then nil else seat
							gridScroll.CanvasPosition = Vector2.zero
							refresh(false)
						end },
					} })
				end)
			end
		end
		table.insert(deckTargets, { widget = freeSlot })
		layoutDeckCards()
		deckStrip.CanvasPosition = old
	end
	freeSlot.Activated:Connect(function()
		if replaceSeat then
			replaceSeat = nil
			refresh(false)
		end
		gridScroll.CanvasPosition = Vector2.zero
		statusLine.Text = "보유 카드에서 추가할 카드를 선택하세요."
		statusLine.TextColor3 = GOLD
	end)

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
			if battleCatalogCard(CB.def(id)) then
				total += 1
				if not battleOnly[id] and (book.owned[id] or 0) > 0 then have += 1 end
			end
		end
		for _, id in leaderIds do
			total += 1
			if availableLeader(id, book) then have += 1 end
		end
		collectionCount.Text = string.format("보유 %d / %d", have, total)
		local cost, limit = CB.deckCost(ids), CB.provisionLimit(book.faction, book.leader)
		deckCount.Text = string.format("카드 %d장", #ids)
		deckSupply.Text = string.format("보급  %d / %d", cost, limit)
		supplyFill.Size = UDim2.fromScale(math.clamp(cost / math.max(1, limit), 0, 1), 1)
		supplyFill.BackgroundColor3 = if cost > limit then Color3.fromRGB(200, 90, 70) else Color3.fromRGB(126, 180, 137)
		comboButton.Visible = summary.comboTotal > 0
		comboButton.Text = string.format("대표 조합 %d/%d · 카드 보기", summary.combo, summary.comboTotal)
		comboButton.TextColor3 = if summary.combo == summary.comboTotal then Color3.fromRGB(158, 231, 175) else GOLD
		statusLine.Text = if okDeck then string.format("%s · 영웅 %d/%d · 기초 %d점 (%+d)", if dirty then "저장 전" else "전투 가능", summary.heroes, CB.MAX_HEROES, cur.power.melee + cur.power.ranged, cur.power.melee + cur.power.ranged - cur.savedPower.melee - cur.savedPower.ranged)
			else "덱을 고쳐 주세요: " .. tostring(why)
		statusLine.TextColor3 = if okDeck then Color3.fromRGB(150, 225, 150) else Color3.fromRGB(245, 160, 130)

		local canReview = book.starterLoanReview == true
		local canSave = okDeck or canReview
		saveBtn.BackgroundTransparency = if saveArt then 1 elseif canSave then 0 else 0.6
		if saveArt then saveArt.ImageTransparency = if canSave then 0 else 0.55 end
		saveBtn.Text = if okDeck and not dirty then "저장됨" elseif canReview and not okDeck then "대여 덱 확인" else "편성 저장"
		saveBtn.Active = canSave
		saveBtn.Interactable = canSave
		saveBtn.AutoButtonColor = canSave
		local view = ctx.getView()

		-- 지도자
		local fac = BC.Factions[book.faction or ""]
		if fac and fac.leaders then
			local curLeader = book.leader or fac.leader
			local cd = BC.Leaders[curLeader]
			factionName.Text = fac.name
			leaderName.Text = cd and cd.name or "지도자"
			local artKey = (ctx.leaderArtKey and ctx.leaderArtKey(curLeader)) or ("CardArt/leader_" .. curLeader)
			local artId = ctx.AssetIds[artKey]
			local coverId = artId or ctx.AssetIds["CardArt/ui_card_back_decks"] or ctx.AssetIds["CardArt/battle_card_back"]
			deckCover.Image = if coverId then "rbxassetid://" .. tostring(coverId) else ""
			if leaderCurrent ~= curLeader or not leaderFace:FindFirstChild("ExactCardArtwork") then
				for _, layer in leaderFace:GetChildren() do layer:Destroy() end
				leaderCulture = BC.cardRegionPrefix(fac.roster[1] or "")
				CardTheme.addOriginalFace(leaderFace, ctx.AssetIds, artId, leaderCulture, nil, nil, 2)
			end
			leaderCurrent, leaderInfo = curLeader, cd
			local label = string.format("%s · %d장 · 기초 %d점", cd and cd.name or "지도자", #saved, cur.savedPower.melee + cur.savedPower.ranged)
			coverCard.Active = #fac.leaders > 1
			coverCard.Selectable = coverCard.Active
			coverName.Text = (if cd then cd.name else "지도자") .. (if coverCard.Active then "\n지도자 변경" else "")
			deckSummary.Visible = dirty or not okDeck
			deckSummary.Text = if dirty then "대결 전 편성 저장" else "편성 확인"
			deckLabel = label
			local idx = table.find(fac.leaders, curLeader) or 1
			cur.leaderStep = function(delta)
				local nxt = fac.leaders[((idx - 1 + delta) % #fac.leaders) + 1]
				Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
				ctx.act("CardSetLeader", { id = nxt })
			end
			leaderCycle.Visible = #fac.leaders > 1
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

		rebuildDeckList()
		if not keepGrid or selectedTab == "deck" then renderCollection() end
	end

	layoutPicker()
	refresh(false)
	return { refresh = refresh, root = root }
end

return DeckBuilder

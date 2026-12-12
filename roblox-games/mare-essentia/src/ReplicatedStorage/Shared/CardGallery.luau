--!nonstrict
-- 내 카드 갤러리: 퀸트식 카드 타일 격자 + 큰 카드 보기. (표시만 다룬다 — 덱 규칙·저장은 CardBook/서버가 그대로 맡는다)
-- 타일: 그림·이름·점수 동그라미·보유 수·동은금 테두리. 금 카드는 은은히 반짝이고, 큰 카드 그림은 천천히 움직인다.
local TweenService = game:GetService("TweenService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local CardTheme = require(script.Parent:WaitForChild("CardTheme"))
local CardSymbols = require(script.Parent:WaitForChild("CardSymbols"))

local Gallery = {}

local TIER_COLOR = { Color3.fromRGB(176, 112, 62), Color3.fromRGB(196, 202, 212), Color3.fromRGB(238, 196, 84) }
local CONT_NAME = { eu = "유럽", ea = "동아시아", me = "중동", nw = "신대륙", af = "아프리카", sa = "동남아", lo = "미지의 땅" }
-- [지역 카드] 전투판과 덱 편집기가 공유하는 자산 키, 실제 카드 ID는 유지.
local REGION_FRAME = CardTheme.regionFrames
local FILTERS = {
	{ id = "owned", text = "보유" },
	{ id = "all", text = "전체" },
	{ id = "hero", text = "영웅" },
	{ id = "special", text = "특수" },
	{ id = "eu", text = "유럽" }, { id = "ea", text = "동아시아" }, { id = "me", text = "중동" },
	{ id = "nw", text = "신대륙" }, { id = "af", text = "아프리카" }, { id = "sa", text = "동남아" }, { id = "lo", text = "미지의 땅" },
}
local PAGE = 48
local state = { filter = "owned", page = 1 }

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
end

local function newLabel(parent, text, size, color, bold)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color or Color3.fromRGB(250, 236, 200)
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextWrapped = true
	l.Parent = parent
	return l
end

-- 카드를 어디서 얻는지 (코드의 실제 규칙만 안내한다)
function Gallery.sourceText(ctx, id)
	local CB, BC = ctx.CB, ctx.BC
	local prefix = BC.cardRegionPrefix(id)
	if prefix == "lo" then
		return "미지의 땅 카드: 탐험·퀘스트·보물상자·두목 격파에서 가끔 나와요"
	end
	for _, grade in { "hero", "rare", "common" } do
		for _, pid in CB.POOLS[grade] do
			if pid == id then
				local names = {}
				for src, w in CB.SOURCES do
					if w[grade] > 0 then table.insert(names, { n = CB.SOURCE_NAME[src], w = w[grade] }) end
				end
				table.sort(names, function(a, b) return a.w > b.w end)
				local out = {}
				for _, x in names do table.insert(out, x.n) end
				return "얻는 곳: " .. table.concat(out, " · ") .. (if grade == "hero" then " (아주 드물어요)" elseif grade == "rare" then " (드물어요)" else "")
			end
		end
	end
	if prefix and CONT_NAME[prefix] then
		return CONT_NAME[prefix] .. " 문화권 카드: 그 문화권으로 시작하면 처음부터 가져요"
	end
	return "특별한 보상으로 얻어요"
end

local function inFilter(ctx, id, d, f, owned)
	if f == "owned" then return owned > 0 end
	if f == "all" then return true end
	if f == "hero" then return d.hero == true end
	if f == "special" then return ctx.BC.Specials[id] ~= nil end
	return ctx.BC.cardRegionPrefix(id) == f
end

-- 큰 카드 보기 (창 위에 띄운다)
local function showDetail(ctx, id, readOnly, deckActions)
	local old = ctx.overlay:FindFirstChild("CardDetail")
	if old then old:Destroy() end
	if not id then return end
	local book, want = ctx.getBook(), ctx.getWant()
	local d = ctx.CB.def(id)
	if not d then return end
	local owned = book.owned[id] or 0
	local tier = book.tier[id] or 1
	local albumId = ctx.AssetIds["CardArt/ui_card_vault_album"]
	local hasActions = owned > 0 and not readOnly
	local extraActions = hasActions and deckActions and deckActions.extra or nil
	local extraFooter = if extraActions and #extraActions > 0 then 49 else 0

	local shade = Instance.new("TextButton")
	shade.Name = "CardDetail"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.AutoLocalize = true
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.ZIndex = 50
	shade.Parent = ctx.overlay
	shade.Activated:Connect(function() showDetail(ctx, nil) end)

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(0.94, 0.88)
	card.BackgroundColor3 = CardTheme.leather
	card.BorderSizePixel = 0
	card.ZIndex = 51
	card.Parent = shade
	corner(card, 12)
	local lim = Instance.new("UISizeConstraint")
	lim.MaxSize = Vector2.new(740, 650)
	lim.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(158, 112, 88)
	stroke.Thickness = 3
	stroke.Parent = card
	local album = Instance.new("ImageLabel")
	album.Name = "CardDetailAlbum"
	album.BackgroundTransparency = 1
	album.Size = UDim2.fromScale(1, 1)
	album.ScaleType = Enum.ScaleType.Stretch
	album.Image = if albumId then "rbxassetid://" .. tostring(albumId) else ""
	album.Visible = false
	album.ZIndex = 51
	album.Parent = card
	local sink = Instance.new("TextButton") -- 카드 안을 눌러도 닫히지 않게
	sink.Text = ""
	sink.BackgroundTransparency = 1
	sink.Size = UDim2.fromScale(1, 1)
	sink.ZIndex = 51
	sink.Parent = card

	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = CardTheme.inset
	frame.ClipsDescendants = true
	frame.BorderSizePixel = 0
	frame.ZIndex = 52
	frame.Parent = card
	corner(frame, 8)
	local art = Instance.new("ImageLabel")
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromScale(1, 1)
	art.BackgroundTransparency = 1
	art.ScaleType = Enum.ScaleType.Fit
	local key = ctx.artKey(d)
	local exactArt = ctx.AssetIds[key]
	local backArt = ctx.AssetIds["CardArt/ui_card_back_decks"] or ctx.AssetIds["CardArt/battle_card_back"]
	art.Image = if exactArt or backArt then "rbxassetid://" .. tostring(exactArt or backArt) else ""
	if not exactArt then
		local missing = newLabel(art, if owned > 0 then "원화 준비 중" else "미획득", 15, CardTheme.cream, true)
		missing.Size = UDim2.fromScale(1, 1)
		missing.ZIndex = 54
	end
	art.ImageColor3 = if owned > 0 or readOnly then Color3.new(1, 1, 1) else Color3.fromRGB(70, 70, 80)
	art.ZIndex = 52
	art.Parent = frame
	local nameplate = newLabel(frame, d.name, 17, Color3.fromRGB(49, 35, 24), true)
	nameplate.Position = UDim2.fromScale(0.04, CardTheme.artHeight)
	nameplate.Size = UDim2.fromScale(0.92, 0.96 - CardTheme.artHeight)
	nameplate.BackgroundColor3 = CardTheme.parchment
	nameplate.BackgroundTransparency = 0.12
	nameplate.TextScaled = true
	nameplate.ZIndex = 54
	nameplate.Visible = false
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 19
	nameLimit.Parent = nameplate
	local regionPrefix = ctx.BC.cardRegionPrefix(id)
	local collectionFrameKey = regionPrefix and CardTheme.collectionFrames[regionPrefix]
	local frameId = (collectionFrameKey and ctx.AssetIds[collectionFrameKey])
		or (regionPrefix and REGION_FRAME[regionPrefix] and ctx.AssetIds[REGION_FRAME[regionPrefix]])
	if frameId then
		local borderArt = Instance.new("ImageLabel")
		borderArt.Name = "CardDetailRegionFrame"
		borderArt.Size = UDim2.fromScale(1, 1)
		borderArt.BackgroundTransparency = 1
		borderArt.Image = "rbxassetid://" .. tostring(frameId)
		borderArt.ScaleType = Enum.ScaleType.Stretch
		borderArt.ZIndex = 53
		borderArt.Parent = frame
	end

	local right = Instance.new("ScrollingFrame")
	right.BorderSizePixel = 0
	right.ScrollBarThickness = 4
	right.AutomaticCanvasSize = Enum.AutomaticSize.Y
	right.CanvasSize = UDim2.new()
	right.BackgroundTransparency = 1
	right.ScrollingDirection = Enum.ScrollingDirection.Y
	right.ZIndex = 52
	right.Parent = card
	local function layoutDetail()
		local viewport = shade.AbsoluteSize
		local landscape = viewport.X >= 520 and viewport.X > viewport.Y and albumId ~= nil
		card.Size = if landscape then UDim2.fromScale(1, 1) else UDim2.fromScale(0.94, 0.88)
		lim.MaxSize = if landscape then Vector2.new(10000, 10000) else Vector2.new(740, 650)
		album.Visible = landscape
		stroke.Enabled = not landscape
		nameplate.Visible = landscape
		-- Keep the original book screen and its parchment name; the real painting stays above it.
		local aperture = CardTheme.artHeight - 0.065
		art.Position = UDim2.fromScale(0.5, if landscape then 0.05 + aperture / 2 else 0.5)
		art.Size = UDim2.fromScale(0.90, if landscape then aperture else 0.93)
		art.ScaleType = if landscape and CardTheme.useApertureCrop(id) then Enum.ScaleType.Crop else Enum.ScaleType.Fit
		local size = if landscape then viewport else card.AbsoluteSize
		if landscape then
			local available = math.max(1, size.Y - 104 - extraFooter)
			local width = math.min(size.X * 0.52, available * CardTheme.cardRatio)
			frame.Size = UDim2.fromOffset(width, width / CardTheme.cardRatio)
			frame.Position = UDim2.new(0.315, -width / 2, 0, 48)
			right.Position = UDim2.new(0.65, 0, 0, 47)
			right.Size = UDim2.new(0.32, 0, 1, -105 - extraFooter)
			return
		end
		local stacked = size.X < 520 and size.Y > size.X
		local footer = if hasActions then 58 + extraFooter else 12
		local areaWidth = math.max(1, if stacked then size.X - 24 else size.X * 0.47 - 18)
		local areaHeight = math.max(1, if stacked then size.Y * 0.45 - 44 else size.Y - 44 - footer)
		local cardWidth = math.min(areaWidth, areaHeight * CardTheme.cardRatio)
		frame.Position = UDim2.fromOffset(12 + (areaWidth - cardWidth) / 2, 44)
		frame.Size = UDim2.fromOffset(cardWidth, cardWidth / CardTheme.cardRatio)
		right.Position = if stacked then UDim2.new(0, 12, 0.45, 8) else UDim2.new(0.47, 0, 0, 44)
		right.Size = if stacked then UDim2.new(1, -24, 0.55, -footer - 8) else UDim2.new(0.53, -12, 1, -44 - footer)
	end
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutDetail)
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutDetail)
	layoutDetail()

	local heading = newLabel(card, "카드 상세", 19, Color3.fromRGB(241, 221, 187), true)
	heading.Font = Enum.Font.Antique
	heading.Position = UDim2.fromOffset(12, 0)
	heading.Size = UDim2.new(1, -80, 0, 44)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.ZIndex = 53

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 5)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = right
	local title = newLabel(right, string.format("[%s] %s", ctx.CB.TIER_NAME[tier], d.name), 20, TIER_COLOR[tier], true)
	title.Size = UDim2.new(1, -8, 0, 28)
	title.AutomaticSize = Enum.AutomaticSize.Y
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 52
	title.LayoutOrder = 1
	local kind = if ctx.BC.Specials[id] then "특수 카드" elseif d.hero then "영웅" elseif d.row and d.power then string.format("%s 줄 · 점수 %d", ctx.BC.ROW_NAME[d.row] or d.row, d.power + tier - 1) else "카드"
	local info = newLabel(right, kind .. (if d.category then " · " .. d.category else "") .. string.format("\n보유 %d장 · 덱 %d장", owned, want[id] or 0), 14, Color3.fromRGB(235, 220, 185))
	info.Size = UDim2.new(1, 0, 0, 40)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.ZIndex = 52
	info.LayoutOrder = 2
	local src = newLabel(right, Gallery.sourceText(ctx, id), 13, Color3.fromRGB(180, 200, 220))
	src.Size = UDim2.new(1, -6, 0, 0)
	src.AutomaticSize = Enum.AutomaticSize.Y
	local effect = d.text
	local role = d.starterRole and ctx.BC.StarterText[d.starterRole]
	if role then effect = role[1] .. (if effect then "\n" .. effect else "") end
	if d.cause then
		local linked = ctx.BC.Units[d.cause] or ctx.BC.Specials[d.cause]
		if linked then effect = (effect and effect .. "\n" or "") .. "연쇄 · " .. linked.name end
	elseif d.fuse then
		local first, second = ctx.BC.Units[d.fuse[1]], ctx.BC.Units[d.fuse[2]]
		if first and second then effect = (effect and effect .. "\n" or "") .. "합치기 · " .. first.name .. " + " .. second.name end
	end
	local story = ctx.BC.StorySeries[id]
	if story then effect = (effect and effect .. "\n" or "") .. "이야기 · " .. story[1]
	elseif d.lore then effect = (effect and effect .. "\n" or "") .. "이야기 · " .. d.lore end
	local line = ctx.BC.CardLines[id]
	if effect and effect ~= "" then
		local symbol = ctx.BC.cardAbilitySymbol(d)
		local effectHeading = newLabel(right, (if symbol then symbol .. " " else "") .. "카드 효과", 15, Color3.fromRGB(241, 221, 187), true)
		effectHeading.Size = UDim2.new(1, -6, 0, 22)
		effectHeading.TextXAlignment = Enum.TextXAlignment.Left
		effectHeading.LayoutOrder = 3
		effectHeading.ZIndex = 52
		if symbol then
			local mark = newLabel(effectHeading, "", 15, effectHeading.TextColor3)
			mark.Size = UDim2.fromOffset(36, 22)
			mark.ZIndex = 53
			if CardSymbols.apply(mark, symbol) then
				local padding = Instance.new("UIPadding")
				padding.PaddingLeft = UDim.new(0, 39)
				padding.Parent = effectHeading
				mark.Position = UDim2.fromOffset(-39, 0)
				effectHeading.Text = "카드 효과"
			else
				mark:Destroy()
			end
		end
		local rule = newLabel(right, effect, 15, Color3.fromRGB(250, 236, 200))
		rule.Size = UDim2.new(1, -6, 0, 0)
		rule.AutomaticSize = Enum.AutomaticSize.Y
		rule.TextXAlignment = Enum.TextXAlignment.Left
		rule.ZIndex = 52
		rule.LayoutOrder = 4
	end
	if line then
		local quote = newLabel(right, "「" .. line[1] .. "」", 14, CardTheme.gold)
		quote.Font = Enum.Font.Antique
		quote.Size = UDim2.new(1, -6, 0, 0)
		quote.AutomaticSize = Enum.AutomaticSize.Y
		quote.TextXAlignment = Enum.TextXAlignment.Left
		quote.ZIndex = 52
		quote.LayoutOrder = 5
	end
	src.TextXAlignment = Enum.TextXAlignment.Left
	src.TextYAlignment = Enum.TextYAlignment.Top
	src.ZIndex = 52
	src.LayoutOrder = 6
	local up = ctx.CB.upgradeInfo(book, id)
	if up and owned > 0 and not readOnly then
		local u = newLabel(right, string.format("강화 → %s: 같은 카드 %d장+1 보유, %d코인", ctx.CB.TIER_NAME[tier + 1], up.copies, up.coins), 13, Color3.fromRGB(240, 210, 130))
		u.Size = UDim2.new(1, 0, 0, 36)
		u.TextXAlignment = Enum.TextXAlignment.Left
		u.ZIndex = 52
		u.LayoutOrder = 7
	end
	if hasActions then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.AnchorPoint = Vector2.new(1, 1)
		row.Position = UDim2.new(1, -12, 1, -8)
		row.Size = UDim2.new(1, -24, 0, 44)
		row.ZIndex = 52
		row.Parent = card
		local rl = Instance.new("UIListLayout")
		rl.FillDirection = Enum.FillDirection.Horizontal
		rl.Padding = UDim.new(0, 6)
		rl.HorizontalFlex = Enum.UIFlexAlignment.Fill
		rl.Parent = row
		local function btn(text, color, enabled, fn, container)
			local b = Instance.new("TextButton")
			b.Text = text
			b.Size = UDim2.new(0, 0, 1, 0)
			b.TextWrapped = true
			b.Active = enabled
			b.AutoButtonColor = enabled
			b.BackgroundColor3 = color
			b.BackgroundTransparency = if enabled then 0 else 0.6
			b.TextColor3 = Color3.fromRGB(250, 240, 215)
			b.Font = Enum.Font.GothamBold
			b.TextSize = 15
			b.BorderSizePixel = 0
			b.ZIndex = 53
			b.Parent = container or row
			corner(b, 6)
			local edge = Instance.new("UIStroke")
			edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			edge.Color = Color3.fromRGB(158, 112, 88)
			edge.Transparency = if enabled then 0.2 else 0.65
			edge.Parent = b
			if enabled then b.Activated:Connect(fn) end
		end
		local routedAdd = deckActions and deckActions.add
		local canAdd = if routedAdd then routedAdd.enabled ~= false else not d.archiveOnly and (want[id] or 0) < owned
		btn("+ 덱에 넣기", Color3.fromRGB(45, 86, 64), canAdd, function()
			Sfx.play("sfx_ui_confirm", 0.5, 1, "sfx_click")
			if routedAdd then showDetail(ctx, nil); routedAdd.run()
			else ctx.onWant(id, 1); showDetail(ctx, id, readOnly, deckActions) end
		end)
		btn("− 덱에서 빼기", Color3.fromRGB(113, 54, 43), (want[id] or 0) > 0, function()
			Sfx.play("sfx_click", 0.5, 0.9)
			ctx.onWant(id, -1)
			showDetail(ctx, id, readOnly, deckActions)
		end)
		btn("강화", Color3.fromRGB(150, 118, 40), up ~= nil and owned >= up.copies + 1, function()
			Sfx.play("sfx_card_coin", 0.7, 1, "sfx_coin")
			ctx.onUpgrade(id)
			showDetail(ctx, nil)
		end)
		if extraFooter > 0 then
			local more = Instance.new("Frame")
			more.Name = "CardDetailFormationActions"
			more.BackgroundTransparency = 1
			more.AnchorPoint = Vector2.new(1, 1)
			more.Position = UDim2.new(1, -12, 1, -57)
			more.Size = UDim2.new(1, -24, 0, 44)
			more.ZIndex = 52
			more.Parent = card
			local actions = Instance.new("UIListLayout")
			actions.FillDirection = Enum.FillDirection.Horizontal
			actions.HorizontalFlex = Enum.UIFlexAlignment.Fill
			actions.Padding = UDim.new(0, 6)
			actions.Parent = more
			for _, action in extraActions do
				btn(action.label, action.color, action.enabled ~= false, function()
					showDetail(ctx, nil)
					action.run()
				end, more)
			end
		end
	end
	local close = Instance.new("TextButton")
	close.Text = "X" -- ✕ 는 글꼴에 없어 네모(2026-11-29 촬영)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(44, 44)
	close.BackgroundTransparency = 1
	close.TextColor3 = Color3.fromRGB(250, 236, 200)
	close.TextSize = 20
	close.Font = Enum.Font.GothamBold
	close.ZIndex = 54
	close.Parent = card
	close.Activated:Connect(function() showDetail(ctx, nil) end)
end

-- parent 안에 [필터 줄 + 카드 격자]를 만든다. ctx 설명은 Game.client 의 호출부 참고.
function Gallery.build(parent, ctx, order)
	local book, want = ctx.getBook(), ctx.getWant()
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Size = UDim2.new(1, -6, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.Parent = parent
	local bl = Instance.new("UIListLayout")
	bl.Padding = UDim.new(0, 6)
	bl.SortOrder = Enum.SortOrder.LayoutOrder
	bl.Parent = box

	-- 모은 정도
	local total, have = 0, 0
	for _, id in order do
		total += 1
		if (book.owned[id] or 0) > 0 then have += 1 end
	end
	local prog = newLabel(box, string.format("카드 수집 %d / %d", have, total), 16, Color3.fromRGB(246, 208, 130), true)
	prog.Size = UDim2.new(1, 0, 0, 22)
	prog.TextXAlignment = Enum.TextXAlignment.Left
	prog.LayoutOrder = 1

	-- 필터 칩
	local chips = Instance.new("ScrollingFrame")
	chips.BackgroundTransparency = 1
	chips.BorderSizePixel = 0
	chips.Size = UDim2.new(1, 0, 0, 38)
	chips.ScrollingDirection = Enum.ScrollingDirection.X
	chips.AutomaticCanvasSize = Enum.AutomaticSize.X
	chips.CanvasSize = UDim2.new()
	chips.ScrollBarThickness = 0
	chips.LayoutOrder = 2
	chips.Parent = box
	local cl = Instance.new("UIListLayout")
	cl.FillDirection = Enum.FillDirection.Horizontal
	cl.Padding = UDim.new(0, 5)
	cl.Parent = chips

	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 3
	grid.Parent = box
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(104, math.round(104 / CardTheme.cardRatio))
	gl.CellPadding = UDim2.fromOffset(8, 8)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local function layoutLargeCards()
		local width = grid.AbsoluteSize.X
		if width < 1 then return end
		local cols = CardTheme.collectionColumns(width)
		local cell = math.max(1, math.min(175, math.floor((width - (cols - 1) * 8) / cols)))
		gl.FillDirectionMaxCells = cols
		gl.CellSize = UDim2.fromOffset(cell, math.floor(cell / CardTheme.cardRatio))
	end
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutLargeCards)
	layoutLargeCards()

	local renderedCount = 0
	local renderedFilter = nil
	local moreButton = nil
	local function rebuild(append)
		-- 더 보기에서는 기존 원화·입력·희귀도 표시를 유지하고 새 카드만 추가한다.
		if not append or renderedFilter ~= state.filter or state.page * PAGE < renderedCount then
			for _, ch in grid:GetChildren() do
				if not ch:IsA("UIGridLayout") then ch:Destroy() end
			end
			renderedCount = 0
			moreButton = nil
		elseif moreButton then
			moreButton:Destroy()
			moreButton = nil
		end
		renderedFilter = state.filter
		local shown, n = renderedCount, 0
		for _, id in order do
			local d = ctx.CB.def(id)
			local owned = book.owned[id] or 0
			if d and inFilter(ctx, id, d, state.filter, owned) then
				n += 1
				if n > renderedCount and n <= state.page * PAGE then
					shown += 1
					local tier = book.tier[id] or 1
					local tile = Instance.new("TextButton")
					tile.Text = ""
					tile.AutoButtonColor = false
					tile.LayoutOrder = shown
					tile.BackgroundColor3 = if d.hero then Color3.fromRGB(107, 72, 40) else Color3.fromRGB(58, 44, 32)
					tile.BorderSizePixel = 0
					tile.Parent = grid
					corner(tile, 8)
					local st = Instance.new("UIStroke")
					st.Color = if owned > 0 then TIER_COLOR[tier] else Color3.fromRGB(80, 74, 70)
					st.Thickness = if owned > 0 and tier == 3 then 3 else 2
					st.Parent = tile
					local img = Instance.new("ImageLabel")
					img.Position = UDim2.fromScale(0.035, 0.035)
					img.Size = UDim2.fromScale(0.93, 0.93)
					img.BackgroundColor3 = Color3.fromRGB(88, 67, 46)
					img.ScaleType = Enum.ScaleType.Fit
					local key = ctx.artKey(d)
					img.Image = if ctx.AssetIds[key] then "rbxassetid://" .. tostring(ctx.AssetIds[key]) else ""
					img.ImageColor3 = if owned > 0 then Color3.new(1, 1, 1) else Color3.fromRGB(55, 55, 65) -- 못 얻은 카드는 어둡게
					img.Parent = tile
					corner(img, 6)
					local region = ctx.BC.cardRegionPrefix(id)
					local frameKey = region and REGION_FRAME[region]
					local frameId = frameKey and ctx.AssetIds[frameKey]
					if frameId then
						local border = Instance.new("ImageLabel")
						border.Name = "RegionCardFrame"
						border.Size = UDim2.fromScale(1, 1)
						border.BackgroundTransparency = 1
						border.Image = "rbxassetid://" .. tostring(frameId)
						border.Parent = tile
					end
					local nm = newLabel(tile, if owned > 0 then d.name else "???", 16, Color3.fromRGB(255, 237, 188), true)
					nm.Position = UDim2.new(0, 5, CardTheme.artHeight, 0)
					nm.Size = UDim2.new(1, -10, 1 - CardTheme.artHeight, -4)
					nm.BackgroundColor3 = CardTheme.leather
					nm.BackgroundTransparency = 0.12
					nm.TextScaled = true
					local lim = Instance.new("UITextSizeConstraint")
					lim.MaxTextSize = 18
					lim.MinTextSize = 12
					lim.Parent = nm
					if owned > 0 then
						local badge = newLabel(tile, tostring(if ctx.BC.Specials[id] then "★" else d.power + tier - 1), 15, Color3.fromRGB(255, 232, 170), true)
						badge.Position = UDim2.fromOffset(6, 6)
						badge.Size = UDim2.fromOffset(26, 26)
						badge.BackgroundTransparency = 0
						badge.BackgroundColor3 = CardTheme.inset
						corner(badge, 13)
						local own = newLabel(tile, "×" .. owned, 12, Color3.fromRGB(250, 240, 215), true)
						own.AnchorPoint = Vector2.new(1, 0)
						own.Position = UDim2.new(1, -6, 0, 6)
						own.Size = UDim2.fromOffset(30, 20)
						own.BackgroundTransparency = 0.2
						own.BackgroundColor3 = CardTheme.panel
						corner(own, 6)
						if (want[id] or 0) > 0 then
							local dk = newLabel(tile, "덱 " .. want[id], 11, Color3.fromRGB(20, 40, 20), true)
							dk.AnchorPoint = Vector2.new(0, 1)
							dk.Position = UDim2.new(0, 6, 0.7, -4)
							dk.Size = UDim2.fromOffset(38, 18)
							dk.BackgroundTransparency = 0
							dk.BackgroundColor3 = Color3.fromRGB(150, 225, 150)
							corner(dk, 6)
						end
						if tier == 3 then -- 금 카드: 빛이 지나간다
							local shine = Instance.new("UIGradient")
							shine.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
							shine.Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1),
								NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
							})
							shine.Rotation = 25
							shine.Offset = Vector2.new(-1, 0)
							shine.Parent = img
							local shineTween = TweenService:Create(shine, TweenInfo.new(2.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1, false, 1.2), { Offset = Vector2.new(1, 0) })
							tile.Destroying:Once(function()
								shineTween:Cancel()
								shineTween:Destroy()
							end)
							shineTween:Play()
						end
					end
					tile.Activated:Connect(function() Sfx.play("sfx_ui_select", 0.5, 1, "sfx_click") showDetail(ctx, id) end)
				end
			end
		end
		renderedCount = shown
		if n > state.page * PAGE then
			local more = Instance.new("TextButton")
			moreButton = more
			more.Text = string.format("더 보기 (%d장 더)", n - state.page * PAGE)
			more.LayoutOrder = 100000
			more.BackgroundColor3 = Color3.fromRGB(60, 80, 100)
			more.TextColor3 = Color3.fromRGB(250, 240, 215)
			more.Font = Enum.Font.GothamBold
			more.TextSize = 14
			more.BorderSizePixel = 0
			more.Parent = grid
			corner(more, 8)
			more.Activated:Connect(function() Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn") state.page += 1 rebuild(true) end)
		elseif n == 0 then
			local e = newLabel(grid, "이 분류에는 아직 카드가 없어요", 14)
			e.Size = UDim2.fromOffset(300, 30)
		end
	end

	local chipBtns = {}
	local function paintChips()
		for fid, b in chipBtns do
			b.BackgroundColor3 = if fid == state.filter then Color3.fromRGB(214, 160, 70) else Color3.fromRGB(58, 52, 60)
		end
	end
	for i, f in FILTERS do
		local b = Instance.new("TextButton")
		b.Text = f.text
		b.Size = UDim2.new(0, 14 * #f.text / 3 + 52, 1, -4)
		b.LayoutOrder = i
		b.TextColor3 = Color3.fromRGB(250, 240, 215)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 14
		b.BorderSizePixel = 0
		b.Parent = chips
		corner(b, 15)
		chipBtns[f.id] = b
		b.Activated:Connect(function()
			if state.filter == f.id and state.page == 1 and renderedFilter == f.id then return end
			Sfx.play("sfx_card_page", 0.5, 1, "sfx_book_turn")
			state.filter, state.page = f.id, 1
			paintChips()
			rebuild()
		end)
	end
	paintChips()
	rebuild()
	return box
end

Gallery.showDetail = showDetail

return Gallery

--!nonstrict
-- 내 카드 갤러리: 퀸트식 카드 타일 격자 + 큰 카드 보기. (표시만 다룬다 — 덱 규칙·저장은 CardBook/서버가 그대로 맡는다)
-- 타일: 그림·이름·점수 동그라미·보유 수·동은금 테두리. 금 카드는 은은히 반짝이고, 큰 카드 그림은 천천히 움직인다.
local TweenService = game:GetService("TweenService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local CardTheme = require(script.Parent:WaitForChild("CardTheme"))
local CardBattleInspect = require(script.Parent:WaitForChild("CardBattleInspect"))
local CardSymbols = require(script.Parent:WaitForChild("CardSymbols"))
local ArtworkDisplay = require(script.Parent:WaitForChild("CardArtworkDisplay"))({
	Instance = Instance, Vector2 = Vector2, UDim2 = UDim2, Color3 = Color3,
	Enum = Enum, UDim = UDim, task = task,
})

local Gallery = {}

local TIER_COLOR = { Color3.fromRGB(176, 112, 62), Color3.fromRGB(196, 202, 212), Color3.fromRGB(238, 196, 84) }
local CONT_NAME = { eu = "유럽", ea = "동아시아", me = "중동", nw = "신대륙", af = "아프리카", sa = "동남아", lo = "중립" }
-- [지역 카드] 전투판과 덱 편집기가 공유하는 자산 키, 실제 카드 ID는 유지.
local REGION_FRAME = CardTheme.regionFrames
local FILTERS = {
	{ id = "owned", text = "보유" },
	{ id = "all", text = "전체" },
	{ id = "hero", text = "영웅" },
	{ id = "special", text = "특수" },
	{ id = "eu", text = "유럽" }, { id = "ea", text = "동아시아" }, { id = "me", text = "중동" },
	{ id = "nw", text = "신대륙" }, { id = "af", text = "아프리카" }, { id = "sa", text = "동남아" }, { id = "lo", text = "중립" },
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
	local acquisition = ctx.acquisition and ctx.acquisition(id)
	if acquisition then return acquisition.text end
	local CB, BC = ctx.CB, ctx.BC
	local prefix = BC.cardRegionPrefix(id)
	if prefix == "lo" then
		return "획득 · 탐험 / 의뢰 / 보물상자 / 두목 격파"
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
				return "획득 · " .. table.concat(out, " / ")
			end
		end
	end
	if prefix and CONT_NAME[prefix] and CB.isBasicReward(id) then
		return "획득 · " .. CONT_NAME[prefix] .. " 기본 지급"
	end
	return "획득 · 특별 보상"
end

local function inFilter(ctx, id, d, f, owned)
	if f == "owned" then return owned > 0 end
	if f == "all" then return true end
	if f == "hero" then return d.hero == true end
	if f == "special" then return ctx.BC.Specials[id] ~= nil end
	return ctx.BC.cardRegionPrefix(id) == f
end

-- Match BoardingCards rules. Labels describe triggers and targets, not flavour dialogue.
local STANDARD_ABILITY = {
	armor = { "장갑", "지속", "날씨 감점 무효." },
	bond = { "결속", "지속", "같은 열의 동일 카드 수 × 전투력. 최대 3배." },
	morale = { "사기", "지속", "같은 열의 다른 일반 아군 +1. 동아시아는 +2." },
	spy = { "첩자", "배치", "카드 2장 드로우. 신대륙은 3장." },
	medic = { "치료", "배치", "버린 일반 유닛 중 전투력이 가장 높은 1장 부활." },
	snipe = { "저격", "배치", "상대 최강 열이 10점 이상이면 그 열의 최강 일반 유닛 제거." },
	quixote = { "돌격", "배치", "상대 전열 최강 일반 유닛 −2. 적 풍차 우선. 아군 로시난테가 있으면 −3." },
	windmill = { "돌격 유인", "지속", "상대 돈키호테의 돌격을 이 카드로 유도." },
	rocinante = { "로시난테", "지속", "아군 돈키호테의 돌격 피해 +1." },
}

local STARTER_NAME = {
	armadaGalleon = "연쇄포격", coverFire = "엄호 사격", survey = "정찰", pierce = "관통",
	evacuate = "후송", raid = "습격", bombard = "포격", reinforce = "증원", vanguard = "선봉",
	rearGuard = "후위 엄호", rally = "집결", mobilize = "기동",
}
local SPECIAL_NAME = { clear = "날씨 제거", wind = "순풍", weather = "날씨", horn = "뿔피리",
	scorch = "소각", decoy = "회군" }
local PHASE = { ["낼 때"] = "배치", ["배치"] = "배치", ["턴 시작"] = "턴 시작",
	["매 내 턴 시작"] = "내 턴 시작", ["내 턴 시작"] = "내 턴 시작", ["다음 내 턴 시작"] = "다음 내 턴 시작",
	["라운드 시작"] = "라운드 시작", ["라운드 종료"] = "라운드 종료" }

local function splitRule(raw)
	local colon = raw:find(":", 1, true)
	local separator = 1
	if not colon then colon, separator = raw:find("：", 1, true), #"：" end
	if not colon then return "", raw end
	local timing = raw:sub(1, colon - 1)
	local known = PHASE[timing]
	if not known and not timing:find("때", 1, true) and not timing:find("라운드", 1, true) then return "", raw end
	return known or timing, (raw:sub(colon + separator):gsub("^%s+", ""))
end

local function combatRule(ctx, id, d)
	local BC = ctx.BC
	local summary = STANDARD_ABILITY[d.ability]
	local role = d.starterRole and BC.StarterText[d.starterRole]
	local symbol = BC.cardAbilitySymbol(d)
	local lane = if d.special then nil else BC.lane(d)
	local placement = if d.ability == "spy" or d.ability == "defect" or d.ability == "feigned" then "배치 · 상대 열"
		elseif lane == "melee" then "배치 · 아군 전열" elseif lane == "ranged" then "배치 · 아군 후열" else ""
	local label, trigger, body = "고유 능력 없음", "", "배치한 열에 전투력 합산."
	if summary then
		label, trigger, body = summary[1], summary[2], summary[3]
	elseif d.special or d.ability or d.cause or d.fuse or d.refuteKind then
		label = if d.special then (SPECIAL_NAME[d.special] or "전술")
			elseif d.cause then "연쇄" elseif d.fuse then "합치기" elseif d.refuteKind then "반증" else "고유 능력"
		trigger, body = splitRule(d.text or "")
		if d.special and trigger == "" then trigger = "사용" end
		if d.special == "weather" then
			local target = if BC.lane(d) == "melee" then "전열" else "후열"
			body = "양쪽 " .. target .. " 전투력 1점 적용. 영웅·날씨 면역 제외."
		end
		local function cardName(key)
			local linked = BC.Units[key] or BC.Specials[key]
			return if linked then linked.name else key
		end
		if d.cause then
			local chain = "아군 " .. cardName(d.cause) .. " 배치 중 +2."
			body = if body ~= "" then body .. "\n" .. chain else chain
		elseif d.fuse then
			local fuse = cardName(d.fuse[1]) .. " + " .. cardName(d.fuse[2]) .. " 합체 시 +3. 배치 횟수 제외."
			body = if body ~= "" then body .. "\n" .. fuse else fuse
		end
		if body == "" then body = CardTheme.cardLine(d, lane, d.power) end
	elseif role then
		label = STARTER_NAME[d.starterRole] or "진영 특성"
		trigger, body = splitRule(role[1])
	elseif d.hero then
		label, trigger, body = "영웅", "지속", "날씨·소각 면역."
	elseif d.archiveOnly then
		label, body = "기록 카드", "전투 편성 불가."
	end
	if role and (summary or d.ability or d.cause or d.fuse) then
		local phase, effect = splitRule(role[1])
		body = (if phase ~= "" then phase .. ": " else "") .. effect .. "\n" .. body
	end
	if d.row == nil and not d.special then placement = "" end
	return label, trigger, body, placement, symbol
end

-- 큰 카드 보기 (창 위에 띄운다)
local function showDetail(ctx, id, readOnly, deckActions)
	local old = ctx.overlay:FindFirstChild("CardDetail")
	if old then old:Destroy() end
	if not id then return end
	local book, want = ctx.getBook(), ctx.getWant()
	local leader = deckActions and deckActions.leader
	local d = if leader then leader.def else ctx.CB.def(id)
	if not d then return end
	local owned = book.owned[id] or 0
	local tier = book.tier[id] or 1
	local presentation = deckActions and deckActions.presentation
	local grayscale = if presentation then presentation.unowned else not leader and owned == 0
	local encounterOnly = presentation and presentation.status == "전투 전용"
	local hasActions = not leader and not grayscale and owned > 0 and not readOnly
	local extraActions = hasActions and deckActions and deckActions.extra or nil

	local shade = Instance.new("TextButton")
	shade.Name = "CardDetail"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.AutoLocalize = true
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(4, 9, 12)
	shade.BackgroundTransparency = 0.17
	shade.BorderSizePixel = 0
	shade.ZIndex = 50
	shade.Parent = ctx.overlay
	shade.Activated:Connect(function() showDetail(ctx, nil) end)

	local card = Instance.new("Frame")
	card.Name = "CardFocusSurface"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.ZIndex = 51
	card.Parent = shade
	local frame = Instance.new("Frame")
	frame.Name = "CenteredCardArtwork"
	frame.Active = true
	frame.BackgroundColor3 = CardTheme.inset
	frame.ClipsDescendants = true
	frame.BorderSizePixel = 0
	frame.ZIndex = 52
	frame.Parent = card
	corner(frame, 8)
	local key, unavailable
	if leader then key = (ctx.leaderArtKey and ctx.leaderArtKey(id) or "CardArt/leader_" .. id)
	else key, unavailable = ctx.artKey(d) end
	local exactArt = key and ctx.AssetIds[key]
	local region = if leader then leader.culture else ctx.BC.cardRegionPrefix(id)
	if grayscale then
		local outline = Instance.new("UIStroke")
		outline.Color, outline.Thickness, outline.Parent = Color3.fromRGB(142, 142, 142), 1.5, frame
		frame.BackgroundColor3 = Color3.fromRGB(29, 29, 29)
		local kind = if leader then "leader" elseif d.special then "tactic" else "unit"
		local art = CardTheme.addMonochromeFace(frame, ctx.AssetIds, kind, id, key, region, if leader or d.special then nil else d.power, 52)
		ArtworkDisplay.observe(frame, art, if exactArt then "grayscale" else unavailable, 56)
	else
		local art = CardTheme.addOriginalFace(frame, ctx.AssetIds, exactArt, region, if owned > 0 and not leader then tier else nil,
			if leader then nil else CardTheme.displayedPower(ctx.BC, book, id, d), 52)
		ArtworkDisplay.observe(frame, if exactArt then art else nil, unavailable, 56)
	end
	local sink = Instance.new("TextButton")
	sink.Name, sink.BackgroundTransparency, sink.Text = "ArtworkClickShield", 1, ""
	sink.AutoButtonColor, sink.ZIndex, sink.Size, sink.Parent = false, 56, UDim2.fromScale(1, 1), frame

	local heading = newLabel(card, d.name, 24, CardTheme.cream, true)
	heading.Name, heading.Font, heading.ZIndex = "CardFocusCardName", Enum.Font.Antique, 55
	heading.TextXAlignment, heading.TextScaled = Enum.TextXAlignment.Left, true
	local headingLimit = Instance.new("UITextSizeConstraint")
	headingLimit.MinTextSize, headingLimit.MaxTextSize, headingLimit.Parent = 14, 42, heading
	local availability = newLabel(card, if presentation and presentation.status then presentation.status else "미보유", 14,
		Color3.fromRGB(214, 214, 214), true)
	availability.Name, availability.Visible, availability.ZIndex = "CardFocusAvailability", grayscale, 55
	availability.TextXAlignment = Enum.TextXAlignment.Left
	local right = Instance.new("ScrollingFrame")
	right.Name = "CardFocusRecords"
	right.Active = true
	right.BorderSizePixel = 0
	right.ScrollBarThickness = 5
	right.AutomaticCanvasSize = Enum.AutomaticSize.Y
	right.CanvasSize = UDim2.new()
	right.BackgroundColor3 = CardTheme.leather
	right.ScrollingDirection = Enum.ScrollingDirection.Y
	right.ZIndex = 57
	right.Visible = false
	right.Parent = card
	corner(right, 8)
	local rulePadding = Instance.new("UIPadding")
	rulePadding.PaddingLeft, rulePadding.PaddingRight = UDim.new(0, 14), UDim.new(0, 12)
	rulePadding.PaddingTop, rulePadding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	rulePadding.Parent = right
	local ruleOutline = Instance.new("UIStroke")
	ruleOutline.Color, ruleOutline.Thickness, ruleOutline.Parent = CardTheme.brass, 1.5, right

	local ability = Instance.new("ScrollingFrame")
	ability.Name = "CardFocusVisibleAbility"
	ability.Active = true
	ability.BackgroundTransparency = 1
	ability.BorderSizePixel = 0
	ability.ScrollBarThickness = 4
	ability.ScrollBarImageColor3 = CardTheme.brass
	ability.AutomaticCanvasSize = Enum.AutomaticSize.Y
	ability.ScrollingDirection = Enum.ScrollingDirection.Y
	ability.CanvasSize = UDim2.new()
	ability.ZIndex = 54
	ability.Parent = card
	local abilityPad = Instance.new("UIPadding")
	abilityPad.PaddingRight = UDim.new(0, 8)
	abilityPad.PaddingBottom = UDim.new(0, 9)
	abilityPad.Parent = ability
	local abilityFlow = Instance.new("UIListLayout")
	abilityFlow.SortOrder, abilityFlow.Padding, abilityFlow.Parent = Enum.SortOrder.LayoutOrder, UDim.new(0, 7), ability

	local ruleCard
	if leader then
		ruleCard = { id = id }
	else
		ruleCard = table.clone(d)
		ruleCard.id = id
	end
	local _, trigger, baseCopy, placement = combatRule(ctx, id, d)
	if leader then trigger, baseCopy, placement = "", "", "" end
	local timing = if trigger ~= "" and trigger ~= "사용" then trigger else nil
	local copy = {}
	for code, item in STANDARD_ABILITY do copy[code] = item[3] end
	local model = CardBattleInspect.describe(ruleCard, { leader = leader and d, timing = timing, abilityCopy = copy,
		fallbackDescription = if d.knowledge then (d.text or baseCopy) else nil })
	local visibleText = {}
	local function ruleRow(order, rawText, glyph, style)
		if not rawText or rawText == "" then return end
		local item = Instance.new("Frame")
		item.BackgroundTransparency, item.AutomaticSize = 1, Enum.AutomaticSize.Y
		item.Size, item.LayoutOrder, item.ZIndex, item.Parent = UDim2.new(1, -2, 0, 25), order, 55, ability
		local icon = CardTheme.addDetailGlyph(item, ctx.AssetIds, glyph, 24, 56)
		local indent = if style == "quote" or style == "placement" then 0 else 32
		if icon then icon.Position = UDim2.fromOffset(0, 1) end
		local color = if style == "trigger" then CardTheme.gold elseif style == "quote" then Color3.fromRGB(193, 172, 138)
			elseif style == "effect" then CardTheme.cream else Color3.fromRGB(223, 209, 178)
		local label = newLabel(item, rawText, 15, color, style == "effect" or style == "trigger")
		label.Position, label.Size = UDim2.fromOffset(indent, 0), UDim2.new(1, -indent - 3, 0, 0)
		label.AutomaticSize, label.TextXAlignment, label.TextYAlignment = Enum.AutomaticSize.Y, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
		label.ZIndex = 56
		if style == "quote" then label.RichText = true end
		table.insert(visibleText, { label = label, style = style })
	end
	local ruleNumber = 0
	if model.timing then
		ruleNumber += 1
		ruleRow(ruleNumber, if model.timing == "배치" then "배치 카드" else model.timing, model.timingGlyph, "trigger")
	end
	for _, section in model.sections do
		ruleNumber += 1
		ruleRow(ruleNumber, (if section.heading then section.heading .. " · " else "") .. section.text, section.glyph, section.tone)
	end
	if ruleNumber == 0 and baseCopy ~= "" then ruleNumber += 1; ruleRow(ruleNumber, baseCopy, nil, "effect") end
	if placement ~= "" and id ~= "eu_55" then
		ruleNumber += 1
		ruleRow(ruleNumber, placement, nil, "placement")
	end
	local written = ctx.BC.CardLines[id]
	local spoken = written and written[1]
	if spoken and spoken ~= "" then
		local escaped = spoken:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		ruleRow(ruleNumber + 1, "<i>“" .. escaped .. "”</i>", nil, "quote")
	end

	local row = Instance.new("Frame")
	row.Name = "CardFocusControls"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -8)
	row.Size = UDim2.new(1, -24, 0, 44)
	row.Visible = false
	row.ZIndex = 58
	row.Parent = card
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 6)
	rl.HorizontalFlex = Enum.UIFlexAlignment.Fill
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row
	local function layoutDetail()
		local viewport = shade.AbsoluteSize
		if viewport.X <= 0 or viewport.Y <= 0 then return end
		local footer = if row.Visible then 60 else 17
		local landscape = viewport.X >= 520 and viewport.X >= viewport.Y * 1.12
		local start = if landscape then math.max(12, math.floor(viewport.X * 0.183)) else 12
		local gap = if landscape then math.max(12, math.floor(viewport.X * 0.04)) else 10
		local railW = if landscape then math.max(1, math.min(math.floor(viewport.X * 0.36), 610)) else math.max(1, viewport.X - 31)
		local maxHeight = math.max(1, if landscape then math.min(viewport.Y - footer - 35, math.floor(viewport.Y * 0.77)) else viewport.Y - footer - math.floor(viewport.Y * 0.48))
		local height = math.min(maxHeight, if landscape then math.max(1, (viewport.X - start - railW - gap - 26) / CardTheme.cardRatio) else (viewport.X - 28) / CardTheme.cardRatio, 720)
		local width = math.max(1, math.floor(height * CardTheme.cardRatio))
		local artTop = if landscape then math.max(8, math.floor((viewport.Y - footer - height) * 0.42)) else 12
		frame.Size, frame.Position = UDim2.fromOffset(width, math.floor(height)), if landscape then UDim2.fromOffset(start, artTop) else UDim2.new(0.5, -width / 2, 0, artTop)
		local textLeft = if landscape then start + width + gap else math.floor((viewport.X - railW) / 2)
		local titleTop = if landscape then math.max(9, artTop - 12) else artTop + math.floor(height) + 6
		local titleHeight = math.clamp(math.floor(viewport.Y * 0.094), 30, 68)
		heading.Position, heading.Size = UDim2.fromOffset(textLeft, titleTop), UDim2.fromOffset(railW, titleHeight)
		availability.Position, availability.Size = UDim2.fromOffset(textLeft, titleTop + titleHeight), UDim2.fromOffset(railW, 20)
		local rulesTop = titleTop + titleHeight + (if landscape then 8 else 4) + (if grayscale then 21 else 0)
		ability.Position, ability.Size = UDim2.fromOffset(textLeft, rulesTop), UDim2.fromOffset(railW, math.max(1, viewport.Y - footer - rulesTop - 10))
		local font = math.clamp(math.floor(viewport.Y * 0.044), 13, 26)
		for _, item in visibleText do
			item.label.TextSize = if item.style == "effect" then font elseif item.style == "trigger" then math.max(13, font - 1) else math.max(12, font - 3)
		end
		local controlsWidth = math.max(1, math.min(viewport.X - 18, if hasActions then 695 else 186))
		right.AnchorPoint = Vector2.new(0.5, 1)
		right.Position = UDim2.new(0.5, 0, 1, -footer)
		right.Size = UDim2.fromOffset(math.max(1, math.min(viewport.X - 18, 695)), math.max(1, math.min(math.floor(viewport.Y * 0.54), 320)))
		row.Size = UDim2.fromOffset(controlsWidth, 44)
	end
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutDetail)
	row:GetPropertyChangedSignal("Visible"):Connect(layoutDetail)
	layoutDetail()

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 5)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = right
	local title = newLabel(right, d.name, 20, CardTheme.cream, true)
	title.Size = UDim2.new(1, -8, 0, 28)
	title.AutomaticSize = Enum.AutomaticSize.Y
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 56
	title.LayoutOrder = 1
	local kind = if leader then "지도자" elseif ctx.BC.Specials[id] then "전술" else "유닛"
	local rarity = if not leader and ctx.BC.collectionRarity then ctx.BC.collectionRarity(id) or d.rarity else nil
	local grade = rarity and ctx.BC.CollectionRarityNames[rarity]
	if grade then kind = grade .. " · " .. kind end
	local info = newLabel(right, kind .. (if d.category then " · " .. d.category else "") .. (if leader then string.format("\n보급 +%d", d.provision or 0) else string.format("\n보유 %d장 · 덱 %d장", owned, want[id] or 0)), 14, Color3.fromRGB(235, 220, 185))
	info.Size = UDim2.new(1, 0, 0, 40)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.ZIndex = 56
	info.LayoutOrder = 2
	local src = newLabel(right, if leader then "" elseif encounterOnly then "전투 전용 · 획득과 편성 대상 아님" else Gallery.sourceText(ctx, id), 13, Color3.fromRGB(180, 200, 220))
	src.Size = UDim2.new(1, -6, 0, 0)
	src.AutomaticSize = Enum.AutomaticSize.Y
	local story = ctx.BC.StorySeries[id]
	local lore = if story then story[1] else d.lore
	if lore then
		local history = newLabel(right, "기록 · " .. lore, 15, CardTheme.cream)
		history.Size = UDim2.new(1, -8, 0, 0)
		history.AutomaticSize = Enum.AutomaticSize.Y
		history.TextXAlignment = Enum.TextXAlignment.Left
		history.LayoutOrder, history.ZIndex = 4, 56
	end
	src.TextXAlignment = Enum.TextXAlignment.Left
	src.TextYAlignment = Enum.TextYAlignment.Top
	src.ZIndex = 56
	src.LayoutOrder = 6
	local up = not leader and ctx.CB.upgradeInfo(book, id) or nil
	if up and owned > 0 and not readOnly then
		local u = newLabel(right, string.format("강화 → %s: 같은 카드 %d장+1 보유, %d코인", ctx.CB.TIER_NAME[tier + 1], up.copies, up.coins), 13, Color3.fromRGB(240, 210, 130))
		u.Size = UDim2.new(1, 0, 0, 36)
		u.TextXAlignment = Enum.TextXAlignment.Left
		u.ZIndex = 56
		u.LayoutOrder = 7
	end
	local actionIndex = 0
	local function btn(label, color, enabled, fn, finish)
		local b = Instance.new("TextButton")
		b.Text = label
		b.Size = UDim2.new(0, 0, 1, 0)
		b.TextWrapped = true
		b.TextScaled = true
		b.Active = enabled
		b.Interactable = enabled
		b.AutoButtonColor = enabled
		b.BackgroundColor3 = color
		b.BackgroundTransparency = if enabled then 0 else 0.6
		b.TextColor3 = Color3.fromRGB(250, 240, 215)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 15
		b.BorderSizePixel = 0
		b.ZIndex = 56
		actionIndex += 1
		b.LayoutOrder = actionIndex
		b.Parent = row
		corner(b, 6)
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = CardTheme.brass
		edge.Transparency = if enabled then 0.2 else 0.65
		edge.Parent = b
		local buttonKey = if enabled then (finish or "ui_button_ink") else "ui_button_grey"
		local buttonImage = ctx.AssetIds["CardArt/" .. buttonKey]
		local measured = b
		if buttonImage then
			b.BackgroundTransparency = 1
			b.TextTransparency = 1
			edge.Transparency = 0.75
			local artwork = Instance.new("ImageLabel")
			artwork.Name = "ExistingCardButtonArtwork"
			artwork.BackgroundTransparency = 1
			artwork.Size = UDim2.fromScale(1, 1)
			artwork.Image = "rbxassetid://" .. tostring(buttonImage)
			artwork.ImageTransparency = if enabled then 0 else 0.18
			artwork.ScaleType = Enum.ScaleType.Stretch
			artwork.ZIndex = 57
			artwork.Parent = b
			local pale = buttonKey == "ui_button_gold" or buttonKey == "ui_button_paper"
			local caption = newLabel(b, b.Text, 15, if pale then CardTheme.ink else CardTheme.cream, true)
			caption.Size = UDim2.new(1, -14, 1, -8)
			caption.Position = UDim2.fromOffset(7, 4)
			caption.TextScaled = true
			caption.ZIndex = 58
			b:GetPropertyChangedSignal("Text"):Connect(function() caption.Text = b.Text end)
			measured = caption
		end
		local fitText = Instance.new("UITextSizeConstraint")
		fitText.MinTextSize, fitText.MaxTextSize = 10, 15
		fitText.Parent = measured
		if enabled then b.Activated:Connect(fn) end
		return b
	end
	local rulesToggle
	rulesToggle = btn("획득·기록", CardTheme.panel, true, function()
		right.Visible = not right.Visible
		rulesToggle.Text = if right.Visible then "기록 닫기" else "획득·기록"
	end, "ui_button_paper")
	rulesToggle.Name = "CardFocusRulesToggle"
	local acquisition = not leader and not encounterOnly and ctx.acquisition and ctx.acquisition(id)
	if acquisition and acquisition.jump then
		local sourceButton = btn("항로 보기",CardTheme.panel,true,function()
			showDetail(ctx,nil)
			acquisition.jump()
		end,"ui_button_paper")
		sourceButton.Name = "CardFocusAcquisitionRoute"
	end
	if hasActions then
		local routedAdd = deckActions and deckActions.add
		local canAdd = if routedAdd then routedAdd.enabled ~= false else not d.archiveOnly and (want[id] or 0) < owned
		btn("+ 덱에 넣기", Color3.fromRGB(45, 86, 64), canAdd, function()
			Sfx.play("sfx_ui_confirm", 0.5, 1, "sfx_click")
			if routedAdd then showDetail(ctx, nil); routedAdd.run()
			else ctx.onWant(id, 1); showDetail(ctx, id, readOnly, deckActions) end
		end, "ui_button_green")
		btn("− 덱에서 빼기", Color3.fromRGB(113, 54, 43), (want[id] or 0) > 0, function()
			Sfx.play("sfx_click", 0.5, 0.9)
			ctx.onWant(id, -1)
			showDetail(ctx, id, readOnly, deckActions)
		end)
		btn("강화", Color3.fromRGB(150, 118, 40), up ~= nil and owned >= up.copies + 1, function()
			Sfx.play("sfx_card_coin", 0.7, 1, "sfx_coin")
			ctx.onUpgrade(id)
			showDetail(ctx, nil)
		end, "ui_button_gold")
		for _, action in extraActions or {} do
			btn(action.label, action.color, action.enabled ~= false, function()
				showDetail(ctx, nil)
				action.run()
			end, "ui_button_green")
		end
	end
	local close = Instance.new("TextButton")
	close.Text = "×"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(44, 44)
	close.BackgroundColor3 = Color3.fromRGB(17, 26, 28)
	close.BackgroundTransparency = 0.09
	close.BorderSizePixel = 0
	corner(close, 22)
	local closeEdge = Instance.new("UIStroke")
	closeEdge.Color, closeEdge.Parent = CardTheme.brass, close
	close.TextColor3 = Color3.fromRGB(250, 236, 200)
	close.TextSize = 20
	close.Font = Enum.Font.GothamBold
	close.ZIndex = 58
	close.Parent = card
	close.Activated:Connect(function() showDetail(ctx, nil) end)
	local manage = Instance.new("TextButton")
	manage.Name, manage.Text = "OpenCardActions", if hasActions then "카드 관리" elseif encounterOnly then "기록" else "획득·기록"
	manage.AnchorPoint, manage.Position, manage.Size = Vector2.new(1, 1), UDim2.new(1, -9, 1, -8), UDim2.fromOffset(98, 43)
	manage.TextColor3, manage.BackgroundColor3 = CardTheme.cream, CardTheme.inset
	manage.Font, manage.TextSize = Enum.Font.GothamBold, 13
	manage.BorderSizePixel, manage.ZIndex, manage.Parent = 0, 60, card
	corner(manage, 7)
	local manageAsset = ctx.AssetIds["CardArt/ui_button_ink"]
	if manageAsset then
		manage.TextTransparency, manage.BackgroundTransparency = 1, 1
		local face = Instance.new("ImageLabel")
		face.BackgroundTransparency, face.Size = 1, UDim2.fromScale(1, 1)
		face.Image, face.ZIndex, face.Parent = "rbxassetid://" .. tostring(manageAsset), 61, manage
		local label = newLabel(manage, manage.Text, 13, CardTheme.cream, true)
		label.Size, label.ZIndex = UDim2.fromScale(1, 1), 62
	end
	manage.Visible = not leader
	if hasActions and deckActions and deckActions.quick then
		row.Visible = true
		manage.Visible = false
	end
	manage.Activated:Connect(function()
		if hasActions then
			row.Visible = not row.Visible
			manage.Position = if row.Visible then UDim2.new(1, -9, 1, -58) else UDim2.new(1, -9, 1, -8)
			if not row.Visible then right.Visible = false end
		else
			right.Visible = not right.Visible
		end
	end)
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
					local tierRim = CardTheme.applyTierFrame(tile, ctx.AssetIds, if owned > 0 then tier else nil, 2)
					local region = ctx.BC.cardRegionPrefix(id)
					local collectionFrame = region and CardTheme.collectionFrames[region]
					local frameKey = region and REGION_FRAME[region]
					local frameId = (collectionFrame and ctx.AssetIds[collectionFrame]) or (frameKey and ctx.AssetIds[frameKey])
					if frameId then
						local border = Instance.new("ImageLabel")
						border.Name = "RegionCardFrame"
						local inset = if tierRim then 0.018 else 0
						border.Position = UDim2.fromScale(inset, inset)
						border.Size = UDim2.fromScale(1 - inset * 2, 1 - inset * 2)
						border.ZIndex = 3
						border.BackgroundTransparency = 1
						border.Image = "rbxassetid://" .. tostring(frameId)
						border.Parent = tile
					end
					local nm = newLabel(tile, if owned > 0 then d.name else "???", 16, Color3.fromRGB(255, 237, 188), true)
					nm.Position = UDim2.new(0, 5, CardTheme.artHeight, 0)
					nm.Size = UDim2.new(1, -10, 1 - CardTheme.artHeight, -4)
					nm.BackgroundColor3 = CardTheme.leather
					nm.BackgroundTransparency = 0.12
					nm.ZIndex = 4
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

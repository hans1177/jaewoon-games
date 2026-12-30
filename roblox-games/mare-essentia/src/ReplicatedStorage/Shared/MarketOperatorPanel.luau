--!nonstrict
-- Content only for the existing full-screen trade book. The host owns its vertical tab and navigation.
-- This view never changes cargo, a listing or the wallet locally. It submits only the
-- operator actions; the exchange's ordinary reply redraws from server view.marketOperator.
local Panel = {}
local TOUCH = 48
local PAGE_SIZE = 8
local GOOD_ROW = 70
local MAX_INTEGER = 1000000000

local function whole(n, lo, hi)
	return type(n) == "number" and n == math.floor(n) and n >= lo and n <= hi
end

local function numberText(text)
	if type(text) ~= "string" or #text > 16 then return nil end
	local digits = text:match("^%s*(%d+)%s*$")
	if not digits then return nil end
	local n = tonumber(digits)
	return if whole(n, 1, MAX_INTEGER) then n else nil
end

local function validId(id)
	return type(id) == "string" and #id <= 64 and id:match("^[%w_%-]+$") ~= nil
end

local function clearContent(parent)
	for _, object in parent:GetChildren() do
		if object:IsA("GuiObject") then object:Destroy() end
	end
end

local function pages(total, requested)
	local count = math.max(1, math.ceil(total / PAGE_SIZE))
	return math.clamp(if whole(requested, 1, MAX_INTEGER) then requested else 1, 1, count), count
end

-- ui.makeButton is the existing parchment/bronze button factory. The host also
-- supplies its existing palette and optional approved item art resolver.
function Panel.build(parent, dto, ui)
	if type(dto) ~= "table" or type(ui) ~= "table" or type(ui.env) ~= "table" then return nil end
	local env = ui.env
	local Instance, Enum, UDim2, UDim, Vector2, task = env.Instance, env.Enum, env.UDim2, env.UDim, env.Vector2, env.task

	local function stack(parent, name, color, spacing, inset)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = UDim2.new(1, 0, 0, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.BackgroundTransparency = if color then 0 else 1
		if color then frame.BackgroundColor3 = color end
		frame.BorderSizePixel = 0
		if inset and inset > 0 then
			local padding = Instance.new("UIPadding")
			padding.PaddingLeft, padding.PaddingRight = UDim.new(0, inset), UDim.new(0, inset)
			padding.PaddingTop, padding.PaddingBottom = UDim.new(0, inset), UDim.new(0, inset)
			padding.Parent = frame
		end
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, spacing or 6)
		layout.Parent = frame
		frame.Parent = parent
		return frame
	end

	local function label(parent, text, color, size, bold, order)
		local node = Instance.new("TextLabel")
		node.BackgroundTransparency = 1
		node.Size = UDim2.new(1, 0, 0, 0)
		node.AutomaticSize = Enum.AutomaticSize.Y
		node.Text = text
		node.TextColor3 = color
		node.TextSize = size
		node.TextWrapped = true
		node.TextXAlignment = Enum.TextXAlignment.Left
		node.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
		node.LayoutOrder = order
		node.Parent = parent
		return node
	end

	local function fixed(parent, name, height, order)
		local row = Instance.new("Frame")
		row.Name = name
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, height)
		row.LayoutOrder = order
		row.Parent = parent
		return row
	end

	local color = ui.colors
	local memory = ui.state or {}
	local portId = dto.portId or ui.portId
	if memory.portId ~= portId then
		memory.portId = portId
		memory.selectedGoodId, memory.stockPage, memory.offerPage = nil, 1, 1
		memory.quantityDraft, memory.priceDraft = nil, nil
		memory.permitChoice, memory.permitPage, memory.permitStage = nil, 1, nil
	end
	local canSend = type(ui.onAction) == "function"
	local function coins(n)
		return if ui.formatCoins then ui.formatCoins(n) else tostring(n)
	end
	local function itemName(id, supplied)
		if type(supplied) == "string" and supplied ~= "" then return supplied end
		local named = if ui.goodName then ui.goodName(id) else nil
		return if type(named) == "string" and named ~= "" then named else id
	end

	local root = stack(parent, "MarketOperatorPanel", nil, 12)
	root.Size = UDim2.new(1, -6, 0, 0)
	local bindings = setmetatable({}, { __mode = "k" })
	local rerenderEditor

	local function refreshButtons()
		if not root.Parent then return end
		for button, permission in pairs(bindings) do
			if button.Parent then
				local enabled = permission() and memory.pending ~= true
				button.Interactable, button.Active, button.Selectable = enabled, enabled, enabled
				button.AutoButtonColor = enabled
				button.TextColor3 = if enabled then button:GetAttribute("OperatorInk") else color.cover
				button.BackgroundColor3 = if enabled then button:GetAttribute("OperatorFill") else color.paper
			end
		end
	end
	memory.refreshOperatorButtons = refreshButtons
	root.Destroying:Connect(function()
		if memory.refreshOperatorButtons == refreshButtons then memory.refreshOperatorButtons = nil end
	end)

	local statusNote
	local function request(action, payload)
		if not canSend or memory.pending or not root.Parent then return end
		memory.pending = true
		refreshButtons()
		-- Do not infer that the operation succeeded from a click, timed return or text change.
		local ok, result = pcall(ui.onAction, action, payload)
		memory.pending = false
		if memory.refreshOperatorButtons then memory.refreshOperatorButtons() end
		if root.Parent and statusNote then
			if not ok or type(result) ~= "table" then
				statusNote.Text = "서버 답변을 확인하지 못했어요. 장부를 다시 확인해 주세요."
				statusNote.Visible = true
			elseif result.ok == false and type(result.message) == "string" and result.message ~= "" then
				statusNote.Text = result.message
				statusNote.Visible = true
			end
		end
	end

	local function button(panel, text, tint, callback, order, enabled, size, selected)
		local b = ui.makeButton(panel, text, tint, size or UDim2.new(1, 0, 0, TOUCH), function()
			if enabled() then callback() end
		end, true, selected)
		b.LayoutOrder = order or 1
		b:SetAttribute("OperatorInk", b.TextColor3)
		b:SetAttribute("OperatorFill", b.BackgroundColor3)
		bindings[b] = enabled
		return b
	end

	-- Card art is the normal registered trade-good illustration, resolved by the host.
	-- An absent image leaves no placeholder or empty reserved thumbnail space.
	local function goodLine(parentPanel, goodId, name, detail, darkInk)
		local line = Instance.new("Frame")
		line.Name = "OperatorGoodLine"
		line.BackgroundTransparency = 1
		line.Size = UDim2.fromScale(1, 1)
		line.ZIndex = parentPanel.ZIndex + 3
		line.Active = false
		line.Parent = parentPanel
		local picture
		local id = if ui.goodArt then ui.goodArt(goodId) else nil
		if whole(id, 1, 9007199254740991) then
			picture = Instance.new("ImageLabel")
			picture.Name = "OperatorGoodArtwork"
			picture.BackgroundTransparency = 1
			picture.AnchorPoint = Vector2.new(0, 0.5)
			picture.Position = UDim2.new(0, 8, 0.5, 0)
			picture.Image = "rbxassetid://" .. tostring(id)
			picture.ScaleType = Enum.ScaleType.Fit
			picture.Active = false
			picture.ZIndex = line.ZIndex
			picture.Parent = line
		end
		local nameLabel = label(line, name, if darkInk then color.ink else color.text, 16, true, 1)
		nameLabel.Name = "OperatorGoodName"
		nameLabel.AutomaticSize = Enum.AutomaticSize.None
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Active = false
		nameLabel.ZIndex = line.ZIndex
		local detailLabel = label(line, detail, if darkInk then color.brown else color.text, 14, false, 2)
		detailLabel.Name = "OperatorGoodQuantity"
		detailLabel.AutomaticSize = Enum.AutomaticSize.None
		detailLabel.Active = false
		detailLabel.ZIndex = line.ZIndex
		local function fitGoodLine()
			local compact = line.AbsoluteSize.X > 0 and line.AbsoluteSize.X < 150
			local artSize = if compact then 28 else 42
			if picture then picture.Size = UDim2.fromOffset(artSize, artSize) end
			local inset = if picture then artSize + 15 else 8
			nameLabel.TextSize = if compact then 14 else 16
			nameLabel.Position = UDim2.fromOffset(inset, 4)
			nameLabel.Size = UDim2.new(1, -inset - 7, 0, 32)
			detailLabel.Position = UDim2.fromOffset(inset, 36)
			detailLabel.Size = UDim2.new(1, -inset - 7, 0, 32)
		end
		line:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGoodLine)
		fitGoodLine()
	end

	local function card(panel, name, order)
		local section = stack(panel, name, color.row, 7, 10)
		section.LayoutOrder = order
		if ui.corner then ui.corner(section, 8) end
		return section
	end

	local function pager(parent, order, current, total, navigate)
		if total <= 1 then return end
		local pageRow = fixed(parent, "OperatorPages", TOUCH, order)
		local prev = button(pageRow, "‹ 이전", color.paper, function() navigate(current - 1) end, 1,
			function() return current > 1 end, UDim2.new(0.36, -3, 1, 0))
		prev.Position = UDim2.fromScale(0, 0)
		local nextButton = button(pageRow, "다음 ›", color.paper, function() navigate(current + 1) end, 3,
			function() return current < total end, UDim2.new(0.36, -3, 1, 0))
		nextButton.AnchorPoint = Vector2.new(1, 0)
		nextButton.Position = UDim2.fromScale(1, 0)
		local info = label(pageRow, string.format("%d/%d", current, total), color.muted, 14, false, 2)
		info.AutomaticSize = Enum.AutomaticSize.None
		info.TextXAlignment, info.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
		local function fitPager()
			-- A narrow phone can leave very little width beside the original vertical rail.
			-- Stack the page controls instead of shrinking the touch targets below 48 pixels.
			local narrow = pageRow.AbsoluteSize.X < 150
			pageRow.Size = UDim2.new(1, 0, 0, if narrow then TOUCH * 2 + 26 else TOUCH)
			prev.Size = if narrow then UDim2.new(1, 0, 0, TOUCH) else UDim2.new(0.36, -3, 0, TOUCH)
			nextButton.Size = prev.Size
			nextButton.Position = if narrow then UDim2.new(1, 0, 0, TOUCH + 4) else UDim2.fromScale(1, 0)
			info.Position = if narrow then UDim2.fromOffset(0, TOUCH * 2 + 5) else UDim2.fromScale(0.36, 0)
			info.Size = if narrow then UDim2.new(1, 0, 0, 20) else UDim2.fromScale(0.28, 1)
		end
		pageRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPager)
		fitPager()
	end


	local function storyText(value)
		return if type(value) == "string" and value ~= "" then value else nil
	end

	local stage = dto.permitStage
	local previousStage = memory.permitStage
	memory.permitStage = stage
	local active = stage == "granted" and dto.isOpen == true
	if previousStage~=stage then memory.showOfferList=false end
	local choosing = stage == "audience" or stage == "licensed"
	local story = if type(ui.permitStory) == "table" then ui.permitStory else {}
	local npc = storyText(story.npc) or "상인 길드 담당자"
	local status = card(root, "OperatorStatus", 1)
	local title = if active then "교역소 운영 중"
		elseif stage == "invited" then storyText(story.title) or "교역소 운영권 의뢰"
		elseif stage == "audience" then "운영권 면담"
		elseif stage == "licensed" then "이 항구 지점 열기"
		elseif stage == "not_ready" then "교역소 운영 자격"
		elseif stage == "granted" then "교역소 운영 상태 확인 중"
		else "운영권 장부 확인 중"
	label(status, title, color.text, 20, true, 1)
	statusNote = label(status, storyText(dto.notice) or "", color.muted, 14, false, 2)
	statusNote.Visible = statusNote.Text ~= ""
	local slotsKnown = whole(dto.maxOutlets, 1, 5) and whole(dto.unlockedOutlets, 0, dto.maxOutlets)
		and whole(dto.outletCount, 0, dto.unlockedOutlets)
	local noFreeSlot = slotsKnown and dto.outletCount >= dto.unlockedOutlets
	local blockedBranch = stage == "licensed" and (dto.canOpen == false or noFreeSlot)
	local outletLines = {}
	if slotsKnown then
		table.insert(outletLines, string.format("운영 %d / 개방 %d / 최대 %d", dto.outletCount, dto.unlockedOutlets, dto.maxOutlets))
	end
	-- nextOutletXp is a total threshold, never an inferred remaining XP amount.
	if whole(dto.operatorXp, 1, MAX_INTEGER) and whole(dto.nextOutletXp, dto.operatorXp + 1, MAX_INTEGER) then
		table.insert(outletLines, string.format("다음 지점 경험치 · %s / %s", coins(dto.operatorXp), coins(dto.nextOutletXp)))
	end
	if #outletLines > 0 then label(status, table.concat(outletLines, "\n"), color.muted, 14, false, 3) end

	if not choosing or blockedBranch or previousStage ~= stage then
		memory.permitChoice, memory.permitPage = nil, 1
	end
	if stage == "not_ready" or (blockedBranch and not noFreeSlot and type(dto.eligibility) == "table") then
		local requirements = dto.eligibility
		local shown, order = false, 4
		local function condition(text, tint)
			label(status, text, tint or color.text, 15, false, order)
			shown = true
			order += 1
		end
		if type(requirements) == "table" then
			local homeRequired = requirements.requireHomeNation == true
			local inHomePort = requirements.homeNation == true
			local investmentRequired = requirements.requireContribution == true
			local paidKnown = whole(requirements.contribution, 0, MAX_INTEGER)
				and whole(requirements.requiredContribution, 1, MAX_INTEGER)
			local trustKnown = whole(requirements.trust, -MAX_INTEGER, MAX_INTEGER)
				and whole(requirements.requiredTrust, 0, MAX_INTEGER)
			local tradeKnown = whole(requirements.tradeUnits, 0, MAX_INTEGER)
				and whole(requirements.requiredTradeUnits, 0, MAX_INTEGER)
			local trustOrInvestment = requirements.requireHomeNation == false and requirements.requireContribution == false
				and paidKnown and trustKnown and tradeKnown
			if homeRequired then
				condition(if inHomePort then "본국 항구 조건 · 충족"
					elseif requirements.homeNation == false then "첫 운영권은 본국 항구에서만 받을 수 있어요."
					else "본국 항구 여부를 아직 확인하지 못했어요.")
			end
			if investmentRequired and paidKnown and trustKnown and tradeKnown then
				condition("정식 교역 실적과 국가 우호도, 직접 투자 조건을 모두 채워야 해요.", color.muted)
			elseif trustOrInvestment then
				condition("정식 교역은 필수예요. 국가 우호도와 직접 투자 중 하나도 충족해야 해요.", color.muted)
			end
			if tradeKnown then
				condition(string.format("이 항구 정식 교역 · %d / %d개", requirements.tradeUnits, requirements.requiredTradeUnits))
			end
			if trustKnown then
				condition(string.format("국가 우호도 · %d / %d점", requirements.trust, requirements.requiredTrust))
			end
			if paidKnown then
				condition(string.format("이 항구에 낸 투자금 · %s / %s코인",
					coins(requirements.contribution), coins(requirements.requiredContribution)))
			end
			if whole(requirements.development, 0, MAX_INTEGER) then
				condition(string.format("현재 항구 발전 · %d단계", requirements.development), color.muted)
			end
			-- A host may supply navigation only for a real, legal detailed port. Viewing
			-- the existing investment page does not dispatch Invest or authorize any payment.
			local trustMet = trustKnown and requirements.trust >= requirements.requiredTrust
			if type(ui.onInvest) == "function" and requirements.canInvest ~= false and paidKnown
				and requirements.contribution < requirements.requiredContribution
				and (not homeRequired or inHomePort) and (investmentRequired or (trustOrInvestment and not trustMet)) then
				button(status, "항구 투자 보기", color.paper, function() ui.onInvest() end, order,
					function() return true end)
			end
		end
		if not shown then condition("운영 조건을 아직 확인하지 못했어요.", color.muted) end
	elseif stage == "invited" then
		label(status, npc, color.muted, 15, true, 4)
		label(status, storyText(story.opening) or "이곳에서 교역소를 맡을 생각이라면, 길드 장부부터 살펴보시오.",
			color.text, 15, false, 5)
		button(status, "운영권 의뢰 시작", color.gold, function()
			request("MarketOperatorPermitStart", {})
		end, 6, function() return canSend and dto.canStartPermit ~= false end)
	elseif blockedBranch then
		if not statusNote.Visible then
			label(status, if noFreeSlot then "개방된 지점을 모두 운영 중이에요." else "현재 이 항구에는 지점을 열 수 없어요.",
				color.muted, 14, false, 4)
		end
	elseif choosing then
		if stage == "audience" then
			-- First license only. Another branch opening never replays the guild story.
			label(status, npc, color.muted, 15, true, 4)
			local lines = {}
			for _, value in if type(story.lines) == "table" then story.lines else {} do
				local line = storyText(value)
				if line then table.insert(lines, line) end
				if #lines >= 3 then break end
			end
			if #lines == 0 then
				lines = {
					"교역소를 맡으면 네 이름으로 장부를 적게 되오. 가벼운 약속은 아니지.",
					"지금 맡을 수 있는 품목 가운데 하나를 고르시오. 선택한 품목으로 운영권을 신청하겠소.",
				}
			end
			for i, line in lines do label(status, line, color.text, 15, false, 4 + i) end
		else
			label(status, "이미 받은 운영권으로 이 항구에 지점을 열 수 있어요. 품목 한 가지를 골라 주세요.",
				color.text, 15, false, 4)
		end

		local goods, byId = {}, {}
		for _, row in if type(dto.permitGoods) == "table" then dto.permitGoods else {} do
			if type(row) == "table" and validId(row.goodId) and row.canChoose ~= false and not byId[row.goodId] then
				byId[row.goodId] = row
				table.insert(goods, row)
			end
		end
		if not byId[memory.permitChoice] then memory.permitChoice = nil end
		if #goods == 0 then
			label(status, "지금 선택할 수 있는 운영 품목이 없어요.", color.muted, 14, false, 8)
		else
			local choose = stack(status, "OperatorPermitGoods", nil, 6)
			choose.LayoutOrder = 8
			local selectedNote = label(status, "", color.muted, 14, false, 9)
			local function updateSelection()
				local row = byId[memory.permitChoice]
				selectedNote.Text = if row then "선택 품목 · " .. itemName(row.goodId, row.name) else "운영 품목 한 가지를 선택하세요."
				refreshButtons()
			end
			local function renderChoices()
				clearContent(choose)
				local current, total = pages(#goods, memory.permitPage)
				memory.permitPage = current
				for index = (current - 1) * PAGE_SIZE + 1, math.min(current * PAGE_SIZE, #goods) do
					local item = goods[index]
					local selected = memory.permitChoice == item.goodId
					local name = itemName(item.goodId, item.name)
					local detail = if selected then "선택됨 · 아직 신청 전" else "선택 가능한 품목"
					local rowButton = button(choose, name .. " · " .. detail, if selected then color.gold else color.paper, function()
						memory.permitChoice = item.goodId
						renderChoices()
					end, index, function() return true end, UDim2.new(1, 0, 0, GOOD_ROW), selected)
					rowButton.TextTransparency = 1
					local printed = rowButton:FindFirstChild("PrintedCaption")
					if printed then printed.Visible = false end
					goodLine(rowButton, item.goodId, name, detail, true)
				end
				pager(choose, #goods + 1, current, total, function(to)
					memory.permitPage = to
					renderChoices()
				end)
				updateSelection()
			end
			local openText = if stage == "licensed" then "선택한 품목으로 지점 열기" else "교역소 운영 시작"
			button(status, openText, color.gold, function()
				local pick = byId[memory.permitChoice]
				if pick then request("MarketOperatorOpen", { goodId = pick.goodId }) end
			end, 10, function() return canSend and dto.canOpen ~= false and byId[memory.permitChoice] ~= nil end)
			renderChoices()
		end
	elseif active and previousStage == "audience" then
		-- Only an observed first-license audience and a server receipt can close its story.
		local receipt = dto.permitReceipt
		local closing = storyText(story.closing)
		if validId(receipt) and closing then
			memory.seenPermitReceipts = memory.seenPermitReceipts or {}
			if not memory.seenPermitReceipts[receipt] then
				memory.seenPermitReceipts[receipt] = true
				label(status, closing, color.text, 15, false, 4)
			end
		end
	end
	if not active then
		refreshButtons()
		return root
	end

	local pending = if whole(dto.pendingCoins, 0, MAX_INTEGER) then dto.pendingCoins else nil
	do
		local account = card(root, "OperatorProceeds", 4)
		label(account, "정산 장부", color.text, 18, true, 1)
		if whole(ui.walletCoins, 0, MAX_INTEGER) then
			label(account, string.format("보유 자금 · %s코인", coins(ui.walletCoins)), color.text, 15, false, 2)
		end
		if pending then
			label(account, string.format("미수 판매금 · %s코인", coins(pending)), color.muted, 15, false, 3)
			if whole(dto.soldQuantity, 0, MAX_INTEGER) then
				label(account, string.format("팔린 수량 · %d개", dto.soldQuantity), color.muted, 14, false, 4)
			end
		else
			label(account, "정산 장부를 불러오지 못했어요.", color.muted, 15, false, 3)
		end
		local collectText = if not pending then "장부 확인 필요" elseif pending > 0 then "판매금 받기" else "받을 판매금 없음"
		if pending and pending>0 then
			button(account, collectText, color.gold, function()
				request("MarketOperatorCollect", {})
			end, 5, function() return canSend and dto.canCollect == true and pending ~= nil and pending > 0 end)
		end
	end

	local inventory, offers, listed = {}, {}, {}
	for _, row in if type(dto.offers) == "table" then dto.offers else {} do
		if type(row) == "table" and validId(row.goodId) and not listed[row.goodId] then
			listed[row.goodId] = true
			if whole(row.quantity, 1, MAX_INTEGER) and whole(row.price, 1, MAX_INTEGER) then
				table.insert(offers, row)
			end
		end
	end
	local stockById = {}
	for _, row in if type(dto.goods) == "table" then dto.goods else {} do
		if type(row) == "table" and validId(row.goodId) and whole(row.available, 1, MAX_INTEGER)
			and whole(row.priceMin, 1, MAX_INTEGER) and whole(row.priceMax, row.priceMin, MAX_INTEGER)
			and not listed[row.goodId] and not stockById[row.goodId] then
			stockById[row.goodId] = row
			table.insert(inventory, row)
		end
	end


	local listing = card(root, "OperatorListings", 3)
	local offersBody = stack(listing, "OperatorOfferList", nil, 7)
	offersBody.LayoutOrder = 2
	offersBody.Visible=memory.showOfferList==true
	local toggle
	local function listingCaption()
		return string.format("판매 대기 %d건 · %s",#offers,if offersBody.Visible then "접기" else "보기")
	end
	toggle=button(listing,listingCaption(),color.paper,function()
		memory.showOfferList=not offersBody.Visible
		offersBody.Visible=memory.showOfferList
		toggle.Text=listingCaption()
		local printed=toggle:FindFirstChild("PrintedCaption")
		if printed and printed:IsA("TextLabel") then printed.Text=toggle.Text end
	end,1,function() return true end)
	local function renderOffers()
		clearContent(offersBody)
		local current, total = pages(#offers, memory.offerPage)
		memory.offerPage = current
		if #offers == 0 then label(offersBody, "판매 대기 상품이 없어요.", color.muted, 15, false, 1) end
		for index = (current - 1) * PAGE_SIZE + 1, math.min(current * PAGE_SIZE, #offers) do
			local offer = offers[index]
			local entry = stack(offersBody, "OperatorListedGood", color.coverRaised, 4, 8)
			entry.LayoutOrder = index
			if ui.corner then ui.corner(entry, 6) end
			local product = fixed(entry, "OperatorListedProduct", GOOD_ROW, 1)
			goodLine(product, offer.goodId, itemName(offer.goodId, offer.name),
				string.format("남은 %d개 · 개당 %s코인", offer.quantity, coins(offer.price)), false)
			local listingStatus = label(entry, "판매 대기", color.muted, 13, false, 2)
			listingStatus.Name = "OperatorListedStatus"
			button(entry, "판매 취소", color.red, function()
				request("MarketOperatorCancel", { goodId = offer.goodId })
			end, 3, function() return canSend and offer.canCancel ~= false end)
		end
		pager(offersBody, #offers + 1, current, total, function(to)
			memory.offerPage = to
			renderOffers()
		end)
		refreshButtons()
	end

	local stock = card(root, "OperatorStock", 2)
	label(stock, string.format("등록할 재고 %d종",#inventory), color.text, 18, true, 1)
	label(stock, "상품을 선택하고 수량·가격을 입력하세요.", color.muted, 14, false, 2)
	local editor = stack(stock, "OperatorOfferEditor", color.coverRaised, 6, 8)
	editor.LayoutOrder = 4
	if ui.corner then ui.corner(editor, 6) end
	local stockList = stack(stock, "OperatorStockList", nil, 6)
	stockList.LayoutOrder = 3

	local function selectItem(item)
		memory.selectedGoodId = item.goodId
		memory.quantityDraft = "1"
		memory.priceDraft = tostring(if whole(item.priceDefault, item.priceMin, item.priceMax) then item.priceDefault else item.priceMin)
	end

	local function numeric(parentPanel, caption, initial, onChanged, order, min, max)
		local group = stack(parentPanel, "OperatorNumber", nil, 3)
		group.LayoutOrder = order
		label(group, caption, color.muted, 14, true, 1)
		local line = fixed(group, "OperatorNumberInput", TOUCH, 2)
		local box = Instance.new("TextBox")
		box.Name = "Value"
		box.BackgroundColor3 = color.cover
		box.TextColor3 = color.text
		box.BorderSizePixel = 0
		box.ClearTextOnFocus = false
		box.TextSize = 16
		box.Font = Enum.Font.Gotham
		box.Text, box.PlaceholderText = initial or "", "수치 입력"
		box.PlaceholderColor3 = color.muted
		box.Parent = line
		if ui.corner then ui.corner(box, 6) end
		local function adjust(delta)
			local current = math.clamp(numberText(box.Text) or min, min, max)
			box.Text = tostring(math.clamp(current + delta, min, max))
		end
		local minus = button(line, "−", color.paper, function() adjust(-1) end, 1, function() return true end, UDim2.fromOffset(TOUCH, TOUCH))
		local plus = button(line, "+", color.paper, function() adjust(1) end, 3, function() return true end, UDim2.fromOffset(TOUCH, TOUCH))
		plus.AnchorPoint = Vector2.new(1, 0)
		plus.Position = UDim2.fromScale(1, 0)
		local function fit()
			local touchStepper = line.AbsoluteSize.X >= 166
			minus.Visible, plus.Visible = touchStepper, touchStepper
			box.Position = UDim2.fromOffset(if touchStepper then TOUCH + 5 else 0, 0)
			box.Size = UDim2.new(1, if touchStepper then -2 * (TOUCH + 5) else 0, 1, 0)
		end
		line:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
		box:GetPropertyChangedSignal("Text"):Connect(function() onChanged(box.Text) end)
		return box
	end

	rerenderEditor = function()
		clearContent(editor)
		local selected = stockById[memory.selectedGoodId]
		editor.Visible = selected ~= nil
		if not selected then return end
		local header = fixed(editor, "OperatorSelectedGood", 52, 1)
		local iconId = if ui.goodArt then ui.goodArt(selected.goodId) else nil
		local inset = 0
		if whole(iconId, 1, 9007199254740991) then
			local art = Instance.new("ImageLabel")
			art.BackgroundTransparency = 1
			art.Size = UDim2.fromOffset(44, 44)
			art.Position = UDim2.fromOffset(0, 3)
			art.Image = "rbxassetid://" .. tostring(iconId)
			art.ScaleType = Enum.ScaleType.Fit
			art.Parent = header
			inset = 51
		end
		local title = label(header, itemName(selected.goodId, selected.name), color.text, 17, true, 1)
		title.AutomaticSize = Enum.AutomaticSize.None
		title.Position = UDim2.fromOffset(inset, 0)
		title.Size = UDim2.new(1, -inset, 1, 0)
		title.TextYAlignment = Enum.TextYAlignment.Center

		local problem
		local quantity, price
		local function valid()
			local q = quantity and numberText(quantity.Text)
			local p = price and numberText(price.Text)
			return whole(q, 1, selected.available) and whole(p, selected.priceMin, selected.priceMax)
		end
		local function refreshInput()
			if problem then
				problem.Text = if valid() then ""
					else "수량과 개당 가격을 표시된 범위의 정수로 입력해 주세요."
				problem.Visible = problem.Text ~= ""
			end
			refreshButtons()
		end
		quantity = numeric(editor, string.format("수량 · 등록 가능 %d개", selected.available),
			memory.quantityDraft, function(t) memory.quantityDraft = t; refreshInput() end, 2, 1, selected.available)
		price = numeric(editor, string.format("개당 가격 · %s~%s코인", coins(selected.priceMin), coins(selected.priceMax)),
			memory.priceDraft, function(t) memory.priceDraft = t; refreshInput() end, 3, selected.priceMin, selected.priceMax)
		problem = label(editor, "", color.muted, 14, false, 4)
		button(editor, "판매 대기에 등록", color.gold, function()
			if valid() then
				request("MarketOperatorOffer", { goodId = selected.goodId, quantity = numberText(quantity.Text), price = numberText(price.Text) })
			end
		end, 5, function() return canSend and dto.canOffer ~= false and valid() end)
		refreshInput()
	end

	local function focusEditor(goodId)
		task.defer(function()
			if not root.Parent or not editor.Visible or memory.selectedGoodId ~= goodId then return end
			local scroller = root:FindFirstAncestorWhichIsA("ScrollingFrame")
			if not scroller then return end
			local position = scroller.CanvasPosition
			local top = position.Y + editor.AbsolutePosition.Y - scroller.AbsolutePosition.Y - 6
			local limit = math.max(0, scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y)
			scroller.CanvasPosition = Vector2.new(position.X, math.clamp(top, 0, limit))
		end)
	end

	local function renderStock()
		clearContent(stockList)
		local current, total = pages(#inventory, memory.stockPage)
		memory.stockPage = current
		if #inventory == 0 then label(stockList, "지금 등록할 수 있는 재고가 없어요.", color.muted, 15, false, 1) end
		for index = (current - 1) * PAGE_SIZE + 1, math.min(current * PAGE_SIZE, #inventory) do
			local item = inventory[index]
			local selected = item.goodId == memory.selectedGoodId
			local name = itemName(item.goodId, item.name)
			local detail = string.format("등록 가능 %d개", item.available)
			local rowButton = button(stockList, name .. " · " .. detail, if selected then color.gold else color.paper, function()
				if memory.selectedGoodId == item.goodId then return end
				selectItem(item)
				rerenderEditor()
				renderStock()
				focusEditor(item.goodId)
			end, index, function() return true end, UDim2.new(1, 0, 0, GOOD_ROW), selected)
			-- Keep the factory's accessible button text and click area; replace only its visible caption.
			rowButton.TextTransparency = 1
			local caption = rowButton:FindFirstChild("PrintedCaption")
			if caption then caption.Visible = false end
			goodLine(rowButton, item.goodId, name, detail, true)
		end
		pager(stockList, #inventory + 1, current, total, function(to)
			memory.stockPage = to
			renderStock()
		end)
		refreshButtons()
	end

	if not stockById[memory.selectedGoodId] then
		memory.selectedGoodId,memory.quantityDraft,memory.priceDraft=nil,nil,nil
	end
	renderOffers()
	rerenderEditor()
	renderStock()
	return root
end

return Panel

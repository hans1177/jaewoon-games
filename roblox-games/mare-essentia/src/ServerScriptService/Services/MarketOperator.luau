--!nonstrict
-- A captain's local retail stall. Resident purchases consume private listed cargo.
-- Wholesale town warehouses, treasury, player trades and quest progress are not touched.
local M = {}
local MAX_PRICE, MAX_WALLET, MAX_DAY = 10000000, 1000000000, 365000
local MAX_OUTLETS, MAX_LINES, MAX_UNITS, DAILY_UNITS = 5, 1, 12, 6
local MIN_TRADE, MIN_TRUST = 30, 5
local OUTLET_XP, MAX_XP = { 0, 12, 30, 60, 100 }, 1000000

local function int(x, lo, hi)
	return type(x) == "number" and x >= lo and x <= hi and x % 1 == 0
end

local function validReceipt(id)
	return type(id) == "string" and #id == 36 and string.match(id, "^[%x%-]+$") ~= nil
end

function M.stamp(s)
	local id = type(s) == "table" and s.marketSaveStamp
	return validReceipt(id) and id or nil
end

local function restoreOutlet(raw, ports)
	if type(raw) ~= "table" or type(raw.portId) ~= "string" or not ports.Ports[raw.portId]
		or not int(raw.pendingCoins, 0, MAX_WALLET) or not int(raw.lastDay, 0, MAX_DAY)
		or type(raw.offers) ~= "table" then return nil end
	local offers, total, lines = {}, 0, 0
	for id, row in pairs(raw.offers) do
		if type(id) ~= "string" or not ports.Goods[id] or type(row) ~= "table"
			or not int(row.quantity, 1, MAX_UNITS) or not int(row.price, 1, MAX_PRICE)
			or type(row.basis) ~= "number" or not (row.basis >= 0 and row.basis <= 1000000)
			or not int(row.listedDay, 0, MAX_DAY) then return nil end
		total = total + row.quantity
		lines = lines + 1
		if total > MAX_UNITS or lines > MAX_LINES then return nil end
		offers[id] = { quantity = row.quantity, price = row.price, basis = row.basis, listedDay = row.listedDay }
	end
	local firstGood = type(raw.firstGoodId) == "string" and ports.Goods[raw.firstGoodId] and raw.firstGoodId or nil
	local receipt = validReceipt(raw.permitReceipt) and raw.permitReceipt or nil
	return { portId = raw.portId, pendingCoins = raw.pendingCoins, lastDay = raw.lastDay, offers = offers,
		firstGoodId = firstGood, permitReceipt = receipt }
end

function M.restore(raw, ports)
	if type(raw) ~= "table" then return nil end
	if raw.v == 1 then
		local old = restoreOutlet(raw, ports)
		if not old then return nil end
		return { v = 2, xp = 0, outlets = { [old.portId] = old },
			license = { portId = old.portId, firstGoodId = old.firstGoodId, permitReceipt = old.permitReceipt } }
	end
	if raw.v ~= 2 or type(raw.outlets) ~= "table" or (raw.xp ~= nil and not int(raw.xp, 0, MAX_XP)) then return nil end
	local outlets, count = {}, 0
	for id, row in pairs(raw.outlets) do
		local outlet = restoreOutlet(row, ports)
		if not outlet or id ~= outlet.portId then return nil end
		count = count + 1
		if count > MAX_OUTLETS then return nil end
		outlets[id] = outlet
	end
	-- A migrated/modern operated account has exactly one campaign license. A
	-- nonmatching master license is not evidence for opening a second event.
	local license = raw.license
	if count > 0 and (type(license) ~= "table" or type(license.portId) ~= "string" or not outlets[license.portId]) then return nil end
	local restored = nil
	if count > 0 then
		local first = outlets[license.portId]
		if license.permitReceipt ~= nil and (not validReceipt(license.permitReceipt) or first.permitReceipt ~= license.permitReceipt) then return nil end
		for id, row in pairs(outlets) do
			if id ~= first.portId and row.permitReceipt ~= nil then return nil end
		end
		restored = { portId = first.portId, firstGoodId = first.firstGoodId, permitReceipt = first.permitReceipt }
	end
	return { v = 2, xp = raw.xp or 0, outlets = outlets, license = restored }
end

-- Core calls this inside its original UpdateAsync, after its pre-existing receipt guards.
-- Once a stall exists, any other existing writer has to identify the same durable snapshot.
function M.writeDecision(previous, expectedStamp, data, isOperation, ports)
	local raw = nil
	if type(previous) == "table" then raw = previous.marketOperator end
	local nextRaw = data.marketOperator
	if (raw ~= nil and not M.restore(raw, ports)) or (nextRaw ~= nil and not M.restore(nextRaw, ports)) then return "stale" end
	if isOperation or raw ~= nil or nextRaw ~= nil then
		if not expectedStamp or M.stamp(previous) ~= expectedStamp then return "stale" end
		if isOperation and not nextRaw then return "stale" end
	end
	return "write"
end

function M.bind(D, S)
	local O = { handlers = {}, stamp = M.stamp }
	local function keys(map)
		local out = {}
		for id in pairs(map) do table.insert(out, id) end
		table.sort(out)
		return out
	end
	local function slotLimit(ledger, count)
		local xp = ledger and ledger.xp or 0
		local limit = math.max(1, count) -- Migration preserves previously occupied seats without granting XP.
		for i, xpNeeded in ipairs(OUTLET_XP) do
			if xp >= xpNeeded then limit = math.max(limit, i) end
		end
		return limit
	end
	local function totals(record)
		local lines, units = 0, 0
		for _, row in pairs(record.offers) do lines = lines + 1; units = units + row.quantity end
		return lines, units
	end
	local function eligibility(state, licensed, economic)
		local portId = state.portId
		local port = D.Ports.Ports[portId]
		if not port or not D.PortEras.isOpen(portId, S.State.year(state)) then return nil end
		-- The existing Invest action is the only source of this paid record. The
		-- town's self-development cannot fulfil its player investment requirement.
		local requiredContribution = D.Harbor and D.Harbor.OPTIONS and D.Harbor.OPTIONS[1]
		local homeNation = port.country == state.nationId
		if homeNation then
			if economic then homeNation = economic.homeNation
			else homeNation = nil end
		end
		local development = S.Harbor and S.Harbor.level(state, portId) or nil
		return {
			tradeUnits = math.max((state.portTradeCredit and state.portTradeCredit[portId]) or 0,
				(state.harborTrade and state.harborTrade[portId]) or 0),
			requiredTradeUnits = MIN_TRADE, trust = (state.rep and state.rep[port.country]) or 0, requiredTrust = MIN_TRUST,
			contribution = (state.harborPaid and state.harborPaid[portId]) or 0, requiredContribution = requiredContribution,
			homeNation = homeNation, requireHomeNation = not licensed, requireContribution = not licensed,
			development = development,
		}
	end
	local function canUse(state)
		return state._marketOperatorReady and not state._marketOperatorInvalid and D.Ports.Ports[state.portId] ~= nil
			and D.PortEras.isOpen(state.portId, S.State.year(state))
	end
	local function localAccess(state, proof)
		if not canUse(state) or not proof or not proof.requiredContribution then
			return false, "현재 항구나 저장 장부를 아직 확인할 수 없어요."
		end
		if proof.requireHomeNation and proof.homeNation ~= true then
			return false, proof.homeNation == false and "첫 운영권은 선택한 본국의 항구에서만 받을 수 있어요."
				or "지금은 본국 항구의 운영 상태를 확인할 수 없어요."
		end
		if proof.tradeUnits < proof.requiredTradeUnits then return false, "이 항구에서 정식 교역 30개를 먼저 채워 주세요." end
		local trust, contribution = proof.trust >= proof.requiredTrust, proof.contribution >= proof.requiredContribution
		if proof.requireContribution and not (trust and contribution) then
			return false, string.format("첫 운영권에는 국가 우호도 %d와 이 항구의 직접 투자 %d코인이 모두 필요해요.", proof.requiredTrust, proof.requiredContribution)
		end
		if not (trust or contribution) then
			return false, string.format("이 항구의 국가 우호도 %d 또는 직접 투자 %d코인 중 하나가 필요해요.", proof.requiredTrust, proof.requiredContribution)
		end
		return true
	end
	local function terms(state)
		local read = S.Econ.marketOperatorDemand
		local policy = S.Econ.marketOperatorPolicy(state, state.portId)
		if not read or not policy or policy.closed then return nil end
		return read(state)
	end
	local function quote(state, ctx, id, demand)
		local localNeed = demand and demand.goods[id]
		if not localNeed or not D.Ports.Goods[id] or D.Ports.Goods[id].captureOnly or S.Trade.lockOf(state, state.portId, id) then return nil end
		local m = ctx.market:get(state.portId, id)
		local effects = ctx.market:eventMult(state.portId, id) * S.History.mult(state, state.portId, id)
			* S.Econ.marketFactor(state, state.portId, id)
		local wholesale = D.TradeMath.sellPrice(state.portId, id, m,
			S.Trade.sellRateFor(state) * S.Knowledge.goodsMult(state, id), effects)
		if not int(wholesale, 1, MAX_PRICE) then return nil end
		return { min = math.max(1, math.floor(wholesale * 0.50)), max = wholesale,
			default = math.max(1, math.floor(wholesale * 0.85)), units = localNeed.units }
	end

	-- One reproducible buyer fraction per real port, good and economy day. Repeated
	-- requests never reroll; a dearer price can reach fewer people, not more.
	local function dailyUnits(port, id, day, limit, ask)
		if ask > limit.max or limit.units <= 0 then return 0 end
		local score = day % 65521
		local key = port .. ":" .. id
		for i = 1, #key do score = (score * 53 + string.byte(key, i)) % 65521 end
		local affordable = math.max(0, 1 - math.max(0, ask - limit.min) / math.max(1, limit.max - limit.min))
		local expected = limit.units * (0.08 + 0.92 * affordable)
		local units = math.floor(expected)
		return units + ((expected - units > score / 65521) and 1 or 0)
	end

	local function permitGoods(state, ctx, economic)
		local out = {}
		if not economic then return out end
		local port = D.Ports.Ports[state.portId]
		local harborLevel = D.Harbor and D.Regions and D.Harbor.effLevel(D.Harbor.level((state.harbor and state.harbor[port.id]) or 0),
			S.Knowledge.techSum(state, port.id))
		local region = harborLevel and D.Regions.of(port).id or nil
		local year = S.State.year(state)
		for _, id in ipairs(keys(economic.goods)) do
			local limits = S.Econ.limits(state, state.portId, id)
			local owned = (state.cargo[id] or 0) > 0
			local madeHere = economic.goods[id].producing and region and D.Harbor.role(port, region, year, harborLevel, id,
				S.Knowledge.disciplineOpens(state, port.id, id)) == "produce"
			if (owned or (limits and limits.supply > 0) or madeHere) and quote(state, ctx, id, economic) then
				table.insert(out, { goodId = id, name = D.Ports.Goods[id].name })
			end
		end
		return out
	end

	function O.view(state, ctx)
		local ledger = state.marketOperator
		local outlets = ledger and ledger.outlets or {}
		local record = outlets[state.portId]
		local open, outletCount = record ~= nil, #keys(outlets)
		local maxUnlocked = slotLimit(ledger, outletCount)
		local licensed = ledger and ledger.license ~= nil
		local actualMarket = canUse(state) and terms(state) or nil
		local proof = eligibility(state, licensed, actualMarket)
		local allowed, why
		if record then allowed = canUse(state)
		else allowed, why = localAccess(state, proof) end
		if not record and outletCount >= maxUnlocked then
			allowed = false
			why = outletCount >= MAX_OUTLETS and "한 선장은 다섯 항구에서만 가판대를 운영할 수 있어요."
				or "판매 경험을 더 쌓으면 다음 지점을 열 수 있어요."
		end
		local economic = allowed and actualMarket or nil
		if allowed and not economic then why = "지금은 현지 시장 수요나 거래 허가를 확인할 수 없어요." end
		local choices = not record and permitGoods(state, ctx, economic) or {}
		local audience = not licensed and not record and state._marketOperatorAudience == state.portId and economic ~= nil
		local stage = "not_ready"
		if record then stage = "granted"
		elseif #choices > 0 then stage = (licensed and "licensed") or (audience and "audience") or "invited" end
		if not record and economic and #choices == 0 then why = "현지 공급품이나 보유한 적법한 화물로 취급 품목을 정해 주세요." end
		local result = { canOpen = (stage == "audience" or stage == "licensed") and #choices > 0, permitStage = stage, permitGoods = choices,
			isOpen = open, portId = proof and state.portId or nil,
			eligibility = not record and outletCount < maxUnlocked and proof or nil,
			outletCount = outletCount, maxOutlets = MAX_OUTLETS, unlockedOutlets = ledger and ledger.license and maxUnlocked or 0,
			operatorXp = ledger and ledger.xp or 0, nextOutletXp = ledger and ledger.license and OUTLET_XP[maxUnlocked + 1] or nil,
			permitReceipt = record and record.permitReceipt or nil,
			notice = why, goods = {}, offers = {}, pendingCoins = record and record.pendingCoins or 0,
			canCollect = open and state._marketOperatorReady == true and record.pendingCoins > 0 and state.coins < MAX_WALLET }
		if record then
			for _, id in ipairs(keys(record.offers)) do
				local row = record.offers[id]
				table.insert(result.offers, { goodId = id, quantity = row.quantity, price = row.price })
			end
		end
		if open and economic then
			local lines, total = totals(record)
			if lines < MAX_LINES and total < MAX_UNITS then
				for _, id in ipairs(keys(state.cargo)) do
					local limit = not record.offers[id] and quote(state, ctx, id, economic) or nil
					local available = math.min(state.cargo[id], MAX_UNITS - total, S.Econ.orderCap(state))
					if limit and available > 0 then
						table.insert(result.goods, { goodId = id, name = D.Ports.Goods[id].name, available = available,
							priceMin = limit.min, priceMax = limit.max, priceDefault = limit.default })
					end
				end
			end
		end
		return result
	end

	local function action(state, p, ctx, name)
		if not state._marketOperatorReady then
			return false, "저장된 시장 장부를 먼저 확인해 주세요."
		end
		local original = state.marketOperator
		local ledger = M.restore(original, D.Ports)
		if (original and not ledger) or state._marketOperatorInvalid then return false, "가판대 장부를 읽을 수 없어요." end
		ledger = ledger or { v = 2, xp = 0, outlets = {} }
		local record = ledger.outlets[state.portId]
		if name == "MarketOperatorPermitStart" or name == "MarketOperatorOpen" then
			if record then return false, "이 항구에는 이미 운영권을 받았어요." end
			local count = #keys(ledger.outlets)
			if count >= slotLimit(ledger, count) then return false, count >= MAX_OUTLETS
				and "가판대는 최대 다섯 항구에서만 운영할 수 있어요." or "판매 경험을 더 쌓으면 다음 지점을 열 수 있어요." end
			local inaugural = not ledger.license
			local economic = canUse(state) and terms(state) or nil
			local allowed, why = localAccess(state, eligibility(state, not inaugural, economic))
			if not allowed then return false, why end
			if not economic then return false, "지금은 현지 장터를 이용할 수 없어요." end
			local choices = permitGoods(state, ctx, economic)
			if #choices == 0 then return false, "이 항구에서 취급 가능한 공급품이나 보유 화물이 없어요." end
			if name == "MarketOperatorPermitStart" then
				if not inaugural then return false, "이미 운영권을 받았어요. 여기서는 지점만 열면 돼요." end
				state._marketOperatorAudience = state.portId
				return true, "거래소에서 운영권을 심사해요. 처음 다룰 품목을 정해 주세요."
			end
			if inaugural and state._marketOperatorAudience ~= state.portId then
				return false, "이 항구 거래소에서 운영권 심사부터 받아 주세요."
			end
			local chosen = false
			for _, row in ipairs(choices) do
				if row.goodId == p.goodId then chosen = true; break end
			end
			if not chosen then return false, "지금 거래소에서 취급 가능한 품목을 다시 선택해 주세요." end
			local receipt = nil
			if inaugural then
				receipt = ctx.marketPermitId and ctx.marketPermitId()
				if not validReceipt(receipt) then return false, "운영권 증서를 발급할 수 없어요." end
				ledger.license = { portId = state.portId, firstGoodId = p.goodId, permitReceipt = receipt }
			end
			ledger.outlets[state.portId] = { portId = state.portId, pendingCoins = 0, lastDay = economic.day,
				offers = {}, firstGoodId = p.goodId, permitReceipt = receipt }
			state.marketOperator = ledger
			state._marketOperatorAudience = nil
			return true, inaugural and "거래소에서 운영권을 받았어요. 물건을 직접 진열해야 판매가 시작돼요."
				or "새 항구 지점을 열었어요. 별도 운영권 심사는 필요 없어요."
		end
		if not record or record.portId ~= state.portId then return false, "운영 가판대가 있는 항구에서만 할 수 있어요." end
		if name == "MarketOperatorCollect" then
			local paid = math.min(record.pendingCoins, MAX_WALLET - state.coins)
			if paid <= 0 then return false, "지금 받을 수 있는 판매 대금이 없어요." end
			record.pendingCoins = record.pendingCoins - paid
			state.coins = state.coins + paid
			state.marketOperator = ledger
			return true, string.format("팔린 물건의 대금 %d코인을 받았어요.", paid)
		end
		local id = p.goodId
		if type(id) ~= "string" or not D.Ports.Goods[id] then return false, "등록된 교역품을 선택해 주세요." end
		if name == "MarketOperatorCancel" then
			local lot = record.offers[id]
			if not lot then return false, "등록된 물건이 없어요." end
			if lot.quantity > S.State.cargoCapacity(state) - S.State.cargoUsed(state) then
				return false, "팔리지 않은 물건을 돌려받을 화물칸을 먼저 비워 주세요."
			end
			local owned, basis = state.cargo[id] or 0, state.basis[id] or 0
			state.cargo[id] = owned + lot.quantity
			state.basis[id] = (owned * basis + lot.quantity * lot.basis) / state.cargo[id]
			record.offers[id] = nil
			state.marketOperator = ledger
			return true, "남은 물건을 화물칸으로 돌려받았어요."
		end
		if not canUse(state) then return false, "이 항구 가판대가 현재 열려 있지 않아요." end
		local economic = terms(state)
		local limit = quote(state, ctx, id, economic)
		if not economic or not limit then return false, "현재 이 항구에서 이 물건을 진열할 수 없어요." end
		local lines, total = totals(record)
		if record.offers[id] or lines >= MAX_LINES then return false, "등록 목록을 먼저 정리해 주세요." end
		if not int(p.quantity, 1, math.min(MAX_UNITS - total, state.cargo[id] or 0, S.Econ.orderCap(state)))
			or not int(p.price, limit.min, limit.max) then return false, "화물 수량과 현재 진열 가격 범위를 확인해 주세요." end
		record.offers[id] = { quantity = p.quantity, price = p.price, basis = state.basis[id] or 0, listedDay = economic.day }
		S.State.removeCargo(state, id, p.quantity)
		state.marketOperator = ledger
		return true, "화물을 맡겨 진열했어요. 수요와 가격이 맞을 때만 판매돼요."
	end
	for _, name in ipairs({ "MarketOperatorPermitStart", "MarketOperatorOpen", "MarketOperatorOffer", "MarketOperatorCancel", "MarketOperatorCollect" }) do
		O.handlers[name] = function(state, p, ctx)
			return action(state, p, ctx, name)
		end
	end

	function O.hasListings(state)
		local ledger = state.marketOperator
		for _, row in pairs(ledger and ledger.outlets or {}) do
			if next(row.offers) then return true end
		end
		return false
	end

	local function settleOutlet(state, ctx, record)
		if not next(record.offers) or not canUse(state) then return 0 end
		local economic = terms(state)
		if not economic or economic.day <= record.lastDay then return 0 end
		local rate = S.Trade.tariffRate(state) * (D.TradeFun and D.TradeFun.tariffMult(state) or 1)
		if not (type(rate) == "number" and rate >= 0 and rate <= 1) then return 0 end
		local remaining = DAILY_UNITS
		-- Earlier listings get equal-time precedence; the price and order cannot be submitted by a buyer.
		local order = keys(record.offers)
		table.sort(order, function(a, b)
			local x, y = record.offers[a], record.offers[b]
			if x.listedDay == y.listedDay then return a < b end
			return x.listedDay < y.listedDay
		end)
		for _, id in ipairs(order) do
			if remaining <= 0 then break end
			local row = record.offers[id]
			local limit = row.listedDay < economic.day and quote(state, ctx, id, economic) or nil
			if limit then
				local quantity = math.min(row.quantity, dailyUnits(state.portId, id, economic.day, limit, row.price),
					remaining, math.floor((MAX_WALLET - record.pendingCoins) / row.price))
				if quantity > 0 then
					local gross = quantity * row.price
					record.pendingCoins = record.pendingCoins + gross - math.floor(gross * rate)
					row.quantity = row.quantity - quantity
					remaining = remaining - quantity
					if row.quantity == 0 then record.offers[id] = nil end
				end
			end
		end
		if remaining == DAILY_UNITS then return 0 end
		record.lastDay = economic.day
		return DAILY_UNITS - remaining
	end

	-- A connected captain's staff checks each locally licensed stall once on the
	-- latest simulated day, not once per elapsed day. Only direct management
	-- actions need the captain's actual port; no player travel is fabricated.
	function O.settle(state, ctx)
		if not O.hasListings(state) then return false end
		local ledger = M.restore(state.marketOperator, D.Ports)
		if not ledger then return false end
		local sold = 0
		local localState = table.clone(state)
		for _, portId in ipairs(keys(ledger.outlets)) do
			localState.portId = portId
			sold = sold + settleOutlet(localState, ctx, ledger.outlets[portId])
		end
		if sold <= 0 then return false end
		ledger.xp = math.min(MAX_XP, ledger.xp + sold)
		state.marketOperator = ledger
		return true
	end
	return O
end

return M

--!nonstrict
-- A captain's local retail stall. Resident purchases consume private listed cargo.
-- Wholesale town warehouses, treasury, player trades and quest progress are not touched.
local M = {}
local MAX_PRICE, MAX_WALLET, MAX_DAY = 10000000, 1000000000, 365000
local MAX_LINES, MAX_UNITS, DAILY_UNITS, MIN_TRADE, MIN_TRUST = 1, 12, 6, 120, 25

local function int(x, lo, hi)
	return type(x) == "number" and x >= lo and x <= hi and x % 1 == 0
end

function M.stamp(s)
	local id = type(s) == "table" and s.marketSaveStamp
	if type(id) == "string" and #id == 36 and string.match(id, "^[%x%-]+$") then return id end
	return nil
end

function M.restore(raw, ports)
	if type(raw) ~= "table" or raw.v ~= 1 or type(raw.portId) ~= "string" or not ports.Ports[raw.portId]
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
	local firstGood = raw.firstGoodId
	if firstGood ~= nil and (type(firstGood) ~= "string" or not ports.Goods[firstGood]) then return nil end
	return { v = 1, portId = raw.portId, pendingCoins = raw.pendingCoins, lastDay = raw.lastDay, offers = offers, firstGoodId = firstGood }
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
	local function totals(record)
		local lines, units = 0, 0
		for _, row in pairs(record.offers) do lines = lines + 1; units = units + row.quantity end
		return lines, units
	end
	local function eligibility(state)
		local portId = state.portId
		local port = D.Ports.Ports[portId]
		if not port or not D.PortEras.isOpen(portId, S.State.year(state)) then return nil end
		-- portTradeCredit is the existing non-decaying formal Buy/Sell record.
		-- harborTrade is only a recent bucket, cleared by harbor growth.
		return {
			tradeUnits = math.max((state.portTradeCredit and state.portTradeCredit[portId]) or 0,
				(state.harborTrade and state.harborTrade[portId]) or 0),
			requiredTradeUnits = MIN_TRADE, trust = (state.rep and state.rep[port.country]) or 0, requiredTrust = MIN_TRUST,
		}
	end
	local function localAccess(state, proof)
		if not state._marketOperatorReady or state._marketOperatorInvalid then
			return false, "저장된 교역 장부가 확인되면 가판대를 열 수 있어요."
		end
		proof = proof or eligibility(state)
		if not proof then return false, "현재 사용할 수 있는 지역 시장이 없어요." end
		if proof.tradeUnits < proof.requiredTradeUnits or proof.trust < proof.requiredTrust then
			return false, "이 항구 정식 교역 120개와 국가 우호도 25를 모두 채워야 해요."
		end
		return true
	end
	local function terms(state)
		local read = S.Econ.marketOperatorDemand
		local policy = S.Econ.tariffPolicy(state, state.portId)
		if not read or not policy or policy.closed then return nil end
		return read(state)
	end
	local function quote(state, ctx, id, demand)
		local localNeed = demand and demand.goods[id]
		if not localNeed or not D.Ports.Goods[id] or S.Trade.lockOf(state, state.portId, id) then return nil end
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
		for _, id in ipairs(keys(economic.goods)) do
			local limits = S.Econ.limits(state, state.portId, id)
			if limits and limits.supply > 0 and quote(state, ctx, id, economic) then
				table.insert(out, { goodId = id, name = D.Ports.Goods[id].name })
			end
		end
		return out
	end

	function O.view(state, ctx)
		local record = state.marketOperator
		local open = record ~= nil and record.portId == state.portId
		local proof = eligibility(state)
		local allowed, why = localAccess(state, proof)
		local economic = allowed and terms(state) or nil
		if allowed and not economic then why = "지금은 현지 시장 수요나 거래 허가를 확인할 수 없어요." end
		if record and not open then why = "운영 중인 가판대는 " .. D.Ports.Ports[record.portId].name .. "에 있어요." end
		local choices = not record and permitGoods(state, ctx, economic) or {}
		local audience = not record and state._marketOperatorAudience == state.portId and economic ~= nil
		local stage = record and "granted" or (audience and "audience" or (#choices > 0 and "invited" or "not_ready"))
		if not record and economic and #choices == 0 then why = "거래 가능한 현지 재고가 들어와야 운영권 심사를 받을 수 있어요." end
		local result = { canOpen = audience and #choices > 0, permitStage = stage, permitGoods = choices,
			isOpen = open, portId = proof and state.portId or nil, eligibility = not record and proof or nil,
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
		local record = original and M.restore(original, D.Ports)
		if (original and not record) or state._marketOperatorInvalid then return false, "가판대 장부를 읽을 수 없어요." end
		if name == "MarketOperatorPermitStart" or name == "MarketOperatorOpen" then
			if record then return false, "이미 운영권을 받았어요. 가판대는 해당 항구에 그대로 있어요." end
			local allowed, why = localAccess(state)
			if not allowed then return false, why end
			local economic = terms(state)
			if not economic then return false, "지금은 현지 장터를 이용할 수 없어요." end
			local choices = permitGoods(state, ctx, economic)
			if #choices == 0 then return false, "현지에서 합법적으로 거래 가능한 품목 재고가 없어요." end
			if name == "MarketOperatorPermitStart" then
				state._marketOperatorAudience = state.portId
				return true, "거래소에서 운영권을 심사해요. 처음 다룰 품목을 정해 주세요."
			end
			if state._marketOperatorAudience ~= state.portId then return false, "이 항구 거래소에서 운영권 심사부터 받아 주세요." end
			local chosen = false
			for _, row in ipairs(choices) do
				if row.goodId == p.goodId then chosen = true; break end
			end
			if not chosen then return false, "지금 거래소에서 취급 가능한 품목을 다시 선택해 주세요." end
			state.marketOperator = { v = 1, portId = state.portId, pendingCoins = 0, lastDay = economic.day,
				offers = {}, firstGoodId = p.goodId }
			state._marketOperatorAudience = nil
			return true, "거래소에서 운영권을 받았어요. 보유 화물을 직접 진열해야 판매가 시작돼요."
		end
		if not record or record.portId ~= state.portId then return false, "운영 가판대가 있는 항구에서만 할 수 있어요." end
		if name == "MarketOperatorCollect" then
			local paid = math.min(record.pendingCoins, MAX_WALLET - state.coins)
			if paid <= 0 then return false, "지금 받을 수 있는 판매 대금이 없어요." end
			record.pendingCoins = record.pendingCoins - paid
			state.coins = state.coins + paid
			state.marketOperator = record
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
			state.marketOperator = record
			return true, "남은 물건을 화물칸으로 돌려받았어요."
		end
		local allowed, why = localAccess(state)
		if not allowed then return false, why end
		local economic = terms(state)
		local limit = quote(state, ctx, id, economic)
		if not economic or not limit then return false, "현재 이 항구에서 이 물건을 진열할 수 없어요." end
		local lines, total = totals(record)
		if record.offers[id] or lines >= MAX_LINES then return false, "등록 목록을 먼저 정리해 주세요." end
		if not int(p.quantity, 1, math.min(MAX_UNITS - total, state.cargo[id] or 0, S.Econ.orderCap(state)))
			or not int(p.price, limit.min, limit.max) then return false, "화물 수량과 현재 진열 가격 범위를 확인해 주세요." end
		record.offers[id] = { quantity = p.quantity, price = p.price, basis = state.basis[id] or 0, listedDay = economic.day }
		S.State.removeCargo(state, id, p.quantity)
		state.marketOperator = record
		return true, "화물을 맡겨 진열했어요. 수요와 가격이 맞을 때만 판매돼요."
	end
	for _, name in ipairs({ "MarketOperatorPermitStart", "MarketOperatorOpen", "MarketOperatorOffer", "MarketOperatorCancel", "MarketOperatorCollect" }) do
		O.handlers[name] = function(state, p, ctx)
			return action(state, p, ctx, name)
		end
	end

	-- Latest simulated day only. Unsold listings just wait; no offline/tick backfill.
	function O.settle(state, ctx)
		local original = state.marketOperator
		if not original or original.portId ~= state.portId or not next(original.offers) or not localAccess(state) then return false end
		local economic = terms(state)
		if not economic or economic.day <= original.lastDay then return false end
		local record = M.restore(original, D.Ports)
		if not record then return false end
		local rate = S.Trade.tariffRate(state) * (D.TradeFun and D.TradeFun.tariffMult(state) or 1)
		if not (type(rate) == "number" and rate >= 0 and rate <= 1) then return false end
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
		if remaining == DAILY_UNITS then return false end
		record.lastDay = economic.day
		state.marketOperator = record
		return true
	end
	return O
end

return M

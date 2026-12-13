--!nonstrict
-- 세계 박람회. 개인 학회/박람회 보상이나 플레이어 저장을 바꾸지 않는다.
-- 기존 세계경제의 실물 재고만 기존 해외 브랜드 경로에서 임시로 모은다.
local X = {}
X.YEAR_DAYS = 365
X.OPEN_DAY = 90
X.DURATION_DAYS = 30
X.MAX_OFFERS = 3
X.MAX_PER_OFFER = 8 -- 세계경제 재고 단위. 덧셈과 뺄셈을 같은 수치로 기록.
X.MIN_CITY_STAGE = 3
X.MIN_CITY_TECH = 1.12
X.MIN_CULTURE_DEV = 35

local function number(value)
	return type(value) == "number" and value == value and math.abs(value) < 1e12
end

local function schedule(day)
	local cycle = math.floor(day / X.YEAR_DAYS)
	return cycle, cycle * X.YEAR_DAYS + X.OPEN_DAY
end

local function route(w, rules, host, brand)
	if not host or not brand or not rules.goods[brand.id] or not table.find(brand.destinations or {}, host.id) then return nil end
	local origin = w.towns[brand.port]
	if not origin or origin.region == host.region or origin == host then return nil end
	-- 호스트와 산지 양쪽의 원래 장부에 있는 승인 브랜드만. 새 품목·유통처를 생성하지 않는다.
	if not origin.produces[brand.id] or not host.demands[brand.id]
		or not number(origin.stock[brand.id]) or not number(host.stock[brand.id]) then return nil end
	return origin
end

local function shipmentQuote(w, rules, host, brand, remaining)
	local origin = route(w, rules, host, brand)
	if not origin or remaining <= 0 or rules.industry(origin, brand) < 3 then return nil, 0, nil end
	local pFrom, pTo = origin.price[brand.id], host.price[brand.id]
	if not number(pFrom) or not number(pTo) or pFrom <= 0 or pTo <= 0 then return nil, 0, nil end
	local dem, trade, aFx, bFx = origin.dem[brand.id], origin.civBonus.trade, origin.fx.trade, host.fx.trade
	if not number(dem) or not number(trade) or not number(aFx) or not number(bFx) then return nil, 0, nil end
	local distance = rules.distance(origin, host)
	if not number(distance) or distance < 0 then return nil, 0, nil end
	local gap = pTo / math.max(pFrom, 1) - 1 - (0.06 + distance / 45000)
	local q = math.min(remaining, math.max(0, origin.stock[brand.id] - math.max(0, dem) * 6),
		math.max(0, gap) * 0.6 * math.max(0, trade) * math.max(0, math.min(aFx, bFx)))
	return origin, q, pFrom
end

local function offersFor(w, rules, host, requireShipment)
	local offers = {}
	for _, brand in ipairs(rules.brands) do
		local origin = route(w, rules, host, brand)
		if origin then
			local _, today = shipmentQuote(w, rules, host, brand, X.MAX_PER_OFFER)
			if not requireShipment or today > 0.001 then
				table.insert(offers, { id = brand.id, origin = origin.id, today = today })
			end
		end
	end
	table.sort(offers, function(a, b)
		if a.today ~= b.today then return a.today > b.today end
		return a.id < b.id
	end)
	return offers
end

local function contender(w, rules, town, requireShipment)
	if not town or not number(town.stage) or town.stage < X.MIN_CITY_STAGE
		or not number(town.bld.market) or town.bld.market < 1 then return nil end
	local cultureLevel, cultureDev = rules.culture(w, town.id)
	if not number(cultureLevel) or not number(cultureDev)
		or (cultureLevel < 2 and cultureDev < X.MIN_CULTURE_DEV) then return nil end
	local tech = 0
	for _, field in ipairs(rules.fields) do
		local value = town.tech[field]
		if not number(value) then return nil end
		tech += value
	end
	tech /= #rules.fields
	if tech < X.MIN_CITY_TECH then return nil end
	local available = offersFor(w, rules, town, requireShipment)
	if #available == 0 then return nil end
	-- 양쪽의 실측을 같은 범위로. 군사·해군·국력 순위·인구는 점수에 넣지 않는다.
	local cultureIndex = math.clamp((cultureLevel - 1) / 3, 0, 1) * 0.5 + math.clamp(cultureDev / 100, 0, 1) * 0.5
	local techIndex = math.clamp(tech - 1, 0, 1)
	return { id = town.id, score = cultureIndex + techIndex, cultureLevel = cultureLevel, tech = tech, offers = available }
end

local function selectHost(w, rules)
	local best
	for _, id in ipairs(w.order) do
		local contender_ = contender(w, rules, w.towns[id], true)
		if contender_ and (not best or contender_.score > best.score
			or (contender_.score == best.score and contender_.id < best.id)) then best = contender_ end
	end
	return best
end

local function transfer(w, rules, host, offer)
	local origin, q, pFrom = shipmentQuote(w, rules, host, rules.brandById[offer.id], X.MAX_PER_OFFER - offer.sent)
	if not origin or q <= 0.001 then return end
	-- 기존 운송비/가격차/산지 비축을 따르고 실물량을 보존한다. 플레이어 할인·추가 상품·코인은 없다.
	origin.stock[offer.id] -= q
	host.stock[offer.id] += q
	offer.sent = math.min(X.MAX_PER_OFFER, offer.sent + q)
	local wholesale = q * pFrom
	origin.tradeOut += wholesale
	host.tradeIn += wholesale
	origin.exports[offer.id] = (origin.exports[offer.id] or 0) + q
end

function X.step(w, rules)
	local cycle, opening = schedule(w.day)
	local event = w.worldExpo
	-- 세계 경쟁 주기마다 한 번. 문화·기술이 높아도 실제 보낼 물량이 없으면 개최하지 않는다.
	if w.day == opening and (not event or event.cycle ~= cycle) then
		local winner = selectHost(w, rules)
		event = { cycle = cycle, host = winner and winner.id or nil, offers = {}, lastDispatchDay = nil }
		if winner then
			for i = 1, math.min(X.MAX_OFFERS, #winner.offers) do
				local selected = winner.offers[i]
				table.insert(event.offers, { id = selected.id, origin = selected.origin, sent = 0 })
			end
		end
		w.worldExpo = event
	end
	if not event or event.cycle ~= cycle or not event.host or w.day < opening or w.day >= opening + X.DURATION_DAYS
		or (event.lastDispatchDay and event.lastDispatchDay >= w.day) then return end
	local host = w.towns[event.host]
	if not host then return end
	event.lastDispatchDay = w.day
	for _, offer in ipairs(event.offers) do transfer(w, rules, host, offer) end
end

function X.snapshot(w)
	local event = w.worldExpo
	if not event then return nil end
	local result = { cycle = event.cycle, host = event.host, lastDispatchDay = event.lastDispatchDay, offers = {} }
	for _, offer in ipairs(event.offers) do table.insert(result.offers, { id = offer.id, origin = offer.origin, sent = offer.sent }) end
	return result
end

function X.restore(w, rules, saved)
	if type(saved) ~= "table" or not number(saved.cycle) or saved.cycle < 0 or saved.cycle % 1 ~= 0 then return nil end
	local current = schedule(w.day)
	if saved.cycle > current or saved.cycle < current - 1 then return nil end
	local opening = saved.cycle * X.YEAR_DAYS + X.OPEN_DAY
	if opening > w.day then return nil end
	if saved.host == nil then return { cycle = saved.cycle, offers = {} } end
	local host = type(saved.host) == "string" and w.towns[saved.host]
	if not host or type(saved.offers) ~= "table" or #saved.offers > X.MAX_OFFERS then return nil end
	local restored = { cycle = saved.cycle, host = host.id, offers = {} }
	local seen = {}
	for _, item in ipairs(saved.offers) do
		if type(item) ~= "table" or type(item.id) ~= "string" or seen[item.id] or not number(item.sent)
			or item.sent < 0 or item.sent > X.MAX_PER_OFFER then return nil end
		local origin = route(w, rules, host, rules.brandById[item.id])
		if not origin or origin.id ~= item.origin then return nil end
		seen[item.id] = true
		table.insert(restored.offers, { id = item.id, origin = origin.id, sent = item.sent })
	end
	if #restored.offers == 0 then return nil end
	if saved.lastDispatchDay ~= nil then
		local n = saved.lastDispatchDay
		if not number(n) or n % 1 ~= 0 or n < opening or n >= opening + X.DURATION_DAYS or n > w.day then return nil end
		restored.lastDispatchDay = n
	end
	-- 재저장 또는 장애 복구 중에 이전 날 전시 운송을 다시 실행하지 않는다.
	if restored.lastDispatchDay == nil then
		for _, offer in ipairs(restored.offers) do if offer.sent > 0 then return nil end end
	end
	return restored
end

function X.view(w, rules, portId)
	local cycle, opening = schedule(w.day)
	local elapsed = w.day >= opening
	local event = w.worldExpo
	local result = { eligible = false, atHost = false, offers = {}, worldDay = w.day,
		nextIn = (if elapsed then opening + X.YEAR_DAYS else opening) - w.day }
	if event and event.cycle == cycle and elapsed then
		local host = event.host and w.towns[event.host]
		result.hostId, result.hostName = event.host, host and host.name or nil
		result.atHost = host ~= nil and host.id == portId
		result.state = if not host then "no_host" elseif w.day < opening + X.DURATION_DAYS then "open" else "closed"
		if result.state == "open" then
			result.remaining = opening + X.DURATION_DAYS - w.day
			if result.atHost then
				for _, offer in ipairs(event.offers) do
					local good = rules.goods[offer.id]
					local origin = route(w, rules, host, rules.brandById[offer.id])
					if good and origin then
						local supply = if offer.sent > 0 then math.max(0, rules.supply(host, offer.id) or 0) else 0
						table.insert(result.offers, { id = offer.id, name = good.name, origin = origin.name, originId = origin.id,
							arrived = offer.sent > 0, supply = supply })
					end
				end
			end
		end
	else
		result.eligible = contender(w, rules, w.towns[portId]) ~= nil
		result.state = if result.eligible then "eligible" else "pending"
	end
	return result
end

return X

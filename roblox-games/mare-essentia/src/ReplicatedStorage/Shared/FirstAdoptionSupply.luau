--!nonstrict
-- 최초 채택 도시의 단기 조달. 기존 세계 스냅샷의 최초 채택 증거에 붙여 저장한다.
-- 실제 계약은 플레이어 화물의 내구성 있는 예약과 세계경제의 원자 정산이 모두 연결된 경우에만 노출한다.
local P = {}
P.DURATION = 30
P.MAX_UNITS = 40
P.TARGET_DAYS = 8

-- 기존 E.CIVIL_TECH.resource와 일치해야 한다. 역사 연도, 상상한 재료나 공용 곡물은 쓰지 않는다.
local RESOURCES = { dry_dock = "timber", steam_pumping = "coal", industrial_metallurgy = "iron" }

local function number(value)
	return type(value) == "number" and value == value and value >= 0 and value < 1e14
end

local function integer(value)
	return number(value) and value == math.floor(value)
end

local function key(value)
	return type(value) == "string" and #value > 0 and #value <= 96
end

local function townGood(town, goodId)
	local stock = town and town.stock and town.stock[goodId]
	local demand = town and town.dem and town.dem[goodId]
	if not number(stock) or not number(demand) or demand <= 0 then return nil end
	return stock, demand
end

local function contractId(techId, portId)
	return "first_supply:" .. techId .. ":" .. portId
end

local function cityAdopted(town, techId, portId)
	return type(town) == "table" and town.id == portId and town.civTech and town.civTech[techId] == true
end

local function needAt(town, goodId)
	local stock, demand = townGood(town, goodId)
	if not stock then return 0 end
	return math.clamp(math.ceil(demand * P.TARGET_DAYS - stock), 0, P.MAX_UNITS)
end

-- 실제 최초 채택 직후 1회만 호출한다. 연료·건설재 수요가 없으면 최초 기록만 남는다.
function P.open(node, town, day, tradeAbsorb)
	local goodId = node and RESOURCES[node.id]
	if not goodId or node.resource ~= goodId or not key(town and town.id) or not integer(day)
		or not cityAdopted(town, node.id, town.id) or type(tradeAbsorb) ~= "function" then return nil end
	local need = needAt(town, goodId)
	local absorption = if need > 0 then tradeAbsorb(town, goodId) else nil
	local unitEstimate = town.price and town.price[goodId]
	if type(unitEstimate) ~= "number" then return nil end
	local price: number = unitEstimate
	if not integer(absorption) or absorption <= 0 or not number(price) or price <= 0
		or not number(town.treasury) or town.treasury < math.ceil(price) then return nil end
	return {
		id = contractId(node.id, town.id), techId = node.id, portId = town.id, goodId = goodId,
		opened = day, expires = day + P.DURATION, quantity = math.min(need, absorption),
		delivered = 0, receipts = {},
	}
end

local function matching(s, id, portId, goodId)
	return type(s) == "table" and key(s.techId) and key(portId) and RESOURCES[s.techId] == goodId
		and s.portId == portId and s.goodId == goodId and s.id == id and id == contractId(s.techId, portId)
end

-- 보관된 증서는 수량 합과 완전히 일치해야 다시 사용한다. 잔여량이 음수인 기록은 되살리지 않는다.
function P.restore(raw, techId, portId, adoptedDay, worldDay)
	local goodId = RESOURCES[techId]
	if not key(techId) or not key(portId) or not goodId
		or not matching(raw, contractId(techId, portId), portId, goodId) or raw.techId ~= techId
		or not integer(adoptedDay) or not integer(worldDay) or raw.opened ~= adoptedDay or raw.opened > worldDay
		or raw.expires ~= adoptedDay + P.DURATION or not integer(raw.quantity) or raw.quantity < 1 or raw.quantity > P.MAX_UNITS
		or not integer(raw.delivered) or raw.delivered > raw.quantity or type(raw.receipts) ~= "table" then return nil end
	local out = table.clone(raw)
	out.receipts = {}
	local counted = 0
	for op, row in pairs(raw.receipts) do
		if not key(op) or type(row) ~= "table" or not integer(row.amount) or row.amount < 1 or row.amount > raw.quantity
			or not integer(row.paid) or row.paid < 1 or not integer(row.cost) or row.cost < row.paid
			or not integer(row.day) or row.day < raw.opened or row.day >= raw.expires or row.day > worldDay then return nil end
		counted += row.amount
		if counted > raw.quantity then return nil end
		out.receipts[op] = { amount = row.amount, paid = row.paid, cost = row.cost, day = row.day }
	end
	return if counted == raw.delivered then out else nil
end

-- 표시 가능한 수량. 현재 가격·재정의 세부 판정은 같은 서버의 실제 거래 견적을 추가로 사용한다.
function P.available(s, town, day, minCost)
	if type(s) ~= "table" or not matching(s, s.id, s.portId, s.goodId)
		or not cityAdopted(town, s.techId, s.portId) or not integer(day) or not integer(s.opened)
		or not integer(s.expires) or s.expires ~= s.opened + P.DURATION or day < s.opened or day >= s.expires
		or not integer(s.quantity) or s.quantity > P.MAX_UNITS or not integer(s.delivered) or s.delivered >= s.quantity
		or not number(town.treasury) or not integer(minCost) or minCost < 1 or town.treasury < minCost then return 0 end
	return math.min(s.quantity - s.delivered, needAt(town, s.goodId))
end

-- 실제 서버 운송 예약으로 만들어진 양·가격·증서만 전달한다. 클라이언트 액수나 증서는 전달하지 않는다.
-- 세계 UpdateAsync의 권위 있는 사본에서만 호출. 실패하면 어떤 세계나 플레이어 보상도 변경하지 않는다.
function P.settle(s, town, day, order, tradeGive)
	if type(order) ~= "table" or not matching(s, order.contractId, order.portId, order.goodId)
		or not key(order.opId) or not integer(order.amount) or order.amount < 1 or order.amount > P.MAX_UNITS
		or not integer(order.paid) or order.paid < 1 or not integer(order.cost) or order.cost < order.paid
		or type(s.receipts) ~= "table" or not integer(day) or type(tradeGive) ~= "function" then return "denied" end
	local prior = s.receipts[order.opId]
	if prior then
		if prior.amount == order.amount and prior.paid == order.paid and prior.cost == order.cost then
			return "replay", table.clone(prior)
		end
		return "denied"
	end
	local cap = P.available(s, town, day, order.cost)
	if order.amount > cap then return "denied" end
	tradeGive(town, order.goodId, order.amount)
	town.treasury -= order.cost
	s.delivered += order.amount
	local row = { amount = order.amount, paid = order.paid, cost = order.cost, day = day }
	s.receipts[order.opId] = row
	return "settled", table.clone(row)
end

return P

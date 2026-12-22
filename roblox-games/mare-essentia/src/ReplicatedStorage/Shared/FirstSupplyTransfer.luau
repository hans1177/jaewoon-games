--!nonstrict
-- 도시 조달 화물을 기존 플레이어 장부에 예약하고 확정/반환한다.
-- 클라이언트 번호는 재시도 분리에만 쓰고, 세계 증서 번호와 수량·가격은 서버가 정한다.
local M = {}
local MAX_PAID_REQUESTS = 120 -- 3개 확정 기술 × 계약 최대 40개, 실제 지급 1개 이상.
local MAX_COINS = 1000000000

local function finite(value)
	return type(value) == "number" and value == value and value >= 0 and value < 1e14
end

local function int(value)
	return finite(value) and value == math.floor(value)
end

function M.isId(value)
	return type(value) == "string" and #value == 36 and string.match(value, "^[%x%-]+$") ~= nil
end

local function order(r)
	if type(r) ~= "table" or not M.isId(r.opId) or not M.isId(r.requestId) or type(r.contractId) ~= "string"
		or #r.contractId > 96 or type(r.portId) ~= "string" or #r.portId > 64
		or type(r.goodId) ~= "string" or #r.goodId > 64 or not int(r.amount) or r.amount < 1 or r.amount > 40
		or not int(r.paid) or r.paid < 1 or not int(r.cost) or r.cost < r.paid then return nil end
	return { opId = r.opId, requestId = r.requestId, contractId = r.contractId, portId = r.portId, goodId = r.goodId,
		amount = r.amount, paid = r.paid, cost = r.cost }
end

local function same(a, b)
	if a == nil or b == nil then return a == b end
	return a.opId == b.opId and a.stage == b.stage
end

function M.restore(raw, ports)
	if type(raw) ~= "table" then return nil end
	local r = order(raw)
	if not r or (raw.stage ~= "reserved" and raw.stage ~= "paid" and raw.stage ~= "refunded")
		or not (ports.Ports[r.portId] and ports.Goods[r.goodId])
		or not int(raw.beforeOwned) or raw.beforeOwned < r.amount or raw.beforeOwned > 1000000
		or not finite(raw.basis) or raw.basis > 1000000 or type(raw.paidRequests) ~= "table" then return nil end
	r.stage, r.beforeOwned, r.basis, r.paidRequests = raw.stage, raw.beforeOwned, raw.basis, {}
	local count = 0
	for id, row in pairs(raw.paidRequests) do
		if not M.isId(id) or type(row) ~= "table" or type(row.contractId) ~= "string" or #row.contractId > 96
			or not ports.Goods[row.goodId] or not int(row.amount) or row.amount < 1 or row.amount > 40
			or not int(row.paid) or row.paid < 1 or row.paid > MAX_COINS then return nil end
		count += 1
		if count > MAX_PAID_REQUESTS then return nil end
		r.paidRequests[id] = { contractId = row.contractId, goodId = row.goodId, amount = row.amount, paid = row.paid }
	end
	local paid = r.paidRequests[r.requestId]
	if raw.stage == "paid" then
		if not paid or paid.contractId ~= r.contractId or paid.goodId ~= r.goodId or paid.amount ~= r.amount or paid.paid ~= r.paid then return nil end
	elseif paid then
		return nil
	end
	return r
end

-- 일반 자동 저장이 다른 접속의 예약·지급 영수증을 덮어쓰지 못하게 한다.
function M.regularWrite(previous, data, ports)
	local before = if type(previous) == "table" then previous.municipalSale else nil
	local after = data.municipalSale
	if before == nil and after == nil then return true end
	local a, b = M.restore(before, ports), M.restore(after, ports)
	if (before ~= nil and not a) or (after ~= nil and not b) or (a and a.stage == "reserved") then return false end
	if (if type(previous) == "table" then previous.campaignId else nil) ~= data.campaignId then return after == nil end
	return same(a, b)
end

-- 유효한 희귀 화물은 건드리지 않는다. 조달에는 일반 화물만 예약한다.
function M.reserve(data, quote, requestId, opId)
	local before = data.municipalSale
	local prior = before and before.paidRequests[requestId]
	if prior then
		return nil, "paid", prior
	end
	if before and before.stage == "reserved" then return nil, "pending" end
	if before then
		local paid = 0
		for _ in pairs(before.paidRequests) do paid += 1 end
		if paid >= MAX_PAID_REQUESTS then return nil, "invalid" end
	end
	local r = table.clone(quote)
	r.requestId, r.opId = requestId, opId
	r = order(r)
	if not r then return nil, "invalid" end
	local owned = data.cargo[r.goodId] or 0
	local rare = data.stats and data.stats.tradeFun and data.stats.tradeFun.rare and data.stats.tradeFun.rare[r.goodId]
	local rareQty = if rare and int(rare.qty) and finite(rare.untilDay) and rare.untilDay >= data.day then rare.qty else 0
	local basis = data.basis[r.goodId] or 0
	if not int(owned) or owned > 1000000 or owned - rareQty < r.amount or not finite(basis)
		or basis > 1000000 or not int(data.coins) or data.coins + r.paid > MAX_COINS then return nil, "cargo" end
	r.stage, r.beforeOwned, r.basis = "reserved", owned, basis
	r.paidRequests = if before then table.clone(before.paidRequests) else {}
	local copy = table.clone(data)
	copy.cargo, copy.basis = table.clone(data.cargo), table.clone(data.basis)
	copy.cargo[r.goodId] = if owned > r.amount then owned - r.amount else nil
	if not copy.cargo[r.goodId] then copy.basis[r.goodId] = nil end
	copy.municipalSale = r
	return copy, "reserved"
end

function M.reserveDecision(previous, candidate, expected, ports)
	local raw = if type(previous) == "table" then previous.municipalSale else nil
	local seen = M.restore(raw, ports)
	if raw ~= nil and not seen then return "stale" end
	local new = M.restore(candidate.municipalSale, ports)
	if not new or new.stage ~= "reserved" then return "stale" end
	if seen and seen.opId == new.opId then return "replay" end
	if seen and seen.stage == "reserved" then return "stale" end
	return if same(seen, expected) then "write" else "stale"
end

function M.matchesRequest(old, p)
	return old and old.contractId == p.firstSupplyId and old.goodId == p.goodId and old.amount == p.amount
end

-- Callback receives the latest stored reserved snapshot, not a mutable player view.
function M.finish(previous, op, result, receipt, ports)
	local r = type(previous) == "table" and M.restore(previous.municipalSale, ports)
	if not r or not M.isId(op) or r.opId ~= op then return nil, "stale" end
	if r.stage ~= "reserved" then return previous, r.stage, false end
	if type(previous.cargo) ~= "table" or type(previous.basis) ~= "table" or (previous.cargo[r.goodId] or 0) ~= r.beforeOwned - r.amount or previous.portId ~= r.portId
		or not int(previous.coins) or previous.coins + r.paid > MAX_COINS then return nil, "stale" end
	if result ~= "denied" and not ((result == "settled" or result == "replay") and type(receipt) == "table"
		and receipt.amount == r.amount and receipt.paid == r.paid and receipt.cost == r.cost) then return nil, "pending" end
	local copy = table.clone(previous)
	copy.municipalSale = r
	if result == "denied" then
		copy.cargo, copy.basis = table.clone(previous.cargo), table.clone(previous.basis)
		copy.cargo[r.goodId], copy.basis[r.goodId] = r.beforeOwned, r.basis
		r.stage = "refunded"
	else
		copy.coins += r.paid
		r.stage = "paid"
		r.paidRequests[r.requestId] = { contractId = r.contractId, goodId = r.goodId, amount = r.amount, paid = r.paid }
	end
	return copy, r.stage, true
end

return M

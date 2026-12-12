--!strict
-- 교역 가격 계산. 서버에서만 결과를 신뢰한다.

local Data = require(script.Parent.Ports)

local TradeMath = {}

local PRODUCE_MULT = 0.7 -- 특산품은 싸다
TradeMath.PRODUCE_MULT = PRODUCE_MULT
TradeMath.DEMAND_MULT = 1.4
local DEMAND_MULT = 1.4 -- 수요 품목은 비싸다
local STEP = 0.02 -- 한 개 거래당 재고 계수 변동
local MIN_STOCK_MULT = 0.5
local MAX_STOCK_MULT = 2.0

-- 되팔 때 받는 비율. 최대치를 0.95로 묶어서 같은 항구에서 사고 바로 팔아 이득 보는 것을 막는다.
TradeMath.BASE_SELL_RATE = 0.88
TradeMath.MAX_SELL_RATE = 0.95

function TradeMath.sellRate(bonus: number): number
	return math.clamp(TradeMath.BASE_SELL_RATE + bonus, TradeMath.BASE_SELL_RATE, TradeMath.MAX_SELL_RATE)
end

-- stockMult: 항구 재고 계수. 1.0이 기준, 사면 오르고 팔면 내린다.
function TradeMath.getPrice(portId: string, goodId: string, stockMult: number?, eventMult: number?): number
	local port = Data.Ports[portId]
	local good = Data.Goods[goodId]
	assert(port, "unknown port: " .. portId)
	assert(good, "unknown good: " .. goodId)

	local mult = 1.0
	if table.find(port.produces, goodId) then
		mult = PRODUCE_MULT
	elseif table.find(port.demands, goodId) then
		mult = DEMAND_MULT
	end

	local stock = math.clamp(stockMult or 1.0, MIN_STOCK_MULT, MAX_STOCK_MULT)
	local event = eventMult or 1.0

	return math.max(1, math.floor(good.basePrice * mult * stock * event + 0.5))
end

function TradeMath.sellPrice(portId: string, goodId: string, stockMult: number?, rate: number, eventMult: number?): number
	return math.max(1, math.floor(TradeMath.getPrice(portId, goodId, stockMult, eventMult) * rate))
end

-- 사면 재고 계수가 오른다 (가격 상승), 팔면 내린다.
function TradeMath.nextStockMult(current: number, amount: number, isBuying: boolean): number
	local delta = STEP * amount
	local nextValue = if isBuying then current + delta else current - delta
	return math.clamp(nextValue, MIN_STOCK_MULT, MAX_STOCK_MULT)
end

-- 시간이 지나면 기준값 1.0으로 회복
function TradeMath.recover(current: number, dt: number): number
	local rate = 0.01 * dt
	if current > 1 then
		return math.max(1, current - rate)
	end
	return math.min(1, current + rate)
end


-- [상품 포획] 서버와 화면 예측이 같은 고정 시간 간격 계산을 사용한다.
-- 위치 0=아래, 1=위. 상품별 진동·급전환, 점차 좁아지는 포획 범위.
TradeMath.CAPTURE_STEP = 0.05
TradeMath.CAPTURE_ROUND_TICKS = 114
TradeMath.CAPTURE_ROUNDS = 7

function TradeMath.captureNew(): any
	return { tick = 0, round = 1, pos = 0.5, velocity = 0, progress = 0, caught = 0, missed = 0, done = false, held = false }
end

function TradeMath.captureTarget(item: any, round: number, t: number): number
	local phase = item.phase
	local speed = item.speed + (round - 1) * 0.12
	local wave = math.sin(t * speed + phase) * (0.16 + round * 0.012)
	local turn = math.sin(t * speed * 2.3 + phase * 1.7) * (0.04 + round * 0.006)
	local burst = math.sin(t * speed * 0.61 + phase * 0.7)
	local dart = math.max(0, math.abs(burst) - 0.74) * (if burst >= 0 then 1 else -1) * 0.38
	return math.clamp(0.5 + wave + turn + dart, 0.08, 0.92)
end

function TradeMath.captureHalf(round: number): number
	return math.max(0.105, 0.175 - (round - 1) * 0.011)
end

function TradeMath.captureAdvance(s: any, items: {any}, elapsed: number)
	local dt = TradeMath.CAPTURE_STEP
	local span = TradeMath.CAPTURE_ROUND_TICKS
	local maxTick = span * TradeMath.CAPTURE_ROUNDS
	local targetTick = math.clamp(math.floor(elapsed / dt + 0.00001), s.tick, maxTick)
	while s.tick < targetTick do
		s.tick += 1
		local localTick = (s.tick - 1) % span + 1
		local desired = if s.held then 0.90 else -0.90
		s.velocity += math.clamp(desired - s.velocity, -6 * dt, 6 * dt)
		s.pos = math.clamp(s.pos + s.velocity * dt, 0.04, 0.96)
		if s.pos <= 0.04 or s.pos >= 0.96 then s.velocity = 0 end
		if not s.done then
			local y = TradeMath.captureTarget(items[s.round], s.round, localTick * dt)
			local inside = math.abs(y - s.pos) <= TradeMath.captureHalf(s.round)
			s.progress = math.clamp(s.progress + (if inside then dt / 2.65 else -dt / 4.6), 0, 1)
			if s.progress >= 1 then s.caught += 1; s.done = true end
		end
		if localTick == span then
			if not s.done then s.missed += 1 end
			if s.round < TradeMath.CAPTURE_ROUNDS then
				s.round += 1
				s.progress, s.done, s.pos, s.velocity = 0, false, 0.5, 0
			end
		end
	end
end

function TradeMath.captureDiscount(s: any): number
	if s.caught == 7 and s.missed == 0 then return 12 end
	if s.caught >= 5 then return 8 end
	if s.caught >= 3 then return 4 end
	return 0
end

-- [항구 화물 무한계단] 서버 시각과 실제 입력만 판정한다.
TradeMath.STAIR_DURATION = 45
TradeMath.STAIR_MIN_INPUT = 0.16
function TradeMath.stairNew(): any
	return { step = 0, dir = 1, energy = 3.2, last = 0, lastInput = -1, seq = 0, done = false, fallen = false }
end
function TradeMath.stairAdvance(s: any, elapsed: number)
	if s.done then return end
	local t = math.clamp(elapsed, s.last, TradeMath.STAIR_DURATION)
	s.energy = math.max(0, s.energy - (t - s.last))
	s.last = t
	if s.energy <= 0 or t >= TradeMath.STAIR_DURATION then s.done = true end
end
function TradeMath.stairInput(s: any, route: {number}, elapsed: number, action: string, seq: number): boolean
	TradeMath.stairAdvance(s, elapsed)
	if s.done or seq <= s.seq or elapsed - s.lastInput < TradeMath.STAIR_MIN_INPUT then return false end
	if action ~= "turn" and action ~= "step" then return false end
	s.seq, s.lastInput = seq, elapsed
	if action == "turn" then
		s.dir = -s.dir
	elseif s.dir ~= route[s.step + 1] then
		s.fallen, s.done = true, true
	else
		s.step += 1
		s.energy = math.min(5, s.energy + 0.38)
		if s.step >= #route then s.done = true end
	end
	return true
end
function TradeMath.stairDiscount(s: any): number
	if s.step >= 90 then return 12 end
	if s.step >= 65 then return 8 end
	if s.step >= 40 then return 4 end
	return 0
end

-- A deterministic skill reel. The ordered good reaches the line once in the scoring window.
TradeMath.REEL_DURATION = 3.65
TradeMath.REEL_INPUT_START = 2.35
local REEL_TARGET = 3.0
function TradeMath.reelPosition(elapsed: number): number
	if elapsed <= REEL_TARGET then
		local t = math.clamp(elapsed / REEL_TARGET, 0, 1)
		return 24 * (1 - (1 - t) ^ 3) + 6 * t * t * (t - 1)
	end
	return 24 + math.min(elapsed - REEL_TARGET, TradeMath.REEL_DURATION - REEL_TARGET) * 2
end
function TradeMath.reelGrade(elapsed: number): number
	if elapsed < TradeMath.REEL_INPUT_START or elapsed > TradeMath.REEL_DURATION then return 0 end
	local errorFromLine = math.abs(TradeMath.reelPosition(elapsed) - 24)
	return if errorFromLine <= 0.23 then 12 elseif errorFromLine <= 0.47 then 8 elseif errorFromLine <= 0.78 then 4 else 0
end

return TradeMath

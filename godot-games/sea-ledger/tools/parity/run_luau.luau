-- 로블록스 원본 쪽 계산. parity.py 가 CASES 줄을 채워 Shared 모듈 폴더 옆에서 luau 로 돌린다(파일 읽기 없는 CLI).
local Ports = require("./Ports")
local TradeMath = require("./TradeMath")
local Voyage = require("./Voyage")
local SeaRoutes = require("./SeaRoutes")
local Combat = require("./Combat")
local SeaCards = require("./SeaCards")
local Harbor = require("./Harbor")
local Careers = require("./Careers")
local PortOrderM = require("./PortOrder")
local CASES = nil --@@CASES@@
--@@ENC@@
local out = { price = {}, sellPrice = {}, sellRate = {}, stock = {}, recover = {}, supplies = {}, plan = {}, weather = {}, route = {}, combat = {}, equiv = {}, reward = {}, events = {}, seacards = {}, harborWave = {}, harborFest = {}, career = {}, orderTarget = {}, reel = {} }
local pids = {} for id in Ports.Ports do table.insert(pids, id) end table.sort(pids)
local gids = {} for id in Ports.Goods do table.insert(gids, id) end table.sort(gids)
for pi = 1, #pids, 9 do -- 항구 9곳마다 하나(약 20곳) × 모든 품목
	local p = pids[pi]
	for _, g in gids do
		for _, s in CASES.stock do for _, e in CASES.event do
			out.price[p .. "|" .. g .. "|" .. s .. "|" .. e] = TradeMath.getPrice(p, g, s, e)
			for _, b in CASES.sellBonus do
				out.sellPrice[p .. "|" .. g .. "|" .. s .. "|" .. e .. "|" .. b] = TradeMath.sellPrice(p, g, s, TradeMath.sellRate(b), e)
			end
		end end
	end
end
for _, b in CASES.sellBonus do out.sellRate[tostring(b)] = TradeMath.sellRate(b) end
for i, c in CASES.stockSteps do out.stock[tostring(i)] = TradeMath.nextStockMult(c[1], c[2], c[3]) end
for i, c in CASES.recover do out.recover[tostring(i)] = TradeMath.recover(c[1], c[2]) end
for _, c in CASES.crew do out.supplies[tostring(c)] = Voyage.suppliesPerDay(c) end
for i, c in CASES.plans do local r = Voyage.plan(c[1], false, 0, 0, c[2], c[4] and c[3] or c[3], c[4]) out.plan[tostring(i)] = { days = r.days, supplies = r.supplies } end
for _, p in CASES.weatherPorts do for d = 0, CASES.weatherDays - 1 do local w = Voyage.weather(d, p) out.weather[p .. "|" .. d] = { id = w.id, wind = w.wind } end end
for _, r in CASES.routes do out.route[r[1] .. "|" .. r[2]] = SeaRoutes.lengthKm(r[1], r[2], Ports.Ports) end
local function lcg(seed)
	local x = math.floor(seed) % 2147483647
	if x <= 0 then x += 2147483646 end
	return function() x = (x * 48271) % 2147483647 return x / 2147483647 end
end
for pi, pl in CASES.combat.players do
	for _, lv in CASES.combat.levels do
		for _, sd in CASES.combat.seeds do
			local rng = lcg(sd * 31 + lv)
			local foe = Combat.pirate(lv, rng)
			local r = Combat.run(pl, foe, rng, false)
			out.combat[pi .. "|" .. lv .. "|" .. sd] = { winner = r.winner, reason = r.reason, rounds = r.rounds, ah = r.a.hull, ac = r.a.crew, bh = r.b.hull, bc = r.b.crew, foe = foe.name, log = table.concat(r.log, "\n") }
		end
	end
end
for i, e in CASES.combat.equiv do out.equiv[tostring(i)] = Combat.equivalentLevel(e[1], e[2], e[3]) end
for _, lv in CASES.combat.levels do local w = Combat.pirateReward(lv) out.reward[tostring(lv)] = { coins = w.coins, xp = w.xp, fame = w.fame } end
for _, sd in CASES.events.seeds do for _, dd in CASES.events.days do for _, wid in CASES.events.weather do for _, kr in CASES.events.kraken do
	local ev = Voyage.rollEvent(lcg(sd * 7 + dd), dd, wid, kr)
	out.events[sd .. "|" .. dd .. "|" .. wid .. "|" .. tostring(kr)] = { kind = ev.kind, amount = ev.amount }
end end end end
for _, sd in CASES.seacards.seeds do for _, r in CASES.seacards.routes do for _, dd in CASES.seacards.days do for _, ek in CASES.seacards.events do
	local a, b = Ports.Ports[r[1]], Ports.Ports[r[2]]
	local got = SeaCards.roll(a.lat, a.lon, b.lat, b.lon, ek, dd, lcg(sd * 13 + dd), {})
	out.seacards[sd .. "|" .. r[1] .. "|" .. r[2] .. "|" .. dd .. "|" .. ek] = got or "none"
end end end end
-- 항구 파동·축제(원판 Shared/Harbor)
for _, p in CASES.harbor.ports do for _, d in CASES.harbor.days do out.harborWave[p .. "|" .. d] = Harbor.portWave(p, d) end end
for _, r in CASES.harbor.regions do for d = 0, 400, 3 do local f = Harbor.festivalAt(r, d) out.harborFest[r .. "|" .. d] = if f then f.day else -1 end end
-- 경력(원판 Shared/Careers): 다음 레벨 경험치·보너스, 경험치 누적 시나리오
for lv = 1, 31 do out.career["next|" .. lv] = Careers.xpForNext(lv); out.career["sell|" .. lv] = Careers.sellBonus(lv); out.career["disc|" .. lv] = Careers.discoverBonus(lv) end
for _, seq in CASES.career do
	local cs = Careers.new()
	local key = table.concat(seq, ",")
	for _, a in seq do Careers.addXp(cs, "trade", a) end
	out.career["add|" .. key] = cs.trade.level * 100000 + cs.trade.xp
end
-- 항구 치안 목표·이름(원판 Shared/PortOrder)
for _, c in CASES.order do
	local key = table.concat({ c[1], c[2], tostring(c[3]), tostring(c[4]), tostring(c[5]) }, "|")
	out.orderTarget[key] = PortOrderM.target(c[1], c[2], c[3], c[4], c[5])
	local nm = PortOrderM.labelOf(c[3] - 1500)
	local idx = 0
	for j, l in PortOrderM.LABELS do if l.name == nm then idx = j end end
	out.orderTarget["label|" .. tostring(c[3] - 1500)] = idx
end
-- 흥정 회전판(원판 TradeMath.reelPosition·reelGrade): 0~3.8초 0.01초 간격
for k = 0, 380 do local e = k / 100; out.reel["pos|" .. k] = TradeMath.reelPosition(e); out.reel["grade|" .. k] = TradeMath.reelGrade(e) end
print("PARITY " .. enc(out))

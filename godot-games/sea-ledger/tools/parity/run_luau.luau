-- 로블록스 원본 쪽 계산. parity.py 가 CASES 줄을 채워 Shared 모듈 폴더 옆에서 luau 로 돌린다(파일 읽기 없는 CLI).
local Ports = require("./Ports")
local TradeMath = require("./TradeMath")
local Voyage = require("./Voyage")
local SeaRoutes = require("./SeaRoutes")
local CASES = nil --@@CASES@@
--@@ENC@@
local out = { price = {}, sellPrice = {}, sellRate = {}, stock = {}, recover = {}, supplies = {}, plan = {}, weather = {}, route = {} }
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
print("PARITY " .. enc(out))

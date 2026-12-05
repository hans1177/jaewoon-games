-- economy_sim.luau · 시세 모의실험·보상 균형(바이브 엔진 v6 경제). 판정보다 '보고'가 목적이라 크게 어긋날 때만 실패한다.
-- 모든 항구 쌍에서 '여기서 싸게(특산) → 저기서 비싸게(수요)' 한 칸당 하루 이익을 계산해 너무 쉬운 항로를 찾는다.
local Ports = require("./Shared/Ports")
local TM = require("./Shared/TradeMath")
local Voyage = require("./Shared/Voyage")
local SC = require("./Shared/StoryChapters")
local KM_PER_DAY = 134 -- 2026-11-29 자동 플레이 로봇 실측: 이스탄불→이즈미르 534km 4일
local rate = TM.sellRate(0)
local routes = {}
local ids = {}
for id in Ports.Ports do table.insert(ids, id) end
table.sort(ids)
for _, a in ids do
	local A = Ports.Ports[a]
	for _, b in ids do
		local B = Ports.Ports[b]
		if a ~= b and A.lat and B.lat then
			local demand = {}
			for _, g in B.demands or {} do demand[g] = true end
			local km = Voyage.distanceKm(A.lat, A.lon or 0, B.lat, B.lon or 0)
			local days = math.max(1, math.ceil(km / KM_PER_DAY))
			for _, g in A.produces or {} do
				if demand[g] and Ports.Goods[g] then
					local buy = TM.getPrice(a, g, 1)
					local sell = TM.sellPrice(b, g, 1, rate)
					local perDay = (sell - buy) / days
					table.insert(routes, { a = a, b = b, g = g, buy = buy, sell = sell, days = days, perDay = perDay })
				end
			end
		end
	end
end
table.sort(routes, function(x, y) return x.perDay > y.perDay end)
local med = routes[math.max(1, math.floor(#routes / 2))].perDay
print(string.format("시세 모의실험: 항로·품목 %d가지 · 한 칸 하루 이익 중앙값 %.1f코인", #routes, med))
print("가장 쉬운 항로 10 (한 칸 하루 이익):")
for i = 1, math.min(10, #routes) do
	local r = routes[i]
	print(string.format("  %2d. %s→%s %s  살 %d 팔 %d · %d일 · 하루 %.1f%s", i, r.a, r.b, r.g, r.buy, r.sell, r.days, r.perDay, if r.perDay > med * 8 then "  ⚠ 중앙값 8배↑" else ""))
end
local loss = 0
for _, r in routes do if r.perDay < 0 then loss += 1 end end
print(string.format("손해 보는 특산→수요 항로: %d가지(%.0f%%)", loss, loss / math.max(1, #routes) * 100))
-- 보상 균형: 메인 퀘스트 보상 vs 20칸 화물로 같은 날수 교역
local sum, n = 0, 0
for _, q in SC.Quests do
	if q.rewardCoins then sum += q.rewardCoins; n += 1 end
end
local avgQuest = sum / math.max(1, n)
print(string.format("보상 균형: 메인 퀘스트 평균 보상 %.0f코인 ≈ 20칸 화물 중앙값 항로 %.1f일 교역", avgQuest, avgQuest / math.max(0.01, med * 20)))
-- 실패 기준: 한 번 거래에 산 값의 4배 넘게 받는 항로(가격 표 오류 의심). 중앙값 대비 몇 배는 보고만 한다.
local absurd = {}
for _, r in routes do
	if r.buy > 0 and r.sell / r.buy > 4 then table.insert(absurd, r.a .. "→" .. r.b .. " " .. r.g) end
end
print(string.format("산 값의 4배↑ 항로: %d가지 %s", #absurd, table.concat(absurd, ", ", 1, math.min(#absurd, 5))))
local ok = #routes > 0 and med == med and #absurd == 0
print(string.format("시세 모의실험 결과: %s", if ok then "통과" else "실패(극단적인 항로)"))
if not ok then error("시세 모의실험: 극단적인 항로") end

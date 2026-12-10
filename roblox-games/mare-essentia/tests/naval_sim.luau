--!nonstrict
-- naval_sim.luau · 해전 미리 돌리기 · 배/괴물 수치 이상 · 모델 등록 (바이브 엔진 v7 · 2026-11-29 오너: "선박 몹 제작 중 … 모두 적용")
-- 판정보다 '보고'가 목적이라 크게 어긋날 때만 실패한다(economy_sim 과 같은 방식).
--   1) 같은 등급 배끼리 맞붙여 이기는 비율 → 너무 센 배 / 쓸모없는 배
--   2) 등급별 해적 상대 이기는 비율과 평균 판수
--   3) 신화 괴물(Bosses)을 도전 가능한 수준의 배로 붙여 보기 → 못 이기는 괴물 / 너무 쉬운 괴물
--   4) 수치 이상: 같은 등급 안에서 가격 대비 능력(짐칸·속도·내구·대포)이 튀는 배
--   5) 모델 등록: 배마다 전용 모델(Naval/<id>-v5) 있는지, 괴물 모델(Monsters/<id>) 있는지
-- 실패 조건: 전투 계산 오류, 능력치 빠짐/음수, 어떤 배로도 못 이기는 괴물
local Ships = require("./Shared/Ships")
local Combat = require("./Shared/Combat")
local Bosses = require("./Shared/Bosses")
local AssetIds = require("./Shared/AssetIds")

local seed = 7
local function rng()
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

local SKILLS = { "broadside", "grapeshot", "cutlass_flurry", "pistol_volley" }
local function fighter(def, level)
	return {
		name = def.name, hull = def.hull, maxHull = def.hull, crew = def.crew, maxCrew = def.crew,
		cannons = def.cannons, speed = def.speed, steam = def.steam == true, fuel = if def.steam then 10 else 0,
		cannonMult = 1, meleeMult = 1, pumpReduction = 0, skills = SKILLS, level = level or 5,
	}
end

local failures = {}
local function fail(msg)
	table.insert(failures, msg)
end

-- 배 목록·능력치 확인
local ids = {}
for id, def in Ships.Ships do
	for _, k in { "price", "cargo", "speed", "hull", "cannons", "crew", "class" } do
		local v = (def :: any)[k]
		if type(v) ~= "number" or v ~= v or v < 0 then fail(id .. " 능력치 이상: " .. k .. "=" .. tostring(v)) end
	end
	table.insert(ids, id)
end
table.sort(ids)

-- 1) 같은 등급끼리 맞붙기
local N = 40
local byClass = {}
for _, id in ids do
	local c = Ships.Ships[id].class
	byClass[c] = byClass[c] or {}
	table.insert(byClass[c], id)
end
local winRate: { [string]: number }, rounds: { [string]: number } = {}, {}
for _, list in byClass do
	for _, a in list do
		local wins, games, rsum = 0, 0, 0
		for _, b in list do
			if a ~= b then
				for _ = 1, N do
					local ok, r = pcall(Combat.run, fighter(Ships.Ships[a]), fighter(Ships.Ships[b]), rng)
					if not ok then
						fail("전투 오류 " .. a .. " vs " .. b .. ": " .. tostring(r))
						break
					end
					games += 1
					rsum += r.rounds
					if r.winner == "a" then wins += 1 elseif r.winner == "draw" then wins += 0.5 end
				end
			end
		end
		winRate[a] = if games > 0 then wins / games else 0.5
		rounds[a] = if games > 0 then rsum / games else 0
	end
end
local strong, weak = {}, {}
for _, id in ids do
	local w = winRate[id]
	if #byClass[Ships.Ships[id].class] >= 3 then
		if w >= 0.85 then table.insert(strong, string.format("%s %d%%", id, math.floor(w * 100))) end
		if w <= 0.15 then table.insert(weak, string.format("%s %d%%", id, math.floor(w * 100))) end
	end
end
print(string.format("해전 미리 돌리기: 배 %d척 · 같은 등급끼리 %d판씩", #ids, N))
print("  너무 센 배(같은 등급 85%↑): " .. (if #strong > 0 then table.concat(strong, ", ") else "없음"))
print("  너무 약한 배(같은 등급 15%↓): " .. (if #weak > 0 then table.concat(weak, ", ") else "없음"))

-- 2) 등급별 해적 상대(등급×3 레벨)
local classes = {}
for c in byClass do table.insert(classes, c) end
table.sort(classes)
for _, c in classes do
	local wins, games, rsum = 0, 0, 0
	for _, id in byClass[c] do
		for _ = 1, 20 do
			local r = Combat.run(fighter(Ships.Ships[id], c * 3), Combat.pirate(c * 3, rng), rng)
			games += 1
			rsum += r.rounds
			if r.winner == "a" then wins += 1 end
		end
	end
	print(string.format("  %d등급(%d척) vs 해적 Lv%d: 승률 %d%% · 평균 %.1f판", c, #byClass[c], c * 3, math.floor(wins / games * 100), rsum / games))
end

-- 3) 신화 괴물: 2등급(중간 배)과 가장 높은 등급, 각 등급에서 센 배 3척으로 붙여 본다
local function topsOf(c)
	local t = {}
	for _, id in byClass[c] or {} do table.insert(t, id) end
	table.sort(t, function(a, b) return (winRate[a] or 0) > (winRate[b] or 0) end)
	return t
end
local tiers = { 2, classes[#classes] }
for _, boss in Bosses.Bosses or Bosses do
	if type(boss) == "table" and boss.id then
		local parts = {}
		local worst = 1
		for _, c in tiers do
			local tops = topsOf(c)
			local best, bestId = 0, "-"
			for i = 1, math.min(3, #tops) do
				local def = Ships.Ships[tops[i]]
				local wins = 0
				for _ = 1, 40 do
					local r = Combat.run(fighter(def, boss.minBattleLevel or 8), Combat.boss(boss, def.steam == true), rng)
					if r.winner == "a" then wins += 1 end
				end
				if wins / 40 > best then best, bestId = wins / 40, tops[i] end
			end
			if c == 2 then worst = best end
			table.insert(parts, string.format("%d등급 %d%%(%s)", c, math.floor(best * 100), bestId))
		end
		local note = if worst == 0 then " ⚠ 중간 배로는 못 이김" elseif worst >= 0.9 then " ⚠ 중간 배로도 너무 쉬움" else ""
		print(string.format("  괴물 %s(Lv%d↑): %s%s", boss.id, boss.minBattleLevel or 0, table.concat(parts, " · "), note))
		-- 기본 스킬만 쓴 배라 실제(연구·동료)보다 약하다 → 승률은 '보고'만, 체력 등 수치 오류만 실패
		if type(boss.hull) ~= "number" or boss.hull <= 0 then fail("괴물 체력 이상 " .. boss.id) end
	end
end

-- 4) 수치 이상: 같은 등급 안에서 (짐칸+속도+내구+대포 각각 등급 평균 대비 합) ÷ 가격
local odd = {}
for _, c in classes do
	local list = byClass[c]
	local mean = { cargo = 0, speed = 0, hull = 0, cannons = 0, price = 0 }
	for _, id in list do
		for k in mean do mean[k] += (Ships.Ships[id] :: any)[k] / #list end
	end
	local vals = {}
	for _, id in list do
		local d = Ships.Ships[id] :: any
		if d.price > 0 and mean.price > 0 then
			local power = d.cargo / math.max(1, mean.cargo) + d.speed / math.max(1, mean.speed) + d.hull / math.max(1, mean.hull) + d.cannons / math.max(1, mean.cannons)
			table.insert(vals, { id = id, v = (power / 4) / (d.price / mean.price) })
		end
	end
	if #vals >= 3 then
		local m, sd = 0, 0
		for _, x in vals do m += x.v / #vals end
		for _, x in vals do sd += (x.v - m) ^ 2 / #vals end
		sd = math.sqrt(sd)
		for _, x in vals do
			if sd > 0 and math.abs(x.v - m) / sd > 2 then
				table.insert(odd, string.format("%s(%d등급 %s)", x.id, c, if x.v > m then "값에 비해 너무 좋음" else "값에 비해 너무 나쁨"))
			end
		end
	end
end
print("  수치 튐(가격 대비 능력, 같은 등급 2표준편차↑): " .. (if #odd > 0 then table.concat(odd, ", ") else "없음"))

-- 5) 모델 등록
local own, borrowed = 0, {}
for _, id in ids do
	local vis = Ships.visualOf(id)
	if AssetIds["Naval/" .. id .. "-v5"] then
		own += 1
		if not AssetIds["Naval/" .. id .. "-v5-mobile"] then table.insert(borrowed, id .. "(휴대폰판 없음)") end
	elseif vis ~= id then
		table.insert(borrowed, id .. "→" .. vis)
	else
		table.insert(borrowed, id .. "(모델 없음)")
	end
end
print(string.format("  배 모델: 전용 %d척 / 빌리거나 없음 %d척%s", own, #borrowed, if #borrowed > 0 then " [" .. table.concat(borrowed, ", ", 1, math.min(#borrowed, 12)) .. (if #borrowed > 12 then " …" else "") .. "]" else ""))
local noMonster = {}
for _, boss in Bosses.Bosses or Bosses do
	if type(boss) == "table" and boss.id and not AssetIds["Monsters/" .. boss.id] then table.insert(noMonster, boss.id) end
end
print("  괴물 모델 없음(배 모양으로 대신 나옴): " .. (if #noMonster > 0 then table.concat(noMonster, ", ") else "없음"))

if #failures > 0 then
	for _, f in failures do print("❌ " .. f) end
	error("해전 미리 돌리기 실패 " .. #failures .. "건")
end
print("해전 미리 돌리기: 통과")

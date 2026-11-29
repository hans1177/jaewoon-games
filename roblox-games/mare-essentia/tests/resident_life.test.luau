-- [주민 개인 생활] 이름·성격·요일별 일정·욕구·욕구 행동 (2026-11-29 오너: "주민들 심즈수준으로 모션 일거리 개인일정 디테일 강화")
local L = require("./Shared/ResidentLife")
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else failed += 1; print("FAIL: " .. name .. (detail and (" -> " .. tostring(detail)) or "")) end
end
local times = { wake = 5.0, market = 10.0, leave = 16.0, home = 21.0 }
local kinds = { workKinds = { "fish" }, tradeKinds = { "offer" }, leisureKinds = { "drink" } }

-- 같은 씨앗 = 같은 사람, 다른 씨앗 = 다양한 사람
do
	local a, b = L.profile(42, "fisher", "korea", true), L.profile(42, "fisher", "korea", true)
	check("같은 씨앗은 같은 이름·성격", a.name == b.name and a.traitText == b.traitText)
	check("성격 두 개는 서로 다르다", a.trait ~= a.trait2)
	local names, traits = {}, {}
	for s = 1, 60 do
		local p = L.profile(s * 37, "merchant", "britain", s % 2 == 0)
		names[p.name] = true; traits[p.trait] = true
	end
	local nn, nt = 0, 0
	for _ in names do nn += 1 end
	for _ in traits do nt += 1 end
	check("이름 8가지 이상", nn >= 8, nn)
	check("성격 6가지 이상", nt >= 6, nt)
	check("문화권 없으면 기본 이름표", L.profile(3, "farmer", "nowhere", false).name ~= nil)
end

-- 하루 일정: 24시간 빈틈 없이, 식사 3번, 장소 이동은 검사된 길만
do
	local okPair = { home_work = true, work_home = true, work_market = true, market_work = true,
		market_evening = true, evening_market = true, evening_home = true, home_evening = true }
	for _, job in { "fisher", "guard", "clergy", "merchant" } do
		for wd = 0, 6 do
			local p = L.profile(wd * 13 + #job, job, "france", false)
			local rows = L.schedule(p, times, wd)
			local gaps, meals, badPath = 0, {}, nil
			for h = 0, 23.9, 0.1 do
				local r = L.at(rows, h)
				if not (h >= r.t0 and h < r.t1) then gaps += 1 end
			end
			for _, r in rows do
				if r.routine == "breakfast" or r.routine == "lunch" or r.routine == "dinner" then meals[r.routine] = true end
				if r.from and r.from ~= r.stop and not okPair[r.from .. "_" .. r.stop] then badPath = r.from .. ">" .. r.stop end
			end
			check(job .. " 요일" .. wd .. ": 24시간 빈틈 없음", gaps == 0, gaps)
			check(job .. " 요일" .. wd .. ": 아침·점심·저녁", meals.breakfast and meals.lunch and meals.dinner)
			check(job .. " 요일" .. wd .. ": 검사된 길만 걷는다", badPath == nil, badPath)
		end
	end
end

-- 요일: 쉬는 날은 일하지 않고, 장날은 장사가 길다, 신앙심이면 예배
do
	local p = L.profile(5, "craftsman", "italy", false)
	local function has(rows, routine)
		for _, r in rows do
			if r.routine == routine then return true end
		end
		return false
	end
	local function span(rows, routine)
		local t = 0
		for _, r in rows do
			if r.routine == routine then t += r.t1 - r.t0 end
		end
		return t
	end
	local rest = L.schedule(p, times, L.REST_DAY)
	check("쉬는 날: 일 없음", not has(rest, "work") and not has(rest, "trade"))
	check("쉬는 날: 집안일·장 구경", has(rest, "chores") and has(rest, "stroll"))
	local priest = L.profile(5, "clergy", "italy", false)
	check("성직자는 쉬는 날 예배", has(L.schedule(priest, times, L.REST_DAY), "worship"))
	local normal, market = L.schedule(p, times, 0), L.schedule(p, times, L.MARKET_DAY)
	check("장날은 장사가 더 길다", span(market, "market_day") > span(normal, "trade"), span(market, "market_day") .. " vs " .. span(normal, "trade"))
	local guard = L.schedule(L.profile(9, "guard", "britain", false), times, 0)
	check("경비병 평일 밤 야간 근무", L.at(guard, 1.0).routine == "night_watch" and L.at(guard, 23.5).routine == "night_watch")
end

-- 성격이 일정을 바꾼다
do
	local early, owl
	for s = 1, 200 do
		local p = L.profile(s, "merchant", "britain", false)
		if p.trait == "early" and not early then early = p end
		if p.trait == "owl" and not owl then owl = p end
	end
	local function wakeOf(p)
		for _, r in L.schedule(p, times, 0) do
			if r.routine == "breakfast" then return r.t0 end
		end
		return 0
	end
	check("아침형이 올빼미보다 일찍 일어난다", early and owl and wakeOf(early) < wakeOf(owl))
end

-- 욕구: 식사·잠으로 채워지고 시간이 지나면 준다 → 욕구 행동
do
	local p = L.profile(11, "fisher", "korea", false)
	local rows = L.schedule(p, times, 0)
	local morning = L.needs(p, rows, 5.7)
	local beforeLunch = L.needs(p, rows, 11.9)
	check("아침 먹은 뒤 배부름", morning.hunger > 90, morning.hunger)
	check("점심 전엔 배고파진다", beforeLunch.hunger < morning.hunger, beforeLunch.hunger)
	check("밤이 되면 지친다", L.needs(p, rows, 20.8).energy < morning.energy)
	check("자는 동안 배고픔 그대로", L.needs(p, rows, 3).hunger >= 99)
	local starving = { hunger = 10, energy = 90, social = 90, fun = 90 }
	local found = false
	for slot = 0, 9 do if L.urge(starving, "work", slot) == "taste" then found = true end end
	check("배고프면 일하다 한 입", found)
	check("쉬는 중엔 욕구 행동 없음", L.urge(starving, "leisure", 0) == nil)
	check("일정별 동작 목록", L.kindsFor("lunch", kinds)[1] == "taste" and L.kindsFor("work", kinds)[1] == "fish")
	check("말풍선 설명", string.find(L.describe(p, "work", "fish", starving), "배고파요", 1, true) ~= nil)
	check("피곤하면 천천히 걷는다", L.walkPace({ hunger = 80, energy = 10, social = 80, fun = 80 }, p) < L.walkPace({ hunger = 80, energy = 90, social = 80, fun = 80 }, p))
end

print(string.format("주민 생활 테스트: 통과 %d, 실패 %d", passed, failed))
if failed > 0 then error("주민 생활 테스트 실패") end

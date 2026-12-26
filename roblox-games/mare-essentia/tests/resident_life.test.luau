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


-- 세부 일과(방대한 스케줄): 25칸 이상, 빈틈 없음, 장소는 큰 일정 그대로, 문화 습관·사건
do
	local okPair = { home_work = true, work_home = true, work_market = true, market_work = true,
		market_evening = true, evening_market = true, evening_home = true, home_evening = true }
	local seen = {}
	for s = 1, 40 do
		local job = ({ "fisher", "merchant", "guard", "clergy", "farmer", "official", "sailor", "laborer", "craftsman" })[s % 9 + 1]
		local culture = ({ "korea", "iberia", "ottoman", "britain", "japan", "north" })[s % 6 + 1]
		local p = L.profile(s * 17, job, culture, s % 2 == 0)
		for day = 0, 13 do
			local rows, ev = L.agenda(p, times, day % 7, day)
			local gaps, badPath, labels = 0, nil, 0
			for h = 0, 23.9, 0.1 do
				local r = L.at(rows, h)
				if not (h >= r.t0 and h < r.t1) then gaps += 1 end
			end
			for _, r in rows do
				if r.label then labels += 1; seen[r.label] = true end
				if r.from and r.from ~= r.stop and not okPair[r.from .. "_" .. r.stop] then badPath = r.from .. ">" .. r.stop end
			end
			if gaps > 0 or badPath or (ev ~= "sick" and #rows < 22) then
				check(string.format("세부 일과 %s/%s/%d", job, culture, day), false, string.format("gaps=%d path=%s rows=%d", gaps, tostring(badPath), #rows))
			end
		end
	end
	local n = 0
	for _ in seen do n += 1 end
	check("세부 활동 이름 60가지 이상", n >= 60, n)
	local function has(rows, label)
		for _, r in rows do
			if r.label == label then return true end
		end
		return false
	end
	check("이베리아는 시에스타", has(L.agenda(L.profile(5, "merchant", "iberia", false), times, 0, 0), "시에스타(낮잠)"))
	check("오스만은 기도 시간", has(L.agenda(L.profile(5, "merchant", "ottoman", false), times, 0, 0), "기도 시간"))
	check("영국은 티타임", has(L.agenda(L.profile(5, "merchant", "britain", false), times, 0, 0), "티타임"))
	check("조선은 새참", has(L.agenda(L.profile(5, "farmer", "korea", false), times, 0, 0), "새참"))
	local p = L.profile(77, "farmer", "north", true)
	local cnt = { birthday = 0, sick = 0, payday = 0 }
	for d = 0, 200 do
		local rows, ev = L.agenda(p, times, d % 7, d)
		if ev then cnt[ev] += 1 end
		if ev == "sick" then
			local away = false
			for _, r in rows do
				if r.stop ~= "home" then away = true end
			end
			if away then check("몸살 난 날은 집에만", false, d) end
		end
		if ev == "birthday" then check("생일엔 잔치", has(rows, "생일 잔치"), d) end
	end
	check("생일은 가끔(200일에 2~8번)", cnt.birthday >= 2 and cnt.birthday <= 8, cnt.birthday)
	check("몸살은 드물게", cnt.sick >= 1 and cnt.sick <= 20, cnt.sick)
	check("품삯 날은 매주", cnt.payday >= 20, cnt.payday)
	check("일과표 글", string.find(L.agendaText(L.agenda(p, times, 0, 0)), "05:", 1, true) ~= nil)
	check("다음 일정", L.nextOf(L.agenda(p, times, 0, 0), 9) ~= nil)
	check("세부 칸 동작은 그대로 쓰인다", L.kindsFor("work", kinds, { kinds = { "net" } })[1] == "net")
end


-- 세부 직업: 마을 발전도에 따라 늘어난다
do
	local prev = 0
	for lvl = 1, 5 do
		local n = L.subjobCount(lvl)
		check("단계 " .. lvl .. " 세부 직업이 늘어난다", n > prev, n)
		prev = n
	end
	check("1단계 10가지 이상", L.subjobCount(1) >= 10, L.subjobCount(1))
	check("5단계 50가지 이상", L.subjobCount(5) >= 50, L.subjobCount(5))
	local lowSeen, highSeen = {}, {}
	for s = 1, 300 do
		local job = ({ "merchant", "craftsman", "farmer", "fisher", "sailor", "laborer", "guard", "official", "clergy" })[s % 9 + 1]
		local low = L.profile(s * 7, job, "north", false, 1)
		local high = L.profile(s * 7, job, "north", false, 5)
		if low.sub then lowSeen[low.sub.id] = true; check("1단계엔 1단계 직업만", low.sub.lvl <= 1, low.sub.id) end
		if high.sub then highSeen[high.sub.id] = true end
	end
	local nl, nh = 0, 0
	for _ in lowSeen do nl += 1 end
	for _ in highSeen do nh += 1 end
	check("대도시 주민 직업이 촌락보다 다양", nh > nl * 2, nl .. " vs " .. nh)
	local baker
	for s = 1, 400 do
		local p = L.profile(s, "merchant", "france", false, 3)
		if p.sub and p.sub.id == "baker" then baker = p; break end
	end
	check("빵 굽는 사람은 반죽부터", baker ~= nil and string.find(L.agendaText(L.agenda(baker, times, 0, 0)), "반죽하기", 1, true) ~= nil)
	check("세부 직업 목표", baker ~= nil and string.find(baker.goal, "마치기", 1, true) ~= nil)
end


-- 주민 말풍선 대화
do
	local p = L.profile(21, "merchant", "britain", false, 3)
	local said, kinds = {}, 0
	for slot = 0, 60 do
		for _, k in { "gossip", "talk", "bargain", "cheer", "wave", "listen" } do
			local t = L.speechLine(p, "trade", k, nil, slot)
			if t then said[t] = true end
		end
	end
	for _ in said do kinds += 1 end
	check("말풍선 대화 25가지 이상", kinds >= 25, kinds)
	check("일 동작엔 말풍선 없음", L.speechLine(p, "work", "hammer", nil, 1) == nil)
	local bday = false
	for slot = 0, 30 do
		if L.speechLine(p, "leisure", "cheer", "birthday", slot) == "생일 축하해요!" then bday = true end
	end
	check("생일엔 축하 말", bday)
end

-- 자율 욕구 회복: 기존 장소 안에서 실제 욕구 회복과 모션 연결을 검사한다.
do
	local count = 0
	for lvl = 1, 5 do
		for s = 1, 20 do
			local p = L.profile(s * 37 + 11, "merchant", "north", false, lvl)
			p.hungerRate = 3
			local rows = L.agenda(p, times, 0, 0)
			local recovered = 0
			for _, r in rows do
				if r.routine == "recovery" then
					recovered += 1
					count += 1
					check("회복은 기존 작업 장소에서만", (r.stop == "work" or r.stop == "market") and not r.from)
					local key = string.sub(r.tag, 6)
					local before = L.needs(p, rows, r.t0 - 0.0001)[key]
					local after = L.needs(p, rows, r.t1 - 0.0001)[key]
					check("욕구 회복량 반영", after > before, key)
					check("회복 모션 연결", #L.kindsFor(r.routine, kinds, r) > 0)
				end
			end
			check("자율 휴식 하루 3회 이하", recovered <= 3, recovered)
		end
	end
	check("발전 단계 전반에서 자율 회복 발생", count >= 5, count)
end

-- 실제 실행 행동: 같은 일과 칸에서도 순서·거리·상호작용 종류가 달라진다.
do
	local row = { routine = "work" }
	local a, x = L.activityAt(row, { "carry" }, 0.05, true)
	check("운반 시작: 들어 올리기", a == "lift" and x == 0)
	a, x = L.activityAt(row, { "carry" }, 0.26, true)
	check("운반 중 실제 이동", a == "carry" and x > 0 and x < 1)
	a, x = L.activityAt(row, { "carry" }, 0.5, true)
	check("목적지에서 짐 내려놓기", a == "stack" and x == 1)
	a, x = L.activityAt(row, { "carry" }, 0.8, true)
	check("빈손으로 돌아오기", a == "walk" and x > 0 and x < 1)
	a, x = L.activityAt(row, { "carry" }, 1, true)
	check("완료 후 출발점 복귀", x == 0)
	a, x = L.activityAt(row, { "carry" }, 0.5, false)
	check("검증된 발판 없으면 이동 금지", a == "carry" and x == 0)
	a, x = L.activityAt({ routine = "stroll" }, { "look" }, 0.5, true, "storm")
	check("폭풍 중 여가 이동 생략", x == 0)
	a, x = L.activityAt({ routine = "stroll" }, { "look" }, 0.5, true, "clear")
	check("산책은 실제 발판까지 이동", x == 1)
	local _, _, intent = L.activityAt(row, { "hammer" }, 0.5, true)
	check("작업 모션은 대화로 덮지 않는다", intent == nil)
	_, _, intent = L.activityAt(row, { "offer" }, 0.5, false)
	check("거래 동작끼리 연결", intent == "trade")
	_, _, intent = L.activityAt({ routine = "leisure" }, { "talk" }, 0.5, false)
	check("대화와 거래를 구분", intent == "chat")
	check("세부 활동은 시작부터 순차 진행", L.activityAt(row, { "sweep", "pack", "ledger" }, 0.02, false) == "sweep"
		and L.activityAt(row, { "sweep", "pack", "ledger" }, 0.98, false) == "ledger")
end

-- 실제 이웃 방문의 왕복과 관계 기억의 한도·중복 억제.
do
	local row = { routine = "rest" }
	local a, x = L.activityAt(row, { "look" }, 0.15, true, "clear", true)
	check("이웃 방문 이동", a == "walk" and x > 0 and x < 1)
	a, x = L.activityAt(row, { "look" }, 0.4, true, "clear", true)
	check("이웃집 앞 실제 인사", a == "wave" and x == 1)
	a, x = L.activityAt(row, { "look" }, 1, true, "clear", true)
	check("방문 후 집 복귀", x == 0)
	a, x = L.activityAt(row, { "look" }, 0.4, false, "clear", true)
	check("검증된 경로 없으면 방문 금지", x == 0 and a == "look")
	local memory = {}
	local score, changed = L.rememberMeeting(memory, 1, 10)
	check("첫 만남 기록", score == 1 and changed)
	score, changed = L.rememberMeeting(memory, 1, 11)
	check("연속 중복 만남 억제", score == 1 and not changed)
	score, changed = L.rememberMeeting(memory, 1, 40)
	check("재회 친밀도 증가", score == 2 and changed)
	for n = 2, 9 do L.rememberMeeting(memory, n, 40 + n) end
	local count = 0
	for _ in memory do count += 1 end
	check("주민별 기억 6명 제한", count == 6 and memory[1] == nil)
	for n = 1, 12 do L.rememberMeeting(memory, 9, 100 + n * 30) end
	check("친밀도 상한", memory[9].score == 8)
end

-- 직업별 실제 등록 건축 용도 매칭. 외형이 유사해도 다른 용도의 건물로 위장하지 않는다.
do
	check("제빵사는 빵집", L.workplaceRequirement({ sub = { id = "baker" } }) == L.workplaceRole("Town/london_bld_bakery"))
	check("대장장이는 대장간", L.workplaceRequirement({ sub = { id = "smith" } }) == L.workplaceRole("Town/london_bld_smithy"))
	check("농부는 실제 작물", L.workplaceRequirement({ sub = { id = "farmer" } }) == L.workplaceRole("Terrain/veg_rice_mature"))
	check("물장수는 우물", L.workplaceRequirement({ sub = { id = "water" } }) == L.workplaceRole("Town/wafrica_bld_well"))
	check("일반 주택은 전문 시설 아님", L.workplaceRole("Town/london_house_1") == nil)
	check("거래소를 은행으로 위장하지 않음", L.workplaceRole("Town/london_bld_exchange") == nil)
	check("장식용 모루는 일터 아님", L.workplaceRole("Town/workbench-anvil", "Decoration") == nil)
	check("실제 공방 모루만 허용", L.workplaceRole("Town/workbench-anvil", "FacilityEquipment_workshop") == "smithy")
end


-- An actual Studio observer's evidence/coverage decisions stay strict even in terminal CI.
do
	local D=require("./Shared/StudioPortDiagnostic")
	local function capture(options)
		local o=options or {}
		local report=("PORT_INVENTORY studio_passive OBSERVED residents=%d outfit=%d/4 lodHidden=%d missing=%d unlisted=0 hair=1 boots=1 exterior=3/3 originals=3 review=0 buildings=%d empty=%d\njson")
			:format(o.residents or 1,o.visible or 4,o.lod or 0,o.missing or 0,o.models or 3,o.empty or 0)
		local record={
			loaderSettled=o.settled~=false,
			mountedObservation={visible=o.meshes or 4,residents=o.meshActors or 1,expectedVisibleResidents=1,garmentResidents=o.garments or 1},
			outfitMissing=o.failed and {["fit_failed:missing weld"]=1} or {},
			facilities={{"trade",o.trade or "original"},{"board","existing_fallback"},{"codex","original"},{"yard","missing_entry"}},
			namedFeatures={roof=1,window=1,door=o.doors or 1},
		}
		return D.inventory(report,function() return record end,{expected=o.expected or {}})
	end
	local clothes,buildings=capture()
	check("스튜디오: 실물 장착과 구조 입구만 증거가 있을 때 통과",clothes.status=="PASS" and buildings.status=="PASS")
	clothes,buildings=capture({residents=0,models=0})
	check("스튜디오: 주민·건축 표본 없음은 미실행",clothes.status=="NOT_RUN" and buildings.status=="NOT_RUN")
	clothes,buildings=capture({settled=false,missing=1,trade="registered_pending"})
	check("스튜디오: 로딩 중 복장과 원본 대기 모두 보류",clothes.status=="PENDING" and buildings.status=="PENDING")
	clothes,buildings=capture({meshActors=0,empty=1})
	check("스튜디오: 실제 복장 메시 부재와 빈 건물은 실패",clothes.status=="FAIL" and buildings.status=="FAIL")
	clothes,buildings=capture({garments=0})
	check("스튜디오: 머리·신발·장신구만 있으면 실제 복장으로 통과하지 않음",clothes.status=="PENDING")
	clothes,buildings=capture({failed=true,trade="registered_not_replicated"})
	check("스튜디오: 착용 오류 및 최종 원본 미복제는 실패",clothes.status=="FAIL" and buildings.status=="FAIL")
	clothes,buildings=capture({lod=1,doors=0})
	check("스튜디오: 거리 생략 또는 불투명 합성 외관은 통과하지 않음",clothes.status=="PENDING" and buildings.status=="PENDING")
	clothes,buildings=capture({expected={yard=true}})
	check("스튜디오: 실제 대상 시설 입구 실패, 비대상 시설은 기본 검사 간섭 없음",buildings.status=="FAIL")
	check("스튜디오: 샘플/상대 움직임 없는 활동 플래그는 통과하지 않음",D.motion("PORT_MOTION test NOT_EXERCISED sampledPairs=4 gait=0 job=0").status=="NOT_RUN")
	check("스튜디오: 실제 인물 교체 혹은 부분 모션 표본",D.motion("PORT_MOTION test NEEDS_REVIEW sampledPairs=9 gait=1 replaced=1").status=="PENDING"
		and D.motion("PORT_MOTION test NEEDS_REVIEW sampledPairs=9 job=1 gait=0").status=="PENDING")
	check("스튜디오: 반복 부착물 이탈 또는 보행 무릎 샘플 정지",D.motion("PORT_MOTION test NEEDS_REVIEW sampledPairs=9 gait=1 drift=2 stalled=1").status=="FAIL")
	check("스튜디오: 표본 통과는 촬영 구간에만 적용",D.motion("PORT_MOTION test OBSERVED sampledPairs=12 gait=1 replaced=0 notExercised=0").status=="PASS")
end

print(string.format("주민 생활 테스트: 통과 %d, 실패 %d", passed, failed))
if failed > 0 then error("주민 생활 테스트 실패") end

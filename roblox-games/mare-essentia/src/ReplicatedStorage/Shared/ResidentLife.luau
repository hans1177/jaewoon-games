--!nonstrict
-- ResidentLife.luau · 항구 주민의 '개인 생활' (2026-11-29 오너: "주민들 심즈수준으로 모션 일거리 개인일정 디테일 강화")
-- 화면 연출 전용. 경제·재고·저장·판정과 무관하다. 같은 씨앗이면 늘 같은 사람(이름·성격·일정)이 나온다.
-- 장소는 PortScene 이 장애물 검사를 끝낸 4곳(집·일터·시장·저녁 장소)만 쓴다 → 새 길로 건물을 뚫지 않는다.

local L = {}

-- 1) 이름(문화권별) · 성격
local NAMES = {
	north = { m = { "얀", "피터", "헨드릭", "빌럼", "코르넬리스", "디르크" }, f = { "안나", "마리커", "헬레나", "얀네", "소피아", "리스벳" } },
	britain = { m = { "존", "토머스", "윌리엄", "에드워드", "로버트", "헨리" }, f = { "메리", "엘리자베스", "앤", "마사", "제인", "세라" } },
	france = { m = { "장", "피에르", "루이", "앙투안", "자크", "미셸" }, f = { "마리", "잔", "카트린", "마르그리트", "앙리에트", "루이즈" } },
	iberia = { m = { "주앙", "페드루", "디에고", "마누엘", "안토니오", "후안" }, f = { "마리아", "이네스", "카탈리나", "베아트리스", "루시아", "아나" } },
	italy = { m = { "마르코", "조반니", "루카", "안드레아", "피에트로", "니콜로" }, f = { "줄리아", "엘레나", "키아라", "로사", "프란체스카", "비앙카" } },
	med = { m = { "니코스", "마르코", "야니스", "파울로", "스테파노", "디미트리" }, f = { "엘레니", "마리아", "소피아", "안나", "카테리나", "이리니" } },
	hanse = { m = { "한스", "클라우스", "프리츠", "게르하르트", "카를", "요한" }, f = { "그레테", "안나", "마르타", "엘제", "카타리나", "힐데" } },
	nordic = { m = { "에리크", "올라프", "닐스", "스벤", "라르스", "비에른" }, f = { "잉리드", "아스트리드", "카린", "시그리드", "브리트", "엘사" } },
	ottoman = { m = { "메흐메트", "알리", "하산", "무스타파", "이브라힘", "오스만" }, f = { "아이셰", "파트마", "에민", "제이넵", "하티제", "레일라" } },
	desert = { m = { "카심", "유수프", "오마르", "살림", "하미드", "자이드" }, f = { "파티마", "아미나", "라일라", "마르얌", "누르", "살마" } },
	swahili = { m = { "주마", "바라카", "하미시", "줄루", "오마리", "키툰지" }, f = { "아미나", "자왐", "하디자", "니아", "이마니", "자라" } },
	wafrica = { m = { "쿠아메", "코피", "아마두", "세이두", "이브라", "콰쿠" }, f = { "아마", "아비", "파투", "아이샤", "에피아", "아쿠아" } },
	malabar = { m = { "쿠티", "라만", "고빈단", "크리슈난", "바수", "메논" }, f = { "락슈미", "데비", "미나크시", "사라다", "칼랴니", "파르바티" } },
	seasia = { m = { "아궁", "부디", "와얀", "마데", "하리", "수카르노" }, f = { "데위", "니 루", "사리", "푸트리", "인단", "라트나" } },
	china = { m = { "린", "웨이", "밍", "하오", "젠", "충" }, f = { "메이", "란", "샤오", "링", "후이", "윈" } },
	japan = { m = { "겐지", "다로", "지로", "하치", "곤베", "사부로" }, f = { "오하나", "오유키", "오츠루", "오소노", "오키쿠", "오린" } },
	korea = { m = { "돌쇠", "삼돌", "만복", "칠성", "덕배", "개똥" }, f = { "순이", "복순", "옥분", "점례", "말순", "덕이" } },
	colonial = { m = { "조나단", "새뮤얼", "아이작", "벤저민", "너새니얼", "카일럽" }, f = { "애비게일", "해나", "레베카", "메리", "프루던스", "머시" } },
	creole = { m = { "주앙", "벤투", "라파엘", "세바스티앙", "치코", "마누" }, f = { "마리아", "베네디타", "로사", "이자벨", "콘세이상", "루시" } },
	pacific = { m = { "카이", "마누", "타네", "케오니", "모아나", "누이" }, f = { "레이", "말리아", "히나", "나니", "아로하", "카이아" } },
	tropic = { m = { "마테오", "호세", "미겔", "라몬", "토마스", "펠리페" }, f = { "로사", "카르멘", "마르타", "루스", "돌로레스", "페피타" } },
	stone = { m = { "야코프", "마테우스", "파벨", "토마시", "보이치에흐", "얀" }, f = { "아그네스", "마그다", "하나", "보제나", "엘리슈카", "야나" } },
}
L.NAMES = NAMES

-- 성격(심즈의 특성처럼): 일정 시차·식사·수다·피로에 영향을 준다
L.TRAITS = {
	{ id = "early", name = "아침형", wake = -0.7, home = -0.6, lunch = 0, social = 1.0, energy = 1.0, hunger = 1.0 },
	{ id = "owl", name = "올빼미", wake = 0.8, home = 0.9, lunch = 0.1, social = 1.1, energy = 0.9, hunger = 1.0 },
	{ id = "chatty", name = "수다쟁이", wake = 0, home = 0.3, lunch = 0.15, social = 1.8, energy = 1.0, hunger = 1.0 },
	{ id = "shy", name = "수줍음", wake = 0, home = -0.3, lunch = -0.1, social = 0.5, energy = 1.0, hunger = 1.0 },
	{ id = "foodie", name = "먹보", wake = 0.1, home = 0, lunch = 0.4, social = 1.1, energy = 1.0, hunger = 1.6 },
	{ id = "worker", name = "일벌레", wake = -0.4, home = 0.2, lunch = -0.25, social = 0.8, energy = 0.85, hunger = 0.9 },
	{ id = "lazy", name = "게으름뱅이", wake = 0.6, home = -0.2, lunch = 0.3, social = 1.0, energy = 1.5, hunger = 1.1 },
	{ id = "devout", name = "신앙심 깊음", wake = -0.3, home = -0.4, lunch = 0, social = 0.9, energy = 1.0, hunger = 0.9 },
}
L.TraitById = {}
for _, t in L.TRAITS do L.TraitById[t.id] = t end

-- 직업별 '오늘의 목표'(심즈의 소원처럼 하루 동안 채워진다)
L.GOALS = {
	merchant = { "후추 다섯 자루 팔기", "단골 손님 세 명 만들기", "장부 맞추기" },
	sailor = { "돛줄 새로 감기", "다음 출항 선원 모으기", "갑판 닦기 끝내기" },
	guard = { "성문 순찰 네 바퀴", "소매치기 잡기", "야간조와 교대하기" },
	craftsman = { "의자 다리 네 개 깎기", "주문받은 궤짝 완성", "새 도제 가르치기" },
	farmer = { "밭 두 고랑 매기", "수확물 장에 내기", "씨앗 골라 두기" },
	fisher = { "그물 손질 끝내기", "생선 스무 마리 팔기", "새벽 물때 맞추기" },
	official = { "통행증 서른 장 도장", "세금 장부 정리", "항만 보고서 쓰기" },
	laborer = { "짐 마흔 상자 나르기", "창고 비우기", "품삯 받기" },
	clergy = { "아침 미사 드리기", "아픈 이웃 방문", "종 세 번 치기" },
}

-- 2) 활동 이름(말풍선용)
L.ACT = {
	pack = "짐 꾸리는 중", count = "돈 세는 중", ledger = "장부 쓰는 중", weigh = "무게 다는 중",
	offer = "물건 권하는 중", receive = "물건 받는 중", bargain = "흥정하는 중", stall = "가판 지키는 중",
	knot = "매듭 묶는 중", chart = "해도 보는 중", check_compass = "나침반 보는 중", haul_rope = "밧줄 당기는 중",
	unload = "짐 내리는 중", inspect = "살펴보는 중", patrol = "순찰 중", scan = "주변 살피는 중",
	salute = "경례 중", watch = "망보는 중", guide = "길 안내 중", look = "둘러보는 중",
	saw = "톱질 중", carve = "깎는 중", plane_wood = "대패질 중", hoe = "밭 매는 중", harvest = "수확 중",
	sow = "씨 뿌리는 중", water = "물 주는 중", sort_crop = "작물 고르는 중", fish = "낚시 중", net = "그물 던지는 중",
	reel = "줄 감는 중", mend_net = "그물 깁는 중", seal = "도장 찍는 중", write = "글 쓰는 중", read = "읽는 중",
	point = "가리키는 중", carry = "나르는 중", lift = "들어 올리는 중", stack = "쌓는 중", sweep = "비질 중",
	pray = "기도 중", bless = "축복 중", bell = "종 치는 중", gossip = "수다 떠는 중", drink = "마시는 중",
	listen = "듣는 중", stretch = "기지개 켜는 중", cheer = "환호 중", talk = "이야기 중", warm = "몸 녹이는 중",
	lean = "기대 쉬는 중", yawn = "하품 중", taste = "먹는 중", wave = "손 흔드는 중", nod = "끄덕이는 중",
	clap = "박수 중", sit = "앉아 쉬는 중", knit = "뜨개질 중", sew = "바느질 중", scrub = "닦는 중",
	wipe_brow = "땀 닦는 중", dance = "춤추는 중", serve = "나눠 주는 중", feed = "먹이 주는 중",
	scan_horizon = "수평선 보는 중", kneel = "무릎 꿇은 중", stir = "젓는 중", knead = "반죽 중",
	walk = "걷는 중",
}
L.ROUTINE = {
	rest = "집에서 쉬는 중", sleep = "자는 중", breakfast = "아침 먹는 중", commute = "이동 중", work = "일하는 중",
	trade = "장사하는 중", lunch = "점심 먹는 중", dinner = "저녁 먹는 중", ["break"] = "잠깐 쉬는 중", leisure = "저녁 여가", night_watch = "야간 근무",
	chores = "집안일 하는 중", stroll = "장 구경하는 중", worship = "예배 가는 중", market_day = "장날 장사",
}

-- 3) 휴일·장날 (항구 하루 = 실제 10분)
-- weekday 0~6. 6 = 쉬는 날(일하지 않고 집안일·장 구경·예배), 2 = 장날(장사가 길어진다)
L.REST_DAY, L.MARKET_DAY = 6, 2

local function pickFrom(list: { string }, n: number): string
	return list[(n % #list) + 1]
end

-- 씨앗(정수)으로 한 사람의 고정 프로필을 만든다
function L.profile(seed: number, job: string, cultureKey: string?, female: boolean?, lvl: number?, chosenSubjob: any?, resolvedSubjob: boolean?)
	local s = math.abs(math.floor(seed))
	local names = NAMES[cultureKey or "north"] or NAMES.north
	local pool = if female then names.f else names.m
	local trait = L.TRAITS[(s % #L.TRAITS) + 1]
	-- 성격 하나 더(두 번째 특성): 겹치지 않게
	local second = L.TRAITS[((s // 7) % #L.TRAITS) + 1]
	if second == trait then second = L.TRAITS[((s // 7 + 3) % #L.TRAITS) + 1] end
	local goals = L.GOALS[job] or L.GOALS.laborer
	local t = {
		name = pickFrom(pool, s // 3),
		job = job,
		trait = trait.id, trait2 = second.id,
		traitText = trait.name .. " · " .. second.name,
		goal = pickFrom(goals, s // 11),
		-- 세부 직업은 아래 sub (이름은 subName)
		wakeShift = trait.wake + second.wake * 0.5,
		homeShift = trait.home + second.home * 0.5,
		lunchExtra = trait.lunch + second.lunch * 0.5,
		social = trait.social * (0.7 + second.social * 0.3),
		energyRate = trait.energy * (0.7 + second.energy * 0.3),
		hungerRate = trait.hunger * (0.7 + second.hunger * 0.3),
		devout = trait.id == "devout" or second.id == "devout" or job == "clergy",
		culture = cultureKey or "north",
		family = L.FAMILY and L.FAMILY[(s // 17) % 5 + 1] or "혼자 삶",
		lvl = lvl or 1,
		sub = if resolvedSubjob == true then chosenSubjob else chosenSubjob or (L.subjob and L.subjob(job, lvl or 1, s) or nil),
		seed = s,
	}
	-- 세부 직업이 있으면 이름과 오늘 목표를 그 일에 맞춘다
	if t.sub then
		t.subName = t.sub.name
		local last = t.sub.phases[#t.sub.phases]
		t.goal = string.format("%s 마치기", last[1])
	end
	return t
end

-- 하루 일정 표: 시각 → 어디서(stop) 무엇을(routine). stop = "home"|"work"|"market"|"evening"
-- times = { wake, market, leave, home } (PortScene 직업 시간표 + 개인 시차)
function L.schedule(p, times, weekday: number)
	local wake = math.clamp(times.wake + (p.wakeShift or 0), 3.8, 9.5)
	if p.job == "guard" and weekday ~= L.REST_DAY then
		wake = math.max(wake, 4.8 + 0.8 + 0.6) -- 야간 근무 뒤 집에 와서 잠깐 자고 일어난다
	end
	local marketAt = math.max(wake + 1.6, times.market)
	local leave = math.max(marketAt + 2.5, times.leave)
	local homeAt = math.clamp(times.home + (p.homeShift or 0), leave + 1.2, 23.4)
	local lunchAt = math.clamp(12.1 + ((p.seed or 0) % 9) * 0.1, marketAt + 0.3, leave - 1.2)
	local lunchSpan = math.clamp(0.55 + (p.lunchExtra or 0), 0.3, 1.2)
	local c = 0.8 -- 이동 시간
	local rows = {}
	local cursor = 0
	-- 칸은 항상 앞 칸 끝에서 이어 붙이고 24시를 넘지 않는다(늦은 귀가·야간 근무에서 겹치던 문제 · 주민 시뮬레이션이 찾음)
	local function row(t0, t1, stop, routine, from)
		t0, t1 = math.max(t0, cursor), math.min(t1, 24)
		if t1 > t0 + 0.001 then
			table.insert(rows, { t0 = t0, t1 = t1, stop = stop, routine = routine, from = from })
			cursor = t1
		end
	end
	if p.job == "guard" and weekday ~= L.REST_DAY then
		row(0, 4.8, "work", "night_watch")
		row(4.8, 4.8 + c, "home", "commute", "work")
		row(4.8 + c, wake, "home", "sleep")
	else
		row(0, wake, "home", "sleep")
	end
	local breakfastEnd = wake + 0.75 -- 세수·옷 입기·아침 식사
	row(wake, breakfastEnd, "home", "breakfast")
	if weekday == L.REST_DAY then
		-- 쉬는 날: 집안일 → (신앙심) 예배 → 장 구경 → 저녁 여가 → 귀가
		row(breakfastEnd, 9.5, "home", "chores")
		if p.devout then
			row(9.5, 9.5 + c, "work", "commute", "home")
			row(9.5 + c, 11.4, "work", "worship")
			row(11.4, 11.4 + c, "market", "commute", "work")
		else
			-- 장소 사이 길은 검사가 끝난 길(집↔일터↔시장↔저녁)만 쓴다: 집→일터 앞 골목→시장
			row(9.5, 9.5 + c, "work", "commute", "home")
			row(9.5 + c, 10.6, "work", "stroll")
			row(10.6, 11.4, "market", "commute", "work")
			row(11.4, 11.4 + c, "market", "stroll")
		end
		row(11.4 + c, 13.2, "market", "lunch")
		row(13.2, 16.2, "market", "stroll")
		row(16.2, 16.2 + c, "evening", "commute", "market")
		row(16.2 + c, 17.7, "evening", "dinner")
		row(17.7, homeAt, "evening", "leisure")
	else
		local marketDay = weekday == L.MARKET_DAY
		row(breakfastEnd, breakfastEnd + c, "work", "commute", "home")
		row(breakfastEnd + c, marketAt, "work", "work")
		row(marketAt, marketAt + c, "market", "commute", "work")
		row(marketAt + c, lunchAt, "market", if marketDay then "market_day" else "trade")
		row(lunchAt, lunchAt + lunchSpan, "market", "lunch")
		local endTrade = if marketDay then math.min(homeAt - c - 0.8, leave + 1.2) else leave
		row(lunchAt + lunchSpan, endTrade, "market", if marketDay then "market_day" else "trade")
		row(endTrade, endTrade + c, "evening", "commute", "market")
		row(endTrade + c, endTrade + c + 0.7, "evening", "dinner")
		row(endTrade + c + 0.7, homeAt, "evening", "leisure")
	end
	row(homeAt, homeAt + c, "home", "commute", "evening")
	if p.job == "guard" and weekday ~= L.REST_DAY then
		row(homeAt + c, 22.4, "home", "rest")
		row(22.4, 22.4 + c, "work", "commute", "home")
		row(22.4 + c, 24, "work", "night_watch")
	else
		-- 집에 와서 잠들기 전: 취미·아이들 재우기·집안일(세부 일과에서 나뉜다)
		local bed = math.min(23.9, homeAt + c + 0.8)
		row(homeAt + c, bed, "home", "rest")
		row(bed, 24, "home", "sleep")
	end
	if #rows > 0 and rows[#rows].t1 < 24 then rows[#rows].t1 = 24 end
	return rows
end

-- 지금 시각의 일정 칸
function L.at(rows, hour: number)
	for _, r in rows do
		if hour >= r.t0 and hour < r.t1 then
			local progress = (hour - r.t0) / math.max(0.01, r.t1 - r.t0)
			return r, progress
		end
	end
	return rows[#rows], 1
end

-- 4) 욕구(심즈처럼 0~100, 높을수록 채워짐). 일정만으로 계산해 저장이 필요 없다.
function L.needs(p, rows, hour: number)
	local lastMeal, lastSleepEnd, lastSocial, lastFun = -6, 0, -4, -6
	for _, r in rows do
		if r.t0 > hour then break end
		local done = math.min(hour, r.t1)
		-- 자는 동안은 배고픔이 줄지 않는다(일어난 때부터 센다)
		if r.routine == "breakfast" or r.routine == "lunch" or r.routine == "dinner" or r.routine == "sleep" then lastMeal = done end
		if r.routine == "sleep" or r.routine == "rest" or r.routine == "sick" then lastSleepEnd = done end
		if r.routine == "leisure" or r.routine == "lunch" or r.routine == "dinner" or r.routine == "stroll" or r.routine == "worship" then lastSocial = done end
		if r.routine == "leisure" or r.routine == "stroll" or r.routine == "chores" then lastFun = done end
		-- 실제 회복 일과만 반영하며 단순 몸짓은 충족으로 계산하지 않는다.
		if r.tag == "need_hunger" then lastMeal = math.max(lastMeal, done - 1.8)
		elseif r.tag == "need_energy" then lastSleepEnd = math.max(lastSleepEnd, done - 3)
		elseif r.tag == "need_social" then lastSocial = math.max(lastSocial, done - 2)
		elseif r.tag == "need_fun" then lastFun = math.max(lastFun, done - 2) end
	end
	local hungerRate, energyRate = p.hungerRate or 1, p.energyRate or 1
	local social = p.social or 1
	return {
		hunger = math.clamp(100 - (hour - lastMeal) * 13 * hungerRate, 0, 100),
		energy = math.clamp(100 - (hour - lastSleepEnd) * 5.2 * energyRate, 0, 100),
		social = math.clamp(100 - (hour - lastSocial) * 9 * social, 0, 100),
		fun = math.clamp(100 - (hour - lastFun) * 7, 0, 100),
	}
end

-- 5) 일정별 동작 목록(직업 동작은 PortScene 의 workKinds/tradeKinds/leisureKinds 를 그대로 받는다)
local ROUTINE_KINDS = {
	breakfast = { "taste", "drink", "stretch", "yawn" },
	lunch = { "taste", "drink", "talk", "taste", "listen" },
	dinner = { "taste", "drink", "cheer", "talk", "taste", "clap" },
	chores = { "sweep", "water", "scrub", "knit", "sew", "feed" },
	stroll = { "inspect", "look", "gossip", "point", "bargain", "taste" },
	worship = { "pray", "kneel", "listen", "pray" },
	sleep = { "yawn", "lean", "warm" },
	rest = { "lean", "warm", "yawn" },
}
L.ROUTINE_KINDS = ROUTINE_KINDS

function L.kindsFor(routine: string, w, row)
	if row and row.kinds then return row.kinds end -- 세부 일과 칸의 동작
	if ROUTINE_KINDS[routine] then return ROUTINE_KINDS[routine] end
	if routine == "work" then return w.workKinds end
	if routine == "trade" or routine == "market_day" then return w.tradeKinds end
	if routine == "leisure" or routine == "break" then return w.leisureKinds end
	return nil
end

-- [실행 행동] 실제 일정 칸의 진행률로 준비→수행→마무리를 결정한다.
-- localWalk는 검증된 근거리 발판을 왕복하는 비율이다. 새 이동 경로를 여기서 만들지 않는다.
function L.activityAt(row, roster, progress: number, localWalk: boolean, weather: string?, neighborVisit: boolean?)
	local p = math.clamp(progress or 0, 0, 1)
	roster = roster or { "look" }
	local kind = roster[math.min(#roster, math.floor(p * #roster) + 1)] or "look"
	local travel = 0
	if row and not row.from and localWalk then
		local carrying = table.find(roster, "carry") ~= nil
		local patrol = table.find(roster, "patrol") ~= nil
		local stroll = row.routine == "stroll" or (row.routine == "leisure" and table.find(roster, "look") ~= nil)
		if neighborVisit and (row.routine == "rest" or row.routine == "chores") then
			if p < 0.30 then kind, travel = "walk", p / 0.30
			elseif p < 0.62 then kind, travel = if p < 0.42 then "wave" else "talk", 1
			elseif p < 0.94 then kind, travel = "walk", 1 - (p - 0.62) / 0.32
			else kind = "look" end
		elseif carrying then
			if p < 0.13 then kind = "lift"
			elseif p < 0.40 then kind, travel = "carry", (p - 0.13) / 0.27
			elseif p < 0.62 then kind, travel = "stack", 1
			elseif p < 0.92 then kind, travel = "walk", 1 - (p - 0.62) / 0.30
			else kind = "inspect" end
		elseif patrol or (stroll and weather ~= "storm" and weather ~= "rain" and weather ~= "snow") then
			if p < 0.30 then kind, travel = "walk", p / 0.30
			elseif p < 0.65 then kind, travel = if patrol then "scan" else kind, 1
			elseif p < 0.95 then kind, travel = "walk", 1 - (p - 0.65) / 0.30
			else kind = "look" end
		end
	end
	local intent = nil
	if kind == "offer" or kind == "receive" or kind == "bargain" then intent = "trade"
	elseif kind == "talk" or kind == "gossip" or kind == "listen" or kind == "wave" or kind == "nod" then intent = "chat"
	elseif kind == "cheer" or kind == "clap" or kind == "dance" then intent = "celebrate" end
	return kind, travel, intent
end

-- [이웃 관계] 실제 만남만 기억한다. 항구 화면 세션의 주민별 최대 6명, 저장·경제 변경 없음.
function L.rememberMeeting(memory, key, now: number)
	local known = memory[key]
	if known and now - known.last < 30 then return known.score, false end
	if not known then
		local count, oldestKey, oldestAt = 0, nil, math.huge
		for id, value in memory do
			count += 1
			if value.last < oldestAt then oldestKey, oldestAt = id, value.last end
		end
		if count >= 6 and oldestKey ~= nil then memory[oldestKey] = nil end
		known = { score = 0, last = now }
		memory[key] = known
	end
	known.last = now
	known.score = math.min(8, known.score + 1)
	return known.score, true
end

-- 욕구가 바닥이면 하던 일을 잠깐 멈추고 채운다(심즈의 욕구 행동)
function L.urge(needs, routine: string, slot: number): string?
	local busy = routine == "work" or routine == "trade" or routine == "market_day" or routine == "night_watch"
	if not busy then return nil end
	local beat = slot % 5
	if needs.hunger < 25 and beat == 0 then return "taste" end
	if needs.energy < 30 and beat == 1 then return if routine == "night_watch" then "yawn" else "wipe_brow" end
	if needs.energy < 18 and beat == 2 then return "lean" end
	if needs.social < 22 and beat == 3 then return "gossip" end
	if needs.fun < 15 and beat == 4 then return "stretch" end
	return nil
end

-- 걸음 빠르기: 피곤하면 느리고, 늦을 것 같으면 빨리 걷는다
function L.walkPace(needs, p): number
	local tired = if needs.energy < 30 then 0.82 else 1
	local eager = if p.trait == "worker" or p.trait == "early" then 1.08 elseif p.trait == "lazy" then 0.9 else 1
	return tired * eager
end

-- 말풍선 한 줄 설명
function L.describe(p, routine: string, kind: string?, needs, row): string
	local act = if routine == "commute" then "이동 중"
		elseif row and row.label then row.label .. " 중"
		else (kind and L.ACT[kind]) or L.ROUTINE[routine] or "쉬는 중"
	local low = nil
	if needs.hunger < 25 then low = "배고파요" elseif needs.energy < 25 then low = "피곤해요"
	elseif needs.social < 22 then low = "외로워요" elseif needs.fun < 15 then low = "심심해요" end
	return act .. (if low then " · " .. low else "")
end


-- ═══════════════════════════════════════════════════════════════════
-- 6) 세부 하루 일과(심즈처럼 방대한 일정) · 2026-11-29 오너: "주민 심즈처럼 방대한 스케줄"
-- 큰 일정(집·일터·시장·저녁) 한 칸을 30~60분짜리 세부 활동으로 쪼갠다. 장소는 그대로라 새 길이 생기지 않는다.
-- 사람마다 취미·가족·문화(시에스타·기도 시간·티타임·새참)·그날 사건(아픈 날·생일·품삯 날)이 달라 일정이 모두 다르다.
-- ═══════════════════════════════════════════════════════════════════
L.HOBBIES = {
	{ id = "knit", name = "뜨개질", label = "뜨개질", kinds = { "knit", "sew" }, at = "home" },
	{ id = "read", name = "독서", label = "책 읽기", kinds = { "read", "read", "yawn" }, at = "home" },
	{ id = "garden", name = "텃밭 가꾸기", label = "텃밭 돌보기", kinds = { "water", "weed", "plant" }, at = "home" },
	{ id = "cook", name = "요리", label = "새 요리 연습", kinds = { "stir", "taste", "knead" }, at = "home" },
	{ id = "carve", name = "나무 깎기", label = "나무 인형 깎기", kinds = { "carve", "polish" }, at = "home" },
	{ id = "music", name = "노래", label = "노래 부르기", kinds = { "clap", "cheer", "dance" }, at = "evening" },
	{ id = "dice", name = "주사위 놀이", label = "주사위 놀이", kinds = { "gossip", "cheer", "clap", "point" }, at = "evening" },
	{ id = "dance", name = "춤", label = "춤추기", kinds = { "dance", "clap", "dance" }, at = "evening" },
	{ id = "story", name = "옛날이야기", label = "옛날이야기 들려주기", kinds = { "talk", "point", "talk" }, at = "evening" },
	{ id = "pray", name = "기도", label = "조용히 기도", kinds = { "pray", "kneel" }, at = "home" },
}
L.FAMILY = { "혼자 삶", "부부", "아이 둘", "아이 하나", "노부모 모심" }

-- 직업별 일하는 순서(준비 → 본일 → 마무리)
L.JOB_PHASES = {
	merchant = { { "가게 문 열기", { "sweep", "wipe_brow" } }, { "물건 진열", { "stack", "pack" } }, { "재고 세기", { "count", "ledger" } }, { "무게 달아 포장", { "weigh", "pack" } }, { "장부 정리", { "ledger", "write" } } },
	sailor = { { "갑판 닦기", { "scrub", "sweep" } }, { "돛줄 매듭", { "knot", "haul_rope" } }, { "해도 확인", { "chart", "check_compass" } }, { "짐 싣기", { "lift", "carry" } }, { "밧줄 감기", { "haul_rope", "knot" } } },
	guard = { { "무기 손질", { "sharpen", "polish" } }, { "성문 순찰", { "patrol", "scan" } }, { "통행인 검문", { "salute", "inspect" } }, { "망루 감시", { "watch", "scan_horizon" } }, { "교대 보고", { "salute", "talk" } } },
	craftsman = { { "연장 갈기", { "sharpen" } }, { "치수 재기", { "measure", "inspect" } }, { "톱질", { "saw" } }, { "대패질", { "plane_wood", "carve" } }, { "다듬고 광내기", { "polish", "inspect" } } },
	farmer = { { "가축 먹이 주기", { "feed", "milk" } }, { "밭 갈기", { "hoe", "wipe_brow" } }, { "씨 뿌리기", { "sow", "plant" } }, { "김매기", { "weed", "hoe" } }, { "물 주기", { "water" } }, { "거두기", { "harvest", "sort_crop" } } },
	fisher = { { "그물 펼치기", { "net" } }, { "낚시", { "fish", "reel" } }, { "그물 걷기", { "reel", "net" } }, { "생선 손질", { "weigh", "pack" } }, { "그물 깁기", { "mend_net", "knot" } } },
	official = { { "서류 받기", { "receive", "read" } }, { "도장 찍기", { "seal", "write" } }, { "세금 계산", { "count", "ledger" } }, { "보고서 쓰기", { "write", "read" } }, { "민원 듣기", { "listen", "guide" } } },
	laborer = { { "짐 내리기", { "unload", "lift" } }, { "상자 나르기", { "carry", "lift" } }, { "창고 쌓기", { "stack", "lift" } }, { "땀 식히기", { "wipe_brow", "drink" } }, { "마당 쓸기", { "sweep" } } },
	clergy = { { "아침 기도", { "pray", "kneel" } }, { "종 치기", { "bell" } }, { "성경 읽기", { "read", "pray" } }, { "아이들 가르치기", { "teach", "talk" } }, { "축복 주기", { "bless", "listen" } } },
}
-- 오후 장터 시간에 직업마다 하는 일(상인 말고는 '물건 팔기'가 어색하다)
L.JOB_TRADE = {
	clergy = { { "구호품 나누기", { "serve", "bless" } }, { "고민 상담", { "listen", "nod" } }, { "아이들 축복", { "bless", "wave" } } },
	guard = { { "장터 순찰", { "patrol", "scan" } }, { "길 안내", { "guide", "point" } }, { "소매치기 감시", { "watch", "scan" } } },
	official = { { "장터 세금 걷기", { "count", "ledger" } }, { "저울 검사", { "weigh", "inspect" } }, { "포고문 읽기", { "read", "point" } } },
	sailor = { { "짐 부리기", { "unload", "carry" } }, { "선원 모집", { "talk", "point" } }, { "바다 이야기", { "talk", "cheer" } } },
	laborer = { { "짐 나르기", { "carry", "lift" } }, { "수레 밀기", { "push_cart", "carry" } }, { "품 팔기", { "offer", "wave" } } },
	fisher = { { "생선 팔기", { "offer", "weigh" } }, { "흥정", { "bargain", "receive" } }, { "남은 생선 소금 절이기", { "pack", "stack" } } },
	farmer = { { "작물 팔기", { "offer", "sort_crop" } }, { "씨앗 사기", { "bargain", "receive" } }, { "이웃과 품앗이 약속", { "talk", "nod" } } },
	craftsman = { { "만든 물건 팔기", { "offer", "receive" } }, { "주문 받기", { "listen", "write" } }, { "고쳐 주기", { "repair", "inspect" } } },
}
local POOLS = {
	breakfast = { { "세수", { "scrub", "stretch" } }, { "옷 차려입기", { "fold", "stretch" } }, { "아침 식사", { "taste", "drink" } } },
	trade = { { "손님맞이", { "wave", "offer" } }, { "흥정", { "bargain", "listen" } }, { "물건 팔기", { "offer", "receive" } }, { "새 물건 들이기", { "receive", "inspect" } }, { "단골과 수다", { "gossip", "talk" } } },
	market_day = { { "장날 큰 장사", { "offer", "bargain" } }, { "호객", { "wave", "point" } }, { "물건 대 주기", { "carry", "offer" } }, { "흥정", { "bargain", "receive" } } },
	lunch = { { "점심 먹기", { "taste", "drink", "taste" } }, { "식후 수다", { "gossip", "listen" } } },
	dinner = { { "저녁 식사", { "taste", "drink" } }, { "건배", { "cheer", "drink" } } },
	leisure = { { "술 한잔", { "drink", "cheer" } }, { "이웃과 수다", { "gossip", "listen", "talk" } }, { "소문 듣기", { "listen", "nod" } }, { "광장 구경", { "look", "point" } }, { "기대어 쉬기", { "lean", "warm" } } },
	chores = { { "빨래", { "scrub", "fold" } }, { "집 청소", { "sweep", "scrub" } }, { "옷 수선", { "sew", "knit" } }, { "장작 패기", { "lift", "stack" } }, { "물 길어 오기", { "carry", "water" } }, { "닭 모이 주기", { "feed" } } },
	stroll = { { "장 구경", { "inspect", "look" } }, { "장보기", { "bargain", "receive" } }, { "군것질", { "taste", "drink" } }, { "광대 구경", { "clap", "cheer" } }, { "친구 만나기", { "wave", "gossip" } } },
	worship = { { "예배", { "pray", "kneel", "listen" } }, { "찬송", { "clap", "listen" } } },
	night_watch = { { "야간 순찰", { "patrol", "scan" } }, { "수평선 감시", { "scan_horizon", "watch" } }, { "모닥불 쬐기", { "warm", "yawn" } } },
	rest = { { "저녁 집안일", { "sweep", "scrub" } }, { "잠자리 준비", { "yawn", "stretch" } } },
	sick = { { "앓아누움", { "lean", "yawn" } }, { "약초차 마시기", { "drink", "warm" } }, { "창밖 보기", { "look", "lean" } } },
}
L.POOLS = POOLS

local function hash(a: number, b: number): number
	return bit32.bxor(math.floor(a * 7919) % 2147483647, math.floor(b * 104729) % 2147483647) % 1000003
end

-- 문화권 습관(시각·길이·이름·동작·허용 큰일정)
local CULTURE_HABITS = {
	siesta = { keys = { med = true, iberia = true, italy = true, tropic = true, creole = true }, t = 13.6, span = 1.0, label = "시에스타(낮잠)", kinds = { "sit", "yawn", "lean" }, in_ = { trade = true, market_day = true, stroll = true, lunch = true } },
	tea = { keys = { britain = true, colonial = true }, t = 15.3, span = 0.35, label = "티타임", kinds = { "drink", "talk" }, in_ = { trade = true, work = true, market_day = true, stroll = true, chores = true } },
	chaa = { keys = { china = true, japan = true }, t = 15.0, span = 0.35, label = "차 한잔", kinds = { "drink", "sit" }, in_ = { trade = true, work = true, market_day = true, stroll = true, chores = true } },
	saecham = { keys = { korea = true }, t = 9.0, span = 0.4, label = "새참", kinds = { "taste", "drink" }, in_ = { work = true, chores = true } },
	coffee = { keys = { ottoman = true, desert = true }, t = 16.4, span = 0.35, label = "커피 한잔", kinds = { "drink", "gossip" }, in_ = { trade = true, market_day = true, stroll = true } },
}
local PRAYER_TIMES = { 5.4, 12.9, 15.9, 18.6, 20.4 }
local PRAYER_KEYS = { ottoman = true, desert = true }

-- rows(큰 일정) → 세부 일정. 각 칸에 label(한글)·kinds(동작)를 붙인다.
function L.detail(rows, p, weekday: number, dayIndex: number?)
	local day = dayIndex or weekday
	local seed = p.seed or 0
	local out = {}
	local function push(r, t0, t1, label, kinds, tag)
		if t1 - t0 > 0.02 then
			table.insert(out, { t0 = t0, t1 = t1, stop = r.stop, routine = r.routine, from = r.from, label = label, kinds = kinds, tag = tag })
		end
	end
	local hobby = L.HOBBIES[(seed // 13) % #L.HOBBIES + 1]
	local family = p.family or "혼자 삶"
	local withKids = string.find(family, "아이", 1, true) ~= nil
	local phases = (p.sub and p.sub.phases) or L.JOB_PHASES[p.job or ""] or L.JOB_PHASES.laborer
	local special = {}
	for _, h in CULTURE_HABITS do
		if h.keys[p.culture or ""] then table.insert(special, h) end
	end
	if PRAYER_KEYS[p.culture or ""] or p.devout then
		for k, t in PRAYER_TIMES do
			if not PRAYER_KEYS[p.culture or ""] and k ~= 1 and k ~= 5 then continue end -- 신앙심 깊은 사람은 아침·밤 기도만
			table.insert(special, { t = t, span = 0.22, label = if PRAYER_KEYS[p.culture or ""] then "기도 시간" else "짧은 기도", kinds = { "kneel", "pray" }, in_ = { work = true, trade = true, market_day = true, stroll = true, chores = true, leisure = true, breakfast = true, rest = true, lunch = true } })
		end
	end
	local phaseIndex = 0
	for _, r in rows do
		local span = r.t1 - r.t0
		if r.from or r.routine == "sleep" or span < 0.3 then
			-- 이동·잠·짧은 칸은 그대로(이름만 붙임)
			local label = if r.from then "이동" elseif r.routine == "sleep" then "잠" else nil
			push(r, r.t0, r.t1, label or (L.ROUTINE[r.routine] or r.routine), nil)
			continue
		end
		-- 이 칸 안에 들어오는 문화 습관 시각
		local marks = {}
		for _, h in special do
			if h.in_[r.routine] and h.t >= r.t0 + 0.1 and h.t + h.span <= r.t1 - 0.05 then table.insert(marks, h) end
		end
		table.sort(marks, function(a, b) return a.t < b.t end)
		local t = r.t0
		local k = 0
		local function fillTo(stop: number)
			while stop - t > 0.05 do
				k += 1
				local meal = r.routine == "breakfast" or r.routine == "lunch" or r.routine == "dinner"
				-- 식사는 정해진 순서(세수→옷→밥, 먹기→수다)로 고르게 나누고, 나머지는 24~54분씩
				local len = if meal then math.max(0.2, span / #(POOLS[r.routine] or { 1 }))
					else math.min(stop - t, 0.4 + (hash(seed + k, day + math.floor(t * 10)) % 6) * 0.1)
				if stop - (t + len) < 0.25 then len = stop - t end
				local label, kinds, tag
				if r.routine == "work" then
					phaseIndex += 1
					-- 처음엔 준비부터 순서대로, 한 바퀴 돈 뒤엔 준비(첫 단계)를 빼고 본일만 되풀이
					local idx = if phaseIndex <= #phases or #phases < 2 then ((phaseIndex - 1) % #phases) + 1
						else 2 + ((phaseIndex - #phases - 1) % (#phases - 1))
					local ph = phases[idx]
					label, kinds = ph[1], ph[2]
				elseif r.routine == "breakfast" and withKids and k == 2 then
					label, kinds = "아이들 깨워 밥 먹이기", { "talk", "serve", "wave" }
				elseif r.routine == "leisure" and hobby.at == "evening" and k % 3 == 2 then
					label, kinds, tag = hobby.label, hobby.kinds, "hobby"
				elseif r.routine == "rest" and hobby.at == "home" and k == 1 then
					label, kinds, tag = hobby.label, hobby.kinds, "hobby"
				elseif r.routine == "rest" and withKids and k == 2 then
					label, kinds = "아이들 재우기", { "talk", "listen", "yawn" }
				elseif r.routine == "chores" and hobby.at == "home" and k == 3 then
					label, kinds, tag = hobby.label, hobby.kinds, "hobby"
				else
					local pool = (r.routine == "trade" and ((p.sub and p.sub.trade) or L.JOB_TRADE[p.job or ""])) or POOLS[r.routine]
					if pool then
						-- 같은 칸 안에서는 겹치지 않게 차례로 돌린다(시작점만 사람·날마다 다름)
						local item = pool[((hash(seed, day * 31 + r.t0 * 10) + k) % #pool) + 1]
						if meal then item = pool[math.min(k, #pool)] end
						label, kinds = item[1], item[2]
					else
						label = L.ROUTINE[r.routine] or r.routine
					end
				end
				push(r, t, t + len, label, kinds, tag)
				t += len
			end
		end
		for _, h in marks do
			if h.t > t then fillTo(h.t) end
			if h.t >= t then
				push(r, h.t, h.t + h.span, h.label, h.kinds, "culture")
				t = h.t + h.span
			end
		end
		fillTo(r.t1)
	end
	return out
end

-- ═══════════════════════════════════════════════════════════════════
-- 7) 세부 직업(마을 발전도에 따라 늘어난다) · 2026-11-29 오너: "직업 다양하게 더 실제 마을 발전도에 따라"
-- 경제 직업 9가지(고용 인원)는 그대로 두고, 그 안에서 실제로 하는 일을 나눈다.
-- lvl = 항구 발전 단계(1 촌락 ~ 5 대도시). 단계가 오를수록 빵집·대장간에서 은행가·인쇄공·지도 제작자까지 생긴다.
-- 각 세부 직업: 이름, 최소 단계, 일 순서(phases), 오후 장터 일(trade)
-- ═══════════════════════════════════════════════════════════════════
local function ph(...) return { ... } end
L.SUBJOBS = {
	merchant = {
		{ id = "grocer", name = "잡화상", lvl = 1, phases = ph({ "가게 문 열기", { "sweep" } }, { "물건 진열", { "stack", "pack" } }, { "재고 세기", { "count", "ledger" } }) },
		{ id = "baker", name = "빵 굽는 사람", lvl = 1, phases = ph({ "반죽하기", { "knead" } }, { "화덕 불 지피기", { "warm", "lift" } }, { "빵 굽기", { "stir", "wipe_brow" } }, { "빵 진열", { "stack", "serve" } }), trade = ph({ "빵 팔기", { "offer", "serve" } }, { "갓 구운 빵 권하기", { "offer", "wave" } }) },
		{ id = "butcher", name = "푸줏간 주인", lvl = 2, phases = ph({ "고기 손질", { "carve", "sharpen" } }, { "무게 달기", { "weigh" } }, { "소금 절이기", { "pack", "stack" } }), trade = ph({ "고기 팔기", { "offer", "weigh" } }, { "흥정", { "bargain" } }) },
		{ id = "innkeeper", name = "여관 주인", lvl = 2, phases = ph({ "방 청소", { "sweep", "scrub" } }, { "침구 개기", { "fold" } }, { "수프 끓이기", { "stir", "taste" } }), trade = ph({ "손님 맞기", { "wave", "guide" } }, { "음식 나르기", { "serve", "carry" } }) },
		{ id = "spice", name = "향신료 상인", lvl = 3, phases = ph({ "향신료 고르기", { "sort_crop", "inspect" } }, { "작은 저울로 달기", { "weigh" } }, { "자루 봉하기", { "seal", "pack" } }) },
		{ id = "cloth", name = "옷감 상인", lvl = 3, phases = ph({ "옷감 펼치기", { "fold", "measure" } }, { "자로 재기", { "measure" } }, { "장부 쓰기", { "ledger" } }) },
		{ id = "banker", name = "은행가", lvl = 4, phases = ph({ "금고 열기", { "count" } }, { "환어음 쓰기", { "write", "seal" } }, { "이자 계산", { "ledger", "count" } }), trade = ph({ "대출 상담", { "listen", "write" } }, { "환전", { "count", "offer" } }) },
		{ id = "jeweler", name = "보석상", lvl = 5, phases = ph({ "보석 감정", { "inspect", "polish" } }, { "반지 다듬기", { "polish" } }, { "진열장 닦기", { "scrub" } }) },
	},
	craftsman = {
		{ id = "carpenter", name = "목수", lvl = 1, phases = ph({ "치수 재기", { "measure" } }, { "톱질", { "saw" } }, { "대패질", { "plane_wood" } }, { "못 박기", { "hammer" } }) },
		{ id = "smith", name = "대장장이", lvl = 1, phases = ph({ "풀무질", { "warm", "lift" } }, { "쇠 달구기", { "forge" } }, { "망치질", { "hammer", "forge" } }, { "날 세우기", { "sharpen" } }) },
		{ id = "potter", name = "옹기장이", lvl = 2, phases = ph({ "흙 반죽", { "knead" } }, { "물레 돌리기", { "carve", "polish" } }, { "가마 넣기", { "lift", "stack" } }) },
		{ id = "weaver", name = "베 짜는 사람", lvl = 2, phases = ph({ "실 감기", { "knit" } }, { "베 짜기", { "sew", "knit" } }, { "천 개기", { "fold" } }) },
		{ id = "cooper", name = "통 메우는 사람", lvl = 2, phases = ph({ "나무판 깎기", { "carve", "plane_wood" } }, { "쇠테 두르기", { "hammer" } }, { "새는지 보기", { "inspect", "water" } }) },
		{ id = "tailor", name = "재단사", lvl = 3, phases = ph({ "몸 치수 재기", { "measure" } }, { "옷감 자르기", { "measure", "fold" } }, { "바느질", { "sew" } }) },
		{ id = "cobbler", name = "갖바치", lvl = 3, phases = ph({ "가죽 자르기", { "carve" } }, { "구두 깁기", { "sew", "hammer" } }, { "광내기", { "polish" } }) },
		{ id = "glass", name = "유리공", lvl = 4, phases = ph({ "가마 불 보기", { "warm", "inspect" } }, { "유리 불기", { "forge", "polish" } }, { "식히기", { "stack", "wipe_brow" } }) },
		{ id = "printer", name = "인쇄공", lvl = 5, phases = ph({ "활자 고르기", { "sort_crop", "inspect" } }, { "판 짜기", { "measure", "hammer" } }, { "찍어 내기", { "lift", "stack" } }, { "교정 보기", { "read" } }) },
		{ id = "clock", name = "시계공", lvl = 5, phases = ph({ "톱니 깎기", { "carve", "polish" } }, { "태엽 맞추기", { "inspect", "measure" } }, { "시계 닦기", { "polish" } }) },
	},
	farmer = {
		{ id = "farmer", name = "농부", lvl = 1, phases = ph({ "밭 갈기", { "hoe" } }, { "씨 뿌리기", { "sow" } }, { "김매기", { "weed" } }, { "거두기", { "harvest" } }) },
		{ id = "shepherd", name = "목동", lvl = 1, phases = ph({ "양 몰기", { "patrol", "point" } }, { "양젖 짜기", { "milk" } }, { "털 깎기", { "sharpen", "sort_crop" } }) },
		{ id = "miller", name = "방앗간 주인", lvl = 2, phases = ph({ "곡식 붓기", { "lift", "carry" } }, { "맷돌 보기", { "inspect", "wipe_brow" } }, { "가루 자루 담기", { "pack", "stack" } }) },
		{ id = "beekeeper", name = "벌치기", lvl = 2, phases = ph({ "벌통 열기", { "inspect", "stoop" } }, { "꿀 따기", { "harvest", "taste" } }, { "꿀 병 담기", { "pack" } }) },
		{ id = "vintner", name = "포도원 주인", lvl = 3, phases = ph({ "포도 따기", { "harvest" } }, { "포도 밟기", { "dance", "wipe_brow" } }, { "통 채우기", { "lift", "stack" } }) },
		{ id = "gardener", name = "약초 재배꾼", lvl = 3, phases = ph({ "약초 심기", { "plant" } }, { "물 주기", { "water" } }, { "말리기", { "sort_crop", "stack" } }) },
	},
	fisher = {
		{ id = "fisher", name = "어부", lvl = 1, phases = ph({ "그물 펼치기", { "net" } }, { "낚시", { "fish", "reel" } }, { "그물 걷기", { "reel", "net" } }, { "그물 깁기", { "mend_net" } }) },
		{ id = "oyster", name = "굴 따는 사람", lvl = 2, phases = ph({ "갯벌 걷기", { "stoop", "look" } }, { "굴 따기", { "harvest", "stoop" } }, { "바구니 씻기", { "scrub" } }) },
		{ id = "netmaker", name = "그물 짜는 사람", lvl = 2, phases = ph({ "실 꼬기", { "knot" } }, { "그물 짜기", { "mend_net", "knit" } }, { "그물 말리기", { "net", "stack" } }) },
		{ id = "salter", name = "생선 염장꾼", lvl = 3, phases = ph({ "생선 손질", { "carve", "weigh" } }, { "소금 뿌리기", { "sow", "pack" } }, { "통에 쌓기", { "stack" } }) },
	},
	sailor = {
		{ id = "deckhand", name = "갑판원", lvl = 1, phases = ph({ "갑판 닦기", { "scrub_deck", "scrub" } }, { "돛줄 매듭", { "knot", "haul_rope" } }, { "짐 싣기", { "lift", "carry" } }) },
		{ id = "ropemaker", name = "밧줄 꼬는 사람", lvl = 2, phases = ph({ "삼 풀기", { "sort_crop" } }, { "밧줄 꼬기", { "haul_rope", "knot" } }, { "밧줄 감기", { "haul_rope" } }) },
		{ id = "shipwright", name = "배 목수", lvl = 2, phases = ph({ "선체 판자 대기", { "saw", "hammer" } }, { "틈 메우기", { "repair", "scrub" } }, { "돛대 세우기", { "lift", "haul_rope" } }) },
		{ id = "navigator", name = "항해사", lvl = 3, phases = ph({ "해도 펼치기", { "chart" } }, { "나침반 보기", { "check_compass" } }, { "별 기록", { "write", "scan_horizon" } }) },
		{ id = "sailmaker", name = "돛 깁는 사람", lvl = 3, phases = ph({ "돛천 펼치기", { "fold", "measure" } }, { "돛 깁기", { "sew" } }, { "돛 개기", { "fold" } }) },
		{ id = "cartographer", name = "지도 제작자", lvl = 4, phases = ph({ "해안선 그리기", { "write", "chart" } }, { "측량", { "measure", "scan_horizon" } }, { "지도 베끼기", { "write" } }), trade = ph({ "지도 팔기", { "offer", "point" } }, { "항로 알려 주기", { "guide", "point" } }) },
	},
	laborer = {
		{ id = "porter", name = "짐꾼", lvl = 1, phases = ph({ "짐 내리기", { "unload", "lift" } }, { "상자 나르기", { "carry" } }, { "창고 쌓기", { "stack" } }) },
		{ id = "water", name = "물장수", lvl = 1, phases = ph({ "우물 물 긷기", { "lift", "water" } }, { "물통 나르기", { "carry" } }, { "집집마다 물 붓기", { "serve", "water" } }) },
		{ id = "washer", name = "빨래꾼", lvl = 2, phases = ph({ "빨래 비비기", { "scrub" } }, { "헹구기", { "water", "scrub" } }, { "널기", { "fold", "lift" } }) },
		{ id = "mason", name = "석공", lvl = 2, phases = ph({ "돌 다듬기", { "hammer", "carve" } }, { "돌 쌓기", { "lift", "stack" } }, { "회반죽 바르기", { "stir", "scrub" } }) },
		{ id = "carter", name = "수레꾼", lvl = 3, phases = ph({ "수레 싣기", { "lift", "stack" } }, { "수레 끌기", { "push_cart" } }, { "바퀴 고치기", { "repair" } }) },
		{ id = "lamplighter", name = "등불지기", lvl = 4, phases = ph({ "기름 채우기", { "pack", "inspect" } }, { "등불 닦기", { "polish" } }, { "심지 다듬기", { "repair" } }) },
	},
	guard = {
		{ id = "watchman", name = "파수꾼", lvl = 1, phases = ph({ "망루 감시", { "watch", "scan_horizon" } }, { "골목 순찰", { "patrol" } }, { "종 치기", { "bell" } }) },
		{ id = "gatekeeper", name = "성문지기", lvl = 2, phases = ph({ "성문 열기", { "lock_gate" } }, { "통행인 검문", { "inspect", "salute" } }, { "통행세 받기", { "receive", "count" } }) },
		{ id = "musketeer", name = "총병", lvl = 3, phases = ph({ "총 손질", { "polish", "sharpen" } }, { "제식 훈련", { "drill" } }, { "점호", { "roll_call", "salute" } }) },
		{ id = "officer", name = "수비대 장교", lvl = 4, phases = ph({ "명령서 읽기", { "read" } }, { "병사 점호", { "roll_call" } }, { "훈련 지휘", { "drill", "point" } }) },
	},
	official = {
		{ id = "clerk", name = "서기", lvl = 1, phases = ph({ "서류 받기", { "receive" } }, { "베껴 쓰기", { "write" } }, { "도장 찍기", { "seal" } }) },
		{ id = "tax", name = "세리", lvl = 2, phases = ph({ "세금 장부", { "ledger" } }, { "동전 세기", { "count" } }, { "영수증 쓰기", { "write", "seal" } }) },
		{ id = "harbor", name = "항만 관리", lvl = 2, phases = ph({ "입항 기록", { "write", "scan_horizon" } }, { "화물 검사", { "inspect", "weigh" } }, { "정박료 계산", { "count", "ledger" } }) },
		{ id = "notary", name = "공증인", lvl = 3, phases = ph({ "계약서 읽기", { "read" } }, { "증인 서명 받기", { "listen", "write" } }, { "봉인", { "seal" } }) },
		{ id = "judge", name = "판관", lvl = 5, phases = ph({ "소송 서류 보기", { "read" } }, { "양쪽 말 듣기", { "listen", "nod" } }, { "판결문 쓰기", { "write", "seal" } }) },
	},
	clergy = {
		{ id = "priest", name = "사제", lvl = 1, phases = ph({ "아침 기도", { "pray", "kneel" } }, { "종 치기", { "bell" } }, { "축복", { "bless" } }) },
		{ id = "teacher", name = "훈장", lvl = 2, phases = ph({ "아이들 맞기", { "wave", "guide" } }, { "글 가르치기", { "teach", "write" } }, { "숙제 보기", { "read", "nod" } }), trade = ph({ "아이들 데리고 산책", { "guide", "point" } }, { "부모와 이야기", { "talk", "listen" } }) },
		{ id = "healer", name = "의원", lvl = 3, phases = ph({ "약초 빻기", { "stir", "knead" } }, { "환자 진맥", { "inspect", "listen" } }, { "약 짓기", { "weigh", "pack" } }), trade = ph({ "왕진", { "guide", "inspect" } }, { "약 나눠 주기", { "serve", "offer" } }) },
		{ id = "apothecary", name = "약재상", lvl = 3, phases = ph({ "약재 고르기", { "sort_crop", "inspect" } }, { "약 달이기", { "stir", "taste" } }, { "약병 진열", { "stack" } }) },
		{ id = "scholar", name = "학자", lvl = 4, phases = ph({ "옛 책 읽기", { "read" } }, { "필사", { "write" } }, { "별 관측 기록", { "scan_horizon", "write" } }) },
		{ id = "painter", name = "화가", lvl = 5, phases = ph({ "물감 개기", { "stir" } }, { "스케치", { "write", "inspect" } }, { "색칠", { "polish", "write" } }) },
		{ id = "musician", name = "악사", lvl = 4, phases = ph({ "악기 조율", { "inspect", "listen" } }, { "연습", { "clap", "dance" } }), trade = ph({ "장터 연주", { "clap", "cheer", "dance" } }, { "노래 부르기", { "cheer", "wave" } }) },
	},
}
-- [실제 일터] 등록된 건축/설비의 용도만 매칭한다. 다른 지역의 건물이나 일반 주택을
-- 대장간·학교·은행 등으로 이름만 바꾸어 사용하지 않는다.
local WORKPLACE_ROLES = {
	grocer = "market", baker = "bakery", butcher = "butcher", innkeeper = "tavern",
	spice = "market", cloth = "market", banker = "bank", jeweler = "jeweler",
	carpenter = "carpenter", smith = "smithy", potter = "pottery", weaver = "textile",
	cooper = "cooper", tailor = "tailor", cobbler = "cobbler", glass = "glass",
	printer = "printer", clock = "clock",
	farmer = "crop", shepherd = "pasture", miller = "mill", beekeeper = "apiary",
	vintner = "vineyard", gardener = "garden",
	fisher = "dock", oyster = "fishery", netmaker = "fishery", salter = "fishery",
	deckhand = "dock", ropemaker = "ropewalk", shipwright = "yard",
	navigator = "dock", sailmaker = "sailmaker", cartographer = "library",
	porter = "warehouse", water = "well", washer = "washhouse", mason = "mason",
	carter = "warehouse", lamplighter = "lamp",
	watchman = "watchtower", gatekeeper = "gate", musketeer = "arsenal", officer = "arsenal",
	clerk = "hall", tax = "customs", harbor = "harbor", notary = "hall", judge = "hall",
	priest = "religious", teacher = "school", healer = "hospital", apothecary = "apothecary",
	scholar = "library", painter = "art", musician = "theater",
}
function L.workplaceRole(asset: string, name: string?): string?
	if type(asset) ~= "string" then return nil end
	local exact = {
		["Town/village-blacksmith"] = "smithy", ["Town/village-sawmill"] = "carpenter",
		["Town/village-mill"] = "mill", ["Town/watermill"] = "mill", ["Town/windmill"] = "mill",
		["Town/village-well"] = "well", ["Town/village-well-cc0"] = "well", ["Town/quaternius_well"] = "well",
		["Town/village-inn"] = "tavern", ["Town/village-market-stand-1"] = "market",
		["Town/village-market-stand-2"] = "market", ["Town/stall-red"] = "market", ["Town/stall-green"] = "market",
		["Naval/structure-platform-dock"] = "dock", ["Naval/structure-platform-dock-small"] = "dock",
		["Terrain/crops-wheatstagea"] = "crop", ["Terrain/crops-wheatstageb"] = "crop",
		["Terrain/crops-cornstagec"] = "crop", ["Terrain/veg_rice_mature"] = "crop",
	}
	if exact[asset] then return exact[asset] end
	if name == "FacilityEquipment_workshop" and asset == "Town/workbench-anvil" then return "smithy" end
	if string.sub(asset, 1, 5) ~= "Town/" then return nil end
	local suffix = string.match(asset, "_bld_(.+)$")
	local civic = {
		market_stalls = "market", bakery = "bakery", carpenter = "carpenter", smithy = "smithy",
		warehouse = "warehouse", granary = "warehouse", mill = "mill", well = "well",
		chapel = "religious", temple = "religious", school = "school", university = "library",
		library = "library", town_hall = "hall", hospital = "hospital", infirmary = "hospital",
		customs = "customs", ropewalk = "ropewalk", dock_shed = "dock",
		watchtower = "watchtower", arsenal = "arsenal", theater = "theater", opera = "theater",
		garden = "garden", botanic = "garden",
		butcher = "butcher", pottery = "pottery", textile = "textile", cooper = "cooper",
		tailor = "tailor", jeweler = "jeweler", glass = "glass", printer = "printer", clock = "clock",
		pasture = "pasture", apiary = "apiary", vineyard = "vineyard", fishery = "fishery",
		sailmaker = "sailmaker", washhouse = "washhouse", mason = "mason", gate = "gate",
		apothecary = "apothecary", art = "art", bank = "bank",
	}
	if suffix and civic[suffix] then return civic[suffix] end
	if string.match(asset, "_trade_[1-5]$") then return "market" end
	if string.match(asset, "_tavern_[1-5]$") then return "tavern" end
	if string.match(asset, "_yard_[1-5]$") then return "yard" end
	if string.match(asset, "_harbor_[1-5]$") then return "harbor" end
	if string.match(asset, "_street_lamp$") then return "lamp" end
	if string.match(asset, "_workshop_fish$") or string.match(asset, "_workshop_p_fish_cure$") then return "fishery" end
	if string.match(asset, "_workshop_timber$") or string.match(asset, "_workshop_p_timber_plank$") then return "carpenter" end
	if string.match(asset, "_workshop_porcelain$") then return "pottery" end
	if string.match(asset, "_workshop_p_cloth_[a-z]+$") or string.match(asset, "_workshop_silk$") then return "textile" end
	if string.match(asset, "_workshop_p_glass$") or string.match(asset, "_workshop_glass$") then return "glass" end
	return nil
end
function L.workplaceRequirement(profile)
	return profile and profile.sub and WORKPLACE_ROLES[profile.sub.id] or nil
end

-- 단계에서 열린 세부 직업 중 하나(씨앗 고정). 단계가 높을수록 고를 수 있는 폭이 넓다.
function L.subjob(job: string, lvl: number, seed: number)
	local list = L.SUBJOBS[job]
	if not list then return nil end
	local open = {}
	for _, sj in list do
		if sj.lvl <= lvl then table.insert(open, sj) end
	end
	if #open == 0 then return list[1] end
	-- 새로 열린 직업이 먼저 보이도록 높은 단계 직업에 무게를 조금 더 준다
	local weighted = {}
	for _, sj in open do
		for _ = 1, (if sj.lvl >= lvl - 1 then 2 else 1) do table.insert(weighted, sj) end
	end
	return weighted[(seed // 19) % #weighted + 1]
end
-- Existing approved worksite roles constrain specialist occupations; local baseline trades
-- can still work at the ordinary dock/market/home. Same seed and unchanged set => same subjob.
function L.subjobForWorksites(job: string, lvl: number, seed: number, worksites)
	if not worksites then return L.subjob(job, lvl, seed) end
	local list = L.SUBJOBS[job]
	if not list then return nil end
	local weighted = {}
	for _, sj in list do
		if sj.lvl <= lvl and (sj.lvl == 1 or worksites[WORKPLACE_ROLES[sj.id]] == true) then
			for _ = 1, (if sj.lvl >= lvl - 1 then 2 else 1) do table.insert(weighted, sj) end
		end
	end
	if #weighted == 0 then return nil end
	return weighted[(math.abs(math.floor(seed)) // 19) % #weighted + 1]
end

-- Appearance only: existing Pose aliases select a proven role-specific approved kit.
-- The 56 identifiers are the live SUBJOBS above, never additional economic job keys.
-- Outer palette remains national; the selected class and subdued trade dye are visual only.
local JOB_APPEARANCE = {
	grocer={"merchant","merchant","wood"}, baker={"baker","farmer","flour"},
	butcher={"craftsman","farmer","clay"}, innkeeper={"merchant","merchant","wood"},
	spice={"merchant","merchant","ochre"}, cloth={"merchant","merchant","indigo"},
	banker={"banker","merchant","charcoal"}, jeweler={"merchant","merchant","wine"},
	carpenter={"carpenter","farmer","wood"}, smith={"smith","farmer","charcoal"},
	potter={"craftsman","farmer","clay"}, weaver={"tailor","farmer","flour"},
	cooper={"carpenter","farmer","wood"}, tailor={"tailor","craftsman","indigo"},
	cobbler={"craftsman","farmer","leather"}, glass={"craftsman","craftsman","ash"},
	printer={"craftsman","craftsman","charcoal"}, clock={"craftsman","craftsman","indigo"},
	farmer={"farmer","farmer","earth"}, shepherd={"herder","farmer","flour"},
	miller={"laborer","farmer","flour"}, beekeeper={"farmer","farmer","ochre"},
	vintner={"farmer","farmer","wine"}, gardener={"farmer","farmer","olive"},
	fisher={"fisher","farmer","indigo"}, oyster={"fisher","farmer","ash"},
	netmaker={"sailor","farmer","flour"}, salter={"fisher","farmer","clay"},
	deckhand={"sailor","farmer","indigo"}, ropemaker={"craftsman","farmer","leather"},
	shipwright={"shipwright","farmer","wood"}, navigator={"boatswain","merchant","indigo"},
	sailmaker={"tailor","farmer","flour"}, cartographer={"clerk","merchant","ash"},
	porter={"docker","farmer","earth"}, water={"laborer","farmer","ash"},
	washer={"laborer","farmer","flour"}, mason={"construction_worker","farmer","ash"},
	carter={"docker","farmer","leather"}, lamplighter={"laborer","farmer","charcoal"},
	watchman={"guard","farmer","charcoal"}, gatekeeper={"guard","farmer","leather"},
	musketeer={"guard","farmer","indigo"}, officer={"guard","official","wine"},
	clerk={"clerk","farmer","ash"}, tax={"official","official","charcoal"},
	harbor={"official","official","indigo"}, notary={"clerk","merchant","wood"},
	judge={"official","official","wine"}, priest={"clergy","farmer","charcoal"},
	teacher={"teacher","farmer","ash"}, healer={"teacher","merchant","olive"},
	apothecary={"merchant","merchant","ochre"}, scholar={"teacher","merchant","indigo"},
	painter={"craftsman","craftsman","clay"}, musician={"merchant","farmer","wine"},
}
local JOB_DYES = {
	wood={124,91,63}, flour={181,170,145}, clay={128,83,61}, indigo={64,88,113},
	ochre={143,111,58}, charcoal={79,76,73}, wine={113,64,63}, leather={98,75,53},
	ash={128,127,118}, earth={111,95,70}, olive={91,105,67},
}
local BASE_APPEARANCE = {
	merchant={"merchant","merchant","wood"}, craftsman={"craftsman","farmer","wood"},
	farmer={"farmer","farmer","earth"}, fisher={"fisher","farmer","indigo"},
	sailor={"sailor","farmer","indigo"}, laborer={"laborer","farmer","earth"},
	guard={"guard","farmer","charcoal"}, official={"official","official","charcoal"},
	clergy={"clergy","farmer","charcoal"},
}
local APPEARANCE_ACTOR = {
	merchant="Rogue", banker="Mage", official="Mage", clerk="Mage", teacher="Mage", clergy="Mage",
	guard="Knight", farmer="Barbarian", herder="Barbarian", fisher="Barbarian",
	sailor="Barbarian", boatswain="Barbarian", laborer="Rogue", docker="Rogue",
	construction_worker="Barbarian", craftsman="Barbarian", carpenter="Barbarian",
	smith="Barbarian", tailor="Barbarian", baker="Barbarian", shipwright="Barbarian",
}
-- The visible roster remains bounded by true employed counts. At early stages prioritize
-- ordinary dock/field/workshop workers; larger ports include administration and learning earlier.
function L.scheduledJobOrder(stage: number)
	if stage <= 1 then return {"fisher","laborer","sailor","craftsman","farmer","merchant","guard","official","clergy"} end
	if stage <= 2 then return {"fisher","craftsman","merchant","laborer","sailor","guard","farmer","official","clergy"} end
	return {"fisher","craftsman","merchant","official","sailor","clergy","laborer","guard","farmer"}
end
function L.jobAppearance(job: string, subjob)
	local row = subjob and JOB_APPEARANCE[subjob.id] or BASE_APPEARANCE[job]
	if not row then return nil end
	return { profession=row[1], paletteProfession=row[2], dye=JOB_DYES[row[3]],
		role=APPEARANCE_ACTOR[row[1]], key=row[3], subjobId=subjob and subjob.id or nil }
end

function L.subjobCount(lvl: number): number
	local n = 0
	for _, list in L.SUBJOBS do
		for _, sj in list do
			if sj.lvl <= lvl then n += 1 end
		end
	end
	return n
end

-- 그날 사건: 아픈 날·생일·품삯 날(같은 사람·같은 날이면 늘 같다)
function L.dayEvent(p, dayIndex: number, weekday: number): string?
	local seed = p.seed or 0
	if (seed % 47) == (dayIndex % 47) then return "birthday" end
	if hash(seed, dayIndex) % 29 == 0 then return "sick" end
	if weekday == 5 and p.job ~= "clergy" then return "payday" end
	return nil
end
L.EVENT_TEXT = { birthday = "🎂 오늘 생일", sick = "🤒 몸살 난 날", payday = "💰 품삯 받는 날" }

-- 하루 전체(큰 일정 + 사건 + 세부)
function L.agenda(p, times, weekday: number, dayIndex: number?)
	local day = dayIndex or weekday
	local event = L.dayEvent(p, day, weekday)
	local rows
	if event == "sick" then
		-- 아픈 날: 하루 종일 집(이동 없음)
		local wake = math.clamp(times.wake + (p.wakeShift or 0) + 1.2, 5, 10)
		rows = {
			{ t0 = 0, t1 = wake, stop = "home", routine = "sleep" },
			{ t0 = wake, t1 = wake + 0.5, stop = "home", routine = "breakfast" },
			{ t0 = wake + 0.5, t1 = 12.5, stop = "home", routine = "sick" },
			{ t0 = 12.5, t1 = 13.2, stop = "home", routine = "lunch" },
			{ t0 = 13.2, t1 = 18.4, stop = "home", routine = "sick" },
			{ t0 = 18.4, t1 = 19.0, stop = "home", routine = "dinner" },
			{ t0 = 19.0, t1 = 21.0, stop = "home", routine = "sick" },
			{ t0 = 21.0, t1 = 24, stop = "home", routine = "sleep" },
		}
	else
		rows = L.schedule(p, times, weekday)
	end
	local detailed = L.detail(rows, p, weekday, day)
	if event == "birthday" or event == "payday" then
		-- 저녁 여가의 첫 세부 칸들을 잔치/한잔으로 바꾼다
		local n = 0
		for _, r in detailed do
			if r.routine == "leisure" and n < 2 then
				n += 1
				r.label = if event == "birthday" then (if n == 1 then "생일 잔치" else "생일 축하 춤") else (if n == 1 then "품삯 날 한턱" else "건배")
				r.kinds = if event == "birthday" then { "cheer", "clap", "dance", "drink" } else { "drink", "cheer", "count" }
				r.tag = "event"
			end
		end
		if event == "payday" then
			for i = #detailed, 1, -1 do
				local r = detailed[i]
				if r.routine == "work" or r.routine == "trade" or r.routine == "market_day" then
					r.label, r.kinds, r.tag = "품삯 받기", { "receive", "count", "cheer" }, "event"
					break
				end
			end
		end
	end
	-- [개인 자율 휴식] 작업 칸 일부를 욕구 회복 일정으로 바꾼다.
	-- 기존 장소·이동·문화 습관·이벤트·첫 작업 단계 보존. 하루 최대 3회.
	if event ~= "sick" then
		local choices = {
			{ "hunger", 28, "간식 먹기", { "taste", "drink" } },
			{ "energy", 25, "잠깐 몸 쉬기", { "lean", "stretch" } },
			{ "social", 20, "이웃과 안부 나누기", { "gossip", "listen" } },
			{ "fun", 15, "기분 전환", { "stretch", "look" } },
		}
		local last = {}
		local recovered, workSeen, i = 0, false, 1
		while i <= #detailed and recovered < 3 do
			local r = detailed[i]
			local busy = r.routine == "work" or r.routine == "trade" or r.routine == "market_day"
			local firstWork = r.routine == "work" and not workSeen
			if r.routine == "work" then workSeen = true end
			if busy and not firstWork and not r.from and not r.tag and r.t1 - r.t0 >= 0.55 then
				local needs = L.needs(p, detailed, r.t0)
				local key, label, kinds, score
				for _, choice in choices do
					local k, limit = choice[1], choice[2]
					local urgency = (limit - needs[k]) / limit
					if urgency > 0 and (not last[k] or r.t0 - last[k] >= 2) and (not score or urgency > score) then
						key, label, kinds, score = k, choice[3], choice[4], urgency
					end
				end
				if key then
					local finish = r.t0 + 0.22
					local recovery = { t0 = r.t0, t1 = finish, stop = r.stop, routine = "recovery",
						label = label, kinds = kinds, tag = "need_" .. key }
					last[key] = r.t0
					r.t0 = finish
					table.insert(detailed, i, recovery)
					recovered += 1
					i += 1
				end
			end
			i += 1
		end
	end
	return detailed, event
end

-- 지금 칸 다음의 일정(말풍선 '다음:' 줄)
function L.nextOf(rows, hour: number)
	for _, r in rows do
		if r.t0 > hour and not r.from and r.label then return r end
	end
	return nil
end
function L.clock(t: number): string
	local h = math.floor(t) % 24
	local m = math.floor((t - math.floor(t)) * 60 + 0.5)
	if m >= 60 then h, m = (h + 1) % 24, 0 end
	return string.format("%02d:%02d", h, m)
end
-- 하루 일정표 글(점검·말풍선용)
function L.agendaText(rows): string
	local parts = {}
	for _, r in rows do
		if not r.from then table.insert(parts, L.clock(r.t0) .. " " .. tostring(r.label or r.routine)) end
	end
	return table.concat(parts, " · ")
end

-- ═══════════════════════════════════════════════════════════════════
-- 8) 주민 말풍선 대화(심즈처럼 머리 위에 짧은 한마디) · 2026-11-29
-- 이야기·수다·흥정·인사 동작일 때 몇 초 뜬다. 일정·직업·그날 사건·문화 습관에 맞는 말을 고른다. 화면 연출 전용.
-- ═══════════════════════════════════════════════════════════════════
L.SPEECH = {
	gossip = { "옆집 아들이 선원이 됐대요", "어제 항구에 낯선 배가 들어왔다던데", "요즘 빵값이 또 올랐어요", "광장 우물이 말랐다는 소문이…", "새 총독이 깐깐하다더군", "그 집 딸 혼례가 다음 달이래요" },
	talk = { "오늘 날씨 좋네요", "일은 할 만해요?", "바다 바람이 차졌어요", "저녁에 주점에서 봐요", "아이들은 잘 크죠?", "요즘 장사가 어때요?" },
	listen = { "정말요?", "에이, 설마", "그래서요?", "허허, 그럴 수가", "음… 그렇군요" },
	bargain = { "조금만 깎아 주시오", "이 값이면 손해요!", "둘 사면 하나 덤?", "다른 집은 더 싸던데" },
	offer = { "갓 들어온 물건이오", "구경만 해도 됩니다", "오늘 제일 좋은 물건!" },
	receive = { "고맙소", "좋은 물건이군요", "다음에도 부탁해요" },
	wave = { "안녕하세요!", "좋은 아침이에요!", "어서 오세요" },
	cheer = { "건배!", "오늘 같은 날만 같아라!", "한 잔 더!" },
	pray = { "오늘도 무사히…", "바다에 나간 이들을 지켜 주소서" },
	teach = { "자, 따라 읽어 보거라", "이 글자는 '바다'란다" },
	serve = { "따뜻할 때 드세요", "더 드릴까요?" },
	yawn = { "아함… 졸려", "어젯밤 늦게 잤더니…" },
}
L.SPEECH_ROUTINE = {
	lunch = { "배고파서 죽는 줄 알았어요", "오늘 수프 맛있네", "점심엔 생선이죠" },
	dinner = { "오늘 하루도 고생했어요", "한 잔 하고 들어가요" },
	market_day = { "오늘은 장날! 사람 많네요", "장날엔 물건이 금방 동나요" },
	stroll = { "쉬는 날은 역시 장 구경", "저 노점 냄새 좋다" },
	worship = { "오늘 설교 좋았어요" },
	sick = { "콜록… 오늘은 쉬어야겠어", "약초차 좀 주시오" },
	night_watch = { "이상 없음", "밤바다가 조용하군" },
}
L.SPEECH_EVENT = {
	birthday = { "생일 축하해요!", "오늘 내 생일이오!", "다들 고마워요!" },
	payday = { "품삯 받는 날이다!", "오늘은 내가 한턱 쏜다!" },
}
L.SPEECH_KINDS = { gossip = true, talk = true, listen = true, bargain = true, offer = true, receive = true, wave = true, cheer = true, pray = true, teach = true, serve = true, yawn = true }

-- 지금 동작에 맞는 한마디(없으면 nil). slot 으로 고정 선택(같은 순간엔 같은 말).
-- nationPool: 나라별 대사(ResidentSpeechNation[나라]). 있으면 절반쯤 그 나라 말을 쓴다.
function L.speechLine(p, routine: string, kind: string?, event: string?, slot: number, nationPool: any?): string?
	if not kind or not L.SPEECH_KINDS[kind] then return nil end
	local s = (p and p.seed or 0) + slot * 7
	local pool
	local own = if type(nationPool) == "table" then nationPool[kind] else nil
	if type(own) == "table" and #own > 0 and s % 2 == 1 then
		pool = own
	elseif event and L.SPEECH_EVENT[event] and (kind == "cheer" or kind == "talk" or kind == "wave") and s % 2 == 0 then
		pool = L.SPEECH_EVENT[event]
	elseif L.SPEECH_ROUTINE[routine] and s % 3 == 0 then
		pool = L.SPEECH_ROUTINE[routine]
	else
		pool = L.SPEECH[kind]
	end
	if not pool or #pool == 0 then return nil end
	return pool[(s // 3) % #pool + 1]
end

return L

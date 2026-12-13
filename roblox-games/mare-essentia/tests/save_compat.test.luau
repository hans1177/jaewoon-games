--!nonstrict
-- save_compat.test.luau · 저장 호환(바이브 엔진 v5): 2026-11-29 형식 표본을 새 코드가 불러와도 핵심 값이 그대로인지.
local D: { [string]: any } = {
	Ports = require("./Shared/Ports"),
	FirstTechnologyResearch = require("./Shared/FirstTechnologyResearch"),
	PortEras = require("./Shared/PortEras"),
	SeaCards = require("./Shared/SeaCards"),
	Ships = require("./Shared/Ships"),
	CultureRegions = require("./Shared/CultureRegions"),
	Tech = require("./Shared/Tech"),
	Skills = require("./Shared/Skills"),
	Cards = require("./Shared/KnowledgeCards"),
	Sites = require("./Shared/Sites"),
	Scholars = require("./Shared/Scholars"),
	Quests = require("./Shared/Quests"),
	TradeMath = require("./Shared/TradeMath"),
	Careers = require("./Shared/Careers"),
	Voyage = require("./Shared/Voyage"),
	Combat = require("./Shared/Combat"),
	BoardingCards = require("./Shared/BoardingCards"),
	CardBook = require("./Shared/CardBook"),
	Bosses = require("./Shared/Bosses"),
	Specialties = require("./Shared/Specialties"),
	CompanionTalk = require("./Shared/CompanionTalk"),
	Narrative = require("./Shared/Narrative"),
	Gear = require("./Shared/Gear"),
	Bounties = require("./Shared/Bounties"),
	Fields = require("./Shared/Fields"),
	Collection = require("./Shared/Collection"),
	CardArt = require("./Shared/CardArt"),
	Facilities = require("./Shared/Facilities"),
	Story = require("./Shared/Story"),
	Harbor = require("./Shared/Harbor"),
	SeaRoutes = require("./Shared/SeaRoutes"),
	Regions = require("./Shared/Regions"),
	KnowledgeTree = require("./Shared/KnowledgeTree"),
	KnowledgeTaxonomy = require("./Shared/KnowledgeTaxonomy"),
	HistoryEvents = require("./Shared/HistoryEvents"),
	WorldChronicle = require("./Shared/WorldChronicle"),
	EconomyBuildings = require("./Shared/EconomyBuildings"),
	DisciplineFacilities = require("./Shared/DisciplineFacilities"),
	ProductionChains = require("./Shared/ProductionChains"),
	Stocks = require("./Shared/Stocks"),
	WorldEvents = require("./Shared/WorldEvents"),
	People = require("./Shared/People"),
	PeopleTalk = require("./Shared/PeopleTalk"),
	PortOrder = require("./Shared/PortOrder"),
	RoomClock = require("./Shared/RoomClock"),
	WonderScenes = require("./Shared/WonderScenes"),
	PortBuildings = require("./Shared/PortBuildings"),
	Economy = require("./Shared/Economy"),
}
-- [교역 재미] 타입 검사기 한도 때문에 D 표 밖에서 붙인다.
;(D :: any).TradeFun = require("./Shared/TradeFun")
;(D :: any).ActionCombat = require("./Shared/ActionCombat")
-- 서비스 등록 경계에서 이종 모듈 사전의 구조적 타입 확장을 제한한다. 기존 검사와 런타임 값은 유지한다.
local Registry = (require("./Services/Registry") :: (any) -> any)(D)
local S, handlers = Registry.S, Registry.handlers

local FX = require("./save_fixtures")
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else failed += 1; print("FAIL: " .. name .. (detail and (" -> " .. tostring(detail)) or "")) end
end
local function same(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, v in a do if not same(v, b[k]) then return false end end
	for k in b do if a[k] == nil then return false end end
	return true
end
local KEYS = { "nationId", "startYear", "coins", "fame", "portId", "day", "cargo", "basis", "companions", "affinity" }
for name, saved in FX do
	local s = S.State.sanitize(saved)
	check(name .. ": 불러오기", s ~= nil)
	if s then
		local back = S.State.serialize(s)
		for _, k in KEYS do
			if saved[k] ~= nil then check(name .. ": " .. k .. " 그대로", same(saved[k], back[k]), k) end
		end
		local doneOld, doneNew = 0, 0
		for _ in (saved.quests and saved.quests.done) or {} do doneOld += 1 end
		for _ in (back.quests and back.quests.done) or {} do doneNew += 1 end
		check(name .. ": 끝낸 의뢰 수 그대로", doneOld == doneNew, doneOld .. " vs " .. doneNew)
		-- 두 번 왕복해도 같다(저장할 때마다 값이 흐르지 않음)
		local again = S.State.serialize(S.State.sanitize(back))
		check(name .. ": 두 번 왕복 같음", same(back.coins, again.coins) and same(back.cargo, again.cargo) and same(back.companions, again.companions))
	end
end

-- 기존 항해 기록은 재접속 후에도 자동 항해 보상 기준으로 유지한다.
do
	local st: any = S.State.new("england", 1700)
	st.stats.manualScores = { 0.1, 0.4, 0.6, 0.9, 1 }
	st.stats.routeStars = { ["london>amsterdam"] = 3, ["amsterdam>london"] = 2 }
	st.stats.sailTutorialDone = true
	local back = S.State.sanitize(S.State.serialize(st))
	check("항해 점수 저장 왕복", same(st.stats.manualScores, back.stats.manualScores))
	check("항로 별 등급 저장 왕복", same(st.stats.routeStars, back.stats.routeStars))
	check("항해 안내 완료 저장 왕복", back.stats.sailTutorialDone == true)
	local again = S.State.sanitize(S.State.serialize(back))
	check("항해 기록 반복 저장 보존", same(back.stats.manualScores, again.stats.manualScores)
		and same(back.stats.routeStars, again.stats.routeStars))
	local saved = S.State.serialize(st)
	saved.stats.manualScores = { 0.1, 0.2, 0.3, 0.4, 0/0, math.huge, 0.9 }
	saved.stats.routeStars = { ["london>amsterdam"] = 3, ["london>london"] = 3,
		["unknown>london"] = 3, ["amsterdam>london"] = 4 }
	saved.stats.sailTutorialDone = "yes"
	local clean = S.State.sanitize(saved)
	check("항해 최근 5개 범위와 잘못된 점수 검증", same(clean.stats.manualScores, { 0.3, 0.4, 0.9 }))
	check("항로 유효성 및 별 등급 검증", same(clean.stats.routeStars, { ["london>amsterdam"] = 3 }))
	check("항해 안내 변조 값 제외", clean.stats.sailTutorialDone == nil)
end

-- (v6 서버·데이터) 저장 크기: 오래 플레이한 저장도 DataStore 한 칸(4MB) 한참 아래인지
local function size(v)
	local t = type(v)
	if t == "table" then
		local n = 2
		for k, x in v do n += size(k) + size(x) + 2 end
		return n
	elseif t == "string" then
		return #v + 2
	end
	return #tostring(v)
end
do
	local long = S.State.new("england", 1700)
	for _, q in D.Quests.Quests or {} do long.quests.done[q.id] = true end
	for id in D.Ports.Goods do long.cargo[id] = 10; long.basis[id] = 50 end
	for id in D.Ports.Ports do long.visited = long.visited or {}; long.visited[id] = true end
	S.State.advanceDays(long, 3000)
	local bytes = size(S.State.serialize(long))
	print(string.format("저장 크기(오래 플레이 표본): %.1f KB", bytes / 1024))
	check("오래 플레이 저장이 1MB 아래(4MB 한도의 1/4)", bytes < 1024 * 1024, bytes)
	local fresh = size(S.State.serialize(S.State.new("england", 1700)))
	check("새 게임 저장이 200KB 아래", fresh < 200 * 1024, fresh)
end

-- [세계 최초 연구] 실제 서재 동작만 미결 증거를 만든다. 발견/보고와 개인 영수증은 별개다.
do
	local R = D.FirstTechnologyResearch
	local Study = S.Discovery.handlers.StudyKnowledgeCard
	local campaign = "b44d2117-ef4d-40b0-8555-5cf71a81129e"
	local function ready(port, days)
		local state = S.State.new("england", 1517)
		state.campaignId, state.portId, state.day = campaign, port, days
		state.harbor[port] = 99999
		return state
	end
	local function receipts(state, id)
		local key, receipt = R.pending(state,id)
		return if key then receipt else nil
	end
	local p = ready("venice", 0)
	local pacioli = "study_pacioli_journal_ledger"
	local charts = "study_waghenaer_coastal_profile"
	p.discovered.finance_bill_exchange, p.discovered.lang_ledger = true, true
	p.reported.finance_bill_exchange = true
	check("1517년 베네치아: 두 증거 중 하나라도 보고하지 않으면 최초 등록 대상 아님",
		not Study(p,{cardId=pacioli}) and not receipts(p,"guild_accounting"))
	p.reported.lang_ledger = true
	p.portId="amsterdam"
	check("근거를 갖춰도 다른 서재에서 최초 기록 불가", not Study(p,{cardId=pacioli}) and not receipts(p,"guild_accounting"))
	p.portId="venice"
	local coins, fame = p.coins, p.fame
	check("1517년 베네치아 실서재 연구만 길드 장부 미결 기록", Study(p,{cardId=pacioli})
		and p.discovered[pacioli] and receipts(p,"guild_accounting") ~= nil and not receipts(p,"navigation_charts"))
	check("새 세계 후원 전까지 원래 발견 보상만 지급", p.coins==coins+45 and p.fame==fame+15)
	check("이미 완료한 연구 재요청으로 새 영수증/코인 생성 불가", not Study(p,{cardId=pacioli}) and p.coins==coins+45)
	local checkpoint = S.State.serialize(p)
	local resumed = S.State.sanitize(checkpoint)
	check("실제 세이브 복원에 미결 연구/같은 캠페인/기존 코인 보존",
		resumed and receipts(resumed,"guild_accounting") and resumed.coins==p.coins and resumed.campaignId==campaign)
	local freshPaid = S.State.serialize(resumed)
	freshPaid.researchFirst.guild_accounting.status="paid"
	freshPaid.coins+=45
	local grant = { techId = "guild_accounting", status = "paid" }
	check("최초 후원은 선행 증거가 같은 캠페인의 장부에 실제로 있을 때만 기록",
		R.writeDecision(checkpoint,freshPaid,grant)=="write"
		and R.writeDecision(nil,freshPaid,grant)=="stale")
	check("동일 후원 재저장과 오래된 저장 덮어쓰기 차단",
		R.writeDecision(freshPaid,freshPaid,grant)=="replay"
		and R.writeDecision(freshPaid,checkpoint,nil)=="stale")
	local recovered = S.State.sanitize(freshPaid)
	check("첫 후원 지급 영수증과 코인은 세이브 왕복, 자동 추가 지급 없음", recovered
		and recovered.coins==coins+90 and recovered.fame==fame+15 and recovered.researchFirst.guild_accounting.status=="paid")
	local journal = R.journal(recovered,D.Ports.Ports,{guild_accounting={name="길드 장부"}})
	check("개인 저널에는 확인된 첫 연구·항구·후원금만 있고 내부 식별자 없다",
		#journal==1 and journal[1].year==1517 and journal[1].coins==45
		and journal[1].campaignId==nil and journal[1].userId==nil and journal[1].studyId==nil)

	local w=ready("amsterdam",0)
	w.discovered.nav_lead_line,w.reported.nav_lead_line=true,true
	check("바헤나르 원문 연대는 유지: 1517년에 정밀 해도 첫 기록 불가",
		not Study(w,{cardId=charts}) and not receipts(w,"navigation_charts"))
	w.day=(1584-1517)*365
	check("1584년 암스테르담 실서재 연구가 정밀 해도 미결 기록 1개만 생성",
		Study(w,{cardId=charts}) and w.discovered[charts] and receipts(w,"navigation_charts") and not receipts(w,"guild_accounting"))
	local held=ready("venice",0)
	held.discovered[pacioli]=true
	held.cardOrigins[pacioli]={method="research",portId="venice",day=0}
	check("과거 소유한 자료는 공부 버튼 재호출·옛 세이브로 새 최초권 등록 불가",
		not Study(held,{cardId=pacioli}) and not receipts(S.State.sanitize(S.State.serialize(held)),"guild_accounting"))
end

require("./player_snapshot_receipts")(D, S.State, check)

print(string.format("저장 호환 테스트: 통과 %d, 실패 %d", passed, failed))
if failed > 0 then error("저장 호환 테스트 실패") end

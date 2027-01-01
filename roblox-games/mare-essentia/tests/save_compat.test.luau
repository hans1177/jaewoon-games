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

-- Charged tavern boxes use the real server actions and the real save round-trip.
do
	local chest, cards = D.Quests.BattleChest, D.CardBook
	local low = { rng = function() return 0 end }
	local function state()
		local s: any = S.State.new("england", 1700)
		s.portId, s.coins = "london", 900
		local book = S.Cardbook.get(s)
		cards.routineState(book)
		return s, book
	end
	local function buy(s, order, ctx)
		return handlers.CardTavern(s, { order=order, tier=1, region="europe" }, ctx or low)
	end
	local function claim(s, box, id, source)
		return handlers.CardRoutineClaim(s, { source=source or "tavern", token=box.token, id=id }, low)
	end
	local function cap(id)
		return if cards.def(id).maxCopies==1 then 1 else 9
	end
	local function capAll(s, pending)
		for _, id in pending.ids do
			if cards.def(id) then s.cardbook.owned[id] = cap(id) end
		end
	end

	local s, book = state()
	local before = S.State.serialize(s)
	local charged = buy(s, 1)
	local paid = s.stats.tavernTierBox
	check("주점: 실제 결제액·같은 주문·같은 토큰이 서버 영수증에 고정됨",
		charged and paid and #paid.ids == 3 and s.coins == 720 and paid.payment.amount==180
		and paid.payment.order==paid.order and paid.payment.token==paid.token)
	local pending = S.State.serialize(s)
	local restored = S.State.sanitize(pending)
	local sameOffer = restored.stats.tavernTierBox
	check("주점: 재접속 후 세 후보 순서·토큰·결제 잔액 그대로",
		restored.coins==720 and same(sameOffer,paid) and sameOffer~=paid
		and buy(restored,1,{rng=function() error("already paid must not draw again") end}) and restored.coins==720)
	local shown = S.Cardbook.routineView(restored,restored.cardbook)
	check("주점: 클라이언트 상자 읽기는 결제 증서를 노출하지 않음",
		shown.tavern and same(shown.tavern.ids,paid.ids) and shown.tavern.payment==nil)
	check("주점: 정상 지급 한 장, 동일 토큰 재사용 불가",
		claim(s,paid,paid.ids[1]) and s.cardbook.owned[paid.ids[1]]==1
		and not claim(s,paid,paid.ids[1]) and not buy(s,1))
	-- Simulate the asynchronous datastore capturing a paid snapshot and then
	-- the live player claiming before its callback serializes the record.
	check("주점: 이전 저장 스냅샷은 구매·수령 동작에 오염되지 않음",
		before.stats.tavernTierBox==nil and before.cardbook.routine.tavernOrder==0 and before.coins==900
		and pending.stats.tavernTierBox.token==paid.token and pending.cardbook.owned[paid.ids[1]]==nil
		and pending.cardbook.routine.tavernOrder==1 and pending.coins==720)
	local redeemed = S.State.sanitize(S.State.serialize(s))
	check("주점: 수령 뒤 저장을 복원해도 장수·잔액이 중복되지 않음",
		redeemed.coins==720 and redeemed.cardbook.owned[paid.ids[1]]==1
		and redeemed.stats.tavernTierBox==nil and not claim(redeemed,paid,paid.ids[1]) and not buy(redeemed,1))

	do
		local x = S.State.sanitize(pending)
		local box = x.stats.tavernTierBox
		x.cardbook.owned[box.ids[1]]=cap(box.ids[1])
		check("주점: 한 후보만 한도면 환불 없이 다른 두 장 유지",
			not claim(x,box,box.ids[1]) and x.coins==720 and x.stats.tavernTierBox==box)
		capAll(x,box)
		local catalog = chest.ShopPrices
		chest.ShopPrices = {999,450,1100,2600,6000} -- future displayed amount cannot reprice a receipt
		local refunded = claim(x,box,box.ids[1])
		chest.ShopPrices = catalog
		local after = S.State.sanitize(S.State.serialize(x))
		check("주점: 세 후보 전부 막히면 원래 180코인만 한 번 환불",
			refunded and after.coins==900 and after.stats.tavernTierBox==nil
			and not claim(x,box,box.ids[1]) and not claim(after,box,box.ids[1]) and x.coins==900)
		check("주점: 환불 후에도 같은 주문 재청구 불가, 다음 주문만 유효", not buy(after,1))
	end

	do
		local x = S.State.sanitize(pending)
		local box = x.stats.tavernTierBox
		capAll(x,box)
		x.coins=1000000000
		check("주점: 저장 상한을 넘기는 부분 환불 대신 영수증 유지", not claim(x,box,box.ids[1])
			and x.coins==1000000000 and x.stats.tavernTierBox==box)
		x.coins-=180
		check("주점: 상한 여유가 생기면 정확한 환불 가능", claim(x,box,box.ids[1])
			and x.coins==1000000000 and x.stats.tavernTierBox==nil)
	end

	for _, tamper in {
		function(b) b.payment=nil end,
		function(b) b.payment.amount=450 end,
		function(b) b.payment.epoch=91 end,
		function(b) b.payment.token+=1 end,
		function(b) b.payment.order+=1 end,
	} do
		local x=S.State.sanitize(pending)
		tamper(x.stats.tavernTierBox)
		x=S.State.sanitize(S.State.serialize(x))
		local historic=x.stats.tavernTierBox
		capAll(x,historic)
		check("주점: 알 수 없는 과거 결제는 후보를 보관하고 환불액을 추정하지 않음",
			historic and historic.payment==nil and same(historic.ids,paid.ids) and x.coins==720
			and not claim(x,historic,historic.ids[1]) and x.stats.tavernTierBox==historic and x.coins==720)
	end
	do
		local x=S.State.sanitize(pending)
		x.stats.tavernTierBox.payment=nil
		x=S.State.sanitize(S.State.serialize(x))
		local historic=x.stats.tavernTierBox
		check("주점: 결제액 없는 기존 상자도 합법적인 원래 후보는 정상 수령",
			claim(x,historic,historic.ids[1]) and x.coins==720)
	end
	do
		local x=S.State.sanitize(pending)
		local box=x.stats.tavernTierBox
		box.ids[1]="historical_removed_card"
		x=S.State.sanitize(S.State.serialize(x))
		box=x.stats.tavernTierBox
		check("주점: 과거에 삭제된 후보가 있어도 세 선택권·가격 보존, 삭제 후보는 지급 안 함",
			box.ids[1]=="historical_removed_card" and #box.ids==3 and box.payment.amount==180
			and not claim(x,box,box.ids[1]) and x.stats.tavernTierBox==box and x.coins==720)
		capAll(x,box)
		check("주점: 폐기 후보까지 모두 실제 선택 불가일 때만 정확한 환불",
			claim(x,box,box.ids[1]) and x.coins==900)
	end

	-- Current daily boxes share real battle cards with the paid regional box.
	do
		local existing, bk=state()
		local shopPool=chest.pool(D,"europe",true)
		local practicePool=chest.pool(D,bk.faction)
		local commonCards={}
		for id,grade in practicePool do
			if grade==1 and shopPool[id]==1 and cards.practiceRewardEligible(bk,id) then table.insert(commonCards,id) end
		end
		table.sort(commonCards)
		local id=assert(commonCards[1],"no real paid/practice overlap")
		local function aimed(poolForDraw)
			local top={}
			for name,grade in poolForDraw do if grade==1 then table.insert(top,name) end end
			table.sort(top)
			local at=assert(table.find(top,id))
			local rolls=0
			return {rng=function()
				rolls+=1
				return if rolls==2 then (at-0.5)/#top else 0
			end}
		end
		local earned=cards.routineState(bk)
		earned.practiceChests=1
		assert(handlers.CardRoutineOffer(existing,{source="practice"},aimed(practicePool)))
		local truePractice=earned.practice
		assert(truePractice.battleBox and table.find(truePractice.ids,id))
		bk.owned[id]=cap(id)-1
		check("연습·구매 실물 공통 카드: 연습 상자를 먼저 열면 구매가 그 마지막 사본을 쓰지 않음",
			buy(existing,1,aimed(shopPool)) and not table.find(existing.stats.tavernTierBox.ids,id)
			and earned.practice==truePractice and earned.practiceChests==1)

		local other, ob=state()
		assert(buy(other,1,aimed(shopPool)))
		local box=other.stats.tavernTierBox
		assert(table.find(box.ids,id))
		ob.owned[id]=cap(id)-1
		local reserved=cards.routineState(ob)
		reserved.practiceChests=1
		check("연습·구매 실물 공통 카드: 구매 상자를 먼저 열면 새 연습 박스 후보가 해당 사본을 제외",
			handlers.CardRoutineOffer(other,{source="practice"},aimed(practicePool))
			and not table.find(reserved.practice.ids,id) and reserved.practiceChests==1
			and other.stats.tavernTierBox==box)
		reserved.sequence+=1
		reserved.practice={token=reserved.sequence,ids=table.clone(truePractice.ids),faction=ob.faction,battleBox=true}
		local old=reserved.practice
		check("연습·구매 실물 공통 카드: 이전 겹친 연습 신청은 청구에서 막되 상자 토큰은 보존",
			not claim(other,old,id,"practice") and reserved.practice==old and reserved.practiceChests==1
			and claim(other,box,id) and ob.owned[id]==cap(id) and reserved.practice==old)
	end

	-- The current catalogue keeps these pools separate. Use a single old-compatible
	-- overlap row to exercise the actual handlers without altering the live catalogue.
	local _, fixtureBook=state()
	local options={}
	for id in D.BoardingCards.Units do
		if cards.routineEligible(fixtureBook,id) then table.insert(options,id) end
	end
	table.sort(options)
	local common=assert(options[1],"no actual basic card for legacy collision fixture")
	local originalPool=chest.pool
	chest.pool=function(data,region,includeJourney)
		local pool,neutral=originalPool(data,region,includeJourney)
		if data==D and region=="europe" and includeJourney then pool[common]=1 end
		return pool,neutral
	end
	local pool,neutral=chest.pool(D,"europe",true)
	local top={}
	for id,grade in pool do if grade==1 then table.insert(top,id) end end
	table.sort(top)
	local at=assert(table.find(top,common),"legacy fixture not looking at the paid candidates")
	local function ctx()
		local rolls=0
		return {rng=function()
			rolls+=1
			return if rolls==2 then (at-0.5)/#top else 0
		end}
	end
	check("주점 예약 검증용 후보가 동일한 구입·대결 양쪽에 실제로 들어가는 시험",
		table.find(chest.draw(pool,1,ctx().rng,neutral,fixtureBook.owned),common)~=nil)
	do
		local x, bk = state()
		bk.owned[common]=cap(common)-1
		local ledger=cards.routineState(bk)
		ledger.sequence,ledger.duelCredits=1,1
		ledger.duel={token=1,ids={common},faction=bk.faction}
		check("주점: 보관된 대결 선택권의 마지막 사본은 구매 후보에서 제외",
			buy(x,1,ctx()) and not table.find(x.stats.tavernTierBox.ids,common)
			and x.coins==720 and ledger.duelCredits==1 and ledger.duel.ids[1]==common)
	end
	do
		local x,bk=state()
		assert(buy(x,1,ctx()))
		local box=x.stats.tavernTierBox
		assert(table.find(box.ids,common))
		local ledger=cards.routineState(bk)
		ledger.duelCredits=1
		for id in D.BoardingCards.Units do if cards.routineEligible(bk,id) then bk.owned[id]=cap(id) end end
		bk.owned[common]=cap(common)-1
		check("주점: 구매의 마지막 사본은 새 대결 후보에서도 잠금",
			not handlers.CardRoutineOffer(x,{source="duel"},ctx()) and ledger.duel==nil and ledger.duelCredits==1
			and x.stats.tavernTierBox==box)
		ledger.sequence+=1
		ledger.duel={token=ledger.sequence,ids={common},faction=bk.faction}
		local duel=ledger.duel
		check("주점: 예전 저장의 충돌은 청구 시 막고 보상과 토큰 유지",
			not claim(x,duel,common,"duel") and ledger.duel==duel and ledger.duelCredits==1
			and bk.owned[common]==cap(common)-1 and x.stats.tavernTierBox==box)
		-- Clear a different physical slot to resolve the paid choice first.
		local choice=if box.ids[1]==common then box.ids[2] else box.ids[1]
		bk.owned[choice]=0
		check("주점: 다른 구매 후보 선택 후 기존 대결의 같은 토큰을 정상 사용",
			claim(x,box,choice) and claim(x,duel,common,"duel") and ledger.duelCredits==0
			and bk.owned[common]==cap(common) and not claim(x,duel,common,"duel"))
	end
	do
		local x,bk=state()
		assert(buy(x,1,ctx()))
		local box=x.stats.tavernTierBox
		local ledger=cards.routineState(bk)
		bk.owned[common]=cap(common)-1
		ledger.sequence+=1
		ledger.tavern={token=ledger.sequence,order=0,ids={common},faction=bk.faction}
		local legacy=ledger.tavern
		local alternative=if box.ids[1]==common then box.ids[2] else box.ids[1]
		check("주점: 옛 별도 주점 후보도 구매 예약을 뺏지 못하고 구매가 끝나면 수령",
			not claim(x,legacy,common) and ledger.tavern==legacy and claim(x,box,alternative)
			and claim(x,legacy,common) and ledger.tavern==nil and bk.owned[common]==cap(common))
	end
	do
		local x,bk=state()
		assert(buy(x,1,ctx()))
		local box=x.stats.tavernTierBox
		local ledger=cards.routineState(bk)
		ledger.tavern={token=box.token,order=box.order,ids={common},faction=bk.faction}
		local restoredCollision=S.State.sanitize(S.State.serialize(x))
		local stable=restoredCollision.stats.tavernTierBox
		check("주점: 같은 주문의 옛 중복 표기보다 실제 결제·세 후보 우선, 이중 지급 없음",
			stable and same(stable,box) and restoredCollision.cardbook.routine.tavern==nil
			and claim(restoredCollision,stable,common) and not claim(restoredCollision,stable,common)
			and restoredCollision.cardbook.owned[common]==1)
	end
	chest.pool=originalPool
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

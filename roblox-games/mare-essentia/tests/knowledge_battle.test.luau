--!nonstrict
-- 지식 카드 = 전투 카드 규칙 시험 (logic.test 가 타입 검사 한도에 가까워 따로 둔다)
local KC = require("./Shared/KnowledgeCards")
local BC = require("./Shared/BoardingCards")
local CB = require("./Shared/CardBook")
local KB = require("./Shared/KnowledgeBattle")

local D: { [string]: any } = {
	Ports = require("./Shared/Ports"),
	AssetIds = require("./Shared/AssetIds"),
	PortEras = require("./Shared/PortEras"),
	SeaCards = require("./Shared/SeaCards"),
	Ships = require("./Shared/Ships"),
	CultureRegions = require("./Shared/CultureRegions"),
	Tech = require("./Shared/Tech"),
	Skills = require("./Shared/Skills"),
	Weapons = require("./Shared/Weapons"),
	Cards = require("./Shared/KnowledgeCards"),
	Sites = require("./Shared/Sites"),
	Scholars = require("./Shared/Scholars"),
	Quests = require("./Shared/Quests"),
	TradeMath = require("./Shared/TradeMath"),
	Careers = require("./Shared/Careers"),
	Voyage = require("./Shared/Voyage"),
	Combat = require("./Shared/Combat"),
	ActionCombat = require("./Shared/ActionCombat"),
	BoardingCards = require("./Shared/BoardingCards"),
	CardBook = require("./Shared/CardBook"),
	Bosses = require("./Shared/Bosses"),
	Specialties = require("./Shared/Specialties"),
	Rings = require("./Shared/Rings"),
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
	HistoryEvents = require("./Shared/HistoryEvents"),
	WorldChronicle = require("./Shared/WorldChronicle"),
	KnowledgeTaxonomy = require("./Shared/KnowledgeTaxonomy"),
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
-- 서비스 등록 경계에서 이종 모듈 사전의 구조적 타입 확장을 제한한다. 기존 검사와 런타임 값은 유지한다.
local Registry = (require("./Services/Registry") :: (any) -> any)(D)
local S = Registry.S
local ctx = { rng = math.random, market = S.MarketClass.new() }
local pass, fail = 0, 0
local function check(name, ok)
	if ok then pass += 1 else fail += 1 print("FAIL: " .. name) end
end


-- [팔룬 안전 진입] 기존 서버 예보가 생성한 세계 날짜를 사용한다.
-- 공유 응답은 진짜 경제 스냅샷으로 만들고, 수위·침수 판정을 직접 주입하지 않는다.
do
	local function checkMineHydrology()
		local E, H = D.Economy, Registry.handlers
		local Mine = require("./Shared/MineHydrology")
		local w = E.newWorld({ seed = 20308, year = 1650 })
		local wetEdge, clearEdge, prior
		for day = 1, 47 do
			E.step(w)
			local v = E.mineHydrologyView(w, "falun_mine")
			if day == 30 then check("광산: 처음 30일은 기존 경로 그대로", v == nil) end
			if day == 42 then prior = E.snapshot(w) end
			if not wetEdge and v and v.status == "closed" then wetEdge = E.snapshot(w) end
			if not clearEdge and v and v.status == "reopened" then clearEdge = E.snapshot(w) end
		end
		check("광산: 기존 스톡홀름 예보에서 실제 첫 진입 제한과 수위 회복이 발생",
			wetEdge and wetEdge.day == 43 and clearEdge and clearEdge.day == 46
				and D.Voyage.weather(42, "stockholm").id == "storm" and D.Voyage.weather(43, "stockholm").id == "rain")
		if not prior or not wetEdge or not clearEdge then return end
		local predicted = Mine.advance(wetEdge.mineHydrology, wetEdge.day)
		check("광산: 같은 날 재생은 같은 수위, 대상 외 스톡홀름 철광은 범위 밖",
			predicted.index == wetEdge.mineHydrology.index and predicted.started == wetEdge.mineHydrology.started
				and E.mineHydrologyView(wetEdge, "stockholm_mine") == nil)
		local old = table.clone(wetEdge)
		old.mineHydrology = nil
		local oldLoaded = E.restoreWorld(old)
		check("광산: 이전 세계 저장은 과거 침수를 소급하지 않고 열린 채 관측 시작",
			oldLoaded and oldLoaded.mineHydrology.baseline == old.day and E.mineHydrologyView(oldLoaded, "falun_mine") == nil)
		local damaged = table.clone(wetEdge)
		damaged.mineHydrology = table.clone(wetEdge.mineHydrology)
		damaged.mineHydrology.index = 100000
		check("광산: 비정상 수위 스냅샷은 진입 금지로 복원되지 않음",
			E.mineHydrologyView(E.restoreWorld(damaged), "falun_mine") == nil)
		check("광산: 팔룬의 발견 기록을 스톡홀름 구리 생산으로 합성하지 않음",
			w.towns.stockholm.produces.copper == nil and w.towns.stockholm.produces.iron == true
				and table.find(D.Ports.Ports.stockholm.demands, "copper") ~= nil)
		local row = E.CIVIL_TECH_BY_ID.steam_pumping
		local pumpTown = E.restoreWorld(prior).towns.edinburgh
		pumpTown.stage, pumpTown.treasury, pumpTown.tech.craft, pumpTown.civTech.glassmaking = 3, 800, 1.5, true
		local fuelBefore = pumpTown.stock.coal
		check("광산: 기존 도시 증기기관 채택은 장부 공예이며 연료 가동·수위를 만들지 않음",
			row.since == 1712 and E.adoptTechnologies(pumpTown, nil, "steam_pumping") == 1
				and pumpTown.stock.coal == fuelBefore and E.mineHydrologyView(wetEdge, "falun_mine").status == "closed")
		local originalAssets = D.AssetIds
		D.AssetIds = require("./Shared/AssetIds")
		local econ = S.Econ
		local function captain()
			local st = S.State.new("sweden", 1650)
			st.portId, st.ship.supplies, st.careers.adventure.level = "stockholm", 150, 5
			return st
		end
		local continuing, visitor = captain(), captain()
		local shared
		local store = { GetAsync = function() return shared end }
		local function committed(snapshot, revision)
			shared = table.clone(snapshot)
			shared.revision = revision
			econ.reset()
			econ.bindStore(store, "native-mine-check")
			econ.town(visitor, "stockholm")
		end
		committed(prior, 1)
		local ok, _, entry = H.FieldPracticeBegin(continuing, { siteId = "falun_mine" }, ctx)
		check("광산: 최초 비침수 날짜에 일반 탐험 등록 성공", ok and type(entry) == "number")
		committed(wetEdge, 2)
		local retained, _, retry = H.FieldPracticeBegin(continuing, { siteId = "falun_mine" }, ctx)
		local allowed, reason = H.FieldPracticeBegin(visitor, { siteId = "falun_mine" }, ctx)
		local quickAllowed = H.Explore(visitor, { siteId = "falun_mine" }, ctx)
		local find
		for _, v in S.View.build(visitor, ctx).sites do if v.id == "falun_mine" then find = v; break end end
		check("광산: 접수된 기존 탐험 재요청은 같은 입장 ID, 신규 클릭과 대체 탐험 요청은 차단",
			retained and retry == entry and not allowed and reason:find("잠시", 1, true) and not quickAllowed
				and find and not find.unlocked and find.floodState == "closed")
		local evidence = "min_falun_copper"
		local checked = H.FieldCheckpoint(continuing, { siteId = "falun_mine", runId = entry, stage = 1, observedCardId = evidence })
		local restored = S.State.sanitize(S.State.serialize(continuing))
		local resumed, _, resumedId = H.FieldPracticeBegin(restored, { siteId = "falun_mine" }, ctx)
		local finished = resumed and H.FieldCheckpoint(restored, { siteId = "falun_mine", runId = resumedId, stage = 2, observedCardId = evidence })
			and H.FieldCheckpoint(restored, { siteId = "falun_mine", runId = resumedId, stage = 3, observedCardId = evidence })
			and H.FieldPracticeCommit(restored, { siteId = "falun_mine", runId = resumedId, hits = {} }, ctx)
			and H.Explore(restored, { siteId = "falun_mine", runId = resumedId, fieldCheckpoint = true },
				{ rng = function() return 0 end, market = ctx.market })
		check("광산: 침수 중 재접속해도 서버가 이미 받은 첫 구역 이어받아 정상 귀환·1회 발견",
			checked and finished and restored.discovered[evidence] and restored.stats.explored == 1)
		check("광산: 다른 스톡홀름 철광 탐험은 같은 날에도 이용 가능",
			H.FieldPracticeBegin(captain(), { siteId = "stockholm_mine" }, ctx))
		D.AssetIds = {}
		check("광산: 해당 모델을 확인할 수 없는 빌드는 기존 입장 유지",
			H.FieldPracticeBegin(captain(), { siteId = "falun_mine" }, ctx))
		D.AssetIds = require("./Shared/AssetIds")
		committed(clearEdge, 3)
		local openRows = S.View.build(visitor, ctx).sites
		local opened
		for _, viewRow in openRows do if viewRow.id == "falun_mine" then opened = viewRow end end
		check("광산: 실제 수위 회복을 공유 저장에서 다시 불러오면 기존 일반 탐험 재개",
			opened and opened.unlocked and opened.floodState == "reopened"
				and H.FieldPracticeBegin(visitor, { siteId = "falun_mine" }, ctx))
		econ.reset()
		econ.bindStore(nil)
		check("광산: 공유 저장을 확인하지 못한 모드에서 원래 탐험은 막지 않음",
			econ.mineHydrology("falun_mine") == nil
				and H.FieldPracticeBegin(captain(), { siteId = "falun_mine" }, ctx))
		D.AssetIds = originalAssets
	end
	checkMineHydrology()
end

-- [탐험 저장] 기존 서비스의 실제 시작·단계 접수·세이브 복원·최종 보상을 연결한다.
do
	local st = S.State.new("england", 1700)
	local site, cardId
	st.careers.adventure.level = 30
	for _, candidate in D.Sites.Sites do
		st.portId = candidate.portId
		if candidate.days >= 2 and not S.Discovery.siteBlockReason(st, candidate) then
			for _, id in candidate.pool do
				if not st.discovered[id] and not S.Discovery.cardBlockReason(st, D.Cards.ById[id]) then site, cardId = candidate, id break end
			end
		end
		if site then break end
	end
	check("탐험 구역 저장: 유효한 다단계 탐험지", site ~= nil and cardId ~= nil)
	if site and cardId then
		st.ship.supplies = 10000
		local H = Registry.handlers
		local began, _, runId, encounter = H.FieldPracticeBegin(st, { siteId = site.id })
		check("탐험 구역 저장: 입장", began == true and type(runId) == "number")
		local expectedEnemies, expectedBosses = D.ActionCombat.fieldEnemyCounts(site.minLevel)
		check("탐험 구역 저장: 서버 편성", encounter ~= nil and encounter.enemyCount == expectedEnemies and encounter.bossCount == expectedBosses and encounter.bossMaxHp == D.ActionCombat.fieldEnemyMaxHp("boss"))
		check("탐험 구역 저장: 단계 건너뛰기 거부", H.FieldCheckpoint(st, { siteId = site.id, runId = runId, stage = 2, observedCardId = cardId }) == false)
		check("탐험 구역 저장: 1단계", H.FieldCheckpoint(st, { siteId = site.id, runId = runId, stage = 1, observedCardId = cardId }) == true)
		check("탐험 구역 저장: 재전송 멱등", H.FieldCheckpoint(st, { siteId = site.id, runId = runId, stage = 1, observedCardId = cardId }) == true)
		check("탐험 구역 저장: 중간 보상 거부", H.Explore(st, { siteId = site.id, fieldCheckpoint = true, runId = runId }, ctx) == false and st.stats.explored == 0)
		local loaded = S.State.sanitize(S.State.serialize(st))
		local cp = loaded and S.Discovery.checkpointOf(loaded, site)
		check("탐험 구역 저장: 세이브 왕복", cp and cp.stage == 1 and cp.cardId == cardId)
		if loaded and cp then
			loaded.ship.supplies = 10000
			local resumed, _, resumedId = H.FieldPracticeBegin(loaded, { siteId = site.id })
			check("탐험 구역 저장: 재입장", resumed == true and resumedId ~= runId)
			check("탐험 구역 저장: 이전 장면 단계 거부", H.FieldCheckpoint(loaded, { siteId = site.id, runId = runId, stage = 2, observedCardId = cardId }) == false)
			check("탐험 구역 저장: 이전 장면 정산 거부", H.FieldPracticeCommit(loaded, { siteId = site.id, runId = runId, hits = {} }) == false)
			for stage = 2, math.clamp(site.days, 1, 3) do
				check("탐험 구역 저장: 후속 단계 " .. stage, H.FieldCheckpoint(loaded, { siteId = site.id, runId = resumedId, stage = stage, observedCardId = cardId }) == true)
			end
			check("탐험 구역 저장: 이전 장면 귀환 거부", H.Explore(loaded, { siteId = site.id, fieldCheckpoint = true, runId = runId }, ctx) == false)
			check("탐험 구역 저장: 숙련 정산", H.FieldPracticeCommit(loaded, { siteId = site.id, runId = resumedId, hits = {} }) == true)
			check("탐험 구역 저장: 숙련 중복 정산 거부", H.FieldPracticeCommit(loaded, { siteId = site.id, runId = resumedId, hits = {} }) == false)
			check("탐험 구역 저장: 최종 정산", H.Explore(loaded, { siteId = site.id, fieldCheckpoint = true, runId = resumedId }, ctx) == true)
			check("탐험 구역 저장: 중복 정산 차단", H.Explore(loaded, { siteId = site.id, fieldCheckpoint = true, runId = resumedId }, ctx) == false and loaded.stats.explored == 1)
		end
	end
end

local allOk, heroes, legend, melee, ranged, cannon, specials = true, 0, 0, 0, 0, 0, 0
for _, c in KC.Cards do
	local d = BC.Units[c.id] or BC.Specials[c.id]
	if not d or not d.knowledge or d.name ~= c.name then allOk = false continue end
	if d.hero then heroes += 1 end
	if c.rarity == "Legendary" then legend += 1 end
	if BC.Specials[c.id] then specials += 1 end
	if d.row == "melee" then melee += 1 elseif d.row == "ranged" then ranged += 1 elseif d.row == "cannon" then cannon += 1 end
end
check("지식=전투: 모든 도감 카드가 전투 카드", allOk and #KC.Cards >= 700)
check("지식=전투: 전설 카드는 영웅", heroes == legend and legend > 0)
check("지식=전투: 세 줄이 모두 있다", melee > 50 and ranged > 50 and cannon > 20)
check("지식=전투: 즉시 효과 카드가 있다", specials > 5)
-- 규칙은 결정적이다: 같은 카드는 늘 같은 능력
local u1, s1 = KB.derive({ scorch = "a", wind = "a", clear = "a", horn = "a", decoy = "a" })
local sample = KC.Cards[10].id
local d1 = u1[sample] or s1[sample]
local d2 = BC.Units[sample] or BC.Specials[sample]
check("지식=전투: 능력이 결정적", d1.power == d2.power and d1.row == d2.row)
-- 보상은 지식 카드이고, 가진 카드는 되도록 피한다
local book = CB.new("europe")
for _, id in CB.practiceDeckIds("europe") do CB.grant(book, id, 1) end -- 이미 소장한 계정 시험 자료
local seed = 1
local function r() seed = (seed * 1103515245 + 12345) % 2147483648 return seed / 2147483648 end
local newOnes = 0
for _ = 1, 20 do
	local id = CB.drop(book, "quest", r, "Astronomy")
	if BC.Units[id] and BC.Units[id].knowledge or BC.Specials[id] and BC.Specials[id].knowledge then newOnes += 1 end
end
check("지식=전투: 보상은 카드(지식·대륙·미지의 땅)이고 지식 카드도 나온다", newOnes >= 1)
check("지식=전투: 보상 후에도 덱이 유효", CB.validateDeck(book, CB.deckIds(book, "europe")))
local ids = CB.offer(book, "chest", r, nil, nil)
check("지식=전투: 3장 중 고르기", #ids == 3 and BC.Units[ids[1]] ~= nil or BC.Specials[ids[1]] ~= nil)

-- 해전 카드 지원: 덱의 지식 카드가 자동으로 거든다
do
	local stN = S.State.new("england", 1700)
	for _, id in CB.practiceDeckIds("europe") do CB.grant(S.Cardbook.get(stN), id, 1) end
	local sup = S.Cardbook.navalSupport(stN)
	check("해전 카드 지원: 실제 소장 덱의 효과", sup.meleeMult > 0 and sup.cannonMult > 0 and #sup.lines >= 2)
	local f0 = S.Battle.playerFighter(stN)
	check("해전 카드 지원: 전투 능력에 반영", f0.meleeMult >= 1 + sup.meleeMult - 1e-9 and f0.cannonMult >= 1 + sup.cannonMult - 1e-9 and f0.cardSupport ~= nil)
	local cb = S.Cardbook.get(stN)
	for _, c in KC.Cards do
		if c.field == "Navigation" or c.field == "Medicine" then cb.owned[c.id] = 1 end
	end
	cb.deck = nil
	local sup2 = S.Cardbook.navalSupport(stN)
	check("해전 카드 지원: 상한을 넘지 않는다", sup2.cannonMult <= 0.12 and sup2.meleeMult <= 0.12 and sup2.medic <= 0.5 and sup2.speed <= 2)
	check("해전 카드 지원: 화면용 설명이 있다", #S.View.build(stN, ctx).navalSupport == #sup2.lines)
end


-- 응급 수리: 조선소 없는 항구에서도 선체 60%까지 (비용 2배), 조선소에서는 전부
do
	local stR = S.State.new("england", 1700)
	local view0 = S.View.build(stR, ctx)
	local noYardPort, yardPort
	for id, p in D.Ports.Ports do
		if p.shipyard then yardPort = yardPort or id else noYardPort = noYardPort or id end
	end
	check("응급 수리: 조선소 없는 항구 존재", noYardPort ~= nil)
	if noYardPort then
		stR.portId = noYardPort
		stR.coins = 100000
		local def = S.State.shipDef(stR)
		stR.ship.hull = 1
		local v = S.View.build(stR, ctx)
		check("응급 수리: 화면에 응급 표시", v.shipyard.field == true and v.shipyard.missing == math.floor(def.hull * 0.6) - 1 and v.shipyard.fullMissing == def.hull - 1)
		check("응급 수리: 가까운 조선소 안내", v.nearestYard ~= nil and v.nearestYard.name ~= nil)
		local ok = Registry.handlers.Repair(stR, {}, ctx)
		check("응급 수리: 60%까지만 수리", ok and stR.ship.hull == math.floor(def.hull * 0.6))
		local again = Registry.handlers.Repair(stR, {}, ctx)
		check("응급 수리: 더는 안 된다", not again)
	end
end


-- 시세 수첩: 직접 거래한 항구의 팔값은 동료 없이도 비교 목록에 나온다
do
	local stP = S.State.new("england", 1700)
	stP.coins = 100000
	local first = stP.portId
	Registry.handlers.Buy(stP, { goodId = "wool", amount = 1 }, ctx)
	check("시세 수첩: 거래하면 기록", stP.priceBook and stP.priceBook.wool and stP.priceBook.wool[first] ~= nil)
	local other
	for id in D.Ports.Ports do
		if id ~= first then other = id break end
	end
	stP.portId = other
	local v = S.View.build(stP, ctx)
	local hasWool = false
	for _, g in v.goods do
		if g.id == "wool" then hasWool = true end
	end
	if hasWool and (v.intel or 0) < 1 then
		check("시세 수첩: 동료 없이 기억한 항구 표시", v.compare.wool ~= nil and v.compare.wool[1].memory == true)
	else
		check("시세 수첩: (해당 항구에 양모 없음 또는 동료 있음) 건너뜀", true)
	end
end


-- 주점 카드 대결: 시드를 받고, 엉터리 기록은 거부된다
do
	local stD = S.State.new("england", 1700)
	local noGift = S.Cardbook.get(stD)
	local rankedAllowed = Registry.handlers.CardDuelStart(stD, {}, ctx)
	for _, id in CB.practiceDeckIds("europe") do CB.grant(noGift, id, 1) end
	S.View.build(stD, ctx)
	local okS = Registry.handlers.CardDuelStart(stD, {}, ctx)
	local first = S.View.build(stD, ctx).cardbook
	check("카드 대결: 시작하면 시드가 생긴다", not rankedAllowed and okS and type(first.duelSeed) == "number" and type(first.duelId) == "number")
	local empty = { duelId = first.duelId, seed = first.duelSeed, actions = {} }
	local okE = Registry.handlers.CardDuelEnd(stD, empty, ctx)
	check("카드 대결: 빈 기록은 거부", okE == false)
	local okN = Registry.handlers.CardDuelEnd(stD, empty, ctx)
	check("카드 대결: 시드는 한 번만 쓴다", okN == false)
	-- 진짜로 끝까지 두어 본다: 서버와 같은 규칙의 AI 로 내 쪽을 대신 두게 해 승패 기록을 만든다
	Registry.handlers.CardDuelStart(stD, {}, ctx)
	local duel = S.View.build(stD, ctx).cardbook
	local B = D.BoardingCards
	local m = B.build("boarding", duel.duelSeed, { deckCards = duel.duelExtra, faction = duel.duelBook.faction, book = duel.duelBook }, duel.duelFoe or {})
	local acts, guard = {}, 0
	while not m.over and guard < 400 do
		guard += 1
		if m.turn == "foe" then
			B.ai(m, "foe")
		else
			local best = select(2, B.hint(m, "me"))
			if best then
				table.insert(acts, { "p", best })
				B.play(m, "me", best)
			else
				table.insert(acts, { "s" })
				B.pass(m, "me")
			end
		end
	end
	local coinsBefore = stD.coins
	local okW = Registry.handlers.CardDuelEnd(stD, { duelId = duel.duelId, seed = duel.duelSeed, actions = acts }, ctx)
	local result = S.View.build(stD, ctx).cardbook.duelResult
	check("카드 대결: 기록 검증 결과가 승패와 일치", okW and result and result.winner == m.winner)
	local r = CB.routineState(noGift)
	check("카드 대결: 새 보상은 보류", r.duelCredits == 0 and not r.duel and r.rounds == 0 and stD.coins == coinsBefore)
end


-- 연습전: 기본 덱(새 지식 카드)만으로 이길 수 있다
do
	local stQ = S.State.new("england", 1700)
	local pb = S.Cardbook.practiceBook(stQ)
	local allKnowledge = #pb.ids >= 25
	for _, id in pb.ids do
		local d = D.BoardingCards.Units[id] or D.BoardingCards.Specials[id]
		if not d then allKnowledge = false end
	end
	check("연습전: 기본 덱은 25장 이상 유효한 카드", allKnowledge)
	local B = D.BoardingCards
	-- All identifiers and UTC times here are synthetic test fixtures, never live
	-- game values. Build the same served round the existing practice button sees.
	local serial, wantedSeed = 0, 51
	local now = math.floor(os.time() / 86400) * 86400 + 3600
	local proofCtx = table.clone(ctx)
	proofCtx.practiceTime = function() return now end
	proofCtx.practiceMatchId = function()
		serial += 1
		return string.format("f0000000-0000-4000-8000-%012d", serial)
	end
	proofCtx.rng = function() return (wantedSeed - 0.5) / 2147483645 end
	local function issue(state)
		local ok, why = Registry.handlers.CardPracticeStart(state, {}, proofCtx)
		assert(ok, why)
		local served = S.Cardbook.practiceView(state, proofCtx)
		assert(served and served.book and served.seed == wantedSeed, "issue did not expose the server loaner")
		return served
	end
	local function victoryFor(round)
		local same = true
		for strategy = 1, 4 do
			local config = { faction = round.book.faction, book = round.book }
			local m = B.build("boarding", round.seed, config, {})
			local moves, guard = {}, 0
			while not m.over and guard < 400 do
				guard += 1
				if m.turn == "foe" then
					B.ai(m, "foe")
				elseif (strategy == 3 or strategy == 4) and not m.leaderUsed.me and not m.passed.foe then
					local ok, _, _, action = B.useLeader(m, "me")
					if ok and action then table.insert(moves, action) end
				elseif strategy == 2 or strategy == 3 then
					local ok, _, _, action = B.ai(m, "me")
					if ok and action then table.insert(moves, action) end
				elseif m.passed.foe and B.total(m, "me") > B.total(m, "foe") then
					table.insert(moves, { "s" })
					B.pass(m, "me")
				else
					local best = select(2, B.hint(m, "me"))
					if best then table.insert(moves, { "p", best }) B.play(m, "me", best)
					else table.insert(moves, { "s" }) B.pass(m, "me") end
				end
			end
			local replay = B.replay("boarding", round.seed, config, {}, moves)
			same = same and replay ~= nil and replay.winner == m.winner
			if replay and replay.winner == "me" then return moves, same end
		end
		return nil, same
	end
	local round = issue(stQ)
	local sameRound = issue(stQ)
	local shown = S.View.build(stQ, proofCtx).cardbook.practiceMatch
	check("연습전: 기존 버튼이 받을 서버 발급 경기와 덱, 재요청해도 같은 시작",
		shown and shown.id == round.id and shown.seed == round.seed and sameRound.id == round.id and serial == 1)
	local winActions, verified = victoryFor(round)
	check("연습전: 서버 판정이 시뮬레이션과 일치", verified)
	assert(winActions, "검증된 승리 기록이 없음")
	local unrelated = S.State.new("england", 1700)
	check("연습전: 발급 실패와 다른 참가자 기록은 서버 보상이 없음",
		not Registry.handlers.CardPracticeStart(unrelated, {}, { practiceMatchId = function() error("unavailable") end })
		and not Registry.handlers.CardPractice(unrelated, { matchId = round.id, actions = winActions }, proofCtx))
	local ownRound = issue(unrelated)
	check("연습전: 다른 참가자의 증서로 제출해도 내 경기·보상은 그대로",
		not Registry.handlers.CardPractice(unrelated, { matchId = round.id, actions = winActions }, proofCtx)
		and S.Cardbook.practiceView(unrelated, proofCtx).id == ownRound.id
		and CB.routineState(S.Cardbook.get(unrelated)).practiceChests == 0)
	-- Let genuine engine turns resolve against only passes in a separate contest.
	local loss = B.build("boarding", ownRound.seed, { book = ownRound.book, faction = ownRound.book.faction }, {})
	local passes = {}
	for _ = 1, 400 do
		if loss.over then break end
		if loss.turn == "foe" then B.ai(loss, "foe")
		else table.insert(passes, { "s" }); B.pass(loss, "me") end
	end
	local lost = Registry.handlers.CardPractice(unrelated, { matchId = ownRound.id, actions = passes }, proofCtx)
	local _, lostVerdict = S.Cardbook.practiceView(unrelated, proofCtx)
	check("연습전: 실제 패배는 표시되지만 상자·입문 완료는 없음",
		not lost and lostVerdict and lostVerdict.winner == "foe" and CB.routineState(unrelated.cardbook).practiceChests == 0
		and not unrelated.cardbook.practiceDone)
	check("연습전: 경기 증서 없이 기록만 보내도 진행·보상이 없음",
		not Registry.handlers.CardPractice(stQ, { actions = winActions }, proofCtx)
		and not S.Cardbook.get(stQ).practiceDone and S.Cardbook.practiceView(stQ, proofCtx).id == round.id)
	local won = Registry.handlers.CardPractice(stQ, { matchId = round.id, actions = winActions }, proofCtx)
	local cardbook = S.Cardbook.get(stQ)
	local daily = CB.routineState(cardbook)
	local active, result = S.Cardbook.practiceView(stQ, proofCtx)
	check("연습전: 정본 대여 덱의 서버 승리와 봉인 상자 한 개만 확인",
		won and not active and result.winner == "me" and cardbook.practiceDone
		and daily.practiceChests == 1 and daily.practice == nil and next(cardbook.owned) == nil)
	check("연습전: 이미 소비된 경기 재전송 금지",
		not Registry.handlers.CardPractice(stQ, { matchId = round.id, actions = winActions }, proofCtx) and daily.practiceChests == 1)

	local rejoined = S.State.sanitize(S.State.serialize(stQ))
	local persisted = S.Cardbook.get(rejoined)
	local ledger = CB.routineState(persisted)
	check("연습전: 저장 후 같은 날 중복 방지", ledger.practiceChests == 1 and S.Cardbook.routineView(rejoined, persisted).practiceEarnedToday)
	check("연습전: 재접속에 지난 경기 발급 증서는 이어지지 않음",
		not Registry.handlers.CardPractice(rejoined, { matchId = round.id, actions = winActions }, proofCtx) and ledger.practiceChests == 1)
	local twice = issue(rejoined)
	check("연습전: 같은 날 다른 개별 경기에서 다시 이겨도 추가 없음",
		Registry.handlers.CardPractice(rejoined, { matchId = twice.id, actions = winActions }, proofCtx) and ledger.practiceChests == 1)
	local yesterday = issue(rejoined)
	now += 86400
	check("연습전: 실제 UTC 자정을 넘긴 기록은 새 날짜 보상으로 이어지지 않음",
		not S.Cardbook.practiceView(rejoined, proofCtx)
		and not Registry.handlers.CardPractice(rejoined, { matchId = yesterday.id, actions = winActions }, proofCtx)
		and ledger.practiceChests == 1)
	wantedSeed = 52
	local bad = issue(rejoined)
	check("연습전: 미완료 기록은 일회 증서를 소비하되 상자를 주지 않음",
		not Registry.handlers.CardPractice(rejoined, { matchId = bad.id, actions = {} }, proofCtx)
		and not S.Cardbook.practiceView(rejoined, proofCtx) and ledger.practiceChests == 1)
	local malformed = issue(rejoined)
	check("연습전: 기록 형식이 맞지 않으면 검증 실패이며 새 상자가 없음",
		not Registry.handlers.CardPractice(rejoined, { matchId = malformed.id, actions = { { "p", 0 }, { "s" } } }, proofCtx)
		and not S.Cardbook.practiceView(rejoined, proofCtx) and ledger.practiceChests == 1)
	local fresh = issue(rejoined)
	local freshActions = victoryFor(fresh)
	assert(freshActions, "다음 날의 실제 대여 덱 승리 기록이 없음")
	check("연습전: 다음 날 새 경기 승리로 미개봉 상자 누적",
		fresh.id ~= yesterday.id and fresh.seed ~= yesterday.seed
		and Registry.handlers.CardPractice(rejoined, { matchId = fresh.id, actions = freshActions }, proofCtx)
		and ledger.practiceChests == 2 and ledger.practice == nil)
	local opened = Registry.handlers.CardRoutineOffer(rejoined, { source = "practice" }, ctx)
	local offer = ledger.practice
	local battleOnly = opened and offer and #offer.ids == 3 and next(persisted.owned) == nil
	local neutralLow = false
	for _, id in (offer and offer.ids) or {} do
		battleOnly = battleOnly and CB.def(id) and not CB.def(id).knowledge
		local grade = B.collectionRarity(id)
		neutralLow = neutralLow or (B.isNeutralCard(id) and (grade == "Common" or grade == "Uncommon"))
	end
	check("연습전: 배틀 카드 후보만 세 장, 일반 상자는 낮은 중립 포함", battleOnly == true and neutralLow)
	if not offer then error("연습전 상자를 열 수 없음") end
	local reloadedOpen = S.State.sanitize(S.State.serialize(rejoined))
	local openedLedger = CB.routineState(S.Cardbook.get(reloadedOpen))
	local reopened = Registry.handlers.CardRoutineOffer(reloadedOpen, { source = "practice" }, ctx)
	check("연습전: 열린 상자는 재접속·재요청으로 바뀌지 않음", reopened and openedLedger.practice.token == offer.token
		and table.concat(openedLedger.practice.ids, ",") == table.concat(offer.ids, ","))
	local claim = { source = "practice", token = offer.token, id = offer.ids[1] }
	local took = Registry.handlers.CardRoutineClaim(reloadedOpen, claim, ctx)
	local repeated = Registry.handlers.CardRoutineClaim(reloadedOpen, claim, ctx)
	check("연습전: 선택한 한 장만 지급되고 상자 한 개 소모", took and not repeated and openedLedger.practiceChests == 1
		and openedLedger.practice == nil and reloadedOpen.cardbook.owned[offer.ids[1]] == 1
		and not reloadedOpen.cardbook.owned[offer.ids[2]] and not reloadedOpen.cardbook.owned[offer.ids[3]])
	local migrated = CB.sanitize({ practiceDone = true, routine = { practiceCredit = true } }, persisted.faction)
	check("연습전: 기존 미수령 선택권 보존", migrated.practiceDone and CB.routineState(migrated).practiceChests == 1)
	-- 다른 정상 획득으로 기존 후보의 보유 한도가 찼을 때만 다시 고를 수 있어야 한다.
	local recovered=S.State.sanitize(S.State.serialize(rejoined))
	local recoveredBook=S.Cardbook.get(recovered)
	local recoveredLedger=CB.routineState(recoveredBook)
	local stale=recoveredLedger.practice
	local pool=D.Quests.BattleChest.pool(D,recoveredBook.faction)
	local function highestChoice(offer)
		local grade=0
		for _,id in offer and offer.ids or {} do grade=math.max(grade,pool[id] or 0) end
		return grade
	end
	recoveredBook.owned[stale.ids[1]]=9
	check("연습 상자: 유효한 후보가 한 장이라도 남으면 같은 토큰 보존",
		Registry.handlers.CardRoutineOffer(recovered,{source="practice"},ctx) and recoveredLedger.practice==stale)
	for _,id in stale.ids do recoveredBook.owned[id]=9 end
	local before=recoveredLedger.practiceChests
	local view=S.Cardbook.routineView(recovered,recoveredBook)
	check("연습 상자: 모두 한도라면 불가능한 카드 대신 정당한 미개봉 상자만 표시",not view.practice and view.practiceCredit)
	local openedAgain=Registry.handlers.CardRoutineOffer(recovered,{source="practice"},ctx)
	local replacement=recoveredLedger.practice
	check("연습 상자: 전부 한도일 때만 같은 최고 등급으로 재구성",
		openedAgain and replacement and replacement.token~=stale.token and highestChoice(replacement)==highestChoice(stale)
			and recoveredLedger.practiceChests==before)
	check("연습 상자: 이전 토큰으로 청구할 수 없다",
		not Registry.handlers.CardRoutineClaim(recovered,{source="practice",token=stale.token,id=stale.ids[1]},ctx))
	if replacement then
		local id=replacement.ids[1]
		local copies=recoveredBook.owned[id] or 0
		local claimAgain={source="practice",token=replacement.token,id=id}
		check("연습 상자: 새 유효 후보는 실물 한 장·정당한 상자 한 개만 처리",
			Registry.handlers.CardRoutineClaim(recovered,claimAgain,ctx)
				and not Registry.handlers.CardRoutineClaim(recovered,claimAgain,ctx)
				and recoveredLedger.practiceChests==before-1 and recoveredBook.owned[id]==copies+1)
	end
	local rarePractice=S.State.new("england",1700)
	local rareBook=S.Cardbook.get(rarePractice)
	local rareLedger=CB.routineState(rareBook)
	rareLedger.practiceChests=1
	local highRng={rng=function() return 0.99 end}
	local lowRng={rng=function() return 0 end}
	local highOpened=Registry.handlers.CardRoutineOffer(rarePractice,{source="practice"},highRng)
	local rareOffer=rareLedger.practice
	check("연습 상자: 실제 유럽 카드풀에서 전용 희귀 후보 생성",highOpened and highestChoice(rareOffer)==3)
	if rareOffer then
		for _,id in rareOffer.ids do rareBook.owned[id]=9 end
		local rerolled=Registry.handlers.CardRoutineOffer(rarePractice,{source="practice"},lowRng)
		local kept=rareLedger.practice
		check("연습 상자: 처음 희귀가 나온 상자는 다음 난수가 일반이어도 희귀 유지",
			rerolled and kept.token~=rareOffer.token and highestChoice(kept)==3 and rareLedger.practiceChests==1)
		for id,grade in pool do if grade==3 then rareBook.owned[id]=9 end end
		for _,id in kept.ids do rareBook.owned[id]=9 end
		check("연습 상자: 희귀 후보 부족 시 등급을 내리거나 상자를 소모하지 않음",
			not Registry.handlers.CardRoutineOffer(rarePractice,{source="practice"},lowRng)
				and rareLedger.practice==kept and rareLedger.practiceChests==1)
	end

	local legacyLootState=S.State.new("england",1700)
	local cappedBoss=D.CardBook.BOSS_CARD.kraken
	local otherBoss=D.CardBook.BOSS_CARD.siren
	local legacyBook=CB.sanitize({owned={[cappedBoss]=9},pick={source="boss",ids={cappedBoss,otherBoss}}},"europe")
	legacyLootState.cardbook=legacyBook
	local oldLoot=legacyBook.pick
	check("과거 전리품: 9장 한도 후보는 획득 성공을 표시하거나 전리품을 소모하지 않음",
		not Registry.handlers.CardPick(legacyLootState,{index=1,id=cappedBoss},ctx)
			and legacyBook.pick==oldLoot and legacyBook.owned[cappedBoss]==9 and not legacyBook.owned[otherBoss])
	check("과거 전리품: 잘못된 번호와 카드 조합은 계속 차단",
		not Registry.handlers.CardPick(legacyLootState,{index=1,id=otherBoss},ctx) and legacyBook.pick==oldLoot)
	local legacyClaim={index=2,id=otherBoss}
	check("과거 전리품: 다른 실제 후보 한 장을 선택한 뒤에는 수령 반복 차단",
		Registry.handlers.CardPick(legacyLootState,legacyClaim,ctx) and legacyBook.owned[otherBoss]==1 and legacyBook.pick==nil
			and not Registry.handlers.CardPick(legacyLootState,legacyClaim,ctx))
	local historicState=S.State.new("england",1700)
	historicState.cardbook=CB.sanitize({routine={duelCredits=1}},"europe")
	local historic=CB.routineState(historicState.cardbook)
	local oldDuel=Registry.handlers.CardRoutineOffer(historicState,{source="duel"},ctx) and historic.duel
	check("이전 대결: 미수령 기록에서만 선택권이 열림",oldDuel~=nil)
	if oldDuel then
		for _,id in oldDuel.ids do historicState.cardbook.owned[id]=9 end
		local retry=Registry.handlers.CardRoutineOffer(historicState,{source="duel"},ctx)
		check("이전 대결: 전부 한도인 선택권을 다시 열어도 새 대결 보상은 생기지 않음",
			retry and historic.duel.token~=oldDuel.token and historic.duelCredits==1)
	end
end

-- 실시간 해전: 클라이언트가 직접 싸운 결과를 서버가 가능한 범위인지 확인한다
do
	local function fresh()
		local st = S.State.new("england", 1700)
		Registry.handlers.Hunt(st, {}, ctx)
		return st
	end
	local st1 = fresh()
	local sim = st1.pendingBattle and st1.pendingBattle.sim
	check("실시간 해전: 출격하면 두 배의 능력이 생긴다", sim ~= nil and sim.me.maxHull > 0 and sim.foe.maxHull > 0)
	local lbSim = st1.lastBattle and st1.lastBattle.sim
	check("실시간 해전: 클라이언트에 능력이 전달된다", lbSim ~= nil)
	-- 말이 안 되는 보고: 1초 만에 적을 침몰시켰다
	local okBad = Registry.handlers.NavalResult(st1, { winner = "a", reason = "sunk", elapsed = 1, meHull = sim.me.hull, foeHull = 0, meCrew = sim.me.crew, foeCrew = sim.foe.crew })
	check("실시간 해전: 불가능한 속도의 승리는 거부", okBad == false)
	-- 가능한 보고: 충분한 시간 동안 싸워서 이겼다
	local st2 = fresh()
	local s2 = st2.pendingBattle.sim
	local need = D.Combat.maxHullDamage(s2.me, 600)
	local okGood = false
	if need >= s2.foe.hull then
		okGood = Registry.handlers.NavalResult(st2, { winner = "a", reason = "sunk", elapsed = 600, meHull = math.floor(s2.me.hull * 0.6), foeHull = 0, meCrew = s2.me.crew, foeCrew = s2.foe.crew })
	else
		okGood = true -- 이 배로는 이 적을 포격만으로 못 잡는 설정이면 건너뛴다
	end
	check("실시간 해전: 가능한 승리는 인정", okGood == true)
	-- 접현: 서버가 같은 시드로 다시 돌린 결과를 따른다
	local a3, b3 = table.clone(s2.me), table.clone(s2.foe)
	local direct = D.Combat.board(a3, b3, 1234)
	local again = D.Combat.board(a3, b3, 1234)
	check("실시간 해전: 접현은 같은 시드면 같은 결과", direct.winner == again.winner and direct.a.crew == again.a.crew)
	local st4 = fresh()
	local s4 = st4.pendingBattle.sim
	local ok4 = Registry.handlers.NavalResult(st4, { winner = "a", reason = "boarded", elapsed = 30, meHull = s4.me.hull, foeHull = s4.foe.hull, meCrew = s4.me.crew, foeCrew = s4.foe.crew, board = { seed = 1234, meCrew = s4.me.crew, foeCrew = s4.foe.crew } })
	local want = D.Combat.board(table.clone(s4.me), table.clone(s4.foe), 1234)
	check("실시간 해전: 접현 결과는 서버 계산이 정한다", ok4 == true and st4.pendingBattle.winner == want.winner)
	local again2 = Registry.handlers.NavalResult(st4, { winner = "a", elapsed = 30, meHull = 1, foeHull = 0, meCrew = 1, foeCrew = 1 })
	check("실시간 해전: 같은 해전을 두 번 보고할 수 없다", again2 == false)
end

-- 같은 출격/작전 버튼을 다시 눌러도 이전 해전의 정산이나 새 시작이 일어나지 않는다.
do
	local H = Registry.handlers
	local function ready()
		local st = S.State.new("england", 1700)
		st.careers.battle.level = 10
		st.ship.id = "galleon"
		local ship = S.State.shipDef(st)
		st.ship.hull, st.ship.crew = ship.hull, ship.crew
		return st
	end
	local function reportWin(st)
		local sim = assert(st.pendingBattle and st.pendingBattle.sim)
		return H.NavalResult(st, {
			winner = "a", reason = "sunk", elapsed = 600, meHull = sim.me.hull, foeHull = 0,
			meCrew = sim.me.crew, foeCrew = sim.foe.crew,
		})
	end
	local sortie = ready()
	check("해전 출격: 정상 출격", H.Hunt(sortie, { kind = "pirate" }, ctx) == true)
	local first = assert(sortie.pendingBattle)
	local journal, day, coins, fame = sortie.lastBattle, sortie.day, sortie.coins, sortie.fame
	check("해전 출격: 같은 출격 버튼과 함대전 시작은 보류와 보상을 건드리지 않음",
		not H.Hunt(sortie, { kind = "pirate" }, ctx) and not H.WarStart(sortie, { id = "blockade" }, ctx)
		and sortie.pendingBattle == first and sortie.lastBattle == journal
		and sortie.day == day and sortie.coins == coins and sortie.fame == fame)
	check("해전 출격: 정상 승리 보고를 한 번만 받음", reportWin(sortie) and not reportWin(sortie))
	check("해전 출격: 승리 보고만으로 자동 정산하지 않음", sortie.pendingBattle == first and sortie.coins == coins)
	check("해전 출격: 명시적인 정산은 기존 승리 보상 한 번만 지급",
		H.ResolveBattle(sortie, {}, ctx) and not H.ResolveBattle(sortie, {}, ctx)
		and sortie.pendingBattle == nil and sortie.coins == coins + first.reward.coins
		and sortie.fame == fame + first.reward.fame and sortie.stats.battlesWon == 1)
	check("해전 출격: 정상 정산 후 새 출격 가능",
		H.Hunt(sortie, { kind = "pirate" }, ctx) and sortie.pendingBattle ~= first and sortie.day == day + 1)

	local war = ready()
	check("함대전 시작: 첫 파도만 시작", H.WarStart(war, { id = "blockade" }, ctx) == true)
	local firstWave = assert(war.pendingBattle)
	local warDay, warCoins = war.day, war.coins
	check("함대전 시작: 출격·시작·다음 요청이 첫 파도를 가로채지 않음",
		not H.Hunt(war, { kind = "pirate" }, ctx) and not H.WarStart(war, { id = "blockade" }, ctx)
		and not H.WarNext(war, {}, ctx) and war.pendingBattle == firstWave
		and war.war.wave == 1 and not war.war.next and war.day == warDay and war.coins == warCoins)
	check("함대전 시작: 실제 첫 파도 승리 정산 후에만 다음 파도 진행",
		reportWin(war) and H.ResolveBattle(war, {}, ctx) and war.war.wave == 2 and war.war.next
		and H.WarNext(war, {}, ctx) and not H.WarNext(war, {}, ctx)
		and war.pendingBattle ~= nil and war.pendingBattle ~= firstWave
		and war.day == warDay and war.coins == warCoins + firstWave.reward.coins)
end

-- 보스전도 실시간: 도전하면 정산이 보류되고, 보고가 확인되면 그 결과로 정산한다
do
	local stB = S.State.new("england", 1700)
	stB.careers.battle.level = 10
	stB.ship.id = "galleon"
	local defB = S.State.shipDef(stB)
	stB.ship.hull, stB.ship.crew = defB.hull, defB.crew
	local H = Registry.handlers
	local learned = H.ReadSeaLegend(stB, { bossId = "sea_serpent" })
	stB.ship.supplies = 10000
	local sailed = H.Sail(stB, { portId = "dublin" }, { rng = function() return 1 end, market = ctx.market })
	local coins0 = stB.coins
	local okB = H.ChallengeBoss(stB, { bossId = "sea_serpent", story = true }, ctx)
	local pb = stB.pendingBattle
	check("보스 실시간: 도전하면 정산이 보류된다", learned and sailed and okB == true and pb ~= nil and pb.bossId == "sea_serpent" and pb.sim ~= nil and stB.coins == coins0)
	local simB = pb and pb.sim
	local reportOk = simB and H.NavalResult(stB, { winner = "b", reason = "sunk", elapsed = 120, meHull = 0, foeHull = simB.foe.hull, meCrew = simB.me.crew, foeCrew = simB.foe.crew })
	check("보스 실시간: 패배 보고가 받아들여진다", reportOk == true and stB.pendingBattle and stB.pendingBattle.winner == "b")
	local resolved = H.ResolveBattle(stB, {}, ctx)
	check("보스 실시간: 정산이 끝나면 보류가 풀린다", resolved == true and stB.pendingBattle == nil and stB.stats.battlesLost >= 1)
end

-- 대규모 해전 의뢰(전투 본부): 파도마다 싸우고, 끝까지 이기면 보상, 지면 실패
do
	local stW = S.State.new("england", 1700)
	stW.careers.battle.level = 4
	local coins0 = stW.coins
	local okBlock = Registry.handlers.WarStart(stW, { id = "fleet_decisive" }, ctx)
	check("함대전: 레벨이 모자라면 거부", okBlock == false)
	local okS = Registry.handlers.WarStart(stW, { id = "blockade" }, ctx)
	check("함대전: 시작하면 첫 파도 해전이 열린다", okS == true and stW.war ~= nil and stW.war.wave == 1 and stW.pendingBattle ~= nil)
	check("함대전: 화면 정보에 진행이 보인다", S.View.build(stW, ctx).war ~= nil and #S.View.build(stW, ctx).wars == 10)
	for wave = 1, 3 do
		stW.pendingBattle.winner = "a"
		stW.pendingBattle.reason = "sunk"
		stW.pendingBattle.hull = stW.ship.hull
		stW.pendingBattle.crew = stW.ship.crew
		Registry.handlers.ResolveBattle(stW, {}, ctx)
		if wave < 3 then
			check("함대전: 파도 " .. wave .. " 돌파 뒤 다음 파도 대기", stW.war ~= nil and stW.war.next == true and stW.war.wave == wave + 1)
			local okN = Registry.handlers.WarNext(stW, {}, ctx)
			check("함대전: 다음 파도 시작", okN == true and stW.pendingBattle ~= nil)
		end
	end
	check("함대전: 끝까지 이기면 보상을 받고 작전이 끝난다", stW.war == nil and stW.coins >= coins0 + 900)
	local stL = S.State.new("england", 1700)
	stL.careers.battle.level = 4
	Registry.handlers.WarStart(stL, { id = "blockade" }, ctx)
	stL.pendingBattle.winner = "b"
	stL.pendingBattle.reason = "sunk"
	Registry.handlers.ResolveBattle(stL, {}, ctx)
	check("함대전: 한 파도라도 지면 작전 실패", stL.war == nil)
	local again = Registry.handlers.WarStart(stW, { id = "blockade" }, ctx)
	check("함대전: 완수 직후엔 같은 의뢰를 바로 못 받는다", again == false)
end

-- 독립 보물선 회수 작전: 마지막 적의 나포만 완료로 인정한다.
do
	local blocked = S.State.new("england", 1700)
	blocked.careers.battle.level = 7
	check("보물선: 아바나 외 항구 출격 차단", not Registry.handlers.WarStart(blocked, { id = "treasure_convoy" }, ctx) and blocked.war == nil)
	for _, reason in { "boarded", "surrender", "sunk" } do
		local st = S.State.new("england", 1700)
		st.portId = "havana"
		st.careers.battle.level = 7
		check("보물선: 독립 작전 출격 " .. reason, Registry.handlers.WarStart(st, { id = "treasure_convoy" }, ctx))
		for wave = 1, 3 do
			local pb = st.pendingBattle
			pb.winner, pb.reason = "a", if wave == 3 then reason else "sunk"
			pb.hull, pb.crew = st.ship.hull, st.ship.crew
			local before = st.coins
			local baseReward = if reason ~= "sunk" and wave == 3 then math.floor(pb.reward.coins * 1.5) else pb.reward.coins
			local ok, msg = Registry.handlers.ResolveBattle(st, {}, ctx)
			check("보물선: 정산 " .. reason .. "/" .. wave, ok)
			if wave < 3 then
				check("보물선: 호위함 돌파 " .. reason .. "/" .. wave, st.war and st.war.next and Registry.handlers.WarNext(st, {}, ctx))
			else
				local captured = reason ~= "sunk"
				local clears = st.stats.warClears or {}
				check("보물선: 나포에만 작전 보상 " .. reason, st.war == nil and st.coins - before == baseReward + (if captured then 2200 else 0))
				check("보물선: 독립 완료 기록 " .. reason, (clears.treasure_convoy or 0) == (if captured then 1 else 0) and (clears.new_world or 0) == 0)
				check("보물선: 결과 메시지 " .. reason, string.find(msg, if captured then "은 보물 회수 완료" else "작전 보상 없음", 1, true) ~= nil)
				check("보물선: 중복 정산 차단 " .. reason, not Registry.handlers.ResolveBattle(st, {}, ctx))
			end
		end
	end
end

-- 해역별 함대전: 그 해역 항구에서만 받고, 완수 기록이 해상 연속 퀘스트로 이어진다
do
	local stR = S.State.new("england", 1700)
	stR.careers.battle.level = 4
	stR.portId = "london"
	local okFar = Registry.handlers.WarStart(stR, { id = "war_new_world" }, ctx)
	check("해역 함대전: 다른 해역 항구에서는 못 받는다", okFar == false and stR.war == nil)
	local okHere = Registry.handlers.WarStart(stR, { id = "war_europe" }, ctx)
	check("해역 함대전: 그 해역 항구에서는 시작된다", okHere == true and stR.war ~= nil)
	for wave = 1, 3 do
		stR.pendingBattle.winner = "a"
		stR.pendingBattle.reason = "sunk"
		stR.pendingBattle.hull = stR.ship.hull
		stR.pendingBattle.crew = stR.ship.crew
		Registry.handlers.ResolveBattle(stR, {}, ctx)
		if wave < 3 then
			Registry.handlers.WarNext(stR, {}, ctx)
		end
	end
	local clears: any = (stR.stats :: any).warClears
	check("해역 함대전: 완수하면 해역별 기록이 남는다", stR.war == nil and clears ~= nil and clears.europe == 1)
	local loaded: any = S.State.sanitize(S.State.serialize(stR))
	local loadedClears: any = loaded.stats.warClears
	check("해역 함대전: 저장 후 불러와도 기록이 유지된다", loadedClears ~= nil and loadedClears.europe == 1)
end

-- 이야기 퀘스트 시스템: 선택 분기·지도자 대결·함대전 id 기록·카드 이야기 (내용은 시험용 퀘스트로 확인)
do
	local Qd: any = D.Quests
	local Kit: any = Qd.Kit
	local choiceQ: any = { id = "q_test_choice", name = "시험 선택", summary = "고르기", kind = "choice", amount = 1, rewardCoins = 0, rewardFame = 0, rewardXp = 0,
		choices = { { value = "a", label = "믿는다" }, { value = "b", label = "의심한다" } } }
	local branchQ: any = { id = "q_test_branch", name = "시험 분기", summary = "a 선택만", kind = "duel_leader", leaderId = "suleiman", amount = 1, rewardCoins = 0, rewardFame = 0, rewardXp = 0,
		after = "q_test_choice", needChoice = "q_test_choice=a", loreCardId = "nav_star_compass", loreText = "시험 이야기" }
	Qd.ById[choiceQ.id] = choiceQ
	Qd.ById[branchQ.id] = branchQ
	local st = S.State.new("england", 1700)
	st.quests.active[choiceQ.id] = { delivered = 0, baseWins = 0 }
	local bad = Registry.handlers.StoryChoose(st, { questId = choiceQ.id, value = "zzz" })
	check("이야기: 없는 선택지는 거부", bad == false)
	local okC = Registry.handlers.StoryChoose(st, { questId = choiceQ.id, value = "a" })
	local again = Registry.handlers.StoryChoose(st, { questId = choiceQ.id, value = "b" })
	check("이야기: 선택은 한 번만 저장된다", okC == true and again == false and Kit.choice(st, "q_test_choice") == "a")
	check("이야기: 선택하면 진행도 1", Kit.progress(st, choiceQ) == 1)
	st.quests.done[choiceQ.id] = true
	st.quests.active[choiceQ.id] = nil
	check("이야기: 고른 분기의 퀘스트만 보인다", S.Quest.visible(st, branchQ) == true)
	local stB = S.State.new("england", 1700)
	stB.quests.done[choiceQ.id] = true;
	(stB.stats :: any).storyChoices = { q_test_choice = "b" }
	check("이야기: 다른 분기에서는 안 보인다", S.Quest.visible(stB, branchQ) == false)
	st.quests.active[branchQ.id] = { delivered = 0, baseWins = 0 }
	local foe = Kit.duelFoe(D, st, branchQ.id)
	check("이야기 대결: 지도자 진영이 상대로 정해진다", foe ~= nil and foe.leader == "suleiman" and foe.faction == "middle_east")
	check("이야기 대결: 진행 중이 아니면 상대 없음", Kit.duelFoe(D, stB, branchQ.id) == nil)
	local m: any = D.BoardingCards.build("boarding", 777, { deckCards = nil, faction = "europe" }, { faction = "middle_east", leader = "suleiman" })
	check("이야기 대결: 상대 지도자가 고정된다", m ~= nil and m.leader.foe == "suleiman")
	Kit.recordDuelWin(st, "suleiman")
	check("이야기 대결: 이기면 지도자별 기록", Kit.progress(st, branchQ) == 1)
	st.quests.done[branchQ.id] = true
	local lore = Kit.loreFor(st, Kit.loreIndex({ branchQ }), "nav_star_compass")
	check("이야기 카드: 완료하면 단락이 열린다", lore ~= nil and lore[1].text == "시험 이야기")
	local back: any = S.State.sanitize(S.State.serialize(st))
	check("이야기: 선택·대결 기록이 저장된다", back.stats.storyChoices.q_test_choice == "a" and back.stats.duelWins.suleiman == 1)
	Kit.recordWar(st, { id = "war_europe", region = "europe" })
	check("이야기 함대전: 함대전 id 기록", Kit.progress(st, { kind = "war_clear", warId = "war_europe" }) == 1 and Kit.progress(st, { kind = "war_clear" }) == 1)
	Qd.ById[choiceQ.id] = nil
	Qd.ById[branchQ.id] = nil
end

-- 주점 의뢰판: 그 항구·그 시기에만 나오고, 납품·전투·이벤트가 각각 정산된다
do
	local stT = S.State.new("england", 1666)
	stT.portId = "london"
	local ids = {}
	for _, j in S.View.build(stT, ctx).tavern do
		ids[j.id] = true
	end
	check("의뢰판: 1666년 런던엔 재건 목재 의뢰가 있다", ids.london_rebuild == true)
	check("의뢰판: 그 시기가 아닌 의뢰는 안 보인다", ids.south_sea_bubble == nil and ids.lisbon_quake_relief == nil)
	local noWood = Registry.handlers.TavernJob(stT, { id = "london_rebuild" }, ctx)
	check("의뢰판: 물건이 없으면 납품이 거부된다", noWood == false)
	stT.cargo.timber = 9
	local coins0 = stT.coins
	local okD = Registry.handlers.TavernJob(stT, { id = "london_rebuild" }, ctx)
	check("의뢰판: 납품하면 보상을 받고 물건이 줄어든다", okD == true and stT.coins == coins0 + 900 and stT.cargo.timber == 1)
	check("의뢰판: 같은 의뢰는 두 번 못 한다", Registry.handlers.TavernJob(stT, { id = "london_rebuild" }, ctx) == false)
	local wrongPort = Registry.handlers.TavernJob(stT, { id = "lisbon_quake_relief" }, ctx)
	check("의뢰판: 다른 항구의 의뢰는 받을 수 없다", wrongPort == false)
	local stE = S.State.new("england", 1720)
	stE.portId = "london"
	local fame0 = stE.fame
	local okE = Registry.handlers.TavernJob(stE, { id = "south_sea_bubble", choice = 2 }, ctx)
	check("의뢰판: 이벤트 선택이 정산된다", okE == true and stE.fame == fame0 + 3 and stE.tavernJobs.south_sea_bubble ~= nil)
	local stH = S.State.new("england", 1588)
	stH.portId = "plymouth"
	local okH = Registry.handlers.TavernJob(stH, { id = "armada_scout" }, ctx)
	check("의뢰판: 전투 의뢰는 실시간 해전을 연다", okH == true and stH.pendingBattle ~= nil and stH.pendingBattle.job == "armada_scout")
	stH.pendingBattle.winner = "a"
	stH.pendingBattle.reason = "sunk"
	stH.pendingBattle.hull = stH.ship.hull
	stH.pendingBattle.crew = stH.ship.crew
	local coinsH = stH.coins
	Registry.handlers.ResolveBattle(stH, {}, ctx)
	check("의뢰판: 이기면 의뢰 보상이 더해진다", stH.tavernJobs.armada_scout ~= nil and stH.coins >= coinsH + 700)
	local round = S.State.sanitize and S.State.sanitize(S.State.serialize(stH)) or nil
	check("의뢰판: 마친 의뢰는 저장된다", round == nil or round.tavernJobs.armada_scout ~= nil)
end

-- 주점 개편: 술→일감 2개 선택 / 수상한 손님 / 소문 / 취소·실패 벌칙
do
	local st = S.State.new("england", 1700)
	st.portId = "amsterdam"
	st.coins = 5000
	local v0 = S.View.build(st, ctx).tavernQ
	check("주점: 처음엔 맡은 의뢰·제안이 없다", v0.active == nil and #v0.offer == 0)
	local ok = Registry.handlers.TavernDrink(st, {}, ctx)
	check("주점: 술을 사면 코인이 줄고 제안 또는 전설 의뢰가 생긴다", ok == true and st.coins == 4970 - 0 and (st.tavernQ.offer ~= nil or st.tavernQ.active ~= nil))
	if st.tavernQ.offer then
		check("주점: 일반 제안은 2개 이하", #st.tavernQ.offer.ids <= 2 and #st.tavernQ.offer.ids >= 1)
		local first=st.tavernQ.offer.ids[1]
		local picked=Registry.handlers.TavernPick(st,{index=1},ctx)
		check("주점: 읽거나 고른 것만으로 시작하지 않는다",not picked and not st.tavernQ.active and st.tavernQ.offer.ids[1]==first)
		local fame0=st.fame
		-- Saved old ordinary jobs can still be abandoned without penalty.
		st.tavernQ.active={id=first,src="job",due=st.day+25}
		check("주점: 이전 일반 의뢰 포기는 명성이 그대로",Registry.handlers.TavernAbandon(st,{},ctx) and st.fame==fame0 and not st.tavernQ.active)
	end
	-- 수상한 손님: 수락 후 포기하면 명성이 떨어진다
	local sh = S.State.new("england", 1700)
	sh.portId = "amsterdam"
	sh.fame = 100
	local found = false
	for d = 0, 60 do
		sh.day = d
		if S.View.build(sh, ctx).tavernQ.stranger then
			found = true
			break
		end
	end
	check("주점: 며칠 사이에 수상한 손님이 나타난다", found)
	local shadyCtx={rng=function() return 0.4 end,market=ctx.market}
	local okS=Registry.handlers.TavernStranger(sh,{},shadyCtx)
	check("주점: 수상한 손님은 의뢰 2개를 내민다", okS == true and sh.tavernQ.offer and sh.tavernQ.offer.kind == "shady" and #sh.tavernQ.offer.ids == 2)
	local sailed=Registry.handlers.TavernJob(sh,{id="shady_traitor"},shadyCtx)
	check("주점: 수상한 의뢰는 실제 출격한 뒤에만 시작",sailed and sh.pendingBattle and sh.pendingBattle.job=="shady_traitor" and sh.tavernQ.active and sh.tavernQ.active.src=="shady")
	if sh.pendingBattle then sh.pendingBattle.winner,sh.pendingBattle.reason="b","sunk" end
	Registry.handlers.ResolveBattle(sh,{},shadyCtx)
	check("주점: 전투 패배 시 수상한 의뢰의 기존 명성 벌칙",sh.fame<100 and not sh.tavernQ.active)
	-- 소문은 무료
	local c0 = st.coins
	check("주점: 소문 듣기는 무료", Registry.handlers.TavernRumor(st, {}, ctx) == true and st.coins == c0)
	-- 저장/복원
	local st2 = S.State.new("england", 1700)
	st2.portId = "amsterdam"
	st2.coins = 5000
	st2.tavernQ.active = { id = "shady_traitor", src = "shady", due = 90 }
	local back = S.State.sanitize and S.State.sanitize(S.State.serialize(st2)) or nil
	check("주점: 맡은 의뢰가 저장된다", back == nil or (back.tavernQ.active ~= nil and back.tavernQ.active.id == "shady_traitor"))
	-- 큰 사건은 자동으로 맡는다
	local gr = S.State.new("england", 1666)
	gr.portId = "london"
	local gv = S.View.build(gr, ctx).tavernQ
	check("주점: 큰 사건은 열리지만 조회로 시작되진 않는다",gv.grandOffer and not gv.active and not gr.tavernQ.active)
end

do
	-- 해상 사건: 원래 종류는 유지하고, 크라켄은 확인된 북해 장거리만.
	local seen: any = {}
	local krakenShort, krakenOutside = false, false
	local northSea = D.Bosses.isKrakenEncounterRoute("edinburgh", "bergen")
		and D.SeaRoutes.hasNativeRoute("edinburgh", "bergen")
	local outside = D.Bosses.isKrakenEncounterRoute("bergen", "st_johns")
	local rs = 12345
	local function rng(): number
		rs = (rs * 1103515245 + 12345) % 2147483648
		return rs / 2147483648
	end
	for i = 1, 6000 do
		local days = if i % 2 == 0 then 4 else 20
		local e: any = D.Voyage.rollEvent(rng, days, nil, northSea)
		seen[e.kind] = true
		if e.kind == "kraken" and days < 10 then krakenShort = true end
		if D.Voyage.rollEvent(rng, days, nil, outside).kind == "kraken" then krakenOutside = true end
	end
	local n = 0
	for _ in seen do n += 1 end
	check("해상 사건: 25종 이상 나온다", n >= 25)
	check("해상 사건: 크라켄은 확인된 북해 장거리에서만 나온다", northSea and not krakenShort and not krakenOutside and seen.kraken == true)
end

do
	-- 수동 항해 물리
	local H = require("./Shared/Helm")
	local function run(auto: boolean, steerFn: any): (number, number)
		local s: any = { x = 0, z = 0, yaw = 0, trim = 0.8, speed = 0 }
		local wind = math.rad(120) -- 목적지(동쪽)가 맞바람에 가깝지 않은 경우
		local tack = 1
		local env: any = { windFrom = wind, baseSpeed = 30, t = 0 }
		local steps = 0
		while steps < 60 * 400 do
			env.t = steps / 60
			local st, tr = 0, 0
			if auto then
				st, tr, tack = H.autopilot(s, 2000, 0, wind, tack)
			else
				st, tr = steerFn(s)
			end
			H.step(s, st, tr, 1 / 60, env)
			steps += 1
			if (2000 - s.x) ^ 2 + s.z ^ 2 < 55 ^ 2 then break end
		end
		return steps / 60, s.x
	end
	local tAuto = run(true, nil)
	check("수동 항해: 자동 항해가 목적지에 도착한다", tAuto < 400)
	-- 맞바람(바람이 목적지 쪽에서 온다)에서 그냥 직진하면 아주 느리다
	local s2: any = { x = 0, z = 0, yaw = 0, trim = 1, speed = 0 }
	for i = 1, 600 do H.step(s2, 0, 0, 1 / 60, { windFrom = 0, baseSpeed = 30, t = i / 60 }) end
	local s3: any = { x = 0, z = 0, yaw = math.rad(100), trim = 1, speed = 0 }
	for i = 1, 600 do H.step(s3, 0, 0, 1 / 60, { windFrom = 0, baseSpeed = 30, t = i / 60 }) end
	check("수동 항해: 맞바람은 옆바람보다 훨씬 느리다", s2.speed < s3.speed * 0.3)
	-- 맞바람인 목적지도 자동 항해(태킹)로 닿는다
	local s4: any = { x = 0, z = 0, yaw = 0, trim = 0.8, speed = 0 }
	local tack4 = 1
	local reached = false
	for i = 1, 60 * 900 do
		local st, tr
		st, tr, tack4 = H.autopilot(s4, 1500, 0, 0, tack4)
		H.step(s4, st, tr, 1 / 60, { windFrom = 0, baseSpeed = 30, t = i / 60 })
		if (1500 - s4.x) ^ 2 + s4.z ^ 2 < 55 ^ 2 then
			reached = true
			break
		end
	end
	check("수동 항해: 맞바람 목적지도 지그재그로 도착한다", reached)
	-- 암초는 느리게, 해류는 빠르게
	local base: any = { x = 0, z = 0, yaw = 0, trim = 1, speed = 0 }
	local slow: any = { x = 0, z = 0, yaw = 0, trim = 1, speed = 0 }
	local fast: any = { x = 0, z = 0, yaw = 0, trim = 1, speed = 0 }
	for i = 1, 300 do
		local e = { windFrom = math.rad(120), baseSpeed = 30, t = i / 60 }
		H.step(base, 0, 0, 1 / 60, e)
		H.step(slow, 0, 0, 1 / 60, { windFrom = e.windFrom, baseSpeed = 30, t = e.t, shoals = { { x = 0, z = 0 } } })
		H.step(fast, 0, 0, 1 / 60, { windFrom = e.windFrom, baseSpeed = 30, t = e.t, currents = { { x = 0, z = 0, dx = 1, dz = 0 } } })
	end
	check("수동 항해: 암초 지대는 속도를 줄이고 해류는 올린다", slow.speed < base.speed and fast.speed > base.speed)
end

do
	-- 파도타기 수동 항해(고리)
	local R = require("./Shared/Rings")
	local rs = 7
	local function rng(): number
		rs = (rs * 1103515245 + 12345) % 2147483648
		return rs / 2147483648
	end
	local short = R.build(rng, 2, nil, 0)
	local long = R.build(rng, 20, nil, 0)
	check("고리: 긴 항해일수록 고리가 많다", #long > #short and #short >= 6)
	local sorted = true
	local inRange = true
	for i, r in long do
		if i > 1 and long[i - 1].at > r.at then sorted = false end
		if math.abs(r.lat) > 0.81 or r.at < 0 or r.at > 1 then inRange = false end
	end
	check("고리: 순서대로 나오고 범위 안에 있다", sorted and inRange)
	local withBonus = R.build(rng, 6, "dolphins", 0)
	local bonusN = 0
	for _, r in withBonus do if r.bonus then bonusN += 1 end end
	check("고리: 돌고래 사건에는 보너스 고리가 나온다", bonusN == 5)
	local t = R.newTally()
	for _, r in long do R.record(t, r, R.hit(r, r.lat)) end
	local ringsOnly = 0
	for _, r in long do if not r.hazard then ringsOnly += 1 end end
	check("고리: 정확히 가면 점수 1.0, 콤보가 쌓이고 속도가 오른다", R.score(t) == 1 and t.best == ringsOnly and R.speedMult(t.combo) > 1.3)
	local t2 = R.newTally()
	local k = 0
	for _, r in long do
		if not r.hazard then
			k += 1
			R.record(t2, r, k % 2 == 0)
		end
	end
	check("고리: 번갈아 놓치면 콤보가 쌓이지 않는다", t2.best == 1 and R.speedMult(t2.combo) <= 1.04)
	local c1, f1 = R.reward(10, 1)
	local c0, f0 = R.reward(10, 0.3)
	local cx = R.reward(100000, 5)
	check("고리: 보상은 점수에 비례하고 상한이 있다", c1 > c0 and f1 == 1 and f0 == 0 and cx <= 300)
end

do
	-- 고리 항해: 암초와 별
	local R = require("./Shared/Rings")
	local rs = 99
	local function rng(): number
		rs = (rs * 1103515245 + 12345) % 2147483648
		return rs / 2147483648
	end
	local list = R.build(rng, 10, nil, 0)
	local hz, rg = 0, 0
	for _, r in list do
		if r.hazard then hz += 1 else rg += 1 end
	end
	check("암초: 고리 사이에 암초가 끼어 있다", hz >= 2 and rg >= 6)
	local t = R.newTally()
	for _, r in list do
		if r.hazard then R.record(t, r, true) else R.record(t, r, R.hit(r, r.lat)) end
	end
	check("암초: 다 피하고 고리를 모두 먹으면 만점·별 3개", R.score(t) == 1 and R.stars(R.score(t)) == 3 and t.crashes == 0)
	local t2 = R.newTally()
	for _, r in list do
		if r.hazard then R.record(t2, r, false) else R.record(t2, r, R.hit(r, r.lat)) end
	end
	check("암초: 부딪히면 점수가 깎이고 콤보가 끊긴다", t2.crashes == hz and R.score(t2) < 1 and t2.stun > 0)
	local kinds = {}
	for _, r in list do if r.hazard and r.kind then kinds[r.kind] = true end end
	check("장애물: 암초 외 표류 통·해적선도 나온다", kinds.reef and kinds.barrel)
	local items = R.items(rng, list)
	local tI = R.newTally()
	local kindsI = {}
	for _, it in items do kindsI[it.kind] = true; R.pickup(tI, it) end
	check("물건: 고리 사이에 놓이고 줍는 개수만큼 기록된다", #items >= 5 and tI.items == #items and tI.points > 0)
	local tb = R.newTally()
	tb.stun = 1
	R.pickup(tb, { at = 0.5, lat = 0, kind = "buoy" })
	R.pickup(tb, { at = 0.5, lat = 0, kind = "bottle" })
	check("물건: 부표는 충격을 풀고 유리병은 순풍을 준다", tb.stun == 0 and tb.boost == 3)
	local cur = R.currents(rng, 10)
	local m1, c1 = R.currentAt(cur, cur[1].at + 0.01, cur[1].lat)
	local m2 = R.currentAt(cur, cur[1].at + 0.01, cur[1].lat + 0.9)
	check("해류: 띠 안에서만 배율이 바뀌고 순류 1.5·역류 0.6", #cur >= 4 and c1 ~= nil and m1 == (if cur[1].fast then 1.5 else 0.6) and m2 == 1)
	local tc = R.newTally()
	local c1b = R.pickup(tc, { at = 0.1, lat = 0, kind = "coin" })
	local c2b = R.pickup(tc, { at = 0.2, lat = 0, kind = "coin" })
	local c3b = R.pickup(tc, { at = 0.3, lat = 0, kind = "coin" })
	check("수집 연쇄: 3개 연속이면 순풍이 붙고 놓치면 끊긴다", not c1b and not c2b and c3b and tc.boost >= 2 and (function() R.missItem(tc) return tc.chain == 0 end)())
	local hz1 = { at = 0.5, lat = 0, big = false, bonus = false, hazard = true, kind = "reef" }
	local rr = R.radius(hz1)
	local tn = R.newTally()
	check("아슬아슬: 가장자리를 스치면 보너스, 한가운데로 가면 아님", R.nearMiss(hz1, rr + 0.05) and not R.nearMiss(hz1, rr + 0.5) and not R.nearMiss(hz1, 0) and (function() R.recordNearMiss(tn) return tn.boost >= 0.8 end)())
	check("별: 점수 구간별로 1~3개", R.stars(0.95) == 3 and R.stars(0.7) == 2 and R.stars(0.1) == 1)
end

do
	-- 바다 괴물: 크라켄·유령선은 항해 중 만났을 때만 바다에서 도전할 수 있다
	local stK = S.State.new("england", 1700)
	stK.ship.id = "galleon"
	local defK = S.State.shipDef(stK)
	stK.ship.hull, stK.ship.crew = defK.hull, defK.crew
	stK.careers.battle.level = 10
	local noSea = Registry.handlers.ChallengeBoss(stK, { bossId = "kraken", sea = true }, ctx)
	check("바다 괴물: 만나지 않았으면 바다 도전이 거절된다", noSea == false and stK.pendingBattle == nil)
	S.Boss.recordSeaSighting(stK, "kraken", "london", "dublin", true, {})
	local okK = Registry.handlers.ChallengeBoss(stK, { bossId = "kraken", sea = true, story = true }, ctx)
	check("바다 괴물: 크라켄을 만나면 해상전투가 시작된다", okK == true and stK.pendingBattle ~= nil and stK.pendingBattle.bossId == "kraken" and stK.seaBoss == nil)
	local stG = S.State.new("england", 1700)
	stG.ship.id = "galleon"
	stG.ship.hull, stG.ship.crew = defK.hull, defK.crew
	stG.careers.battle.level = 6
	S.Boss.recordSeaSighting(stG, "ghost_ship", "london", "dublin", true, {})
	local okG = Registry.handlers.ChallengeBoss(stG, { bossId = "ghost_ship", sea = true, story = true }, ctx)
	check("바다 괴물: 유령선과 해상전투가 시작된다", okG == true and stG.pendingBattle ~= nil and stG.pendingBattle.bossId == "ghost_ship")
end


-- 지도자 고르기 (서버 처리·덱 반영)
do
	local stL = S.State.new("england", 1700)
	local okL, msgL = Registry.handlers.CardSetLeader(stL, { id = "caesar" })
	check("지도자 고르기: 같은 대륙 지도자 선택", okL == true and S.Cardbook.get(stL).leader == "caesar", msgL)
	check("지도자 고르기: 덱 설계에 반영", S.Cardbook.deckSpec(stL).leader == "caesar")
	local okBad = Registry.handlers.CardSetLeader(stL, { id = "samurai" })
	check("지도자 고르기: 다른 대륙 지도자는 거절", okBad == false and S.Cardbook.get(stL).leader == "caesar")
	local okType = Registry.handlers.CardSetLeader(stL, { id = 5 })
	check("지도자 고르기: 잘못된 요청 거절", okType == false)
end

do
	local Rg = require("./Shared/Rings")
	check("초보 우대: 레벨별 버프", D.Voyage.rookie(1) >= D.Voyage.rookie(5) and D.Voyage.rookie(5) > D.Voyage.rookie(7) and D.Voyage.rookie(7) > 0 and D.Voyage.rookie(8) == 0)
	local base = { at = 0.5, lat = 0, big = false, bonus = false }
	local wide = { at = 0.5, lat = 0, big = false, bonus = false, rm = 1.4 }
	check("동료 효과: 고리 판정 확대", Rg.radius(wide) > Rg.radius(base) and Rg.hit(wide, 0.28) and not Rg.hit(base, 0.28))
end

-- 퀘스트 막힘 점검: 모든 연결(선행·상품·항구·카드·동료·기술)이 실제로 존재해야 막히지 않는다
do
	local ids, bad = {}, {}
	for _, q in D.Quests.Quests do
		ids[q.id] = true
	end
	local Sc = require("./Shared/Scholars")
	for _, q in D.Quests.Quests do
		if q.after and not ids[q.after] then table.insert(bad, q.id .. " 선행 없음 " .. q.after) end
		if q.goodId and not D.Ports.Goods[q.goodId] then table.insert(bad, q.id .. " 상품 없음 " .. q.goodId) end
		if q.portId and not D.Ports.Ports[q.portId] then table.insert(bad, q.id .. " 항구 없음 " .. q.portId) end
		if q.rewardCardId and not (D.Cards.ById[q.rewardCardId] or CB.def(q.rewardCardId)) then table.insert(bad, q.id .. " 보상 카드 없음 " .. q.rewardCardId) end
		if q.cardId and not D.Cards.ById[q.cardId] then table.insert(bad, q.id .. " 지식 카드 없음 " .. q.cardId) end
		-- 선행 고리(순환)
		local seen, cur = {}, q
		while cur and cur.after do
			if seen[cur.id] then table.insert(bad, q.id .. " 선행 순환") break end
			seen[cur.id] = true
			cur = D.Quests.ById[cur.after]
		end
	end
	if #bad > 0 then print(table.concat(bad, "\n")) end
	check("퀘스트 점검: 끊어진 연결이 없다 (" .. #bad .. "건)", #bad == 0)
	-- 주점 의뢰: 상품·항구·선택지·기한 점검
	local tbad = {}
	for _, j in S.Tavern.jobs do
		if j.good and not D.Ports.Goods[j.good] then table.insert(tbad, j.id .. " 상품 " .. j.good) end
		for _, pid in j.ports or {} do
			if not D.Ports.Ports[pid] then table.insert(tbad, j.id .. " 항구 " .. pid) end
		end
		if j.kind == "event" and (not j.choices or #j.choices < 2) then table.insert(tbad, j.id .. " 선택지 부족") end
		if j.kind == "deliver" and not (j.good and j.amount) then table.insert(tbad, j.id .. " 납품 정보") end
		if j.kind == "hunt" and not j.enemy then table.insert(tbad, j.id .. " 적 정보") end
		if not j.any and not j.ports and not j.region then table.insert(tbad, j.id .. " 장소 없음") end
	end
	if #tbad > 0 then print(table.concat(tbad, "\n")) end
	check("주점 점검: 데이터 연결이 맞다 (" .. #tbad .. "건)", #tbad == 0)
end

-- 지식카드 분류: 모든 카드가 대분류·중분류에 연결
do
	local bad = D.KnowledgeTaxonomy.audit()
	if #bad > 0 then print(table.concat(bad, "\n")) end
	check("카드 분류: 모든 카드가 학문·대분류에 연결된다 (" .. #bad .. "건)", #bad == 0)
end

-- 경제 건물 표: 학문·분류 연결
do
	local EB = D.EconomyBuildings
	local bad = {}
	local cats = {}
	for _, c in EB.Categories do cats[c.id] = true end
	for _, b in EB.List do
		if not cats[b.category] then table.insert(bad, b.id .. " 분류") end
		if b.minLevel < 1 or b.minLevel > 6 then table.insert(bad, b.id .. " 레벨") end
		for _, d in b.disc do
			if not D.KnowledgeTree.TaxonomyById[d] then table.insert(bad, b.id .. " 학문 " .. d) end
		end
	end
	if #bad > 0 then print(table.concat(bad, "\n")) end
	check("경제 건물: 학문·분류·레벨 연결이 맞다 (" .. #EB.List .. "종)", #bad == 0 and #EB.List >= 60)
end

-- 지역 전술: 같은 문화권 군사학 카드가 한 줄에 모이면 위력이 오른다
do
	local B = D.BoardingCards
	local function unit(id, region, power) return { id = id, name = id, row = "melee", power = power, region = region, knowledge = true } end
	local function match(list) return { rows = { me = { melee = list, ranged = {} }, foe = { melee = {}, ranged = {} } }, weather = {} } end
	local solo = match({ unit("a", "europe", 3) })
	local pair = match({ unit("a", "europe", 3), unit("b", "europe", 3) })
	local four = match({ unit("a", "europe", 3), unit("b", "europe", 3), unit("c", "europe", 3), unit("d", "europe", 3) })
	local mixed = match({ unit("a", "europe", 3), unit("b", "east_asia", 3) })
	check("지역 전술: 혼자면 보너스 없음", B.cardPower(solo, "me", "melee", 1) == 3)
	check("지역 전술: 같은 지역 동료가 있으면 +1", B.cardPower(pair, "me", "melee", 1) == 4)
	check("지역 전술: 동료 3장 이상이면 +2", B.cardPower(four, "me", "melee", 1) == 5)
	check("지역 전술: 다른 지역끼리는 보너스 없음", B.cardPower(mixed, "me", "melee", 1) == 3 and B.cardPower(mixed, "me", "melee", 2) == 3)
	check("지역 전술: 발동 중인 전술 이름", B.activeTactic(four.rows.me.melee) == "방진" and B.activeTactic(solo.rows.me.melee) == nil and B.activeTactic(mixed.rows.me.melee) == nil)
	local anyRegion = match({ unit("a", "any", 3), unit("b", "any", 3) })
	check("지역 전술: 지역 없음(any) 카드는 제외", B.cardPower(anyRegion, "me", "melee", 1) == 3)
end

-- 마을 발전: 학문을 이해할수록 마을 레벨과 건물이 늘어난다
do
	local stV = S.State.new("england", 1700)
	local v0 = S.Village.view(stV)
	check("마을 발전: 아무것도 모르면 1레벨, 학문 단계 없음", v0.level == 1 and #v0.discs == 0)
	local b0 = S.Village.buildings(stV)
	local lv1 = 0
	for _, b in b0 do if b.minLevel > 1 then lv1 += 1 end end
	check("마을 발전: 1레벨에는 1레벨 건물만 선다", lv1 == 0)
	local n = 0
	stV.reported = {}
	for _, node in D.KnowledgeTree.Nodes do
		stV.reported[node.id] = true
		n += 1
	end
	local v1 = S.Village.view(stV)
	check("마을 발전: 모든 지식을 이해하면 최고 레벨·건물 대부분", v1.level == 6 and v1.built > v0.built and #v1.discs >= 10, v1.level .. "/" .. v1.built)
	local sum = 0
	for _, c in v1.cats do sum += c.built end
	check("마을 발전: 분류별 건물 수 합계가 맞다", sum == v1.built)
	local stPD = S.State.new("england", 1700)
	stPD.portId = "london"
	local d0 = S.Village.portDev(stPD, "london")
	check("항구 발전도: 투자 외에는 점수가 없고 1레벨", d0 ~= nil and d0.score == d0.harbor * 5 and d0.stages == 0 and d0.tech == 0 and d0.landmarks == 0 and d0.level == 1)
	stPD.harbor.london = 99999
	stPD.portStages = { london = { trade = 2, ship = 1 } }
	stPD.landmarks = { london = { observatory = true } }
	stPD.portTech = { london = { astronomy = 20 } }
	local d1 = S.Village.portDev(stPD, "london")
	check("항구 발전도: 투자·건물·기술·특수 건축물이 점수에 합산된다", d1.score == d1.harbor * 5 + 3 * 3 + 2 * 2 + 4 and d1.stages == 3 and d1.tech == 2 and d1.landmarks == 1, tostring(d1.score))
	check("마을 구역: 레벨에 따라 구역이 열린다", #d0.districts == 2 and #d1.districts >= 2 and S.Village.Districts[#S.Village.Districts].minLevel == 6)
	local jbad = {}
	for _, j in S.Village.Jobs do
		if j.disc and not D.KnowledgeTree.TaxonomyById[j.disc] then table.insert(jbad, j.name) end
	end
	check("마을 직업: 학문 연결이 맞고 레벨이 오를수록 직업이 늘어난다", #jbad == 0 and #d1.jobs >= #d0.jobs and #d0.jobs == 7 and #d0.newJobs == 7, table.concat(jbad, ","))
	local PC = D.ProductionChains
	local pcBad = {}
	local ebNames = {}
	for _, b in D.EconomyBuildings.List do ebNames[b.name] = true end
	for _, r in PC.Recipes do
		if not ebNames[r.building] then table.insert(pcBad, r.id .. " 건물 " .. r.building) end
		if not D.KnowledgeTree.TaxonomyById[r.disc] then table.insert(pcBad, r.id .. " 학문 " .. r.disc) end
		for _, g in r.inputs do
			if not D.Ports.Goods[g] then table.insert(pcBad, r.id .. " 품목 " .. g) end
		end
	end
	for g, c in PC.ClassOf do
		if not D.Ports.Goods[g] then table.insert(pcBad, "분류 품목 " .. g) end
	end
	-- [기존 원료 분류] 가공품·지역 브랜드는 제조 상품이므로 원자재 분모에서 제외한다.
	local unclassed, totalProd, manufactured, branded = 0, 0, 0, 0
	for _, port in D.Ports.Ports do
		for _, g in (port.produces or {}) do
			if PC.BrandById[g] then
				branded += 1
			elseif PC.ByGood[g] then
				manufactured += 1
			else
				totalProd += 1
				if not PC.ClassOf[g] then unclassed += 1 end
			end
		end
	end
	if #pcBad > 0 then print(table.concat(pcBad, "\n")) end
	check("생산 자원: 공정·분류가 건물·학문·품목에 연결됨 (" .. #PC.Recipes .. "공정)", #pcBad == 0 and #PC.Recipes >= 25)
	check("생산 자원: 실제 원료 특산의 절반 이상이 원자재 종류로 분류된다 (분류 없음 " .. unclassed .. "/" .. totalProd .. ")", unclassed * 2 <= totalProd)
	check("생산 자원: 기존 가공품과 지역 브랜드를 원료가 아닌 제조 상품으로 분리", manufactured > 0 and branded == #PC.Brands)
	check("생산 자원: 레벨이 오르면 가공 가능한 공정이 늘어난다", #PC.craftable({ "wool", "iron", "gems" }, 1) < #PC.craftable({ "wool", "iron", "gems" }, 4))
	local dsum = 0
	for _, d in S.Village.Districts do dsum += #d.sub end
	check("도시 면적: 레벨이 오를수록 구획이 크게 늘고 소구역이 생긴다", S.Village.BLOCKS_AT[6] >= S.Village.BLOCKS_AT[1] * 30 and dsum >= 30 and d0.blocks == S.Village.BLOCKS_AT[1] and #d0.subDistricts >= 2 and d1.blocks >= d0.blocks)
	local simLow = S.Village.sim(stPD, "london", 1)
	local simHigh = S.Village.sim(stPD, "london", 6)
	local simOk = simLow ~= nil and #simLow.axes == 4 and simHigh.popCap > simLow.popCap and simLow.stability >= 0 and simLow.stability <= 1 and simHigh.stability <= 1
	local allAxis = true
	for _, a in simHigh.axes do
		if a.need <= 0 or a.supply < 0 or a.pct < 0 then allAxis = false end
	end
	check("의식주 시뮬: 레벨이 오르면 인구가 늘고 항목 4개의 수요·공급·만족도가 계산된다", simOk and allAxis)
	local stFull = S.State.new("england", 1700)
	stFull.reported = {}
	for _, node in D.KnowledgeTree.Nodes do stFull.reported[node.id] = true end
	local simFull = S.Village.sim(stFull, "london", 3)
	local simNone = S.Village.sim(S.State.new("england", 1700), "london", 3)
	check("의식주 시뮬: 학문이 발전해 건물이 들어서면 만족도가 오른다", simFull.stability >= simNone.stability and simFull.stability > simNone.stability - 1e-9)
	local cultOk, cultBad = true, {}
	for _, b in D.EconomyBuildings.List do
		for _, c in (b.cultures or {}) do
			if not S.Village.CULTURE_NAME[c] then cultOk = false table.insert(cultBad, b.id .. ":" .. c) end
		end
	end
	check("문화권 건물: 문화권 id 가 모두 올바르다", cultOk, table.concat(cultBad, ","))
	local mosqueHere, mosqueThere = false, false
	for _, b in S.Village.buildings(stFull, 6, "alexandria") do if b.name == "모스크" then mosqueHere = true end end
	for _, b in S.Village.buildings(stFull, 6, "london") do if b.name == "모스크" then mosqueThere = true end end
	local cathedralThere = false
	for _, b in S.Village.buildings(stFull, 6, "london") do if b.name == "대성당·성당" then cathedralThere = true end end
	check("문화권 건물: 이슬람권 항구에는 모스크, 런던에는 성당이 서고 서로 바뀌지 않는다", mosqueHere and not mosqueThere and cathedralThere)
	local dfBad = {}
	for _, d in D.KnowledgeTree.Disciplines do
		local l = D.DisciplineFacilities.List[d.id]
		if not l or #l ~= 4 then table.insert(dfBad, d.id) end
	end
	check("학문 시설: 모든 학문에 4단계 시설·직업이 있다", #dfBad == 0, table.concat(dfBad, ","))
	-- [승격 학문 시설] 기존 군사 시설은 동일한 정의를 사용하고, 신규 수학 학문 시설은 보고된 카드에서 실제 열린다.
	check("학문 시설: 군사학 4단계는 기존 병영·훈련장·공창·학교와 동일",
		D.DisciplineFacilities.List.military_science == D.DisciplineFacilities.Military
		and #D.DisciplineFacilities.List.military_science == 4)
	local mathTown = S.State.new("england", 1700)
	mathTown.reported.math_place_value = true
	local mathTownFac, mathTownJobs, mathTownDisc = S.Village.discFacilities(mathTown, 6)
	local mathTownReady = false
	for _, info in mathTownDisc do
		if info.id == "mathematics" and info.facility == D.DisciplineFacilities.List.mathematics[1][1]
			and info.job == D.DisciplineFacilities.List.mathematics[1][2] then
			mathTownReady = true
		end
	end
	check("학문 시설: 수학 지식 보고 후 산술 교실·산술 교사가 실제 나타난다",
		mathTownReady and table.find(mathTownFac, "산술 교실") ~= nil
		and table.find(mathTownJobs, "산술 교사") ~= nil)
	-- [승격 학문 실기동] 원래 식물학 소유인 참나무 보고는 임학 시설도 열지만 도시 성장 점수는 중복 증가시키지 않는다.
	local forestTown = S.State.new("england", 1700)
	forestTown.reported.bot_oak = true
	local _, forestScore = S.Village.tiers(forestTown)
	local forestFac, forestJobs, forestDisc = S.Village.discFacilities(forestTown, 6)
	local forestLinked = false
	for _, row in forestDisc do
		if row.id == "forestry" and row.facility == "벌목 기록소" and row.job == "벌목 기록관" then
			forestLinked = true
		end
	end
	check("학문 시설: 식물학 보고 카드의 임학 교차 시설이 실제 열린다",
		D.KnowledgeTree.ById.bot_oak.disc == "botany"
		and forestLinked and table.find(forestFac, "벌목 기록소") ~= nil
		and table.find(forestJobs, "벌목 기록관") ~= nil)
	check("학문 시설: 교차 학문은 기존 마을 성장 점수를 중복 증가시키지 않는다",
		forestScore == 1)
	local emptyFac = S.Village.discFacilities(S.State.new("england", 1700), 6)
	check("학문 시설: 미보고 학문은 항구가 커도 시설을 만들지 않는다",
		table.find(emptyFac, "벌목 기록소") == nil)


	local fac0, jobs0 = S.Village.discFacilities(stFull, 1)
	local fac6, jobs6, by6 = S.Village.discFacilities(stFull, 6)
	check("학문 시설: 학문이 발전하고 항구가 클수록 시설과 직업이 늘어난다", #fac0 == 0 and #fac6 > 0 and #fac6 == #jobs6 and #by6 >= 15)
	local stBB = S.State.new("england", 1700)
	stBB.portId = "london"
	local bb0 = S.Village.battleBonus(stBB)
	stBB.reported = stFull.reported
	stBB.harbor.london = 99999
	stBB.portStages = { london = { trade = 5, ship = 5, learn = 4, guard = 4 } }
	stBB.landmarks = { london = { observatory = true, academy = true, ironworks = true } }
	local bb1 = S.Village.battleBonus(stBB)
	check("전투 연결: 시설이 없으면 보너스 0, 발전하면 늘고 상한이 있다", bb0 == 0 and bb1 >= bb0 and bb1 <= S.Village.BATTLE_CAP, tostring(bb1))
	check("전투 연결: 포 위력 보너스에 반영된다", S.Perk.cannonBonus(stBB) >= bb1)
	local stMil = S.State.new("england", 1700)
	stMil.discovered = {}
	local mt0 = S.Village.militaryTier(stMil)
	local milCount = 0
	for _, c in D.Cards.Cards do
		if c.field == "Military" and milCount < 14 then stMil.discovered[c.id] = true milCount += 1 end
	end
	local mt1, mn = S.Village.militaryTier(stMil)
	local _, _, byMil = S.Village.discFacilities(stMil, 6)
	local hasMil = false
	for _, d in byMil do if d.id == "military_science" and d.tier == 4 then hasMil = true end end
	check("군사학 시설: 카드를 모으면 병영→군사 학교로 단계가 오르고 시설·직업이 선다", mt0 == 0 and mt1 == 4 and mn == 14 and hasMil, mt1 .. "/" .. mn)
	local pl = S.Village.portList(stPD)
	check("항구 발전도: 목록은 점수 순이고 현재 항구를 포함", #pl >= 1 and pl[1].id == "london")
end

-- 세계 연대기: 데이터 연결·도착 시 목격·논문 단계
do
	local WC = D.WorldChronicle
	local bad = {}
	for _, r in WC.Rows do
		for _, pid in r.ports do
			if not D.Ports.Ports[pid] then table.insert(bad, r.id .. " 항구 " .. pid) end
		end
		if not WC.Voice[r.voice] then table.insert(bad, r.id .. " 문화 " .. tostring(r.voice)) end
		if not WC.KindGain[r.kind] then table.insert(bad, r.id .. " 종류 " .. tostring(r.kind)) end
		if #WC.lines(r, "x") < 4 then table.insert(bad, r.id .. " 대사") end
	end
	if #bad > 0 then print(table.concat(bad, "\n")) end
	check("연대기: 데이터 연결이 맞다 (" .. #bad .. "건)", #bad == 0 and #WC.Rows >= 20)
	local gen = WC.fromPeople(D.People.Curated, D.Ports.Ports)
	check("연대기: 인물 백과에서 현장 장면이 만들어진다 (" .. #gen .. "건)", #gen >= 100)
	local genBad = 0
	for _, r in gen do
		if #WC.lines({ year = r.year, month = 1, voice = r.voice, fact = r.fact, scholar = r.scholar }, "x") < 4 or r.untilYear < r.year then genBad += 1 end
	end
	check("연대기: 인물 장면 대사·연도가 맞다", genBad == 0)
	local stC = S.State.new("england", 1700)
	stC.portId = "lisbon"
	stC.day = (1756 - 1700) * 365 + 10
	local msgs = {}
	local row = S.Chronicle.arrive(stC, msgs)
	check("연대기: 사건 해에 그 항구에 도착하면 목격한다", row ~= nil and row.id == "c_lisbon_quake" and stC.chron.notes >= 1 and stC._scenes ~= nil and #stC._scenes == 1)
	local again = S.Chronicle.arrive(stC, {})
	check("연대기: 같은 사건은 한 번만", again == nil or again.id ~= "c_lisbon_quake")
	local okD0 = Registry.handlers.WriteDraft(stC, {}, ctx)
	check("연대기: 노트가 모자라면 초안을 못 쓴다", okD0 == false)
	for _, node in D.KnowledgeTree.Nodes do if node.disc == "architecture" then stC.reported = { [node.id] = true } break end end
	stC.chron.notes = 3
	stC.chron.notesBy.architecture = 3
	stC.coins = 500
	local okD = Registry.handlers.WriteDraft(stC, {}, ctx)
	check("연대기: 노트 3개로 초안을 쓴다", okD == true and stC.chron.drafts == 1 and stC.chron.notes == 0)
	local okP0 = Registry.handlers.PublishPaper(stC, {}, ctx)
	check("연대기: 학회 발표 전에는 출판할 수 없다", okP0 == false)
	stC.academy = { presented = 1, expos = 0, medals = 0, joint = 0, launched = 0, era = 1, last = {}, shown = {} }
	local okP = Registry.handlers.PublishPaper(stC, {}, ctx)
	check("연대기: 발표 뒤 출판한다", okP == true and #stC.chron.papers == 1 and stC.chron.drafts == 0)
	local v = S.Chronicle.view(stC)
	check("연대기: 화면 요약", v.papers == 1 and #v.seen >= 1 and v.stage == 1)
	local function chq(id) return S.Quest.progressAny(stC, D.Quests.ById[id]) end
	check("연대기 퀘스트: 목격·초안·출판 진행도", chq("q_chr_any") >= 1 and chq("q_chr_architecture") >= 1 and chq("q_chr_astronomy") == 0 and chq("q_chr_draft") == 1 and chq("q_chr_paper") == 1)
	local qbad = {}
	for _, q in D.Quests.Quests do
		if q.kind == "chronicle" and q.disc and not D.KnowledgeTree.DisciplineById[q.disc] then table.insert(qbad, q.id) end
	end
	check("연대기 퀘스트: 학문 연결이 맞다", #qbad == 0)
end

-- 제2~4장: 실제 서비스의 분기 해금·전투 진행·데이터 참조 검증
do
	local Q = D.Quests.ById
	local siteById = {}
	for _, site in D.Sites.Sites do siteById[site.id] = site end
	local valid = #D.Quests.Chapters == 8
	for n = 2, 8 do
		for _, suffix in { "1", "2", "3", "4", "5a", "5b" } do
			local q = Q["ch" .. tostring(n) .. "_" .. suffix]
			valid = valid and q ~= nil and q.problem ~= nil and q.cause ~= nil and q.result ~= nil and q.speaker ~= nil and q.line ~= nil
			if q then
				if q.goodId then valid = valid and D.Ports.Goods[q.goodId] ~= nil end
				if q.portId then valid = valid and D.Ports.Ports[q.portId] ~= nil end
				if q.exploreSite then
					local site = siteById[q.exploreSite]
					valid = valid and site ~= nil and site.portId == q.portId and table.find(site.pool, q.cardId) ~= nil and D.Cards.ById[q.cardId] ~= nil
				end
				if q.leaderId then valid = valid and D.BoardingCards.Leaders[q.leaderId] ~= nil end
			end
		end
		local st = S.State.new("england", 1700)
		st.quests.done.pr_england_4 = true
		local first = Q["ch" .. tostring(n) .. "_1"]
		st.portId=first.portId or st.portId
		check("장 해금: 앞 장 미완료 차단 " .. n, not S.Quest.visible(st, first))
		for _, id in first.afterAny do
			st.quests.done[id] = true
			check("장 해금: 선택 결말 " .. id, S.Quest.visible(st, first))
			st.quests.done[id] = nil
		end
	end
	check("제2~8장 실제 상품·항구·탐험지·카드 참조", valid)
	local st = S.State.new("england", 1700)
	st.quests.done.pr_england_4 = true
	st.quests.done.ch2_2=true
	st.portId=Q.ch2_3.portId
	st.stats.warClears={war_ch2=1}
	check("이야기 전용 함대전은 이전 승리로 자동 완료되지 않는다", S.Quest.progressAny(st, Q.ch2_3) == 0 and not S.Quest.isAuto(Q.ch2_3))
	st.careers.battle.level=math.max(10,st.careers.battle.level)
	local entered=Registry.handlers.WarStart(st,{id="war_ch2",questId="ch2_3"},ctx)
	check("이야기 함대전 시작 시 기존 승수 제외",entered and S.Quest.progress(st,Q.ch2_3)==0)
	D.Quests.Kit.recordWar(st, { id = "war_ch2", region = "europe" })
	check("이야기 함대전 실제 새 승리만 진행", S.Quest.progress(st, Q.ch2_3) == 1)
	local sd = S.State.new("england", 1700)
	sd.quests.done.pr_england_4 = true
	sd.quests.done.ch3_2=true
	sd.portId=Q.ch3_3.portId
	sd.stats.duelWins={rajaraja=3}
	local duelEntered=Registry.handlers.CardDuelStart(sd,{questId="ch3_3"},ctx)
	check("이야기 대결 시작 시 기존 승수 제외",duelEntered and S.Quest.progress(sd,Q.ch3_3)==0)
	D.Quests.Kit.recordDuelWin(sd, "rajaraja")
	check("이야기 대결 새 승리만 진행", S.Quest.progress(sd, Q.ch3_3) == 1)
	local sb = S.State.new("england", 1700)
	sb.quests.done.pr_england_4 = true
	sb.quests.done.ch4_4=true
	sb.portId=Q.ch4_5b.portId
	sb.stats.storyChoices={ch4_treaty="permit"}
	check("장 결말은 선택한 분기만 해금", S.Quest.visible(sb, Q.ch4_5b) and not S.Quest.visible(sb, Q.ch4_5a))
	-- [제5~8장] 이야기 전용 함대전이 실제 작전표에 있고, 앞 장 결말에서 다음 장이 이어진다.
	for _, pair in { { "ch5_3", "war_ch5" }, { "ch6_3", "war_ch6" }, { "ch7_3", "war_ch7" }, { "ch8_2", "war_ch8a" }, { "ch8_3", "war_ch8b" } } do
		check("제5~8장 함대전 연결 " .. pair[1], Q[pair[1]] and Q[pair[1]].warId == pair[2])
	end
	for n, prev in { [5] = "ch4", [6] = "ch5", [7] = "ch6", [8] = "ch7" } do
		local first = Q["ch" .. n .. "_1"]
		check("장 연결 " .. prev .. "→ch" .. n, first and table.find(first.afterAny, prev .. "_5a") ~= nil and table.find(first.afterAny, prev .. "_5b") ~= nil)
	end
end

-- 모든 지상·해상·교역·연구·서막·허가증 의뢰는 실제 카드에 연결된다.
do
	local bad, count, fields, regions, permits = {}, 0, 0, 0, 0
	for _, q in D.Quests.Quests do
		count += 1
		local card = q.loreCardId and D.Cards.ById[q.loreCardId]
		local hook, ending = S.Quest.storyOf(q)
		local entries = card and D.Quests.Kit.LORE[q.loreCardId]
		local found = false
		for _, entry in entries or {} do
			if entry.questId == q.id and entry.text == q.loreText then found = true break end
		end
		if not card or not found or not q.loreText or q.loreText == "" or not hook or not ending
			or not string.find(hook, "관련 백과: " .. (card and card.name or ""), 1, true) then
			table.insert(bad, q.id)
		end
		if q.routeId then
			fields += 1
			if q.loreCardId ~= q.cardId then table.insert(bad, q.id) end
		end
		if string.sub(q.id, 1, 5) == "q_rg_" then regions += 1 end
		if q.rewardPermit then permits += 1 end
	end
	check("전체 의뢰 지식카드 색인: " .. table.concat(bad, ","), count > 300 and #bad == 0 and fields == 50 and regions == 60 and permits > 0)
	local st = S.State.new("england", 1700)
	local q = D.Quests.ById.q_field_north_sea_1
	check("미완료 의뢰의 카드 이야기는 숨긴다", D.Quests.Kit.loreFor(st, D.Quests.Kit.LORE, q.loreCardId) == nil)
	st.quests.done[q.id] = true
	local lore = D.Quests.Kit.loreFor(st, D.Quests.Kit.LORE, q.loreCardId)
	check("완료 의뢰의 카드 이야기만 열림", lore ~= nil and #lore == 1 and lore[1].text == q.loreText)
end

-- 카드 관련 이야기 분기는 정확하게 색인한다. 두 문서를 대조하는 개인 법정 사건은 카드·보상 경로가 아니다.
do
	local missing = {}
	local ordinary = 0
	local storyChoices={}
	for id,_ in D.Quests.CardAcquisition.ChoiceByEvent do storyChoices[id]=true end
	local case = D.Story.CourtroomBooks
	local caseIds = {
		courtroom_books_creditor_ledger = 1,
		courtroom_books_debtor_receipt = 1,
		courtroom_books_personal_verdict = 2,
	}
	local caseEvents, caseSeen, caseFailures = {}, {}, {}
	for _, e in (case and case.Events) or {} do caseEvents[e.id]=e end
	for _, e in D.Story.Events do
		-- The exact authored court table must own this event; a generic flag is not an exemption.
		local choiceCount = caseIds[e.id]
		if case and case.id=="courtroom_books" and choiceCount and caseEvents[e.id]==e then
			if caseSeen[e.id] or not e.journalOnly or e.cardRouteChoice or e.loreCardId or #e.choices~=choiceCount then
				table.insert(caseFailures,e.id)
			end
			caseSeen[e.id]=true
			for _, choice in e.choices do
				if choice.cost~=nil or next(choice.effect)~=nil then table.insert(caseFailures,e.id..":reward") end
			end
			continue
		end
		if e.cardRouteChoice then
			if not storyChoices[e.id] then table.insert(missing,e.id..":unbound route") end
			storyChoices[e.id]=nil
		else ordinary+=1 end
		for i, c in e.choices do
			local id = c.effect.cardId or e.loreCardId
			local found = false
			for _, row in (id and D.Quests.Kit.LORE[id]) or {} do
				if row.eventId == e.id and row.choice == i and row.text == c.result then found = true break end
			end
			if not id or not D.Cards.ById[id] or not found then table.insert(missing, e.id .. ":" .. i) end
		end
	end
	check("기존 항구 선택 사건과 모든 정본 이야기 분기의 카드 연결: " .. table.concat(missing, ","),
		ordinary==228 and next(storyChoices)==nil and #missing==0)
	for id in caseIds do if not caseSeen[id] then table.insert(caseFailures,id..":missing") end end
	for _, rows in D.Quests.Kit.LORE do
		for _, row in rows do
			if row.eventId and caseIds[row.eventId] then table.insert(caseFailures,row.eventId..":lore") end
		end
	end
	check("법정 장부 세 장면은 개인 선택이며 카드색인·보상에 섞이지 않는다: " .. table.concat(caseFailures,","),
		#caseFailures==0)
	local st = S.State.new("england", 1700)
	local e = D.Story.ById.lc_1
	local id = e.loreCardId
	check("미완료 숨겨진 해도 결말 차단", D.Quests.Kit.loreFor(st, D.Quests.Kit.LORE, id) == nil)
	st.story[e.id] = 2
	local lore = D.Quests.Kit.loreFor(st, D.Quests.Kit.LORE, id)
	check("선택한 사건 결말만 표시", lore ~= nil and #lore == 1 and lore[1].text == e.choices[2].result)
	check("거절한 해도 후속 사건 해금 차단", S.Story.blockReason(st, D.Story.ById.lc_2) ~= nil)
end

-- 역사 사건 전체와 인물 대화의 실데이터 연결 확인.
do
	local count, missing = 0, {}
	for _, ev in D.HistoryEvents.Events do
		count += 1
		local id = ev.insight and ev.insight.node
		for i = 1, #ev.choices + (if ev.insight then 1 else 0) do
			local found = false
			for _, row in (id and D.Quests.Kit.LORE[id]) or {} do
				if row.historyId == ev.id and row.choice == i then found = true break end
			end
			if not id or not D.Cards.ById[id] or not found then table.insert(missing, ev.id .. ":" .. i) end
		end
	end
	check("역사 사건 79개 모든 선택의 카드 색인: " .. table.concat(missing, ","), count == 79 and #missing == 0)
	local st = S.State.new("england", 1700)
	local ev = D.HistoryEvents.ById.principia
	local card = ev.insight.node
	local function matches()
		local result = {}
		for _, row in D.Quests.Kit.loreFor(st, D.Quests.Kit.LORE, card) or {} do
			if row.title == ev.title then table.insert(result, row.text) end
		end
		return result
	end
	check("미완료 역사 선택 기록 비공개", #matches() == 0)
	st.history = st.history or { seen = {}, fx = {} }
	st.history.seen[ev.id] = #ev.choices + 1
	local lore = matches()
	check("실제 역사 지식 선택만 공개", #lore == 1 and string.find(lore[1], ev.insight.label, 1, true) ~= nil)
	local npcCount, dialogueOK = 0, true
	for _, event in D.Story.Events do
		if string.sub(event.id, 1, 4) == "npc_" then
			npcCount += 1
			dialogueOK = dialogueOK and #event.lines >= 3
		end
	end
	check("항구 인물 164개 실제 대화 배열 보완", npcCount == 164 and dialogueOK)
end

-- 선행·후속 그래프는 기존 판정과 일치하고 분기에서 덮어쓰기가 없어야 한다.
do
	local Q = D.Quests
	local bad = {}
	local visiting, visited = {}, {}
	local function visit(id)
		if visiting[id] then table.insert(bad, "순환:" .. id) return end
		if visited[id] then return end
		visiting[id] = true
		for _, nextId in Q.Followups[id] or {} do
			if not Q.ById[nextId] then table.insert(bad, nextId) else visit(nextId) end
		end
		visiting[id] = nil
		visited[id] = true
	end
	for _, quest in Q.Quests do
		local parents = table.clone(quest.afterAny or {})
		if quest.after then table.insert(parents, quest.after) end
		for _, parent in parents do
			if not Q.ById[parent] or not table.find(Q.Followups[parent] or {}, quest.id) then
				table.insert(bad, quest.id .. ":" .. parent)
			end
		end
		visit(quest.id)
	end
	check("전체 퀘스트 선행·후속 그래프: " .. table.concat(bad, ","), #bad == 0)
	for n = 1, 8 do
		local prefix = "ch" .. tostring(n)
		local list = Q.Followups[prefix .. "_4"] or {}
		check(prefix .. " 두 결말 보존", #list == 2 and table.find(list, prefix .. "_5a") ~= nil and table.find(list, prefix .. "_5b") ~= nil)
		for _, suffix in { "_5a", "_5b" } do
			local id = prefix .. suffix
			check(id .. " 장 완료 식별", Q.ChapterEnd[id] == true)
			check(id .. " 다음 장 연결", if n < 8 then table.find(Q.Followups[id] or {}, "ch" .. tostring(n + 1) .. "_1") ~= nil else Q.Followups[id] == nil)
		end
	end
end

-- 네 장의 복선과 허가증 결말이 실제 사연 데이터에 연결되는지 확인한다.
do
	local linked = true
	for _, chapter in D.Quests.Chapters do
		local hook, ending = S.Quest.storyOf(D.Quests.ById[chapter.first])
		linked = linked and string.find(hook .. ending, "파도", 1, true) ~= nil
		for _, id in chapter.last do
			local quest = D.Quests.ById[id]
			local start, finish = S.Quest.storyOf(quest)
			linked = linked and string.find(start .. finish, "파도", 1, true) ~= nil
			if quest.rewardPermit then
				check(id .. " 개별 결말 및 허가증 안내", string.find(finish, "편지", 1, true) ~= nil and string.find(finish, "길드 허가증", 1, true) ~= nil)
			end
		end
	end
	check("여덟 장 파도 인장 복선·결말 연결", linked)
end

-- 일반 출격은 서버가 함종과 능력치를 정하고 기존 사략선 호출을 보존한다.
do
	local profiles = { pirate = 8, smuggler = 9, supply = 5, warship = 6 }
	for kind, speed in profiles do
		local st = S.State.new("england", 1700)
		local ok = Registry.handlers.Hunt(st, { kind = kind }, ctx)
		local lb = st.lastBattle
		check("해전 함종 " .. kind, ok and lb and lb.enemyKind == kind and D.Ships.Ships[lb.enemyShipId] ~= nil and lb.sim.foe.speed == speed)
	end
	local st = S.State.new("england", 1700)
	local day = st.day
	check("미등록 함종 차단", not Registry.handlers.Hunt(st, { kind = "unknown" }, ctx) and st.day == day and st.pendingBattle == nil)
	check("기존 사략선 유지", Registry.handlers.Hunt(st, {}, ctx) and st.lastBattle.enemyKind == nil and st.lastBattle.sim.foe.speed == 7)
end

-- 밀수선 나포는 서버가 확정한 백병/항복 승리에서만 성공한다.
do
	for _, reason in { "boarded", "surrender", "sunk" } do
		local st = S.State.new("england", 1700)
		local ok = Registry.handlers.Hunt(st, { kind = "smuggler" }, ctx)
		check("밀수선 나포 목표 시작 " .. reason, ok and st.lastBattle.capture == "pending")
		local pb = st.pendingBattle
		-- 정산 분기 단위 검사: 서버가 이미 판정한 전투 결과를 주입한다.
		pb.winner, pb.reason = "a", reason
		local resolved, msg = Registry.handlers.ResolveBattle(st, {}, ctx)
		local captured = reason ~= "sunk"
		check("밀수선 나포 결과 " .. reason, resolved and st.lastBattle.capture == (if captured then "captured" else "failed"))
		check("밀수선 나포 안내 " .. reason, string.find(msg, if captured then "나포 성공" else "나포 실패", 1, true) ~= nil)
		check("밀수선 중복 정산 차단 " .. reason, not Registry.handlers.ResolveBattle(st, {}, ctx))
	end
	local st = S.State.new("england", 1700)
	Registry.handlers.Hunt(st, { kind = "smuggler" }, ctx)
	local sim = st.pendingBattle.sim
	local ok = Registry.handlers.NavalResult(st, { winner = "a", reason = "boarded", elapsed = 600, meHull = sim.me.hull, foeHull = 0, meCrew = sim.me.crew, foeCrew = sim.foe.crew })
	check("침몰 보고의 임의 나포 사유 거부", ok and st.pendingBattle.reason == "sunk")
end

-- 상선 호위: 실제 보호 대상 내구는 서버가 동일 시간 규칙으로 계산한다.
do
	check("상선 호위: 보호 시간 규칙", D.Combat.escortHull(0) == 120 and D.Combat.escortHull(10) == 112 and D.Combat.escortHull(150) == 0)
	for _, elapsed in { 60, 160 } do
		local st = S.State.new("england", 1700)
		check("상선 호위: 출격 " .. elapsed, Registry.handlers.Hunt(st, { kind = "escort" }, ctx))
		local sim = st.pendingBattle.sim
		check("상선 호위: 상선 별도 내구", st.lastBattle.escort.hull == 120 and D.Ships.Ships[st.lastBattle.escort.shipId] ~= nil)
		local ok = Registry.handlers.NavalResult(st, { winner = "a", elapsed = elapsed, meHull = sim.me.hull, foeHull = 0, meCrew = sim.me.crew, foeCrew = sim.foe.crew, escortHull = 120 })
		check("상선 호위: 서버 계산 " .. elapsed, ok and st.pendingBattle.escort.hull == D.Combat.escortHull(elapsed))
		local wins = st.stats.battlesWon
		Registry.handlers.ResolveBattle(st, {}, ctx)
		local survived = elapsed < 150
		check("상선 호위: 보호 성공 조건 " .. elapsed, st.lastBattle.escort.status == (if survived then "saved" else "failed") and st.stats.battlesWon == wins + (if survived then 1 else 0))
		check("상선 호위: 재정산 차단 " .. elapsed, not Registry.handlers.ResolveBattle(st, {}, ctx))
	end
end

-- 해안 요새는 기존 서버 전투에서 포격만 허용한다.
do
	for _, board in { false, true } do
		local st = S.State.new("england", 1700)
		check("요새 포격 출격", Registry.handlers.Hunt(st, { kind = "fort" }, ctx))
		local sim = st.pendingBattle.sim
		check("요새 고정 포대", st.lastBattle.enemyKind == "fort" and sim.foe.speed == 0 and st.pendingBattle.fort)
		local report = { winner = "a", elapsed = 600, meHull = sim.me.hull, foeHull = 0, meCrew = sim.me.crew, foeCrew = sim.foe.crew }
		if board then report.board = { seed = 123, meCrew = sim.me.crew, foeCrew = sim.foe.crew } end
		local ok = Registry.handlers.NavalResult(st, report)
		check("요새 백병전 차단 및 포격 허용", ok == not board)
		if not board then
			local resolved, msg = Registry.handlers.ResolveBattle(st, {}, ctx)
			check("요새 파괴 정산", resolved and string.find(msg, "포대 파괴 완료", 1, true) ~= nil)
			check("요새 중복 정산 차단", not Registry.handlers.ResolveBattle(st, {}, ctx))
		else
			check("요새 자동전투 백병전 없음", st.pendingBattle.reason ~= "boarded" and st.pendingBattle.reason ~= "surrender")
		end
	end
end

-- 신화 보스 체력 단계와 개별 패턴, 시작 최대 체력은 기존 서버 데이터에서 읽는다.
do
	local B = D.Bosses
	check("해상 보스 단계 경계", B.phase(1) == 1 and B.phase(0.71) == 1 and B.phase(0.7) == 2 and B.phase(0.4) == 3 and B.phase(0.15) == 4)
	for _, boss in B.Bosses do
		local patterns = B.Patterns[boss.id]
		local unique = {}
		local valid = patterns ~= nil and #patterns == 4
		for _, p in patterns or {} do
			valid = valid and not unique[p.name] and p.radius > 0 and p.interval >= 1.8
			unique[p.name] = true
		end
		check("해상 보스 고유 단계 패턴 " .. boss.id, valid)
		local st = S.State.new("england", 1700)
		st.careers.battle.level = 10
		if #boss.portIds > 0 then
			st.portId = boss.portIds[1]
			Registry.handlers.ReadSeaLegend(st, { bossId = boss.id })
			S.Boss.recordStoryVoyage(st, boss.portIds[2], st.portId, {})
		else
			S.Boss.recordSeaSighting(st, boss.id, "london", "dublin", true, {})
		end
		local ok = Registry.handlers.ChallengeBoss(st, { bossId = boss.id, sea = #boss.portIds == 0, story = true }, ctx)
		check("해상 보스 최대 체력 및 식별자 " .. boss.id, ok and st.lastBattle.bossId == boss.id and st.pendingBattle.sim.foe.hull == boss.hull and st.pendingBattle.sim.foe.maxHull == boss.hull)
	end
end

-- 입문 의뢰: 기존 서막 보존, 실제 선행·진행·저장 검증.
do
	local st = S.State.new("england", 1700)
	local Q = D.Quests.ById
	local H = Registry.handlers
	local chain = { "tavern_1", "tavern_2", "guild_1", "admiral_1", "guild_2", "admiral_2", "yard_1", "yard_2", "scholar_1", "scholar_2", "palace_1", "palace_2" }
	for i, key in chain do
		local q = Q["intro_" .. key]
		check("입문 동선 " .. key, q and q.starterGiver ~= nil and q.after == (if i == 1 then nil else "intro_" .. chain[i-1]))
	end
	for _, q in D.Quests.Quests do
		if q.starterGiver then
			check("입문 의뢰 실제 행동 필요 " .. q.id, not S.Quest.isAuto(q) and D.Cards.ById[q.loreCardId] ~= nil)
		end
	end
	check("입문 선행 잠금", not S.Quest.visible(st, Q.intro_yard_1))
	st.quests.done.intro_admiral_2 = true
	check("해전 뒤 조선소 의뢰 해금", S.Quest.visible(st, Q.intro_yard_1))
	check("조선소 의뢰는 조건 충족 시 바로 열림",S.Quest.visible(st,Q.intro_yard_1) and not st.quests.active.intro_yard_1)
	local hull = S.State.shipDef(st).hull
	st.ship.hull = hull - 1
	check("손상 선체 정비 전 미완료",S.Quest.progressAny(st,Q.intro_yard_1)==0)
	local beforeRepair=S.Quest.actionEvidence(st,"Repair")
	check("정비 후 실제 조건 충족",H.Repair(st,{amount=1}) and S.Quest.progressAny(st,Q.intro_yard_1)==1)
	S.Quest.autoReport(st,{},"Repair",beforeRepair)
	local restored = S.State.sanitize(S.State.serialize(st))
	check("입문 의뢰 저장 복원", restored and restored.quests.done.intro_yard_1 and restored.quests.done.intro_admiral_2)
	check("카드 배틀 연습전 선행", Q.intro_card_2.after == "intro_card_1" and Q.intro_card_3.after == "intro_card_2")
	st.quests.done.intro_card_1 = true
	check("카드 연습전 조건 후 열림",S.Quest.visible(st,Q.intro_card_2) and not st.quests.active.intro_card_2)
	st.cardbook = st.cardbook or {}
	st.cardbook.practiceDone = false
	check("연습전 미승리", S.Quest.progressAny(st,Q.intro_card_2) == 0)
	st.cardbook.practiceDone = true
	check("연습전 승리 판정", S.Quest.progressAny(st,Q.intro_card_2) == 1)
end

-- 동료 직책 패시브: 정확한 직책, 숙련 경계, 상한, 기존 저장 호환.
do
	local st = S.State.new("england", 1700)
	check("동료 없이 해전 패시브 없음", #S.Perk.navalDuty(st).entries == 0)
	table.insert(st.companions, "c_halley")
	st.stations.gunner = "c_halley"
	check("추천 직책 불일치 비활성", #S.Perk.navalDuty(st).entries == 0)
	local wrongPerk, wrongFit, wrongAffinity = S.Perk.companionPerk(st, "c_halley")
	check("고유 패시브 부적합 보정 유지", wrongFit == D.Specialties.STATION_MISMATCH and wrongAffinity == 1 and math.abs(wrongPerk.speedMult - D.Specialties.CompanionById.c_halley.perk.speedMult * wrongFit) < 0.00001)
	st.stations.gunner = nil
	st.stations.helm = "c_halley"
	st.affinity.c_halley = 70
	local rightPerk, rightFit, rightAffinity = S.Perk.companionPerk(st, "c_halley")
	check("고유 패시브 친밀도·적합 보정 유지", rightFit == D.Specialties.STATION_MATCH and rightAffinity == D.Specialties.affinityMult(70) and math.abs(rightPerk.speedMult - D.Specialties.CompanionById.c_halley.perk.speedMult * rightFit * rightAffinity) < 0.00001)
	local duty = S.Perk.navalDuty(st)
	check("적합 조타수 1단계", #duty.entries == 1 and duty.speed == 0.01)
	st.companionDutyXp.c_halley = 4
	S.Perk.settleNavalDuty(st, { winner = "a", duty = duty, startHull = st.ship.hull, startCrew = st.ship.crew }, {})
	check("직책 숙련 단계 성장", S.Perk.dutyInfo(st, "c_halley").level == 2)
	st.companionDutyXp.c_halley = 50
	S.Perk.settleNavalDuty(st, { winner = "a", duty = duty, startHull = st.ship.hull, startCrew = st.ship.crew }, {})
	check("직책 숙련 상한", st.companionDutyXp.c_halley == 50 and math.abs(S.Perk.navalDuty(st).speed - 0.03) < 0.00001)
	local saved = S.State.serialize(st)
	local restored = S.State.sanitize(saved)
	check("동료 직책 숙련 저장 복원", restored.companionDutyXp.c_halley == 50)
	saved.companionDutyXp = nil
	check("기존 저장 직책 숙련 기본값", S.Perk.dutyInfo(S.State.sanitize(saved), "c_halley").level == 1)
end

-- 해전 동료 직업 지원은 직책 배치와 무관하며 기존 직책 패시브와 중복 가산하지 않는다.
do
	local st = S.State.new("england", 1700)
	st.companions = { "t_surgeon", "t_priest", "t_purser", "t_navigator" }
	st.stations = {}
	st.companionDutyXp.t_priest = 50
	st.companionDutyXp.t_purser = 50
	local fighter = S.Battle.playerFighter(st)
	local duty = fighter.duty
	check("미배치 동료 해전 지원", duty.medic == 0.05 and duty.speed == 0.01 and math.abs(duty.morale - 0.15) < 0.00001 and math.abs(duty.supplies - 0.15) < 0.00001)
	st.stations.surgeon = "t_surgeon"
	check("직책과 동료 지원 중복 금지", S.Battle.playerFighter(st).duty.medic == 0.05)
	-- 최소 정수 회복량을 확실히 검사할 수 있는 독립 정산 표본.
	local startCrew = 40
	st.ship.crew = 1
	st.ship.supplies = 20
	st.morale = 40
	st.lastBattle = {}
	local loss = startCrew - 1
	local treatment = math.floor(loss * duty.medic)
	local expected = math.min(20, loss - treatment, math.floor(loss * duty.supplies))
	S.Perk.settleNavalDuty(st, { winner = "a", duty = duty, startHull = st.ship.hull, startCrew = startCrew }, {})
	check("상인 실제 보급 사용과 선원 회복", st.ship.supplies == 20 - expected and st.ship.crew == 1 + treatment + expected)
	check("성직자 실제 선원 손실 기준 사기 회복", st.morale == 40 + math.floor(loss * duty.morale))
	check("미배치 동료 숙련 성장", st.companionDutyXp.t_navigator == 1)
	local receipts = {}
	for _, receipt in st.lastBattle.companionSupport do receipts[receipt.field] = receipt end
	check("해전 정산 실제 발동 증빙", receipts.medic and receipts.medic.amount == treatment and receipts.supplies and receipts.supplies.amount == expected and receipts.morale and receipts.morale.amount == math.floor(loss * duty.morale))
	S.Perk.settleNavalDuty(st, { winner = "a", duty = duty, startHull = st.ship.hull, startCrew = st.ship.crew }, {})
	check("손실 없는 경우 연출 없음", #st.lastBattle.companionSupport == 0)
end

-- 직책 비교는 실제 교환과 일치하고, 미리보기만으로 저장 상태를 변경하지 않는다.
do
	local st = S.State.new("england", 1700)
	table.insert(st.companions, "c_halley")
	table.insert(st.companions, "c_wren")
	st.stations.helm = "c_wren"
	st.stations.boatswain = "c_halley"
	st.companionDutyXp.c_halley = 50
	local before = S.Perk.fleetPassive(st)
	local changes = S.Perk.stationPreview(st, "c_halley", "helm")
	check("직책 미리보기 상태 불변", st.stations.helm == "c_wren" and st.stations.boatswain == "c_halley" and st.companionDutyXp.c_halley == 50)
	check("직책 미리보기 비영입 제한", S.Perk.stationPreview(st, "t_surgeon", "surgeon") == nil)
	local ok = S.Perk.handlers.Station(st, { companionId = "c_halley", station = "helm" })
	local after = S.Perk.fleetPassive(st)
	check("실제 자리 교환", ok and st.stations.helm == "c_halley" and st.stations.boatswain == "c_wren")
	local seen, matched = {}, true
	for _, change in changes or {} do
		seen[change.label] = true
		matched = matched and math.abs(change.before - (before[change.label] or 0)) < 0.000001 and math.abs(change.after - (after[change.label] or 0)) < 0.000001
	end
	for label, value in after do
		if math.abs(value - (before[label] or 0)) > 0.000001 and not seen[label] then matched = false end
	end
	check("직책 미리보기와 실제 효과 일치", matched and changes ~= nil and #changes > 0)
	check("함대 해전 숙련 및 정비 합계", math.abs(after["해전 이동 속도"] - 0.03) < 0.000001 and math.abs(after["승리 후 이번 전투 기함 손실 일부 복구"] - 0.05) < 0.000001)
	check("동일 직책 미리보기 거절", S.Perk.stationPreview(st, "c_halley", "helm") == nil)
end

-- 추천 배치: 해전 효과 우선, 친밀도 동률 기준, 현재 배치 불변 및 확정 결과 일치.
do
	local st = S.State.new("england", 1700)
	table.insert(st.companions, "c_halley")
	table.insert(st.companions, "c_huygens")
	table.insert(st.companions, "c_wren")
	st.stations.helm = "c_halley"
	st.affinity.c_halley = 100
	st.companionDutyXp.c_huygens = 50
	local changes, seats = S.Perk.stationPreview(st)
	check("추천 배치 숙련 효과 우선", seats and seats.helm == "c_huygens" and seats.boatswain == "c_wren")
	check("추천 배치 미리보기 원본 유지", st.stations.helm == "c_halley" and st.stations.boatswain == nil)
	local before = S.Perk.fleetPassive(st)
	local ok = S.Perk.handlers.AutoStations(st)
	local after = S.Perk.fleetPassive(st)
	local matched = ok and changes ~= nil
	for station, id in seats or {} do matched = matched and st.stations[station] == id end
	for _, change in changes or {} do
		matched = matched and math.abs(change.before - (before[change.label] or 0)) < 0.000001 and math.abs(change.after - (after[change.label] or 0)) < 0.000001
	end
	check("추천 배치 확정과 미리보기 일치", matched)
	st.companionDutyXp.c_halley = 50
	local _, tied = S.Perk.stationPreview(st)
	check("추천 배치 동률 친밀도 우선", tied and tied.helm == "c_halley")
	st.affinity.c_huygens = 100
	local _, stable = S.Perk.stationPreview(st)
	check("추천 배치 완전 동률 기존 자리 유지", stable and stable.helm == "c_huygens")
end

-- 목적별 추천: 기존 고유 능력과 직책 숙련을 각각 비교하고 실제 배치에 동일한 목적을 사용한다.
do
	local st = S.State.new("england", 1700)
	st.companions = { "c_halley", "c_harrison", "c_boyle", "c_linnaeus" }
	st.stations.helm = "c_halley"
	st.companionDutyXp.c_halley = 50
	local _, battle = S.Perk.stationPreview(st, nil, nil, "battle")
	local changes, trade = S.Perk.stationPreview(st, nil, nil, "trade")
	local _, explore = S.Perk.stationPreview(st, nil, nil, "explore")
	check("해전 추천 숙련 우선", battle and battle.helm == "c_halley")
	check("교역 추천 항해와 판매 우선", trade and trade.helm == "c_harrison" and trade.scholar == "c_boyle")
	check("탐험 추천 발견 분야 우선", explore and explore.helm == "c_halley" and explore.scholar == "c_linnaeus")
	check("목적 변경 미리보기 원본 유지", st.stations.helm == "c_halley" and st.stations.scholar == nil)
	check("알 수 없는 추천 목적 거절", S.Perk.handlers.AutoStations(st, { mode = "invalid" }) == false and S.Perk.stationPreview(st, nil, nil, "invalid") == nil)
	local before = S.Perk.fleetPassive(st)
	local ok = S.Perk.handlers.AutoStations(st, { mode = "trade" })
	local after = S.Perk.fleetPassive(st)
	local matched = ok and changes ~= nil
	for station, id in trade or {} do matched = matched and st.stations[station] == id end
	for _, change in changes or {} do
		matched = matched and math.abs(change.before - (before[change.label] or 0)) < 0.000001 and math.abs(change.after - (after[change.label] or 0)) < 0.000001
	end
	check("목적별 추천 확정과 미리보기 일치", matched)
end

-- 일반/보스 해전의 실제 서버 결과 처리: 손실 복구, 승리 숙련, 재정산 차단.
do
	for _, isBoss in { false, true } do
		local st = S.State.new("england", 1700)
		table.insert(st.companions, "c_wren")
		table.insert(st.companions, "t_surgeon")
		st.stations.boatswain = "c_wren"
		st.stations.surgeon = "t_surgeon"
		st.companionDutyXp.c_wren = 50
		st.companionDutyXp.t_surgeon = 30
		local started
		if isBoss then
			st.careers.battle.level = 30
			S.Boss.recordSeaSighting(st, "kraken", "london", "dublin", true, {})
			started = Registry.handlers.ChallengeBoss(st, { bossId = "kraken", sea = true, story = true }, ctx)
		else
			started = Registry.handlers.Hunt(st, { kind = "pirate" }, ctx)
		end
		local pb = st.pendingBattle
		local label = if isBoss then "보스" else "일반"
		check(label .. " 해전 직책 패시브 전달", started and pb and pb.sim.me.duty and #pb.duty.entries == 2)
		if pb and pb.duty then
			-- 서버가 판정한 승리·손실을 정산에 주입 (기존 해전 분기 시험과 동일).
			pb.winner, pb.reason = "a", "sunk"
			pb.hull = math.max(1, pb.startHull - 40)
			pb.crew = math.max(1, pb.startCrew - 20)
			local hull = pb.hull + math.floor((pb.startHull - pb.hull) * pb.duty.repair)
			local crew = pb.crew + math.floor((pb.startCrew - pb.crew) * pb.duty.medic)
			local ok = Registry.handlers.ResolveBattle(st, {}, ctx)
			check(label .. " 해전 실제 손실 복구", ok and st.ship.hull == hull and st.ship.crew == crew)
			check(label .. " 해전 승리 숙련", st.companionDutyXp.c_wren == 50 and st.companionDutyXp.t_surgeon == 31)
			check(label .. " 해전 중복 정산 차단", not Registry.handlers.ResolveBattle(st, {}, ctx) and st.companionDutyXp.t_surgeon == 31)
		end
	end
end

-- 입문 심화: 선행 잠금·수락 후 실제 서버 상태·저장 호환.
do
	local st = S.State.new("england", 1700)
	local Q = D.Quests.ById
	local H = Registry.handlers
	local ids = { "intro_yard_3", "intro_gear_1", "intro_support_1", "intro_mastery_1", "intro_cannon_1" }
	for _, id in ids do
		local q = Q[id]
		check("심화 의뢰 선행 잠금 " .. id, not S.Quest.visible(st, q))
		st.quests.done[q.after] = true
		check("심화 의뢰 조건 열림 "..id,S.Quest.visible(st,q) and not st.quests.active[id])
		check("심화 의뢰 초기 미완료 " .. id, S.Quest.progress(st, q) == 0)
	end
	st.ship.plating = 1
	check("선체 보강 실제 상태", S.Quest.progressAny(st,Q.intro_yard_3) == 1)
	st.ship.cannon = "culverin"
	check("함포 교체 실제 상태", S.Quest.progressAny(st,Q.intro_cannon_1) == 1)
	table.insert(st.gear.owned, "sextant")
	check("장비 보유만으로 완료 금지", S.Quest.progressAny(st,Q.intro_gear_1) == 0)
	local beforeGear=S.Quest.actionEvidence(st,"ToggleGear")
	check("장비 실제 장착",H.ToggleGear(st,{gearId="sextant"})==true and S.Quest.progressAny(st,Q.intro_gear_1)==1)
	S.Quest.autoReport(st,{},"ToggleGear",beforeGear)
	table.insert(st.companions, "c_halley")
	check("동료 영입만으로 완료 금지", S.Quest.progressAny(st,Q.intro_support_1) == 0)
	st.stations.gunner = "c_halley"
	check("동료 다른 직책 배치 미완료", S.Quest.progressAny(st,Q.intro_support_1) == 0)
	st.stations.gunner = nil
	st.stations.helm = "c_halley"
	check("동료 추천 직책 실제 배치", S.Quest.progressAny(st,Q.intro_support_1) == 1)
	st.weaponPractice["sword"] = 1
	check("무기 숙련 실제 경험치", S.Quest.progressAny(st,Q.intro_mastery_1) == 1)
	local restored = S.State.sanitize(S.State.serialize(st))
	check("심화 의뢰 저장 복원", restored and restored.quests.done.intro_gear_1 and restored.quests.done.intro_guild_2)
end

-- [입문 의뢰 자동 정산] 실제 서버 서비스 경로의 회귀시험 (Studio 실플레이 아님).
do
	local st = S.State.new("england", 1700)
	local H, Q = Registry.handlers, D.Quests.ById
	local first, second = Q.intro_tavern_1, Q.intro_tavern_2
	if not table.find(st.companions, "c_halley") then table.insert(st.companions, "c_halley") end
	for station in st.stations do st.stations[station] = nil end
	S.Quest.autoReport(st, {})
	check("입문 자동 정산: 화면 열람 시 지급 금지",not st.quests.done[first.id])
	check("입문 자동 정산: 선행 잠금",not S.Quest.visible(st,second))
	local coins=st.coins
	check("입문 정산: 이미 함께하는 실제 동료 확인",H.Claim(st,{questId=first.id})==true)
	local receipt = st._questRewards and st._questRewards[first.id]
	check("입문 자동 정산: 완료와 지급", st.quests.done[first.id] == true and st.quests.active[first.id] == nil
		and receipt and receipt.coins == first.rewardCoins and receipt.fame == first.rewardFame and st.coins >= coins + first.rewardCoins)
	coins = st.coins
	check("입문 자동 정산: 수동 재청구 차단", H.Claim(st, { questId = first.id }) == false and st.coins == coins)
	check("입문 자동 정산: 재수락 차단", H.Accept(st, { questId = first.id }) == false and st.coins == coins)
	check("입문 정산: 앞 장 완료로 배치가 열림",S.Quest.visible(st,second) and not st.quests.active[second.id])
	S.Quest.autoReport(st,{})
	check("입문 정산: 직책 미배치 상태 유지",not st.quests.done[second.id] and not st.quests.active[second.id])
	coins=st.coins
	local beforeStation=S.Quest.actionEvidence(st,"Station")
	check("입문 정산: 실제 직책 요청",H.Station(st,{companionId="c_halley",station="helm"})==true)
	S.Quest.autoReport(st,{},"Station",beforeStation)
	local nextReceipt = st._questRewards and st._questRewards[second.id]
	check("입문 자동 정산: 직책 목표와 보상", st.quests.done[second.id] == true and st.quests.active[second.id] == nil
		and nextReceipt and nextReceipt.coins == second.rewardCoins and st.coins >= coins + second.rewardCoins)
	coins = st.coins
	check("입문 자동 정산: 두 번째 중복 지급 차단", H.Claim(st, { questId = second.id }) == false and st.coins == coins)
	local restored = S.State.sanitize(S.State.serialize(st))
	check("입문 자동 정산: 완료와 직책 저장 복원", restored and restored.quests.done[first.id] == true
		and restored.quests.done[second.id] == true and restored.stations.helm == "c_halley")
end


-- [학자 읽기 문제] 카드 원본, 백과에서 실제 선택하는 데이터와 기존 보상 판정 경로를 같이 확인한다.
do
	local bank = require("./Shared/KnowledgeQuizExpansion")
	local taxonomy = require("./Shared/KnowledgeTaxonomy")
	local old = assert(KC.Wiki.nav_portolan)
	check("기존 항해 읽기 문제 보존", #old.quiz == 3 and old.quiz[1].answer == 2)
	local entries, questions, primary = 0, 0, {}
	local prompts = {}
	for id, row in bank do
		entries += 1
		local card, resolved = KC.ById[id], KC.Wiki[id]
		assert(card and resolved == row, "백과 퀴즈에 연결되지 않은 카드: " .. id)
		local discipline = assert(taxonomy.path(id).discipline, "주학문 없음: " .. id)
		assert(discipline ~= "navigation", "비항해 문제 묶음에 항해술 카드가 들어옴: " .. id)
		primary[discipline] = true
		assert(type(row.quizSource) == "string" and #row.quizSource > 0 and #row.sections >= 2, "읽을 근거 없음: " .. id)
		assert(row.quizSources and #row.quizSources > 0, "원전 출처 없음: " .. id)
		for _, source in row.quizSources do assert(#source.label > 0 and source.url:sub(1,8) == "https://", id) end
		local answers, tiers = {}, { "basic", "applied", "advanced" }
		assert(row.quiz and #row.quiz == #tiers, "카드당 3개 검증 문항: " .. id)
		for i, item in row.quiz do
			questions += 1
			assert(item.tier == tiers[i] and item.explanation and #item.explanation > 0, id)
			assert(#item.options == 4 and item.options[item.answer] ~= nil and #item.q > 0 and not prompts[item.q], id)
			prompts[item.q] = true
			local unique = {}
			for _, choice in item.options do assert(#choice > 0 and not unique[choice], id); unique[choice] = true end
			answers[i] = item.answer
		end
		local state = { discovered = {}, coins = 10, fame = 2 }
		assert(KC.GradeQuiz(state,{id=id,answers=answers}) == false and state.coins == 10, id)
		state.discovered[id] = true
		assert(KC.GradeQuiz(state,{id=id,answers={}}) == false and not state.wikiQuiz[id], id)
		local wrong = table.clone(answers)
		wrong[2] = wrong[2] % 4 + 1
		assert(KC.GradeQuiz(state,{id=id,answers=wrong}) == false and not state.wikiQuiz[id] and state.fame == 2, id)
		assert(KC.GradeQuiz(state,{id=id,answers=answers}) == true and state.wikiQuiz[id], id)
		assert(state.coins == 10 + KC.QuizReward.coins and state.fame == 2 + KC.QuizReward.fame, id)
		assert(KC.GradeQuiz(state,{id=id,answers=answers}) == false and state.coins == 10 + KC.QuizReward.coins, id)
	end
	local count = 0
	for _ in primary do count += 1 end
	check("비항해 백과 12학문 이상, 검증된 4지선다 36문제 이상", entries >= 12 and count >= 12 and questions >= 36)
end


-- One autonomous irrigation pilot: real existing discovery/report/study → opted-in city dossier.
do
	local eco: any = D.Economy
	local project: any = eco.QANAT_STUDY
	local node: any = eco.CIVIL_TECH_BY_ID[project.technology]
	local actions: any = Registry.handlers
	local econ: any = S.Econ
	local state: any = S.State.new("ottoman",1650)
	local fieldRng={rng=function() return 0 end}
	state.portId=project.portId
	state.careers.adventure.level=8
	state.ship.supplies=200
	for _,id in { "ast_polaris", "ast_moon_phases", "ast_orion" } do
		state.discovered[id],state.reported[id]=true,true -- established prior reports keep the existing geography gate
	end
	local initial=eco.newWorld({seed=21910,year=1650})
	local city=initial.towns[project.portId]
	city.stage,city.pop,city.treasury=3,6000,10000
	city.tech.craft,city.bld.farm,city.stock.iron=1.30,50,8
	local persisted: any=eco.snapshot(initial)
	persisted.revision=1
	local calls=0
	local failOnce=true
	local store: any={}
	function store:GetAsync() return persisted end
	function store:UpdateAsync(_,update)
		calls+=1
		if failOnce then failOnce=false; error("timeout") end
		local new=update(persisted)
		if new then persisted=new end
		return new
	end
	econ.reset()
	econ.bindStore(store,"qanat-fixture")
	local function display(): any return econ.town(state,project.portId).technology.qanatStudy end
	local function localTechRows(town: any): any
		local view = eco.technologyView(town, 1650)
		local rows = {}
		for _, row in ipairs(view.rows) do rows[row.id] = true end
		return { total = view.total, qanat = rows[project.technology] == true, loom = rows.hand_loom == true,
			audit = rows.civic_appropriation_audit == true, repertoire = rows.performance_repertory == true }
	end
	local lisbonRows, londonRows, qanatRows = localTechRows(initial.towns.lisbon), localTechRows(initial.towns.london), localTechRows(city)
	local veracruzRows = localTechRows(initial.towns.veracruz)
	check("관개·직조·예산·공연: 공통 13종 보존, 각 현지 기술은 해당 도시만", #eco.CIVIL_TECH==13
		and lisbonRows.total==13 and not lisbonRows.qanat and not lisbonRows.loom and not lisbonRows.audit and not lisbonRows.repertoire
		and londonRows.total==16 and not londonRows.qanat and londonRows.loom and londonRows.audit and londonRows.repertoire
		and qanatRows.total==14 and qanatRows.qanat and not qanatRows.loom and not qanatRows.audit and not qanatRows.repertoire
		and veracruzRows.repertoire
		and eco.technologyStatus(initial.towns.london,node)=="outside")
	check("관개: 원본 항구에서 실제 탐험으로 지리 카드 획득", actions.Explore(state,{siteId="bandar_hormuz"},fieldRng)
		and state.discovered[project.geography] and state.cardOrigins[project.geography].siteId=="bandar_hormuz")
	check("관개: 카드 보유·가짜 제출 정보로는 연구/접수 불가", display().status=="report"
		and not actions.StudyKnowledgeCard(state,{cardId=project.finding}) and not actions.FileQanatStudy(state,{approval=true}))
	local branches: any=D.KnowledgeTree.ById
	check("관개: 지리 보고와 토목공학 결과는 실제 다른 분야", branches[project.geography].disc=="geography" and branches[project.finding].disc=="civil_engineering")
	check("관개: 원래 지리 보고만으로는 도시 세계 권한이나 결과가 생기지 않음",
		actions.ReportKnowledge(state,{scholarId="port_report",cardId=project.geography})
		and display().status=="study" and not actions.FileQanatStudy(state,{finding=project.finding}))
	check("관개: 원래 현지 문헌 연구 후에 결과 지식과 제출만 열림",
		actions.StudyKnowledgeCard(state,{cardId=project.finding}) and state.discovered[project.finding]
		and state.cardOrigins[project.finding].method=="research"
		and state.cardOrigins[project.finding].portId==project.portId and display().canFile and calls==0)
	local personalCoins,personalFame=state.coins,state.fame
	state.portId="london"
	check("관개: 원격 제출과 다른 도시 화면에서 접수 불가", not actions.FileQanatStudy(state,{portId=project.portId})
		and econ.town(state,"london").technology.qanatStudy==nil)
	state.portId=project.portId
	check("관개: 직접 제출은 접수 대기로만 표시, 반복 제출과 자원 변경 금지", actions.FileQanatStudy(state,{})
		and display().status=="pending" and not actions.FileQanatStudy(state,{}) and not persisted.towns[project.portId].qanatDossier)
	check("관개: 저장 실패는 정치 장부의 성공이나 실용화가 아님", not econ.sync(state,true)
		and display().status=="pending" and not persisted.towns[project.portId].qanatDossier)
	check("관개: 실제 공유 저장 후 접수, 개인·도시 보상/시설은 건드리지 않음", econ.sync(state,true)
		and display().status=="filed" and persisted.towns[project.portId].qanatDossier==true
		and not persisted.towns[project.portId].civTech[project.technology]
		and state.coins==personalCoins and state.fame==personalFame)
	local live: any=eco.restoreWorld(persisted)
	local control: any=eco.restoreWorld(persisted)
	local a,b=live.towns[project.portId],control.towns[project.portId]
	b.qanatDossier=nil
	a.stage=2
	check("관개: 도시 발전 조건", eco.technologyStatus(a,node)=="city")
	a.stage,a.bld.farm=3,0
	check("관개: 기존 농장 조건", eco.technologyStatus(a,node)=="facility")
	a.bld.farm,a.tech.craft=b.bld.farm,1.24
	check("관개: 연구 점수 조건", eco.technologyStatus(a,node)=="research")
	a.tech.craft,a.stock.iron=b.tech.craft,0
	check("관개: 실제 현지 철 재고 조건", eco.technologyStatus(a,node)=="resource")
	a.stock.iron,a.treasury=b.stock.iron,259
	check("관개: 독립 도시 국고 조건", eco.technologyStatus(a,node)=="capital")
	a.treasury=b.treasury
	eco.adoptTechnologies(a)
	eco.adoptTechnologies(b)
	check("관개: 기존 보고 경로가 읽는 일반 채택 함수는 적용하지 않음", eco.technologyStatus(a,node)=="ready")
	eco.stepCivilization(live,a,120,40,40)
	eco.stepCivilization(control,b,120,40,40)
	check("관개: 도시 하루가 조건 충족 때 국고 한 번 차감, 철 미차감, 식량 계수만 증가", eco.technologyStatus(a,node)=="adopted"
		and math.abs(b.treasury-a.treasury-260)<1e-6 and a.stock.iron==b.stock.iron
		and math.abs(a.civBonus.food-b.civBonus.food-0.02)<1e-6)
	local resumed: any=eco.restoreWorld(eco.snapshot(live))
	check("관개: 세계 다시 불러오기에서 승인·채택·적용 계수 유지", resumed.towns[project.portId].qanatDossier
		and resumed.towns[project.portId].civTech[project.technology] and resumed.towns[project.portId].civBonus.food==a.civBonus.food)
	local rc=resumed.towns[project.portId]
	local noSecondApplication: any=eco.restoreWorld(eco.snapshot(live))
	local clone=noSecondApplication.towns[project.portId]
	clone.qanatDossier=nil -- compare identical restored worlds with or without the ability to invoke this action
	eco.stepCivilization(noSecondApplication,clone,120,40,40)
	eco.stepCivilization(resumed,rc,120,40,40)
	check("관개: 동일한 저장을 다시 열어 다음 날도 재구매 없음", math.abs(clone.treasury-rc.treasury)<1e-6 and rc.civBonus.food==clone.civBonus.food)
	econ.reset()
	econ.bindStore(nil)
end


-- [런던 민간 공방] 실제 탐험·연구·보고·정규 매입 뒤만 동선을 만들고,
-- 같은 개인 저장의 동선을 실제 소비해 별개 유도 장치로 바꾼다.
do
	local function runInductionWorkshop()
		local H, W = Registry.handlers, S.InductionWorkshop
		local qty = function(st, good) return st.cargo[good] or 0 end
		local function step(st, job, extra)
			return H.CraftInductionApparatus(st, if extra then extra else { job = job }, ctx)
		end
		local function research(st, id) return H.StudyKnowledgeCard(st, { cardId = id }, ctx) end
		local function report(st, id) return H.ReportKnowledge(st, { scholarId = "port_report", cardId = id }, ctx) end
		local function explore(st, site, pick) return H.Explore(st, { siteId = site }, { rng = function() return pick end, market = ctx.market }) end
		local function workshop(st) return W.viewOf(st, S.Econ.town(st, "london")) end
		local sr, br, fr, mr = "study_faraday_induction_ring", "study_bockler_watermill_drive",
			"study_electric_generator_principle", "study_coalbrookdale_iron_records"
		local st = S.State.new("england", 1517)
		st.portId = "london"
		st.coins, st.ship.supplies, st.careers.adventure.level = 12000, 500, 4
		check("공방: 1517년 세이브에 원료 없이 장치·발전 정보를 강제로 생산할 수 없음",
			not step(st, "assemble", { job = "assemble", quantity = 100, generator = true }) and not st.inductionWorkshop and not workshop(st))
		check("공방: 런던 기존 투자와 등록 모델, 실제 세계 공방을 확인",
			H.Invest(st, { amount = 1000 }, ctx) and D.AssetIds["Town/london_bld_smithy"] == 139203468999044
				and (S.Econ.town(st, "london").buildings.workshop or 0) >= 1)
		st.day = (1831 - st.startYear) * 365
		check("공방: 현재 런던 현장·연구·보고로 물리학 사료를 확보",
			explore(st, "auto_physics_london_mid", 0) and report(st, "phy_magnetism") and research(st, sr) and report(st, sr))
		st.portId = "antwerp"
		S.Discovery.grantVisitCards(st, "antwerp", {})
		check("공방: 별개 안트베르펀 입항·연구·보고로 역학 사료를 확보",
			report(st, "industry_watermill") and research(st, br) and report(st, br))
		st.portId = "london"
		check("공방: 두 실제 보고를 합친 연구, 결과의 미보고만으로는 가공 불가",
			research(st, fr) and not step(st, "draw") and report(st, fr))
		st.portId = "bordeaux"
		check("공방: 기존 광물학 보고 조건을 정상 화학 연구로 연다",
			explore(st, "auto_chemistry_bordeaux_low", 0) and report(st, "chem_distillation"))
		st.portId = "london"
		check("공방: 런던의 두 번째 화학 보고와 실제 광물학 개방",
			explore(st, "auto_chemistry_london_low", 0) and report(st, "chem_acid_base")
				and D.KnowledgeTree.disciplineOpen(st, "mineralogy"))
		st.portId = "edinburgh"
		check("공방: 로디언 탄광의 실제 표본과 기존 보고", explore(st, "edinburgh_colliery", 0) and report(st, "min_coal_seam"))
		st.portId = "amsterdam"
		check("공방: 암스테르담 현장의 실제 철광석과 기존 보고",
			explore(st, "survey_01", .2) and st.discovered.min_iron_ore and report(st, "min_iron_ore"))
		st.portId = "london"
		check("공방: 별개 야금 기록의 기존 정상 연구와 보고", research(st, mr) and report(st, mr))
		check("공방: 네 정식 근거만으로 실물·화물이 새로 생기지 않음", not st.inductionWorkshop and not step(st, "draw"))
		local function buy(port, good, amount)
			st.portId = port
			return H.Invest(st, { amount = 1000 }, ctx) and H.Buy(st, { goodId = good, amount = amount }, ctx)
		end
		check("공방: 정규 교역의 구리·철·면화 실제 매입 경로",
			buy("nagasaki", "copper", 2) and buy("gothenburg", "iron", 2) and buy("tunis", "cotton", 1))
		check("공방: 타지·임의 출력은 권한도 화물 차감도 없음",
			not step(st, "draw") and not step(st, "custom") and qty(st, "copper") == 2)
		st.portId = "london"
		local foreign = S.State.sanitize(S.State.serialize(st))
		if foreign.cardOrigins[fr] then foreign.cardOrigins[fr].portId = "antwerp" end
		check("공방: 단순 카드 보유·보고 문자열이나 잘못된 연구 출처로 가공 불가",
			not step(foreign, "draw") and qty(foreign, "copper") == 2)
		local originalAsset = D.AssetIds
		D.AssetIds = {}
		check("공방: 등록 공방 모델이 없으면 차감 없이 중지", not step(st, "draw") and qty(st, "copper") == 2)
		D.AssetIds = originalAsset
		local beforeCoins, beforeFame = st.coins, st.fame
		local before = workshop(st)
		check("공방: 실제 개인 행동 뷰 — 동선 작업만 열리고 조립은 동선 부족",
			before and before.copperWire == 0 and before.inductionRing == 0 and not before.jobs[1].blocked and before.jobs[2].blocked ~= nil)
		check("공방: 보낸 수량이 아니라 기존 실물 구리 화물 1개만 한 번 소비",
			step(st, "draw", { job = "draw", quantity = 999, copper = 0 }) and qty(st, "copper") == 1
				and st.inductionWorkshop.copperWire == 1 and st.inductionWorkshop.inductionRing == 0
				and not step(st, "draw") and qty(st, "copper") == 1)
		st = S.State.sanitize(S.State.serialize(st))
		local restored = workshop(st)
		check("공방: 동선 첫 결과는 저장 후 기존 개인 장부에 한 타래로 복원",
			restored and restored.copperWire == 1 and not restored.jobs[2].blocked and not step(st, "draw"))
		local missingCotton = S.State.sanitize(S.State.serialize(st))
		missingCotton.cargo.cotton = nil
		check("공방: 면화 하나라도 없으면 철과 동선을 포함하여 전부 보존",
			not step(missingCotton, "assemble") and qty(missingCotton, "iron") == 2
				and missingCotton.inductionWorkshop and missingCotton.inductionWorkshop.copperWire == 1)
		check("공방: 동선 한 타래·순수 화물 철 원료·면화 차감과 실험 장치 한 개 확정",
			step(st, "assemble") and qty(st, "copper") == 1 and qty(st, "iron") == 1 and qty(st, "cotton") == 0
				and st.basis.cotton == nil and st.inductionWorkshop.copperWire == 0 and st.inductionWorkshop.inductionRing == 1)
		local deep = S.State.sanitize(S.State.serialize(st))
		local result = S.View.build(deep, ctx).inductionWorkshop
		check("공방: 다시 접속해도 동일 실험 장치·준비 상태와 자원·코인·명성 보존",
			result and result.copperWire == 0 and result.inductionRing == 1 and result.jobs[1].blocked and result.jobs[2].blocked
				and not step(deep, "assemble") and not step(deep, "draw") and qty(deep, "copper") == 1 and qty(deep, "iron") == 1
				and deep.coins == beforeCoins and deep.fame == beforeFame)
		local forged = S.State.serialize(deep)
		forged.inductionWorkshop = { version = 1, copperWire = 1, inductionRing = 1, wireDay = deep.day, ringDay = deep.day }
		check("공방: 동선·장치 두 개를 동시에 위조한 비정상 저장은 실물로 복원하지 않음",
			S.State.sanitize(forged).inductionWorkshop == nil)
		check("공방: 별개 기술·시장·세계 전력을 몰래 활성화하지 않음", D.Ports.Goods.electric_generator == nil
			and D.Ports.Goods.copper_wire == nil and D.Ports.Goods.induction_ring == nil
			and D.Economy.CIVIL_TECH_BY_ID.electric_generator == nil and #D.Economy.CIVIL_TECH == 13)
	end
	runInductionWorkshop()
end

print(string.format("지식=전투 테스트: 통과 %d, 실패 %d", pass, fail))
if fail > 0 then error("지식=전투 테스트 실패") end

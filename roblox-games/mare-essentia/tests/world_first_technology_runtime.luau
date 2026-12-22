--!nonstrict
return function(E: any, check: (string, any, any?) -> ())
	local F = require("./Services/WorldFirstTechnology")
	local econ = require("./Services/Econ")
	local ports = require("./Shared/Ports")
	local routes = require("./Shared/FirstTechnologyResearch")
	local D: any = { Economy = E, Ports = ports, FirstTechnologyResearch = routes }
	local storeData: any = {}
	local failRead, loseAck = false, false
	local store: any = {
		GetAsync = function(_, key) return storeData[key] end,
		UpdateAsync = function(_, key, update)
			if failRead then error("temporary failure") end
			local new = update(storeData[key])
			if new then storeData[key] = new end
			if loseAck then error("lost confirmation after durable write") end
			return new
		end,
	}

	local base = E.newWorld({ year = 1517, seed = 147 })
	local oldTown = base.towns.venice
	oldTown.civTech.guild_accounting = true -- already live on worlds created before the feature
	local navigation = E.CIVIL_TECH_BY_ID.navigation_charts
	-- No unrelated baseline project competes for the two controlled treasuries.
	for _, town in pairs(base.towns) do
		for _, field in ipairs(E.TECH_FIELDS) do town.tech[field] = 0.7 end
	end
	for _, id in ipairs({ "lisbon", "amsterdam" }) do
		local t = base.towns[id]
		t.tech.sea = navigation.level - 0.008
		t.stage, t.treasury = navigation.stage, navigation.cost + 20
	end
	storeData.world = E.snapshot(base)
	storeData.world.revision = 4
	local a, b = econ(D, {}), econ(D, {})
	a.bindStore(store, "first-city-a")
	b.bindStore(store, "first-city-b")
	local stateA = { nationId = "portugal", portId = "lisbon", day = 0, startYear = 1517 }
	local stateB = { nationId = "netherlands", portId = "amsterdam", day = 0, startYear = 1517 }
	check("세계 첫 기록: 적용 이전 도시 기술에 소급 우승 없음", #a.worldFirstNews(stateA) == 0)
	check("세계 첫 기록: 별도 서버도 이전 기술 발명가를 지어내지 않음", #b.worldFirstNews(stateB) == 0)
	local appliedA = a.teach(stateA, stateA.portId, "cartography", 3)
	local appliedB = b.teach(stateB, stateB.portId, "cartography", 3)
	check("세계 첫 실용화: 1517년에도 기존 검증된 지방 연구 실용화", appliedA.civTech.navigation_charts
		and appliedB.civTech.navigation_charts and a.town(stateA, stateA.portId).technology.year == 1517)
	check("세계 첫 실용화: 저장 전 임시 도시 변화는 우승으로 내보내지 않음", #a.worldFirstNews(stateA) == 0 and #b.worldFirstNews(stateB) == 0)
	check("세계 첫 실용화: 실제 첫 채택과 함께 확정", a.sync(stateA, true) and storeData.world.firstTechnologyAdoptions.rows.navigation_charts.portId == "lisbon")
	check("세계 첫 실용화: 이전 기술은 역사 미확인으로만 보존", storeData.world.firstTechnologyAdoptions.rows.guild_accounting.legacy == true)
	check("세계 첫 실용화: 저장 경합의 늦은 도시가 세계 첫 도시를 덮지 않음", not b.sync(stateB, true)
		and b.sync(stateB, true)
		and storeData.world.firstTechnologyAdoptions.rows.navigation_charts.portId == "lisbon")
	local restarted = econ(D, {})
	restarted.bindStore(store, "restore-city")
	local view = restarted.worldFirstNews(stateA)
	check("세계 첫 실용화: 재접속에도 실제 도시 한 개만 보존", #view == 1 and view[1].kind == "adoption"
		and view[1].techId == "navigation_charts" and view[1].portId == "lisbon")
	local untouched = econ(D, {})
	local before = untouched.worldFirstNews(stateA)
	check("세계 첫 실용화: 공용 저장 없는 개발창에 우승 임의 게시 금지", #before == 0)

	local study = "study_waghenaer_coastal_profile"
	local alternateStudy = "study_pacioli_journal_ledger"
	local function researcher(id, campaign, nation, studyId)
		local route = routes.ByStudy[studyId]
		return { nationId = nation, portId = "london", day = 130000, campaignId = campaign,
			discovered = { [studyId] = true },
			cardOrigins = { [studyId] = { method = "research", portId = route.portId, day = 800 } },
			researchFirst = { [route.techId] = { studyId = studyId, portId = route.portId, day = 800, status = "pending" } },
			userId = id,
		}
	end
	local first = researcher(103, "world-first-103", "england", study)
	local other = researcher(213, "world-first-213", "france", study)
	local facsimile = researcher(230, "world-first-230", "france", study)
	facsimile.cardOrigins[study].method = "report"
	check("세계 첫 연구: 실제 연구 원본 아닌 일반 보고를 거절",
		a.worldFirstDiscovery(facsimile, study, "navigation_charts", 230, facsimile.campaignId) == "ineligible")
	check("세계 첫 연구: 미검증 연구 ID·시즌 거절", a.worldFirstDiscovery(first, alternateStudy, "navigation_charts", 103, first.campaignId) == "ineligible"
		and a.worldFirstDiscovery(first, study, "navigation_charts", 103, "wrong-campaign") == "ineligible")
	failRead = true
	check("세계 첫 연구: 공유 저장 실패는 연구 승리로 오보하지 않음", a.worldFirstDiscovery(first, study, "navigation_charts", 103, first.campaignId) == "pending")
	failRead, loseAck = false, true
	check("세계 첫 연구: 저장 확답이 유실돼도 두 번 기록하지 않고 보류", a.worldFirstDiscovery(first, study, "navigation_charts", 103, first.campaignId) == "pending"
		and storeData[F.DISCOVERY_KEY].rows.navigation_charts.userId == 103)
	loseAck = false
	check("세계 첫 연구: 다른 나라가 이후 시도해도 기록 교체 안 함", b.worldFirstDiscovery(other, study, "navigation_charts", 213, other.campaignId) == "other")
	check("세계 첫 연구: 재시도와 재접속에서 같은 정당한 참가자만 수령 권한 보유",
		restarted.worldFirstDiscovery(first, study, "navigation_charts", 103, first.campaignId) == "owned")
	first.campaignId = "different-campaign-103"
	check("세계 첫 연구: 같은 계정의 다른 시즌은 같은 기록에서 다시 받을 수 없음",
		restarted.worldFirstDiscovery(first, study, "navigation_charts", 103, first.campaignId) == "other")
	local independently = researcher(214, "world-first-214", "france", alternateStudy)
	check("세계 첫 연구: 기존 도시 채택 유무와 별개로 다른 정확한 학문도 독립 경쟁",
		a.worldFirstDiscovery(independently, alternateStudy, "guild_accounting", 214, independently.campaignId) == "owned")
	local last = econ(D, {})
	last.bindStore(store, "first-news")
	local news = last.worldFirstNews(stateA)
	check("세계 첫 소식: 2개 연구와 1개 도시는 공개하되 계정·시즌 ID는 비공개", #news == 3)
	for _, row in ipairs(news) do
		check("세계 첫 소식: 개인 영수증 비공개 " .. row.techId .. row.kind, row.userId == nil and row.campaignId == nil)
	end
	local saved = storeData[F.DISCOVERY_KEY]
	storeData[F.DISCOVERY_KEY] = { schema = 0, rows = saved.rows }
	local corrupt = econ(D, {})
	corrupt.bindStore(store, "first-corrupt")
	check("세계 첫 연구: 알 수 없는 저장 규격은 재추첨하지 않음",
		corrupt.worldFirstDiscovery(other, study, "navigation_charts", 213, other.campaignId) == "pending"
		and storeData[F.DISCOVERY_KEY].rows.navigation_charts.userId == 103)
	-- Dedicated municipal purchase uses the same committed world key. A separate
	-- player reservation mock here is kept unchanged even after the world debits;
	-- Core owns the durable post-write wallet receipt.
	local supplyWorld = E.newWorld({ year = 1517, seed = 119 })
	for _, t in pairs(supplyWorld.towns) do
		for _, field in ipairs(E.TECH_FIELDS) do t.tech[field] = 0.7 end
	end
	local city = supplyWorld.towns.lisbon
	local dry = E.CIVIL_TECH_BY_ID.dry_dock
	city.civTech.navigation_charts = true
	city.stage, city.treasury = dry.stage, dry.cost + 600
	city.tech.sea, city.stock.timber, city.dem.timber = dry.level - 0.008, 4, 3
	storeData.world = E.snapshot(supplyWorld)
	storeData.world.revision = 30
	local supplier = econ(D, {})
	local racer = econ(D, {})
	supplier.bindStore(store, "first-supplier")
	racer.bindStore(store, "another-supplier")
	local captain: any = { nationId = "portugal", portId = "lisbon", startYear = 1517, day = 0,
		coins = 55, cargo = { timber = 2 }, _firstSupplyReady = false }
	local commerceTec = supplier.teach(captain, "lisbon", "cartography", 3)
	check("세계 첫 시청 조달: 실제 건선거 채택만 대상", commerceTec and commerceTec.civTech.dry_dock and supplier.sync(captain, true))
	check("세계 첫 시청 조달: 개인 예약 능력 없으면 표시·한도 없음", #supplier.firstSupplyOffers(captain) == 0)
	captain._firstSupplyReady = true
	local offer = supplier.firstSupplyOffers(captain)[1]
	check("세계 첫 시청 조달: 실제 부족 목재 한도 및 30일 기한", offer and offer.quantity > 0 and offer.quantity <= 40
		and offer.left == 30 and offer.goodId == "timber")
	assert(offer, "expected real shortage in first-adopter fixture")
	local order: any = { opId = "unique-server-op-1", contractId = offer.id, portId = "lisbon", goodId = "timber",
		amount = 1, paid = 23, cost = 25 }
	local escrow = table.clone(order)
	escrow.stage = "reserved"
	captain.municipalSale = escrow
	local badQuote = table.clone(order)
	badQuote.paid += 50
	check("세계 첫 시청 조달: 확인된 개인 보류 화물과 다른 가격·수량 거부",
		supplier.settleFirstSupply(captain, badQuote) == "denied")
	local before = storeData.world.towns.lisbon
	loseAck = true
	check("세계 첫 시청 조달: 세계 승인 직후 응답 유실이면 보류",
		supplier.settleFirstSupply(captain, order) == "pending")
	local accepted = storeData.world
	check("세계 첫 시청 조달: 확정 수량·국고만 한 번, 승객 지갑은 아직 변경 없음",
		accepted.towns.lisbon.treasury == before.treasury - 25
		and accepted.towns.lisbon.stock.timber == before.stock.timber + 1 and captain.coins == 55)
	loseAck = false
	local retryState, rec = racer.settleFirstSupply(captain, order)
	check("세계 첫 시청 조달: 다른 서버 재시작 후 그대로 영수증, 지출 중복 없음",
		retryState == "replay" and rec.paid == 23 and storeData.world.revision == accepted.revision
		and storeData.world.towns.lisbon.treasury == accepted.towns.lisbon.treasury)
	local newOrder: any = table.clone(order)
	newOrder.opId, newOrder.amount = "unique-server-op-2", 40
	captain.municipalSale = table.clone(newOrder)
	captain.municipalSale.stage = "reserved"
	check("세계 첫 시청 조달: 도시 여유보다 큰 별도 주문 거절", racer.settleFirstSupply(captain, newOrder) == "denied")
	check("세계 첫 시청 조달: 다른 world 저장 후에도 영수증 보존",
		racer.give(captain, "lisbon", "timber", 1) == nil and racer.sync(captain, true)
		and storeData.world.firstTechnologyAdoptions.rows.dry_dock.supply.receipts[order.opId].paid == 23)

end

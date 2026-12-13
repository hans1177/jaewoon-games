--!nonstrict
return function(D: any, check: (string, any, any?) -> ())
	local buildRegistry = require("./Services/Registry")
	local registry = buildRegistry(D)
	local S, action = registry.S, registry.handlers
	local E = D.Economy
	local glass = E.CIVIL_TECH_BY_ID.glassmaking
	local station = { technologyStudyId = "lens_proof" }
	local spec = D.KnowledgeTree.TechnologyStudies.lens_proof
	local ctx = { rng = function() return 0 end, market = S.MarketClass.new() }
	local startWorld = E.newWorld({ year = 1517, seed = 411 })
	local saved = E.snapshot(startWorld)
	saved.revision = 3
	local store: any = {
		GetAsync = function() return saved end,
		UpdateAsync = function(_, _, fn)
			local incoming = fn(saved)
			if incoming then saved = incoming end
			return incoming
		end,
	}
	S.Econ.bindStore(store, "lens-1517")
	local function newScholar(nation)
		local player = S.State.new(nation, 1517)
		player.ship.supplies = 100
		return player
	end
	local function discover(player, port, site, id)
		player.portId = port -- preserve real site validity; omit sailing in native CLI
		local ok, why = action.Explore(player, { siteId = site }, ctx)
		assert(ok and player.discovered[id], tostring(why))
	end
	local function report(player, id)
		local ok, why = action.ReportKnowledge(player, { scholarId = "port_report", cardId = id }, ctx)
		assert(ok and player.reported[id], tostring(why))
	end
	local function learnVenetianGlass(player)
		discover(player, "bordeaux", "auto_chemistry_bordeaux_low", "chem_distillation"); report(player, "chem_distillation")
		discover(player, "london", "auto_chemistry_london_low", "chem_acid_base"); report(player, "chem_acid_base")
		discover(player, "venice", "auto_chemistry_venice_low", "chem_glass"); report(player, "chem_glass")
	end
	local state = newScholar("england")
	state.portId = "venice"
	local closed, why = action.StudyKnowledgeCard(state, station)
	check("렌즈 검증: 처음에는 실제 서재 미개방", not closed and string.find(why, "서재가 열린", 1, true))
	discover(state, "amsterdam", "auto_physics_amsterdam_low", "phy_refraction"); report(state, "phy_refraction")
	learnVenetianGlass(state)
	assert(action.Invest(state, { amount = 300 }))
	assert(action.Invest(state, { amount = 300 }))
	discover(state, "edinburgh", "auto_astronomy_edinburgh_low", "ast_moon_phases")
	state.portId = "venice"
	local partial = S.Discovery.civicStudies(state)[1]
	check("렌즈 검증: 달의 위상 발견만으로는 마지막 보고 불충분", partial.complete == 2 and partial.total == 3
		and partial.blocked and string.find(partial.blocked, D.Cards.ById.ast_moon_phases.name, 1, true)
		and not action.StudyKnowledgeCard(state, station))
	state.portId = "edinburgh"
	report(state, "ast_moon_phases")
	check("렌즈 검증: 세 분야 보고 뒤에도 베네치아 밖 또는 다른 연구면 불가", not action.StudyKnowledgeCard(state, station))
	state.portId = "venice"
	check("렌즈 검증: 서로 다른 정본 탐험 출처에 근거",
		state.cardOrigins.phy_refraction.portId == "amsterdam" and state.cardOrigins.chem_glass.portId == "venice"
		and state.cardOrigins.ast_moon_phases.portId == "edinburgh")
	check("렌즈 검증: 무관한 연구 ID나 기존 카드와 합쳐 호출하면 거절",
		not action.StudyKnowledgeCard(state, { technologyStudyId = "glassmaking" })
		and not action.StudyKnowledgeCard(state, { technologyStudyId = "lens_proof", cardId = "astro_fake" }))
	assert(S.Econ.sync(state, true))
	local before = E.restoreWorld(saved)
	local oldCraft = before.towns.venice.tech.craft
	local oldTreasury = before.towns.venice.treasury
	local oldCoins, oldFame = state.coins, state.fame
	local early = S.Discovery.civicStudies(state)[1]
	check("렌즈 검증: 1517년 정본 초기 세계에서 학자 검증 가능, 기술은 아직 연구 중", early.complete == 3 and not early.blocked
		and early.nextCondition and string.find(early.nextCondition, "공예 연구", 1, true)
		and E.technologyStatus(before.towns.venice, glass) == "research")

	local contender = buildRegistry(D).S.Econ
	contender.bindStore(store, "lens-other-server")
	local candidate = contender.civicStudyStatus(state, spec)
	local real, note = action.StudyKnowledgeCard(state, station)
	local replay = contender.adoptCivicStudy(state, spec.id)
	check("렌즈 검증: 서로 다른 서버가 독립적으로 같은 도시 저장을 읽음",
		candidate == "ready" and real and replay == "applied" and string.find(note, "연구에 보탰어요", 1, true))
	local firstWrite = S.Econ.sync(state, true)
	local conflictingWrite = contender.sync(state, true)
	local mergedWrite = contender.sync(state, true)
	local proof = E.restoreWorld(saved)
	local target = proof.towns.venice
	local optics = 0.02 * S.Econ.DISC_TECH.optics.craft / (oldCraft ^ 0.3)
	check("렌즈 검증: 충돌 재생에도 베네치아에만 기존 광학 보고 1건의 공예 몫",
		firstWrite and not conflictingWrite and mergedWrite and proof.veniceLensProof == true
		and math.abs(target.tech.craft - oldCraft - optics) < 1e-10
		and proof.towns.amsterdam.tech.craft == before.towns.amsterdam.tech.craft
		and target.tech.sea == before.towns.venice.tech.sea and target.tech.agri == before.towns.venice.tech.agri)
	check("렌즈 검증: 기술 조건 미충족이면 공방 효과·국고 차감·개인 보상 없음",
		target.treasury == oldTreasury and target.civTech.glassmaking ~= true and target.civBonus.craft == 1
		and state.coins == oldCoins and state.fame == oldFame and not state.discovered.lens_proof)

	S.Econ.reset() -- local registry for this test, never a shared Studio or Roblox reset
	S.Econ.bindStore(store, "lens-1517-restored")
	local recorded = S.Discovery.civicStudies(state)[1]
	check("렌즈 검증: 정상 저장을 다시 불러와도 채택 전 연구 증거 재등록 불가", recorded.blocked
		and string.find(recorded.blocked, "이미 기록", 1, true) and not action.StudyKnowledgeCard(state, station))

	-- Remaining craft comes from more native scholars reporting their own actual
	-- Venice glass discoveries, not assigned tech levels or a fabricated world date.
	local priorWorkshop = E.buildingTargets(target).workshop
	local actualStatus = "research"
	local lessons = 0
	while lessons < 32 and actualStatus ~= "adopted" do
		learnVenetianGlass(newScholar("venice"))
		local availability
		availability, actualStatus = S.Econ.civicStudyStatus(state, spec)
		lessons += 1
	end
	assert(S.Econ.sync(state, true))
	local developed = E.restoreWorld(saved).towns.venice
	local canonicalSpending = 0
	for _, definition in ipairs(E.CIVIL_TECH) do
		if developed.civTech[definition.id] == true and target.civTech[definition.id] ~= true then
			canonicalSpending += definition.cost
		end
	end
	check("렌즈 검증: 후속 실제 연구가 도시에 쌓이면 기존 유리 공방 채택",
		lessons > 0 and actualStatus == "adopted" and developed.civTech.glassmaking == true
		and developed.tech.craft >= glass.level and canonicalSpending >= glass.cost and developed.treasury == oldTreasury - canonicalSpending
		and math.abs(developed.civBonus.craft - 1.02) < 1e-9 and E.buildingTargets(developed).workshop > priorWorkshop,
		{ lessons = lessons, status = actualStatus, craft = developed.tech.craft, delta = oldTreasury - developed.treasury,
			canonicalSpending = canonicalSpending, bonus = developed.civBonus.craft })
	check("렌즈 검증: 공방 채택 후에도 전용 검증으로 중복 지출 불가",
		not action.StudyKnowledgeCard(state, station) and saved.towns.venice.treasury == developed.treasury)

	-- Same verified city, materials, workforce, craft knowledge and recipe.
	-- Compare only the adopted facility's canonical craft factor.
	local productionTown = E.restoreWorld(saved).towns.venice
	local counterfactualTown = E.restoreWorld(saved).towns.venice
	counterfactualTown.civBonus.craft = 1
	local raw = productionTown.stock.glass
	local improved = E.stepIndustries(productionTown).p_fine_glass
	local ordinary = E.stepIndustries(counterfactualTown).p_fine_glass
	check("렌즈 검증: 실물 원료 유리를 소비해 기존 세공 유리 생산량 향상",
		type(ordinary) == "number" and ordinary > 0 and type(improved) == "number" and improved > ordinary
		and math.abs(improved - ordinary * 1.02) < 1e-9
		and math.abs((raw - productionTown.stock.glass) - improved) < 1e-9,
		{ ordinary = ordinary, improved = improved, raw = raw })

	-- A normal city day writes physical factory output to market stock. The
	-- existing food/workshop reserve still wins: no fake sale when surplus is zero.
	local marketWorld = E.restoreWorld(saved)
	E.step(marketWorld)
	local localMarket = marketWorld.towns.venice
	local saleStock = localMarket.stock.p_fine_glass
	local legalSupply = E.tradeSupply(localMarket, "p_fine_glass")
	check("렌즈 검증: 실제 도시 일일 생산량과 세공 유리 재고가 쌓임",
		D.Ports.Goods.p_fine_glass ~= nil and localMarket.out.p_fine_glass > 0 and saleStock > 0)
	check("렌즈 검증: 일일 재고가 있어도 기존 지역 수요 비축 뒤에만 시판 물량이 생김",
		legalSupply == 0 and saleStock < localMarket.dem.p_fine_glass * 5)

	-- Same real player proof, two ready technologies after a single optical
	-- report. The scoped action may select only glassmaking, but the verified
	-- adoption enters the same world ledger after the city save commits.
	local contest = E.newWorld({ year = 1517, seed = 411 })
	local shop = contest.towns.venice
	local guild = E.CIVIL_TECH_BY_ID.guild_accounting
	shop.tech.craft, shop.tech.commerce = glass.level - 0.004, guild.level
	shop.treasury = glass.cost + guild.cost + 10
	saved = E.snapshot(contest)
	saved.revision = 18
	S.Econ.reset()
	S.Econ.bindStore(store, "lens-first-contest")
	local filed = action.StudyKnowledgeCard(state, station)
	local unconfirmed = S.Econ.worldFirstNews(state)
	local written = S.Econ.sync(state, true)
	local firstRecord = written and saved.firstTechnologyAdoptions.rows.glassmaking
	local installed = E.restoreWorld(saved).towns.venice
	check("렌즈 검증: 공예가 충족되면 국고와 채택을 저장한 뒤 유리 공방만 세계 최초",
		filed and #unconfirmed == 0 and firstRecord and firstRecord.portId == "venice"
		and installed.civTech.glassmaking == true and not installed.civTech.guild_accounting
		and installed.treasury == shop.treasury - glass.cost and saved.veniceLensProof == true)
	check("렌즈 검증: 같은 지역 증거 재시도는 추가 지출 또는 새 최초 기록 없음",
		not action.StudyKnowledgeCard(state, station)
		and saved.firstTechnologyAdoptions.rows.glassmaking.portId == "venice"
		and not saved.firstTechnologyAdoptions.rows.guild_accounting)

	-- Funds deliberately insufficient *only* for this negative fixture;
	-- a valid experiment can contribute research without spending the missing money.
	local poor = E.newWorld({ year = 1517, seed = 411 })
	local city = poor.towns.venice
	city.tech.craft = glass.level
	city.treasury = glass.cost - 1
	saved = E.snapshot(poor)
	saved.revision = 19
	S.Econ.reset()
	S.Econ.bindStore(store, "lens-funds-check")
	local due = S.Discovery.civicStudies(state)[1]
	local learned = action.StudyKnowledgeCard(state, station)
	local cashWritten = S.Econ.sync(state, true)
	local poorRestored = E.restoreWorld(saved)
	check("렌즈 검증: 돈이 부족하면 기여는 받되 공방 채택·비용 차감은 불가",
		due.nextCondition and string.find(due.nextCondition, "국고", 1, true) and learned and cashWritten
		and poorRestored.veniceLensProof == true and poorRestored.towns.venice.civTech.glassmaking ~= true
		and poorRestored.towns.venice.treasury == glass.cost - 1)
	saved.veniceLensProof = "true"
	check("렌즈 검증: 이전 또는 타입이 맞지 않는 세계 저장은 검증했다고 꾸미지 않음", before.veniceLensProof == nil
		and E.restoreWorld(saved).veniceLensProof == nil)
end

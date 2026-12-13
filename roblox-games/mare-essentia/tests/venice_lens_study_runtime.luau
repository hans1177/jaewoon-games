--!nonstrict
return function(D: any, check: (string, any, any?) -> ())
	local registry = require("./Services/Registry")(D)
	local S, action = registry.S, registry.handlers
	local Econ = D.Economy
	local state = S.State.new("england", 1517)
	state.ship.supplies = 100
	local ctx = { rng = function() return 0 end, market = S.MarketClass.new() }
	local function discover(port, site, id)
		state.portId = port -- native site/port validation remains real; sailing is not part of this test
		local ok, why = action.Explore(state, { siteId = site }, ctx)
		assert(ok and state.discovered[id], tostring(why))
	end
	local function report(id)
		local ok, why = action.ReportKnowledge(state, { scholarId = "port_report", cardId = id }, ctx)
		assert(ok and state.reported[id], tostring(why))
	end
	local command = { technologyStudyId = "lens_proof" }
	state.portId = "venice"
	check("렌즈 실험: 시작 도시의 서재 또는 보고가 준비되기 전에는 불가", not action.StudyKnowledgeCard(state, command))
	discover("amsterdam", "auto_physics_amsterdam_low", "phy_refraction"); report("phy_refraction")
	discover("bordeaux", "auto_chemistry_bordeaux_low", "chem_distillation"); report("chem_distillation")
	discover("london", "auto_chemistry_london_low", "chem_acid_base"); report("chem_acid_base")
	discover("venice", "auto_chemistry_venice_low", "chem_glass"); report("chem_glass")
	discover("edinburgh", "auto_astronomy_edinburgh_low", "ast_moon_phases")
	state.harbor.venice = 100000 -- existing library development fixture, not a research receipt
	state.portId = "venice"
	local partial = S.Discovery.civicStudies(state)[1]
	check("렌즈 실험: 달의 위상 발견만으로는 마지막 보고 불충분", partial.complete == 2 and partial.total == 3
		and partial.blocked and string.find(partial.blocked, D.Cards.ById.ast_moon_phases.name, 1, true)
		and not action.StudyKnowledgeCard(state, command))
	state.portId = "edinburgh"
	report("ast_moon_phases")
	check("렌즈 실험: 실제 세 분야 보고 후에도 베네치아 밖에서는 불가", not action.StudyKnowledgeCard(state, command))
	check("렌즈 실험: 보고는 실제 세 다른 탐험 출처에서 획득",
		state.cardOrigins.phy_refraction.portId == "amsterdam" and state.cardOrigins.chem_glass.portId == "venice"
		and state.cardOrigins.ast_moon_phases.portId == "edinburgh")

	local world = Econ.newWorld({ year = 1517, seed = 411 })
	local city = world.towns.venice
	local glass = Econ.CIVIL_TECH_BY_ID.glassmaking
	local second = Econ.CIVIL_TECH_BY_ID.guild_accounting
	city.stage = glass.stage
	city.tech[glass.field] = glass.level
	city.tech[second.field] = second.level
	city.treasury = glass.cost - 1
	local saved = Econ.snapshot(world)
	saved.revision = 3
	local store: any = {
		GetAsync = function() return saved end,
		UpdateAsync = function(_, _, fn)
			local incoming = fn(saved)
			if incoming then saved = incoming end
			return incoming
		end,
	}
	S.Econ.reset() -- resets only this ephemeral native test service, never a game world
	S.Econ.bindStore(store, "lens-native")
	state.portId = "venice"
	local poor = S.Discovery.civicStudies(state)[1]
	check("렌즈 실험: 도시 자금 기준 유지, 부족하면 아무 기술도 지급 안 함", poor.complete == 3
		and poor.blocked and string.find(poor.blocked, "국고", 1, true) and not action.StudyKnowledgeCard(state, command))
	check("렌즈 실험: 무관한 연구 ID나 일반 카드와 합쳐 호출하면 거절",
		not action.StudyKnowledgeCard(state, { technologyStudyId = "glassmaking" })
		and not action.StudyKnowledgeCard(state, { technologyStudyId = "lens_proof", cardId = "astro_fake" }))

	S.Econ.reset()
	city.treasury = glass.cost + second.cost + 20 -- both technologies ready; the proof submits ONLY glassmaking
	saved = Econ.snapshot(world)
	saved.revision = 4
	S.Econ.bindStore(store, "lens-native")
	local originalCoins, originalFame = state.coins, state.fame
	local oldWorkshop = Econ.buildingTargets(city).workshop
	local result, reason = action.StudyKnowledgeCard(state, command)
	check("렌즈 실험: 1517년 실제 서재 검증이 기존 유리 공방 실용화 실행", result and reason
		and string.find(reason, "실용화", 1, true) and S.Econ.sync(state, true))
	local restored = Econ.restoreWorld(saved).towns.venice
	check("렌즈 실험: 기존 국고·공방 시설 기준과 제작 효과를 한 번만 적용",
		restored.civTech.glassmaking == true and restored.civTech.guild_accounting ~= true
		and restored.treasury == city.treasury - glass.cost and math.abs(restored.civBonus.craft - 1.02) < 1e-9
		and Econ.buildingTargets(restored).workshop > oldWorkshop)
	check("렌즈 실험: 가짜 새 카드·개인 보상 없고 다시 검증해도 중복 지출 없음",
		not action.StudyKnowledgeCard(state, command) and state.coins == originalCoins and state.fame == originalFame
		and not state.discovered.lens_proof and saved.towns.venice.treasury == restored.treasury)

	-- Two independent world service instances use the same store. Grading is kept in
	-- the server action; a losing save replays against the committed city, not its old cash.
	local secondService = require("./Services/Registry")(D).S.Econ
	S.Econ.reset()
	saved = Econ.snapshot(world)
	saved.revision = 8
	S.Econ.bindStore(store, "lens-native")
	secondService.bindStore(store, "lens-native")
	local spec = D.KnowledgeTree.TechnologyStudies.lens_proof
	check("렌즈 실험: 같은 도시의 두 서버가 각각 준비된 상태를 읽음",
		S.Econ.civicStudyStatus(state, spec) == "ready" and secondService.civicStudyStatus(state, spec) == "ready")
	local first = S.Econ.adoptCivicStudy(state, spec.id)
	local racing = secondService.adoptCivicStudy(state, spec.id)
	local committed = S.Econ.sync(state, true)
	local conflicted = not secondService.sync(state, true)
	local retried = secondService.sync(state, true)
	local raced = Econ.restoreWorld(saved).towns.venice
	check("렌즈 실험: 다른 서버의 충돌을 다시 적용해도 채택·국고 지출은 1회",
		first == "applied" and racing == "applied" and committed and conflicted and retried
		and raced.civTech.glassmaking == true and raced.civTech.guild_accounting ~= true
		and raced.treasury == city.treasury - glass.cost)
end

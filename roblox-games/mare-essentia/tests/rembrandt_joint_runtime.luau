--!nonstrict
return function(base: any, check: (string, any, any?) -> ())
	local D = table.clone(base)
	local R = require("./Shared/FirstTechnologyResearch")
	D.FirstTechnologyResearch = R
	local F = require("./Services/WorldFirstTechnology")
	local registry = require("./Services/Registry")
	local a, b = registry(D), registry(D)
	local P = R.Project
	local req = { projectId = P.id, disc = P.discipline }
	local ctx = { market = a.S.MarketClass.new(), rng = function() return 0 end }
	local saved: any = { world = D.Economy.snapshot(D.Economy.newWorld({ year = 1517, seed = 411 })) }
	saved.world.revision = 4
	local loseAck = false
	local store = {
		GetAsync = function(_, key) return saved[key] end,
		UpdateAsync = function(_, key, update)
			local value = update(saved[key])
			if value then saved[key] = value end
			if loseAck then error("committed but response lost") end
			return value
		end,
	}
	a.S.Econ.bindStore(store, "named-a")
	b.S.Econ.bindStore(store, "named-b")
	local function player(src, country, id)
		local s = src.S.State.new(country, 1517, "merchant")
		s.campaignId, s.portId = id, "amsterdam"
		s.day = (1642 - 1517) * 365 -- test the historical date; no seeded knowledge/meeting/project receipts
		s.ship.supplies = 130
		return s
	end
	local function discover(src, s, port, site, id)
		s.portId = port
		assert(src.handlers.Explore(s, { siteId = site }, ctx))
		assert(s.discovered[id], id)
	end
	local function report(src, s, id)
		assert(src.handlers.ReportKnowledge(s, { scholarId = "port_report", cardId = id }, ctx))
		assert(s.reported[id], id)
	end
	local function prework(src, s)
		discover(src, s, "antwerp", "auto_chemistry_antwerp_low", "chem_dye"); report(src, s, "chem_dye")
		discover(src, s, "antwerp", "auto_art_antwerp_low", "art_oil_painting")
		discover(src, s, "antwerp", "auto_art_antwerp_low", "art_portrait"); report(src, s, "art_portrait")
		discover(src, s, "amsterdam", "auto_art_amsterdam_low", "art_still_life"); report(src, s, "art_still_life")
		discover(src, s, "amsterdam", "auto_art_amsterdam_low", "art_landscape"); report(src, s, "art_landscape")
		for _ = 1, 2 do assert(src.handlers.Invest(s, { amount = 300 })) end
	end
	local function meet(src, s)
		assert(src.handlers.Visit(s, { scholarId = "rembrandt" }, ctx))
		assert(s.scholarsMet.rembrandt)
	end
	local function finish(src, s)
		report(src, s, "art_oil_painting")
		local ordinary = src.S.State.sanitize(src.S.State.serialize(s))
		assert(ordinary and src.handlers.JointPresent(ordinary, { disc = "art" }, ctx))
		assert(src.handlers.JointPresent(s, req, ctx))
		return ordinary
	end
	local first = player(a, "england", "11111111-1111-4111-8111-111111111111")
	first.day -= 365
	check("렘브란트: 작품 이전에는 실제 프로젝트가 잠김", not a.handlers.JointPresent(first, req, ctx))
	first.day += 365
	prework(a, first)
	check("렘브란트: 정본 자료 확보 뒤에도 직접 만나기 전에는 잠김", not a.handlers.JointPresent(first, req, ctx))
	meet(a, first)
	check("렘브란트: 초상과 유화 모두 보고해야 발표 가능", not a.handlers.JointPresent(first, req, ctx))
	first.portId = "antwerp"
	check("렘브란트: 다른 도시나 위조 프로젝트 ID로 발표 불가", not a.handlers.JointPresent(first, req, ctx))
	first.portId = "amsterdam"
	check("렘브란트: 다른 연구 ID도 거부", not a.handlers.JointPresent(first, { projectId = "made_up", disc = "art" }, ctx))
	local ordinary = finish(a, first)
	check("렘브란트: 기존 공동 발표 경로와 같은 보상, 개인당 프로젝트 한 번", first.coins == ordinary.coins
		and first.fame == ordinary.fame and first.academy.joint == 1 and not a.handlers.JointPresent(first, req, ctx))
	check("렘브란트: 로컬 발표 성공만으로 전 세계 최초를 공개하지 않음",
		R.pending(first, P.id) == P.id and a.S.Econ.firstCollaboration(first, P.id) == nil)
	local snap = a.S.State.serialize(first)
	local rejoined = a.S.State.sanitize(snap)
	check("렘브란트: 표준 저장에서 실제 만남·보고·미결 증거 복원", R.pending(rejoined, P.id) == P.id
		and rejoined.scholarsMet.rembrandt and rejoined.reported.art_oil_painting)
	local bogus = table.clone(rejoined)
	bogus.academy = { last = {} }
	check("렘브란트: 위조 미결 증거가 공유 원장에 닿지 않음", a.S.Econ.worldFirstDiscovery(bogus, P.id, P.id, 101, bogus.campaignId) == "ineligible")
	loseAck = true
	check("렘브란트: 응답을 잃어도 조회는 보류하고 최초 권리는 한 번 저장",
		a.S.Econ.worldFirstDiscovery(rejoined, P.id, P.id, 101, rejoined.campaignId) == "pending"
		and saved[F.COLLABORATION_KEY].rows[P.id].userId == 101)
	loseAck = false
	local later = player(b, "france", "22222222-2222-4222-8222-222222222222")
	prework(b, later)
	meet(b, later)
	local laterNormal = finish(b, later)
	check("렘브란트: 이후 참가자도 같은 정본 방문·발표·일반 보상",
		later.coins == laterNormal.coins and later.academy.joint == 1
		and b.S.Econ.worldFirstDiscovery(later, P.id, P.id, 102, later.campaignId) == "other")
	check("렘브란트: 원래 소유자의 재시도와 새 연구 키의 분리",
		b.S.Econ.worldFirstDiscovery(rejoined, P.id, P.id, 101, rejoined.campaignId) == "owned" and saved[F.DISCOVERY_KEY] == nil)
	local public = b.S.Econ.worldFirstNews(later)[1]
	check("렘브란트: 세계 기록에 게임 국가만 표기, 계정 식별자 없음",
		public and public.kind == "collaboration" and public.nationId == "england" and public.userId == nil and public.campaignId == nil)
	local done = a.S.State.serialize(rejoined)
	done.researchFirst[P.id].status = "paid"
	local claim = { techId = P.id, status = "paid" }
	local journal = R.journal(a.S.State.sanitize(done), D.Ports.Ports, D.Economy.CIVIL_TECH_BY_ID)[1]
	check("렘브란트: 내 저널은 확인된 협업으로 표시하며 처음과 재확인 모두 0코인",
		journal.collaboration == true and journal.status == "paid" and not journal.coins
		and R.writeDecision(snap, done, claim) == "write" and R.writeDecision(done, done, claim) == "replay"
		and R.ByTech[P.id].coins == 0 and done.coins == snap.coins)
end

--!nonstrict
-- 플레이어 상태와 계산 도우미. Roblox API를 쓰지 않는 순수 모듈이라 서버 밖에서도 테스트할 수 있다.
-- 사용: local State = require(State)(D)  (D = 공용 데이터 모듈 묶음)

local InductionWorkshop = require(script.Parent.InductionWorkshop)
local MarketOperator = require(script.Parent.MarketOperator)
local WorkshopOperator = require(script.Parent.WorkshopOperator)
local WorkshopResearchProof = require(script.Parent.WorkshopResearchProof)
local FarmOperations = require(script.Parent.FarmOperations)
local TavernKitchen = require(script.Parent.TavernKitchen)
local LandHuntMaterials = require(script.Parent.LandHuntMaterials)
local SeaLifeCaptureReceipts = require(script.Parent.SeaLifeCaptureReceipts)

return function(D)
	local State = {}

	local MAX_SUPPLIES = 300

	local function num(v, default, lo, hi)
		if type(v) ~= "number" or v ~= v then
			return default
		end
		return math.clamp(v, lo, hi)
	end

	function State.new(nationId, startYear, originId)
		local nation = D.Ports.Nations[nationId]
		assert(nation, "unknown nation: " .. tostring(nationId))
		local def = D.Ships.Ships.caravel
		return {
			nationId = nationId,
			coins = 500 + nation.startCoins + (if originId and D.Specialties.OriginById[originId] then D.Specialties.OriginById[originId].coins else 0),
			fame = if originId and D.Specialties.OriginById[originId] then D.Specialties.OriginById[originId].fame else 0,
			origin = if originId and D.Specialties.OriginById[originId] then originId else nil,
			day = 0,
			startYear = startYear,
			portId = D.PortEras.startPortFor(nation, startYear),
			ship = { id = def.id, hull = def.hull, crew = def.crew, supplies = 30, cannon = "basic", plating = 0 },
			license = 0,
			insured = false,
			auto = { supplies = false, crew = false },
			morale = 80,
			maps = {},
			bounty = { taken = {}, done = {}, fieldWins = {} },
			escorts = 0,
			fleet = {},
			rep = {},
			gear = { owned = {}, equipped = {} },
			animals = { list = {}, seq = 0 }, -- [동물 동료] 기르는 동물(종·이름·능력치·세대)·탐험 동행
			recipes = { book = {}, fails = 0 }, -- [요리 개발] 내가 개발한 레시피(재료·조리법·별)
			homes = {}, -- [집 L-HOME] 항구 id → { type, facilities = { [시설]=단계 }, decor = { 진열품 id } }
			weaponPractice = {}, -- [무기 숙련] 기존 저장소에 무기 ID별 누적 경험치만 기록
			storySeen = {},
			talked = {},
			chatted = {}, -- 동료별 마지막 질문 응답일
			cargo = {},
			basis = {},
			discovered = {},
			cardOrigins = {}, -- [개인 탐험 백과] 최초 카드 획득의 항구·날짜·현장·전수자·퀘스트
			codexLevel = {},
			encyclopediaBookmarkId = nil, -- [서재] 선택한 지식 1개의 책갈피. 기존 저장에는 없어도 된다.
			tech = {},
			careers = D.Careers.new(),
			loadout = table.clone(D.Skills.DefaultLoadout),
			quests = { active = {}, done = {}, cardTarget = nil :: string? },
			stats = { battlesWon = 0, battlesLost = 0, visited = { [D.PortEras.startPortFor(nation, startYear)] = true }, explored = 0, fieldStreakBest = 0 },
			pace = { days = 0, window = 0, used = 0 }, -- 역사 앞당김(일): 발견·보고·연구·퀘스트로 쌓이고 한도가 있다
			room = nil, -- 방 시계에 참여 중이면 { id }
			order = {}, -- 항구 치안 (항구 id → {v, day, patrolDay})
			orderPatrols = 0,
			peopleTalked = {}, -- 대화를 나눈 인물 (인물 id → true)
			peopleClaimed = {}, -- 인물 백과 보상 받은 단계 (필요 인원 문자열 → true)
			diplo = { rep = {}, passUntil = 0, met = {}, honor = {}, warSeen = {}, rivalN = 0, rivalDay = -99 }, -- 국가 관계: 세력별 호감·통행 증서·만난 항해자·명예 시민·전쟁 알림
			world = nil, -- 세계 이벤트(재해·행운): rng·다음 굴림 날·진행 중인 사건·기록 (World 서비스가 처음 쓸 때 만든다)
			portStages = {}, -- 항구 건물 계통 단계 (항구 id → 계통 id → 단계)
			stocks = { held = {}, cost = {}, next = 90, divTotal = 0, trades = 0 }, -- 증권거래소: 보유 주식·평균 단가 계산용 비용·다음 배당일
			chron = { seen = {}, notes = 0, drafts = 0, papers = {}, notesBy = {}, draftDiscs = {} }, -- 세계 연대기: 목격한 사건·관찰 노트·논문 초안·출판 목록
			history = { seen = {}, fx = {} }, -- 역사 사건: seen[id]=고른 선택지, pending=지금 기다리는 사건 id, fx=지역 시세 효과
			landmarks = {}, -- 항구별 특수 건축물 (항구 id → 건축물 id → true)
			portTech = {}, -- 공동 발표로 쌓인 항구별 학문 기술 점수 (항구 id → 학문 id → 점수)
			academy = { presented = 0, expos = 0, medals = 0, joint = 0, launched = 0, era = 1, last = {}, shown = {} }, -- 학회 발표·박람회 기록 (shown: 전시한 카드)
			reported = {}, -- 학자에게 보고해 이해한 지식(카드 id → true)
			scholarMail = {}, -- 학자의 단계별 제안과 자동 개시·서신 확인 기록
			scholarsMet = {},
			captain = {}, -- 선장 { name, portrait }
			wardrobe = { owned = {} }, -- cosmetic-only server entitlements; no starter grant
			allyJoined = false, -- Local origin companion, proved by actual roster membership.
			intro = { name = false, companion = false, portrait = false }, -- 시작 안내 진행
			bosses = {},
			tavernJobs = {},
			tavernQ = {}, -- 주점: active={id,src,due}, offer={kind,ids,port,day}, rumorEvent, grandSeen
			specialty = nil,
			advDone = {}, -- 끝낸 안내·조언 (조언 id → true)
			specAuto = false, -- 직업이 카드 성과로 자동 배정된 상태 (처음 한 번은 무료로 바꿀 수 있다)
			subSpecialty = nil, -- 부직업 (주직업이 거장(Lv.5)이면 가진다)
			specLevels = {},
			companions = {},
			stations = {}, -- 배의 자리 (자리 id → 동료 id)
			affinity = {},
			companionDutyXp = {}, -- 동료별 추천 직책의 실제 해전 승리 경험치
			harbor = {},
			harborBoost = {}, -- "항구|부흥" → 끝나는 날
			harborPaid = {}, -- 플레이어가 직접 투자한 누적액 (불황에도 지켜진다)
			harborTrade = {}, -- 항구별 최근 교역량 (항구 활력 계산용)
			portTradeCredit = {}, -- 항구별 누적 정식 거래량, 흥정 확률에만 사용
			priceBook = {}, -- 시세 수첩: 직접 거래해 본 물건의 항구별 팔값 { 물건id = { 항구id = { sell, day } } }
			harborSeen = {}, -- 항구별 마지막으로 들른 날 (자체 성장 계산용)
			bank = { deposit = 0, loan = 0, lastDay = 0 },
			contract = nil,
			title = 0,
			story = {},
			collected = {},
		}
	end

	function State.year(state)
		return state.startYear + math.floor(state.day / 365)
	end

	-- 왕실 후원 영수증은 플레이어 지갑과 같은 레코드에 보관한다.
	function State.campaignKey(saved: any): string?
		local id: any = if type(saved) == "table" then saved.campaignId else nil
		if type(id) ~= "string" or #id ~= 36 then return nil end
		local campaign: string = id
		return if string.match(campaign, "^[%x%-]+$") then campaign else nil
	end

	function State.royalClaimRecord(saved)
		local rec = type(saved) == "table" and saved.royalGrant
		if type(rec) ~= "table" or type(rec.receipt) ~= "string" or #rec.receipt ~= 36 or not string.match(rec.receipt, "^[%x%-]+$")
			or type(rec.year) ~= "number" or rec.year ~= math.floor(rec.year) or rec.year < 1500 or rec.year > 1000000
			or type(rec.amount) ~= "number" or rec.amount ~= math.floor(rec.amount) or rec.amount < 1 or rec.amount > 100000
		then return nil end
		local merit = math.floor(num(rec.meritAmount, 0, 0, rec.amount))
		return { receipt = rec.receipt, year = rec.year, amount = rec.amount, titleAmount = rec.amount - merit,
			meritAmount = merit, investedThrough = math.floor(num(rec.investedThrough, 0, 0, 1e12)) }
	end

	function State.royalWriteDecision(saved, savedCampaign, data, claim)
		local activeCampaign = State.campaignKey(saved)
		if activeCampaign ~= savedCampaign and activeCampaign ~= data.campaignId then return "stale" end
		local latest = if activeCampaign == data.campaignId then State.royalClaimRecord(saved) else nil
		if claim and latest and latest.receipt == claim.receipt then return "replay" end
		-- 연도가 앞선 다른 세션도 확인하지 못한 지급과 그 동전을 덮어쓰지 못한다.
		local obligation = if claim then claim.previousReceipt else (data.royalGrant and data.royalGrant.receipt)
		if (latest and latest.receipt or nil) ~= obligation then return "stale" end
		return "write"
	end

	function State.advanceDays(state, n)
		if state.room then
			return -- 방 시계: 행동으로 시대를 건너뛰지 않는다 (시간은 현실 시간으로 흐른다)
		end
		state.day += n
	end

	function State.shipDef(state)
		return D.Ships.refit(D.Ships.Ships[state.ship.id], state.ship.cannon, state.ship.plating)
	end

	function State.techSum(state, field)
		local total = 0
		for id in state.tech do
			local t = D.Tech.Tech[id]
			if t and t[field] then
				total += t[field]
			end
		end
		return total
	end

	-- 선단(기함 외의 배, 최대 3척): 화물칸은 더해지고, 속도는 가장 느린 배에 맞춰진다
	State.MAX_FLEET = 3
	function State.fleetCargo(state)
		local n = 0
		for _, f in state.fleet do
			local fd = D.Ships.Ships[f.id]
			if fd then
				n += fd.cargo
			end
		end
		return n
	end

	function State.fleetSpeed(state, speed)
		for _, f in state.fleet do
			local fd = D.Ships.Ships[f.id]
			if fd and not fd.steam then
				speed = math.min(speed, fd.speed)
			end
		end
		return speed
	end

	-- 선단 배의 선원은 정원의 60%를 따로 태운다 (보급품 소모에 더해진다)
	function State.fleetCrew(state)
		local n = 0
		for _, f in state.fleet do
			local fd = D.Ships.Ships[f.id]
			if fd then
				n += math.floor(fd.crew * 0.6)
			end
		end
		return n
	end

	function State.totalCrew(state)
		return state.ship.crew + State.fleetCrew(state)
	end

	function State.fleetCannons(state)
		local n = 0
		for _, f in state.fleet do
			local fd = D.Ships.Ships[f.id]
			if fd then
				n += fd.cannons
			end
		end
		return math.floor(n * 0.6)
	end

	function State.fleetHull(state)
		local n = 0
		for _, f in state.fleet do
			n += math.floor(f.hull * 0.5)
		end
		return n
	end

	function State.cargoCapacityFor(state, def)
		-- [선박별 화물 설계] 기함 고유 선창 효율만 적용. 기존 선단·기술 효과와 저장 수량은 보존한다.
		local roleCargo = def.cargo * (1 + (if def.trait then def.trait.cargo or 0 else 0))
		return math.floor((roleCargo + State.fleetCargo(state)) * (1 + State.techSum(state, "cargoMult")))
	end

	function State.cargoCapacity(state)
		return State.cargoCapacityFor(state, State.shipDef(state))
	end

	function State.cargoUsed(state)
		local total = WorkshopOperator.reservedQuantity(state, D)
		for _, qty in state.cargo do
			total += qty
		end
		-- Any legacy draft-only raw stock stays reserved until a real commodity route exists.
		for _, qty in state._landHuntDeferredCargo or {} do total += qty end
		return total
	end

	function State.countDiscovered(state)
		local n = 0
		for _ in state.discovered do
			n += 1
		end
		return n
	end

	function State.countVisited(state)
		local n = 0
		for _ in state.stats.visited do
			n += 1
		end
		return n
	end

	function State.removeCargo(state, goodId, amount)
		local owned = state.cargo[goodId] or 0
		local left = owned - amount
		state.cargo[goodId] = if left > 0 then left else nil
		if left <= 0 then
			state.basis[goodId] = nil
		end
		-- 희귀 화물도 실제 화물 차감 경로에서 한 번만 소비한다(판매·납품·압수 공통).
		local tradeFun = state.stats.tradeFun
		local rare = tradeFun and tradeFun.rare and tradeFun.rare[goodId]
		if rare then
			rare.qty = math.max(0, math.min(rare.qty, owned) - math.max(0, amount))
			if rare.qty <= 0 or state.day > rare.untilDay then tradeFun.rare[goodId] = nil end
		end
	end

	function State.gainXp(state, careerId, amount, msgs)
		local nation = D.Ports.Nations[state.nationId]
		local mult = 1
		if careerId == "adventure" then
			mult = nation.adventureXpMult
		elseif careerId == "battle" then
			mult = nation.battleXpMult
		end
		local gained = D.Careers.addXp(state.careers, careerId, amount * mult)
		if gained > 0 and msgs then
			table.insert(msgs, string.format("%s 레벨 %d!", D.Careers.NAMES[careerId], state.careers[careerId].level))
		end
		return gained
	end

	function State.maxSupplies()
		return MAX_SUPPLIES
	end

	-- 저장된 데이터를 검증해서 상태로 복원한다. 쓸 수 없으면 nil.
	function State.sanitize(saved)
		if type(saved) ~= "table" or not D.Ports.Nations[saved.nationId] then
			return nil
		end
		local s = State.new(saved.nationId, math.floor(num(saved.startYear, 1700, 1500, 1800)))
		s.coins = math.floor(num(saved.coins, s.coins, 0, 1e9))
		s.fame = math.floor(num(saved.fame, 0, 0, 1e9))
		s.day = math.floor(num(saved.day, 0, 0, 1e6))
		s.campaignId = State.campaignKey(saved)
		s.royalGrant = State.royalClaimRecord(saved)
		if saved.municipalSale ~= nil and D.FirstSupplyTransfer then
			s.municipalSale = D.FirstSupplyTransfer.restore(saved.municipalSale, D.Ports)
			s._firstSupplyInvalid = s.municipalSale == nil or nil -- 알 수 없는 예약은 저장하거나 환불하지 않는다.
		end
		if saved.tavernKitchen ~= nil then
			s.tavernKitchen = TavernKitchen.restore(saved.tavernKitchen)
			s._tavernKitchenInvalid = s.tavernKitchen == nil or nil
		end
		if saved.marketOperator ~= nil then
			s.marketOperator = MarketOperator.restore(saved.marketOperator, D.Ports)
			s._marketOperatorInvalid = s.marketOperator == nil or nil -- Unknown escrow must never be silently dropped.
		end
		if type(saved.portId) == "string" and D.Ports.Ports[saved.portId] then
			s.portId = saved.portId
		end

		if type(saved.ship) == "table" and D.Ships.Ships[saved.ship.id] then
			local def = D.Ships.Ships[saved.ship.id]
			local cannon = if type(saved.ship.cannon) == "string" and D.Ships.CannonById[saved.ship.cannon] then saved.ship.cannon else "basic"
			local plating = math.floor(num(saved.ship.plating, 0, 0, #D.Ships.Plating))
			local rdef = D.Ships.refit(def, cannon, plating)
			s.ship = {
				id = def.id,
				hull = math.floor(num(saved.ship.hull, rdef.hull, 1, rdef.hull)),
				crew = math.floor(num(saved.ship.crew, def.crew, 1, def.crew)),
				supplies = math.floor(num(saved.ship.supplies, 0, 0, MAX_SUPPLIES)),
				cannon = cannon,
				plating = plating,
				sailDesign = D.Ships.sanitizeSailDesign(saved.ship.sailDesign),
			}
		end

		-- [저장 호환] 더는 판매하지 않는 옛 화물은 복원 시 구입 원가(없으면 기존 기본가)로 정산한다.
		-- 기존 저장 키는 유지하고 정상 저장 때 폐지 화물은 기록하지 않는다.
		if type(saved.cargo) == "table" then
			for goodId, qty in saved.cargo do
				if goodId == "tobacco" and type(qty) == "number" and qty == qty and qty >= 1 then
					local paid = type(saved.basis) == "table" and saved.basis[goodId]
					local unit = num(paid, 90, 0, 1e6)
					if unit < 1 then unit = 90 end
					s.coins = math.min(1e9, s.coins + math.floor(num(qty, 0, 0, 1e6)) * unit)
				elseif D.Ports.Goods[goodId] and type(qty) == "number" and qty >= 1 then
					s.cargo[goodId] = math.floor(qty)
					s.basis[goodId] = num(type(saved.basis) == "table" and saved.basis[goodId], 0, 0, 1e6)
				end
			end
		end

		-- Preserve earlier draft-only raw names in the original cargo/basis save fields,
		-- but do not expose unknown goods or turn them into unrelated rewards.
		do
			local cargo, basis = LandHuntMaterials.deferredCargo(D, saved)
			if next(cargo) then s._landHuntDeferredCargo, s._landHuntDeferredBasis = cargo, basis end
		end

		if type(saved.discovered) == "table" then
			for id, v in saved.discovered do
				if v == true and D.Cards.ById[id] then
					s.discovered[id] = true
				end
			end
		end
		-- [기존 저장 호환] 최초 발견 경위만 복원한다. 예전 카드에는 기록을 꾸며 넣지 않는다.
		-- 카드마다 최초 1건만 보관하고, 서버에 존재하는 원본 카드·항구·인물·퀘스트·탐험지로 제한한다.
		if type(saved.cardOrigins) == "table" then
			local scholarIds, siteIds = {}, {}
			for _, scholar in D.Scholars.Scholars do scholarIds[scholar.id] = true end
			for _, site in D.Sites.Sites do siteIds[site.id] = true end
			local methods = { discover = true, explore = true, research = true, visit = true, learn = true, quest = true, event = true, card = true }
			for cardId, record in saved.cardOrigins do
				if s.discovered[cardId] and type(record) == "table" then
					local arc=type(record.scholarStory)=="string" and D.Quests.CardAcquisition.ScholarById[record.scholarStory]
					s.cardOrigins[cardId] = {
						portId = type(record.portId) == "string" and D.Ports.Ports[record.portId] and record.portId or nil,
						day = math.floor(num(record.day, 0, 0, 1e6)),
						method = type(record.method) == "string" and methods[record.method] and record.method or "discover",
						scholarId = type(record.scholarId) == "string" and scholarIds[record.scholarId] and record.scholarId or nil,
						questId = type(record.questId) == "string" and D.Quests.ById[record.questId] and record.questId or nil,
						siteId = type(record.siteId) == "string" and siteIds[record.siteId] and record.siteId or nil,
						eventId = type(record.eventId) == "string" and (D.Story.ById[record.eventId] or D.HistoryEvents.ById[record.eventId]) and record.eventId or nil,
						scholarStory = arc and record.portId==arc.port and (cardId==arc.entry or cardId==arc.middle or cardId==arc.final)
							and record.scholarStory or nil,
					}
				end
			end
		end
		-- 최초 연구는 확정 지급과 미결 증거를 각각 보존한다. 이전 세이브에는 만들지 않는다.
		if D.FirstTechnologyResearch then
			(s :: any).researchFirst = D.FirstTechnologyResearch.read({ researchFirst = saved.researchFirst, discovered = s.discovered, cardOrigins = s.cardOrigins })
		end
		-- [백과 읽기 퀴즈] 보상 받은 카드 id. 기본 상태 타입을 키우지 않으려고 any 로 다룬다.
		local quizDone: { [string]: boolean } = {}
		if type(saved.wikiQuiz) == "table" then
			for id, v in saved.wikiQuiz do
				if v == true and type(id) == "string" and D.Cards.Wiki and D.Cards.Wiki[id] then
					quizDone[id] = true
				end
			end
		end
		(s :: any).wikiQuiz = quizDone
		if type(saved.codexLevel) == "table" then
			for id, v in saved.codexLevel do
				if D.Cards.ById[id] and s.discovered[id] and type(v) == "number" then
					s.codexLevel[id] = math.clamp(math.floor(v), 0, 3)
				end
			end
		end
		-- [기존 세이브 호환] 새 책갈피는 이미 발견한 실재 카드 ID일 때만 복원한다.
		-- 옛 세이브에는 키가 없으므로 빈 책갈피로 읽는다.
		if type(saved.encyclopediaBookmarkId) == "string"
			and D.Cards.ById[saved.encyclopediaBookmarkId]
			and s.discovered[saved.encyclopediaBookmarkId] then
			s.encyclopediaBookmarkId = saved.encyclopediaBookmarkId
		end
		if type(saved.tech) == "table" then
			for id, v in saved.tech do
				if v == true and D.Tech.Tech[id] then
					s.tech[id] = true
				end
			end
		end
		if type(saved.careers) == "table" then
			for _, id in D.Careers.IDS do
				local c = saved.careers[id]
				if type(c) == "table" then
					s.careers[id] = {
						level = math.floor(num(c.level, 1, 1, D.Careers.MAX_LEVEL)),
						xp = math.floor(num(c.xp, 0, 0, 1e9)),
					}
				end
			end
		end
		if type(saved.loadout) == "table" then
			local list, seen = {}, {}
			for _, id in saved.loadout do
				if type(id) == "string" and D.Skills.Skills[id] and not seen[id] and #list < 6 then
					seen[id] = true
					table.insert(list, id)
				end
			end
			if #list > 0 then
				s.loadout = list
			end
		end
		if type(saved.quests) == "table" then
			-- [저장 호환] 기존 금지 품목 납품 임무는 동일 보상·납품 수량의 합법적인 목재 교역으로 이어간다.
			local oldQuests = {
				q_tobacco_amsterdam = "q_logwood_amsterdam",
				q_tobacco_oslo = "q_logwood_oslo",
				q_tobacco_amsterdam2 = "q_logwood_amsterdam2",
			}
			-- 완료 기록이 우선한다. 옛 ID와 현재 ID가 섞여도 완료 의뢰가 진행 슬롯을 차지하지 않는다.
			if type(saved.quests.done) == "table" then
				for id, v in saved.quests.done do
					local currentId = oldQuests[id] or id
					if v == true and D.Quests.ById[currentId] then
						s.quests.done[currentId] = true
					end
				end
			end
			-- Exact completed lessons are evidence for older saves. Do not invent
			-- when the recipe was learned or replay any rewards or card animations.
			for cardId, lesson in (D.Cards :: any).TavernRecipeLessons or {} do
				if s.quests.done[lesson.questId] and D.Cards.ById[cardId] then s.discovered[cardId] = true end
			end
			local target=if type(saved.quests.cardTarget)=="string" then D.Quests.ById[saved.quests.cardTarget] else nil
			if target and target.cardAcquisitionGoal and not s.quests.done[target.id] then s.quests.cardTarget=target.id end
			if type(saved.quests.active) == "table" then
				for id, q in saved.quests.active do
					local currentId = oldQuests[id] or id
					local def = D.Quests.ById[currentId]
					if def and type(q) == "table" and not s.quests.done[currentId] then
						local delivered = math.floor(num(q.delivered, 0, 0, 1e6))
						local baseWins = math.floor(num(q.baseWins, 0, 0, 1e9))
						if def.kind == "deliver" then delivered = math.min(delivered, def.amount) end
						local existing = s.quests.active[currentId]
						if existing then
							-- 같은 의뢰의 옛·새 납품 기록은 합산하지 않고 더 진행한 기록을 보존한다.
							delivered = math.max(delivered, existing.delivered)
							baseWins = math.max(baseWins, existing.baseWins)
						end
						local record: any = { delivered = delivered, baseWins = baseWins, directMode = q.directMode==true }
						if def.fieldWarRescue and (q.warRescued == def.fieldWarRescue.routeId or (existing and existing.warRescued == def.fieldWarRescue.routeId)) then
							record.warRescued = def.fieldWarRescue.routeId
						end
						if def.cardAcquisitionRegion then
							local rules = D.Quests.CardAcquisition
							local route=rules.ByQuest[currentId] or (def.cardAcquisitionPaused and rules.PausedTargets[def.battleCardRewardId])
							if route then
								record.cardSteps = rules.restoreSteps(route,q.cardSteps,delivered)
								record.delivered = rules.progress(route,record)
							end
						end
						s.quests.active[currentId] = record
					end
				end
			end
		end
		if type(saved.specialty) == "string" and D.Specialties.SpecialtyById[saved.specialty] then
			s.specialty = saved.specialty
		end
		if type(saved.advDone) == "table" then
			for id, v in saved.advDone do
				if type(id) == "string" and #id <= 40 and v == true then
					s.advDone[id] = true
				end
			end
		end
		s.specAuto = saved.specAuto == true and s.specialty ~= nil
		if type(saved.subSpecialty) == "string" and D.Specialties.SpecialtyById[saved.subSpecialty] and saved.subSpecialty ~= s.specialty then
			s.subSpecialty = saved.subSpecialty
		end
		if type(saved.specLevels) == "table" then
			for id, rec in saved.specLevels do
				if type(id) == "string" and D.Specialties.SpecialtyById[id] and type(rec) == "table" then
					local lv = math.floor(num(rec.level, 1, 1, D.Specialties.MAX_LEVEL))
					s.specLevels[id] = {
						level = lv,
						xp = if lv >= D.Specialties.MAX_LEVEL then 0 else math.floor(num(rec.xp, 0, 0, 1e7)),
					}
				end
			end
		end
		if type(saved.affinity) == "table" then
			for id, v in saved.affinity do
				if type(id) == "string" and D.Specialties.CompanionById[id] then
					s.affinity[id] = math.floor(num(v, 0, 0, D.Specialties.MAX_AFFINITY))
				end
			end
		end
		-- 동료별 하루 대화·질문 보상 기록: 구형 저장은 빈 표, 오늘의 유효한 기록만 복원한다.
		for _, key in { "talked", "chatted" } do
			if type(saved[key]) == "table" then
				for id, day in saved[key] do
					if type(id) == "string" and D.Specialties.CompanionById[id] and day == s.day then
						(s :: any)[key][id] = day
					end
				end
			end
		end
		-- 이전 저장은 빈 숙련 장부로 복원하고 등록된 동료 ID와 상한만 허용한다.
		if type(saved.companionDutyXp) == "table" then
			for id, xp in saved.companionDutyXp do
				if type(id) == "string" and D.Specialties.CompanionById[id] then
					s.companionDutyXp[id] = math.floor(num(xp, 0, 0, 50))
				end
			end
		end
		if type(saved.companions) == "table" then
			for _, id in saved.companions do
				if
					type(id) == "string"
					and D.Specialties.CompanionById[id]
					and not table.find(s.companions, id)
					and #s.companions < D.Specialties.slotsFor(D.Ships.Ships[s.ship.id].class)
				then
					table.insert(s.companions, id)
				end
			end
		end
		-- 배의 자리: 저장된 자리가 올바르면 따르고, 앉지 못한 동료는 맞는 직책 → 빈 자리 순으로 앉힌다
		if type(saved.stations) == "table" then
			for stId, who in saved.stations do
				if type(stId) == "string" and D.Specialties.StationById[stId] and type(who) == "string" and table.find(s.companions, who) then
					local dup = false
					for _, w in s.stations do
						if w == who then
							dup = true
						end
					end
					if not dup then
						s.stations[stId] = who
					end
				end
			end
		end
		for _, cid in s.companions do
			local seated = false
			for _, w in s.stations do
				if w == cid then
					seated = true
				end
			end
			if not seated then
				local want = D.Specialties.CompanionStation[cid] or "boatswain"
				if s.stations[want] == nil then
					s.stations[want] = cid
				else
					for _, st in D.Specialties.Stations do
						if s.stations[st.id] == nil then
							s.stations[st.id] = cid
							break
						end
					end
				end
			end
		end
		if type(saved.bank) == "table" then
			s.bank.deposit = math.floor(num(saved.bank.deposit, 0, 0, 1e12))
			s.bank.loan = math.floor(num(saved.bank.loan, 0, 0, 1e12))
			s.bank.lastDay = math.floor(num(saved.bank.lastDay, 0, 0, 1e9))
		end
		s.license = math.floor(num(saved.license, 0, 0, #D.Ships.Licenses))
		s.insured = saved.insured == true
		s.morale = math.floor(num(saved.morale, 80, 0, 100))
		if type(saved.bounty) == "table" then
			if type(saved.bounty.taken) == "table" then
				for id, v in saved.bounty.taken do
					if type(id) == "string" and #id < 40 and type(v) == "number" then
						s.bounty.taken[id] = math.floor(num(v, 0, 0, 1e9))
					end
				end
			end
			if type(saved.bounty.fieldWins)=="table" then
				for id,wins in saved.bounty.fieldWins do
					if type(id)=="string" and s.bounty.taken[id]~=nil then s.bounty.fieldWins[id]=math.floor(num(wins,0,0,20)) end
				end
			end
			if type(saved.bounty.done) == "table" then
				for id, v in saved.bounty.done do
					if type(id) == "string" and #id < 40 and v == true then
						s.bounty.done[id] = true
					end
				end
			end
		end
		s.escorts = math.floor(num(saved.escorts, 0, 0, 3))
		s.fleet = {}
		if type(saved.fleet) == "table" then
			for _, f in saved.fleet do
				if type(f) == "table" and type(f.id) == "string" and D.Ships.Ships[f.id] and #s.fleet < 3 then
					local fd = D.Ships.Ships[f.id]
					table.insert(s.fleet, { id = f.id, hull = math.floor(num(f.hull, fd.hull, 1, fd.hull)), sailDesign = if D.Ships.Ships[f.id] then D.Ships.sanitizeSailDesign(f.sailDesign) else nil })
				end
			end
		end
		if type(saved.rep) == "table" then
			for k, v in saved.rep do
				if type(k) == "string" and #k < 30 then
					s.rep[k] = math.floor(num(v, 0, 0, 100))
				end
			end
		end
		if type(saved.gear) == "table" then
			if type(saved.gear.owned) == "table" then
				for _, id in saved.gear.owned do
					if type(id) == "string" and D.Gear.ById[id] and not table.find(s.gear.owned, id) then
						table.insert(s.gear.owned, id)
					end
				end
			end
			if type(saved.gear.equipped) == "table" then
				for _, id in saved.gear.equipped do
					if type(id) == "string" and table.find(s.gear.owned, id) and not table.find(s.gear.equipped, id) and #s.gear.equipped < D.Gear.SLOTS then
						table.insert(s.gear.equipped, id)
					end
				end
			end
			local seq = saved.gear.itemBoxSerial
			if type(seq) == "number" and seq >= 1 and seq <= 1000000000 and seq % 1 == 0 then
				s.gear.itemBoxSerial = seq
				local box = saved.gear.itemBox
				if type(box) == "table" and box.token == seq and type(box.ids) == "table" then
					local ids = {}
					for _, id in box.ids do
						if #ids >= 3 then break end
						if type(id) == "string" and D.Gear.ById[id] and not table.find(ids, id) and not table.find(s.gear.owned, id) then
							table.insert(ids, id)
						end
					end
					if #ids > 0 then s.gear.itemBox = { token = seq, ids = ids } end
				end
			end
		end
		if type(saved.storySeen) == "table" then
			for k, v in saved.storySeen do
				if type(k) == "string" and v == true and #k < 40 then
					s.storySeen[k] = true
				end
			end
		end
		if type(saved.maps) == "table" then
			for _, m in saved.maps do
				if type(m) == "table" and type(m.to) == "string" and D.Ports.Ports[m.to] and #s.maps < 3 then
					table.insert(s.maps, { to = m.to, reward = math.floor(num(m.reward, 300, 50, 5000)) })
				end
			end
		end
		if type(saved.auto) == "table" then
			s.auto.supplies = saved.auto.supplies == true
			s.auto.crew = saved.auto.crew == true
		end
		s.title = math.floor(num(saved.title, 0, 0, #D.Facilities.TITLES))
		if type(saved.contract) == "table" and D.Ports.Goods[saved.contract.goodId] and D.Ports.Ports[saved.contract.toPortId] then
			local c = saved.contract
			local restored = {
				goodId = c.goodId,
				amount = math.floor(num(c.amount, 1, 1, 100)),
				toPortId = c.toPortId,
				reward = math.floor(num(c.reward, 0, 0, 1e7)),
				fame = math.floor(num(c.fame, 0, 0, 1000)),
				deadline = math.floor(num(c.deadline, 0, 0, 1e9)),
			}
			if c.workOrder == nil then
				s.contract = restored
			else
				local orders = D.ProductionChains.FarmOrdersById
				local order = type(c.workOrder) == "string" and orders and orders[c.workOrder]
				-- Validate the existing contract's optional provenance; never restore an invalid public order as a guild quest.
				if order and order.output == c.goodId and order.toPort == c.toPortId
					and restored.amount == D.ProductionChains.FarmDeliveryAmount then
					restored.workOrder = order.id
					s.contract = restored
				end
			end
		end
		if type(saved.collected) == "table" then
			for key, v in saved.collected do
				if type(key) == "string" and v == true and key:match("^[%w]+:%d+$") then
					s.collected[key] = true
				end
			end
		end
		if type(saved.story) == "table" then
			for id, choice in saved.story do
				local e = type(id) == "string" and D.Story.ById[id]
				if e and type(choice) == "number" and e.choices[math.floor(choice)] then
					s.story[id] = math.floor(choice)
				end
			end
		end
		if type(saved.harbor) == "table" then
			for id, v in saved.harbor do
				if type(id) == "string" and D.Ports.Ports[id] then
					s.harbor[id] = math.floor(num(v, 0, 0, 1e9))
				end
			end
		end
		if type(saved.harborBoost) == "table" then
			for k, v in saved.harborBoost do
				if type(k) == "string" and #k < 60 and type(v) == "number" then
					s.harborBoost[k] = math.floor(math.clamp(v, 0, 1e7))
				end
			end
		end
		if type(saved.priceBook) == "table" then
			for gid, byPort in saved.priceBook do
				if type(gid) == "string" and D.Ports.Goods[gid] and type(byPort) == "table" then
					local clean = {}
					for pid, e in byPort do
						if type(pid) == "string" and D.Ports.Ports[pid] and type(e) == "table" then
							clean[pid] = { sell = math.floor(num(e.sell, 0, 0, 1e7)), day = math.floor(num(e.day, 0, 0, 1e7)) }
						end
					end
					s.priceBook[gid] = clean
				end
			end
		end
		for _, key in { "harborPaid", "harborTrade", "portTradeCredit" } do
			if type(saved[key]) == "table" then
				for id, v in saved[key] do
					if type(id) == "string" and D.Ports.Ports[id] then
						s[key][id] = math.floor(num(v, 0, 0, if key == "portTradeCredit" then 150 else 1e9))
					end
				end
			end
		end
		if type(saved.harborSeen) == "table" then
			for id, v in saved.harborSeen do
				if type(id) == "string" and D.Ports.Ports[id] then
					s.harborSeen[id] = math.floor(num(v, 0, 0, 1e7))
				end
			end
		end
		if type(saved.bosses) == "table" then
			for id, rec in saved.bosses do
				if type(id) == "string" and D.Bosses.ById[id] and type(rec) == "table" then
					s.bosses[id] = {
						defeated = math.floor(num(rec.defeated, 0, 0, 1e6)),
						lastDay = math.floor(num(rec.lastDay, -1e6, -1e6, 1e6)),
					}
					if type(rec.legend) == "table" and D.Bosses.Stories and D.Bosses.Stories[id] then
						local legend = rec.legend
						local function validPort(portId)
							return if type(portId) == "string" and D.Ports.Ports[portId] then portId else nil
						end
						local origin, destination = validPort(legend.from), validPort(legend.to)
						local cluePort = validPort(legend.cluePort)
						local story = D.Bosses.Stories[id]
						local boss = D.Bosses.ById[id]
						local openSea = id == "ghost_ship" or id == "kraken"
						local sighted = openSea and legend.sighted == true and origin ~= nil and destination ~= nil and origin ~= destination
						local regional = not story.atSeaOnly and cluePort ~= nil and table.find(boss.portIds, cluePort) ~= nil
						local studyDone = rec.legend.studyDone == true and s.bosses[id].defeated > 0 and D.CardBook.BOSS_CARD[id] ~= nil
						if story.atSeaOnly or regional or sighted or studyDone then
							local keepRoute = origin and destination and origin ~= destination and (sighted or (regional and table.find(boss.portIds, destination) ~= nil))
							s.bosses[id].legend = {
								cluePort = cluePort,
								from = if keepRoute then origin else nil,
								to = if keepRoute then destination else nil,
								sighted = sighted or nil,
								studyDone = studyDone or nil,
							}
						end
					end
				end
			end
		end
		if type(saved.tavernJobs) == "table" then
			for id, day in saved.tavernJobs do
				if type(id) == "string" and #id < 40 then
					s.tavernJobs[id] = math.floor(num(day, 0, 0, 1e7))
				end
			end
		end
		if type(saved.tavernQ) == "table" then
			local t = saved.tavernQ
			local q = s.tavernQ
			local function sid(v)
				return type(v) == "string" and #v < 40 and v or nil
			end
			if type(t.active) == "table" and sid(t.active.id) then
				q.active = { id = t.active.id, src = sid(t.active.src) or "job", due = math.floor(num(t.active.due, 0, 0, 1e7)) }
			end
			if type(t.offer) == "table" and type(t.offer.ids) == "table" and sid(t.offer.port) then
				local list = {}
				for i = 1, math.min(3, #t.offer.ids) do
					if sid(t.offer.ids[i]) then
						table.insert(list, t.offer.ids[i])
					end
				end
				if #list > 0 then
					q.offer = { kind = sid(t.offer.kind) or "job", ids = list, port = t.offer.port, day = math.floor(num(t.offer.day, 0, 0, 1e7)) }
				end
			end
			q.rumorEvent = sid(t.rumorEvent)
			q.grandSeen = if type(t.grandSeen) == "string" and #t.grandSeen < 80 then t.grandSeen else nil
		end
		if type(saved.stats) == "table" then
			if saved.stats.landHuntReceipts ~= nil then
				local receipts = LandHuntMaterials.restore(D, saved.stats.landHuntReceipts, s.campaignId)
				if receipts then s.stats.landHuntReceipts = receipts else s._landHuntReceiptsInvalid = true end
			end
			if saved.stats.seaLifeCaptureReceipts ~= nil then
				local receipts = SeaLifeCaptureReceipts.restore(D, saved.stats.seaLifeCaptureReceipts, s.campaignId)
				if receipts then s.stats.seaLifeCaptureReceipts = receipts else s._seaLifeCaptureReceiptsInvalid = true end
			end
			local firstBasicFisherySupplies = saved.stats.firstBasicFisherySupplies
			if type(firstBasicFisherySupplies) == "number" and firstBasicFisherySupplies >= 1
				and firstBasicFisherySupplies <= 25 and firstBasicFisherySupplies % 1 == 0 then
				s.stats.firstBasicFisherySupplies = firstBasicFisherySupplies
			end
			s.stats.battlesWon = math.floor(num(saved.stats.battlesWon, 0, 0, 1e9))
			s.stats.battlesLost = math.floor(num(saved.stats.battlesLost, 0, 0, 1e9))
			s.stats.explored = math.floor(num(saved.stats.explored, 0, 0, 1e9))
			-- [이야기 퀘스트 시스템] 함대전 완수·지도자 대결·선택 분기 기록 복원
			D.Quests.Kit.sanitizeStats(saved.stats, s.stats, num)
			-- 수동 항해의 기존 기록은 자동 항해 점수와 안내 완료 상태에 사용한다.
			local restored: any = s.stats
			-- Re-observations are tiny, exact and only from an era when that site was open.
			local surveys = saved.stats.marketSourceSurveys
			if type(surveys) == "table" then
				local valid = {}
				for siteId, site in D.Sites.MarketSources or {} do
					local record = surveys[siteId]
					local card = type(record) == "table" and type(record.cardId) == "string" and D.Cards.ById[record.cardId]
					local day = card and record.day
					if card and s.discovered[record.cardId] == true and table.find(site.marketSource.cardIds, record.cardId)
						and table.find(site.pool, record.cardId) and type(day) == "number" and day == math.floor(day :: number)
						and day >= 0 and day <= s.day then
						local year = s.startYear + math.floor(day / 365)
						if D.PortEras.isOpen(site.portId, year) and (not site.fromYear or year >= site.fromYear)
							and (not card.fromYear or year >= card.fromYear) then
							valid[siteId] = { cardId = record.cardId, day = day }
						end
					end
				end
				if next(valid) then restored.marketSourceSurveys = valid end
			end
			if saved.stats.lostChartVersion==2 and s.story.lc_1==1 then restored.lostChartVersion=2 end
			local oldScores = saved.stats.manualScores
			if type(oldScores) == "table" then
				local scores = {}
				for i = math.max(1, #oldScores - 4), #oldScores do
					local value = oldScores[i]
					if type(value) == "number" and value == value and value >= 0 and value <= 1 then
						table.insert(scores, value)
					end
				end
				restored.manualScores = scores
			end
			if type(saved.stats.routeStars) == "table" then
				local stars = {}
				for route, value in saved.stats.routeStars do
					if type(route) == "string" and type(value) == "number" and value == math.floor(value) and value >= 1 and value <= 3 then
						local fromId, toId = string.match(route, "^([^>]+)>([^>]+)$")
						if fromId and toId and fromId ~= toId and D.Ports.Ports[fromId] and D.Ports.Ports[toId] then
							stars[route] = value
						end
					end
				end
				restored.routeStars = stars
			end
			if saved.stats.sailTutorialDone == true then restored.sailTutorialDone = true end

			-- [교역 재미] 상회 등급·최초 수입·희귀 화물 기록 복원
			if D.TradeFun then
				local tf: any = D.TradeFun.sanitize(saved.stats.tradeFun)
				if tf then (s.stats :: any).tradeFun = tf end
			end
			local projects: any = D.PortBuildings.Projects.sanitize(saved.stats.buildProjects)
			if projects then
				(s.stats :: any).buildProjects = projects
			end
			-- [길드 허가증] 특산품·명품 거래가 열린 항구 목록 복원(실제 항구 id 만)
			if type(saved.stats.permits) == "table" then
				local permits = {}
				for id, v in saved.stats.permits do
					if v == true and type(id) == "string" and D.Ports.Ports[id] then permits[id] = true end
				end
				if next(permits) then (s.stats :: any).permits = permits end
			end
			-- [연타 기록 마이그레이션] 이전 저장은 0으로 복원하고, 개인 최고 기록은 보상과 독립해 보관한다.
			s.stats.fieldStreakBest = math.floor(num(saved.stats.fieldStreakBest, 0, 0, 500))
			-- [생활 기록 복원] 직접 활동 누적(life)과 직접 잡은 종(hunted). 저장 후에도 생활 퀘스트 진행이 이어진다.
			if type(saved.stats.life) == "table" then
				local life = {}
				for kind, row in saved.stats.life do
					if D.LifeLog and D.LifeLog.KINDS[kind] and type(row) == "table" then
						local out, n = {}, 0
						for gid, v in row do
							if type(gid) == "string" and #gid <= 40 and n < 400 then out[gid] = math.floor(num(v, 0, 0, 1e9)); n += 1 end
						end
						life[kind] = out
					end
				end
				(s.stats :: any).life = life
			end
			-- [생활 디테일 복원] 첫 기록 일지·이웃 단골 관계·오늘 건넨 주문
			if type(saved.stats.lifeFirsts) == "table" then
				local firsts, n = {}, 0
				for key, rec in saved.stats.lifeFirsts do
					if type(key) == "string" and #key <= 60 and type(rec) == "table" and n < 300 then firsts[key] = { d = math.floor(num(rec.d, 0, 0, 1e7)) }; n += 1 end
				end
				(s.stats :: any).lifeFirsts = firsts
			end
			if type(saved.stats.neighbors) == "table" then
				local nb, n = {}, 0
				for key, v in saved.stats.neighbors do
					if type(key) == "string" and #key <= 40 and n < 400 then nb[key] = math.floor(num(v, 0, 0, 1e6)); n += 1 end
				end
				(s.stats :: any).neighbors = nb
			end
			local nd = saved.stats.neighborDone
			if type(nd) == "table" and type(nd.port) == "string" and type(nd.ids) == "table" then
				local ids = {}
				for k, v in nd.ids do if (k == "1" or k == "2") and v == true then ids[k] = true end end
				(s.stats :: any).neighborDone = { day = math.floor(num(nd.day, 0, 0, 1e7)), port = string.sub(nd.port, 1, 40), ids = ids }
			end
			if type(saved.stats.hunted) == "table" and D.LifeHunt then
				local hunted = {}
				for sp, v in saved.stats.hunted do
					if type(sp) == "string" and D.LifeHunt.Species[sp] then hunted[sp] = math.floor(num(v, 0, 0, 1e6)) end
				end
				(s.stats :: any).hunted = hunted
			end
			-- [기존 저장 호환] 구역 진행 기록이 없는 옛 세이브는 그대로 읽는다.
			-- 완료 구역과 단서만 복원한다. 보스 중간 체력·기술 단계 등 전투 임시 상태는 읽지 않는다.
			local cp = saved.stats.fieldCheckpoint
			if type(cp) == "table" and cp.version == 1 and type(cp.siteId) == "string" and type(cp.cardId) == "string"
				and type(cp.stage) == "number" and cp.stage == math.floor(cp.stage) and cp.stage >= 1
				and D.Cards.ById[cp.cardId] and not s.discovered[cp.cardId] then
				for _, site in D.Sites.Sites do
					if site.id == cp.siteId and cp.stage <= math.clamp(site.days, 1, 3) and table.find(site.pool, cp.cardId) then
						local q = D.Quests and D.Quests.ById and D.Quests.ById.q_lost_chart_house
						local bossRoom = if q and q.exploreSite==site.id and q.cardId==cp.cardId
							and type(cp.bossRoom)=="string" and cp.bossRoom==q.fieldBossRoom then q.fieldBossRoom else nil
						(s.stats :: any).fieldCheckpoint = { version = 1, siteId = site.id, stage = cp.stage, cardId = cp.cardId, bossRoom = bossRoom }
						break
					end
				end
			end
			if type(saved.stats.visited) == "table" then
				for id, v in saved.stats.visited do
					if v == true and D.Ports.Ports[id] then
						s.stats.visited[id] = true
					end
				end
			end
		end
		if type(saved.room) == "table" and type(saved.room.id) == "string" and #saved.room.id <= 40 then
			s.room = { id = saved.room.id }
		end
		if type(saved.order) == "table" then
			for id, r in saved.order do
				if type(id) == "string" and D.Ports.Ports[id] and type(r) == "table" then
					s.order[id] = { v = num(r.v, 0, 0, 100), day = math.floor(num(r.day, 0, 0, 1e9)), patrolDay = math.floor(num(r.patrolDay, -1000, -1000, 1e9)) }
				end
			end
		end
		s.orderPatrols = math.floor(num(saved.orderPatrols, 0, 0, 1e9))
		if type(saved.peopleTalked) == "table" then
			for k, v in saved.peopleTalked do
				if v == true and type(k) == "string" and #k <= 40 then s.peopleTalked[k] = true end
			end
		end
		if type(saved.peopleClaimed) == "table" then
			for k, v in saved.peopleClaimed do
				if v == true and type(k) == "string" and #k <= 4 and tonumber(k) then s.peopleClaimed[k] = true end
			end
		end
		if type(saved.world) == "table" then
			local wv = saved.world
			local w = { rng = math.floor(num(wv.rng, 1, 1, 2147483646)), nextDay = math.floor(num(wv.nextDay, 0, 0, 1e9)), cool = {}, active = {}, log = {}, aided = math.floor(num(wv.aided, 0, 0, 1e6)), queue = {}, done = {} }
			if type(wv.cool) == "table" then
				for id, d in wv.cool do
					if type(id) == "string" and #id <= 40 and type(d) == "number" then w.cool[id] = d end
				end
			end
			if type(wv.done) == "table" then
				for id, v in wv.done do
					if v == true and type(id) == "string" and D.WorldEvents.ById[id] then w.done[id] = true end
				end
			end
			for _, q in type(wv.queue) == "table" and wv.queue or {} do
				if type(q) == "table" and type(q.id) == "string" and D.WorldEvents.ById[q.id] and type(q.day) == "number" and type(q.region) == "string" and #w.queue < 20 then
					table.insert(w.queue, { id = q.id, day = q.day, region = string.sub(q.region, 1, 24), cause = if type(q.cause) == "string" then string.sub(q.cause, 1, 60) else nil })
				end
			end
			for _, a in type(wv.active) == "table" and wv.active or {} do
				if type(a) == "table" and type(a.id) == "string" and D.WorldEvents.ById[a.id] and type(a.region) == "string" and type(a.endDay) == "number" and #w.active < 20 then
					table.insert(w.active, { id = a.id, wid = if type(a.wid) == "number" then a.wid else 0, region = string.sub(a.region, 1, 24), title = string.sub(tostring(a.title), 1, 60), text = string.sub(tostring(a.text), 1, 200),
						kind = if a.kind == "fortune" then "fortune" else "disaster", startDay = num(a.startDay, 0, 0, 1e9), endDay = a.endDay, aided = a.aided == true })
				end
			end
			for _, l in type(wv.log) == "table" and wv.log or {} do
				if type(l) == "table" and #w.log < 15 then
					table.insert(w.log, { day = num(l.day, 0, 0, 1e9), year = math.floor(num(l.year, 1650, 1000, 3000)), title = string.sub(tostring(l.title), 1, 60), kind = if l.kind == "fortune" then "fortune" else "disaster", region = string.sub(tostring(l.region), 1, 24), result = string.sub(tostring(l.result), 1, 80) })
				end
			end
			s.world = w
		end
		if type(saved.diplo) == "table" then
			local dv = saved.diplo
			local di = s.diplo
			for id, v in type(dv.rep) == "table" and dv.rep or {} do
				if type(id) == "string" and D.Specialties.PowerName[id] and type(v) == "number" then
					di.rep[id] = math.floor(math.clamp(v, -100, 100))
				end
			end
			for id, v in type(dv.met) == "table" and dv.met or {} do
				if v == true and type(id) == "string" and D.Specialties.VoyagerById[id] then di.met[id] = true end
			end
			for id, v in type(dv.honor) == "table" and dv.honor or {} do
				if v == true and type(id) == "string" and D.Specialties.PowerName[id] then di.honor[id] = true end
			end
			for id, v in type(dv.warSeen) == "table" and dv.warSeen or {} do
				if (v == "on" or v == "end") and type(id) == "string" and #id <= 30 then di.warSeen[id] = v end
			end
			di.passUntil = num(dv.passUntil, 0, 0, 1e9)
			di.rivalN = math.floor(num(dv.rivalN, 0, 0, 5))
			di.rivalDay = math.floor(num(dv.rivalDay, -99, -99, 1e9))
			if type(dv.last) == "string" and D.Ports.Ports[dv.last] then di.last = dv.last end
		end
		if type(saved.pace) == "table" then
			s.pace.days = math.floor(num(saved.pace.days, 0, 0, 365 * 10))
			s.pace.window = math.floor(num(saved.pace.window, 0, 0, 1e9))
			s.pace.used = math.floor(num(saved.pace.used, 0, 0, 1000))
		end
		if type(saved.portStages) == "table" then
			for portId, t in saved.portStages do
				if type(portId) == "string" and #portId <= 40 and type(t) == "table" then
					s.portStages[portId] = {}
					for chainId, n in t do
						if type(chainId) == "string" and #chainId <= 24 and type(n) == "number" and n == n then
							s.portStages[portId][chainId] = math.floor(math.clamp(n :: number, 0, 10))
						end
					end
				end
			end
		end
		if type(saved.cardbook) == "table" then
			s.cardbook = D.CardBook.sanitize(saved.cardbook, D.BoardingCards.factionOf(s.nationId))
		end
		if type(saved.stocks) == "table" then
			local k = saved.stocks
			for _, field in { "held", "cost" } do
				if type(k[field]) == "table" then
					for id, v in k[field] do
						if type(id) == "string" and #id <= 24 and type(v) == "number" and v == v then
							s.stocks[field][id] = math.floor(math.clamp(v :: number, 0, 1e12))
						end
					end
				end
			end
			s.stocks.next = if type(k.next) == "number" then math.floor(k.next) else s.stocks.next
			s.stocks.divTotal = math.floor(num(k.divTotal, 0, 0, 1e12))
			s.stocks.trades = math.floor(num(k.trades, 0, 0, 1e9))
		end
		if type(saved.chron) == "table" then
			local ch = saved.chron
			if type(ch.seen) == "table" then
				local n = 0
				for id, v in ch.seen do
					if type(id) == "string" and #id <= 40 and type(v) == "number" and n < 300 then
						s.chron.seen[id] = math.floor(math.clamp(v, 0, 1e7))
						n += 1
					end
				end
			end
			if type(ch.notesBy) == "table" then
				for id, v in ch.notesBy do
					if type(id) == "string" and #id <= 30 and type(v) == "number" then
						s.chron.notesBy[id] = math.floor(math.clamp(v, 0, 999))
					end
				end
			end
			if type(ch.draftDiscs) == "table" then
				for _, id in ch.draftDiscs do
					if type(id) == "string" and #id <= 30 and #s.chron.draftDiscs < 99 then
						table.insert(s.chron.draftDiscs, id)
					end
				end
			end
			s.chron.notes = math.floor(num(ch.notes, 0, 0, 999))
			s.chron.drafts = math.floor(num(ch.drafts, 0, 0, 99))
			if type(ch.papers) == "table" then
				for _, t in ch.papers do
					if type(t) == "string" and #s.chron.papers < 30 then
						table.insert(s.chron.papers, string.sub(t, 1, 80))
					end
				end
			end
		end
		if type(saved.history) == "table" then
			local h = saved.history
			if type(h.seen) == "table" then
				for id, v in h.seen do
					if type(id) == "string" and #id <= 40 and type(v) == "number" then
						s.history.seen[id] = math.floor(math.clamp(v, 0, 9))
					end
				end
			end
			if type(h.pending) == "string" and #h.pending <= 40 then
				s.history.pending = h.pending
			end
			if type(h.fx) == "table" then
				for _, f in h.fx do
					if type(f) == "table" and type(f.goods) == "table" and type(f.regions) == "table" and type(f.mult) == "number" and type(f.untilDay) == "number" and #s.history.fx < 40 then
						local goods, regions = {}, {}
						for _, g in f.goods do
							if type(g) == "string" and #g <= 24 and D.Ports.Goods[g] then table.insert(goods, g) end
						end
						for _, r in f.regions do
							if type(r) == "string" and #r <= 24 then table.insert(regions, r) end
						end
						table.insert(s.history.fx, { goods = goods, regions = regions, mult = math.clamp(f.mult, 0.3, 3), untilDay = f.untilDay, title = if type(f.title) == "string" then string.sub(f.title, 1, 60) else nil, wid = if type(f.wid) == "number" then f.wid else nil })
					end
				end
			end
		end
		if type(saved.animals) == "table" and D.AnimalCompanions then
			local AC = D.AnimalCompanions
			local list, ids = {}, {}
			for _, a in (if type(saved.animals.list) == "table" then saved.animals.list else {}) do
				if #list >= AC.MAX then break end
				if type(a) == "table" and type(a.id) == "string" and #a.id <= 12 and not ids[a.id] and type(a.kind) == "string" and AC.ById[a.kind] and type(a.stats) == "table" then
					local st = {}
					for _, k in AC.STATS do st[k] = math.clamp(math.floor(num(a.stats[k], 5, 1, 10)), 1, 10) end
					ids[a.id] = true
					table.insert(list, { id = a.id, kind = a.kind, name = if type(a.name) == "string" and #a.name <= 30 then a.name else AC.ById[a.kind].name,
						stats = st, gen = math.floor(num(a.gen, 1, 1, 99)), bond = math.floor(num(a.bond, 0, 0, 100)), bredDay = math.floor(num(a.bredDay, -1, -1, 1e9)),
						mix = if type(a.mix) == "table" and type(a.mix[1]) == "string" and AC.ById[a.mix[1]] and type(a.mix[2]) == "string" and AC.ById[a.mix[2]] then { a.mix[1], a.mix[2] } else nil,
						parents = if type(a.parents) == "table" and type(a.parents[1]) == "string" and #a.parents[1] <= 40 and type(a.parents[2]) == "string" and #a.parents[2] <= 40 then { a.parents[1], a.parents[2] } else nil })
				end
			end
			s.animals = { list = list, seq = math.floor(num(saved.animals.seq, 0, 0, 1e6)),
				active = if type(saved.animals.active) == "string" and ids[saved.animals.active] then saved.animals.active else nil }
		end
		if type(saved.recipes) == "table" and D.RecipeLab then
			local RL = D.RecipeLab
			local book, seen = {}, {}
			for _, r in (if type(saved.recipes.book) == "table" then saved.recipes.book else {}) do
				if #book >= RL.MAX_BOOK then break end
				if type(r) == "table" and type(r.key) == "string" and not seen[r.key] and type(r.ings) == "table" and type(r.method) == "string" and RL.MethodById[r.method] then
					local ings, okI = {}, #r.ings >= 1 and #r.ings <= 5
					for _, id in r.ings do if type(id) == "string" and RL.tagsOf(id) then table.insert(ings, id) else okI = false end end
					if okI and RL.keyOf(ings, r.method) == r.key then
						seen[r.key] = true
						table.insert(book, { key = r.key, name = if type(r.name) == "string" and #r.name <= 60 then r.name else r.key,
							parent = if type(r.parent) == "string" and #r.parent <= 200 then r.parent else nil, ings = ings, method = r.method,
							stars = math.clamp(math.floor(num(r.stars, 1, 1, 3)), 1, 3), rare = if type(r.rare) == "string" then r.rare else nil,
							port = if type(r.port) == "string" and D.Ports.Ports[r.port] then r.port else nil, day = math.floor(num(r.day, 0, 0, 1e9)) })
					end
				end
			end
			s.recipes = { book = book, fails = math.floor(num(saved.recipes.fails, 0, 0, 1e6)),
				lastFail = if type(saved.recipes.lastFail) == "string" and #saved.recipes.lastFail <= 120 then saved.recipes.lastFail else nil }
		end
		if type(saved.homes) == "table" and D.Gear and D.Gear.Homes then
			local H = D.Gear.Homes
			for portId, h in saved.homes do
				if type(portId) == "string" and D.Ports.Ports[portId] and type(h) == "table" and type(h.type) == "string" and H.ById[h.type] then
					local home = { type = h.type, facilities = {}, decor = {} }
					for fid, lv in (if type(h.facilities) == "table" then h.facilities else {}) do
						if type(fid) == "string" and H.FacilityById[fid] and type(lv) == "number" then home.facilities[fid] = math.clamp(math.floor(lv), 1, 3) end
					end
					for _, did in (if type(h.decor) == "table" then h.decor else {}) do
						if type(did) == "string" and H.DecorById[did] and not table.find(home.decor, did) and #home.decor < (H.DecorSlots[h.type] or 6) then table.insert(home.decor, did) end
					end
					s.homes[portId] = home
				end
			end
		end
		if type(saved.landmarks) == "table" then
			for portId, t in saved.landmarks do
				if type(portId) == "string" and #portId <= 40 and type(t) == "table" then
					s.landmarks[portId] = {}
					for id, v in t do
						if type(id) == "string" and #id <= 24 and v == true then
							s.landmarks[portId][id] = true
						end
					end
				end
			end
		end
		if type(saved.portTech) == "table" then
			for portId, t in saved.portTech do
				if type(portId) == "string" and #portId <= 40 and type(t) == "table" then
					s.portTech[portId] = {}
					for disc, v in t do
						if type(disc) == "string" and #disc <= 24 and type(v) == "number" and v == v then
							s.portTech[portId][disc] = math.floor(math.clamp(v, 0, 100000))
						end
					end
				end
			end
		end
		if type(saved.academy) == "table" then
			s.academy.presented = math.floor(num(saved.academy.presented, 0, 0, 1e6))
			s.academy.expos = math.floor(num(saved.academy.expos, 0, 0, 1e6))
			s.academy.medals = math.floor(num(saved.academy.medals, 0, 0, 1e6))
			s.academy.joint = math.floor(num(saved.academy.joint, 0, 0, 1e6))
			s.academy.era = math.floor(num(saved.academy.era, 1, 1, 5))
			s.academy.launched = math.floor(num(saved.academy.launched, 0, 0, 1e6))
			if type(saved.academy.shown) == "table" then
				for k, v in saved.academy.shown do
					if type(k) == "string" and #k <= 60 and v == true then
						s.academy.shown[k] = true
					end
				end
			end
			if type(saved.academy.last) == "table" then
				for k, v in saved.academy.last do
					if type(k) == "string" and #k <= 60 and type(v) == "number" and v == v then
						s.academy.last[k] = math.floor(math.clamp(v, 0, 1e9))
					end
				end
			end
		end
		if type(saved.scholarMail) == "table" and D.Scholars then
			for _, scholar in D.Scholars.Scholars do
				for _, tier in { "", ":study", ":master" } do
					local id = scholar.id .. tier
					local letter = saved.scholarMail[id]
					if type(letter) == "table" then
						s.scholarMail[id] = {
							day = math.floor(num(letter.day, 0, 0, s.day)),
							cards = math.floor(num(letter.cards, 4, 4, #D.Cards.Cards)),
							read = letter.read == true, first = letter.first == true,
							started = letter.started == true or (letter.read == true and letter.accepted == true),
							sceneSeen = letter.sceneSeen == true,
						}
					end
				end
			end
		end
		if type(saved.reported) == "table" then
			for id, v in saved.reported do
				if type(id) == "string" and #id <= 60 and v == true then
					s.reported[id] = true
				end
			end
		end
		local restored: any = s
		if type(saved.stats) == "table" then
			s.stats.workshopResearchReceipts = WorkshopResearchProof.restore(s, saved.stats.workshopResearchReceipts)
		end
		if saved.workshopOperator ~= nil then
			restored.workshopOperator = WorkshopOperator.record(saved.workshopOperator, D)
			restored._workshopOperatorInvalid = restored.workshopOperator == nil or nil
		end
		if saved.farmOperator ~= nil then
			restored.farmOperator = FarmOperations.restore(saved.farmOperator, D.Ports, D.FarmCultivationPrograms)
			restored._farmOperatorInvalid = restored.farmOperator == nil or nil
		end
		if saved.potatoStudies ~= nil and D.PotatoCultivation then
			restored.potatoStudies = D.PotatoCultivation.restore(D, saved.potatoStudies, s.discovered, s.day)
			restored._potatoStudyInvalid = restored.potatoStudies == nil or nil
		end
		if saved.maizeStudies ~= nil and D.MaizeCultivation then
			restored.maizeStudies = D.MaizeCultivation.restore(D, saved.maizeStudies, s.discovered, s.day)
			restored._maizeStudyInvalid = restored.maizeStudies == nil or nil
		end
		if saved.appleOrchardStudies ~= nil and D.AppleOrchardStudy then
			restored.appleOrchardStudies = D.AppleOrchardStudy.restore(D, saved.appleOrchardStudies, s.discovered, s.day, s.cardOrigins)
			restored._appleOrchardStudyInvalid = restored.appleOrchardStudies == nil or nil
		end
		if D.Sites.BusanFarmStudy then
			restored.farmScholarReports = D.Sites.BusanFarmStudy.restoreReport(
				saved.farmScholarReports, s.discovered, s.cardOrigins, s.reported, s.day)
		end
		restored.inductionWorkshop = InductionWorkshop.record(saved.inductionWorkshop, s.day)
		if type(saved.stats)=="table" and type(saved.stats.knowledgeChestTaken)=="table" then
			local restore:any=s.stats
			restore.knowledgeChestTaken={}
			for key,value in saved.stats.knowledgeChestTaken do
				if D.Quests.BattleChest.collectionTier(key) then
					if value==true then restore.knowledgeChestTaken[key]=true
					elseif type(value)=="table" then
						local used={}
						for _,id in value do
							if #used>=5 then break end
							if type(id)=="string" and D.Cards.ById[id] and s.discovered[id] and not table.find(used,id) then table.insert(used,id) end
						end
						restore.knowledgeChestTaken[key]=used
					end
				end
			end
		end
		if type(saved.stats)=="table" and type(saved.stats.cardShopTradeProfit)=="table" then
			local countries={}
			for _,port in D.Ports.Ports do countries[port.country]=true end
			local restored={}
			for country,value in saved.stats.cardShopTradeProfit do
				if type(country)=="string" and countries[country] and type(value)=="table" then
					local net=num(value.net,0,-1e9,1e9)
					restored[country]={net=net,peak=math.max(net,num(value.peak,0,0,1e9))}
				end
			end
			(s.stats :: any).cardShopTradeProfit=restored
		end
		if type(saved.stats)=="table" and type(saved.stats.tavernTierBox)=="table" and s.cardbook then
			local ledger=D.CardBook.routineState(s.cardbook)
			local restored=D.Quests.BattleChest.restoreShop(D,saved.stats.tavernTierBox,ledger.tavernOrder)
			if restored then
				(s.stats :: any).tavernTierBox=restored
				ledger.sequence=math.max(ledger.sequence,restored.token)
				-- One order/token must not pay both representations of the same purchase.
				if ledger.tavern and (ledger.tavern.order==restored.order or ledger.tavern.token==restored.token) then
					ledger.tavern=nil
				end
			end
		end
		if type(saved.stats)=="table" and type(saved.stats.storyBattleRewards)=="table" then
			local restore: any=s.stats
			restore.storyBattleRewards={}
			for source,value in saved.stats.storyBattleRewards do
				local record=D.Quests.BattleChest.restore(D,s,source,value)
				if record then restore.storyBattleRewards[source]=record end
			end
		end
		if type(saved.stats)=="table" and type(saved.stats.scholarStories)=="table" then
			local controlled: any=s.stats
			controlled.scholarStories={}
			for id,r in saved.stats.scholarStories do
				local arc=type(id)=="string" and D.Quests.CardAcquisition.ScholarById[id]
				if arc and type(r)=="table" and r.proof==arc.entry and s.reported[arc.entry] then
					controlled.scholarStories[id]={proof=arc.entry,source=if r.source=="study" then "study" elseif r.source=="accepted" then "accepted" elseif r.source=="report" then "report" else "earlier-report",
						applied=r.applied==true and s.discovered[arc.final]==true and s.reported[arc.middle]==true}
				end
			end
		end
		if type(saved.scholarsMet) == "table" then
			for id, v in saved.scholarsMet do
				if v == true then
					s.scholarsMet[tostring(id)] = true
				end
			end
		end
		if type(saved.origin) == "string" and D.Specialties.OriginById[saved.origin] then
			s.origin = saved.origin
		end
		if D.MareWardrobe then s.wardrobe = D.MareWardrobe.sanitize(saved.wardrobe) end
		if type(saved.captain) == "table" then
			local nm = saved.captain.name
			if type(nm) == "string" and utf8.len(nm) and utf8.len(nm) <= 12 and not string.match(nm, "%c") then
				s.captain.name = nm
			end
			local pt = saved.captain.portrait
			if type(pt) == "string" and #pt <= 40 and string.match(pt, "^[%w_:]+$") then
				s.captain.portrait = pt
			end
		end
		-- [무기 숙련 복원] 구버전 저장에는 이 항목이 없으므로 빈 표를 그대로 사용한다.
		if type(saved.weaponPractice) == "table" then
			for id, xp in saved.weaponPractice do
				if type(id) == "string" and #id <= 40 and D.Weapons.get(id).id == id
					and type(xp) == "number" and xp == xp and xp >= 0 and xp < math.huge then
					s.weaponPractice[id] = math.floor(math.clamp(xp, 0, 10000))
				end
			end
		end
		local ally=D.Specialties.OriginCompanionByNation[s.nationId]
		-- A completed old intro alone was not proof: older failed recruit calls could still advance it.
		-- Preserve legitimate membership and past affiliation without silently re-enlisting a dismissed ally.
		s.allyJoined=ally~=nil and (saved.allyJoined==true or table.find(s.companions,ally.id)~=nil
			or (s.affinity[ally.id] or 0)>0)
		-- 예전 저장은 시작 안내를 이미 마친 것으로 본다
		if type(saved.intro) == "table" then
			s.intro = { name = saved.intro.name == true, companion = saved.intro.companion == true, portrait = saved.intro.portrait == true,
				companionDeferred=saved.intro.companionDeferred==true or nil,portraitDeferred = saved.intro.portraitDeferred == true or nil }
		else
			s.intro = { name = true, companion = true, portrait = true }
		end
		return s
	end

	-- 저장용 복사본 (임시 필드는 제외)
	function State.serialize(state)
		-- The existing DataStore call can yield before writing. Keep the
		-- captured coin balance, charged receipt, choices, order and ownership together.
		local stats = table.clone(state.stats)
		if stats.landHuntReceipts then stats.landHuntReceipts = LandHuntMaterials.restore(D, stats.landHuntReceipts, state.campaignId) end
		if stats.seaLifeCaptureReceipts ~= nil then stats.seaLifeCaptureReceipts = SeaLifeCaptureReceipts.restore(D, stats.seaLifeCaptureReceipts, state.campaignId) end
		stats.workshopResearchReceipts = WorkshopResearchProof.restore(state, stats.workshopResearchReceipts)
		if stats.buildProjects then stats.buildProjects = D.PortBuildings.Projects.sanitize(stats.buildProjects) end
		local portStages = {}
		for portId, stages in state.portStages or {} do portStages[portId] = table.clone(stages) end
		local paid = stats.tavernTierBox
		if paid then
			stats.tavernTierBox = table.clone(paid)
			stats.tavernTierBox.ids = table.clone(paid.ids)
			if paid.payment then stats.tavernTierBox.payment = table.clone(paid.payment) end
		end
		-- A disconnect before opting in settles only the legacy normal crew catch
		-- in the snapshot, not the new manual-only livelihood offer. Active nets
		-- are never saved; already recalled units are already ordinary ship supplies.
		-- Keep the actual grant and its journal record in the same captured snapshot.
		local ship = table.clone(state.ship)
		local school = state._voyageSchool
		if school and not school.manualOnly and school.stage == "offer" and school.destination == state.portId then
			ship.supplies = math.min(MAX_SUPPLIES, ship.supplies + school.amount)
		end
		local cargo, basis = state.cargo, state.basis
		if state._landHuntDeferredCargo then
			cargo, basis = table.clone(cargo), table.clone(basis)
			for goodId, qty in state._landHuntDeferredCargo do
				cargo[goodId], basis[goodId] = qty, state._landHuntDeferredBasis[goodId]
			end
		end
		local cardbook = state.cardbook and table.clone(state.cardbook)
		if cardbook then
			if cardbook.owned then cardbook.owned = table.clone(cardbook.owned) end
			if cardbook.routine then cardbook.routine = table.clone(cardbook.routine) end
		end
		return {
			nationId = state.nationId,
			coins = state.coins,
			campaignId = state.campaignId,
			royalGrant = state.royalGrant,
			municipalSale = state.municipalSale,
			marketOperator = MarketOperator.restore(state.marketOperator, D.Ports),
			workshopOperator = WorkshopOperator.record(state.workshopOperator, D),
			tavernKitchen = if state.tavernKitchen then TavernKitchen.restore(state.tavernKitchen) else nil,
			researchFirst = if D.FirstTechnologyResearch then D.FirstTechnologyResearch.read(state) else nil,
			fame = state.fame,
			day = state.day,
			startYear = state.startYear,
			portId = state.portId,
			ship = ship,
			cargo = cargo,
			basis = basis,
			discovered = state.discovered,
			farmOperator = FarmOperations.restore(state.farmOperator, D.Ports, D.FarmCultivationPrograms),
			potatoStudies = if D.PotatoCultivation then D.PotatoCultivation.restore(D, state.potatoStudies, state.discovered, state.day) else nil,
			maizeStudies = if D.MaizeCultivation then D.MaizeCultivation.restore(D, state.maizeStudies, state.discovered, state.day) else nil,
			appleOrchardStudies = if D.AppleOrchardStudy then D.AppleOrchardStudy.restore(D, state.appleOrchardStudies, state.discovered, state.day, state.cardOrigins) else nil,
			farmScholarReports = state.farmScholarReports, -- 부산 논 현지 보고와 실제 연구 출처만 보존
			cardOrigins = state.cardOrigins, -- 개인 백과 최초 발견 이력을 기존 저장 경로로 보존
			codexLevel = state.codexLevel,
			wikiQuiz = (state :: any).wikiQuiz,
			encyclopediaBookmarkId = state.encyclopediaBookmarkId, -- [서재] 한 항목만 저장해 폭증을 막는다.
			tech = state.tech,
			careers = state.careers,
			loadout = state.loadout,
			quests = state.quests,
			stats = stats,
			reported = state.reported,
			inductionWorkshop = InductionWorkshop.record(state.inductionWorkshop, state.day),
			scholarMail = state.scholarMail,
			academy = state.academy,
			portTech = state.portTech,
			landmarks = state.landmarks,
			homes = state.homes,
			recipes = state.recipes,
			animals = state.animals,
			chron = state.chron,
			history = state.history,
			stocks = state.stocks,
			cardbook = cardbook,
			portStages = portStages,
			pace = state.pace,
			world = state.world,
			diplo = state.diplo,
			peopleClaimed = state.peopleClaimed,
			room = state.room,
			order = state.order,
			orderPatrols = state.orderPatrols,
			peopleTalked = state.peopleTalked,
			scholarsMet = state.scholarsMet,
			captain = state.captain,
			wardrobe = if D.MareWardrobe then D.MareWardrobe.sanitize(state.wardrobe) else nil,
			origin = state.origin,
			intro = state.intro,
			allyJoined = state.allyJoined==true,
			bosses = state.bosses,
			tavernJobs = state.tavernJobs,
			tavernQ = state.tavernQ,
			specialty = state.specialty,
			advDone = state.advDone,
			specAuto = state.specAuto,
			subSpecialty = state.subSpecialty,
			specLevels = state.specLevels,
			companions = state.companions,
			stations = state.stations,
			affinity = state.affinity,
			talked = state.talked,
			chatted = state.chatted,
			companionDutyXp = state.companionDutyXp,
			harbor = state.harbor,
			harborSeen = state.harborSeen,
			harborBoost = state.harborBoost,
			harborPaid = state.harborPaid,
			harborTrade = state.harborTrade,
			portTradeCredit = state.portTradeCredit,
			priceBook = state.priceBook,
			bank = state.bank,
			contract = state.contract,
			title = state.title,
			license = state.license,
			insured = state.insured,
			auto = state.auto,
			morale = state.morale,
			maps = state.maps,
			bounty = state.bounty,
			escorts = state.escorts,
			fleet = state.fleet,
			rep = state.rep,
			gear = state.gear,
			weaponPractice = state.weaponPractice, -- 기존 MareEssentia_v2 저장 항목 확장
			storySeen = state.storySeen,
			story = state.story,
			collected = state.collected,
		}
	end

	return State
end

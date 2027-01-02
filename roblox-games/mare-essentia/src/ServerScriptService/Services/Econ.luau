--!nonstrict
-- Econ.luau · 서버 경제시계·학문 연구 확산
-- 살아 있는 세계 경제: Economy(순수 시뮬)를 서버에서 하루씩 돌려 항구마다 인구·발전 단계·직업·번영도를 낸다.
-- 세계는 서버에 하나다. 플레이어의 날짜(state.day)를 따라 한 번에 MAX_CATCHUP 일까지만 따라잡는다(끊김 방지).
-- [세계 공유] 플레이어 저장과 별도인 세계 스냅샷을 선택적으로 연결한다. 통신 실패 시 저장 성공을 가장하지 않는다.

local WorldFirst = require(script.Parent.WorldFirstTechnology)

return function(D, S)
	local E = D.Economy
	local Supply = E and E.FirstAdoptionSupply
	local X = { handlers = {} }
	local MAX_CATCHUP = 45
	-- [실시간 문명시계] 현실 30분당 게임 경제 1일. 기존 플레이어 날짜는 변경하지 않는다.
	-- 서버 재기동 시 같은 기준 시각·시드에서 재현하며, 원래의 일일 처리량 상한을 보존한다.
	local WORLD_EPOCH_UTC = 1794787200 -- 2026-11-16 00:00 UTC
	local WORLD_DAY_SECONDS = 1800
	local world = nil
	local worldStore, worldOwner = nil, "server"
	local worldRevision, worldDirty = 0, false
	local lastRead, lastWrite = 0, 0
	local WORLD_KEY, PULL_SECONDS, WRITE_SECONDS = "world", 120, 300
	local pendingOps = {}
	local QANAT = E and E.QANAT_STUDY
	local pendingQanat = false
	local pendingIndustrial = {}
	local firstAdoptions: any = nil
	local firstDiscoveries: any = nil
	local lastFirstRead = -math.huge
	local confirmedMine, confirmedMineAt = nil, 0

	local function reconcileMine(snapshot, now)
		confirmedMine = if type(snapshot) == "table" and snapshot.schema == E.WORLD_SCHEMA
			and type(snapshot.towns) == "table" and type(snapshot.revision) == "number" and snapshot.revision >= 1
			then E.mineHydrologyView(snapshot, "falun_mine") else nil
		confirmedMineAt = if confirmedMine then now else 0
	end

	local function knownAdoptions(raw: any)
		if not (D.Ports and E.CIVIL_TECH_BY_ID) then return nil end
		return WorldFirst.commitAdoptions(raw, raw, {}, E.CIVIL_TECH_BY_ID, D.Ports.Ports, Supply)
	end

	-- [영구 세계] Store 인스턴스는 서버 진입점에서 전달하며, 플레이어 DataStore와 절대 섞지 않는다.
	function X.bindStore(store, owner)
		if store ~= worldStore then confirmedMine, confirmedMineAt = nil, 0 end
		worldStore, worldOwner = store, owner or "server"
	end

	local function ensure(state)
		if not E then return nil end
		if not world then
			if worldStore then
				-- 첫 조회에서 최신 공통 스냅샷을 읽는다. 실패 시 임의 세계를 저장하지 않는다.
				local ok, snapshot = pcall(function() return worldStore:GetAsync(WORLD_KEY) end)
				if not ok then
					-- Roblox DataStore가 비활성화된 스튜디오에서도 기존 경제/항구 화면을 유지한다.
					-- 실패한 세계를 공통 저장소에 올리지 않도록 이 서버에서는 공유 저장만 중단한다.
					worldStore, snapshot = nil, nil
				end
				if snapshot ~= nil then
					world = E.restoreWorld(snapshot)
					if not world then return nil end
					worldRevision = snapshot.revision or 0
					firstAdoptions = knownAdoptions(snapshot)
				end
				lastRead = os.time()
				reconcileMine(snapshot, lastRead)
			end
			if not world then
				world = E.newWorld({ seed = 20260 + (state.startYear or 1650), year = state.startYear or 1650 })
			end
		end
		return world
	end

	-- This is called only after Core commits a fresh, canonical research receipt to
	-- the authenticated player's own key. It never writes player currency.
	function X.worldFirstDiscovery(state: any, studyId: string, techId: string, userId: number, campaignId: string): string
		local routes = D.FirstTechnologyResearch
		local definition = routes and routes.ByStudy[studyId]
		if not definition or definition.techId ~= techId or not (E and E.CIVIL_TECH_BY_ID[techId])
			or not (D.Ports and D.Ports.Nations[state.nationId]) or state.campaignId ~= campaignId then
			return "ineligible"
		end
		local pendingId, proof = routes.pending(state, techId)
		if pendingId ~= techId or not proof or proof.studyId ~= studyId or proof.portId ~= definition.portId then
			return "ineligible"
		end
		local w = ensure(state)
		if not w or not worldStore then return "pending" end
		local previous = firstDiscoveries and firstDiscoveries.rows[techId]
		if previous then return WorldFirst.status(previous, userId, campaignId) end
		local attempt = {
			studyId = studyId, techId = techId, portId = proof.portId, nationId = state.nationId,
			day = w.day, userId = userId, campaignId = campaignId,
		}
		local ok, saved = pcall(function()
			return worldStore:UpdateAsync(WorldFirst.DISCOVERY_KEY, function(raw)
				return WorldFirst.discover(raw, attempt, routes.ByStudy, D.Ports.Nations)
			end)
		end)
		if not ok then return "pending" end
		local ledger = WorldFirst.readDiscoveries(saved, routes.ByStudy, D.Ports.Nations)
		if not ledger then return "pending" end
		firstDiscoveries, lastFirstRead = ledger, os.time()
		return WorldFirst.status(ledger.rows[techId], userId, campaignId)
	end

	function X.worldFirstNews(state: any): {any}
		if not (D.Ports and E and E.CIVIL_TECH_BY_ID and ensure(state)) then return {} end
		local routes = D.FirstTechnologyResearch
		local now = os.time()
		if worldStore and routes and now - lastFirstRead >= PULL_SECONDS then
			lastFirstRead = now
			local ok, snap = pcall(function() return worldStore:GetAsync(WorldFirst.DISCOVERY_KEY) end)
			if ok then
				local validated = WorldFirst.readDiscoveries(snap, routes.ByStudy, D.Ports.Nations)
				if validated then firstDiscoveries = validated end
			end
		end
		return WorldFirst.publicView(firstAdoptions, firstDiscoveries, E.CIVIL_TECH_BY_ID, D.Ports.Ports)
	end

	local function supplyAt(ledger: any, portId: string, goodId: string, contractId: string): any
		if not ledger then return nil end
		for _, entry in pairs(ledger.rows) do
			local offer = entry.supply
			if offer and offer.id == contractId and offer.portId == portId and offer.goodId == goodId then return offer end
		end
		return nil
	end

	function X.firstSupplyLimit(state: any, portId: string, goodId: string, contractId: string, cost: number): number
		if not (Supply and worldStore and state._firstSupplyReady == true and state.portId == portId) then return 0 end
		local w = ensure(state)
		local offer = supplyAt(firstAdoptions, portId, goodId, contractId)
		return if w and offer then Supply.available(offer, w.towns[portId], w.day, cost) else 0
	end

	function X.firstSupplyOffers(state: any): {any}
		if not (Supply and worldStore and state._firstSupplyReady == true) then return {} end
		local w = ensure(state)
		if not w or not firstAdoptions then return {} end
		local offers = {}
		for _, entry in pairs(firstAdoptions.rows) do
			local o = entry.supply
			if o and o.portId == state.portId then
				local t = w.towns[o.portId]
				local price = t and t.price[o.goodId]
				local n = if price and price > 0 then Supply.available(o, t, w.day, math.ceil(price)) else 0
				if n > 0 then
					table.insert(offers, { id = o.id, techId = o.techId, goodId = o.goodId, quantity = n, left = o.expires - w.day })
				end
			end
		end
		table.sort(offers, function(a, b) return a.id < b.id end)
		return offers
	end

	-- Only Core calls this after durable personal cargo reservation. The current
	-- authoritative world write commits its debit, receipt, and stock together.
	function X.settleFirstSupply(state: any, order: any): (string, any?)
		local escrow = state.municipalSale
		if type(escrow) ~= "table" or escrow.stage ~= "reserved" or type(order) ~= "table" then return "denied" end
		for _, key in ipairs({ "opId", "contractId", "portId", "goodId", "amount", "paid", "cost" }) do
			if escrow[key] ~= order[key] then return "denied" end
		end
		if not (Supply and worldStore and D.Ports and D.Ports.Nations[state.nationId] and E.Nations) then return "pending" end
		local decision = "pending"
		local ok, saved = pcall(function()
			return worldStore:UpdateAsync(WORLD_KEY, function(current)
				decision = "pending"
				if type(current) ~= "table" or current.schema ~= E.WORLD_SCHEMA
					or type(current.revision) ~= "number" or type(current.day) ~= "number" or type(current.towns) ~= "table" then return nil end
				local ledger = knownAdoptions(current)
				local offer = supplyAt(ledger, order.portId, order.goodId, order.contractId)
				-- A vanished or unreadable contract isn't evidence of a failed delivery;
				-- don't refund goods already accepted by an interrupted prior write.
				if not offer then return nil end
				if offer.receipts[order.opId] then
					decision = Supply.settle(offer, nil, current.day, order, E.tradeGive)
					return if decision == "replay" then current else nil
				end
				local latest = E.restoreWorld(current)
				if not latest or not latest.nations or not latest.towns[order.portId] then return nil end
				local home = D.Specialties and D.Specialties.NationPower[state.nationId] or state.nationId
				local policy = E.Nations.tariffPolicy(latest.nations, latest, order.portId, home)
				if not policy then return nil end
				if policy.closed == true then decision = "denied"; return nil end
				local t = latest.towns[order.portId]
				decision = Supply.settle(offer, t, current.day, order, E.tradeGive)
				if decision ~= "settled" then return nil end
				local nextSnap = table.clone(current)
				nextSnap.towns = table.clone(current.towns)
				local nextTown = table.clone(current.towns[order.portId])
				nextTown.treasury, nextTown.stock = t.treasury, t.stock
				nextSnap.towns[order.portId] = nextTown
				nextSnap.firstTechnologyAdoptions = ledger
				nextSnap.revision = current.revision + 1
				nextSnap.writer = worldOwner .. ":municipal"
				return nextSnap
			end)
		end)
		if not ok then return "pending" end
		if decision == "denied" then return "denied" end
		if (decision ~= "settled" and decision ~= "replay") or type(saved) ~= "table" then return "pending" end
		local committed = knownAdoptions(saved)
		local found = supplyAt(committed, order.portId, order.goodId, order.contractId)
		local receipt = found and found.receipts[order.opId]
		if not receipt or receipt.amount ~= order.amount or receipt.paid ~= order.paid or receipt.cost ~= order.cost then
			return "pending"
		end
		firstAdoptions = committed
		if not worldDirty and saved.revision > worldRevision then
			local refreshed = E.restoreWorld(saved)
			if refreshed then world, worldRevision = refreshed, saved.revision end
		end
		return decision, receipt
	end

	-- 플레이어 날짜까지 세계를 진행한다 (일부만 따라잡고 남는 날은 다음 호출에서).
	function X.advance(state)
		local w = ensure(state)
		if not w then return 0 end
		local realDays = math.max(0, math.floor((os.time() - WORLD_EPOCH_UTC) / WORLD_DAY_SECONDS))
		local target = math.max(state.day or 0, realDays)
		local n = math.clamp(target - w.day, 0, MAX_CATCHUP)
		for _ = 1, n do E.step(w) end
		if n > 0 then worldDirty = true end
		return n
	end

	-- 송신 전 추정 상태가 아니라 같은 날짜의 실제 공용 장부 확인본만 전달한다.
	function X.mineHydrology(siteId)
		if siteId ~= "falun_mine" or not worldStore or not world or not confirmedMine
			or confirmedMine.day ~= world.day or os.time() - confirmedMineAt > WRITE_SECONDS + PULL_SECONDS then return nil end
		local id = D.AssetIds and D.AssetIds["Terrain/field_falun_mine"]
		if type(id) ~= "number" or not (id > 0) then return nil end
		return table.clone(confirmedMine)
	end

	-- 항구 주인 나라의 지도자·군사·발견·문화권 요약 (표시 전용). 실패해도 경제 화면은 그대로 나온다.
	function X.nationSummary(state: any, w: any, portId: any): any
		local ok, result = pcall(function()
			if not w.nations then return nil end
			local N = E.Nations
			local home = D.Specialties and D.Specialties.NationPower and D.Specialties.NationPower[state.nationId] or nil
			return N.summary(w.nations, w, portId, home)
		end)
		if ok then return result end
		return nil
	end

	-- [항구-국가 연결 · 2026-11-29 오너: "항구별 국가별 연결"] 화면·발전 계산용 구조화 요약.
	-- owner(현재 주인 나라, 점령 반영)·colony·unrest·war·rank·hegemon. 실패하면 nil(기존 화면 유지).
	function X.portNation(state: any, w: any, portId: any): any
		local ok, result = pcall(function()
			if not w or not w.nations then return nil end
			local N = E.Nations
			local pv = N.portView(w.nations, w, portId)
			if not pv then return nil end
			local st = w.nations.states[pv.owner]
			local v = N.view(w.nations, pv.owner)
			return {
				owner = pv.owner, colony = pv.colony == true,
				unrest = math.floor((tonumber(pv.unrest) or 0) * 100 + 0.5),
				war = st ~= nil and st.war ~= nil, foe = st and st.war and st.war.foe or nil,
				rank = v and v.rank or nil, hegemon = w.nations.hegemon == pv.owner,
			}
		end)
		if ok then return result end
		return nil
	end

	-- 플레이어의 외교 개입(군수 납품·중재·용병 해군). 반환: ok, 설명. 재화 차감은 호출한 쪽이 처리한다.
	function X.aid(state: any, kind: any, targetNation: any, amount: any): (boolean, string)
		local ok, success, text = pcall(function()
			local w = ensure(state)
			if not w or not w.nations then return false, "세계 정보가 아직 없어요" end
			local home = D.Specialties and D.Specialties.NationPower and D.Specialties.NationPower[state.nationId] or nil
			local okA, msg = E.Nations.aid(w.nations, w, home, kind, targetNation, amount)
			if okA then worldDirty = true end
			return okA, msg
		end)
		if ok then return success, text end
		return false, "지금은 개입할 수 없어요"
	end

	-- 거래 관세 정책 (배율·금수). 세계나 국가 정보가 없거나 오류면 nil → 기존 관세 그대로.
	function X.tariffPolicy(state: any, portId: any): any
		local ok, result = pcall(function()
			local w = ensure(state)
			if not w or not w.nations then return nil end
			local home = D.Specialties and D.Specialties.NationPower and D.Specialties.NationPower[state.nationId] or nil
			if not home then return nil end
			return E.Nations.tariffPolicy(w.nations, w, portId, home)
		end)
		if ok then return result end
		return nil
	end

	-- 외교 탭용 세계 정세 표 (국력 순위). 실패하면 nil.
	function X.worldSummary(state)
		local ok, result = pcall(function()
			local w = ensure(state)
			if not w or not w.nations then return nil end
			return E.Nations.worldSummary(w.nations, 8)
		end)
		if ok then return result end
		return nil
	end

	-- 항구 하나의 경제 요약 (View 와 마을 장면이 쓴다). 시뮬이 없으면 nil.

	-- Personal readiness comes from the originating, validated normal study.
	-- No ranks, assets, personal coins, or permanent civic change are taken here.
	local function qanatEvidence(state)
		if not QANAT or state.portId ~= QANAT.portId then return nil end
		if not ((state.discovered or {})[QANAT.geography] and (state.reported or {})[QANAT.geography]) then return "report" end
		local origin = (state.cardOrigins or {})[QANAT.finding]
		if not (state.discovered[QANAT.finding] and origin and origin.method == "research" and origin.portId == QANAT.portId) then return "study" end
		return "ready"
	end

	function X.handlers.FileQanatStudy(state)
		if qanatEvidence(state) ~= "ready" then return false,"반다르아바스에서 페르시아 만을 보고하고 기존 카나트 문헌 연구를 먼저 마쳐 주세요." end
		local w = ensure(state)
		local t = w and w.towns[QANAT.portId]
		if not t or not worldStore then return false,"공용 도시 기록을 불러오지 못했어요. 나중에 다시 요청해 주세요." end
		if t.qanatDossier then return false,"이 도시에는 같은 연구 기록이 이미 접수됐어요." end
		if pendingQanat then return false,"이미 공용 도시 기록에 전달 중이에요." end
		pendingQanat, worldDirty = true, true
		return true,"도시로 연구 자료를 전달 중이에요. 공유 접수와 도시의 실용화는 별도로 확인해 주세요."
	end

	local function industrialEvidence(state, node)
		for _, id in ipairs(node.reports) do
			if not (state.discovered and state.discovered[id] and state.reported and state.reported[id]) then
				return false
			end
		end
		return true
	end

	local function industrialSubmissionStatus(state, t, node)
		if not E.hasDossierProject(t, node) then return "outside" end
		if t.industrialDossiers and t.industrialDossiers[node.id] then return "filed" end
		if pendingIndustrial[t.id] and pendingIndustrial[t.id][node.id] then return "pending" end
		if not industrialEvidence(state, node) then return "reports" end
		return if worldStore then "ready" else "offline"
	end

	function X.handlers.FileIndustryStudy(state, payload)
		local techId = type(payload) == "table" and payload.techId
		local node = type(techId) == "string" and E.DOSSIER_TECH_BY_ID[techId]
		if not node then return false, "제출할 도시 기술을 확인할 수 없어요." end
		local w = ensure(state)
		local town = w and w.towns[state.portId]
		local status = town and industrialSubmissionStatus(state, town, node)
		if status == "pending" or status == "filed" then return false, "이 도시는 이미 같은 자료를 받았거나 접수 중이에요." end
		if status == "offline" then return false, "공용 도시 기록을 지금 이용할 수 없어요." end
		if status ~= "ready" then return false, "해당 시설 기술이 표시되는 항구에서 지정 지식 보고를 먼저 완료해 주세요." end
		local dev = S.Village and S.Village.portDev(state, town.id)
		if not dev or not D.Facilities or not S.Harbor
			or not D.Facilities.has("scholar", town.id, S.Harbor.level(state), dev.level) then
			return false, "지금 항구의 학자에게 제출할 수 없어요."
		end
		pendingIndustrial[town.id] = pendingIndustrial[town.id] or {}
		pendingIndustrial[town.id][techId] = true
		worldDirty = true
		return true, "도시로 검증 자료를 전달 중이에요. 실제 도입은 시설·재고·연구·국고를 갖춘 뒤 도시가 판단해요."
	end

	-- Read the actual civic adoption, not the experimental lens proof or local study flag.
	function X.veniceGlassmakingStatus(state)
		if state.portId ~= "venice" then return false, false end
		local world = ensure(state)
		local city = world and world.towns and world.towns.venice
		return city ~= nil and city.civTech ~= nil and city.civTech.glassmaking == true,
			city ~= nil and city.bld ~= nil and (city.bld.workshop or 0) >= 1
	end

	-- Culture actions only read the shared, actually adopted facility, not client hints or queued reports.
	function X.theaterArchiveOpen(state, portId)
		local node = E and E.DOSSIER_TECH_BY_ID and E.DOSSIER_TECH_BY_ID.theater_cue_book
		if not node or not node.archivedTheatreInvites or node.portId ~= portId then return false end
		local w = ensure(state)
		local town = w and w.towns[portId]
		return town ~= nil and town.civTech[node.id] == true and (town.bld[node.facility] or 0) >= 1
	end

	function X.performanceRepertoryOpen(state, portId)
		local node = E.DOSSIER_TECH_BY_ID.performance_repertory
		if state.portId ~= portId or not node or not node.performanceRepertory or not node.portIds[portId] then return false end
		local w = ensure(state)
		local town = w and w.towns[portId]
		return town ~= nil and town.civTech ~= nil and town.civTech[node.id] == true
			and town.bld ~= nil and (town.bld[node.facility] or 0) >= 1
	end

	-- Read authoritative, current local ownership/technologies. Private
	-- investment never changes the world treasury, stock or population.
	function X.cityInvestmentContext(state)
		local w = ensure(state)
		local t = w and w.towns[state.portId]
		if not (t and w.nations and E.Nations and E.Nations.portOwner) then return nil end
		local home = (D.Specialties and D.Specialties.NationPower and D.Specialties.NationPower[state.nationId]) or state.nationId
		if type(home) ~= "string" or not w.nations.states[home] then return nil end
		local tariff = E.Nations.tariffPolicy(w.nations, w, state.portId, home)
		if not tariff then return nil end
		local native = w.nations.liege[t.country] or t.country
		return { embargo = tariff.closed == true, tech = t.civTech,
			crisis = X.crisis(state, state.portId),
			nativeAuthority = E.Nations.portOwner(w.nations, w, state.portId) == native }
	end

	function X.town(state, portId)
		local w = ensure(state)
		if not w then return nil end
		local t = w.towns[portId]
		if not t then return nil end
		local v = E.visual(t)
		local jobs = E.jobs(t)
		local technology = E.technologyView(t, E.year(w), w)
		if QANAT and portId == QANAT.portId and state.portId == portId then
			local status = qanatEvidence(state)
			if t.civTech[QANAT.technology] then status = "adopted"
			elseif t.qanatDossier then status = "filed"
			elseif pendingQanat then status = "pending"
			elseif status == "ready" and not worldStore then status = "offline" end
			technology.qanatStudy = { status = status, canFile = status == "ready" }
		end
		-- 학문명은 기존 백과사전의 활성 학문 이름을 그대로 사용한다.
		if D.KnowledgeTree and D.KnowledgeTree.DisciplineById then
			for _, node in ipairs(technology.rows) do
				if node.dossierProject then
					local definition = E.DOSSIER_TECH_BY_ID[node.id]
					local reports = {}
					for _, id in ipairs(definition.reports) do
						local card = D.Cards and D.Cards.ById[id]
						local kNode = D.KnowledgeTree.ById[id]
						local disciplineId = (definition.reportDisciplines and definition.reportDisciplines[id]) or (kNode and kNode.disc)
						local discipline = disciplineId and D.KnowledgeTree.DisciplineById[disciplineId]
						table.insert(reports, { id = id, name = card and card.name or id,
							discipline = discipline and discipline.name or nil,
							reported = state.reported and state.reported[id] == true })
					end
					local good = node.output and D.Ports and D.Ports.Goods[node.output]
					node.industryStudy = { reports = reports, product = good and good.name or node.output,
						status = if state.portId == portId then industrialSubmissionStatus(state, t, definition) else "outside" }
				end
				local disc = D.KnowledgeTree.DisciplineById[node.discipline]
				node.disciplineName = disc and disc.name or node.discipline
			end
		end
		local specialties = E.specialtyView(t)
		for _, specialty in ipairs(specialties) do
			local disc = specialty.research and D.KnowledgeTree
				and D.KnowledgeTree.DisciplineById[specialty.research]
			specialty.researchName = disc and disc.name or specialty.research
		end
		local industries = E.industryView(t, w)
		for _, industry in ipairs(industries) do
			local disc = D.KnowledgeTree and D.KnowledgeTree.DisciplineById[industry.research]
			industry.researchName = disc and disc.name or industry.research
		end
		local bld, svc = {}, {}
		for _, b in ipairs(E.BUILDINGS) do
			bld[b.id] = math.floor(t.bld[b.id] + 0.5)
			if b.serves then svc[b.id] = math.floor((t.cov[b.id] or 1) * 100 + 0.5) end
		end
		-- 기존 경제 목표·실제 건축비 지출을 변경 없이 시각 건설현장에 전달.
		local targets = E.buildingTargets(t)
		local construction = { spending = math.floor((t.buildSpend or 0) * 100 + 0.5) / 100 }
		local needed = 0
		for _, id in { "house", "farm", "workshop", "market", "warehouse", "school", "hall" } do
			construction[id] = math.max(0, math.floor(((targets[id] or 0) - (t.bld[id] or 0)) * 100 + 0.5) / 100)
			needed += construction[id]
		end
		construction.active = construction.spending > 0.01 and needed > 0.01
		local bottlenecks = E.infrastructureBottlenecks(t)
		if #bottlenecks > 0 then
			local policy = X.tariffPolicy(state, portId)
			for _, row in ipairs(bottlenecks) do
				row.canSell = row.need > 0 and not (policy and policy.closed)
					and (E.tradeAbsorb(t, row.goodId) or 0) > 0
			end
		end
		return {
			pop = math.floor(t.pop), stage = t.stage, stageName = v.name, residents = v.residents, buildingScale = v.buildingScale,
			houses = v.houses, perNpc = v.perNpc, districts = v.districts, mood = v.mood, jobs = jobs, facilities = E.facilities(t),
			prosperity = math.floor(t.prosperity * 100 + 0.5), stability = math.floor(t.stability * 100 + 0.5),
			wage = math.floor(t.wage * 100 + 0.5), grainPrice = math.floor(t.price.grain * 10 + 0.5) / 10,
			tech = math.floor((t.tech.agri + t.tech.craft + t.tech.commerce + t.tech.sea + t.tech.medicine + t.tech.gov) / 6 * 100 + 0.5),
			tradeOut = math.floor(t.tradeOut), tradeIn = math.floor(t.tradeIn),
			cycle = math.floor((w.cycle.lvl[t.region] or 0) * 100 + 0.5),
			day = w.day, year = math.floor(E.year(w)), technology = technology, specialties = specialties, industries = industries,
			buildings = bld, housing = { cap = math.floor(E.housingCap(t)), ratio = math.floor(t.housingRatio * 100 + 0.5) },
			work = { jobs = math.floor(E.jobsCap(t)), unemployment = math.floor(t.unemp * 100 + 0.5) },
			service = svc, construction = construction, infrastructureBottlenecks = bottlenecks,
			nation = X.nationSummary(state, w, portId),
			nationLink = X.portNation(state, w, portId),
		}
	end

	-- 교역품 수급 표시: 시뮬 가격이 기준보다 크게 높으면 품귀, 낮으면 풍부 (표시 전용)
	-- [건축·경제 연동] 이 항구가 위기인가: 흉작 충격(식량 효과 < 0.9) 또는 치안 붕괴(안정도 < 0.3)
	function X.crisis(state: any, portId: any): any
		local w = ensure(state)
		local t = w and w.towns[portId]
		if not t then return nil end
		if t.fx and type(t.fx.food) == "number" and t.fx.food < 0.9 then return "흉년" end
		if type(t.stability) == "number" and t.stability < 0.3 then return "치안 붕괴" end
		return nil
	end

	function X.scarcity(state, portId, goodId)
		local w = ensure(state)
		local t = w and w.towns[portId]
		local pr = t and t.price[goodId]
		if not pr then return nil end
		local r = pr / D.Ports.Goods[goodId].basePrice
		if r > 1.35 then return "품귀" elseif r < 0.7 then return "풍부" end
		return nil
	end

	-- 교역 한도: 이 항구에서 지금 살 수 있는/팔 수 있는 수량과 내 한 번 주문 상한. 시뮬이 없으면 nil(제한 없음).
	function X.limits(state, portId, goodId)
		local captureGood = D.Ports and D.Ports.Goods and D.Ports.Goods[goodId]
		if captureGood and captureGood.captureOnly then return { supply = 0, absorb = E.MIN_ABSORB } end
		local w = ensure(state)
		local t = w and w.towns[portId]
		if not t or t.stock[goodId] == nil then
			local good = D.Ports and D.Ports.Goods and D.Ports.Goods[goodId]
			if good and good.shelfStockTrade then return { supply = 0, absorb = 0 } end
			-- 아직 수출되지 않은 브랜드를 아무 항구에서 무제한 매입하는 일을 방지한다.
			if D.ProductionChains and D.ProductionChains.BrandById[goodId] then
				return { supply = 0, absorb = E.MIN_ABSORB }
			end
			return nil
		end
		return { supply = E.tradeSupply(t, goodId), absorb = E.tradeAbsorb(t, goodId) }
	end
	-- Retail reuses the existing world embargo read with canonical nation identity.
	-- Keep the ordinary trade tariff path unchanged; unverified policy still denies retail.
	function X.marketOperatorPolicy(state, portId)
		local ok, policy = pcall(function()
			local w = ensure(state)
			local aliases = D.Specialties and D.Specialties.NationPower
			local id = state.nationId
			if type(id) ~= "string" or not (w and w.nations and w.nations.states and w.towns and w.towns[portId] and E.Nations) then return nil end
			local home = (aliases and aliases[id]) or id
			if not w.nations.states[home] then return nil end
			return E.Nations.tariffPolicy(w.nations, w, portId, home)
		end)
		return if ok then policy else nil
	end
	-- Local resident demand for the private retail stall. This does not add
	-- retail purchases to the town warehouse or debit the city treasury.
	function X.marketOperatorDemand(state)
		local w = ensure(state)
		local t = w and w.towns[state.portId]
		if not t or not worldStore then return nil end
		local goods = {}
		for id, demand in pairs(t.dem) do
			local stock = t.stock[id]
			if D.Ports.Goods[id] and type(demand) == "number" and demand > 0 and demand < math.huge
				and type(stock) == "number" and stock >= 0 and stock < math.huge then
				local deficit = math.max(0, E.TARGET_DAYS * demand - stock)
				local units = math.floor(math.min(6, math.min(demand, deficit) * E.TRADE_SCALE))
				goods[id] = { units = units, producing = (t.out[id] or 0) > 0 }
			end
		end
		-- Compare the chosen country, not its general diplomatic power alias. A
		-- native subject port may have an authoritative overlord without letting
		-- another country's starting-port fallback qualify as its own country.
		local homeNation = nil
		if w.nations and E.Nations and E.Nations.portOwner then
			local native = w.nations.liege[state.nationId] or state.nationId
			homeNation = t.country == state.nationId and E.Nations.portOwner(w.nations, w, t.id) == native
		end
		return { day = w.day, goods = goods, homeNation = homeNation }
	end

	-- [국제 브랜드 시세] 기존 상품 가격은 그대로 둔다. 브랜드만 실물 재고로 움직이는 시세를 최대 10% 반영한다.
	function X.marketFactor(state, portId, goodId)
		if not (D.ProductionChains and D.ProductionChains.BrandById[goodId] and D.Ports) then return 1 end
		local w = ensure(state)
		local t = w and w.towns[portId]
		local good = D.Ports.Goods[goodId]
		if not t or not good or not t.price[goodId] then return 1 end
		local starting = good.basePrice * (if t.produces[goodId] then 0.8 elseif t.demands[goodId] then 1.2 else 1)
		return math.clamp(t.price[goodId] / starting, 0.9, 1.1)
	end
	-- 세계 박람회는 서버 경제 스냅샷에서만 읽는다. 개인 Expo/거래 계산은 그대로.
	function X.worldExpo(state, portId)
		local w = ensure(state)
		return w and E.worldExpoView(w, portId) or nil
	end
	function X.orderCap(state)
		if not E then return 20 end
		return E.orderCap(state.careers and state.careers.trade and state.careers.trade.level or 1)
	end
	function X.take(state, portId, goodId, n)
		local w = ensure(state)
		local t = w and w.towns[portId]
		if t then
			E.tradeTake(t, goodId, n)
			worldDirty = true
			table.insert(pendingOps, { kind = "take", portId = portId, goodId = goodId, count = n })
		end
	end
	function X.give(state, portId, goodId, n)
		local good = D.Ports and D.Ports.Goods and D.Ports.Goods[goodId]
		if good and good.captureOnly then return nil, 0 end
		local w = ensure(state)
		local t = w and w.towns[portId]
		if t then
			local before = t.stock[goodId]
			local cases, accepted = nil, 0
			E.tradeGive(t, goodId, n)
			local after = t.stock[goodId]
			-- 실제로 늘어난 도시 재고만 입고로 표시한다. 분수 재고에서도 화물 단위는 정수다.
			if type(before) == "number" and type(after) == "number" and after > before then
				accepted = math.clamp(math.round(after - before), 0, n)
				if E.alternateHistorySupply then cases = E.alternateHistorySupply(w, portId, goodId) end
			end
			worldDirty = true
			table.insert(pendingOps, { kind = "give", portId = portId, goodId = goodId, count = n })
			return cases, accepted
		end
		return nil, 0
	end

	-- 개인 의뢰와 분리된 세계 시뮬레이션 소식; 읽어도 상태가 바뀌지 않는다.
	function X.alternateHistory(state)
		local w = ensure(state)
		return if w and E.alternateHistoryView then E.alternateHistoryView(w, state.portId) else nil
	end

	-- 해역·나라·세계 집계 (신문·거시 화면용)
	function X.macro(state, kind, id)
		local w = ensure(state)
		if not w then return nil end
		local a = E.aggregate(w, kind, id)
		return { pop = math.floor(a.pop), gdp = math.floor(a.gdp), gdpPerCap = math.floor(a.gdpPerCap * 10) / 10, priceIdx = math.floor(a.priceIdx * 100), trade = math.floor(a.tradeOut), tech = math.floor(a.techAvg * 100), stability = math.floor(a.stability * 100), towns = a.towns }
	end

	-- 게임의 세계 이벤트가 일어나면 경제 충격으로 넣는다.
	function X.shock(state, ev, regionId)
		local w = ensure(state)
		if not w then return end
		E.addShock(w, E.shockFromEvent(ev, regionId))
		worldDirty = true
		table.insert(pendingOps, { kind = "shock", event = ev, regionId = regionId })
	end

	-- 지식카드(학문) → 마을 경제 기술 분야. 한 학문이 여러 분야에 가중치로 퍼진다.
	-- 두 학문 모두 이미 있는 의학 기술에만 기여한다. 선행 지식은 다시 가르치지 않는다.
	local medicineTechnology = { medicine = 1 }
	local DISC_TECH = {
		botany = { agri = 1 }, zoology = { agri = 0.6 }, chemistry = { agri = 0.4, craft = 0.6 },
		architecture = { craft = 1 }, mineralogy = { craft = 0.8 }, physics = { craft = 0.7 }, art = { craft = 0.4, gov = 0.3 },
		commerce = { commerce = 1 }, linguistics = { commerce = 0.5, gov = 0.5 }, philosophy = { gov = 0.5, commerce = 0.2 },
		geography = { sea = 0.7 }, navigation = { sea = 1 }, astronomy = { sea = 0.5 }, meteorology = { sea = 0.6, agri = 0.3 }, shipbuilding = { sea = 0.8, craft = 0.3 },
		medicine = medicineTechnology, medicinal_botany = medicineTechnology,
		history = { gov = 0.8 }, archaeology = { gov = 0.4 }, mythology = { gov = 0.2 },
		-- [승격 학문] 활성 학문 각각이 기존 6대 문명 기술에 기여한다.
		mystery = { gov = 0.15, sea = 0.15 }, lostland = { sea = 0.4 },
		philology = { commerce = 0.25, gov = 0.35 }, ethics = { gov = 0.5 },
		religious_studies = { gov = 0.45 }, law = { gov = 1, commerce = 0.2 },
		political_science = { gov = 1 }, biology = { agri = 0.5, medicine = 0.3 },
		mathematics = { craft = 0.45, sea = 0.3 }, geometry = { craft = 0.55 },
		trigonometry = { sea = 0.8, craft = 0.25 }, geology = { craft = 0.6 },
		oceanography = { sea = 0.9 }, ecology = { agri = 0.65 },
		optics = { sea = 0.35, craft = 0.45 }, mechanics = { craft = 0.9 },
		civil_engineering = { craft = 0.85, gov = 0.2 }, metallurgy = { craft = 1 },
		pharmacology = { medicine = 0.95 }, public_health = { medicine = 1, gov = 0.2 },
		agronomy = { agri = 1 }, cartography = { sea = 1 },
		military_science = { gov = 0.65, sea = 0.2 }, historiography = { gov = 0.65 },
		anthropology = { gov = 0.4, commerce = 0.25 }, economics = { commerce = 0.9, gov = 0.25 },
		painting = { craft = 0.4, commerce = 0.1 }, sculpture = { craft = 0.55 },
		cooking = { agri = 0.3, craft = 0.5 },
		brewing = { agri = 0.25, craft = 0.55 }, textiles = { craft = 0.75, commerce = 0.2 },
		crafts = { craft = 0.9 }, sailing_craft = { sea = 0.9 },
		trade_craft = { commerce = 0.9 }, forestry = { agri = 0.5, craft = 0.3 },
		mining = { craft = 0.9 }, paleontology = { agri = 0.15, craft = 0.2 },
		gunnery = { craft = 0.5, sea = 0.4 }, naval_warfare = { sea = 0.65, gov = 0.3 },
	}
	X.DISC_TECH = DISC_TECH
	local TEACH_STEP = 0.02 -- 카드 1점당 기술 상승 (희귀도가 점수)
	local function researchGain(level: number, points: number, weight: number, share: number): number
		return TEACH_STEP * points * weight * share / (level ^ 0.3)
	end
	-- 항구에서 지식카드를 보고하면 그 마을 기술이 오르고, 같은 나라(25%)와 같은 해역(10%) 마을로 번진다.
	function X.teach(state, portId, discId, points)
		local w = ensure(state)
		local map = DISC_TECH[discId]
		local town = w and w.towns[portId]
		if not map or not town then return nil end
		for _, id in ipairs(w.order) do
			local t = w.towns[id]
			local share = if t == town then 1 elseif t.country == town.country then 0.25 elseif t.region == town.region then 0.1 else 0
			if share > 0 then
				for f, wt in pairs(map) do
					t.tech[f] += researchGain(t.tech[f], points or 1, wt, share)
				end
				-- 학자의 연구가 마지막 채택 조건을 채웠다면 그 도시에서 곧바로 실용화한다.
				E.adoptTechnologies(t, w)
			end
		end
		worldDirty = true
		table.insert(pendingOps, { kind = "teach", portId = portId, discipline = discId, points = points })
		return town
	end

	-- 렌즈 실험은 베네치아에만 한 번, 기존 광학 일반 보고의 공예 몫만 낸다.
	-- 학자 증거가 없는 타 도시·일반 거래·개인 보상에는 이 기록을 쓰지 않는다.
	local function civicStudyPlan(w: any, study: any): (string, string?)
		if not w or study.id ~= "lens_proof" or study.portId ~= "venice"
			or study.technologyId ~= "glassmaking" then return "unavailable", nil end
		local t, node = w.towns.venice, E.CIVIL_TECH_BY_ID.glassmaking
		if not t or not node or type(t.tech.craft) ~= "number" or t.tech.craft <= 0 then return "unavailable", nil end
		local nextCondition = E.technologyStatus(t, node)
		if nextCondition == "adopted" then return "adopted", nextCondition end
		if w.veniceLensProof == true then return "recorded", nextCondition end
		return "ready", nextCondition
	end

	local function applyCivicStudy(w: any, study: any): (string, string?)
		local status, nextCondition = civicStudyPlan(w, study)
		if status ~= "ready" then return status, nextCondition end
		local t, node = w.towns.venice, E.CIVIL_TECH_BY_ID.glassmaking
		t.tech.craft += researchGain(t.tech.craft, 1, DISC_TECH.optics.craft, 1)
		w.veniceLensProof = true
		-- 연구가 다 끝난 뒤에도 도시의 규모·선행·자원·시청 국고 등은 기존 채택 함수가 판정한다.
		E.adoptTechnologies(t, w, node.id)
		worldDirty = true
		table.insert(pendingOps, { kind = "civic_study", studyId = study.id })
		return "applied", E.technologyStatus(t, node)
	end

	function X.civicStudyStatus(state: any, study: any): (string, string?)
		return civicStudyPlan(ensure(state), study)
	end

	function X.adoptCivicStudy(state: any, studyId: string): (string, string?)
		local K = D.KnowledgeTree
		local study = K and K.TechnologyStudies[studyId]
		local progress = study and K.technologyStudyProgress(state, studyId)
		if not study or not progress or not progress.open or state.portId ~= study.portId then return "unavailable" end
		local dev = S.Village.portDev(state, study.portId)
		if not dev or not D.Facilities.has("scholar", study.portId, S.Harbor.level(state), dev.level) then return "unavailable" end
		return applyCivicStudy(ensure(state), study)
	end

	-- [서버 간 공유] 일정 주기로만 UpdateAsync를 써서 요청량을 제한한다.
	-- 더 새 기록이 들어온 충돌에서는 뒤처진 세계로 덮지 않고, 미반영 교역·연구 사건만 최신 세계에 재적용한다.
	function X.sync(state, force)
		if not worldStore then return false end
		local w = ensure(state)
		if not w then return false end
		local now = os.time()
		if worldDirty and (force == true or now - lastWrite >= WRITE_SECONDS) then
			local candidate = E.snapshot(w)
			local sentQanat = pendingQanat and QANAT and candidate.towns[QANAT.portId] ~= nil
			if sentQanat then candidate.towns[QANAT.portId].qanatDossier = true end
			local sentIndustrial = {}
			for portId, dossiers in pairs(pendingIndustrial) do
				local row = candidate.towns[portId]
				if row then
					sentIndustrial[portId] = table.clone(dossiers)
					row.industrialDossiers = row.industrialDossiers or {}
					for techId in pairs(dossiers) do row.industrialDossiers[techId] = true end
				end
			end
			local attempts = table.clone(w.firstTechnologyAttempts or {})
			candidate.revision = worldRevision + 1
			candidate.writer = worldOwner
			local conflict = nil
			local ok, saved = pcall(function()
				return worldStore:UpdateAsync(WORLD_KEY, function(current)
					if current ~= nil and (type(current) ~= "table" or current.schema ~= E.WORLD_SCHEMA) then
						return nil
					end
					local oldRevision = current and current.revision or 0
					if type(oldRevision) ~= "number" or oldRevision > worldRevision then
						conflict = current
						return nil
					end
					if D.Ports and E.CIVIL_TECH_BY_ID then
						candidate.firstTechnologyAdoptions = WorldFirst.commitAdoptions(
							current, candidate, attempts, E.CIVIL_TECH_BY_ID, D.Ports.Ports, Supply)
					end
					candidate.revision = oldRevision + 1
					return candidate
				end)
			end)
			if ok and type(saved) == "table" and saved.writer == worldOwner
				and saved.revision == candidate.revision then
				reconcileMine(saved, now)
				worldRevision = candidate.revision
				local filedQanat = sentQanat and saved.towns and saved.towns[QANAT.portId]
					and saved.towns[QANAT.portId].qanatDossier == true
				if filedQanat then
					E.recordQanatDossier(w)
					pendingQanat = false
				end
				for portId, dossiers in pairs(sentIndustrial) do
					local row = saved.towns and saved.towns[portId]
					local town = w.towns[portId]
					local queued = pendingIndustrial[portId]
					for techId in pairs(dossiers) do
						if row and row.industrialDossiers and row.industrialDossiers[techId] == true and town then
							E.recordIndustrialDossier(town, techId)
							if queued then queued[techId] = nil end
						end
					end
					if queued and not next(queued) then pendingIndustrial[portId] = nil end
				end
				worldDirty = pendingQanat == true or next(pendingIndustrial) ~= nil
				firstAdoptions = knownAdoptions(saved)
				if w.firstTechnologyAttempts then
					for techId, record in pairs(attempts) do
						if w.firstTechnologyAttempts[techId] == record then w.firstTechnologyAttempts[techId] = nil end
					end
					if next(w.firstTechnologyAttempts) then worldDirty = true end
				end
				pendingOps = {}
				lastWrite, lastRead = now, now
				return true
			end
			if ok and conflict then
				local latest = E.restoreWorld(conflict)
				if latest then
					-- [서버 간 경제] 다른 서버의 새 판본이 먼저 저장되어도
					-- 이 서버에서 이미 경과한 경제 일수를 버리지 않고 최신 판본에서 재계산한다.
					-- 최대 45일만 반영해 기존 CPU·저장 예산 상한을 보존한다.
					reconcileMine(conflict, now)
					local daysToRebase = math.clamp(w.day - latest.day, 0, MAX_CATCHUP)
					for _ = 1, daysToRebase do E.step(latest) end
					world, worldRevision = latest, conflict.revision
					if pendingQanat and QANAT and latest.towns[QANAT.portId] and latest.towns[QANAT.portId].qanatDossier then
						pendingQanat = false
					end
					for portId, dossiers in pairs(pendingIndustrial) do
						local town = latest.towns[portId]
						for techId in pairs(dossiers) do
							if town and town.industrialDossiers and town.industrialDossiers[techId] then
								dossiers[techId] = nil
							end
						end
						if not next(dossiers) then pendingIndustrial[portId] = nil end
					end
					firstAdoptions = knownAdoptions(conflict)
					local replay = pendingOps
					pendingOps = {}
					worldDirty = true
					for _, op in ipairs(replay) do
						if op.kind == "take" then X.take(state, op.portId, op.goodId, op.count)
						elseif op.kind == "give" then X.give(state, op.portId, op.goodId, op.count)
						elseif op.kind == "teach" then X.teach(state, op.portId, op.discipline, op.points)
						elseif op.kind == "civic_study" then
							local study = D.KnowledgeTree and D.KnowledgeTree.TechnologyStudies[op.studyId]
							if study then applyCivicStudy(world, study) end
						elseif op.kind == "shock" then X.shock(state, op.event, op.regionId) end
					end
					lastRead = now
				end
			end
			if not ok or not conflict then reconcileMine(nil, now) end
			-- 저장 요청 제한은 유지한다. 경합 때는 2분 후 다시 시도해
			-- 활동 중인 여러 서버가 5분씩 계속 기회를 놓치는 일을 줄인다.
			lastWrite = if conflict then now - WRITE_SECONDS + PULL_SECONDS else now
			return false
		end
		if not worldDirty and now - lastRead >= PULL_SECONDS then
			local ok, snapshot = pcall(function() return worldStore:GetAsync(WORLD_KEY) end)
			lastRead = now
			if not ok then reconcileMine(nil, now); return false end
			if type(snapshot) == "table" and type(snapshot.revision) == "number" then
				if snapshot.revision > worldRevision then
					local latest = E.restoreWorld(snapshot)
					if not latest then reconcileMine(nil, now); return false end
					world, worldRevision = latest, snapshot.revision
					firstAdoptions = knownAdoptions(snapshot)
				end
				reconcileMine(if snapshot.revision == worldRevision then snapshot else nil, now)
			else reconcileMine(nil, now) end
		end
		return true
	end

	function X.reset()
		world, worldRevision, worldDirty = nil, 0, false
		lastRead, lastWrite, pendingOps = 0, 0, {}
		pendingQanat = false
		pendingIndustrial = {}
		firstAdoptions, firstDiscoveries, lastFirstRead = nil, nil, -math.huge
		confirmedMine, confirmedMineAt = nil, 0
	end
	return X
end

--!nonstrict
-- 지역별 학자 입문 편지. 고유 보유 지식만 제안 기준이며, 자동 개시와 실제 연구 완료를 분리한다.
return function(D, S)
	local M = { handlers = {} }
	local NEED_CARDS = { basic = 4, study = 8, master = 12 }
	local DISABLED = { lostland = true }
	-- 기존 실존 학자와 그 항구·받는 학문·전수 카드를 그대로 사용한다.
	-- 태평양에는 이 계약을 만족하는 현지 학자가 확인되지 않아 가상의 항구/학자를 추가하지 않는다.
	local ROUTES = {
		dodoens = { disc = "botany", study = "강변 표본과 약초원 기록", quest = "q_willow_field",
			body = "강변에서 가져온 잎과 껍질을 약초원 장부와 대조해 봅시다." },
		jyesthadeva = { disc = "astronomy", study = "일식 관측과 계산",
			body = "캘리컷에서 일식 관측을 살피고 계산과 실제 하늘이 어디에서 맞는지 확인합시다." },
		qu_dajun = { disc = "geography", study = "광둥 바다의 지리 기록",
			body = "광저우로 오시면 바다와 해안의 기록을 함께 펼쳐 보겠습니다." },
		shizuki_tadao = { disc = "linguistics", study = "항해 문헌의 번역",
			body = "나가사키에서 낯선 문장을 원문과 대조해, 어떤 낱말이 지식의 뜻을 바꾸는지 살펴봅시다." },
		shin_yuhan = { disc = "linguistics", study = "사행일지의 말과 표현",
			body = "부산에서 바다를 건너며 적은 말과 풍속의 기록을 함께 살펴봅시다." },
		jose_mocino = { disc = "botany", study = "베라크루스 식물의 기록",
			body = "잎과 꽃을 따로 기록해 보십시오. 베라크루스에서 같은 식물인지 장부와 대조하겠습니다." },
		muyaka_bin_haji = { disc = "linguistics", study = "몸바사 항구의 말",
			body = "몸바사 부두에서 선원들이 쓰는 말을 들어 보십시오. 기록으로 남기면 어느 바다에서 온 표현인지 보입니다." },
	}
	local STUDIES = {
		taqi_al_din = { disc = "astronomy", card = "ast_taqi_comet_1577", person = "person_taqi_al_din",
			study = "1577년 혜성 문헌의 관측과 해석", body = "이스탄불 서재의 기록을 대조해, 관측 장부의 값과 해석을 서로 구별하세요." },
		ino_tadataka = { disc = "cartography", card = "geo_ino_coastal_chart_review", person = "person_ino_tadataka", need = 6,
			study = "에도 해안 지도 실측 검토", body = "에도 서재에 남겨 둔 실측 장부와 해안 지도를 펼쳐, 거리·방위와 지도 표기가 맞는지 대조하세요." },
		dodoens = { disc = "medicine", card = "med_willow_bark", person = "person_dodoens", study = "약방의 버드나무 기록", body = "수도원 표본 기록과 약방의 사료를 나란히 놓아 봅시다. 전통 기록과 실제 관찰은 구별하세요." },
		harvey = { disc = "medicine", card = "med_blood_circulation", person = "person_harvey", study = "혈액 순환 문헌 검증", body = "보고한 심장 자료를 원본과 비교해, 관찰한 사실을 직접 문헌으로 검증하십시오." },
	}
	local byId, allRoutes = {}, {}
	local function register(route)
		route.id = route.scholar.id .. (if route.tier == "basic" then "" else ":" .. route.tier)
		if byId[route.id] or DISABLED[route.disc] then return end
		byId[route.id] = route
		table.insert(allRoutes, route)
	end
	for _, scholar in D.Scholars.Scholars do
		local candidate, port = ROUTES[scholar.id], D.Ports.Ports[scholar.portId]
		local subject = D.Cards.ById[scholar.cardId]
		local node = subject and D.KnowledgeTree.ById[subject.id]
		local fields = S.Knowledge.scholarDisciplines(scholar)
		local disc = if candidate then candidate.disc else (node and node.disc)
		if port and subject and disc and D.KnowledgeTree.DisciplineById[disc] and table.find(fields, disc) then
			register({ tier = "basic", scholar = scholar, port = port, disc = disc, target = subject.id,
				study = if candidate then candidate.study else subject.name,
				body = if candidate then candidate.body else scholar.line })
		end
		local study = STUDIES[scholar.id]
		local card = study and D.Cards.ById[study.card]
		if port and card and card.research and table.find(fields, study.disc) and (not card.visitPort or card.visitPort == port.id) then
			local nodeOfStudy = D.KnowledgeTree.ById[card.id]
			if nodeOfStudy and D.KnowledgeTree.belongsToDiscipline(nodeOfStudy, study.disc) then
				register({ tier = "study", scholar = scholar, port = port, disc = study.disc, target = card.id,
					study = study.study, body = study.body, research = card.research,
					person = study.person, need = study.need, fromYear = card.fromYear, quest = candidate and candidate.quest, studyAction = card.visitPort ~= nil })
			end
		end
		for _, companion in D.Specialties.Companions do
			if companion.scholarId ~= scholar.id then continue end
			local final = companion.finalResearch
			local quest = final and D.Quests.ById[final.quest]
			if port and quest and (quest.after or quest.afterAny) and table.find(fields, final.disc) then
				register({ tier = "master", scholar = scholar, port = port, disc = final.disc, completionQuest = quest,
					companionId = companion.id, study = final.name, body = D.Quests.Story(quest), quest = quest.id })
			end
		end
	end

	local function records(state)
		state.scholarMail = state.scholarMail or {}
		return state.scholarMail
	end

	local function availableInYear(route, year)
		local sc = route.scholar
		return year >= math.max(sc.fromYear, route.fromYear or sc.fromYear) and year <= sc.toYear and D.PortEras.isOpen(route.port.id, year)
	end

	local function activeHere(state, route)
		return state.portId == route.port.id and not state.pendingBattle and availableInYear(route, S.State.year(state))
	end

	-- state.discovered이 일반 백과 지식의 실제 소유 원장이다. 덱 슬롯·임대·미보유·명성은 보지 않는다.
	local function disciplineOwned(state, disc)
		local count, hasReport = 0, false
		for id, owned in state.discovered do
			local card = if owned == true then D.Cards.ById[id] else nil
			local node = if card and not (card.meta and card.meta.kind == "person") then D.KnowledgeTree.ById[id] else nil
			if node and D.KnowledgeTree.belongsToDiscipline(node, disc) then
				count += 1
				if D.KnowledgeTree.understood(state, id) then hasReport = true end
			end
		end
		return count, hasReport
	end

	local function completed(state, route)
		if route.completionQuest then return state.quests.done[route.completionQuest.id] == true end
		return state.reported[route.target] == true
	end

	local function priorStudy(state, route)
		local r = route.research
		if r then
			for _, cardId in r.found or {} do if not state.discovered[cardId] then return false end end
			for _, cardId in r.reported or {} do if not state.reported[cardId] then return false end end
			if r.quest and not state.quests.done[r.quest] then return false end
		end
		if route.completionQuest then
			local q = route.completionQuest
			if not table.find(state.companions, route.companionId) then return false end
			if q.after and not state.quests.done[q.after] then return false end
			if q.afterAny then
				for _, previous in q.afterAny do if state.quests.done[previous] then return true end end
				return false
			end
		end
		return true
	end

	-- 백과와 실제 지급 모두 정본 인물↔학자↔완료·보고가 필요한 연구 자료의 동일 연결을 읽는다.
	local function personForRoute(route)
		local card = route and route.person and D.Cards.ById[route.person]
		local meta, r = card and card.meta, card and card.research
		if not (meta and meta.kind == "person" and meta.personId == route.scholar.id
			and r and table.find(r.found or {}, route.target) and table.find(r.reported or {}, route.target)
			and route.research) then return nil end
		return card
	end

	function M.personResearchPath(cardId)
		local card = D.Cards.ById[cardId]
		local person = card and card.meta and card.meta.personId
		local route = if type(person) == "string" then byId[person .. ":study"] else nil
		if not route or personForRoute(route) ~= card then return nil end
		return { id = route.id, scholarId = route.scholar.id, scholar = route.scholar.name,
			portId = route.port.id, port = route.port.name, resultId = route.target, discipline = route.disc,
			year = math.max(route.scholar.fromYear, D.Cards.ById[route.target].fromYear or route.scholar.fromYear),
			need = route.need or NEED_CARDS[route.tier] }
	end

	local function archiveFinishedStudy(state, list)
		for id, letter in list do
			local route = byId[id]
			local card = personForRoute(route)
			if letter.started == true and card and not state.discovered[card.id] and state.discovered[route.target]
				and completed(state, route) and priorStudy(state, route) then
				-- 인물 지식만 기록한다. 새 코인·명성·경험치·전투 카드 지급은 없다.
				state.discovered[card.id] = true
				state.cardOrigins = state.cardOrigins or {}
				state.cardOrigins[card.id] = { portId = route.port.id, day = state.day, method = "research", scholarId = route.scholar.id }
				state._scholarMailDirty = true
			end
		end
	end

	function M.tick(state)
		local list = records(state)
		archiveFinishedStudy(state, list)
		-- 여러 학자가 조건을 함께 충족해도 한 게임일에는 편지 한 통만 보내며, 출신국·현재 항구는 비교하지 않는다.
		for _, letter in list do
			if letter.day >= state.day then return nil end
		end
		local year = S.State.year(state)
		local tally, eligible = {}, {}
		for _, route in allRoutes do
			local sc = route.scholar
			if list[route.id] or completed(state, route) or not availableInYear(route, year) or not priorStudy(state, route) then continue end
			local count = tally[route.disc]
			if count == nil then
				count = disciplineOwned(state, route.disc)
				tally[route.disc] = count
			end
			if count >= (route.need or NEED_CARDS[route.tier]) then table.insert(eligible, { route = route, count = count }) end
		end
		table.sort(eligible, function(a, b)
			if a.count ~= b.count then return a.count > b.count end
			return a.route.id < b.route.id
		end)
		for _, row in eligible do
			local route = row.route
			-- 같은 저장에 우편과 열린 연구 기록을 같이 쓴다. 여기서 추적·수락·완료·보상은 하지 않는다.
			list[route.id] = { day = state.day, cards = row.count, first = next(list) == nil, started = true }
			state._scholarMailDirty = true
			return route.scholar.name .. "의 연구 이야기가 열렸어요. 우편에 연구 안내가 도착했습니다."
		end
		return nil
	end

	function M.firstUnread(state)
		for _, letter in records(state) do
			if letter.first == true and letter.read ~= true then return true end
		end
		return false
	end

	function M.handlers.ReadScholarMail(state, payload)
		local id = type(payload) == "table" and payload.id
		local letter = byId[id] and records(state)[id]
		if not letter then return false, "받은 학자 서신을 찾지 못했어요." end
		letter.read = true
		return true, ""
	end

	-- 아직 보지 않은 시작 장면을 기존 퀘스트 큐에 인계한다. 같은 저장으로 재접속해도 완료된 장면은 재생하지 않는다.
	function M.queueScenes(state)
		if state.pendingBattle or state.pendingScene or (state.intro and not (state.intro.name and state.intro.companion and state.intro.portrait)) then return end
		state._scholarScenesSent = state._scholarScenesSent or {}
		local chosen
		for id, letter in records(state) do
			if byId[id] and letter.started == true and not letter.sceneSeen and not state._scholarScenesSent[id]
				and (not chosen or letter.day < records(state)[chosen].day or (letter.day == records(state)[chosen].day and id < chosen)) then
				chosen = id
			end
		end
		if not chosen then return end
		local route = byId[chosen]
		state._scholarScenesSent[chosen] = true
		state._scenes = state._scenes or {}
		table.insert(state._scenes, { kind = "start", scholarMail = chosen, name = route.study, npc = route.scholar.name, portId = route.port.id,
			text = route.body, summary = route.port.name .. "의 " .. route.scholar.name .. " 연구 기록을 확인한다." })
	end

	function M.handlers.ScholarResearchSceneSeen(state, payload)
		local id = type(payload) == "table" and payload.id
		local letter = byId[id] and records(state)[id]
		if not letter or letter.started ~= true or not (state._scholarScenesSent and state._scholarScenesSent[id]) then
			return false, "시작한 연구 이야기 기록이 없어요."
		end
		letter.sceneSeen = true
		return true, ""
	end

	function M.documents(state)
		local docs = {}
		for id, letter in records(state) do
			local route = byId[id]
			if not route then continue end
			local sc = route.scholar
			local discipline = D.KnowledgeTree.DisciplineById[route.disc]
			local card = route.target and D.Cards.ById[route.target]
			local accepted = letter.started == true
			local _, hasReport = disciplineOwned(state, route.disc)
			local done = completed(state, route)
			local current = availableInYear(route, S.State.year(state))
			local here = activeHere(state, route)
			local studyAvailable = here and D.Facilities.has("scholar", route.port.id, S.Harbor.level(state))
			table.insert(docs, {
				from = sc.name, text = route.body, system = true, coins = 0,
				document = { kind = "scholar", id = id, portId = route.port.id, portName = route.port.name,
					country = route.port.country, subject = "연구 의뢰 · " .. route.study, discipline = discipline.name,
					tier = route.tier, mentorId = sc.id, cards = letter.cards, need = route.need or NEED_CARDS[route.tier], read = letter.read == true, started = accepted, completed = done,
					here = here, current = current, studyAvailable = studyAvailable, visitFame = sc.minFame,
					visitReady = here and not state.scholarsMet[sc.id] and state.fame >= sc.minFame,
					fromYear = sc.fromYear, toYear = sc.toYear, questId = route.quest, targetCardId = route.target,
					targetName = if card then card.name else route.completionQuest.name, targetFound = route.target and state.discovered[route.target] == true,
					studyAction = route.studyAction == true, questActive = route.quest and state.quests.active[route.quest] ~= nil,
					hasReport = hasReport, day = letter.day },
			})
		end
		table.sort(docs, function(a, b)
			if a.document.day ~= b.document.day then return a.document.day > b.document.day end
			return a.document.id < b.document.id
		end)
		return docs
	end
	return M
end

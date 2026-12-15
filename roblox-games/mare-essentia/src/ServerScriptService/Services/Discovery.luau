--!nonstrict
-- Discovery.luau · 원본 발견 서비스: 방문/연구/탐험 경로와 등급·시대 검증
-- 탐험과 학자 방문: 도감 카드를 발견하면 코인, 명성, 모험 경험치를 받는다.

local WorkshopResearchProof = require(script.Parent.WorkshopResearchProof)

return function(D, S)
	local busanFarm = D.Sites.BusanFarmStudy
	local handlers = {}
	-- [탐험 숙련] 각 게임 상태별로 진행 중인 한 번의 탐험만 임시로 추적한다.
	local fieldRuns = setmetatable({}, { __mode = "k" })
	local nextFieldRunId = 0 -- 서버 세션 내부 식별자. 영구 저장이나 보상 권한으로 사용하지 않는다.

	local RARITY_XP = { Common = 15, Uncommon = 25, Rare = 45, Epic = 80, Legendary = 150 }

	-- [1/3 희귀도] 기존 발견 확률·도감 보상은 바꾸지 않는다.
	-- 등급마다 획득 경로를 보여 주되, 추가 선행 조건은 카드 데이터에 명시된 연구 체인에서만 적용한다.
	local RARITY_PATH = {
		Common = "현장 관찰·채집",
		Uncommon = "표본 비교·기록 대조",
		Rare = "연구 단서·의학적 검증",
		Epic = "학술 연구·연속 의뢰",
		Legendary = "특수 탐험·지역 대장정",
	}
	-- [실제 획득 경로] 카드 희귀도와는 독립. 기존 탐험 풀/학자/퀘스트 데이터를 색인해 경로가 실제와 일치한다.
	local siteCards, scholarCards, questCards = {}, {}, {}
	for _, site in D.Sites.Sites do
		for _, id in site.pool do siteCards[id] = true end
	end
	for _, scholar in D.Scholars.Scholars do scholarCards[scholar.cardId] = true end
	for _, quest in D.Quests.Quests do
		if quest.rewardCardId then questCards[quest.rewardCardId] = true end
	end
	local function methodOf(card)
		-- [무형 지식] 방문해 얻는 첫 관찰과, 방문 장소에서 진행하는 후속 연구를 구분한다.
		if card.research then return "research" end
		if card.visitPort then return "discover" end
		if siteCards[card.id] then return "explore" end
		if scholarCards[card.id] then return "research" end
		if questCards[card.id] then return "research" end
		if card.field == "Physics" or card.field == "Chemistry" or card.field == "Medicine" or card.field == "Philosophy" or card.field == "Shipbuilding" then return "research" end
		return "discover"
	end
	local METHODS = { discover = "발견", research = "연구", explore = "탐험" }
	local function pathOf(card)
		local method = methodOf(card)
		local step = card.source
		return (METHODS[method] or "발견") .. " · " .. step
	end
	local function rarityGuide(card)
		return RARITY_PATH[card.rarity] or "현장 조사"
	end

	local function fusionForCard(state, card)
		local tree = D.KnowledgeTree
		local node = tree and tree.ById and tree.ById[card.id]
		return node and tree.fusionProgress(state, node.disc) or nil
	end

	-- [2/3 연계 연구] 기존 도감·연구·동료·퀘스트 저장만 읽는다.
	local function cardBlockReason(state, card, nonPublicArchive)
		if not card then return "존재하지 않는 카드예요" end
		local workshopBlock = WorkshopResearchProof.studyBlock(D, S, state, card.id)
		if workshopBlock then return workshopBlock end
		local busanCourse = busanFarm and card.id == busanFarm.studyId
		if busanCourse then
			local localStudy = busanFarm.studyBlock(D, S, state, card.id)
			if localStudy then return localStudy end
		end
		local year = S.State.year(state)
		if card.fromYear and year < card.fromYear and not (nonPublicArchive and card.id == "med_willow_bark") then
			return string.format("%d년 이후 연구할 수 있는 지식이에요", card.fromYear)
		end
		local fusion = fusionForCard(state, card)
		if fusion and not fusion.open then
			return "모든 선행 학문 보고 필요: " .. D.KnowledgeTree.fusionChecklist(fusion)
		end
		if card.visitPort == state.portId and (fusion or (D.Cards.RegionalResearchIds and D.Cards.RegionalResearchIds[card.id])) then
			local minimum=D.Facilities.visitMinimum("scholar",state.portId)
			local dev=if minimum and minimum>1 then S.Village.portDev(state,state.portId) else nil
			if not D.Facilities.has("scholar",state.portId,S.Harbor.level(state),dev and dev.level) then
				return "이 문헌은 실제 서재가 열린 뒤 연구할 수 있어요"
			end
		end
		local research = card.research
		if not research then return nil end
		for _, needId in research.found or {} do
			if not state.discovered[needId] then
				return (card.meta and card.meta.kind and (card.meta.kind == "language" or card.meta.kind == "religion" or card.meta.kind == "politics" or card.meta.kind == "law" or card.meta.kind == "custom") and "먼저 지식 발견: " or "먼저 표본 조사: ") .. (D.Cards.ById[needId] and D.Cards.ById[needId].name or needId)
			end
		end
		-- 문헌 해독·종교 비교·법학/정치사상 등은 앞 단계의 발견만으로 해금되지 않는다.
		-- 이미 존재하는 학자 보고 상태를 확인하므로 저장키나 별도 연구 화폐를 추가하지 않는다.
		for _, needId in research.reported or {} do
			local localWitness = busanCourse and needId == busanFarm.cardId and busanFarm.localReport(state)
			if not localWitness and not (state.reported and state.reported[needId]) then
				return "먼저 학자에게 보고: " .. (D.Cards.ById[needId] and D.Cards.ById[needId].name or needId)
			end
		end
		if research.quest and not (state.quests and state.quests.done and state.quests.done[research.quest]) then
			local quest = D.Quests.ById[research.quest]
			return "먼저 연구 일지 완료: " .. (quest and quest.name or research.quest)
		end
		if research.assistDisc then
			local help = S.Perk.researchAssist(state, research.assistDisc)
			if help <= 0 and not (research.allowReported and state.reported and state.reported[research.allowReported]) then
				return "연구 조수 동행 또는 선행 지식 보고가 필요해요"
			end
		end
		return nil
	end

	-- [3/3 시대] 시작 연도·모험 레벨·카드 선행 조건을 같은 실제 탐험 입구에서 검사한다.
	local function siteBaseBlockReason(state, site)
		if site.supervisedFarm then return "이곳의 관찰은 농장지기 안내에서 시작하세요." end
		if site.fromYear and S.State.year(state) < site.fromYear then
			return string.format("%d년부터 열리는 연구 장소예요", site.fromYear)
		end
		if state.careers.adventure.level < site.minLevel then
			return string.format("모험 Lv.%d 이상이 필요해요", site.minLevel)
		end
		local need = D.Voyage.suppliesPerDay(S.State.totalCrew(state)) * site.days
		if state.ship.supplies < need then return string.format("보급품이 부족해요 (필요 %d, 보유 %d)", need, state.ship.supplies) end
		return nil
	end

	local function siteBlockReason(state, site)
		local pending, firstBlock = 0, nil
		if site.fromYear and S.State.year(state) < site.fromYear or state.careers.adventure.level < site.minLevel then
			return siteBaseBlockReason(state, site)
		end
		for _, cardId in site.pool do
			if not state.discovered[cardId] then
				pending += 1
				local why = cardBlockReason(state, D.Cards.ById[cardId])
				if not why then
					return siteBaseBlockReason(state, site)
				end
				firstBlock = firstBlock or why
			end
		end
		return if pending == 0 then "이곳은 이미 모두 조사했어요" else firstBlock
	end


	-- 새로 지정한 문헌 카드는 실제 서재 액션만 지급한다. 출처 문자열을 완료 증빙으로 쓰지 않는다.
	local studyReceipt = {}
	local supervisedFarmReceipt = {}
	local carriedCropSampleReceipt = {}
	-- 카드 발견 처리. 새로 발견했으면 true.
	local function grantCard(state, cardId, msgs, origin, receipt: any?)
		local card = D.Cards.ById[cardId]
		if not card or state.discovered[cardId] then
			return false
		end
		local culinary = D.Cards.TavernRecipeLessons and D.Cards.TavernRecipeLessons[cardId]
		if culinary and (type(origin) ~= "table" or origin.method ~= "quest" or origin.questId ~= culinary.questId
			or state.portId ~= culinary.portId or not (state.quests and state.quests.done and state.quests.done[culinary.questId] == true)) then
			return false
		end
		local archiveReceipt = cardId == "med_willow_bark" and receipt == studyReceipt and type(origin) == "table"
			and origin.method == "research" and origin.questId == "q_willow_medicine" and state.portId == "antwerp"
		if cardId == "med_willow_bark" and card.fromYear and (S.State.year(state) :: number) < card.fromYear and not archiveReceipt then return false end
		if card.research and card.research.studyOnly and receipt ~= studyReceipt then return false end
		if busanFarm and cardId == busanFarm.cardId and receipt ~= supervisedFarmReceipt then return false end
		-- 융합 지식은 일반 방문이나 보상 경로가 아닌 실제 서재 문헌 연구를 통과해야 한다.
		local fusion = fusionForCard(state, card)
		if fusion and (type(origin) ~= "table" or origin.method ~= "research"
			or card.visitPort ~= state.portId or cardBlockReason(state, card)) then return false end
		state.discovered[cardId] = true
		-- [개인 탐험 백과] 서버가 판정한 최초 획득 경위만 저장한다.
		-- 기존 획득 수량·보상·드롭 확률은 변경하지 않는다.
		state.cardOrigins = state.cardOrigins or {}
		if not state.cardOrigins[cardId] then
			local method = type(origin) == "table" and origin.method or methodOf(card)
			state.cardOrigins[cardId] = {
				portId = state.portId,
				day = state.day,
				method = method,
				scholarId = type(origin) == "table" and origin.scholarId or nil,
				questId = type(origin) == "table" and origin.questId or nil,
				siteId = type(origin) == "table" and origin.siteId or nil,
				eventId = type(origin) == "table" and origin.eventId or nil,
				scholarStory = type(origin) == "table" and origin.scholarStory or nil,
			}
		end
		-- [최초 카드] 카드 습득은 클라이언트의 비차단 카드 출현 연출만 쓴다.
		-- 다른 항해·유적 원더 장면은 기존 전용 경로에 남겨 둔다.
		local sample = receipt == carriedCropSampleReceipt and (cardId == "am_potato" or cardId == "am_maize_plant")
		local coins = if sample then 0 else math.floor(card.reward.coins * S.Perk.coinMult(state, card.field))
		local fame = if sample then 0 else card.reward.fame
		state.coins += coins
		state.fame += fame
		table.insert(msgs, if sample then card.name .. " 견본을 도감에 기록했어요. 화물은 그대로예요."
			else string.format("도감 등록: %s [%s] (+%d코인, 명성 +%d)", card.name, card.rarity, coins, fame))
		table.insert(msgs, "발견 과정: " .. (if archiveReceipt then "안트베르펜 서재의 수도원 장부 대조" else pathOf(card)))
		S.State.gainXp(state, "adventure", RARITY_XP[card.rarity] or 15, msgs)
		-- 전문 분야 선택은 자유 선택. 카드 발견은 교역·모험·전투 성장과 무관하게 누적된다.
		S.Perk.gainSpec(state, card.field, RARITY_XP[card.rarity] or 15, msgs)
		if not sample then S.Perk.addAffinity(state, 1, msgs) end
		return true
	end

	-- [발견] 항구 도착만으로 관찰할 수 있는 신규 지형·건축물. 기존 카드 발견 경로는 건드리지 않는다.
	local visitCards = {}
	for _, card in D.Cards.Cards do
		-- [항구 방문/학술 연구 분리] 선행 보고가 필요한 문헌·비교 연구는
		-- 방문 시 자동 획득하지 않고 기존 StudyKnowledgeCard 액션으로만 등록한다.
		if card.visitPort and not (card.research and card.research.reported) then
			visitCards[card.visitPort] = visitCards[card.visitPort] or {}
			table.insert(visitCards[card.visitPort], card.id)
		end
	end
	local function grantVisitCards(state, portId, msgs)
		local gained = 0
		for _, id in visitCards[portId] or {} do
			if not D.Quests.CardAcquisition.ScholarByEntry[id] and not state.discovered[id] and not cardBlockReason(state, D.Cards.ById[id]) then
				if grantCard(state, id, msgs, { method = "visit" }) then gained += 1 end
			end
		end
		return gained
	end

	local function findSite(siteId)
		for _, site in D.Sites.Sites do
			if site.id == siteId then
				return site
			end
		end
		return nil
	end

	-- A traded good only knows about its own documented local source.
	-- Receipt or exact historic first-card origin, never mere knowledge, trade volume or a port visit.
	local marketSources = D.Sites.MarketSources or {}
	local marketByPort = {}
	for _, site in marketSources do
		local products = marketByPort[site.portId] or {}
		marketByPort[site.portId] = products
		products[site.marketSource.goodId] = site
	end
	local function marketSiteOpen(state, site, day)
		if type(day) ~= "number" or day ~= math.floor(day) or day < 0 or day > state.day then return false end
		local year = state.startYear + math.floor(day / 365)
		return D.PortEras.isOpen(site.portId, year) and (not site.fromYear or year >= site.fromYear)
	end
	local function marketSourceFound(state, site)
		for _, cardId in site.marketSource.cardIds do
			local card = D.Cards.ById[cardId]
			if card and state.discovered[cardId] == true and table.find(site.pool, cardId) then
				local receipt = state.stats and state.stats.marketSourceSurveys and state.stats.marketSourceSurveys[site.id]
				local origin = state.cardOrigins and state.cardOrigins[cardId]
				local day = if receipt and receipt.cardId == cardId then receipt.day else nil
				if origin and origin.method == "explore" and origin.portId == site.portId and origin.siteId == site.id
					and marketSiteOpen(state, site, origin.day) then day = origin.day end
				if marketSiteOpen(state, site, day) and (not card.fromYear or state.startYear + math.floor(day / 365) >= card.fromYear) then return true end
			end
		end
		return false
	end
	local function marketSourceFor(portId, goodId)
		return marketByPort[portId] and marketByPort[portId][goodId]
	end
	local function marketSourceLock(state, portId, goodId)
		local source = marketSourceFor(portId, goodId)
		if not source then return nil end
		local opening = math.max(D.PortEras.openYear(portId), source.fromYear or 0)
		if S.State.year(state) < opening then
			return { tier = "source", tierName = "산지", text = string.format("%d년 이후 산지 조사 가능 · %s", opening, source.name) }
		end
		if not marketSourceFound(state, source) then
			return { tier = "source", tierName = "산지", text = "현지 산지 발견 필요 · " .. source.name .. " (탐험)" }
		end
		return nil
	end

	-- A return receipt is the only place that announces a new local market source.
	local function marketSourceNotice(state, site)
		if marketSources[site.id] ~= site or not marketSourceFound(state, site) then return nil end
		local goodId = site.marketSource.goodId
		local good, port = D.Ports.Goods[goodId], D.Ports.Ports[site.portId]
		if not (good and port) then return nil end
		local stock = S.Econ and S.Econ.limits and S.Econ.limits(state, site.portId, goodId)
		if stock and type(stock.supply) == "number" and stock.supply > 0 then
			return string.format("산지 발견 · %s 시장 거래 목록에 ‘%s’ 추가.", port.name, good.name)
		end
		return string.format("산지 발견 · %s 시장의 ‘%s’ 공급이 열렸어요. 재고가 들어오면 거래할 수 있어요.", port.name, good.name)
	end

	-- A legacy or elsewhere-obtained card can be re-observed in the real site, without receiving it twice.
	local function marketSurvey(state, site)
		if marketSources[site.id] ~= site or site.portId ~= state.portId or marketSourceFound(state, site) then return nil end
		for _, cardId in site.marketSource.cardIds do
			if state.discovered[cardId] == true and table.find(site.pool, cardId) and not cardBlockReason(state, D.Cards.ById[cardId]) then
				return { observation = cardId, locked = if not marketSiteOpen(state, site, state.day)
					then "아직 이 산지가 열리지 않았어요" else siteBaseBlockReason(state, site) }
			end
		end
		return nil
	end

	-- [현장 진행 저장] 한 개의 활성 탐험 기록만 기존 stats에 보관한다. 보상과 명중 판정은 기존 경로를 사용한다.
	local function checkpointOf(state, site)
		local cp = state.stats.fieldCheckpoint
		if type(cp) ~= "table" or cp.version ~= 1 or cp.siteId ~= site.id or site.portId ~= state.portId
			or type(cp.stage) ~= "number" or cp.stage ~= math.floor(cp.stage)
			or cp.stage < 1 or cp.stage > math.clamp(site.days, 1, 3)
			or type(cp.cardId) ~= "string" or not table.find(site.pool, cp.cardId)
			or state.discovered[cp.cardId] or cardBlockReason(state, D.Cards.ById[cp.cardId]) then return nil end
		return cp
	end

	local function exactStorySite(state,quest,site)
		local acquisition=D.Quests.CardAcquisition
		local intro=acquisition.isDiscoveryIntro(quest)
		return quest and quest.kind=="discover_card" and (intro or acquisition.isLinkedQuest(quest))
			and not state.quests.done[quest.id] and S.Quest.visible(state,quest)
			and quest.portId==state.portId and quest.exploreSite==site.id and quest.cardId
			and table.find(site.pool,quest.cardId)~=nil
			and not cardBlockReason(state,D.Cards.ById[quest.cardId])
	end


	local function mineEntryBlock(site)
		if site.id ~= "falun_mine" then return nil end
		local status = S.Econ and S.Econ.mineHydrology and S.Econ.mineHydrology(site.id)
		if status and status.status == "closed" then
			return "팔룬 광산의 낮은 통로에 물이 차 새 입장을 잠시 멈췄어요. 수위가 내려가면 다시 열려요."
		end
		return nil
	end

	local function siteEntryBlockReason(state, site)
		local original = siteBlockReason(state, site)
		if original or site.id ~= "falun_mine" then return original end
		-- A prior accepted checkpoint is a genuine continuation, including after rejoin.
		local run = fieldRuns[state]
		if (run and run.siteId == site.id and not run.committed) or checkpointOf(state, site) then return nil end
		return mineEntryBlock(site)
	end

	local function exactClueSite(state,quest,site)
		local clue=quest and quest.discoveryClue
		return clue and quest.portId==state.portId and clue.siteId==site.id
			and (not quest.storyEventAfter or state.story[quest.storyEventAfter])
			and not state.quests.active[quest.id] and not state.quests.done[quest.id] and not state.discovered[clue.cardId]
			and table.find(site.pool,clue.cardId)~=nil and not cardBlockReason(state,D.Cards.ById[clue.cardId])
	end

	-- This chapter compares two grounded written accounts; a folklore card
	-- does not turn its explicitly authored observation into a boss fight.
	local DOCK_INQUIRY, DOCK_RECORDS = "amsterdam_dock_accounts", {"sailors_song","witness_log"}
	local function dockInquiry(quest,site)
		return quest and quest.id=="ch6_1" and site.id=="amsterdam_fog"
			and site.portId=="amsterdam" and quest.cardId=="myth_dutchman"
	end
	local function inquiryStory(state,site)
		local quest=D.Quests.ById.ch6_1
		if not dockInquiry(quest,site) or not exactStorySite(state,quest,site) then return nil end
		return {questId=quest.id,cardId=quest.cardId,locked=siteBaseBlockReason(state,site),
			recordReady=S.Quest.progress(state,quest)>=quest.amount}
	end

	local function bossRoomStory(state,site)
		local quest=D.Quests.ById.q_lost_chart_house
		if not quest or quest.exploreSite~=site.id or not quest.fieldBossRoom or not exactStorySite(state,quest,site) then return nil end
		return {questId=quest.id, roomId=quest.fieldBossRoom, cardId=quest.cardId, locked=siteBaseBlockReason(state,site),
			recordReady=S.Quest.progress(state,quest)>=quest.amount}
	end

	-- Optional land prelude: one authored war, same quest record, no win or payout.
	local function warRescueStory(state,site)
		local q=D.Quests.ById.ch5_3
		local spec=q and q.fieldWarRescue
		if not spec or spec.routeId~="bergen_cliff_rescue" or site.id~=spec.siteId
			or site.portId~=q.portId or state.portId~=q.portId or state.war or state.pendingBattle
			or not S.Quest.readyForAction(state,q,"war") or S.Quest.progress(state,q)>=q.amount then return nil end
		local record=state.quests.active[q.id]
		return {questId=q.id, routeId=spec.routeId, locked=siteBaseBlockReason(state,site),
			recordReady=record~=nil and record.warRescued==spec.routeId}
	end

	-- [탐험 시작] 기존 서버 검증 조건과 동일한 탐험지만 숙련 기록을 시작한다.
	-- Supervised in-port observation is a server action with its own receipt.
	-- It does not inspect client position claims or advance the first-voyage day.
	function handlers.FarmInspectCrop(state, p)
		if type(p) ~= "table" then return false, "작물 화물을 확인해 주세요." end
		local cultivation = if p.goodId == "potato" then D.PotatoCultivation
			elseif p.goodId == "maize" then D.MaizeCultivation else nil
		if not cultivation then return false, "이 화물은 재배용 견본으로 확인할 수 없어요." end
		for key in p do if key ~= "goodId" then return false, "잘못된 견본 조사 요청이에요." end end
		local v = cultivation.view(D, S, state)
		if not v then return false, "현재 항구 서재에서 견본을 확인할 수 없어요." end
		if v.phase ~= "card" then return true, v.title .. " 지식은 이미 도감에 있어요." end
		if v.seed < 1 then return false, "실제로 가져온 " .. v.title .. " 화물 1개 이상이 필요해요." end
		local messages = {}
		if not grantCard(state, cultivation.baseCardId, messages, { method = "learn", scholarId = "port_report" }, carriedCropSampleReceipt) then
			return false, "백과사전에 견본을 기록하지 못했어요."
		end
		return true, table.concat(messages, "\n")
	end

	function handlers.FarmInspectPotato(state, p)
		if type(p) ~= "table" or p.goodId ~= "potato" then return false, "감자 화물을 확인해 주세요." end
		return handlers.FarmInspectCrop(state, p)
	end

	function handlers.FarmObserveBusanRice(state, p)
		if not busanFarm or type(p) ~= "table" or p.siteId ~= busanFarm.siteId then
			return false, "부산 논두렁의 관찰 장소를 확인해 주세요."
		end
		local site = findSite(busanFarm.siteId)
		if not site or not site.supervisedFarm or site.portId ~= state.portId or not table.find(site.pool, busanFarm.cardId) then
			return false, "현재 부산 항구에서 지정된 논만 관찰할 수 있어요."
		end
		local stopped = busanFarm.hostBlock(D, S, state)
		if stopped then return false, stopped end
		if busanFarm.observed(state) then return true, "부산 논의 관찰은 이미 저널에 남았어요." end
		local notes = { "농장지기: 볍씨의 모양만 보지 말고, 논에 물이 들어오는 길도 함께 보세요." }
		if not grantCard(state, busanFarm.cardId, notes,
			{ method = "explore", siteId = site.id }, supervisedFarmReceipt) then
			return false, "부산 논의 관찰 기록을 확인하지 못했어요."
		end
		return true, table.concat(notes, "\n")
	end

	function handlers.FieldPracticeBegin(state, p)
		local site = type(p.siteId) == "string" and findSite(p.siteId)
		if not site or site.portId ~= state.portId then return false, "잘못된 탐험지예요" end
		if site.supervisedFarm then return false, "농장지기 안내의 현지 관찰을 이용하세요." end
		if p.marketSurvey ~= nil then
			local survey = marketSurvey(state, site)
			if p.marketSurvey ~= true or not survey or survey.locked or p.warRescueQuestId ~= nil
				or p.cardAcquisitionId ~= nil or p.storyQuestId ~= nil or p.storyClueId ~= nil or p.courtSurveyId ~= nil then
				return false, "이미 알려진 표본의 현지 산지만 다시 조사할 수 있어요"
			end
			local prior = fieldRuns[state]
			if prior and not prior.committed and prior.siteId == site.id and prior.marketSurvey and prior.cardId == survey.observation then
				return true, "", prior.id, table.clone(prior.encounter)
			end
			nextFieldRunId += 1
			local enemyCount, bossCount = D.ActionCombat.fieldEnemyCounts(site.minLevel)
			local encounter = { enemyCount = enemyCount, bossCount = bossCount,
				bossMaxHp = D.ActionCombat.fieldEnemyMaxHp("boss"), marketObservation = survey.observation }
			fieldRuns[state] = { id = nextFieldRunId, siteId = site.id, stage = 0, started = os.clock(),
				cardId = survey.observation, marketSurvey = true, encounter = encounter }
			return true, "", nextFieldRunId, table.clone(encounter)
		end
		if p.warRescueQuestId~=nil then
			local route=warRescueStory(state,site)
			if not route or route.questId~=p.warRescueQuestId or route.locked or route.recordReady
				or p.cardAcquisitionId~=nil or p.storyQuestId~=nil or p.storyClueId~=nil or p.courtSurveyId~=nil then
				return false,"현재 저널의 지정 절벽 구조만 시작할 수 있어요"
			end
			local prior=fieldRuns[state]
			if prior and not prior.committed and prior.siteId==site.id and prior.warRescueQuestId==route.questId and prior.stage==0 then
				return true,"",prior.id,table.clone(prior.encounter)
			end
			nextFieldRunId+=1
			local now=os.clock()
			local encounter={enemyCount=6,bossCount=0,bossMaxHp=D.ActionCombat.fieldEnemyMaxHp("boss"),warRescue=route.routeId}
			fieldRuns[state]={id=nextFieldRunId,siteId=site.id,started=now,lastRescueAt=now,stage=0,warRescueQuestId=route.questId,encounter=encounter}
			return true,"",nextFieldRunId,table.clone(encounter)
		end
		local acquisition=p.cardAcquisitionId
		local survey=p.courtSurveyId
		if survey~=nil and (acquisition~=nil or p.storyQuestId~=nil or p.storyClueId~=nil
			or not S.Quest.courtGround(state,survey,site.id,true)) then
			return false,"현재 열린 왕궁 이야기의 현장만 입장할 수 있어요"
		end
		local route=acquisition and S.Quest.cardGroundRoute(state,acquisition,site.id)
		if acquisition~=nil and not route then return false,"카드 항로의 현재 지상 단계가 아니에요" end
		local observation=route and (route.observation or site.pool[1])
		if route and not table.find(site.pool,observation) then return false,"이 현장에 이야기 기록이 없어요" end
		local storyId,clueId=p.storyQuestId,p.storyClueId
		local candidate=type(storyId)=="string" and D.Quests.ById[storyId]
		local elmina=D.Quests.ElminaGoldEpisode
		if candidate and elmina and candidate.id==elmina.ids[2] and state.discovered[elmina.cardId] then
			return false,"이미 갖고 있는 금 표본은 이곳의 산지 재조사로 확인해 주세요."
		end
		local companionArchive=candidate and candidate.cardId and state.discovered[candidate.cardId]==true
			and exactStorySite(state,candidate,site)
		local blocked = if survey or acquisition or companionArchive then siteBaseBlockReason(state, site) else siteBlockReason(state, site)
		if blocked then return false, blocked end
		local story,clue
		if storyId~=nil then
			story=type(storyId)=="string" and D.Quests.ById[storyId]
			if acquisition or not exactStorySite(state,story,site) then return false,"이야기 현장의 지정 단서를 아직 조사할 수 없어요" end
			if story.fieldBossRoom and S.Quest.progress(state,story)>=story.amount then
				return false,"이미 기록한 서재예요. 저널에서 조사 결과를 확인하세요."
			end
			if dockInquiry(story,site) and S.Quest.progress(state,story)>=story.amount then
				return false,"이미 확인한 증거예요. 저널에서 조사 결과를 확인하세요."
			end
		end
		if clueId~=nil then
			clue=type(clueId)=="string" and D.Quests.ById[clueId]
			if acquisition or story or not exactClueSite(state,clue,site) then return false,"현재 현장의 이야기 단서가 아니에요" end
		end
		local target=if survey then D.Quests.ById[survey].courtLetter.observation elseif story then story.cardId elseif clue then clue.discoveryClue.cardId else nil
		if survey and not table.find(site.pool,target) then return false,"이 현장에 왕궁이 확인할 기록이 없어요" end
		local cp=if survey or acquisition or companionArchive then nil else checkpointOf(state,site)
		local bossRoom=story and story.fieldBossRoom
		-- A generic exploration checkpoint on this site cannot skip the story room (or vice versa).
		if cp and ((target and cp.cardId~=target) or cp.bossRoom~=bossRoom) then cp=nil end
		local stageAtEntry = if cp then cp.stage else 0
		local active = fieldRuns[state]
		-- The same validated entry or a retry of its response must not replace the active run.
		-- Keep normal return (committed), different destinations and distinct quest routes separate.
		if active and not active.committed and active.siteId == site.id and active.stage == stageAtEntry
			and not active.warRescueQuestId and not active.marketSurvey and active.cardAcquisitionId == acquisition and active.courtSurveyId == survey
			and active.storyQuestId == (story and story.id) and active.storyClueId == (clue and clue.id)
			and active.companionArchive == (companionArchive == true) then
			return true, "", active.id, table.clone(active.encounter)
		end
		-- The verified replay above and a saved checkpoint retain their access.
		local mineBlock = if cp then nil else mineEntryBlock(site)
		if mineBlock then return false, mineBlock end
		nextFieldRunId += 1
		-- [서버 편성] 클라이언트가 보낸 위험도·적 수·최대 체력은 읽지 않는다.
		local enemyCount, bossCount = D.ActionCombat.fieldEnemyCounts(site.minLevel)
		local inquiry = if dockInquiry(story,site) then DOCK_INQUIRY else nil
		if inquiry then enemyCount,bossCount=0,0 end
		local encounter={enemyCount=enemyCount,bossCount=bossCount,bossMaxHp=D.ActionCombat.fieldEnemyMaxHp("boss"),
			storyGuard=story and story.fieldGuard,bossRoom=bossRoom,inquiry=inquiry}
		fieldRuns[state] = { id = nextFieldRunId, siteId = site.id, started = os.clock(), stage = stageAtEntry, cardId=if acquisition then observation elseif target then target elseif cp then cp.cardId else nil,
			cardAcquisitionId=acquisition,courtSurveyId=survey,storyQuestId=story and story.id,storyClueId=clue and clue.id,encounter=encounter,companionArchive=companionArchive==true, bossRoomEntered=bossRoom~=nil and stageAtEntry>0,
			inquiryRead=if inquiry and stageAtEntry>0 then #DOCK_RECORDS else 0 }
		-- 편성만 확정한다. 현장 위치·공격 판정은 아직 서버에 이관하지 않았다.
		return true, "", nextFieldRunId, table.clone(encounter)
	end

	-- [구역 통과] 클라이언트 필드의 진행 기록이므로 서버는 실제 이동/전투를 직접 입증하지 못한다.
	-- 순서·탐험 자격·카드 후보를 확인하고 동일 단계 재전송은 기록만 확인한다. 보상은 여기서 지급하지 않는다.
	function handlers.FieldCheckpoint(state, p)
		local run = fieldRuns[state]
		local site = type(p.siteId) == "string" and findSite(p.siteId)
		if not run or run.id ~= p.runId or run.committed or not site or run.siteId ~= site.id or site.portId ~= state.portId then
			return false, "탐험 기록을 확인할 수 없어요"
		end
		local stage, cardId = p.stage, p.observedCardId
		if run.warRescueQuestId then
			if run.encounter.warRescue~=p.warRescue or cardId~=nil or p.bossRoom~=nil or p.inquiryRecord~=nil
				or type(stage)~="number" or stage~=math.floor(stage :: number) or stage<1 or stage>4 then
				return false,"지정된 절벽 구조의 현장 단계만 기록할 수 있어요"
			end
			if stage==4 and run.rescueSettled then return true,"" end -- acknowledged replay, no extra save
			local route=warRescueStory(state,site)
			if not route or route.locked or route.recordReady or route.questId~=run.warRescueQuestId then
				return false,"현재 저널의 절벽 구조 조건을 확인해 주세요"
			end
			if stage==4 then
				if run.stage~=3 then return false,"지정 선원이 피난처에 도착한 뒤 귀환해 주세요" end
				local record=S.Quest.beginAction(state,D.Quests.ById[route.questId],"war")
				if not record then return false,"현재 저널의 장을 확인해 주세요" end
				record.warRescued=route.routeId
				run.rescueSettled=true
				-- Existing FieldCheckpoint dirty acknowledgement; no auto-report, expedition payout, or world tick.
				return true,"선원을 피난처로 데려간 기록을 저널에 남겼어요. 함대전 승리는 아직 별개예요.",true
			end
			if stage==run.stage then return true,"" end
			local now=os.clock()
			if stage~=run.stage+1 or now-run.lastRescueAt<(if stage==1 then 1 else 2) then
				return false,"앞 구조 지점을 먼저 통과하세요"
			end
			run.stage,run.lastRescueAt=stage,now
			return true,"" -- Client-owned physical scene is not proof of damage or a fleet victory.
		end
		if p.warRescue~=nil then return false,"절벽 구조가 시작되지 않았어요" end
		if run.marketSurvey then
			local survey = marketSurvey(state, site)
			if not survey or survey.locked or cardId ~= survey.observation or cardId ~= run.cardId
				or p.bossRoom ~= nil or p.inquiryRecord ~= nil or type(stage) ~= "number" or stage ~= math.floor(stage :: number)
				or stage < 1 or stage > math.clamp(site.days, 1, 3) then
				return false, "현재 산지의 표본 기록이 아니에요"
			end
			if stage == run.stage then return true, "" end
			if stage ~= run.stage + 1 or os.clock() - run.started < stage * 3 then
				return false, "앞 조사 지점을 먼저 확인해 주세요"
			end
			run.stage = stage
			return true, ""
		end
		local bossRoom=run.encounter.bossRoom
		if p.inquiryRecord~=nil then
			local q=run.storyQuestId and D.Quests.ById[run.storyQuestId]
			local index=if type(p.inquiryRecord)=="string" then table.find(DOCK_RECORDS,p.inquiryRecord) else nil
			if not index or run.encounter.inquiry~=DOCK_INQUIRY or p.bossRoom~=nil or run.stage~=0
				or stage~=1 or cardId~=run.cardId or not dockInquiry(q,site)
				or not exactStorySite(state,q,site) or siteBaseBlockReason(state,site) then
				return false,"현재 부두의 조사 기록이 아니에요"
			end
			if index<=run.inquiryRead then return true,"" end
			if index~=run.inquiryRead+1 then return false,"선원들의 노래 수첩을 먼저 확인하세요" end
			run.inquiryRead=index
			return true,"" -- 두 원천을 확인해도 아직 발견·보상을 확정하지 않아요.
		end
		if run.encounter.inquiry==DOCK_INQUIRY and run.stage==0 and stage==1 and run.inquiryRead<#DOCK_RECORDS then
			return false,"노래 수첩과 목격 기록을 모두 확인하세요"
		end
		if p.bossRoom~=nil then
			-- Door acknowledgement binds the current story run and site; it is not hit/kill proof.
			local quest=run.storyQuestId and D.Quests.ById[run.storyQuestId]
			if not bossRoom or p.bossRoom~=bossRoom or stage~=1 or run.stage~=0
				or cardId~=run.cardId or not exactStorySite(state,quest,site)
				or siteBaseBlockReason(state,site) then return false,"현재 이야기의 보스방 입구가 아니에요" end
			run.bossRoomEntered=true
			return true,""
		end
		if bossRoom and run.stage==0 and stage==1 and not run.bossRoomEntered then
			return false,"별도 보스방 입구를 먼저 통과하세요"
		end
		if run.courtSurveyId then
			if not S.Quest.courtGround(state, run.courtSurveyId, site.id, true) or siteBaseBlockReason(state, site)
				or cardId ~= run.cardId or type(stage) ~= "number" or stage ~= math.floor(stage :: number)
				or stage < 1 or stage > math.clamp(site.days, 1, 3) then return false, "왕궁 현장 기록이 올바르지 않아요" end
			if stage == run.stage then return true, "" end
			if stage ~= run.stage + 1 or os.clock() - run.started < stage * 3 then return false, "앞 구역을 먼저 완료하세요" end
			local ready, started = S.Quest.startCourtGround(state, run.courtSurveyId, site.id)
			if not ready then return false, "왕궁 의뢰의 현재 현장과 자격을 확인해 주세요." end
			run.stage = stage
			return true, "", started
		end
		if run.cardAcquisitionId or run.companionArchive then
			local valid=if run.companionArchive then exactStorySite(state,D.Quests.ById[run.storyQuestId],site)
				else S.Quest.cardGroundRoute(state, run.cardAcquisitionId, site.id)
			if not valid or siteBaseBlockReason(state, site)
				or cardId ~= run.cardId or type(stage) ~= "number" or stage < 1 or stage > math.clamp(site.days, 1, 3)
				or stage ~= math.floor(stage :: number) then return false, "카드 항로의 현장 기록이 달라요" end
			if stage == run.stage then return true, "" end
			if stage ~= run.stage + 1 or os.clock() - run.started < stage * 3 then
				return false, "앞 구역을 먼저 완료하세요"
			end
			run.stage = stage
			return true, ""
		end
		if siteBlockReason(state, site) then return false, "탐험 기록을 확인할 수 없어요" end
		if type(stage) ~= "number" or stage ~= math.floor(stage :: number) or stage < 1
			or stage > math.clamp(site.days, 1, 3)
			or type(cardId) ~= "string" or not table.find(site.pool, cardId)
			or state.discovered[cardId] or cardBlockReason(state, D.Cards.ById[cardId]) then
			return false, "유효하지 않은 탐험 단계예요"
		end
		if run.cardId and run.cardId ~= cardId then return false, "탐험 카드가 바뀌었어요" end
		if stage == run.stage then
			local cp = checkpointOf(state, site)
			return cp ~= nil and cp.stage == stage and cp.cardId == cardId, ""
		end
		if stage ~= run.stage + 1 then return false, "앞 구역을 먼저 완료하세요" end
		run.stage, run.cardId = stage, cardId
		state.stats.fieldCheckpoint = { version = 1, siteId = site.id, stage = stage, cardId = cardId, bossRoom = bossRoom }
		return true, ""
	end

	-- [귀환 숙련] 탐험 타격은 클라이언트 전용이므로 서버에서 명중을 직접 입증할 수 없다.
	-- 유효 무기·정수·탐험 경과시간·중복 정산 상한을 강제하고 기존 피해/보상 판정엔 연결하지 않는다.
	function handlers.FieldPracticeCommit(state, p)
		local run = fieldRuns[state]
		local site = type(p.siteId) == "string" and findSite(p.siteId)
		-- 이전 장면의 지연 응답이나 다른 항구에서의 정산이 현재 탐험을 변경하지 못하게 한다.
		if not run or run.id ~= p.runId or run.committed or not site or site.id ~= run.siteId
			or site.portId ~= state.portId or type(p.hits) ~= "table" then return false, "숙련 정산 요청이 올바르지 않아요" end
		if run.courtSurveyId or run.cardAcquisitionId or run.companionArchive or run.warRescueQuestId or run.marketSurvey or run.encounter.inquiry==DOCK_INQUIRY then
			run.committed = true
			return true, "" -- 반복 조사나 비전투 기록을 무기 경험치로 바꾸지 않는다.
		end
		local limit = math.min(120, math.floor(math.max(0, os.clock() - run.started) / 0.2) + 1)
		local total, count = 0, 0
		for id, earned in p.hits do
			count += 1
			if count > #D.Weapons.List + #D.Weapons.Regional
				or type(id) ~= "string" or #id > 40 or D.Weapons.get(id).id ~= id
				or type(earned) ~= "number" or earned ~= earned or earned < 1
				or earned > limit or earned ~= math.floor(earned) then
				return false, "무기 숙련 경험치가 유효하지 않아요"
			end
			total += earned
			if total > limit then return false, "탐험 숙련 상한을 초과했어요" end
		end
		-- [기록] 전투는 클라이언트 시각 전용이다. 서버는 탐험 경과시간·수치 상한만 검증한다.
		-- 보상/레벨/경쟁 순위에 연결하지 않으며, 전투 타격의 서버 입증을 주장하지 않는다.
		local record = p.record
		local elapsed = math.max(0, os.clock() - run.started)
		local recordLimit = math.min(500, math.floor(elapsed / 0.15) + 1)
		if record ~= nil and (type(record) ~= "number" or record ~= record or record < 0
			or record ~= math.floor(record) or record > recordLimit) then
			-- 기록 검증 실패가 기존 무기 숙련 정산까지 막지 않도록 기록만 무시한다.
			record = nil
		end
		run.committed = true -- 현재 탐험에서 한 번만 정산. 최종 귀환까지 식별자는 유지한다.
		for id, earned in p.hits do
			state.weaponPractice[id] = math.min(10000, (state.weaponPractice[id] or 0) + earned)
		end
		if record and record > (state.stats.fieldStreakBest or 0) then
			state.stats.fieldStreakBest = record
		end
		return true, ""
	end

	-- These story discoveries are earned through a verified final field checkpoint,
	-- not from an unrelated roll. The normal site odds remain unchanged otherwise.
	local STORY_EVIDENCE = {
		kilwa_ruins = { relic_swahili_door = true },
		banda_nutmeg = { bot_nutmeg_tree = true },
		stjohns_banks = { geo_newfoundland_banks = true },
		ternate_volcano = { geo_spice_islands = true },
		auckland_star_wayfinding = { nav_star_compass = true },
		venice_arsenal = { relic_arsenal = true },
	}
	local function storyDiscoveryQuest(state,site,checkpoint,run)
		if not checkpoint then return nil end
		if run and run.storyClueId then
			local q=D.Quests.ById[run.storyClueId]
			return if exactClueSite(state,q,site) and checkpoint.cardId==q.discoveryClue.cardId then q.id else nil
		end
		if run and run.storyQuestId then
			local q=D.Quests.ById[run.storyQuestId]
			return if exactStorySite(state,q,site) and checkpoint.cardId==q.cardId then q.id else nil
		end
		local expected=STORY_EVIDENCE[site.id]
		local selected
		for id in state.quests.active do
			local quest=D.Quests.ById[id]
			if quest and quest.cardId==checkpoint.cardId and (not run or not run.storyQuestId or run.storyQuestId==id) then
				local formerlyExact=expected and expected[checkpoint.cardId] and quest.kind=="discover_card"
					and not state.quests.done[id] and quest.portId==state.portId and quest.exploreSite==site.id
				if not quest.fieldBossRoom and (formerlyExact or exactStorySite(state,quest,site)) and (not selected or id<selected) then selected=id end
			end
		end
		return selected
	end

	function handlers.Explore(state: any, p, ctx)
		local site = type(p.siteId) == "string" and findSite(p.siteId)
		if site and site.supervisedFarm then return false, "농장지기 안내의 현지 관찰을 이용하세요." end
		if not site then
			return false, "잘못된 요청"
		end
		if site.portId ~= state.portId then
			return false, "이 항구의 탐험 지점이 아니에요"
		end
		local routeRun = fieldRuns[state]
		if (routeRun and routeRun.warRescueQuestId) or p.warRescue~=nil then
			return false,"절벽 구조는 저널 현장 기록으로만 남겨요"
		end
		if routeRun and routeRun.marketSurvey then
			local survey = marketSurvey(state, site)
			if not survey or survey.locked or p.fieldCheckpoint ~= true or routeRun.id ~= p.runId
				or routeRun.siteId ~= site.id or routeRun.cardId ~= survey.observation
				or p.observedCardId ~= routeRun.cardId or routeRun.stage ~= math.clamp(site.days, 1, 3) then
				return false, "해당 산지의 마지막 조사 지점까지 확인한 뒤 귀환하세요"
			end
			fieldRuns[state] = nil
			state.ship.supplies -= D.Voyage.suppliesPerDay(S.State.totalCrew(state)) * site.days
			S.State.advanceDays(state, site.days)
			state.stats.marketSourceSurveys = table.clone(state.stats.marketSourceSurveys or {})
			state.stats.marketSourceSurveys[site.id] = { cardId = routeRun.cardId, day = state.day }
			return true, marketSourceNotice(state, site) or (site.name .. " · 현지 산지 확인.")
		end
		if routeRun and routeRun.courtSurveyId then
			local blocked = siteBaseBlockReason(state, site)
			if blocked then return false, blocked end
			if p.fieldCheckpoint ~= true or routeRun.id ~= p.runId or routeRun.siteId ~= site.id
				or routeRun.stage ~= math.clamp(site.days, 1, 3)
				or not S.Quest.recordCourtGround(state, routeRun.courtSurveyId, site.id) then
				return false, "측량 의뢰의 마지막 구역까지 마치고 귀환하세요"
			end
			fieldRuns[state] = nil
			state.ship.supplies -= D.Voyage.suppliesPerDay(S.State.totalCrew(state)) * site.days
			S.State.advanceDays(state, site.days)
			return true, "현장 귀환 확인. 코펜하겐 왕궁에 기록을 보고해 주세요."
		end
		if routeRun and routeRun.companionArchive then
			local blocked=siteBaseBlockReason(state,site)
			if blocked then return false,blocked end
			if p.fieldCheckpoint~=true or routeRun.id~=p.runId or routeRun.siteId~=site.id
				or routeRun.stage~=math.clamp(site.days,1,3) then
				return false,"마지막 현장을 정확히 확인한 뒤 귀환해 주세요"
			end
			local quest=D.Quests.ById[routeRun.storyQuestId]
			if not exactStorySite(state,quest,site) or quest.cardId~=routeRun.cardId or not state.discovered[routeRun.cardId] then
				return false,"현재 이야기의 실물 기록과 다른 조사예요"
			end
			local record=S.Quest.beginAction(state,quest,"field")
			if not record then return false,"현재 열린 이야기의 현장을 확인해 주세요" end
			record.delivered=1
			fieldRuns[state]=nil
			state.ship.supplies-=D.Voyage.suppliesPerDay(S.State.totalCrew(state))*site.days
			S.State.advanceDays(state,site.days)
			return true,site.name.." · 이미 가진 지식은 다시 주지 않고 현지 증거만 기록했다."
		end
		if routeRun and routeRun.cardAcquisitionId then
			local blocked = siteBaseBlockReason(state, site)
			if blocked then return false, blocked end
			if p.fieldCheckpoint ~= true or routeRun.id ~= p.runId or routeRun.siteId ~= site.id
				or routeRun.stage ~= math.clamp(site.days, 1, 3)
				or not S.Quest.recordCardGround(state, routeRun.cardAcquisitionId, site.id) then
				return false, "카드 항로의 마지막 구역까지 탐험하고 귀환하세요"
			end
			fieldRuns[state] = nil
			state.ship.supplies -= D.Voyage.suppliesPerDay(S.State.totalCrew(state)) * site.days
			S.State.advanceDays(state, site.days)
			return true, site.name .. " · 항로 지상 탐험 완료"
		end
		local lv = state.careers.adventure.level
		local blocked = siteBlockReason(state, site)
		if blocked then return false, blocked end

		local checkpoint = checkpointOf(state, site)
		local run = fieldRuns[state]
		-- 이미 현장에 입장했거나 저장된 구역이 있으면 이전 단순 탐험 요청으로 귀환 조건을 건너뛸 수 없다.
		if p.fieldCheckpoint == true or checkpoint or (run and run.siteId == site.id) then
			if p.fieldCheckpoint ~= true or not run or run.id ~= p.runId or run.siteId ~= site.id then
				return false, "현재 탐험을 이어서 귀환해 주세요"
			end
		end
		if p.fieldCheckpoint == true then
			if not checkpoint or checkpoint.bossRoom~=run.encounter.bossRoom or checkpoint.stage ~= math.clamp(site.days, 1, 3) then
				return false, "마지막 구역까지 완료해야 귀환 보상을 받을 수 있어요"
			end
			if (run.storyQuestId or run.storyClueId) and (run.stage~=math.clamp(site.days,1,3) or run.cardId~=checkpoint.cardId) then
				return false,"지정 단서의 마지막 조사 기록이 필요해요"
			end
			p.observedCardId = checkpoint.cardId
		else
			local mineBlock = mineEntryBlock(site)
			if mineBlock then return false, mineBlock end
		end

		local remaining = {}
		for _, cardId in site.pool do
			if not state.discovered[cardId] and not cardBlockReason(state, D.Cards.ById[cardId]) then
				table.insert(remaining, cardId)
			end
		end

		local evidenceQuestId = if p.fieldCheckpoint == true then storyDiscoveryQuest(state,site,checkpoint,run) else nil

		-- siteBlockReason에서 같은 보급 조건을 이미 검증했다. 기존 소비량은 유지한다.
		local need = D.Voyage.suppliesPerDay(S.State.totalCrew(state)) * site.days
		state.ship.supplies -= need
		S.State.advanceDays(state, site.days)
		state.stats.explored += 1
		if type(state.stats.fieldCheckpoint) == "table" and state.stats.fieldCheckpoint.siteId == site.id then state.stats.fieldCheckpoint = nil end
		if fieldRuns[state] and fieldRuns[state].siteId == site.id then fieldRuns[state] = nil end

		local coinsBefore, fameBefore = state.coins, state.fame
		local beforeLevel, beforeXp = state.careers.adventure.level, state.careers.adventure.xp
		local receipt: { [string]: any } = { career = "adventure" }
		local hadSource = marketSources[site.id] == site and marketSourceFound(state, site)
		local sourceNotice
		local msgs = { string.format("%s 탐험 (%d일)", site.name, site.days) }
		-- Preserve the existing discovery roll position; the old bonus battle-card roll no longer awards anything.
		ctx.rng()
		-- [탐험 실측 연동] 후보는 기존 RNG 그대로 한 번 뽑는다(희귀도·학문별 드롭 비율 보존).
		-- 현장 관찰 카드가 같은 학문/희귀도이고 현 탐험지의 합법적 미발견 보상일 때만 동일 등급 내 대체한다.
		-- 클라이언트가 다른 항구/시대/미획득 권한 카드를 임의로 요구해도 보상할 수 없다.
		local cardId = remaining[1 + math.floor(ctx.rng() * #remaining) % #remaining]
		local observedId = if type(p.observedCardId) == "string" and #p.observedCardId <= 80 then p.observedCardId else nil
		if observedId and table.find(remaining, observedId) then
			local baseCard, observedCard = D.Cards.ById[cardId], D.Cards.ById[observedId]
			if baseCard and observedCard and baseCard.field == observedCard.field and baseCard.rarity == observedCard.rarity then
				cardId = observedId
			end
		end
		if evidenceQuestId then cardId = checkpoint.cardId end
		local field = D.Cards.ById[cardId].field
		local chance = math.min(0.95, 0.55 + D.Careers.discoverBonus(lv) + S.Perk.discoverBonus(state, field))
		local discoveryRoll = ctx.rng()
		if evidenceQuestId or discoveryRoll < chance then
			if grantCard(state, cardId, msgs, { method = "explore", siteId = site.id, questId = evidenceQuestId, storyEvidence = evidenceQuestId ~= nil }) then
				local linked=evidenceQuestId and D.Quests.ById[evidenceQuestId]
				if linked and run and run.storyQuestId==linked.id then
					local record=S.Quest.beginAction(state,linked,"field")
					if record then record.delivered=1 end
				end
				receipt.discovery = { id = cardId, name = D.Cards.ById[cardId].name }
				-- Only a newly earned card matching the accepted final site observation
				-- can lead to optional land wildlife. A remote checkpoint or roll alone cannot.
				if S.FieldWildlifeTracks and p.fieldCheckpoint == true and checkpoint and checkpoint.cardId == cardId
					and run and not run.storyQuestId and not run.storyClueId and not evidenceQuestId then
					pcall(S.FieldWildlifeTracks.recordDiscovery, state, site, cardId, ctx)
				end
				if not hadSource then
					sourceNotice = marketSourceNotice(state, site)
					if sourceNotice then table.insert(msgs, sourceNotice) end
				end
				if evidenceQuestId and D.Quests.CardAcquisition.CompanionJoinByQuest[evidenceQuestId] then
					S.Quest.recordCompanionField(state,evidenceQuestId,site.id,cardId)
				end
			end
		else
			table.insert(msgs, "이번에는 아무것도 찾지 못했다")
			S.State.gainXp(state, "adventure", 5, msgs)
		end
		local after = state.careers.adventure
		local xp = after.xp - beforeXp
		for level = beforeLevel, after.level - 1 do xp += D.Careers.xpForNext(level) end
		receipt.coins, receipt.fame, receipt.xp = math.max(0, state.coins - coinsBefore), math.max(0, state.fame - fameBefore), math.max(0, xp)
		receipt.beforeLevel, receipt.beforeXp = beforeLevel, beforeXp
		receipt.afterLevel, receipt.afterXp = after.level, after.xp
		receipt.beforeNextXp, receipt.afterNextXp = D.Careers.xpForNext(beforeLevel), D.Careers.xpForNext(after.level)
		receipt.maxLevel = D.Careers.MAX_LEVEL
		state._fieldReward = { id = site.id, name = site.name, field = true, grade = 1, rewardCareer = "adventure", receipt = receipt,
			ending = sourceNotice or (if receipt.discovery then "현장 발견 기록을 등록했어." else "탐험을 마쳤지만 새로운 발견은 없었어.") }
		return true, table.concat(msgs, "\n")
	end

	-- [무형·학술 백과] 학자 보고 후 문헌 해독·비교 연구를 실제 선택으로 진행한다.
	-- 기존 grantCard·저장 상태·보상 체계를 재사용하고, 항구/시대/선행 지식을 서버에서 다시 확인한다.
	-- These two records are earned by examining the correct local material, never a free port visit.
	function handlers.InspectScholarStory(state,p)
		local arc=type(p.arcId)=="string" and D.Quests.CardAcquisition.ScholarById[p.arcId]
		if not arc or arc.port~=state.portId or not D.Facilities.has("scholar",state.portId,S.Harbor.level(state)) then
			return false,"해당 항구의 서재에서만 현장 자료를 확인할 수 있어요"
		end
		if state.discovered[arc.entry] then return false,"이미 자료를 기록했어요" end
		local denied=cardBlockReason(state,D.Cards.ById[arc.entry])
		if denied then return false,denied end
		if p.answer~=arc.correct then return false,"두 문서가 설명하는 대상을 다시 대조해 보세요" end
		local msgs={arc.evidence}
		if not grantCard(state,arc.entry,msgs,{method="visit",storyEvidence=true,scholarStory=arc.id}) then return false,"이미 자료를 기록했어요" end
		return true,table.concat(msgs,"\n")
	end

	local STUDY_CITY_REASON = {
		city = "도시 규모가 공방 실용화 기준에 못 미쳐요.",
		research = "도시 공예 연구가 기준에 못 미쳐요.",
		capital = "시청 국고가 공방 비용에 부족해요.",
		resource = "도시에 필요한 원료가 부족해요.",
		prerequisite = "먼저 필요한 도시 기술을 도입해야 해요.",
		adopted = "이 도시는 개량 유리 공방을 운영해요.",
		recorded = "렌즈 검증은 베네치아 시청에 이미 기록됐어요.",
		ready = "도시가 기존 조건을 갖춰 공방 실용화를 검토할 수 있어요.",
		unavailable = "도시 시뮬레이션을 확인할 수 없어요.",
	}

	local function civicStudyBlock(state, study)
		if state.portId ~= study.portId then return "베네치아 서재에서 검증할 수 있어요." end
		local dev = S.Village.portDev(state, study.portId)
		if not dev or not D.Facilities.has("scholar", study.portId, S.Harbor.level(state), dev.level) then
			return "실제로 서재가 열린 뒤 렌즈를 검증할 수 있어요."
		end
		local proof = D.KnowledgeTree.technologyStudyProgress(state, study.id)
		if not proof or not proof.open then
			local missing = {}
			for _, section in ipairs(study.requirements) do
				for _, id in ipairs(section.cards) do
					if not (state.discovered[id] and state.reported[id]) then
						table.insert(missing, D.Cards.ById[id].name)
					end
				end
			end
			return "먼저 조사하고 보고할 자료: " .. table.concat(missing, " · ")
		end
		if not S.Econ or not S.Econ.civicStudyStatus then return STUDY_CITY_REASON.unavailable end
		local status, nextCondition = S.Econ.civicStudyStatus(state, study)
		if status == "ready" then return nil, STUDY_CITY_REASON[nextCondition] end
		if status == "recorded" then return STUDY_CITY_REASON.recorded, STUDY_CITY_REASON[nextCondition] end
		return STUDY_CITY_REASON[status] or STUDY_CITY_REASON.unavailable
	end

	local function civicStudies(state)
		local rows = {}
		for _, study in pairs(D.KnowledgeTree.TechnologyStudies) do
			if study.portId == state.portId then
				local blocked, nextCondition = civicStudyBlock(state, study)
				local proof = D.KnowledgeTree.technologyStudyProgress(state, study.id)
				table.insert(rows, { id = study.id, name = study.name, detail = study.detail, blocked = blocked,
					complete = proof.complete, total = proof.total, nextCondition = nextCondition })
			end
		end
		return rows
	end


	local function willowArchiveOrigin(state: any, card: any): boolean
		local origin = card and card.id == "med_willow_bark" and state.cardOrigins and state.cardOrigins[card.id]
		return type(origin) == "table" and origin.method == "research" and origin.portId == "antwerp"
			and origin.questId == "q_willow_medicine"
	end

	local function willowArchivePublicationBlock(state: any, cardId: string): string?
		if cardId ~= "med_willow_bark" then return nil end
		local card = D.Cards.ById[cardId]
		if not card or not willowArchiveOrigin(state, card) or type(card.fromYear) ~= "number" then return nil end
		local year: number = S.State.year(state)
		if year < card.fromYear then
			return "수도원 사본은 개인 백과에서 읽을 수 있어요. 정식 약방 기록은 역사상 공개된 뒤 따로 보고할 수 있어요."
		end
		return nil
	end

	local function willowArchiveStudy(state: any, card: any)
		if not card or card.id ~= "med_willow_bark" or type(card.fromYear) ~= "number" or state.portId ~= "antwerp" then return false end
		local year: number = S.State.year(state)
		if year >= card.fromYear then return false end
		if not (state.quests and state.quests.done.q_willow_notes) then
			return true, "먼저 수도원 약초원에서 표본 대조 이야기를 마쳐 주세요."
		end
		if not D.Ports.Ports[state.portId] or not D.PortEras.isOpen(state.portId, year)
			or not D.Facilities.has("scholar", state.portId, S.Harbor.level(state)) then
			return true, "안트베르펜의 서재가 열리면 수도원 장부를 대조할 수 있어요."
		end
		local origin = state.cardOrigins and state.cardOrigins.bot_willow_notes
		if type(origin) ~= "table" or origin.method ~= "explore" or origin.portId ~= "antwerp" or origin.siteId ~= "antwerp_monastery_herbs"
			or type(origin.day) ~= "number" or origin.day < 0 or origin.day > state.day then
			return true, "안트베르펜 수도원에서 얻은 표본 대조 기록이 필요해요."
		end
		return true, cardBlockReason(state, card, true)
	end

	function handlers.StudyKnowledgeCard(state, p)
		if type(p) == "table" and p.technologyStudyId ~= nil then
			local rule = type(p.technologyStudyId) == "string" and D.KnowledgeTree.TechnologyStudies[p.technologyStudyId]
			if not rule or p.cardId ~= nil then return false, "알 수 없는 도시 실험이에요." end
			local why = civicStudyBlock(state, rule)
			if why then return false, why end
			local outcome, nextCondition = S.Econ.adoptCivicStudy(state, rule.id)
			if outcome ~= "applied" then return false, STUDY_CITY_REASON[outcome] or STUDY_CITY_REASON.unavailable end
			local followup = if nextCondition == "adopted" then "개량 유리 공방 실용화를 시청에 제안했어요."
				else STUDY_CITY_REASON[nextCondition]
			return true, "세 보고를 대조해 베네치아의 유리 가공 연구에 보탰어요. " .. (followup or "")
		end
		local cardId = type(p) == "table" and type(p.cardId) == "string" and p.cardId
		local selected = cardId and D.Cards.ById[cardId]
		local archive, archiveBlock = willowArchiveStudy(state, selected)
		if archive then
			if archiveBlock then return false, archiveBlock end
			if state.discovered[selected.id] then return false, "이미 연구해 도감에 등록했어요" end
			local quest = D.Quests.ById.q_willow_medicine
			local alreadyActive = quest and state.quests.active[quest.id] ~= nil
			local record, why = S.Quest.beginAction(state, quest, "field")
			if not record then return false, why end
			local msgs = { "안트베르펜 서재에서 수도원 장부를 대조했다. 직접 본 것과 전해 들은 이야기를 나눈 기록이다." }
			if not grantCard(state, selected.id, msgs, { method = "research", questId = quest.id }, studyReceipt) then
				if not alreadyActive then state.quests.active[quest.id] = nil end
				return false, "수도원 기록을 등록하지 못했어요."
			end
			record.delivered = math.max(record.delivered or 0, 1)
			return true, table.concat(msgs, "\n")
		end
		if not selected or not selected.visitPort or not selected.research or not selected.research.reported then
			return false, "연구할 수 없는 지식이에요"
		end
		if selected.visitPort ~= state.portId then
			return false, "이 항구에서는 해당 문헌을 연구할 수 없어요"
		end
		if state.discovered[selected.id] then
			return false, "이미 연구해 도감에 등록했어요"
		end
		local blocked=cardBlockReason(state,selected)
		if blocked then return false,blocked end
		local ownArc=D.Quests.CardAcquisition.ScholarByTarget[selected.id]
		local beginArc=false
		if ownArc then
			local started=state.stats.scholarStories and state.stats.scholarStories[ownArc.id]
			if p.arcId~=ownArc.id or ownArc.port~=state.portId
				or not state.discovered[ownArc.entry] or not state.reported[ownArc.entry]
				or not D.Facilities.has("scholar",state.portId,S.Harbor.level(state)) then
				return false,"서재에서 해당 이야기의 보고와 연구를 이어 주세요"
			end
			-- Reporting opens the research. The actual primary-source comparison
			-- commits it. Old finished intermediate findings remain valid evidence.
			beginArc=not started or started.proof~=ownArc.entry
			if selected.id==ownArc.final and (not state.discovered[ownArc.middle] or not state.reported[ownArc.middle]) then
				return false,"앞서 연구한 문헌을 먼저 보고해 주세요"
			end
		end
		local msgs={selected.name.." 연구를 완료했다."}
		if not grantCard(state,selected.id,msgs,{method="research",storyEvidence=ownArc~=nil,scholarStory=ownArc and ownArc.id},studyReceipt) then
			return false, "이미 등록된 지식이에요"
		end
		if busanFarm and selected.id == busanFarm.studyId and not busanFarm.recordStudy(state) then
			-- Fail closed if the exact observed/report/study proof did not agree.
			return false, "부산 서재의 현지 연구 기록을 확인하지 못했어요."
		end
		if beginArc and ownArc then
			state.stats.scholarStories=state.stats.scholarStories or {}
			state.stats.scholarStories[ownArc.id]={proof=ownArc.entry,source="study"}
		end
		if ownArc and S.ScholarResearch then S.ScholarResearch.settle(state,ownArc.id,selected.id,msgs) end
		-- 똑같은 카드가 이미 있거나 다른 경로로 획득한 경우 이 기록을 만들 수 없다.
		if D.FirstTechnologyResearch then D.FirstTechnologyResearch.queue(state, selected) end
		return true, table.concat(msgs, "\n")
	end

	function handlers.Visit(state, p)
		local scholar
		for _, s in D.Scholars.Scholars do
			if s.id == p.scholarId then
				scholar = s
			end
		end
		if not scholar then
			return false, "잘못된 요청"
		end
		if scholar.portId ~= state.portId then
			return false, "이 항구에 있지 않아요"
		end
		local year: number = S.State.year(state)
		if year < scholar.fromYear or year > scholar.toYear then
			return false, string.format("지금(%d년)은 만날 수 없어요", year)
		end
		if state.scholarsMet[scholar.id] then
			return false, "이미 지식을 전수받았어요"
		end
		if state.fame < scholar.minFame then
			return false, string.format("명성 %d 이상이 필요해요", scholar.minFame)
		end
		state.scholarsMet[scholar.id] = true
		local msgs = { string.format("%s: \"%s\"", scholar.name, scholar.line) }
		grantCard(state, scholar.cardId, msgs, { method = "learn", scholarId = scholar.id })
		return true, table.concat(msgs, "\n")
	end

	return { handlers = handlers, grantCard = grantCard, grantVisitCards = grantVisitCards, methodOf = methodOf, pathOf = pathOf, rarityGuide = rarityGuide, cardBlockReason = cardBlockReason, willowArchiveStudy = willowArchiveStudy, willowArchiveOrigin = willowArchiveOrigin, willowArchivePublicationBlock = willowArchivePublicationBlock, civicStudies = civicStudies, siteBlockReason = siteBlockReason, siteEntryBlockReason = siteEntryBlockReason, siteBaseBlockReason = siteBaseBlockReason, checkpointOf = checkpointOf, marketSourceFor = marketSourceFor, marketSourceLock = marketSourceLock, marketSurvey = marketSurvey, bossRoomStory = bossRoomStory, inquiryStory = inquiryStory, warRescueStory = warRescueStory }
end

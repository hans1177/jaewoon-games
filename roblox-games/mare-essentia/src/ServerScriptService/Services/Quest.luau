--!nonstrict
-- Quest.luau · 기존 퀘스트 진행 및 자동 보고, 카드 단일 발견 종류 확장
-- 열림은 자격으로 계산한다. 진행 기록은 실제 첫 행동이나 이미 달성한 정본 증거에서만 생성한다.

return function(D, S)
	local handlers = {}

	-- The single journal can follow an actual crisis or request negotiated recognition.
	-- Cultural evidence in either city is never substituted for political consent.
	local IND_ID = "q_new_spain_independence"
	local IND_PORT = "veracruz"
	local IND_EVENT = "npc_veracruz_clerk"
	local IND_NATIVE = "new_spain_independence:native"
	local IND_ARCHIVE = "veracruz:independence_archive"
	local IND_COMPARE_PORT = "campeche"
	local IND_COMPARE_EVENT = "npc_campeche_cutter"
	local IND_COMPARISON = "campeche:independence_archive"
	local IND_CHARTER = "new_spain_independence:charter"
	local IND_COMPARISON_YEAR = 1540
	local function newSpainAtPort(state)
		return state.nationId=="new_spain" and state.portId==IND_PORT and D.PortEras.isOpen(IND_PORT,S.State.year(state))
	end
	local function newSpainComparisonOpen(state)
		local year=S.State.year(state)
		return state.nationId=="new_spain" and year>=IND_COMPARISON_YEAR and D.PortEras.isOpen(IND_COMPARE_PORT,year)
	end
	local function localStoryRecord(state,event,card)
		local choice=(state.story or {})[event]
		return (choice==1 or choice==2) and (state.discovered or {})[card]==true
	end
	local function clerkRecord(state)
		return localStoryRecord(state,IND_EVENT,"am_aztec_calendar")
	end
	local function comparisonStory(state)
		return localStoryRecord(state,IND_COMPARE_EVENT,"am_logwood_tree")
	end
	local function newSpainArchive(state)
		if not clerkRecord(state) then return false end
		if (state.storySeen or {})[IND_ARCHIVE]==true then return true end
		local origin=(state.cardOrigins or {}).am_aztec_calendar
		return origin~=nil and origin.portId==IND_PORT and origin.eventId==IND_EVENT and origin.method=="event"
	end
	local function newSpainCompared(state)
		return newSpainComparisonOpen(state) and comparisonStory(state) and (state.storySeen or {})[IND_COMPARISON]==true
	end
	local function newSpainAuthority(state)
		return if S.Econ and S.Econ.newSpainIndependenceView then S.Econ.newSpainIndependenceView(state) else nil
	end
	local function newSpainCharter(state)
		return if S.Econ and S.Econ.newSpainCharterView then S.Econ.newSpainCharterView(state) else nil
	end
	local function newSpainIndependenceProof(state,userId,requested)
		if not newSpainAtPort(state) or state.quests.done[IND_ID] or not newSpainArchive(state)
			or type(userId)~="number" or userId<1 or userId%1~=0 then return nil end
		local campaign=S.State.campaignKey(state)
		if not campaign then return nil end
		local phase=requested or "eligible_petition"
		if phase=="charter_petition" then
			if not newSpainCompared(state) then return nil end
			local consensus=newSpainCharter(state)
			if not consensus or consensus.status~="ready" then return nil end
		elseif phase=="eligible_petition" then
			local political=newSpainAuthority(state)
			if not political or political.status~="eligible" then return nil end
		else return nil end
		return {questId=IND_ID,portId=IND_PORT,phase=phase,userId=userId,campaignId=campaign}
	end
	local function newSpainIndependenceJournal(state)
		if state.nationId~="new_spain" or not D.PortEras.isOpen(IND_PORT,S.State.year(state)) then return nil end
		local done=state.quests.done[IND_ID]==true
		local archive=newSpainArchive(state)
		local here=newSpainAtPort(state)
		if not (archive or here or done) then return nil end
		local p=if here and archive and not done then newSpainAuthority(state) else nil
		local status=p and p.status or nil
		local verified=status=="confirmed" or status=="already_independent"
		local choices=(state.storySeen or {})
		local native=(status=="already_independent") or (done and choices[IND_NATIVE]==true)
		local charter=(p~=nil and p.basis=="charter" and verified) or (done and choices[IND_CHARTER]==true)
		local comparisonOpen=newSpainComparisonOpen(state)
		local compared=archive and newSpainCompared(state)
		local c=nil
		local nextPort,action=nil,nil
		if not done and here and not archive and S.Story then
			action=if clerkRecord(state) then "archive_record" else "archive"
		elseif not done and archive then
			local campaign=S.State.campaignKey(state)
			if here and verified then action="record"
			elseif here and status=="eligible" and campaign then action="petition"
			elseif comparisonOpen and S.Econ and S.Econ.newSpainCharterView then
				if not compared and state.portId==IND_COMPARE_PORT then
					action=if comparisonStory(state) then "campeche_record" else "campeche_archive"
				elseif not compared then nextPort,action=IND_COMPARE_PORT,"charter_travel"
				elseif not here then nextPort,action=IND_PORT,"charter_travel"
				else
					c=newSpainCharter(state)
					if c and c.status=="ready" and campaign then action="charter_petition" end
				end
			end
		end
		local reasons=if c then c.reasons else (if archive and p then p.reasons else nil)
		return {archive=archive or done,here=here or state.portId==IND_COMPARE_PORT and archive and comparisonOpen,
			done=done,native=native,politics=if archive then status else nil,
			comparisonOpen=comparisonOpen,compared=compared,charter=charter,charterStatus=c and c.status,
			nextPort=nextPort,verified=verified or done,action=action,notes=reasons}
	end

	function handlers.NewSpainIndependence(state,p,ctx)
		if type(p)~="table" or state.nationId~="new_spain" or type(ctx)~="table"
			or type(ctx.userId)~="number" or ctx.userId<1 or ctx.userId%1~=0 then
			return false,"현지에서 실제 기록을 확인한 선장만 진행할 수 있어요."
		end
		if p.op=="charter_record" then
			if state.quests.done[IND_ID] or state.portId~=IND_COMPARE_PORT or not newSpainComparisonOpen(state) or not newSpainArchive(state) then
				return false,"베라크루스 기록을 살핀 뒤 실제 캄페체에서 두 자료를 대조해 주세요."
			end
			if not comparisonStory(state) then return false,"먼저 캄페체 벌목꾼의 교역 이야기를 들어 주세요." end
			state.storySeen=state.storySeen or {}
			state.storySeen[IND_COMPARISON]=true
			return true,"캄페체의 교역 기록을 대조했어요. 베라크루스로 돌아가 왕실의 현재 답을 확인하세요."
		end
		if not newSpainAtPort(state) then return false,"베라크루스에서만 이 요청을 할 수 있어요." end
		if state.quests.done[IND_ID] then return true,"이미 이 독립을 저널에 기록했어요." end
		if p.op=="archive" then
			if not clerkRecord(state) then return false,"먼저 이 항구 서기의 기록을 읽어 주세요." end
			state.storySeen=state.storySeen or {}
			state.storySeen[IND_ARCHIVE]=true
			return true,"베라크루스에서 지역 기록을 확인했어요."
		end
		if not newSpainArchive(state) or not S.State.campaignKey(state) then
			return false,"베라크루스의 지역 기록을 먼저 확인해 주세요."
		end
		local political=newSpainAuthority(state)
		if not political then return false,"세계 기록을 아직 불러오지 못했어요. 잠시 후 다시 확인해 주세요." end
		if p.op=="petition" or p.op=="charter_petition" then
			if political.status=="confirmed" or political.status=="already_independent" then
				return true,"공용 세계에서 확인된 소식이 있어요. 저널에서 결과를 확인하세요."
			end
			local phase=if p.op=="charter_petition" then "charter_petition" else "eligible_petition"
			local proof=newSpainIndependenceProof(state,ctx.userId,phase)
			if not proof or not S.Econ.confirmNewSpainIndependence then
				return false,if phase=="charter_petition" then "두 도시 기록이나 왕실의 협상 여건이 아직 갖춰지지 않았어요." else "아직 베라크루스의 정세가 청원을 뒷받침하지 않아요."
			end
			local result=S.Econ.confirmNewSpainIndependence(state,proof)
			if result and (result.status=="confirmed" or result.status=="already_independent") then
				return true,"독립 여부를 세계 기록에서 확인했어요. 저널에서 결과를 기록하세요."
			end
			if result and result.status=="pending" then return false,"세계의 접수 여부를 확인 중이에요. 잠시 뒤 저널을 다시 확인해 주세요." end
			return false,"현지 정세나 왕실의 입장이 달라져 요청을 처리하지 않았어요."
		elseif p.op=="record" then
			if political.status~="confirmed" and political.status~="already_independent" then
				return false,"아직 공용 세계에서 독립을 확인하지 못했어요."
			end
			state.quests.active[IND_ID]=nil
			state.quests.done[IND_ID]=true
			state.storySeen=state.storySeen or {}
			if political.status=="already_independent" then state.storySeen[IND_NATIVE]=true
			elseif political.basis=="charter" then state.storySeen[IND_CHARTER]=true end
			return true,"확인된 독립 소식을 내 저널에 기록했어요."
		end
		return false,"이 이야기에서 할 수 있는 행동이 아니에요."
	end
	-- Existing saves can retain any number of legitimately active quests.

	-- 발견·방문·연구처럼 플레이어 상태만으로 진행도가 정해지는 퀘스트는 수락하지 않아도 자동으로 보고된다.
	local AUTO_KINDS = { discover_card = true, discover = true, field = true, visit = true, research = true, understand = true, understand_card = true, present = true, expo = true, joint = true, port_tech = true, landmark = true, launch = true, era = true, stock = true, dividend = true, history = true, people = true, people_talk = true, order_patrol = true, war_clear = true, duel_leader = true }

	-- [연출씬] 장면 분위기·길이·목적지 정보(클라이언트 연출 전용, 저장 안 함)
	local MOOD = { win = "war", war_clear = "war", duel_leader = "war", order_patrol = "war",
		research = "scholar", understand = "scholar", understand_card = "scholar", field = "scholar", present = "scholar", expo = "scholar", discover_card = "scholar",
		deliver = "commerce", stock = "commerce", dividend = "commerce", joint = "commerce" }
	local function sceneMeta(scene, quest)
		scene.questId = quest.id
		scene.portId = quest.portId
		scene.mood = MOOD[quest.kind] or "voyage"
		scene.long = quest.after ~= nil or quest.routeId ~= nil or quest.strand == "main" or quest.strand == "history" or (quest.difficulty or 0) >= 4
		if quest.starterGiver then
			scene.npc = quest.speaker
			scene.starter = true
			scene.long = false -- 입문 의뢰에서 긴 카메라 연출을 반복하지 않는다.
		end
		return scene
	end

	local function isAuto(quest)
		if quest.id==IND_ID or quest.starterGiver or D.Quests.CardAcquisition.isPortRequest(quest) then return false end -- 현지에서 명시적으로 수락한다.
		-- 이야기 전투는 현재 장의 작전·대결을 시작해야 진행된다.
		if quest.chapter and (quest.kind == "war_clear" or quest.kind == "duel_leader") then return false end
		return AUTO_KINDS[quest.kind] == true
	end

	-- 기존 수락 레코드의 baseWins를 새 이야기 전투의 시작 시점 카운터로 사용한다.
	local function acceptRecord(state, quest)
		local base = state.stats.battlesWon
		if quest.chapter and (quest.kind == "war_clear" or quest.kind == "duel_leader") then
			base = D.Quests.Kit.progress(state, quest) or 0
		end
		local a = { delivered = 0, baseWins = base, cardSteps = if quest.cardAcquisitionRegion then {} else nil }
		if D.Quests.CardAcquisition.CompanionJoinByQuest[quest.id] and quest.exploreSite and quest.cardId then
			local origin=state.cardOrigins and state.cardOrigins[quest.cardId]
			if origin and state.discovered[quest.cardId] and origin.portId==quest.portId and origin.siteId==quest.exploreSite then
				a.delivered=1 -- An already authenticated local record remains valid.
			end
		end
		state.quests.active[quest.id] = a
		return a
	end

	-- a: 수락 기록(없으면 수락 전이라 0). 자동 보고 퀘스트는 수락 기록 없이도 계산한다.
	local function progressWith(state, quest, a)
		if not a then
			return 0
		end
		if D.Quests.CardAcquisition.CompanionJoinByQuest[quest.id] and quest.exploreSite then return a.delivered or 0 end
		if quest.cardAcquisitionRegion then
			local rules = D.Quests.CardAcquisition
			local route = rules.ByQuest[quest.id]
			return if route then rules.progress(route,a) else 0
		elseif quest.kind == "deliver" then
			return a.delivered
		elseif quest.kind == "starter_event" then
			return a.delivered or 0
		elseif quest.kind == "starter_plating" then
			return if (state.ship.plating or 0) >= 1 then 1 else 0
		elseif quest.kind == "starter_cannon" then
			local cannon = state.ship.cannon or "basic"
			return if cannon ~= "basic" and D.Ships.CannonById[cannon] then 1 else 0
		elseif quest.kind == "starter_gear" then
			for _, id in state.gear.equipped do
				if D.Gear.ById[id] and table.find(state.gear.owned, id) then return 1 end
			end
			return 0
		elseif quest.kind == "starter_support" then
			for station, id in state.stations or {} do
				if D.Specialties.CompanionStation[id] == station and table.find(state.companions, id) then return 1 end
			end
			return 0
		elseif quest.kind == "starter_mastery" then
			for _, xp in state.weaponPractice or {} do if xp >= 1 then return 1 end end
			return 0
		elseif quest.kind == "starter_repair" then
			return if state.ship.hull >= S.State.shipDef(state).hull then 1 else 0
		elseif quest.kind == "starter_supply" then
			return state.ship.supplies or 0
		elseif quest.kind == "starter_deck" then
			return if (a.delivered or 0) >= 1 or (state.cardbook and type(state.cardbook.deck) == "table" and #state.cardbook.deck > 0) then 1 else 0
		elseif quest.kind == "starter_practice" then
			return if state.cardbook and state.cardbook.practiceDone then 1 else 0
		elseif quest.kind == "starter_streak" then
			return state.stats.fieldStreakBest or 0
		elseif quest.kind == "starter_research" then
			local n = 0
			for _ in state.tech or {} do n += 1 end
			return n
		elseif quest.kind == "starter_deposit" then
			return state.bank.deposit or 0
		elseif quest.kind == "starter_title" then
			return state.title or 0
		elseif quest.kind == "starter_war" then
			local n = 0
			for _, count in state.stats.warClears or {} do n += count end
			return n
		elseif quest.kind == "starter_fame" then
			return state.fame or 0
		elseif quest.kind == "starter_explore" then
			return state.stats.explored or 0
		elseif quest.kind == "starter_crew" then
			return #state.companions
		elseif quest.kind == "starter_station" then
			-- ‘각자의 자리’는 자동 초기 배치가 아니라 플레이어가 이번 의뢰에서 한 행동을 배운다.
			if quest.id == "intro_tavern_2" and (a.delivered or 0) < quest.amount then return 0 end
			local n = 0
			for _, cid in state.stations or {} do if table.find(state.companions, cid) then n += 1 end end
			return n
		elseif quest.kind == "starter_cargo" then
			local n = 0
			for _, qty in state.cargo or {} do n += math.max(0, qty) end
			return n
		elseif quest.kind == "starter_profit" then
			return state.stats.tradeFun and state.stats.tradeFun.profit or 0
		elseif quest.kind == "discover" then
			return S.State.countDiscovered(state)
		elseif quest.kind == "court_survey" then
			return if (a.delivered or 0) >= quest.amount then quest.amount else 0
		elseif quest.kind=="discover_card" then
			if quest.portId and (quest.chapter or quest.exploreSite) and state.portId~=quest.portId then return 0 end
			if quest.exploreSite and quest.cardId and D.Quests.CardAcquisition.isLinkedQuest(quest) and not (a.delivered and a.delivered>=1) then
				local origin=state.cardOrigins and state.cardOrigins[quest.cardId]
				if not origin or origin.siteId~=quest.exploreSite or origin.portId~=quest.portId then return 0 end
			end
			return if quest.cardId and state.discovered[quest.cardId] then 1 else 0
		elseif quest.kind == "win" then
			return state.stats.battlesWon - a.baseWins
		elseif quest.kind == "war_clear" or quest.kind == "duel_leader" or quest.kind == "choice" then
			-- [이야기 퀘스트 시스템] 함대전 완수·지도자 대결·선택 분기 (판정은 StoryKit)
			local value = D.Quests.Kit.progress(state, quest) or 0
			if quest.chapter and (quest.kind == "war_clear" or quest.kind == "duel_leader") then
				return math.max(0, value - (a.baseWins or 0))
			end
			return value
		elseif quest.kind == "visit" then
			return S.State.countVisited(state)
		elseif quest.kind == "field" then
			local n = 0
			for cardId in state.discovered do
				local c = D.Cards.ById[cardId]
				if c and c.field == quest.fieldId then
					n += 1
				end
			end
			return n
		elseif quest.kind == "history" then
			local n = 0
			for _ in (state.history and state.history.seen or {}) do
				n += 1
			end
			return n
		elseif quest.kind == "chronicle" then
			return S.Chronicle.count(state, "seen", quest.disc)
		elseif quest.kind == "chron_draft" then
			return S.Chronicle.count(state, "draft")
		elseif quest.kind == "chron_paper" then
			return S.Chronicle.count(state, "paper")
		elseif quest.kind == "order_patrol" then
			return state.orderPatrols
		elseif quest.kind == "people_talk" then
			return S.People.talkCount(state)
		elseif quest.kind == "people" then
			return if quest.cat then S.People.catCount(state, quest.cat) else S.People.knownCount(state)
		elseif quest.kind == "research" then
			return if state.tech[quest.techId] then 1 else 0
		elseif quest.kind == "understand" or quest.kind == "understand_card" or quest.kind == "present" or quest.kind == "expo" or quest.kind == "joint" or quest.kind == "port_tech" or quest.kind == "landmark" or quest.kind == "launch" or quest.kind == "era" or quest.kind == "stock" or quest.kind == "dividend" then
			-- 지식 트리: 이해한 지식 수 / 특정 지식 / 학회 발표 횟수 / 박람회 출품 횟수
			if quest.kind == "understand_card" then
				return if state.reported and state.reported[quest.cardId] then 1 else 0
			elseif quest.kind == "present" then
				return state.academy and state.academy.presented or 0
			elseif quest.kind == "expo" then
				return state.academy and state.academy.expos or 0
			elseif quest.kind == "joint" then
				return state.academy and state.academy.joint or 0
			elseif quest.kind == "stock" then
				return state.stocks and state.stocks.trades or 0
			elseif quest.kind == "dividend" then
				return state.stocks and state.stocks.divTotal or 0
			elseif quest.kind == "era" then
				return state.academy and state.academy.era or 1
			elseif quest.kind == "launch" then
				return state.academy and state.academy.launched or 0
			elseif quest.kind == "landmark" then
				local n = 0
				for _, t in (state.landmarks or {}) do
					for _ in t do
						n += 1
					end
				end
				return n
			elseif quest.kind == "port_tech" then
				-- 어느 항구든 한 학문의 기술 수준이 가장 높은 값
				local best = 0
				local steps = { 6, 16, 32, 60 }
				for _, t in (state.portTech or {}) do
					for _, pts in t do
						for i, need in steps do
							if pts >= need and i > best then
								best = i
							end
						end
					end
				end
				return best
			end
			local n = 0
			for id in (state.reported or {}) do
				local node = D.KnowledgeTree.ById[id]
				if node and (quest.disc == nil or node.disc == quest.disc) then
					n += 1
				end
			end
			return n
		end
		return 0
	end

	local function progress(state, quest)
		return progressWith(state, quest, state.quests.active[quest.id])
	end

	local ACTION_BOUND = { deliver=true, win=true, duel_leader=true, war_clear=true, choice=true, starter_station=true, starter_event=true, starter_deck=true }
	-- Accumulated collection records can be inspected while open; no numeric
	-- progress is invented for quests requiring an exact first action.
	local function progressAny(state,quest)
		local a=state.quests.active[quest.id]
		if not a and (ACTION_BOUND[quest.kind] or quest.cardAcquisitionRegion) then return 0 end
		return progressWith(state,quest,a or {delivered=0,baseWins=state.stats.battlesWon})
	end

	local function discoveryClueMet(state, quest)
		local clue = quest.discoveryClue
		if not clue or state.quests.active[quest.id] or state.quests.done[quest.id] then return true end
		if not state.discovered[clue.cardId] or not D.Cards.ById[clue.cardId] then return false end
		-- Existing legitimate collection entries remain usable; when a site was recorded, that evidence must match.
		local origin = state.cardOrigins and state.cardOrigins[clue.cardId]
		if origin and origin.siteId and origin.siteId~=clue.siteId then return false end
		for _, site in D.Sites.Sites do
			if site.id==clue.siteId then return site.portId==quest.portId and table.find(site.pool,clue.cardId)~=nil end
		end
		return false
	end

	-- 동료 전용 퀘스트는 호감도가 모자라면 아직 보이지 않는다
	local function visible(state, quest)
		if quest.id==IND_ID then return false,"내 저널에서만 이어가는 역사 갈래예요." end
		if quest.courtLetter and not state.quests.active[quest.id] and not state.quests.done[quest.id] then
			return false,"왕궁 서신의 지정 현장에서 첫 행동을 진행해 주세요"
		end
		if quest.cardAcquisitionPaused then return false,"정확한 현장과 이야기 연결을 준비하고 있어요" end
		local authored=quest.cardAcquisitionRegion and D.Quests.CardAcquisition.ByQuest[quest.id]
		if authored and authored.authoredLocal and not D.PortEras.isOpen(authored.port,S.State.year(state)) then
			return false,string.format("이 이야기는 %d년부터 열려요",D.PortEras.openYear(authored.port))
		end
		if quest.cardAcquisitionLegacy and not state.quests.active[quest.id] and not state.quests.done[quest.id] then
			return false,"같은 카드의 새 이야기를 확인해 주세요"
		end
		if D.Quests.CardAcquisition.isPortRequest(quest) and not state.quests.active[quest.id] and state.portId~=quest.portId then
			return false,"지정 항구에서 이 이야기를 이어갈 수 있어요"
		end
		if quest.discoveryClue and not discoveryClueMet(state,quest) then return false,"먼저 현장에서 이야기의 단서를 발견해 주세요" end
		if quest.storyEventAfter and not state.quests.active[quest.id] and not state.quests.done[quest.id]
			and not state.story[quest.storyEventAfter] then return false,"먼저 앞 장면을 마쳐 주세요" end
		if quest.storyAfter and not state.quests.active[quest.id] and not state.quests.done[quest.id] and not state.quests.done[quest.storyAfter] then
			local previous=D.Quests.ById[quest.storyAfter]
			return false,"먼저 완료: "..(previous and previous.name or "앞 이야기")
		end
		if quest.exploreSite and quest.cardId and D.Quests.CardAcquisition.isLinkedQuest(quest) and not state.quests.active[quest.id]
			and not state.discovered[quest.cardId] then
			local card=D.Cards.ById[quest.cardId]
			if card and card.research then
				local reason=S.Discovery.cardBlockReason(state,card)
				if reason then return false,reason end
			end
		end
		-- 기존 서막을 이미 마친 선장에게 새 입문 의뢰를 강제하지 않는다. 시작한 갈래는 계속 진행한다.
		if quest.starterGiver and not quest.after and not state.quests.active[quest.id]
			and state.quests.done["pr_" .. tostring(state.nationId) .. "_4"] then return false, "서막을 이미 마쳤어요" end
		-- [지역 탐험] 신규 현장 의뢰는 지정된 항구에서만 보여 주고 자동 완료한다.
		-- 기존 퀘스트와 이미 저장된 도감·완료 기록에는 영향을 주지 않는다.
		if quest.exploreSite and not quest.chapter and quest.portId ~= state.portId then return false, "지정 항구에서 의뢰를 확인해 주세요" end
		if quest.afterAny then
			local completed = false
			for _, id in quest.afterAny do
				if state.quests.done[id] then completed = true break end
			end
			if not completed then return false, "앞 장의 결말을 먼저 완료해야 해요" end
		end
		if quest.after and not state.quests.done[quest.after] then
			return false, "앞 단계 퀘스트를 먼저 끝내야 해요"
		end
		if quest.needChoice and not D.Quests.Kit.choiceMet(state, quest.needChoice) then
			return false, "선택한 이야기 갈래에서만 진행할 수 있어요" -- 다른 갈래 차단
		end
		if quest.afterPrologue and not state.quests.done["pr_" .. tostring(state.nationId) .. "_4"] then
			return false, "시작 국가의 서막을 먼저 마쳐야 해요"
		end
		if quest.cardAcquisitionRegion and state.portId ~= quest.portId and not state.quests.active[quest.id] then
			return false, "지정 항구에서 카드 도전을 진행해 주세요"
		end
		if quest.nation and quest.nation ~= state.nationId then
			return false, "시작 국가의 이야기만 진행할 수 있어요"
		end
		if quest.companionId then
			if (state.affinity[quest.companionId] or 0) < (quest.minAffinity or 0) then
				return false, "동료와 더 가까워져야 해요"
			end
		end
		return true
	end

	local function cardGoalOffer(state,quest)
		if not quest or not quest.cardAcquisitionGoal or state.quests.done[quest.id] then return false,"이미 끝났거나 존재하지 않는 목표예요" end
		local ok,reason=visible(state,quest)
		if not ok then return false,reason end
		local book=state.cardbook
		if book and book.owned and (book.owned[quest.battleCardRewardId] or 0)>0 then return false,"이미 보유한 카드예요" end
		for otherId in state.quests.active do
			local other=D.Quests.ById[otherId]
			if otherId~=quest.id and other and other.cardAcquisitionGoal and not other.cardAcquisitionPaused then return false,"진행 중인 카드 목표를 먼저 마치세요" end
		end
		return true
	end

	function handlers.TrackCardStory(state,p)
		local def=type(p)=="table" and type(p.questId)=="string" and D.Quests.ById[p.questId]
		if not def or not def.cardAcquisitionGoal or def.cardAcquisitionPaused or def.cardAcquisitionLegacy or state.quests.done[def.id] then return false,"지정할 수 없는 카드 목표예요" end
		local book=state.cardbook
		if book and book.owned and (book.owned[def.battleCardRewardId] or 0)>0 then return false,"이미 보유한 카드예요" end
		state.quests.cardTarget=def.id
		return true,"이야기 목표를 지정했어요"
	end


	-- Internal entry point, never invoked by a menu or offered as a remote. Each
	-- validated action binds a canonical quest type, port and prerequisites.
	local function readyForAction(state, quest, mode)
		if not quest or state.quests.done[quest.id] then return false, "이미 끝났거나 존재하지 않는 이야기예요" end
		if quest.portId and quest.portId~=state.portId then
			if not (mode=="card-voyage" and state.quests.active[quest.id]) then
				return false, "지정 항구에서 진행해 주세요"
			end
		end
		if (mode=="delivery" and quest.kind~="deliver")
			or (mode=="field" and (quest.kind~="discover_card" or not quest.exploreSite or quest.cardAcquisitionRegion))
			or (mode=="starter" and not quest.starterGiver)
			or (mode=="story-choice" and quest.kind~="choice")
			or ((mode=="card-voyage" or mode=="card-first") and not quest.cardAcquisitionRegion)
			or (mode=="duel" and (quest.kind~="duel_leader" or quest.cardAcquisitionRegion))
			or (mode=="war" and quest.kind~="war_clear")
			or (mode=="hunt" and (quest.kind~="win" or quest.cardAcquisitionRegion)) then
			return false, "이 이야기에서 할 수 있는 행동이 아니에요"
		end
		local ok,reason=visible(state,quest)
		if not ok then return false,reason end
		if quest.cardAcquisitionGoal and not state.quests.active[quest.id] then return cardGoalOffer(state,quest) end
		return true
	end
	local function beginAction(state,quest,mode)
		local ok,why=readyForAction(state,quest,mode)
		if not ok then return nil,why end
		if state.quests.active[quest.id] then return state.quests.active[quest.id] end
		local rec=acceptRecord(state,quest)
		rec.directMode=true
		return rec
	end
	-- Explicit authorisation/choice still lives in its real action; this legacy
	-- protocol cannot create progress, trigger dialogue, or change tracking.
	function handlers.Accept(_state,_p)
		return false,"퀘스트는 조건을 채우면 열려요. 이야기의 실제 행동을 진행해 주세요"
	end

	-- 이미 배치된 자리를 확인할 때도 실제 동료와 직책을 서버에서 다시 확인한다.
	local function confirmFirstStation(state, p)
		local id = "intro_tavern_2"
		local quest = D.Quests.ById[id]
		if type(p) ~= "table" or type(p.companionId) ~= "string" or type(p.station) ~= "string"
			or not D.Specialties.StationById[p.station] or (state.stations or {})[p.station] ~= p.companionId
			or not table.find(state.companions, p.companionId) then
			return false, "실제로 동료를 배치한 직책만 확인할 수 있어요"
		end
		local record,why=beginAction(state,quest,"starter")
		if not record then return false,why end
		record.delivered = 1
		return true, "선원 배치를 확인했어요"
	end
	handlers.ConfirmFirstStation = confirmFirstStation

	function handlers.TurnIn(state, p)
		local quest = type(p.questId) == "string" and D.Quests.ById[p.questId]
		local ok,reason=readyForAction(state,quest,"delivery")
		if not ok then return false,reason end
		local a=state.quests.active[quest.id]
		local amount=math.min(quest.amount-(a and a.delivered or 0),state.cargo[quest.goodId] or 0)
		if amount<=0 then return false,"납품할 물건이 없어요" end
		a=a or beginAction(state,quest,"delivery")
		if not a then return false,"지금 진행할 수 없는 납품이에요" end
		S.State.removeCargo(state,quest.goodId,amount)
		a.delivered+=amount
		return true,string.format("%s %d개 납품 (%d/%d)",D.Ports.Goods[quest.goodId].name,amount,a.delivered,quest.amount)
	end

	local function cardStep(state, id, step, expectedPort)
		local acq = D.Quests.CardAcquisition
		local quest = type(id) == "string" and D.Quests.ById[id]
		local route = quest and quest.cardAcquisitionRegion and acq.ByQuest[id]
		if not route or not D.CardBook.def(quest.battleCardRewardId) or state.quests.done[id]
			or not visible(state, quest) then return nil end
		local a = state.quests.active[id]
		local required = acq.step(route, step)
		local choice=route.choiceEventId and state.story[route.choiceEventId]
		local port=if expectedPort=="finish" then acq.finishPort(route,choice) elseif expectedPort=="ground" then acq.groundPort(route) elseif expectedPort=="cargo" then acq.cargoPort(route,choice) elseif expectedPort then route[expectedPort] else nil
		if expectedPort=="finish" and route.choiceEventId and not (choice and route.choicePorts and route.choicePorts[choice]) then return nil end
		if not a or required==nil or acq.progress(route,a)~=required or (expectedPort and (not port or state.portId~=port)) then return nil end
		return route, a
	end

	-- Check the explicit map route while the ship is still at the canonical origin.
	-- Commit it only when Sailing actually transfers the player to its relay.
	-- An ordinary sail, stale map marker, or failed departure does not select a goal.
	local function prepareCardVoyage(state,id,from,to)
		local q=type(id)=="string" and D.Quests.ById[id]
		local acquisition=D.Quests.CardAcquisition
		local r=q and acquisition.ByQuest[id]
		if not r or r.port~=from or r.relay~=to or state.portId~=from or state.quests.active[id]
			or acquisition.step(r,"Voyage")~=0 or not readyForAction(state,q,"card-voyage") then return nil end
		return q
	end
	local function recordCardVoyage(state, from, to, opened)
		if opened and not state.quests.active[opened.id] and not state.quests.done[opened.id] then
			acceptRecord(state,opened)
		end
		for id in state.quests.active do
			local route, a = cardStep(state, id, "Voyage", "relay")
			if route and route.port == from and route.relay == to then D.Quests.CardAcquisition.recordStep(route,a,"Voyage") end
		end
	end

	function handlers.CardAcquisitionDeliver(state, p)
		local route,a=cardStep(state,p.questId,"Cargo","cargo")
		if not route then
			local id=type(p.questId)=="string" and p.questId
			local q=id and D.Quests.ById[id]
			local acquisition=D.Quests.CardAcquisition
			local candidate=q and acquisition.ByQuest[id]
			if candidate and not state.quests.active[id] and candidate.port==state.portId and acquisition.cargoPort(candidate,nil)==state.portId
				and acquisition.step(candidate,"Cargo")==0 and readyForAction(state,q,"card-first") then
				if (state.cargo[candidate.good] or 0)<candidate.qty then return false,"지정한 화물이 모자라요" end
				a=beginAction(state,q,"card-first")
				if a then route=candidate end
			end
		end
		if not route then return false,"지정 항구의 현재 납품 단계가 아니에요" end
		if (state.cargo[route.good] or 0)<route.qty then return false,"지정한 화물이 모자라요" end
		S.State.removeCargo(state,route.good,route.qty)
		D.Quests.CardAcquisition.recordStep(route,a,"Cargo")
		return true, string.format("%s %d개 납품 완료", D.Ports.Goods[route.good].name, route.qty)
	end

	local function cardGroundRoute(state,questId,siteId)
		local route=cardStep(state,questId,"Ground","ground")
		if not route then
			local acquisition=D.Quests.CardAcquisition
			local q=type(questId)=="string" and D.Quests.ById[questId]
			local candidate=q and acquisition.ByQuest[questId]
			if candidate and acquisition.step(candidate,"Ground")==0 and candidate.site==siteId
				and not state.quests.active[questId] and acquisition.groundPort(candidate)==state.portId
				and readyForAction(state,q,"card-first") then route=candidate end
		end
		return route and route.site==siteId and route or nil
	end

	local function recordCardGround(state,questId,siteId)
		local route=cardGroundRoute(state,questId,siteId)
		local a=route and state.quests.active[questId]
		if route and not a then a=beginAction(state,D.Quests.ById[questId],"card-first") end
		if not route or not a then return false end
		local acquisition=D.Quests.CardAcquisition
		local recorded=acquisition.recordStep(route,a,"Ground")
		if recorded and route.key=="europe_quixote" and route.goal~=true then
			local q=D.Quests.ById[questId]
			if q then
				state._scenes=state._scenes or {}
				local turning=sceneMeta({kind="turning",name="풍차가 먼저 신호를 보냈다",
					text=acquisition.FeaturedStory.DonQuixote.Ground,npc="산초",summary=q.summary},q)
				turning.portId=state.portId -- Verified orchard stage occurs in Valencia, not the Barcelona request port.
				table.insert(state._scenes,turning)
			end
		end
		return recorded
	end

	local function cardChoiceReady(state,eid)
		local route=type(eid)=="string" and D.Quests.CardAcquisition.ChoiceByEvent[eid]
		if not route then return false end
		local verified=cardStep(state,route.id,"Choice","relay")
		return verified==route
	end

	local function recordCardChoice(state,eid)
		local route=D.Quests.CardAcquisition.ChoiceByEvent[eid]
		local choice=state.story[eid]
		if not route or not route.choicePorts or type(choice)~="number" or not route.choicePorts[choice]
			or not cardChoiceReady(state,eid) then return false end
		return D.Quests.CardAcquisition.recordStep(route,state.quests.active[route.id],"Choice")
	end

	local function cardNavalRoute(state, questId, huntKind)
		local route = cardStep(state, questId, "Naval", "relay")
		return route and route.hunt == huntKind and route or nil
	end

	local function recordCardNaval(state, pb)
		local route, a = cardStep(state, pb.cardAcquisitionId, "Naval", "relay")
		if not route or route.hunt ~= pb.huntKind or pb.winner ~= "a" then return false end
		if route.hunt == "smuggler" and pb.reason ~= "boarded" and pb.reason ~= "surrender" then return false end
		if route.hunt == "escort" and (not pb.escort or pb.escort.hull <= 0) then return false end
		return D.Quests.CardAcquisition.recordStep(route,a,"Naval")
	end

	local function storyOf(quest)
		local good = quest.goodId and D.Ports.Goods[quest.goodId]
		local port = quest.portId and D.Ports.Ports[quest.portId]
		return D.Quests.Story(quest, good and good.name, port and port.name)
	end

	local Chest=D.Quests.BattleChest
	local function queuedStoryBattleReward(state,source,cardId)
		if type(source)~="string" then return false end
		local region,tier=Chest.spec(D,state,source,cardId,false)
		if not region then return false end
		state.stats.storyBattleRewards=state.stats.storyBattleRewards or {}
		if not state.stats.storyBattleRewards[source] then
			state.stats.storyBattleRewards[source]={region=region,tier=tier}
		end
		return true
	end

	function handlers.OpenStoryBattleReward(state,p,ctx)
		if type(p)~="table" or type(p.source)~="string" then return false,"열 수 있는 이야기 상자가 없어요" end
		local source=p.source
		local collectionTier=Chest.collectionTier(source)
		if collectionTier and p.id==nil then
			local collectionRegion=Chest.collectionFaction(D,state)
			local taken=state.stats.knowledgeChestTaken or {}
			if not taken[source] then
				local min=D.Facilities.visitMinimum("scholar",state.portId)
				local dev=if min and min>1 then S.Village.portDev(state,state.portId) else nil
				if not D.Facilities.has("scholar",state.portId,S.Harbor.level(state),dev and dev.level) then
					return false,"서재에서 지식카드 기록을 보고하세요"
				end
				local progress=Chest.collectionProgress(D,state)[source]
				if not progress or progress.count<5 then return false,"같은 등급에서 서로 다른 분야 5장이 필요해요" end
				local pool,neutral=Chest.pool(D,collectionRegion)
				local ids=Chest.draw(pool,collectionTier,(ctx and ctx.rng) or math.random,neutral,S.Cardbook.get(state).owned)
				if not ids then return false,"상자 후보를 아직 구성할 수 없어요" end
				state.stats.knowledgeChestTaken=taken
				state.stats.storyBattleRewards=state.stats.storyBattleRewards or {}
				state.stats.storyBattleRewards[source]={region=collectionRegion,tier=collectionTier,ids=ids}
				taken[source]=table.clone(progress.ids)
			end
		end
		local rewards=state.stats.storyBattleRewards
		local saved=rewards and rewards[source]
		local region,tier=Chest.spec(D,state,source,if type(saved)=="string" then saved else nil,true)
		if not saved or not region then return false,"열 수 있는 이야기 상자가 없어요" end
		if type(saved)=="string" then
			saved={region=region,tier=tier}
			rewards[source]=saved
		end
		local book=S.Cardbook.get(state)
		local pool,neutral=Chest.pool(D,region)
		local function canAdd(id)
			local card=pool[id] and D.CardBook.def(id)
			return card and (book.owned[id] or 0)<(if card.maxCopies==1 then 1 else 9)
		end
		if p.id==nil then
			local rng=(ctx and ctx.rng) or math.random
			if not saved.ids then saved.ids=Chest.draw(pool,saved.tier or tier,rng,neutral,book.owned) end
			if not saved.ids then return false,"이 상자의 후보를 아직 구성할 수 없어요" end
			local highest=0
			for _,id in saved.ids do
				if canAdd(id) then return true,"후보 중 보유 한도에 여유 있는 카드 1장을 선택하세요" end
				highest=math.max(highest,pool[id] or 0)
			end
			-- Rebuild only when **every** saved choice is unusable; keep the original highest grade.
			local eligible={}
			for id,grade in pool do if canAdd(id) then eligible[id]=grade end end
			local replacement=if highest>0 then Chest.draw(eligible,saved.tier or tier,rng,neutral,book.owned,highest) else nil
			if replacement then saved.ids=replacement; return true,"받을 수 있는 후보를 다시 구성했어요" end
			return false,"받을 수 있는 후보가 없어요. 상자는 그대로 보관했어요"
		end
		if type(p.id)~="string" or not saved.ids or not table.find(saved.ids,p.id) then return false,"이 상자에 없는 후보예요" end
		if not canAdd(p.id) then return false,"이미 이 카드의 보유 한도예요. 상자는 그대로 보관했어요" end
		local card=D.CardBook.def(p.id)
		local before=book.owned[p.id] or 0
		if not D.CardBook.grant(book,p.id,1) or (book.owned[p.id] or 0)~=before+1 then
			return false,"카드를 지급하지 못했어요. 상자는 그대로 보관했어요"
		end
		book.lastGranted=p.id
		rewards[source]=nil
		return true,"배틀 카드 획득: "..card.name
	end

	local function payout(state: any, quest: any, label: string, msgs: {string})
		state.quests.active[quest.id] = nil
		state.quests.done[quest.id] = true
		if quest.courtLetter then state.story[quest.courtLetter.legacyId] = 1 end
		state.coins += quest.rewardCoins
		state.fame += quest.rewardFame
		table.insert(msgs, string.format("%s: %s (+%d코인, 명성 +%d)", label, quest.name, quest.rewardCoins, quest.rewardFame))
		local _,ending=storyOf(quest)
		local canonicalRoute=quest.cardAcquisitionRegion and D.Quests.CardAcquisition.ByQuest[quest.id]
		local answer=canonicalRoute and canonicalRoute.choiceEventId and state.story[canonicalRoute.choiceEventId]
		if answer and canonicalRoute.choiceAfter and canonicalRoute.choiceAfter[answer] then
			ending=canonicalRoute.choiceAfter[answer]
		end
		-- 실제 후속 색인과 선행·국가·선택 조건을 사용한다. 완료한 갈래는 다시 안내하지 않는다.
		local following = {}
		local giverNames = { board = "주점", battle = "전투 본부", market = "상인 길드", harbor = "항만청", diplomacy = "왕궁·외교", scholar = "학자", gwent = "카드 대결", explore = "탐험", tech = "연구소", status = "선장실", war = "함대전" }
		for _, nextId in D.Quests.Followups[quest.id] or {} do
			local follow = D.Quests.ById[nextId]
			if follow and not state.quests.done[nextId] then
				local checkState = state
				-- 다른 항구의 현장 의뢰는 현지 도착 시 기존 공개 조건으로 확인한다.
				if (follow.exploreSite or D.Quests.CardAcquisition.isPortRequest(follow)) and follow.portId and follow.portId~=state.portId then
					checkState = table.clone(state)
					checkState.portId = follow.portId
				end
				if visible(checkState, follow) then
					local parts = { follow.name }
					local person = follow.speaker or follow.guide
					if not person and follow.companionId then
						local companion = D.Specialties.CompanionById[follow.companionId]
						person = companion and companion.name
					end
					if person then table.insert(parts, "담당: " .. person) end
					local place = follow.portId and D.Ports.Ports[follow.portId]
					if place then table.insert(parts, "목적지: " .. place.name) end
					local facility = giverNames[follow.starterGiver]
					if facility then table.insert(parts, "의뢰처: " .. facility) end
					table.insert(parts, if state.quests.active[nextId] then "진행 중" elseif isAuto(follow) then "조건 달성 시 자동 기록" else "의뢰 확인")
					table.insert(following, table.concat(parts, " · "))
				end
			end
		end
		if quest.id=="q_card_continent_europe_quixote" then ending=D.Quests.CardAcquisition.FeaturedStory.DonQuixote.ending end
		if #following > 0 then
			ending ..= "\n연계 의뢰 안내\n" .. table.concat(following, "\n")
		end
		table.insert(msgs, "「" .. quest.name .. "」 " .. ending)
		-- [첫 카드] '첫 발견' 보상·일지는 유지하지만 자동 퀘스트 컷신을 재생하지 않는다.
		-- [도시 자동 이벤트] 자동 달성 퀘스트는 같은 방문에서 한 편만 연출한다.
		-- 플레이어가 수동으로 수행한 일반 의뢰 완료 장면은 종전처럼 모두 재생한다.
		local showScene = not quest.cardAcquisitionGoal and quest.id ~= "q_first_discovery" and (quest.starterGiver ~= nil or not AUTO_KINDS[quest.kind]
			or (state._autoEventPort ~= state.portId and not (state.history and state.history.pending)))
		if showScene then
			state._scenes = state._scenes or {}
			table.insert(state._scenes, sceneMeta({ kind = "end", name = quest.name, text = ending }, quest))
			if AUTO_KINDS[quest.kind] then state._autoEventPort = state.portId end
		end
		-- [보상 영수증] 지급 전후 직업 수치만 이번 응답에 전달한다. 저장 대상 아님.
		local receipt: { [string]: any } = { coins = quest.rewardCoins, fame = quest.rewardFame, showScene = showScene }
		if quest.rewardCareer then
			local before = state.careers[quest.rewardCareer]
			local beforeLevel, beforeXp = before.level, before.xp
			S.State.gainXp(state, quest.rewardCareer, quest.rewardXp, msgs)
			local after = state.careers[quest.rewardCareer]
			local xp = after.xp - beforeXp
			for level = beforeLevel, after.level - 1 do
				xp += D.Careers.xpForNext(level)
			end
			receipt.career = quest.rewardCareer
			receipt.xp = math.max(0, xp)
			receipt.beforeLevel, receipt.beforeXp = beforeLevel, beforeXp
			receipt.afterLevel, receipt.afterXp = after.level, after.xp
			receipt.beforeNextXp, receipt.afterNextXp = D.Careers.xpForNext(beforeLevel), D.Careers.xpForNext(after.level)
			receipt.maxLevel = D.Careers.MAX_LEVEL
		end
		if quest.starterGiver then
			local complete = true
			for _, starter in D.Quests.Quests do
				if starter.starterGiver and not state.quests.done[starter.id] then complete = false; break end
			end
			receipt.starterGraduation = if complete then "all" elseif quest.id == "intro_palace_2" then "basic" else nil
		end
		state._questRewards = state._questRewards or {}
		state._questRewards[quest.id] = receipt
		if quest.rewardCardId and (not quest.starterGiver or D.CardBook.isBasicReward(quest.rewardCardId)) then
			local granted = S.Discovery.grantCard(state, quest.rewardCardId, msgs, { method = "quest", questId = quest.id })
			if granted then
				local card = D.Cards.ById[quest.rewardCardId]
				receipt.discovery = { id = quest.rewardCardId, name = card.name }
			end
		end
		if quest.rewardPermit then
			-- [길드 허가증] 이 항구 특산품·명품 거래가 열린다
			state.stats.permits = state.stats.permits or {}
			local newlyGranted = not state.stats.permits[quest.rewardPermit]
			state.stats.permits[quest.rewardPermit] = true
			local port = D.Ports.Ports[quest.rewardPermit]
			if newlyGranted then receipt.permit = { name = port and port.name or quest.rewardPermit } end
			table.insert(msgs, string.format("📜 %s 길드 허가증을 받았다! 이제 특산품·명품을 살 수 있어요", port and port.name or quest.rewardPermit))
		end
		-- Authored side stories award a regional chest tier, not a named card.
		if quest.cardAcquisitionRegion and not quest.cardAcquisitionGoal
			and queuedStoryBattleReward(state,quest.id)
			and state.stats.storyBattleRewards and state.stats.storyBattleRewards[quest.id] then
			table.insert(msgs,"이야기 창에서 배틀 카드 상자를 열 수 있어요.")
		end
		-- 어려운 기술 퀘스트(연속 퀘스트·지식 이해)를 해내면 역사가 앞당겨진다
		if quest.after or quest.kind == "understand_card" or quest.kind == "understand" then
			S.Pace.addMsg(state, 5 + math.floor(quest.rewardFame / 10), msgs, "퀘스트 완수")
		end
	end

	local function claim(state, p, fromCourt)
		local quest = type(p.questId) == "string" and D.Quests.ById[p.questId]
		if not quest or state.quests.done[quest.id] then return false,"이미 끝났거나 존재하지 않는 이야기예요" end
		if quest.id==IND_ID then return false,"독립 기록은 공용 세계의 정본 결과로만 확인해요." end
		if quest.courtLetter then
			local offer = if fromCourt then S.Facility.courtLetter(state, quest, true) else nil
			if not offer or offer.phase ~= "report" then return false, "실제 현장 귀환을 확인한 뒤 왕궁에서 보고해 주세요" end
		elseif fromCourt then
			return false, "왕궁 서신 의뢰가 아니에요"
		end
		local allowed,reason=visible(state,quest)
		if not allowed then return false,reason end
		if quest.portId and quest.portId~=state.portId and not quest.cardAcquisitionRegion and (quest.kind=="deliver" or quest.exploreSite) then
			return false,"기록을 확인할 지정 항구에 들러 주세요"
		end
		if progressAny(state,quest)<quest.amount then return false,"아직 실제 조건을 채우지 못했어요" end
		if quest.cardAcquisitionRegion then
			local rules=D.Quests.CardAcquisition
			local route=rules.ByQuest[quest.id]
			local choice=route and route.choiceEventId and state.story[route.choiceEventId]
			if route and route.choiceEventId and not (route.choicePorts and choice and route.choicePorts[choice]) then
				return false,"결말에서 실제로 고른 기록이 먼저 필요해요"
			end
			local finish=rules.finishPort(route,choice)
			if not finish or state.portId~=finish then return false,"기록의 마지막 항구에서만 카드 보상을 받을 수 있어요" end
		end
		local msgs={}
		payout(state,quest,"퀘스트 완료",msgs)
		return true, table.concat(msgs, "\n")
	end

	function handlers.Claim(state, p) return claim(state, p, false) end
	function handlers.CourtReport(state, p) return claim(state, p, true) end

	local function courtGround(state, id, siteId, allowNew)
		local quest = type(id) == "string" and D.Quests.ById[id]
		if not quest or not quest.courtLetter or state.quests.done[id] or state.portId ~= quest.portId or quest.exploreSite ~= siteId then return false end
		local a = state.quests.active[id]
		if a then return a.delivered < quest.amount end
		if not allowNew then return false end
		-- 희귀 왕궁 의뢰는 일반 의뢰 한도와 분리하되 동시에 하나의 실제 현장만 진행한다.
		for activeId in state.quests.active do
			local active = D.Quests.ById[activeId]
			if active and active.courtLetter then return false end
		end
		local letter = S.Facility.courtLetter(state, quest, true)
		return letter ~= nil and letter.phase == "letter"
	end

	local function startCourtGround(state, id, siteId)
		if not courtGround(state, id, siteId, true) then return false, false end
		if state.quests.active[id] then return true, false end
		acceptRecord(state, D.Quests.ById[id]) -- 실제 첫 현장 체크포인트를 통과한 뒤에만 일지를 만든다.
		return true, true
	end

	local function recordCourtGround(state, id, siteId)
		if not courtGround(state, id, siteId) then return false end
		state.quests.active[id].delivered = D.Quests.ById[id].amount
		return true
	end

	local ACTIONS = {
		Sail={visit=true,people=true,discover=true,era=true,dividend=true,starter_fame=true,chronicle=true},
		Explore={discover=true,discover_card=true,field=true,starter_explore=true,starter_streak=true,starter_mastery=true},
		FieldPracticeCommit={starter_streak=true,starter_mastery=true},
		ReportKnowledge={understand=true,understand_card=true,port_tech=true,starter_fame=true},
		StudyKnowledgeCard={discover=true,discover_card=true,field=true,port_tech=true,starter_fame=true},
		HistoryChoose={history=true,discover=true,discover_card=true,field=true,starter_fame=true},
		PlayStory={discover=true,discover_card=true,field=true,starter_fame=true},
		PeopleTalk={people_talk=true,people=true}, PeopleClaim={people=true,discover=true,field=true},
		Visit={people=true,discover=true,field=true}, OrderPatrol={order_patrol=true,starter_fame=true},
		Research={research=true,starter_research=true}, Present={present=true,port_tech=true},
		Expo={expo=true,port_tech=true}, JointPresent={joint=true,port_tech=true}, BuildLandmark={landmark=true},
		Launch={launch=true}, StockBuy={stock=true}, StockSell={stock=true,dividend=true},
		WriteDraft={chronicle=true,chron_draft=true}, PublishPaper={chron_paper=true},
		Buy={starter_cargo=true}, Sell={starter_profit=true}, BuySupplies={starter_supply=true},
		Recruit={starter_crew=true}, IntroCompanion={starter_crew=true}, Station={starter_support=true,starter_station=true},
		ConfirmFirstStation={starter_station=true}, AutoStations={starter_support=true},
		Repair={starter_repair=true}, BuyPlating={starter_plating=true}, BuyCannon={starter_cannon=true},
		ToggleGear={starter_gear=true}, Deposit={starter_deposit=true}, Audience={starter_title=true},
		CardStarterLoanReview={starter_deck=true}, CardPractice={starter_practice=true},
		HagglePlay={starter_event=true}, TurnInContract={starter_event=true},
		CardDuelEnd={duel_leader=true,starter_event=true},
		ResolveBattle={win=true,war_clear=true,starter_war=true,starter_fame=true}, 
		StoryChoose={choice=true}, TurnIn={deliver=true}
	}
	-- Snapshot only quests that were open BEFORE a genuine matching action.
	-- New eligibility after a report never completes another chapter in the same tick.
	local function actionEvidence(state,action)
		local kinds=ACTIONS[action]
		if not kinds then return nil end
		local evidence={}
		for _,quest in D.Quests.Quests do
			if kinds[quest.kind] and not quest.courtLetter and not quest.cardAcquisitionRegion and not state.quests.done[quest.id] and visible(state,quest)
				and (not quest.portId or quest.portId==state.portId or action=="Sail" and quest.kind=="visit") then
				evidence[quest.id]=progressAny(state,quest)
			end
		end
		return evidence
	end

	-- Only the assigned activity may move an already-open story. This never
	-- scans for rewards on an ordinary UI request and never consumes new cargo.
	local function autoReport(state,msgs,action,before)
		if type(before)~="table" or ACTIONS[action]==nil then return 0 end
		local reported=0
		for _,quest in D.Quests.Quests do
			local old=before[quest.id]
			if old~=nil and not quest.courtLetter and not state.quests.done[quest.id] and visible(state,quest)
				and (not quest.portId or quest.portId==state.portId)
				and progressAny(state,quest)>=quest.amount and progressAny(state,quest)>old then
				payout(state,quest,if isAuto(quest) then "일지 기록 완료" else "의뢰 완료",msgs)
				reported+=1
			end
		end
		return reported
	end

	-- 일지에 새 퀘스트를 자동으로 올린다: 소문을 듣거나 사람을 만나 이야기하면 시작된다 (수락 단계 없음).
	-- personId: 방금 이야기한 동료 id (그 동료의 전용 퀘스트가 먼저 열린다)
	local function offer(state, msgs, how, personId)
		local pick = nil
		for _, quest in D.Quests.Quests do
			if not state.quests.done[quest.id] and not state.quests.active[quest.id] and not quest.starterGiver and not D.Quests.CardAcquisition.isPortRequest(quest) and not (state.storySeen or {})["quest_lead:"..quest.id] and not isAuto(quest) and visible(state,quest)
				and not quest.courtLetter and (quest.kind ~= "deliver" or quest.portId == state.portId) then
				if quest.companionId then
					if quest.companionId == personId then
						pick = quest
						break
					end
				elseif not pick then
					pick = quest
				end
			end
		end
		if not pick then
			return nil
		end
		state.storySeen=state.storySeen or {}
		state.storySeen["quest_lead:"..pick.id]=true
		local hook=storyOf(pick)
		state._scenes = state._scenes or {}
		table.insert(state._scenes, sceneMeta({ kind = "start", name = pick.name, text = hook, summary = pick.summary }, pick))
		table.insert(msgs, string.format("%s — 일지에 새 이야기가 적혔다: 「%s」\n%s\n(%s)", how, pick.name, hook, pick.summary))
		return pick
	end

	-- 항구에 도착하면: 주점 소문이 돌고(가끔), 얽힌 인물이 있으면 이야기가 시작된다.
	local function arrivalHooks(state, msgs)
		if state._hookPort == state.portId then
			return
		end
		local first = state._hookPort == nil
		state._hookPort = state.portId
		-- [방문 주기] 항구가 바뀐 경우에만 자동 연출 한도를 초기화한다.
		-- 잠시 떠났다가 같은 항구로 돌아오는 정상 방문도 새 방문으로 처리한다.
		state._autoEventPort = nil
		if first then
			return
		end
		-- [도시 자동 사건] 역사 사건·우연한 의뢰·관찰·인물 방문 중 이번 항구에서 하나만 자연 발동한다.
		-- 이야기 듣기·의뢰 수락처럼 플레이어가 직접 누른 액션은 기존 흐름을 유지한다.
		-- 기록/보상은 선택된 사건의 기존 함수만 처리하며, 밀린 사건을 완료 처리하지 않는다.
		if S.History and S.History.tick(state) then
			return
		end
		-- [10대 항로] 해당 항구에서 첫 번째로 마주친 중요한 지역 단서만 이야기 장면을 연다.
		-- 별도 보상/진행도는 만들지 않으며, 기존 storySeen 저장으로 중복 연출을 막는다.
		for _, quest in D.Quests.Quests do
			if quest.routeId and quest.portId == state.portId and not state.quests.done[quest.id]
				and visible(state, quest)
				and not state.storySeen["route_clue:" .. quest.id] then
				state.storySeen["route_clue:" .. quest.id] = true
				state._scenes = state._scenes or {}
				local source = quest.leadSource or "현지 제보"
				local detail = storyOf(quest)
				table.insert(state._scenes, sceneMeta({
					kind = "start", name = quest.name .. " · " .. source,
					text = source .. ": " .. detail, summary = quest.summary,
				}, quest))
				table.insert(msgs, string.format("%s에서 %s 단서를 확인했다: %s", D.Ports.Ports[state.portId].name, source, quest.name))
				state._autoEventPort = state.portId
				return
			end
		end
		-- 항구와 날짜로 정해지는 기존 확률(70%): 같은 도착이면 같은 소문
		local h = 0
		for i = 1, #state.portId do
			h += string.byte(state.portId, i) * i
		end
		if (h + state.day * 7) % 10 < 7 then
			local offered = offer(state, msgs, "주점에서 소문을 들었다")
			if offered then
				state._autoEventPort = state.portId
				return
			end
		end
		if S.Chronicle and S.Chronicle.arrive(state, msgs) then
			state._autoEventPort = state.portId
			return
		end
		if S.Story and S.Story.autoTrigger then
			S.Story.autoTrigger(state, msgs)
			if state.autoStory then state._autoEventPort = state.portId end
		end
	end

	-- 항구에 도착하면 받아 둔 납품 퀘스트의 물건을 자동으로 넘긴다. 조건을 채운 퀘스트는 알려 준다.
	local function autoDeliver(state, msgs)
		arrivalHooks(state, msgs)
		for _, quest in D.Quests.Quests do
			local a = state.quests.active[quest.id]
			if a and not a.directMode and not state.quests.done[quest.id] and quest.kind == "deliver" and quest.portId == state.portId and a.delivered < quest.amount
				and (not quest.chapter or visible(state, quest)) then
				local amount = math.min(quest.amount - a.delivered, state.cargo[quest.goodId] or 0)
				if amount > 0 then
					S.State.removeCargo(state, quest.goodId, amount)
					a.delivered += amount
					table.insert(msgs, string.format("퀘스트 납품: %s %d개 (%d/%d)", D.Ports.Goods[quest.goodId].name, amount, a.delivered, quest.amount))
				end
			end
		end
		for _, quest in D.Quests.Quests do
			local a = state.quests.active[quest.id]
			if a and not state.quests.done[quest.id] and not a.notified and progress(state, quest) >= quest.amount
				and (not quest.chapter or visible(state, quest)) then
				a.notified = true
				table.insert(msgs, "일지: 조건을 채웠다 — " .. quest.name)
			end
		end
	end

	-- [이야기 선택] kind "choice" 퀘스트에서 선택지를 고른다. 완료·보상은 기존 자동 정산이 처리한다.
	function handlers.StoryChoose(state: any, p: any): (boolean, string)
		local quest = type(p) == "table" and type(p.questId) == "string" and D.Quests.ById[p.questId]
		if quest then
			if state.quests.done[quest.id] then return false, "이미 완료한 퀘스트예요" end
			if quest.chapter then
				local allowed, reason = visible(state, quest)
				if not allowed then return false, reason end
			end
		end
		local existing=quest and state.quests.active[quest.id]
		local rec,why=beginAction(state,quest,"story-choice")
		if not rec then return false,why end
		local ok,msg=D.Quests.Kit.choose(state,quest,type(p)=="table" and p.value or nil)
		if not ok and not existing then state.quests.active[quest.id]=nil end
		return ok,msg
	end

	-- Only Discovery's server-owned field run may submit the meeting's physical place and original evidence.
	local function recordCompanionField(state,id,siteId,cardId)
		local arc=D.Quests.CardAcquisition.CompanionJoinByQuest[id]
		local q=arc and D.Quests.ById[id]
		if not q or state.quests.done[id] or state.portId~=arc.home or not state.story[arc.scene]
			or q.portId~=state.portId or q.exploreSite~=siteId or q.cardId~=cardId or not state.discovered[cardId] then return false end
		local a=beginAction(state,q,"field")
		if not a then return false end
		a.delivered=1
		return true
	end

	-- CardDuelEnd calls this only after it has consumed and replay-validated the exact server duel.
	local function recordCardAcquisitionWin(state, foe)
		local route,active=cardStep(state,foe and foe.questId,"Duel","finish")
		if not route or foe.leader ~= route.leader or foe.faction ~= (route.duelFaction or route.region) then return false end
		return D.Quests.CardAcquisition.recordStep(route,active,"Duel")
	end

	return { handlers = handlers, readyForAction=readyForAction, beginAction=beginAction, actionEvidence=actionEvidence, prepareCardVoyage=prepareCardVoyage, recordCompanionField=recordCompanionField, queueStoryBattleReward=queuedStoryBattleReward, cardGoalOffer=cardGoalOffer, discoveryClueMet = discoveryClueMet, recordCardAcquisitionWin = recordCardAcquisitionWin,
		recordCardVoyage = recordCardVoyage, cardGroundRoute = cardGroundRoute, recordCardGround = recordCardGround,
		courtGround=courtGround,startCourtGround=startCourtGround,recordCourtGround=recordCourtGround,
		newSpainIndependenceJournal=newSpainIndependenceJournal,newSpainIndependenceProof=newSpainIndependenceProof,
		cardChoiceReady=cardChoiceReady,recordCardChoice=recordCardChoice,cardNavalRoute = cardNavalRoute, recordCardNaval = recordCardNaval, storyOf = storyOf, offer = offer, progress = progress, visible = visible, autoDeliver = autoDeliver, autoReport = autoReport, isAuto = isAuto, progressAny = progressAny, confirmFirstStation = confirmFirstStation }
end

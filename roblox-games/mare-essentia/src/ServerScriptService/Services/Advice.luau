--!nonstrict
-- 동료 조언: 지금 상황(선체·보급·선원·자리·교역·탐험·직업)과 게임 초반 안내를 동료의 말로 들려준다.
-- 조언은 순서(priority)대로 상위 몇 개만 화면에 보이고, action 은 눌렀을 때 열 화면이다.
-- 새 조언은 아래 add(...) 한 줄을 더하면 된다.
return function(D, S)
	local A = { handlers = {} }
	local Sp = D.Specialties

	-- 주제별로 말해 줄 동료의 자리: 그 자리에 앉은 동료가 말하고, 없으면 아무 동료, 그것도 없으면 늙은 항해사
	local TOPIC_SEAT = { ship = "boatswain", crew = "boatswain", cargo = "mate", trade = "mate", medical = "surgeon", gun = "gunner", knowledge = "scholar", route = "helm", guide = "helm" }
	local DEFAULT_WHO = { id = nil, name = "늙은 항해사 베르나르", role = "항해사" }

	-- 전문 분야 조언(자기 자리가 따로 있는 주제): 그 자리 동료가 말한다
	local SPECIALIST = { ship = true, crew = true, medical = true, gun = true, knowledge = true }

	-- 누가 말하나: 전문 분야는 그 자리 동료, 그 밖의 모든 조언과 메뉴 안내는 부선장 자리 동료.
	-- 부선장 자리가 비어 있는(초반) 동안은 첫 동료가 조언자 역할을 맡는다.
	local function speaker(state, topic)
		local id
		if SPECIALIST[topic] then
			id = state.stations[TOPIC_SEAT[topic] or "helm"]
		end
		id = id or state.stations.mate or state.companions[1]
		local c = id and Sp.CompanionById[id]
		if c then
			return { id = c.id, name = c.name, role = c.role or "동료" }
		end
		return DEFAULT_WHO
	end

	-- 초반 안내 단계: done(state) 가 참이면 자동으로 끝난 것으로 본다. 사용자가 "알겠어요"를 눌러도 끝난다.
	local GUIDE = {
		{ id = "g_trade", topic = "trade", tab = "trade", label = "교역소로",
			text = "먼저 장사부터 배워요. 교역소에서 이 항구 특산품(싼 물건)을 사서 배에 실으세요. 그걸 다른 항구에 비싸게 팔면 이익이 남아요.",
			done = function(state) return S.State.cargoUsed(state) > 0 or S.State.countVisited(state) >= 2 end },
		{ id = "g_route", topic = "route", tab = "route", label = "항만청으로",
			text = "이제 항만청에서 다른 항구를 골라 출항하세요. 화물과 보급품을 확인하고 가까운 항구부터 가면 안전해요.",
			done = function(state) return S.State.countVisited(state) >= 2 end },
		{ id = "g_sell", topic = "trade", tab = "trade", label = "교역소로",
			text = "새 항구에 도착했어요. 교역소에서 시세가 높은 물건을 팔아 보세요. 산 값보다 비싸면 이익이에요.",
			done = function(state) return S.State.countVisited(state) >= 2 and S.State.cargoUsed(state) == 0 end },
		{ id = "g_explore", topic = "knowledge", tab = "explore", label = "탐험하러",
			text = "항구 근처 탐험 지점에서 도감 카드를 모을 수 있어요. 카드를 모으면 직업이 생기고 카드 배틀도 강해져요.",
			done = function(state) return next(state.discovered) ~= nil end },
		{ id = "g_quest", topic = "guide", tab = "board", label = "주점으로",
			text = "주점에서 소문을 듣거나 술을 사 주면 일감을 받아요. 둘 중 하나를 골라 맡으면 되고, 실패해도 명성은 안 떨어져요. 구석의 수상한 손님은 어렵지만 보상이 커요 (실패하면 명성 하락).",
			done = function(state) return (state.tavernQ and state.tavernQ.active ~= nil) or next(state.quests.active) ~= nil or next(state.quests.done) ~= nil end },
		{ id = "g_tech", topic = "knowledge", tab = "scholar", label = "학자에게",
			text = "학자를 찾아 발견한 카드를 보고하면 그 지식을 이해하게 돼요. 이해한 지식은 항해 속도와 교역에 실제로 도움이 돼요.",
			done = function(state) return D.KnowledgeTree.understoodCount(state) >= 1 end },
		{ id = "g_crew", topic = "ship", tab = "crew", label = "선장실로",
			text = "동료는 직책에 맞는 자리에 앉아야 효과가 커요. 선장실에서 추천 직책을 확인하고 배치해 보세요.",
			done = function(state)
				for station, id in state.stations or {} do
					if Sp.CompanionStation[id] == station and table.find(state.companions, id) then return true end
				end
				return state.quests.done.intro_support_1 == true
			end },
		{ id = "g_deck", topic = "guide", tab = "gwent", label = "덱 짜러 가기",
			text = "입문 의뢰에서 연습용 대여 덱을 확인해요. 빌린 카드는 소장하거나 내 덱으로 저장하지 않아요.",
			done = function(state)
				return state.quests.done.intro_card_1 == true or (state.cardbook and type(state.cardbook.deck) == "table" and #state.cardbook.deck > 0)
			end },
		{ id = "g_cards", topic = "guide", tab = "gwent", label = "카드 배틀로",
			text = "주점 카드 연습전에서 세 판 중 두 판을 이기는 방법을 익혀요. 연습전을 이긴 다음에는 일반 카드 대결에 도전해 보세요.",
			done = function(state) return state.quests.done.intro_card_2 == true or (state.cardbook and state.cardbook.practiceDone == true) end },
		{ id = "g_duel", topic = "guide", tab = "gwent", label = "일반 카드 대결로",
			text = "첫 실전 승리 의뢰를 수락하면 입문 대결을 할 수 있어요. 소장 덱이 아직 없다면 이 의뢰에서만 빌려 쓸 수 있어요.",
			done = function(state)
				local active = state.quests.active.intro_card_3
				return state.quests.done.intro_card_3 == true or (active and (active.delivered or 0) >= 1)
					or (state.cardbook and (state.cardbook.duelWins or 0) > 0)
			end },
	}

	local function hullRatio(state)
		local def = S.State.shipDef(state)
		local cur, max = state.ship.hull, def.hull
		for _, f in state.fleet do
			cur += f.hull
			max += D.Ships.Ships[f.id].hull
		end
		return cur / math.max(1, max), state.ship.hull / math.max(1, def.hull)
	end

	-- 지금 상황에서 줄 조언 목록 (priority 큰 순)
	function A.list(state)
		local out = {}
		local port = D.Ports.Ports[state.portId]
		local hasYard = port and port.shipyard
		local function add(id, priority, topic, text, tab, label, dismissable)
			if state.advDone[id] then
				return
			end
			table.insert(out, { id = id, priority = priority, who = speaker(state, topic), text = text, tab = tab, label = label, dismissable = dismissable == true })
		end
		-- [건축 시뮬] 완공 알림(한 번) · 공사 중 진행 상황
		local done = D.PortBuildings.Projects.popFinished(state)
		if done then
			local portName = D.Ports.Ports[done.port] and D.Ports.Ports[done.port].name or done.port
			table.insert(out, { id = "build_done_" .. done.port .. "_" .. done.chain .. "_" .. done.done, priority = 95, who = speaker(state, "build"),
				text = string.format("%s의 %s 완공! 비계를 걷고 주민들이 모여 축하하고 있어요.", portName, done.name), tab = "trade", label = "확인", dismissable = true })
		end
		for _, pr in D.PortBuildings.Projects.active(state, state.portId) do
			table.insert(out, { id = "build_wip_" .. pr.chain, priority = if pr.paused then 70 else 40, who = speaker(state, "build"),
				text = if pr.paused then string.format("%s 공사가 멈췄어요: %s. 일꾼들이 빈손으로 기다리고 있어요. 위기가 지나면 다시 시작돼요.", pr.name, pr.paused)
					else string.format("%s 공사 중 (%d%%, %d일 남음). 목수와 석공이 일하고 있어요.", pr.name, math.floor(pr.progress * 100), pr.left),
				tab = "trade", label = "보기", dismissable = true })
			break
		end
		-- [이야기 인물 말풍선] 진행 중인 이야기 퀘스트의 인물이 동료 대신 한마디 한다.
		local storyLine = D.Quests.Kit.speakerLine(state, D.Quests.Quests)
		if storyLine and not state.advDone["story_" .. storyLine.id] then
			table.insert(out, { id = "story_" .. storyLine.id, priority = 90, who = { id = nil, name = storyLine.name, role = storyLine.role }, text = storyLine.text, tab = "quest", label = "일지 보기", dismissable = true })
		end

		-- 선체
		local fleetRatio, flagshipRatio = hullRatio(state)
		local hr = math.min(fleetRatio, flagshipRatio)
		local pct = math.floor(hr * 100 + 0.5)
		local hullName = if flagshipRatio <= fleetRatio then "기함 선체" else "선단 전체 선체"
		local flagshipPct = math.floor(flagshipRatio * 100 + 0.5)
		if hr < 0.5 then
			if hasYard then
				add("hull_low", 120, "ship", string.format("선장님, %s가 %d%%밖에 안 남았어요! 이대로 출항하면 위험해요. 조선소에서 수리하죠.", hullName, pct), "yard", "조선소로 가서 수리")
			else
				add("hull_low_far", 115, "ship", string.format("%s가 %d%%예요. 이 항구에는 조선소가 없어서 응급 수리(선체 60%%까지)만 돼요. 가까운 조선소로 가서 마저 고치죠.", hullName, pct), "yard", "수리 방법 보기")
			end
		elseif hr < 0.8 and hasYard then
			add("hull_mid", 60, "ship", string.format("%s가 %d%%예요. 여기 조선소에 온 김에 손봐 두면 어떨까요?", hullName, pct), "yard", "조선소로")
		end
		-- 보급·선원
		if state.ship.supplies <= 8 then
			add("supplies_low", 119, "crew", string.format("보급품이 %d개밖에 안 남았어요. 이 항구에서도 보급할 수 있어요. 출항 전에 채워 두죠.", state.ship.supplies), "yard", "보급품 구매")
		end
		local def = S.State.shipDef(state)
		if state.ship.crew < math.floor(def.crew * 0.5) then
			add("crew_low", 118, "crew", string.format("선원이 %d명뿐이에요. 이 항구에서도 선원을 고용할 수 있어요. 출항 전에 충원하죠.", state.ship.crew), "yard", "선원 고용")
		end
		-- 동료 자리
		if #state.companions > 0 then
			local empty, mismatch = 0, 0
			for _, st in Sp.Stations do
				local who = state.stations[st.id]
				if who == nil then
					empty += 1
				elseif Sp.CompanionStation[who] ~= st.id then
					mismatch += 1
				end
			end
			if empty > 0 and #state.companions > (#Sp.Stations - empty) then
				add("seat_empty", 55, "ship", "앉을 자리를 못 찾은 동료가 있어요. 선장실에서 자리를 정해 주세요.", "crew", "선장실로")
			elseif mismatch > 0 then
				add("seat_mismatch", 40, "ship", "직책에 안 맞는 자리에 앉은 동료가 있어요. 선장실에서 추천 직책과 현재 배치를 비교해 보세요.", "crew", "자동 배치하러")
			end
		end
		-- 화물
		if S.State.cargoUsed(state) >= S.State.cargoCapacityFor(state, def) and S.State.cargoUsed(state) > 0 then
			add("cargo_full", 50, "cargo", "화물칸이 가득 찼어요. 교역소에서 팔아 이익을 남겨 보죠.", "trade", "교역소로")
		end
		-- 직업
		if not state.specialty and state.day >= 5 then
			add("no_job", 45, "knowledge", "아직 직업이 없네요. 카드를 3장 모으면 그 계열 직업이 자동으로 정해지고, 직접 고를 수도 있어요.", "status", "직업 보기", true)
		end
		-- 돈이 남을 때
		if state.coins >= 4000 and (D.Ships.Ships[state.ship.id].class or 1) <= 1 and port and port.shipyard then
			add("rich", 30, "ship", "코인이 넉넉해요. 더 큰 배로 바꾸거나 대포를 손볼 때가 된 것 같아요.", "yard", "조선소로", true)
		end
		-- 진행 중인 의뢰
		if next(state.quests.active) ~= nil then
			add("quest_open", 25, "guide", "일지에 진행 중인 의뢰가 있어요. 조건을 확인해 볼까요?", "quest", "일지 보기", true)
		end

		-- 길잡이: 지금 무엇을 하면 좋을지 방향을 짚어 준다 (부선장 자리 동료가 말한다)
		do
			local tq = state.tavernQ or {}
			local discovered, understood = 0, D.KnowledgeTree.understoodCount(state)
			for _ in state.discovered do
				discovered += 1
			end
			if discovered > understood then
				add("dir_report", 36, "guide", string.format("발견만 한 카드가 %d장 있어요. 학자에게 보고하면 이해한 지식이 되어 항해와 교역에 도움이 돼요.", discovered - understood), "scholar", "학자에게", false)
			end
			if not tq.active and next(state.quests.active) == nil and state.day >= 3 then
				add("dir_tavern", 34, "guide", "지금 맡은 일이 없어요. 주점에서 소문을 듣거나 술을 사 주고 일감을 받아 보죠. 실패해도 명성은 그대로예요.", "board", "주점으로", false)
			end
			if state.specialty then
				add("dir_career", 28, "guide", "직업을 키우려면 그 계열 카드를 더 모으고 관련 의뢰를 끝내는 게 빨라요. 일지에서 진행도를 확인해 봐요.", "quest", "일지 보기", false)
			end
			if discovered < 8 and state.day >= 10 then
				add("dir_explore", 27, "guide", "도감이 아직 얇아요. 항구 근처 탐험에서 카드를 모으면 직업과 카드 배틀이 함께 풀려요.", "explore", "탐험하러", false)
			end
			if (state.stats.battlesWon or 0) < 3 and state.day >= 15 then
				add("dir_battle", 26, "guide", "명성과 보상을 빨리 쌓으려면 해전도 도움이 돼요. 선체를 고친 뒤 전투 본부에서 의뢰를 받아 보죠.", "battle", "전투 본부로", false)
			end
			if state.fame >= 60 and state.coins >= 2000 then
				add("dir_far", 24, "guide", "명성도 코인도 넉넉해졌어요. 이제 더 먼 바다의 항구로 나가 새로운 특산품과 의뢰를 만나 볼 때예요.", "route", "항로 보기", false)
			end
		end

		if S.ScholarMail and S.ScholarMail.firstUnread(state) then
			add("g_scholar_mail", 110, "guide", "학자가 첫 연구 의뢰를 편지로 보냈어요. 연구 이야기가 열렸어요. 편지에서 내용을 읽고 적힌 항구의 학자를 만나세요.", "market", "연구 서신", true)
		end

		-- 초반 안내: 아직 안 끝난 첫 단계 하나만 보여 준다 (하루 120일 안에서만)
		if state.day < 200 then
			for i, g in GUIDE do
				if not state.advDone[g.id] and not g.done(state) then
					local text, tab, label = g.text, g.tab, g.label
					-- 영입 전에는 배치 화면만 열어도 진행할 수 없으므로 실제 영입 메뉴를 안내한다.
					if g.id == "g_crew" and #state.companions == 0 then
						text, tab, label = "아직 배치할 동료가 없어요. 주점에서 동료를 영입한 뒤 선장실에서 추천 직책에 배치하세요.", "recruit", "동료 영입"
					end
					add(g.id, 118 - i, g.topic, string.format("[길잡이 %d/%d] %s", i, #GUIDE, text), tab, label, true)
					break
				end
			end
		end

		-- [시설별 조언] 전체 화면에 공통 경고 하나만 보여 주지 않고 실제 방문한 메뉴에서
		-- 관련 직책의 동료가 조언하도록 교역·조선소·항해·전투·연구 주제를 구분한다.
		local special = port and port.produces and port.produces[1]
		local product = special and D.Ports.Goods[special]
		if special and product then
			add("menu_trade", 20, "trade", string.format("%s의 특산품 '%s'부터 시세를 비교하세요. 매입가와 다른 항구의 매도가 차이를 확인한 뒤 화물칸에 맞게 실으세요.",
				port.name or "현재 항구", product.name or special), "trade", "교역 장부")
		else
			add("menu_trade", 20, "trade", "교역소에서 가격과 보유 화물을 비교하고, 다음 항구의 수요가 높은 물건을 골라 보세요.", "trade", "교역 장부")
		end
		if hasYard then
			add("menu_yard", 20, "ship", string.format("지금 기함 선체는 %d%%입니다. 조선소에서 수리 비용·승조원·보급품과 새 선박의 화물칸을 비교해 보세요.", flagshipPct), "yard", "기함·정비 보기")
		else
			add("menu_yard", 20, "ship", "이 항구에는 조선소가 없어요. 인근 조선항을 확인하고 기함 수리와 다음 배의 성능을 비교하세요.", "yard", "조선항 찾기")
		end
		add("menu_route", 18, "route", string.format("현재 보급품은 %d개입니다. 목적지까지 걸리는 날짜와 해역 위험을 살핀 뒤 출항하세요.", state.ship.supplies), "route", "항로 살펴보기")
		add("menu_battle", 17, "gun", "전투 전에 선체와 대포, 덱을 확인하세요. 준비가 부족하면 먼저 수리하고 가까운 해역의 적부터 만나 보세요.", "battle", "전투 준비")
		add("menu_scholar", 17, "knowledge", "탐험에서 발견한 지식은 학자에게 보고해 이해한 지식으로 바꾸세요. 연구와 항해에 도움이 됩니다.", "scholar", "지식 보고")

		table.sort(out, function(a, b)
			return a.priority > b.priority
		end)
		return out
	end

	function A.handlers.AdviceDone(state, p)
		local id = type(p) == "table" and p.id
		if type(id) ~= "string" or #id > 40 then
			return false, "잘못된 요청"
		end
		state.advDone[id] = true
		return true, ""
	end

	A.GUIDE = GUIDE
	return A
end

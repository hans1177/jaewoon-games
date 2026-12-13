--!nonstrict
-- 이야기 이벤트: 조건을 만족한 항구에서 한 번씩 볼 수 있고, 선택에 따라 보상을 받는다.

return function(D, S)
	local handlers = {}

	-- 지금 볼 수 있는 이벤트인가? 아니면 이유(문자열)를 돌려준다.
	local function blockReason(state, e)
		if state.story[e.id] then
			return "이미 본 이야기"
		end
		-- 이전 완료 저장은 유지하되, 미완료의 옛 대사 보상은 임무 완료로 이전했다.
		if e.id=="royal_1" then return "코펜하겐 왕궁의 봉인 서신에서 확인해 주세요" end
		if e.cardRouteChoice and (not S.Quest.cardChoiceReady or not S.Quest.cardChoiceReady(state,e.id)) then
			return "이야기에 필요한 현장 확인을 먼저 끝내세요."
		end
		if e.nation and e.nation ~= state.nationId then
			return "다른 주인공의 이야기"
		end
		if D.PortEras.homeOf(e.portId, S.State.year(state)) ~= state.portId then
			return "다른 항구"
		end
		if e.minFame and state.fame < e.minFame then
			return string.format("명성 %d 필요", e.minFame)
		end
		if e.minYear and S.State.year(state) < e.minYear then
			return string.format("%d년부터", e.minYear)
		end
		for _, r in e.requires or {} do
			local seen = state.story[r.id]
			if not seen or (r.choice and seen ~= r.choice) then
				return "아직 때가 아니에요"
			end
		end
		if e.id=="lc_4" and state.stats.lostChartVersion==2 and not state.quests.done.q_lost_chart_house then
			return "먼저 폼페이 발굴지의 서재 기록을 확인해 주세요"
		end
		for _, cardId in e.requiresCards or {} do
			if not state.discovered[cardId] then
				return "필요한 카드가 없어요"
			end
		end
		return nil
	end

	function handlers.PlayStory(state, p)
		local e = type(p.eventId) == "string" and D.Story.ById[p.eventId]
		if not e then
			return false, "잘못된 요청"
		end
		local reason = blockReason(state, e)
		if reason then
			return false, reason
		end
		local choice = type(p.choice) == "number" and e.choices[math.floor(p.choice)]
		if not choice then
			return false, "잘못된 선택이에요"
		end
		if choice.minFame and state.fame < choice.minFame then
			return false, string.format("명성 %d이 필요해요", choice.minFame)
		end
		if choice.cost and state.coins < choice.cost then
			return false, "코인이 부족해요"
		end
		local fx=choice.effect
		if (e.cardRouteChoice or e.journalOnly) and (choice.cost or next(fx)~=nil) then return false,"이 선택에는 직접 보상을 넣을 수 없어요." end
		local msgs={choice.result}
		if choice.cost then
			state.coins -= choice.cost
		end
		if fx.coins then
			state.coins = math.max(0, state.coins + fx.coins)
			if fx.coins > 0 then
				table.insert(msgs, string.format("+%d코인", fx.coins))
			end
		end
		if fx.fame then
			state.fame += fx.fame
			table.insert(msgs, string.format("명성 +%d", fx.fame))
		end
		if fx.cardId then
			S.Discovery.grantCard(state, fx.cardId, msgs, { method = "event", eventId = e.id })
		end
		if fx.affinity then
			S.Perk.addAffinity(state, fx.affinity, msgs)
		end
		state.story[e.id]=math.floor(p.choice)
		if e.cardRouteChoice and not S.Quest.recordCardChoice(state,e.id) then
			state.story[e.id]=nil
			return false,"현장 기록을 다시 확인해 주세요."
		end
		-- Havana is an early scenario fallback, never a verified Veracruz archive visit.
		if e.id=="npc_veracruz_clerk" and state.nationId=="new_spain" and state.portId=="veracruz"
			and D.PortEras.isOpen("veracruz",S.State.year(state)) then
			state.storySeen=state.storySeen or {}
			state.storySeen["veracruz:independence_archive"]=true
		end
		if e.id=="lc_1" and state.story.lc_1==1 then state.stats.lostChartVersion=2 end
		local related = D.Cards.ById[fx.cardId or e.loreCardId or ""]
		if related then
			table.insert(msgs, "관련 백과: " .. related.name .. (if state.discovered[related.id] then " · 선택한 결말 기록" else " · 발견 후 결말 열람"))
		end
		if state.autoStory == e.id then
			state.autoStory = nil
		end
		return true, table.concat(msgs, "\n")
	end

	-- 항구에 닿았을 때 그 항구에 있는 중요 인물이 이야기를 걸어온다 (60%, 항구·날짜로 정해지는 결정적 확률).
	-- 화면은 view.autoStory 를 보고 일러스트 연출 장면을 자동으로 연다.
	local function autoTrigger(state, msgs)
		if state.autoStory then
			return
		end
		local seed = 0
		for i = 1, #state.portId do
			seed += string.byte(state.portId, i) * (i + 3)
		end
		if (seed + state.day * 13) % 10 >= 6 then
			return
		end
		for _, e in D.Story.Events do
			if not e.cardRouteChoice and not e.journalOnly and not blockReason(state,e) then
				state.autoStory = e.id
				table.insert(msgs, string.format("[%s] %s이(가) 당신을 찾는다", e.title, e.npc))
				return
			end
		end
	end


	local function courtroomBooksView(state)
		local case = D.Story.CourtroomBooks
		return case and case.viewOf(state,blockReason) or nil
	end
	return {handlers=handlers,blockReason=blockReason,autoTrigger=autoTrigger,courtroomBooksView=courtroomBooksView}
end

--!nonstrict
-- Owns only this optional story's study and ending. The original board/field owns their durable evidence.
local A = {}
local STUDY = "iron:reviewed"
local ENDING = {public="iron:public",sealed="iron:sealed"}

local function history(S,state)
	local live = S.MineralDiscovery and S.MineralDiscovery.episodeEvidence(state)
	if not live then return nil end
	local seen = state.storySeen or {}
	local review = live.sample and seen[STUDY] == true
	local open, sealed = seen[ENDING.public] == true, seen[ENDING.sealed] == true
	local ending = if review and open ~= sealed then (if open then "public" else "sealed") else nil
	return live,review,ending,review and open and sealed
end

local function atVenue(D,S,state,venue,Episode)
	return state.portId == Episode.port and D.Ports.Ports[Episode.port] ~= nil
		and D.PortEras.isOpen(Episode.port,S.State.year(state))
		and D.Facilities.has(venue,Episode.port,S.Harbor.level(state))
		and not state.pendingBattle and not (state.lastBattle and state.lastBattle.pending == true)
		and not state.war and not state.voyageChoice and not state._voyageSchool
end

function A.view(D,S,state,ctx,sites)
	local Episode=D.StockholmIronEpisode
	if not Episode then return nil end
	local live,review,ending,conflict = history(S,state)
	if not live or not D.PortEras.isOpen(Episode.port,S.State.year(state)) then return nil end
	local localPort = state.portId == Episode.port
	if not localPort and not live.rumor then return nil end
	local records = {live.rumor,live.survey,live.sample,review,ending ~= nil}
	local stage=1
	while stage<=#records and records[stage] do stage+=1 end
	local nextAction,blocked
	if stage<=5 then
		if not localPort then blocked="스톡홀름으로 돌아가 이 기록을 이어갈 수 있어요."
		elseif conflict then blocked="마지막 항만청 기록을 확인할 수 없어요."
		elseif stage==1 then nextAction="tavern"
		elseif stage==2 then
			for _, s in sites or {} do
				if s.id==Episode.site then
					if s.unlocked and table.find(s.observableCards or {},Episode.card) then nextAction="field"
					else blocked=s.locked or "모험 레벨과 철광 관찰 조건을 먼저 확인해 주세요." end
				end
			end
			if sites==nil then -- Compact board responses omit the full world View; ask the same canonical field rules.
				for _, s in D.Sites.Sites do
					if s.id==Episode.site and s.portId==Episode.port and table.find(s.pool,Episode.card) then
						blocked=S.Discovery.siteEntryBlockReason(state,s) or S.Discovery.cardBlockReason(state,D.Cards.ById[Episode.card])
						if not blocked and not state.discovered[Episode.card] then nextAction="field" end
						break
					end
				end
			end
			if live.otherOrigin then nextAction=nil; blocked="이 항해의 백과에는 다른 출처의 철 기록이 있어요. 현재 발굴은 스톡홀름 현장의 최초 관찰 기록이 필요해요." end
		elseif stage==3 then
			local board=S.MineralDiscovery.view(state,ctx)
			if board and (board.phase=="ready" or board.phase=="board" or board.phase=="paused" or board.canRetry) then nextAction="sample"
			elseif board and board.phase=="retry" then blocked="오늘은 표본판 시도를 모두 사용했어요."
			else blocked="스톡홀름 철광 배경이 준비돼야 표본판을 열 수 있어요." end
		elseif stage==4 then
			if atVenue(D,S,state,"scholar",Episode) then nextAction="review"
			else blocked="스톡홀름 서재에서 표본을 대조할 수 있어요." end
		elseif stage==5 then
			if atVenue(D,S,state,"harbormaster",Episode) then nextAction="record"
			else blocked="스톡홀름 항만청에서 정정본을 접수할 수 있어요." end
		end
	end
	return {id=Episode.id,stage=stage,ending=ending,action=nextAction,blocked=blocked}
end

function A.input(D,S,state,p)
	local Episode=D.StockholmIronEpisode
	if not Episode or type(p)~="table" or p.id~=Episode.id or type(p.value)~="string"
		or (p.step~="review" and p.step~="record") then return false,"이 철광 사건에 맞는 요청이 아니에요." end
	for k in p do
		if k~="id" and k~="step" and k~="value" then return false,"철광 장부 요청을 다시 확인해 주세요." end
	end
	if not atVenue(D,S,state,if p.step=="review" then "scholar" else "harbormaster",Episode) then
		return false,"스톡홀름의 해당 장소에서만 진행할 수 있어요."
	end
	local live,review,ending,conflict = history(S,state)
	if not live or not live.sample then return false,"주점 단서, 현장 발견, 실제 표본판을 먼저 마쳐 주세요." end
	if ending or conflict then return false,"이미 최종 기록이 남았어요." end
	if p.step=="review" then
		if review then return false,"서재 대조는 이미 마쳤어요." end
		if p.value~="separate_lots" then return false,"현장에서 본 돌만으로 선적분을 보증할 수 없어요. 두 장부의 기록 대상을 다시 보세요." end
		state.storySeen[STUDY]=true
		return true,"항구 서재에서 현장 표본과 가공철의 항목을 구분했어요."
	end
	if not review or not ENDING[p.value] then return false,"서재의 대조를 마치고 정정본의 접수 방식 하나를 골라 주세요." end
	state.storySeen[ENDING[p.value]]=true
	return true,if p.value=="public" then "항만청에 증언을 첨부한 공개 정정본을 남겼어요."
		else "항만청에서 품목만 정정하고 증언은 봉인했어요."
end

function A.lore(D,S,state,card,lore)
	local Episode=D.StockholmIronEpisode
	if not Episode or card~=Episode.card then return lore end
	local _,_,ending=history(S,state)
	if not ending then return lore end
	local entries=table.clone(lore or {})
	local def=Episode.Conclusions[ending]
	local closing=Episode.Scenes[def[1]].completed.prose
	table.insert(entries,{title=Episode.title.." · "..def[2],text=closing[1].."\n"..closing[2]})
	return entries
end
return A

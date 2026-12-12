-- Evidence in a single Canton workshop district. Opening the story is read-only.
-- Persists physical investigation, not the fact that a player already owns a card.
return function(D,S)
	local def=D.KnowledgeCantonPorcelain.case
	local function pathOf(key)
		for _,path in def.paths do if path.key==key then return path end end
		return nil
	end
	local function current(state)
		return state.stats.knowledgeCases and state.stats.knowledgeCases[def.id]
	end
	local function atSite(state)
		return state.portId==def.port and D.PortEras.isOpen(def.port,S.State.year(state))
	end
	local function fieldRole(state, caseId, siteId, id)
		if caseId~=def.id or siteId~=def.site or not atSite(state) then return nil end
		local rec=current(state)
		if not rec then return if id==def.first.evidenceId then def.first else nil end
		if rec.branch or rec.closed then return nil end
		for _,path in def.paths do if path.evidenceId==id then return path end end
		return nil
	end
	-- Invoked only by the exact existing signed field-return successful branch, after its site/observation/time are proven.
	local function recordField(state,caseId,siteId,id)
		local node=fieldRole(state,caseId,siteId,id)
		local card=D.Cards.ById[id]
		if not node or not card then return false,"이 현장의 현재 증거 기록이 아니에요" end
		local looked={}
		if not state.discovered[id] then
			if S.Discovery.cardBlockReason(state,card) then return false,"지금은 이 증거를 기록할 수 없어요" end
			if not S.Discovery.grantCard(state,id,looked,{method="explore",siteId=siteId,storyEvidence=true}) then return false,"정확한 지식 기록을 저장하지 못했어요" end
		end
		local rec=current(state)
		if not rec then
			state.stats.knowledgeCases=state.stats.knowledgeCases or {}
			state.stats.knowledgeCases[def.id]={first=true}
		else
			rec.branch=node.key
		end
		local message=table.concat(looked,"\n")
		return true,node.result..(if #message>0 then "\n"..message else "")
	end
	local function finishRecord(state,p)
		if p.caseId~=def.id or not atSite(state) then return false,"광저우 공방에서만 이 기록을 마칠 수 있어요" end
		local rec=current(state)
		local path=rec and pathOf(rec.branch)
		if not path or rec.closed or p.chapterId~=path.next.id or not state.discovered[def.first.evidenceId]
			or not state.discovered[path.evidenceId] then return false,"이 갈래에서 직접 확인한 증거가 필요해요" end
		rec.closed=true
		return true,path.next.endScene
	end
	local function view(state)
		local rec=current(state)
		local path=rec and pathOf(rec.branch)
		return {id=def.id,port=def.port,site=def.site,nation=def.nation,name=def.name,
			stage=if rec and rec.closed then "done" elseif path then "record" elseif rec then "investigate" else "first",
			here=atSite(state),branch=path and path.key,chapter=path and path.next.id,opening=def.opening}
	end
	return {handlers={FileLocalKnowledgeRecord=finishRecord},view=view,fieldRole=fieldRole,recordField=recordField}
end

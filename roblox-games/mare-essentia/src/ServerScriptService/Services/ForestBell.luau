--!nonstrict
-- Personal field and witness receipts only. Never settles ordinary discovery or the world event.
return function(D, S)
	local F, H = D.ForestBellCase, {}
	local runs, nextId = setmetatable({}, { __mode = "k" }), 0
	local site
	if F then
		for _, row in D.Sites.Sites do
			if row.id == F.siteId and row.portId == F.portId then site = row; break end
		end
	end
	local function localSite(state)
		return site and site.portId == F.portId and state.portId == F.portId and S.State.year(state) >= F.minYear
			and D.PortEras.isOpen(F.portId, S.State.year(state)) and site or nil
	end

	local function fieldBlock(state)
		local site = localSite(state)
		if not site then return "1621년 이후 예테보리의 서스웨덴 숲에서만 조사할 수 있어요." end
		if not D.AssetIds or not D.AssetIds["Terrain/" .. F.backdrop] then return "서스웨덴 숲의 승인된 원본을 불러올 수 없어요." end
		if state.careers.adventure.level < site.minLevel then return string.format("모험 Lv.%d부터 조사할 수 있어요.", site.minLevel) end
		return nil
	end

	local function view(state)
		if not F then return nil end
		local note = state.stats.forestBell
		local isLocal = localSite(state) ~= nil
		if not note and not isLocal then return nil end
		if note and note.witnessDay ~= nil then
			return { title = F.title, phase = "done", detail = "갈림목의 종끈 흔적과 장작꾼의 증언을 각각 기록했어요." }
		elseif not isLocal then
			return { title = F.title, phase = "travel", detail = "현장 기록은 남아 있어요. 예테보리에서 장작꾼의 증언을 들어 보세요." }
		elseif note then
			return { title = F.title, phase = "witness", detail = "작은 종이 달린 자리를 확인했어요. 항구에서 장작꾼의 말을 따로 들어 보세요.", witness = F.witness }
		else
			return { title = F.title, phase = "field", detail = "서스웨덴 숲 갈림목에서 작은 종이 달린 흔적을 찾아보세요.", siteId = F.siteId, locked = fieldBlock(state) }
		end
	end

	function H.BeginForestBell(state, p, ctx)
		local blocked = fieldBlock(state)
		if blocked then return false, blocked end
		if type(p) ~= "table" or p.siteId ~= F.siteId or state.stats.forestBell then return false, "새로 조사할 종의 위치가 아니에요." end
		local now = ctx and ctx.now and ctx.now()
		if type(now) ~= "number" or now ~= now then return false, "현장 조사를 시작하지 못했어요." end
		nextId += 1
		runs[state] = { id = nextId, started = now }
		return true, "", nextId
	end

	function H.RecordForestBellField(state, p, ctx)
		local run = runs[state]
		local blocked = fieldBlock(state)
		if blocked then return false, blocked end
		if type(p) ~= "table" or p.siteId ~= F.siteId or not run or p.runId ~= run.id or state.stats.forestBell then
			return false, "이번 숲길 조사 기록을 확인할 수 없어요."
		end
		local now = ctx and ctx.now and ctx.now()
		if type(now) ~= "number" or now ~= now or now < run.started or now - run.started > 480 then
			return false, "현장 조사 시간이 지났어요. 다시 입장해 주세요."
		end
		if not ctx.originalReady or not ctx.originalReady() then return false, "승인된 숲 원본이 아직 준비되지 않았어요." end
		if not ctx.atForestBell or not ctx.atForestBell() then return false, "갈림목의 표식 가까이에서 다시 조사해 주세요." end
		state.stats.forestBell = { version = 1, siteId = F.siteId, fieldDay = state.day }
		runs[state] = nil
		return true, "작은 종이 달린 위치를 내 저널에 기록했어요."
	end

	function H.RecordForestBellWitness(state, p, ctx)
		local note = state.stats.forestBell
		if not localSite(state) or not note or note.witnessDay ~= nil or type(p) ~= "table" or p.eventId ~= F.witness.id or p.choice ~= 1
			or not ctx or not ctx.atHarbor or not ctx.atHarbor() then
			return false, "현장 위치를 기록한 뒤 예테보리 항구에서 장작꾼의 증언을 들어 주세요."
		end
		note.witnessDay = state.day
		return true, "종끈 위치와 장작꾼의 증언을 구분해 기록했어요. 길을 바꾸거나 사실로 단정하지는 않았어요."
	end

	return { handlers = H, view = view }
end

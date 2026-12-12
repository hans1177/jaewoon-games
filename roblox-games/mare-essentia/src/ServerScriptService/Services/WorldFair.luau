--!nonstrict
-- 한 해의 개최 기록과 출품 영수증만 개인 저장에 둔다.
-- 개최국 기술·기술 해금은 기존 세계 국가 시뮬레이션과 기존 학자 연구의 기록을 사용한다.
return function(D, S)
	local F = { handlers = {} }
	local catalog = {}
	for _, card in D.Cards.Cards do
		local study = card.research
		if card.visitPort and study and study.reported and #study.reported > 0 then
			catalog[card.id] = card
		end
	end
	local function worldFair(state)
		state.worldFair = state.worldFair or { events = {}, exhibited = {} }
		return state.worldFair
	end

	local function proof(state, id)
		local card = catalog[id]
		local origin = card and state.cardOrigins and state.cardOrigins[id]
		if not origin or origin.method ~= "research" or origin.portId ~= card.visitPort
			or type(origin.day) ~= "number" or origin.day < 0 or origin.day > state.day
			or not state.discovered[id] or (card.fromYear and state.startYear + math.floor(origin.day / 365) < card.fromYear) then
			return nil
		end
		for _, needed in card.research.reported do
			if not state.reported[needed] then return nil end
		end
		for _, needed in card.research.found or {} do
			if not state.discovered[needed] then return nil end
		end
		if card.research.quest and not state.quests.done[card.research.quest] then return nil end
		return card, origin
	end

	local function medalFor(state, card)
		local parentCount = 0
		local seen = {}
		local function countPrerequisites(c)
			for _, id in c.research.reported do
				if not seen[id] then
					seen[id] = true
					local previous = proof(state, id)
					if previous then
						parentCount += 1
						countPrerequisites(previous)
					end
				end
			end
		end
		seen[card.id] = true
		countPrerequisites(card)
		return if parentCount > 0 then "비교 연구 은장" else "연구 전시 인증"
	end

	local function nationName(id, portName)
		local playable = D.Ports.Nations[id]
		local powers = D.Specialties and D.Specialties.PowerName
		return (playable and playable.name) or (powers and powers[id]) or portName or id
	end

	function F.tick(state)
		local fair = worldFair(state)
		local year = S.State.year(state)
		local yearKey = tostring(year)
		if not fair.events[yearKey] then
			local host = S.Econ.fairHost(state, year)
			if host then
				fair.events[yearKey] = host
				for key in fair.events do
					if (tonumber(key) or 0) < year - 39 then fair.events[key] = nil end
				end
				state._worldFairDirty = true
			end
		end

		-- 해금은 행사 연도·개최국·출품과 무관하다. 문헌 해독/보고만으로는 통과하지 않는다.
		-- 베네치아에서 실제 유클리드 연구를 끝냈을 때만 기존 국가 수학 기술에 이어진다.
		if not state._worldFairMathKnown and proof(state, "algorithm_euclidean") then
			state._worldFairMathKnown = S.Econ.applyDocumentedResearch(state, "venice", "venice", "mathematics")
		end
	end

	function F.handlers.WorldFairExhibit(state, payload)
		local fair = worldFair(state)
		local year = S.State.year(state)
		if type(payload) ~= "table" or payload.year ~= year then return false, "이번 해 행사에서 다시 선택해 주세요." end
		local event = fair.events[tostring(year)]
		if not event then return false, "이번 해 개최 정보를 확인하는 중이에요." end
		if state.portId ~= event.portId or state.pendingBattle then return false, "개최 항구에 정박한 뒤 출품할 수 있어요." end
		if event.exhibit then return false, "이번 해 출품은 이미 기록됐어요." end
		local id = type(payload.cardId) == "string" and payload.cardId
		if not id or not catalog[id] or fair.exhibited[id] then return false, "이미 출품했거나 출품할 수 없는 연구예요." end
		local card = proof(state, id)
		if not card then return false, "연구를 실제로 완료해야 출품할 수 있어요." end
		event.exhibit = { cardId = id, medal = medalFor(state, card) }
		fair.exhibited[id] = true
		return true, card.name .. " 출품 기록: " .. event.exhibit.medal
	end

	function F.viewOf(state)
		local year = S.State.year(state)
		local fair = worldFair(state)
		local event = fair.events[tostring(year)]
		local out = { year = year, open = event ~= nil, entries = {}, history = {}, research = {} }
		if event then
			local p = D.Ports.Ports[event.portId]
			out.portId, out.port = p.id, p.name
			out.nation = nationName(event.nationId, p.name)
			out.nationId, out.techs = event.nationId, event.techs
			out.here = state.portId == p.id and not state.pendingBattle
		if event.exhibit then
			local card = D.Cards.ById[event.exhibit.cardId]
			local source = D.Ports.Ports[card.visitPort]
			out.exhibit = { name = card.name, medal = event.exhibit.medal, source = source.name,
				nation = nationName(source.country, source.name) }
		end
			if not out.exhibit then
				for id in catalog do
					if not fair.exhibited[id] then
						local card, origin = proof(state, id)
						if card then
							local port = D.Ports.Ports[origin.portId]
							local node = D.KnowledgeTree.ById[id]
							local disc = node and D.KnowledgeTree.DisciplineById[node.disc]
							table.insert(out.entries, { id = id, name = card.name, port = port.name,
								discipline = disc and disc.name or card.field, nation = nationName(port.country, port.name), medal = medalFor(state, card) })
						end
					end
				end
				table.sort(out.entries, function(a, b) return a.id < b.id end)
			end
		end
		for y = year - 1, year - 5, -1 do
			local old = fair.events[tostring(y)]
			if old then
				local p = D.Ports.Ports[old.portId]
				table.insert(out.history, { year = y, nation = nationName(old.nationId, p.name), port = p.name,
					exhibit = old.exhibit and D.Cards.ById[old.exhibit.cardId].name,
					medal = old.exhibit and old.exhibit.medal })
			end
		end

		local mathCard = catalog.algorithm_euclidean
		local def = D.Economy and D.Economy.Nations and D.Economy.Nations.TECH_BY_ID.mathematics
		if mathCard and def then
			table.insert(out.research, { nation = nationName("venice", "베네치아"), title = def.name, source = mathCard.name,
				status = if S.Econ.nationKnows(state, "venice", def.id) then
					(if proof(state, mathCard.id) then "연구 완료 · 국가 기술 보유" else "이미 국가 기술 보유 · 내 연구 미완료")
					elseif proof(state, mathCard.id) then "완료 연구 반영 대기" else "문헌 연구 필요" })
		end
		local lawCard = catalog.law_comparative_jurisprudence
		if lawCard and S.ScholarResearch then
			local law = S.ScholarResearch.view(state, "lisbon-sea-law")
			if law then
				table.insert(out.research, { nation = law.nation, title = "항구 법학 기술", source = lawCard.name,
					status = if law.applied then "기존 법학 기술에 반영됨" else "리스본 최종 연구 필요" })
			end
		end
		return out
	end
	return F
end

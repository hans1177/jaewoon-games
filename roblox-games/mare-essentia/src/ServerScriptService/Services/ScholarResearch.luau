--!nonstrict
-- 이야기에서 완결한 연구의 채택 효과. 세계 경제 스냅샷 대신 이 선장의 기존 항구 기술·국가 우호에만 기록한다.
return function(D, S)
	local R = {}
	local DEF = {
		["lisbon-sea-law"] = {
			entryId = "law_treaty_discovery",
			middleId = "law_code_interpretation",
			finalId = "law_comparative_jurisprudence",
			portId = "lisbon", nationId = "portugal", discipline = "law",
			ports = { { id = "lisbon", points = 6 }, { id = "porto", points = 2 } },
			reputation = 5, landmarkId = "museum",
		},
	}
	-- 기존 학문 기술의 마지막 단계는 60점이다. 이전 연구 점수가 더 높아도 낮추지 않는다.
	local TOP_TECH_POINTS = 60

	local function proofOf(state, arcId)
		local stats = state.stats
		return stats and stats.scholarStories and stats.scholarStories[arcId]
	end

	local function validPort(def, id)
		local port = D.Ports.Ports[id]
		return port and port.country == def.nationId and port
	end

	-- 동일 Trade.lockOf·역사/생산 조건으로 구매 자격의 전후를 대조한다. 판매 또는 재고 지급은 하지 않는다.
	local function specialtyAccess(state, def)
		local out = {}
		local year = S.State.year(state)
		for _, target in def.ports do
			local port = validPort(def, target.id)
			if not port or not D.PortEras.isOpen(port.id, year) then continue end
			local region = D.Regions.of(port).id
			local level = D.Harbor.effLevel(S.Harbor.level(state, port.id), S.Knowledge.techSum(state, port.id))
			for _, id in D.Harbor.producesOf(port.produces, region, year) do
				local active = D.Harbor.role(port, region, year, level, id, S.Knowledge.disciplineOpens(state, port.id, id))
				local lock = S.Trade.lockOf(state, port.id, id)
				if active == "produce" and table.find(port.produces, id) and not lock then
					out[port.id .. "/" .. id] = port.name .. " " .. D.Ports.Goods[id].name
				end
			end
		end
		return out
	end

	local function landmarkReadiness(state, def)
		local lm = D.KnowledgeTree.LandmarkById[def.landmarkId]
		if not lm then return nil end
		local level = S.Harbor.level(state, def.portId)
		local best = 0
		for disc in ((state.portTech or {})[def.portId] or {}) do
			if lm.disc == "any" or disc == lm.disc then
				best = math.max(best, S.Knowledge.techLevel(state, def.portId, disc))
			end
		end
		return {
			id = lm.id, name = lm.name, portId = def.portId,
			built = D.KnowledgeTree.hasLandmark(state, def.portId, lm.id) == true,
			eligible = level >= lm.harbor and best >= lm.level, harbor = level, needHarbor = lm.harbor,
			technology = best, needTechnology = lm.level, cost = lm.cost,
		}
	end

	-- Discovery calls this only after a newly completed, exact server-owned research action.
	-- A valid archive/research story, matching port, and confirmed original report are independently required.
	function R.settle(state, arcId, cardId, msgs)
		local def = DEF[arcId]
		if not def or def.finalId ~= cardId or state.portId ~= def.portId then return false end
		local rec = proofOf(state, arcId)
		local origin = state.cardOrigins and state.cardOrigins[cardId]
		if type(rec) ~= "table" or rec.proof ~= def.entryId or rec.applied == true
			or not (state.discovered and state.discovered[cardId] and origin and origin.method == "research" and origin.portId == def.portId)
			or not (state.reported and state.reported[def.entryId] and state.reported[def.middleId]) then
			return false
		end
		local beforeGoods = specialtyAccess(state, def)
		local beforeLandmark = landmarkReadiness(state, def)
		state.portTech = state.portTech or {}
		for _, target in def.ports do
			local port = validPort(def, target.id)
			if not port then continue end
			local tech = state.portTech[port.id] or {}
			state.portTech[port.id] = tech
			local current = tech[def.discipline] or 0
			local gain = math.min(target.points, math.max(0, TOP_TECH_POINTS - current))
			if gain > 0 then
				tech[def.discipline] = current + gain
				table.insert(msgs, string.format("%s 법학 기술 +%d점", port.name, gain))
			end
		end
		state.rep = state.rep or {}
		local beforeRep = state.rep[def.nationId] or 0
		local afterRep = math.min(100, beforeRep + def.reputation)
		state.rep[def.nationId] = afterRep
		-- This same save persists the port tech, reputation, and idempotence marker together.
		rec.applied = true
		if afterRep > beforeRep then
			table.insert(msgs, string.format("포르투갈 교역 우호 +%d (현재 %d)", afterRep - beforeRep, afterRep))
		end
		local opened = {}
		for key, name in specialtyAccess(state, def) do
			if not beforeGoods[key] then table.insert(opened, name) end
		end
		table.sort(opened)
		if #opened > 0 then
			table.insert(msgs, "특산품 구매 자격: " .. table.concat(opened, " · ") .. " (정상 재고·관세·허가는 그대로)")
		end
		local afterLandmark = landmarkReadiness(state, def)
		if beforeLandmark and afterLandmark and not afterLandmark.built and not beforeLandmark.eligible and afterLandmark.eligible then
			table.insert(msgs, string.format("%s 건축 조건 충족 · 기존 건축비 %d코인 필요", afterLandmark.name, afterLandmark.cost))
		end
		-- The canonical knowledge discovery already pays its original fame/coins, without a second award.
		return true
	end

	function R.view(state, arcId)
		local def = DEF[arcId]
		if not def then return nil end
		local rec = proofOf(state, arcId)
		local tech = {}
		for _, target in def.ports do
			local port = validPort(def, target.id)
			if not port then continue end
			local points = ((state.portTech or {})[port.id] or {})[def.discipline] or 0
			table.insert(tech, { portId = port.id, name = port.name, points = points,
				level = S.Knowledge.techLevel(state, port.id, def.discipline), awardPoints = target.points })
		end
		local fame = D.Cards.ById[def.finalId]
		return {
			applied = rec ~= nil and rec.applied == true,
			nationId = def.nationId, nation = "포르투갈", discipline = def.discipline,
			reputation = (state.rep or {})[def.nationId] or 0, awardReputation = def.reputation,
			fame = fame and fame.reward.fame or 0, technology = tech,
			landmark = landmarkReadiness(state, def),
		}
	end

	return R
end

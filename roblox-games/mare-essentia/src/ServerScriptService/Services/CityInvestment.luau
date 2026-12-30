--!nonstrict
-- Earmarked, player-funded city facilities. The project queue and finished
-- building stages are the existing personal city records; no world-stock writes.
local LIST = { "farm", "workshop", "scholar", "wharf", "civic" }
local DEFS = {
	farm = { name = "농촌", stages = {
		{ name = "농촌 공동 저장고", cost = 300, slot = "bld_granary", effect = "농촌 시설 완공 · 도시 발전 +3" },
	} },
	workshop = { name = "공방", stages = {
		{ name = "공방 보수", cost = 300, slot = "bld_carpenter", effect = "공방 완공 · 도시 발전 +3" },
	} },
	scholar = { name = "학자 시설", stages = {
		{ name = "학당 보수", cost = 300, slot = "bld_school", effect = "이 항구 연구 효율 +0.5% · 도시 발전 +3" },
		{ name = "도서관 증축", cost = 1000, slot = "bld_library", effect = "이 항구 연구 효율 추가 +0.5% · 도시 발전 +3",
			techId = "public_schools", techName = "공공 학당", goodId = "timber", amount = 2 },
	} },
	wharf = { name = "부두", stages = {
		{ name = "부두 창고 보수", cost = 300, slot = "bld_dock_shed", effect = "이 항구 조선소의 수리비 5% 절감 · 도시 발전 +3" },
	} },
	civic = { name = "궁정·행정", stages = {
		{ name = "행정 건물 보수", cost = 300, effect = "행정 시설 완공 · 도시 발전 +3" },
	} },
}

-- Each offered building has a use-authorized exact existing model in the
-- corresponding city. Intentionally no geographical/generic slot fallback.
local HOSTS = {
	london = { civic = { slot = "palace", tab = "palace", name = "왕궁 보수" }, },
	veracruz = { civic = { slot = "bld_town_hall", name = "행정 회관 보수" }, },
}
local PREFIX = "invest_"

return function(D, S)
	local C = {}
	local P = D.PortBuildings.Projects
	local function chain(id) return PREFIX .. id end

	local function hostStage(portId, id, n)
		local port, host, sector = D.Ports.Ports[portId], HOSTS[portId], DEFS[id]
		local base = sector and sector.stages[n]
		if not (port and host and base) then return nil end
		if id == "wharf" and (port.coastal == false or not port.shipyard) then return nil end
		local civic = id == "civic" and host.civic or nil
		local slot = civic and civic.slot or base.slot
		local asset = slot and "Town/" .. portId .. "_" .. slot
		if not (asset and D.AssetIds and type(D.AssetIds[asset]) == "number" and D.AssetIds[asset] > 0) then return nil end
		return base, asset, civic and civic.name or base.name
	end

	function C.stage(state, portId, id)
		local perPort = state.portStages and state.portStages[portId]
		local n = perPort and perPort[chain(id)] or 0
		return hostStage(portId, id, n) and n or 0
	end

	function C.stageCount(state, portId)
		local n = 0
		for _, id in ipairs(LIST) do n = n + C.stage(state, portId, id) end
		return n
	end

	local function pending(state, portId, id)
		local stats = state.stats
		for _, pr in ipairs(stats and stats.buildProjects or {}) do
			if pr.port == portId and pr.chain == chain(id) and pr.sectorStage and not pr.committed then return pr end
		end
		return nil
	end

	local function assess(state, id, context)
		local portId = state.portId
		local n = C.stage(state, portId, id) + 1
		local row, asset, name = hostStage(portId, id, n)
		if not row then return nil, "이 항구에 준비된 다음 시설이 없어요." end
		local why = nil
		if not D.PortEras.isOpen(portId, S.State.year(state)) then why = "이 시대에는 이 항구 공사를 시작할 수 없어요."
		elseif not context or context.embargo then why = "현재 이 항구의 정식 투자 권한을 확인할 수 없어요."
		elseif id == "civic" and not context.nativeAuthority then why = "현지 행정 주체가 확인돼야 보수할 수 있어요."
		elseif id == "civic" and HOSTS[portId].civic.tab == "palace"
			and not D.Facilities.has("palace", portId, S.Harbor.level(state, portId), S.Village.portDev(state, portId).level)
			then why = "기존 왕궁 시설이 실제로 열려 있어야 해요."
		elseif pending(state, portId, id) then why = "같은 분야의 공사가 이미 진행 중이에요."
		elseif not P.acceptSector(state) then why = "다른 공사가 끝난 뒤 새 공사를 시작할 수 있어요."
		elseif row.techId and context.tech[row.techId] ~= true then why = "도시 기술 필요: " .. row.techName
		elseif row.goodId and (not D.Ports.Goods[row.goodId] or (state.cargo[row.goodId] or 0) < row.amount)
			then why = "공사 자재가 부족해요."
		elseif state.coins < row.cost then why = "코인이 부족해요." end
		return { id = id, portId = portId, stage = n, row = row, name = name, asset = asset }, why
	end

	function C.plan(state, sector, amount)
		if type(sector) ~= "string" or not DEFS[sector] then return nil, "투자 분야를 확인해 주세요." end
		local portId = state.portId
		local context = S.Econ.cityInvestmentContext(state)
		if state.portId ~= portId then return nil, "현재 항구의 투자 견적을 다시 확인해 주세요." end
		local plan, why = assess(state, sector, context)
		if not plan or why then return nil, why end
		if amount ~= plan.row.cost then return nil, "투자 견적이 바뀌었어요. 새 비용을 확인해 주세요." end
		return plan
	end

	-- The existing Invest action already validates and settles its coin debit
	-- and contribution. This routine consumes only the exact extra materials.
	function C.start(state, plan)
		local row = plan.row
		if row.goodId then S.State.removeCargo(state, row.goodId, row.amount) end
		return P.start(state, state.portId, chain(plan.id), plan.name, row.cost, plan.stage)
	end

	function C.advance(state)
		if not HOSTS[state.portId] or not state.stats or not state.stats.buildProjects then return false end
		local context, changed
		for _, id in ipairs(LIST) do
			local pr = pending(state, state.portId, id)
			if pr and state.day >= pr.done then
				context = context or S.Econ.cityInvestmentContext(state)
				local current = C.stage(state, state.portId, id)
				if state.portId == pr.port and context and not context.embargo and not context.crisis
					and (id ~= "civic" or context.nativeAuthority)
					and (pr.sectorStage == current + 1 or pr.sectorStage == current)
					and hostStage(state.portId, id, pr.sectorStage) then
					state.portStages = state.portStages or {}
					state.portStages[state.portId] = state.portStages[state.portId] or {}
					state.portStages[state.portId][pr.chain] = pr.sectorStage
					pr.committed, pr.done = true, state.day
					changed = true
				end
			end
		end
		return changed == true
	end

	function C.researchBonus(state, portId)
		return C.stage(state, portId, "scholar") * 0.005
	end

	function C.repairMultiplier(state)
		return C.stage(state, state.portId, "wharf") > 0 and 0.95 or 1
	end

	function C.workshopFee(state, fee)
		if C.stage(state, state.portId, "workshop") <= 0 then return fee end
		return math.max(1, fee - 1)
	end

	function C.view(state)
		local portId = state.portId
		local out = {}
		if not HOSTS[portId] then return out end
		local context = S.Econ.cityInvestmentContext(state)
		for _, id in ipairs(LIST) do
			local current = C.stage(state, portId, id)
			local plan, why = assess(state, id, context)
			local row, asset, name = hostStage(portId, id, current)
			local civic = id == "civic" and HOSTS[portId].civic
			-- A currently unauthorised civic host is not shown as an available venue.
			if (row or plan) and (not civic or (context and context.nativeAuthority)) then
				local entry = { id = id, name = DEFS[id].name, stage = current, assetKey = asset, effect = row and row.effect, completedName = name }
				local function effect(base)
					if id == "workshop" and D.ProductionChains and D.ProductionChains.FarmOrders and D.ProductionChains.FarmOrders[portId] then
						return "이 공방의 기존 납품 가공비 1코인 절감 · 도시 발전 +3"
					end
					return base.effect
				end
				if row then entry.effect = effect(row) end
				if plan then
					local def = plan.row
					entry.next = { name = plan.name, cost = def.cost, can = why == nil, why = why, effect = effect(def),
						materialGoodId = def.goodId, materialName = def.goodId and D.Ports.Goods[def.goodId].name,
						materialQuantity = def.amount, techId = def.techId, techName = def.techName }
				end
				local pr = pending(state, portId, id)
				if pr then
					entry.project = { name = pr.name, left = math.max(0, pr.done - state.day), paused = pr.paused or (context and context.crisis),
						progress = math.clamp((state.day - pr.start) / math.max(1, pr.done - pr.start), 0, 1) }
				end
				table.insert(out, entry)
			end
		end
		return out
	end

	return C
end

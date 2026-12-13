--!nonstrict
-- [안트베르펀 서재] 서버 소유 실물 화물에서만 1장의 시험본을 만든다.
return function(D, S)
	local function viewOf(state)
		local chains = D.ProductionChains
		local w = chains and chains.PrintWorkshop
		if not w or state.portId ~= w.portId then return nil end
		local goodId = chains.goodId(w)
		local good = D.Ports.Goods[goodId]
		local asset = D.AssetIds and D.AssetIds["CardArt/" .. w.sampleCard]
		local art = D.CardArt and D.CardArt.Art and D.CardArt.Art[w.sampleCard]
		local worktable = D.AssetIds and D.AssetIds[w.tableKey]
		-- 등록 표본 및 기존 서재 작업대가 맞지 않으면 인쇄 화면/행동 모두 닫힌다.
		if not (good and good.workshopOnly and type(asset) == "number" and asset > 0
			and art and art.license == "PROJECT_ORIGINAL_ART" and art.image == "rbxassetid://" .. tostring(asset)
			and type(worktable) == "number" and worktable > 0) then return nil end

		local cargo = state.cargo
		local materials, allMaterials = {}, true
		for _, id in ipairs(w.inputs) do
			local input = D.Ports.Goods[id]
			if not input then return nil end
			local have = cargo[id] or 0
			table.insert(materials, { id = id, name = input.name, have = have, need = 1 })
			if not (type(have) == "number" and have >= 1) then allMaterials = false end
		end

		local k = D.KnowledgeTree
		local visual = k.ById[w.artReport]
		local learnedArt = visual and k.belongsToDiscipline(visual, "art") and k.understood(state, w.artReport)
		local learnedCraft = false
		for _, id in ipairs(w.craftReports) do
			local report = k.ById[id]
			if report and k.belongsToDiscipline(report, "crafts") and k.understood(state, id) then learnedCraft = true; break end
		end
		local level = S.Harbor.level(state)
		local owned = cargo[goodId] or 0
		local reason = if state.pendingBattle or state.pendingField then "전투와 탐험이 끝난 뒤 작업해 주세요"
			elseif level < w.minLevel or not D.Facilities.has("scholar", state.portId, level, level) then "교역소 2단계와 서재가 필요해요"
			elseif not learnedArt then "목판화 지식 보고가 필요해요"
			elseif not learnedCraft then "도자기·칠기·명대 자기 중 공예 표본 하나를 보고해 주세요"
			elseif owned > 0 then "먼저 가진 시험본을 교역소에서 팔아 주세요"
			elseif not allMaterials then "리넨 1개와 아라비아 고무 1개를 화물칸에 실어 주세요" else nil
		return { ready = reason == nil, reason = reason, materials = materials, asset = asset, goodId = goodId,
			name = good.name, owned = owned, supplierPort = w.supplierPort,
			supplierName = D.Ports.Ports[w.supplierPort] and D.Ports.Ports[w.supplierPort].name }
	end

	local function printTrial(state)
		local work = viewOf(state)
		if not work then return false, "안트베르펀의 등록된 인쇄 작업대에서만 할 수 있어요" end
		if not work.ready then return false, work.reason end
		local total = 0
		for _, input in ipairs(work.materials) do
			local paid = state.basis[input.id]
			total += if type(paid) == "number" and paid > 0 then paid else D.Ports.Goods[input.id].basePrice
		end
		-- 입력 검사를 모두 끝낸 뒤 기존 화물 차감 경로로 한 번에 정산한다(중간 종이·잉크 지급 없음).
		-- 보유 시험본 1장 상한은 반복 요청을 멈춘다. 다시 만들려면 실제로 팔고 원료부터 써야 한다.
		for _, input in ipairs(work.materials) do S.State.removeCargo(state, input.id, input.need) end
		state.cargo[work.goodId], state.basis[work.goodId] = 1, total
		return true, "리넨으로 종이를 마련하고 검 바탕에 먹을 개어 시험 인쇄본 1장을 만들었어요."
	end

	return { viewOf = viewOf, printTrial = printTrial }
end

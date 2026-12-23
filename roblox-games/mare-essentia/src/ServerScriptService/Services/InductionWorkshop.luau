--!nonstrict
-- 런던 민간 연구 공방. 세계 재고·시세·시설·발전량을 변경하지 않는 개인 실험 재고다.
local Workshop = {}

local PORT = "london"
local SMITHY = "Town/london_bld_smithy" -- existing permitted exterior; not a new machine/model
local RESULT = "study_electric_generator_principle"
local REQUIRED = {
	{ id = "study_faraday_induction_ring", port = PORT },
	{ id = "study_bockler_watermill_drive", port = "antwerp" },
	{ id = RESULT, port = PORT },
	{ id = "study_coalbrookdale_iron_records", port = PORT },
}

local JOBS = {
	draw = { inputs = { "copper" }, title = "동선 뽑기", description = "구리 원료 1개를 공방에서 정련해 실험용 동선 1타래를 만들어요." },
	assemble = { inputs = { "iron", "cotton" }, title = "유도 고리 조립",
		description = "실험용 동선 1타래·철 원료 1개·면화 1개로 유도 고리 실험 장치를 조립해요." },
}

local function validDay(day, latest)
	return type(day) == "number" and day >= 0 and day <= latest and day == math.floor(day)
end

-- Keep a bounded, mutually exclusive lot and its two receipts in the same
-- standard player snapshot as cargo/basis. Never rebuild stock from a card.
function Workshop.record(value, latest)
	if type(value) ~= "table" or value.version ~= 1 or not validDay(value.wireDay, latest) then return nil end
	if value.copperWire == 1 and value.inductionRing == 0 and value.ringDay == nil then
		return { version = 1, copperWire = 1, inductionRing = 0, wireDay = value.wireDay }
	end
	if value.copperWire == 0 and value.inductionRing == 1 and validDay(value.ringDay, latest)
		and value.ringDay >= value.wireDay then
		return { version = 1, copperWire = 0, inductionRing = 1, wireDay = value.wireDay, ringDay = value.ringDay }
	end
	return nil
end

function Workshop.new(D, S)
	local W = { handlers = {} }

	local function localBlock(state)
		if state.portId ~= PORT then return "런던의 서재에서만 공방 주문을 할 수 있어요." end
		local result = D.Cards.ById[RESULT]
		if not result or not result.fromYear or S.State.year(state) < result.fromYear then
			return "아직 이 시대의 유도 실험 기록을 연구할 수 없어요."
		end
		local dev = S.Village.portDev(state, PORT)
		if not dev or not D.Facilities.has("scholar", PORT, S.Harbor.level(state, PORT), dev.level) then
			return "런던 서재가 열린 뒤 공방을 이용할 수 있어요."
		end
		return nil
	end

	local function proofBlock(state)
		for _, evidence in ipairs(REQUIRED) do
			local id = evidence.id
			local card = D.Cards.ById[id]
			local origin = state.cardOrigins and state.cardOrigins[id]
			if not card or card.visitPort ~= evidence.port or not card.fromYear or not card.research
				or state.discovered[id] ~= true or state.reported[id] ~= true or not origin
				or origin.method ~= "research" or origin.portId ~= evidence.port or not validDay(origin.day, state.day)
				or state.startYear + math.floor(origin.day / 365) < card.fromYear then
				return "서재에서 직접 연구하고 보고할 자료: " .. (card and card.name or "실험 문헌")
			end
		end
		return nil
	end

	local function workbenchBlock(town)
		local id = D.AssetIds and D.AssetIds[SMITHY]
		if type(id) ~= "number" or id <= 0 then
			return "런던 공방의 등록 모델을 확인할 수 없어요."
		end
		local number = town and town.buildings and town.buildings.workshop
		if type(number) ~= "number" or not (number >= 1) then
			return "런던 도시 장부에 가동 가능한 공방이 아직 없어요."
		end
		return nil
	end

	local function jobBlock(state, job, stock, common)
		if job == "draw" and stock then return "이 캠페인의 실험 동선을 이미 가공했어요." end
		if job == "assemble" and stock and stock.inductionRing == 1 then return "유도 고리 장치를 이미 조립했어요." end
		if common then return common end
		if job == "assemble" and (not stock or stock.copperWire ~= 1) then return "공방에서 가공한 실험용 동선 1타래가 필요해요." end
		for _, goodId in ipairs(JOBS[job].inputs) do
			local good = D.Ports.Goods[goodId]
			local qty = state.cargo[goodId]
			if not good or type(qty) ~= "number" or not (qty >= 1) then
				return "보유 화물 필요: " .. (good and good.name or "원료") .. " 1개"
			end
		end
		return nil
	end

	function W.handlers.CraftInductionApparatus(state, payload)
		local job = type(payload) == "table" and payload.job
		if type(job) ~= "string" or not JOBS[job] then return false, "공방 작업을 확인할 수 없어요." end
		local blocked = localBlock(state) or proofBlock(state)
		if blocked then return false, blocked end
		local town = S.Econ and S.Econ.town(state, PORT)
		-- The ordinary economy's first lookup may wait for a snapshot. Check
		-- the current server locality, evidence, lot and every input afterwards.
		blocked = localBlock(state) or proofBlock(state) or workbenchBlock(town)
		local stock = Workshop.record(state.inductionWorkshop, state.day)
		blocked = jobBlock(state, job, stock, blocked)
		if blocked then return false, blocked end
		local nextStock
		if job == "draw" then
			nextStock = { version = 1, copperWire = 1, inductionRing = 0, wireDay = state.day }
		else
			nextStock = { version = 1, copperWire = 0, inductionRing = 1, wireDay = stock.wireDay, ringDay = state.day }
		end
		-- Non-yielding mutation. Ordinary cargo debit also handles basis and any
		-- existing rare-lot counter; neither method calls the market or pays a reward.
		for _, goodId in ipairs(JOBS[job].inputs) do S.State.removeCargo(state, goodId, 1) end
		state.inductionWorkshop = nextStock
		return true, if job == "draw" then "실험용 동선 1타래를 공방 장부에 넣었어요."
			else "유도 고리 실험 장치 1개를 공방 장부에 넣었어요. 발전기나 전력 공급은 아니에요."
	end

	function W.viewOf(state, town)
		if state.portId ~= PORT then return nil end
		local stock = Workshop.record(state.inductionWorkshop, state.day)
		if not stock and not state.discovered[REQUIRED[1].id] then return nil end
		local common = localBlock(state) or proofBlock(state) or workbenchBlock(town)
		local jobs = {}
		for _, id in ipairs({ "draw", "assemble" }) do
			local spec = JOBS[id]
			table.insert(jobs, { id = id, title = spec.title, description = spec.description,
				blocked = jobBlock(state, id, stock, common) })
		end
		return { copperWire = stock and stock.copperWire or 0,
			inductionRing = stock and stock.inductionRing or 0, jobs = jobs }
	end

	return W
end

return Workshop

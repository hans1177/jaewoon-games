--!nonstrict
-- Exact existing venues only. A performance is a civic booking/settlement,
-- not permission to play a particular song or evidence that a model streamed.
local Theatre = {}
local PARTNER = { london = "veracruz", veracruz = "london" }
local REPORTS = { "art_theater", "lang_translation" }
local FEE, WINDOW, PROFESSIONAL_LEVEL = 40, 180, 5
local PROGRAMS = {
	{ id = "classic", title = "실내 악단의 첫 정기 연주",
		rehearsal = "악장이 객석을 가리켰다. “맨 뒤 자리에서도 둘째 선율이 들리는지 봐 주시오.” 저녁 전까지 악단은 같은 구절을 세 번 고쳐 맞췄다.",
		ending = "마지막 음이 잦아들었는데도 뒷줄 관객은 잠시 자리에서 일어나지 않았다. 악장은 그 침묵이 제일 정확한 박수라고 했다." },
	{ id = "opera", title = "오페라 초연 · 돌아오지 않는 배",
		rehearsal = "대본 작가가 마지막 장을 덮었다. “배가 돌아오지 않아도, 기다린 사람의 이야기는 끝나지 않아요.” 작곡가는 그 한 줄을 마지막 아리아로 옮겼다.",
		ending = "배 그림자가 막 뒤에서 사라졌다. 혼자 남은 가수의 마지막 노래가 끝나자, 관객은 늦게야 무대가 비었다는 걸 알아차렸다." },
}

local function key(label, portId)
	return "culture-theatre:" .. label .. ":" .. portId
end

function Theatre.create(D, S)
	local V = {}
	local venueYear
	for _, building in (D.PortBuildings and D.PortBuildings.Landmarks) or {} do
		if building.id == "theater" then venueYear = building.since; break end
	end
	local function venue(state, portId)
		local asset = D.AssetIds and D.AssetIds["Town/" .. portId .. "_bld_theater"]
		return PARTNER[portId] ~= nil and venueYear ~= nil and type(asset) == "number" and asset > 0
			and D.Ports and D.Ports.Ports[portId] ~= nil
			and D.PortEras and D.PortEras.isOpen(portId, S.State.year(state))
			and S.State.year(state) >= venueYear and S.Harbor.level(state, portId) >= 4
	end
	local function legal(state, portId)
		local tariff = S.Econ and S.Econ.tariffPolicy and S.Econ.tariffPolicy(state, portId)
		return type(tariff) == "table" and tariff.closed == false
	end

	local function archiveOpen(state, portId)
		return S.Econ and S.Econ.theaterArchiveOpen and S.Econ.theaterArchiveOpen(state, portId) == true
	end

	function V.view(state)
		local portId, day = state.portId, state.day
		local partner = PARTNER[portId]
		if not partner or type(day) ~= "number" or not venue(state, portId) then return nil end
		local last = state.academy and state.academy.last or {}
		local started, sent = last[key("local", portId)], last[key("local", partner)]
		local hosted = last[key("host", portId)]
		local label = D.Ports.Ports[partner].name
		local hasInvite = type(sent) == "number" and day >= sent and hosted == nil and venue(state, partner)
		local isExpired = hasInvite and day - sent > WINDOW
		local archived = isExpired and archiveOpen(state, portId)
		if hasInvite and (not isExpired or archived) then
			if state.pendingBattle or not legal(state, portId) then return { title = "공연 초청", text = "공연을 지금 열 수 없어요." } end
			if archived then
				return { title = "지난 초청 재상연", text = "보관한 큐북으로 " .. label .. "의 지난 초청 공연을 한 번 올릴 수 있어요.",
					action = "host", archived = true }
			end
			return { title = "공연 초청", text = label .. "에서 준비한 공연을 이 도시에서 올릴 수 있어요.", action = "host" }
		end
		if hosted ~= nil then return { title = "도시 공연", text = "다른 도시의 초청 공연을 기록했어요." } end
		if started ~= nil then
			local status = if last[key("host", partner)] ~= nil then label .. " 초청 공연을 마쳤어요."
				elseif day - started > WINDOW then
					if venue(state, partner) and archiveOpen(state, partner) then label .. "에서 보관한 큐북으로 초청 공연을 이어갈 수 있어요."
					else "초청 기간이 끝났어요."
				elseif venue(state, partner) then label .. "에서도 공연을 올릴 수 있어요." else label .. "의 극장이 열려야 초청을 진행할 수 있어요."
			return { title = "도시 공연", text = status }
		end
		for _, id in REPORTS do
			if not (state.discovered and state.discovered[id] == true and state.reported and state.reported[id] == true) then
				return { title = "도시 공연", text = "예술의 ‘극장’과 언어학의 ‘번역서’를 모두 보고하세요." }
			end
		end
		if state.coins < FEE then return { title = "도시 공연", text = "공연 운영비 " .. FEE .. "코인이 필요해요." } end
		if state.pendingBattle or not legal(state, portId) then return { title = "도시 공연", text = "공연을 지금 열 수 없어요." } end
		return { title = "도시 공연", text = "이 도시에서 공연을 열면 다른 도시 극장의 초청으로 이어져요.", action = "open", fee = FEE }
	end

	-- Both programs use the same established venue. No exclusive choice,
	-- no new admission charge or reward, and no asset/audio loading side effects.
	function V.programs(state)
		local portId = state.portId
		if type(state.day) ~= "number" or not venue(state, portId) then return nil end
		local last = state.academy and state.academy.last or {}
		local qualified = type(last[key("local", portId)]) == "number" or type(last[key("host", portId)]) == "number"
		local level = S.Harbor.level(state, portId)
		local adopted = S.Econ and S.Econ.performanceRepertoryOpen and S.Econ.performanceRepertoryOpen(state, portId) == true
		local why = if level < PROFESSIONAL_LEVEL then "항구를 5단계까지 투자하세요."
			elseif not qualified then "이 공연장에서 기존 지역 공연 또는 초청 공연을 먼저 마치세요."
			elseif not adopted then "예술의 ‘극장’과 ‘번역서’를 보고하고, 이 도시의 기술표에서 ‘공연 편성법’을 실용화하세요."
			elseif state.pendingBattle or state.war or state.seaBoss or state.voyageChoice or not legal(state, portId)
			then "항구에 안정적으로 돌아온 뒤 공연을 진행하세요." else nil
		local rows = {}
		for _, program in ipairs(PROGRAMS) do
			local prepared = last[key(program.id .. "-rehearsal", portId)]
			local done = last[key(program.id .. "-show", portId)]
			local step = if type(done) == "number" then "done" elseif type(prepared) == "number" then "show" else "rehearsal"
			table.insert(rows, {
				id = program.id, title = program.title, step = step,
				text = if step == "done" then program.ending elseif step == "show" then program.rehearsal else nil,
				action = if not why and step ~= "done" then program.id .. "-" .. step else nil,
			})
		end
		return { portId = portId, level = level, requiredLevel = PROFESSIONAL_LEVEL, why = why, rows = rows,
			technologyId = "performance_repertory", technologyReady = adopted == true }
	end

	function V.play(state, p)
		if type(p) == "table" and type(p.kind) == "string"
			and (string.match(p.kind, "^classic%-") or string.match(p.kind, "^opera%-")) then
			local programView = V.programs(state)
			for _, row in programView and programView.rows or {} do
				if row.action and p.kind == row.action then
					-- An existing local/host record was required above.
					state.academy.last[key(row.action, state.portId)] = state.day
					return true, row.title .. (if row.step == "show" then " 공연을 마쳤어요." else " 리허설을 마쳤어요.")
				end
			end
			return false, "이 공연장의 현재 단계에서 진행할 수 없는 공연이에요."
		end
		local v = V.view(state)
		if type(p) ~= "table" or not v or not v.action or p.kind ~= v.action then
			return false, "지금 진행할 수 있는 공연이 없어요."
		end
		state.academy = state.academy or { last = {}, shown = {}, presented = 0, expos = 0 }
		state.academy.last = state.academy.last or {}
		if v.action == "open" then
			state.coins -= FEE
			state.academy.last[key("local", state.portId)] = state.day
			return true, D.Ports.Ports[state.portId].name .. "에서 공연을 열었어요. 다른 도시 극장이 열려 있으면 그곳에서 초청 공연을 이어갈 수 있어요."
		end
		state.academy.last[key("host", state.portId)] = state.day
		return true, D.Ports.Ports[state.portId].name .. (if v.archived then "에서 지난 초청을 재상연했어요." else "의 초청 공연을 마쳤어요.")
	end
	return V
end
return Theatre

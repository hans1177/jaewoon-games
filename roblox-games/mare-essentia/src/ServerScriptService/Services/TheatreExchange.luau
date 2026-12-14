--!nonstrict
-- Exact existing venues only. A performance is a civic booking/settlement,
-- not permission to play a particular song or evidence that a model streamed.
local Theatre = {}
local PARTNER = { london = "veracruz", veracruz = "london" }
local REPORTS = { "art_theater", "lang_translation" }
local FEE, WINDOW = 40, 180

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

	function V.play(state, p)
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

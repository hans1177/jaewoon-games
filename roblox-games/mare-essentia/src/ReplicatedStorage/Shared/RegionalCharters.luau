--!nonstrict
-- 세 지역의 시뮬레이션 외교 기록. 소유자·속국·정치 체제에는 쓰지 않는다.
local Catalog = require(script.Parent.ColonialCharterRegions)
local PortEras = require(script.Parent.PortEras)

local P = {}
local TREND_DAYS, RECENT_DAYS, MAX_ROUTES = 120, 60, 16
local LOCAL_REVIEW = 120
local LEVELS = { autonomy = true, trade_post = true, protection = true, reasserted = true, independent = true }
local TITLES = {
	autonomy = "현지 자치 유지", trade_post = "교역소 협정", protection = "상호 보호 협정",
	reasserted = "지역 권한 재확인", independent = "독립 확인",
}
local CONFLICT_TITLES = { resistance = "현지 저항", rebellion = "항구 반란", revolution = "체제 혁명", war = "교전 확인" }
local DISCOUNT = { trade_post = 0.92, protection = 0.88 }
local byPort = {}
for _, row in ipairs(Catalog) do byPort[row.portId] = row end

local function num(value)
	return type(value) == "number" and value == value and math.abs(value) < 1e12
end

local function dayOf(value)
	return num(value) and value >= 0 and value == math.floor(value)
end

local function worldYear(w, day)
	return (w.startYear or 1517) + math.floor(day / 365)
end

local function partnerOpen(config, id, year)
	for _, partner in ipairs(config.partners) do
		if partner.id == id and year >= partner.since then return true end
	end
	return false
end

local function region(w, config, day)
	local town = w.towns[config.portId]
	if not town or town.country ~= config.localCountry or not PortEras.isOpen(config.portId, worldYear(w, day)) then return nil end
	return town
end

local function government(st, town, ownerOf)
	local own = ownerOf(st, town.id, town)
	return own, st.states[own]
end

local function ledger(st)
	if not st.regionalCharters then st.regionalCharters = { cases = {}, traffic = {}, conflicts = {} } end
	return st.regionalCharters
end

-- 실제 재고가 양쪽 마을 장부에서 이동한 뒤에만 호출. 개별 플레이어의 추정 항로·관세·총 GDP는 근거가 아니다.
function P.record(w, st, from, to, quantity, ownerOf)
	if not from or not to or from == to or (not byPort[from.id] and not byPort[to.id])
		or not num(quantity) or quantity <= 0.001 or not dayOf(w.day) then return end
	local function side(localTown, remote, outgoing)
		local config = byPort[localTown.id]
		if not config or region(w, config, w.day) ~= localTown then return end
		local localId, A = government(st, localTown, ownerOf)
		local remoteId, B = government(st, remote, ownerOf)
		local year = worldYear(w, w.day)
		if localId ~= config.localCountry or not A or not B or remoteId == localId or not partnerOpen(config, remoteId, year)
			or not PortEras.isOpen(remote.id, year) then return end
		local t = ledger(st).traffic
		if not t[localTown.id] then t[localTown.id] = {} end
		local group = t[localTown.id]
		local flow = group[remote.id]
		if not flow or flow.partner ~= remoteId or flow.first + TREND_DAYS <= w.day then
			local stale, n = nil, 0
			for id, r in pairs(group) do
				n += 1
				if r.first + TREND_DAYS <= w.day and (not stale or id < stale) then stale = id end
			end
			if not flow and n >= MAX_ROUTES then
				if not stale then return end
				group[stale] = nil
			end
			flow = { partner = remoteId, first = w.day, inbound = 0, outbound = 0, inDays = 0, outDays = 0, lastIn = -1, lastOut = -1 }
			group[remote.id] = flow
		end
		if outgoing then
			flow.outbound = math.min(1000000, flow.outbound + quantity)
			if flow.lastOut ~= w.day then flow.lastOut, flow.outDays = w.day, flow.outDays + 1 end
		else
			flow.inbound = math.min(1000000, flow.inbound + quantity)
			if flow.lastIn ~= w.day then flow.lastIn, flow.inDays = w.day, flow.inDays + 1 end
		end
	end
	side(from, to, true)
	side(to, from, false)
end

local function agreement(A, B, day, strong)
	if not A or not B or A == B or A.war or B.war then return nil end
	local AB = A.pacts and A.pacts[B.id]
	local BA = B.pacts and B.pacts[A.id]
	local a = A.rel and A.rel[B.id]
	local b = B.rel and B.rel[A.id]
	if not num(a) or not num(b) or not num(A.honor) or not num(B.honor) or A.honor < 0.5 or B.honor < 0.5 then return nil end
	-- 양쪽 신용과 관계를 따로 확인한다. 기존 일반 협정의 >25/>10 신뢰 조건은 완화하지 않는다.
	if strong and (a < 50 or b < 50) or not strong and not ((a > 25 and b > 10) or (b > 25 and a > 10)) then return nil end
	if AB or BA then
		if not AB or not BA or (AB.kind ~= "trade" and AB.kind ~= "passage") or AB.kind ~= BA.kind
			or not dayOf(AB.untilDay) or AB.untilDay ~= BA.untilDay or AB.untilDay <= day then return nil end
		return AB.untilDay, "native:" .. AB.kind
	end
	-- 이 항구에 한정한 두 NPC 정부의 별도 협약. 국가 전체 조약·관계도에는 쓰지 않는다.
	-- 거래 증거와 현지 시설은 호출자가 앞에서 검증한다. 한쪽이라도 거절하면 승인값이 없다.
	local function consents(realm)
		return num(realm.stab) and realm.stab >= 0.55 and realm.honor >= 0.65
			and realm.focus and num(realm.focus.trade) and realm.focus.trade >= 0.12
	end
	if consents(A) and consents(B) then return day + 90, "regional" end
	return nil
end

local function alliance(A, B)
	return A.allies and B.allies and A.allies[B.id] == true and B.allies[A.id] == true
end

local function readiness(w, town, cityRow, strong)
	local coverage = if w.regionalMarketCoverage then w.regionalMarketCoverage(town) else nil
	local stage = if strong then 3 else 2
	return num(town.stage) and town.stage >= stage and num(town.stability) and town.stability >= (if strong then 0.68 else 0.55)
		and num(coverage) and coverage >= (if strong then 0.92 else 0.78)
		and cityRow and num(cityRow.unrest) and cityRow.unrest <= (if strong then 0.34 else 0.54)
end

local function witnessed(flow, day, strong)
	local n, volume = if strong then 8 else 4, if strong then 12 else 5
	return flow and flow.first <= day and day < flow.first + TREND_DAYS
		and flow.lastIn >= day - RECENT_DAYS and flow.lastOut >= day - RECENT_DAYS
		and flow.inDays >= n and flow.outDays >= n and flow.inbound >= volume and flow.outbound >= volume
end

type Evidence = { partner: string, untilDay: number, score: number, expires: number, authority: string }
local function evidence(w, st, cfg, town, A, route, day, ownerOf, strong, expectedAuthority): Evidence?
	if not route or not A or not readiness(w, town, st.ports[town.id], strong) then return nil end
	local R = w.towns[route]
	local data = st.regionalCharters
	local rows = data and data.traffic[town.id]
	local flow = rows and rows[route]
	if not R or not witnessed(flow, day, strong) or not PortEras.isOpen(route, worldYear(w, day)) then return nil end
	local rn, B = government(st, R, ownerOf)
	if rn ~= flow.partner or not partnerOpen(cfg, rn, worldYear(w, day)) then return nil end
	local untilDay, authority = agreement(A, B, day, strong)
	if not untilDay or not authority or (expectedAuthority and authority ~= expectedAuthority) or (strong and not alliance(A, B)) then return nil end
	return { partner = rn, untilDay = untilDay, score = math.min(flow.inbound, flow.outbound), expires = flow.first + TREND_DAYS, authority = authority }
end

-- 기존 국가 시뮬레이션이 확정한 전후의 관할만 관찰한다.
function P.capture(w, st, ownerOf)
	local prev = {}
	for _, cfg in ipairs(Catalog) do
		local town = region(w, cfg, w.day)
		if town then
			prev[town.id] = { owner = ownerOf(st, town.id, town), liege = st.liege[cfg.localCountry] }
		end
	end
	return prev
end


-- 저항은 도시 불만과 현지 치안의 실제 동시 신호다. 평화적 협정과는 다른 기록이며 전투를 시작하지 않는다.
function P.observeResistance(w, st, ownerOf, logEvent)
	local day = w.day
	if not dayOf(day) then return end
	local data = ledger(st)
	for _, cfg in ipairs(Catalog) do
		local town = region(w, cfg, day)
		if not town then continue end
		local authority, A = government(st, town, ownerOf)
		local city = st.ports[town.id]
		local row = data.conflicts[town.id]
		local foreign = authority ~= cfg.localCountry
		local visibleUnrest = city and num(city.unrest) and city.unrest >= 0.68 and num(town.stability) and town.stability <= 0.52
		local domesticCrisis = A and num(A.stab) and A.stab <= 0.34 and A.soc and num(A.soc.unrest) and A.soc.unrest >= 0.45
		if A and visibleUnrest and (foreign or domesticCrisis) then
			if not row or row.stage == "resistance" and row.authority ~= authority then
				data.conflicts[town.id] = { stage = "resistance", localId = cfg.localCountry, authority = authority,
					started = day, since = day, lastUnrest = day }
				logEvent(st, authority, "regional_resistance", string.format("%s · 현지 저항 신호 확인", town.name or town.id))
			elseif row.stage == "resistance" and row.authority == authority then
				row.lastUnrest = day
			end
		elseif row and row.stage == "resistance" and row.lastUnrest + TREND_DAYS <= day then
			data.conflicts[town.id] = nil
		end
	end
end

-- 호출자는 기존 항구 반란 로직에서 실제 점유 종료가 기록된 줄만 사용한다.
function P.noteRebellion(w, st, portId, priorAuthority, currentAuthority)
	local data = st.regionalCharters
	local row = data and data.conflicts[portId]
	if not row or row.stage ~= "resistance" or row.started >= w.day or row.authority ~= priorAuthority
		or row.localId == priorAuthority or not currentAuthority or currentAuthority == priorAuthority then return false end
	row.stage, row.since, row.nativeEventDay = "rebellion", w.day, w.day
	row.opponent = priorAuthority
	return true
end

-- 국가의 기존 혁명 분기에서 체제가 실제 교체된 경우만 인정한다. 정권 선거·투표는 제공하지 않는다.
function P.noteRevolution(st, actor, oldRegime, newRegime)
	local data = st.regionalCharters
	if not data or not oldRegime or not newRegime or oldRegime == newRegime then return end
	for _, row in pairs(data.conflicts) do
		if row.stage == "resistance" and row.localId == actor and row.authority == actor and row.started < st.day then
			row.stage, row.since, row.nativeEventDay = "revolution", st.day, st.day
		end
	end
end

local function sidesAtWar(st, a, b)
	local A, B = st.states[a], st.states[b]
	return A and B and A.war and B.war and A.war.foe == b and B.war.foe == a
end

local function observeNativeWar(w, st, town, row, ownerOf, logEvent)
	if not row or (row.stage ~= "rebellion" and row.stage ~= "revolution") or not row.opponent
		or row.since >= w.day or not sidesAtWar(st, row.localId, row.opponent) then return end
	local control = ownerOf(st, town.id, town)
	if control ~= row.localId and control ~= row.opponent then return end
	for _, event in ipairs(st.log) do
		if event.kind == "war" and event.day == w.day and (event.id == row.localId or event.id == row.opponent) then
			row.stage, row.since, row.warDay = "war", w.day, w.day
			logEvent(st, row.localId, "regional_native_war", string.format("%s · 기존 교전 확인", town.name or town.id))
			return
		end
	end
end

function P.conflictView(w, st, portId, ownerOf)
	local cfg = byPort[portId]
	local town = cfg and region(w, cfg, w.day)
	local data = st.regionalCharters
	local row = data and data.conflicts[portId]
	if not town or not row then return nil end
	local active
	if row.stage == "war" then
		local here = ownerOf(st, portId, town)
		active = (here == row.localId or here == row.opponent) and sidesAtWar(st, row.localId, row.opponent) == true
	elseif row.stage == "resistance" then
		local here = ownerOf(st, portId, town)
		active = here == row.authority and row.lastUnrest + 30 >= w.day
	else
		-- 반란·혁명은 이미 일어난 기록이다. 플레이어 전투 가능 여부가 아니다.
		active = false
	end
	return { stage = row.stage, label = CONFLICT_TITLES[row.stage], active = active, localId = row.localId,
		authority = row.authority, started = row.started, since = row.since, opponent = row.opponent,
		nativeEventDay = row.nativeEventDay, warDay = row.warDay }
end

function P.step(w, st, ownerOf, prior, logEvent)
	local day = w.day
	if not dayOf(day) or (st.regionalCharters and st.regionalCharters.lastReview == day) then return end
	local data = ledger(st)
	data.lastReview = day
	local function transition(cfg, kind, reason, partnerId, remotePort, ends, authority)
		local old = data.cases[cfg.portId]
		if old and old.kind == kind and old.partner == partnerId and old.remotePort == remotePort and old.authority == authority then
			if ends then old.ends = ends end
			return
		end
		data.cases[cfg.portId] = { kind = kind, since = day, partner = partnerId, remotePort = remotePort, ends = ends, authority = authority, reason = reason }
		if kind == "autonomy" and old == nil then return end -- 기존 자치 상태만으로 세계 뉴스를 채우지 않는다.
		local localName = w.towns[cfg.portId].name or cfg.portId
		logEvent(st, cfg.localCountry, "regional_charter", string.format("%s · %s", localName, TITLES[kind]))
	end

	for _, cfg in ipairs(Catalog) do
		local town = region(w, cfg, day)
		if not town then continue end
		observeNativeWar(w, st, town, data.conflicts[town.id], ownerOf, logEvent)
		local localId, A = government(st, town, ownerOf)
		local row = data.cases[town.id]
		local old = prior and prior[town.id]
		if localId ~= cfg.localCountry or not A or st.liege[cfg.localCountry] then
			data.cases[town.id] = nil -- 다른 관할에 우리 협약을 이어 붙이지 않는다.
			data.traffic[town.id] = nil
			continue
		end
		if old and old.owner and old.owner ~= localId then
			if old.liege and not st.liege[cfg.localCountry] then
				transition(cfg, "independent", "종속 관계가 끝났고 현지 정부가 확인됐어요.")
			else
				transition(cfg, "reasserted", "점유가 끝나 이 항구의 현지 관할이 확인됐어요.")
			end
			data.traffic[town.id] = nil
			continue
		end
		if row and (row.kind == "independent" or row.kind == "reasserted") and day - row.since < LOCAL_REVIEW then continue end
		if row and DISCOUNT[row.kind] then
			local proof = evidence(w, st, cfg, town, A, row.remotePort, day, ownerOf, false, row.authority)
			if not proof or proof.partner ~= row.partner then
				transition(cfg, "reasserted", "상호 근거가 끊겨 협약을 닫았어요. 소유는 그대로예요.")
				data.traffic[town.id] = nil
			else
				local protected = evidence(w, st, cfg, town, A, row.remotePort, day, ownerOf, true, row.authority)
				local kind = if protected and protected.partner == proof.partner and (day - row.since >= 60 or row.kind == "protection")
					then "protection" else "trade_post"
				local reason = if kind == "protection" then "교역과 기존 동맹 확인. 현지 행정권은 그대로예요."
					elseif row.kind == "protection" then "보호 합의는 끝났고 기존 무역 협약만 유지해요." else row.reason
				transition(cfg, kind, reason, proof.partner, row.remotePort, math.min(proof.untilDay, proof.expires, day + 90), row.authority)
			end
			continue
		end
		if not readiness(w, town, st.ports[town.id], false) then continue end
		if not row or row.kind ~= "autonomy" then
			transition(cfg, "autonomy", "현지 관할과 시장이 확인됐어요. 소유는 그대로예요.")
			continue
		end
		local best, bestNation, bestScore, bestEnds, bestAuthority
		for route in pairs(data.traffic[town.id] or {}) do
			local proof = evidence(w, st, cfg, town, A, route, day, ownerOf, false)
			if proof and (not best or proof.score > bestScore or (proof.score == bestScore and route < best)) then
				best, bestNation, bestScore, bestEnds, bestAuthority = route, proof.partner, proof.score, math.min(proof.untilDay, proof.expires, day + 90), proof.authority
			end
		end
		if best then
			local reason = if bestAuthority == "regional" then "실제 양방향 교역을 바탕으로 양측 정부가 이 항구만 승인했어요."
				else "양방향 거래와 상호 협정 확인. 현지 행정은 그대로예요."
			transition(cfg, "trade_post", reason, bestNation, best, bestEnds, bestAuthority)
		end
	end
end

-- 외교/거래 화면의 조회는 즉시 다시 검증한다. 저장된 이름만으로 금수나 관할을 바꾸지 않는다.
function P.view(w, st, portId, ownerOf)
	local cfg = byPort[portId]
	local town = cfg and region(w, cfg, w.day)
	local data = st.regionalCharters
	local row = data and data.cases[portId]
	if not (town and row) then return nil end
	local localId, A = government(st, town, ownerOf)
	if localId ~= cfg.localCountry or not A or st.liege[cfg.localCountry] then return nil end
	local kind, partner, remaining = row.kind, row.partner, nil
	if DISCOUNT[kind] then
		local proof = evidence(w, st, cfg, town, A, row.remotePort, w.day, ownerOf, kind == "protection", row.authority)
		if not proof or not row.ends or row.ends <= w.day then
			return { portId = portId, portName = town.name, label = "협약 중지", kind = "suspended", owner = localId,
				councilLabel = cfg.councilLabel, reason = "현지 주권은 유지됐지만 기존 협약 조건을 다시 확인해야 해요." }
		end
		remaining = math.max(0, math.min(row.ends, proof.untilDay, proof.expires) - w.day)
	end
	return { portId = portId, portName = town.name, label = TITLES[kind], kind = kind, owner = localId, partner = partner,
		councilLabel = cfg.councilLabel, reason = row.reason, remaining = remaining, authority = row.authority,
		partnerName = (if partner == "portugal" then "포르투갈" elseif partner == "netherlands" then "네덜란드" else nil) }
end

function P.discount(w, st, portId, home, ownerOf)
	-- 같은 종주국을 둔 이웃이 아니라 실제 협약 상대 본국만 적용한다.
	if st.liege[home] then return nil end
	local data = st.regionalCharters
	local row = data and data.cases[portId]
	if not row or row.partner ~= home or not DISCOUNT[row.kind] then return nil end
	local view = P.view(w, st, portId, ownerOf)
	return if view and view.remaining and view.remaining > 0 then DISCOUNT[view.kind] else nil, view
end

function P.overview(w, st, ownerOf)
	local rows = {}
	for _, cfg in ipairs(Catalog) do
		local row = P.view(w, st, cfg.portId, ownerOf)
		if row then table.insert(rows, row) end
	end
	return rows
end

function P.conflictOverview(w, st, ownerOf)
	local rows = {}
	for _, cfg in ipairs(Catalog) do
		local row = P.conflictView(w, st, cfg.portId, ownerOf)
		if row then
			row.portId, row.portName = cfg.portId, w.towns[cfg.portId].name
			table.insert(rows, row)
		end
	end
	return rows
end

function P.snapshot(st)
	return st.regionalCharters
end

function P.restore(w, st, raw)
	st.regionalCharters = nil
	if type(raw) ~= "table" or type(raw.cases) ~= "table" or type(raw.traffic) ~= "table"
		or not dayOf(w.day) or (raw.lastReview ~= nil and (not dayOf(raw.lastReview) or raw.lastReview > w.day)) then return end
	local out = { cases = {}, traffic = {}, conflicts = {}, lastReview = raw.lastReview }
	local year = worldYear(w, w.day)
	for _, cfg in ipairs(Catalog) do
		local town = region(w, cfg, w.day)
		if not town then continue end
		local id = town.id
		local clash = type(raw.conflicts) == "table" and raw.conflicts[id]
		if type(clash) == "table" and CONFLICT_TITLES[clash.stage] and clash.localId == cfg.localCountry
			and type(clash.authority) == "string" and st.states[clash.authority]
			and dayOf(clash.started) and dayOf(clash.since) and clash.started <= clash.since and clash.since <= w.day
			and dayOf(clash.lastUnrest) and clash.started <= clash.lastUnrest and clash.lastUnrest <= w.day
			and (clash.stage == "resistance" or (dayOf(clash.nativeEventDay) and clash.nativeEventDay > clash.started and clash.nativeEventDay <= clash.since))
			and (clash.stage ~= "war" or (dayOf(clash.warDay) and clash.warDay == clash.since and clash.warDay > clash.nativeEventDay
				and type(clash.opponent) == "string" and clash.opponent == clash.authority and clash.opponent ~= cfg.localCountry)) then
			out.conflicts[id] = { stage = clash.stage, localId = clash.localId, authority = clash.authority, started = clash.started,
				since = clash.since, lastUnrest = clash.lastUnrest, nativeEventDay = clash.nativeEventDay, warDay = clash.warDay,
				opponent = if clash.opponent == clash.authority and clash.opponent ~= cfg.localCountry then clash.opponent else nil }
		end
		local row = raw.cases[id]
		if type(row) == "table" and LEVELS[row.kind] and dayOf(row.since) and row.since <= w.day and type(row.reason) == "string" then
			if not DISCOUNT[row.kind] then
				out.cases[id] = { kind = row.kind, since = row.since, reason = row.reason }
			elseif type(row.partner) == "string" and partnerOpen(cfg, row.partner, year) and st.states[row.partner]
				and type(row.remotePort) == "string" and w.towns[row.remotePort] and dayOf(row.ends)
				and (row.authority == "regional" or row.authority == "native:trade" or row.authority == "native:passage")
				and row.ends >= row.since and row.ends <= w.day + 90 then
				out.cases[id] = { kind = row.kind, since = row.since, reason = row.reason,
					partner = row.partner, remotePort = row.remotePort, ends = row.ends, authority = row.authority }
			end
		end
		local group = raw.traffic[id]
		if type(group) ~= "table" then continue end
		local keys = {}
		for route in pairs(group) do if type(route) == "string" and route ~= id and w.towns[route] then table.insert(keys, route) end end
		table.sort(keys)
		local kept = {}
		for _, route in ipairs(keys) do
			local f = group[route]
			if type(f) == "table" and type(f.partner) == "string" and partnerOpen(cfg, f.partner, year) and st.states[f.partner]
				and dayOf(f.first) and f.first <= w.day and f.first + TREND_DAYS > w.day
				and num(f.inbound) and f.inbound >= 0 and f.inbound <= 1000000 and num(f.outbound) and f.outbound >= 0 and f.outbound <= 1000000
				and dayOf(f.inDays) and f.inDays <= TREND_DAYS and dayOf(f.outDays) and f.outDays <= TREND_DAYS
				and ((f.inDays == 0 and f.inbound == 0 and f.lastIn == -1) or (f.inDays > 0 and f.inbound > 0
					and dayOf(f.lastIn) and f.lastIn >= f.first and f.lastIn <= w.day and f.inDays <= f.lastIn - f.first + 1))
				and ((f.outDays == 0 and f.outbound == 0 and f.lastOut == -1) or (f.outDays > 0 and f.outbound > 0
					and dayOf(f.lastOut) and f.lastOut >= f.first and f.lastOut <= w.day and f.outDays <= f.lastOut - f.first + 1)) then
				kept[route] = table.clone(f)
				if #keys > MAX_ROUTES then
					local n = 0
					for _ in pairs(kept) do n += 1 end
					if n >= MAX_ROUTES then break end
				end
			end
		end
		if next(kept) then out.traffic[id] = kept end
	end
	st.regionalCharters = out
end

return P

--!nonstrict
-- Source-backed farm plans and same-player snapshot preparation; no remote access.
-- The host and world rights are resolved by the server from its current state.
local F = {}

local plots = {}
local byPort = {}
local function plot(id, port, label, specialty, product, asset, anchor, count, orchard, seedRequired)
	local row = table.freeze({ id = id, port = port, name = label, specialty = specialty, product = product,
		asset = asset, anchor = anchor, count = count, seedRequired = seedRequired == true, orchard=type(orchard)=="table" or nil,
		plantId=orchard and orchard.plantId,cargoKey=orchard and orchard.cargoKey,cargoId=orchard and orchard.cargoId,
		minCareDays=if orchard then 2 else nil,growDays=if orchard then 8 else nil,afterCareDays=if orchard then 3 else nil })
	plots[id], byPort[port] = row, row
end

-- Existing PortScene pasture/farmland, canonical Ports product, and exact active asset key.
-- Orchard stays a supported specialization but is not advertised until there is an exact
-- approved orchard + native produce credit + canonical crop commodity (not a substitute).
plot("london_sheep", "london", "런던 양 방목지", "livestock", "wool", "Animals/sheep", "pasture", 1)
plot("amsterdam_dairy", "amsterdam", "암스테르담 소 방목지", "livestock", "milk", "Animals/cow", "pasture", 2)
plot("busan_rice", "busan", "부산 논", "crops", "rice", "Terrain/veg_rice_mature", "farmland", 2)
plot("osaka_rice", "osaka", "오사카 논", "crops", "rice", "Terrain/veg_rice_mature", "farmland", 2)
plot("cochin_rice", "cochin", "코친 논", "crops", "rice", "Terrain/veg_rice_mature", "farmland", 2)
plot("charleston_rice", "charleston", "찰스턴 논", "crops", "rice", "Terrain/veg_rice_mature", "farmland", 2)
plot("barcelona_sheep","barcelona","바르셀로나 양 방목지","livestock","wool","Animals/sheep","pasture",1)
plot("thessaloniki_sheep","thessaloniki","테살로니키 양 방목지","livestock","wool","Animals/sheep","pasture",1)
plot("hull_sheep","hull","헐 양 방목지","livestock","wool","Animals/sheep","pasture",1)
plot("edo_rice","edo","에도 논","crops","rice","Terrain/veg_rice_mature","farmland",2)
plot("incheon_rice","incheon","인천 논","crops","rice","Terrain/veg_rice_mature","farmland",2)
plot("cadiz_orange","cadiz","카디스 오렌지 과수원","orchard","orange","Terrain/veg_orange_tree","farmland",2,{plantId=138533299560669,cargoKey="Cargo/orange",cargoId=133283570163604})
plot("calicut_coconut","calicut","캘리컷 코코넛 과수원","orchard","coconut","Terrain/veg_coconut_palm_3","farmland",2,{plantId=97035715401174,cargoKey="Cargo/coconut",cargoId=118962435685618})
plot("mombasa_coconut","mombasa","몸바사 코코넛 과수원","orchard","coconut","Terrain/veg_coconut_palm_3","farmland",2,{plantId=97035715401174,cargoKey="Cargo/coconut",cargoId=118962435685618})
plot("marseille_orange","marseille","마르세유 오렌지 과수원","orchard","orange","Terrain/veg_orange_tree","farmland",2,{plantId=138533299560669,cargoKey="Cargo/orange",cargoId=133283570163604})
plot("genoa_orange","genoa","제노바 오렌지 과수원","orchard","orange","Terrain/veg_orange_tree","farmland",2,{plantId=138533299560669,cargoKey="Cargo/orange",cargoId=133283570163604})
plot("veracruz_maize","veracruz","베라크루스 옥수수밭","crops","maize","Terrain/crops-cornstagec","farmland",3,nil,true)
plot("havana_maize","havana","아바나 옥수수밭","crops","maize","Terrain/crops-cornstagec","farmland",3,nil,true)
plot("copenhagen_dairy","copenhagen","코펜하겐 소 방목지","livestock","milk","Animals/cow","pasture",2)
plot("gothenburg_sheep","gothenburg","예테보리 양 방목지","livestock","wool","Animals/sheep","pasture",1)
plot("stockholm_sheep","stockholm","스톡홀름 양 방목지","livestock","wool","Animals/sheep","pasture",1)
plot("venice_dairy","venice","베네치아 본토 소 방목지","livestock","milk","Animals/cow","pasture",2)
plot("canton_rice","canton","광저우 논","crops","rice","Terrain/veg_rice_mature","farmland",2)
plot("zanzibar_coconut","zanzibar","잔지바르 코코넛 과수원","orchard","coconut","Terrain/veg_coconut_palm_3","farmland",2,{plantId=97035715401174,cargoKey="Cargo/coconut",cargoId=118962435685618})
plot("lisbon_orange","lisbon","리스본 오렌지 과수원","orchard","orange","Terrain/veg_orange_tree","farmland",2,{plantId=138533299560669,cargoKey="Cargo/orange",cargoId=133283570163604})
plot("seville_orange","seville","세비야 오렌지 과수원","orchard","orange","Terrain/veg_orange_tree","farmland",2,{plantId=138533299560669,cargoKey="Cargo/orange",cargoId=133283570163604})
plot("istanbul_sheep","istanbul","이스탄불 양 방목지","livestock","wool","Animals/sheep","pasture",1)
plot("nagasaki_rice","nagasaki","나가사키 논","crops","rice","Terrain/veg_rice_mature","farmland",2)
F.Plots = table.freeze(plots)
local function plotById(id, portData, programs)
	local normal = plots[id]
	if normal then return normal end
	if type(id) ~= "string" then return nil end
	local product, imported = id:match("^([%w_]+):([%w_]+)$")
	local rule = product and programs and programs[product]
	local port = imported and portData and portData.Ports[imported]
	local good = product and portData and portData.Goods[product]
	-- Archived potato snapshots remain readable for old non-production callers.
	if not port or not good or (not rule and product ~= "potato") or (rule and rule.portId and imported ~= rule.portId) then return nil end
	local orchard = rule and rule.orchard == true
	return { id = id, port = imported, name = port.name .. " " .. good.name .. (if orchard then " 과수원" else " 농장"),
		specialty = if orchard then "orchard" else "crops", product = product, anchor = "farmland", count = rule and rule.outputQty or 2,
		portable = true, orchard = orchard, minCareDays = if orchard then rule.minCareDays else 1,
		growDays = if orchard then rule.growDays else 2, afterCareDays = if orchard then rule.afterCareDays else 1 }
end
F.Specialties = table.freeze({ livestock = "목축", orchard = "과수", crops = "작물" })
F.Actions = table.freeze({ FarmPermitStart = true, FarmStartBatch = true, FarmTend = true,
	FarmHarvest = true, FarmPermitReport = true, FarmOpen = true })

local MAX = 10000000
local thresholds = table.freeze({ 0, 4, 10, 20, 35 })
-- A native plot or an orchard can provide one durable first-harvest receipt.
-- Portable non-orchard crops retain their existing behavior. Snapshot validation
-- below still requires the matching action, day, site, revision and real cargo delta.
local function recordsFirstHarvest(spec)
	return spec.orchard == true or plots[spec.id] ~= nil
end
local phases = table.freeze({ assigned = true, growing = true, tended = true, in_escrow = true, licensed = true })
local function whole(n, lo, hi)
	return type(n) == "number" and n >= lo and n <= hi and n == math.floor(n)
end

local function token(t)
	return type(t) == "string" and #t >= 8 and #t <= 64 and t:match("^[%w_%-]+$") ~= nil
end

local function capacity(xp)
	local slots = 1
	for i, value in ipairs(thresholds) do if xp >= value then slots = i else break end end
	return slots
end

local function empty()
	return { version = 1, revision = 0, xp = 0, parcels = {} }
end

local function batch(raw)
	if type(raw) ~= "table" or not whole(raw.start, 0, MAX - 2) then return nil end
	if raw.tended ~= nil and not whole(raw.tended, raw.start + 1, MAX - 1) then return nil end
	if raw.seedCost ~= nil and (type(raw.seedCost) ~= "number" or raw.seedCost < 0 or raw.seedCost > 100000000
		or raw.seedCost ~= raw.seedCost) then return nil end
	return { start = raw.start, tended = raw.tended, seedCost = raw.seedCost }
end

function F.restore(raw, ports, programs)
	if raw == nil then return nil end
	if type(raw) ~= "table" or raw.version ~= 1 or not whole(raw.revision, 1, MAX)
		or not whole(raw.xp, 0, MAX) or type(raw.parcels) ~= "table" then return nil end
	local last = raw.last
	if type(last) ~= "table" or not token(last.requestId) or type(last.action) ~= "string" or not F.Actions[last.action]
		or type(last.siteId) ~= "string" or not plotById(last.siteId, ports, programs) then return nil end
	local t = raw.permit
	local trial = type(t) == "table" and plotById(t.siteId, ports, programs)
	if not trial or not phases[t.phase] or not whole(t.day, 0, MAX) then return nil end
	local work
	if t.phase == "growing" or t.phase == "tended" then
		work = batch(t.batch)
		if not work or work.start < t.day or (work.tended ~= nil) ~= (t.phase == "tended") then return nil end
	elseif t.batch ~= nil then return nil end
	local escrow = t.phase == "in_escrow"
	if escrow then
		if type(t.harvest) ~= "table" or t.harvest.product ~= trial.product or t.harvest.quantity ~= 1
			or not whole(t.harvest.day, t.day, MAX) then return nil end
	elseif t.harvest ~= nil then return nil end

	local parcels, usedPorts = {}, {}
	local count = 0
	for id, row in pairs(raw.parcels) do
		local spec = plotById(id, ports, programs)
		if spec and usedPorts[spec.port] then return nil end
		if spec then usedPorts[spec.port] = true end
		if not spec or type(row) ~= "table" or t.phase ~= "licensed" or row.specialty ~= spec.specialty
			or not whole(row.opened, t.day, MAX) then return nil end
		local work2 = if row.batch ~= nil then batch(row.batch) else nil
		if row.batch ~= nil and (not work2 or work2.start < row.opened) then return nil end
		count += 1
		if count > capacity(raw.xp) or count > 5 then return nil end
		local firstHarvest = row.firstHarvest
		if firstHarvest ~= nil then
			if not recordsFirstHarvest(spec) or type(firstHarvest) ~= "table" or firstHarvest.quantity ~= spec.count
				or not whole(firstHarvest.day, row.opened + (spec.growDays or 2), MAX)
				or not whole(firstHarvest.revision, 1, raw.revision) then return nil end
			firstHarvest = { day = firstHarvest.day, quantity = spec.count, revision = firstHarvest.revision }
		end
		parcels[id] = { specialty = spec.specialty, opened = row.opened, batch = work2, firstHarvest = firstHarvest }
	end
	if t.phase ~= "licensed" and (count ~= 0 or raw.xp ~= 0) then return nil end
	return { version = 1, revision = raw.revision, xp = raw.xp, parcels = parcels,
		last = { requestId = last.requestId, action = last.action, siteId = last.siteId },
		permit = { siteId = t.siteId, phase = t.phase, day = t.day, batch = work,
			harvest = if escrow then { product = t.harvest.product, quantity = 1, day = t.harvest.day } else nil } }
end

local function sameMarker(ledger, marker)
	return ledger ~= nil and ledger.revision == marker.revision and ledger.last.requestId == marker.requestId
		and ledger.last.action == marker.action and ledger.last.siteId == marker.siteId
end

-- Core must additionally keep its existing campaign/player snapshot stamp and mutation lock.
-- This guard only establishes which exact farm revision this acknowledged write represents.
local function sameValue(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not sameValue(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

function F.matches(raw, marker, ports, programs)
	return type(marker) == "table" and sameMarker(F.restore(raw, ports, programs), marker)
end

function F.writeDecision(previous, proposed, marker, ports, programs)
	if previous == nil and marker == nil and type(proposed) == "table" and proposed.farmOperator == nil then return "write" end
	if type(previous) ~= "table" or type(proposed) ~= "table" then return "stale" end
	local old = F.restore(previous.farmOperator, ports, programs)
	local new = F.restore(proposed.farmOperator, ports, programs)
	if (previous.farmOperator ~= nil and not old) or (proposed.farmOperator ~= nil and not new) then return "stale" end
	if not marker then
		if previous.farmOperator == nil and proposed.farmOperator == nil then return "write" end
		return if sameValue(old, new) then "write" else "stale"
	end
	if type(marker) ~= "table" or not whole(marker.revision, 1, MAX) or not sameMarker(new, marker) then return "stale" end
	if sameMarker(old, marker) then return if sameValue(old, new) then "replay" else "stale" end
	if (old and old.revision or 0) ~= marker.revision - 1 then return "stale" end
	-- A later batch or independent farm operation must not erase this exact clue.
	for id, row in (old and old.parcels) or {} do
		if row.firstHarvest and not (new.parcels[id] and sameValue(row.firstHarvest, new.parcels[id].firstHarvest)) then return "stale" end
	end
	for id, row in new.parcels do
		local lastPlot = old and old.parcels[id]
		local sample = row.firstHarvest
		if sample and not (lastPlot and lastPlot.firstHarvest) then
			local spec = plotById(id, ports, programs)
			local work = lastPlot and lastPlot.batch
			local before = previous.cargo and (previous.cargo[spec.product] or 0)
			local after = proposed.cargo and proposed.cargo[spec.product]
			if not recordsFirstHarvest(spec) or marker.action ~= "FarmHarvest" or marker.siteId ~= id or sample.revision ~= marker.revision
				or sample.day ~= proposed.day or row.batch ~= nil or not work or not work.tended
				or sample.day < math.max(work.start + (spec.growDays or 2), work.tended + (spec.afterCareDays or 1))
				or type(before) ~= "number" or after ~= before + sample.quantity then return "stale" end
		end
	end
	return "write"
end

local function readyDay(work, spec)
	return if work and work.tended then math.max(work.start + (spec and spec.growDays or 2),
		work.tended + (spec and spec.afterCareDays or 1)) else nil
end

-- Only canonical site/card/study definitions can be used; an imported commodity,
-- generic research level or a card acquired at a different port cannot qualify.
local function researchRoute(D, spec)
	local routes = D.FarmResearchRoutes or (D.Sites and D.Sites.FarmResearchRoutes)
	local r = routes and routes[spec.id]
	if type(r) ~= "table" or r.product ~= spec.product or type(r.siteId) ~= "string"
		or type(r.cardId) ~= "string" or type(r.studyId) ~= "string" or r.cardId == r.studyId then return nil end
	local book = D.Cards and D.Cards.ById
	local selected = book and book[r.studyId]
	local specimen = book and book[r.cardId]
	local study = selected and selected.research
	local field = if spec.specialty == "livestock" then "Zoology" else "Botany"
	if not specimen or specimen.field ~= field or not selected or selected.field ~= field or selected.visitPort ~= spec.port
		or not study or study.studyOnly ~= true or type(study.found) ~= "table" or not table.find(study.found, r.cardId)
		or type(study.reported) ~= "table" or not table.find(study.reported, r.cardId) then return nil end
	for _, site in (D.Sites and D.Sites.Sites) or {} do
		if site.id == r.siteId and site.portId == spec.port and table.find(site.pool, r.cardId) then return r, site, selected end
	end
	return nil
end

local function acquired(state, spec, r)
	local o = state.cardOrigins and state.cardOrigins[r.cardId]
	return state.discovered and state.discovered[r.cardId] == true and type(o) == "table"
		and o.method == "explore" and o.portId == spec.port and o.siteId == r.siteId and whole(o.day, 0, state.day)
end

local function reportRecord(D, state, spec, r)
	local B = D.Sites and D.Sites.BusanFarmStudy
	if B and spec.id == B.plotId and r.cardId == B.cardId and r.studyId == B.studyId and r.siteId == B.siteId then
		return B.localReport(state)
	end
	local raw = state.farmScholarReports and state.farmScholarReports[spec.id]
	local o = state.cardOrigins and state.cardOrigins[r.cardId]
	return type(raw) == "table" and o and raw.siteId == r.siteId and raw.cardId == r.cardId
		and raw.portId == spec.port and raw.studyId == r.studyId and state.reported and state.reported[r.cardId] == true
		and whole(raw.day, o.day, state.day) and raw or nil
end

function F.restoreScholarReports(raw)
	if type(raw) ~= "table" then return nil end
	local out = {}
	for id, rec in pairs(raw) do
		local p = plots[id]
		if not p or type(rec) ~= "table" or rec.portId ~= p.port or type(rec.siteId) ~= "string"
			or #rec.siteId > 64 or type(rec.cardId) ~= "string" or #rec.cardId > 64 or type(rec.studyId) ~= "string"
			or #rec.studyId > 64 or not whole(rec.day, 0, MAX)
			or (rec.studyDay ~= nil and not whole(rec.studyDay, rec.day, MAX)) then return nil end
		out[id] = { portId = rec.portId, siteId = rec.siteId, cardId = rec.cardId, studyId = rec.studyId,
			day = rec.day, studyDay = rec.studyDay, source = if rec.source == "busan_local_scholar" and id == "busan_rice" then rec.source else nil }
	end
	return out
end

-- Restore only the exact report/observation/study identity. Keep Busan's
-- original dedicated source proof and never conflate another port's record.
function F.restoreVerifiedScholarReports(D,raw,discovered,origins,reported,day)
	if type(raw)~="table" then return nil end
	local out={}
	local busan=D.Sites and D.Sites.BusanFarmStudy
	if busan then
		local previous=busan.restoreReport(raw,discovered,origins,reported,day)
		if previous and previous.busan_rice then out.busan_rice=previous.busan_rice end
	end
	for id,row in pairs(raw) do
		local spec=plots[id]
		local route=spec and D.Sites and D.Sites.FarmResearchRoutes and D.Sites.FarmResearchRoutes[id]
		if id=="busan_rice" or not route or type(row)~="table" then continue end
		local registered=F.restoreScholarReports({[id]=row})
		local exact=registered and registered[id]
		local origin=origins and origins[route.cardId]
		if not exact or exact.siteId~=route.siteId or exact.cardId~=route.cardId or exact.studyId~=route.studyId
			or not (discovered and discovered[route.cardId] and reported and reported[route.cardId])
			or type(origin)~="table" or origin.method~="explore" or origin.portId~=spec.port
			or origin.siteId~=route.siteId or not whole(origin.day,0,day) or not whole(exact.day,origin.day,day) then continue end
		if exact.studyDay then
			local proof=origins and origins[route.studyId]
			if not (discovered[route.studyId] and type(proof)=="table" and proof.portId==spec.port and proof.method=="research"
				and proof.day==exact.studyDay and whole(exact.studyDay,exact.day,day)) then exact.studyDay=nil end
		end
		out[id]=exact
	end
	return if next(out) then out else nil
end

function F.bind(D, S)
	local programs = D.FarmCultivationPrograms
	local fields = { potato = D.PotatoCultivation, maize = D.MaizeCultivation, apple = D.AppleOrchardStudy }
	local portData = D.Ports
	local function restore(r) return F.restore(r, portData, programs) end
	local A = {
		actions = F.Actions, restore = restore,
		matches = function(raw, marker) return F.matches(raw, marker, portData, programs) end,
		writeDecision = function(previous, nextData, marker) return F.writeDecision(previous, nextData, marker, portData, programs) end,
		studyPreserved = function(previous, nextData)
			for _, study in fields do if not study.canPreserve(D, previous, nextData) then return false end end
			return true
		end,
	}
	local function lawfulPlot(state, portable)
		if portable then
			local goodId = if portable == true then "potato" else portable
			local study = fields[goodId]
			local spec = study and plotById(goodId .. ":" .. state.portId, portData, programs)
			local real = spec and study.activeFarm(D, S, state)
			if not real then return nil, "지금 머문 항구에 사용할 수 있는 농장과 서재가 필요해요." end
			spec.anchor, spec.asset = real.scene, real.asset
			return spec
		end
		local spec = byPort[state.portId]
		if not spec then return nil, "이곳에는 확인된 농장이 없어요." end
		local port = D.Ports.Ports[spec.port]
		if not port or not D.Ports.Goods[spec.product] or not table.find(port.produces, spec.product)
			or type(D.AssetIds[spec.asset]) ~= "number" or D.AssetIds[spec.asset] <= 0
			or not D.PortEras.isOpen(spec.port, S.State.year(state)) then
			return nil, "현지 농장과 생산품이 함께 확인되지 않았어요."
		end
		-- Correct crop, not a processed-product or decorative stand-in.
		if (spec.specialty == "crops" or spec.orchard) and "Terrain/" .. tostring(D.PortBuildings.ruralCropAsset(spec.product, 1)) ~= spec.asset then
			return nil, "해당 작물의 현장 원본을 확인할 수 없어요."
		end
		if spec.orchard and (not spec.plantId or not spec.cargoKey or not spec.cargoId
			or D.AssetIds[spec.asset]~=spec.plantId or D.AssetIds[spec.cargoKey]~=spec.cargoId) then
			return nil,"과수원 나무와 실제 수확 화물의 등록 근거를 확인하세요."
		end
		local legal = S.Econ.cityInvestmentContext(state)
		local place = S.Econ.town(state, spec.port)
		if not legal or legal.embargo or legal.crisis or not place or not place.buildings or (place.buildings.farm or 0) < 1 then
			return nil, "현지 농사 허가와 운영 중인 농장을 확인해야 해요."
		end
		return spec
	end

	local function researchStatus(state, spec)
		if spec.portable then
			local research = fields[spec.product].view(D, S, state)
			if research and research.phase == "ready" then return "ready" end
			return "study", "현재 항구 서재에서 " .. D.Ports.Goods[spec.product].name .. " 재배 연구를 끝내세요."
		end
		local r, site, card = researchRoute(D, spec)
		if not r then return "held", "이 농산물의 현지 채집·보고·연구 경로가 아직 준비되지 않았어요." end
		local year = S.State.year(state)
		if (site.fromYear and year < site.fromYear) or (site.toYear and year > site.toYear)
			or (card.fromYear and year < card.fromYear) then return "era", "지금은 해당 항구 연구가 열리는 시대가 아니에요.", r end
		if not acquired(state, spec, r) then return "observe", site.name .. "에서 실제 표본 카드를 얻어야 해요.", r end
		local rec = reportRecord(D, state, spec, r)
		if not rec then return "report", "같은 항구 학자에게 현지 표본을 보고하세요.", r end
		local o = state.cardOrigins and state.cardOrigins[r.studyId]
		if not rec.studyDay or not state.discovered[r.studyId] or type(o) ~= "table"
			or o.method ~= "research" or o.portId ~= spec.port or o.day ~= rec.studyDay then
			return "study", "같은 항구 서재에서 이 작물·가축의 전문 연구를 끝내세요.", r
		end
		return "ready", nil, r
	end

	local function localScholar(state)
		return D.Facilities and S.Harbor and D.Facilities.has("scholar", state.portId, S.Harbor.level(state))
	end

	local courses={}
	for _, spec in pairs(plots) do
		local route=researchRoute(D,spec)
		if route then
			courses[route.cardId]={phase="observe",spec=spec,route=route}
			courses[route.studyId]={phase="study",spec=spec,route=route}
		end
	end
	function A.courseForCard(id)
		local course=courses[id]
		if course then return course.phase,course.spec,course.route end
	end
	function A.reportBlock(state,id)
		local phase,spec,r=A.courseForCard(id)
		if phase~="observe" then return "해당 현지 표본 기록을 확인할 수 없어요." end
		if state.portId~=spec.port or not localScholar(state) or not acquired(state,spec,r) then
			return "같은 항구에서 조사한 실제 표본만 현지 서재에 보고할 수 있어요."
		end
		if reportRecord(D,state,spec,r) then return "이미 현지 서재에 보고했어요." end
		if state.farmScholarReports~=nil and not F.restoreScholarReports(state.farmScholarReports) then
			return "기존 농장 장부를 확인하지 못했어요."
		end
		return nil
	end

	-- Internal only: call after the canonical, successful local ReportKnowledge handler,
	-- never register as a remote. It grants no reward or research by itself.
	function A.recordLocalReport(state, id)
		local spec = byPort[state.portId]
		local r = spec and researchRoute(D, spec)
		if not r or r.cardId ~= id or not localScholar(state) or not acquired(state, spec, r)
			or not (state.reported and state.reported[id] == true) or reportRecord(D, state, spec, r) then return false end
		local reports = F.restoreScholarReports(state.farmScholarReports) or {}
		if state.farmScholarReports ~= nil and not F.restoreScholarReports(state.farmScholarReports) then return false end
		reports[spec.id] = { portId = spec.port, siteId = r.siteId, cardId = r.cardId, studyId = r.studyId, day = state.day }
		state.farmScholarReports = reports
		return true
	end

	-- Returns nil for every unrelated card, which keeps existing research unchanged.
	-- The native StudyKnowledgeCard checks these rules before grant and then records
	-- only the actual saved origin of the newly acquired exact local specialization.
	function A.studyBlock(state, id)
		local phase,spec=A.courseForCard(id)
		if phase~="study" then return nil end
		if state.portId~=spec.port or not localScholar(state) then return "해당 농장의 현지 서재에서만 연구할 수 있어요." end
		if state.farmScholarReports~=nil and not F.restoreScholarReports(state.farmScholarReports) then return "농장 장부를 확인하지 못했어요." end
		if not state.discovered[id] and state.cardOrigins and state.cardOrigins[id] then return "이전 연구 출처가 일치하지 않아요." end
		local status=researchStatus(state,spec)
		return if status=="study" or status=="ready" then nil else "분야 현지 채집과 학자 보고를 먼저 완료하세요."
	end

	function A.recordLocalStudy(state, id)
		local spec = byPort[state.portId]
		local r = spec and researchRoute(D, spec)
		if not r or r.studyId ~= id or not localScholar(state) or not acquired(state, spec, r) then return false end
		local rec = reportRecord(D, state, spec, r)
		local o = state.cardOrigins and state.cardOrigins[id]
		if not rec or rec.studyDay or not state.discovered[id] or type(o) ~= "table" or o.method ~= "research"
			or o.portId ~= spec.port or o.day ~= state.day or o.day < rec.day then return false end
		local reports = F.restoreScholarReports(state.farmScholarReports)
		if not reports then return false end
		reports[spec.id].studyDay = o.day
		state.farmScholarReports = reports
		return true
	end

	local function countOf(ledger)
		local count = 0
		for _ in pairs(ledger.parcels) do count += 1 end
		return count
	end

	local function validCargoSpace(state, quantity)
		return S.State.cargoCapacity(state) - S.State.cargoUsed(state) >= quantity
	end

	local function occupiedAt(ledger, port)
		for id in ledger.parcels do
			local spec = plotById(id, portData, programs)
			if spec and spec.port == port then return id end
		end
		return nil
	end
	function A.view(state, portable)
		if state._farmOperatorInvalid then return { notice = "농장 장부를 안전하게 읽지 못했어요." } end
		local ledger = restore(state.farmOperator) or empty()
		local spec, why = lawfulPlot(state, portable)
		local p = ledger.permit
		local row = spec and ledger.parcels[spec.id]
		local supervised = spec ~= nil and p ~= nil and p.siteId == spec.id and p.phase ~= "licensed"
		local work = if supervised then p.batch else row and row.batch
		local avail = capacity(ledger.xp)
		local day = state.day
		local gatherDay = readyDay(work, spec)
		local farmWork
		if spec and work then
			local careDay = work.start + (spec.minCareDays or 1)
			local targetDay = if work.tended then gatherDay else careDay
			if targetDay then
				local daysLeft = math.max(0, targetDay - day)
				local blocked
				if daysLeft == 0 then
					if not work.tended and state.ship.supplies < 1 then blocked = "supplies"
					elseif work.tended and not supervised and not validCargoSpace(state, spec.count) then blocked = "cargo" end
				end
				local missingCargo
				if blocked == "cargo" then
					local free = math.max(0, S.State.cargoCapacity(state) - S.State.cargoUsed(state))
					missingCargo = math.max(0, spec.count - free)
				end
				farmWork = { phase = if work.tended then "ripening" else "care",
					targetDay = targetDay, daysLeft = daysLeft, blocked = blocked, missingCargo = missingCargo,
					cargoSpaceNeeded = spec.count, supervised = supervised }
			end
		end
		local count = countOf(ledger)
		local research, researchWhy, route
		if spec then research, researchWhy, route = researchStatus(state, spec) end
		local other = spec and occupiedAt(ledger, spec.port)
		local blockedPort = other and other ~= spec.id
		local seed = spec and ((spec.portable and not spec.orchard) or spec.seedRequired) and math.max(0, tonumber(state.cargo[spec.product]) or 0) or nil
		local ready = not blockedPort and state._farmOperatorReady == true and not state.pendingBattle and spec ~= nil and research == "ready"
		local visualStage=if supervised and p.phase=="in_escrow" then 4
			elseif work and work.tended and gatherDay and day>=gatherDay then 4
			elseif work and work.tended then 3
			elseif work and day>=work.start+(spec.minCareDays or 1) then 2
			elseif work then 1 else 0
		local previewAsset=spec and spec.asset
		-- A potato site may be registered terrain; it is not an exact potato-plant model.
		if not previewAsset or spec.product=="potato" or type(D.AssetIds[previewAsset])~="number" then previewAsset=nil end
		return { revision = ledger.revision, xp = ledger.xp, count = count, unlocked = avail, max = 5,
			nextXp = thresholds[avail + 1], siteId = spec and spec.id, name = spec and spec.name,
			specialty = spec and spec.specialty, specialtyName = spec and F.Specialties[spec.specialty],
			product = spec and spec.product, productName = spec and D.Ports.Goods[spec.product].name, anchor = spec and spec.anchor,
			phase = if p then p.phase else "available",
			previewAsset = previewAsset, visualStage = visualStage, farmDay = day,
			expectedYield = spec and (if supervised then 1 else spec.count), supervised = supervised,
			quest = if p then { id = "q_farm_first_lease", title = "첫 농장의 운영 장부",
				siteId = p.siteId, portId = plotById(p.siteId, portData, programs).port, siteName = plotById(p.siteId, portData, programs).name, phase = p.phase } else nil,
			owned = row ~= nil, readyDay = gatherDay, starts = work and work.start, orchard = spec and spec.orchard == true, orchardWork = if spec and spec.orchard then farmWork else nil, farmWork = farmWork,
			firstHarvest = if spec and recordsFirstHarvest(spec) and row and row.firstHarvest
				then { day = row.firstHarvest.day, quantity = row.firstHarvest.quantity } else nil,
			canPermit = ready and p == nil,
			canOpen = ready and p ~= nil and p.phase == "licensed" and not row and count < avail,
			canPlant = ready and (seed == nil or seed >= 1) and ((supervised and p.phase == "assigned") or (row ~= nil and row.batch == nil)),
			canTend = ready and work ~= nil and work.tended == nil and day >= work.start + (spec.minCareDays or 1) and state.ship.supplies >= 1,
			canGather = ready and gatherDay ~= nil and day >= gatherDay and (supervised or validCargoSpace(state, spec.count)),
			canReport = ready and supervised and p.phase == "in_escrow", actionReady = ready == true,
			research = research, observationSite = route and route.siteId, observationCard = route and route.cardId,
			studyCard = route and route.studyId, seed = seed, notice = why or researchWhy
				or (if blockedPort then "이미 이 항구에 운영 중인 농장이 있어요." elseif seed ~= nil and seed < 1 then D.Ports.Goods[spec.product].name .. " 파종에는 실제 화물 1개가 필요해요." else nil) or (if state._farmOperatorReady ~= true then "저장이 연결된 뒤 농장을 시작할 수 있어요." else nil) }
	end

	-- The Journal reads exactly this already-durable orchard task, not cargo bought in a market.
	-- Workshop study may reuse an exact local farm credential without minting a generic card.
	-- A commercial harvest receipt remains distinct from supervised escrow
	-- and from ordinary cargo bought at a market.
	function A.processingSource(plotId)
		local spec=plotById(plotId,portData,programs)
		return spec and {id=spec.id,port=spec.port,product=spec.product} or nil
	end
	function A.openedEvidenceForPlot(state,plotId)
		if state._farmOperatorInvalid then return nil end
		local row=restore(state.farmOperator)
		local spec=plotById(plotId,portData,programs)
		local parcel=row and row.parcels[plotId]
		if not spec or not parcel or not whole(parcel.opened,0,state.day) then return nil end
		return {plotId=plotId,port=spec.port,opened=parcel.opened}
	end

	function A.harvestEvidenceForPlot(state,plotId)
		if state._farmOperatorInvalid then return nil end
		local row=restore(state.farmOperator)
		local spec=plotById(plotId,portData,programs)
		local parcel=row and row.parcels[plotId]
		local sample=parcel and parcel.firstHarvest
		if not spec or not sample or not whole(sample.day,0,state.day) then return nil end
		return {plotId=plotId,port=spec.port,product=spec.product,day=sample.day,revision=sample.revision,quantity=sample.quantity}
	end
	function A.harvestEvidence(state,product)
		local spec=if product=="apple" and state.portId=="rouen" then plotById("apple:rouen",portData,programs) else byPort[state.portId]
		return spec and spec.product==product and A.harvestEvidenceForPlot(state,spec.id) or nil
	end

	function A.processingStudy(state,product)
		if state._farmOperatorInvalid or (state.farmOperator~=nil and not restore(state.farmOperator)) then return false end
		if product=="apple" and state.portId=="rouen" then
			local orchard=fields.apple
			local view=orchard and orchard.view(D,S,state)
			return view~=nil and view.phase=="ready" and orchard.activeFarm(D,S,state)~=nil
		end
		local spec=lawfulPlot(state,nil)
		return spec~=nil and spec.product==product and researchStatus(state,spec)=="ready"
	end

	function A.rouenStory(state)
		local orchard = programs and programs.apple
		local study = fields.apple
		if not orchard or not study or orchard.portId ~= "rouen" or orchard.originSite ~= "norman_orchards"
			or state._farmOperatorInvalid or state._appleOrchardStudyInvalid then return nil end
		local ledger = restore(state.farmOperator)
		if state.farmOperator ~= nil and not ledger then return nil end
		local id = "apple:rouen"
		local parcel = ledger and ledger.parcels[id]
		local p = ledger and ledger.permit
		local origin = state.cardOrigins and state.cardOrigins[orchard.baseCardId]
		local observed = state.discovered and state.discovered[orchard.baseCardId] == true and type(origin) == "table"
			and origin.portId == orchard.portId and origin.siteId == orchard.originSite and origin.method == "explore"
			and whole(origin.day, 0, state.day)
		local records = if observed then study.restore(D, state[orchard.studyKey], state.discovered, state.day, state.cardOrigins) else nil
		local report = records and records[orchard.portId]
		local here = state.portId == orchard.portId
		local localView = if here then study.view(D, S, state) else nil
		local canSee = here and localView ~= nil and study.activeFarm(D, S, state) ~= nil
		if not observed and not canSee then return nil end
		local actual = S.CityInvestment and S.CityInvestment.stage and S.CityInvestment.stage(state, orchard.portId, "scholar")
		local savedDays = if whole(actual, 0, 2) then actual else 0
		local ready = report ~= nil and state.day >= report.day + orchard.requiredDays - savedDays
		local batchNow = parcel and parcel.batch
		local finish = parcel and parcel.firstHarvest
		-- An older save may have a batch, but never guess its first harvest from inventory or farm XP.
		local done = if not observed then 0 elseif not ready then 1 elseif not parcel then 2
			elseif finish then 5 elseif batchNow and batchNow.tended then 4 else 3
		local current = done + 1
		local action
		if here and done < 5 and not (state.pendingBattle or state.war or state.seaBoss or state.voyageChoice) then
			if current == 1 and canSee then action = "field"
			elseif current == 2 and localView then action = "scholar"
			elseif current >= 3 and canSee then action = "farm" end
		end
		local delay = localView and localView.phase == "studying" and localView.daysLeft or nil
		local nextDay = if done == 4 then readyDay(batchNow, plotById(id, portData, programs))
			elseif done == 3 and batchNow then batchNow.start + orchard.minCareDays else nil
		return { done = done, active = (done > 0 and done < 5) or (p ~= nil and p.siteId == id and canSee),
			action = action, researchDaysLeft = delay, targetDay = nextDay }
	end

	function A.prepare(state, action, payload)
		if not F.Actions[action] or type(payload) ~= "table" or not token(payload.requestId)
			or not whole(payload.revision, 0, MAX - 1) or type(payload.siteId) ~= "string" then
			return nil, "농장 요청과 장부 번호를 다시 확인해 주세요."
		end
		for key in payload do
			if key ~= "requestId" and key ~= "revision" and key ~= "siteId" then
				return nil, "농장 요청에서 사용할 수 없는 항목이에요."
			end
		end
		local ledger = restore(state.farmOperator)
		if state._farmOperatorInvalid or (state.farmOperator ~= nil and not ledger) then
			return nil, "기존 농장 장부를 안전하게 읽지 못했어요."
		end
		ledger = ledger or empty()
		local marker = { revision = payload.revision + 1, requestId = payload.requestId, action = action, siteId = payload.siteId }
		if sameMarker(ledger, marker) then return { replay = true, marker = marker, message = "같은 농장 기록은 이미 처리했어요." } end
		if payload.revision ~= ledger.revision then return nil, "농장 장부가 갱신됐어요. 다시 확인해 주세요." end
		if state._farmOperatorReady ~= true or state.pendingBattle or not whole(state.day, 0, MAX - 2) then
			return nil, "현재는 농장 장부를 정산할 수 없어요."
		end
		local requestedGood = payload.siteId:match("^([%w_]+):" .. state.portId .. "$")
		local spec, why = lawfulPlot(state, requestedGood)
		if not spec or spec.id ~= payload.siteId then return nil, why or "현재 항구의 농장을 확인해 주세요." end
		local status, gate = researchStatus(state, spec)
		if status ~= "ready" then return nil, gate end
		local inPort = occupiedAt(ledger, spec.port)
		if inPort and inPort ~= spec.id then return nil, "한 항구에는 농장 한 곳만 운영할 수 있어요." end
		local day, p = state.day, ledger.permit
		local message
		local row = ledger.parcels[spec.id]
		local supervised = p and p.siteId == spec.id and p.phase ~= "licensed"
		-- Draft owns mutable cargo, basis and ship tables; the live session remains untouched until CAS confirms.
		local draft = table.clone(state)
		draft.cargo, draft.basis, draft.ship = table.clone(state.cargo), table.clone(state.basis), table.clone(state.ship)
		if action == "FarmPermitStart" then
			if p then return nil, "운영권 의뢰는 다른 농장에서 이미 맡았거나 완료했어요." end
			ledger.permit = { siteId = spec.id, phase = "assigned", day = day }
			message = "농장지기가 실습을 맡겼어요. 실제 농사 기록을 남겨 제출하세요."
		elseif action == "FarmPermitReport" then
			if not (supervised and p.phase == "in_escrow" and p.harvest and p.harvest.product == spec.product) then
				return nil, "같은 농장에서 실습 수확물을 기록한 뒤 보고해 주세요."
			end
			ledger.permit = { siteId = spec.id, phase = "licensed", day = day }
			message = "실습 수확물을 제출해 농장 운영권을 받았어요. 첫 농장 자리를 선택하세요."
		elseif action == "FarmOpen" then
			if not p or p.phase ~= "licensed" then return nil, "먼저 농장 운영권 의뢰를 끝내 주세요." end
			if row then return nil, "이 농장 자리는 이미 운영 중이에요." end
			if countOf(ledger) >= capacity(ledger.xp) then return nil, "수확을 계속해 운영 자리를 늘리세요." end
			ledger.parcels[spec.id] = { specialty = spec.specialty, opened = day }
			message = F.Specialties[spec.specialty] .. " 농장을 열었어요."
		elseif action == "FarmStartBatch" then
			local seed
			if spec.portable then
				local block = fields[spec.product].plantBlock(D, S, state)
				if block then return nil, block end
			end
			local consumesSeed = (spec.portable and not spec.orchard) or spec.seedRequired
			if consumesSeed and (tonumber(draft.cargo[spec.product]) or 0) < 1 then return nil, "실제 파종용 화물 1개가 필요해요." end
			if consumesSeed then seed = math.clamp(tonumber(draft.basis[spec.product]) or 0, 0, 100000000) end
			if spec.portable or consumesSeed then
				draft.stats = table.clone(state.stats)
				if state.stats.tradeFun then
					draft.stats.tradeFun = table.clone(state.stats.tradeFun)
					if state.stats.tradeFun.rare then
						draft.stats.tradeFun.rare = table.clone(state.stats.tradeFun.rare)
						local existing = state.stats.tradeFun.rare[spec.product]
						if type(existing) == "table" then draft.stats.tradeFun.rare[spec.product] = table.clone(existing) end
					end
				end
			end
			if supervised then
				if p.phase ~= "assigned" then return nil, "이미 시작한 실습을 확인해 주세요." end
				p.phase, p.batch = "growing", { start = day, seedCost = seed }
			elseif row and not row.batch then row.batch = { start = day, seedCost = seed }
			else return nil, "빈 작업이 있는 현재 농장만 시작할 수 있어요." end
			if consumesSeed then S.State.removeCargo(draft, spec.product, 1) end
			message = if spec.specialty == "livestock" then "가축 돌봄을 시작했어요. 다음 게임 날에 먹이를 주세요."
				elseif spec.orchard then "기존 과수원 관리 일지를 열었어요. 이 과수의 돌봄과 열매 숙성을 끝내면 수확할 수 있어요."
				else "재배를 시작했어요. 다음 게임 날에 밭을 돌보세요."
		elseif action == "FarmTend" then
			local work = if supervised then p.batch else row and row.batch
			if not work or work.tended or day < work.start + (spec.minCareDays or 1) then
				return nil, if spec.orchard then "관리 시작 후 게임 날 이틀이 지난 뒤 한 번 돌볼 수 있어요." else "다음 게임 날에 한 번 돌볼 수 있어요."
			end
			if draft.ship.supplies < 1 then return nil, "농사 작업에 쓸 보급품 1개가 필요해요." end
			draft.ship.supplies -= 1
			work.tended = day
			if supervised then p.phase = "tended" end
			message = if spec.specialty == "livestock" then "보급품 1개를 써 먹이를 줬어요." else "보급품 1개를 써 작물을 돌봤어요."
		elseif action == "FarmHarvest" then
			local work = if supervised then p.batch else row and row.batch
			local when = readyDay(work, spec)
			if not when or day < when then return nil, "돌봄을 마치고 수확 가능한 게임 날에 다시 오세요." end
			if supervised then
				p.batch, p.phase, p.harvest = nil, "in_escrow", { product = spec.product, quantity = 1, day = day }
				message = "실습 수확물 1개를 농장 장부에 따로 보관했어요. 운영권 보고에만 사용해요."
			else
				if not validCargoSpace(draft, spec.count) then return nil, "수확물을 실을 빈 화물칸이 부족해요." end
				local before = draft.cargo[spec.product] or 0
				draft.cargo[spec.product] = before + spec.count
				draft.basis[spec.product] = (before * (draft.basis[spec.product] or 0) + (work.seedCost or 0)) / draft.cargo[spec.product]
				if recordsFirstHarvest(spec) and not row.firstHarvest then
					row.firstHarvest = { day = day, quantity = spec.count, revision = marker.revision }
				end
				row.batch = nil
				ledger.xp = math.min(MAX, ledger.xp + 1)
				message = D.Ports.Goods[spec.product].name .. " " .. tostring(spec.count) .. "개를 실었어요. 농장 경험 +1"
			end
		end
		ledger.revision, ledger.last = marker.revision, { requestId = marker.requestId, action = action, siteId = spec.id }
		draft.farmOperator = restore(ledger)
		if not draft.farmOperator then return nil, "농장 장부 검증을 마치지 못했어요." end
		return { draft = draft, marker = marker, message = message }
	end

	return A
end

return F

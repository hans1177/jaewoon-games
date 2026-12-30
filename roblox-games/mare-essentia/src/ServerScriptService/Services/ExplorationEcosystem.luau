--!nonstrict
-- Read-only projection for the native Explore menu. Existing services keep all
-- discover/claim/trade/launch authority; actions below are navigation hints only.
local E = {}

local seaSigns = {
	shoal = "어군의 수면 흔적",
	ordinary = "해양 포획 흔적",
	rare = "희귀 해양 생물의 흔적",
}
local mineralNotes = {
	rumor = "주점에 현장 단서가 있어요. 단서를 듣기 전 표본을 캘 수 없어요.",
	survey = "현장에 직접 가서 산지 카드를 확인하세요.",
	ready = "현지 확인을 마쳤어요. 기존 표본 발굴 화면을 열 수 있어요.",
	board = "진행 중인 실제 표본 발굴을 기존 화면에서 이어갈 수 있어요.",
	paused = "멈춘 표본 발굴을 기존 화면에서 이어갈 수 있어요.",
	retry = "이전 발굴에서 표본을 얻지 못했어요. 남은 시도는 현장 화면에서 확인하세요.",
	unavailable = "현재 서버에서 표본 발굴을 열 수 없어요.",
	complete = "이 현장의 표본 발굴 기록을 마쳤어요. 화물을 자동 지급하지 않아요.",
}

local function row(id, title, detail, kind, status)
	return { id = id, title = title, detail = detail, kind = kind, state = status }
end

local function within(state, site, def)
	return site.portId == state.portId and def.portId == state.portId and site.id == def.id
end

local function realLocalRecord(state, def)
	for _, id in def.pool do
		local o = state.cardOrigins and state.cardOrigins[id]
		if state.discovered and state.discovered[id] == true and type(o) == "table"
			and o.portId == state.portId and o.siteId == def.id and o.method == "explore"
			and type(o.day) == "number" and o.day >= 0 and o.day % 1 == 0 and o.day <= state.day then return id end
	end
	return nil
end

local function canOpenField(site)
	return (site.unlocked == true and type(site.observableCards) == "table" and #site.observableCards > 0)
		or (type(site.marketSurvey) == "table" and site.marketSurvey.locked == nil)
		or (type(site.courtSurvey) == "table" and site.courtSurvey.locked == nil)
end

function E.build(D, S, state, ctx, view)
	local port = D.Ports.Ports[state.portId]
	if not port or not (view.player and view.player.portId == port.id) or not D.PortEras.isOpen(port.id, S.State.year(state)) then return nil end
	local blocked = state.pendingBattle ~= nil or state.war ~= nil or state.voyageChoice ~= nil or state.seaBoss ~= nil
	local out = { portId = port.id, land = {}, sea = {}, resource = {} }
	local bySite, definitions = {}, {}
	for _, site in view.sites or {} do bySite[site.id] = site end
	for _, def in D.Sites.Sites do
		local site = bySite[def.id]
		if not site or not within(state, site, def) then continue end
		definitions[site.id] = def
		local known = realLocalRecord(state, def)
		local ready = canOpenField(site)
		local status = if blocked then "locked" elseif ready then "available" elseif known then "observed" elseif site.left == 0 then "clue" else "locked"
		local detail = if blocked then "진행 중인 사건을 먼저 마치세요."
			elseif ready then (if site.fieldCheckpoint then "현재 현장 기록에서 이어갈 수 있어요." else "현장 지식과 조사 조건을 확인하세요.")
			elseif status == "observed" then "이 현장과 일치하는 도감 기록이 있어요."
			elseif status == "clue" then "도감상 남은 카드가 없지만 이 현장 관찰은 확인되지 않았어요."
			else site.locked or "현재 관찰할 수 있는 카드가 없어요."
		local entry = row("site:" .. site.id, site.name, detail, "ordinary", status)
		entry.siteId, entry.observedCardId = site.id, known
		if not blocked and ready then entry.action = { kind = "field", siteId = site.id } end
		table.insert(out.land, entry)
	end

	-- These exact encounters remain separate from ordinary scenery/card credit.
	-- A view may point out a currently witnessed sign, but never returns its token.
	local wildlife = S.FieldWildlifeTracks
	local wildlifeIds = {}
	for siteId, profile in (wildlife and wildlife.profiles) or {} do
		if profile.portId == port.id then table.insert(wildlifeIds, siteId) end
	end
	table.sort(wildlifeIds)
	for _, name in wildlifeIds do
		local def = definitions[name]
		local profile = wildlife.profiles[name]
		local card = D.Cards.ById[profile.cardId]
		if not (def and profile.siteId == name and card and card.field == "Zoology" and table.find(def.pool, profile.cardId)) then continue end
		local offer = view.fieldWildlifeTrack
		local live = not blocked and type(offer) == "table" and offer.siteId == name and offer.phase == "offer"
		local entry = row("wildlife:" .. name, card.name .. " 흔적",
			if live then "이 현장에서 실제 흔적을 확인했어요. 기존 현장 관찰을 이어가세요."
			else "전용 야생동물 관찰은 현재 열리지 않았어요. 일반 탐험과는 별개예요.",
			"rare", if live then "clue" else "locked")
		entry.siteId = name
		table.insert(out.land, entry)
	end

	for _, def in D.Sites.Sites do
		local site = bySite[def.id]
		local registered = definitions[def.id] == def and D.Sites.MarketSources and D.Sites.MarketSources[def.id] == def
		local source = registered and def.marketSource
		local good = source and D.Ports.Goods[source.goodId]
		if not (good and S.Discovery.marketSourceFor(port.id, source.goodId) == def) then continue end
		local sourceLock = S.Discovery.marketSourceLock(state, port.id, source.goodId)
		local confirmed = sourceLock == nil
		local planned = site.marketSurvey and not site.marketSurvey.locked
		if not planned and site.unlocked == true then
			for _, id in site.observableCards or {} do
				if table.find(source.cardIds, id) then planned = true; break end
			end
		end
		local ready = not confirmed and not blocked and planned == true
		local entry = row("source:" .. def.id, good.name .. " 산지 · " .. site.name,
			if confirmed then "이 장소의 산지 기록을 확인했어요. 실제 재고와 거래 조건은 교역소에서 따로 확인해요."
			elseif blocked then "진행 중인 사건을 먼저 마치세요."
			elseif ready then "직접 조사해야 산지로 인정돼요. 조사 자체는 화물을 주지 않아요."
			else (site.marketSurvey and site.marketSurvey.locked) or site.locked or (sourceLock and sourceLock.text) or "아직 현지 증거가 없어요.",
			"resource", if confirmed then "observed" elseif ready then "available" else "locked")
		entry.siteId, entry.goodId = def.id, source.goodId
		if ready then entry.action = { kind = "field", siteId = def.id } end
		table.insert(out.resource, entry)
	end

	local mineral = view.mineralDiscovery
	if type(mineral) == "table" and definitions[mineral.site] and mineralNotes[mineral.phase] then
		local phase = mineral.phase
		local ready = not blocked and phase ~= "unavailable" and phase ~= "complete"
			and (phase ~= "retry" or mineral.canRetry == true)
			and (phase ~= "survey" or canOpenField(bySite[mineral.site]))
		local entry = row("mineral:" .. mineral.site, mineral.title,
			if blocked then "진행 중인 사건을 먼저 마치세요." else mineralNotes[phase], "resource",
			if phase == "complete" then "observed" elseif not ready then "locked" elseif phase == "rumor" then "clue" else "available")
		entry.siteId = mineral.site
		if ready then
			entry.action = { kind = if phase == "rumor" then "mineralRumor" else "mineral", siteId = mineral.site }
		end
		table.insert(out.resource, entry)
	end

	local fishery = view.harbor and view.harbor.fishery
	if port.coastal ~= false and type(fishery) == "table" and fishery.portId == port.id then
		local hasRoute = false
		for _, route in view.routes or {} do
			if not route.locked and type(route.supplies) == "number" and route.supplies <= state.ship.supplies
				and (route.coal or 0) <= (state.cargo.coal or 0) then hasRoute = true; break end
		end
		local ready = not blocked and (fishery.basicOpen == true or fishery.open == true) and fishery.activities and fishery.activities.shoal == "ready" and hasRoute
		local detail = if blocked then "진행 중인 해상 사건을 먼저 마치세요."
			elseif fishery.basicOpen ~= true and fishery.open ~= true then string.format("항구 발전 %d/%d단계.", fishery.level, fishery.requiredLevel)
			elseif not (fishery.activities and fishery.activities.shoal == "ready") then "현재 필요한 실제 어군 장면을 확인할 수 없어요."
			elseif not hasRoute then "지금 출항할 수 있는 항로와 보급품을 확인하세요."
			else "출항 준비에서 생계 조업 항해를 선택하세요. 안전한 항로에서 어군 흔적을 직접 찾을 수 있어요. 대규모 적재는 현지 생선 생산과 항구 발전 후 가능해요."
		local entry = row("fishery:" .. port.id, "수산업 · 어군 추적", detail, "ordinary", if ready then "available" else "locked")
		if ready then entry.action = { kind = "fishery", tab = "route", portId = port.id }
		elseif not blocked and fishery.basicOpen ~= true and fishery.open ~= true then entry.action = { kind = "fishery", tab = "harbor", portId = port.id } end
		table.insert(out.sea, entry)
	end

	-- Only fresh trusted native cues at the same accepted voyage. No GUIDs,
	-- internal timers, cue directions or direct launch controls on the menu.
	local event = state.voyageEvent
	local routeId = state.voyageRoute
	local from, destination
	if type(routeId) == "string" then from, destination = routeId:match("^([%w_%-]+)>([%w_%-]+)$") end
	if not blocked and destination == port.id and D.Ports.Ports[from] and type(event) == "table" then
		local tracks = S.FisheryTracks and S.FisheryTracks.view(state)
		if tracks and (tracks.status == "search" or tracks.status == "selected") then
			for _, cue in tracks.cues or {} do
				local title = seaSigns[cue.kind]
				-- Only say a real sign is found when the actual session says so; not a catch or species identification.
				if title and not cue.closed then
					local e = row("voyage:" .. cue.kind, title,
						if cue.discovered == true then "이번 항해에서 흔적을 찾았어요. 항해 화면에서만 이어갈 수 있어요."
						else "이번 항해에 확인할 흔적이 있어요. 항해 화면에서 살펴보세요.",
						if cue.kind == "rare" then "rare" else "ordinary", if cue.discovered == true then "observed" else "clue")
					e.routeId = routeId
					table.insert(out.sea, e)
				end
			end
		end
		local school = event.kind == "school" and event.school
		if school and school.use == "cargo" and (school.stage == "active" or school.stage == "done")
			and type(school.saved) == "number" and school.saved % 1 == 0 and school.saved > 0 and school.saved <= 4 then
			local e = row("voyage:fishCargo", "어군 · 생선 화물",
				string.format("이번 조업에서 생선 화물 %d개를 실제로 실었어요.", school.saved), "ordinary", "observed")
			e.routeId, e.goodId = routeId, "fish"
			table.insert(out.sea, e)
		end
	end

	-- These are explicitly fictional stories. A story can be read without real
	-- animal evidence; neither reading nor preview starts a fight.
	local legends = {}
	for id, legend in view.seaLegends or {} do
		if (legend.atSea == true or (type(legend.ports) == "table" and table.find(legend.ports, port.id))) and legend.id == id then
			table.insert(legends, id)
		end
	end
	table.sort(legends)
	for _, id in legends do
		local legend = view.seaLegends[id]
		local status = if legend.stage == "complete" then "observed" elseif legend.stage == "tracked" then "available" else "clue"
		local entry = row("legend:" .. id, legend.title or legend.name,
			if status == "observed" then "게임 속 해상 전설의 이야기 기록을 마쳤어요."
			else "게임 속 해상 전설이에요. 실제 희귀 생물 관찰이나 자원 조업과 별개예요.", "legend", status)
		table.insert(out.sea, entry)
	end
	return out
end

return E

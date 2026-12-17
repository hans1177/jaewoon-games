--!nonstrict
-- Read-only native Explore panel. Navigation is allowlisted; no claim, combat,
-- hunt, voyage start, inventory change or minigame input is issued here.
local Panel = {}
Panel.Sections = table.freeze({
	{ id = "land", title = "지상", icon = "explore", empty = "현재 항구·내륙에 확인된 지상 탐험 기록이 없어요." },
	{ id = "sea", title = "해상", icon = "route", empty = "현재 항구에서 확인된 해상 활동이나 단서가 없어요." },
	{ id = "resource", title = "자원", icon = "trade", empty = "현재 항구에서 확인된 자원 기록이 없어요." },
})
local areas, kinds, states = table.freeze({ land = true, sea = true, resource = true }),
	table.freeze({ ordinary = "일반", rare = "희귀 관찰", legend = "전설", resource = "자원" }),
	table.freeze({ clue = "단서", observed = "발견 기록", available = "진행 가능", locked = "조건 미충족" })

local function validString(x)
	return type(x) == "string" and #x > 0
end

function Panel.current(view)
	local player = type(view) == "table" and view.player
	local dto = type(view) == "table" and view.explorationEcosystem
	if type(player) ~= "table" or not validString(player.portId) or type(dto) ~= "table" or dto.portId ~= player.portId then return nil end
	return dto
end

function Panel.site(view, siteId)
	if not validString(siteId) or type(view) ~= "table" or not view.player then return nil end
	for _, site in view.sites or {} do
		if site.id == siteId and site.portId == view.player.portId then return site end
	end
	return nil
end

local function legalRoute(view, routeId)
	for _, route in view.routes or {} do
		if validString(route.id) and not route.locked and (routeId == nil or route.id == routeId) then return route.id end
	end
	return nil
end

local function lookup(dto, area, id)
	if not areas[area] or type(dto[area]) ~= "table" then return nil end
	for _, raw in ipairs(dto[area]) do
		if type(raw) == "table" and raw.id == id and validString(raw.title) and kinds[raw.kind] and states[raw.state] then return raw end
	end
	return nil
end

local function destination(view, area, row)
	local a = row.action
	if type(a) ~= "table" then return nil end
	if (a.kind == "field" or a.kind == "mineral") and (area == "land" or area == "resource") then
		if row.siteId and row.siteId ~= a.siteId then return nil end
		local site = Panel.site(view, a.siteId)
		if a.kind == "mineral" and (not view.mineralDiscovery or view.mineralDiscovery.site ~= a.siteId) then return nil end
		if site then return { kind = "site", sourceKind = a.kind, siteId = site.id, label = if a.kind == "mineral" then "현장 기록" else "현장 보기" } end
	elseif a.kind == "mineralRumor" and area == "resource" and row.state == "clue" then
		local mineral = view.mineralDiscovery
		if not mineral or mineral.phase ~= "rumor" or mineral.site ~= a.siteId or not Panel.site(view, a.siteId) then return nil end
		return { kind = "rumor", label = "주점 단서" }
	elseif a.kind == "fishery" and area == "sea" and a.portId == view.player.portId then
		local fishery = view.harbor and view.harbor.fishery
		if not fishery or fishery.portId ~= a.portId then return nil end
		if a.tab == "harbor" and fishery.open == false then return { kind = "fishery", label = "수산업 조건" } end
		local requested = a.routeId or row.routeId
		if a.tab == "route" and row.state == "available" and (fishery.basicOpen == true or fishery.open == true) and legalRoute(view, requested) then
			return { kind = "route", routeId = requested, label = "항로 보기" }
		end
	end
	-- Legend bookmarks and current voyage observation/fishing offers never open
	-- a separate window from Explore. Their actual controls stay in the voyage.
	return nil
end

function Panel.follow(view, area, id, expectedPort)
	local dto = Panel.current(view)
	if not dto or dto.portId ~= expectedPort then return nil end
	local row = lookup(dto, area, id)
	return if row then destination(view, area, row) else nil
end

-- A previous snapshot's navigation does not grant a new field entry.
function Panel.readyField(view, id, expectedPort)
	local dto = Panel.current(view)
	if not dto or dto.portId ~= expectedPort then return nil end
	local row = lookup(dto, "land", id)
	if not row or row.kind ~= "ordinary" or row.state ~= "available" then return nil end
	local action = destination(view, "land", row)
	if not action or action.sourceKind ~= "field" then return nil end
	local site = Panel.site(view, action.siteId)
	return if site and site.unlocked and site.left > 0 and type(site.observableCards) == "table"
		and #site.observableCards > 0 then site else nil
end

function Panel.rows(view, area)
	local dto = Panel.current(view)
	local out, seen, originalOrder = {}, {}, {}
	if not dto or not areas[area] or type(dto[area]) ~= "table" then return out end
	local owned
	if area == "resource" then
		owned = {}
		for _, item in view.goods or {} do
			if validString(item.id) and type(item.owned) == "number" and item.owned >= 0 and item.owned < math.huge then
				owned[item.id] = math.floor(item.owned)
			end
		end
	end
	for _, raw in ipairs(dto[area]) do
		if type(raw) == "table" and validString(raw.id) and validString(raw.title) and kinds[raw.kind] and states[raw.state] and not seen[raw.id] then
			seen[raw.id] = true
			local routeId, routeFrom, routeTo
			if validString(raw.routeId) then
				routeFrom, routeTo = string.match(raw.routeId, "^([%w_%-]+)>([%w_%-]+)$")
				if routeTo ~= dto.portId then routeFrom, routeTo = nil, nil end
				if not routeFrom then routeId = legalRoute(view, raw.routeId) end
			end
			local action = destination(view, area, raw)
			originalOrder[raw.id] = #out + 1
			table.insert(out, { id = raw.id, title = raw.title, detail = if validString(raw.detail) then raw.detail else nil,
				kind = raw.kind, kindLabel = kinds[raw.kind], state = raw.state, stateLabel = states[raw.state],
				siteId = raw.siteId, routeId = routeId, routeFrom = routeFrom, routeTo = routeTo,
				owned = owned and owned[raw.goodId],
				action = action, actionLabel = action and action.label })
		end
	end
	local order = { ordinary = 1, rare = 2, legend = 3, resource = 4 }
	table.sort(out, function(a, b)
		if a.kind ~= b.kind then return order[a.kind] < order[b.kind] end
		return originalOrder[a.id] < originalOrder[b.id]
	end)
	return out
end

return Panel

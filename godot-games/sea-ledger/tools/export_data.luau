-- 바다의 장부(고도판) 데이터 추출: 로블록스판 Luau 원본 → JSON. 숫자를 고도에서 따로 고치지 않는다.
local Ports = require("./Ports")
local Ships = require("./Ships")
local TradeMath = require("./TradeMath")
local function enc(v, seen)
	local t = type(v)
	if t == "nil" then return "null" elseif t == "boolean" then return tostring(v)
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		if math.floor(v) == v and math.abs(v) < 1e15 then return string.format("%d", v) end
		return string.format("%.6g", v)
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
			return string.format("\\u%04x", string.byte(c)) end) .. '"'
	elseif t == "table" then
		seen = seen or {}
		if seen[v] then return "null" end
		seen[v] = true
		local n = #v
		local isArr = n > 0 or next(v) == nil
		if isArr then for k in v do if type(k) ~= "number" then isArr = false break end end end
		local out = {}
		if isArr then
			for i = 1, n do out[i] = enc(v[i], seen) end
			seen[v] = nil
			return "[" .. table.concat(out, ",") .. "]"
		end
		local keys = {}
		for k in v do if type(k) == "string" or type(k) == "number" then table.insert(keys, k) end end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in keys do
			local val = v[k]
			if type(val) ~= "function" then table.insert(out, enc(tostring(k)) .. ":" .. enc(val, seen)) end
		end
		seen[v] = nil
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "null"
end
local keys = {}
for k in Ports do table.insert(keys, k) end
table.sort(keys)
print("KEYS " .. table.concat(keys, ","))
local ships = {}
for id, def in Ships.Ships do
	if type(def) == "table" and type(def.cargo) == "number" then
		ships[id] = { id = def.id, name = def.name, class = def.class, price = def.price, cargo = def.cargo, speed = def.speed, hull = def.hull, cannons = def.cannons, crew = def.crew,
			-- 조선소 판매 조건(원판 Ships.saleBlock·BuyShip): 고도판 조선소가 같은 규칙으로 막는다
			specialPort = def.specialPort, minAdventure = def.minAdventure, nation = def.nation, regions = def.regions, techReq = def.techReq, visual = def.visual, steam = def.steam, trait = def.trait, rowed = def.rowed, fuelPerDay = def.fuelPerDay }
	end
end
local trade = { PRODUCE_MULT = TradeMath.PRODUCE_MULT, DEMAND_MULT = TradeMath.DEMAND_MULT, BASE_SELL_RATE = TradeMath.BASE_SELL_RATE, MAX_SELL_RATE = TradeMath.MAX_SELL_RATE,
	STEP = 0.02, MIN_STOCK_MULT = 0.5, MAX_STOCK_MULT = 2.0, START_COINS = 500, START_SHIP = "caravel" }
-- 항만청 면허(원판 Ships.Licenses + Facility.BuyLicense): 항만청이 있는 항구는 원판 Facilities.has 로 판정(발전도 1 기준)
local Facilities = require("./Facilities")
local Harbor = require("./Harbor")
local PortOrder = require("./PortOrder")
local harbor = {}
for id in Ports.Ports do
	if Facilities.has("harbormaster", id, 1, nil) then harbor[id] = true end
end
-- 왕궁 작위(원판 Facilities.TITLES·TITLE_SELL_BONUS + Facility.Audience): 왕궁 항구도 원판 Facilities.has 로(발전도 1 기준)
local palace = {}
for id in Ports.Ports do
	if Facilities.has("palace", id, 1, nil) then palace[id] = Facilities.palaceName(id) end
end
-- 항구 자연 성장(원판 Services/Harbor grow): 연도·지역·특산품에만 달린 활력 기본값(교역량 곱 전)을 원본 함수로 미리 계산
-- vit0[항구] = {{연도, 값}, ...} 값이 바뀌는 해만. 교역량·항구 파동·축제·부흥은 고도가 같은 식으로 곱한다.
local Regions = require("./Regions")
local harborGrow = { region = {}, vit0 = {}, regime = {}, SELF_GROW_CAP = Harbor.THRESHOLDS[4] - 1, FESTIVALS = Harbor.FESTIVALS,
	REVIVALS = Harbor.REVIVALS, REVIVAL_COOLDOWN = Harbor.REVIVAL_COOLDOWN, FROM = 1517, TO = 1800 }
do
	local lastR = nil
	for y = harborGrow.FROM, harborGrow.TO do
		local r = Harbor.regime(y)
		if r.id ~= lastR then table.insert(harborGrow.regime, { y, r.id, r.kind }) lastR = r.id end
	end
	for id, port in Ports.Ports do
		local rid = Regions.of(port).id
		harborGrow.region[id] = rid
		local list, last = {}, nil
		for y = harborGrow.FROM, harborGrow.TO do
			local v = Harbor.vitality(Harbor.regime(y), rid, Harbor.producesOf(port.produces, rid, y), 0)
			if v ~= last then table.insert(list, { y, v }) last = v end
		end
		harborGrow.vit0[id] = list
	end
end
-- 길드 허가증 의뢰(원판 Shared/Quests.luau '길드 허가증 의뢰' 블록과 같은 생성 규칙·보상): 항구마다 그 항구 수요품 6개 납품
local permits = {}
for id, port in Ports.Ports do
	if type(port.produces) == "table" and #port.produces >= 1 and type(port.demands) == "table" then
		local need = nil
		for _, g in port.demands do
			if not table.find(port.produces, g) and Ports.Goods[g] then need = g; break end
		end
		if need then
			permits[id] = { goodId = need, amount = 6, rewardCoins = 200, rewardFame = 8, special = port.produces[1] }
		end
	end
end
-- 교역품 설명·품질 등급(원판 KnowledgeCards: 상품마다 knowledgeId 카드 — 희귀도·설명·출처·분류·태그, 있으면 Articles 상세)
local KC = require("./KnowledgeCards")
local goodsInfo = {}
for gid, g in Ports.Goods do
	local c = g.knowledgeId and KC.ById[g.knowledgeId]
	if c then
		local art = KC.Articles and (KC.Articles[g.knowledgeId] or KC.Articles["good_" .. gid])
		local meta = c.meta or {}
		goodsInfo[gid] = { card = c.id, cardName = c.name, rarity = c.rarity, desc = c.description, source = c.source, subkind = meta.subkind,
			tags = meta.tags, details = art and art.details, context = art and art.context, history = art and art.history }
	end
end
local pick = { Ports = Ports.Ports, Goods = Ports.Goods, Nations = Ports.Nations, Ships = ships, Trade = trade, Licenses = Ships.Licenses, Harbormaster = harbor,
	Palace = palace, Titles = Facilities.TITLES, TitleSellBonus = { value = Facilities.TITLE_SELL_BONUS },
	-- 항구 투자(원판 Shared/Harbor.luau + Services/Harbor.Invest): 단계·판매 보너스·정비 할인·투자 금액
	HarborInvest = { THRESHOLDS = Harbor.THRESHOLDS, SELL_BONUS = Harbor.SELL_BONUS, COST_DISCOUNT = Harbor.COST_DISCOUNT, OPTIONS = Harbor.OPTIONS },
	HarborGrow = harborGrow, Permits = permits, GoodsInfo = goodsInfo,
	-- 항구 치안(원판 Shared/PortOrder + Services/Order): 상수만, 목표식은 scripts/port_order.gd(parity orderTarget)
	PortOrder = { BASE = PortOrder.BASE, HAVENS = PortOrder.HAVENS, HAVEN_MALUS = PortOrder.HAVEN_MALUS, PIRATE_ERA = PortOrder.PIRATE_ERA,
		GUARD_STAGE_BONUS = PortOrder.GUARD_STAGE_BONUS, HARBOR_LEVEL_BONUS = PortOrder.HARBOR_LEVEL_BONUS, DRIFT_PER_DAY = PortOrder.DRIFT_PER_DAY,
		PATROL_COST = PortOrder.PATROL_COST, PATROL_GAIN = PortOrder.PATROL_GAIN, PATROL_COOLDOWN = PortOrder.PATROL_COOLDOWN, SELL_PER_POINT = PortOrder.SELL_PER_POINT,
		LABELS_BELOW = { PortOrder.LABELS[1].below, PortOrder.LABELS[2].below, PortOrder.LABELS[3].below, PortOrder.LABELS[4].below, PortOrder.LABELS[5].below } } }
print("JSON " .. enc(pick))

-- Optional navigation export (Luau CLI): luau export_data.luau -a --navigation
-- Stage the original PortEras and SeaRoutes1..6 modules beside the existing
-- Ports/Ships/TradeMath modules. The CLI has no file I/O; capture stdout.
-- Existing KEYS/JSON records are unchanged. In optional mode, six SEA_ROUTES_N
-- records contain the flat source objects for data/sea_routes_N.json, followed
-- by PORT_ERAS_1517 (the data fields of data/port_eras_1517.json) and NAVIGATION_META
-- (platform-neutral record/source-path manifest). Keep source
-- commit/blob provenance and explanatory semantics in the consuming wrapper;
-- this exporter cannot discover the staged files' Git provenance by itself.
if ... == "--navigation" then
	local routeChunks = {
		require("./SeaRoutes1"), require("./SeaRoutes2"), require("./SeaRoutes3"),
		require("./SeaRoutes4"), require("./SeaRoutes5"), require("./SeaRoutes6"),
	}
	local PortEras = require("./PortEras")
	local year = 1517
	local shared = "roblox-games/mare-essentia/src/ReplicatedStorage/Shared/"
	local sources = { PORT_ERAS_1517 = { shared .. "Ports.luau", shared .. "PortEras.luau" } }
	for i, chunk in ipairs(routeChunks) do
		-- Retain the original compressed strings; do not decode/recalculate routes.
		local label = "SEA_ROUTES_" .. tostring(i)
		sources[label] = { shared .. "SeaRoutes" .. tostring(i) .. ".luau" }
		print(label .. " " .. enc(chunk))
	end
	local portIds = {}
	for id in Ports.Ports do table.insert(portIds, id) end
	table.sort(portIds)
	local eraRows = {}
	for _, id in ipairs(portIds) do
		-- Explicit null means absent from Since, not the game's default year 0.
		local sinceYear = PortEras.Since[id]
		table.insert(eraRows, enc(id) .. ':{"sinceYear":' .. enc(sinceYear) .. ',"openAt1517":' .. enc(PortEras.isOpen(id, year)) .. '}')
	end
	local starts = {}
	for id, nation in Ports.Nations do
		starts[id] = { configuredPort = nation.startPort, effectivePort = PortEras.startPortFor(nation, year) }
	end
	print('PORT_ERAS_1517 {"schemaVersion":1,"referenceYear":' .. enc(year)
		.. ',"startFallback":' .. enc(PortEras.StartFallback)
		.. ',"ports":{' .. table.concat(eraRows, ",") .. '}'
		.. ',"nationStartsAt1517":' .. enc(starts) .. '}')
	print("NAVIGATION_META " .. enc({
		format = "SEA_LEDGER_NAVIGATION_JSON_LINES",
		schemaVersion = 1,
		sourceFiles = sources,
		routeDecoderSource = shared .. "SeaRoutes.luau",
		sourceProvenance = "caller_supplied_commit_and_blob_shas",
	}))
end

-- Offline read-only crosswalk. This lives outside the Roblox project tree.
local K, C, T = loadModule("KnowledgeTree"), loadModule("KnowledgeCards"), loadModule("KnowledgeTaxonomy")
local P, PC, E = loadModule("Ports"), loadModule("ProductionChains"), loadModule("Economy")
local H, RG, F = loadModule("Harbor"), loadModule("Regions"), loadModule("Facilities")
local Tech, Ships, Skill = loadModule("Tech"), loadModule("Ships"), loadModule("Skills")
local Sc, TM = loadModule("Scholars"), loadModule("TradeMath")
local FirstR, Supply = loadModule("FirstTechnologyResearch"), loadModule("FirstAdoptionSupply")
local D = { KnowledgeTree = K, Cards = C, Ports = P, Harbor = H, Scholars = Sc, Facilities = F, Economy = E, Tech = Tech }
local S = {
	Build = { researchBonus = function() return 0 end },
	People = { discBonus = function() return 0 end, goodsBonus = function() return 1 end },
	State = { gainXp = function() end },
}
local L = loadModule("Knowledge")(D, S)
local Econ = loadModule("Econ")(D, S)
local Player = loadModule("Research")(D, S)
local Pace = loadModule("Pace")(D, S)

local arrays = setmetatable({}, { __mode = "k" })
local function array(initial)
	local t = initial or {}
	arrays[t] = true
	return t
end
local function list(values, sort)
	local t = array()
	for _, v in ipairs(values or {}) do table.insert(t, v) end
	if sort then table.sort(t) end
	return t
end
local function keys(map)
	local t = array()
	for k in pairs(map or {}) do table.insert(t,k) end
	table.sort(t)
	return t
end
local function quote(s)
	return '"' .. s:gsub('[%z\1-\31\\"]', function(c)
		if c == '"' or c == "\\" then return "\\" .. c end
		return ("\\u%04x"):format(string.byte(c))
	end) .. '"'
end
local function json(x)
	local typ = type(x)
	if typ == "string" then return quote(x) end
	if typ == "number" then
		assert(x == x and math.abs(x) ~= math.huge, "nonfinite value")
		return tostring(x)
	end
	if typ == "boolean" then return tostring(x) end
	assert(typ == "table", "unsupported value " .. typ)
	local o = {}
	if arrays[x] then
		for i, v in ipairs(x) do o[i] = json(v) end
		return "[" .. table.concat(o, ",") .. "]"
	end
	for _, k in keys(x) do table.insert(o, quote(k) .. ":" .. json(x[k])) end
	return "{" .. table.concat(o, ",") .. "}"
end

local issues, tests = array(), array()
local function check(ok, message)
	assert(ok, "crosswalk: " .. message)
	table.insert(tests, message)
end
local function note(kind, id, target)
	table.insert(issues, { kind = kind, source = id, target = target })
end
local function checkedLinks(values, byId, kind, id)
	local out = array()
	for _, v in ipairs(values or {}) do
		if byId[v] then table.insert(out, v) else note(kind, id, v) end
	end
	return out
end
local function entireGraphAcyclic(byId, edges)
	local states = {}
	local function visit(id)
		if states[id] == 2 then return true end
		if states[id] == 1 then return false end
		states[id] = 1
		for _, key in ipairs(edges(byId[id])) do
			if byId[key] and not visit(key) then return false end
		end
		states[id] = 2
		return true
	end
	for id in pairs(byId) do if not visit(id) then return false end end
	return true
end
local function gather(map, key, value)
	local group = map[key]
	if not group then group = array(); map[key] = group end
	table.insert(group, value)
end

local domains, disciplines, nodes, goods, ports = array(), array(), array(), array(), array()
local worldTech, personalTech, recipes, brands = array(), array(), array(), array()
local byDiscCards, byDiscCross, byDiscCivil, byDiscRecipe, byDiscStudy = {}, {}, {}, {}, {}
local listedProduces, listedDemands, fxByGood, localDiscByGood, unlocks = {}, {}, {}, {}, {}
local directGoods, documentGoodRelations = {}, {}
local reportCount, reportDirect, goodsEffectCount, plannedCount = 0, 0, 0, 0
local recognizedSales, encyclopediaOnlyByField = {}, {}
local function priceLink(fx, cardId)
	local out = array()
	for _, goodId in ipairs(fx and fx.goods or {}) do
		if not P.Goods[goodId] then note("unknown_direct_goods_effect", cardId, goodId)
		elseif type(fx.goodsMult) ~= "number" then note("no_numeric_goods_effect", cardId, goodId)
		else
			table.insert(out, { good = goodId, saleFraction = fx.goodsMult })
			gather(fxByGood, goodId, { card = cardId, saleFraction = fx.goodsMult })
			recognizedSales[goodId] = true
		end
	end
	return out
end

for _, dm in ipairs(K.Domains) do table.insert(domains, { id = dm.id, name = dm.name }) end
for _, id in keys(C.ById) do
	local card, n, path = C.ById[id], K.ById[id], T.path(id)
	local f, r, meta = n and n.fx or nil, card.research, card.meta
	local prices = priceLink(f, id)
	local reportPrereqs, discovery, cross = array(), nil, list(path.relatedDisciplines, true)
	if not n then encyclopediaOnlyByField[card.field] = (encyclopediaOnlyByField[card.field] or 0) + 1 end
	if n then
		reportCount += 1
		reportPrereqs = checkedLinks(n.needs, K.ById, "report_prerequisite_without_node", id)
		gather(byDiscCards, n.disc, id)
		for _, disc in K.CardRelatedDisciplines[id] or {} do gather(byDiscCross, disc, id) end
	end
	if r then
		discovery = { found = checkedLinks(r.found, C.ById, "discovery_prerequisite_missing_card", id),
			reported = checkedLinks(r.reported, C.ById, "research_prerequisite_missing_card", id),
			quest = r.quest, assistDiscipline = r.assistDisc, allowReported = r.allowReported }
	end
	if #prices > 0 then goodsEffectCount += 1 end
	local effects
	if f and (f.speed or f.cannon or #prices > 0) then
		reportDirect += 1
		effects = { sailSpeed = f.speed, navalCannon = f.cannon, sale = prices }
	end
	local documentary = array()
	for _, relation in meta and meta.relations or {} do
		local good = type(relation.target) == "string" and relation.target:match("^good:(.+)$")
		if good then
			if P.Goods[good] then
				table.insert(documentary, { good = good, relation = relation.type, numericEffect = false })
				gather(documentGoodRelations, good, id)
			else note("missing_documentary_good", id, good) end
		end
	end
	table.insert(nodes, {
		id = id, name = card.name, rarity = card.rarity, field = card.field, domain = path.domain,
		encyclopediaDiscipline = path.discipline, classificationSubfield = path.sub, relatedDisciplines = cross,
		reportDiscipline = n and n.disc, reportPrerequisites = reportPrereqs,
		reportStatus = if not n then "encyclopedia_only_no_report_node" elseif effects then "direct_report_effect"
			else "reportable_no_direct_card_modifier",
		reportOrigin = if not n then nil elseif n.auto then "generated" else "authored",
		worldEconomyResearchOnReport = n ~= nil and Econ.DISC_TECH[n.disc] ~= nil,
		earliestDiscoveryYear = card.fromYear, visitPort = card.visitPort,
		researchDiscovery = discovery, effects = effects, documentaryGoodsLinks = documentary,
	})
end
for _, id in keys(K.DisciplineGoods) do
	directGoods[id] = checkedLinks(K.DisciplineGoods[id], P.Goods, "local_discipline_good_missing", id)
	for _, goodId in ipairs(directGoods[id]) do gather(localDiscByGood, goodId, id) end
end

local function addUnlock(techId, kind, id, fuelPerDay)
	check(Tech.Tech[techId] ~= nil, "technology exists for " .. kind .. ":" .. tostring(id))
	local fuel = if fuelPerDay and fuelPerDay > 0 then { good = "coal", perDay = fuelPerDay } else nil
	if fuel then check(P.Goods[fuel.good] ~= nil, "ship fuel is a real good: " .. tostring(id)) end
	gather(unlocks, techId, { kind = kind, id = tostring(id), voyageFuel = fuel })
end
for _, id in keys(Ships.Ships) do local d = Ships.Ships[id]; if d.techReq then addUnlock(d.techReq,"ship",id,d.fuelPerDay) end end
for _, id in keys(Ships.CannonById) do local d = Ships.CannonById[id]; if d.techReq then addUnlock(d.techReq,"ship_cannon",id) end end
for i, d in ipairs(Ships.Plating) do if d.techReq then addUnlock(d.techReq,"ship_plating_level",i) end end
for _, id in keys(Skill.Skills) do local d = Skill.Skills[id]; if d.techReq then addUnlock(d.techReq,"battle_skill",id) end end

for _, id in ipairs(Tech.Order) do
	local t = Tech.Tech[id]
	for _, c in ipairs(t.requiresCards) do
		check(C.ById[c] ~= nil, "player technology required card exists: " .. id .. ":" .. c)
		local disc = T.path(c).discipline
		if disc and not table.find(byDiscStudy[disc] or {}, id) then gather(byDiscStudy, disc, id) end
	end
	table.insert(personalTech, {
		id = id, name = t.name, coinCost = t.cost, needsDiscovered = list(t.requiresCards),
		needsResearched = checkedLinks(t.requiresTech, Tech.Tech, "player_technology_prerequisite_missing",id),
		portDevelopmentPrerequisite = false,
		effects = { pumpDamageReduction = t.pumpReduction, cargoCapacityFraction = t.cargoMult,
			navalCannonFraction = t.cannonMult, skill = t.skill },
		unlocks = unlocks[id] or array(), tradePriceEffect = false, makesGoods = false,
	})
end
-- Probe the actual readiness function on either side of a historical reference date.
-- This keeps exports truthful while an older source branch and the no-calendar rollout coexist.
local calendarNode = assert(E.CIVIL_TECH_BY_ID.industrial_metallurgy)
local calendarTown = { civTech = { steam_pumping = true }, tech = { craft = calendarNode.level },
	stage = calendarNode.stage, treasury = calendarNode.cost, stock = { iron = 1 }, produces = {} }
local earlyStatus = E.technologyStatus(calendarTown, calendarNode, calendarNode.since - 1)
check(E.technologyStatus(calendarTown, calendarNode, calendarNode.since) == "ready"
	and (earlyStatus == "ready" or earlyStatus == "future"), "exact source world-technology calendar policy")
local calendarBlocksWorldTechnology = earlyStatus == "future"

for _, d in ipairs(E.CIVIL_TECH) do
	check(K.DisciplineById[d.disc] ~= nil, "world-technology display discipline is active: " .. d.id)
	check(E.BUILD_BY_ID[d.facility] ~= nil, "world-technology facility exists: " .. d.id)
	gather(byDiscCivil, d.disc, d.id)
	if d.resource then check(P.Goods[d.resource] ~= nil, "world-technology resource exists: " .. d.id) end
	table.insert(worldTech, {
		id = d.id, name = d.name, displayDiscipline = d.disc, historicalReferenceYear = d.since,
		minWorldYear = if calendarBlocksWorldTechnology then d.since else nil,
		worldEconomyField = d.field, minFieldScore = d.level, minWorldCityStage = d.stage, treasuryCost = d.cost,
		localResourceOrOneUnitStock = d.resource, needsAdopted = checkedLinks(d.requires, E.CIVIL_TECH_BY_ID, "world_technology_prerequisite_missing",d.id),
		buildingDemand = { facility = d.facility, existingTargetIncreaseFraction = d.buildingDemand },
		economyEffectsAdded = d.effects, fixedGoodPriceEffect = false, directlyRequiresKnowledgeCard = false,
	})
end
local localTech, industrialTech, municipalTech = array(), array(), array()
local catalogueWorld = E.newWorld({year = 1517, seed = 21910})
local q = assert(E.QANAT_STUDY)
local qn = assert(E.CIVIL_TECH_BY_ID[q.technology])
local qanatTown = { id = q.portId, civTech = {}, produces = catalogueWorld.towns[q.portId].produces, bld = {farm = 1}, tech = {[qn.field] = qn.level},
	stage = qn.stage, stock = {[qn.resource] = 1}, treasury = qn.cost }
check(P.Ports[q.portId] ~= nil and K.ById[q.geography] ~= nil and C.ById[q.finding] ~= nil
	and C.ById[q.finding].visitPort == q.portId, "local qanat cards and filing city are real")
check(E.technologyStatus({id = "lisbon"}, qn) == "outside"
	and E.technologyStatus(qanatTown, qn) == "dossier", "local qanat needs the authorized city's actual filing")
E.recordQanatDossier({towns = {[q.portId] = qanatTown}})
check(E.technologyStatus(qanatTown, qn) == "ready", "local qanat dossier and economic conditions")
check(E.technologyView(qanatTown, 1517).total == #worldTech + 1
	and E.technologyView(catalogueWorld.towns.lisbon, 1517).total == #worldTech,
	"local extension does not raise every city's catalogue")
table.insert(localTech,{id = q.technology, port = q.portId, discovery = q.finding, priorReport = q.geography,
	worldEconomyField = qn.field, minFieldScore = qn.level, minWorldCityStage = qn.stage,
	facility = qn.facility, resource = qn.resource, treasuryCost = qn.cost, effect = qn.effects})

-- Current live code catalogue; this read-only export does not turn design rows into game rules.
for _, node in ipairs(E.INDUSTRIAL_TECH) do
	local recipe = PC.ById[node.recipe]
	local eligiblePorts, reports = array(), array()
	for _, id in ipairs(catalogueWorld.order) do
		if E.hasIndustrialRecipe(catalogueWorld.towns[id], node) then table.insert(eligiblePorts, id) end
	end
	for _, id in ipairs(node.reports) do
		local knowledge = K.ById[id]
		local discipline = (node.reportDisciplines and node.reportDisciplines[id]) or (knowledge and knowledge.disc)
		table.insert(reports, {id = id, discipline = discipline})
	end
	table.insert(industrialTech, {id = node.id, eligiblePorts = eligiblePorts, reports = reports,
		worldEconomyField = node.field, minFieldScore = node.level, minWorldCityStage = node.stage,
		facility = node.facility, inputGood = node.resource, treasuryCost = node.cost, recipe = node.recipe,
		outputGood = recipe and PC.goodId(recipe), capacityBonus = node.capacityBonus, requiresMunicipalDossier = true})
end

for _, node in ipairs(E.MUNICIPAL_TECH) do
	local eligiblePorts, reports, storageGoods = array(), array(), array()
	for _, id in ipairs(catalogueWorld.order) do
		if E.hasDossierProject(catalogueWorld.towns[id], node) then table.insert(eligiblePorts, id) end
	end
	for _, id in ipairs(node.reports) do
		local knowledge = K.ById[id]
		local discipline = (node.reportDisciplines and node.reportDisciplines[id]) or (knowledge and knowledge.disc)
		table.insert(reports, {id = id, discipline = discipline})
	end
	for _, good in ipairs(keys(node.storageGoods or {})) do table.insert(storageGoods, good) end
	table.insert(municipalTech, {id = node.id, eligiblePorts = eligiblePorts, reports = reports,
		worldEconomyField = node.field, minFieldScore = node.level, minWorldCityStage = node.stage,
		facility = node.facility, inputGood = node.resource, materialCost = node.materialCost, treasuryCost = node.cost,
		storageGoods = storageGoods, stockLossReduction = node.stockLossReduction, operatingRetention = node.operatingRetention,
		archivedTheatreInvites = node.archivedTheatreInvites,
		reliefPortionsPerLot = node.reliefPortionsPerLot, maxRiceLotsPerWarehouse = node.maxRiceLotsPerWarehouse,
		warehouseBudgetShare = node.warehouseBudgetShare,
		needsAdopted = list(node.requires), requiresMunicipalDossier = true})
end

local firstResearch, supplyCandidates = array(), array()
for _, id in ipairs(keys(FirstR.ByTech)) do
	local row = FirstR.ByTech[id]
	local study = C.ById[row.studyId]
	check(E.CIVIL_TECH_BY_ID[id] and study and study.research and study.visitPort == row.portId
		and FirstR.ByStudy[row.studyId].techId == id, "first research maps a real original study: " .. id)
	table.insert(firstResearch, {id = id, study = row.studyId, port = row.portId})
end
for _, node in ipairs(E.CIVIL_TECH) do
	if not node.resource then continue end
	local good = node.resource
	local town = {id = "lisbon",civTech = {[node.id] = true},stock = {[good] = 0},
		dem = {[good] = 3},price = {[good] = 10},treasury = 100}
	local offer = Supply.open(node,town,4,function() return 20 end)
	if offer then table.insert(supplyCandidates,{id = node.id, good = offer.goodId, duration = offer.expires - offer.opened}) end
	town.treasury = 0
	check(Supply.open(node,town,4,function() return 20 end) == nil, "funding cannot be bypassed: " .. node.id)
end
local runtimeCoverage = {
	authority = "native_source",
	baselineCityIds = array(),
	localizedCity = localTech,
	industrialCity = industrialTech,
	municipalFacility = municipalTech,
	firstResearch = firstResearch,
	firstAdoptionEligible = #worldTech,
	supplyCandidates = supplyCandidates,
}
for _, row in ipairs(worldTech) do table.insert(runtimeCoverage.baselineCityIds,row.id) end

for _, rec in ipairs(PC.Recipes) do
	local output = PC.goodId(rec)
	gather(byDiscRecipe, rec.disc, output)
	check(P.Goods[output] ~= nil, "recipe output exists in Ports.Goods: " .. output)
	check(K.TaxonomyById[rec.disc] ~= nil, "recipe topic exists: " .. output)
	table.insert(recipes, {
		id = rec.id, inputsInEngineOrder = checkedLinks(rec.inputs, P.Goods, "recipe_input_missing",rec.id), good = output,
		disciplineTopic = rec.disc, buildingLabel = rec.building, minWorldCityStage = rec.minLevel,
		minCraft = 1.12, inputMode = "first_input_with_real_surplus_after_reserve_not_all_ingredients",
		baseValueFactor = rec.valueMult, namedFacilityRequired = false, requiresCard = false,
	})
end
local registeredBrandCount = 0
for _, brand in ipairs(PC.Brands) do
	local output = PC.brandId(brand)
	if P.Goods[output] then registeredBrandCount += 1 end
	check(P.Ports[brand.port] ~= nil, "origin port exists: " .. output)
	check(P.Goods[brand.source] ~= nil, "brand material exists: " .. output)
	check(PC.ById[brand.recipe] ~= nil, "brand recipe exists: " .. output)
	table.insert(brands, { good = P.Goods[output] and output, declaredId = output,
		registeredInPortsGoods = P.Goods[output] ~= nil, sourceGood = brand.source, originPort = brand.port,
		intermediateGood = PC.goodId(PC.ById[brand.recipe]), destinations = checkedLinks(brand.destinations, P.Ports, "unknown_brand_destination", output),
		requiresRealStockAndPriceGapForExports = true })
end
local harborLevels, worldStages, fields = array(), array(), array()
for i, threshold in ipairs(H.THRESHOLDS) do
	check(H.level(threshold) == i, "harbor investment threshold " .. i)
	table.insert(harborLevels, { level = i, minimumInvestedCoins = threshold, name = H.NAMES[i], sellRateBonus = H.SELL_BONUS[i],
		repairHireSupplyDiscount = H.COST_DISCOUNT[i] })
end
for i, threshold in ipairs(E.STAGE_POP) do
	check(E.stageOfPop(threshold) == i, "world city initial stage " .. i)
	table.insert(worldStages, { stage = i, populationThreshold = threshold, name = E.STAGE_NAMES[i] })
end
for _, field in ipairs(E.TECH_FIELDS) do table.insert(fields, { id = field, name = E.TECH_NAMES[field] }) end
local jointSteps, lastJoint = array(), 0
for point = 0, 100 do
	local level = L.techLevel({ portTech = { london = { physics = point } } }, "london", "physics")
	if level > lastJoint then table.insert(jointSteps, point); lastJoint = level end
end
for _, id in keys(P.Ports) do
	local port = P.Ports[id]
	for _, good in ipairs(port.produces) do
		if P.Goods[good] then gather(listedProduces,good,id) else note("unknown_port_produce",id,good) end
	end
	for _, good in ipairs(port.demands) do
		if P.Goods[good] then gather(listedDemands,good,id) else note("unknown_port_demand",id,good) end
	end
	local localDiscs = list(L.portDisciplines(id), true)
	local visitThresholds = {}
	for _, kind in {"trade", "tavern", "harbormaster", "yard", "palace", "scholar", "battle", "diplomacy", "bank", "guild"} do
		visitThresholds[kind] = F.visitMinimum(kind, id)
	end
	table.insert(ports, { id = id, name = port.name, region = RG.of(port).id, country = port.country,
		jointResearchDisciplines = localDiscs, explicitFacilityVisitDevelopment = visitThresholds,
		staticProduce = list(port.produces), staticDemand = list(port.demands),
		shipyard = port.shipyard == true })
end
for _, id in keys(P.Goods) do
	local g = P.Goods[id]
	local sourceKnowledge = g.knowledgeId
	if sourceKnowledge and not C.ById[sourceKnowledge] then
		note("goods_encyclopedia_reference_missing_card",id,sourceKnowledge)
		sourceKnowledge = nil
	end
	table.insert(goods, { id = id, name = g.name, basePrice = g.basePrice, resourceKind = g.resourceKind,
		encyclopediaCard = sourceKnowledge, displayedDiscipline = g.discipline,
		staticProducerPorts = listedProduces[id] or array(), staticDemandPorts = listedDemands[id] or array(),
		localResearchDisciplines = localDiscByGood[id] or array(), reportSaleBonuses = fxByGood[id] or array(),
		documentaryCardLinks = documentGoodRelations[id] or array(),
		historicalMarketRules = { originRegions = list(H.ORIGIN[id]), transplantYearsByRegion = H.TRANSPLANT[id] or {} },
		kind = if PC.BrandById[id] then "regional_brand" elseif PC.ByGood[id] then "processed" else "base_good" })
end
for _, id in keys(K.TaxonomyById) do
	local d = K.TaxonomyById[id]
	local live = K.DisciplineById[id]
	if d.planned then plannedCount += 1 end
	local econFields = Econ.DISC_TECH[id] or {}
	local applications = array()
	for _, civil in ipairs(worldTech) do
		if econFields[civil.worldEconomyField] then table.insert(applications, civil.id) end
	end
	table.insert(disciplines, {
		id = id, name = d.name, domain = d.domain, parent = d.parent,
		researchStatus = if d.planned then "planned_no_discipline_report_or_world_points" else "active",
		reportGate = live and live.openAt and { parent = d.parent, minimumParentReports = live.openAt, ownReportedAlsoOpens = true } or nil,
		reportCardIds = byDiscCards[id] or array(), recognizedCrossDisciplineReports = byDiscCross[id] or array(),
		worldEconomyFieldWeights = econFields, contributesToFieldUsedByWorldTech = applications,
		worldTechnologyLabeledForDiscipline = byDiscCivil[id] or array(),
		personalResearchViaCardClassification = byDiscStudy[id] or array(),
		productionRecipeGoodsTopic = byDiscRecipe[id] or array(),
		localResearchBuyGoods = directGoods[id] or array(),
	})
end

check(F.visitMinimum("scholar","london") == 2 and F.has("scholar","london",1) and not F.has("scholar","london",1,1),
	"declared visit facility development is distinct from the existing academic report endpoint")
check(#K.Nodes == reportCount, "reportable runtime nodes exactly match real knowledge cards")
check(#Tech.Order == #personalTech, "personal research order is complete")
check(#jointSteps == 4 and jointSteps[1] == 6 and jointSteps[4] == 60, "local port disciplinary scales 0 to 4")
check(entireGraphAcyclic(K.ById,function(x) return x.needs end), "card report prerequisite graph is acyclic")
check(entireGraphAcyclic(K.TaxonomyById,function(x) return if x.parent then { x.parent } else {} end), "discipline parent graph is acyclic")
check(entireGraphAcyclic(E.CIVIL_TECH_BY_ID,function(x) return x.requires or {} end), "world tech prerequisite graph is acyclic")
check(entireGraphAcyclic(Tech.Tech,function(x) return x.requiresTech end), "personal tech prerequisite graph is acyclic")
local function near(a,b) return math.abs(a-b) < 1e-7 end
local seenTea = { discovered = { bot_tea_plant = true }, reported = {} }
check(near(K.goodsMult(seenTea,"tea"),1), "discovered but unreported tea card gives no sale bonus")
seenTea.reported.bot_tea_plant = true
check(near(K.goodsMult(seenTea,"tea"),1.06) and near(K.goodsMult(seenTea,"coffee"),1), "tea report raises only its real good by 6 percent")
local noBuy = { harbor = {}, reported = {}, portTech = {} }
local candidates = {}
for _, p in ipairs(ports) do if table.find(p.jointResearchDisciplines,"botany") then table.insert(candidates,p.id) end end
check(#candidates > 0, "botany research uses real academic ports")
local acadPort = candidates[1]
local localStudy = { harbor = {}, reported = {}, portTech = { [acadPort] = { botany = 6 } } }
check(near(L.supplyMult(noBuy,acadPort,"tea"),1), "zero local studies no purchase discount")
check(near(L.supplyMult(localStudy,acadPort,"tea"),0.98), "local discipline 1 reduces matching buy multiplier; distinct from seller reports")
check(L.disciplineOpens(localStudy,acadPort,"tea") and not L.disciplineOpens(localStudy,acadPort,"coffee"), "local research does not unlock unrelated goods")
check(H.role({produces = {},demands = {}}, "europe", 1750, 1, "tea", true) == nil, "research availability cannot invent a port commodity")
local initialTown = E.newWorld({year = 1650, seed = 21910}).towns.london
local taughtTown
S.Harbor = { level = function() return 1 end }
S.Pace = Pace
S.Perk = { addAffinity = function() end }
S.Econ = { teach = function(state, id, discipline, points)
	check(id == "london" and discipline == "botany" and points == Pace.RARITY_DAYS[C.ById.bot_tea_plant.rarity],
		"real report passes exact discipline and rarity points to the world economy")
	taughtTown = Econ.teach(state,id,discipline,points)
end }
local reporter = { discovered = { bot_tea_plant = true }, reported = { bot_new_seeds = true },
	portId = "london", startYear = 1650, day = 0, coins = 0, fame = 0 }
check(L.handlers.ReportKnowledge(reporter,{ scholarId = "port_report", cardId = "bot_tea_plant" }) and reporter.reported.bot_tea_plant,
	"real port report handler accepts only a discovered card with its prior report")
check(taughtTown and taughtTown.tech.agri > initialTown.tech.agri and near(taughtTown.tech.gov,initialTown.tech.gov),
	"real world economy increments the matching field and does not change unrelated fields in the fixture")
local town = { civTech = {}, tech = { craft = 1.6 }, stage = 4, treasury = 1100, stock = {}, produces = {}, civBonus = { craft = 1 } }
local alloy = E.CIVIL_TECH_BY_ID.industrial_metallurgy
check(E.technologyStatus(town,alloy,1759) == (if calendarBlocksWorldTechnology then "future" else "prerequisite"),
	"earlier year cannot bypass the observed world policy or the existing prior technology")
check(E.technologyStatus(town,alloy,1760) == "prerequisite", "city branch needs its own predecessor")
town.civTech.steam_pumping, town.civTech.glassmaking = true, true
check(E.technologyStatus(town,alloy,1760) == "resource", "world tech needs a good already produced or stocked")
town.stock.iron = 1
town.treasury = 1099
check(E.technologyStatus(town,alloy,1760) == "capital", "resource and research do not bypass treasury")
town.treasury = 1100
check(E.adoptTechnologies(town,nil,alloy.id) == 1 and town.civTech.industrial_metallurgy and town.treasury == 0
	and near(town.civBonus.craft,1.05), "world adoption deducts treasury and applies its actual craft effect")
local captain = { discovered = { phy_papin_digester = true }, tech = {}, coins = 2500 }
check(Player.blockReason(captain,Tech.Tech.steam_paddle) ~= nil, "player discovery alone cannot skip prerequisite tech")
captain.tech.steam_pump = true
check(Player.handlers.Research(captain,{ techId = "steam_paddle" }) and captain.tech.steam_paddle and captain.coins == 0,
	"personal research uses discovered card, prior tech and coins, not reported card or city level")
local acid = { stage = 4, produces = { ginseng = true }, tech = { commerce = 1.6, craft = 1.2, sea = 1.35 },
	prosperity = 0.85, civBonus = { trade = 1 } }
local brand = PC.BrandById.b_busan_ginseng_medicine
check(P.Goods.b_busan_ginseng_medicine and E.industryStage(acid,brand) == 3,
	"Busan actual brand stage 3 not yet international without trade institution bonus")
acid.civBonus.trade = 1.02
check(E.industryStage(acid,brand) == 4, "international industry stage requires actual trade institution bonus")
local activeTech = {}
for _, d in ipairs(disciplines) do if next(d.worldEconomyFieldWeights) then table.insert(activeTech,d.id) end end
local summary = {
	domains = #domains, activeDisciplines = #disciplines - plannedCount, plannedDisciplines = plannedCount,
	disciplinesWithWorldResearchWeight = #activeTech, encyclopediaCards = #nodes, reportNodes = reportCount,
	reportCardsWithDirectEffects = reportDirect, reportCardsWithGoodsEffects = goodsEffectCount,
	exactGoodsWithReportSaleBonus = #keys(recognizedSales), encyclopediaOnlyCards = #nodes - reportCount, encyclopediaOnlyByField = encyclopediaOnlyByField,
	reportNodesWithoutDirectModifier = reportCount - reportDirect, worldEconomicFields = #fields, worldTech = #worldTech,
	activeCityTechnologyIds = #worldTech + #localTech + #industrialTech + #municipalTech, localizedWorldTech = #localTech,
	industrialWorldTech = #industrialTech, municipalWorldTech = #municipalTech,
	firstResearchRoutes = #firstResearch, firstSupplyRoutes = #supplyCandidates,
	personalTech = #personalTech, portInvestmentLevels = #harborLevels, worldCityStages = #worldStages, localJointTechLevelsAboveZero = #jointSteps,
	registeredTradeGoods = #goods, productionRecipes = #recipes, regionalBrandsRegistered = registeredBrandCount,
	regionalBrandsDeclared = #brands, listedPorts = #ports, evidenceIssues = #issues, assertions = #tests,
}
table.sort(issues, function(a,b) return a.kind .. ":" .. a.source .. ":" .. a.target < b.kind .. ":" .. b.source .. ":" .. b.target end)
local out = {
	schemaVersion = 1, calendarBlocksWorldTechnology = calendarBlocksWorldTechnology, summary = summary, domains = domains, disciplines = disciplines, knowledgeCards = nodes,
	playerResearch = personalTech, worldEconomyTechnologies = worldTech, runtimeCoverage = runtimeCoverage,
	development = {
		portInvestment = harborLevels, portMarketOrderLevels = array({H.unlockLevel(1),H.unlockLevel(2),H.unlockLevel(3),H.unlockLevel(4),H.unlockLevel(5)}),
		cityPopulation = worldStages, localJointResearchPointThresholds = jointSteps, economicResearchFields = fields,
		reportToWorldResearchRarityPoints = Pace.RARITY_DAYS, knowledgeEraReportThresholds = array(),
		regionEntryKnowledgeReports = {},
	},
	trade = { goods = goods, recipes = recipes, brands = brands, ports = ports, producePriceFactor = TM.PRODUCE_MULT,
		demandPriceFactor = TM.DEMAND_MULT, baseSellRate = TM.BASE_SELL_RATE, maxNormalSellRate = TM.MAX_SELL_RATE },
	unverifiedReferences = issues, assertions = tests,
}
for _, era in ipairs(K.Eras) do table.insert(out.development.knowledgeEraReportThresholds, { id = era.id, name = era.name, minimumReports = era.need }) end
for _, region in keys(K.RegionGates) do
	out.development.regionEntryKnowledgeReports[region] = checkedLinks(K.RegionGates[region], K.ById, "region_gate_missing_report_node", region)
end
if outputMode == "summary" then
	print(json({ summary = summary, calendarBlocksWorldTechnology = calendarBlocksWorldTechnology,
		unverifiedReferences = issues, assertions = tests, runtimeCoverage = runtimeCoverage }))
else
	print(json(out))
end

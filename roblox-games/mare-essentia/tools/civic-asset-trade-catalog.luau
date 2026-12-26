-- Offline kernel, embedded through the existing crosswalk wrapper. Its counts are code data, not live stock or art QA.
local Eco, Ports, B = loadModule("Economy"), loadModule("Ports"), loadModule("PortBuildings")
local P, K, Cards = loadModule("ProductionChains"), loadModule("KnowledgeTree"), loadModule("KnowledgeCards")
local F, Art, H = loadModule("Facilities"), loadModule("AssetIds"), loadModule("Harbor")
K.autofill(Cards.Cards)
local checks = {}
local function checked(id, ok)
	assert(ok, id)
	table.insert(checks, id)
end
local function keys(t)
	local out = {}
	for key in pairs(t) do table.insert(out, key) end
	table.sort(out)
	return out
end
local function escape(s)
	return '"' .. string.gsub(s, '[%z\1-\31\\"]', function(c)
		if c == '\\' or c == '"' then return '\\' .. c end
		return string.format('\\u%04x', string.byte(c))
	end) .. '"'
end
local function json(x)
	local kind = type(x)
	if kind == "string" then return escape(x) end
	if kind == "number" or kind == "boolean" then return tostring(x) end
	assert(kind == "table", "unsupported JSON value: " .. kind)
	local rows = {}
	local order = keys(x)
	if #order == #x then
		for _, v in ipairs(x) do table.insert(rows, json(v)) end
		return "[" .. table.concat(rows, ",") .. "]"
	end
	for _, key in ipairs(order) do table.insert(rows, escape(key) .. ":" .. json(x[key])) end
	return "{" .. table.concat(rows, ",") .. "}"
end
local worldBuildings, buildChains, personalLandmarks, citySceneLandmarks = {}, {}, {}, {}
local techPerBuilding, techCatalog = {}, {}
for _, t in ipairs(Eco.CIVIL_TECH) do
	assert(Eco.BUILD_BY_ID[t.facility], "unknown world facility " .. t.facility)
	techPerBuilding[t.facility] = techPerBuilding[t.facility] or {}
	table.insert(techPerBuilding[t.facility], t.id)
	assert(K.DisciplineById[t.disc], "unknown technology discipline " .. t.disc)
	for _, prereq in ipairs(t.requires or {}) do assert(Eco.CIVIL_TECH_BY_ID[prereq], "unknown technology dependency") end
	if t.resource then assert(Ports.Goods[t.resource], "unknown technology resource") end
	table.insert(techCatalog, { id = t.id, name = t.name, facility = t.facility, field = t.field,
		disciplineLabel = t.disc, minCityStage = t.stage, minResearch = t.level, requires = t.requires or {},
		resource = t.resource, treasuryCost = t.cost, historicalReferenceYear = t.since,
		buildingDemandScaleAdd = t.buildingDemand, effects = t.effects })
end
for _, b in ipairs(Eco.BUILDINGS) do
	table.insert(worldBuildings, { id = b.id, name = b.name, minCityStage = b.minStage or 1,
		treasuryCostPerUnit = b.cost, jobsPerUnit = b.jobs, servesPeoplePerUnit = b.serves,
		technologyIds = techPerBuilding[b.id] or {}, classification = "existing_world_economy" })
end
local stageCount, reportCount = 0, 0
local sensitiveStage = { ["guard:2"] = true }
for _, c in ipairs(B.Chains) do
	assert(B.ById[c.id] == c, "incorrect building chain")
	local stages = {}
	for i, s in ipairs(c.stages) do
		stageCount += 1
		if s.node then
			assert(Cards.ById[s.node], "unknown required card " .. s.node)
			reportCount += 1
		end
		local redact = sensitiveStage[c.id .. ":" .. i] == true
		table.insert(stages, { stage = i, name = s.name, previousStage = if i > 1 then i-1 else nil,
			harborInvestmentStage = s.harbor, effectiveYearGate = s.since, personalCoins = s.cost,
			reportedCardId = if redact then nil else s.node, reportRequired = s.node ~= nil,
			reportNodeExists = if s.node and not redact then K.ById[s.node] ~= nil else nil,
			eraGate = s.era, effects = { saleInCity = s.sell, sailingGlobal = s.speed, navalGlobal = s.cannon, researchInCity = s.research },
			detailsWithheld = if redact then true else nil })
	end
	table.insert(buildChains, { id = c.id, name = c.name, stages = stages })
end
for _, l in ipairs(K.Landmarks) do
	assert(K.LandmarkById[l.id] == l and (l.disc == "any" or K.DisciplineById[l.disc]), "bad personal landmark " .. l.id)
	table.insert(personalLandmarks, { id = l.id, name = l.name, harborInvestmentStage = l.harbor,
		localPresentationDiscipline = l.disc, localPresentationLevel = l.level, personalCoins = l.cost,
		effects = { researchInCity = l.research, exhibitSlots = l.expoSlots, exhibitMultiplier = l.expoMult,
			sailingGlobal = l.speed, jointCooldownReduction = l.jointFast, jointMultiplier = l.jointMult } })
end
for _, l in ipairs(B.Landmarks) do
	if l.tech then assert(Eco.CIVIL_TECH_BY_ID[l.tech], "unknown visual-stage technology " .. l.tech) end
	table.insert(citySceneLandmarks, { id = l.id, name = l.name, category = l.category,
		sceneDevelopmentStage = l.minLevel, sceneYearGate = l.since, cityTechnologyId = l.tech,
		existingClickTab = l.tab, classification = "city_scene_entry_not_canonical_wonder" })
end
local visitFacilities = {}
for _, kind in ipairs({ "trade", "tavern", "harbormaster", "yard", "palace", "scholar", "battle", "diplomacy", "bank", "guild" }) do
	local explicit, dev = {}, {}
	for _, id in ipairs(keys(Ports.Ports)) do
		local minimum = F.visitMinimum(kind, id)
		if minimum then table.insert(dev, { port = id, development = minimum }) end
	end
	for _, id in ipairs(F[kind] or {}) do
		assert(Ports.Ports[id], "unknown facility port")
		table.insert(explicit, id)
	end
	table.insert(visitFacilities, { id = kind, explicitPorts = explicit, developmentGateCities = dev })
end

local labels, supply, demand = {}, {}, {}
for _, k in ipairs(Ports.ResourceKinds) do labels[k.id] = k end
for _, id in ipairs(keys(Ports.Ports)) do
	local port = Ports.Ports[id]
	for _, spec in ipairs({ { port.produces, supply }, { port.demands, demand } }) do
		for _, g in ipairs(spec[1]) do
			assert(Ports.Goods[g], "unrecognized market good " .. g)
			spec[2][g] = spec[2][g] or {}
			table.insert(spec[2][g], id)
		end
	end
end
local omit = { r_gunpowder = true, r_smelt_copper = true, r_smelt_iron = true, r_fertilizer = true }
local goods, recipes, brands, townArt, kindCounts = {}, {}, {}, {}, {}
local groups = { base = 0, processed = 0, origin_brand = 0 }
local missingIcon, buildingArt, homeArt = 0,0,0
for _, id in ipairs(keys(Ports.Goods)) do
	local g, r, b = Ports.Goods[id], P.ByGood[id], P.BrandById[id]
	assert(g.id == id and g.basePrice > 0 and labels[g.resourceKind], "unclassified market good " .. id)
	local group = if b then "origin_brand" elseif r then "processed" else "base"
	groups[group] += 1
	kindCounts[g.resourceKind] = (kindCounts[g.resourceKind] or 0) + 1
	local icon = Art["Goods/" .. id]
	if not icon then missingIcon += 1 end
	local redact = (r and omit[r.id]) or (b and omit[b.recipe])
	table.insert(goods, { id = id, name = g.name, kind = g.resourceKind, group = group,
		basePrice = g.basePrice, documentaryCardId = if redact then nil else g.knowledgeId,
		disciplineLabel = if redact then nil else g.discipline, staticProducePorts = supply[id] or {},
		staticDemandPorts = demand[id] or {}, recipeId = r and r.id or nil, originBrandPort = b and b.port or nil,
		exactGoodsRegistryId = icon and string.format("%.0f", icon) or nil })
end
for _, r in ipairs(P.Recipes) do
	local activeDisc = K.DisciplineById[r.disc] ~= nil
	assert(Ports.Goods[P.goodId(r)] and #r.inputs > 0, "missing actual recipe good " .. r.id)
	for _, id in ipairs(r.inputs) do assert(Ports.Goods[id], "unknown input good " .. id) end
	table.insert(recipes, { id = r.id, outputGood = P.goodId(r), inputsAnyOf = if omit[r.id] then nil else r.inputs,
		facilityLabel = if omit[r.id] then nil else r.building, actualWorldFacility = "workshop",
		minCityStage = r.minLevel, disciplineLabel = if omit[r.id] then nil else r.disc,
		disciplineLabelIsActive = if omit[r.id] then nil else activeDisc, requiresPersonalReport = false,
		inputDetailsWithheld = if omit[r.id] then true else nil })
end
for _, b in ipairs(P.Brands) do
	local r = P.ById[b.recipe]
	assert(r and Ports.Goods[b.id] and Ports.Goods[b.source] and Ports.Ports[b.port], "bad brand " .. b.id)
	for _, id in ipairs(b.destinations) do assert(Ports.Ports[id], "unknown market " .. id) end
	table.insert(brands, { id = b.id, name = b.name, port = b.port, recipeId = b.recipe,
		sourceGood = if omit[b.recipe] then nil else b.source, consumesProcessed = P.goodId(r),
		designatedDemandPorts = b.destinations, realExportRequiresDeliveredTransfer = true })
end
for _, key in ipairs(keys(Art)) do
	if string.sub(key, 1, 5) == "Town/" then
		townArt[#townArt + 1] = { key = key, assetId = string.format("%.0f", Art[key]) }
		if string.find(key, "_bld_", 1, true) then buildingArt += 1 end
		if string.find(key, "hospital", 1, true) or string.find(key, "infirmary", 1, true) then homeArt += 1 end
	end
end

-- Representative native proofs. Mutable simulation is offline and never shared with a Roblox world.
local build = loadModule("Build")({ PortBuildings = B, Harbor = H, KnowledgeTree = K, Cards = Cards, Ports = Ports },
	{ Pace = { effYear = function(state) return state.year end } })
local clerk = { portId = "london", harbor = { london = 500 }, reported = {}, stats = {}, day = 0, year = 1517, coins = 10000, fame = 0 }
checked("player_build_real_effective_year_gate", build.handlers.BuildStage(clerk, { chain = "learn" }) == false)
clerk.year = 1600
checked("player_build_charges_personal_coins", build.handlers.BuildStage(clerk, { chain = "learn" })
	and clerk.coins == 9300 and build.stageOf(clerk, "london", "learn") == 1)
checked("library_blocks_until_existing_report", build.handlers.BuildStage(clerk, { chain = "learn" }) == false)
clerk.reported.lang_dictionary = true
checked("reported_library_research_consumed", build.handlers.BuildStage(clerk, { chain = "learn" })
	and math.abs(build.researchBonus(clerk, "london") - 0.025) < 1e-9)

local w = Eco.newWorld({ seed = 123, year = 1517 })
local venice = w.towns.venice
local hospital = Eco.CIVIL_TECH_BY_ID.civic_hospitals
venice.stage, venice.treasury, venice.tech.medicine = 4, 10000, 1.53
checked("hospital_lacks_previous_city_rule", Eco.technologyStatus(venice, hospital) == "prerequisite")
venice.civTech.quarantine = true
checked("hospital_uses_hall_effect_not_separate_world_building", Eco.technologyStatus(venice, hospital) == "ready"
	and hospital.facility == "hall" and Eco.BUILD_BY_ID.hospital == nil and hospital.effects.health == 0.05)
venice.tech.craft, venice.stock.glass, venice.bld.workshop = 1.44, 100, 100
local batch = Eco.stepIndustries(venice)
checked("existing_processed_market_good_consumes_real_local_stock", (batch.p_fine_glass or 0) > 0
	and venice.stock.glass < 100 and Ports.Goods.p_fine_glass ~= nil)
local economy = loadModule("Econ")({ Economy = Eco, Ports = Ports, ProductionChains = P }, {})
checked("a_port_without_brand_stock_cannot_supply_brand", Eco.tradeSupply(w.towns.busan, "b_venice_fine_glass") == nil
	and economy.limits({ startYear = 1517 }, "busan", "b_venice_fine_glass").supply == 0)
checked("registered_hospital_keys_separate_from_economic_definition",
	Art["Town/london_bld_hospital"] ~= nil and Art["Town/veracruz_bld_hospital"] ~= nil and hospital.facility == "hall")
checked("all_core_rows_unambiguous", #goods == groups.base + groups.processed + groups.origin_brand
	and #recipes == groups.processed and #brands == groups.origin_brand)

local summary = {
	marketGoods = #goods, baseGoods = groups.base, processedGoods = groups.processed, originBrandGoods = groups.origin_brand,
	resourceKinds = #keys(labels), byResourceKind = kindCounts, ports = #keys(Ports.Ports), realRecipes = #recipes, brands = #brands,
	worldBuildingTypes = #worldBuildings, worldCityTechnologies = #techCatalog,
	playerBuildChains = #buildChains, playerBuildStages = stageCount, playerBuildStagesRequiringReport = reportCount,
	playerSpecialLandmarks = #personalLandmarks, citySceneLandmarkRows = #citySceneLandmarks,
	visitFacilityKinds = #visitFacilities, townRegistryKeys = #townArt, townRegistryKeysNamedBuilding = buildingArt,
	townRegistryHospitalInfirmaryKeys = homeArt, goodsWithoutExactArtKey = missingIcon,
}
local report = { summary = summary, checks = checks, scope = "offline_existing_source_not_live_market_or_geometry" }
if outputMode == "full" then
	report.worldBuildings = worldBuildings; report.worldCityTechnology = techCatalog
	report.playerBuildChains = buildChains; report.playerSpecialLandmarks = personalLandmarks
	report.citySceneLandmarks = citySceneLandmarks; report.visitFacilities = visitFacilities
	report.goods = goods; report.processedRecipes = recipes; report.originBrands = brands; report.townAssetRegistry = townArt
end
print(json(report))

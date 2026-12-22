--!nonstrict
-- Keeps the city's existing game-good IDs, not its stock, brands or automatic production.
local M = {}
local configs = {
	r_rice_flour={card="bot_rice_paddy",group="food"},
	r_cornmeal={card="am_maize_plant",group="food"},
	r_coconut_oil={card="bot_coconut",group="food"},
	r_orange_preserve={card="bot_orange",group="food"},
	r_apple_preserve={card="bot_apple",group="food"},
	farm_milk_cheese = { card = "good_cheese", group = "food", workOrder = true },
	r_cloth_wool = { card = "clothing_wool_cloak", group = "textile" },
	r_cloth_cotton = { card = "bot_cotton_plant", group = "textile" },
	r_dye = { card = "chem_dye", group = "textile" },
	r_leather = { card = "pac_fur_trade_pelt", group = "hide" },
	r_fur_goods = { card = "good_fur", group = "hide" },
	r_silver_coin = { card = "min_silver_ore", group = "metal" },
	r_marble_carving = { card = "min_marble", group = "stone" },
	r_jewelry = { card = "min_diamond_cut", group = "stone" },
	r_amber_craft = { card = "min_amber", group = "stone" },
	r_perfume = { card = "chem_distillation", group = "herbal" },
	r_sugar_rum = { card = "bot_sugarcane", group = "food" },
	r_sake = { card = "bot_rice_paddy", group = "food" },
	r_wine = { card = "good_wine", group = "food" },
	r_beer = { card = "good_beer", group = "food" },
	r_olive = { card = "bot_oil_palm", group = "herbal" },
	r_fish_cure = { card = "good_herring", group = "food" },
	r_spice_blend = { card = "site_spice_market", group = "herbal" },
	r_tea_cure = { card = "good_tea", group = "herbal" },
	r_timber_plank = { card = "bot_teak", group = "wood" },
	r_fine_wood = { card = "bot_ebony_tree", group = "wood" },
	r_fertilizer = { card = "pac_guano_lump", group = "farm" },
	r_resin = { card = "art_woodcut", group = "wood" },
	r_aged_cheese = { card = "good_cheese", group = "food" },
	r_fine_glass = { card = "chem_glass", group = "glass" },
	r_vintage_wine = { card = "good_wine", group = "food" },
	r_ginseng_medicine = { card = "bot_ginseng_root", group = "herbal" },
	r_aged_beer = { card = "good_beer", group = "food" },
}
M.holds = table.freeze({
	r_glass = "공방용 규사·유리 원료 품목 미연결",
	r_smelt_iron = "민수·군수 제품 분리 필요",
	r_smelt_copper = "민수·군수 제품 분리 필요",
	r_gunpowder = "민간 공방 범위 아님",
	r_ivory_carving = "제한 소재: 별도 범위",
	r_whale_oil = "제한 소재: 별도 범위",
})
local excluded = table.freeze({ sealskin = true, ambergris = true, nitrate = true })
local extraGoods = table.freeze({
	r_orange_preserve=table.freeze({"sugar"}),
	r_apple_preserve=table.freeze({"sugar"}),
	r_dye = table.freeze({ "cloth", "p_cloth_wool", "p_cloth_cotton" }),
	r_fish_cure = table.freeze({ "salt" }),
})
M.groups = table.freeze({
	textile = "직물·염색", hide = "가죽·의류", metal = "금속 세공", stone = "석재·보석",
	herbal = "향료·약재·작물 가공", wood = "목공·판재·잉크", glass = "유리 세공", food = "식품 가공", farm = "농자재",
})

function M.get(D, id)
	if type(id) ~= "string" then return nil end
	local setup, chain = configs[id], D.ProductionChains
	local row = setup and chain and (if setup.workOrder then chain.FarmOrdersById and chain.FarmOrdersById[id]
		else chain.ById and chain.ById[id])
	local card = setup and D.Cards and D.Cards.ById and D.Cards.ById[setup.card]
	if not row or not card or not chain.goodId then return nil end
	local goods = D.Ports.Goods
	local output = if setup.workOrder then row.output else chain.goodId(row)
	if not goods[output] then return nil end
	local inputs = {}
	for _, input in (if setup.workOrder then { row.input } else row.inputs) do
		if goods[input] and input ~= output and not excluded[input] then table.insert(inputs, input) end
	end
	if #inputs == 0 then return nil end
	local extra = extraGoods[id]
	if extra then
		local usable = {}
		for _, goodId in extra do
			if goods[goodId] and goodId ~= output and not table.find(inputs, goodId) then table.insert(usable, goodId) end
		end
		if #usable == 0 then return nil end
		extra = usable
	end
	return { id = id, name = goods[output].name, output = output, inputs = inputs, extra = extra,
		units = if setup.workOrder then row.inputQty elseif extra then 1 else 2,
		fee = if setup.workOrder then row.fee else math.max(4, row.minLevel * 2), cardId = setup.card,
		cardName = card.name, group = setup.group, groupName = M.groups[setup.group] }
end

function M.recipeIds(D)
	local ids = {}
	for _, row in (D.ProductionChains and D.ProductionChains.Recipes) or {} do
		if M.get(D, row.id) then table.insert(ids, row.id) end
	end
	-- This existing conversion is used without its farm delivery quest or payouts.
	if M.get(D, "farm_milk_cheese") then table.insert(ids, "farm_milk_cheese") end
	return ids
end

function M.inputSelection(state, recipe, asked, askedExtra)
	if type(asked) ~= "string" or not table.find(recipe.inputs, asked) or (state.cargo[asked] or 0) < recipe.units then return nil end
	if recipe.extra then
		if type(askedExtra) ~= "string" or not table.find(recipe.extra, askedExtra) or (state.cargo[askedExtra] or 0) < 1 then return nil end
	elseif askedExtra ~= nil then return nil end
	return { input = asked, amount = recipe.units, extra = askedExtra }
end

function M.defaultSelection(state, recipe)
	local input, extra
	for _, id in recipe.inputs do if (state.cargo[id] or 0) >= recipe.units then input = id; break end end
	if recipe.extra then
		for _, id in recipe.extra do if (state.cargo[id] or 0) >= 1 then extra = id; break end end
	end
	return M.inputSelection(state, recipe, input, extra)
end

return M

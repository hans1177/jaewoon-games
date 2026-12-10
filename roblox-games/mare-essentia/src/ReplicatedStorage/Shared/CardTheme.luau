--!strict
-- CardTheme.luau
-- 카드 전투와 보관함에서 공유하는 재질 색. 카드 지역색과 희귀도는 각 화면에서 표시한다.
local theme = {
	cardRatio = 7 / 10,
	artHeight = 0.74,
	regionFrames = {
		lo = "CardArt/ui_frame_card",
		eu = "CardArt/ui_frame_europe", ea = "CardArt/ui_frame_east_asia",
		me = "CardArt/ui_frame_middle_east", nw = "CardArt/ui_frame_new_world",
		af = "CardArt/ui_frame_africa", sa = "CardArt/ui_frame_southeast_asia",
	},
	collectionFrames = {
		eu = "CardArt/ui_frame_collection_europe",
		ea = "CardArt/ui_frame_collection_east_asia",
		me = "CardArt/ui_frame_collection_middle_east",
		af = "CardArt/ui_frame_collection_africa",
		nw = "CardArt/ui_frame_collection_new_world",
		sa = "CardArt/ui_frame_collection_southeast_asia",
		lo = "CardArt/ui_frame_legend",
	},
	leather = Color3.fromRGB(21, 29, 39),
	panel = Color3.fromRGB(30, 42, 54),
	inset = Color3.fromRGB(13, 22, 32),
	brass = Color3.fromRGB(169, 129, 75),
	parchment = Color3.fromRGB(224, 205, 163),
	ink = Color3.fromRGB(45, 33, 25),
	cream = Color3.fromRGB(250, 236, 200),
	gold = Color3.fromRGB(241, 207, 144),
	allied = Color3.fromRGB(27, 57, 64),
	rival = Color3.fromRGB(71, 42, 39),
	confirm = Color3.fromRGB(45, 76, 67),
	danger = Color3.fromRGB(112, 57, 48),
}

local factionByPrefix: {[string]: string} = {
 eu = "europe", ea = "east_asia", me = "middle_east", nw = "new_world",
 af = "africa", sa = "southeast_asia", lo = "lost",
}
local regionFrames: {[string]: string} = theme.regionFrames
local factionBacks: {[string]: string} = {}
for _, faction in factionByPrefix do
 factionBacks[faction] = "CardArt/ui_cardback_" .. faction
end

function theme.backId(ids: {[string]: number}, region: string?, deckFallback: boolean?): number?
 local faction = region and (factionByPrefix[region] or region)
 local key = faction and factionBacks[faction]
 return (key and ids[key]) or (deckFallback and ids["CardArt/ui_card_back_decks"]) or ids["CardArt/battle_card_back"]
end

function theme.frameId(ids: {[string]: number}, region: string?, rarity: string?, hero: boolean?, special: boolean?, artifact: boolean?): number?
 local key = if hero then "ui_frame_hero" elseif special then "ui_frame_special"
  elseif artifact then "ui_frame_artifact" elseif rarity == "Legendary" then "ui_frame_legend"
  elseif rarity == "Epic" then "ui_frame_epic" elseif rarity == "Rare" or rarity == "Uncommon" then "ui_frame_rare" else nil
 local regionalKey = region and regionFrames[region]
 return (key and ids["CardArt/" .. key]) or (regionalKey and ids[regionalKey])
  or ids["CardArt/ui_frame_common"] or ids["CardArt/ui_frame_card"]
end

return theme

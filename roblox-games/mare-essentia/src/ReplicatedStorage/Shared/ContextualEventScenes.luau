--!strict
-- Existing registered art/models for specific story scenes. Presentation only: no route, choice or reward fields.
export type ModelSpec = { string }
export type HistoryVisual = { models: { ModelSpec }, painting: string, portrait: string, caption: string }
export type QuestVisual = { model: ModelSpec, painting: string, caption: string }

local Scenes = {}
local FIRE: HistoryVisual = {
	models = {
		{ "Town", "london_bld_bakery" },
		{ "Town", "london_bld_house_row" },
		{ "Town", "london-wheelbarrow-source" },
	},
	painting = "CardArt/event_great_fire",
	portrait = "Portraits/scholar_wren",
	caption = "재건 계획 · 크리스토퍼 렌",
}

local WINDMILL: QuestVisual = {
	model = { "Town", "windmill" },
	painting = "CardArt/eu_57",
	caption = "소설 장면 · 라만차의 풍차",
}

function Scenes.history(eventId: string?): HistoryVisual?
	return if eventId == "great_fire" then FIRE else nil
end

function Scenes.quest(questId: string?, phase: string?): QuestVisual?
	-- The existing Valencia quest still observes the orchard. The windmill is the literary ending, not a new objective.
	return if questId == "q_card_continent_europe_quixote" and phase == "end" then WINDMILL else nil
end

return Scenes

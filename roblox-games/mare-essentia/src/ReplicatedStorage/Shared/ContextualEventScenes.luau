--!strict
-- Existing registered art/models for specific story scenes. Presentation only: no route, choice or reward fields.
export type ModelSpec = { string }
export type HistoryVisual = { models: { ModelSpec }, painting: string, portrait: string, caption: string }
export type QuestVisual = { model: ModelSpec?, painting: string, caption: string, vessel: ModelSpec?, bladeTurns: number? }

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

local QUIXOTE: { [string]: QuestVisual } = {
	start = {
		painting = "CardArt/eu_55",
		caption = "바르셀로나 · 돈키호테",
	},
	turning = {
		model = { "Town", "windmill" },
		painting = "CardArt/eu_57",
		vessel = { "Naval", "ship-pirate-small" },
		bladeTurns = 3,
		caption = "소설 장면 · 풍차의 신호",
	},
	["end"] = {
		model = { "Town", "windmill" },
		painting = "CardArt/eu_57",
		caption = "소설 장면 · 라만차의 풍차",
	},
}

local COURT_SOUND: { [string]: QuestVisual } = {
	start = { painting = "CardArt/event_royal_charter", caption = "코펜하겐 · 게임 속 왕궁 의뢰" },
	["end"] = { painting = "CardArt/event_royal_charter", caption = "코펜하겐 · 귀환 기록 보고" },
}

function Scenes.history(eventId: string?): HistoryVisual?
	return if eventId == "great_fire" then FIRE else nil
end

function Scenes.quest(questId: string?, phase: string?): QuestVisual?
	-- "turning" is an authored server scene after the real orchard step, never inferred from wind or tap input.
	if questId == "q_royal_sound_survey" and phase then return COURT_SOUND[phase] end
	return if questId == "q_card_continent_europe_quixote" and phase then QUIXOTE[phase] else nil
end

return Scenes

--!nonstrict
-- Read-only Card Battle inspection. The match and its card definitions are never mutated.
local Cards = require(script.Parent.BoardingCards)
local Inspect = {}

local quixoteCopy = {
	{ "적 전열에서 가장 강한 일반 카드의 점수를 2 깎는다.", "Reduce the strongest non-hero card in the enemy front row by 2 points." },
	{ "적 전열에 풍차가 있으면 풍차의 점수를 대신 깎는다.", "If a Windmill is in the enemy front row, reduce its points instead." },
	{ "아군 로시난테가 전장에 있으면 1 더 깎는다.", "If allied Rocinante is on the board, reduce the target by 1 more point." },
}

local function explicitTiming(text, deploy)
	-- Restrict extraction to known rule prefixes, not arbitrary colon-containing names.
	local lines = {
		{ "낼 때", deploy }, { "내는 즉시", deploy }, { "Deploy", deploy }, { "On play", deploy },
	}
	for _, line in lines do
		for _, colon in { ":", "：" } do
			local prefix = line[1] .. colon
			if string.sub(text, 1, #prefix) == prefix then
				return line[2], string.gsub(string.sub(text, #prefix + 1), "^%s+", "")
			end
		end
	end
	return nil, text
end

function Inspect.describe(card, view)
	local english = view.english
	local function t(ko, en) return if english then en else ko end
	local deploy = t("배치", "Deploy")
	local result = { timing = nil, sections = {} }
	local seen = {}
	local function add(text, heading, tone)
		if type(text) ~= "string" or text == "" or seen[text] then return end
		seen[text] = true
		table.insert(result.sections, { text = text, heading = heading, tone = tone })
	end
	if view.leader then
		local leader = view.leader
		result.timing = t("지도자", "Leader")
		add(t(leader.text, leader.textEn or leader.text), nil, "effect")
		add(t("자기 차례에 대결당 한 번 사용할 수 있다.", "Use once per match on your turn."), nil, "condition")
		add(view.leaderState, nil, "state")
		return result
	end

	local original = Cards.Units[card.id] or Cards.Specials[card.id] or card
	local ability = card.ability or (if card.sealedAbility then original.ability else nil)
	local translation = Cards.CardEnglish[card.id]
	local authored = if english and translation and translation.text then translation.text else card.text or original.text
	local starterRole = card.starterRole or original.starterRole
	local starter = starterRole and Cards.StarterText[starterRole]
	local starterBody = starter and starter[if english then 2 else 1]
	local primary = authored or (ability and view.abilityCopy and view.abilityCopy[ability])
	result.timing = view.timing
	if result.timing == t("내는 즉시", "On play") then result.timing = deploy end
	if not result.timing and (ability == "bond" or ability == "morale" or ability == "armor") then
		result.timing = t("지속", "Passive")
	end
	if card.id == "eu_55" then
		result.timing = deploy
		for i, entry in quixoteCopy do add(t(entry[1], entry[2]), nil, if i == 1 then "effect" else "condition") end
	else
		local primaryTiming, primaryText = explicitTiming(primary or "", deploy)
		local starterTiming, starterText = explicitTiming(starterBody or "", deploy)
		result.timing = primaryTiming or result.timing or starterTiming
		-- Keep both effects when the current unit has an extra starter role.
		-- If known timings are different, label the extra rule instead of conflating them.
		add(primaryText, nil, "effect")
		add(starterText, if starterTiming ~= result.timing then starterTiming else nil, if primaryText == "" then "effect" else "condition")
	end
	local cause = card.cause or original.cause
	local fuse = card.fuse or original.fuse
	local function name(id)
		local item = Cards.Units[id] or Cards.Specials[id]
		local localized = english and Cards.CardEnglish[id]
		return (localized and localized.name) or (item and item.name) or id
	end
	if type(cause) == "string" and not card.hero then
		add(t("아군 전장에 " .. name(cause) .. " 카드가 있고 연쇄가 차단되지 않았으면 이 카드에 +2.",
			"Gain 2 points while allied " .. name(cause) .. " is on the board and this chain is not refuted."), t("연쇄", "Chain"), "condition")
	end
	if type(fuse) == "table" and type(fuse[1]) == "string" and type(fuse[2]) == "string" then
		local components = name(fuse[1]) .. " + " .. name(fuse[2])
		add(t("아군 전장의 일반 재료 두 장(" .. components .. ")을 합치면 이 카드의 기본 점수가 그 두 장의 합 +3이 된다. 낸 카드 수에 세지 않는다.",
			"Fuse the two allied non-hero cards (" .. components .. "): their combined base points +3 becomes this card’s base. This play does not count toward cards played."), t("합체", "Fusion"), "condition")
	end
	if card.hero then
		add(t("날씨와 소각의 영향을 받지 않는다.", "Unaffected by weather or Scorch."), t("지속", "Passive"), "condition")
	end
	if #result.sections == 0 and not (ability or starter or cause or fuse or card.special) then
		add(t("별도 능력 없음.", "No special ability."), nil, "condition")
	end
	add(view.stateText, t("현재 상태", "Current state"), "state")
	return result
end

return Inspect

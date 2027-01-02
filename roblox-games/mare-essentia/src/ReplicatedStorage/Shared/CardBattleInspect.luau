--!nonstrict
-- Read-only Card Battle inspection. The match and its card definitions are never mutated.
local Cards = require(script.Parent.BoardingCards)
local Inspect = {}

local quixoteCopy = {
	{ "적 전열에서 가장 강한 일반 카드의 점수를 2 깎는다.", "Reduce the strongest non-hero card in the enemy front row by 2 points." },
	{ "적 전열에 풍차가 있으면 풍차의 점수를 대신 깎는다.", "If a Windmill is in the enemy front row, reduce its points instead." },
	{ "아군 로시난테가 전장에 있으면 1 더 깎는다.", "If allied Rocinante is on the board, reduce the target by 1 more point." },
}

-- Existing glyph semantics, not a guess from the label or from the old compound emoji map.
local visual = {}
for glyph, codes in {
	up = "charge morale rally mobilize lastOrder counter shaka bonusMelee savannaGiraffe tokugawa canal rome",
	down = "quixote vanguard pierce ramesses saladinCavalry stakes lapulapu hittiteChariot egyptChariot urChariot zela electricEel dartagnan savannaLion bombard comanche amazonJaguar relayStrike coverFire raid sirenSong monkeyStrike witchCurse dollCurse falseRetreat hattin",
	shield = "armor rearGuard truce mactanGuard mactanShoal gilgamesh enkidu musketeerGuard musketeerShield musketeerAid savannaElephant pigGuard witchGuard cyclops highGround kadeshTreaty reinforce",
	chain = "bond rocinante leftHorn rightHorn palapa gajahMada mountainAltar echo",
	draw = "spy draw draw2 survey chaski dispatch supply quipu piperPact",
	move = "relay apache savannaZebra feigned defect bachDangLure riverRoute lakota falseOrder piper rats mobilization rubicon",
	returnCard = "medic homecoming",
	recall = "decoy evacuate sancho mercy",
	clean = "clear wind eastWind clearBonusRanged sandCleanse sanzangRelief release",
	weather = "weather",
	fire = "scorch",
	lock = "seal witchBind refute strait",
	sword = "snipe assassinate armadaVolley armadaGalleon fireCommand redCliffFire humbaba ithacaBow",
	pin = "anaconda bachDangTide",
	pig = "pigHex",
	wait = "ambush unweave",
	steal = "anansi",
	heal = "restore orleans lifePlant urFeast legacy",
	horn = "horn hornMelee hornRanged rallyFlag urStandard",
	target = "windmill",
} do
	for code in string.gmatch(codes, "%S+") do visual[code] = glyph end
end

local phaseByCode = {
	windmill = { "상대 돈키호테 배치", "Enemy Don Quixote deploys", "deploy" },
	rocinante = { "아군 돈키호테 배치", "Allied Don Quixote deploys", "deploy" },
	sancho = { "내 턴 시작", "Turn start", "turn" },
	piper = { "내 턴 시작", "Turn start", "turn" },
	homecoming = { "내 턴 시작", "Turn start", "turn" },
	bombard = { "다음 내 턴 시작", "Next turn start", "turn" },
	marathon = { "다음 내 턴 시작", "Next turn start", "turn" },
	raid = { "내 턴 시작", "Turn start", "turn" },
	charge = { "세 번째 카드 행동을 마칠 때", "After the third card action", "turn" },
	bond = { "전장 유지", "While deployed", "hold" },
	morale = { "전장 유지", "While deployed", "hold" },
	armor = { "전장 유지", "While deployed", "hold" },
	lastOrder = { "내가 패스할 때", "When I pass", "pass" },
	musketeerGuard = { "동료 총사가 공격받을 때", "When an allied musketeer is attacked", "react" },
	musketeerShield = { "동료 총사가 공격받을 때", "When an allied musketeer is attacked", "react" },
	electricEel = { "상대가 전열 두 번째 일반 카드를 놓을 때", "Enemy deploys a second ordinary front-row card", "react" },
	fireCommand = { "아군 화공선이 발동할 때", "When allied Fire Ships activate", "react" },
	canal = { "아군이 전열에서 후열로 이동할 때", "When an ally moves from front to back", "move" },
	comanche = { "후열에서 전열로 이동할 때", "When moving from back to front", "move" },
	coverFire = { "교대로 후열에 도착할 때", "When rotating into the back row", "move" },
	ramesses = { "아군 이집트 전차대가 돌격할 때", "When allied Egyptian Chariots charge", "react" },
}
local directCopy = {
	eu_57 = { "내 전열에 있으면 상대 돈키호테의 돌격을 대신 받는다.", "While in my front row, intercept the opposing Don Quixote’s charge." },
	eu_58 = { "아군 돈키호테가 돌격할 때 대상의 점수를 1 더 깎는다.", "When allied Don Quixote charges, reduce the target by 1 more point." },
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
	local function add(text, heading, tone, glyph)
		if type(text) ~= "string" or text == "" or seen[text] then return end
		seen[text] = true
		table.insert(result.sections, { text = text, heading = heading, tone = tone, glyph = glyph })
	end
	if view.leader then
		local leader = view.leader
		result.timing, result.timingGlyph = t("직접 사용", "Activate"), "manual"
		add(t(leader.text, leader.textEn or leader.text), nil, "effect", visual[leader.fx or leader.id])
		add(t("자기 차례에 대결당 한 번 사용할 수 있다.", "Use once per match on your turn."), nil, "condition")
		add(view.leaderState, nil, "state")
		return result
	end

	local original = Cards.Units[card.id] or Cards.Specials[card.id] or card
	if card.knowledge or original.knowledge then
		add(view.fallbackDescription, nil, "effect")
		return result
	end
	local ability = card.ability or (if card.sealedAbility then original.ability else nil)
	local translation = Cards.CardEnglish[card.id]
	local authored = if english and translation and translation.text then translation.text else card.text or original.text
	local starterRole = card.starterRole or original.starterRole
	local starter = starterRole and Cards.StarterText[starterRole]
	local starterBody = starter and starter[if english then 2 else 1]
	local code = ability or card.special
	local specialCopy = directCopy[card.id]
	local primary = if specialCopy then t(specialCopy[1], specialCopy[2]) else authored or (ability and view.abilityCopy and view.abilityCopy[ability])
	local phase = phaseByCode[code] or phaseByCode[starterRole]
	result.timing = if phase then t(phase[1], phase[2]) else view.timing
	result.timingGlyph = phase and phase[3]
	if result.timing == t("내는 즉시", "On play") then result.timing = deploy end
	if not result.timingGlyph then
		if result.timing == t("다음 내 턴", "Next turn") or result.timing == t("매 내 턴", "Each turn") then result.timingGlyph = "turn"
		elseif result.timing == t("조건 발동", "Reaction") then result.timingGlyph = "react"
		elseif result.timing == t("이동할 때", "On move") then result.timingGlyph = "move"
		elseif result.timing == t("패스할 때", "On pass") then result.timingGlyph = "pass" end
	end
	if card.special and not phase then
		result.timing, result.timingGlyph = t("전술 사용", "Play tactic"), "tactic"
	end
	if card.id == "eu_55" then
		result.timing, result.timingGlyph = deploy, "deploy"
		local quixoteGlyphs = { "down", "target", "chain" }
		for i, entry in quixoteCopy do add(t(entry[1], entry[2]), nil, if i == 1 then "effect" else "condition", quixoteGlyphs[i]) end
	elseif code == "ishida" then
		result.timing, result.timingGlyph = deploy, "deploy"
		add(t("내 전열에서 상대 진영으로 돌아갈 카드 중 점수가 가장 낮은 카드의 점수를 2 깎는다.",
			"Weaken the lowest-scoring card in your front row that is due to return to the enemy by 2 points."), nil, "effect", "down")
		add(t("그런 카드가 없으면, 내 전열의 가장 약한 일반 아군을 엄호한다.",
			"If there is no such card, give the weakest ordinary ally in your front row cover."), nil, "condition", "shield")
	elseif code == "marathon" then
		add(t("전열에서 살아 있으면 다음 내 턴 시작에 후열로 이동한다.",
			"If still in the front row at the start of your next turn, move to the back row."), nil, "effect", "move")
		add(t("이동하면 후열에 있는 다른 일반 아군 최대 두 장에 각각 +1.",
			"On arrival, boost up to two other ordinary allies in the back row by 1 point each."), nil, "condition", "up")
	elseif code == "capacocha" then
		add(t("아군 제단이 있고 손패가 남았다면, 손패 맨 오른쪽 한 장을 소멸시키고 아래 중 하나가 무작위로 발동한다.",
			"With an allied Altar and a nonempty hand, consume the rightmost card and trigger one random outcome below."), nil, "condition")
		add(t("전장에서 가장 크게 약화된 일반 아군의 약화를 해제한다.", "Cleanse the most-weakened ordinary ally."), nil, "effect", "clean")
		add(t("카드 한 장을 뽑는다.", "Draw one card."), nil, "effect", "draw")
		add(t("가장 강한 상대 일반 카드의 점수를 3 깎는다.", "Weaken the strongest ordinary enemy by 3 points."), nil, "effect", "down")
	elseif code == "wind" then
		add(t("날씨 효과를 걷어 낸다.", "Clear weather effects."), nil, "effect", "clean")
		add(t("카드 한 장을 뽑는다.", "Draw one card."), nil, "effect", "draw")
	else
		local primaryTiming, primaryText = explicitTiming(primary or "", deploy)
		local starterTiming, starterText = explicitTiming(starterBody or "", deploy)
		result.timing = if card.special then result.timing else primaryTiming or result.timing or starterTiming
		if result.timing == deploy then result.timingGlyph = "deploy" end
		-- Keep both effects when the current unit has an extra starter role.
		-- If known timings are different, label the extra rule instead of conflating them.
		add(primaryText, nil, "effect", visual[code])
		add(starterText, if starterTiming ~= result.timing then starterTiming else nil, if primaryText == "" then "effect" else "condition", visual[starterRole])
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
			"Gain 2 points while allied " .. name(cause) .. " is on the board and this chain is not refuted."), t("연쇄", "Chain"), "condition", "chain")
	end
	if type(fuse) == "table" and type(fuse[1]) == "string" and type(fuse[2]) == "string" then
		local components = name(fuse[1]) .. " + " .. name(fuse[2])
		add(t("아군 전장의 일반 재료 두 장(" .. components .. ")을 합치면 이 카드의 기본 점수가 그 두 장의 합 +3이 된다. 낸 카드 수에 세지 않는다.",
			"Fuse the two allied non-hero cards (" .. components .. "): their combined base points +3 becomes this card’s base. This play does not count toward cards played."), t("합체", "Fusion"), "condition", "chain")
	end
	if card.hero then
		add(t("날씨와 소각의 영향을 받지 않는다.", "Unaffected by weather or Scorch."), t("지속", "Passive"), "condition", "shield")
	end
	local region = card.region or original.region
	local cultureSynergy = not card.hero and region and Cards.TACTICS[region]
	if cultureSynergy then
		add(t("같은 줄의 같은 문화권 일반 아군이 1장 이상이면 +1, 3장 이상이면 +2.",
			"Gain 1 point with another ordinary ally of the same culture in this row, or 2 with at least three."), t("문화권 연계", "Culture synergy"), "condition", "chain")
	end
	if not result.timing then
		if fuse then result.timing, result.timingGlyph = deploy, "deploy"
		elseif (cause and not card.hero) or cultureSynergy or card.hero then
			result.timing, result.timingGlyph = t("전장 유지", "While deployed"), "hold"
		end
	end
	if #result.sections == 0 and not (ability or starter or cause or fuse or card.special) then
		add(t("별도 능력 없음.", "No special ability."), nil, "condition")
	end
	local stateGlyph = { ["🛡️"]="shield", ["🔒"]="lock", ["⚓"]="pin", ["⬆️"]="up", ["⬇️"]="down", ["🔗"]="chain", ["⏳"]="wait", ["🚫"]="no", ["🐷"]="pig", ["↩️"]="returnCard", ["↔️"]="move" }
	for _, state in view.states or {} do
		add(state.name, t("현재 상태", "Current state"), "state", stateGlyph[state.symbol])
	end
	return result
end

return Inspect

--!nonstrict
-- 전투 카드 수집책: 시작 자동 덱 → 퀘스트·발견·탐험·보물상자에서 새 카드 → 동·은·금 강화 → 덱 구성.
-- 순수 데이터와 규칙만 다룬다 (서버가 저장하고, 클라이언트는 같은 규칙으로 덱을 다시 짠다).
local BC = (require(script.Parent.BoardingCards) :: any)
local KB = (require(script.Parent.KnowledgeBattle) :: any)
local Military = (require(script.Parent.MilitaryCards) :: any)

local CB = {}

CB.TIER_NAME = { "동", "은", "금" }
CB.MIN_DECK, CB.MAX_DECK = 25, 40
CB.MAX_HEROES, CB.MAX_SPECIALS = 4, 6
CB.MAX_COPIES = 3 -- 같은 카드는 덱에 세 장까지
CB.NEUTRAL_MAX = 10 -- 지역 혼합 한도는 종전과 동일. 기존 중립 편성도 그대로 유효.
CB.LOST_MAX = CB.NEUTRAL_MAX -- 기존 도구와 과거 회귀 데이터용 숫자 별칭
CB.PROVISION_BASE = 150 -- 보급 한도 (지도자가 조금 더해 준다)
-- 카드 id 앞 두 글자 → 대륙. 접두사가 없는 카드(기본 병종·지식 카드)는 어느 덱에서나 쓴다.
CB.CONTINENT_PREFIX = { eu = "europe", ea = "east_asia", me = "middle_east", nw = "new_world", af = "africa", sa = "southeast_asia", lo = "lost" }
function CB.continentOf(id: string): string?
	if BC.isNeutralCard(id) then return "neutral" end
	local pre = BC.cardRegionPrefix(id)
	return pre and CB.CONTINENT_PREFIX[pre] or nil
end
function CB.provisionLimit(factionId: string?, leaderId: string?): number
	local fac = BC.Factions[factionId or ""]
	local pick = if fac and fac.leaders and leaderId and table.find(fac.leaders, leaderId) then leaderId else (fac and fac.leader)
	local leader = pick and BC.Leaders[pick]
	return CB.PROVISION_BASE + (leader and leader.provision or 0)
end
function CB.deckCost(ids: { string }): number
	local sum = 0
	for _, id in ids do
		local d = BC.Units[id] or BC.Specials[id]
		if d then sum += BC.cost(d) end
	end
	return sum
end
-- 강화: 같은 카드의 남는 장수와 코인이 든다. 단계마다 부대 점수 +1.
CB.UPGRADE = { { copies = 2, coins = 120 }, { copies = 3, coins = 320 } } -- 동→은, 은→금

-- 카드는 모두 지식 카드(백과사전)다. 등급 풀: common = 흔함·보통, rare = 희귀·영웅급 아래, hero = 전설
local pools = KB.pools()
CB.BYFIELD = pools.byField
pools.byField = nil
CB.POOLS = pools
CB.STARTER = KB.starter()
-- 획득처마다 나오는 등급 가중치
CB.SOURCES = {
	discover = { common = 100, rare = 0, hero = 0 }, -- 자동 추가 발견 보상
	practice = { common = 100, rare = 0, hero = 0 },
	starter_quest = { common = 100, rare = 0, hero = 0 },
	explore = { common = 60, rare = 35, hero = 5 },
	quest = { common = 30, rare = 55, hero = 15 },
	chest = { common = 20, rare = 55, hero = 25 },
	boss = { common = 0, rare = 40, hero = 60 },
	naval = { common = 45, rare = 45, hero = 10 }, -- 해전 승리
	ground = { common = 50, rare = 42, hero = 8 }, -- 지상 전술 승리
}
CB.SOURCE_NAME = { discover = "발견", practice = "연습전", starter_quest = "입문 의뢰", explore = "탐험", quest = "퀘스트", chest = "보물상자", boss = "두목 격파", naval = "해전 승리", ground = "지상 전술" }

local function def(id: string): any
	return BC.Units[id] or BC.Specials[id]
end
CB.def = def

function CB.isHero(id: string): boolean
	local d = def(id)
	return d ~= nil and d.hero == true
end
function CB.isSpecial(id: string): boolean
	local d = BC.Specials[id]
	return d ~= nil
end

-- 지급 경로만 제한한다. 이미 얻은 카드나 조건을 충족해 받은 카드는 회수하지 않는다.
function CB.isBasicReward(id: string): boolean
	local d = def(id)
	return d ~= nil and d.hero ~= true and string.sub(id, 1, 5) ~= "boss_"
		and (d.rarity == nil or d.rarity == "Common" or d.rarity == "Uncommon")
end

-- 연습전, 실제 주점 대결, 유료(게임 코인) 상자의 선택은 기존 전리품 pick과 별개 장부다.
CB.TAVERN_CARD_PRICE = 180
CB.DUEL_ROUNDS_PER_CARD = 3
CB.DUEL_DAILY_LIMIT = 3
local ROUTINE = { practice = true, duel = true, tavern = true }

local function routineCard(id: string, factionId: string?): boolean
	local d = BC.Units[id]
	-- 실제 지역 덱 목록/현행 군사학의 '일반'만. 옛 병종, 도감 전용, 고급 이상은 들어오지 않는다.
	if not d or BC.isNeutralCard(id) or d.journey or not d.row or d.rarity ~= "Common" or not CB.isBasicReward(id) then return false end
	local fac = BC.Factions[factionId or ""]
	if not fac or not fac.roster or factionId == "lost" then return false end
	local mil = Military.ById[id]
	return if mil then mil.region == "any" or mil.region == factionId else table.find(fac.roster, id) ~= nil
end

-- A small curated common/uncommon-equivalent pool, not all legacy nil-rarity neutral cards.
-- Expanding the pool requires explicit IDs. No boss, legendary, knowledge, loan, or archive card can enter.
local TAVERN_NEUTRAL_BASIC = {
	eu_46 = true, eu_53 = true, eu_56 = true, eu_57 = true, eu_58 = true,
	lo_24 = true, lo_53 = true, me_38 = true,
}
local function tavernNeutral(id: string, factionId: string?): boolean
	local d = BC.Units[id]
	return TAVERN_NEUTRAL_BASIC[id] == true and d ~= nil and d.row ~= nil
		and factionId ~= nil and factionId ~= "lost" and BC.Factions[factionId] ~= nil
		and BC.isNeutralCard(id) and not d.knowledge and not d.archiveOnly and not d.loanOnly
		and CB.isBasicReward(id)
end

local function routineCap(id: string): number
	return if BC.Units[id].maxCopies == 1 then 1 else 9
end

function CB.routineEligible(book: any, id: string, source: string?): boolean
	return (routineCard(id, book.faction) or (source == "tavern" and tavernNeutral(id, book.faction)))
		and (book.owned[id] or 0) < routineCap(id)
end

function CB.routineState(book: any): any
	if not book.routine then
		book.routine = { sequence = 0, tavernOrder = 0, duelOrder = 0, duelCredits = 0, rounds = 0, issued = 0 }
	end
	return book.routine
end

function CB.routineDaily(book: any, day: number): (number, number)
	local r = CB.routineState(book)
	if r.day == day then return r.rounds, r.issued end
	-- 과거 대결 승수로 새 라운드 보상을 만들지 않는다. 오늘 이미 자동 지급한 횟수만 보존한다.
	return 0, if book.duelDay == day then math.min(CB.DUEL_DAILY_LIMIT, book.duelWins or 0) else 0
end

function CB.routineOffer(book: any, source: string, rng: () -> number): any?
	if not ROUTINE[source] then return nil end
	local r = CB.routineState(book)
	if r[source] then return r[source] end
	local fresh, owned, reserved = {}, {}, {}
	-- 동시에 열려 있는 다른 보상의 후보가 한도를 써서 결제한 상자를 막지 않게 한다.
	for path in ROUTINE do
		local existing = r[path]
		if existing then
			for _, id in existing.ids do reserved[id] = (reserved[id] or 0) + 1 end
		end
	end
	for id in BC.Units do
		if CB.routineEligible(book, id) and (book.owned[id] or 0) + (reserved[id] or 0) < routineCap(id) then
			table.insert(if (book.owned[id] or 0) == 0 then fresh else owned, id)
		end
	end
	table.sort(fresh)
	table.sort(owned)
	local ids = {}
	if source == "tavern" then
		local neutralFresh, neutralOwned = {}, {}
		for id in TAVERN_NEUTRAL_BASIC do
			if tavernNeutral(id, book.faction) and (book.owned[id] or 0) + (reserved[id] or 0) < routineCap(id) then
				table.insert(if (book.owned[id] or 0) == 0 then neutralFresh else neutralOwned, id)
			end
		end
		local pool = if #neutralFresh > 0 then neutralFresh else neutralOwned
		table.sort(pool)
		if #pool > 0 then table.insert(ids, pool[math.clamp(math.floor(rng() * #pool) + 1, 1, #pool)]) end
	end
	while #ids < 3 do
		local pool = if #fresh > 0 then fresh else owned
		if #pool == 0 then break end
		local at = math.clamp(math.floor(rng() * #pool) + 1, 1, #pool)
		table.insert(ids, table.remove(pool, at))
	end
	if #ids == 0 then return nil end
	r.sequence += 1
	r[source] = { token = r.sequence, ids = ids, faction = book.faction }
	return r[source]
end

local BASIC_SOURCE = { discover = true, practice = true, starter_quest = true }

local function starterCards(factionId: string?, receive: (string, boolean) -> ())
	for _, id in CB.STARTER do receive(id, false) end
	for _, id in KB.regionStarter(factionId) do receive(id, false) end
	local fac = BC.Factions[factionId or ""]
	for _, id in fac and fac.roster or {} do receive(id, true) end
end

function CB.new(factionId: string?): any
	return { owned = {}, tier = {}, deck = nil, faction = factionId }
end

-- 연습전의 확정 덱은 대여 전용. 이 임시 책은 저장하거나 지급하지 않는다.
function CB.practiceDeckIds(factionId: string?): { string }
	local loan = { owned = {}, tier = {}, deck = nil, faction = factionId }
	starterCards(factionId, function(id, regional)
		loan.owned[id] = if regional then math.min(3, (loan.owned[id] or 0) + 1) else 1
	end)
	local ids = CB.deckIds(loan, factionId, false)
	return if #ids > 0 then ids else table.clone(CB.STARTER)
end

function CB.grant(book: any, id: string, n: number?)
	if not def(id) then return false end
	book.owned[id] = math.min(9, (book.owned[id] or 0) + (n or 1))
	return true
end

function CB.tierOf(book: any, id: string): number
	return math.clamp(book.tier[id] or 1, 1, 3)
end

-- 중립 전투 카드 획득은 확인된 이야기 경로만. 기존 지식 보상 등급 풀은 유지한다.
function CB.roll(source: string, rng: () -> number, book: any?, field: string?): string
	rng() -- 과거 일반 보상 경로의 RNG 순서를 유지하되 잠긴 진영 후보를 더 이상 읽지 않는다.
	local w = CB.SOURCES[source] or CB.SOURCES.discover
	local total = w.common + w.rare + w.hero
	local r = rng() * total
	local grade = if r < w.common then "common" elseif r < w.common + w.rare then "rare" else "hero"
	local pool = CB.POOLS[grade]
	local pick = pool[math.min(#pool, math.floor(rng() * #pool) + 1)]
	for _ = 1, 12 do
		if not (book and (book.owned[pick] or 0) > 0) then break end
		pick = pool[math.min(#pool, math.floor(rng() * #pool) + 1)]
	end
	return pick
end

-- 새 카드 받기. 반환: 카드 id, 안내 문구
-- 발견한 분야의 지식 카드가 절반쯤 나온다 (천문을 발견하면 천문 카드)
local function fieldPick(book: any, field: string?, rng: () -> number, basicOnly: boolean?): string?
	local list = field and CB.BYFIELD[field]
	if not list then return nil end
	local pick = list[math.min(#list, math.floor(rng() * #list) + 1)]
	for _ = 1, 12 do
		if (book.owned[pick] or 0) == 0 and (not basicOnly or CB.isBasicReward(pick)) then return pick end
		pick = list[math.min(#list, math.floor(rng() * #list) + 1)]
	end
	return nil
end

-- 지역(해역) → 카드 대륙 접두어. 전투 보상이 싸운 바다의 지역 카드로 나오게 한다.
CB.REGION_CONT = { europe = "eu", w_africa = "af", new_world = "nw", indian = "sa", far_east = "ea" }
function CB.regionalPick(regionId: string?, book: any, rng: () -> number): string?
	local cont = regionId and CB.REGION_CONT[regionId]
	if not cont then return nil end
	local list = {}
	for id, d in BC.Units do
		if not BC.isNeutralCard(id) and BC.cardRegionPrefix(id) == cont and not d.hero and (book.owned[id] or 0) == 0 then table.insert(list, id) end
	end
	table.sort(list) -- 순서를 고정해 같은 난수에서 같은 결과가 나오게 한다
	if #list == 0 then return nil end
	return list[math.min(#list, math.floor(rng() * #list) + 1)]
end

function CB.drop(book: any, source: string, rng: () -> number, field: string?): (string, string)
	local flavored = if rng() < 0.5 then fieldPick(book, field, rng, BASIC_SOURCE[source]) else nil
	local id = flavored or CB.roll(source, rng, book)
	CB.grant(book, id, 1)
	book.lastGranted = id
	local d = def(id)
	return id, string.format("%s에서 %s 「%s」를 얻었다", CB.SOURCE_NAME[source] or "보상", if BC.isNeutralCard(id) then "중립 카드" else "지식 카드", d.name)
end

-- 승리 보상 후보 생성: 기존 3장 생성 규칙 및 저장 호환을 유지한다. 서버가 첫 후보를 즉시 지급한다.
CB.BOSS_CARD = { kraken = "boss_kraken", sea_serpent = "boss_serpent", siren = "boss_siren" }

function CB.offer(book: any, source: string, rng: () -> number, field: string?, extra: string?): { string }
	local ids = {}
	if extra and def(extra) and (not BASIC_SOURCE[source] or CB.isBasicReward(extra)) then table.insert(ids, extra) end
	local tries = 0
	while #ids < 3 and tries < 60 do
		tries += 1
		local flavored = if #ids <= 1 and rng() < 0.5 then fieldPick(book, field, rng, BASIC_SOURCE[source]) else nil
		local id = flavored or CB.roll(source, rng, book)
		if not table.find(ids, id) then table.insert(ids, id) end
	end
	book.pick = { ids = ids, source = source }
	return ids
end

function CB.choose(book: any, index: number): (boolean, string)
	local pick = book.pick
	if not pick then return false, "고를 카드가 없어요" end
	local id = pick.ids[index]
	if not id then return false, "잘못된 선택이에요" end
	book.pick = nil
	CB.grant(book, id, 1)
	book.lastGranted = id
	return true, string.format("지식 카드 「%s」를 얻었다", def(id).name)
end

function CB.upgradeInfo(book: any, id: string): any
	local tier = CB.tierOf(book, id)
	local step = CB.UPGRADE[tier]
	if not step or CB.isHero(id) or CB.isSpecial(id) or (def(id) and def(id).knowledge) then
		return nil -- 영웅·특수 카드는 강화하지 않는다
	end
	return { fromTier = tier, copies = step.copies, coins = step.coins, have = book.owned[id] or 0 }
end

-- 강화: 같은 카드를 (필요 장수 + 1)장 가져야 하고, 필요 장수만큼 소모한다 (한 장은 남는다)
function CB.upgrade(book: any, id: string, coins: number): (boolean, string, number)
	local info = CB.upgradeInfo(book, id)
	if not info then return false, "더 강화할 수 없는 카드예요", 0 end
	if (book.owned[id] or 0) < info.copies + 1 then
		return false, string.format("같은 카드가 %d장 더 필요해요", info.copies + 1 - (book.owned[id] or 0)), 0
	end
	if coins < info.coins then return false, "코인이 부족해요", 0 end
	book.owned[id] -= info.copies
	book.tier[id] = info.fromTier + 1
	return true, string.format("%s을(를) %s 단계로 강화했다", def(id).name, CB.TIER_NAME[info.fromTier + 1]), info.coins
end

-- 덱 검사: 보유 장수 이내, 장수 범위, 영웅·특수 한도
function CB.validateDeck(book: any, ids: { string }): (boolean, string)
	if #ids < CB.MIN_DECK then return false, string.format("덱은 최소 %d장이에요", CB.MIN_DECK) end
	if #ids > CB.MAX_DECK then return false, string.format("덱은 최대 %d장이에요", CB.MAX_DECK) end
	local own = CB.continentOf((BC.Factions[book.faction or ""] and BC.Factions[book.faction].roster[1]) or "")
	local used, heroes, specials, lost = {}, 0, 0, 0
	for _, id in ids do
		if type(id) ~= "string" or not def(id) then return false, "알 수 없는 카드가 있어요" end
		used[id] = (used[id] or 0) + 1
		if used[id] > (book.owned[id] or 0) then return false, def(id).name .. "이(가) 모자라요" end
		local copies = def(id).maxCopies or CB.MAX_COPIES
		if used[id] > copies then return false, string.format("%s은(는) %d장까지예요", def(id).name, copies) end
		local cont = CB.continentOf(id)
		if cont == "neutral" then
			lost += 1
		elseif cont and own and cont ~= own then
			return false, "다른 대륙의 카드는 쓸 수 없어요"
		end
		if CB.isHero(id) then heroes += 1 end
		if CB.isSpecial(id) then specials += 1 end
	end
	if heroes > CB.MAX_HEROES then return false, string.format("영웅은 %d장까지예요", CB.MAX_HEROES) end
	if specials > CB.MAX_SPECIALS then return false, string.format("특수 카드는 %d장까지예요", CB.MAX_SPECIALS) end
	if lost > CB.NEUTRAL_MAX then return false, string.format("중립 카드는 %d장까지예요", CB.NEUTRAL_MAX) end
	local limit = CB.provisionLimit(book.faction, book.leader)
	local cost = CB.deckCost(ids)
	if cost > limit then return false, string.format("보급이 모자라요 (%d / %d)", cost, limit) end
	return true, "ok"
end

function CB.setDeck(book: any, ids: { string }): (boolean, string)
	local ok, msg = CB.validateDeck(book, ids)
	if ok then book.deck = table.clone(ids) end
	return ok, msg
end

-- 실제로 쓸 덱: 저장한 덱이 아직 유효하면 그것, 아니면 문화권 기본 덱(자동)
function CB.deckIds(book: any, factionId: string?, preferStory: boolean?): { string }
	if book and book.deck then
		local ok = CB.validateDeck(book, book.deck)
		if ok then return book.deck end
	end
	return CB.autoDeck(book, preferStory)
end

-- 자동 덱: 가진 카드로 균형 잡힌 덱을 짠다 (모자라면 시작 카드)
-- 문화권별 기본 25장. 앞에서부터 전열 10, 후열 11, 전술 4.
local STARTER_DECKS = {
	europe = {
		"eu_04", "eu_07", "eu_09", "eu_12", "eu_14", "eu_15", "eu_25", "eu_31", "eu_36", "eu_40",
		"eu_01", "eu_03", "eu_06", "eu_08", "eu_13", "eu_28", "eu_33", "eu_34", "eu_44", "eu_45", "eu_47",
		"eu_41", "eu_42", "eu_59", "eu_60",
	},
	east_asia = {
		"ea_08", "ea_09", "ea_12", "ea_14", "ea_19", "ea_25", "ea_37", "ea_38", "ea_43", "ea_45",
		"ea_01", "ea_02", "ea_05", "ea_11", "ea_16", "ea_20", "ea_32", "ea_34", "ea_40", "ea_41", "ea_44",
		"ea_27", "ea_31", "ea_35", "ea_42",
	},
	new_world = {
		"nw_01", "nw_04", "nw_08", "nw_12", "nw_14", "nw_18", "nw_22", "nw_25", "nw_32", "nw_37",
		"nw_05", "nw_11", "nw_13", "nw_16", "nw_33", "nw_35", "nw_38", "nw_39", "nw_40", "nw_41", "nw_23",
		"nw_17", "nw_27", "nw_31", "nw_36",
	},
	middle_east = {
		"me_09", "me_12", "me_14", "me_18", "me_19", "me_21", "me_29", "me_42", "me_43", "me_44",
		"me_01", "me_04", "me_05", "me_08", "me_11", "me_13", "me_16", "me_20", "me_32", "me_34", "me_36",
		"me_27", "me_35", "me_41", "me_45",
	},
	southeast_asia = {
		"sa_04", "sa_05", "sa_08", "sa_10", "sa_11", "sa_14", "sa_18", "sa_23", "sa_37", "sa_38",
		"sa_01", "sa_02", "sa_06", "sa_12", "sa_13", "sa_21", "sa_31", "sa_32", "sa_34", "sa_35", "sa_40",
		"sa_15", "sa_36", "sa_39", "sa_41",
	},
	africa = {
		"af_01", "af_04", "af_05", "af_07", "af_18", "af_19", "af_22", "af_35", "af_38", "af_39",
		"af_02", "af_08", "af_11", "af_13", "af_15", "af_16", "af_20", "af_23", "af_26", "af_33", "af_36",
		"af_17", "af_27", "af_31", "af_41",
	},
}
-- 이야기 카드가 먼저, 나머지 슬롯은 기존 진영 카드로 채운다.
local STORY_CORE = {
	europe = { "eu_15", "eu_59", "eu_60", "eu_40", "eu_31", "eu_36" },
	east_asia = { "ea_37", "ea_41", "ea_42", "ea_43", "ea_44", "ea_45" },
	middle_east = { "me_41", "me_42", "me_43", "me_44", "me_45" },
	new_world = { "nw_32", "nw_13", "nw_33" },
	africa = { "af_32", "af_33", "af_34" },
	southeast_asia = { "sa_37", "sa_38", "sa_39", "sa_34", "sa_35", "sa_36" },
}

function CB.storyDeck(book: any): { string }?
	local core = STORY_CORE[book.faction]
	local starter = STARTER_DECKS[book.faction]
	if not core or not starter then return nil end
	local ids, used = {}, {}
	local limit = CB.provisionLimit(book.faction, book.leader)
	local spent, specials, heroes = 0, 0, 0
	local function add(id: string): boolean
		local d = def(id)
		local n = used[id] or 0
		if not d or n >= math.min(book.owned[id] or 0, d.maxCopies or CB.MAX_COPIES) then return false end
		if CB.isSpecial(id) and specials >= CB.MAX_SPECIALS then return false end
		if CB.isHero(id) and heroes >= CB.MAX_HEROES then return false end
		local cost = BC.cost(d)
		if spent + cost + (CB.MIN_DECK - #ids - 1) * 4 > limit then return false end
		table.insert(ids, id)
		used[id] = n + 1
		spent += cost
		if CB.isSpecial(id) then specials += 1 end
		if CB.isHero(id) then heroes += 1 end
		return true
	end
	for _, id in core do
		if not add(id) then return nil end
	end
	for _, id in core do add(id) end
	for _, id in starter do
		if #ids == CB.MIN_DECK then break end
		if not used[id] then add(id) end
	end
	if #ids == CB.MIN_DECK and CB.validateDeck(book, ids) then return ids end
	return nil
end

function CB.autoDeck(book: any, preferStory: boolean?): { string }
	local story = if preferStory ~= false then CB.storyDeck(book) else nil
	if story then return story end
	local starter = STARTER_DECKS[book.faction]
	if starter and CB.validateDeck(book, starter) then return table.clone(starter) end
	local ids = CB.recommend(book, "balance")
	if ids and CB.validateDeck(book, ids) then return ids end
	return {}
end

-- 편집 중인 덱의 전장 배치, 중립 편입과 대표 조합을 같은 규칙으로 읽는다.
function CB.deckOverview(ids: { string }, factionId: string?)
	local summary = { melee = 0, ranged = 0, special = 0, neutral = 0, heroes = 0, combo = 0, comboTotal = 0 }
	local included = {}
	for _, id in ids do
		local card = def(id)
		if not card then continue end
		included[id] = true
		if card.special then
			summary.special += 1
		else
			local lane = BC.lane(card)
			summary[lane] += 1
		end
		if card.hero then summary.heroes += 1 end
		if BC.isNeutralCard(id) then summary.neutral += 1 end
	end
	for _, id in (BC.PracticeOpening[factionId or ""] or {}) do
		summary.comboTotal += 1
		if included[id] then summary.combo += 1 end
	end
	return summary
end

-- 저장 데이터 정리 (불러올 때): 모르는 카드·이상한 값은 버린다
function CB.sanitize(saved: any, factionId: string?): any
	local book = CB.new(factionId)
	if type(saved) ~= "table" then return book end
	if type(saved.owned) == "table" then
		book.owned = {}
		for id, n in saved.owned do
			local d = type(id) == "string" and def(id)
			local cont = type(id) == "string" and CB.continentOf(id) or nil
			-- 소장 기록은 진영을 넘어도 보존한다. 현재 덱 편입 조건은 validateDeck에서 따로 적용한다.
			local continentOk = cont ~= nil
			if d and (d.knowledge or string.sub(id, 1, 5) == "boss_" or continentOk) and type(n) == "number" and n >= 0 then
				book.owned[id] = math.min(9, math.floor(n))
			end
		end
	end
	if type(saved.tier) == "table" then
		for id, t in saved.tier do
			if type(id) == "string" and def(id) and type(t) == "number" then
				book.tier[id] = math.clamp(math.floor(t), 1, 3)
			end
		end
	end
	if type(saved.pick) == "table" and type(saved.pick.ids) == "table" then
		local ids = {}
		for _, id in saved.pick.ids do
			if type(id) == "string" and def(id) then table.insert(ids, id) end
		end
		if #ids >= 1 and #ids <= 3 then book.pick = { ids = ids, source = "boss" } end
	end
	local fac2 = BC.Factions[factionId or ""]
	if type(saved.leader) == "string" and fac2 and fac2.leaders and table.find(fac2.leaders, saved.leader) then
		book.leader = saved.leader
	end
	if type(saved.puzzleDay) == "number" then book.puzzleDay = math.floor(saved.puzzleDay) end
	if saved.practiceDone == true then book.practiceDone = true end
	if type(saved.duelDay) == "number" then book.duelDay = math.floor(saved.duelDay) end
	if type(saved.duelWins) == "number" then book.duelWins = math.clamp(math.floor(saved.duelWins), 0, 999) end
	if type(saved.routine) == "table" then
		local old, r = saved.routine, CB.routineState(book)
		local function integer(v, max)
			return if type(v) == "number" and v == v and v >= 0 and v < math.huge then math.min(max, math.floor(v)) else 0
		end
		r.sequence = integer(old.sequence, 1000000000)
		r.tavernOrder = integer(old.tavernOrder, 1000000000)
		r.duelOrder = integer(old.duelOrder, 1000000000)
		r.duelCredits = integer(old.duelCredits, 1000000)
		r.practiceCredit = old.practiceCredit == true and book.practiceDone == true
		r.day = integer(old.day, 1000000000)
		r.rounds = integer(old.rounds, CB.DUEL_ROUNDS_PER_CARD - 1)
		r.issued = integer(old.issued, CB.DUEL_DAILY_LIMIT)
		for source in ROUTINE do
			local offer = old[source]
			if type(offer) == "table" and type(offer.ids) == "table" and offer.faction == factionId then
				local token, ids, seen = integer(offer.token, 1000000000), {}, {}
				local neutralUsed = false
				for _, id in offer.ids do
					if #ids >= 3 then break end
					if type(id) ~= "string" or seen[id] then continue end
					local neutral = source == "tavern" and not neutralUsed and tavernNeutral(id, factionId)
					if routineCard(id, factionId) or neutral then
						neutralUsed = neutralUsed or neutral
						seen[id] = true
						table.insert(ids, id)
					end
				end
				if token > 0 and #ids > 0 and (source ~= "tavern" or integer(offer.order, 1000000000) == r.tavernOrder) then
					r.sequence = math.max(r.sequence, token)
					r[source] = { token = token, ids = ids, faction = factionId, order = if source == "tavern" then r.tavernOrder else nil }
				end
			end
		end
		if r.practice then r.practiceCredit, book.practiceDone = true, true end
		if r.duel then r.duelCredits = math.max(1, r.duelCredits) end
	end
	if type(saved.deck) == "table" then
		local ids = {}
		for _, id in saved.deck do
			if type(id) == "string" and id ~= "ea_39" then table.insert(ids, id) end
		end
		if CB.validateDeck(book, ids) then book.deck = ids end
	end
	return book
end

-- ── 추천 덱 ──────────────────────────────────────────────────────────────────────
CB.RECOMMEND = {
	rush = { name = "돌격덱", text = "근접 위주. 군기와 무기 상성으로 몰아쳐요" },
	gun = { name = "포격덱", text = "사격·포 위주. 저격수와 장포로 센 카드를 노려요" },
	balance = { name = "운영덱", text = "첩자·치료·회군·순풍으로 오래 버티며 카드를 아껴요" },
}
local ABILITY_SCORE = { bond = 2, morale = 1, spy = 3, medic = 3, armor = 1, snipe = 4 }
local SPECIAL_SCORE = { horn = 6, scorch = 3, decoy = 2, wind = 3, clear = 1, weather = -2 }

local function recommendScore(id, tier, style)
	local d = def(id)
	local score = (d.power or 0) + (tier - 1)
	if d.hero then score += 6 end
	if d.special then score += SPECIAL_SCORE[d.special] or 0 end
	score += ABILITY_SCORE[d.ability or ""] or 0
	if style == "rush" then
		if d.row == "melee" then score += 3 end
		if id == "horn" then score += 2 end
	elseif style == "gun" then
		if d.row == "ranged" or d.row == "cannon" then score += 3 end
		if d.ability == "snipe" or id == "culverin" then score += 3 end
	else
		if d.ability == "spy" or d.ability == "medic" then score += 3 end
		if id == "decoy" or id == "wind" then score += 3 end
	end
	return score
end

-- 보유 카드에서 취향에 맞는 덱을 짠다 (영웅 3·특수 4까지). 카드가 15장도 안 되면 nil.
function CB.recommend(book: any, style: string): { string }?
	local pool = {}
	for id, n in book.owned do
		for k = 1, n do
			table.insert(pool, { id = id, score = recommendScore(id, CB.tierOf(book, id), style) - (k - 1) * 0.3 })
		end
	end
	table.sort(pool, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.id < b.id
	end)
	local ids, heroes, specials, spent = {}, 0, 0, 0
	local limit = CB.provisionLimit(book.faction, book.leader)
	local own = CB.continentOf((BC.Factions[book.faction or ""] and BC.Factions[book.faction].roster[1]) or "")
	local copies, lost = {}, 0
	for _, c in pool do
		if #ids >= CB.MIN_DECK then break end
		local cont = CB.continentOf(c.id)
		local d = def(c.id)
		local cost = BC.cost(d)
		local left = CB.MIN_DECK - #ids - 1
		local okCont = cont == nil or cont == own or (cont == "neutral" and lost < 3) -- 자동 덱은 소장 중립 카드를 세 장까지만 섞는다
		if okCont and (copies[c.id] or 0) < (def(c.id).maxCopies or CB.MAX_COPIES) and spent + cost + left * 4 <= limit then
			if CB.isHero(c.id) then
				if heroes < 2 then heroes += 1 table.insert(ids, c.id) spent += cost copies[c.id] = (copies[c.id] or 0) + 1 end
			elseif CB.isSpecial(c.id) then
				if specials < 4 then specials += 1 table.insert(ids, c.id) spent += cost copies[c.id] = (copies[c.id] or 0) + 1 end
			else
				table.insert(ids, c.id)
				spent += cost
				copies[c.id] = (copies[c.id] or 0) + 1
				if cont == "neutral" then lost += 1 end
			end
		end
	end
	if #ids < CB.MIN_DECK then return nil end
	return ids
end

-- 덱 저장 칸 3개
CB.SLOTS = 3
function CB.saveSlot(book: any, slot: number, name: string?, ids: { string }): (boolean, string)
	if slot < 1 or slot > CB.SLOTS then return false, "저장 칸이 없어요" end
	local ok, msg = CB.validateDeck(book, ids)
	if not ok then return false, msg end
	book.slots = book.slots or {}
	local label = if type(name) == "string" and utf8.len(name) and utf8.len(name) <= 8 and not string.match(name, "%c") and name ~= "" then name else string.format("덱 %d", slot)
	book.slots[slot] = { name = label, ids = table.clone(ids) }
	return true, string.format("「%s」 칸에 덱을 저장했다", label)
end
function CB.useSlot(book: any, slot: number): (boolean, string)
	local sl = book.slots and book.slots[slot]
	if not sl then return false, "비어 있는 칸이에요" end
	local ok, msg = CB.validateDeck(book, sl.ids)
	if not ok then return false, "그 덱은 지금 쓸 수 없어요: " .. msg end
	book.deck = table.clone(sl.ids)
	return true, string.format("「%s」 덱으로 바꿨다", sl.name)
end

-- ───── 학문 숙련 보너스: 지식 카드를 모을수록 같은 계열 병종 카드가 강해진다 ─────
-- 근접 = 인문·사회(철학·언어·신화·예술·유물·유적·교역품), 사격 = 자연과학, 포 = 응용·공학(의학·건축·조선·항해술)
CB.KNOWLEDGE_ROW_OLD = {
	Philosophy = "melee", Language = "melee", Myth = "melee", Mystery = "melee", Lost = "melee", Art = "melee", Relic = "melee", Site = "melee", Goods = "melee",
	Astronomy = "ranged", Physics = "ranged", Chemistry = "ranged", Geography = "ranged", Weather = "ranged", Botany = "ranged", Zoology = "ranged", Mineral = "ranged",
	Medicine = "cannon", Architecture = "cannon", Shipbuilding = "cannon", Navigation = "cannon",
}
CB.KNOWLEDGE_ROW = KB.FIELD_ROW
CB.KNOWLEDGE_ROW_NAME = { melee = "인문·사회", ranged = "자연과학", cannon = "응용·공학" }
CB.KNOWLEDGE_STEPS = { 15, 40, 80 } -- 발견한 카드가 이만큼이면 줄 보너스 +1 / +2 / +3

-- discovered: { [cardId] = true }, cardsById: KnowledgeCards.ById
function CB.knowledgeCount(discovered, cardsById)
	local n = { melee = 0, ranged = 0, cannon = 0 }
	for id in discovered or {} do
		local card = cardsById[id]
		local row = card and CB.KNOWLEDGE_ROW[card.field]
		if row then
			n[row] += 1
		end
	end
	return n
end

function CB.knowledgeBonus(discovered, cardsById)
	local n = CB.knowledgeCount(discovered, cardsById)
	local bonus = {}
	for row, count in n do
		local b = 0
		for _, step in CB.KNOWLEDGE_STEPS do
			if count >= step then b += 1 end
		end
		bonus[row] = b
	end
	return bonus, n
end


-- 지도자 고르기: 그 대륙의 지도자만 고를 수 있다
function CB.setLeader(book: any, factionId: string?, leaderId: string): (boolean, string)
	local fac = BC.Factions[factionId or ""]
	if not (fac and fac.leaders and table.find(fac.leaders, leaderId)) then
		return false, "이 대륙의 지도자가 아니에요"
	end
	book.leader = leaderId
	return true, BC.Leaders[leaderId].name .. " 지도자로 정했어요"
end

return CB

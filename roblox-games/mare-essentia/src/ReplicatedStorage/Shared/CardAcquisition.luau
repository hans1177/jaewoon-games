--!nonstrict
-- Card acquisition reference. Quest definitions are built from authored routes; native battle cards only.
-- Neither the catalogue nor the window grants anything.
local A = {}
A.Challenges = {
	{ region = "europe", port = "london", leader = "elizabeth", reward = "eu_10", name = "북해의 편대 장부",
		relay = "copenhagen", good = "wool", site = "copenhagen_shore", hunt = "pirate", enemy = "북해 해적선", qty = 3 },
	{ region = "east_asia", port = "nagasaki", leader = "nobunaga", reward = "ea_10", name = "나가사키의 노와 돛",
		relay = "osaka", good = "copper", site = "osaka_castle", hunt = "warship", enemy = "오사카 앞바다 전열함", qty = 3 },
	{ region = "new_world", port = "callao", leader = "pachacuti", reward = "nw_24", name = "안데스의 돌길",
		relay = "guayaquil", good = "cotton", site = "pac_survey_12", hunt = "supply", enemy = "과야킬 앞바다 무장 보급선", qty = 4 },
	{ region = "middle_east", port = "aden", leader = "suleiman", reward = "me_10", name = "아덴의 바람과 돛",
		relay = "mocha", good = "incense", site = "mocha_coffee", hunt = "smuggler", enemy = "홍해 무장 밀수선", qty = 3 },
	{ region = "southeast_asia", port = "malacca", leader = "tranhungdao", reward = "sa_09", name = "말라카의 호송 대결",
		relay = "singapore", good = "cloves", site = "singapore_strait", hunt = "escort", enemy = "싱가포르 해협의 상선 호위", qty = 3 },
	{ region = "africa", port = "alexandria", leader = "hannibal", reward = "af_24", name = "나일 하구의 석판",
		relay = "tunis", good = "dates", site = "tunis_ruins2", hunt = "fort", enemy = "튀니스 해안 요새 포대", qty = 4 },
	{ key = "europe_quixote", story = "Don Quixote", region = "europe", port = "barcelona", leader = "charlemagne", reward = "eu_55", name = "돈키호테",
		relay = "valencia", good = "wool", site = "valencia_orchard", hunt = "pirate", enemy = "발렌시아 항로 해적선", qty = 2 },
	{ key = "europe_musketeers", story = "The Three Musketeers", region = "europe", port = "london", leader = "napoleon", reward = "eu_48", name = "달타냥과 삼총사",
		relay = "la_rochelle", good = "wool", site = "la_rochelle_towers", hunt = "escort", enemy = "라로셸 쌍탑 부두 상선 호위", qty = 2 },
	{ key = "europe_hamelin", story = "Hamelin", region = "europe", port = "copenhagen", leader = "charlemagne", reward = "eu_52", name = "하멜른",
		relay = "hamburg", good = "fish", site = "hamburg_speicher", hunt = "supply", enemy = "함부르크 창고 앞 무장 보급선", qty = 2 },
	{ key = "europe_caesar", story = "Caesar", region = "europe", port = "ajaccio", leader = "caesar", reward = "eu_59", name = "카이사르",
		relay = "naples", good = "timber", site = "pompeii_ruins", hunt = "fort", enemy = "나폴리 해안 요새 포대", qty = 3 },
	{ key = "east_asia_sekigahara", story = "Sekigahara", region = "east_asia", port = "edo", leader = "nobunaga", reward = "ea_45", name = "세키가하라",
		relay = "osaka", good = "silk", site = "osaka_castle", hunt = "fort", enemy = "오사카 연안 요새 포대", qty = 3 },
	{ key = "new_world_amazon", story = "Amazon Wildlife", region = "new_world", port = "praia", leader = "pachacuti", reward = "nw_37", name = "아마존 동물",
		relay = "belem", good = "salt", site = "belem_amazon", hunt = "escort", enemy = "아마존 하구 상선 호위", qty = 2 },
	{ key = "africa_anansi", story = "Tales of Anansi", region = "africa", port = "valletta", leader = "hannibal", reward = "af_37", name = "아난시 설화",
		relay = "elmina", good = "cloth", site = "elmina_goldfields", hunt = "supply", enemy = "황금 해안 무장 보급선", qty = 2 },
	{ key = "middle_east_gilgamesh", story = "Gilgamesh", region = "middle_east", port = "goa", leader = "suleiman", reward = "me_40", name = "길가메시",
		relay = "basra", good = "rice", site = "basra_marsh", hunt = "smuggler", enemy = "샤트알아랍의 무장 밀수선", qty = 3 },
	{ key = "southeast_asia_mactan", story = "Mactan", region = "southeast_asia", port = "macau", leader = "tranhungdao", reward = "sa_37", name = "막탄 전투",
		relay = "manila", good = "silk", site = "manila_galleon", hunt = "warship", enemy = "마닐라 해역 적 전열함", qty = 3 },
	{ key = "lost_macbeth", story = "Macbeth", region = "lost", duelFaction = "europe", port = "antwerp", leader = "charlemagne", reward = "lo_48", name = "맥베스",
		relay = "edinburgh", good = "glass", site = "edinburgh_highlands", hunt = "pirate", enemy = "스코틀랜드 연안 해적선", qty = 2 },
}
A.ByRegion, A.ByQuest, A.ByStory = {}, {}, {}
function A.questId(key)
	return "q_card_continent_" .. key
end
for _, r in A.Challenges do
	r.id = A.questId(r.key or r.region)
	A.ByQuest[r.id] = r
	if r.story then A.ByStory[r.story] = r else A.ByRegion[r.region] = r end
end
A.Voyage, A.Cargo, A.Ground, A.Naval, A.Duel = 0, 1, 2, 3, 4
A.Completed = 5
A.Bands = {
	{ "all", "전체" }, { "basic", "일반" }, { "high", "고급" }, { "hero", "영웅" }, { "legend", "전설" }, { "leader", "지도자" },
}
A.BandNames = { high = "고급", hero = "영웅", legend = "전설", leader = "지도자" }
A.BandNames.basic = "일반"
A.RegionNames = { europe = "유럽", east_asia = "동아시아", new_world = "신대륙", middle_east = "중동", southeast_asia = "남·동남아", africa = "아프리카", lost = "미지의 땅", shared = "공통" }
A.Prefix = { europe = "eu", east_asia = "ea", new_world = "nw", middle_east = "me", southeast_asia = "sa", africa = "af", lost = "lo" }

function A.stories(bc, cb, region)
	local out, used = {}, {}
	for id, story in bc.StorySeries do
		-- Story origin is independent of deck eligibility: neutral literature still lives in its authored story.
		local prefix = string.match(id, "^(%a%a)_%d%d$")
		local authored = (prefix and cb.CONTINENT_PREFIX[prefix]) or (bc.Leaders[id] and bc.Leaders[id].faction)
		if authored == region and not used[story[2]] then
			used[story[2]] = true
			table.insert(out, { name = story[1], key = story[2], series = story, route = A.ByStory[story[2]] })
		end
	end
	table.sort(out, function(a, b) return a.key < b.key end)
	return out
end

function A.questStatus(view, id)
	for _, key in { "done", "active", "available" } do
		for _, quest in (view.quests or {})[key] or {} do
			if quest.id == id then return key, quest end
		end
	end
	return "locked", nil
end

function A.grade(d, boss)
	if boss or d.rarity == "Legendary" then return "legend" end
	if d.hero or d.rarity == "Epic" then return "hero" end
	-- CB.isBasicReward includes Common and Uncommon. Do not call starter cards 고급 here.
	if d.rarity == "Rare" then return "high" end
	if d.rarity == "Common" or d.rarity == "Uncommon" then return "basic" end
	return nil
end

local function regionFor(id, d, cb, fixed, boss)
	if fixed then return fixed.cardAcquisitionRegion end
	if boss then return "lost" end
	local region = cb.continentOf(id) or d.region
	return if A.RegionNames[region] then region else "shared"
end

function A.catalog(ctx, view)
	local bc, cb, quests, bosses = ctx.BC, ctx.CB, ctx.Quests, ctx.Bosses
	local owned = (view.cardbook or {}).owned or {}
	local faction = (view.cardbook or {}).faction
	local playerLeader = (view.cardbook or {}).leader
	local byReward, bossByCard, chance = {}, {}, {}
	for _, q in quests.Quests do
		if q.cardAcquisitionRegion and q.battleCardRewardId then byReward[q.battleCardRewardId] = q end
	end
	for bossId, cardId in cb.BOSS_CARD do
		local boss = bosses.ById[bossId]
		if boss and cb.def(cardId) then bossByCard[cardId] = boss end
	end
	for _, bracket in { "rare", "hero" } do
		for _, id in cb.POOLS[bracket] or {} do chance[id] = "확률 보상 후보 · 확정 의뢰 없음" end
	end
	for _, id in bc.Factions.lost.roster do
		chance[id] = "미지의 땅 확률 보상 · 확정 의뢰 없음"
	end
	local rows, indexes = {}, {}
	for _, group in { bc.Units, bc.Specials } do
		for id, d in group do
			if d.knowledge then continue end
			local fixed, boss = byReward[id], bossByCard[id]
			local grade = A.grade(d, boss) or (cb.isBasicReward(id) and "basic")
			if not grade or indexes[id] then continue end
			local count = tonumber(owned[id]) or 0
			local status, questView
			if fixed then status, questView = A.questStatus(view, fixed.id) end
			local origin, note = "unresolved", "획득처 준비 중"
			if d.archiveOnly then
				origin, note = "archive", "기록 전용 · 획득 불가"
			elseif fixed then
				origin, note = "quest", fixed.name
			elseif boss then
				origin, note = "boss", boss.name .. " 격파 · 확정 지급"
			elseif cb.isBasicReward(id) then
				origin, note = "basic", "카드 상자 후보 · 확정 경로 준비 중"
			elseif chance[id] then
				origin, note = "chance", chance[id]
			end
			indexes[id] = true
			table.insert(rows, {
				id = id, name = d.name, grade = grade, region = regionFor(id, d, cb, fixed, boss),
				owned = count, source = origin, note = note, questId = origin == "quest" and fixed.id or nil,
				questStatus = status, progress = questView and questView.progress,
				amount = fixed and fixed.amount, portId = fixed and fixed.portId or (boss and boss.portIds[1]),
				route = fixed and A.ByQuest[fixed.id],
				bossId = boss and boss.id,
			})
		end
	end
	for _, f in bc.FactionOrder do
		if f == "lost" then continue end
		local fac = bc.Factions[f]
		for _, id in fac.leaders or {} do
			local d = bc.Leaders[id]
			if not d then continue end
			local eligible = faction == f
			local default = id == fac.leader
			table.insert(rows, {
				id = id, name = d.name, grade = "leader", region = f, leader = true,
				source = if default then "default" else "faction",
				note = if default then "이 진영의 기본 지도자 · 퀘스트 보상 아님" else "이 진영에서 선택 가능 · 퀘스트 보상 아님",
				eligible = eligible, selected = eligible and (playerLeader or fac.leader) == id,
			})
		end
	end
	local priority = { quest = 1, boss = 2, default = 3, faction = 4, chance = 5, basic = 6, unresolved = 7, archive = 8 }
	table.sort(rows, function(a, b)
		local x, y = priority[a.source], priority[b.source]
		if x ~= y then return x < y end
		return a.id < b.id
	end)
	return rows
end

return A

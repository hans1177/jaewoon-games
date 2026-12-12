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
	{ key = "europe_quixote", displayRegion = "neutral", story = "Don Quixote", region = "europe", port = "barcelona", leader = "charlemagne", reward = "eu_55", name = "돈키호테",
		relay = "valencia", good = "wool", site = "valencia_orchard", hunt = "pirate", enemy = "발렌시아 항로 해적선", qty = 2 },
	{ key = "europe_musketeers", displayRegion = "neutral", story = "The Three Musketeers", region = "europe", port = "london", leader = "napoleon", reward = "eu_48", name = "달타냥과 삼총사",
		relay = "la_rochelle", good = "wool", site = "la_rochelle_towers", hunt = "escort", enemy = "라로셸 쌍탑 부두 상선 호위", qty = 2 },
	{ key = "europe_hamelin", displayRegion = "neutral", story = "Hamelin", region = "europe", port = "copenhagen", leader = "charlemagne", reward = "eu_52", name = "하멜른",
		relay = "hamburg", good = "fish", site = "hamburg_speicher", hunt = "supply", enemy = "함부르크 창고 앞 무장 보급선", qty = 2 },
	{ key = "europe_caesar", story = "Caesar", region = "europe", port = "ajaccio", leader = "caesar", reward = "eu_59", name = "카이사르",
		relay = "naples", good = "timber", site = "pompeii_ruins", hunt = "fort", enemy = "나폴리 해안 요새 포대", qty = 3 },
	{ key = "east_asia_sekigahara", story = "Sekigahara", region = "east_asia", port = "edo", leader = "nobunaga", reward = "ea_45", name = "세키가하라",
		relay = "osaka", good = "silk", site = "osaka_castle", hunt = "fort", enemy = "오사카 연안 요새 포대", qty = 3 },
	{ key = "new_world_amazon", story = "Amazon Wildlife", region = "new_world", port = "praia", leader = "pachacuti", reward = "nw_37", name = "아마존 동물",
		relay = "belem", good = "salt", site = "belem_amazon", hunt = "escort", enemy = "아마존 하구 상선 호위", qty = 2 },
	{ key = "africa_anansi", displayRegion = "neutral", story = "Tales of Anansi", region = "africa", port = "valletta", leader = "hannibal", reward = "af_37", name = "아난시 설화",
		relay = "elmina", good = "cloth", site = "elmina_goldfields", hunt = "supply", enemy = "황금 해안 무장 보급선", qty = 2 },
	{ key = "middle_east_gilgamesh", displayRegion = "neutral", story = "Gilgamesh", region = "middle_east", port = "goa", leader = "suleiman", reward = "me_40", name = "길가메시",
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
A.RegionNames = { europe = "유럽", east_asia = "동아시아", new_world = "신대륙", middle_east = "중동", southeast_asia = "남·동남아", africa = "아프리카", lost = "미지의 땅", neutral = "중립 이야기", shared = "공통" }
A.Prefix = { europe = "eu", east_asia = "ea", new_world = "nw", middle_east = "me", southeast_asia = "sa", africa = "af", lost = "lo" }

local STORY_TEASERS = {
	["Bach Dang"] = "바닷물이 빠지자 숨겨 놓은 말뚝이 드러난다. 물길을 읽은 자가 판을 뒤집는다.",
	["Mactan"] = "얕은 여울 앞에서 거대한 배가 더 이상 앞으로 나아가지 못한다.",
	["Majapahit"] = "갈라진 제도의 항구마다 낯선 깃발이 나타나고 하나의 선단이 바다를 잇는다.",
	["Red Cliffs"] = "강 위의 배들이 쇠사슬로 묶이고, 바람이 화공의 방향을 바꾼다.",
	["Sekigahara"] = "안개가 안장까지 차오른다. 어느 깃발이 먼저 돌아서느냐에 전장이 달렸다.",
	["The Three Musketeers"] = "달타냥이 홀로 칼을 뽑자 세 총사가 그의 곁에 나란히 선다.",
	["Hamelin"] = "피리 소리에 쥐 떼가 사라진다. 약속을 잊은 마을에는 또 한 번 선율이 흐른다.",
	["Don Quixote"] = "낡은 갑옷을 걸친 기사가 풍차를 거인으로 본다. 산초는 그저 바람 탓이라 말한다.",
	["Caesar"] = "강 건너편에는 아직 불이 꺼지지 않은 진영이 있다. 카이사르는 말머리를 돌리지 않는다.",
	["Relief of Orleans"] = "포위된 성 너머에서 종이 울린다. 잔의 깃발이 성문 바깥에 먼저 모습을 보인다.",
	["Gilgamesh"] = "엔키두와 함께 숲을 건넌 왕은, 잃은 벗을 그리며 죽음을 넘어설 풀을 찾는다.",
	["Ur"] = "강물이 물러간 자리에 붉은 벽돌과 오래된 점토판이 드러난다.",
	["Saladin at Hattin"] = "연기가 메마른 언덕을 가린다. 물길을 잃은 군대에 새벽이 다가온다.",
	["Tales of Anansi"] = "작은 거미가 커다란 이야기 항아리를 자기 것이라며 감춰 둔다.",
	["Fleet Volley"] = "포성이 첫 번째 배를 깨우면 나머지 배들이 차례로 불을 토한다.",
	["Kadesh"] = "전차가 모래 먼지 속으로 사라진다. 어느 쪽도 다음 깃발을 먼저 볼 수 없다.",
	["Savanna"] = "풀이 흔들릴 때 사냥꾼과 사냥감 모두 한 번 숨을 멈춘다.",
	["Inca Rite"] = "산 위 계단에 첫 햇빛이 들고, 기다려 온 제단의 노래가 시작된다.",
	["Amazon Wildlife"] = "물가에 남은 발자국 위로 긴 그림자가 미끄러진다. 숲은 먼저 신호를 보낸다.",
	["North American Maneuvers"] = "숲의 발자국이 갈라지고 멀리서 짧은 신호가 한 번 돌아온다.",
	["Macbeth"] = "세 마녀가 황야에서 만나 왕관을 예언한다. 맥베스는 두 번째 말을 놓치지 않는다.",
	["Journey to the West"] = "돌에서 깨어난 원숭이가 구름에 오르고, 서쪽을 향한 긴 길이 열린다.",
	["Odysseus Returns"] = "오래 떠돌던 선장이 고향의 모래를 밟는다. 아무도 그를 알아보지 못한다.",
}
A.RouteTeasers = {
	europe = "무사히 돌아온 편대가 북쪽 바다의 장부를 건넨다. 항로 곳곳에 아직 받지 못한 항해 보고가 남았다.",
	east_asia = "연안 항구에 밤새 배의 노가 쌓인다. 누군가 다른 깃발로 출항 시간을 바꾸었다.",
	new_world = "해안 창고에 산악 길의 사본이 돌아온다. 사본 끝에는 지워진 계단 하나가 있다.",
	middle_east = "저물녘 좁은 해협에 같은 돛을 단 두 배가 나타난다. 항구는 하나만 돌아올 것이라 말한다.",
	southeast_asia = "향신료 상선의 돛대가 하나씩 지평선에 떠오른다. 호위선의 약속은 아직 지켜지지 않았다.",
	africa = "나일 강 건너에서 온 봉인된 꾸러미를 연다. 낯선 석판이 지도 위의 자리를 기다린다.",
}

function A.stories(bc, cb, region)
	local out, used = {}, {}
	for _, story in bc.StorySeries do
		local id = story[3]
		local prefix = string.match(id, "^(%a%a)_%d%d$")
		local authored = (prefix and cb.CONTINENT_PREFIX[prefix]) or (bc.Leaders[id] and bc.Leaders[id].faction)
		local theatre = if prefix and prefix ~= "lo" and cb.continentOf(id) == "lost" then "neutral" else authored
		if theatre == region and not used[story[2]] then
			used[story[2]] = true
			table.insert(out,{name=story[1],key=story[2],series=story,route=A.ByStory[story[2]],teaser=STORY_TEASERS[story[2]],origin=authored})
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
	if fixed then
		local route = A.ByQuest[fixed.id]
		return route and route.displayRegion or fixed.cardAcquisitionRegion
	end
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

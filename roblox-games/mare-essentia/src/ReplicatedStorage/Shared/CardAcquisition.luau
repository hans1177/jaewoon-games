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
		relay = "guayaquil", good = "cotton", groundPort="buenos_aires", site = "potosi_trip", observation="site_machu_picchu", hunt = "supply", enemy = "과야킬 앞바다 무장 보급선", qty = 4 },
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
	{ key = "new_world_amazon", story = "Amazon Wildlife", region = "new_world", port = "praia", finishPort = "belem", leader = "pachacuti", reward = "nw_37", name = "아마존 동물",
		relay = "belem", good = "salt", site = "belem_amazon", observation="am_anaconda", hunt = "escort", enemy = "아마존 하구 상선 호위", qty = 2 },
	{ key = "africa_anansi", displayRegion = "neutral", story = "Tales of Anansi", region = "africa", port = "valletta", finishPort = "elmina", leader = "hannibal", reward = "af_37", name = "아난시 설화", proofPending = true,
		relay = "elmina", good = "cloth", site = "elmina_goldfields", observation="relic_gold_weights", hunt = "supply", enemy = "황금 해안 무장 보급선", qty = 2 },
	{ key = "middle_east_gilgamesh", displayRegion = "neutral", story = "Gilgamesh", region = "middle_east", port = "goa", finishPort = "basra", leader = "suleiman", reward = "me_40", name = "길가메시", proofPending = true,
		relay = "basra", good = "rice", site = "basra_marsh", observation="bot_lotus", hunt = "smuggler", enemy = "샤트알아랍의 무장 밀수선", qty = 3 },
	{ key = "southeast_asia_mactan", story = "Mactan", region = "southeast_asia", port = "macau", finishPort = "manila", leader = "tranhungdao", reward = "sa_37", name = "막탄 전투", proofPending = true,
		relay = "manila", good = "silk", site = "manila_galleon", observation="relic_compass_old", hunt = "warship", enemy = "마닐라 해역 적 전열함", qty = 3 },
	{ key = "lost_macbeth", displayRegion = "neutral", story = "Macbeth", region = "europe", duelFaction = "europe", port = "antwerp", leader = "charlemagne", reward = "lo_48", name = "맥베스",
		relay = "edinburgh", good = "glass", site = "edinburgh_highlands", hunt = "pirate", enemy = "스코틀랜드 연안 해적선", qty = 2 },
}
for _,raw in require(script.Parent.RegionalBattleData) do
	local route=table.clone(raw)
	route.authoredLocal=true
	route.story=route.story or route.key
	table.insert(A.Challenges,route)
end
A.ByRegion,A.ByQuest,A.ByStory,A.PendingExactProof,A.ChoiceByEvent={},{},{},{},{}
function A.finishPort(route: any,choice: any?): string?
	return route and (route.choicePorts and route.choicePorts[choice or 0] or route.finishPort or route.port) or nil
end
function A.groundPort(route: any): string?
	return route and (route.groundPort or route.relay) or nil
end
function A.cargoPort(route: any, choice: any?): string?
	if not route then return nil end
	if route.branchCargo then return route.choicePorts and route.choicePorts[choice or 0] end
	return route.relay
end
function A.questId(key)
	return "q_card_continent_" .. key
end
for _, r in A.Challenges do
	r.id = A.questId(r.key or r.region)
	A.ByQuest[r.id] = r
	if r.proofPending then A.PendingExactProof[r.reward]=true end
	if r.choiceEventId then A.ChoiceByEvent[r.choiceEventId]=r end
	if r.story then A.ByStory[r.story]=r else A.ByRegion[r.region]=r end
end
A.Voyage, A.Cargo, A.Ground, A.Naval, A.Duel = 0, 1, 2, 3, 4
A.Completed = 5
local fullPath = { "Voyage", "Cargo", "Ground", "Naval", "Duel" }
local landProof = { "Voyage", "Cargo", "Ground" }
local seaProof = { "Voyage", "Cargo", "Naval" }
A.Targets = {}
function A.steps(route: any): { string } return route.steps or fullPath end
function A.step(route, step)
	local index = table.find(A.steps(route), step)
	return if index then index - 1 else nil
end

-- Persist actual step keys, never their displayed order. A newly inserted stage can require work without replaying prior completions.
function A.restoreSteps(route: any, saved: any, legacyCount: number): {[string]: boolean}
	local valid: {[string]: boolean} = {}
	for i, key in A.steps(route) do
		if (type(saved)=="table" and saved[key]==true) or (type(saved)~="table" and i<=legacyCount) then valid[key]=true end
	end
	return valid
end

function A.progress(route: any, record: any): number
	local done = record.cardSteps
	if type(done)~="table" then return math.clamp(tonumber(record.delivered) or 0,0,#A.steps(route)) end
	for i, key in A.steps(route) do if done[key]~=true then return i-1 end end
	return #A.steps(route)
end

function A.recordStep(route: any, record: any, key: string): boolean
	local required = A.step(route,key)
	if required==nil or A.progress(route,record)~=required then return false end
	record.cardSteps = A.restoreSteps(route,record.cardSteps,tonumber(record.delivered) or 0)
	record.cardSteps[key] = true
	record.delivered = A.progress(route,record)
	return true
end

-- The eligible table is the real released faction roster only. Opponent/loan and legacy-only definitions never enter it.
A.PausedTargets,A.LegacyTargets={},{} 
function A.isNeutralBattle(bc: any,cb: any,id: string): boolean
	local def=cb.def(id)
	if not def or def.knowledge then return false end
	return (bc.isNeutralCard and bc.isNeutralCard(id)==true) or cb.continentOf(id)=="lost" or cb.continentOf(id)=="neutral"
end

function A.buildTargets(bc: any, cb: any): { [string]: any }
	local used,authored={},{}
	for _,route in A.Challenges do
		if route.authoredLocal then authored[route.reward]=route else used[route.reward]=true end
	end
	for _, id in cb.BOSS_CARD do used[id] = true end
	local owners={}
	for _, region in bc.PlayableFactionOrder or bc.FactionOrder do
		if region~="lost" and region~="neutral" then table.insert(owners,region) end
	end
	table.insert(owners,"neutral")
	for _, faction in owners do
		local roster=if faction=="neutral" then (bc.NeutralRoster or bc.Factions.lost.roster) else bc.Factions[faction].roster
		for _, id in roster do
			if used[id] then continue end
			local card = cb.def(id)
			if not card or card.knowledge or card.archiveOnly then continue end
			local series = bc.StorySeries[id]
			local story = series and series[2]
			local origin=cb.continentOf(id) or faction
			local neutral=A.isNeutralBattle(bc,cb,id)
			local named=story and A.ByStory[story]
			local knownOrigin=cb.continentOf(id)
			-- The legacy anchor may deserialize a paused record, never complete a new unmatched story.
			local anchor=named or A.ByRegion[knownOrigin or ""] or A.ByStory.Macbeth
			if not anchor then continue end
			local route = table.clone(anchor)
			local prefix = string.match(id, "^(%a%a)_%d%d$")
			route.id, route.goal, route.reward = "q_card_goal_" .. id, true, id
			route.story, route.name = story, series and series[1] or anchor.name
			route.displayRegion=if neutral then "neutral" elseif not prefix then "shared" else origin
			local naval = card.category == "선박" or card.category == "항해" or card.row == "cannon"
			if cb.isBasicReward(id) then
				route.steps = if naval then seaProof else landProof
				route.qty = math.max(2, route.qty - 1)
			end
			if route.proofPending or (neutral and not named) or (not named and not A.ByRegion[knownOrigin or ""]) then
				A.PausedTargets[id]=route -- original progress only; no award at an unrelated origin
			elseif authored[id] then
				-- Preserve only actually started older generic routes as legacy.
				A.ByQuest[route.id],A.LegacyTargets[id]=route,route
			else A.ByQuest[route.id],A.Targets[id]=route,route end
			used[id]=true
		end
	end
	return A.Targets
end

A.Bands = {
	{ "all", "전체" }, { "basic", "일반" }, { "high", "고급" }, { "rare", "희귀" }, { "hero", "영웅" }, { "legend", "전설" }, { "leader", "지도자" },
}
A.BandNames = { high = "고급", rare = "희귀", hero = "영웅", legend = "전설", leader = "지도자" }
A.BandNames.basic = "일반"
A.RegionNames = { europe = "유럽", east_asia = "동아시아", new_world = "신대륙", middle_east = "중동", southeast_asia = "남·동남아", africa = "아프리카", lost = "미지의 땅", neutral = "중립 이야기", shared = "공통", history = "역사 이야기", campaign = "두 줄 파도", sea_legend = "바다 전설", pacific = "태평양 탐험", scholar_story = "학자의 이야기" }
A.Prefix = { europe = "eu", east_asia = "ea", new_world = "nw", middle_east = "me", southeast_asia = "sa", africa = "af", lost = "lo" }

local STORY_TEASERS = {
	["Bach Dang"] = "저녁 물이 빠지자 박당강 한복판에서 나무 끝이 줄지어 드러났다. 쩐흥다오는 배의 등불을 하나씩 껐다.",
	["Mactan"] = "마닐라의 서기가 오래된 항로 기록 한 장을 펴 놓았다. 지도 속 만과 라푸라푸가 지킨 막탄의 물가는 서로 다른 곳이다.",
	["Majapahit"] = "갈라진 제도의 항구마다 낯선 깃발이 나타나고 하나의 선단이 바다를 잇는다.",
	["Red Cliffs"] = "강 위의 배들이 쇠사슬로 묶이고, 바람이 화공의 방향을 바꾼다.",
	["Sekigahara"] = "에도 부두에서 이에야스가 오사카로 향하는 돛을 세었다. 봉인한 비단 상자 위에 미쓰나리의 깃발 그림이 놓여 있었다.",
	["The Three Musketeers"] = "런던 부두에서 달타냥이 라로셸행 양모 자루에 칼자국을 발견했다. 아토스는 범인이 아직 배에 있을 거라고 했다.",
	["Hamelin"] = "코펜하겐의 어물통 아래에서 가느다란 피리 소리가 났다. 함부르크 창고로 보내야 할 배에 피리꾼의 짐만 보이지 않았다.",
	["Don Quixote"] = "산초가 바르셀로나 선창에서 편지를 내밀었다. 발렌시아로 간 배가 돌아오지 않았다. 돈키호테는 거인부터 떠올렸다.",
	["Caesar"] = "아작시오에서 나폴리행 목재 사이로 낡은 로마 동전이 떨어졌다. 동전의 카이사르 얼굴에는 긁힌 자국이 나 있었다.",
	["Relief of Orleans"] = "포위된 성 너머에서 종이 울린다. 잔의 깃발이 성문 바깥에 먼저 모습을 보인다.",
	["Gilgamesh"] = "고아 부두에서 바스라행 쌀 자루 틈으로 말라붙은 갈대가 나왔다. 엔키두는 그 냄새가 훔바바의 숲에서 난다고 했다.",
	["Ur"] = "강물이 물러간 자리에 붉은 벽돌과 오래된 점토판이 드러난다.",
	["Saladin at Hattin"] = "연기가 메마른 언덕을 가린다. 물길을 잃은 군대에 새벽이 다가온다.",
	["Tales of Anansi"] = "발레타에서 엘미나행 천을 묶던 매듭에 거미 한 마리가 매달렸다. 천을 내린 창고에서 아난시의 첫 이야기가 들려왔다.",
	["Fleet Volley"] = "포성이 첫 번째 배를 깨우면 나머지 배들이 차례로 불을 토한다.",
	["Kadesh"] = "전차가 모래 먼지 속으로 사라진다. 어느 쪽도 다음 깃발을 먼저 볼 수 없다.",
	["Savanna"] = "풀이 흔들릴 때 사냥꾼과 사냥감 모두 한 번 숨을 멈춘다.",
	["Inca Rite"] = "산 위 계단에 첫 햇빛이 들고, 기다려 온 제단의 노래가 시작된다.",
	["Amazon Wildlife"] = "프라이아에서 벨렝행 소금 자루를 채우던 선원이 뱀의 허물을 주웠다. 허물에는 내륙 강물에서만 나는 냄새가 배어 있었다.",
	["North American Maneuvers"] = "숲의 발자국이 갈라지고 멀리서 짧은 신호가 한 번 돌아온다.",
	["Macbeth"] = "안트베르펜에서 에든버러행 유리를 실었다. 하역표에는 받는 이가 하나였지만, 유리에는 황야의 그림자 셋이 어렸다.",
	["Journey to the West"] = "돌에서 깨어난 원숭이가 구름에 오르고, 서쪽을 향한 긴 길이 열린다.",
	["Odysseus Returns"] = "오래 떠돌던 선장이 고향의 모래를 밟는다. 아무도 그를 알아보지 못한다.",
}
A.RouteTeasers = {
	europe = "런던 부두에서 엘리자베스의 인장이 찍힌 장부가 도착했다. 코펜하겐으로 보낼 양모 옆에서 장부의 마지막 줄만 비어 있었다.",
	east_asia = "나가사키에서 오사카행 구리를 세던 교관이 새벽 종을 한 번 더 울렸다. 노부나가의 문장이 찍힌 돛 하나가 이미 바깥 바다에 떠 있었다.",
	new_world = "카야오에서 과야킬로 보낼 면포에 돌가루가 묻어 있었다. 파차쿠텍의 고갯길 지도에서는 마지막 계단이 지워져 있었다.",
	middle_east = "아덴 향료 창고의 향이 모카행 선창까지 번졌다. 해협으로 나가는 두 배 가운데 한 배만 술레이만의 인장을 내보였다.",
	southeast_asia = "말라카에서 정향 자루가 실리자 싱가포르행 상선이 닻을 들었다. 쩐흥다오의 호위 신호는 해안에 하나도 올라오지 않았다.",
	africa = "알렉산드리아에서 튀니스행 대추야자 사이로 얇은 석판 하나가 떨어졌다. 한니발의 옛 지도에 그 문양과 같은 표식이 남아 있었다.",
}

local ROUTE_ENDINGS = {
	europe="코펜하겐 영수증과 외레순 기록, 해전 보고까지 런던으로 돌아왔다. 엘리자베스의 교관은 마침내 전열함 기록의 마지막 줄을 채웠다.",
	east_asia="오사카에 내린 구리와 성에서 확인한 기록이 함께 돌아왔다. 나가사키 교관이 고바야의 연안 전술을 장부에 넘겼다.",
	new_world="과야킬 면포 인수증과 포토시 원정에 남은 마추픽추 답사 기록을 대조했다. 카야오의 교관은 실제 돌길 기록에서 확인한 마지막 계단만 해도에 표시했다.",
	middle_east="모카에 향료를 내리고 홍해의 밀수선을 나포한 기록을 아덴에 들고 왔다. 해협 교관은 바텔라의 항로를 장부에 묶었다.",
	southeast_asia="싱가포르의 상선이 무사히 들어왔다. 말라카 교관은 무사 귀항한 배의 항적을 향신료 선단 기록에 덧붙였다.",
	africa="튀니스의 유적과 요새 기록을 펼치자 석판의 표식이 서로 이어졌다. 알렉산드리아 교관이 기자 고원 기록을 내밀었다.",
	["Don Quixote"]="산초는 발렌시아에서 본 것을 거인이라 적지 않았다. 하지만 풍차 앞에서도 물러서지 않은 기사의 이름은 지우지 않았다.",
	["The Three Musketeers"]="라로셸 쌍탑 아래에서 호송 장부가 돌아왔다. 달타냥이 자기가 베어 낸 적보다 함께 돌아온 배를 먼저 셌다.",
	Hamelin="함부르크에 닿은 배의 어물통은 모두 인계됐다. 창고 뒤편의 피리 소리가 멎자 선원이 짐 목록의 빈칸을 마저 채웠다.",
	Caesar="나폴리의 유적에서 가져온 기록은 동전의 인장과 맞아떨어졌다. 교관은 강을 건너기 전과 뒤의 전술을 같은 판 위에 펼쳤다.",
	Sekigahara="오사카 성에서 확인한 깃발이 판 위에서 뒤집혔다. 하역표 옆에는 끝까지 바뀌지 않은 비단 봉인 하나가 남았다.",
	["Amazon Wildlife"]="벨렝의 관찰 장부에서 뱀의 흔적은 물가로 이어졌다. 무사히 돌아온 배가 본 것만 카야오 해안과는 다른 기록으로 남겼다.",
	["Tales of Anansi"]="엘미나에서 천을 다 내린 뒤 금추의 기록을 꺼냈다. 이야기는 거미가 매달렸던 첫 매듭 자리로 돌아왔다.",
	Gilgamesh="바스라의 습지에서 본 갈대는 사본 속 생명초와 같다고 단정할 수 없었다. 엔키두의 이야기는 찾아낸 흔적과 구별해 적었다.",
	Mactan="마닐라로 돌아온 배는 깊은 물에서만 여유롭게 움직였다. 교관은 막탄의 여울이 승부를 바꾼 까닭을 판 위에서 짚었다.",
	Macbeth="에든버러의 고지에서 확인한 뒤에도 유리에는 그림자가 남았다. 안트베르펜의 장부는 본 장면과 세 마녀의 예언을 따로 적었다.",
}
function A.routeOpening(route: any): string
	return route.opening or (route.story and STORY_TEASERS[route.story]) or A.RouteTeasers[route.region] or route.name
end
function A.routeEnding(route: any): string?
	return route.ending or (route.story and ROUTE_ENDINGS[route.story]) or ROUTE_ENDINGS[route.region]
end

function A.stories(bc, cb, region)
	local out, used = {}, {}
	for _, story in bc.StorySeries do
		local id = story[3]
		local prefix = string.match(id, "^(%a%a)_%d%d$")
		local authored = (prefix and cb.CONTINENT_PREFIX[prefix]) or (bc.Leaders[id] and bc.Leaders[id].faction)
		local theatre=if A.isNeutralBattle(bc,cb,id) then "neutral" else authored
		if theatre == region and not used[story[2]] then
			used[story[2]] = true
			local route=A.ByStory[story[2]]
			table.insert(out,{name=story[1],key=story[2],series=story,route=if route and not route.proofPending then route else nil,
				teaser=STORY_TEASERS[story[2]],origin=(route and route.region) or (if authored=="lost" or authored=="neutral" then nil else authored)})
		end
	end
	for _,route in A.Challenges do
		if route.authoredLocal and (route.displayRegion or route.region)==region and not used[route.story] then
			used[route.story]=true
			table.insert(out,{name=route.name,key=route.story,series={route.name,route.story,route.reward},
				route=route,teaser=A.routeOpening(route),origin=route.region})
		end
	end
	table.sort(out,function(a,b) return a.key<b.key end)
	return out
end

local KNOWLEDGE_ROUTE_REGION = {
	north_sea = "europe", baltic = "europe", red_sea = "middle_east",
	west_africa = "africa", east_africa = "africa", south_asia = "southeast_asia",
	southeast_asia = "southeast_asia", east_asia = "east_asia", americas = "new_world", pacific = "pacific",
}
local KNOWLEDGE_SINGLE: {[string]: {region:string,teaser:string?,clueScene:string?,track:string?,stage:number?,title:string?}} = {
	-- Field-based local ecology routes; existing discovery and archive replay settle each step.
	q_ecology_oresund_birds_1 = {region="europe",track="ecology_oresund_birds",stage=1,title="그물 위를 지나간 날개",teaser="어부 소렌은 새가 몰려든 곳이면 항상 물고기가 많다고 믿는다. 딸은 비가 오던 날에는 새가 돌틈으로 들어갔다고 기억한다. 해안의 퍼핀 기록에서 먹이를 구하는 바다와 쉼터를 구분하자."},
	q_ecology_oresund_birds_2 = {region="europe",track="ecology_oresund_birds",stage=2,title="그물 위를 지나간 날개"},
	q_ecology_oresund_birds_3 = {region="europe",track="ecology_oresund_birds",stage=3,title="그물 위를 지나간 날개"},
	q_ecology_sweden_forest_1 = {region="europe",track="ecology_sweden_forest",stage=1,title="숲길에 남은 두 흔적",teaser="목공 에리크는 어린 나무가 상하자 숲을 지나는 모든 큰 짐승이 문제라고 생각한다. 엘크의 먹이와 몸집 관련 기록을 살피고 가지 흔적만으로 개체 수를 단정하지 말자."},
	q_ecology_sweden_forest_2 = {region="europe",track="ecology_sweden_forest",stage=2,title="숲길에 남은 두 흔적"},
	q_ecology_sweden_forest_3 = {region="europe",track="ecology_sweden_forest",stage=3,title="숲길에 남은 두 흔적"},
	q_ecology_canton_tea_ecology_1 = {region="east_asia",track="ecology_canton_tea_ecology",stage=1,title="차밭의 접힌 지도",teaser="찻잎을 받는 상인이 언덕 아래와 위의 잎을 한 가격에 사려 한다. 재배인 린은 이름이 같아도 자란 자리의 차이를 설명하고 싶다. 차나무의 표본 기록부터 확인하자."},
	q_ecology_canton_tea_ecology_2 = {region="east_asia",track="ecology_canton_tea_ecology",stage=2,title="차밭의 접힌 지도"},
	q_ecology_canton_tea_ecology_3 = {region="east_asia",track="ecology_canton_tea_ecology",stage=3,title="차밭의 접힌 지도"},
	q_ecology_seville_grove_1 = {region="europe",track="ecology_seville_grove",stage=1,title="숲과 바위 사이의 길",teaser="짐꾼 마테오는 아버지가 쓰던 코르크 조각을 보여 준다. 남쪽 길에 나는 나무를 전부 같은 재료로 적자는 주문을 받았지만 껍질과 나무의 특징을 먼저 구별하고 싶다."},
	q_ecology_seville_grove_2 = {region="europe",track="ecology_seville_grove",stage=2,title="숲과 바위 사이의 길"},
	q_ecology_seville_grove_3 = {region="europe",track="ecology_seville_grove",stage=3,title="숲과 바위 사이의 길"},
	q_ecology_malabar_water_1 = {region="southeast_asia",track="ecology_malabar_water",stage=1,title="물길을 기억하는 사람",teaser="사공 데비의 가족은 그물이 닿는 물길을 젊은 일꾼에게 전하려 한다. 그물의 모양을 외우는 대신 코친 어망 구조와 배가 다니는 자리를 비교하자."},
	q_ecology_malabar_water_2 = {region="southeast_asia",track="ecology_malabar_water",stage=2,title="물길을 기억하는 사람"},
	q_ecology_malabar_water_3 = {region="southeast_asia",track="ecology_malabar_water",stage=3,title="물길을 기억하는 사람"},
	q_side_korea_1 = {region="east_asia",track="local_korea",stage=1,title="부채에 그린 낮은 길"},
	q_side_korea_2 = {region="east_asia",track="local_korea",stage=2,title="부채에 그린 낮은 길"},
	q_side_korea_3 = {region="east_asia",track="local_korea",stage=3,title="부채에 그린 낮은 길"},
	q_side_japan_1 = {region="east_asia",track="local_japan",stage=1,title="산에서 내려온 글자",clueScene="데지마 교류 기록을 먼저 확인한다."},
	q_side_japan_2 = {region="east_asia",track="local_japan",stage=2,title="산에서 내려온 글자"},
	q_side_japan_3 = {region="east_asia",track="local_japan",stage=3,title="산에서 내려온 글자"},
	q_side_istanbul_market_table_1 = {region="middle_east",track="local_istanbul_market_table",stage=1,title="접시 하나는 비워 둔다",teaser="장터에서 갈 곳 없는 사람도 앉던 식탁이 사라졌다. 훈수를 두던 어른들 대신 설거지를 하던 소년이 식탁의 행방을 묻는다."},
	q_side_istanbul_market_table_2 = {region="middle_east",track="local_istanbul_market_table",stage=2,title="접시 하나는 비워 둔다"},
	q_side_istanbul_market_table_3 = {region="middle_east",track="local_istanbul_market_table",stage=3,title="접시 하나는 비워 둔다"},
	q_side_amoy_paper_fan_1 = {region="east_asia",track="local_amoy_paper_fan",stage=1,title="마지막 부채살의 그림자",teaser="한쪽만 접히는 낡은 부채가 샤먼으로 돌아왔다. 동생은 부채를 새로 사겠다고 하지만, 누나는 닝보에서 가져올 때의 모습을 기억하고 싶다."},
	q_side_amoy_paper_fan_2 = {region="east_asia",track="local_amoy_paper_fan",stage=2,title="마지막 부채살의 그림자"},
	q_side_amoy_paper_fan_3 = {region="east_asia",track="local_amoy_paper_fan",stage=3,title="마지막 부채살의 그림자"},
	q_side_dejima_interpreter_1 = {region="east_asia",track="local_dejima_interpreter",stage=1,title="거꾸로 찍힌 이름",teaser="한 구리 짐에 붙었다는 인수표에 서로 다른 이름이 적혔다. 필사공은 데지마에서 그 이유를 찾아 달라고 한다."},
	q_side_dejima_interpreter_2 = {region="east_asia",track="local_dejima_interpreter",stage=2,title="거꾸로 찍힌 이름"},
	q_side_dejima_interpreter_3 = {region="east_asia",track="local_dejima_interpreter",stage=3,title="거꾸로 찍힌 이름"},
	q_side_malabar_1 = {region="southeast_asia",track="local_malabar",stage=1,title="시장의 붉은 추",clueScene="캘리컷 일대에서 붉은 석류석 표본을 확인한다."},
	q_side_malabar_2 = {region="southeast_asia",track="local_malabar",stage=2,title="시장의 붉은 추"},
	q_side_malabar_3 = {region="southeast_asia",track="local_malabar",stage=3,title="시장의 붉은 추"},
	q_side_marseille_linen_1 = {region="europe",track="local_marseille_linen",stage=1,title="말라 버린 세탁표",teaser="같은 줄에 걸었던 천에서 세탁표 두 장이 사라졌다. 병원으로 갈 꾸러미를 묶던 세탁부가 저녁 바람부터 확인해 달라고 한다."},
	q_side_marseille_linen_2 = {region="europe",track="local_marseille_linen",stage=2,title="말라 버린 세탁표"},
	q_side_marseille_linen_3 = {region="europe",track="local_marseille_linen",stage=3,title="말라 버린 세탁표"},
	q_side_lisbon_blank_map_1 = {region="europe",track="local_lisbon_blank_map",stage=1,title="지도 끝에 남긴 흰 자리",teaser="오래된 해도의 빈 자리에 선원이 이름을 숨겼다는 소문이 돈다. 해도 필사공은 지우기 전에 출항 표지부터 대조해 달라고 한다."},
	q_side_lisbon_blank_map_2 = {region="europe",track="local_lisbon_blank_map",stage=2,title="지도 끝에 남긴 흰 자리"},
	q_side_lisbon_blank_map_3 = {region="europe",track="local_lisbon_blank_map",stage=3,title="지도 끝에 남긴 흰 자리"},
	q_side_seville_watermark_1 = {region="europe",track="local_seville_watermark",stage=1,title="물금이 두 개 난 장부",teaser="같은 짐에 붙은 장부 두 장의 물금이 달라 강변 짐꾼이 품삯을 받지 못했다. 길드 서기는 무엇의 높이를 쟀는지부터 다시 묻는다."},
	q_side_seville_watermark_2 = {region="europe",track="local_seville_watermark",stage=2,title="물금이 두 개 난 장부"},
	q_side_seville_watermark_3 = {region="europe",track="local_seville_watermark",stage=3,title="물금이 두 개 난 장부"},
	q_side_amsterdam_waterline_1 = {region="europe",track="local_amsterdam_waterline",stage=1,title="한밤중의 빈 모래시계",teaser="간척지 둑지기 둘이 같은 순찰을 놓고 정반대로 증언한다. 모래시계는 몇 번 뒤집혔는지 기억해 주지 않는다."},
	q_side_amsterdam_waterline_2 = {region="europe",track="local_amsterdam_waterline",stage=2,title="한밤중의 빈 모래시계"},
	q_side_amsterdam_waterline_3 = {region="europe",track="local_amsterdam_waterline",stage=3,title="한밤중의 빈 모래시계"},
	q_side_london_stage_1 = {region="europe",track="local_london_stage",stage=1,title="지워진 분필, 늦은 박수",teaser="배우가 관객을 향해 절할 때마다 뒤편에서 판자가 울렸다. 극단은 귀신 이야기가 돌기 전에 무대 바닥부터 확인하려 한다."},
	q_side_london_stage_2 = {region="europe",track="local_london_stage",stage=2,title="지워진 분필, 늦은 박수"},
	q_side_london_stage_3 = {region="europe",track="local_london_stage",stage=3,title="지워진 분필, 늦은 박수"},
	q_side_copenhagen_eider_watch_1 = {region="europe",track="local_copenhagen_eider_watch",stage=1,title="빈 둥지의 약속",teaser="바구니 만드는 사람이 섬에 자작나무 표식을 세웠다. 어린 사공은 바구니를 배에 싣기 전에 비어 있다는 둥지부터 확인한다."},
	q_side_copenhagen_eider_watch_2 = {region="europe",track="local_copenhagen_eider_watch",stage=2,title="빈 둥지의 약속"},
	q_side_copenhagen_eider_watch_3 = {region="europe",track="local_copenhagen_eider_watch",stage=3,title="빈 둥지의 약속"},
	q_side_venice_glass_1 = {region="europe",track="local_venice_glass",stage=1,title="빛을 건너는 유리",teaser="무라노의 견습공이 반듯하게 만든 유리가 석호를 건너는 동안 깨진다. 공방으로 실려 오는 원료와 완성품이 지나가는 길부터 비교한다."},
	q_side_venice_glass_2 = {region="europe",track="local_venice_glass",stage=2,title="빛을 건너는 유리"},
	q_side_venice_glass_3 = {region="europe",track="local_venice_glass",stage=3,title="빛을 건너는 유리"},
	q_side_gothenburg_lantern_1 = {region="europe",track="local_gothenburg_lantern",stage=1,title="등불 아닌 둥근 빛",teaser="도선 생도는 밤 물길에 불을 보았다고 했지만 선배는 그날 등불을 옮긴 적이 없다고 한다. 보았다는 빛의 모양부터 적는다."},
	q_side_gothenburg_lantern_2 = {region="europe",track="local_gothenburg_lantern",stage=2,title="등불 아닌 둥근 빛"},
	q_side_gothenburg_lantern_3 = {region="europe",track="local_gothenburg_lantern",stage=3,title="등불 아닌 둥근 빛"},
	q_side_calicut_drain_1 = {region="southeast_asia",track="local_calicut_drain",stage=1,title="비가 그친 뒤의 젖은 밭",teaser="같은 비를 맞았는데 후추밭 한쪽만 잠겼다. 캘리컷 학자가 밭을 먼저 살펴보자고 한다."},
	q_side_calicut_drain_2 = {region="southeast_asia",track="local_calicut_drain",stage=2,title="비가 그친 뒤의 젖은 밭"},
	q_side_calicut_drain_3 = {region="southeast_asia",track="local_calicut_drain",stage=3,title="비가 그친 뒤의 젖은 밭"},
	q_side_swahili_1 = {region="africa",track="local_swahili",stage=1,title="손님을 기다리는 문",clueScene="스톤 타운의 골목과 문을 기록한다."},
	q_side_swahili_2 = {region="africa",track="local_swahili",stage=2,title="손님을 기다리는 문"},
	q_side_swahili_3 = {region="africa",track="local_swahili",stage=3,title="손님을 기다리는 문"},
	q_side_new_spain_1 = {region="new_world",track="local_new_spain",stage=1,title="탕 소리가 두 번 나는 우물",clueScene="베라크루스 내륙 광산에서 자연 구리 표본을 확인한다."},
	q_side_new_spain_2 = {region="new_world",track="local_new_spain",stage=2,title="탕 소리가 두 번 나는 우물"},
	q_side_new_spain_3 = {region="new_world",track="local_new_spain",stage=3,title="탕 소리가 두 번 나는 우물"},
	q_story_arsenal = {region="europe",
		teaser="두 배의 이름 아래 같은 인장이 찍혀 있었다. 한 줄을 지우려던 서기가 붓을 멈췄다.",
		clueScene="부두에서 본 조선소 문양은 장부 속 인장과 닮아 있었다. 이제 서기에게 돌아가 두 이름을 보여 주자."},
	q_story_banks = {region="new_world"}, q_story_ternate = {region="southeast_asia"},
	q_story_stars = {region="pacific",track="pacific",stage=6},
	q_willow_field={region="europe",track="willow",stage=1,teaser="안트베르펜 수도원에서 물이 번진 약초 장부를 발견했다. 잎 모양만으론 어떤 나무였는지 확실하지 않았다.",
		clueScene="약초원에서 본 표본의 메모와 젖은 장부를 나란히 편다. 강변을 먼저 찾아보기로 했다."},
	q_willow_notes={region="europe",track="willow",stage=2},
	q_willow_medicine={region="europe",track="willow",stage=3},
}
local EXACT_EVIDENCE = {
	kilwa_ruins = "relic_swahili_door", banda_nutmeg = "bot_nutmeg_tree", stjohns_banks = "geo_newfoundland_banks",
	ternate_volcano = "geo_spice_islands", auckland_star_wayfinding = "nav_star_compass", venice_arsenal = "relic_arsenal",
	antwerp_willow_river="bot_willow", antwerp_monastery_herbs="bot_willow_notes", antwerp_apothecary="med_willow_bark",
}
local function firstLine(story)
	if type(story) ~= "string" then return "" end
	return string.match(story,"^[^%.!?]+[%.!?]") or story
end
-- The story hub only reuses existing authored quests. This set does not create or grant encyclopaedia cards.
function A.knowledgeStories(quests: any): ({any}, {[string]: any})
	local out, storySets, byQuest = {}, {}, {}
	local first = quests.ById.q_first_discovery
	if first then
		local prologue = {key="discovery:"..first.id,name=first.name,knowledge=true,first=true,
			steps={{q=first}},teaser="처음 받은 장부의 첫 줄이 비어 있었다. 선장은 항구 밖에서 직접 본 것만 그 줄에 적기로 했다."}
		table.insert(out,prologue); byQuest[first.id]=prologue
	end
	for _, q in quests.Quests do
		local single = KNOWLEDGE_SINGLE[q.id]
		if q.kind ~= "discover_card" or not q.exploreSite or not q.cardId then continue end
		local homeOpening = A.isLocalCompanionOpening(q) and q.nation
		local realm = (if homeOpening then "europe" else nil) or (single and single.region) or (q.routeId and KNOWLEDGE_ROUTE_REGION[q.routeId])
		if not realm then continue end
		local track = (single and single.track) or q.routeId
		local key = if homeOpening then "opening:" .. homeOpening else "discovery:" .. (track or q.id)
		local story = storySets[key]
		if not story then
			story = {key=key,name=if track=="pacific" then "별이 가려진 항로" elseif track=="willow" then "장부에 남은 버드나무" elseif single then single.title or q.name else q.routeName or q.name,region=realm,origin=realm,
				knowledge=true,startNation=homeOpening,steps={},clue=q.discoveryClue,clueScene=single and single.clueScene,
				teaser=(single and single.teaser) or firstLine(q.story) }
			storySets[key] = story
			table.insert(out, story)
		end
		table.insert(story.steps,{q=q,stage=(if homeOpening then tonumber(string.match(q.id,"_(%d)$")) else nil) or (single and single.stage) or q.difficulty or 1,exact=not not homeOpening or EXACT_EVIDENCE[q.exploreSite]==q.cardId})
		byQuest[q.id] = story
	end
	for _, story in out do
		local known = {}
		for _, step in story.steps do known[step.q.id]=step end
		story.edges = {}
		for _, step in story.steps do
			-- Reference authoritative prerequisites by quest id. A chapter cannot redefine progression or its reward.
			local q=step.q
			local after=q.storyAfter or q.after
			if after and known[after] then table.insert(story.edges,{from=after,to=q.id}) end
			for _, prev in q.afterAny or {} do
				if known[prev] then table.insert(story.edges,{from=prev,to=q.id,alternative=true}) end
			end
		end
		table.sort(story.steps,function(x,y)
			if x.stage~=y.stage then return x.stage<y.stage end
			return x.q.id<y.q.id
		end)
		if story.key=="discovery:pacific" and known.q_story_stars then
			story.report={id="pacific-report:star-compass",cardId="nav_star_compass",after="q_story_stars",name="별이 없어도 길을 적는다",
				teaser="피지와 오클랜드에서 들은 이야기가 서로 다른 표기로 남아 있었다. 별·바람·너울을 구별한 기록을 서재에 제출하자.",
				closing="별을 보지 못한 밤의 항로도 지워지지 않았다. 서재 장부에는 바람과 너울을 읽은 사람이 먼저 이름을 남겼다."}
			table.insert(story.edges,{from=story.report.after,to=story.report.id})
		end
	end
	table.sort(out,function(x,y)
		if x.first ~= y.first then return x.first == true end
		if (x.key == "discovery:q_story_arsenal") ~= (y.key == "discovery:q_story_arsenal") then return x.key == "discovery:q_story_arsenal" end
		return x.key < y.key
	end)
	return out, byQuest
end

local MAIN_CHAPTERS = {
	ch1={region="europe",card="zoo_seal",opening="실종된 양모선의 마지막 편지가 들어왔다. 얀센은 포스 만에서 사람 목소리를 들었다는 대목만 다시 읽었다."},
	ch2={region="europe",card="min_quartz",opening="엘레나는 식어 가는 무라노 화로 앞에서 협박 편지를 내밀었다. 공방의 비밀을 넘기면 원료선을 돌려보내 주겠다고 적혀 있었다."},
	ch3={region="southeast_asia",card="bot_pepper_vine",opening="미라가 수북한 후추 자루 뒤에서 장부를 내밀었다. 누군가 구매선의 이름을 지우고 거대한 새 한 마리를 그려 넣었다."},
	ch4={region="east_asia",card="relic_woodblock",opening="하루는 데지마 창고 앞에 같은 배의 하역표 두 장을 붙였다. 한 장에는 아직 오지 않은 날에 짐을 내렸다고 적혀 있었다."},
	ch5={region="europe",card="myth_leviathan",opening="베르겐에서 고래기름 통을 내리던 선원이 한 척이 모자라다고 했다. 밤사이 부두에는 괴물 이야기가 선박 이름보다 먼저 퍼졌다."},
	ch6={region="africa",card="geo_cape_good_hope",opening="안개 낀 암스테르담 부두에서 선원이 유령선의 노래를 들었다고 했다. 장부에는 희망봉에서 마지막으로 본 붉은 돛이 기록돼 있었다."},
	ch7={region="new_world",card="mys_sargasso",opening="아바나 부두에서 사람들이 돌아오지 않는 은 함대를 기다렸다. 두 기록은 같은 등대에 도착했다고 했지만, 서로 다른 바다를 가리켰다."},
	ch8={region="europe",opening="리스본의 지도 위에 앞선 항구에서 모은 인장 사본을 펼쳤다. 그제야 두 줄 파도의 위조와 세 줄 파도의 연합을 구별할 수 있었다."},
}

function A.mainChapterOf(q: any): string?
	if not q or not q.chapter then return nil end
	local group = string.match(q.id,"^(ch[1-8])_[12345][ab]?$")
	return if group and MAIN_CHAPTERS[group] then group else nil
end

function A.authoredChapters(quests: any): ({any}, {[string]:any})
	local out, byChapter, byQuest = {}, {}, {}
	for _, entry in quests.Chapters or {} do
		local patron=MAIN_CHAPTERS[entry.id]
		if patron and quests.ById[entry.first] then
			local chapter={key="campaign:"..entry.id,name=entry.title,origin=patron.region,region="campaign",teaser=patron.opening,
				campaign=true,artCard=patron.card,first=entry.first,endings=entry.last,steps={},edges={}}
			byChapter[entry.id]=chapter
			table.insert(out,chapter)
		end
	end
	for _, q in quests.Quests do
		local id=A.mainChapterOf(q)
		local chapter=id and byChapter[id]
		if chapter then table.insert(chapter.steps,q); byQuest[q.id]=chapter end
	end
	for _, chapter in out do
		for _, q in chapter.steps do
			if q.after then table.insert(chapter.edges,{from=q.after,to=q.id}) end
			for _, prev in q.afterAny or {} do table.insert(chapter.edges,{from=prev,to=q.id,alternative=true}) end
		end
	end
	return out,byQuest
end

A.ScholarStories={
	{id="antwerp-words",port="antwerp",region="europe",entry="lang_port_interview",middle="lang_manuscript_reading",final="lang_translation_method",
		name="두 언어 영수증",
		investigateLabel="서재 탁자에서 영수증 대조",
		question="길 한쪽의 상회 사본에는 ‘천 여섯 묶음’, 맞은편 창고의 라틴어 인수증에는 ‘천 스물네 장’이라고 적혀 있다. 같은 거래라면 먼저 무엇을 대조해야 할까?",
		answers={"두 문서에 적힌 장부 번호와 한 묶음의 장수","숫자가 적은 쪽을 빼고 큰 값 그대로 적기"}, correct=1,
		evidence="두 영수증의 장부 번호가 열일곱으로 같다. 창고 인수증에는 묶음마다 천 네 장을 받았다는 작은 글씨가 남아 있다.",
		opening="안트베르펜 서재. 길 건너 두 가게가 같은 천을 두고 서로 다른 수량을 적어 냈다. 견습 서기는 어느 쪽이 거짓말을 하는지 묻는다. 서재 사서가 두 원본을 탁자에 나란히 펼친다.",
		middleText="상회 사본은 묶음을 셌고 창고 인수증은 풀어 놓은 천 장수를 셌다. 묶음 여섯에 네 장씩 들어 있다는 원문을 다시 읽고, 장부 번호와 단위는 서로 다른 줄에 옮겨 적는다.",
		finalText="서재에서 두 문서를 각각 보고한 뒤 비교 연구를 마친다. 단위를 병기한 대조표는 원본을 대신하지 않으며, 장부에 없던 가격이나 채무도 만들지 않는다.",
		ending="이야기 일지에 상회본과 창고본을 따로 남겼다. 서기는 두 영수증이 천 스물네 장을 서로 다른 단위로 적었다고 기록했다. 거래 조건을 바꾼 것은 없다."},
	{id="lisbon-sea-law",port="lisbon",region="europe",entry="law_treaty_discovery",middle="law_code_interpretation",final="law_comparative_jurisprudence",
		name="한 줄의 경계와 두 장의 계약",
		investigateLabel="조약과 법전의 문서 확인", question="조약 사본은 항로의 경계선을 표시한다. 특정 선박의 화물 손실 책임은 어느 문서에서 확인할까?",
		answers={"해당 항구의 해상법전","지도의 조약 경계선"}, correct=1,
		evidence="서기가 지도에서 손을 떼고 법전을 펼쳤다. 두 기록은 서로 다른 일을 판단하고 있었다.",
		opening="리스본 서재. 한 서기가 지도의 선 하나를 들이밀었고, 상인은 선박 사고를 적은 법전을 펼쳤다. 둘은 같은 판결을 말하고 있지 않았다.",
		middleText="원래 조약이 그은 항로와 항구의 법전이 다루는 거래를 나눠 읽는다. 지도 한 줄로 실제 선원들의 계약까지 정할 수 있는지는 아직 답하지 않는다.",
		finalText="서기는 서로 다른 항구의 사례를 장부에 올렸다. 조약, 거래 계약, 항구 관습을 따로 표시해 한 문장으로 모두 덮지 않기로 했다.",
		ending="서류 두 장에 서로 다른 봉인이 찍혔다. 기록에는 정치적 경계가 현지 사람들의 권리를 정당화하지 않는다는 점도 남았다."},
	{id="venice-rite",port="venice",region="europe",entry="faith_rite_observation",middle="faith_scripture_study",final="faith_comparative_study",
		name="종이 끝난 뒤의 기록",
		opening="베네치아 성당에서 종소리가 멎었다. 필경사는 의식 순서를 그대로 적었다고 했지만, 문밖에 있던 사람은 종이 어느 때 울렸는지 다르게 기억했다.",
		question="필경사의 전례문과 주민의 기억이 다르게 보일 때 첫 장에 무엇을 남겨야 할까?",
		answers={"현장에서 실제로 본 순서","다른 지역에서 전해 온 전례"}, correct=1,
		evidence="종소리, 입장, 낭독의 순서를 본 그대로 표시했다. 전례문을 읽을 때 대조할 기록이 생겼다.",
		middleText="필경사가 전례문을 펼쳐 의례의 정해진 문구에 손가락을 짚었다. 사람이 실제로 참여한 모습은 다른 잉크로 적었다.",
		finalText="다른 공동체의 문서를 옆에 두되 의례가 나뉘는 이유를 함부로 단정 짓지 않는다. 같은 몸짓도 같은 뜻을 보장하지 않는다.",
		ending="필경사는 본 것과 전해 들은 것을 두 단으로 나눴다. 다음 독자가 자기 눈으로 확인할 자리가 생겼다."},
	{id="london-assembly",port="london",region="europe",entry="pol_assembly_observation",middle="pol_institution_records",final="pol_political_thought",
		name="누가 지시했고 누가 의결했나",
		opening="런던의 기록 담당자가 제목 없는 문서를 건넸다. 창고 주인에게 세금이 올랐다는 소문만 돌았지만, 서명란에는 결정을 내린 사람이 적혀 있지 않았다.",
		question="명령을 전달한 서기와 결정을 승인한 기관을 구분하려면 어느 기록부터 대조할까?",
		answers={"부두의 소문을 적은 쪽지","의결·왕실 통지의 별도 문서"}, correct=2,
		evidence="기록 담당자가 의결 문건과 전달 통지에 다른 줄을 그었다. 세액보다 책임의 출처가 먼저 드러났다.",
		middleText="회의 기록과 왕실 문서의 서명을 나누기 시작하자, 같은 통지를 받았어도 어느 기관이 무엇을 정했는지 보였다.",
		finalText="창고 주인은 부담이 가벼워진다고 약속해 달라고 했다. 대신 누가 결정했고 어디에 이의를 제기할 수 있는지 정확한 문장을 적었다.",
		ending="창고 주인은 소문 대신 두 문서의 사본을 들고 돌아갔다. 장부에는 결정권과 전달권이 서로 다르게 남았다."},
	{id="seville-festival",port="seville",region="europe",entry="culture_festival_observation",middle="culture_oral_history",final="culture_comparative_customs",
		name="두 집에서 다르게 부르는 노래",
		opening="세비야 광장. 축제가 끝나자 길 건너 두 집이 같은 후렴을 서로 다르게 불렀다. 인쇄공은 책장에 딱 하나만 실으려고 했다.",
		question="서로 다른 두 가사 중 무엇을 지역 기록에 남겨 두어야 차이를 잃지 않을까?",
		answers={"둘 다, 각각 누구에게서 들었는지와 함께","인쇄공이 골라 둔 한쪽만"}, correct=1,
		evidence="두 집의 노래를 나란히 적고, 들은 자리와 사람을 서로 다르게 표시했다.",
		middleText="광장에 있던 사람이 불러 준 두 후렴을 오래된 필사본과 비교했다. 누가 어디서 배웠는지도 함께 물었다.",
		finalText="다른 항구에서 온 축제 기록을 나란히 열었다. 한쪽만 정상이라고 적는 대신, 언제 무엇이 달라졌는지 구분하자.",
		ending="인쇄공은 한 쪽을 빼지 않았다. 두 후렴이 각각의 이름과 함께 나란히 남았다."},
}
A.ScholarById,A.ScholarByEntry,A.ScholarByTarget={},{},{}
for _, r in A.ScholarStories do
	A.ScholarById[r.id]=r; A.ScholarByEntry[r.entry]=r
	A.ScholarByTarget[r.middle]=r; A.ScholarByTarget[r.final]=r
end

A.CompanionStories={
	{ id="h_portugal",region="europe",home="lisbon",scene="h_portugal_1",quest="cq_h_portugal",
		join={name="지워진 항차 한 줄",site="auto_relic_lisbon_low",card="relic_ship_log",
			hint="리스본 기록실에서 실제 항해 일지를 대조",beat="길드에서 같은 가마의 견본이라 부르던 두 조각에 다른 인수 표시가 나왔다. 이네스가 알아본 표시는 아버지 일지에서 지워진 항차와 닮았다. 선박 일지의 날짜와 계류선 기록을 먼저 대조하자.",
			ending="같은 가마라는 말은 물품을 받는 과정에서 생긴 착오였다. 이네스는 읽어 낸 날짜로 누명을 벗기고도, 알 수 없는 아버지 항차의 마지막 항구는 빈칸으로 두었다."},
		name="끊긴 일지의 다음 쪽", opening="두 견본에 다른 인수 표시가 찍혀 있었다. 길드 서기가 이네스에게 선박 일지를 펼쳐 달라고 했다. 마지막 장에는 빗물이 계류선 이름을 반쯤 지워 놓았다.",
		aboard="이네스가 닳은 일지를 품에 넣었다. 아직 남은 페이지에는 아버지 대신 자기 글씨로 항구를 적겠다고 했다." },
	{ id="h_japan",region="east_asia",home="nagasaki",scene="h_japan_1",quest="cq_h_japan",
		join={name="젖지 않는 표본함",good="lacquer",amount=1,
			hint="나가사키에서 칠기 1개 전달",beat="하루카는 종이를 두 겹으로 접어도 바닷물이 배어든다고 했다. 나가사키의 칠기로 표본을 싸서 살아 돌아오는 연구를 먼저 준비하자.",
			ending="하루카는 칠기 안에 말린 잎을 넣었다. 모르던 것을 다시 확인할 수 있도록 상자 안쪽에 빈 이름표도 묶었다."},
		name="바다 너머의 책장", opening="나가사키 부두에서 하루카가 눅눅해진 표본을 종이 두 장 사이에 새로 눌렀다. 책에 실린 이름과 이 잎의 모양이 서로 맞지 않았다.",
		aboard="하루카는 겉보기만으로 붙였던 이름을 떼었다. 배에서 처음 보는 식물을 함께 기록하고, 확실한 특징과 모르는 것을 나누어 적자고 했다." },
	{ id="h_swahili",region="africa",home="zanzibar",scene="h_swahili_1",quest="cq_h_swahili",
		join={name="한 바람의 두 이름",site="zanzibar_mangrove",card="geo_monsoon",
			hint="잔지바르 맹그로브 물길에서 계절풍 관측",beat="같은 이름을 들었는데 한 선장은 출항했고 다른 선장은 돛을 내렸다. 아민과 물길에서 바람이 바뀌는 방향을 기록하자.",
			ending="아민은 두 이름을 지우지 않았다. 화살표와 실제 계절을 나란히 그려, 두 선장 모두 언제 그 말을 썼는지 남겼다."},
		name="바람의 이름을 찾아서", opening="잔지바르에서 아민은 선창의 두 선장에게 같은 바람의 이름을 들었다. 그런데 하나는 출항하자 했고, 다른 하나는 바다를 피하라 했다.",
		aboard="아민이 선창벽에 적어 둔 바람표 한 조각을 가져왔다. 다른 항구의 선장이 언제 돛을 거두는지, 말이 아니라 실제 항로와 함께 남기고 싶어 했다." },
	{ id="h_ottoman",region="middle_east",home="istanbul",scene="h_ottoman_1",quest="cq_h_ottoman",
		join={name="기울어진 저울 고치기",good="iron",amount=2,
			hint="이스탄불에서 철 2개 전달",beat="레일라는 빚 장부를 닫고 저울에 쌀 한 줌을 올렸다. 빈 접시도 기울었다. 가게를 다시 열려면 향신료보다 맞는 저울을 먼저 마련해야 한다.",
			ending="레일라는 새 철로 저울대를 고치고 빈 그릇 두 개를 걸었다. 두 접시가 처음으로 같은 높이에서 멈췄다."},
		name="끊긴 향기의 길", opening="이스탄불에서 레일라가 가족 가게의 저울을 천장에서 내려놓았다. 밀린 주문 종이는 남았는데 저울 위에는 올릴 후추 한 줌이 없었다.",
		aboard="레일라는 직접 물건을 싣고 돌아오면 저울의 낡은 추부터 바꾸겠다고 했다. 향신료 냄새가 먼저 돌아와야 가게 문을 다시 열 수 있다." },
	{ id="h_malabar",region="southeast_asia",home="calicut",scene="h_malabar_1",quest="cq_h_malabar",
		join={name="자루의 농가 표식",site="calicut_pepper",card="bot_pepper_vine",
			hint="캘리컷 후추밭에서 덩굴과 생산지 확인",beat="상인은 자루에 어느 밭의 후추인지 쓰지 않으려 했다. 라마를 따라 덩굴이 자라는 밭과 실제 수확 기록을 확인하자.",
			ending="농가의 표식이 자루에 남았다. 라마는 다음 값을 정할 때 누가 기른 후추인지 말할 수 있게 됐다."},
		name="제값을 받는 길", opening="캘리컷에서 라마가 후추 자루의 농가 표식을 가리켰다. 장사꾼은 같은 자루를 보고도 밭에서 받는 값과 바다 건너의 값을 다르게 불렀다.",
		aboard="라마는 후추 자루에 숫자만 쓰지 않았다. 이름까지 남겨 암스테르담의 납품 장부에서 그 농가의 자루를 알아보고 싶었다." },
	{ id="h_new_spain",region="new_world",home="veracruz",scene="h_new_spain_1",quest="cq_h_new_spain",
		join={name="은 상자 안쪽의 이름",good="silver",amount=1,
			hint="베라크루스에서 실제 현지 은 1개 전달",beat="페르난도는 첫 상자만이라도 광산 마을의 이름으로 기록하고 싶어 했다. 베라크루스에서 은 한 단위를 떼어 수량을 공개 장부와 대조하자.",
			ending="은의 무게는 달라지지 않았다. 다만 같은 숫자 옆에 마을 이름을 적었고, 받아 간 쪽의 서명도 지워지지 않았다."},
		name="마을로 돌아가는 은", opening="베라크루스 부두의 은 상자마다 도장이 찍혔다. 페르난도가 보여 준 광산 마을의 장부에는 일한 사람들의 이름만 비어 있었다.",
		aboard="페르난도는 상자가 사라지기 전에 거래의 숫자를 두 번 옮겼다. 세비야에 도착할 때 마을의 몫을 물을 수 있는 기록이 남아야 한다." },
}
A.CompanionById,A.CompanionByQuest,A.CompanionJoinByQuest={},{},{}
for _, arc in A.CompanionStories do
	arc.joinQuest="q_join_"..arc.id
	A.CompanionById[arc.id]=arc
	A.CompanionByQuest[arc.quest]=arc
	A.CompanionJoinByQuest[arc.joinQuest]=arc
end

local localOpeningNations: {[string]: boolean} = {denmark=true,sweden=true,venice=true}
function A.isLocalCompanionOpening(q: any): boolean
	return q~=nil and localOpeningNations[q.nation]==true
		and string.match(q.id, "^pr_"..q.nation.."_[1-4]$")~=nil
end

function A.isLinkedQuest(q: any): boolean
	return q~=nil and not q.cardAcquisitionPaused and (q.id=="q_side_elmina_gold_2" or q.id=="q_lost_chart_house" or q.cardAcquisitionRegion~=nil or A.mainChapterOf(q)~=nil or A.CompanionJoinByQuest[q.id]~=nil or A.isLocalCompanionOpening(q) or KNOWLEDGE_SINGLE[q.id]~=nil
		or (q.routeId and KNOWLEDGE_ROUTE_REGION[q.routeId]~=nil) or q.id=="q_first_discovery") == true
end

function A.isDiscoveryIntro(q: any): boolean
	return q~=nil and q.id=="q_willow_field"
end

function A.isPortRequest(q: any): boolean
	return A.isLinkedQuest(q) and not A.isDiscoveryIntro(q) and q.portId~=nil and (q.exploreSite~=nil or q.cardAcquisitionRegion~=nil or A.CompanionJoinByQuest[q.id]~=nil or A.mainChapterOf(q)~=nil)
end

-- Narrative beats do not alter action validation or establish additional objectives.
A.FeaturedStory={
	DonQuixote={
		artCard="eu_55",
		opening="바르셀로나, 출항을 앞둔 선창. 산초는 발렌시아에 보낸 마지막 배가 돌아오지 않았다는 편지를 내밀었다. 돈키호테는 거인을 말했다. 선장은 편지를 접고 먼저 배를 띄웠다.",
		Cargo="발렌시아에 닿으니 양모를 받던 장사가 텅 비어 있었다. 약속한 꾸러미를 넘기자 상인이 말했다. ‘바람도 없던 밤에 풍차가 돌았소.’",
		Ground="과수원 길에서 바람이 멎었다. 그런데 풍차 날개가 세 번 돌았고, 맞은편 배가 등불로 답했다. 산초가 발을 멈췄다. 선장은 풍차가 아니라 응답한 배를 장부에 표시했다.",
		Naval="등불이 비치는 쪽에서 해적선이 나타났다. 선장은 기사보다 먼저 배를 돌렸다. 배가 지나갈 길을 열려면 이번엔 이야기가 아니라 해전에서 이겨야 한다.",
		Duel="바르셀로나 선창에 돌아온 산초는 장부를 내밀었다. ‘이번 일은 종이에 남겨야지요.’ 선장이 진영 대결에서 이기면 기사의 이름이 선장의 카드 장부에 남는다.",
		ending="그날부터 양모를 실은 배가 다시 항구에 들어왔다. 산초는 장부에 거인은 없었다고 썼다. 그래도 먼저 어둠 속으로 걸어간 기사의 이름은 지우지 않았다.",
	},
}

function A.resolveLink(quests: any, view: any, kind: string, id: string)
	if kind=="quest" then
		local companion=A.CompanionByQuest[id] or A.CompanionJoinByQuest[id]
		if companion and view.companionStories and view.companionStories[companion.id] then
			return {kind=kind,id=id,region=companion.region,arc="companion:"..companion.id}
		end
		local q=quests.ById[id]
		local elmina = quests.ElminaGoldEpisode
		if q and elmina and elmina.isQuest(id) and view.elminaGoldEpisode then
			return {kind=kind,id=id,region="africa",arc=elmina.key}
		end
		if not A.isLinkedQuest(q) then return nil end
		if id=="q_lost_chart_house" then return {kind=kind,id=id,region="europe",arc="lost-chart"} end
		if A.mainChapterOf(q) then return {kind=kind,id=id,region="campaign"} end
		local route=A.ByQuest[id]
		if route then return {kind=kind,id=id,region=route.displayRegion or route.region} end
		local _, known=A.knowledgeStories(quests)
		local story=known[id]
		return story and {kind=kind,id=id,region=story.region} or nil
	elseif kind=="history" then
		local hist=view.history
		if not hist then return nil end
		if hist.pending and hist.pending.id==id then return {kind=kind,id=id,region="history",pending=hist.pending} end
		for _, event in hist.chronicle or {} do
			if event.id==id and event.known then return {kind=kind,id=id,region="history",event=event} end
		end
	end
	return nil
end

function A.questStatus(view, id, quest)
	local acquisition = view.cardAcquisition
	local goal = acquisition and acquisition.goals and acquisition.goals[id]
	if goal then return goal.status, goal end
	if quest and quest.cardAcquisitionGoal then
		return if acquisition and acquisition.prologue and view.player.portId == quest.portId then "available" else "locked", nil
	end
	for _, key in { "done", "active", "available" } do
		for _, quest in (view.quests or {})[key] or {} do
			if quest.id == id then return key, quest end
		end
	end
	if A.isDiscoveryIntro(quest) and view.player.portId==quest.portId then return "available",nil end
	return "locked", nil
end

local CollectionBand = {Common="basic", Uncommon="high", Rare="rare", Epic="hero", Legendary="legend"}
function A.grade(d, boss, collectionRarity)
	if boss then return "legend" end
	return CollectionBand[collectionRarity or d.rarity] or (if d.hero then "hero" else nil)
end

local function regionFor(id,d,bc,cb,fixed,boss)
	if fixed then
		local route = A.ByQuest[fixed.id]
		return route and route.displayRegion or fixed.cardAcquisitionRegion
	end
	if boss then return "sea_legend" end
	if A.isNeutralBattle(bc,cb,id) then return "neutral" end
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
		if q.cardAcquisitionRegion and q.battleCardRewardId and not q.cardAcquisitionPaused then byReward[q.battleCardRewardId] = q end
	end
	for cardId, route in A.Targets do
		local quest = quests.ById[route.id]
		if quest then byReward[cardId] = quest end
	end
	for bossId, cardId in cb.BOSS_CARD do
		local boss = bosses.ById[bossId]
		if boss and cb.def(cardId) then bossByCard[cardId] = boss end
	end
	for _, bracket in { "rare", "hero" } do
		for _, id in cb.POOLS[bracket] or {} do chance[id] = "확률 보상 후보 · 확정 의뢰 없음" end
	end
	local rows, indexes = {}, {}
	for _, group in { bc.Units, bc.Specials } do
		for id, d in group do
			if d.knowledge then continue end
			local fixed, boss = byReward[id], bossByCard[id]
			local grade = A.grade(d, boss, bc.collectionRarity and bc.collectionRarity(id)) or (cb.isBasicReward(id) and "basic")
			if not grade or indexes[id] then continue end
			local count = tonumber(owned[id]) or 0
			local status, questView
			if fixed then status, questView = A.questStatus(view, fixed.id, fixed) end
			local origin, note = "unresolved", "전투 정의 · 소장 획득처 미확인"
			if d.archiveOnly then
				origin, note = "archive", "기록 전용 · 획득 불가"
			elseif fixed then
				origin, note = "quest", fixed.name
			elseif boss then
				origin, note = "boss", boss.name .. " 이야기 · 서재 후일담"
			elseif A.PendingExactProof[id] then
				origin,note="unresolved","확인된 현지 이야기와 정확한 자료를 연결하는 중"
			elseif A.isNeutralBattle(bc,cb,id) or A.PausedTargets[id] then
				local paused=A.PausedTargets[id]
				local goals=view.cardAcquisition and view.cardAcquisition.goals
				local previous=paused and goals and goals[paused.id]
				origin,note="unresolved",if previous and previous.status=="paused" then "이전 목표 보존 · 정확한 이야기 준비 중" else "정확한 이야기 획득처 준비 중"
			elseif chance[id] then
				origin, note = "chance", chance[id]
			end
			indexes[id] = true
			table.insert(rows, {
				id = id, name = d.name, grade = grade, region = regionFor(id,d,bc,cb,fixed,boss),
				owned = count, source = origin, note = note, questId = origin == "quest" and fixed.id or nil,
				questStatus = status, progress = questView and questView.progress, doneSteps = questView and questView.cardSteps,
				choice=fixed and view.cardAcquisition and (view.cardAcquisition.storyChoices or {})[fixed.id],
				amount = fixed and fixed.amount, portId = fixed and fixed.portId or (boss and boss.portIds[1]),
				route = fixed and A.ByQuest[fixed.id],
				bossId = boss and boss.id, goal = fixed and fixed.cardAcquisitionGoal == true,
			})
		end
	end
	local shownLeaders = {}
	for _, f in bc.FactionOrder do
		if f == "lost" then continue end
		local fac = bc.Factions[f]
		for _, id in fac.leaders or {} do
			local d = bc.Leaders[id]
			if not d then continue end
			shownLeaders[id] = true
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
	for id, d in bc.Leaders do
		if not shownLeaders[id] then
			table.insert(rows,{id=id,name=d.name,grade="leader",region="shared",leader=true,source="archive",
				note="전투 상황 전용 · 수집 지도자가 아님",eligible=false,selected=false})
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

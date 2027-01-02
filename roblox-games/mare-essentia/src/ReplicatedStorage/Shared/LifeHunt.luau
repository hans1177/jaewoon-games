--!strict
-- [사냥 사격 2026-12-23 오너 "사냥은 총쏘기… 생활 콘텐츠도 시각적 게임이어야 돼"]
-- 항구 근처 사냥터: 지역마다 다른 짐승, 머스킷 사격. 서버가 등장 목록(토큰)을 정하고,
-- 끝날 때 보고된 명중을 등장 목록·시간으로 검증해 가죽·털·보급품만 준다.
local H = {}

-- 짐승: 자산 키, 이름, 행동(도망·돌진), 체력(몸통 명중 수), 크기(스터드), 전리품
H.Species = {
	deer = { key = "Animals/deer", name = "사슴", act = "flee", hp = 1, h = 4.2, speed = 15, loot = { leather = 1 }, food = 3 },
	boar = { key = "Animals/pig", name = "멧돼지", act = "charge", hp = 2, h = 3, speed = 13, loot = { leather = 1 }, food = 4 },
	wolf = { key = "Animals/wolf", name = "늑대", act = "charge", hp = 1, h = 3, speed = 17, loot = { fur = 1 }, food = 1 },
	bear = { key = "Animals/brown_bear", name = "불곰", act = "charge", hp = 3, h = 5.5, speed = 11, loot = { fur = 2 }, food = 6 },
	pheasant = { key = "Animals/pheasant", name = "꿩", act = "flee", hp = 1, h = 1.4, speed = 18, loot = {}, food = 2 },
	reindeer = { key = "Animals/reindeer", name = "순록", act = "flee", hp = 1, h = 4.5, speed = 14, loot = { leather = 2 }, food = 4 },
	moose = { key = "Animals/am_moose", name = "말코손바닥사슴", act = "flee", hp = 2, h = 6.5, speed = 12, loot = { leather = 2 }, food = 6 },
	fox = { key = "Animals/zoo_arctic_fox", name = "여우", act = "flee", hp = 1, h = 1.8, speed = 19, loot = { fur = 1 }, food = 0 },
	turkey = { key = "Animals/turkey", name = "칠면조", act = "flee", hp = 1, h = 2.2, speed = 14, loot = {}, food = 3 },
	jaguar = { key = "Animals/am_jaguar", name = "재규어", act = "charge", hp = 2, h = 3, speed = 18, loot = { fur = 2 }, food = 1 },
	leopard = { key = "Animals/leopard", name = "표범", act = "charge", hp = 2, h = 3, speed = 18, loot = { fur = 2 }, food = 1 },
	tiger = { key = "Animals/zoo_bengal_tiger", name = "호랑이", act = "charge", hp = 3, h = 3.6, speed = 16, loot = { fur = 3 }, food = 2 },
	buffalo = { key = "Animals/water_buffalo", name = "물소", act = "charge", hp = 3, h = 5, speed = 11, loot = { leather = 3 }, food = 7 },
	duck = { key = "Animals/muscovy_duck", name = "머스코비오리", act = "flee", hp = 1, h = 1.3, speed = 12, loot = {}, food = 2 }, -- 아메리카 토착
	wildduck = { key = "Animals/duck_v2", name = "청둥오리", act = "flee", hp = 1, h = 1.2, speed = 13, loot = {}, food = 2 },
	goose = { key = "Animals/goose", name = "기러기", act = "flee", hp = 1, h = 1.8, speed = 13, loot = {}, food = 3 },
	quail = { key = "Animals/quail", name = "자고새", act = "flee", hp = 1, h = 0.9, speed = 16, loot = {}, food = 1 },
	guineafowl = { key = "Animals/guinea_fowl", name = "뿔닭", act = "flee", hp = 1, h = 1.4, speed = 15, loot = {}, food = 2 },
	peafowl = { key = "Animals/zoo_peacock", name = "공작", act = "flee", hp = 1, h = 2.2, speed = 13, loot = {}, food = 2 },
	-- [2026-12-24 오너 "조류가 왜 그거밖에 없어? 희귀종 많잖아, 움직임 스피드 달라야"] 흔한 새·희귀 새·희귀 짐승 추가.
	-- flap: 날갯짓 빠르기(작은 새 빠름, 큰 새 느린 활공), climb: 솟는 속도. 보상 구조는 기존과 같다(새는 식량만).
	pigeon = { key = "Animals/pigeon", name = "산비둘기", act = "flee", hp = 1, h = 1.0, speed = 21, loot = {}, food = 1, flap = 1.9, climb = 11 },
	seaeagle = { key = "Animals/zoo_sea_eagle", name = "흰꼬리수리", act = "flee", hp = 1, h = 2.6, speed = 24, loot = {}, food = 1, flap = 0.7, climb = 6, rare = true },
	flamingo = { key = "Animals/zoo_flamingo", name = "홍학", act = "flee", hp = 1, h = 3.4, speed = 15, loot = {}, food = 2, flap = 1.0, climb = 5, rare = true },
	cflamingo = { key = "Animals/am_flamingo_carib", name = "카리브 홍학", act = "flee", hp = 1, h = 3.4, speed = 15, loot = {}, food = 2, flap = 1.0, climb = 5, rare = true },
	pelican = { key = "Animals/zoo_pelican", name = "사다새", act = "flee", hp = 1, h = 3.0, speed = 13, loot = {}, food = 2, flap = 0.6, climb = 4, rare = true },
	macaw = { key = "Animals/am_macaw", name = "금강앵무", act = "flee", hp = 1, h = 1.6, speed = 22, loot = {}, food = 0, flap = 1.7, climb = 10, rare = true },
	toucan = { key = "Animals/am_toucan", name = "큰부리새", act = "flee", hp = 1, h = 1.3, speed = 19, loot = {}, food = 0, flap = 1.8, climb = 9, rare = true },
	ostrich = { key = "Animals/zoo_ostrich", name = "타조", act = "flee", hp = 2, h = 6.8, speed = 27, loot = { leather = 1 }, food = 5, rare = true },
	lion = { key = "Animals/lion", name = "사자", act = "charge", hp = 3, h = 3.8, speed = 17, loot = { fur = 2 }, food = 2 },
	hyena = { key = "Animals/hyena", name = "하이에나", act = "charge", hp = 2, h = 2.8, speed = 19, loot = { fur = 1 }, food = 1 },
	cheetah = { key = "Animals/cheetah", name = "치타", act = "flee", hp = 1, h = 2.8, speed = 30, loot = { fur = 2 }, food = 1, rare = true },
	bison = { key = "Animals/am_bison", name = "아메리카들소", act = "charge", hp = 4, h = 5.8, speed = 12, loot = { leather = 3 }, food = 8 },
}

-- [고증 2026-12-23 #20742 생활 고증] 시작 항구는 1500~1700년 실제 서식에 맞춘 사냥터를 쓴다.
-- 멸절·미도입 짐승 제외(영국·네덜란드 불곰, 덴마크 야생 꿩, 남부 스웨덴 순록, 잔지바르 물소, 일본 호랑이·불곰, 신대륙 유라시아 멧돼지 등).
H.PortGrounds = {
	london = { "템스 근교 사냥터", { "deer", "wildduck", "pheasant", "goose", "pigeon" }, { "seaeagle" } },
	amsterdam = { "해안 사구", { "deer", "wildduck", "goose", "pigeon" }, { "seaeagle" } },
	copenhagen = { "셸란 숲과 습지", { "deer", "wildduck", "goose", "pigeon" }, { "wolf", "seaeagle" } },
	gothenburg = { "베스트예틀란드 숲", { "deer", "wildduck", "goose" }, { "moose", "wolf", "bear", "seaeagle" } },
	rouen = { "노르망디 숲", { "deer", "boar", "wildduck", "pheasant", "pigeon" }, { "wolf" } },
	lisbon = { "테주 강 숲", { "deer", "boar", "quail", "pigeon" }, { "wolf", "flamingo" } },
	seville = { "과달키비르 관목지", { "deer", "boar", "quail", "pigeon" }, { "wolf", "flamingo" } },
	venice = { "석호 습지", { "wildduck", "goose", "pigeon" }, { "boar", "flamingo", "pelican" } },
	istanbul = { "트라키아 숲", { "deer", "boar", "quail", "wildduck", "pigeon" }, { "wolf", "bear", "pelican" } },
	zanzibar = { "산호숲 덤불", { "guineafowl", "quail", "wildduck", "pigeon" }, { "leopard", "flamingo" } },
	calicut = { "서고츠 산림", { "deer", "boar", "peafowl", "pigeon" }, { "tiger", "leopard", "cheetah" } },
	canton = { "주장 강변 산림", { "deer", "boar", "pheasant", "pigeon" }, { "tiger", "leopard" } },
	busan = { "금정산 기슭", { "deer", "boar", "pheasant", "pigeon" }, { "tiger", "leopard", "seaeagle" } },
	nagasaki = { "규슈 산림", { "deer", "boar", "pheasant", "pigeon" }, { "wolf", "seaeagle" } },
	veracruz = { "해안 열대림", { "deer", "turkey", "duck" }, { "jaguar", "macaw", "toucan", "cflamingo" } },
}

-- 위도·경도로 사냥터 종류를 정한다 (흔한 짐승, 드문 맹수). 시작 항구는 위 표가 먼저.
function H.groundFor(lat: number, lon: number, portId: string?): (string, { string }, { string })
	local fixed: any = if portId then (H.PortGrounds :: any)[portId] else nil
	if fixed then return fixed[1], fixed[2], fixed[3] end
	if lon < -30 then
		if lat > 45 then return "북아메리카 숲", { "deer", "turkey", "duck" }, { "moose", "wolf", "bear", "bison" } end
		if lat < 25 then return "열대 밀림", { "turkey", "duck", "boar" }, { "jaguar", "macaw", "toucan" } end
		return "신대륙 숲", { "deer", "turkey", "duck" }, { "wolf", "bear", "bison" }
	end
	if lat > 63 then return "북쪽 툰드라 숲", { "reindeer", "fox", "wildduck" }, { "wolf", "bear" } end
	if lat > 56 then return "북쪽 침엽수림", { "deer", "wildduck", "goose" }, { "wolf", "moose" } end
	if lat > 35 and lon < 45 then return "유럽 숲", { "deer", "boar", "wildduck" }, { "wolf" } end
	if lon >= 45 and lon < 100 and lat < 30 then return "열대 초원", { "boar", "pheasant", "buffalo", "pigeon" }, { "tiger", "leopard", "cheetah" } end
	if lon >= 100 then return "동아시아 산림", { "deer", "pheasant", "boar" }, { "tiger", "bear" } end
	if lat < 15 then return "사바나", { "buffalo", "boar", "guineafowl" }, { "leopard", "lion", "hyena", "ostrich" } end
	return "산림", { "deer", "pheasant", "boar" }, { "wolf" }
end

H.DURATION = 75 -- 초
H.PER_DAY = 3
H.MIN_SECONDS_PER_KILL = 2.5

-- 등장 목록: 흔한 짐승 5마리 + 드문 맹수 1마리 (seed로 결정)
function H.spawnList(seed: number, common: { string }, rare: { string }): { string }
	local out = {}
	local x = seed % 2147483647
	local function nextInt(n: number): number
		x = (x * 48271) % 2147483647
		return (x % n) + 1
	end
	for _ = 1, 5 do table.insert(out, common[nextInt(#common)]) end
	-- 맹수는 매번 나오지 않는다 (약 40%). 맹수가 없는 사냥터는 흔한 짐승 한 마리 더.
	if #rare > 0 and nextInt(10) <= 4 then table.insert(out, rare[nextInt(#rare)]) else table.insert(out, common[nextInt(#common)]) end
	return out
end

-- 끝 보고 검증: kills = { {i = 등장 번호, head = bool} }. 같은 번호는 한 번만, 시간당 상한.
function H.validate(spawns: { string }, kills: any, elapsed: number): { { id: string, head: boolean } }
	local ok = {}
	if type(kills) ~= "table" or type(elapsed) ~= "number" then return ok end
	local used = {}
	local cap = math.floor(math.max(0, elapsed) / H.MIN_SECONDS_PER_KILL)
	for _, k in kills do
		if #ok >= cap then break end
		local i = type(k) == "table" and tonumber(k.i)
		if i and i == math.floor(i) and spawns[i] and not used[i] then
			used[i] = true
			table.insert(ok, { id = spawns[i], head = k.head == true })
		end
	end
	return ok
end

-- 전리품 합계: 머리 명중이면 가죽·털 +1(품질 좋음)
function H.loot(valid: { { id: string, head: boolean } }): ({ [string]: number }, number)
	local goods, food = {}, 0
	for _, k in valid do
		local sp: any = H.Species[k.id]
		if sp then
			for g, n in sp.loot do goods[g] = (goods[g] or 0) + (n :: number) + (if k.head then 1 else 0) end
			food += sp.food :: number
		end
	end
	return goods, food
end

return H

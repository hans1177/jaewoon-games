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
	duck = { key = "Animals/muscovy_duck", name = "오리", act = "flee", hp = 1, h = 1.3, speed = 12, loot = {}, food = 2 },
}

-- 위도·경도로 사냥터 종류를 정한다 (흔한 짐승, 드문 맹수)
function H.groundFor(lat: number, lon: number): (string, { string }, { string })
	if lon < -30 then
		if lat > 45 then return "북아메리카 숲", { "deer", "turkey", "duck" }, { "moose", "wolf", "bear" } end
		if lat < 25 then return "열대 밀림", { "turkey", "duck", "boar" }, { "jaguar" } end
		return "신대륙 숲", { "deer", "turkey", "duck" }, { "wolf", "bear" }
	end
	if lat > 56 then return "북쪽 침엽수림", { "reindeer", "deer", "fox" }, { "wolf", "bear", "moose" } end
	if lat > 35 and lon < 45 then return "유럽 숲", { "deer", "pheasant", "boar" }, { "wolf", "bear" } end
	if lon >= 45 and lon < 100 and lat < 30 then return "열대 초원", { "boar", "pheasant", "buffalo" }, { "tiger", "leopard" } end
	if lon >= 100 then return "동아시아 산림", { "deer", "pheasant", "boar" }, { "tiger", "bear" } end
	if lat < 15 then return "사바나", { "buffalo", "boar", "duck" }, { "leopard" } end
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
	table.insert(out, rare[nextInt(#rare)])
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

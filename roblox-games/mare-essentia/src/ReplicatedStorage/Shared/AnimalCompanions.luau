--!nonstrict
-- [동물 동료 1단계 2026-12-24 오너 "탐험 시 동료 동물(개 포함·맹수급·맹금류), 목축 품종 연구 후 전투 동행"]
-- 집 사육장(kennel) 단계 + 직접 사냥 기록으로 들인다. 같은 종 둘로 새끼를 얻어 능력치(힘·속도·감각·충성)를 개량한다.
-- 전투: 기존 탐험 동료 자동 지원 자리(JobSkills 역할)를 그대로 쓴다 — 개·맹수 = 무인(물기·기세), 맹금류 = 학자(정찰·급강하).
local Hunt = require(script.Parent.LifeHunt)
local A = {}

A.MAX = 8
A.STATS = { "power", "speed", "sense", "loyalty" }
A.STAT_NAMES = { power = "힘", speed = "속도", sense = "감각", loyalty = "충성" }

-- need: kennel(사육장 단계) / hunt(직접 사냥 총수) / birds(직접 잡은 새 수) / species(이 종을 직접 잡은 기록)
A.KINDS = {
	{ id = "hound", name = "사냥개", group = "dog", role = "warrior", kennel = 1, hunt = 8, base = { power = 4, speed = 6, sense = 7, loyalty = 7 },
		desc = "흔적을 쫓고 적의 발목을 문다. 사냥과 탐험의 오랜 짝.", names = { "브루노", "렉스", "발도", "세라", "토르" } },
	{ id = "mastiff", name = "마스티프", group = "dog", role = "warrior", kennel = 1, hunt = 20, base = { power = 8, speed = 4, sense = 5, loyalty = 8 },
		desc = "육중한 경비견. 적을 밀어붙이고 쓰러진 선원 곁을 지킨다.", names = { "볼드", "타이탄", "그레타", "모르스" } },
	{ id = "falcon", name = "송골매", group = "raptor", role = "scholar", kennel = 2, birds = 6, base = { power = 4, speed = 9, sense = 8, loyalty = 5 },
		desc = "하늘에서 숨은 적과 길을 찾는다. 귀족의 매사냥으로 이름난 새.", names = { "세이커", "바람", "루나", "아퀼라" } },
	{ id = "goshawk", name = "참매", group = "raptor", role = "scholar", kennel = 2, birds = 12, base = { power = 6, speed = 7, sense = 8, loyalty = 5 },
		desc = "숲속 사냥의 명수. 낮게 파고들어 적의 눈을 어지럽힌다.", names = { "해동청", "보라", "칼리", "페레" } },
	{ id = "eagle", name = "흰꼬리수리", group = "raptor", role = "scholar", kennel = 3, birds = 20, species = "seaeagle", base = { power = 8, speed = 7, sense = 9, loyalty = 4 },
		desc = "바다 위를 도는 큰 수리. 높은 곳에서 지형을 읽어 해도를 돕는다.", names = { "오딘", "하늘", "에르네" } },
	{ id = "wolfdog", name = "늑대개", group = "beast", role = "warrior", kennel = 3, hunt = 25, species = "wolf", base = { power = 8, speed = 7, sense = 7, loyalty = 4 },
		desc = "늑대 피가 섞인 북방의 개. 겁 없이 맹수와 맞선다.", names = { "펜리르", "스콜", "아르테" } },
	{ id = "cheetah", name = "사냥 치타", group = "beast", role = "warrior", kennel = 3, hunt = 30, species = "cheetah", base = { power = 7, speed = 10, sense = 7, loyalty = 3 },
		desc = "무굴·페르시아 궁정이 사냥에 데리고 다닌 치타. 눈 깜짝할 새 돌진한다.", names = { "바하두르", "시린", "자파르" } },
}
-- [품종 확장 2026-12-24 오너 "개 종류·맹수류 종류 여러 개, 품종별로 믹스"] 지역 품종은 그 문화권 항구에서만 들인다(region).
local MORE = {
	{ id = "greyhound", name = "그레이하운드", group = "dog", role = "warrior", kennel = 1, hunt = 10, region = { "north_sea" }, base = { power = 4, speed = 9, sense = 6, loyalty = 6 },
		desc = "잉글랜드의 시각 사냥개. 깊은 가슴과 긴 다리로 누구보다 빨리 달린다.", names = { "윈드", "애로", "릴리" } },
	{ id = "bloodhound", name = "블러드하운드", group = "dog", role = "warrior", kennel = 1, hunt = 10, region = { "atlantic_europe" }, base = { power = 5, speed = 4, sense = 10, loyalty = 7 },
		desc = "성 위베르 수도원의 후각 사냥개. 며칠 지난 흔적도 놓치지 않는다.", names = { "위베르", "노아", "뤼크" } },
	{ id = "pointer", name = "포인터", group = "dog", role = "warrior", kennel = 1, hunt = 12, region = { "atlantic_europe", "mediterranean" }, base = { power = 4, speed = 7, sense = 8, loyalty = 7 },
		desc = "사냥감을 찾으면 한 발을 든 채 꼼짝 않고 가리킨다.", names = { "펠로", "돈", "비타" } },
	{ id = "spaniel", name = "스패니얼", group = "dog", role = "warrior", kennel = 1, hunt = 8, region = { "atlantic_europe" }, base = { power = 4, speed = 6, sense = 7, loyalty = 9 },
		desc = "덤불을 헤치고 물가에서 새를 몰아내는 다정한 개.", names = { "로사", "핀", "벨라" } },
	{ id = "saluki", name = "살루키", group = "dog", role = "warrior", kennel = 1, hunt = 12, region = { "red_sea" }, base = { power = 4, speed = 9, sense = 8, loyalty = 6 },
		desc = "사막 유목민의 사냥개. 귀와 꼬리에 긴 장식털, 모래 위를 날듯 달린다.", names = { "파라", "자이드", "누르" } },
	{ id = "borzoi", name = "보르조이", group = "dog", role = "warrior", kennel = 2, hunt = 15, region = { "north_sea" }, base = { power = 6, speed = 8, sense = 6, loyalty = 6 },
		desc = "러시아 귀족의 늑대 사냥개. 길고 곱슬한 털과 긴 주둥이.", names = { "볼카", "미샤", "나타샤" } },
	{ id = "jindo", name = "진돗개", group = "dog", role = "warrior", kennel = 1, hunt = 10, region = { "east_asia" }, base = { power = 6, speed = 6, sense = 8, loyalty = 10 },
		desc = "조선 남쪽 섬의 사냥개. 영리하고 주인을 끝까지 따른다.", names = { "백구", "황구", "누렁이" } },
	{ id = "akita", name = "아키타", group = "dog", role = "warrior", kennel = 1, hunt = 12, region = { "east_asia" }, base = { power = 7, speed = 5, sense = 7, loyalty = 9 },
		desc = "일본 북쪽 산지의 큰 사냥개. 두꺼운 털로 눈 속에서도 곰을 쫓는다.", names = { "하치", "유키", "타로" } },
	{ id = "saker", name = "세이커매", group = "raptor", role = "scholar", kennel = 2, birds = 8, region = { "red_sea", "south_asia" }, base = { power = 5, speed = 8, sense = 8, loyalty = 6 },
		desc = "아라비아 매사냥의 주인공. 사막 위 낮게 날며 사냥감을 몰아붙인다.", names = { "사크르", "하리스", "알바" } },
	{ id = "sparrowhawk", name = "새매", group = "raptor", role = "scholar", kennel = 2, birds = 5, base = { power = 3, speed = 9, sense = 8, loyalty = 6 },
		desc = "작고 날쌘 매. 덤불 사이로 순식간에 방향을 바꾼다.", names = { "제비", "키티", "핀치" } },
	{ id = "gyrfalcon", name = "해동청", group = "raptor", role = "scholar", kennel = 3, birds = 18, region = { "east_asia" }, base = { power = 7, speed = 8, sense = 9, loyalty = 5 },
		desc = "조선이 귀하게 여긴 흰 매. 높은 하늘을 돌다 번개처럼 내리꽂는다.", names = { "보라매", "설매", "송골" } },
	{ id = "golden_eagle", name = "검독수리", group = "raptor", role = "scholar", kennel = 3, birds = 20, region = { "red_sea", "south_asia" }, base = { power = 9, speed = 6, sense = 8, loyalty = 4 },
		desc = "중앙아시아 초원의 독수리 사냥꾼이 기르던 큰 수리. 여우도 낚아챈다.", names = { "베르쿠트", "알탄", "카라" } },
	{ id = "caracal", name = "카라칼", group = "beast", role = "warrior", kennel = 3, hunt = 25, region = { "south_asia", "red_sea" }, base = { power = 6, speed = 8, sense = 8, loyalty = 4 },
		desc = "귀끝에 검은 술이 달린 사냥 고양이. 인도·페르시아 궁정이 새 사냥에 썼다.", names = { "시야", "라일라", "바바" } },
}
for _, k in MORE do table.insert(A.KINDS, k) end
-- 기존 7종(사냥개·마스티프·송골매·참매·흰꼬리수리·늑대개·치타)은 지역 제한 없음.
A.GROUP_NAMES = { dog = "개", raptor = "맹금류", beast = "맹수" }

-- [3D 모델 2026-12-25] 오너가 시안을 보고 승인해 등록한 품종(MareAssets/Animals/companion_<id>). 나머지는 이름만.
A.MODEL = { bloodhound = true, greyhound = true, saluki = true, borzoi = true, jindo = true, akita = true, mastiff = true, pointer = true, spaniel = true }
function A.modelAsset(kind: string): string?
	return if A.MODEL[kind] then "companion_" .. kind else nil
end

A.ById = {}
for _, k in A.KINDS do A.ById[k.id] = k end

function A.huntCounts(hunted: any)
	local total, birds = 0, 0
	for sp, n in (if type(hunted) == "table" then hunted else {}) do
		local d = Hunt.Species[sp]
		if d and type(n) == "number" then
			total += n
			if d.flap then birds += n end
		end
	end
	return total, birds
end

-- 들일 수 있는지: true 또는 false, 이유
function A.canAdopt(kind: any, kennel: number, hunted: any, culture: string?)
	if kind.region and not (culture and table.find(kind.region, culture)) then
		local CR = { north_sea = "북해·발트", atlantic_europe = "대서양 유럽", mediterranean = "지중해", red_sea = "아라비아·페르시아", south_asia = "인도", east_asia = "동아시아", southeast_asia = "동남아", west_africa = "서아프리카", east_africa = "동아프리카", americas = "신대륙" }
		local names = {}
		for _, r in kind.region do table.insert(names, CR[r] or r) end
		return false, table.concat(names, "·") .. " 항구에서만 들일 수 있어요"
	end
	if kennel < kind.kennel then return false, string.format("집 사육장 %d단계(%s)가 필요해요", kind.kennel, ({ "개집", "매 횃대", "맹수 우리" })[kind.kennel]) end
	local total, birds = A.huntCounts(hunted)
	if kind.hunt and total < kind.hunt then return false, string.format("직접 사냥 %d/%d", total, kind.hunt) end
	if kind.birds and birds < kind.birds then return false, string.format("직접 잡은 새 %d/%d", birds, kind.birds) end
	if kind.species and not (type(hunted) == "table" and (hunted[kind.species] or 0) > 0) then
		local d = Hunt.Species[kind.species]
		return false, string.format("%s을(를) 직접 사냥한 기록이 필요해요", d and d.name or kind.species)
	end
	return true, nil
end

local function clampStat(v) return math.clamp(math.floor(v + 0.5), 1, 10) end

-- 새끼 능력치: 부모 평균 ± 1 (seed 로 결정 — 서버가 day·순번으로 준다). 세대 +1, 최고 10.
function A.breed(a: any, b: any, seed: number)
	local x = math.floor(math.abs(seed)) % 2147483647 + 1
	local function nxt() x = (x * 48271) % 2147483647; return x / 2147483647 end
	local stats = {}
	for _, s in A.STATS do
		local avg = ((a.stats[s] or 5) + (b.stats[s] or 5)) / 2
		stats[s] = clampStat(avg + (math.floor(nxt() * 3) - 1) + (if nxt() < 0.15 then 1 else 0))
	end
	-- 믹스(다른 품종): 잡종 강세로 무작위 능력치 하나 +1, 대신 충성이 조금 불안정(-1)
	if a.kind and b.kind and a.kind ~= b.kind then
		local pick = A.STATS[1 + math.floor(nxt() * 3)] -- 힘·속도·감각 중 하나
		stats[pick] = math.min(10, stats[pick] + 1)
		stats.loyalty = math.max(1, stats.loyalty - 1)
	end
	return stats, math.max(a.gen or 1, b.gen or 1) + 1
end

function A.score(stats: any): number
	local t = 0
	for _, s in A.STATS do t += stats[s] or 0 end
	return t
end

-- 탐험 전투 동행 정보(기존 동료 자리 형식)
function A.breedName(animal: any): string
	local k = A.ById[animal.kind]
	local mix = animal.mix
	if type(mix) == "table" and A.ById[mix[1]] and A.ById[mix[2]] then
		local label = A.ById[mix[1]].name .. "×" .. A.ById[mix[2]].name
		return if (animal.gen or 1) >= 3 then label .. " 새 혈통" else label .. " 믹스"
	end
	return k and k.name or tostring(animal.kind)
end

function A.allyOf(animal: any)
	local k = A.ById[animal.kind]
	if not k then return nil end
	return { id = "animal:" .. animal.id, name = animal.name, displayName = animal.name .. "(" .. A.breedName(animal) .. ")", role = k.role, animal = true }
end

return A

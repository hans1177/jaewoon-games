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
function A.canAdopt(kind: any, kennel: number, hunted: any)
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
	return stats, math.max(a.gen or 1, b.gen or 1) + 1
end

function A.score(stats: any): number
	local t = 0
	for _, s in A.STATS do t += stats[s] or 0 end
	return t
end

-- 탐험 전투 동행 정보(기존 동료 자리 형식)
function A.allyOf(animal: any)
	local k = A.ById[animal.kind]
	if not k then return nil end
	return { id = "animal:" .. animal.id, name = animal.name, displayName = animal.name .. "(" .. k.name .. ")", role = k.role, animal = true }
end

return A

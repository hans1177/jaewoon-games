--!strict
-- 바다 전설: 항해 수기와 실제 항적을 이어 해상 보스와 조우한다.
-- 증기선은 엔진 소리 때문에 괴물을 자극한다 (steamRage 배율만큼 괴물이 더 세진다).

export type Boss = {
	id: string,
	name: string,
	summary: string,
	portIds: { string }, -- 수기를 찾고 조우할 수 있는 실제 해역 항구
	minBattleLevel: number,
	cooldownDays: number,
	hull: number,
	crew: number, -- 촉수/몸통 "병력" 수치 (백병전에서 쓰인다)
	cannons: number, -- 공격력 환산 (포 개수와 같은 방식)
	cannonMult: number,
	meleeMult: number,
	steamRage: number, -- 상대가 증기선이면 공격 배율에 곱한다
	skills: { string },
	rewardCoins: number,
	rewardFame: number,
	rewardXp: number,
	cardId: string, -- 첫 격파 시 도감 등록
}

local Bosses: { Boss } = {
	{
		id = "kraken",
		name = "크라켄",
		summary = "북해 깊은 곳에서 배를 끌어내린다는 거대 촉수 괴물. 증기선 엔진 소리에 날뛴다.",
		portIds = { "bergen", "copenhagen", "gothenburg", "edinburgh" },
		minBattleLevel = 8,
		cooldownDays = 30,
		hull = 428, -- 2026-11-28 ×1.5 (쉽게 안 죽게)
		crew = 72, -- ×1.3
		cannons = 16,
		cannonMult = 1,
		meleeMult = 1.2,
		steamRage = 1.2,
		skills = { "broadside", "grapeshot", "chain_shot", "cutlass_flurry", "repair" },
		rewardCoins = 1500,
		rewardFame = 60,
		rewardXp = 400,
		cardId = "myth_kraken",
	},
	{
		id = "sea_serpent",
		name = "바다뱀",
		summary = "대서양 먼 바다에서 목격담이 이어지는 긴 몸의 괴물. 빠르게 휘감아 배를 부순다.",
		portIds = { "london", "dublin", "bordeaux" },
		minBattleLevel = 5,
		cooldownDays = 20,
		hull = 382, -- 2026-11-28 ×1.5 (쉽게 안 죽게)
		crew = 64, -- ×1.3
		cannons = 14,
		cannonMult = 1,
		meleeMult = 1.1,
		steamRage = 1.1,
		skills = { "broadside", "ram", "cutlass_flurry", "rally" },
		rewardCoins = 900,
		rewardFame = 35,
		rewardXp = 260,
		cardId = "myth_sea_serpent",
	},
	{
		id = "siren",
		name = "세이렌",
		summary = "지중해 바위섬에서 노래로 뱃사람을 홀린다는 괴물. 홀리는 노래에 선원들이 흔들린다.",
		portIds = { "venice", "naples", "marseille", "genoa" },
		minBattleLevel = 6,
		cooldownDays = 25,
		hull = 345, -- 2026-11-28 ×1.5 (쉽게 안 죽게)
		crew = 60, -- ×1.3
		cannons = 13,
		cannonMult = 1,
		meleeMult = 1.15,
		steamRage = 1.0,
		skills = { "broadside", "chain_shot", "grapeshot", "cutlass_flurry", "rally" },
		rewardCoins = 1100,
		rewardFame = 45,
		rewardXp = 320,
		cardId = "myth_siren",
	},
	{
		id = "ghost_ship",
		name = "유령선",
		summary = "항해 중 안개 속에서 나타나는 떠도는 유령선. 항구에서는 만날 수 없고 바다에서만 나타난다.",
		portIds = {},
		minBattleLevel = 5,
		cooldownDays = 20,
		hull = 315, -- 2026-11-28 ×1.5 (쉽게 안 죽게)
		crew = 52, -- ×1.3
		cannons = 12,
		cannonMult = 1,
		meleeMult = 1.1,
		steamRage = 1.0,
		skills = { "broadside", "chain_shot", "pistol_volley", "cutlass_flurry", "repair" },
		rewardCoins = 900,
		rewardFame = 40,
		rewardXp = 280,
		cardId = "myth_dutchman",
	},
}

local ById: { [string]: Boss } = {}
for _, b in Bosses do
	ById[b.id] = b
end

-- Only these canonical direct northern passages can roll an at-sea Kraken sighting.
-- Unlike the journal circuit's ports, both endpoints must be on the same route.
local KrakenRoutes: { [string]: boolean } = {
	["bergen>copenhagen"] = true,
	["bergen>edinburgh"] = true,
	["bergen>gothenburg"] = true,
	["copenhagen>edinburgh"] = true,
	["copenhagen>gothenburg"] = true,
	["edinburgh>gothenburg"] = true,
}
table.freeze(KrakenRoutes)

local function isKrakenEncounterRoute(fromId: string, toId: string): boolean
	local key = if fromId < toId then fromId .. ">" .. toId else toId .. ">" .. fromId
	return KrakenRoutes[key] == true
end

-- 수기는 입항 해역과 실제 항적을 확인한다. 이야기에 별도 보상은 없다.
local Stories: { [string]: { title: string, region: string, clue: string, lead: string, ending: string, atSeaOnly: boolean? } } = {
	kraken = {
		title = "북해 아래의 손", region = "북해",
		clue = "북해 선창의 수기에는 닻줄보다 굵은 것이 선체를 감았다고 적혀 있다.",
		lead = "북해의 수기에 이름이 남은 항구로 항해해, 괴물이 배를 잡아챈 해역을 확인한다.",
		ending = "북해 항해일지의 마지막 장에 거대한 촉수가 물러난 항적을 남겼다.",
	},
	sea_serpent = {
		title = "수평선의 고리", region = "대서양",
		clue = "돌아오지 못한 상선들이 남긴 수기 여러 장에, 먼 물살을 가로지르는 한 줄의 흔적이 겹친다.",
		lead = "런던·더블린·보르도 해역을 직접 항해해 겹친 항적을 확인한다. 런던 양모를 보르도에 싣고 가는 상선이 지나던 길이다.",
		ending = "해도에 바다뱀과 맞닥뜨렸던 물길을 남겼다. 다음 선단은 그 흔적을 구별할 수 있을 것이다.",
	},
	siren = {
		title = "바위섬에서 들린 노래", region = "지중해",
		clue = "항해 수기의 노래 가사는 제각각이다. 가사를 빼고 읽으니 모두가 같은 바위섬을 기록했다.",
		lead = "베네치아·나폴리·마르세유·제노바 해역으로 항해해 노래가 들렸던 물길을 찾는다.",
		ending = "항해일지의 빈 오선 아래로 배가 돌아온 물길을 적었다. 노래는 더 이상 물길을 가리지 않는다.",
	},
	ghost_ship = {
		title = "항적 없는 돛", region = "항해 중 안개", atSeaOnly = true,
		clue = "한밤의 항해 수기에는 안개 밖으로 나오지 않는 돛이 적혀 있다. 항구 이름은 한 곳도 없다.",
		lead = "어느 항로든 항해 중 실제로 안개 속 유령선을 목격해야 한다. 항구에서는 나타나지 않는다.",
		ending = "안개가 걷히자 낯선 돛은 사라졌다. 이번에는 돌아온 배의 항해일지에 목격과 전투를 함께 남겼다.",
	},
}

-- 실시간 해전: 체력 단계별 예고 공격. 기존 보스의 체력/보상/스킬 수치는 유지한다.
local Patterns = {
	kraken = {
		{ name = "촉수 내려찍기", radius = 20, interval = 3.0, lead = 0.2 },
		{ name = "쌍촉수 강타", radius = 25, interval = 2.8, lead = 0.5 },
		{ name = "소용돌이", radius = 30, interval = 3.0, lead = 0 },
		{ name = "먹물 폭류", radius = 28, interval = 2.1, lead = 0.5 },
	},
	sea_serpent = {
		{ name = "꼬리 휘두르기", radius = 18, interval = 2.8, lead = 0.5 },
		{ name = "몸통 휘감기", radius = 24, interval = 2.8, lead = 0 },
		{ name = "잠수 돌격", radius = 20, interval = 2.5, lead = 1.4 },
		{ name = "연속 물기", radius = 18, interval = 1.8, lead = 1.0 },
	},
	siren = {
		{ name = "유혹의 파동", radius = 22, interval = 3.2, lead = 0 },
		{ name = "혼란의 노래", radius = 25, interval = 3.0, lead = 0.4 },
		{ name = "환영 파동", radius = 22, interval = 2.5, lead = -0.6 },
		{ name = "암초 파동", radius = 30, interval = 2.8, lead = 1.2 },
	},
	ghost_ship = {
		{ name = "유령 포격", radius = 20, interval = 2.8, lead = 0.9 },
		{ name = "망령의 일제사격", radius = 24, interval = 2.6, lead = 0.9 },
		{ name = "저주 포탄", radius = 26, interval = 2.4, lead = 0.4 },
		{ name = "저주 불꽃 일제사격", radius = 28, interval = 2.0, lead = 1.1 },
	},
}

local function phase(hullFraction: number): number
	if hullFraction <= 0.15 then return 4 end
	if hullFraction <= 0.40 then return 3 end
	if hullFraction <= 0.70 then return 2 end
	return 1
end

return { Bosses = Bosses, ById = ById, Stories = Stories, Patterns = Patterns, phase = phase, isKrakenEncounterRoute = isKrakenEncounterRoute }

--!strict
-- 신화 보스: 전설 속 바다 괴물. 일정 전투 레벨 이상에서 해당 해역 항구에서 도전할 수 있다.
-- 증기선은 엔진 소리 때문에 괴물을 자극한다 (steamRage 배율만큼 괴물이 더 세진다).

export type Boss = {
	id: string,
	name: string,
	summary: string,
	portIds: { string }, -- 도전 가능한 항구 (그 해역을 지나는 곳)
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

return { Bosses = Bosses, ById = ById, Patterns = Patterns, phase = phase }

--!nonstrict
-- [요리 개발 2026-12-24 오너 "기본 레시피에서 자기가 믹스해 개발 · 연출은 가볍게 · 희귀 사냥은 특별 레시피·도감 · 반응 실패"]
-- 기본 레시피(주점 조리법 15종)를 뼈대로 '재료 바꾸기 / 하나 더하기 / 조리법 바꾸기' 한 가지씩만 해서 새 요리를 개발한다.
-- 판정은 재료 성분 태그 표 하나로 끝난다(성공 별 1~3 / 실패 사유). 재료는 소모하지 않는다(경제 불변) — 보유·직접 생산한 재료만 쓸 수 있다.
local Hunt = require(script.Parent.LifeHunt)
local R = {}

R.MAX_BOOK = 300

-- 상품 재료 → 성분 태그
R.TAGS = {
	fish = { "umami", "salty" }, milk = { "dairy" }, cheese = { "dairy", "salty", "fat" }, salt = { "salty" },
	olive_oil = { "fat", "aroma" }, wine = { "sour", "aroma" }, beer = { "bitter", "sour" }, saffron = { "aroma" },
	rice = { "starch" }, maize = { "starch", "sweet" }, potato = { "starch" }, cocoa = { "bitter", "sweet" },
	pepper = { "spicy" }, cloves = { "spicy", "aroma" }, nutmeg = { "aroma", "spicy" }, cinnamon = { "sweet", "aroma" },
	spice = { "spicy", "aroma" }, vanilla = { "sweet", "aroma" }, sugar = { "sweet" }, apple = { "sweet", "sour" },
	raisins = { "sweet" }, dates = { "sweet" }, tea = { "bitter", "aroma" }, coffee = { "bitter" }, ginseng = { "bitter", "aroma" },
	pearl_shell = nil,
}

-- 사냥 고기(직접 잡은 종만). 관상용 새·맹수는 요리하지 않고 '사냥 기록'으로만 남긴다.
R.NO_COOK = { tiger = true, leopard = true, jaguar = true, cheetah = true, wolf = true, fox = true, peafowl = true, flamingo = true, cflamingo = true, macaw = true, toucan = true, seaeagle = true, pelican = true }
-- 귀한 사냥감 → 특별 레시피(그 고기가 들어가야만 열린다)
R.SPECIAL = {
	bear = { name = "불곰 꿀 스튜", method = "boil" },
	moose = { name = "말코손바닥사슴 훈제 등심", method = "smoke" },
	bison = { name = "들소 혹살 화덕 구이", method = "roast" },
	buffalo = { name = "물소 향신료 스튜", method = "boil" },
	reindeer = { name = "순록 훈제 육포", method = "smoke" },
}
R.TROPHY = { tiger = true, leopard = true, jaguar = true, cheetah = true, wolf = true, bear = true, moose = true, bison = true, buffalo = true,
	flamingo = true, cflamingo = true, macaw = true, toucan = true, seaeagle = true, pelican = true, peafowl = true }

function R.gameTags(sp: string)
	local d = Hunt.Species[sp]
	if not d then return nil end
	if d.flap then return { "meat" } end -- 새고기
	return { "meat", "fat" }
end

function R.ingName(id: string, goods: any): string
	local sp = string.match(id, "^game:(.+)$")
	if sp then local d = Hunt.Species[sp]; return (d and d.name or sp) .. "고기" end
	local g = goods and goods[id]
	return g and g.name or id
end

function R.tagsOf(id: string)
	local sp = string.match(id, "^game:(.+)$")
	if sp then return if R.NO_COOK[sp] then nil else R.gameTags(sp) end
	return R.TAGS[id]
end

R.METHODS = {
	{ id = "boil", name = "끓이기", noun = "스튜", kitchen = 0 },
	{ id = "roast", name = "굽기", noun = "구이", kitchen = 0 },
	{ id = "smoke", name = "훈제", noun = "훈제", kitchen = 1 },
	{ id = "cure", name = "절이기", noun = "절임", kitchen = 2 },
	{ id = "ferment", name = "발효", noun = "발효 요리", kitchen = 3 },
}
R.MethodById = {}
for _, m in R.METHODS do R.MethodById[m.id] = m end

-- 기본 레시피(주점 조리법과 같은 뼈대). 치즈 우유 수프는 처음부터 누구나 쓸 수 있다.
R.BASES = {
	{ port = "amsterdam", name = "치즈 우유 수프", ings = { "milk", "cheese" }, method = "boil", starter = true },
	{ port = "london", name = "우유 생선 스튜", ings = { "fish", "milk" }, method = "boil" },
	{ port = "lisbon", name = "올리브유 소금 생선", ings = { "salt", "fish", "olive_oil" }, method = "roast" },
	{ port = "venice", name = "석호 생선 국물", ings = { "olive_oil", "fish" }, method = "boil" },
	{ port = "istanbul", name = "사프란 쌀밥", ings = { "saffron", "rice" }, method = "boil" },
	{ port = "busan", name = "생선 쌀죽", ings = { "rice", "fish" }, method = "boil" },
	{ port = "nagasaki", name = "소금 생선 주먹밥", ings = { "rice", "fish", "salt" }, method = "boil" },
	{ port = "rouen", name = "포도주 생선 냄비", ings = { "wine", "fish", "salt" }, method = "boil" },
	{ port = "copenhagen", name = "소금 절인 청어", ings = { "fish", "salt" }, method = "cure" },
	{ port = "gothenburg", name = "소금 절인 생선", ings = { "fish", "salt" }, method = "cure" },
	{ port = "zanzibar", name = "생선 쌀밥", ings = { "fish", "rice" }, method = "boil" },
	{ port = "calicut", name = "후추 생선 커리", ings = { "pepper", "fish", "rice" }, method = "boil" },
	{ port = "veracruz", name = "옥수수 타말과 카카오 음료", ings = { "maize", "cocoa" }, method = "boil" },
	{ port = "canton", name = "생선 찜과 쌀밥", ings = { "fish", "rice" }, method = "boil" },
	{ port = "seville", name = "올리브 포도주 생선", ings = { "olive_oil", "wine", "fish" }, method = "roast" },
}
R.BaseByKey = {}
for _, b in R.BASES do b.key = "base:" .. b.port; R.BaseByKey[b.key] = b end

function R.keyOf(ings: { string }, method: string): string
	local c = table.clone(ings)
	table.sort(c)
	return table.concat(c, "+") .. "|" .. method
end

function R.maxIngs(kitchen: number): number
	return if kitchen >= 2 then 5 else 4
end

-- 판정: 성공이면 true, 별(1~3), 한 줄 평 / 실패면 false, 실패 종류, 사유
function R.evaluate(ings: { string }, method: string)
	local count: { [string]: number } = {}
	local hasSolid = false
	for _, id in ings do
		local tags = R.tagsOf(id)
		if not tags then return false, "unknown", "요리에 쓸 수 없는 재료예요." end
		for _, t in tags do count[t] = (count[t] or 0) + 1 end
		for _, t in tags do if t ~= "dairy" and t ~= "sour" then hasSolid = true end end
	end
	local function n(t) return count[t] or 0 end
	-- 상극
	if n("dairy") > 0 and n("sour") > 0 then return false, "clash", "우유가 몽글몽글 갈라졌다. 신맛과 우유는 상극이다." end
	-- 과다
	if n("salty") >= 3 then return false, "excess", "너무 짜서 한 숟갈도 못 먹겠다." end
	if n("spicy") >= 3 then return false, "excess", "혀가 타 버렸다. 매운 재료가 너무 많다." end
	if n("bitter") >= 2 then return false, "excess", "써서 뱉었다. 쓴 재료가 겹쳤다." end
	-- 조리법 실수
	if (method == "roast" or method == "smoke") and not hasSolid then return false, "method", "우유를 구우려다 냄비가 새까맣게 탔다." end
	if method == "cure" and n("salty") == 0 then return false, "method", "소금 없이 절였더니 상해 버렸다." end
	if method == "ferment" and n("meat") > 0 and n("salty") == 0 then return false, "method", "소금 없이 고기를 발효시켰더니 썩은 냄새가 진동한다." end
	-- 궁합 점수
	local score = 0
	local pairs_ = { { "umami", "salty" }, { "fat", "aroma" }, { "sweet", "spicy" }, { "meat", "fat" }, { "starch", "umami" }, { "meat", "aroma" }, { "meat", "salty" }, { "sweet", "sour" }, { "starch", "dairy" } }
	for _, p in pairs_ do if n(p[1]) > 0 and n(p[2]) > 0 then score += 1 end end
	if method == "smoke" and n("meat") + n("umami") > 0 then score += 1 end
	if method == "cure" and n("umami") + n("meat") > 0 then score += 1 end
	local stars = if score >= 4 then 3 elseif score >= 2 then 2 else 1
	local lines = { "먹을 만하다. 조금 더 다듬으면 좋겠다.", "맛이 고르게 어울린다. 손님들이 좋아하겠다.", "한입에 눈이 커졌다. 걸작이다!" }
	return true, stars, lines[stars]
end

-- 이름: (특별 레시피) 또는 [바뀐 재료] + [주재료] + [조리법 이름]
function R.nameFor(ings: { string }, method: string, accent: string?, goods: any): string
	for _, id in ings do
		local sp = string.match(id, "^game:(.+)$")
		if sp and R.SPECIAL[sp] then return R.SPECIAL[sp].name end
	end
	local main
	for _, id in ings do if string.sub(id, 1, 5) == "game:" then main = id break end end
	if not main then for _, id in ings do if id == "fish" then main = id break end end end
	main = main or ings[1]
	local m = R.MethodById[method]
	local parts = {}
	if accent and accent ~= main then table.insert(parts, R.ingName(accent, goods)) end
	table.insert(parts, R.ingName(main, goods))
	table.insert(parts, m and m.noun or "요리")
	return table.concat(parts, " ")
end

-- 뼈대 + 변형 하나 → 새 재료 목록, 조리법, 강조 재료
function R.apply(baseIngs: { string }, baseMethod: string, op: string, slot: number?, ing: string?, method: string?)
	local ings = table.clone(baseIngs)
	if op == "swap" then
		if type(slot) ~= "number" or not ings[slot] or type(ing) ~= "string" then return nil end
		if table.find(ings, ing) then return nil end
		ings[slot] = ing
		return ings, baseMethod, ing
	elseif op == "add" then
		if type(ing) ~= "string" or table.find(ings, ing) then return nil end
		table.insert(ings, ing)
		return ings, baseMethod, ing
	elseif op == "method" then
		if type(method) ~= "string" or not R.MethodById[method] or method == baseMethod then return nil end
		return ings, method, nil
	end
	return nil
end

function R.isRareGame(ings: { string }): string?
	for _, id in ings do
		local sp = string.match(id, "^game:(.+)$")
		if sp and R.SPECIAL[sp] then return sp end
	end
	return nil
end

-- 숨은 전설 레시피(실존 요리). 소문 힌트만 보여 주고, 조합을 맞히면 '전설의 레시피 발견'.
R.LEGENDS = {
	{ id = "garum", name = "가룸", ings = { "fish", "salt" }, method = "ferment", rumor = "로마 사람들은 생선을 소금과 함께 햇볕 아래 오래 두어 귀한 소스를 얻었다지." },
	{ id = "hippocras", name = "히포크라스", ings = { "wine", "cinnamon", "sugar" }, method = "boil", rumor = "중세 귀족의 잔치에는 달고 향긋한 붉은 술이 데워져 나왔다." },
	{ id = "bouillabaisse", name = "부야베스", ings = { "fish", "olive_oil", "saffron" }, method = "boil", rumor = "마르세유 어부들은 팔다 남은 생선을 금빛 향신료와 기름에 끓였다." },
	{ id = "pilaf", name = "필라프", ings = { "rice", "saffron", "raisins" }, method = "boil", rumor = "오스만 궁정의 밥은 노란빛에 말린 과일이 박혀 있었다." },
	{ id = "pemmican", name = "페미컨", ings = { "game:bison", "raisins" }, method = "smoke", rumor = "대평원 사람들은 들소 고기를 말려 열매와 섞어 겨울을 났다." },
}
R.LegendByKey = {}
for _, l in R.LEGENDS do l.key = R.keyOf(l.ings, l.method); R.LegendByKey[l.key] = l end
function R.legendFor(key: string)
	return R.LegendByKey[key]
end

-- 항구 입맛(문화권 → 좋아하는 성분). 맞으면 '현지인이 반했다' 별 +1(최대 3).
R.PALATE = {
	north_sea = { "salty", "umami" }, atlantic_europe = { "fat", "salty" }, mediterranean = { "aroma", "fat" },
	red_sea = { "sweet", "aroma" }, west_africa = { "spicy", "starch" }, east_africa = { "spicy", "sweet" },
	south_asia = { "spicy", "aroma" }, southeast_asia = { "spicy", "sour" }, east_asia = { "starch", "umami" }, americas = { "sweet", "starch" },
}
function R.palateHit(ings: { string }, culture: string?): boolean
	local want = culture and R.PALATE[culture]
	if not want then return false end
	local have = {}
	for _, id in ings do for _, t in (R.tagsOf(id) or {}) do have[t] = true end end
	return have[want[1]] == true and have[want[2]] == true
end

return R

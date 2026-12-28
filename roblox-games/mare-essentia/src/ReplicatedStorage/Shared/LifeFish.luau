--!strict
-- [조업 갑판 미니게임 2026-12-23 오너 "조업은 배 화면 해상전투와 다르게 연출"]
-- 부두 어선을 타고 나가 그물을 던져 물고기 떼를 잡는다. 서버가 물고기 떼 목록(토큰)을 정하고,
-- 끝날 때 보고된 그물질을 목록·시간으로 검증해 생선(fish)과 지역 귀한 해산물만 준다.
local F = {}

F.DURATION = 80
F.PER_DAY = 3
F.MIN_SECONDS_PER_HAUL = 4

-- 바다 종류: 이름, 흔한 어종(표시용), 귀한 해산물(교역품 id)과 확률(%)
function F.seaFor(lat: number, lon: number): (string, { string }, string?, number)
	local absLat = math.abs(lat)
	if lat > 50 and lon > 5 and lon < 32 then return "발트·북해 어장", { "청어", "대구", "연어" }, "amber", 12 end
	if lat > 45 then return "북대서양 어장", { "대구", "청어", "고등어" }, nil, 0 end
	if lat > 30 and lon > -10 and lon < 40 then return "지중해 연안", { "정어리", "참치", "도미" }, "coral", 10 end
	if absLat < 25 and lon > 35 and lon < 100 then return "인도양 산호초", { "참치", "만새기", "농어" }, "ambergris", 6 end
	if absLat < 25 then return "열대 바다", { "만새기", "참치", "도미" }, "coral", 10 end
	if lon > 100 then return "동아시아 연안", { "조기", "고등어", "가다랑어" }, nil, 0 end
	return "연안 어장", { "고등어", "정어리", "대구" }, nil, 0
end

-- Registered presentation keys only. This does not identify a catch species or award a card.
local VisualKeys: { [string]: string } = {
	["청어"]="Animals/zoo_herring", ["대구"]="Animals/zoo_cod", ["고등어"]="Animals/zoo_mackerel",
	["연어"]="Animals/zoo_salmon", ["참치"]="Animals/zoo_tuna", ["만새기"]="Animals/zoo_mahi",
	["황새치"]="Animals/zoo_swordfish", ["날치"]="Animals/zoo_flying_fish",
	-- 같은 과(科) 등록 모델로 표시: 정어리=청어과, 가다랑어=다랑어족. 카드에는 "어종 예시"로만 표기.
	["정어리"]="Animals/zoo_herring", ["가다랑어"]="Animals/zoo_tuna",
	-- 로블록스 AI 부족분 자동 제작 대기(assets-wanted.json). 승인 전에는 표시 안 함.
	["도미"]="Animals/zoo_sea_bream", ["농어"]="Animals/zoo_sea_bass", ["조기"]="Animals/zoo_yellow_croaker",
}
function F.visualKind(kinds: { string }, index: number): (string, string?)
	if #kinds == 0 then return "생선", nil end
	local name = kinds[((index - 1) % #kinds) + 1]
	return name, VisualKeys[name]
end

-- 물고기 떼: 6무리, 무리마다 크기(마리 수) 2~4
function F.schools(seed: number): { number }
	local x = seed % 2147483647
	local out = {}
	for _ = 1, 6 do
		x = (x * 48271) % 2147483647
		table.insert(out, 2 + (x % 3))
	end
	return out
end

-- 끝 보고 검증: hauls = { {i = 무리 번호, q = 1(완벽) 또는 0.5} }. 같은 무리 한 번만, 시간당 상한.
function F.validate(schools: { number }, hauls: any, elapsed: number): (number, number)
	if type(hauls) ~= "table" or type(elapsed) ~= "number" then return 0, 0 end
	local used, fish, count = {}, 0, 0
	local cap = math.floor(math.max(0, elapsed) / F.MIN_SECONDS_PER_HAUL)
	for _, h in hauls do
		if count >= cap then break end
		local i = type(h) == "table" and tonumber(h.i)
		if i and i == math.floor(i) and schools[i] and not used[i] then
			used[i] = true
			count += 1
			local q = if type(h) == "table" and h.q == 1 then 1 else 0.5
			fish += math.max(1, math.floor(schools[i] * q + 0.5))
		end
	end
	return fish, count
end

return F

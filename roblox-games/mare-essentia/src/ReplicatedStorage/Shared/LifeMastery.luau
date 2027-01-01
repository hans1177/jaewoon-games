--!nonstrict
-- [생활 숙련 2026-12-24 오너 "생활 파고들기"] 직접 한 생활 활동 누적(stats.life)으로 분야별 칭호를 정한다. 새 저장 없음.
-- 견습 → 숙련 → 장인 → 명장. 미니게임 품질 연출의 기본 등급에 반영한다(보상·수확량 불변).
local M = {}

M.FIELDS = {
	{ id = "hunt", name = "사냥" },
	{ id = "catch", name = "조업" },
	{ id = "harvest", name = "농사·목장·과수" },
	{ id = "craft", name = "공방" },
	{ id = "cook", name = "요리" },
}
M.RANKS = {
	{ need = 0, name = "견습" },
	{ need = 20, name = "숙련" },
	{ need = 60, name = "장인" },
	{ need = 150, name = "명장" },
}

function M.rankOf(count: number)
	local idx = 1
	for i, r in M.RANKS do if count >= r.need then idx = i end end
	local nextR = M.RANKS[idx + 1]
	return idx, M.RANKS[idx].name, if nextR then nextR.need else nil
end

-- 미니게임 품질 하한: 장인 이상이면 '상품' 보장, 명장이면 실수 없을 때 '최상품' 쉬워짐
function M.gradeFloor(rankIdx: number): number
	return if rankIdx >= 3 then 2 else 1
end

function M.summary(stats: any)
	local out = {}
	local life = type(stats) == "table" and stats.life or {}
	for _, f in M.FIELDS do
		local row = type(life) == "table" and life[f.id]
		local n = if type(row) == "table" then (row["*"] or 0) else 0
		local idx, name, nextNeed = M.rankOf(n)
		table.insert(out, { id = f.id, name = f.name, count = n, rank = idx, rankName = name, nextNeed = nextNeed })
	end
	return out
end

return M

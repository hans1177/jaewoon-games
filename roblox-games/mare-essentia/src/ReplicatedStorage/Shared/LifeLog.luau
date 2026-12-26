--!strict
-- [생활 콘텐츠 기록 2026-12-23 오너 "조업 사냥 등 생활 콘텐츠 퀘스트 연결·인과관계 부족"]
-- 직접 한 생활 활동(사냥·잡기·수확·제작)으로 실제 화물칸에 들어온 물건만 센다. 시장에서 산 물건은 세지 않는다.
-- state.stats.life[kind][goodId] = 누적 개수, ["*"] = 그 종류 전체.
local L = {}

L.KINDS = { hunt = true, catch = true, harvest = true, craft = true, cook = true }

function L.record(stats: any, kind: string, goodId: string, units: number)
	if type(stats) ~= "table" or not L.KINDS[kind] or type(goodId) ~= "string" or type(units) ~= "number" or units <= 0 then return end
	stats.life = stats.life or {}
	local row = stats.life[kind] or {}
	stats.life[kind] = row
	row[goodId] = (row[goodId] or 0) + math.floor(units)
	row["*"] = (row["*"] or 0) + math.floor(units)
end

function L.count(stats: any, kind: string, goodId: string?): number
	local row = type(stats) == "table" and stats.life and stats.life[kind]
	if type(row) ~= "table" then return 0 end
	return row[goodId or "*"] or 0
end

-- 서버 행동 이름 → 생활 종류. 결과 화물 증가분을 이 종류로 기록한다.
function L.kindForAction(action: string, farm: boolean, workshop: boolean, capture: boolean): string?
	if farm then return "harvest" end
	if workshop then return "craft" end
	if capture then return "catch" end
	if string.sub(action, 1, 8) == "LandHunt" then return "hunt" end
	if string.sub(action, 1, 8) == "DeckFish" then return "catch" end
	return nil
end

-- 행동 전후 화물 비교 → 늘어난 물건만 기록.
function L.recordCargoGain(stats: any, kind: string, before: { [string]: number }, after: { [string]: number })
	for goodId, qty in after do
		local gain = (tonumber(qty) or 0) - (tonumber(before[goodId]) or 0)
		if gain > 0 then L.record(stats, kind, goodId, gain) end
	end
end

return L

-- tts_budget.test.luau · 음성 예산(바이브 엔진 v6 사운드): 이야기책 음성 조각이 300자 한도 아래이고,
-- 읽는 속도(초당 약 6자)로 보면 1분 요청 수가 혼자 플레이 한도(1+6=7회/분) 아래인지.
local N = require("./Shared/StoryNovel")
local SC = require("./Shared/StoryChapters")
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else failed += 1; print("FAIL: " .. name .. (detail and (" -> " .. tostring(detail)) or "")) end
end
local worstRate, longest, totalChunks = 0, 0, 0
for _, ch in SC.Chapters do
	local parts = {}
	for i, q in SC.Quests do
		if q.chapter == ch.title then
			local h = SC.Hand[q.id] or {}
			for _, para in N.questScene(q, i, { port = q.portId, good = q.goodId, captain = "한스", hook = h[1], ending = h[2], last = false }) do
				table.insert(parts, para.text)
			end
		end
	end
	local plain = table.concat(parts, "\n\n")
	local chunks = N.speechChunks(plain)
	totalChunks += #chunks
	local chars = 0
	for _, c in chunks do
		chars += utf8.len(c.text) or #c.text
		longest = math.max(longest, utf8.len(c.text) or #c.text)
	end
	local minutes = chars / 6 / 60
	local perMin = #chunks / math.max(0.1, minutes)
	worstRate = math.max(worstRate, perMin)
end
print(string.format("음성 예산: 조각 %d개 · 가장 긴 조각 %d자 · 가장 바쁜 장 1분 %.1f회 요청", totalChunks, longest, worstRate))
check("음성 조각은 300자 한도 아래", longest <= 300, longest)
check("1분 요청 수가 혼자 플레이 한도(7회) 아래", worstRate <= 7, worstRate)
print(string.format("음성 예산 테스트: 통과 %d, 실패 %d", passed, failed))
if failed > 0 then error("음성 예산 테스트 실패") end

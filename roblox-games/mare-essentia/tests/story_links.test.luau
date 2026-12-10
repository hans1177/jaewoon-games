-- story_links.test.luau · 이야기 연결 검사(바이브 엔진 v6 스토리): 메인 퀘스트 장 사이 연결·선택지 결과·사연·인물 이름
local SC = require("./Shared/StoryChapters")
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else failed += 1; print("FAIL: " .. name .. (detail and (" -> " .. tostring(detail)) or "")) end
end
local byId = {}
for _, q in SC.Quests do byId[q.id] = q end
local broken, noHand, badKind, noChoice = {}, {}, {}, {}
for _, q in SC.Quests do
	for _, ref in (if type(q.after) == "string" then { q.after } else q.after or {}) do
		if not byId[ref] then table.insert(broken, q.id .. "→" .. ref) end
	end
	for _, ref in q.afterAny or {} do
		if not byId[ref] then table.insert(broken, q.id .. "→" .. ref) end
	end
	local h = SC.Hand[q.id]
	if not (h and type(h[1]) == "string" and #h[1] > 20 and type(h[2]) == "string" and #h[2] > 20) then table.insert(noHand, q.id) end
	if q.kind == "deliver" and not (q.goodId and q.portId and q.amount) then table.insert(badKind, q.id) end
	if q.kind == "discover_card" and not (q.cardId and q.exploreSite) then table.insert(badKind, q.id) end
	if q.kind == "war_clear" and not q.warId then table.insert(badKind, q.id) end
	if q.kind == "choice" then
		local ok = type(q.choices) == "table" and #q.choices >= 2
		for _, c in q.choices or {} do
			if not (c.label and c.label ~= "" and c.value ~= nil) then ok = false end
		end
		if not ok then table.insert(noChoice, q.id) end
	end
end
check("앞뒤 연결이 모두 있는 퀘스트를 가리킨다", #broken == 0, table.concat(broken, ", "))
check("모든 퀘스트에 사연(시작·결말)", #noHand == 0, table.concat(noHand, ", "))
check("퀘스트 종류별 필요한 값", #badKind == 0, table.concat(badKind, ", "))
check("선택 퀘스트는 선택지 2개 이상·이름·값", #noChoice == 0, table.concat(noChoice, ", "))
-- 장: 첫·마지막 퀘스트가 실제로 있고 그 장 이름을 쓴다
for _, ch in SC.Chapters do
	check(ch.id .. " 첫 퀘스트", byId[ch.first] ~= nil and byId[ch.first].chapter == ch.title, ch.first)
	for _, last in ch.last do
		check(ch.id .. " 마지막 퀘스트 " .. last, byId[last] ~= nil and byId[last].chapter == ch.title)
	end
end
-- 인물 이름 오타: 한 글자만 다른 이름 쌍
local names = {}
for _, q in SC.Quests do
	if q.speaker then names[q.speaker] = (names[q.speaker] or 0) + 1 end
end
local function chars(s)
	local t = {}
	for _, c in utf8.codes(s) do table.insert(t, c) end
	return t
end
local typos = {}
local list = {}
for n in names do table.insert(list, n) end
table.sort(list)
for i = 1, #list do
	for j = i + 1, #list do
		local a, b = chars(list[i]), chars(list[j])
		if #a == #b and #a >= 2 then
			local diff = 0
			for k = 1, #a do if a[k] ~= b[k] then diff += 1 end end
			if diff == 1 then table.insert(typos, list[i] .. "/" .. list[j]) end
		end
	end
end
check("인물 이름 한 글자 차이(오타 의심) 없음", #typos == 0, table.concat(typos, ", "))
print(string.format("이야기 연결 테스트: 통과 %d, 실패 %d (퀘스트 %d · 장 %d · 인물 %d)", passed, failed, #SC.Quests, #SC.Chapters, #list))
if failed > 0 then error("이야기 연결 테스트 실패") end

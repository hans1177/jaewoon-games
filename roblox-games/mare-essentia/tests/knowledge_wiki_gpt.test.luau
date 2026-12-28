-- [백과 채우기 검사] KnowledgeWikiGpt 항목이 지시서 형식을 지키는지 확인한다. 실패하면 빠른 검사가 멈춘다.
local Gpt = require("./Shared/KnowledgeWikiGpt")
local Expansion = require("./Shared/KnowledgeQuizExpansion")
local Cards = require("./Shared/KnowledgeCards")
local fail, pass = 0, 0
local function check(ok, msg) if ok then pass += 1 else fail += 1; print("실패: " .. msg) end end
local REQUIRED = { "개요", "역사", "대항해시대 속 의미", "교역과 생활" }
local function len(s) return utf8.len(s) or #s end
local handWritten = {}
do
	-- KnowledgeWiki 본표(직접 쓴 항목)와 확장에 있는 id 는 GPT 표에 넣지 않는다
	for id in Expansion do handWritten[id] = true end
	-- 본표에 이미 있으면 Wiki[id] 는 GPT 항목이 아닌 다른 값이다
	for id, e in Gpt do if Cards.Wiki[id] ~= e then handWritten[id] = true end end
end
for id, e in Gpt do
	local tag = "[" .. tostring(id) .. "] "
	check(Cards.ById[id] ~= nil, tag .. "없는 카드 id")
	check(not handWritten[id], tag .. "이미 해설이 있는 카드")
	check(type(e.topic) == "string", tag .. "topic(영문 위키 제목) 필요")
	check(type(e.summary) == "string" and len(e.summary) >= 20 and len(e.summary) <= 90, tag .. "summary 20~90자")
	local secs = e.sections
	check(type(secs) == "table" and #secs >= 4 and #secs <= 6, tag .. "sections 4~6개")
	if type(secs) == "table" then
		for i, t in REQUIRED do check(secs[i] and secs[i].title == t, tag .. i .. "번째 섹션 제목은 '" .. t .. "'") end
		for i, s in secs do
			local b = type(s) == "table" and s.body or ""
			check(type(b) == "string" and len(b) >= 120 and len(b) <= 700, tag .. "섹션" .. i .. " 본문 120~700자")
			check(not string.find(b, "http", 1, true), tag .. "섹션" .. i .. " 본문에 링크 금지")
		end
	end
	local qs = e.quiz
	check(type(qs) == "table" and #qs == 3, tag .. "퀴즈 3문제")
	if type(qs) == "table" then
		local tiers = {}
		for i, q in qs do
			check(type(q.q) == "string" and len(q.q) >= 8, tag .. "퀴즈" .. i .. " 질문")
			check(type(q.options) == "table" and #q.options == 4, tag .. "퀴즈" .. i .. " 보기 4개")
			check(type(q.answer) == "number" and q.answer >= 1 and q.answer <= 4 and q.answer % 1 == 0, tag .. "퀴즈" .. i .. " 정답 번호 1~4")
			check(type(q.explanation) == "string" and len(q.explanation) >= 10, tag .. "퀴즈" .. i .. " 해설")
			if type(q.tier) == "string" then tiers[q.tier] = true end
		end
		check(tiers.basic and tiers.applied and tiers.advanced, tag .. "퀴즈 난이도 basic·applied·advanced 하나씩")
	end
	local src = e.quizSources
	check(type(src) == "table" and #src >= 1, tag .. "출처(quizSources) 1개 이상")
	if type(src) == "table" then
		for i, s in src do check(type(s.label) == "string" and type(s.url) == "string" and string.sub(s.url, 1, 8) == "https://", tag .. "출처" .. i .. " label·https url") end
	end
end
print(("백과 채우기 검사: 통과 %d, 실패 %d"):format(pass, fail))
if fail > 0 then error("백과 채우기 검사 실패") end

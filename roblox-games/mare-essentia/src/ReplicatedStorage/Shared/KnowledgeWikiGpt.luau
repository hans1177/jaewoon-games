--!strict
-- [백과 채우기 2026-12-23 오너 "백과는 틀만 만들고 지시서만 작성. 나머지는 지피티 시킬게"]
-- 쳇지피티가 채우는 백과 해설. 지시서: docs/knowledge/WIKI_FILL_GUIDE.md · 채울 목록: docs/knowledge/wiki-todo.md
-- 형식은 KnowledgeQuizExpansion.Entry 와 같다. 이미 KnowledgeWiki/확장에 있는 카드 id 는 넣지 않는다(검사기가 막는다).
-- 검사: tests/knowledge_wiki_gpt.test.luau (빠른 검사에서 자동 실행)

local Entries: { [string]: any } = {
	-- 예시 형식 (실제 항목은 아래에 추가):
	-- card_id = {
	-- 	topic = "English_Wikipedia_Title",
	-- 	summary = "한 줄 요약(20~90자).",
	-- 	sections = {
	-- 		{ title = "개요", body = "..." },
	-- 		{ title = "역사", body = "..." },
	-- 		{ title = "대항해시대 속 의미", body = "..." },
	-- 		{ title = "교역과 생활", body = "..." },
	-- 	},
	-- 	quizSources = { { label = "출처 이름", url = "https://..." } },
	-- 	quiz = {
	-- 		{ tier = "basic", q = "...", options = { "가", "나", "다", "라" }, answer = 1, explanation = "..." },
	-- 		{ tier = "applied", q = "...", options = { "가", "나", "다", "라" }, answer = 2, explanation = "..." },
	-- 		{ tier = "advanced", q = "...", options = { "가", "나", "다", "라" }, answer = 3, explanation = "..." },
	-- 	},
	-- },
}

return Entries

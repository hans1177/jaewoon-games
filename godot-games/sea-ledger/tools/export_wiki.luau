-- 백과 해설(원판 KnowledgeWiki·KnowledgeWikiGpt·KnowledgeQuizExpansion 의 Wiki 와 KnowledgeCards.Articles) → data/wiki.json. 글은 원판 그대로.
-- 쓰는 법: 원판 Shared 의 해당 파일들을 한 폴더에 놓고 require(script.Parent.X) 를 require("./X") 로 바꾼 뒤 luau export_wiki.luau > out
local C = require("./KnowledgeCards")
local function s(v) return '"' .. string.gsub(string.gsub(string.gsub(tostring(v), '\\', '\\\\'), '"', '\\"'), '%c', function(c) return c == "\n" and "\\n" or " " end) .. '"' end
local function enc(v)
	if type(v) ~= "table" then return type(v) == "string" and s(v) or tostring(v) end
	local o = {}
	if #v > 0 then for _, x in v do table.insert(o, enc(x)) end return "[" .. table.concat(o, ",") .. "]" end
	for k, x in v do table.insert(o, s(k) .. ":" .. enc(x)) end
	return "{" .. table.concat(o, ",") .. "}"
end
local out = {}
for id, w in C.Wiki do
	local sec = {}
	for _, q in w.sections do table.insert(sec, { q.title, q.body }) end
	out[id] = { t = w.topic, s = w.summary, p = sec, src = w.quizSource }
end
for id, a in C.Articles do
	local e = out[id] or { t = a.topic, s = a.summary, p = {} }
	if a.latin then e.latin = a.latin end
	if a.facts then e.facts = a.facts end
	if #e.p == 0 then
		for _, q in { { "생김새", a.looks }, { "어떤 것인가", a.details }, { "쓰임과 배경", a.context }, { "역사", a.history } } do if q[2] then table.insert(e.p, { q[1], q[2] }) end end
	end
	if a.trivia then table.insert(e.p, { "뒷이야기", a.trivia }) end
	if a.sources and not e.src then e.src = table.concat(a.sources, " · ") end
	out[id] = e
end
print((string.gsub(enc(out), "₂", "2"))) -- 글꼴에 없는 글자

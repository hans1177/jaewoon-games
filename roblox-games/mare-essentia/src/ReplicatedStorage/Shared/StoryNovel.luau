--!nonstrict
-- StoryNovel.luau · 저널 '소설처럼 읽기' 문장 짓기 (2026-11-29 오너: "내저널에 퀘스트관련 스토리 소설 수준으로 자동읽기 기능 추가")
-- 끝낸 퀘스트 자료(장소·인물 대사·문제·원인·사연·나의 선택·결말·그 뒤)를 장면 묘사와 이음말로 엮어 한 편의 글로 만든다.
-- 화면 표시 전용. 판정·저장과 무관. 같은 퀘스트는 늘 같은 문장(퀘스트 id 로 고정 선택).
-- 조사(이/가·을/를) 오류를 피하려고 이름 뒤에는 '의'·'에'·따옴표처럼 받침과 상관없는 꼴만 붙인다.

local N = {}

local function seedOf(id: string): number
	local h = 0
	for i = 1, #id do h = (h * 31 + string.byte(id, i)) % 1000003 end
	return h
end
local function pick(list, s: number, salt: number)
	return list[((s + salt * 7) % #list) + 1]
end
local function fill(t: string, ctx): string
	return (string.gsub(t, "{(%w+)}", function(k) return tostring(ctx[k] or "") end))
end

-- 장면 여는 문장
N.OPEN_PORT = {
	"{port}의 부두에는 그날도 짐 내리는 소리가 그치지 않았다.",
	"갈매기 울음이 {port}의 붉은 지붕 위를 맴돌았다.",
	"{port}에 닻을 내린 것은 해가 기울 무렵이었다. 젖은 밧줄 냄새와 타르 냄새가 뒤섞여 있었다.",
	"새벽 안개가 {port}의 돛대 숲을 천천히 삼키고 있었다.",
	"{port}의 장터는 흥정하는 목소리로 들끓었다. 그 소란 한가운데에 이야기가 숨어 있었다.",
	"바람이 바뀌던 날, {port}의 선술집 문이 삐걱 열렸다.",
}
N.OPEN_SEA = {
	"바다는 그날따라 낮게 숨을 쉬었다.",
	"뱃머리가 파도를 가를 때마다 차가운 물보라가 갑판을 적셨다.",
	"수평선 끝에서 구름이 무겁게 몰려오고 있었다.",
	"별이 하나둘 돋아날 무렵, 선실 등불 아래에서 지도가 다시 펼쳐졌다.",
}
N.PROBLEM = { "소문은 이랬다. {problem}", "사람들은 수군거렸다. {problem}", "일의 시작은 이랬다. {problem}" }
N.SPEAK = {
	"{role} {speaker}의 목소리가 낮게 깔렸다.",
	"{role} {speaker}의 눈빛이 흔들렸다. 잠시 뒤 입을 열었다.",
	"{speaker}의 손끝이 탁자를 두드렸다. {role}다운 말투였다.",
	"그때 {role} {speaker}의 말이 정적을 깼다.",
}
N.CAUSE = { "그러나 알고 보니 까닭은 따로 있었다. {cause}", "실마리를 따라가자 진실이 드러났다. {cause}", "겉으로 보이는 것이 전부는 아니었다. {cause}" }
N.ACT = {
	deliver = { "{captain} 선장은 짐칸 깊숙이 {good} 짐을 싣고 돛을 올렸다.", "{captain} 선장의 배는 {good} 짐으로 무겁게 가라앉은 채 항구를 떠났다." },
	discover_card = { "{captain} 선장은 일행과 함께 그곳을 직접 뒤지기로 했다. 등불이 젖은 돌벽을 비추었다.", "흙과 바위 틈에서, 오래 묻혀 있던 흔적이 하나씩 모습을 드러냈다." },
	discover = { "{captain} 선장은 낯선 땅에 첫발을 디뎠다. 발밑의 모래가 아직 따뜻했다." },
	war_clear = { "북소리가 울리고 포문이 열렸다. 화약 연기가 바다를 덮었다.", "포연이 걷히기까지 긴 시간이 흘렀다. 갑판 위엔 숨소리만 남았다." },
	win = { "칼이 부딪히는 소리가 갑판을 울렸다.", "짧고도 긴 싸움이었다." },
	choice = { "{captain} 선장은 오래 망설였다. 어느 쪽을 택하든, 누군가는 울게 될 터였다.", "선택의 순간이었다. 바람조차 숨을 죽였다." },
}
N.CHOSE = { "그리고 마침내 결정을 내렸다 — {label}.", "선장은 고개를 들었다. “{label}.”" }
N.AFTER = { "그 뒤로, {result}", "세월이 흐른 뒤에도 사람들은 그날을 이야기했다. {result}", "그 결과는 이랬다. {result}" }
N.BRIDGE = {
	"하지만 이야기는 거기서 끝나지 않았다.",
	"바다는 다음 이야기를 이미 준비하고 있었다.",
	"한숨 돌릴 틈도 없이, 새로운 소식이 날아들었다.",
	"그렇게 한 장이 넘어갔다.",
}

-- q: 퀘스트 자료, ctx: { port, good, captain, hook, ending, choiceLabel, choiceResult, last }
-- 반환: { {kind=..., text=...}, ... } kind = heading|text|quote|choice|ending|bridge
function N.questScene(q, index: number, ctx)
	local s = seedOf(tostring(q.id or q.name or index))
	local out = {}
	local function add(kind, text)
		if text and text ~= "" then table.insert(out, { kind = kind, text = text }) end
	end
	local c = {
		port = ctx.port, good = ctx.good or "물건", captain = ctx.captain or "",
		speaker = q.speaker, role = q.speakerRole or "", problem = q.problem, cause = q.cause, result = q.result,
		label = ctx.choiceLabel,
	}
	add("heading", string.format("%d. %s", index, tostring(q.name or "")))
	add("text", fill(if ctx.port then pick(N.OPEN_PORT, s, 1) else pick(N.OPEN_SEA, s, 1), c))
	if q.problem then add("text", fill(pick(N.PROBLEM, s, 2), c)) end
	if q.speaker and q.line then
		add("text", (string.gsub(fill(pick(N.SPEAK, s, 3), c), "^ ", "")))
		add("quote", "“" .. tostring(q.line) .. "”")
	end
	local hook = ctx.hook and (string.gsub(ctx.hook, "^제%d+장%. ", "")) or nil
	if hook and hook ~= q.problem then add("text", hook) end
	if q.cause then add("text", fill(pick(N.CAUSE, s, 4), c)) end
	local acts = N.ACT[q.kind or ""]
	if acts then add("text", (string.gsub(fill(pick(acts, s, 5), c), "^ 선장", "선장"))) end
	if ctx.choiceLabel then
		add("choice", fill(pick(N.CHOSE, s, 6), c) .. (if ctx.choiceResult then " " .. ctx.choiceResult else ""))
	end
	if ctx.ending and ctx.ending ~= "" then add("ending", ctx.ending) end
	if q.result then add("text", fill(pick(N.AFTER, s, 7), c)) end
	if not ctx.last then add("bridge", pick(N.BRIDGE, s, 8)) end
	return out
end

-- 장 머리말·맺음말
function N.chapterOpen(title: string, count: number, firstPort: string?): string
	if firstPort then
		return string.format("이것은 %s에서 시작된 이야기다. 모두 %d개의 장면으로 남았다.", firstPort, count)
	end
	return string.format("이것은 바다 위에서 시작된 이야기다. 모두 %d개의 장면으로 남았다.", count)
end
function N.chapterClose(title: string): string
	return "— " .. title .. " · 끝 —"
end

-- 자동 읽기: 글자 수(태그 제외)와 속도(글자/초)로 읽는 시간
N.SPEEDS = { { name = "느리게", cps = 14 }, { name = "보통", cps = 24 }, { name = "빠르게", cps = 42 } }
function N.visibleLength(rich: string): number
	local plain = string.gsub(rich, "<[^>]+>", "")
	plain = string.gsub(plain, "&lt;", "<")
	plain = string.gsub(plain, "&gt;", ">")
	plain = string.gsub(plain, "&amp;", "&")
	return utf8.len(plain) or #plain
end

-- [음성 자동 읽기] 화면 글(태그 뺀 글)을 문장 단위로 잘라 300자 제한 아래 조각으로 만든다.
-- 각 조각은 화면 글에서 몇 번째 글자부터 몇 글자인지(start·len)를 함께 들고 있어, 말소리에 맞춰 글자를 드러낼 수 있다.
function N.plainOf(rich: string): string
	local plain = string.gsub(rich, "<[^>]+>", "")
	plain = string.gsub(plain, "&lt;", "<")
	plain = string.gsub(plain, "&gt;", ">")
	plain = string.gsub(plain, "&amp;", "&")
	return plain
end
function N.speechChunks(plain: string, maxLen: number?)
	local limit = maxLen or 260
	local chars = {}
	for _, cp in utf8.codes(plain) do table.insert(chars, utf8.char(cp)) end
	local out = {}
	local start, i = 1, 1
	local function flush(stop)
		if stop < start then return end
		local text = table.concat(chars, "", start, stop)
		-- 말로 읽지 않을 장식 기호는 빼고, 읽을 글이 있을 때만 조각으로 남긴다
		local speak = text
		for _, sym in { "✦", "▶", "—", "“", "”", "　" } do speak = string.gsub(speak, sym, " ") end
		speak = string.gsub(speak, "%s+", " ")
		speak = string.gsub(speak, "^ ", "")
		if utf8.len(speak) and (utf8.len(speak) :: number) >= 2 then
			table.insert(out, { start = start - 1, len = stop - start + 1, text = speak })
		elseif #out > 0 then
			out[#out].len = stop - out[#out].start
		end
		start = stop + 1
	end
	while i <= #chars do
		local ch = chars[i]
		local endOfSentence = (ch == "." or ch == "?" or ch == "!" or ch == "”") and (chars[i + 1] == " " or chars[i + 1] == "\n" or chars[i + 1] == nil)
		local paragraph = ch == "\n"
		-- 짧은 문장·문단은 이어 붙여 150자 안팎으로 읽는다(음성 요청은 1분에 몇 번으로 제한된다)
		if ((paragraph or endOfSentence) and i - start + 1 >= 150) or i - start + 1 >= limit then flush(i) end
		i += 1
	end
	flush(#chars)
	return out
end
N.VOICES = { { id = "901", name = "남자" }, { id = "902", name = "여자" } }

return N

--!nonstrict
-- StoryNovel.luau · 저널 '소설처럼 읽기' 문장 짓기 (2026-11-29 오너: "내저널에 퀘스트관련 스토리 소설 수준으로 자동읽기 기능 추가")
-- 끝낸 퀘스트 자료(장소·인물 대사·문제·원인·사연·나의 선택·결말·그 뒤)를 장면 묘사와 이음말로 엮어 한 편의 글로 만든다.
-- 화면 표시 전용. 판정·저장과 무관. 같은 퀘스트는 늘 같은 문장(퀘스트 id 로 고정 선택).
-- 조사(이/가·을/를) 오류를 피하려고 이름 뒤에는 '의'·'에'·따옴표처럼 받침과 상관없는 꼴만 붙인다.

local N = {}

-- Journal prose can describe recorded actions, not invented weather, conversations, or detours.
local actions = {
	deliver = "맡은 물품을 목적지에 넘기고 이 의뢰를 마쳤다.",
	discover_card = "의뢰에 적힌 발견을 확인하고 기록으로 남겼다.",
	discover = "요청받은 발견을 모아 의뢰를 마쳤다.",
	card = "이 의뢰에 필요했던 지식을 확인해 보고했다.",
	visit = "의뢰에서 정한 장소에 도착했다.",
	choice = "이 일에서 내 몫의 결정을 내렸다.",
}
function N.discoveryEssay(card)
	local first = card and card.provenance
	if not first then return nil end
	local name = tostring(card.name or "발견물")
	local place = first.site or (first.port ~= "위치 미상" and first.port or nil)
	local when = if first.day then "항해 " .. tostring(first.day) .. "일째, " else ""
	local where = if place then place .. "에서 " else ""
	local reason = first.reason or "이 발견을 내 항해 기록에 남겼다."
	local lead = when .. where .. "「" .. name .. "」의 기록을 남겼다."
	if first.quest then lead ..= " 관련 의뢰는 「" .. first.quest .. "」였다." end
	if first.person then lead ..= " 이 지식을 전해 준 사람은 " .. first.person .. "였다." end
	return lead .. " " .. reason
end

function N.questScene(q, index: number, ctx)
	local out = {}
	local function add(kind, text)
		if text and text ~= "" then table.insert(out, { kind = kind, text = text }) end
	end
	add("heading", string.format("%d. %s", index, tostring(q.name or "")))
	local hook = ctx.hook and string.gsub(ctx.hook, "^제%d+장%. ", "") or nil
	if hook and hook ~= q.problem then add("text", "의뢰를 받았을 때, 내 앞에 놓인 일은 이랬다. " .. hook)
	elseif q.problem then add("text", "내가 풀어야 했던 문제는 이랬다. " .. q.problem) end
	if q.speaker and q.line then
		add("quote", q.speaker .. "의 말이 기억난다. “" .. tostring(q.line) .. "”")
	end
	if q.cause then add("text", "그 일의 까닭은 이랬다. " .. q.cause) end
	add("text", actions[q.kind or ""] or "이 의뢰를 끝내고 그 결과를 일지에 남겼다.")
	if ctx.choiceLabel then
		add("choice", "내가 고른 답은 ‘" .. ctx.choiceLabel .. "’였다." .. (if ctx.choiceResult then " " .. ctx.choiceResult else ""))
	end
	add("ending", ctx.ending)
	if q.result and q.result ~= ctx.ending then add("text", "이 일을 마친 뒤의 기록이다. " .. q.result) end
	return out
end

function N.chapterOpen(title: string, count: number, firstPort: string?): string
	return if firstPort then "「" .. title .. "」의 기록에 " .. firstPort .. "의 이름이 남아 있다." else "「" .. title .. "」에 내가 마친 일들을 모았다."
end
function N.chapterClose(title: string): string
	return "— " .. title .. " · 내 항해 기록 —"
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

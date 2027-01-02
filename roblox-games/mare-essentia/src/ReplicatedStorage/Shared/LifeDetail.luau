--!nonstrict
-- [생활 디테일 2026-12-25 오너 "생활컨텐츠 디테일 구현 · 모두 적용"]
-- 계절·날씨 손맛, 도구 손때, 동물 성격, 이웃 주문서, 장터의 날, 실패 살려 쓰기, 리듬 칭찬, 첫 기록 일지.
-- 보상·가격·수확량은 바꾸지 않는다(표시·기록·관계만). 이웃 납품은 내 물건을 건네고 단골 관계만 쌓는다.
local M = {}

M.SEASONS = { "봄", "여름", "가을", "겨울" }
M.DAYS_PER_SEASON = 30

function M.seasonOf(day: number?): number
	local d = math.max(0, math.floor(tonumber(day) or 0))
	return (math.floor(d / M.DAYS_PER_SEASON) % 4) + 1
end

-- 계절 손맛(분야별 한 줄)
M.SEASON_NOTES = {
	hunt = { "봄 — 새끼 딸린 짐승은 보내 줬다", "여름 — 짐승들이 물가로 모여든다", "가을 — 살이 오른 짐승이 많다", "겨울 — 눈 위 발자국이 또렷하다" },
	catch = { "봄 — 산란철 고기 떼가 연안으로 들어왔다", "여름 — 수온이 올라 고기가 깊이 숨었다", "가을 — 기름진 고기가 그물에 걸렸다", "겨울 — 찬물 고기 맛이 단단하다" },
	harvest = { "봄 — 새순이 올라오고 어린 양이 뛰논다", "여름 — 해가 길어 열매가 빨리 익는다", "가을 — 들판이 금빛이다. 거둘 게 많다", "겨울 — 양털이 두툼하게 자랐다" },
	craft = { "봄 — 축제 준비로 주문이 밀려든다", "여름 — 더워서 아교가 빨리 마른다", "가을 — 겨울 채비 물건이 잘 나간다", "겨울 — 화롯가에서 손이 곱지 않게 일했다" },
	cook = { "봄 — 햇나물 향이 좋다", "여름 — 음식이 쉽게 상하니 서둘렀다", "가을 — 햇곡식과 과일이 넘친다", "겨울 — 뜨끈한 국물이 최고다" },
}
-- 날씨 손맛(Voyage.weather id)
M.WEATHER_NOTES = {
	rain = { hunt = "빗소리가 발소리를 덮어 줬다", catch = "비 오는 날 고기가 수면 가까이 떴다", harvest = "비 덕에 버섯과 풀이 무성하다", craft = "비가 와서 공방에 손님이 몰렸다", cook = "비 오는 날엔 전 부치는 냄새가 제일이다" },
	storm = { hunt = "폭풍 전 짐승들이 굴로 숨었다", catch = "파도가 거세 그물을 겨우 건졌다", harvest = "바람에 떨어진 열매를 서둘러 주웠다", craft = "폭풍에 부서진 배 수리 주문이 들어왔다", cook = "폭풍을 피한 선원들이 주점을 가득 채웠다" },
	fog = { hunt = "안개 속에서 짐승과 눈이 마주쳤다", catch = "안개 낀 바다에서 종소리로 동료를 찾았다", harvest = "이슬 맺힌 과일이 반짝인다", craft = "습기 때문에 나무가 잘 깎인다", cook = "안개 낀 아침, 수프 김이 피어오른다" },
	calm = { hunt = "바람이 없어 냄새가 퍼지지 않았다", catch = "잔잔한 바다에 고기 떼가 훤히 보였다", harvest = "바람 한 점 없어 키질이 더디다", craft = "조용해서 섬세한 작업이 잘 됐다", cook = "느긋하게 오래 끓였다" },
	tail = { hunt = "바람을 등지고 짐승에게 다가갔다", catch = "순풍 타고 어장에 일찍 닿았다", harvest = "바람 좋은 날 키질이 금방 끝났다", craft = "순풍에 상선이 들어와 재료가 넉넉하다", cook = "항구에 배가 몰려 손님이 북적였다" },
}

function M.flavor(kind: string, day: number?, weatherId: string?): string?
	local sn = M.SEASON_NOTES[kind]
	if not sn then return nil end
	local s = sn[M.seasonOf(day)]
	local w = weatherId and M.WEATHER_NOTES[weatherId] and M.WEATHER_NOTES[weatherId][kind]
	return if w then s .. " · " .. w else s
end

-- 도구 손때(누적 활동 수로 이름이 바뀐다)
M.TOOLS = { hunt = "활", catch = "그물", harvest = "낫", craft = "망치", cook = "식칼" }
M.TOOL_TIERS = { { need = 0, name = "새" }, { need = 30, name = "길든" }, { need = 100, name = "손때 묻은" }, { need = 300, name = "명장의" } }
M.FIELD_ORDER = { "hunt", "catch", "harvest", "craft", "cook" }

function M.toolTier(count: number): (number, string, number?)
	local idx = 1
	for i, t in M.TOOL_TIERS do if (count or 0) >= t.need then idx = i end end
	local nx = M.TOOL_TIERS[idx + 1]
	return idx, M.TOOL_TIERS[idx].name, if nx then nx.need else nil
end

local function lifeCount(stats, kind, gid)
	local row = type(stats) == "table" and type(stats.life) == "table" and stats.life[kind]
	if type(row) ~= "table" then return 0 end
	return row[gid or "*"] or 0
end

function M.tools(stats)
	local out = {}
	for _, kind in M.FIELD_ORDER do
		local n = lifeCount(stats, kind)
		local idx, tier, nextNeed = M.toolTier(n)
		table.insert(out, { kind = kind, name = tier .. " " .. M.TOOLS[kind], tier = idx, count = n, nextNeed = nextNeed })
	end
	return out
end

-- 첫 기록·도구 승급·계절 손맛: 활동 결과(화물 증가분)를 받아 알림 줄을 돌려준다.
-- LifeLog.recordCargoGain 이후에 부른다(직전 누적 = 지금 누적 - 증가분).
M.MAX_FIRSTS = 300
function M.noteGains(stats, kind: string, before, after, day: number?, weatherId: string?, goods)
	if type(stats) ~= "table" or not M.TOOLS[kind] or type(before) ~= "table" or type(after) ~= "table" then return {} end
	local notes, total = {}, 0
	stats.lifeFirsts = stats.lifeFirsts or {}
	local firsts, nFirsts = stats.lifeFirsts, 0
	for _ in firsts do nFirsts += 1 end
	for gid, qty in after do
		local gain = (tonumber(qty) or 0) - (tonumber(before[gid]) or 0)
		if gain > 0 and type(gid) == "string" then
			total += gain
			local key = kind .. ":" .. gid
			if lifeCount(stats, kind, gid) - gain <= 0 and not firsts[key] and nFirsts < M.MAX_FIRSTS then
				firsts[key] = { d = math.floor(tonumber(day) or 0) }
				nFirsts += 1
				local name = goods and goods[gid] and goods[gid].name or gid
				table.insert(notes, "✦ 첫 기록: " .. name .. " — 생활 일지에 적었다")
			end
		end
	end
	if total <= 0 then return notes end
	local now = lifeCount(stats, kind)
	local i0 = M.toolTier(now - total)
	local i1, tier = M.toolTier(now)
	if i1 > i0 then table.insert(notes, "⚒ 도구가 손에 익었다: " .. tier .. " " .. M.TOOLS[kind]) end
	local f = M.flavor(kind, day, weatherId)
	if f then table.insert(notes, f) end
	return notes
end

function M.firstsList(stats, goods, limit: number?)
	local out = {}
	local KIND = { hunt = "사냥", catch = "조업", harvest = "수확", craft = "공방", cook = "요리" }
	for key, rec in (type(stats) == "table" and stats.lifeFirsts) or {} do
		local kind, gid = string.match(key, "^(%w+):(.+)$")
		if kind and type(rec) == "table" then
			table.insert(out, { key = key, kind = KIND[kind] or kind, name = goods and goods[gid] and goods[gid].name or gid, day = rec.d or 0,
				season = M.SEASONS[M.seasonOf(rec.d)] })
		end
	end
	table.sort(out, function(a, b) if a.day ~= b.day then return a.day > b.day end return a.key < b.key end)
	local n = limit or 8
	while #out > n do table.remove(out) end
	return out
end

-- 동물 성격(개체 id로 고정)
M.TRAITS = {
	{ id = "brave", name = "용감함", line = "맹수 앞에서도 꼬리를 세운다", field = "적을 보면 먼저 짖어 알린다" },
	{ id = "timid", name = "겁 많음", line = "천둥 치면 주인 다리 사이로 숨는다", field = "낯선 소리에 귀를 쫑긋 세운다" },
	{ id = "glutton", name = "먹보", line = "요리 냄새만 나면 부엌 앞을 떠나지 않는다", field = "땅속 송로·열매 냄새를 기막히게 찾는다" },
	{ id = "curious", name = "호기심", line = "처음 보는 건 꼭 코로 확인한다", field = "숨은 길과 흔적을 먼저 찾아낸다" },
	{ id = "loyal", name = "충직함", line = "주인이 돌아올 때까지 부두에서 기다린다", field = "주인 곁을 한 걸음도 떠나지 않는다" },
	{ id = "playful", name = "장난꾸러기", line = "선원 모자를 물고 달아난다", field = "지친 동료에게 장난을 걸어 기운을 북돋는다" },
}
local function hash(s: string): number
	local h = 5381
	for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 2147483647 end
	return h
end
function M.traitOf(animalId: any)
	return M.TRAITS[(hash(tostring(animalId or "")) % #M.TRAITS) + 1]
end

-- 이웃 주문서: 내가 직접 만든 적 있는 물건만 부탁한다(사서 채워도 된다). 하루 두 건, 항구마다 다르다.
M.NEIGHBORS = { "빵집 안주인", "늙은 어부", "대장장이", "약초꾼", "선술집 주인", "재봉사", "수도원 요리사", "부두 짐꾼", "등대지기", "과수원 노인" }
M.BOND = { { need = 0, name = "낯선 이웃" }, { need = 3, name = "이웃" }, { need = 8, name = "단골" }, { need = 20, name = "평생 단골" } }
function M.bondName(n: number): string
	local name = M.BOND[1].name
	for _, b in M.BOND do if (n or 0) >= b.need then name = b.name end end
	return name
end
function M.ordersFor(stats, portId: string?, day: number?, goods)
	local pool = {}
	for _, kind in M.FIELD_ORDER do
		local row = type(stats) == "table" and type(stats.life) == "table" and stats.life[kind]
		if type(row) == "table" then
			for gid, n in row do
				if gid ~= "*" and (n or 0) > 0 and goods and goods[gid] then table.insert(pool, gid) end
			end
		end
	end
	if #pool == 0 then return {} end
	table.sort(pool)
	local seed = hash(tostring(portId or "") .. ":" .. tostring(math.floor(tonumber(day) or 0)))
	local out = {}
	for i = 1, math.min(2, #pool) do
		local gid = pool[((seed + i * 7919) % #pool) + 1]
		if i == 2 and out[1] and out[1].good == gid then gid = pool[((seed + 3) % #pool) + 1] end
		if out[1] and out[1].good == gid then break end
		local npcIdx = ((seed // 7 + i * 3) % #M.NEIGHBORS) + 1
		table.insert(out, { id = i, npc = M.NEIGHBORS[npcIdx], npcKey = tostring(portId) .. ":" .. npcIdx, good = gid,
			goodName = goods[gid].name, qty = 1 + (seed // (i * 13)) % 3 })
	end
	return out
end

-- 장터의 날: 7일마다. 가장 많이 직접 만든 물건 셋을 진열하고 품평을 받는다.
function M.isMarketDay(day: number?): boolean
	return (math.floor(tonumber(day) or 0) % 7) == 6
end
M.CRITIQUE = { { 0, "손님이 신기해하며 구경했다" }, { 20, "단골이 생길 것 같다는 말을 들었다" }, { 60, "옆 가게 장인이 비결을 물어봤다" }, { 150, "장터 최고 명품으로 뽑혔다" } }
function M.market(stats, goods)
	local list = {}
	for _, kind in M.FIELD_ORDER do
		local row = type(stats) == "table" and type(stats.life) == "table" and stats.life[kind]
		if type(row) == "table" then
			for gid, n in row do
				if gid ~= "*" and goods and goods[gid] then table.insert(list, { good = gid, name = goods[gid].name, count = n }) end
			end
		end
	end
	table.sort(list, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.good < b.good end)
	while #list > 3 do table.remove(list) end
	for _, e in list do
		local text = M.CRITIQUE[1][2]
		for _, c in M.CRITIQUE do if e.count >= c[1] then text = c[2] end end
		e.critique = text
	end
	return list
end

-- 실패 살려 쓰기(요리 반응 실패)
M.SALVAGE = {
	clash = "갈라진 것은 버리지 않고 돼지 먹이로 돌렸다",
	excess = "짠 국물은 물을 타 선원들 염장 국으로 살렸다",
	method = "탄 덩어리는 빻아서 밭에 숯가루 비료로 뿌렸다",
}
function M.salvage(kind: string?): string?
	return kind and M.SALVAGE[kind] or nil
end

-- 미니게임 리듬 칭찬(콤보 단계)
function M.rhythmPraise(combo: number): string?
	if combo >= 8 then return "명장의 손놀림!" elseif combo >= 6 then return "장인의 리듬!" elseif combo >= 4 then return "손에 익었다!" end
	return nil
end

-- 화면용 요약(서버 판정 결과만)
function M.summary(state, goods, weatherId: string?)
	local stats = state.stats
	local day = state.day or 0
	local orders = M.ordersFor(stats, state.portId, day, goods)
	local doneRec = type(stats) == "table" and stats.neighborDone
	local done = if type(doneRec) == "table" and doneRec.day == day and doneRec.port == state.portId then doneRec.ids or {} else {}
	local bonds = (type(stats) == "table" and stats.neighbors) or {}
	for _, o in orders do
		o.done = done[tostring(o.id)] == true
		o.have = (state.cargo and state.cargo[o.good]) or 0
		o.bond = bonds[o.npcKey] or 0
		o.bondName = M.bondName(o.bond)
	end
	return {
		season = M.SEASONS[M.seasonOf(day)], seasonDay = (day % M.DAYS_PER_SEASON) + 1,
		flavor = M.flavor("harvest", day, weatherId), tools = M.tools(stats), orders = orders,
		marketDay = M.isMarketDay(day), daysToMarket = (6 - (day % 7)) % 7, market = M.market(stats, goods),
		firsts = M.firstsList(stats, goods, 8),
	}
end

return M

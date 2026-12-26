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
-- 법정 장부: 같은 가상 사건의 독립 자료 두 개만 실제 서버 선택으로 확인된다.
do
	local Story = require("./Shared/Story")
	local PortEras = require("./Shared/PortEras")
	local case = Story.CourtroomBooks
	local s = require("./Services/Story")({
		Story=Story,PortEras=PortEras,Cards={ById={law_code_interpretation={name="해상법전 해독"}}},
	},{
		Quest={},State={year=function(st) return st.startYear end},
		Discovery={grantCard=function() error("case must not grant cards") end},
		Perk={addAffinity=function() error("case must not grant affinity") end},
	})
	local function player(portId)
		return {story={},portId=portId,nationId="netherlands",startYear=1517,day=0,fame=9,coins=100,
			discovered={law_code_interpretation=true},stats={},quests={done={}}}
	end
	local a,b,decision = table.unpack(case.Events)
	local function act(st, id, choice)
		return s.handlers.PlayStory(st,{eventId=id,choice=choice})
	end
	local here, away = player("antwerp"), player("amsterdam")
	local fresh=s.courtroomBooksView(here)
	check("법정 장부: 두 자료가 서로 다른 등록 사건이며 저널 열람만으로 획득 안 됨",
		Story.ById[a.id]==a and Story.ById[b.id]==b and a.id~=b.id and a.npc~=b.npc
		and fresh and #fresh.scenes==2 and not fresh.ledger and not fresh.receipt and next(here.story)==nil)
	check("법정 장부: 다른 도시·가짜 증거·일반 법 지식으로 실제 사건 최종 선택 불가",
		not act(away,a.id,1) and s.courtroomBooksView(away)==nil
		and not s.handlers.PlayStory(here,{eventId=decision.id,choice=1,proof={a.id,b.id},caseId=case.id})
		and not act(here,a.id,999) and next(here.story)==nil)
	for day=0,9 do here.day=day; here.autoStory=nil; s.autoTrigger(here,{})
		check("법정 장부: 항구 도착 자동 선물/진행 제외 "..day,
			here.autoStory~=a.id and here.autoStory~=b.id and here.autoStory~=decision.id and next(here.story)==nil)
	end
	check("법정 장부: 반대편 문서를 먼저 채록할 수 있고 재실행 또는 한 장만으로 판정 불가",
		act(here,b.id,1) and not act(here,b.id,1) and not act(here,decision.id,1))
	local part=s.courtroomBooksView(here)
	check("법정 장부: 일방 문서 완료 뒤 다른 원장만 실제 열림", part and part.receipt and not part.ledger and #part.scenes==1 and part.scenes[1].id==a.id)
	local sameState = table.clone(here)
	sameState.story = table.clone(here.story)
	check("법정 장부: 기존 선택 저장에 의한 이어하기", s.courtroomBooksView(sameState).receipt)
	check("법정 장부: 두 장을 모으고서야 서류 대조 최종 장면이 열림", act(here,a.id,1)
		and s.courtroomBooksView(here).scenes[1].id==decision.id)
	check("법정 장부: 첫 선택은 개인 완납 의견으로 저장·중복 실행 불가", act(here,decision.id,1)
		and not act(here,decision.id,2) and s.courtroomBooksView(here).done and #s.courtroomBooksView(here).scenes==0
		and s.courtroomBooksView(here).result:find("완납 의견",1,true)~=nil)
	local other=player("antwerp")
	check("법정 장부: 다른 선택은 독립 대조 요청·판단 보류", act(other,a.id,1) and act(other,b.id,1)
		and act(other,decision.id,2) and s.courtroomBooksView(other).result:find("독립 확인",1,true)~=nil)
	check("법정 장부: 재화·평판·카드·공유 정책 보상 없음", here.coins==100 and other.coins==100 and here.fame==9
		and other.fame==9 and next(here.quests.done)==nil and next(other.stats)==nil)
end

-- [출신 이야기·역사 대사건 2026-12-24] 연결·사연·종류별 값·실제 상품/항구·출신 전용 선택지
do
	local OS = require("./Shared/OriginStories")
	local PortsData = require("./Shared/Ports")
	local origins = { farmer = true, noble = true, merchant = true, sailor = true, soldier = true, scholar = true, cook = true, doctor = true, craftsman = true, clergy = true }
	local ob = {}
	for _, q in OS.Quests do ob[q.id] = q end
	local bad = {}
	for _, q in OS.Quests do
		if q.after and not ob[q.after] then table.insert(bad, q.id .. " after") end
		local h = OS.Hand[q.id]
		if not (h and type(h[1]) == "string" and #h[1] > 20 and type(h[2]) == "string" and #h[2] > 20) then table.insert(bad, q.id .. " hand") end
		if not origins[q.originId] then table.insert(bad, q.id .. " origin") end
		if not q.afterPrologue then table.insert(bad, q.id .. " afterPrologue") end
		if q.goodId and not PortsData.Goods[q.goodId] then table.insert(bad, q.id .. " good " .. q.goodId) end
		if q.portId and not PortsData.Ports[q.portId] then table.insert(bad, q.id .. " port " .. q.portId) end
		if q.kind == "deliver" and not (q.goodId and q.portId and q.amount) then table.insert(bad, q.id .. " deliver") end
		if q.kind == "visit" and not q.portId then table.insert(bad, q.id .. " visit") end
		if q.kind == "choice" then
			local open = 0
			for _, c in q.choices or {} do
				if not c.originOnly then open += 1 elseif not origins[c.originOnly] then table.insert(bad, q.id .. " originOnly") end
			end
			if open < 2 then table.insert(bad, q.id .. " choices") end
		end
		if not (q.problem and q.cause and q.result and q.chapter and q.guide) then table.insert(bad, q.id .. " causal") end
	end
	check("출신 이야기: 연결·사연·실제 상품/항구·선택지(누구나 2개 이상)", #bad == 0, table.concat(bad, ", "))
	local perOrigin = {}
	for _, q in OS.Quests do if string.sub(q.id, 1, 3) == "og_" then perOrigin[q.originId] = (perOrigin[q.originId] or 0) + 1 end end
	local short = {}
	for o in origins do if (perOrigin[o] or 0) < 5 then table.insert(short, o) end end
	check("출신 10종 모두 5장 이상", #short == 0, table.concat(short, ", "))
	-- 제2부 미스터리: 출신마다 5장 이상, 1부 마지막 장 뒤에 이어지고, 직업 학문 이해 단계가 있다
	local myst, disc, badM = {}, {}, {}
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "om_" then
			myst[q.originId] = (myst[q.originId] or 0) + 1
			if q.kind == "understand" then if q.disc then disc[q.originId] = true else table.insert(badM, q.id .. " disc") end end
			if string.sub(q.id, -2) == "_1" and q.after ~= "og_" .. q.originId .. "_6" then table.insert(badM, q.id .. " after") end
		end
	end
	for o in origins do if (myst[o] or 0) < 5 or not disc[o] then table.insert(badM, o) end end
	check("출신 미스터리 2부: 10종 × 5장 이상 + 학문 이해 연계", #badM == 0, table.concat(badM, ", "))
	local leg, badL = {}, {}
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "ol_" then
			leg[q.originId] = (leg[q.originId] or 0) + 1
			if string.sub(q.id, -2) == "_1" and q.after ~= "om_" .. q.originId .. "_5" then table.insert(badL, q.id .. " after") end
		end
	end
	for o in origins do if (leg[o] or 0) < 5 then table.insert(badL, o) end end
	check("출신 전설 3부: 10종 × 5장 + 2부 뒤 연결", #badL == 0, table.concat(badL, ", "))
	local worldN = {}
	for _, q in OS.Quests do if string.sub(q.id, 1, 3) == "wl_" then worldN[string.match(q.id, "^wl_(.-)_%d+$") or "?"] = true end end
	local wc = 0
	for _ in worldN do wc += 1 end
	check("세계의 전설 30편 이상", wc >= 30, tostring(wc))
	local inl, badI = {}, {}
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "oi_" then
			inl[q.originId] = (inl[q.originId] or 0) + 1
			if q.kind == "discover_card" and not (q.exploreSite and q.portId and q.cardId) then table.insert(badI, q.id) end
		end
	end
	for o in origins do if (inl[o] or 0) < 5 then table.insert(badI, o) end end
	check("출신 4부 오지: 10종 × 5장 + 내륙 탐험지 카드", #badI == 0, table.concat(badI, ", "))
	local nwOk = false
	for _, q in OS.Quests do if q.id == "wl_montezuma_1" then nwOk = q.needNewWorld == true end end
	check("신대륙 이야기는 신대륙 발견 뒤 열림", nwOk)
	local BossDefs = require("./Shared/Bosses")
	local badB, slN = {}, 0
	for _, q in OS.Quests do
		if q.kind == "sea_boss" then
			slN += 1
			if not (q.bossId and BossDefs.ById[q.bossId]) then table.insert(badB, q.id) end
		end
	end
	check("바다 전설·해적: 실제 보스 격파 단계 15개 이상", #badB == 0 and slN >= 15, table.concat(badB, ", ") .. " n=" .. slN)
	check("바다 보스 19종 이상(괴수·해적)", #BossDefs.Bosses >= 19, tostring(#BossDefs.Bosses))
	local Best = require("./Shared/RegionalBestiary")
	local KC2 = require("./Shared/KnowledgeCards")
	local mnN, badM2 = 0, {}
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "mn_" then
			if string.sub(q.id, -2) == "_1" then mnN += 1 end
			if q.strand ~= "monster" then table.insert(badM2, q.id .. " strand") end
		end
	end
	local landN, badC = 0, {}
	for _, e in Best.entries do
		landN += 1
		for _, c in e.cards or {} do if not KC2.ById[c] then table.insert(badC, e.id .. ":" .. c) end end
	end
	check("괴물 이야기 25편 이상 + 분류", mnN >= 25 and #badM2 == 0, table.concat(badM2, ", ") .. " n=" .. mnN)
	check("지역 괴물 도감 60종 이상 + 이야기 카드 실존", landN >= 60 and #badC == 0, table.concat(badC, ", ") .. " n=" .. landN)
	local dcN, jbN, badJ = 0, 0, {}
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "dc_" and string.sub(q.id, -2) == "_1" then dcN += 1 end
		if string.sub(q.id, 1, 3) == "jb_" then
			if string.sub(q.id, -2) == "_1" then jbN += 1 end
			if q.kind == "field" and not q.fieldId then table.insert(badJ, q.id) end
		end
	end
	check("발견·보물 12편 이상 + 직업 과업 10종", dcN >= 12 and jbN >= 10 and #badJ == 0, table.concat(badJ, ", ") .. " dc=" .. dcN .. " jb=" .. jbN)
	local ptN, badP = 0, {}
	local Homes = require("./Shared/Homes")
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "pt_" and string.sub(q.id, -2) == "_3" then
			ptN += 1
			local key = string.match(q.id, "^pt_(.-)_3$")
			if not Homes.DecorById["mp_" .. tostring(key)] then table.insert(badP, q.id) end
		end
	end
	check("후원 인물 25명 이상 + 걸작 진열 연결", ptN >= 25 and #badP == 0, table.concat(badP, ", ") .. " n=" .. ptN)
	local gpN = 0
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "gp_" and q.kind == "quests_done" then
			gpN += 1
			for _, id in q.questIds or {} do if not ob[id] then gpN = -99 end end
		end
	end
	check("세계 학예 대상 4부문 + 추천 걸작 연결", gpN == 4, tostring(gpN))
	local il, badI2 = {}, {}
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "il_" then
			il[q.id] = q
			if q.needNewWorld then table.insert(badI2, q.id .. " locked") end
		end
	end
	for n = 1, 7 do
		local f = il["il_il" .. n .. "_1"]
		if not (f and f.afterAny and f.afterAny[1] == "ch" .. n .. "_5a") then table.insert(badI2, "il" .. n) end
	end
	check("본편 막간 1~7: 장 끝에 이어지고 신대륙 잠금 없음", #badI2 == 0, table.concat(badI2, ", "))
	local KC = require("./Shared/KnowledgeCards")
	local cardIds = KC.ById
	local badW = {}
	for _, q in OS.Quests do
		if q.kind == "discover_card" and string.sub(q.id, 1, 3) == "wl_" and not (q.cardId and cardIds[q.cardId]) then table.insert(badW, q.id) end
		if q.kind == "understand" and not q.disc then table.insert(badW, q.id .. " disc") end
	end
	check("세계의 전설: 실물 단서 카드 실존 + 학문 연계", #badW == 0, table.concat(badW, ", "))
	-- 생활 순환: 각 사슬은 직접 활동(사냥·조업·수확·공방·요리)으로 시작하고, 납품은 실존 상품, 모두 life 분류
	local Ports = require("./Shared/Ports")
	local chains, badL = {}, {}
	local LIFE = { hunt = true, catch = true, harvest = true, craft = true, cook = true, deliver = true, present = true }
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "lf_" then
			local key = string.match(q.id, "^lf_(.+)_%d+$")
			chains[key] = true
			if q.strand ~= "life" then table.insert(badL, q.id .. " strand") end
			if not LIFE[q.kind] then table.insert(badL, q.id .. " kind") end
			if q.kind == "deliver" and not (q.goodId and Ports.Goods[q.goodId]) then table.insert(badL, q.id .. " good") end
			if q.portId and not Ports.Ports[q.portId] then table.insert(badL, q.id .. " port") end
			if string.match(q.id, "_1$") and not (q.kind == "hunt" or q.kind == "catch" or q.kind == "harvest") then table.insert(badL, q.id .. " start") end
		end
	end
	local nL = 0
	for _ in chains do nL += 1 end
	-- 학자 의뢰 × 생활: 실존 카드 보고로 끝나고 life 분류
	local KCs = require("./Shared/KnowledgeCards")
	local badS, nS = {}, 0
	for _, q in OS.Quests do
		if string.sub(q.id, 1, 3) == "sc_" then
			if q.strand ~= "life" then table.insert(badS, q.id .. " strand") end
			if q.kind == "understand_card" then
				nS += 1
				if not (q.cardId and KCs.ById[q.cardId]) then table.insert(badS, q.id .. " card") end
			end
		end
	end
	check("학자 의뢰 8사슬: 실존 지식카드 보고", nS == 8 and #badS == 0, table.concat(badS, ", "))
	check("생활 순환 사슬 90개 이상 + 직접 활동 시작 + 실존 상품·항구", nL >= 90 and #badL == 0, nL .. " " .. table.concat(badL, ", "))
end

-- [생활 디테일] 계절·도구 손때·첫 기록·이웃 주문·장터·실패 살리기·동물 성격
do
	local LD = require("./Shared/LifeDetail")
	local Ports = require("./Shared/Ports")
	check("계절 4개 순환", LD.seasonOf(0) == 1 and LD.seasonOf(30) == 2 and LD.seasonOf(119) == 4 and LD.seasonOf(120) == 1)
	check("날씨 손맛 문구", type(LD.flavor("catch", 5, "rain")) == "string" and string.find(LD.flavor("catch", 5, "rain"), "비", 1, true) ~= nil)
	local idx, tier = LD.toolTier(100)
	check("도구 손때 단계", idx == 3 and tier == "손때 묻은" and LD.toolTier(0) == 1)
	local stats = { life = { catch = { fish = 2, ["*"] = 2 } } }
	local notes = LD.noteGains(stats, "catch", {}, { fish = 2 }, 3, "rain", Ports.Goods)
	check("첫 기록 남김", stats.lifeFirsts["catch:fish"] ~= nil and #notes >= 2)
	stats.life.catch.fish = 4; stats.life.catch["*"] = 4
	local notes2 = LD.noteGains(stats, "catch", { fish = 2 }, { fish = 4 }, 4, nil, Ports.Goods)
	local again = false
	for _, n in notes2 do if string.find(n, "첫 기록", 1, true) then again = true end end
	check("첫 기록은 한 번만", not again)
	local orders = LD.ordersFor(stats, "london", 10, Ports.Goods)
	check("이웃 주문: 직접 만든 실존 상품만", #orders >= 1 and orders[1].good == "fish" and orders[1].qty >= 1 and orders[1].qty <= 3)
	check("장터의 날 7일 주기", LD.isMarketDay(6) and not LD.isMarketDay(7) and #LD.market(stats, Ports.Goods) == 1)
	check("실패 살려 쓰기 3종", LD.salvage("clash") ~= nil and LD.salvage("excess") ~= nil and LD.salvage("method") ~= nil)
	check("동물 성격 고정", LD.traitOf("a1") == LD.traitOf("a1") and LD.traitOf("a1").name ~= nil)
	check("리듬 칭찬", LD.rhythmPraise(3) == nil and LD.rhythmPraise(8) ~= nil)
end

-- [요리 개발] 기본 레시피·변형·반응 실패·전설 레시피·항구 입맛
do
	local RL = require("./Shared/RecipeLab")
	local Ports = require("./Shared/Ports")
	local bad = {}
	for _, b in RL.BASES do
		local ok = RL.evaluate(b.ings, b.method)
		if not ok then table.insert(bad, b.name) end
		for _, id in b.ings do if not Ports.Goods[id] then table.insert(bad, b.name .. ":" .. id) end end
	end
	check("기본 레시피 15종은 모두 성공 판정 + 실존 상품", #bad == 0 and #RL.BASES == 15, table.concat(bad, ", "))
	for id in RL.TAGS do if not Ports.Goods[id] then table.insert(bad, id) end end
	check("성분 태그 재료는 실존 상품", #bad == 0, table.concat(bad, ", "))
	-- 변형 규칙
	local ings, m, accent = RL.apply({ "fish", "milk" }, "boil", "swap", 1, "game:deer")
	check("재료 바꾸기", ings and ings[1] == "game:deer" and m == "boil" and accent == "game:deer")
	check("같은 재료 중복 금지", RL.apply({ "fish", "milk" }, "boil", "add", nil, "fish") == nil)
	check("같은 조리법으로 바꾸기 금지", RL.apply({ "fish" }, "boil", "method", nil, nil, "boil") == nil)
	check("키는 재료 순서와 무관", RL.keyOf({ "milk", "fish" }, "boil") == RL.keyOf({ "fish", "milk" }, "boil"))
	-- 반응 실패
	local ok1, k1 = RL.evaluate({ "milk", "wine" }, "boil")
	check("상극: 우유+신맛", ok1 == false and k1 == "clash")
	local ok2, k2 = RL.evaluate({ "rice", "fish", "salt", "cheese" }, "boil")
	check("과다: 짠맛 3", ok2 == false and k2 == "excess")
	local ok3, k3 = RL.evaluate({ "milk" }, "roast")
	check("조리법 실수: 우유 굽기", ok3 == false and k3 == "method")
	local ok4, k4 = RL.evaluate({ "rice", "apple" }, "cure")
	check("조리법 실수: 소금 없는 절임", ok4 == false and k4 == "method")
	check("관상용 새는 요리 불가", RL.tagsOf("game:flamingo") == nil and RL.tagsOf("game:deer") ~= nil)
	-- 귀한 사냥 특별 레시피
	check("귀한 사냥 특별 레시피 이름", RL.nameFor({ "game:bear", "milk" }, "boil", nil, Ports.Goods) == RL.SPECIAL.bear.name and RL.isRareGame({ "game:bear" }) == "bear")
	-- 전설 레시피: 실존 재료·성공 판정·키 등록
	local badL = {}
	for _, l in RL.LEGENDS do
		if not RL.evaluate(l.ings, l.method) then table.insert(badL, l.id .. " eval") end
		if RL.legendFor(RL.keyOf(l.ings, l.method)) ~= l then table.insert(badL, l.id .. " key") end
		for _, id in l.ings do if not RL.tagsOf(id) then table.insert(badL, l.id .. ":" .. id) end end
	end
	check("전설 레시피 5종 성공 판정 + 키 조회", #badL == 0 and #RL.LEGENDS == 5, table.concat(badL, ", "))
	-- 항구 입맛
	check("북해 입맛: 짠맛+감칠맛", RL.palateHit({ "fish", "salt" }, "north_sea") == true and RL.palateHit({ "sugar" }, "north_sea") == false)
end

-- [동물 동료] 들이기 조건·품종 개량·탐험 동행 형식
do
	local AC = require("./Shared/AnimalCompanions")
	local Hunt = require("./Shared/LifeHunt")
	local badA = {}
	for _, k in AC.KINDS do
		if k.species and not Hunt.Species[k.species] then table.insert(badA, k.id .. " species") end
		if not (k.role == "warrior" or k.role == "scholar") then table.insert(badA, k.id .. " role") end
		for _, s in AC.STATS do if not (k.base[s] and k.base[s] >= 1 and k.base[s] <= 10) then table.insert(badA, k.id .. " " .. s) end end
	end
	check("동물 동료 20품종: 실존 사냥 종·전투 역할·능력치 범위", #badA == 0 and #AC.KINDS == 20, table.concat(badA, ", "))
	check("지역 품종은 그 문화권에서만", (AC.canAdopt(AC.ById.jindo, 1, { deer = 20 }, "north_sea")) == false and (AC.canAdopt(AC.ById.jindo, 1, { deer = 20 }, "east_asia")) == true)
	local mixS = AC.breed({ kind = "greyhound", stats = { power = 5, speed = 5, sense = 5, loyalty = 5 }, gen = 1 }, { kind = "saluki", stats = { power = 5, speed = 5, sense = 5, loyalty = 5 }, gen = 1 }, 11)
	check("믹스: 충성 불안정(최대 부모 평균)", mixS.loyalty <= 5)
	check("믹스 이름", AC.breedName({ kind = "greyhound", mix = { "greyhound", "saluki" }, gen = 2 }) == "그레이하운드×살루키 믹스" and AC.breedName({ kind = "greyhound", mix = { "greyhound", "saluki" }, gen = 3 }) == "그레이하운드×살루키 새 혈통")
	local hound = AC.ById.hound
	check("사육장 없으면 못 들임", (AC.canAdopt(hound, 0, { deer = 20 })) == false)
	check("개집 + 사냥 8 이면 사냥개", (AC.canAdopt(hound, 1, { deer = 8 })) == true)
	check("치타는 치타 사냥 기록 필요", (AC.canAdopt(AC.ById.cheetah, 3, { deer = 40 })) == false and (AC.canAdopt(AC.ById.cheetah, 3, { deer = 40, cheetah = 1 })) == true)
	local st, gen = AC.breed({ stats = { power = 10, speed = 10, sense = 10, loyalty = 10 }, gen = 2 }, { stats = { power = 10, speed = 10, sense = 10, loyalty = 10 }, gen = 1 }, 7)
	local okS = true
	for _, s in AC.STATS do if st[s] < 9 or st[s] > 10 then okS = false end end
	check("품종 개량: 부모 평균 ±1, 최고 10, 세대 +1", okS and gen == 3)
	local ally = AC.allyOf({ id = "a1", kind = "falcon", name = "세이커" })
	check("탐험 동행 형식(맹금류=학자)", ally and ally.role == "scholar" and ally.animal == true and ally.id == "animal:a1")
end

-- [생활 숙련] 칭호 경계
do
	local LM = require("./Shared/LifeMastery")
	check("숙련 칭호 경계", select(2, LM.rankOf(0)) == "견습" and select(2, LM.rankOf(20)) == "숙련" and select(2, LM.rankOf(60)) == "장인" and select(2, LM.rankOf(150)) == "명장")
	local sm = LM.summary({ life = { hunt = { ["*"] = 65 } } })
	check("숙련 요약: 사냥 장인 · 품질 하한 상품", sm[1].rankName == "장인" and LM.gradeFloor(sm[1].rank) == 2 and sm[2].rankName == "견습")
end

print(string.format("이야기 연결 테스트: 통과 %d, 실패 %d (퀘스트 %d · 장 %d · 인물 %d)", passed, failed, #SC.Quests, #SC.Chapters, #list))
if failed > 0 then error("이야기 연결 테스트 실패") end

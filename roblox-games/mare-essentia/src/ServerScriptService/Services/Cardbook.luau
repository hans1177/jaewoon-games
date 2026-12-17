--!nonstrict
-- 전투 카드 수집책 서비스: 카드 획득(퀘스트·발견·탐험·상자·두목), 강화(동·은·금), 덱 구성
return function(D, S)
	local CB = D.CardBook
	local chest=D.Quests.BattleChest
	local handlers = {}
	local C = { handlers = handlers }

	-- [지식카드 보상] 일반 지식 카드는 전투 카드 획득과 함께 도감 등록한다.
	-- 선행 학자 보고가 필요한 문헌·비교 연구는 전투 카드 보상만 유지하고
	-- 기존 StudyKnowledgeCard에서 직접 연구한 경우에만 도감에 등록한다.
	local function markDiscovered(state, id, source, questId)
		local d = id and (D.BoardingCards.Units[id] or D.BoardingCards.Specials[id])
		local knowledge = id and D.Cards.ById[id]
		if d and d.knowledge and state.discovered and not (knowledge and knowledge.research and knowledge.research.reported) then
			if not state.discovered[id] then
				state.discovered[id] = true
				-- [개인 백과] 카드게임 경로는 기존 발견 서비스의 보상을 다시 지급하지 않는다.
				state.cardOrigins = state.cardOrigins or {}
				state.cardOrigins[id] = {
					portId = state.portId, day = state.day,
					method = if source == "quest" and questId then "quest" else "card",
					questId = if source == "quest" then questId else nil,
				}
			end
		end
	end

	-- 열람 시 빈 수집책만 만든다. 소장 획득·과거 미수령 선택은 별도 서버 액션이다.
	function C.get(state)
		if not state.cardbook then
			state.cardbook = CB.new(D.BoardingCards.factionOf(state.nationId))
		end
		local book = state.cardbook
		-- 도감에서 발견한 지식 카드는 곧 전투 카드다. 도감 강화 단계(2·3단계)가 전투 단계가 된다.
		for id in state.discovered or {} do
			local d = D.BoardingCards.Units[id] or D.BoardingCards.Specials[id]
			if d and d.knowledge then
				book.owned[id] = math.max(1, book.owned[id] or 0)
				local lv = state.codexLevel and state.codexLevel[id] or 0
				book.tier[id] = if lv >= 3 then 3 elseif lv >= 2 then 2 else nil
			end
		end
		return book
	end

	-- 지금 쓰는 덱 (클라이언트와 서버가 같은 규칙으로 덱을 만들도록 id 목록과 단계를 돌려준다)
	function C.deckSpec(state)
		local book = C.get(state)
		local faction = D.BoardingCards.factionOf(state.nationId)
		local bonus = CB.knowledgeBonus(state.discovered, D.Cards.ById) -- 학문 카드를 모을수록 병종 카드가 강해진다
		return { ids = CB.deckIds(book, faction), tier = book.tier, faction = faction, bonus = bonus, leader = book.leader }
	end

	-- 해전 카드 지원: 해전은 카드를 직접 내지 않는다. 내 덱 구성에 따라 효과가 자동으로 붙는다.
	--   근접 카드 → 접현·백병전(meleeMult) / 포 카드 → 포격(cannonMult) / 사격 카드 → 둘 다 조금
	--   항해·천문·기상 카드 → 속도 / 건축·조선 카드 → 침수 방어(펌프) / 의학 카드 → 전투 뒤 선원 회복
	function C.navalSupport(state): any
		local spec = C.deckSpec(state)
		local sums = { melee = 0, ranged = 0, cannon = 0 }
		local n = {}
		local byRow, byField = { melee = {}, ranged = {}, cannon = {} }, {}
		for _, id in spec.ids do
			local d = D.BoardingCards.Units[id] or D.BoardingCards.Specials[id]
			if d and not d.special and d.row then
				local pw = (d.power or 0) + ((spec.tier[id] or 1) - 1)
				sums[d.row] += pw
				table.insert(byRow[d.row], { name = d.name, pw = pw })
			end
			if d and d.field then
				n[d.field] = (n[d.field] or 0) + 1
				byField[d.field] = byField[d.field] or {}
				table.insert(byField[d.field], { name = d.name, pw = d.power or 0 })
			end
		end
		-- 해전 화면에 보여 줄 대표 카드 이름 (위력이 높은 순 최대 2장)
		local function top(list: any, extra: any?): { string }
			local all = {}
			for _, e in list or {} do table.insert(all, e) end
			for _, e in extra or {} do table.insert(all, e) end
			table.sort(all, function(a, b) if a.pw ~= b.pw then return a.pw > b.pw end return a.name < b.name end)
			local out = {}
			for i = 1, math.min(2, #all) do table.insert(out, all[i].name) end
			return out
		end
		local sup = {
			meleeMult = math.min(0.12, sums.melee * 0.003 + sums.ranged * 0.0015),
			cannonMult = math.min(0.12, sums.cannon * 0.003 + sums.ranged * 0.0015),
			speed = math.min(2, math.floor(((n.Navigation or 0) + (n.Astronomy or 0) + (n.Weather or 0)) / 4)),
			pump = math.min(0.15, 0.025 * math.floor(((n.Architecture or 0) + (n.Shipbuilding or 0)) / 2)),
			medic = math.min(0.5, 0.05 * (n.Medicine or 0)),
			lines = {},
		}
		local L = sup.lines
		sup.entries = {}
		local function add(kind: string, line: string, short: string, cards: { string })
			table.insert(L, line)
			table.insert(sup.entries, { kind = kind, text = short, cards = cards })
		end
		if sup.meleeMult > 0 then add("melee", string.format("접현 +%d%% (근접·사격 카드)", math.floor(sup.meleeMult * 100 + 0.5)), string.format("접현 +%d%%", math.floor(sup.meleeMult * 100 + 0.5)), top(byRow.melee, byRow.ranged)) end
		if sup.cannonMult > 0 then add("cannon", string.format("포격 +%d%% (포·사격 카드)", math.floor(sup.cannonMult * 100 + 0.5)), string.format("포격 +%d%%", math.floor(sup.cannonMult * 100 + 0.5)), top(byRow.cannon, byRow.ranged)) end
		if sup.speed > 0 then add("speed", string.format("속도 +%d (항해·천문·기상 카드)", sup.speed), string.format("속도 +%d", sup.speed), top(byField.Navigation, byField.Astronomy)) end
		if sup.pump > 0 then add("pump", string.format("침수 방어 +%d%% (건축·조선 카드)", math.floor(sup.pump * 100 + 0.5)), string.format("침수 방어 +%d%%", math.floor(sup.pump * 100 + 0.5)), top(byField.Architecture, byField.Shipbuilding)) end
		if sup.medic > 0 then add("medic", string.format("전투 뒤 선원 회복 %d%% (의학 카드)", math.floor(sup.medic * 100 + 0.5)), string.format("선원 회복 %d%%", math.floor(sup.medic * 100 + 0.5)), top(byField.Medicine)) end
		return sup
	end

	-- 새 카드 보상. 안내 문구를 msgs 에 붙인다.
	-- 서버가 확인한 퀘스트 완료 경로에서만 호출. 소장 카드는 복제하지 않는다.
	function C.rewardStory(state, id, msgs)
		local card = D.BoardingCards.Units[id] or D.BoardingCards.Specials[id]
		if not card then return false end
		local book = C.get(state)
		if (book.owned[id] or 0) > 0 then
			table.insert(msgs, "이야기 기록: " .. card.name)
			return true, nil
		end
		if not CB.grant(book, id, 1) then return false end
		book.lastGranted = id
		table.insert(msgs, "이야기 카드 획득: " .. card.name)
		return true, id
	end

	function handlers.CardPick(state, p)
		local i = type(p) == "table" and tonumber(p.index)
		if not i then return false, "잘못된 요청" end
		local book = C.get(state)
		local index = math.floor(i)
		local id = book.pick and book.pick.ids[index]
		if p.id ~= nil and id ~= p.id then return false, "후보를 다시 확인해 주세요" end
		if id then
			local card = CB.def(id)
			if not card then return false, "이 전리품의 후보를 다시 확인해 주세요" end
			-- 과거 전리품은 실제 한 장을 더 담을 수 있을 때만 소비한다.
			if (book.owned[id] or 0) >= (if card.maxCopies==1 then 1 else 9) then
				return false, "보유 한도에 도달했어요. 이 전리품은 아직 받지 않았어요"
			end
		end
		local ok, msg = CB.choose(book, index)
		if ok then markDiscovered(state, book.lastGranted, "card") end
		return ok, msg
	end

	-- 소스별 선택 보상 장부: 과거 자동 수령용 book.pick는 건드리지 않는다.
	local activeDuels = setmetatable({}, { __mode = "k" })
	local finishedDuels = setmetatable({}, { __mode = "k" })
	local function utcDay() return math.floor(os.time() / 86400) end
	local function rngOf(ctx) return (ctx and ctx.rng) or math.random end

	local function shopClaimable(book,id,reserved)
		local d=CB.def(id)
		return d~=nil and (book.owned[id] or 0)+(reserved or 0)<(if d.maxCopies==1 then 1 else 9)
	end

	local function paidReservations(state)
		local pending = state.stats.tavernTierBox
		local reserved = {}
		if pending then
			local pool = chest.pool(D,pending.region,true)
			for _, id in pending.ids do
				if pool[id] then reserved[id]=1 end
			end
		end
		return reserved
	end
	local function shopAccess(state)
		local port=D.Ports.Ports[state.portId]
		-- The existing dock menu exposes an ordinary tavern at each open port; specialized interiors are optional.
		if not port or not D.PortEras.isOpen(state.portId,S.State.year(state)) then
			return {},{},{"항구의 주점에서 구매할 수 있어요","항구의 주점에서 구매할 수 있어요","항구의 주점에서 구매할 수 있어요","항구의 주점에서 구매할 수 있어요","항구의 주점에서 구매할 수 있어요"}
		end
		local regional=chest.shopRegion(D,port)
		local regions=if regional then {regional,"neutral"} else {"neutral"}
		local allowed,reasons={},{}
		local performance=state.stats.cardShopTradeProfit and state.stats.cardShopTradeProfit[port.country]
		local net,peak=math.floor(performance and performance.net or 0),performance and performance.peak or 0
		for tier=1,5 do
			local need=chest.ShopTradeRequired[tier]
			allowed[tier]=peak>=need
			reasons[tier]=if allowed[tier] then "" else string.format("이 나라 누적 교역 순이익 %d / %d코인",net,need)
		end
		return regions,allowed,reasons
	end

	-- 보상은 남아 있어도 다른 정상 획득으로 이전 후보가 모두 한도에 닿을 수 있다.
	-- 아직 고를 수 있는 후보가 있으면 저장된 선택권과 토큰을 그대로 보존한다.
	local function canTakeEarnedChoice(book, source, offer, id, reserved)
		return if source == "practice" and offer.battleBox then CB.practiceRewardEligible(book, id, reserved)
			else CB.routineEligible(book, id, reserved)
	end

	local function canUseStoredOffer(book, source, offer)
		if not offer or offer.faction ~= book.faction then return false end
		for _, id in offer.ids do
			if canTakeEarnedChoice(book, source, offer, id) then return true end
		end
		return false
	end

	function C.routineView(state, book)
		local r = CB.routineState(book)
		local today = utcDay()
		local duel = activeDuels[state]
		local shopRegions,shopAllowed,shopReasons=shopAccess(state)
		local function read(offer)
			return offer and { token = offer.token, ids = offer.ids, order = offer.order, tier=offer.tier,region=offer.region } or nil
		end
		return {
			practice = if r.practiceChests > 0 and canUseStoredOffer(book, "practice", r.practice) then read(r.practice) else nil,
			duel = if r.duelCredits > 0 and canUseStoredOffer(book, "duel", r.duel) then read(r.duel) else nil,
			tavern = read(state.stats.tavernTierBox or r.tavern),
			practiceCredit = r.practiceChests > 0, practiceChests = r.practiceChests,
			practiceEarnedToday = (r.practiceDay or 0) >= today, duelCredits = r.duelCredits,
			rounds = 0, roundsPerCard = CB.DUEL_ROUNDS_PER_CARD, duelLeft = 0,
			price = CB.TAVERN_CARD_PRICE, prices=chest.ShopPrices, regions=shopRegions, shopAllowed=shopAllowed, shopReasons=shopReasons, nextOrder = r.tavernOrder + 1,
		}, duel, finishedDuels[state]
	end

	-- 원래 일반 연습 보상은 현재 일일 상자와 별개다. 예전 선택권은 여전히 기본 카드만 낸다.
	local function drawLegacyPractice(book, reserved, rng)
		local fresh, owned = {}, {}
		for id in D.BoardingCards.Units do
			if CB.routineEligible(book, id) and not (reserved[id] and (book.owned[id] or 0)+reserved[id] >= (if CB.def(id).maxCopies==1 then 1 else 9)) then
				table.insert(if (book.owned[id] or 0)==0 then fresh else owned, id)
			end
		end
		table.sort(fresh)
		table.sort(owned)
		local ids={}
		while #ids<3 do
			local list=if #fresh>0 then fresh else owned
			if #list==0 then break end
			table.insert(ids,table.remove(list,math.clamp(math.floor(rng()*#list)+1,1,#list)))
		end
		return if #ids>0 then ids else nil
	end

	local function sameGradeRoll(grade, rng)
		local previousWeight=0
		for index,weight in chest.Weights[1] do
			if index==grade and weight>0 then
				local first=true
				return function()
					if first then
						first=false
						return (previousWeight+0.5)/100
					end
					return rng()
				end
			end
			previousWeight+=weight
		end
		return nil
	end

	local function openEarned(state, book, source, rng)
		local r = CB.routineState(book)
		local reserved = paidReservations(state)
		if source == "duel" and r.duelCredits > 0 then
			local previous = r.duel
			if not previous or canUseStoredOffer(book, source, previous) then return CB.routineOffer(book, source, rng, reserved) end
			r.duel = nil
			local fresh = CB.routineOffer(book, source, rng, reserved)
			if not fresh then r.duel = previous end -- 새 후보를 못 만들면 기존 미수령 상태도 보존한다.
			return fresh
		end
		if source ~= "practice" or r.practiceChests <= 0 then return nil end
		local previous = r.practice
		if canUseStoredOffer(book, source, previous) then return previous end
		if not chest or not D.BoardingCards.collectionRarity then return nil end
		local pool, neutral = chest.pool(D, book.faction)
		local grades = {}
		for _, other in { "tavern", "duel" } do
			local pending = r[other]
			for _, id in pending and pending.ids or {} do reserved[id] = (reserved[id] or 0) + 1 end
		end
		local legacy=previous~=nil and previous.battleBox~=true
		local roll=rng
		local ids
		if legacy then
			ids=drawLegacyPractice(book,reserved,rng)
		else
			-- 예전 당일 상자는 저장된 세 후보의 최고 등급을 유지한다. 새 등급 추첨은 하지 않는다.
			local fixedGrade=nil
			if previous then
				for _,id in previous.ids do fixedGrade=math.max(fixedGrade or 0,pool[id] or 0) end
				roll=if fixedGrade and fixedGrade>0 then sameGradeRoll(fixedGrade,rng) else nil
				if not roll then return nil end
			end
			local eligible,lowNeutral=0,false
			local maxLow=if fixedGrade then math.min(2,fixedGrade) else 1
			for id, grade in pool do
				if CB.practiceRewardEligible(book, id, reserved[id]) then
					grades[grade]=(grades[grade] or 0)+1
					if not fixedGrade or grade<=fixedGrade then eligible+=1 end
					if grade<=maxLow and neutral[id] then lowNeutral=true end
				else pool[id]=nil end
			end
			-- 동일 등급으로 다시 열 수 없으면 상자와 예전 후보를 그대로 보존한다.
			if not lowNeutral or (if fixedGrade then eligible<3 or not grades[fixedGrade]
				else (grades[1] or 0)<3 or not grades[2] or not grades[3]) then return nil end
			ids=chest.draw(pool,1,roll,neutral)
		end
		if not ids then return nil end
		r.sequence += 1
		r.practice = { token = r.sequence, ids = ids, faction = book.faction, battleBox = if legacy then nil else true }
		return r.practice
	end

	function handlers.CardRoutineOffer(state, p, ctx)
		local source = type(p) == "table" and p.source
		if source ~= "practice" and source ~= "duel" then return false, "고를 보상이 없어요" end
		local offer = openEarned(state, C.get(state), source, rngOf(ctx))
		return if offer then true else false, if offer then "" elseif source == "practice" then "지금은 담을 수 있는 연습 카드 후보가 부족해요" else "현재 받을 수 있는 기본 카드가 없어요"
	end

	function handlers.CardRoutineClaim(state, p, ctx)
		if type(p) ~= "table" or type(p.token) ~= "number" or type(p.id) ~= "string"
			or (p.source ~= "practice" and p.source ~= "duel" and p.source ~= "tavern") then
			return false, "잘못된 카드 선택이에요"
		end
		local book = C.get(state)
		local r, source = CB.routineState(book), p.source
		local shop=source=="tavern" and state.stats.tavernTierBox
		if shop and shop.token==p.token then
			if not table.find(shop.ids,p.id) then return false,"이미 처리되었거나 상자에 없는 후보예요" end
			local pool=chest.pool(D,shop.region,true)
			local function finish()
				state.stats.tavernTierBox=nil
				if r.tavern and (r.tavern.order==shop.order or r.tavern.token==shop.token) then r.tavern=nil end
			end
			if not pool[p.id] or not shopClaimable(book,p.id) then
				for _,id in shop.ids do
					if pool[id] and shopClaimable(book,id) then return false,"이 후보는 받을 수 없어요. 다른 후보를 고르세요" end
				end
				local amount=chest.shopPaidAmount(shop)
				if not amount then return false,"이전 구매 금액을 확인할 수 없어 상자를 보관했어요. 코인은 추가 차감되지 않아요" end
				-- Do not silently lose a partial refund to the existing save balance limit.
				if state.coins>1000000000-amount then return false,"코인 보유 한도 때문에 환불을 미뤘어요. 상자는 그대로예요" end
				finish()
				state.coins+=amount
				return true,string.format("받을 수 있는 후보가 없어 구매한 %d코인을 돌려받았어요",amount)
			end
			if not CB.grant(book,p.id,1) then return false,"이 카드를 선택할 수 없어요" end
			book.lastGranted=p.id
			finish()
			return true,"배틀 카드 획득: "..CB.def(p.id).name
		end
		local offer = r[source]
		if not offer or offer.token ~= p.token or offer.faction ~= book.faction
			or not table.find(offer.ids, p.id) or (source == "practice" and r.practiceChests <= 0)
			or (source == "duel" and r.duelCredits <= 0) then return false, "이미 처리되었거나 다른 카드 선택이에요" end
		if not canTakeEarnedChoice(book, source, offer, p.id) then
			if (source == "practice" or source == "duel") and not canUseStoredOffer(book, source, offer) then
				return false, "이전 후보가 모두 보유 한도예요. 보상은 그대로이니 다시 열어 주세요"
			end
			return false, "이 카드의 보유 한도에 도달했어요. 다른 후보를 골라 주세요"
		end
		-- Old saves may already overlap at the last copy. Preserve the paid
		-- options first, but never spend or reroll the blocked earned credit.
		local paid = paidReservations(state)
		if not canTakeEarnedChoice(book, source, offer, p.id, paid[p.id]) then
			return false, "구매한 상자에 남겨 둔 카드예요. 구매 상자 먼저 처리하거나 다른 후보를 고르세요"
		end
		if not CB.grant(book, p.id, 1) then return false, "이 카드는 받을 수 없어요" end
		book.lastGranted, r[source] = p.id, nil
		if source == "practice" then
			r.practiceChests = math.max(0, r.practiceChests - 1)
		elseif source == "duel" then
			r.duelCredits = math.max(0, r.duelCredits - 1)
			openEarned(state, book, "duel", rngOf(ctx))
		end
		return true, (if source == "practice" and offer.battleBox then "배틀카드 획득: " else "기본 카드 획득: ") .. CB.def(p.id).name
	end

	-- A practice contest belongs to this live server session, never to the save or
	-- the ordinary duel loop. Only the existing UTC reward ledger persists.
	local activePractice = setmetatable({}, { __mode = "k" })
	local practiceVerdict = setmetatable({}, { __mode = "k" })
	local function practiceDay(ctx)
		local clock = ctx and ctx.practiceTime
		local timestamp = if type(clock) == "function" then clock() else os.time()
		if type(timestamp) ~= "number" or not (timestamp >= 0 and timestamp <= 86400 * 1000000000) then return nil end
		return math.floor(timestamp / 86400)
	end

	function C.practiceBook(state)
		local faction = D.BoardingCards.factionOf(state.nationId)
		return { ids = CB.practiceDeckIds(faction), tier = {}, bonus = {}, faction = faction, practice = true }
	end

	function C.practiceView(state, ctx)
		local round, today = activePractice[state], practiceDay(ctx)
		local public = nil
		if round and round.day == today then
			-- Do not share the authoritative loaner deck with other service consumers.
			local book = round.book
			public = { id = round.id, seed = round.seed,
				book = { ids = table.clone(book.ids), tier = {}, bonus = {}, faction = book.faction, practice = true } }
		end
		local result = practiceVerdict[state]
		return public, if result and result.day == today then { id = result.id, winner = result.winner } else nil
	end

	function handlers.CardPracticeStart(state, _p, ctx)
		local today = practiceDay(ctx)
		local previous = activePractice[state]
		if today ~= nil and previous and previous.day == today then return true, "" end
		activePractice[state], practiceVerdict[state] = nil, nil
		local issue = ctx and ctx.practiceMatchId
		if today == nil or type(issue) ~= "function" then return false, "오늘 연습전의 서버 확인을 시작할 수 없어요." end
		local issued, id = pcall(issue)
		if not issued or type(id) ~= "string" or #id ~= 36 or not string.match(id, "^[%x%-]+$") then
			return false, "오늘 연습전의 서버 확인을 시작할 수 없어요."
		end
		local seed = math.floor(math.clamp(rngOf(ctx)(), 0, 1) * 2147483645) + 1
		activePractice[state] = { id = id, seed = seed, day = today, book = C.practiceBook(state) }
		return true, ""
	end

	-- NavalBattle records only these finite, bounded tuples. The actual legal
	-- moves, turn order and win are still determined solely by engine replay.
	local function practiceEvidence(actions)
		if type(actions) ~= "table" or #actions < 1 or #actions > 200 then return false end
		local count, limit = 0, #actions
		for n, move in pairs(actions) do
			count += 1
			if count > limit or type(n) ~= "number" or n % 1 ~= 0 or n < 1 or n > limit
				or type(move) ~= "table" then return false end
			local command = move[1]
			local fields = 1
			if command == "p" or command == "m" then
				local index = move[2]
				if type(index) ~= "number" or not (index >= 1 and index <= 200) or index % 1 ~= 0 then return false end
				fields = if command == "m" and move[3] == "opening" then 3 else 2
			elseif command ~= "s" and command ~= "l" then
				return false
			end
			for k in pairs(move) do
				if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > fields then return false end
			end
		end
		return count == limit
	end

	function handlers.CardPractice(state, p, ctx)
		local round = activePractice[state]
		if not round or type(p) ~= "table" or p.matchId ~= round.id then return false, "서버에서 확인한 연습전을 먼저 시작해 주세요." end
		activePractice[state] = nil -- a matched token is spent even for incomplete or losing evidence
		local today = practiceDay(ctx)
		if today ~= round.day then return false, "날짜가 바뀌었어요. 오늘 연습전을 새로 시작해 주세요." end
		if not practiceEvidence(p.actions) then return false, "연습전 기록을 확인하지 못했어요." end
		local match = D.BoardingCards.replay("boarding", round.seed, { faction = round.book.faction, book = round.book }, {}, p.actions)
		if not match then return false, "연습전 기록이 규칙에 맞지 않아요." end
		practiceVerdict[state] = { id = round.id, day = today, winner = match.winner }
		if match.winner ~= "me" then return false, "아직 이기지 못했어요. 다시 도전!" end
		local book = C.get(state)
		book.practiceDone = true -- 입문 의뢰 조건과 일일 상자는 별개다.
		local progress = CB.routineState(book)
		if (progress.practiceDay or 0) >= today then return true, "연습전 승리! 오늘 상자는 이미 받았어요" end
		progress.practiceDay = today
		progress.practiceChests += 1
		return true, "연습전 승리! 오늘의 카드 상자 1개 획득"
	end

	function handlers.CardStarterLoanReview(state)
		local active,why=S.Quest.beginAction(state,D.Quests.ById.intro_card_1,"starter")
		if not active then return false,why end
		active.delivered = 1 -- 대여 안내 확인만 기록한다. 소장·편성·보상 카드는 없다.
		return true, "입문 대여 덱을 확인했어요. 연습전부터 시작해 보세요"
	end

	-- 시작 때 양쪽 덱과 무작위 시드를 고정한다. 현재 편성으로 이후 재검증하지 않는다.
	function handlers.CardDuelStart(state, p, ctx)
		local questId = type(p) == "table" and type(p.questId) == "string" and p.questId or nil
		local quest=questId and D.Quests.ById[questId]
		if questId and (not quest or quest.kind~="duel_leader") then return false,"이어갈 이야기 대결이 아니에요" end
		if quest and not quest.cardAcquisitionRegion then
			local leader=D.BoardingCards.Leaders[quest.leaderId]
			local faction=quest.duelFaction or (leader and leader.faction)
			if not leader or not faction or faction=="lost" or not D.BoardingCards.Factions[faction]
				or not S.Quest.beginAction(state,quest,"duel") then return false,"이야기의 앞 단계와 대결 장소를 먼저 확인해 주세요" end
		end
		local foe=D.Quests.Kit.duelFoe(D,state,questId)
		if foe and foe.faction == "lost" then return false, "미지의 땅 진영은 아직 사용할 수 없어요" end
		if quest and quest.cardAcquisitionRegion and (not foe or not S.Quest.visible(state, quest)) then
			return false, "해당 항구에서 카드 이야기의 앞 단계를 먼저 끝내 주세요"
		end
		local spec, book = C.deckSpec(state), C.get(state)
		local introQuest=D.Quests.ById.intro_card_3
		local introLoan=not questId and S.Quest.readyForAction(state,introQuest,"starter")
		local loaned = not CB.validateDeck(book, spec.ids)
		if loaned then
			if not foe and not introLoan then return false, "일반 대결은 소장 덱이 필요해요. 카드 상자에서 카드를 모아 주세요" end
			local lesson = C.practiceBook(state)
			spec = { ids = lesson.ids, tier = {}, bonus = {}, faction = lesson.faction, leader = book.leader, loaned = true }
		end
		spec.ids, spec.tier, spec.bonus = table.clone(spec.ids), table.clone(spec.tier), table.clone(spec.bonus)
		local extra = if loaned then {} else table.clone(S.Battle.deckCache[state] or {})
		local sequence = CB.routineState(book)
		sequence.duelOrder += 1
		local randomSeed = math.floor(rngOf(ctx)() * 1000000) + 1
		if introLoan then S.Quest.beginAction(state,introQuest,"starter") end
		activeDuels[state] = { id = sequence.duelOrder, seed = randomSeed, book = spec, extra = extra, foe = foe, introLoan = loaned and introLoan }
		finishedDuels[state] = nil
		return true, ""
	end

	function handlers.CardDuelEnd(state, p)
		local duel = activeDuels[state]
		local actions = type(p) == "table" and p.actions
		if not duel or type(actions) ~= "table" or #actions > 200 or p.duelId ~= duel.id or p.seed ~= duel.seed then
			return false, "진행 중인 카드 대결이 없어요"
		end
		activeDuels[state] = nil -- 검증/보상 모두 한 번만. 클라이언트 승수나 결과는 읽지 않는다.
		local r = D.BoardingCards.replay("boarding", duel.seed, {
			deckCards = duel.extra, faction = duel.book.faction, book = duel.book,
		}, duel.foe or {}, actions)
		if not r then return false, "카드 기록이 규칙에 맞지 않아요" end
		local wonRounds = r.wonRounds and r.wonRounds.me or 0
		finishedDuels[state] = { winner = r.winner, rounds = wonRounds }
		if duel.foe then
			local quest = duel.foe.questId and D.Quests.ById[duel.foe.questId]
			if quest and quest.cardAcquisitionRegion then
				if r.winner == "me" and not S.Quest.recordCardAcquisitionWin(state, duel.foe) then
					return false, "지정 항구에서 시작한 이야기 대결만 기록할 수 있어요"
				end
				return true, if r.winner == "me" then "대륙 카드 도전 승리!" elseif r.winner == "draw" then "비겼어요" else "졌어요"
			end
			if r.winner == "me" then D.Quests.Kit.recordDuelWin(state, duel.foe.leader) end
			return true, if r.winner == "me" then "이야기 대결 승리!" elseif r.winner == "draw" then "비겼어요" else "졌어요"
		end
		if duel.introLoan then
			local active = state.quests.active.intro_card_3
			if active and r.winner == "me" then active.delivered = 1 end
			return true, if r.winner == "me" then "입문 대여 대결 승리!" elseif r.winner == "draw" then "입문 대여 대결 무승부" else "입문 대여 대결 패배"
		end
		-- 일반 대결은 계속 할 수 있다. 신규 카드·코인 보상만 보류한다.
		local intro = state.quests.active.intro_card_3
		if intro and r.winner == "me" then intro.delivered = 1 end
		return true, if r.winner == "me" then "카드 대결 승리!" elseif r.winner == "draw" then "비겼어요." else "카드 대결 패배."
	end

	-- 기존 주점과 선장실은 같은 카드 상인, 같은 저장 장부와 게임 코인을 사용한다.
	function handlers.CardTavern(state, p, ctx)
		local order=type(p)=="table" and p.order
		if type(order)~="number" or order<1 or order%1~=0 then return false,"상자 구매를 확인해 주세요" end
		local book=C.get(state)
		local r=CB.routineState(book)
		local pending=state.stats.tavernTierBox or r.tavern
		if pending then
			return pending.order==order,"이미 산 상자에서 한 장을 골라 주세요"
		end
		if order~=r.tavernOrder+1 then return false,"이미 처리된 구매예요. 상점을 다시 열어 주세요" end
		local tier=if p.tier==nil then 1 else p.tier
		local regions,allowed,reasons=shopAccess(state)
		local region=if p.region==nil then regions[1] else p.region
		local quote=chest.newShopPayment(tier,order,r.sequence+1)
		local price=quote and quote.amount
		if not price then return false,"상자 등급을 확인해 주세요" end
		if #regions==0 then return false,"항구의 주점에서 구매할 수 있어요" end
		if type(region)~="string" or not table.find(regions,region) then return false,"그 진영 상자는 해당 지역 항구에서 살 수 있어요" end
		if not allowed[tier] then return false,reasons[tier] end
		if state.coins<price then return false,"코인이 부족해요" end
		local pool,neutral=chest.pool(D,region,true)
		local reserved={}
		for _,source in {"practice","duel","tavern"} do
			local offer=r[source]
			if offer and offer.faction==book.faction and (source~="practice" or r.practiceChests>0)
				and (source~="duel" or r.duelCredits>0) then
				for _,id in offer.ids do
					if canTakeEarnedChoice(book,source,offer,id) then reserved[id]=(reserved[id] or 0)+1 end
				end
			end
		end
		for id in pool do if not shopClaimable(book,id,reserved[id]) then pool[id]=nil end end
		if not chest.canBuy(pool,tier,neutral) then return false,"이 등급의 받을 수 있는 후보가 부족해요. 코인은 쓰지 않았어요" end
		local ids=chest.draw(pool,tier,rngOf(ctx),neutral,book.owned)
		if not ids then return false,"후보를 구성할 수 없어 코인은 사용하지 않았어요" end
		r.sequence+=1
		r.tavernOrder=order
		state.coins-=price
		state.stats.tavernTierBox={token=r.sequence,order=order,ids=ids,tier=tier,region=region,payment=quote}
		return true,chest.Names[tier].." 상자를 샀어요. 세 후보 중 한 장을 골라 주세요",r.sequence
	end

	function handlers.CardUpgrade(state, p)
		local id = type(p) == "table" and p.id
		if type(id) ~= "string" then return false, "잘못된 요청" end
		local ok, msg, cost = CB.upgrade(C.get(state), id, state.coins)
		if ok then state.coins -= cost end
		return ok, msg
	end

	function handlers.CardSetDeck(state, p)
		local ids = type(p) == "table" and p.ids
		if type(ids) ~= "table" or #ids > 60 then return false, "잘못된 요청" end
		local list = {}
		for _, id in ids do
			if type(id) ~= "string" then return false, "잘못된 요청" end
			table.insert(list, id)
		end
		return CB.setDeck(C.get(state), list)
	end

	function handlers.CardSetLeader(state, p)
		local id = type(p) == "table" and p.id
		if type(id) ~= "string" then return false, "잘못된 요청" end
		local book = C.get(state)
		local faction = D.BoardingCards.factionOf(state.nationId)
		local prev = book.leader
		local ok, msg = CB.setLeader(book, faction, id)
		if not ok then return false, msg end
		-- 지도자를 바꾸면 보급 한도가 달라지므로, 지금 덱이 넘치면 되돌린다
		if book.deck then
			local valid, why = CB.validateDeck(book, book.deck)
			if not valid then
				book.leader = prev
				return false, "이 지도자로는 지금 덱의 보급이 모자라요: " .. tostring(why)
			end
		end
		return true, msg
	end

	function handlers.CardRecommend(state, p)
		local style = type(p) == "table" and p.style
		if style ~= "rush" and style ~= "gun" and style ~= "balance" then return false, "잘못된 요청" end
		local book = C.get(state)
		local ids = CB.recommend(book, style)
		if not ids then return false, "카드가 모자라 추천 덱을 만들 수 없어요" end
		local ok, msg = CB.setDeck(book, ids)
		if not ok then return false, msg end
		return true, string.format("%s을(를) 짰다: %s", CB.RECOMMEND[style].name, CB.RECOMMEND[style].text)
	end

	function handlers.CardSlotSave(state, p)
		if type(p) ~= "table" or type(p.slot) ~= "number" or type(p.ids) ~= "table" or #p.ids > 60 then return false, "잘못된 요청" end
		local list = {}
		for _, id in p.ids do
			if type(id) ~= "string" then return false, "잘못된 요청" end
			table.insert(list, id)
		end
		return CB.saveSlot(C.get(state), math.floor(p.slot), p.name, list)
	end

	function handlers.CardSlotUse(state, p)
		if type(p) ~= "table" or type(p.slot) ~= "number" then return false, "잘못된 요청" end
		return CB.useSlot(C.get(state), math.floor(p.slot))
	end

	function handlers.CardAutoDeck(state)
		C.get(state).deck = nil
		return true, "자동 덱으로 되돌렸다 (가진 카드로 이야기 조합을 먼저 맞춰요)"
	end

	return C
end

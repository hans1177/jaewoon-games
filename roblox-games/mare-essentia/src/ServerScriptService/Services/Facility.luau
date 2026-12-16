--!nonstrict
-- 항구 시설: 은행(예금·대출), 상인 길드(운송 계약), 왕궁(알현·작위).

return function(D, S)
	local F = D.Facilities
	local handlers = {}

	local function hereLevel(state)
		return S.Harbor.level(state)
	end

	local function hasHere(state, kind)
		local minimum = F.visitMinimum(kind, state.portId)
		local development = if minimum and minimum > 1 then S.Village.portDev(state, state.portId) else nil
		return F.has(kind, state.portId, hereLevel(state), development and development.level)
	end

	-- 은행 --------------------------------------------------------------

	-- 30일마다 복리로 이자를 정산한다. 여러 번 호출해도 같은 기간은 한 번만 정산된다.
	local function accrue(state)
		local b = state.bank
		-- 미래 정산 날짜가 저장된 경우 실제 현재 날짜부터 정상 정산을 재개한다.
		if b.lastDay > state.day then b.lastDay = state.day end
		if b.deposit <= 0 and b.loan <= 0 then
			b.lastDay = state.day
			return
		end
		local periods = math.floor((state.day - b.lastDay) / F.BANK.PERIOD_DAYS)
		if periods > 0 then
			local level = hereLevel(state)
			local bankRateAvailable = table.find(F.bank, state.portId) ~= nil or level >= F.BANK_OPEN_LEVEL
			local bk = F.bankAt(if bankRateAvailable then level else 1)
			b.deposit = math.floor(b.deposit * (1 + bk.depositRate) ^ periods)
			b.loan = math.ceil(b.loan * (1 + bk.loanRate) ^ periods)
			b.lastDay += periods * F.BANK.PERIOD_DAYS
		end
	end

	local function loanLimit(state)
		local mult = F.bankAt(if hasHere(state, "bank") then hereLevel(state) else 1).loanMult
		return math.floor((F.BANK.LOAN_BASE + state.fame * F.BANK.LOAN_PER_FAME) * mult)
	end

	local function parse(p)
		local n = type(p) == "table" and p.amount
		if type(n) ~= "number" or n ~= n or n == math.huge or n < 1 then
			return nil
		end
		return math.floor(math.min(n, 1e9))
	end

	local function bankGuard(state, p): (number?, string?)
		if not hasHere(state, "bank") then
			return nil, "이 항구에는 은행이 없어요"
		end
		local n = parse(p)
		if not n then
			return nil, "잘못된 금액이에요"
		end
		accrue(state)
		return n
	end

	function handlers.Deposit(state, p)
		local n: any, err = bankGuard(state, p)
		if not n then
			return false, err
		end
		n = math.min(n, state.coins)
		if n <= 0 then
			return false, "맡길 코인이 없어요"
		end
		state.coins -= n
		state.bank.deposit += n
		return true, string.format("%d코인을 예금했다 (잔액 %d)", n, state.bank.deposit)
	end

	function handlers.Withdraw(state, p)
		local n: any, err = bankGuard(state, p)
		if not n then
			return false, err
		end
		n = math.min(n, state.bank.deposit)
		if n <= 0 then
			return false, "찾을 예금이 없어요"
		end
		state.bank.deposit -= n
		state.coins += n
		return true, string.format("%d코인을 찾았다 (잔액 %d)", n, state.bank.deposit)
	end

	function handlers.Borrow(state, p)
		local n: any, err = bankGuard(state, p)
		if not n then
			return false, err
		end
		local room = loanLimit(state) - state.bank.loan
		n = math.min(n, room)
		if n <= 0 then
			return false, "대출 한도를 넘었어요 (명성이 높을수록 한도가 늘어요)"
		end
		state.bank.loan += n
		state.coins += n
		return true, string.format("%d코인을 빌렸다 (빚 %d, 현재 항구 기준 %d일마다 이자 %.2f%%)", n, state.bank.loan, F.BANK.PERIOD_DAYS, F.bankAt(hereLevel(state)).loanRate * 100)
	end

	function handlers.Repay(state, p)
		local n: any, err = bankGuard(state, p)
		if not n then
			return false, err
		end
		n = math.min(n, state.bank.loan, state.coins)
		if n <= 0 then
			return false, if state.bank.loan <= 0 then "갚을 빚이 없어요" else "코인이 부족해요"
		end
		state.bank.loan -= n
		state.coins -= n
		return true, string.format("%d코인을 갚았다 (남은 빚 %d)", n, state.bank.loan)
	end

	-- 길드 --------------------------------------------------------------

	local function hash(str, n)
		local h = 7
		for i = 1, #str do
			h = (h * 31 + string.byte(str, i)) % 2147483647
		end
		return (h * (n + 3) + n * 7919) % 2147483647
	end

	local function localFarmOrder(state)
		local order = D.ProductionChains.FarmOrders[state.portId]
		if not order or not D.PortEras.isOpen(state.portId, S.State.year(state)) then return nil end
		local input, output = D.Ports.Goods[order.input], D.Ports.Goods[order.output]
		if not input or not output or order.input == order.output then return nil end
		return order, input, output
	end

	local function farmWorkFee(state, order)
		return if S.CityInvestment then S.CityInvestment.workshopFee(state, order.fee) else order.fee
	end

	local function farmWorkBlock(state, order)
		if (state.cargo[order.input] or 0) < order.inputQty then return "원료 화물을 먼저 확보해 주세요." end
		if state.coins < farmWorkFee(state, order) then return "가공비가 부족해요." end
		if S.State.cargoUsed(state) - order.inputQty + 1 > S.State.cargoCapacity(state) then return "화물칸이 부족해요." end
		return nil
	end

	local function farmWorkshopView(state)
		local order, input, output = localFarmOrder(state)
		if not order then return nil end
		return { id = order.id, title = order.title, inputName = input.name, outputName = output.name,
			inputQty = order.inputQty, have = state.cargo[order.input] or 0, fee = farmWorkFee(state, order),
			blocked = farmWorkBlock(state, order) }
	end

	function handlers.ProcessFarmWork(state, payload)
		local order, _, output = localFarmOrder(state)
		if not order or type(payload) ~= "table" or payload.workOrder ~= order.id then
			return false, "이 항구에서 할 수 있는 공방 작업이 아니에요."
		end
		local blocked = farmWorkBlock(state, order)
		if blocked then return false, blocked end
		-- All validation precedes a single non-yielding settlement. Do not call the market or grant a reward.
		local owned = state.cargo[order.output] or 0
		local oldCost = (state.basis[order.output] or 0) * owned
		local fee = farmWorkFee(state, order)
		local workCost = (state.basis[order.input] or D.Ports.Goods[order.input].basePrice) * order.inputQty + fee
		S.State.removeCargo(state, order.input, order.inputQty)
		state.coins -= fee
		state.cargo[order.output] = owned + 1
		state.basis[order.output] = (oldCost + workCost) / (owned + 1)
		return true, string.format("%s 1개를 화물칸에 실었어요. 가공비 %d코인.", output.name, fee)
	end

	-- Keep guild offers, indices and the early-guild gate independent of the public workshop.
	local function offers(state)
		local list = {}
		if not hasHere(state, "guild") then return list end
		local port = D.Ports.Ports[state.portId]
		local goods = port.produces
		-- Milk is a local workshop input; preserve Amsterdam's existing seeded guild list.
		if port.id == "amsterdam" and table.find(goods, "milk") then
			goods = table.clone(goods)
			table.remove(goods, table.find(goods, "milk"))
		end
		local slot = math.floor(state.day / F.GUILD.REFRESH_DAYS)
		local targets = {}
		local year = S.State.year(state)
		for portId, p in D.Ports.Ports do
			if portId ~= port.id and D.PortEras.isOpen(portId, year) and not S.Sailing.regionBlock(state, p) then
				table.insert(targets, portId)
			end
		end
		if #targets == 0 or #goods == 0 then return list end
		table.sort(targets)
		for i = 1, F.GUILD.OFFERS do
			local h = hash(port.id .. slot, i)
			local goodId = goods[h % #goods + 1]
			-- 그 상품을 필요로 하는 항구를 우선 고른다
			local wanting = {}
			for _, t in targets do
				if table.find(D.Ports.Ports[t].demands, goodId) then
					table.insert(wanting, t)
				end
			end
			local pool = if #wanting > 0 then wanting else targets
			local toId = pool[(h // 7) % #pool + 1]
			local amount = 5 + (h // 13) % 11
			local good = D.Ports.Goods[goodId]
			table.insert(list, {
				index = i,
				goodId = goodId,
				goodName = good.name,
				amount = amount,
				toPortId = toId,
				toPortName = D.Ports.Ports[toId].name,
				reward = math.floor(amount * good.basePrice * F.GUILD.PREMIUM),
				fame = math.ceil(amount / 5),
			})
		end
		return list
	end

	local function farmDeliveryOffer(state)
		local order, _, output = localFarmOrder(state)
		if not order then return nil end
		local target = D.Ports.Ports[order.toPort]
		if not target or not D.PortEras.isOpen(order.toPort, S.State.year(state))
			or S.Sailing.regionBlock(state, target) then return nil end
		local amount = D.ProductionChains.FarmDeliveryAmount
		return { goodId = order.output, goodName = output.name, amount = amount,
			toPortId = order.toPort, toPortName = target.name, reward = math.floor(output.basePrice * amount * 1.35),
			fame = 1, workOrder = order.id, buyer = order.buyer }
	end

	local function contractExpired(state)
		local c = state.contract
		if c and state.day > c.deadline then
			state.contract = nil
			return true
		end
		return false
	end

	function handlers.AcceptContract(state, p)
		if type(p) ~= "table" then return false, "잘못된 요청" end
		local public = p.workOrder ~= nil
		if public then
			if type(p.workOrder) ~= "string" or p.index ~= nil then return false, "잘못된 요청" end
		elseif not hasHere(state, "guild") then
			return false, "이 항구에는 길드가 없어요"
		end
		contractExpired(state)
		if state.contract then
			return false, "이미 진행 중인 계약이 있어요"
		end
		local o: any
		if public then
			o = farmDeliveryOffer(state)
			if not o or o.workOrder ~= p.workOrder then
				return false, "현재 항구에서 납품 주문을 다시 확인해 주세요."
			end
		else
			o = type(p.index) == "number" and offers(state)[math.floor(p.index)]
			if not o then return false, "잘못된 요청" end
		end
		state.contract = {
			goodId = o.goodId, amount = o.amount, toPortId = o.toPortId, reward = o.reward, fame = o.fame,
			deadline = state.day + F.GUILD.DEADLINE_DAYS, workOrder = o.workOrder,
		}
		return true, string.format("계약 체결: %s %d개를 %s까지 (기한 %d일)", o.goodName, o.amount, o.toPortName, F.GUILD.DEADLINE_DAYS)
	end

	function handlers.TurnInContract(state)
		if contractExpired(state) then
			return false, "계약 기한이 지났어요"
		end
		local c = state.contract
		if not c then
			return false, "진행 중인 계약이 없어요"
		end
		if state.portId ~= c.toPortId then
			return false, string.format("%s에서 납품해야 해요", D.Ports.Ports[c.toPortId].name)
		end
		if (state.cargo[c.goodId] or 0) < c.amount then
			return false, "상품이 부족해요"
		end
		S.State.removeCargo(state, c.goodId, c.amount)
		state.coins += c.reward
		state.fame += c.fame
		if not c.workOrder then
			local intro=S.Quest.beginAction(state,D.Quests.ById.intro_contract_1,"starter")
			if intro then intro.delivered = 1 end
		end
		state.contract = nil
		local msgs = { string.format("납품 완료! +%d코인, 명성 +%d", c.reward, c.fame) }
		S.State.gainXp(state, "trade", math.floor(c.reward / 20), msgs)
		S.Perk.gainSpec(state, "trade", math.floor(c.reward / 25), msgs)
		return true, table.concat(msgs, "\n")
	end

	function handlers.AbandonContract(state)
		if not state.contract then
			return false, "진행 중인 계약이 없어요"
		end
		state.contract = nil
		state.fame = math.max(0, state.fame - 2)
		return true, "계약을 포기했다 (명성 -2)"
	end

	-- 항만청 ------------------------------------------------------------

	local function insurancePrice(state)
		return math.max(100, math.floor(D.Ships.Ships[state.ship.id].price * F.INSURANCE_RATE))
	end

	function handlers.BuyLicense(state)
		if not hasHere(state, "harbormaster") then
			return false, "이 항구에는 항만청이 없어요"
		end
		local lic = D.Ships.Licenses[state.license + 1]
		if not lic then
			return false, "이미 최고 면허예요"
		end
		if state.fame < lic.fame then
			return false, string.format("명성 %d이 필요해요 (지금 %d)", lic.fame, state.fame)
		end
		if state.coins < lic.fee then
			return false, string.format("수수료 %d코인이 필요해요", lic.fee)
		end
		state.coins -= lic.fee
		state.license += 1
		return true, string.format("'%s'를 받았다 (-%d). 등급 %d 배를 살 수 있다", lic.name, lic.fee, state.license + 1)
	end

	function handlers.BuyInsurance(state)
		if not hasHere(state, "harbormaster") then
			return false, "이 항구에는 항만청이 없어요"
		end
		if state.insured then
			return false, "이미 보험에 들었어요"
		end
		local price = insurancePrice(state)
		if state.coins < price then
			return false, string.format("보험료 %d코인이 필요해요", price)
		end
		state.coins -= price
		state.insured = true
		return true, string.format("해상 보험에 가입했다 (-%d). 패배해도 이번 한 번은 화물과 코인을 지킨다", price)
	end

	-- 왕궁 --------------------------------------------------------------

	-- 별도 국가 점수를 만들지 않는다. 실제 작위 또는 기존 직접 투자 장부만 평가한다.
	local ROYAL_GRANTS = {
		{ investment = 1800, bonus = 200, titleCoins = 350 }, { investment = 5000, bonus = 500, titleCoins = 850 },
		{ investment = 12000, bonus = 1000, titleCoins = 1800 }, { investment = 24000, bonus = 1500, titleCoins = 3500 },
	}

	local function royalGrantOffer(state)
		local year = S.State.year(state)
		local used = state.royalGrant
		local invested = 0
		for portId, paid in (state.harborPaid or {}) do
			local port = D.Ports.Ports[portId]
			if port and port.country == state.nationId then invested += paid end
		end
		local unused = math.max(0, invested - (used and used.investedThrough or 0))
		local investmentTier = 0
		for i, tier in ipairs(ROYAL_GRANTS) do
			if unused >= tier.investment then investmentTier = i else break end
		end
		local rank = math.clamp(state.title or 0, 0, #ROYAL_GRANTS)
		local title = F.TITLES[rank]
		local titleAmount = if rank > 0 then ROYAL_GRANTS[rank].titleCoins else 0
		local meritAmount = if investmentTier > 0 then ROYAL_GRANTS[investmentTier].bonus else 0
		local home = D.Ports.Nations[state.nationId]
		local culture = D.CultureRegions and D.CultureRegions.RegionByCountry[state.nationId]
		local europeanCourt = culture == "north_sea" or culture == "atlantic_europe" or (culture == "mediterranean" and state.nationId ~= "ottoman")
		local received = used ~= nil and used.year >= year
		local amount = titleAmount + meritAmount
		return {
			year = year, nation = home.name, title = title and title.name or nil, europeanCourt = europeanCourt,
			contribution = unused, minInvestment = ROYAL_GRANTS[1].investment,
			tiers = ROYAL_GRANTS, amount = if received then used.amount else amount,
			titleAmount = if received then used.titleAmount else titleAmount,
			meritAmount = if received then used.meritAmount else meritAmount,
			receivedYear = if received then used.year else nil,
			investedThrough = if investmentTier > 0 then invested else (used and used.investedThrough or 0),
			status = if received then "received" elseif amount == 0 then "ineligible" elseif state.coins + amount > 1e9 then "wallet" else "available",
		}
	end

	local function prepareRoyalGrant(state, expectedYear)
		if not hasHere(state, "palace") then return nil, "왕궁이나 총독 관저에서만 받을 수 있어요." end
		if state.pendingBattle or state.voyageBonusDays ~= nil then return nil, "항해와 전투를 마친 뒤 왕궁에서 받아 주세요." end
		local offer = royalGrantOffer(state)
		if expectedYear ~= offer.year then return nil, "연도가 바뀌었어요. 현재 연도의 후원 장부를 다시 열어 주세요." end
		if offer.status == "received" then return nil, "이미 올해 후원금을 받았어요." end
		if offer.status == "ineligible" then return nil, "작위 또는 미정산 소속국 항구 투자 실적이 필요해요." end
		if offer.status == "wallet" then return nil, "지갑에 후원금을 받을 공간이 없어요." end
		return offer
	end

	-- 개인이 납부한 실제 항구 투자와 기존 유료 치안 순찰만 근거로 삼는다.
	local function courtMerit(state, nationId)
		local paid, patrolled = 0, false
		for portId, amount in state.harborPaid or {} do
			local port = D.Ports.Ports[portId]
			if port and port.country == nationId then paid += amount end
		end
		for portId, order in state.order or {} do
			local port = D.Ports.Ports[portId]
			if port and port.country == nationId and (order.patrolDay or -1) >= 0 then patrolled = true; break end
		end
		return paid, patrolled
	end

	local TITLE_INVESTMENT = { 300, 1000, 3000, 10000 }
	local function courtTitle(state)
		local place = D.Ports.Ports[state.portId]
		local upcoming = F.TITLES[state.title + 1]
		if not (place and upcoming and hasHere(state, "palace")) then return nil end
		local minimum = TITLE_INVESTMENT[state.title + 1]
		local investment, patrolled = courtMerit(state, place.country)
		local merit = investment >= minimum or (state.title == 0 and patrolled)
		return { fame = state.fame, fameNeed = upcoming.fame, investment = investment, investmentNeed = minimum,
			patrolAccepted = state.title == 0, patrolled = patrolled, merit = merit, can = merit or state.fame >= upcoming.fame }
	end

	local function courtLetter(state, quest, hereOnly)
		local letter = quest and quest.courtLetter
		if not letter or not quest.portId or (hereOnly and (state.portId ~= quest.portId or not hasHere(state, "palace"))) then return nil end
		local port = D.Ports.Ports[quest.portId]
		if not port or not D.PortEras.isOpen(quest.portId, S.State.year(state)) then return nil end
		local phase
		if state.quests.done[quest.id] then phase = "done"
		elseif state.story[letter.legacyId] == 1 then phase = "legacy"
		elseif state.quests.active[quest.id] then phase = if state.quests.active[quest.id].delivered >= quest.amount then "report" else "survey"
		elseif state.storySeen["court_invite:" .. quest.id] or (state.fame >= letter.fame and courtMerit(state, port.country) >= letter.investment) then phase = "letter"
		else return nil end
		return {
			id = quest.id, name = quest.name, phase = phase, port = port.name, portId = port.id, siteId = quest.exploreSite,
			summary = quest.summary, text = quest.story, marks = "게임 속 창작 의뢰", rewardCoins = quest.rewardCoins,
			rewardCardId = quest.rewardCardId, contribution = courtMerit(state, port.country),
			fame = state.fame, fameNeed = letter.fame, contributionNeed = letter.investment,
		}
	end

	local COURT_ID = "q_royal_sound_survey"
	local function courtCurrent(state, hereOnly)
		return courtLetter(state, D.Quests.ById[COURT_ID], hereOnly)
	end

	local function courtMail(state)
		local letter = courtCurrent(state, false)
		if not letter or letter.phase ~= "letter" then return nil end
		return {
			from = F.palaceName(letter.portId), coins = 0, system = true,
			text = letter.text,
			document = { kind = "court", id = letter.id, portId = letter.portId, subject = letter.name, mark = letter.marks },
		}
	end

	local function courtInviteNew(state, msgs)
		local notice = "court_invite:" .. COURT_ID
		if state.storySeen[notice] then return false end
		local offer = courtCurrent(state, false)
		if not offer or offer.phase ~= "letter" then return false end
		state.storySeen[notice] = true -- 자격 확인 후 받은 서신은 재접속이나 명성 하락으로 사라지지 않는다.
		table.insert(msgs, string.format("[%s 왕궁 서신] 현지 실적이 확인됐습니다. 왕궁에서 봉인 서신을 확인해 주세요.", offer.port))
		return true
	end

	local function titleBonus(state)
		return state.title * F.TITLE_SELL_BONUS
	end

	function handlers.Audience(state)
		if not hasHere(state, "palace") then
			return false, "이 항구에는 왕궁이 없어요"
		end
		local nextTitle = F.TITLES[state.title + 1]
		if not nextTitle then
			return false, "이미 최고 작위예요"
		end
		local qualification = courtTitle(state)
		if not qualification or not qualification.can then
			return false, string.format("명성 %d 또는 이 나라의 실제 공헌 중 하나를 먼저 충족해 주세요.", nextTitle.fame)
		end
		state.title += 1
		state.coins += nextTitle.coins
		return true, string.format("%s에서 알현했다. '%s' 작위를 받았다! (+%d코인, 판매 비율 +%.1f%%)", F.palaceName(state.portId), nextTitle.name, nextTitle.coins, F.TITLE_SELL_BONUS * 100)
	end

	return {
		handlers = handlers,
		accrue = accrue,
		loanLimit = loanLimit,
		offers = offers,
		farmWorkshopView = farmWorkshopView,
		farmDeliveryOffer = farmDeliveryOffer,
		contractExpired = contractExpired,
		titleBonus = titleBonus,
		courtTitle = courtTitle,
		courtLetter = courtLetter,
		courtCurrent = courtCurrent,
		courtMail = courtMail,
		courtInviteNew = courtInviteNew,
		royalGrantOffer = royalGrantOffer,
		prepareRoyalGrant = prepareRoyalGrant,
		insurancePrice = insurancePrice,
	}
end

--!nonstrict
-- 항구 시설: 교역소 투자(발전 단계)와 주점 소문.

return function(D, S)
	local H = D.Harbor
	local T = D.TradeMath
	local handlers = {}

	local function invested(state, portId)
		return state.harbor[portId or state.portId] or 0
	end

	-- 발전 단계가 오르면서 새로 열린 특산품·교역품
	local function newlyOpen(port, before, after, year)
		local rid = D.Regions.of(port).id
		local out = {}
		for _, list in { H.producesOf(port.produces, rid, year), H.demandsOf(port.demands, rid, year, port.produces) } do
			for i, g in list do
				if H.unlockLevel(i) > before and H.unlockLevel(i) <= after then
					table.insert(out, g)
				end
			end
		end
		return out
	end

	local function levelAt(state, portId)
		return H.level(invested(state, portId))
	end

	-- 현지에서 생선을 생산하는 항구만 수산업 경로가 열린다.
	-- 일반 도시 성장/투자를 그대로 읽고 별도 소유권이나 출항 비용은 만들지 않는다.
	local function fishery(state, portId)
		portId = portId or state.portId
		local port = D.Ports.Ports[portId]
		if not port or port.coastal == false then return nil end
		local year = S.State.year(state)
		if not D.PortEras.isOpen(portId, year) then return nil end
		local region = D.Regions.of(port).id
		local position = table.find(H.producesOf(port.produces, region, year), "fish")
		local level = levelAt(state, portId)
		local effective = H.effLevel(level, S.Knowledge.techSum(state, portId))
		local forced = S.Knowledge.disciplineOpens(state, portId, "fish")
		local productionActive = position ~= nil and H.role(port, region, year, effective, "fish", forced) == "produce"
		local minimum = 2 -- 기존 일반 항구 발전표의 첫 승급 단계
		local required = if productionActive or not position then minimum else math.max(minimum, H.unlockLevel(position))
		return {
			portId = portId, basicOpen = true, advancedEligible = position ~= nil, open = level >= minimum and productionActive,
			level = level, requiredLevel = required, invested = invested(state, portId),
			nextAt = H.THRESHOLDS[required], productionActive = productionActive,
		}
	end

	-- 현재 항구에서 적용되는 보너스
	local function sellBonus(state)
		return H.SELL_BONUS[levelAt(state)]
	end

	local function costMult(state)
		return 1 - H.COST_DISCOUNT[levelAt(state)]
	end

	function handlers.Invest(state, p)
		local amount = p.amount
		local sectorPlan
		if type(amount) ~= "number" or not table.find(H.OPTIONS, amount) then
			return false, "잘못된 투자 금액이에요"
		end
		if amount > state.coins then
			return false, "코인이 부족해요"
		end
		if p.sector ~= nil then
			if not S.CityInvestment then return false, "이 분야 투자를 아직 할 수 없어요." end
			local why
			sectorPlan, why = S.CityInvestment.plan(state, p.sector, amount)
			if not sectorPlan then return false, why end
			if state.portId ~= sectorPlan.portId or state.coins < amount then return false, "항구와 투자 잔액을 다시 확인해 주세요." end
		end
		-- 지난 이자는 투자로 은행 단계가 바뀌기 전에 기존 금리로 정산한다.
		S.Facility.accrue(state)
		local before = levelAt(state)
		state.coins -= amount
		state.harbor[state.portId] = invested(state) + amount
		state.harborPaid = state.harborPaid or {}
		state.harborPaid[state.portId] = (state.harborPaid[state.portId] or 0) + amount
		local msgs = { string.format("%s에 %d코인을 투자했다", D.Ports.Ports[state.portId].name, amount) }
		local fame = math.floor(amount / 100)
		state.fame += fame
		table.insert(msgs, string.format("명성 +%d", fame))
		local after = levelAt(state)
		if after > before then
			table.insert(msgs, string.format("항구가 '%s'(으)로 발전했다!", H.NAMES[after]))
			for _, g in newlyOpen(D.Ports.Ports[state.portId], before, after, state.startYear + math.floor(state.day / 365)) do
				table.insert(msgs, string.format("새 교역 품목이 열렸다: %s", D.Ports.Goods[g].name))
			end
		end
		-- [건축·경제 연결] 투자금이 이 항구의 공사 기간을 줄인다
		if sectorPlan then
			local days = S.CityInvestment.start(state, sectorPlan)
			table.insert(msgs, string.format("%s 공사 시작 · %d일 뒤 이 항구에서 완공 확인", sectorPlan.name, days))
		else
			local sped = D.PortBuildings.Projects.boost(state, state.portId, amount)
			if sped > 0 then
				table.insert(msgs, string.format("투자 덕분에 공사가 %d일 앞당겨졌다", sped))
			end
		end
		S.Perk.gainSpec(state, "trade", math.floor(amount / 40), msgs)
		return true, table.concat(msgs, "\n")
	end

	-- 항구는 스스로도 자란다: 항구에 도착하면 마지막으로 들른 뒤 흐른 날수만큼 도시가 저절로 발전한다.
	-- 이미 번영한 항구일수록 빨리 자라고, 큰 항구(4단계 이상)는 스스로 못 자라 투자가 필요하다.
	-- 투자한 항구는 번창한 만큼 세금 일부를 투자자(플레이어)에게 보내온다.
	local SELF_GROW_CAP = H.THRESHOLDS[4] - 1
	local function grow(state)
		local msgs = {}
		if state._growPort == state.portId then
			return msgs
		end
		local first = state._growPort == nil
		state._growPort = state.portId
		state.harborSeen = state.harborSeen or {}
		local seen = state.harborSeen[state.portId]
		state.harborSeen[state.portId] = state.day
		if first or not seen then
			return msgs
		end
		local elapsed = math.min(state.day - seen, 180)
		if elapsed <= 0 then
			state.harborSeen[state.portId] = seen
			return msgs
		end
		local inv = invested(state)
		local before = levelAt(state)
		local year = state.startYear + math.floor(state.day / 365)
		local regime = H.regime(year)
		local port = D.Ports.Ports[state.portId]
		state.harborTrade = state.harborTrade or {}
		local activity = (state.harborTrade[state.portId] or 0) / 150
		state.harborTrade[state.portId] = nil
		local region = D.Regions.of(port).id
		local vit = H.vitality(regime, region, H.producesOf(port.produces, region, year), activity)
		-- 항구 부흥: 조건이 맞으면 발동, 진행 중이면 활력·연구 속도 보너스
		state.harborBoost = state.harborBoost or {}
		local techNow = S.Knowledge.techSum(state, state.portId)
		local resMult = 1
		do
			local lux = 0
			for _, g in H.producesOf(port.produces, region, year) do
				if H.categoryOf(g) == "luxury" then
					lux += 1
				end
			end
			local ctx = {
				level = before, techSum = techNow, regime = regime, prevRegime = H.regime(year - 3),
				activity = activity, luxury = lux, shipyard = port.shipyard == true,
				navTech = S.Knowledge.techLevel(state, state.portId, "geography") + S.Knowledge.techLevel(state, state.portId, "shipbuilding"),
			}
			for _, rv in H.REVIVALS do
				local key = state.portId .. "|" .. rv.id
				local untilDay = state.harborBoost[key]
				if untilDay and untilDay >= state.day then
					vit *= rv.vit
					resMult *= rv.res
				elseif (not untilDay or state.day >= untilDay + H.REVIVAL_COOLDOWN) and rv.cond(ctx) then
					state.harborBoost[key] = state.day + rv.days
					vit *= rv.vit
					resMult *= rv.res
					table.insert(msgs, string.format("%s에 '%s'이 찾아왔다! %s", port.name, rv.name, rv.text))
				end
			end
		end
		-- 항구 고유 파동, 지역 축제, 진행 중인 재해·행운 (실제 사건은 World 가 일으킨다)
		vit *= H.portWave(port.id, state.day)
		local immunity = math.min(0.6, techNow * 0.03)
		vit *= H.spillover(region, state.world and state.world.active, state.day, immunity)
		do
			local wf, cause = H.windfall(H.producesOf(port.produces, region, year), state.world and state.world.active, D.WorldEvents.ById, region, state.day)
			if wf > 1 then
				vit *= wf
				table.insert(msgs, string.format("%s: 이웃의 재난(%s)으로 우리 특산 수요가 늘었다", port.name, cause))
			end
		end
		local fest = H.festivalAt(region, state.day)
		if fest then
			vit *= 1.25
			table.insert(msgs, string.format("%s 축제(%s)로 항구가 북적인다", port.name, fest.name))
		end
		for _, ev in (state.world and state.world.active) or {} do
			if ev.region == region and ev.endDay >= state.day then
				if ev.kind == "disaster" then
					vit *= 0.4
					table.insert(msgs, string.format("%s: %s 여파로 항구가 휘청인다", port.name, ev.title))
				else
					vit *= 1.35
					table.insert(msgs, string.format("%s: %s 덕에 항구가 활기를 띤다", port.name, ev.title))
				end
			end
		end
		if vit >= 0.5 and inv < SELF_GROW_CAP then
			local gain = math.floor(elapsed * (1.2 + before * 1.5) * vit)
			if gain > 0 then
				state.harbor[state.portId] = math.min(SELF_GROW_CAP, inv + gain)
				table.insert(msgs, string.format("%s가 %s 속에 스스로 자랐다 (+%d)", port.name, regime.name, gain))
			end
		elseif vit < 0.5 then
			-- 불황: 스스로 키운 몫만 줄고, 플레이어가 투자한 만큼은 지킨다.
			local floorAt = (state.harborPaid and state.harborPaid[state.portId]) or 0
			local loss = math.floor(elapsed * (0.8 + before * 0.6) * (0.5 - vit))
			if loss > 0 and inv > floorAt then
				state.harbor[state.portId] = math.max(floorAt, inv - loss)
				table.insert(msgs, string.format("%s: %s로 %s 상점이 문을 닫았다 (-%d)", regime.name, regime.note, port.name, math.min(loss, inv - floorAt)))
			end
		end
		-- 이 항구 학자들의 자율 연구: 번영하면 빨라지고, 불황·재해에는 멈춘다
		local techBefore = S.Knowledge.techSum(state, state.portId)
		if vit >= 0.8 then
			local pts = math.floor(elapsed * 0.04 * vit * resMult * (1 + before * 0.3) + 0.5)
			if pts > 0 and S.Knowledge.autoResearch(state, state.portId, pts) > 0 then
				table.insert(msgs, string.format("%s의 학자들이 연구를 진전시켰다 (기술 수준 상승)", port.name))
			end
		end
		local techAfter = S.Knowledge.techSum(state, state.portId)
		local after = levelAt(state)
		if H.effLevel(after, techAfter) > H.effLevel(after, techBefore) then
			for _, g in newlyOpen(port, H.effLevel(after, techBefore), H.effLevel(after, techAfter), year) do
				table.insert(msgs, string.format("새 교역 품목이 열렸다: %s (기술 발전)", D.Ports.Goods[g].name))
			end
		end
		if after > before then
			table.insert(msgs, string.format("항구가 '%s'(으)로 발전했다!", H.NAMES[after]))
			for _, g in newlyOpen(port, before, after, year) do
				table.insert(msgs, string.format("새 교역 품목이 열렸다: %s", D.Ports.Goods[g].name))
			end
		elseif after < before then
			table.insert(msgs, string.format("항구가 '%s'(으)로 위축됐다", H.NAMES[after]))
		end
		-- 투자한 항구의 세금 수익
		local stake = state.harbor[state.portId] or 0
		if stake >= H.OPTIONS[1] then
			local tax = math.floor(stake * 0.0006 * math.min(elapsed, 120))
			if tax > 0 then
				state.coins += tax
				table.insert(msgs, string.format("항구가 번창해 세금 일부를 보내왔다: %d코인", tax))
			end
		end
		return msgs
	end

	-- 항구 경제 지표판: 경기·물가·교역·학자 연구 속도·진행 중 사건·축제를 한 번에 본다.
	local function economyOf(state, portId)
		local port = D.Ports.Ports[portId]
		local year = state.startYear + math.floor(state.day / 365)
		local regime = H.regime(year)
		local region = D.Regions.of(port).id
		local lvl = H.level(state.harbor[portId] or 0)
		local trade = (state.harborTrade and state.harborTrade[portId]) or 0
		local own = H.producesOf(port.produces, region, year)
		local vit = H.vitality(regime, region, own, trade / 150) * H.portWave(portId, state.day) * H.spillover(region, state.world and state.world.active, state.day, math.min(0.6, S.Knowledge.techSum(state, portId) * 0.03)) * (H.windfall(own, state.world and state.world.active, D.WorldEvents.ById, region, state.day))
		local fest = H.festivalAt(region, state.day)
		local events = {}
		for _, ev in (state.world and state.world.active) or {} do
			if ev.region == region and ev.endDay >= state.day then
				table.insert(events, { title = ev.title, kind = ev.kind, left = ev.endDay - state.day })
			end
		end
		local techSum = S.Knowledge.techSum(state, portId)
		-- 가격지수: 이 항구 품목들의 국면 물가 평균 (100 = 평시)
		local sum, n = 0, 0
		for id, good in D.Ports.Goods do
			if good.captureOnly then continue end
			sum += H.priceMult(regime, region, id)
			n += 1
		end
		local boosts = {}
		for _, rv in H.REVIVALS do
			local u = state.harborBoost and state.harborBoost[portId .. "|" .. rv.id]
			if u and u >= state.day then
				table.insert(boosts, { id = rv.id, name = rv.name, left = u - state.day })
			end
		end
		-- 거시 지표: 실업률(경기가 나쁠수록↑), 임금지수(경기와 물가를 따라감), 금리(인플레·호황엔↑, 디플레·불황엔↓)
		local priceIdx = math.floor(sum / n * 100 + 0.5)
		local unemployment = math.clamp(math.floor(30 - vit * 18 + 0.5), 2, 35)
		local wage = math.floor(100 * math.sqrt(math.max(vit, 0.1)) * priceIdx / 100 + 0.5)
		local interest = math.clamp(math.floor((4 + (priceIdx - 100) * 0.8 + (vit * 100 - 100) * 0.03) * 10 + 0.5) / 10, 1, 15)
		-- 이민·빈집: 번영하면 이민자가 몰리고, 실업이 심하면 집이 비어 간다
		local migration = math.clamp(math.floor((vit - 1) * 100 + 0.5), -30, 40) -- + 유입 / - 유출 (‰ 환산 아님, 지표)
		local vacancy = math.clamp((unemployment - 14) / 60, 0, 0.35)
		local cur, curName = H.currencyIndex(port.country, year)
		-- 경제 신문: 지표에서 자동으로 만든 헤드라인
		local news = {}
		if regime.note ~= "" then
			table.insert(news, string.format("%s: %s", regime.name, regime.note))
		end
		for _, ev in events do
			table.insert(news, string.format("%s (%s)", ev.title, if ev.kind == "disaster" then "재해" else "행운"))
		end
		for _, b in boosts do
			table.insert(news, string.format("%s 한창 — 앞으로 %d일", b.name, b.left))
		end
		if fest then
			table.insert(news, fest.name .. " 준비로 장터가 들썩인다")
		end
		if cur < 0.9 then
			table.insert(news, string.format("%s 가치 하락, 물가가 오른다", curName))
		elseif cur > 1.08 then
			table.insert(news, string.format("%s 강세, 수입품이 싸진다", curName))
		end
		local wfm, wfCause = H.windfall(own, state.world and state.world.active, D.WorldEvents.ById, region, state.day)
		if wfm > 1 then
			table.insert(news, string.format("이웃의 재난(%s)으로 우리 특산품 주문이 밀려든다", wfCause))
		end
		local sp = H.spillover(region, state.world and state.world.active, state.day, math.min(0.6, techSum * 0.03))
		if sp < 0.95 then
			table.insert(news, "이웃 지역의 재난 소식이 교역로를 타고 번져 온다")
		elseif sp > 1.04 then
			table.insert(news, "이웃 지역의 호황이 교역로를 타고 번져 온다")
		end
		if unemployment >= 20 then
			table.insert(news, "일자리를 잃은 이들이 부두를 서성인다")
		end
		return {
			news = news, migration = migration, vacancy = vacancy, currency = { name = curName, index = math.floor(cur * 100 + 0.5) },
			unemployment = unemployment, wage = wage, interest = interest,
			boosts = boosts,
			index = math.floor(vit * 100 + 0.5), -- 경기지수 (100 = 평시, 50 미만이면 쇠퇴)
			priceIndex = math.floor(sum / n * 100 + 0.5),
			trade = trade,
			research = math.floor(0.04 * vit * (1 + lvl * 0.3) * 365 + 0.5), -- 학자 연구 점수/년
			techSum = techSum,
			festival = fest and fest.name or nil,
			events = events,
			regimeName = regime.name,
		}
	end

	-- 길드 의뢰 보드
	local function sortedGoods()
		local ids = {}
		for id, good in D.Ports.Goods do
			if not good.captureOnly then table.insert(ids, id) end
		end
		table.sort(ids)
		return ids
	end
	local function boardHere(state)
		local port = D.Ports.Ports[state.portId]
		local board = D.Bounties.board(state.portId, state.day, D.Ports.Goods, sortedGoods(), D.Regions.tierOf(port.id, port.lat, port.lon), port.name, port.lat)
		for _, b in board do
			if not D.Cards.ById[b.loreCardId] then b.loreCardId = "finance_bill_exchange" end
		end
		return board
	end
	local function findBounty(state, id)
		for _, b in boardHere(state) do
			if b.id == id then
				return b
			end
		end
		return nil
	end

	function handlers.AcceptBounty(_state,_p)
		return false,"게시판 일감은 수락하지 않아도 실제 납품이나 해전으로 진행돼요"
	end
	local function bountyHuntReady(state,id)
		local def=type(id)=="string" and findBounty(state,id)
		return def and def.kind=="hunt" and not state.bounty.done[id]
	end
	local function beginBountyHunt(state,id,battle)
		if not battle or not bountyHuntReady(state,id) then return end
		battle.localBountyId=id
		state.bounty.fieldWins=state.bounty.fieldWins or {}
		-- Preserve a pre-existing legitimately started legacy record.
		if state.bounty.taken[id]==nil then
			state.bounty.taken[id]=state.stats.battlesWon
			state.bounty.fieldWins[id]=0
		end
	end
	local function recordBountyHunt(state,battle)
		local id=battle.localBountyId
		local wins=state.bounty.fieldWins
		if type(id)=="string" and battle.winner=="a" and bountyHuntReady(state,id)
			and wins and wins[id]~=nil then wins[id]+=1 end
	end

	function handlers.TurnInBounty(state, p)
		local b = type(p.bountyId) == "string" and findBounty(state, p.bountyId)
		if not b or state.bounty.done[b.id] then return false,"이 항구 게시판에서 진행할 수 없는 일이에요" end
		if b.kind == "deliver" then
			if (state.cargo[b.goodId] or 0) < b.count then
				return false, string.format("%s %d개가 필요해요", D.Ports.Goods[b.goodId].name, b.count)
			end
			S.State.removeCargo(state, b.goodId, b.count)
		else
			local baseline=state.bounty.taken[b.id]
			local tracked=state.bounty.fieldWins and state.bounty.fieldWins[b.id]
			local won=if tracked~=nil then tracked elseif baseline~=nil then state.stats.battlesWon-baseline else 0
			if won<b.count then return false,string.format("이 항구에서 지정한 해전 승리 %d번이 더 필요해요",b.count-won) end
		end
		state.bounty.taken[b.id]=nil
		if state.bounty.fieldWins then state.bounty.fieldWins[b.id]=nil end
		state.bounty.done[b.id] = true
		-- 오래된 완료 기록은 정리한다
		local week = math.floor(state.day / 7)
		for id in state.bounty.done do
			local w = tonumber(string.match(id, ":(%d+):"))
			if w and w < week - 3 then
				state.bounty.done[id] = nil
			end
		end
		state.coins += b.coins
		state.fame += b.fame
		return true, string.format("의뢰 완료! +%d코인, 명성 +%d", b.coins, b.fame) .. "\n" .. b.ending
	end

	-- 주점 회식: 선원 수 × 3코인으로 사기 +30
	function handlers.Feast(state)
		local cost = math.max(10, state.ship.crew * 3)
		if state.morale >= 100 then
			return false, "선원들의 사기는 이미 하늘을 찔러요"
		end
		if state.coins < cost then
			return false, string.format("회식에는 %d코인이 필요해요", cost)
		end
		state.coins -= cost
		state.morale = math.min(100, state.morale + 30)
		return true, string.format("선원들에게 한턱 냈다! 사기 +30 (-%d코인)", cost)
	end

	-- 거래 정보 수준: 동료의 장사 감각 + 무역가 전문 레벨. 0=감만, 1~2=대략, 3 이상=정확한 수치.
	local COMPANION_INTEL = { c_boyle = 3, c_halley = 2 }
	local function intel(state)
		local total = 0
		for _, id in state.companions do
			local base = COMPANION_INTEL[id] or 1
			total += base * D.Specialties.affinityMult(S.Perk.affinityOf(state, id))
		end
		if state.specialty == "merchant" then
			total += S.Perk.specLevel(state, "merchant")
		end
		return math.floor(total)
	end

	local function vagueProfit(profit)
		if profit >= 120 then
			return "큰 이문이 남는다고 한다"
		elseif profit >= 60 then
			return "쏠쏠하게 남는다고 한다"
		end
		return "조금은 남는다고 한다"
	end

	-- 주점 소문: 지금 이 항구에서 사서 다른 항구에 팔면 남는 상품.
	-- 동료가 없으면 어느 항구가 좋다는 정도의 힌트만, 있으면 범위, 장사 감각이 높으면 정확한 수치.
	function handlers.Rumor(state, _p, ctx)
		if state.coins < H.RUMOR_COST then
			return false, "코인이 부족해요"
		end
		local here = state.portId
		local rate = S.Trade.sellRateFor(state)
		local deals = {}
		for goodId, good in D.Ports.Goods do
			if good.captureOnly then continue end
			local buy = T.getPrice(here, goodId, ctx.market:get(here, goodId), (ctx.market:eventMult(here, goodId) * S.History.mult(state, here, goodId)) * S.Knowledge.supplyMult(state, here, goodId))
			for portId, port in D.Ports.Ports do
				if portId ~= here then
					local sell = T.sellPrice(portId, goodId, ctx.market:get(portId, goodId), rate * S.Knowledge.goodsMult(state, goodId), (ctx.market:eventMult(portId, goodId) * S.History.mult(state, portId, goodId)))
					table.insert(deals, { good = good.name, port = port.name, profit = sell - buy })
				end
			end
		end
		table.sort(deals, function(a, b)
			return a.profit > b.profit
		end)
		local level = intel(state)
		local limit = if level >= 3 then 5 elseif level >= 1 then 4 else 3
		state.coins -= H.RUMOR_COST
		local lines, seen = {}, {}
		for _, d in deals do
			if not seen[d.good] and #lines < limit then
				seen[d.good] = true
				local text
				if level >= 3 then
					text = string.format("%s: %s에서 팔면 개당 약 %+d", d.good, d.port, d.profit)
				elseif level >= 1 then
					local lo = math.floor(d.profit * 0.8 / 10) * 10
					text = string.format("%s: %s 쪽이 개당 %d~%d 남는다더라", d.good, d.port, lo, lo + math.max(20, math.floor(d.profit * 0.4 / 10) * 10))
				else
					text = string.format("%s: %s 쪽에서 %s", d.good, d.port, vagueProfit(d.profit))
				end
				table.insert(lines, text)
			end
		end
		state.rumor = { portId = here, level = level, lines = lines }
		local who = if level >= 3 then "동료가 장부를 펼치며 정확히 짚어 준다" elseif level >= 1 then "동료가 대강의 시세를 보태 준다" else "뱃사람이 취기에 귀띔한다 (동료가 있으면 더 정확해요)"
		return true, string.format("술값 %d코인. %s", H.RUMOR_COST, who)
	end

	return {
		handlers=handlers,bountyHuntReady=bountyHuntReady,beginBountyHunt=beginBountyHunt,recordBountyHunt=recordBountyHunt,
		level = levelAt,
		fishery = fishery,
		sellBonus = sellBonus,
		costMult = costMult,
		invested = invested,
		intel = intel,
		boardHere = boardHere,
		grow = grow,
		economyOf = economyOf,
	}
end

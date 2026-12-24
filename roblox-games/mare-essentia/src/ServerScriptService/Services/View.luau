--!nonstrict
-- View.luau · 지구 백과/확장 학문/관계 그래프 스냅샷, 기존 게임 저장·효과 보존
-- 클라이언트에 보낼 화면용 스냅샷. 모든 계산은 서버가 하고 클라이언트는 표시만 한다.

return function(D, S)
	local View = {}
	local localStoryActions = require(script.Parent.PortStoryActivities).using(D,S)
	local ExplorationEcosystem = require(script.Parent.ExplorationEcosystem)
	local harborLeads=D.Quests.HarborStoryLeads or {}
	-- Display-only first-discovery captions. No quest reward or save changes.
	local DISCOVERY_PROFILES = {
		explore = { "현장 기록", "현장 조사에서 확인한 대상을 도감에 기록했다." },
		learn = { "전수받은 지식", "인물에게 직접 배운 내용을 도감에 기록했다." },
		quest = { "의뢰의 결실", "의뢰를 마친 결과로 이 카드를 받았다." },
		visit = { "항구에 남긴 기록", "항구에 처음 도착하며 이곳의 기록을 얻었다." },
		research = { "문헌에서 찾은 증거", "문헌을 조사해 근거가 되는 내용을 확인했다." },
		event = { "이야기의 흔적", "이야기 속 사건의 결과로 이 기록을 얻었다." },
		card = { "카드 보상", "카드 보상으로 해당 지식이 도감에 등록됐다." },
	}
	-- A particular card may use several acquisition routes. Only override the observed route.
	local CARD_METHOD_REASONS = {
		geo_venice_lagoon = { visit = "베네치아에 닿아 석호와 항구가 이어지는 모습을 처음 기록했다." },
		relic_swahili_door = { explore = "조각 문은 제자리에 두고, 현장에서 확인한 문양을 기록했다." },
		bot_nutmeg_tree = { explore = "반다에서 거래품이 되기 전 육두구나무를 직접 관찰했다." },
		geo_newfoundland_banks = { explore = "뉴펀들랜드 앞바다에서 어장이 자리한 해역을 기록했다." },
		geo_straits_magellan = { explore = "남아메리카 끝에서 해협을 조사한 기록을 남겼다." },
		nav_star_compass = { learn = "항해사가 별의 방향을 기억해 길을 잡는 방법을 알려 주었다." },
		geo_pack_ice = { explore = "바다를 덮은 얼음판과 그 사이의 물길을 관찰했다." },
	}
	local FIELD_STYLES = { Geography = "chart", Navigation = "chart", Astronomy = "chart", Relic = "impression", Site = "impression", Mineral = "impression" }
	local FIELD_REVEALS = {
		Geography = "해도에 새긴 발견", Navigation = "항해술 기록", Astronomy = "별을 읽은 기록",
		Relic = "유물 기록", Site = "현장 답사", Zoology = "생물 관찰", Botany = "식물 관찰",
		Mineral = "표본 기록", Language = "문헌 기록", Mythology = "전승 기록",
	}
	local DELIVER_SHOWN_MAX = 4 -- 주점 게시판에 한 번에 보여 주는 납품 의뢰 수
	-- [기존 21학문 연결] 소재 종류마다 연관 학문. 주학문은 실제 학문 트리의 노드/분야로 판정한다.
	-- 연관 표시는 추가 경험치를 만들지 않으며 기존 보고·숙련도·저장 시스템을 그대로 사용한다.
	local RELATED_BY_KIND = {
		terrain = { "geography", "navigation", "meteorology" },
		building = { "architecture", "history", "physics" },
		wonder = { "history", "archaeology", "mythology" },
		animal = { "zoology", "botany" },
		plant = { "botany", "medicine" },
		mineral = { "mineralogy", "chemistry", "geography" },
		relic = { "archaeology", "history", "physics" },
		archive = { "linguistics", "history", "philosophy" },
		person = { "history", "philosophy", "anthropology" },
		nation = { "history", "political_science", "commerce" },
		organization = { "commerce", "history", "political_science" },
		institution = { "political_science", "law", "history" },
		event = { "history", "political_science", "historiography" },
		finance = { "economics", "commerce", "law" },
		food = { "agronomy", "botany", "anthropology" },
		clothing = { "textiles", "anthropology", "commerce" },
		information = { "linguistics", "mathematics", "philology" },
		industry = { "mechanics", "physics", "commerce" },
		body = { "medicine", "biology", "history" },
		disease = { "public_health", "medicine", "history" },
		ecosystem = { "ecology", "geography", "zoology" },
		geology = { "geology", "mineralogy", "geography" },
		celestial = { "astronomy", "optics", "physics" },
		calendar = { "astronomy", "history", "mathematics" },
		performance = { "art", "anthropology", "history" },
		sport = { "art", "military_science", "history" },
		mathematics = { "mathematics", "linguistics", "commerce" },
		algorithm = { "mathematics", "logic", "commerce" },
		language = { "linguistics", "philology", "history" },
		religion = { "religious_studies", "anthropology", "history" },
		politics = { "political_science", "history", "law" },
		law = { "law", "political_science", "ethics" },
		custom = { "anthropology", "linguistics", "religious_studies" },
		map = { "navigation", "geography", "astronomy" },
		science = { "physics", "chemistry", "philosophy" },
		medicine = { "medicine", "botany", "chemistry" },
		ship = { "shipbuilding", "navigation", "physics", "history" },
		weather = { "meteorology", "astronomy", "geography" },
		art = { "art", "history", "philosophy" },
		goods = { "commerce", "botany", "chemistry" },
		legend = { "mythology", "mystery", "lostland" },
		military = { "history", "physics", "navigation" },
	}


	local function sortedKeys(t)
		local keys = {}
		for k in t do
			table.insert(keys, k)
		end
		table.sort(keys)
		return keys
	end

	function View.build(state: any, ctx)
		local port = D.Ports.Ports[state.portId]
		local def = S.State.shipDef(state)
		local year = S.State.year(state)
		local nation = D.Ports.Nations[state.nationId]

		local view = {}

		view.player = {
			nation = nation.name,
			coins = state.coins,
			fame = state.fame,
			year = year,
			day = state.day,
			portId = port.id,
			portName = port.name,
			hasShipyard = port.shipyard,
		}

		view.captain = S.Intro.viewOf(state)
		-- [첫 시작 드라마] 빚·기한·선택 결과(없으면 nil)
		if type(state.stats) == "table" and type(state.stats.drama) == "table" then
			local dr = state.stats.drama
			view.drama = { debt = dr.debt, deadlineDay = dr.deadlineDay, daysLeft = if dr.deadlineDay then dr.deadlineDay - (state.day or 0) else nil,
				paid = dr.paid == true, failed = dr.failed == true, choice = dr.choice, clues = dr.clues or 0, creditorPort = dr.creditorPort }
			if type(dr.pendingEvents) == "table" and dr.pendingEvents[1] then view.drama.event = dr.pendingEvents[1] end
			view.drama.nationId = state.nationId
			if D.OpeningDrama and D.OpeningDrama.STAGES and D.LifeLog then
				local cooked = type(state.tavernKitchen) == "table" and (tonumber(state.tavernKitchen.xp) or 0) >= 1
				local life = function(kind) return D.LifeLog.count(state.stats, kind) end
				local stages = {}
				for _, st in D.OpeningDrama.STAGES do
					table.insert(stages, { id = st.id, text = st.text, why = st.why, tab = st.tab, reward = st.reward,
						done = D.OpeningDrama.stageDone(st.id, state, life, cooked) })
				end
				view.drama.stages = stages
			end
		end
		if D.MareWardrobe then
			state.wardrobe = D.MareWardrobe.grantEarned(state.wardrobe, state.fame)
			view.wardrobe = D.MareWardrobe.view(D.AssetIds, state.wardrobe,
				state.nationId == "spain" and state.portId == D.Ports.Nations.spain.startPort)
			view.wardrobeAccessory = D.MareWardrobe.bundledAccessory(D.AssetIds, state.wardrobe, state.nationId)
		end
		local og = state.origin and D.Specialties.OriginById[state.origin]
		view.captain.origin = og and { id = og.id, name = og.name, perkText = og.perkText } or nil

		view.ship = {
			id = def.id,
			name = def.name,
			steam = def.steam,
			-- [기함 정보] 기존 ShipDef 실측값. 저장/선박 규칙은 변경하지 않는다.
			price = def.price, baseCargo = D.Ships.Ships[state.ship.id].cargo, summary = def.summary, class = def.class, className = D.Ships.ClassNames[def.class],
			rowed = def.rowed, fuelPerDay = def.fuelPerDay,
			trait = def.trait, -- [현재 선박 고유 성능] 저장 변경 없이 화면에서 실제 적용률 표시
			cannonId = (D.Ships.CannonById[state.ship.cannon or "basic"] or D.Ships.CannonById.basic).id,
			cannonName = (D.Ships.CannonById[state.ship.cannon or "basic"] or D.Ships.CannonById.basic).name,
			cannonBonus = (D.Ships.CannonById[state.ship.cannon or "basic"] or D.Ships.CannonById.basic).mult,
			plating = state.ship.plating or 0,
			sailDesign = D.Ships.sanitizeSailDesign(state.ship.sailDesign),
			hull = state.ship.hull,
			maxHull = def.hull,
			crew = state.ship.crew,
			maxCrew = def.crew,
			supplies = state.ship.supplies,
			maxSupplies = S.State.maxSupplies(),
			cannons = def.cannons,
			speed = def.speed,
			cargoUsed = S.State.cargoUsed(state),
			cargoCapacity = S.State.cargoCapacity(state),
			coal = state.cargo.coal or 0,
		}

		view.careers = {}
		view.battleStats = { battlesWon = state.stats.battlesWon or 0 }
		view.weaponPractice = table.clone(state.weaponPractice or {}) -- 전투 수치와 분리된 시각 숙련
		view.fieldStreakBest = math.floor(math.clamp(state.stats.fieldStreakBest or 0, 0, 500)) -- 서버 저장 개인 기록
		for _, id in D.Careers.IDS do
			local c = state.careers[id]
			table.insert(view.careers, {
				id = id,
				name = D.Careers.NAMES[id],
				level = c.level,
				xp = c.xp,
				nextXp = D.Careers.xpForNext(c.level),
			})
		end

		-- 시장 소식 (모든 항구의 진행 중인 사건)
		view.news = {}
		for _, e in ctx.market:activeEvents() do
			local pt, gd = D.Ports.Ports[e.portId], D.Ports.Goods[e.goodId]
			if pt and gd then
				local line = pt.name .. ": " .. (tostring(e.text):gsub("%%s", gd.name))
				local lv = S.Harbor.intel(state)
				if lv >= 3 then
					line ..= string.format(" (약 %+d%%)", math.floor((e.mult - 1) * 100 + 0.5))
				elseif lv >= 1 then
					line ..= if math.abs(e.mult - 1) >= 0.3 then " (크게)" else " (조금)"
				end
				table.insert(view.news, line)
			end
		end
		table.sort(view.news)

		-- 시장
		local rate = S.Trade.sellRateFor(state)
		view.sellRate = rate
		do
			-- [자동 흥정] 상인 전문 분야나 동료 장사 감각 보유 여부. 거래와 확률은 서버에서 판정한다.
			local h = state.haggle
			local intel = S.Harbor.intel(state)
			local merchant = state.specialty == "merchant" or state.subSpecialty == "merchant"
			view.haggle = {
				auto = intel >= 1 or merchant,
				chance = if intel >= 1 or merchant then math.floor(S.Trade.harborCreditChance(state) * 100 + 0.5) else 0,
				credit = (state.portTradeCredit and state.portTradeCredit[port.id]) or 0,
				invested = (state.harborPaid and state.harborPaid[port.id]) or 0,
				investmentPoints = 2 * math.min(5, math.floor(((state.harborPaid and state.harborPaid[port.id]) or 0) / 1000)),
				source = if merchant then "상인 전문" elseif intel >= 1 then "승선 동료 장사 감각" else "관련 능력 없음",
				tried = if h and h.portId == port.id then h.tried or {} else {},
				deal = h and h.portId == port.id and h.deal and (not h.deal.expiresAt or (if ctx.now then ctx.now() else os.time()) <= h.deal.expiresAt) and { goodId = h.deal.goodId, pct = math.floor((1 - h.deal.mult) * 100 + 0.5) } or nil,
				-- [교역 미니게임] 출제 자료만 공개하고 입력 판정과 할인은 서버에 둔다.
				pending = (function()
					local pend = h and h.portId == port.id and h.pending
					if not pend or (pend.game ~= "rhythm" and pend.game ~= "capture" and pend.game ~= "stairs" and pend.game ~= "reel") then return nil end
					return { goodId = pend.goodId, game = pend.game, started = pend.started, duration = pend.duration,
						countdown = pend.countdown, notes = pend.notes, items = pend.items, route = pend.route }
				end)(),
			}
		end
		view.marketOperator = if S.MarketOperator then S.MarketOperator.view(state, ctx) else nil
		view.workshopOperator = S.WorkshopOperator.viewOf(state, ctx)
		view.goods = {}
		view.worldExpo = if S.Econ and S.Econ.worldExpo then S.Econ.worldExpo(state, port.id) else nil
		local shownAtExpo = {}
		if view.worldExpo and view.worldExpo.state == "open" and view.worldExpo.atHost then
			for _, lot in ipairs(view.worldExpo.offers) do
				if lot.arrived and lot.supply > 0 then shownAtExpo[lot.id] = lot.origin end
			end
		end
		-- [교역품 분류] 원본 자원 계열과 기존 가공 레시피를 사용한다.
		local kindNames = {
			food = "식량", drink = "음료", textile = "직물·섬유", animal = "피혁·동물", ore = "금속·광물",
			stone = "석재", gem = "귀금속·보석", marine = "해산 자원", spice = "향신료", crops = "농산물",
			timber = "목재", oil = "기름", energy = "연료", crafted = "가공품", chemical = "화학 원료",
		}
		view.orderCap = S.Econ.orderCap(state)
		local lv0 = D.Harbor.effLevel(D.Harbor.level(state.harbor[port.id] or 0), S.Knowledge.techSum(state, port.id))
		local rid0 = D.Regions.of(port).id
		local yr0 = state.startYear + math.floor(state.day / 365)
		local targetGoods = {}
		for questId in state.quests.active do
			local q = D.Quests.ById[questId]
			if q and q.kind == "deliver" and q.goodId then targetGoods[q.goodId] = true end
		end
		for _, goodId in sortedKeys(D.Ports.Goods) do
			local good = D.Ports.Goods[goodId]
			local stockLimit = S.Econ.limits(state, port.id, goodId) or {}
			local lock = S.Trade.buyLockOf(state, port.id, goodId, stockLimit)
			local hiddenSource = lock and (lock.tier == "source" or lock.tier == "source_stock" or lock.tier == "capture_only")
			local owned = state.cargo[goodId] or 0
			if hiddenSource and owned == 0 and not targetGoods[goodId] then continue end
			local purpose = "타 항구 운송 및 판매"
			if good.captureOnly then
				purpose = "직접 포획한 성체 어획물 · 정식 판매 전용"
			elseif goodId == "coal" then
				purpose = "증기선 연료 · 가공 산업 자원"
			elseif goodId == "timber" then
				purpose = "조선·건축 및 목재 가공"
			elseif D.ProductionChains.BrandById[goodId] then
				purpose = "원산지 명품 · 국제 수출 브랜드"
			elseif D.ProductionChains.ByGood[goodId] then
				purpose = "가공된 상품 · 지역 브랜드 재료"
			else
				for _, recipe in ipairs(D.ProductionChains.Recipes) do
					if table.find(recipe.inputs, goodId) then
						purpose = "가공 재료 · " .. recipe.output .. " 제작"
						break
					end
				end
			end
			local mult = ctx.market:get(port.id, goodId)
			-- [시장 화면] 실제 Trade.Buy/Sell과 동일하게 세계경제 가격 보정값을 적용한다.
			local ev = (ctx.market:eventMult(port.id, goodId) * S.History.mult(state, port.id, goodId)
				* (if S.Econ and S.Econ.marketFactor then S.Econ.marketFactor(state, port.id, goodId) else 1))
			local tag = ""
			local role = not hiddenSource and D.Harbor.role(port, rid0, yr0, lv0, goodId, S.Knowledge.disciplineOpens(state, port.id, goodId))
			if role == "produce" then
				tag = "특산"
			elseif role == "demand" then
				tag = "수요"
			end
			local expoOrigin = shownAtExpo[goodId]
			if not hiddenSource and expoOrigin and (stockLimit.supply or 0) > 0 then
				if tag == "" then tag = "박람회" end
				purpose = "세계 박람회 출품 · 산지 " .. expoOrigin .. " · " .. purpose
			end
			table.insert(view.goods, {
				id = goodId,
				name = good.name,
				category = kindNames[good.resourceKind or ""] or "일반 교역품",
				purpose = purpose, basePrice = good.basePrice, basis = state.basis[goodId] or 0,
				tag = tag,
				buy = D.TradeMath.getPrice(port.id, goodId, mult, ev * S.Knowledge.supplyMult(state, port.id, goodId)),
				cheaper = S.Knowledge.supplyMult(state, port.id, goodId) < 0.999 or nil,
				sell = D.TradeMath.sellPrice(port.id, goodId, mult, rate * S.Knowledge.goodsMult(state, goodId), ev),
				upgraded = S.Knowledge.goodsMult(state, goodId) > 1.001 or nil,
				trend = if ev > 1.01 then "up" elseif ev < 0.99 then "down" else nil,
				scarcity = S.Econ.scarcity(state, port.id, goodId),
				supply = if hiddenSource then 0 else stockLimit.supply,
				absorb = stockLimit.absorb,
				owned = owned,
				marketRosterHidden = hiddenSource or nil, -- kept only as carried goods or an exact quest goal
				lock = lock,
			})
		end

		-- 이 항구의 특산·수요·보유품과 실제 진행 중인 납품 목표만 표시한다.
		do
			local shown = {}
			for _, g in view.goods do
				if g.tag ~= "" or g.owned > 0 or targetGoods[g.id] then
					table.insert(shown, g)
				end
			end
			if #shown >= 4 then
				local rank = { ["특산"] = 1, ["수요"] = 2, [""] = 3 }
				table.sort(shown, function(a, b)
					if rank[a.tag] ~= rank[b.tag] then
						return rank[a.tag] < rank[b.tag]
					end
					return a.name < b.name
				end)
				view.goods = shown
			end
		end
		-- [실제 세계 평균시세] 현재 세계 각 항구의 매입시세를 산술 평균한다.
		-- 해당 항구의 특산·수요, 재고, 사건, 세계경제 보정을 포함하지만
		-- 특정 선장의 개인 할인은 평균에서 제외한다(매입·판매 판정과 저장값 불변).
		-- 화면에 노출한 상품만 계산하며 별도 캐시/저장 테이블은 만들지 않는다.
		for _, g in view.goods do
			local total, count = 0, 0
			for otherId in D.Ports.Ports do
				local marketMult = ctx.market:get(otherId, g.id)
				local eventMult = ctx.market:eventMult(otherId, g.id) * S.History.mult(state, otherId, g.id)
					* (if S.Econ and S.Econ.marketFactor then S.Econ.marketFactor(state, otherId, g.id) else 1)
				total += D.TradeMath.getPrice(otherId, g.id, marketMult, eventMult)
				count += 1
			end
			g.avgPrice = if count > 0 then math.max(1, math.floor(total / count + 0.5)) else g.basePrice
		end

		-- [수량별 거래 견적] 기존 서버의 단가 변화/관세·이월 흥정 할인 계산을 읽기 전용으로 반복한다.
		-- 항구·원화·화폐 저장은 건드리지 않고 실제로 보여 주는 상품에 최대 20개 분량만 전송한다.
		local tax = S.Trade.tariffRate(state)
		for _, g in view.goods do
			local bm = ctx.market:get(port.id, g.id)
			local sm = bm
			local ev = (ctx.market:eventMult(port.id, g.id) * S.History.mult(state, port.id, g.id)
				* (if S.Econ and S.Econ.marketFactor then S.Econ.marketFactor(state, port.id, g.id) else 1))
			local supplyK = S.Knowledge.supplyMult(state, port.id, g.id)
			local sellK = S.Knowledge.goodsMult(state, g.id)
			local h = state.haggle
			local deal = if h and h.portId == port.id and h.deal and h.deal.goodId == g.id and (not h.deal.expiresAt or (if ctx.now then ctx.now() else os.time()) <= h.deal.expiresAt) then h.deal.mult else 1
			local bought, sold = 0, 0
			local buyTotals, sellTotals = {}, {}
			for q = 1, math.min(20, view.orderCap) do
				bought += D.TradeMath.getPrice(port.id, g.id, bm, ev * supplyK)
				sold += D.TradeMath.sellPrice(port.id, g.id, sm, rate * sellK, ev)
				buyTotals[q] = if deal < 1 then math.max(1, math.floor(bought * deal)) else bought
				sellTotals[q] = sold - math.floor(sold * tax)
				bm = D.TradeMath.nextStockMult(bm, 1, true)
				sm = D.TradeMath.nextStockMult(sm, 1, false)
			end
			g.buyTotals, g.sellTotals = buyTotals, sellTotals
		end
		view.intel = S.Harbor.intel(state)
		-- 다른 항구 시세 비교: 물건마다 팔값이 가장 높은 항구 3곳. 장사 감각(intel)이 높을수록 자세히 알려 준다.
		--   0: 알 수 없음 / 1: 항구 이름만 / 2 이상: 이름과 값
		view.compare = {}
		if view.intel >= 1 then
			for _, g in view.goods do
				local list = {}
				for otherId, other in D.Ports.Ports do
					if otherId ~= port.id then
						local m = ctx.market:get(otherId, g.id)
						-- [타 항구 비교] 실제 판매 비율 및 세계경제 영향을 같이 반영한다.
						local e = (ctx.market:eventMult(otherId, g.id) * S.History.mult(state, otherId, g.id)
							* (if S.Econ and S.Econ.marketFactor then S.Econ.marketFactor(state, otherId, g.id) else 1))
						table.insert(list, { name = other.name, sell = D.TradeMath.sellPrice(otherId, g.id, m, rate * S.Knowledge.goodsMult(state, g.id), e) })
					end
				end
				table.sort(list, function(x, y)
					if x.sell ~= y.sell then
						return x.sell > y.sell
					end
					return x.name < y.name
				end)
				local top = {}
				for i = 1, math.min(3, #list) do
					table.insert(top, { name = list[i].name, sell = if view.intel >= 2 then list[i].sell else nil })
				end
				view.compare[g.id] = top
			end
		end
		if view.intel < 1 then
			-- 동료가 없어도: 직접 거래해 본 항구의 팔값은 수첩에서 알려 준다 (오래될수록 믿기 어렵다)
			for _, g in view.goods do
				local list = {}
				for pid, e in (state.priceBook and state.priceBook[g.id]) or {} do
					if pid ~= port.id then
						table.insert(list, { name = D.Ports.Ports[pid].name, sell = e.sell, ago = math.max(0, state.day - e.day), memory = true })
					end
				end
				table.sort(list, function(x, y)
					if x.sell ~= y.sell then
						return x.sell > y.sell
					end
					return x.name < y.name
				end)
				if #list > 0 then
					view.compare[g.id] = { table.unpack(list, 1, math.min(3, #list)) }
				end
			end
		end
		view.supplyMax = S.State.maxSupplies()
		view.board = {}
		for _, b in S.Harbor.boardHere(state) do
			local prog=state.bounty.taken[b.id]
			local fieldWins=state.bounty.fieldWins and state.bounty.fieldWins[b.id]
			table.insert(view.board, {
				id = b.id, title = b.title, coins = b.coins, fame = b.fame, kind = b.kind,
				story = b.story, ending = if state.bounty.done[b.id] then b.ending else nil,
				loreCardId = if D.Cards.ById[b.loreCardId] then b.loreCardId else nil,
				loreName = D.Cards.ById[b.loreCardId] and D.Cards.ById[b.loreCardId].name or nil,
				state = if state.bounty.done[b.id] then "done" elseif prog ~= nil then "taken" else "open",
				progress = if b.kind == "hunt" and prog ~= nil then math.min(b.count, (if fieldWins~=nil then fieldWins else state.stats.battlesWon-prog)) else nil,
				count = b.count,
			})
		end
		view.fleet = { escorts = state.escorts, price = 1200, needFame = 30 + state.escorts * 30 }
		view.fleet.ships = {}
		for i, f in state.fleet do
			local fd = D.Ships.Ships[f.id]
			-- [선단 매각 예상] 복제 목록만 바꾸고 기존 선단 계산을 그대로 사용한다.
			local preview = table.clone(state)
			preview.fleet = table.clone(state.fleet)
			table.remove(preview.fleet, i)
			table.insert(view.fleet.ships, {
				index = i, id = f.id, name = fd.name, hull = f.hull, maxHull = fd.hull, cargo = fd.cargo, cannons = fd.cannons,
				speed = fd.speed, sell = math.floor(fd.price * 0.5), sailDesign = D.Ships.sanitizeSailDesign(f.sailDesign),
				capacityAfterSale = S.State.cargoCapacityFor(preview, def),
				speedAfterSale = S.State.fleetSpeed(preview, def.speed),
				crewAfterSale = S.State.totalCrew(preview),
				cannonsAfterSale = def.cannons + S.State.fleetCannons(preview),
			})
		end
		view.fleet.max = S.State.MAX_FLEET
		view.fleet.fameNeed = 20 + #state.fleet * 30
		view.fleet.upkeep = 25
		view.fleet.cargo = S.State.fleetCargo(state)
		view.fleet.speed = S.State.fleetSpeed(state, def.speed)
		view.fleet.dailyUpkeep = state.escorts * 15 + #state.fleet * view.fleet.upkeep
		view.fleet.totalCrew = S.State.totalCrew(state)
		view.fleet.totalCannons = def.cannons + S.State.fleetCannons(state)
		do
			local nat = D.Ports.Nations[port.country]
			view.rep = { name = if nat then nat.name else port.country, value = state.rep[port.country] or 0, bonus = S.Trade.repBonus(state), tariff = S.Trade.tariffRate(state) }
		end
		view.gear = { slots = D.Gear.SLOTS, list = {}, itemBox = state.gear.itemBox }
		for _, g in D.Gear.Items do
			if g.rewardOnly and not table.find(state.gear.owned, g.id) then continue end -- 이야기 유물은 얻은 뒤에만 목록에
			table.insert(view.gear.list, {
				id = g.id, name = g.name, price = g.price, summary = g.summary, minFame = g.minFame,
				owned = table.find(state.gear.owned, g.id) ~= nil, equipped = table.find(state.gear.equipped, g.id) ~= nil,
			})
		end
		-- [집 L-HOME] 현재 항구 집·시설 단계·진열 가능 목록(서버 판정 결과만)
		do
			local H = D.Gear.Homes
			local culture = D.CultureRegions and D.CultureRegions.ofPort(D.Ports.Ports, state.portId)
			local cset = culture and H.Culture[culture]
			local owned = {}
			for portId, h in state.homes or {} do
				local t = H.ById[h.type]
				table.insert(owned, { portId = portId, portName = D.Ports.Ports[portId] and D.Ports.Ports[portId].name or portId, typeName = t and t.name or h.type })
			end
			local here = state.homes and state.homes[state.portId]
			local hv = { owned = owned, here = nil, types = {}, culture = culture, props = cset and cset.props or {} }
			for _, t in H.Types do
				table.insert(hv.types, { id = t.id, name = (cset and cset.names[t.id]) or t.name, price = t.price, minFame = t.minFame, slots = t.slots, summary = t.summary })
			end
			if here then
				local t = H.ById[here.type]
				local hh = { type = here.type, name = (cset and cset.names[here.type]) or t.name, rooms = t.rooms, slots = t.slots, decorSlots = H.DecorSlots[here.type] or 6, facilities = {}, decor = {} }
				for _, f in H.Facilities do
					local lv = here.facilities[f.id] or 0
					table.insert(hh.facilities, { id = f.id, name = f.name, level = lv, tier = if lv > 0 then f.tiers[lv] else nil, nextTier = f.tiers[lv + 1], nextCost = if lv < 3 then f.price * (lv + 1) else nil,
						field = f.field, need = f.need[lv + 1], have = if f.field then S.Perk.homeFieldCount(state, f.field) else 0, link = f.link })
				end
				local setTotal, setHave = {}, {}
				for _, d in H.Decor do
					local placed = table.find(here.decor, d.id) ~= nil
					setTotal[d.set] = (setTotal[d.set] or 0) + 1
					if placed then setHave[d.set] = (setHave[d.set] or 0) + 1 end
					table.insert(hh.decor, { id = d.id, name = d.name, set = d.set, setName = H.Sets[d.set], summary = d.summary, placed = placed, unlocked = S.Perk.homeDecorUnlocked(state, d) })
				end
				hh.completeSets = {}
				for set, n in setTotal do if (setHave[set] or 0) >= n then table.insert(hh.completeSets, H.Sets[set]) end end
				hv.here = hh
			end
			view.homes = hv
		end
		-- [생활 숙련] 직접 활동 누적으로 분야별 칭호(읽기 전용)
		if D.LifeMastery then view.lifeMastery = D.LifeMastery.summary(state.stats) end
		-- [동물 동료] 들일 수 있는 종·기르는 동물·탐험 동행(서버 판정 결과만)
		if D.AnimalCompanions then
			local AC = D.AnimalCompanions
			local an = state.animals or { list = {} }
			local kennel = 0
			for _, h in state.homes or {} do kennel = math.max(kennel, (h.facilities and h.facilities.kennel) or 0) end
			local hunted = (state.stats :: any).hunted
			local total, birds = AC.huntCounts(hunted)
			local av = { kinds = {}, list = {}, active = an.active, kennel = kennel, hunt = total, birds = birds, max = AC.MAX }
			local have = {}
			for _, a in an.list do have[a.kind] = true end
			local culture = D.CultureRegions and D.CultureRegions.ofPort(D.Ports.Ports, state.portId)
			for _, k in AC.KINDS do
				local ok, why = AC.canAdopt(k, kennel, hunted, culture)
				table.insert(av.kinds, { id = k.id, name = k.name, group = k.group, desc = k.desc, ok = ok and not have[k.id], owned = have[k.id] == true, why = why, model = AC.modelAsset(k.id) })
			end
			for _, a in an.list do
				local k = AC.ById[a.kind]
				table.insert(av.list, { id = a.id, kind = a.kind, kindName = AC.breedName(a), name = a.name, stats = a.stats, gen = a.gen, bond = a.bond,
					active = an.active == a.id, bredToday = a.bredDay == state.day, role = k and k.role, group = k and k.group, mix = a.mix ~= nil, parents = a.parents,
					model = AC.modelAsset(a.kind) })
			end
			view.animals = av
		end
		-- [요리 개발] 쓸 수 있는 뼈대·재료·조리법과 내 요리책(서버 판정 결과만)
		if D.RecipeLab then
			local RL = D.RecipeLab
			local rec = state.recipes or { book = {}, fails = 0 }
			local home = state.homes and state.homes[state.portId]
			local kitchen = if home and home.facilities then (home.facilities.kitchen or 0) else 0
			local rv = { bases = {}, ings = {}, methods = {}, book = {}, fails = rec.fails or 0, lastFail = rec.lastFail, kitchen = kitchen, maxIngs = RL.maxIngs(kitchen), records = {} }
			local function nm(id) return RL.ingName(id, D.Ports.Goods) end
			for _, b in RL.BASES do
				local known = b.starter or state.discovered["recipe_tavern_" .. b.port] == true
				if known then
					local names = {}
					for _, id in b.ings do table.insert(names, nm(id)) end
					table.insert(rv.bases, { key = b.key, name = b.name, ings = b.ings, ingNames = names, method = b.method, base = true })
				end
			end
			local seenIng = {}
			local function addIng(id)
				if seenIng[id] or not RL.tagsOf(id) then return end
				seenIng[id] = true
				table.insert(rv.ings, { id = id, name = nm(id), rare = (string.match(id, "^game:(.+)$") and RL.SPECIAL[string.match(id, "^game:(.+)$")]) ~= nil })
			end
			for id, n in state.cargo do if (n or 0) >= 1 then addIng(id) end end
			local life = (state.stats :: any).life
			if type(life) == "table" then for _, row in life do if type(row) == "table" then for id in row do if id ~= "*" then addIng(id) end end end end end
			local hunted = (state.stats :: any).hunted or {}
			for sp, n in hunted do
				if (n or 0) > 0 then
					addIng("game:" .. sp)
					if RL.TROPHY[sp] and D.LifeHunt.Species[sp] then
						table.insert(rv.records, { id = sp, name = D.LifeHunt.Species[sp].name, count = n, special = RL.SPECIAL[sp] and RL.SPECIAL[sp].name or nil, cookable = not RL.NO_COOK[sp] })
					end
				end
			end
			table.sort(rv.ings, function(a, b) return a.name < b.name end)
			for _, m in RL.METHODS do table.insert(rv.methods, { id = m.id, name = m.name, open = kitchen >= m.kitchen, kitchen = m.kitchen }) end
			for _, r in rec.book do
				local names = {}
				for _, id in r.ings do table.insert(names, nm(id)) end
				table.insert(rv.book, { key = r.key, name = r.name, parent = r.parent, ings = r.ings, ingNames = names, method = r.method, stars = r.stars, rare = r.rare,
					portName = r.port and D.Ports.Ports[r.port] and D.Ports.Ports[r.port].name or nil })
			end
			local got = {}
			for _, r in rec.book do got[r.key] = true end
			rv.legends = {}
			for _, l in RL.LEGENDS do table.insert(rv.legends, { name = if got[l.key] then l.name else "???", rumor = l.rumor, found = got[l.key] == true }) end
			local culture = D.CultureRegions and D.CultureRegions.ofPort(D.Ports.Ports, state.portId)
			rv.culture = culture
			view.recipes = rv
		end
		view.maps = {}
		for _, m in state.maps do
			table.insert(view.maps, { toName = D.Ports.Ports[m.to].name })
		end
		do
			local w = D.Voyage.weather(state.day, state.portId)
			view.weather = { id = w.id, name = w.name, hint = w.hint, wind = w.wind }
			view.forecast = {}
			if table.find(state.companions, "t_navigator") then
				for i = 1, 3 do
					local f = D.Voyage.weather(state.day + i, state.portId)
					table.insert(view.forecast, { inDays = i, name = f.name })
				end
			end
		end
		view.morale = state.morale
		view.feastCost = math.max(10, state.ship.crew * 3)
		if state.rumor and state.rumor.portId == state.portId then
			view.rumor = state.rumor
		end
		view.talk = state.talk
		view.auto = state.auto
		view.actIntro = state.actIntro
		if state.voyageChoice then
			local vc = state.voyageChoice
			if vc.kind == "merchant" then
				view.voyageChoice = {
					title = "상선 조우", art = "harbor", npc = "상선 선장",
					lines = { "수평선에서 상선 한 척이 다가온다. 돛에는 낯선 깃발이 달려 있다.", "\"이쪽은 짐이 많소. 서로 이문을 나눌 수 있지 않겠소?\"" },
					choices = { { index = 1, text = "공정하게 거래한다" }, { index = 2, text = "대포를 겨누고 짐을 요구한다 (위험)" }, { index = 3, text = "정중히 인사하고 보낸다" } },
				}
			else
				view.voyageChoice = {
					title = "해상 봉쇄", art = "storm", npc = "해군 장교",
					lines = { "해군 함선들이 항로를 막고 있다. 깃발이 신호를 보낸다.", "\"통행료를 내시오. 아니면 되돌아가시오.\"" },
					choices = { { index = 1, text = "통행료를 낸다" }, { index = 2, text = "돌파를 시도한다 (위험)" }, { index = 3, text = "먼 길로 돌아간다 (하루 지연)" } },
				}
			end
		end
		do
			local tier = D.Regions.tierOf(port.id, port.lat, port.lon)
			view.act = D.Narrative.Regions[tier]
			if next(state.stats.visited) ~= nil then
				local n = 0
				for _ in state.stats.visited do
					n += 1
				end
				if n <= 1 and state.day <= 3 then
					view.prologue = D.Narrative.Prologues[state.nationId] or D.Narrative.Prologue
				end
			end
			local activeQuest
			for _, q in D.Quests.Quests do
				if state.quests.active[q.id] then
					activeQuest = q
					break
				end
			end
			local locked
			for ri, r in D.Regions.List do
				if not D.Regions.isOpen(state.careers.adventure.level, D.Regions.homeTier(D.Ports.Ports, D.Ports.Nations[state.nationId]), ri) then
					locked = r
					break
				end
			end
			local cargoAny = false
			for _, qty in state.cargo or {} do
				if type(qty) == "number" and qty > 0 then
					cargoAny = true
				end
			end
			-- 첫 항해 목표 체크리스트 (처음 몇 단계를 막힘 없이 따라가도록)
			do
				local visited = 0
				for _ in state.stats.visited do
					visited += 1
				end
				local hasQuest = next(state.quests.active) ~= nil or next(state.quests.done) ~= nil
				local steps = {
					{ "교역소에서 특산품을 사 보기", cargoAny or visited >= 2 or state.day > 1 },
					{ "다른 항구로 출항하기", visited >= 2 },
					{ "주점에서 동료 영입하기", #state.companions > 0 },
					{ "소문을 듣거나 사람과 이야기해 일지에 의뢰 올리기", hasQuest },
					{ "항구 3곳 방문하기", visited >= 3 },
				}
				local left = 0
				for _, st in steps do
					if not st[2] then
						left += 1
					end
				end
				if left > 0 then
					local list, marked = {}, false
					for _, st in steps do
						local mark = if st[2] then "✅" elseif not marked then "▶" else "⬜"
						if not st[2] then
							marked = true
						end
						table.insert(list, { text = st[1], done = st[2], mark = mark })
					end
					view.guide = { title = "첫 항해 목표", steps = list }
				end
			end
			local who = if #state.companions > 0 then D.Specialties.CompanionById[state.companions[1]].name else "늙은 항해사 베르나르"
			view.advice = { who = who, text = D.Narrative.advice({ coins = state.coins, ship = state.ship, morale = state.morale, cargoAny = cargoAny }, D.Regions, #state.companions > 0, activeQuest, locked) }
			-- 화면 중앙 상단 동료 말풍선: 인사 한마디와 '앞으로 할 일'
			do
				local companionId = state.companions[1]
				if companionId then
					local pool = D.CompanionTalk.Talk[companionId] and D.CompanionTalk.Talk[companionId][D.Specialties.affinityTier(state.affinity[companionId] or 0)]
					if pool and #pool > 0 then
						view.advice.line = pool[1 + state.day % #pool]
					end
					view.advice.companionId = companionId
				else
					view.advice.line = "선장님, 오늘도 좋은 바람입니다."
				end
				if view.guide then
					for _, st in view.guide.steps do
						if not st.done then
							view.advice.next = st.text
							break
						end
					end
				end
			end
		end

		-- 항해 미리보기
		view.routes = {}
		local questTargets = {}
		for _, q in D.Quests.Quests do
			if state.quests.active[q.id] and q.portId then
				questTargets[q.portId] = q.name
			end
		end
		for _, portId in sortedKeys(D.Ports.Ports) do
			if portId ~= port.id and D.PortEras.isOpen(portId, S.State.year(state)) then
				local plan = S.Sailing.preview(state, portId)
				local region = D.Regions.of(D.Ports.Ports[portId])
				local locked, blockTab, missingKnowledge = S.Sailing.regionBlock(state, D.Ports.Ports[portId])
				table.insert(view.routes, {
					region = region.name,
					locked = locked, blockTab = blockTab, missingKnowledge = missingKnowledge,
					id = portId,
					yard = D.Ports.Ports[portId].shipyard == true,
					quest = questTargets[portId],
					name = D.Ports.Ports[portId].name,
					days = plan.days,
					supplies = plan.supplies,
					coal = plan.coal,
					distanceKm = math.floor(plan.distanceKm),
					-- [교역 항로 견적] 현재 시세 고정 가정의 예상 손익. 실제 판매·항해 판정과 저장은 변경하지 않는다.
					upkeepCost = view.fleet.dailyUpkeep * plan.days,
					cargoProfit = (function()
						local sum, any = 0, false
						for goodId, qty in state.cargo do
							-- 매입 기록이 없는 화물과 항해에 쓸 석탄은 이익 견적에서 제외한다.
							local basis = state.basis[goodId]
							local amount = if goodId == "coal" then math.max(0, qty - (plan.coal or 0)) else qty
							if type(amount) == "number" and amount > 0 and D.Ports.Goods[goodId] and type(basis) == "number" and basis > 0 then
								any = true
								local unit = D.TradeMath.sellPrice(portId, goodId, ctx.market:get(portId, goodId), rate * S.Knowledge.goodsMult(state, goodId),
									ctx.market:eventMult(portId, goodId) * S.History.mult(state, portId, goodId)
									* (if S.Econ and S.Econ.marketFactor then S.Econ.marketFactor(state, portId, goodId) else 1))
								sum += (unit - basis) * amount
							end
						end
						return if any then math.floor(sum) else nil
					end)(),
				})
			end
		end

		do
			-- 가장 가까운 조선소 (항로 목록에서 거리 순으로)
			local best
			for _, r in view.routes do
				if r.yard and not r.locked and (not best or r.distanceKm < best.distanceKm) then
					best = r
				end
			end
			view.nearestYard = best and { id = best.id, name = best.name, days = best.days, distanceKm = best.distanceKm, supplies = best.supplies } or nil
		end
		view.counsel = S.Advice.list(state) -- 동료 조언 (view.advice 는 항구 인사말이 이미 쓴다)
		-- 조선소
		view.shipyard = { available = port.shipyard, ships = {}, supplyCost = math.max(1, math.floor(S.Shipyard.SUPPLY_COST * S.Harbor.costMult(state))), hireCost = math.max(1, math.floor(S.Shipyard.HIRE_COST * S.Harbor.costMult(state))), repairCost = math.max(1, math.floor(S.Shipyard.REPAIR_COST * S.Harbor.costMult(state))) }
		do
			-- 수리: 기함과 선단의 부족한 선체 합계와 전부 고칠 때의 비용
			local def0 = S.State.shipDef(state)
			local capK = if port.shipyard then 1 else 0.6 -- 조선소 없는 항구는 응급 수리(선체 60%까지, 비용 2배)
			local missing, maxHull = math.max(0, math.floor(def0.hull * capK) - state.ship.hull), def0.hull
			local fullMissing = def0.hull - state.ship.hull
			for _, f in state.fleet do
				local fd = D.Ships.Ships[f.id]
				missing += math.max(0, math.floor(fd.hull * capK) - f.hull)
				fullMissing += fd.hull - f.hull
				maxHull += fd.hull
			end
			view.shipyard.missing = math.max(0, missing)
			view.shipyard.fullMissing = math.max(0, fullMissing)
			view.shipyard.maxHull = maxHull
			view.shipyard.field = not port.shipyard
			-- [길잡이 정비 견적] 서버 Repair와 동일한 실제 수리 1점 비용을 전달한다.
			view.shipyard.repairUnitCost = view.shipyard.repairCost * (if port.shipyard then 1 else 2)
				* (1 + (if def0.trait then def0.trait.repair or 0 else 0))
				* (if port.shipyard and S.CityInvestment then S.CityInvestment.repairMultiplier(state) else 1)
			view.shipyard.repairTotal = math.floor(math.max(0, missing) * view.shipyard.repairUnitCost + 0.5)
		end
		local culture = D.CultureRegions.ofPort(D.Ports.Ports, state.portId)
		for _, shipId in D.Ships.Order do
			local s = D.Ships.Ships[shipId]
			-- [지역 조선소] 기존 28척의 목록은 보존. 신규 함종은 해당 문화권·특별 항구에서만 진열.
			local localShip = not s.newRegional or s.id == state.ship.id or
				(if s.specialPort then s.specialPort == state.portId
					else s.regions and culture and table.find(s.regions, culture) ~= nil)
			if localShip then
			local locked = nil
			if s.techReq and not state.tech[s.techReq] then
				locked = "연구 필요: " .. D.Tech.Tech[s.techReq].name
			end
			locked = locked or D.Ships.saleBlock(s, culture, state.nationId, state.portId, state.careers.adventure.level)
			local fleetAfter
			if #state.fleet < S.State.MAX_FLEET and not locked and s.price > 0 then
				local preview = table.clone(state)
				preview.fleet = table.clone(state.fleet)
				table.insert(preview.fleet, { id = s.id, hull = s.hull })
				fleetAfter = {
					capacity = S.State.cargoCapacityFor(preview, def),
					speed = S.State.fleetSpeed(preview, def.speed),
					crew = S.State.totalCrew(preview),
					cannons = def.cannons + S.State.fleetCannons(preview),
				}
			end
			table.insert(view.shipyard.ships, {
				id = s.id,
				rowed = s.rowed, nation = s.nation, regions = s.regions,
				trait = s.trait, newRegional = s.newRegional, specialPort = s.specialPort,
				name = s.name,
				steam = s.steam,
				price = s.price,
				cargo = s.cargo,
				speed = s.speed,
				hull = s.hull,
				cannons = s.cannons,
				crew = s.crew,
				fuelPerDay = s.fuelPerDay, rowed = s.rowed,
				-- [교체 예고] 기존 절반값 보상과 선단·기술을 포함한 실제 화물칸 예상치.
				fleetAfter = fleetAfter,
				tradeIn = math.floor(def.price * 0.5),
				netCost = s.price - math.floor(def.price * 0.5),
				capacityAfter = S.State.cargoCapacityFor(state, s),
				canCarry = S.State.cargoUsed(state) <= S.State.cargoCapacityFor(state, s),
				summary = s.summary,
				class = s.class,
				className = D.Ships.ClassNames[s.class],
				locked = locked or (if s.class >= 2 and state.license < s.class - 1 then "면허 필요: " .. D.Ships.Licenses[s.class - 1].name else nil),
				owned = (s.id == state.ship.id),
			})
			end
		end

		-- 탐험 지점
		view.fieldWildlifeTrack = if S.FieldWildlifeTracks then S.FieldWildlifeTracks.view(state, ctx) else nil
		-- This read-only status is visible even when exact native and settlement providers are absent.
		if S.LandHuntOperations then
			view.landHunt = {}
			for siteId, profile in S.LandHuntOperations.profiles do
				if profile.portId == state.portId then
					local row = S.LandHuntOperations.view(state, siteId, ctx.landHunt)
					if row then table.insert(view.landHunt, row) end
				end
			end
			view.landHuntActive = S.LandHuntOperations.active(state, ctx.landHunt)
		end
	view.mineralDiscovery = if S.MineralDiscovery then S.MineralDiscovery.view(state, ctx) else nil
		view.sites = {}
		local court = S.Facility.courtCurrent(state, true)
		for _, site in D.Sites.Sites do
			if site.portId == port.id then
				local blocked = S.Discovery.siteEntryBlockReason(state, site)
				local hydrology = S.Econ and S.Econ.mineHydrology and S.Econ.mineHydrology(site.id)
				local left = 0
				-- [탐험 도감] 보상 규칙을 바꾸지 않고 서버가 이미 검증한 미발견 카드만 현장 연출에 전달한다.
				local observableCards = {}
				local fieldQuest, fieldStory, selectedQuest
				for _, q in D.Quests.Quests do
					if q.exploreSite == site.id and not state.quests.done[q.id] and S.Quest.visible(state, q)
						and q.cardId and not state.discovered[q.cardId]
						and table.find(site.pool, q.cardId) and not S.Discovery.cardBlockReason(state, D.Cards.ById[q.cardId]) then
						if not selectedQuest or state.quests.active[q.id] then selectedQuest = q end
						if state.quests.active[q.id] then break end
					end
				end
				if selectedQuest then
					local q = selectedQuest
					fieldQuest = string.format("%d/5단 · %s", D.Quests.Grade(q), q.name)
					local nextName
					for _, nextId in D.Quests.Followups[q.id] or {} do
						local follow = D.Quests.ById[nextId]
						if follow and not state.quests.done[nextId] and D.Quests.Kit.choiceMet(state, follow.needChoice) then
							nextName = follow.name
							break
						end
					end
					fieldStory = { questId = q.id, cardId = q.cardId, name = q.name, lead = q.leadSource or "현장 기록",
						problem = q.problem or q.story or q.summary, nextName = nextName }
				end
				for _, cardId in site.pool do
					if not state.discovered[cardId] then
						left += 1
						if not S.Discovery.cardBlockReason(state, D.Cards.ById[cardId]) then
							table.insert(observableCards, cardId)
						end
					end
				end
				table.insert(view.sites, {
					id = site.id,
					portId = site.portId, -- 기존 지상맵의 지역 문화권·배경 선택에 필요
					name = site.name,
					minLevel = site.minLevel,
					days = site.days,
					left = left,
					fieldQuest = fieldQuest, -- 현지 퀘스트 조건을 통과한 진행 단계만 알린다.
					fieldStory = fieldStory, -- 기존 퀘스트·카드·후속 의뢰에서 읽은 현장 정보, 저장 없음.
					observableCards = observableCards, -- 저장 상태가 아닌 탐험 화면용 임시 후보
					fieldCheckpoint = S.Discovery.checkpointOf(state, site), -- 동일 탐험의 마지막 서버 접수 단계
					marketSurvey = S.Discovery.marketSurvey and S.Discovery.marketSurvey(state, site),
					storyBossRoom = S.Discovery.bossRoomStory and S.Discovery.bossRoomStory(state,site),
					storyInquiry = S.Discovery.inquiryStory and S.Discovery.inquiryStory(state,site),
					storyWarRescue = S.Discovery.warRescueStory and S.Discovery.warRescueStory(state,site),
					floodState = if hydrology and (hydrology.status == "closed" or (hydrology.status == "reopened" and hydrology.day - hydrology.ended <= 2)) then hydrology.status else nil,
					fromYear = site.fromYear,
					locked = blocked,
					unlocked = blocked == nil,
				})
				-- The letter opens its known site without starting the quest or changing ordinary field rewards.
				if court and S.Quest.courtGround(state, court.id, site.id, true) then
					view.sites[#view.sites].courtSurvey = { id = court.id, locked = S.Discovery.siteBaseBlockReason(state, site), observation = D.Quests.ById[court.id].courtLetter.observation }
				end
				-- 일반 발견을 완료한 기존 선장도 현장 의뢰일 때만 기존 지상맵을 다시 방문한다.
				local eligibleGround=table.clone(state.quests.active)
				local acquisition=D.Quests.CardAcquisition
				for _,route in acquisition.Challenges do
					if route.authoredLocal and route.site==site.id and acquisition.step(route,"Ground")==0 then
						eligibleGround[route.id]=eligibleGround[route.id] or true
					end
				end
				for id in eligibleGround do
					local route=S.Quest.cardGroundRoute(state,id,site.id)
					if route then
						local display=view.sites[#view.sites]
						local observation=route.observation or site.pool[1]
						local blocked=S.Discovery.siteBaseBlockReason(state,site)
						if not table.find(site.pool,observation) then blocked="이 현장에 이야기 기록이 없어요" end
						display.cardAcquisitions=display.cardAcquisitions or {}
						display.cardAcquisitions[id]={id=id,locked=blocked,observation=observation}
					end
				end
			end
		end

		-- [탐험 항구 추천] 현재 서버 조건을 그대로 검사한다. 이동 후 소비할 보급품도 포함한다.
		view.nearestExplore = nil
		local localReady = false
		for _, site in view.sites do
			if site.unlocked and site.left > 0 then localReady = true; break end
		end
		if not localReady then
			local routes = {}
			for _, route in view.routes do
				if not route.locked and (route.coal or 0) <= (state.cargo.coal or 0)
					and route.supplies <= state.ship.supplies then routes[route.id] = route end
			end
			local best
			local daily = D.Voyage.suppliesPerDay(S.State.totalCrew(state))
			for _, site in D.Sites.Sites do
				local route = routes[site.portId]
				if route and (not best or route.distanceKm < best.distanceKm)
					and state.ship.supplies >= route.supplies + daily * site.days
					and not S.Discovery.siteEntryBlockReason(state, site) then
					best = { id = route.id, name = route.name, days = route.days, distanceKm = route.distanceKm,
						siteName = site.name, supplies = route.supplies + daily * site.days }
				end
			end
			view.nearestExplore = best
		end

		-- 지식 트리(보고·이해·효과)
		view.knowledge = S.Knowledge.viewOf(state)
		view.history = S.History.viewOf(state)
		view.alternateHistory = S.Econ and S.Econ.alternateHistory and S.Econ.alternateHistory(state) or nil
		view.exchange = S.Stock.viewOf(state)
		view.portBuildings = S.Build.viewOf(state)
		view.pace = S.Pace.viewOf(state)
		view.world = S.World.viewOf(state)
		view.worldFirstTechnology = S.Econ and S.Econ.worldFirstNews and S.Econ.worldFirstNews(state) or nil
		-- Only show funded, locally legal offers once the durable player reservation
		-- path is available. World receipts and private request IDs never go here.
		if state._firstSupplyReady == true and S.Econ and S.Econ.firstSupplyOffers and S.Trade and S.Trade.firstSupplyQuote then
			view.firstTechnologySupply = {}
			for _, offer in ipairs(S.Econ.firstSupplyOffers(state)) do
				local owned = state.cargo and state.cargo[offer.goodId] or 0
				local amount = math.min(owned, offer.quantity, S.Econ.orderCap(state))
				local quote = nil
				if amount > 0 then
					quote = S.Trade.firstSupplyQuote(state, { firstSupplyId = offer.id, goodId = offer.goodId, amount = amount }, ctx)
					if not quote and amount > 1 then
						quote = S.Trade.firstSupplyQuote(state, { firstSupplyId = offer.id, goodId = offer.goodId, amount = 1 }, ctx)
					end
				end
				-- Captains without the material can see the funded need, not a buy button.
				local canSupplyLater = amount == 0 and S.Trade.firstSupplyQuote(
					state, { firstSupplyId = offer.id, goodId = offer.goodId, amount = 1 }, ctx, true)
				if quote or canSupplyLater then
					table.insert(view.firstTechnologySupply, {
						id = offer.id, goodId = offer.goodId, amount = quote and quote.amount or 0,
						paid = quote and quote.paid, quantity = offer.quantity, left = offer.left,
					})
				end
			end
		end
		view.diplo = S.Diplomacy.viewOf(state)
		view.worldNations = S.Econ and S.Econ.worldSummary and S.Econ.worldSummary(state) or nil
		view.autoStory = state.autoStory
	view.order = S.Order.viewOf(state)
	view.room = S.Room.viewOf(state)
		view.people = S.People.viewOf(state)
		view.mailDocuments = S.MailDocuments and S.MailDocuments(state) or {}

		-- 학자
		view.civicStudies = S.Discovery.civicStudies and S.Discovery.civicStudies(state) or nil
		view.scholars = {}
		for _, sc in D.Scholars.Scholars do
			if sc.portId == port.id then
				local status = "ready"
				if state.scholarsMet[sc.id] then
					status = "met"
				elseif year < sc.fromYear then
					status = tostring(sc.fromYear) .. "년부터"
				elseif year > sc.toYear then
					status = "만날 수 없음"
				elseif state.fame < sc.minFame then
					status = string.format("명성 %d 필요", sc.minFame)
				end
				table.insert(view.scholars, { id = sc.id, name = sc.name, status = status, reportable = if year >= sc.fromYear and year <= sc.toYear and (status == "ready" or status == "met") then S.Knowledge.reportableCount(state, sc) else 0 })
			end
		end

		-- 퀘스트
		view.quests = { active = {}, available = {}, doneCount = 0, otherPortDeliver = 0, done = {}, localOpen = {} }
		local goals = {}
		local clues,storyRewards,portStories,storyGates={}, {}, {}, {}
		local tracked=state.quests.cardTarget
		view.cardAcquisition = {goals=goals,clues=clues,rewards=storyRewards,portStories=portStories,gates=storyGates,tracked=tracked,prologue=state.quests.done["pr_" .. tostring(state.nationId) .. "_4"]==true}
		local function addPortStory(quest)
			if quest and not quest.cardAcquisitionPaused and quest.portId==port.id and D.Quests.CardAcquisition.isPortRequest(quest) then
				local allow,reason
				if quest.cardAcquisitionGoal then
					allow,reason=S.Quest.cardGoalOffer(state,quest)
					if not state.quests.active[quest.id] and not state.quests.done[quest.id] then
						goals[quest.id]={status=if allow then "available" else "locked",progress=0,reason=reason}
					end
				else allow,reason=S.Quest.visible(state,quest) end
				local status=if state.quests.done[quest.id] then "done" elseif state.quests.active[quest.id] then "active" elseif allow then "available" else "locked"
				if status=="active" or status=="available" then
					table.insert(portStories,{id=quest.id,name=quest.name,speaker=quest.speaker,status=status})
				elseif status=="locked" and reason then storyGates[quest.id]=reason end
			end
		end
		-- Generated card goal ids intentionally live only in ById, never in the ordinary quest array.
		for _, quest in D.Quests.Quests do
			if quest.discoveryClue then clues[quest.id]=S.Quest.discoveryClueMet(state,quest) end
			if not quest.cardAcquisitionGoal then addPortStory(quest) end
		end
		local trackedQuest=tracked and D.Quests.ById[tracked]
		if trackedQuest and trackedQuest.cardAcquisitionGoal then addPortStory(trackedQuest) end
		for id in state.quests.active do
			local quest=D.Quests.ById[id]
			if id~=tracked and quest and quest.cardAcquisitionGoal then addPortStory(quest) end
		end
		view.cardAcquisition.storyChoices={}
		for eventId,route in D.Quests.CardAcquisition.ChoiceByEvent do
			local choice=state.story[eventId]
			if choice and route.choicePorts and route.choicePorts[choice] then view.cardAcquisition.storyChoices[route.id]=choice end
		end
		local scholarMinimum=D.Facilities.visitMinimum("scholar",state.portId)
		local scholarDevelopment=if scholarMinimum and scholarMinimum>1 then S.Village.portDev(state,state.portId) else nil
		view.cardAcquisition.knowledgeCollection={
			progress=D.Quests.BattleChest.collectionProgress(D,state),
			taken=state.stats.knowledgeChestTaken or {},
			atScholar=D.Facilities.has("scholar",state.portId,S.Harbor.level(state),scholarDevelopment and scholarDevelopment.level),
		}
		view.cardAcquisition.battleChests={}
		for source,record in state.stats.storyBattleRewards or {} do
			local model=if type(record)=="table" then record else D.Quests.BattleChest.restore(D,state,source,record)
			if model then view.cardAcquisition.battleChests[source]={tier=model.tier,ids=model.ids} end
		end
		local finalCard="nav_star_compass"
		local reportNode=D.KnowledgeTree.ById[finalCard]
		if reportNode then
			local status,missing=D.KnowledgeTree.status(state,reportNode)
			local names={}
			for _, id in missing do if D.Cards.ById[id] then table.insert(names,D.Cards.ById[id].name) end end
			view.cardAcquisition.report={id=finalCard,status=status,need=table.concat(names," · "),
				facility=D.Facilities.has("scholar",state.portId,S.Harbor.level(state))==true}
		end
		for id, active in state.quests.active do
			local quest = D.Quests.ById[id]
			if quest and quest.cardAcquisitionGoal then
				goals[id]={status=if quest.cardAcquisitionPaused then "paused" else "active",
					progress=if quest.cardAcquisitionPaused then active.delivered else S.Quest.progress(state,quest),cardSteps=active.cardSteps}
			end
		end
		-- 입문 진행률은 기존 완료 기록에서만 계산한다. 별도 저장 없음.
		do
			local total, done = 0, 0
			for _, q in D.Quests.Quests do
				if q.starterGiver then
					total += 1
					if state.quests.done[q.id] then done += 1 end
				end
			end
			if done > 0 or not state.quests.done["pr_" .. tostring(state.nationId) .. "_4"] then
				view.quests.starter = { total = total, done = done, basicDone = state.quests.done.intro_palace_2 == true }
			end
		end
		local shownDeliver = 0
		for id in state.quests.done do
			view.quests.doneCount += 1
			local dq = D.Quests.ById[id]
			local receipt = dq and dq.cardAcquisitionRegion and state._questRewards and state._questRewards[id]
			if receipt and receipt.card and receipt.card.id==dq.battleCardRewardId then
				storyRewards[receipt.card.id]=dq.name
			end
			if dq and dq.cardAcquisitionGoal then
				goals[id] = { status = "done", progress = dq.amount }
			elseif dq then
				local _, ending = S.Quest.storyOf(dq)
				-- [장 완료·결과 연출] 장 제목과 그 장의 마지막 단계인지(다음 단계 없음) 함께 보낸다.
				local chapterName = dq.chapter or (string.find(dq.summary or "", " — ", 1, true) and string.sub(dq.summary, 1, (string.find(dq.summary, " — ", 1, true) :: number) - 1)) or nil
				table.insert(view.quests.done, { id = dq.id, name = dq.name, summary = dq.summary, strand = dq.strand, grade = D.Quests.Grade(dq), ending = ending,
					chapter = chapterName, chapterEnd = D.Quests.ChapterEnd[dq.id] == true or (not dq.chapter and chapterName ~= nil and D.Quests.Followups[dq.id] == nil),
					starterGiver = dq.starterGiver, speaker = dq.speaker,
					hasNext = D.Quests.Followups[dq.id] ~= nil, result = dq.result,
					rewardCoins = dq.rewardCoins, rewardFame = dq.rewardFame, rewardXp = dq.rewardCareer and dq.rewardXp or nil, rewardCareer = dq.rewardCareer,
					receipt = state._questRewards and state._questRewards[dq.id] or nil,
					nextName = D.Quests.Followups[dq.id] and #D.Quests.Followups[dq.id] == 1 and D.Quests.ById[D.Quests.Followups[dq.id][1]].name or nil,
					rewardPermit = dq.rewardPermit and D.Ports.Ports[dq.rewardPermit] and D.Ports.Ports[dq.rewardPermit].name or nil,
					rewardCard = dq.rewardCardId and D.Cards.ById[dq.rewardCardId] and D.Cards.ById[dq.rewardCardId].name or nil })
			end
		end
		table.sort(view.quests.done, function(a, b) return a.name < b.name end)
		-- [이야기책] 내가 고른 이야기 선택(작은 표). 저널의 소설처럼 읽기에서 "나의 선택"으로 보여 준다.
		view.quests.choices = (state.stats and state.stats.storyChoices) or {}
		view.quests.firstBasicFisherySupplies = state.stats.firstBasicFisherySupplies
		for _, q in D.Quests.Quests do
			-- The main journal is not subject to the tavern board's four-delivery display limit.
			-- Combat readiness and linked routes come from the exact existing portStoryActions gates.
			if q.portId==state.portId and not state.quests.done[q.id] and not q.cardAcquisitionRegion
				and q.kind~="win" and q.kind~="war_clear" and q.kind~="duel_leader" and S.Quest.visible(state,q) then
				table.insert(view.quests.localOpen,{id=q.id,active=state.quests.active[q.id]~=nil})
			end
			if state.quests.active[q.id] then
				-- 지정 현장이 없는 카드 의뢰의 실제 발견 후보. 현재 항구/기존 항로만 사용한다.
				local discoveryDestination
				if q.cardId and not q.exploreSite and not q.portId and not state.discovered[q.cardId]
					and (q.kind == "understand_card" or q.kind == "discover_card") then
					local pending, seen = { q.cardId }, {}
					local routes = {}
					for _, route in view.routes do routes[route.id] = route end
					local bestRank, bestDistance = -1, math.huge
					while #pending > 0 do
						local id = table.remove(pending)
						if not seen[id] then
							seen[id] = true
							local card = D.Cards.ById[id]
							if card and not state.discovered[id] and not S.Discovery.cardBlockReason(state, card) then
								for _, site in D.Sites.Sites do
									local route = routes[site.portId]
									if table.find(site.pool, id) and (site.portId == state.portId or route)
										and (not site.fromYear or year >= site.fromYear)
										and state.careers.adventure.level >= site.minLevel then
										local here = site.portId == state.portId
										local blocked = here and S.Discovery.siteBlockReason(state, site) or nil
										local rank = if here and not blocked then 3 elseif route and not route.locked then 2 elseif here then 1 else 0
										local distance = route and route.distanceKm or 0
										if rank > bestRank or (rank == bestRank and distance < bestDistance) then
											bestRank, bestDistance = rank, distance
											discoveryDestination = { portId = site.portId, siteId = site.id, name = site.name, cardId = id, blocked = blocked }
										end
									end
								end
							end
							local node = D.KnowledgeTree.ById[id]
							if q.kind == "understand_card" then
								for _, need in (node and node.needs) or {} do
									if not state.reported[need] then table.insert(pending, need) end
								end
							end
							for _, need in (card and card.research and card.research.found) or {} do
								if not state.discovered[need] then table.insert(pending, need) end
							end
							for _, need in (card and card.research and card.research.reported) or {} do
								if not state.reported[need] then table.insert(pending, need) end
							end
						end
					end
				end
				local previousId = q.storyAfter or q.after
				if not previousId and q.afterAny then
					for _, id in q.afterAny do if state.quests.done[id] then previousId = id break end end
				end
				local previous = previousId and D.Quests.ById[previousId]
				local nextNames = {}
				local waitingChoice = false
				for _, nextId in D.Quests.Followups[q.id] or {} do
					local nextQuest = D.Quests.ById[nextId]
					if nextQuest and not state.quests.done[nextId] then
						if D.Quests.Kit.choiceMet(state, nextQuest.needChoice) then
							table.insert(nextNames, nextQuest.name)
						elseif nextQuest.needChoice then
							local key = string.match(nextQuest.needChoice, "^([%w_]+)=")
							if key and not D.Quests.Kit.choice(state, key) then waitingChoice = true end
						end
					end
				end
				local nextName = if #nextNames > 0 then table.concat(nextNames, " · ") elseif waitingChoice then "선택에 따라 달라지는 결말" else nil
				table.insert(view.quests.active, {
					id = q.id,
					name = q.name,
					summary = q.summary,
					story = (S.Quest.storyOf(q)),
					strand = q.strand or (if q.companionId then "companion" else nil),
					kind = q.kind,
					starterGiver = q.starterGiver, starterTab = q.starterTab, starterPage = q.starterPage,
					grade = D.Quests.Grade(q),
					progress = S.Quest.progress(state, q),
					cardSteps = if q.cardAcquisitionRegion then state.quests.active[q.id].cardSteps else nil,
					amount = q.amount,
					rewardCoins = q.rewardCoins,
					rewardCard = q.rewardCardId and D.Cards.ById[q.rewardCardId] and D.Cards.ById[q.rewardCardId].name or nil,
					story2 = D.Quests.Kit.questExtras(state, q), -- [이야기 퀘스트 시스템] 선택지·대결 상대·인물 대사
					-- [퀘스트 대화 연출 · 2026-11-28] 누가 말하는지(초상·이름·역할). 판정·저장 무관.
					talk = (function()
						local comp = q.companionId and D.Specialties.CompanionById[q.companionId]
						if q.speaker then
						local role = if q.speaker == "학자" then "scholar" elseif q.speaker == "길드 서기" then "trade" elseif q.speaker == "제독" then "harbor" elseif string.find(q.speaker, "조선", 1, true) then "yard" elseif string.find(q.speaker, "주점", 1, true) then "tavern" else nil
						return { name = q.speaker, role = q.speakerRole or "", key = if q.starterGiver and role then "keeper:" .. role else "name" }
					end
						if comp then return { name = comp.name, role = "동료", key = "comp:" .. q.companionId } end
						local scholar = string.match(q.summary or "", "학자의 길 · ([^ ]+)")
						if scholar then return { name = scholar, role = "학자", key = "keeper:scholar" } end
						local nation = D.Ports.Nations[state.nationId]
						if string.sub(q.id, 1, 3) == "pr_" then
							local first = D.Specialties.CompanionById["n_" .. tostring(state.nationId)]
							return { name = if first then first.name else "첫 동료", role = (nation and nation.name or "") .. " 동료", key = "comp:n_" .. tostring(state.nationId) }
						end
						if string.sub(q.id, 1, 7) == "permit_" then return { name = "길드 서기", role = "상인 길드", key = "keeper:trade" } end
						if q.kind == "win" or q.kind == "war_clear" then return { name = "전투 교관", role = "전투 본부", key = "keeper:battle" } end
						if q.kind == "discover" or q.kind == "discover_card" or q.kind == "field" or q.kind == "understand" then return { name = "학자", role = "서재", key = "keeper:scholar" } end
						if q.kind == "deliver" then return { name = "상인 길드 서기", role = q.portId and D.Ports.Ports[q.portId] and D.Ports.Ports[q.portId].name or "", key = "keeper:trade" } end
						return { name = "주점 주인", role = "주점", key = "keeper:tavern" }
					end)(),
					-- [다음 할 일 안내 · 2026-11-28] 목적지·상품·인과(문제→원인→결과)·장 표시용. 판정·저장은 그대로.
					portId = q.portId, portName = q.portId and D.Ports.Ports[q.portId] and D.Ports.Ports[q.portId].name or nil,
					goodId = q.goodId, goodName = q.goodId and D.Ports.Goods[q.goodId] and D.Ports.Goods[q.goodId].name or nil,
					exploreSite = q.exploreSite, warId = q.warId, regionId = q.regionId, leaderId = q.leaderId, cardId = q.cardId,
					discoveryDestination = discoveryDestination,
					problem = q.problem or (function()
						-- 따로 적은 문제가 없으면 사연의 첫 문장을 '왜?'로 쓴다
						local hook = S.Quest.storyOf(q)
						hook = string.gsub(tostring(hook or ""), "^제%d+장%. ", "")
						local cut = string.find(hook, ". ", 1, true) or string.find(hook, "? ", 1, true) or string.find(hook, "! ", 1, true)
						return if cut then string.sub(hook, 1, cut) elseif #hook > 0 then hook else nil
					end)(),
					cause = q.cause, result = q.result,
					chapter = q.chapter or (string.find(q.summary or "", " — ", 1, true) and string.sub(q.summary, 1, (string.find(q.summary, " — ", 1, true) :: number) - 1)) or nil,
					guide = q.guide,
					-- [지난 이야기·다음 이야기] 앞 단계의 결말과 다음 단계 이름
					prevName = previous and previous.name or nil,
					prevEnding = previous and select(2, S.Quest.storyOf(previous)) or nil,
					nextName = nextName,
				})
			elseif not state.quests.done[q.id] and S.Quest.visible(state, q) and q.kind == "deliver" and q.strand ~= "main"
				and q.id ~= (D.Quests.PortobeloSilver and D.Quests.PortobeloSilver.supply)
				and (q.portId ~= state.portId or shownDeliver >= DELIVER_SHOWN_MAX) then
				-- 납품 의뢰는 지금 항구의 주점 게시판만, 최대 몇 개까지만 보여 준다 (나머지는 개수만 알린다)
				view.quests.otherPortDeliver += 1
			elseif not state.quests.done[q.id] and S.Quest.visible(state, q) then
				if q.kind == "deliver" and q.id ~= (D.Quests.PortobeloSilver and D.Quests.PortobeloSilver.supply) then
					shownDeliver += 1
				end
				table.insert(view.quests.available, { id = q.id, name = q.name, starterGiver = q.starterGiver, starterTab = q.starterTab, starterPage = q.starterPage, speaker = q.speaker, summary = q.summary .. (if q.rewardCardId and D.Cards.ById[q.rewardCardId] then " · 지식카드 보상: " .. D.Cards.ById[q.rewardCardId].name else ""), story = (S.Quest.storyOf(q)), strand = q.strand or (if q.companionId then "companion" else nil), grade = D.Quests.Grade(q), rewardCoins = q.rewardCoins, rewardCard = q.rewardCardId and D.Cards.ById[q.rewardCardId] and D.Cards.ById[q.rewardCardId].name or nil, auto = S.Quest.isAuto(q), kind = q.kind, goodId=q.goodId, exploreSite=q.exploreSite, cardId=q.cardId, leaderId=q.leaderId,
					choices=q.choices, warId = q.warId, regionId = q.regionId, portId = q.portId, portName = q.portId and D.Ports.Ports[q.portId] and D.Ports.Ports[q.portId].name or nil, progress = S.Quest.progressAny(state, q), amount = q.amount })
			end
		end

		-- An unpinned active discovery is local only when the existing destination resolver
		-- found an eligible real site in this port.
		for _, q in view.quests.active do
			local target=q.discoveryDestination
			if not q.portId and target and target.portId==state.portId and not target.blocked then
				table.insert(view.quests.localOpen,{id=q.id,active=true})
			end
		end

		-- [입문 과정] 기존 완료·수락·해금 기록에서만 일지 상태를 계산한다.
		if view.quests.starter then
			local entries = {}
			for _, q in D.Quests.Quests do
				if q.starterGiver then
					local previous = q.after and D.Quests.ById[q.after]
					local status = if state.quests.done[q.id] then "done" elseif state.quests.active[q.id] then "active" elseif S.Quest.visible(state, q) then "available" else "locked"
					table.insert(entries, { id = q.id, name = q.name, speaker = q.speaker, summary = q.summary, giver = q.starterGiver, tab = q.starterTab, page = q.starterPage,
						status = status, previous = previous and previous.name or nil, after = q.after, amount = q.amount,
						progress = if status == "done" then q.amount elseif status == "active" then S.Quest.progress(state, q) else 0 })
				end
			end
			view.quests.starter.entries = entries
		end

		-- [세계 현장 탐험] 10대 지역별 이야기 항로의 다음 목적지와 단서 유형을 표시한다.
		-- 서버가 기존 완료 기록과 선행 단계로 계산하므로 새로운 저장 상태는 필요하지 않다.
		view.quests.fieldRoutes = {}
		local routeIds = {}
		for _, q in D.Quests.Quests do
			if q.routeId then routeIds[q.routeId] = true end
			if q.exploreSite and not state.quests.done[q.id] and (not q.after or state.quests.done[q.after])
				and (not D.Quests.CardAcquisition.isPortRequest(q) or state.quests.active[q.id] or S.Quest.visible(state,q))
				and (not q.chapter or S.Quest.visible(state, q)) then
				local destination = D.Ports.Ports[q.portId]
				table.insert(view.quests.fieldRoutes, {
					id=q.id,name=q.name,grade=D.Quests.Grade(q),
					port = destination and destination.name or q.portId,
					summary = q.summary, here = q.portId == state.portId,
					routeId = q.routeId, routeName = q.routeName, leadSource = q.leadSource,
				})
			end
		end
		view.quests.routeCount = 0
		for _ in routeIds do view.quests.routeCount += 1 end
		table.sort(view.quests.fieldRoutes, function(a, b)
			if a.here ~= b.here then return a.here end
			return a.name < b.name
		end)

		-- 도감
		view.codex = { maxLevel = S.Codex.MAX_LEVEL, animLevel = S.Codex.ANIM_LEVEL, total = #D.Cards.Cards, found = S.State.countDiscovered(state), cards = {}, fields = {}, methods = {}, kinds = {}, rarities = {}, resources = {}, resourceCounts = {}, worldCounts = {}, topicCounts = {}, evidenceCounts = {} }
		-- [독서 기록] 서버에서 검증된 현재 책갈피만 클라이언트에 전달한다.
		view.codex.bookmarkId = if state.encyclopediaBookmarkId and state.discovered[state.encyclopediaBookmarkId] then state.encyclopediaBookmarkId else nil
		local fieldDiscipline = {}
		for _, disc in D.KnowledgeTree.Disciplines do
			fieldDiscipline[disc.field] = disc
		end
		view.codex.disciplineCount = #D.KnowledgeTree.Disciplines
		view.codex.plannedDisciplineCount = #D.KnowledgeTree.Planned
		-- [개체 연결] 외부 식별자는 검증된 값만 표시. 내부 연결은 카드/상품/항구/탐험지의 원본 식별자를 참조한다.
		-- [자동 개체 그래프] 기존 정규 원천(탐험지 카드풀, 실물 상품→지식, 연구 선행 노드)에서 직접 연결한다.
		-- 새 카드/유적/교역품을 기존 표에 추가하면 관계도 자동 늘어나며 중복 저장/외부 서버 요청이 없다.
		local linkedSites, resourceLinks, explorationLinks = {}, {}, {}
		local scholarNames = {}
		for _, scholar in D.Scholars.Scholars do scholarNames[scholar.id] = scholar.name end
		-- [지식→다음 이야기] 방금 완수한 지역 카드가 다음 퀘스트를 여는 원인을 역산한다.
		-- 저장을 늘리거나 보상을 재발급하지 않고 기존 after·done 관계만 사용한다.
		local nextRouteByQuest, nextRouteByCard = {}, {}
		for _, q in D.Quests.Quests do
			if q.routeId and q.after then nextRouteByQuest[q.after] = q end
		end
		for _, q in D.Quests.Quests do
			if q.routeId and q.cardId and state.quests.done[q.id] then
				local nextQuest = nextRouteByQuest[q.id]
				if nextQuest and not state.quests.done[nextQuest.id] then
					nextRouteByCard[q.cardId] = nextQuest
				end
			end
		end
		for _, site in D.Sites.Sites do
			linkedSites[site.id] = site.name
			for _, cardId in site.pool do
				explorationLinks[cardId] = explorationLinks[cardId] or {}
				table.insert(explorationLinks[cardId], site.id)
			end
		end
		for goodId, good in D.Ports.Goods do
			if good.knowledgeId then
				resourceLinks[good.knowledgeId] = resourceLinks[good.knowledgeId] or {}
				table.insert(resourceLinks[good.knowledgeId], goodId)
			end
		end
		local function relatedEntities(c, found)
			local out, seen = {}, {}
			if not found then return out end
			local function add(kind, target)
				if #out >= 8 then return end -- 모바일 카드 상세에서 무한 목록이 생기지 않도록 제한한다.
				local key = kind .. ":" .. target
				if seen[key] then return end
				seen[key] = true
				local name, cardId = nil, nil
				if D.Cards.ById[target] then
					cardId = target
					name = if state.discovered[target] then D.Cards.ById[target].name else "미발견 지식"
				elseif string.sub(target, 1, 5) == "good:" then
					local good = D.Ports.Goods[string.sub(target, 6)]
					name = good and good.name
				elseif string.sub(target, 1, 5) == "port:" then
					local port = D.Ports.Ports[string.sub(target, 6)]
					name = port and port.name
				elseif string.sub(target, 1, 5) == "site:" then
					name = linkedSites[string.sub(target, 6)]
				end
				if name then table.insert(out, {
					name = name, relation = D.Cards.RelationNames[kind] or kind,
					cardId = cardId, found = cardId and state.discovered[cardId] == true or false,
				}) end
			end
			for _, rel in (c.meta and c.meta.relations or {}) do add(rel.type, rel.target) end
			local node = D.KnowledgeTree.ById[c.id]
			for _, needId in (node and node.needs or {}) do add("requires", needId) end
			for _, goodId in resourceLinks[c.id] or {} do add("tradedAs", "good:" .. goodId) end
			for _, siteId in explorationLinks[c.id] or {} do add("foundAt", "site:" .. siteId) end
			return out
		end
		local function relatedNames(c, kind, primaryId)
			local names, seen = {}, {}
			local function include(discId)
				if not discId or discId == primaryId or seen[discId] then return end
				local d = D.KnowledgeTree.DisciplineById[discId]
				if d then
					seen[discId] = true
					table.insert(names, d.name)
				end
			end
			-- 카드별 원본 선행 지식을 먼저 읽어, 실제 식물학→의학 연구 등 교차 학문을 우선 표시.
			local node = D.KnowledgeTree.ById[c.id]
			for _, needId in (node and node.needs or {}) do
				local parent = D.KnowledgeTree.ById[needId]
				if parent then include(parent.disc) end
			end
			for _, discId in D.KnowledgeTree.CardRelatedDisciplines[c.id] or {} do include(discId) end
			for _, discId in (c.meta and c.meta.relatedDisciplines or {}) do include(discId) end
			for _, discId in RELATED_BY_KIND[kind] or {} do include(discId) end
			return names
		end
		for _, c in D.Cards.Cards do
			local method = S.Discovery.methodOf(c)
			local kind = D.Cards.kindOf(c)
			local cardNode = D.KnowledgeTree.ById[c.id]
			local disc = (cardNode and D.KnowledgeTree.DisciplineById[cardNode.disc]) or fieldDiscipline[c.field]
			local domain = disc and D.KnowledgeTree.TaxonomyById[disc.id] and D.KnowledgeTree.TaxonomyById[disc.id].domain
			local defKind = D.Cards.KindById[kind]
			local topicId = D.Cards.topicOf(c)
			local evidenceId = D.Cards.evidenceOf(c)
			local worldId = defKind and defKind.group or "culture"
			view.codex.topicCounts[topicId] = (view.codex.topicCounts[topicId] or 0) + 1
			view.codex.worldCounts[worldId] = (view.codex.worldCounts[worldId] or 0) + 1
			for _, pair in { { view.codex.methods, method }, { view.codex.kinds, kind }, { view.codex.rarities, c.rarity } } do
				pair[1][pair[2]] = (pair[1][pair[2]] or 0) + 1
			end
			local found = state.discovered[c.id] == true
			-- [근거 분류] 미발견 카드는 근거 유형을 공개하지 않고, 완료된 카드만 집계.
			if found then view.codex.evidenceCounts[evidenceId] = (view.codex.evidenceCounts[evidenceId] or 0) + 1 end
			local art = D.CardArt.Art[c.id]
			local origin = found and state.cardOrigins and state.cardOrigins[c.id] or nil
			local originPort = origin and origin.portId and D.Ports.Ports[origin.portId] or nil
			local originQuest = origin and origin.questId and D.Quests.ById[origin.questId] or nil
			local originEvent = origin and origin.eventId and (D.Story.ById[origin.eventId] or D.HistoryEvents.ById[origin.eventId]) or nil
			local profile = origin and DISCOVERY_PROFILES[origin.method] or nil
			local byMethod = CARD_METHOD_REASONS[c.id]
			local reason = origin and byMethod and byMethod[origin.method] or nil
			local reveal = if origin and (origin.method == "explore" or origin.method == "visit") then FIELD_REVEALS[c.field] else nil
			local scholarArc=origin and origin.scholarStory and D.Quests.CardAcquisition.ScholarById[origin.scholarStory]
			local originNames = { explore = "현장 탐험", learn = "인물 전수", quest = "퀘스트 완료", visit = "항구 발견", research = "문헌 연구", event = "이야기 사건", discover = "발견", card = "카드 보상" }
			local personResearch = S.ScholarMail and S.ScholarMail.personResearchPath(c.id)
			local fusion = cardNode and D.KnowledgeTree.fusionProgress(state, cardNode.disc)
			table.insert(view.codex.cards, {
				id = c.id,
				field = c.field,
				rarity = c.rarity,
				method = method,
				kind = kind,
				kindName = defKind and defKind.name or "기타",
				topicId = topicId,
				topic = D.Cards.TopicById[topicId] and D.Cards.TopicById[topicId].name or "기타",
				-- [검증 분리] 미발견 카드의 근거 세부 사항은 공개하지 않는다.
				evidenceId = if found then evidenceId else nil,
				evidence = if found then D.Cards.EvidenceNames[evidenceId] else nil,
				entityType = D.Cards.EntityTypes[D.Cards.entityTypeOf(c)] or "개체",
				tags = if found then D.Cards.tagsOf(c) else {},
				aliases = if found and c.meta then c.meta.aliases or {} else {},
				wikidata = if found and c.meta then c.meta.wikidata else nil,
				relations = relatedEntities(c, found),
				worldGroup = D.Cards.WorldGroupById[worldId] and D.Cards.WorldGroupById[worldId].name or "인류·역사·문화",
				subkind = D.Cards.subkindOf(c),
				discipline = disc and disc.name or "학문 외 자료",
				relatedDisciplines = relatedNames(c, kind, disc and disc.id),
				-- 존재 형태·시대·지역·선행 지식은 카드 종류와 독립적으로 도감에 전달한다.
				era = c.meta and c.meta.era or nil,
				region = c.meta and c.meta.region and D.Ports.Ports[c.meta.region] and D.Ports.Ports[c.meta.region].name or (c.visitPort and D.Ports.Ports[c.visitPort] and D.Ports.Ports[c.visitPort].name) or nil,
				-- [백과 분포 지도 · 2026-11-28] 대표 지역·처음 발견한 항구의 위경도(지도 금색 점). 표시용.
				mapPoints = (function()
					local pts = {}
					local function addPort(id, label)
						local port = id and D.Ports.Ports[id]
						if port and port.lat and port.lon then table.insert(pts, { lat = port.lat, lon = port.lon, name = port.name, label = label }) end
					end
					addPort(c.meta and c.meta.region, "대표 지역")
					if c.visitPort ~= (c.meta and c.meta.region) then addPort(c.visitPort, "발견 항구") end
					if origin and origin.portId and origin.portId ~= (c.meta and c.meta.region) then addPort(origin.portId, "내가 발견") end
					return pts
				end)(),
				-- [개인 백과] 자료의 대표 지역과 실제 플레이어 최초 습득 장소를 구별한다.
				nextClue = if found and nextRouteByCard[c.id] then {
					quest = nextRouteByCard[c.id].name,
					port = D.Ports.Ports[nextRouteByCard[c.id].portId] and D.Ports.Ports[nextRouteByCard[c.id].portId].name or nil,
					source = nextRouteByCard[c.id].leadSource,
				} else nil,
				provenance = if origin then {
					port = originPort and originPort.name or "위치 미상",
					day = origin.day,
					method = originNames[origin.method] or "발견",
					reveal = reveal or (profile and profile[1]) or "새 지식 발견",
					style = if origin.method == "research" or origin.method == "learn" then "page" elseif origin.method == "explore" or origin.method == "visit" then (FIELD_STYLES[c.field] or "standard") else "standard",
					reason = reason or (profile and profile[2]) or "최초 획득 기록을 도감에 남겼다.",
					person = origin.scholarId and scholarNames[origin.scholarId] or nil,
					quest = if scholarArc then scholarArc.name else originQuest and originQuest.name or nil,
					storyReveal = if scholarArc or (originQuest and originQuest.exploreSite==origin.siteId) then "knowledge" else nil,
					site = origin.siteId and linkedSites[origin.siteId] or nil,
					event = originEvent and originEvent.title or nil,
				} else nil,
				prerequisites = cardNode and cardNode.needs or {},
				fusionChecklist = if fusion then D.KnowledgeTree.fusionChecklist(fusion) else nil,
				domain = domain and D.KnowledgeTree.DomainById[domain] and D.KnowledgeTree.DomainById[domain].name or "기타",
				rarityGuide = S.Discovery.rarityGuide(c),
				found = found,
				name = if found then c.name else "???",
				description = if found then c.description else "발견 방법: " .. c.source,
				source = c.source,
				path = if personResearch then string.format("%s · %s의 연구 우편이 열리면 「%s」 완료 후 보고", personResearch.port, personResearch.scholar, D.Cards.ById[personResearch.resultId].name) else S.Discovery.pathOf(c),
				fromYear = c.fromYear,
				studyLocked = if not found and (c.research or c.fromYear) then S.Discovery.cardBlockReason(state, c) else nil,
				studyPortId = if not found and c.research and c.research.reported then c.visitPort else nil,
				-- 서버 판정: 선행 보고를 끝낸 카드만 해당 항구에서 문헌 연구 버튼을 연다.
				studyReady = not found and c.visitPort == state.portId and c.research ~= nil and c.research.reported ~= nil
					and S.Discovery.cardBlockReason(state, c) == nil or false,
				fame = c.reward.fame,
				coins = c.reward.coins,
				image = if found and art then art.image else nil,
				credit = if found and art then art.credit else nil,
				level = if found then (state.codexLevel[c.id] or 0) else nil,
				lore = if found then S.Quest.stockholmIronLore(state,c.id,D.Quests.Kit.loreFor(state, D.Quests.Kit.LORE, c.id)) else nil, -- [이야기 카드] 완료한 이야기 단락
				quizDone = found and (state :: any).wikiQuiz ~= nil and (state :: any).wikiQuiz[c.id] == true, -- [백과 읽기 퀴즈] 보상 수령 여부
				upCost = if found and (state.codexLevel[c.id] or 0) < S.Codex.MAX_LEVEL then S.Codex.upgradeCost(c, state.codexLevel[c.id] or 0) else nil,
			})
		end
		do
			local fieldSums, overall = S.Codex.summary(state)
			local byId = {}
			for _, f in fieldSums do
				byId[f.id] = f
			end
			for _, def in D.Fields.Fields do
				local f = byId[def.id]
				table.insert(view.codex.fields, {
					id = def.id, name = def.name, color = def.color, summary = def.summary, detail = def.detail, tip = def.tip,
					total = f.total, found = f.found, tiers = f.tiers,
				})
			end
			view.codex.overall = overall
			view.codex.kindList = D.Cards.Kinds
			view.codex.topicList = D.Cards.Topics
			view.codex.evidenceList = D.Cards.EvidenceNames
			view.codex.worldGroups = D.Cards.WorldGroups
			view.codex.resourceKinds = D.Ports.ResourceKinds
			local resourceKindNames = {}
			for _, group in D.Ports.ResourceKinds do
				resourceKindNames[group.id] = group
			end
			-- [세계 자원 연결] 실제 69개 교역 자원 + 기존 제작법 가공품을 모두 원본 상품 데이터에서 조회한다.
			-- 원산지 색인은 포트별 생산 목록을 한 번만 훑는다 (20명 동접 화면 조회 예산 보존).
			local originIds = {}
			for portId, port in D.Ports.Ports do
				for _, goodId in ipairs(port.produces) do
					if not originIds[goodId] or portId < originIds[goodId] then
						originIds[goodId] = portId
					end
				end
			end
			-- 관련 지식카드는 원본 도감 카드 참조일 뿐 새 아이템/보상을 생성하지 않는다.
			for id, good in D.Ports.Goods do
				local kindId = good.resourceKind or "manufactured"
				local group = resourceKindNames[kindId] or resourceKindNames.manufactured
				local card = D.Cards.ById[good.knowledgeId]
				local subjectId = good.discipline or (group and group.discipline)
				local taxonomy = subjectId and D.KnowledgeTree.TaxonomyById[subjectId]
				while taxonomy and taxonomy.planned do
					taxonomy = taxonomy.parent and D.KnowledgeTree.TaxonomyById[taxonomy.parent]
				end
				local subject = taxonomy and D.KnowledgeTree.DisciplineById[taxonomy.id]
				-- [세계 산업 백과] 기존 상품 ID·지식카드·가공법으로 산업 경로를 조회한다.
				-- 상품·보상은 새로 만들지 않고 지역 원산지와 기존 목표 수출 항구만 안내한다.
				local originPortId = originIds[id]
				local brand = D.ProductionChains.BrandById[id]
				local recipe = if brand then D.ProductionChains.ById[brand.recipe] else D.ProductionChains.ByGood[id]
				local chain = nil
				if brand and recipe then
					local origins = D.Ports.Ports[brand.port]
					local markets = {}
					for _, portId in ipairs(brand.destinations) do
						local port = D.Ports.Ports[portId]
						if port then table.insert(markets, port.name) end
					end
					local raw = D.Ports.Goods[brand.source]
					local intermediate = D.Ports.Goods[D.ProductionChains.goodId(recipe)]
					chain = {
						raw = raw and raw.name or brand.source,
						processed = intermediate and intermediate.name or recipe.output,
						port = origins and origins.name or brand.port, markets = markets,
						research = D.KnowledgeTree.TaxonomyById[recipe.disc] and D.KnowledgeTree.TaxonomyById[recipe.disc].name or recipe.disc,
					}
				elseif recipe then
					local raw = D.Ports.Goods[recipe.inputs[1]]
					chain = {
						raw = raw and raw.name or recipe.inputs[1],
						processed = good.name,
						port = originPortId and D.Ports.Ports[originPortId].name or "지역 공방",
						markets = {}, research = D.KnowledgeTree.TaxonomyById[recipe.disc]
							and D.KnowledgeTree.TaxonomyById[recipe.disc].name or recipe.disc,
					}
				end
				table.insert(view.codex.resources, {
					id = id, name = good.name, category = kindId,
					categoryName = if good.captureOnly then (group and group.name or "해양 자원") .. " · 성체 포획 전용" else (group and group.name or "가공품"),
					captureOnly = if good.captureOnly then true else nil,
					discipline = subject and subject.name or "기타",
					appliedDiscipline = if good.discipline and D.KnowledgeTree.TaxonomyById[good.discipline] then D.KnowledgeTree.TaxonomyById[good.discipline].name else nil,
					cardId = card and card.id or nil,
					cardName = card and card.name or "연관 지식 미등록", chain = chain,
					origin = originPortId and D.Ports.Ports[originPortId].name or nil,
				})
				view.codex.resourceCounts[kindId] = (view.codex.resourceCounts[kindId] or 0) + 1
			end
			table.sort(view.codex.resources, function(a, b) return a.name < b.name end)
			view.codex.rank = S.Codex.rankTitle(state)
		end

		-- 연구
		view.tech = {}
		for _, id in D.Tech.Order do
			local t = D.Tech.Tech[id]
			local requirements = {}
			for _, cardId in t.requiresCards do
				table.insert(requirements, { kind = "card", id = cardId, name = D.Cards.ById[cardId].name, met = state.discovered[cardId] and true or false })
			end
			for _, techId in t.requiresTech do
				table.insert(requirements, { kind = "tech", id = techId, name = D.Tech.Tech[techId].name, met = state.tech[techId] and true or false })
			end
			table.insert(view.tech, {
				requirements = requirements,
				id = t.id,
				name = t.name,
				cost = t.cost,
				summary = t.summary,
				owned = state.tech[id] == true,
				blocked = S.Research.blockReason(state, t),
			})
		end

		-- [해전 준비] 기존 전투 계산의 표시용 결과만 전달한다. 저장/전투 판정 변경 없음.
		do
			local fighter = S.Battle.playerFighter(state)
			view.navalReadiness = {
				hull = fighter.hull, maxHull = fighter.maxHull, cannons = fighter.cannons,
				crew = fighter.crew, maxCrew = fighter.maxCrew, speed = fighter.speed,
				cannonMult = fighter.cannonMult, meleeMult = fighter.meleeMult,
				escortCount = fighter.escortCount,
			}
		end
		-- 자동스킬
		view.loadout = { slots = D.Careers.loadoutSlots(state.careers.battle.level), equipped = table.clone(state.loadout), skills = {} }
		for _, id in D.Skills.Order do
			local s = D.Skills.Skills[id]
			table.insert(view.loadout.skills, {
				id = id,
				name = s.name,
				phase = s.phase,
				cooldown = s.cooldown,
				summary = s.summary,
				steamOnly = s.steamOnly,
				locked = S.Battle.skillBlock(state, s),
			})
		end

		local rec0 = S.Perk.recommendSpec(state, 1, nil)
		view.specialties = {
			current = state.specialty, changeFee = if state.specAuto then 0 else D.Specialties.CHANGE_FEE, list = {},
			auto = state.specAuto == true, sub = state.subSpecialty, recommend = rec0 and rec0.id or nil,
			unlockCards = D.Specialties.UNLOCK_CARDS,
			subOpen = state.specialty ~= nil and S.Perk.specLevel(state, state.specialty) >= D.Specialties.SUB_LEVEL,
		}
		for _, sp in D.Specialties.Specialties do
			local rec = state.specLevels[sp.id]
			local researchNames = {}
			for _, id in sp.disciplines or {} do
				local d = D.KnowledgeTree.DisciplineById[id]
				if d then table.insert(researchNames, d.name) end
			end
			table.insert(view.specialties.list, {
				id = sp.id,
				name = sp.name,
				summary = sp.summary .. " · 관련 학문: " .. table.concat(researchNames, "·"),
				disciplines = table.clone(sp.disciplines or {}),
				level = if rec then rec.level else 1,
				rank = D.Specialties.rankName(if rec then rec.level else 1),
				cards = S.Perk.cardsIn(state, sp),
				unlocked = S.Perk.specUnlocked(state, sp),
				domain = sp.domain and D.KnowledgeTree.DomainById[sp.domain] and D.KnowledgeTree.DomainById[sp.domain].name or nil,
				xp = if rec then rec.xp else 0,
				nextXp = if rec and rec.level >= D.Specialties.MAX_LEVEL then 0 else D.Specialties.xpForNext(if rec then rec.level else 1),
			})
		end
		view.companions = { max = D.Specialties.slotsFor(def.class), list = {}, stations = {} }
		-- 실제 동료 보정과 직책 변경 예상값만 전달한다. 저장 또는 실제 배치는 변경하지 않는다.
		view.companions.fleetPassive = S.Perk.fleetPassive(state)
		view.companions.recommendations = {}
		for _, mode in { "battle", "trade", "explore" } do
			local changes, seats = S.Perk.stationPreview(state, nil, nil, mode)
			if changes then view.companions.recommendations[mode] = { changes = changes, seats = seats } end
		end
		view.companions.recommended = view.companions.recommendations.battle
		view.companions.stationPreviews = {}
		for _, id in state.companions do
			local previews = {}
			for _, st in D.Specialties.Stations do
				previews[st.id] = S.Perk.stationPreview(state, id, st.id)
			end
			view.companions.stationPreviews[id] = previews
		end
		do
			local vs, vc = S.Perk.vacancy(state)
			view.companions.vacancy = { speed = vs, cannon = vc }
		end
		for _, st in D.Specialties.Stations do
			local who = state.stations[st.id]
			local c = who and D.Specialties.CompanionById[who]
			table.insert(view.companions.stations, {
				id = st.id, name = st.name, summary = st.summary, seatId = who, seatName = c and c.name,
				matched = c ~= nil and D.Specialties.CompanionStation[who] == st.id,
			})
		end
		local scholarMeeting = {}
		for _, scholar in D.Scholars.Scholars do scholarMeeting[scholar.id] = scholar.portId end
		for _, c in D.Specialties.Companions do
			-- 영입 완료한 동료는 현재 국적과 무관하게 목록·항구·탐험 소환에 항상 포함한다.
			if not c.nation or c.nation == state.nationId or table.find(state.companions, c.id) ~= nil then
				local perk, fit, affinity = S.Perk.companionPerk(state, c.id)
			local joined = table.find(state.companions, c.id) ~= nil
			local passiveLines = {}
			local function fieldsText(ids)
				local names = {}
				for _, id in ids or {} do
					local field = D.Fields.ById[id]
					table.insert(names, field and field.name or id)
				end
				return table.concat(names, "·")
			end
			for _, spec in {
				{ "discoverBonus", "발견 확률", "discoverFields" },
				{ "coinMult", "카드 등록 보상", "coinFields" },
				{ "speedMult", "항해 속도" },
				{ "sellBonus", "판매 비율" },
				{ "cannonMult", "포격 위력" },
				{ "healMult", "질병·사기 하락 감소" },
			} do
				local value = perk[spec[1]]
				if value and value ~= 0 then
					local prefix = if spec[3] then fieldsText(perk[spec[3]]) .. " " else ""
					table.insert(passiveLines, string.format("%s%s %+.1f%%", prefix, spec[2], value * 100))
				end
			end
			local researchNames = {}
				for _, id in c.disciplines or {} do
					local d = D.KnowledgeTree.DisciplineById[id]
					if d then table.insert(researchNames, d.name) end
				end
			local recruitment = S.Perk.recruitmentInfo(state, c)
			local nation = c.nation and D.Ports.Nations[c.nation]
			local startPort = if nation then D.PortEras.startPortFor(nation, state.startYear) else nil
			local meetingId = c.homePort or startPort or scholarMeeting[c.scholarId]
			local meetingPort = meetingId and D.Ports.Ports[meetingId]
			local meetingRegion = D.Specialties.companionRegion(meetingPort and meetingPort.country)
			local rank = D.Specialties.companionGrade(c)
			table.insert(view.companions.list, {
				id = c.id,
				name = c.name,
				summary = c.summary .. " · 연구 보조: " .. table.concat(researchNames, "·"),
				disciplines = table.clone(c.disciplines or {}),
				role = c.role,
				bestSeat = D.Specialties.StationById[D.Specialties.CompanionStation[c.id] or "boatswain"].name,
				fee = c.fee,
				joined = table.find(state.companions, c.id) ~= nil,
				affinity = state.affinity[c.id] or 0,
				tier = D.Specialties.affinityTier(state.affinity[c.id] or 0),
				standingPassive = { active = joined, fit = fit, affinity = affinity, lines = passiveLines },
				navalDuty = S.Perk.dutyInfo(state, c.id),
				rank = rank,
				rankName = D.Specialties.CompanionRankName[rank],
				meetingRegion = meetingRegion,
				meetingRegionName = if meetingRegion ~= "unassigned" then D.Specialties.CompanionRegionName[meetingRegion] else nil,
				meetingPort = meetingPort and meetingPort.name,
				recruitment = recruitment,
				blocked = S.Perk.recruitBlock(state, c),
			})
			end
		end

		view.wars, view.war = S.Battle.warView(state)
		view.tavern = S.Tavern.view(state)
		view.tavernKitchen = if S.TavernKitchen and (port.id=="amsterdam" or D.Facilities.has("tavern",port.id,S.Harbor.level(state)))
			then S.TavernKitchen.view(state, D.Quests.ById, D.Ports.Goods) else nil
		view.tavernQ = S.Tavern.questView(state)
		view.chron = S.Chronicle.view(state)
		if D.FirstTechnologyResearch then
			view.myFirstResearch = D.FirstTechnologyResearch.journal(state, D.Ports.Ports, D.Economy and D.Economy.CIVIL_TECH_BY_ID)
		end
		view.village = S.Village.view(state)
		view.scenes = state._scenes -- 이번에 새로 생긴 퀘스트 이야기 장면 (한 번만 보낸다)
		state._scenes = nil
		state._questRewards = nil -- 일회성 보상 표시, 저장하지 않는다
		view.bossReward = state._bossReward
		state._bossReward = nil
		view.fieldReward = state._fieldReward
		state._fieldReward = nil
		view.bosses = {}
		for _, b in D.Bosses.Bosses do
			local rec = state.bosses[b.id]
			table.insert(view.bosses, {
				id = b.id,
				name = b.name,
				summary = b.summary,
				defeated = if rec then rec.defeated else 0,
				blocked = S.Boss.blockReason(state, b),
				ports = b.portIds,
			})
		end

		do
			local inv = S.Harbor.invested(state)
			local lv = S.Harbor.level(state)
			local rg = D.Harbor.regime(state.startYear + math.floor(state.day / 365))
			view.harbor = {
				regime = { id = rg.id, name = rg.name, kind = rg.kind, note = rg.note, price = rg.price },
				portType = D.Harbor.portType(port.produces),
				economy = S.Harbor.economyOf(state, port.id),
				sim = S.Econ.town(state, port.id),
				builtLandmarks = ((state.landmarks or {})[port.id] or {}),
				level = lv,
				name = D.Harbor.NAMES[lv],
				invested = inv,
				nextAt = D.Harbor.THRESHOLDS[lv + 1],
				sellBonus = D.Harbor.SELL_BONUS[lv],
				discount = D.Harbor.COST_DISCOUNT[lv],
				options = D.Harbor.OPTIONS,
				investmentSectors = if S.CityInvestment then S.CityInvestment.view(state) else {},
				rumorCost = D.Harbor.RUMOR_COST,
				fishery = if S.FisheryTracks then S.FisheryTracks.guide(state, ctx, port.id) else S.Harbor.fishery(state, port.id),
				produces = {},
				demands = {},
			}
			local full = D.Harbor.producesOf(port.produces, rid0, yr0)
			local lvE = lv0
			for i, id in full do
				if lvE >= D.Harbor.unlockLevel(i) or S.Knowledge.disciplineOpens(state, port.id, id) then
					table.insert(view.harbor.produces, D.Ports.Goods[id].name)
				else
					view.harbor.nextProduce = view.harbor.nextProduce or { name = D.Ports.Goods[id].name, level = D.Harbor.unlockLevel(i) }
				end
			end
			local dem = D.Harbor.demandsOf(port.demands, rid0, yr0, port.produces)
			for i, id in dem do
				if lvE >= D.Harbor.unlockLevel(i) then
					table.insert(view.harbor.demands, D.Ports.Goods[id].name)
				else
					view.harbor.nextDemand = view.harbor.nextDemand or { name = D.Ports.Goods[id].name, level = D.Harbor.unlockLevel(i) }
				end
			end
		end

		view.busanFarmStudy = D.Sites.BusanFarmStudy.view(D, S, state)
		view.farmOperator = S.FarmOperations and S.FarmOperations.view(state) or nil
		view.potatoStudy = D.PotatoCultivation and D.PotatoCultivation.view(D, S, state) or nil
		view.farmPotatoOperator = if view.potatoStudy and view.potatoStudy.phase == "ready" and S.FarmOperations
			then S.FarmOperations.view(state, true) else nil
		view.maizeStudy = D.MaizeCultivation and D.MaizeCultivation.view(D, S, state) or nil
		view.farmMaizeOperator = if view.maizeStudy and view.maizeStudy.phase == "ready" and S.FarmOperations
			then S.FarmOperations.view(state, "maize") else nil
		view.appleOrchardStudy = D.AppleOrchardStudy and D.AppleOrchardStudy.view(D, S, state) or nil
		view.farmAppleOrchard = if view.appleOrchardStudy and view.appleOrchardStudy.phase == "ready" and S.FarmOperations
			then S.FarmOperations.view(state, "apple") else nil
		view.rouenOrchardJournal = if S.FarmOperations then S.FarmOperations.rouenStory(state) else nil
		view.inductionWorkshop = S.InductionWorkshop and S.InductionWorkshop.viewOf(state, view.harbor.sim) or nil

		do
			S.Facility.accrue(state)
			S.Facility.contractExpired(state)
			view.facilities = {}
			local development = view.village and view.village.here and view.village.here.level
			for _, kind in { "bank", "guild", "palace", "harbormaster", "scholar", "battle", "diplomacy" } do
				if D.Facilities.has(kind, port.id, S.Harbor.level(state), development) then
					table.insert(view.facilities, kind)
				end
			end
			view.bank = {
				deposit = state.bank.deposit,
				loan = state.bank.loan,
				limit = S.Facility.loanLimit(state),
				depositRate = D.Facilities.bankAt(S.Harbor.level(state)).depositRate,
				loanRate = D.Facilities.bankAt(S.Harbor.level(state)).loanRate,
				name = D.Facilities.bankAt(S.Harbor.level(state)).name,
				level = S.Harbor.level(state),
			}
			view.guild = { offers = S.Facility.offers(state), contract = nil }
			local workshop, publicOffer = S.Facility.farmWorkshopView(state), S.Facility.farmDeliveryOffer(state)
			local c = state.contract
			if workshop or publicOffer or (c and c.workOrder) then
				view.farmWorkshop = { work = workshop, offer = publicOffer }
			end
			if c then
				local delivery = {
					goodName = D.Ports.Goods[c.goodId].name,
					amount = c.amount,
					toPortName = D.Ports.Ports[c.toPortId].name,
					toPortId = c.toPortId,
					reward = c.reward,
					daysLeft = c.deadline - state.day,
					have = state.cargo[c.goodId] or 0,
				}
				if c.workOrder then view.farmWorkshop.contract = delivery else view.guild.contract = delivery end
			end
			local nextTitle = D.Facilities.TITLES[state.title + 1]
			local grant = if table.find(view.facilities, "palace") then S.Facility.royalGrantOffer(state) else nil
			if grant then grant.investedThrough = nil end -- 장부 잠금 기준점은 서버에만 남긴다
			-- 왕궁 화면의 단계·인구 지표는 세계경제와 동일한 시뮬 스냅샷에서 가져온다.
			local royalSim = view.harbor and view.harbor.sim
			local cityTier = math.clamp(math.floor((S.Harbor.level(state) + (royalSim and royalSim.stage or S.Harbor.level(state))) / 2 + 0.5), 1, 5)
			local prosperity = if royalSim then math.clamp((royalSim.prosperity or 100) / 100, 0.25, 1.4) else 1
			local royalTier = math.max(1, math.min(cityTier, math.floor(cityTier * (0.72 + prosperity * 0.28) + 0.5)))
			view.palace = {
				name = D.Facilities.palaceName(port.id),
				courtTitle = if table.find(view.facilities, "palace") then S.Facility.courtTitle(state) else nil,
				courtLetter = if table.find(view.facilities, "palace") then S.Facility.courtCurrent(state, true) else nil,
				grant = grant,
				royalTier = royalTier,
				cityTier = cityTier,
				royalPlotScale = D.PortBuildings.RoyalCityPlots.plotScale[cityTier],
				worldPopulation = royalSim and royalSim.pop or nil,
				-- 장면과 동일한 기준으로 기존 거주자 중 왕궁 종사자 표본을 표시한다. 신규 경제 인구는 아니다.
				royalWorkers = D.PortBuildings.royalPopulation(royalSim and royalSim.residents, royalSim and royalSim.prosperity, royalTier),
				royalWorkersTarget = D.PortBuildings.RoyalCourtTargets[royalTier],
				title = if state.title > 0 then D.Facilities.TITLES[state.title].name else nil,
				nextTitle = if nextTitle then nextTitle.name else nil,
				nextFame = if nextTitle then nextTitle.fame else nil,
				nextCoins = if nextTitle then nextTitle.coins else nil,
			}
			view.story = {}
			for _, e in D.Story.Events do
				if e.portId == port.id and not e.journalOnly then
					local reason = S.Story.blockReason(state, e)
					if not reason then
						table.insert(view.story, {
							id = e.id, title = e.title, chapter = e.chapter, art = e.art, npc = e.npc, lines = e.lines,
							choices = (function()
								local out = {}
								for i, c in e.choices do
									table.insert(out, { index = i, text = c.text, minFame = c.minFame, cost = c.cost })
								end
								return out
							end)(),
						})
					end
				end
			end
			if S.Story.courtroomBooksView then view.courtroomBooks = S.Story.courtroomBooksView(state) end
		end

		do
			local base = D.Ships.Ships[state.ship.id]
			local currentCannon = D.Ships.CannonById[state.ship.cannon or "basic"] or D.Ships.CannonById.basic
			view.refit = {
				class = base.class, className = D.Ships.ClassNames[base.class], cannons = {},
				cannonId = state.ship.cannon, cannonName = currentCannon.name, cannonMult = currentCannon.mult, plating = state.ship.plating,
			}
			for _, c in D.Ships.Cannons do
				local after = D.Ships.refit(base, c.id, state.ship.plating)
				table.insert(view.refit.cannons, {
					id = c.id, name = c.name, price = c.price, mult = c.mult, weight = c.weight, summary = c.summary,
					netCost = math.max(0, c.price - math.floor(currentCannon.price * 0.5)),
					capacityAfter = S.State.cargoCapacityFor(state, after),
					canCarry = S.State.cargoUsed(state) <= S.State.cargoCapacityFor(state, after),
					owned = c.id == state.ship.cannon, locked = S.Shipyard.cannonBlock(state, c),
				})
			end
			local nextPl = D.Ships.Plating[state.ship.plating + 1]
			if nextPl then
				local after = D.Ships.refit(base, state.ship.cannon, state.ship.plating + 1)
				view.refit.nextPlating = {
					name = nextPl.name, price = nextPl.price, hull = nextPl.hull, weight = nextPl.weight, speed = nextPl.speed,
					hullAfter = after.hull, speedAfter = after.speed,
					-- BuyPlating의 기존 내구도 증가량만 표시한다. 수리로 오인하지 않는다.
					currentHullAfter = state.ship.hull + after.hull - def.hull,
					capacityAfter = S.State.cargoCapacityFor(state, after),
					canCarry = S.State.cargoUsed(state) <= S.State.cargoCapacityFor(state, after),
					locked = S.Shipyard.plateBlock(state, state.ship.plating + 1),
				}
			end
			local lic = D.Ships.Licenses[state.license + 1]
			view.harbormaster = {
				license = if state.license > 0 then D.Ships.Licenses[state.license].name else nil,
				nextLicense = if lic then { name = lic.name, fame = lic.fame, fee = lic.fee } else nil,
				insured = state.insured,
				insurancePrice = S.Facility.insurancePrice(state),
			}
		end

		-- 백병전 카드 패: 게임 곳곳의 성과가 카드가 된다. 효과는 해전 장면의 기동 점수에만 쓰인다 (전투 결과는 서버 판정).
		--  주인공·동료(스킬 카드) / 발견한 지식·유물·동물(분야별 카드) / 만난 항해자(우군 카드) / 지금 타는 배(선박 카드) / 라이벌의 인정
		do
			local STATION_SKILL = { gunner = "volley", surgeon = "heal", helm = "wind", boatswain = "banner", mate = "retreat", scholar = "analyze" }
			local FIELD_SKILL = {
				Zoology = "beast", Botany = "heal", Medicine = "heal", Astronomy = "snipe", Navigation = "focus", Geography = "scout",
				Weather = "ward", Physics = "armor", Chemistry = "volley", Mineral = "rally", Relic = "luck", Site = "luck", Art = "rally",
				Architecture = "ward", Language = "analyze", Philosophy = "analyze", Myth = "luck", Mystery = "luck", Lost = "scout", Shipbuilding = "ward", Goods = "rally",
			}
			local FIELD_KIND = { Zoology = "animal", Relic = "relic", Site = "relic", Art = "relic", Architecture = "relic", Mineral = "relic", Myth = "relic", Mystery = "relic", Lost = "relic" }
			local ROLE_SKILL = { soldier = "volley", privateer = "rally", merchant = "ward", explorer = "scout", pirate = "luck", pilgrim = "heal" }
			local SHIP_SKILL = { caravel = "focus", fluyt = "ward", frigate = "volley", galleon = "ward", paddle_steamer = "insight", ironclad_frigate = "ward" }
			local cards = {}
			local cap = view.captain
			table.insert(cards, { kind = "crew", name = (cap and cap.name) or "선장", skill = "command" })
			for _, cid in state.companions do
				local c = D.Specialties.CompanionById[cid]
				if c and #cards < 4 then
					local aff = (state.affinity and state.affinity[cid]) or 0
					table.insert(cards, { kind = "crew", name = c.name, skill = STATION_SKILL[D.Specialties.CompanionStation[cid] or ""] or "analyze", tier = math.clamp(1 + math.floor(aff / 40), 1, 3) })
				end
			end
			-- 분야마다 가장 귀한 발견 하나씩, 귀한 순서로 5장
			local rank = { Legendary = 5, Epic = 4, Rare = 3, Uncommon = 2, Common = 1 }
			local bestOf = {}
			for _, c in D.Cards.Cards do
				if state.discovered[c.id] and FIELD_SKILL[c.field] then
					local cur = bestOf[c.field]
					if not cur or rank[c.rarity] > rank[cur.rarity] or (rank[c.rarity] == rank[cur.rarity] and c.id < cur.id) then
						bestOf[c.field] = c
					end
				end
			end
			local picks = {}
			for _, c in bestOf do
				table.insert(picks, c)
			end
			table.sort(picks, function(a, b)
				if rank[a.rarity] ~= rank[b.rarity] then
					return rank[a.rarity] > rank[b.rarity]
				end
				return a.id < b.id
			end)
			for i = 1, math.min(5, #picks) do
				local c = picks[i]
				table.insert(cards, { kind = FIELD_KIND[c.field] or "book", name = c.name, skill = FIELD_SKILL[c.field] })
			end
			-- 만난 항해자는 우군이 된다
			local metIds = {}
			for id in (state.diplo and state.diplo.met) or {} do
				table.insert(metIds, id)
			end
			table.sort(metIds)
			local friends = 0
			for _, id in metIds do
				local v = D.Specialties.VoyagerById[id]
				if v and friends < 2 and not v.rival then
					friends += 1
					table.insert(cards, { kind = "friend", name = v.name, skill = ROLE_SKILL[v.role] or "scout" })
				end
			end
			if state.diplo and (state.diplo.rivalN or 0) >= 5 then
				table.insert(cards, { kind = "friend", name = "칼레브", skill = "luck" })
			end
			table.insert(cards, { kind = "ship", name = D.Ships.Ships[state.ship.id] and D.Ships.Ships[state.ship.id].name or "배", skill = SHIP_SKILL[state.ship.id] or "focus" })
			local faction = D.BoardingCards.factionOf(state.nationId)
			local spec = S.Cardbook.deckSpec(state)
			view.deck = { cards = cards, faction = faction, book = { ids = spec.ids, tier = spec.tier, bonus = spec.bonus, leader = spec.leader } }
			do
				local ns = S.Cardbook.navalSupport(state)
				view.navalSupport, view.navalEffects = ns.lines, ns.entries
			end
			-- [건축 시뮬] 이 항구 공사 진행. 곡물 품귀(흉년)면 공사가 멈춘다.
			local crisis = if S.Econ and S.Econ.crisis then S.Econ.crisis(state, state.portId) else nil
			D.PortBuildings.Projects.update(state, state.portId, crisis)
			view.buildProjects = D.PortBuildings.Projects.active(state, state.portId)
			-- [교역 재미] 상회 등급·축제 예고·라이벌 상단·희귀 화물
			view.tradeFun = if D.TradeFun then D.TradeFun.view(state, D.Ports, D.Regions) else nil
			view.buildCelebrate = D.PortBuildings.Projects.recentDone(state, state.portId)
			local cardbook = S.Cardbook.get(state)
			local routine, duel, duelResult = S.Cardbook.routineView(state, cardbook)
			local practiceMatch, practiceResult = S.Cardbook.practiceView(state, ctx)
			view.cardbook = {
				faction = faction, leader = spec.leader, bonus = spec.bonus,
				knowledgeCount = select(2, D.CardBook.knowledgeBonus(state.discovered, D.Cards.ById)),
				owned = cardbook.owned, tier = spec.tier, deck = cardbook.deck, ids = spec.ids, slots = cardbook.slots,
				pick = cardbook.pick and cardbook.pick.ids, practiceIds = S.Cardbook.practiceBook(state).ids,
				practiceMatch = practiceMatch, practiceResult = practiceResult,
				starterLoanReview = S.Quest.readyForAction(state,D.Quests.ById.intro_card_1,"starter"),
				introLoanDuel = S.Quest.readyForAction(state,D.Quests.ById.intro_card_3,"starter"),
				practiceDone = cardbook.practiceDone == true, day = math.floor(os.time() / 86400),
				duelId = duel and duel.id, duelSeed = duel and duel.seed, duelFoe = duel and duel.foe,
				duelBook = duel and duel.book, duelExtra = duel and duel.extra, duelResult = duelResult,
				duelLeft = routine.duelLeft, routine = routine,
			}
			if S.Battle and S.Battle.deckCache then
				S.Battle.deckCache[state] = cards
				S.Battle.deckFaction[state] = faction
			end
		end

		local openingLeads = {}
		for _, lead in harborLeads do
			local q=D.Quests.ById[lead.quest]
			if not q or lead.port~=state.portId or q.portId~=state.portId or q.cardAcquisitionPaused
				or (q.nation and q.nation~=state.nationId) or (q.after and not state.quests.done[q.after])
				or state.quests.done[q.id] or state.quests.active[q.id] then continue end
			local minimum=D.Facilities.visitMinimum(lead.facility,state.portId)
			local developed=minimum and minimum>1 and S.Village.portDev(state,state.portId)
			if not D.Facilities.has(lead.facility,state.portId,S.Harbor.level(state),developed and developed.level) then continue end
			for _, site in view.sites or {} do
				if site.id==lead.site and site.portId==lead.port and (not site.fromYear or year>=site.fromYear) then
					local ready=S.Quest.visible(state,q)
					local stillClue=q.discoveryClue and not S.Quest.discoveryClueMet(state,q)
					table.insert(openingLeads,{id=q.id,facility=lead.facility,title=lead.title,line=lead.line,key=lead.journal,
						node=if stillClue then q.id..":clue" else q.id,status=if ready then "available" else "clue"})
					break
				end
			end
		end
		view.cardAcquisition.openingLeads=openingLeads
		view.portStoryActions = localStoryActions(state,view)
		view.lastBattle = state.lastBattle
		local elmina = D.Quests.ElminaGoldEpisode
		view.elminaGoldEpisode = elmina and elmina.project(D,S,state,view)
		view.voyageEvent = state.voyageEvent
		view.visitedPorts = state.stats.visited
		view.companionStories={}
		for _, arc in D.Quests.CardAcquisition.CompanionStories do
			local companion=D.Specialties.CompanionById[arc.id]
			local scene=D.Story.ById[arc.scene]
			local q=D.Quests.ById[arc.quest]
			local admission=D.Quests.ById[arc.joinQuest]
			if not (companion and scene and q and admission and companion.requiresStory==scene.id and q.companionId==companion.id) then continue end
			local joined=table.find(state.companions,arc.id)~=nil
			local active,done=state.quests.active[q.id],state.quests.done[q.id]==true
			if companion.nation and companion.nation~=state.nationId and not joined and not active and not done then continue end
			local allowed=S.Quest.visible(state,q)
			local progress=if done then q.amount elseif active then S.Quest.progress(state,q) else 0
			local recruit=S.Perk.recruitBlock(state,companion)
			local home=D.PortEras.homeOf(scene.portId,S.State.year(state))
			local prior=state.quests.active[admission.id]
			local admissionDone=state.quests.done[admission.id]==true
			local legacy=not admissionDone and (state.affinity[companion.id] or 0)>0
			local admissionCan=S.Quest.visible(state,admission)
			local admissionCount=if admissionDone then admission.amount elseif prior then S.Quest.progress(state,admission) else 0
			local joinSite
			if (prior or admissionCan) and admission.exploreSite and state.portId==admission.portId and admissionCount<admission.amount then
				for _, site in D.Sites.Sites do if site.id==admission.exploreSite and site.portId==state.portId then
					local denied=S.Discovery.siteBaseBlockReason(state,site)
					joinSite={id=site.id,ready=denied==nil,blocked=denied,archive=state.discovered[admission.cardId]==true}
					break
				end end
			end
			local blocked=S.Story.blockReason(state,scene)
			local sceneReady=false
			for _, e in view.story or {} do if e.id==arc.scene then sceneReady=true; break end end
			view.companionStories[arc.id]={name=companion.name,played=state.story[scene.id]~=nil,joined=joined,active=active~=nil,done=done,
				atHome=state.portId==home,home=home,sceneReady=sceneReady and blocked==nil,sceneBlocked=blocked,
				canRecruit=not joined and (admissionDone or legacy) and state.portId==arc.home and recruit==nil,recruitBlock=recruit,
				pre={id=admission.id,done=admissionDone,legacy=legacy,active=prior~=nil,available=admissionCan,progress=admissionCount,amount=admission.amount,
					canDeliver=(prior~=nil or admissionCan) and admission.kind=="deliver" and state.portId==admission.portId and admissionCount<admission.amount
						and (state.cargo[admission.goodId] or 0)>0,site=joinSite},
				affinity=state.affinity[arc.id] or 0,needAffinity=q.minAffinity or 0,available=joined and allowed and not done,
				progress=progress,amount=q.amount,goal=q.summary,goalPort=q.portId,kind=q.kind,
				canDeliver=(active~=nil or joined and allowed) and q.kind=="deliver" and state.portId==q.portId and (state.cargo[q.goodId] or 0)>0 and progress<q.amount,
				ending=q.loreText or q.result or q.summary,fee=companion.fee}
		end
		view.scholarStories={}
		for _, arc in D.Quests.CardAcquisition.ScholarStories do
			local started=state.stats.scholarStories and state.stats.scholarStories[arc.id]
			local home=state.portId==arc.port and D.Facilities.has("scholar",state.portId,S.Harbor.level(state))
			local function status(cardId)
				local node=D.KnowledgeTree.ById[cardId]
				local value,needs
				if node then value,needs=D.KnowledgeTree.status(state,node) end
				local names={}
				for _, id in needs or {} do if D.Cards.ById[id] then table.insert(names,D.Cards.ById[id].name) end end
				return {id=cardId,found=state.discovered[cardId]==true,reported=state.reported[cardId]==true,
					canReport=home and value=="ready",needs=table.concat(names," · ")}
			end
			view.scholarStories[arc.id]={atScholar=home==true,started=started and started.proof==arc.entry or false,
				eligible=state.discovered[arc.entry]==true and state.reported[arc.entry]==true,
				entry=status(arc.entry),middle=status(arc.middle),final=status(arc.final),
				result=S.ScholarResearch and S.ScholarResearch.view(state,arc.id)}
		end
		-- Five real city scenes + two real Naples field chapters. No new grant here.
		do
			local arc={events={},edition=state.stats.lostChartVersion,declined=state.story.lc_1==2}
			local q=D.Quests.ById.q_lost_chart_house
			arc.clue=q and state.discovered.min_vesuvius and S.Quest.discoveryClueMet(state,q) or false
			arc.houseDone=state.quests.done.q_lost_chart_house==true
			for _, id in {"lc_1","lc_2","lc_3","lc_4","lc_5"} do
				local e=D.Story.ById[id]
				if not e then continue end
				local idx=state.story[id]
				local choice=idx and e.choices[idx]
				local card=choice and choice.effect and D.Cards.ById[choice.effect.cardId or ""]
				arc.events[id]={id=id,title=e.title,npc=e.npc,portId=D.PortEras.homeOf(e.portId,year),
					opening=e.lines[1],ending=choice and choice.result,done=choice~=nil,
					blocked=S.Story.blockReason(state,e),
					reward=if card and state.discovered[card.id] then {id=card.id,name=card.name,rarity=card.rarity} else nil}
			end
			view.lostChartArc=arc
		end
		view.seaBoss=state.seaBoss
		if S.Boss and S.Boss.storyView then view.seaLegends=S.Boss.storyView(state) end
		view.explorationEcosystem = ExplorationEcosystem.build(D, S, state, ctx, view)
		view.stockholmIronEpisode = S.Quest.stockholmIronView(state,ctx,view.sites)
		-- 수동 항해에 반영되는 동료 효과: 항해 속도 보너스→고리 판정 확대, 의사 효과→충돌 후 멈춤 단축
		local extra: any = {
			crew = { speed = S.Perk.speedMult(state) - 1, heal = S.Perk.healReduction(state), rookie = D.Voyage.rookie(state.careers.adventure.level) },
			sailTutorial = not (state.stats :: any).sailTutorialDone,
		}
		for k, v in extra do
			(view :: any)[k] = v
		end
		return view
	end

	return View
end

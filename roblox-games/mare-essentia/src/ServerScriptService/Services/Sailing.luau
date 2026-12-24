--!nonstrict
-- 항해: 목적지까지의 거리·소요일·보급품·석탄을 계산하고 항해 사건을 처리한다.

local CaptureEncounter = require(script.Parent.SeaLifeCaptureEncounter)

return function(D, S)
	local handlers = {}

	-- 출항 전 미리보기와 실제 항해에서 동일한 예보·선단·보급 계산을 사용한다.
	local function preview(state, toPortId)
		local from = D.Ports.Ports[state.portId]
		local to = D.Ports.Ports[toPortId]
		local def = S.State.shipDef(state)
		local nation = D.Ports.Nations[state.nationId]
		local dist = D.SeaRoutes.lengthKm(from.id, to.id, D.Ports.Ports)
		local coal = if def.steam then (state.cargo.coal or 0) else 0
		local trait = def.trait or {}
		local wind = D.Voyage.weather(state.day, state.portId).wind
		if def.rowed then wind = math.max(1, wind) end
		wind += (if wind < 1 then 1 - wind else wind - 1) * (trait.wind or 0)
		local speedBonus = (trait.sail or 0) + (if dist >= 2000 then trait.long or 0 else 0)
		local speed = S.State.fleetSpeed(state, def.speed) * nation.speedMult * S.Perk.speedMult(state) * (1 + speedBonus)
		return D.Voyage.plan(speed, def.steam, def.fuelPerDay, coal, S.State.totalCrew(state), dist, wind, 1 + (trait.supplies or 0))
	end

	-- 보물지도: 목적지 항구 근처 해역에 묻힌 보물. 도착하면 찾는다.
	local function giveMap(state, ctx, msgs)
		if #state.maps >= 3 then
			return
		end
		local ids = {}
		for id, port in D.Ports.Ports do
			if id ~= state.portId and D.PortEras.isOpen(id, S.State.year(state)) and D.Regions.isOpen(state.careers.adventure.level, D.Regions.homeTier(D.Ports.Ports, D.Ports.Nations[state.nationId]), D.Regions.tierOf(id, port.lat, port.lon)) then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		local to = ids[math.min(#ids, math.floor(ctx.rng() * #ids) + 1)]
		local reward = math.floor(250 + ctx.rng() * 650)
		table.insert(state.maps, { to = to, reward = reward })
		table.insert(msgs, string.format("낡은 보물지도를 손에 넣었다! 표시된 곳: %s 근처", D.Ports.Ports[to].name))
	end

	function handlers.BuyMap(state, _p, ctx)
		local price = 200
		if #state.maps >= 3 then
			return false, "보물지도는 3장까지 가질 수 있어요"
		end
		if state.coins < price then
			return false, string.format("%d코인이 필요해요", price)
		end
		state.coins -= price
		local msgs = {}
		giveMap(state, ctx, msgs)
		return true, table.concat(msgs, "\n") .. string.format(" (-%d코인)", price)
	end

	-- 기존 출항 해역 판정을 화면 미리보기와 공유한다. 게임 규칙은 동일하다.
	local function regionBlock(state, to)
		local region = D.Regions.of(to)
		local lvAdv = state.careers.adventure.level
		local homeTier = D.Regions.homeTier(D.Ports.Ports, D.Ports.Nations[state.nationId])
		if not D.Regions.isOpen(lvAdv, homeTier, D.Regions.tierOf(to.id, to.lat, to.lon)) then
			return string.format("%s 해역은 모험 Lv.%d부터 갈 수 있어요 (지금 Lv.%d)", region.name, region.minLevel, lvAdv), "explore"
		end
		do
			local gate = D.KnowledgeTree.RegionGates[region.id]
			local here = D.Regions.of(D.Ports.Ports[state.portId])
			if gate and here.minLevel < region.minLevel then
				local lacking, missingIds = {}, {}
				for _, id in gate do
					if not D.KnowledgeTree.understood(state, id) then
						local c = D.Cards.ById[id]
						table.insert(lacking, c and c.name or id)
						table.insert(missingIds, id)
					end
				end
				if #lacking > 0 then
					return string.format("%s 해역으로 가려면 항해 지식이 필요해요: %s (학자에게 보고해 이해하세요)", region.name, table.concat(lacking, ", ")), "scholar", missingIds
				end
			end
		end
		return nil
	end

	-- One server-issued opportunity replaces only the primary, manually played
	-- school. The other voyage events and the original maximum stay unchanged.
	local MAX_SCHOOL_CARGO = 4
	local function schoolCargoRoom(state)
		if not D.Ports.Goods.fish then return 0 end
		return math.max(0, math.min(MAX_SCHOOL_CARGO, S.State.cargoCapacity(state) - S.State.cargoUsed(state)))
	end

	local function schoolSummary(run)
		return if run.use == "cargo" then string.format("적재 생선 %d", run.saved) else string.format("확보 보급품 %d", run.saved)
	end

	local function schoolSupplies(state, amount)
		local n = math.max(0, math.min(amount, S.State.maxSupplies() - state.ship.supplies))
		state.ship.supplies += n
		return n
	end

	local function schoolClock(ctx)
		if not ctx or type(ctx.now) ~= "function" then return nil end
		local now = ctx.now()
		return if type(now) == "number" and now >= 0 and now < math.huge then now else nil
	end

	local function schoolView(state, run)
		if run.hidden or not state.voyageEvent
			or (state.voyageEvent.kind ~= "school" and state.voyageEvent.fisherySchool ~= true) then return end
		state.voyageEvent.school = {
			id = run.id, stage = run.stage, largeSide = run.largeSide, saved = run.saved,
			spout = run.spout, dive = run.dive, recover = run.recover, untilTime = run.untilTime,
			target = run.target, readyAt = run.readyAt, primaryUsed = run.primaryUsed, net = run.net and run.net.kind,
			netReady = run.net and run.net.ready, tookLarge = run.tookLarge, survivorUsed = run.survivorUsed,
			cargoChoice = run.cargoChoice, use = run.use, manualOnly = run.manualOnly == true,
			netId = run.net and run.net.ordinal,
			cargoRemaining = if run.use == "cargo" then math.min(MAX_SCHOOL_CARGO - run.saved, schoolCargoRoom(state)) else nil,
		}
	end

	local function closeSchool(state, run)
		-- The new voluntary livelihood track earns supplies only through actual net retrieval.
		-- The old spontaneous voyage event still supports delegating to the crew.
		if run.stage == "offer" and not run.manualOnly then
			run.saved = schoolSupplies(state, run.amount)
		end
		run.stage, run.net = "done", nil
		state._voyageSchool = nil
		schoolView(state, run)
		return run.saved
	end

	function handlers.VoyageFishSchool(state, p, ctx)
		local run, now = state._voyageSchool, schoolClock(ctx)
		local last = state.voyageEvent and state.voyageEvent.school
		if type(p) == "table" and p.action == "leave" and last and last.id == p.id and last.stage == "done" then
			return true, "" -- scene teardown may acknowledge the already settled catch
		end
		if type(p) ~= "table" or not run or run.hidden or not now or p.id ~= run.id or state.portId ~= run.destination then
			return false, "진행 중인 어군이 없어요"
		end
		if p.action == "leave" or now > run.expiry then
			closeSchool(state, run)
			return true, "어군 조업 종료 · " .. schoolSummary(run)
		end
		if state.pendingBattle or state.seaBoss then
			closeSchool(state, run)
			return false, "다른 해상 사건을 먼저 마쳐야 해요"
		end
		if p.use == "cargo" or run.use == "cargo" then
			for key in p do
				if key ~= "id" and key ~= "action" and key ~= "side" and key ~= "pace" and key ~= "use" and key ~= "netId" then
					return false, "조업 입력을 확인해 주세요"
				end
			end
		end
		if p.use ~= nil and (p.action ~= "begin" or (p.use ~= "supply" and p.use ~= "cargo")) then
			return false, "조업 방식을 확인해 주세요"
		end
		if run.stage == "offer" then
			if p.action ~= "begin" then return false, "먼저 직접 조업을 시작해 주세요" end
			if p.use == "cargo" then
				if not run.cargoChoice then return false, "이 어군은 화물칸에 담을 수 없어요" end
				if schoolCargoRoom(state) <= 0 then return false, "화물칸이 가득 찼어요" end
			end
			run.use, run.stage = p.use or "supply", "active"
			-- The explicitly requested livelihood tutorial leaves time for touch controls
			-- and several server acknowledgements. Spontaneous/advanced encounters remain unchanged.
			if run.manualOnly then
				run.spout, run.dive, run.recover, run.untilTime = now + 12, now + 24, now + 26, now + 45
			else
				run.spout, run.dive, run.recover, run.untilTime = now + 4.5, now + 9, now + 10.2, now + 17
			end
			schoolView(state, run)
			return true, "어군이 갈라집니다. 지나갈 길목을 먼저 잡으세요"
		end
		if now >= run.untilTime then
			closeSchool(state, run)
			return true, "어군이 흩어졌어요 · " .. schoolSummary(run)
		end
		if p.action == "begin" then
			if (p.use or "supply") == run.use then return true, "같은 조업을 이어가요" end
			return false, "시작한 조업의 보관 방식은 바꿀 수 없어요"
		end
		local afterWhale = now >= run.recover
		if now >= run.dive and run.net and run.net.kind == "large" then run.net = nil end
		local msg
		if p.action == "lead" then
			if afterWhale or now >= run.dive or run.target or (p.side ~= -1 and p.side ~= 1) then
				return false, "이미 몰이 중이거나 물고기떼가 지나갔어요"
			end
			local large = p.side == run.largeSide
			if (large and p.pace ~= "fast") or (not large and p.pace ~= "steady") then
				return false, "큰 떼는 가속, 작은 떼는 서행으로 접근하세요"
			end
			run.target, run.readyAt = p.side, now + (if large then 0.75 else 1.35)
			msg = if large then "가속 중 · 큰 떼의 앞을 막아요" else "서행 중 · 작은 떼가 달아나지 않게 앞을 막아요"
		elseif p.action == "cast" then
			if run.net or (p.side ~= -1 and p.side ~= 1) then return false, "먼저 그물을 회수하세요" end
			if afterWhale then
				if run.survivorUsed or p.side ~= -run.largeSide then return false, "살아남은 작은 떼가 있는 쪽으로 조타하세요" end
				if run.saved >= (if run.use == "cargo" then MAX_SCHOOL_CARGO else run.amount) then
					return false, "이번 어군을 이미 모두 확보했어요"
				end
				run.survivorUsed = true
				run.net = { kind = "survivor", ready = now + 0.55, amount = run.small, ordinal = 2 }
				msg = "살아남은 떼에 그물을 던졌어요. 회수하면 확보돼요"
			else
				if now >= run.dive or run.primaryUsed or p.side ~= run.target or not run.readyAt or now < run.readyAt then
					return false, "앞 길목에서 어군이 가까워진 뒤 그물을 던지세요"
				end
				local large = run.target == run.largeSide
				run.primaryUsed = true
				run.net = { kind = if large then "large" else "small", ready = now + (if large then 1.20 else 0.55),
					amount = if large then run.amount - run.small else run.small, ordinal = 1 }
				msg = "그물이 찼어요. 배로 회수해야 확보돼요"
			end
		elseif p.action == "recall" then
			if run.use == "cargo" and run.lastCargoNet and p.netId == run.lastCargoNet then
				return true, "이미 회수한 그물이에요 · " .. schoolSummary(run)
			end
			-- Each deliberate supply recall acknowledges its own net, never a later net.
			if run.manualOnly and run.use == "supply" and run.lastSupplyNet and p.netId == run.lastSupplyNet then
				return true, "이미 회수한 그물이에요 · " .. schoolSummary(run)
			end
			if not run.net or now < run.net.ready then return false, "아직 회수할 그물이 없어요" end
			if run.manualOnly and run.use == "supply" and p.netId ~= run.net.ordinal then
				return false, "현재 그물의 회수 기록을 확인해 주세요"
			end
			local net = run.net
			local beforeSaved=run.saved
			if run.use == "cargo" then
				if p.netId ~= net.ordinal then return false, "현재 그물의 회수 기록을 확인해 주세요" end
				local gained = math.min(net.amount, MAX_SCHOOL_CARGO - run.saved, schoolCargoRoom(state))
				if gained <= 0 then return false, "화물칸에 생선을 더 실을 수 없어요" end
				-- This route grants ordinary, freely acquired cargo, not rare or purchased stock.
				local owned = state.cargo.fish or 0
				if state.basis.fish then state.basis.fish *= owned / (owned + gained) end
				state.cargo.fish = owned + gained
				run.net, run.lastCargoNet = nil, net.ordinal
				run.saved += gained
				msg = string.format("그물을 회수했어요 · 생선 +%d (화물칸 %d)", gained, run.saved)
			else
				run.net = nil
				if run.manualOnly then run.lastSupplyNet = net.ordinal end
				local gained = schoolSupplies(state, math.min(net.amount, run.amount - run.saved))
				run.saved += gained
				-- A journal record proves a positive server grant, not just a net attempt.
				if run.manualOnly and gained > 0 and not state.stats.firstBasicFisherySupplies then
					state.stats.firstBasicFisherySupplies = gained
				end
				msg = string.format("그물을 회수했어요 · 보급품 +%d (확보 %d)", gained, run.saved)
			end
			if net.kind == "large" then run.tookLarge = true end
			if run.portugalJournal and S.Quest.recordPortugalSchool then
				S.Quest.recordPortugalSchool(state,run,run.saved-beforeSaved)
			end
		else
			return false, "지금 할 수 없는 조업이에요"
		end
		schoolView(state, run)
		return true, msg
	end

	-- A single ephemeral server receipt bound to the original successful voyage.
	-- View already projects the itinerary's voyageEvent, with no extra save keys.
	local rareRecords = setmetatable({}, { __mode = "k" })
	-- Fresh server roll evidence never leaves this connection nor becomes a saved discovery.
	local captureEvidence = setmetatable({}, { __mode = "k" })
	local function resolveCaptureEncounter(state, route, event)
		local proof = captureEvidence[state]
		captureEvidence[state] = nil -- one successful Sail can seed at most one offer
		if not proof or proof.route ~= route or proof.event ~= event or state.voyageEvent ~= event
			or state.voyageRoute ~= route or state.campaignId ~= proof.campaign or state.portId ~= proof.to
			or not CaptureEncounter.safeEvent(state, event) then return nil end
		local approval = S.SeaLifeCaptureReceipts and S.SeaLifeCaptureReceipts.approved(D, proof.cardId)
		if not approval then return nil end
		return {cardId=proof.cardId, lifeStage=approval.lifeStage, route=route, event=event, seed=proof.seed}
	end
	local rareRules = D.RareSeaObservation
	local function rareHostReady(ctx, key, assetId)
		if type(ctx.rareSeaModelReady) ~= "function" then return false end
		local ok, ready = pcall(ctx.rareSeaModelReady, key, assetId)
		return ok and ready == true
	end

	-- Snapshot clues/skill at departure, before this voyage can discover a new
	-- card or recruit anyone. None of these fields come from the client.
	local function rareInsight(state, p, fromId, toId)
		if not rareRules or p.rareSeaObservation ~= true or p.fishSchool ~= true then return nil end
		local pool = rareRules.pool(fromId, toId)
		if not pool then return nil end
		local anyApproved = false
		for _, id in pool do
			if rareRules.approvals[id] then anyApproved = true; break end
		end
		if not anyApproved then return nil end

		local function ownsClue(id)
			local card = D.Cards.ById[id]
			return card ~= nil and card.field == "Zoology" and state.discovered and state.discovered[id] == true
		end
		local known = {}
		for _, id in pool do
			if ownsClue(id) or (id == "zoo_sperm_whale" and ownsClue("zoo_whale")) then known[id] = true end
		end

		local function suitable(perk)
			return perk ~= nil and type(perk.discoverBonus) == "number" and perk.discoverBonus > 0
				and type(perk.discoverFields) == "table" and table.find(perk.discoverFields, "Zoology") ~= nil
		end
		local specialties = D.Specialties and D.Specialties.SpecialtyById
		local captain = specialties and state.specialty == "zoologist" and specialties.zoologist
		local shipSkill = captain ~= nil and captain ~= false and suitable(captain.perk)
		local observer = state.stations and state.stations.scholar
		if not shipSkill and type(observer) == "string" and state.companions and table.find(state.companions, observer)
			and S.Perk and type(S.Perk.companionPerk) == "function" then
			shipSkill = suitable(S.Perk.companionPerk(state, observer))
		end
		return { known = known, shipSkill = shipSkill == true }
	end

	local function offerRare(state, p, ctx, fromId, toId, events, weather, departureDay, insight, pursuit)
		if not rareRules or not D.AssetIds or p.rareSeaObservation ~= true or p.fishSchool ~= true
			or (pursuit and (not pursuit.open or not pursuit.advanced))
			or #events ~= 1 or state._voyageSchool or state.pendingBattle or state.seaBoss or state.war or state.voyageChoice
			or (weather.id ~= "clear" and weather.id ~= "tail" and weather.id ~= "head" and weather.id ~= "calm")
			or (events[1].kind ~= "none" and events[1].kind ~= "calm" and events[1].kind ~= "tailwind") then return end
		local row = rareRules.pick(fromId, toId, departureDay, state.campaignId, insight)
		local approval = row and rareRules.approvals[row.id]
		local card = row and D.Cards.ById[row.id]
		if not (row and approval and card and card.field == "Zoology") then return end
		local assetId = D.AssetIds[row.assetKey]
		if not rareRules.canOffer(approval, assetId, rareHostReady(ctx, row.assetKey, assetId)) then return end
		local now = schoolClock(ctx)
		if not now or type(ctx.rareSeaId) ~= "function" then return end
		local ok, id = pcall(ctx.rareSeaId)
		local run = ok and type(id) == "string" and rareRules.begin(row, tostring(id), state.voyageRoute, now)
		if not run then return end
		rareRecords[state] = { run = run, event = state.voyageEvent, to = toId, campaign = state.campaignId,
			assetId = assetId, hidden = pursuit ~= nil }
		if pursuit then return { cardId = row.id, side = row.approach, lookout = insight and insight.shipSkill == true } end
		state.voyageEvent.rareObservation = rareRules.view(run, now)
		return nil
	end

	function handlers.VoyageRareObservation(state, p, ctx)
		if not rareRules or type(p) ~= "table" or not rareRules.isId(p.id) or type(p.action) ~= "string"
			or #p.action > 12 or type(p.stage) ~= "number" then return false, "이 항로에 유효한 관찰이 없어요." end
		local n = 0
		for k in p do
			if k ~= "id" and k ~= "action" and k ~= "stage" then return false, "잘못된 관찰 요청이에요." end
			n += 1
		end
		if n ~= 3 then return false, "잘못된 관찰 요청이에요." end
		local record, now = rareRecords[state], schoolClock(ctx)
		if not (record and not record.hidden and now and p.id == record.run.id and state.voyageEvent == record.event
			and state.voyageRoute == record.run.route and state.portId == record.to and state.campaignId == record.campaign
			and not state._voyageSchool and not state.pendingBattle and not state.seaBoss and not state.war
			and rareHostReady(ctx, record.run.profile.assetKey, record.assetId)) then
			return false, "이 항로에 유효한 관찰이 없어요."
		end
		local ok, message = rareRules.apply(record.run, p.action, now, p.stage)
		local view = rareRules.view(record.run, now)
		record.event.rareObservation = view
		return ok, message, view
	end

	local function trackedSchoolAssets(ctx)
		if not ctx or type(ctx.fisherySchoolReady) ~= "function" then return false end
		local ok, ready = pcall(ctx.fisherySchoolReady)
		return ok and ready == true
	end

	local function activateTrackedSchool(state, ctx, now, advanced)
		local run = state._voyageSchool
		if not run or not run.hidden or run.stage ~= "offer" or state.portId ~= run.destination or now >= run.expiry
			or not state.voyageEvent or (state.voyageEvent.kind ~= "school" and state.voyageEvent.fisherySchool ~= true)
			or not trackedSchoolAssets(ctx) then return nil end
		-- Only a discovered and explicitly selected developed-port track enables cargo.
		run.cargoChoice = advanced == true and schoolCargoRoom(state) > 0
		run.hidden, run.expiry = false, now + 180
		schoolView(state, run)
		return state.voyageEvent.school
	end

	local function closeTrackedSchool(state)
		local run = state._voyageSchool
		return if run and run.hidden then closeSchool(state, run) else 0
	end

	local function activateTrackedRare(state, ctx, now)
		local rec = rareRecords[state]
		if not rec or not rec.hidden or rec.event ~= state.voyageEvent or rec.run.route ~= state.voyageRoute
			or rec.to ~= state.portId or rec.campaign ~= state.campaignId or now >= rec.run.expires
			or not rareHostReady(ctx, rec.run.profile.assetKey, rec.assetId) then return nil end
		rec.hidden, rec.run.expires = false, now + 180
		rec.event.rareObservation = rareRules.view(rec.run, now)
		return rec.event.rareObservation
	end

	function handlers.Sail(state, p, ctx)
		local toId = p.portId
		local to = type(toId) == "string" and D.Ports.Ports[toId]
		if not to then
			return false, "갈 수 없는 항구예요"
		end
		if toId == state.portId then
			return false, "이미 이 항구에 있어요"
		end
		if not D.PortEras.isOpen(to.id, S.State.year(state)) then
			return false, string.format("%s은(는) %d년에야 생기는 항구예요 (지금 %d년)", to.name, D.PortEras.openYear(to.id), S.State.year(state))
		end
		local blocked = regionBlock(state, to)
		if blocked then return false, blocked end
		local def = S.State.shipDef(state)
		if state.ship.hull < def.hull * 0.2 then
			return false, "선체가 너무 손상됐어요. 수리가 필요해요"
		end
		-- 거절된 출항은 이전 항해의 미처리 기록을 변경하지 않는다.
		if state._voyageSchool then closeSchool(state, state._voyageSchool) end
		rareRecords[state] = nil
		captureEvidence[state] = nil
		state.voyageChoice = nil
		state.voyageBonusDays = nil
		state.seaBoss = nil

		local from = D.Ports.Ports[state.portId]
		local departureDay = state.day
		local departureYear = S.State.year(state)
		local pursuit = S.FisheryTracks and S.FisheryTracks.prepare(state, p, ctx, from.id)
		local observationInsight = rareInsight(state, p, from.id, toId)
		local weather = D.Voyage.weather(departureDay, state.portId)
		local trait = def.trait or {}
		local plan = preview(state, toId)
		local dist = plan.distanceKm
		local krakenRoute = D.Bosses and type(D.Bosses.isKrakenEncounterRoute) == "function"
			and type(D.SeaRoutes.hasNativeRoute) == "function"
			and D.Bosses.isKrakenEncounterRoute(from.id, to.id) and D.SeaRoutes.hasNativeRoute(from.id, to.id)
			and D.PortEras.isOpen(from.id, S.State.year(state))
		if krakenRoute then
			local ready, available = pcall(ctx.krakenModelReady)
			krakenRoute = ready and available == true
		end
		local event = D.Voyage.rollEvent(ctx.rng, plan.days, weather.id, krakenRoute)
		-- A deliberate livelihood voyage reserves a separate manual opportunity on a safe route.
		-- The actual random event, days, rewards and merchant choice are never replaced.
		local manualLivelihood = p.basicFishery == true and pursuit and pursuit.open and not p.storyQuestId
		-- The journal explicitly offers a real optional haul on this one developed-port route.
		-- Validate it while still at the origin; the regular arrival owns quest advancement.
		local portugalFishery = pursuit and pursuit.open and pursuit.advanced
			and not state.pendingBattle and not state.war and S.Quest.portugalVoyageQuest
			and S.Quest.portugalVoyageQuest(state,p.storyQuestId,from.id,toId) ~= nil

		local msgs = {}
		local days = plan.days
		if (event.kind == "tailwind" or event.kind == "current") and days > 1 then
			days -= 1
		elseif event.kind == "fog" or event.kind == "vortex" then
			days += 1
		end

		-- 석탄 소모
		if plan.coal > 0 then
			S.State.removeCargo(state, "coal", math.min(plan.coal, state.cargo.coal or 0))
			table.insert(msgs, string.format("석탄 %d개를 태웠다", plan.coal))
		elseif def.steam and (state.cargo.coal or 0) == 0 then
			table.insert(msgs, "석탄이 없어 돛으로만 항해했다")
		end

		-- 보급품 소모
		-- 예보/실제 출항/날짜 보정 모두 같은 보급률을 사용해 보급 부족 판정을 왜곡하지 않는다.
		local need = math.max(1, math.ceil(D.Voyage.suppliesPerDay(S.State.totalCrew(state)) * days * (1 + (trait.supplies or 0))))
		if state.ship.supplies >= need then
			state.ship.supplies -= need
		else
			local missing = need - state.ship.supplies
			state.ship.supplies = 0
			local loss = math.min(state.ship.crew - 1, math.ceil(missing / 3))
			state.ship.crew -= loss
			table.insert(msgs, string.format("보급품이 부족했다! 선원 %d명을 잃었다", loss))
		end

		-- 사기: 항해가 길수록 떨어진다. 의사 동료가 있으면 하락이 줄어든다.
		local heal = S.Perk.healReduction(state)
		local moraleDrop = math.floor(days * 1.5 * (1 - heal) + 0.5)
		local function moraleAdd(n)
			if n < 0 then
				n = math.floor(n * (1 - heal) - 0.5)
			end
			state.morale = math.clamp(state.morale + n, 0, 100)
		end
		moraleAdd(-moraleDrop)
		-- 괴혈병: 15일 이상 항해하는데 신선한 식량(생선·대추야자·건포도)이 없으면 선원이 앓는다
		local fresh = (state.cargo.fish or 0) + (state.cargo.dates or 0) + (state.cargo.raisins or 0)
		if days >= 15 and fresh == 0 and event.kind ~= "school" then
			local loss = math.min(state.ship.crew - 1, math.floor((1 + state.ship.crew * 0.08) * (1 - heal)))
			if loss > 0 then
				state.ship.crew -= loss
				moraleAdd(-8)
				table.insert(msgs, string.format("괴혈병이 번졌다! 선원 %d명을 잃었다 (신선한 생선·과일을 실으면 막을 수 있어요)", loss))
			end
		end

		S.State.advanceDays(state, days)
		table.insert(msgs, string.format("%s을(를) 출발해 %d일 만에 %s에 도착했다 (%d km)", from.name, days, to.name, math.floor(dist)))

		-- 사건: 항해가 길수록 더 많이 만난다 (8일마다 +1, 최대 4번). 선택형·전투는 한 번만.
		local events = { event }
		local avoidedPirates = false -- 기존 해전 승리 기록과 회피 성공을 혼동하지 않는다.
		local singles = { pirates = true, merchant = true, blockade = true }
		local usedSingle = singles[event.kind] == true
		for _ = 1, math.min(3, math.floor(days / 8)) do
			local extra = D.Voyage.rollEvent(ctx.rng, days, weather.id, krakenRoute)
			if extra.kind ~= "none" and extra.kind ~= "tailwind" and extra.kind ~= "fog" and extra.kind ~= "current" and extra.kind ~= "vortex" and not (singles[extra.kind] and usedSingle) then
				if singles[extra.kind] then usedSingle = true end
				table.insert(events, extra)
			end
		end
		-- These independent encounters keep their original scene and settlement plus a separate tracked shoal.
		-- Never reroll events or combine fishing with a hazard, story, or priority wildlife encounter.
		-- Merchant dialogue remains pending for arrival; the three passive sightings never create a pending choice.
		local safe = { none = true, calm = true, school = true, tailwind = true, current = true,
			merchant = true, drift = true, rescue = true, rainbow = true, pigeon = true, bottle = true, meteor = true,
			dolphins = true, wreck = true, island = true }
		local safeLivelihood = manualLivelihood == true or portugalFishery == true
		local blockedLivelihoodKind
		local manualSchool = p.fishSchool == true and event.kind == "school"
			and (not pursuit or (pursuit.open and trackedSchoolAssets(ctx)))
		for i, rolled in events do
			-- Only basic livelihood supports coexisting with the original merchant choice.
			if not safe[rolled.kind] or (portugalFishery and rolled.kind == "merchant") then
				safeLivelihood = false
				blockedLivelihoodKind = blockedLivelihoodKind or rolled.kind
			end
			if i > 1 and rolled.kind ~= "school" then manualSchool = false end
		end
		if safeLivelihood then manualSchool = trackedSchoolAssets(ctx) end
		local schoolRun
		local schoolAmount = if event.kind == "school" then event.amount else 10
		if manualSchool and type(ctx.fishSchoolId) == "function" then
			local now = schoolClock(ctx)
			local issued, id = pcall(ctx.fishSchoolId)
			if now and issued and type(id) == "string" and #id == 36 and string.match(tostring(id), "^[%x%-]+$")
				and schoolAmount >= 10 and schoolAmount <= 25 then
				local amount = math.max(0, math.min(schoolAmount, S.State.maxSupplies() - state.ship.supplies))
				if amount >= 2 then
					schoolRun = { id = id, stage = "offer", destination = toId, amount = amount, saved = 0, hidden = pursuit ~= nil,
						manualOnly = manualLivelihood == true or portugalFishery == true,
						small = math.max(1, math.floor(amount / 3)), expiry = now + 180,
						largeSide = if (state.day + schoolAmount) % 2 == 0 then -1 else 1 }
				end
			end
		end
		if portugalFishery and not schoolRun then
			table.insert(msgs, if not safeLivelihood then "이번에는 다른 해상 사건 때문에 선택 조업을 건너뛰어요. 이야기 항해는 그대로 진행돼요."
				else "이번에는 조업에 필요한 모형이나 보급 여유를 확보하지 못했어요. 이야기 항해는 그대로 진행돼요.")
		end
		if p.basicFishery == true and not schoolRun then
			local blocked = blockedLivelihoodKind and D.Voyage.EventRecords[blockedLivelihoodKind]
			local reason = if blocked then " (" .. blocked.title .. ")" else ""
			table.insert(msgs, if p.storyQuestId then "이번에는 지정 이야기 항해를 먼저 진행해요. 생계 조업은 다른 안전한 항로에서 시작하세요."
				elseif manualLivelihood and not safeLivelihood then "다른 해상 사건으로 이번 항해의 생계 조업을 건너뛰어요." .. reason .. " 도착한 뒤 안전한 짧은 항로에서 다시 어군을 찾아보세요."
				else "이번 생계 조업의 실제 어군을 준비하지 못했어요. 보급품 공간과 항구 조업 조건을 확인하세요.")
		end
		for i, ev in events do
			local event = ev
		-- 사건
			if event.kind == "calm" then
				table.insert(msgs, "바다는 잔잔했다")
			elseif event.kind == "tailwind" then
				table.insert(msgs, "순풍을 타고 하루를 아꼈다")
			elseif event.kind == "storm" then
				local dmg = math.floor(def.hull * event.amount * (1 - S.State.techSum(state, "pumpReduction")) * (1 - (trait.storm or 0)))
				state.ship.hull = math.max(1, state.ship.hull - dmg)
				table.insert(msgs, string.format("폭풍! 선체 -%d", dmg))
				moraleAdd(-6)
			elseif event.kind == "drift" then
				state.coins += event.amount
				table.insert(msgs, string.format("표류물을 건져 %d코인을 얻었다", event.amount))
			elseif event.kind == "fever" then
				local loss = math.min(event.amount, state.ship.crew - 1)
				if loss > 0 then
					state.ship.crew -= loss
					table.insert(msgs, string.format("열병으로 선원 %d명을 잃었다", loss))
				end
			elseif event.kind == "school" then
				if i == 1 and schoolRun then
					if not schoolRun.hidden then table.insert(msgs, "물고기떼 발견 · 직접 조업하거나 선원들에게 맡길 수 있어요") end
				elseif not manualLivelihood then
					-- Preserve primary reservation priority when both rolls are schools.
					local reserved = if schoolRun then schoolRun.amount else 0
					local n = schoolSupplies(state, math.min(event.amount, S.State.maxSupplies() - state.ship.supplies - reserved))
					table.insert(msgs, string.format("물고기떼를 만나 그물을 던졌다! 보급품 +%d", n))
				end
				moraleAdd(6) -- only an actual randomly rolled school; the separate manual reservation gives none
			elseif event.kind == "merchant" then
				-- 상선 조우: 도착 후 어떻게 대할지 고른다 (VoyageChoice)
				state.voyageChoice = { kind = "merchant", amount = event.amount }
				table.insert(msgs, "항해 중 상선을 만났다")
			elseif event.kind == "fog" then
				table.insert(msgs, "짙은 안개에 갇혀 하루를 더 보냈다")
				moraleAdd(-3)
			elseif event.kind == "reef" then
				-- [얕은 흘수] 암초·연안 장애물의 피해 감소. 해역 진행·항구 잠금에는 영향 없음.
				local dmg = math.max(1, math.floor(def.hull * event.amount * (1 - (trait.shallow or 0))))
				state.ship.hull = math.max(1, state.ship.hull - dmg)
				table.insert(msgs, string.format("암초를 스쳤다! 선체 -%d", dmg))
			elseif event.kind == "rescue" then
				local n = math.min(event.amount, def.crew - state.ship.crew)
				if n > 0 then
					state.ship.crew += n
					table.insert(msgs, string.format("표류하던 선원 %d명을 구했다. 그들이 합류했다", n))
				else
					state.coins += 30
					table.insert(msgs, "표류하던 사람들을 구했다. 사례금 30코인을 받았다")
				end
			elseif event.kind == "island" then
				state.coins += event.amount
				state.fame += 1
				table.insert(msgs, string.format("지도에 없는 섬을 발견했다! 명성 +1, 코인 +%d", event.amount))
				moraleAdd(8)
				if ctx.rng() < 0.35 then
					giveMap(state, ctx, msgs)
				end
			elseif event.kind == "blockade" then
				state.voyageChoice = { kind = "blockade", amount = event.amount }
				table.insert(msgs, "해군이 항로를 봉쇄했다")
			elseif event.kind == "ghost" then
				state.fame += event.amount
				table.insert(msgs, string.format("안개 속에서 유령선을 보았다... 뱃사람들의 이야깃거리가 되었다 (명성 +%d)", event.amount))
				moraleAdd(-8)
				local startsFight = ctx.rng() < 0.5 and S.Boss.blockReason(state, D.Bosses.ById.ghost_ship, true) == nil
				S.Boss.recordSeaSighting(state, "ghost_ship", from.id, toId, startsFight, msgs)
				if startsFight then table.insert(msgs, "유령선이 포문을 열었다! 해상전투가 벌어진다") end
			elseif event.kind == "dolphins" then
				table.insert(msgs, "돌고래 떼가 뱃머리를 따라왔다! 선원들의 사기가 올랐다")
				moraleAdd(event.amount)
				S.Discovery.grantCard(state, "zoo_dolphin", msgs)
			elseif event.kind == "whale" then
				state.fame += 1
				table.insert(msgs, "멀리서 거대한 고래가 물을 뿜었다! 선원들이 환호했다 (명성 +1)")
				moraleAdd(event.amount)
				S.Discovery.grantCard(state, "zoo_whale", msgs)
			elseif event.kind == "current" then
				table.insert(msgs, "숨은 해류를 타고 하루를 아꼈다! 선원들이 환호했다")
				moraleAdd(4)
			elseif event.kind == "wreck" then
				local c = math.floor(80 + 170 * ctx.rng())
				state.coins += c
				table.insert(msgs, string.format("침몰선을 발견해 보물 상자를 건졌다! 코인 +%d", c))
				if ctx.rng() < 0.25 then
					giveMap(state, ctx, msgs)
				end
			elseif event.kind == "rainbow" then
				state.fame += 1
				table.insert(msgs, "하늘에 쌍무지개가 걸렸다. 길조라며 모두 기뻐했다 (명성 +1)")
				moraleAdd(6)
			elseif event.kind == "mermaid" then
				table.insert(msgs, "어디선가 인어의 노래가 들렸다... 선원들의 마음이 한껏 들떴다")
				moraleAdd(10)
				if ctx.rng() < 0.12 then
					S.Discovery.grantCard(state, "myth_selkie", msgs)
				end
			elseif event.kind == "pigeon" then
				state.coins += 25
				table.insert(msgs, "전서구가 항구 소식을 물어다 주었다. 정보 사례로 25코인을 벌었다")
				moraleAdd(3)
			elseif event.kind == "bottle" then
				table.insert(msgs, "옛 선장의 병 편지를 건졌다. 지도 한 장이 들어 있었다")
				giveMap(state, ctx, msgs)
			elseif event.kind == "rats" then
				-- [화물/선창 방호] 쥐떼가 보급품을 훼손했을 때 기존 피해에서 일부만 감면한다.
				local lost = math.min(state.ship.supplies,
					math.floor((8 + 12 * ctx.rng()) * (1 - (trait.cargoGuard or 0))))
				state.ship.supplies -= lost
				table.insert(msgs, string.format("쥐떼가 창고를 갉아먹었다! 보급품 -%d", lost))
				moraleAdd(-3)
			elseif event.kind == "vortex" then
				table.insert(msgs, "거대한 소용돌이에 휘말려 항로를 벗어났다. 하루가 더 걸렸다")
				moraleAdd(-3)
			elseif event.kind == "fire" then
				local dmg = math.max(1, math.floor(def.hull * 0.05))
				state.ship.hull = math.max(1, state.ship.hull - dmg)
				table.insert(msgs, string.format("선상 화재! 불은 껐지만 선체 -%d", dmg))
				moraleAdd(-4)
			elseif event.kind == "mutiny" then
				if state.morale < 50 then
					local loss = math.min(state.ship.crew - 1, 1 + math.floor(2 * ctx.rng()))
					if loss > 0 then
						state.ship.crew -= loss
					end
					table.insert(msgs, string.format("사기가 바닥난 선원들이 반란을 일으켰다! %d명이 배를 떠났다", math.max(loss, 0)))
					moraleAdd(-10)
				else
					table.insert(msgs, "불만이 터졌지만 선장의 설득으로 반란을 가라앉혔다")
					moraleAdd(-3)
				end
			elseif event.kind == "shark" then
				local loss = if state.ship.crew > 2 and ctx.rng() < 0.5 then 1 else 0
				state.ship.crew -= loss
				local lost = math.min(state.ship.supplies, 5)
				state.ship.supplies -= lost
				table.insert(msgs, if loss > 0 then "상어 떼가 덮쳤다! 선원 1명을 잃고 그물이 찢어졌다" else "상어 떼가 그물을 찢고 달아났다")
				moraleAdd(-3)
			elseif event.kind == "cursed" then
				local c = math.floor(150 + 150 * ctx.rng())
				state.coins += c
				table.insert(msgs, string.format("저주받은 보물을 손에 넣었다. 코인 +%d, 그러나 선원들이 수군거린다...", c))
				moraleAdd(-12)
			elseif event.kind == "phantom" then
				local c = math.floor(100 + 150 * ctx.rng())
				state.coins += c
				state.fame += 1
				table.insert(msgs, string.format("유령선을 따라가 보니 숨은 보물이 있었다! 코인 +%d, 명성 +1", c))
				moraleAdd(-4)
				if ctx.rng() < 0.12 then
					S.Discovery.grantCard(state, "myth_ghost_light", msgs)
				end
			elseif event.kind == "kraken" and S.Boss.blockReason(state, D.Bosses.ById.kraken, true) == nil then
				-- 해상전투: 항해가 끝나면 크라켄과 실제로 싸운다
				S.Boss.recordSeaSighting(state, "kraken", from.id, toId, true, msgs)
				table.insert(msgs, "거대한 크라켄이 배를 휘감았다! 해상전투가 벌어진다")
				moraleAdd(-4)
			elseif event.kind == "kraken" then
				S.Boss.recordSeaSighting(state, "kraken", from.id, toId, false, msgs)
				if state.ship.hull > def.hull * 0.6 then
					state.fame += 3
					table.insert(msgs, "크라켄이 나타났다! 대포를 쏘아 물리쳤다 (명성 +3)")
					moraleAdd(6)
					if ctx.rng() < 0.3 then
						S.Discovery.grantCard(state, "myth_leviathan", msgs)
					end
				else
					local dmg = math.max(1, math.floor(def.hull * 0.25))
					state.ship.hull = math.max(1, state.ship.hull - dmg)
					table.insert(msgs, string.format("크라켄이 나타났다! 간신히 도망쳤지만 선체 -%d", dmg))
					moraleAdd(-8)
				end
			elseif event.kind == "volcano" then
				state.fame += 2
				state.coins += 50
				table.insert(msgs, "바다에서 화산이 솟아 새 섬이 생겼다! 이름을 붙였다 (명성 +2, 코인 +50)")
				moraleAdd(5)
			elseif event.kind == "meteor" then
				state.fame += 1
				table.insert(msgs, "밤하늘에 별똥별이 쏟아졌다. 모두 소원을 빌었다 (명성 +1)")
				moraleAdd(5)
			elseif event.kind == "rival" then
				if ctx.rng() < 0.5 then
					state.coins += 100
					state.fame += 1
					table.insert(msgs, "라이벌 선장과 항해 경주를 벌여 이겼다! 코인 +100, 명성 +1")
					moraleAdd(5)
				else
					local c = math.min(state.coins, 50)
					state.coins -= c
					table.insert(msgs, string.format("라이벌 선장과 경주에서 졌다. 내기 돈 %d코인을 잃었다", c))
					moraleAdd(-3)
				end
			elseif event.kind == "pirates" then
				-- [해적 회피] 소형 기동선·안개 탐사선이 접근을 조기에 발견한다.
				-- 실패하면 기존 해전 로직으로 진행한다.
				if (trait.evade or 0) > 0 and ctx.rng() < trait.evade then
					avoidedPirates = true
					table.insert(msgs, "해적선의 추격을 재빨리 피해 전투를 피했다")
				else
					S.Battle.encounter(state, ctx, msgs)
				end
			end
		end

		-- 연출용 기록(저장 안 함): 3D 항해 장면이 사건을 그린다
		state.voyageEvent = { kind = event.kind, all = (function() local k = {} for _, e in events do table.insert(k, e.kind) end return k end)(), won = event.kind == "pirates" and not avoidedPirates and state.lastBattle ~= nil and state.lastBattle.winner == "a" or nil }
		if schoolRun then
			state.voyageEvent.fisherySchool = event.kind ~= "school" and schoolRun.manualOnly == true or nil
			state._voyageSchool = schoolRun
			schoolView(state, schoolRun)
		end
		-- 실제 발생한 사건의 참고 기록만 안내한다. 동일 카드 안내는 항해당 한 번.
		local mentioned = {}
		for _, occurred in events do
			local record = D.Voyage.EventRecords[occurred.kind]
			local card = record and D.Cards.ById[record.cardId]
			if card and not mentioned[card.id] and not (schoolRun and schoolRun.hidden and occurred.kind == "school") then
				mentioned[card.id] = true
				table.insert(msgs, string.format("항해 기록 · %s → %s: %s / 관련 백과: %s", from.name, to.name, record.title, card.name))
			end
		end

		-- 바다에서 만난 생물·현상·전설 (해상 도감 카드)
		local observedSeaCard
		do
			-- A voluntary synthetic school is not an observed wildlife card. Preserve the
			-- normal voyage roll's category until actual fishing interaction settles.
			local seaCard = D.SeaCards.roll(from.lat, from.lon, to.lat, to.lon, event.kind, days, ctx.rng, state.discovered)
			-- 실제 유령선 전투가 시작될 경우 같은 항해에서 먼저 도감을 주지 않는다.
			-- 싸우지 않은 기존 안개 조사 및 다른 해상 발견 확률은 그대로다.
			if seaCard and not (state.seaBoss == "ghost_ship" and seaCard == D.Bosses.ById.ghost_ship.cardId) then
				observedSeaCard = seaCard
				table.insert(msgs, "바다에서 특별한 것을 보았다!")
				S.Discovery.grantCard(state, seaCard, msgs)
			end
		end

		-- 장거리 항해 기록에서 해류를 발견할 수 있다
		if days >= 10 and ctx.rng() < 0.35 then
			S.Discovery.grantCard(state, "geo_gulfstream", msgs)
		end

		do
			-- 새 해역에 처음 들어서면 이야기 한 막이 열린다
			local tier = D.Regions.tierOf(toId, D.Ports.Ports[toId].lat, D.Ports.Ports[toId].lon)
			local seen = false
			for vid in state.stats.visited do
				local vp = D.Ports.Ports[vid]
				if vp and D.Regions.tierOf(vid, vp.lat, vp.lon) == tier then
					seen = true
					break
				end
			end
			local act = D.Narrative.Regions[tier]
			if not seen and act then
				state.fame += 3
				state.actIntro = { title = act.title, text = act.intro, goal = act.goal }
				table.insert(msgs, string.format("【%s】 %s (명성 +3)", act.title, act.intro))
			end
		end
		state.voyageBonusDays = days
		state.voyageRoute = state.portId .. ">" .. toId
		local storyVoyage=S.Quest.prepareCardVoyage(state,p.storyQuestId,from.id,toId)
		state.portId=toId
		state.stats.visited[toId]=true
		S.Quest.recordCardVoyage(state,from.id,toId,storyVoyage)
		if S.Quest.recordPortugalVoyage and S.Quest.recordPortugalVoyage(state,p.storyQuestId,from.id,toId) and schoolRun then
			schoolRun.portugalJournal=true
		end
		S.Boss.recordStoryVoyage(state, from.id, toId, msgs)
		-- [단순 발견] 도착한 항구의 지형·옛 건축물은 추가 탐험 없이 첫 방문만으로 도감에 기록된다.
		-- 기존 탐험 지점·원더·유물은 이 경로에 포함하지 않는다.
		S.Discovery.grantVisitCards(state, toId, msgs)
		S.State.gainXp(state, "adventure", days * 2 + math.floor(dist / 200), msgs)
		S.Perk.gainSpec(state, "voyage", days * 3, msgs)
		S.Perk.addAffinity(state, 1, msgs)
		-- 입항: 선원들이 뭍에서 쉰다. 사기가 너무 낮으면 탈영한다.
		if state.morale < 25 and state.ship.crew > 2 then
			local desert = math.min(state.ship.crew - 1, math.max(1, math.floor(state.ship.crew * 0.1)))
			state.ship.crew -= desert
			table.insert(msgs, string.format("사기가 바닥이라 선원 %d명이 배를 떠났다. 주점에서 한턱 내면 사기가 올라요", desert))
		end
		state.morale = math.min(100, state.morale + 8)
		for i = #state.maps, 1, -1 do
			local m = state.maps[i]
			if m.to == toId then
				table.remove(state.maps, i)
				state.coins += m.reward
				state.fame += 2
				table.insert(msgs, string.format("보물지도의 표시를 따라 해안을 파 보니... 보물 상자가 나왔다! +%d코인, 명성 +2", m.reward))
			end
		end
		S.Shipyard.payUpkeep(state, days, msgs)
		-- Arrival is processed before the manual fishing scene. A paid auto-fill
		-- must not take the hold space reserved for this explicitly chosen shoal.
		local keepForRecall = if manualLivelihood and schoolRun and state._voyageSchool == schoolRun
			and not state.pendingBattle and not state.seaBoss and not state.war then schoolRun.amount else nil
		S.Shipyard.autoTopUp(state, msgs, keepForRecall)
		S.Quest.autoDeliver(state, msgs)
		-- Held native Umibozu sighting: never replace or reroll the ordinary event,
		-- livelihood, choice or battle settlement. It uses the existing legend receipt.
		local legend = D.SeaLegendEncounter
		local boss = legend and D.Bosses and D.Bosses.ById and D.Bosses.ById.umibozu
		if legend and boss and not p.storyQuestId and not p.fishSchool and not p.rareSeaObservation
			and not pursuit and not state._voyageSchool and not state.pendingBattle
			and not state.seaBoss and not state.war and not state.voyageChoice
			and legend.offer(D, from.id, toId, departureYear, days, weather.id, events, state.campaignId, departureDay)
			and S.Boss.blockReason(state, boss, true) == nil
			and type(ctx.umibozuModelReady) == "function" then
			local ok, ready = pcall(ctx.umibozuModelReady)
			if ok and ready == true then
				S.Boss.recordSeaSighting(state, "umibozu", from.id, toId, true, msgs)
				state.voyageEvent.nativeSeaLegend = "umibozu"
				table.insert(msgs, "잔잔한 밤바다에서 거대한 우미보즈의 그림자를 보았다. 항해일지에서 조우를 이어갈 수 있어요.")
			end
		end
		local trackedRare = offerRare(state, p, ctx, from.id, toId, events, weather, departureDay, observationInsight, pursuit)
		if S.FisheryTracks then S.FisheryTracks.beginVoyage(state, pursuit, ctx, schoolRun and schoolRun.largeSide, trackedRare) end
		-- Independent capture roll never changes the completed Sail, original discovery, or rewards.
		if not schoolRun then
			local captureOk, encounter = pcall(CaptureEncounter.select, D, S, state, ctx.seaLifeCapture, p, pursuit,
				from, to, days, departureDay, observedSeaCard, trackedRare)
			if captureOk and encounter then
				captureEvidence[state] = { cardId=encounter.cardId, route=state.voyageRoute, event=state.voyageEvent,
					campaign=state.campaignId, to=toId, seed=encounter.seed }
			end
		end
		return true, table.concat(msgs, "\n")
	end

	-- 항구에서 하루 기다린다 (날씨가 바뀌길 기다릴 때)
	-- 항해 중 만난 상선·봉쇄 앞에서 고른 대응을 처리한다
	function handlers.VoyageChoice(state, p, ctx)
		local vc = state.voyageChoice
		local idx = type(p.index) == "number" and math.floor(p.index)
		if not vc or not idx or idx < 1 or idx > 3 then
			return false, "고를 수 있는 상황이 아니에요"
		end
		state.voyageChoice = nil
		local def = S.State.shipDef(state)
		local function morale(n)
			state.morale = math.max(0, math.min(100, state.morale + n))
		end
		if vc.kind == "merchant" then
			if idx == 1 then
				state.coins += vc.amount
				return true, string.format("공정하게 물물교환을 했다. +%d코인", vc.amount)
			elseif idx == 2 then
				if ctx.rng() < 0.55 then
					state.coins += vc.amount * 2
					morale(-4)
					return true, string.format("상선이 겁먹고 짐을 내놓았다. +%d코인 (선원들 마음이 불편하다)", vc.amount * 2)
				end
				local dmg = math.max(1, math.floor(def.hull * 0.12))
				state.ship.hull = math.max(1, state.ship.hull - dmg)
				state.fame = math.max(0, state.fame - 1)
				return true, string.format("상선이 맞서 반격했다! 선체 -%d, 명성 -1", dmg)
			end
			state.fame += 1
			morale(5)
			return true, "상선을 정중히 보냈다. 소문이 좋게 퍼졌다 (명성 +1, 사기 +5)"
		end
		-- 봉쇄
		local toll = math.min(200, math.floor(state.coins * vc.amount))
		if idx == 1 then
			state.coins -= toll
			return true, string.format("통행료 %d코인을 내고 지나갔다", toll)
		elseif idx == 2 then
			if ctx.rng() < 0.5 then
				state.fame += 2
				return true, "봉쇄선을 돌파했다! 무사히 빠져나왔다 (명성 +2)"
			end
			local dmg = math.max(1, math.floor(def.hull * 0.2))
			state.ship.hull = math.max(1, state.ship.hull - dmg)
			state.coins -= toll
			return true, string.format("돌파에 실패했다. 선체 -%d, 통행료 %d코인", dmg, toll)
		end
		S.State.advanceDays(state, 1)
		morale(-3)
		return true, "먼 길로 돌아 봉쇄를 피했다. 하루가 더 걸렸다"
	end

	-- 직접 항해 점수(0~1)에 따라 보상: 모험 경험·사기·명성 (항해마다 한 번)
	function handlers.VoyageBonus(state, p)
		local days = state.voyageBonusDays
		local auto = p.auto == true
		if not days or (not auto and type(p.score) ~= "number") then
			return false, "받을 보상이 없어요"
		end
		state.voyageBonusDays = nil
		local stats = state.stats
		stats.manualScores = stats.manualScores or {}
		stats.routeStars = stats.routeStars or {}
		local route = state.voyageRoute
		local score
		if auto then
			-- 자동 항해 점수: 최근 수동 점수 평균의 75% (별 2개까지), 수동으로 별 3개를 깬 항로는 최소 65% 보장
			local sum, n = 0, #stats.manualScores
			for _, v in stats.manualScores do
				sum += v
			end
			score = math.min(0.89, (if n > 0 then sum / n else 0.5) * 0.75)
			if route and (stats.routeStars[route] or 0) >= 3 then
				score = math.max(score, 0.65)
			end
		else
			score = math.clamp(p.score, 0, 1)
			table.insert(stats.manualScores, score)
			if #stats.manualScores > 5 then
				table.remove(stats.manualScores, 1)
			end
			if route then
				local st = if score >= 0.9 then 3 elseif score >= 0.6 then 2 else 1
				stats.routeStars[route] = math.max(stats.routeStars[route] or 0, st)
			end
		end
		local rookie = D.Voyage.rookie(state.careers.adventure.level)
		local cm = if auto then 0.5 else 1 + rookie * 1.5 -- 초보 우대: 수동 보상 +45%(레벨 1~2)
		if not auto then
			stats.sailTutorialDone = true
		end
		local msgs = {}
		table.insert(msgs, (if auto then "[자동 항해] " else "") .. string.rep("★", score >= 0.9 and 3 or score >= 0.6 and 2 or 1) .. string.rep("☆", score >= 0.9 and 0 or score >= 0.6 and 1 or 2) .. string.format(" 바람 고리 %d%%", math.floor(score * 100)))
		local coinBonus = math.min(300, math.floor(days * score * score * 12 * cm))
		if coinBonus > 0 then
			state.coins += coinBonus
			table.insert(msgs, string.format("바람 고리 보상 코인 +%d", coinBonus))
		end
		-- 모험선의 탐사 특화는 기존 보상 산식에만 가산하고 경험치·저장 구조는 그대로 사용한다.
		local shipTrait = S.State.shipDef(state).trait or {}
		local xp = math.floor(days * 3 * score * cm * (1 + (shipTrait.explore or 0)))
		if xp > 0 then
			S.State.gainXp(state, "adventure", xp, msgs)
		end
		if score >= 0.7 then
			state.morale = math.min(100, state.morale + 8)
			state.fame += 1
			table.insert(msgs, string.format("바람을 훌륭하게 탔다 (%d%%)! 사기 +8, 명성 +1", math.floor(score * 100)))
		elseif score >= 0.4 then
			state.morale = math.min(100, state.morale + 3)
			table.insert(msgs, string.format("무난한 항해였다 (%d%%). 사기 +3", math.floor(score * 100)))
		else
			state.morale = math.max(0, state.morale - 3)
			table.insert(msgs, string.format("바람을 잘 못 탔다 (%d%%). 사기 -3", math.floor(score * 100)))
		end
		-- 수동으로 잘 탈수록 행운, 못 탈수록 불운이 따른다 (자동 항해에는 없음)
		local luckRoll = if auto then 1 else math.random()
		if score >= 0.9 and luckRoll < 0.4 + rookie then
			local extra = math.min(400, 40 + days * 15)
			state.coins += extra
			table.insert(msgs, string.format("순풍 행운! 바람이 도와 뜻밖의 이득을 봤다. 코인 +%d", extra))
		elseif score < 0.4 and luckRoll < 0.3 and rookie == 0 then
			local loss = math.min(state.coins, days * 4)
			state.coins -= loss
			table.insert(msgs, string.format("역풍 불운.. 돛이 찢어져 수리비로 코인 -%d", loss))
		end
		if rookie > 0 and not auto then
			table.insert(msgs, string.format("【%s】 초보 선장 우대: 보상 +%d%%, 행운 확률 증가, 역풍 불운 면제", D.Voyage.ROOKIE_NAME, math.floor(rookie * 150)))
		end
		return true, table.concat(msgs, "\n")
	end

	function handlers.WaitDay(state)
		S.State.advanceDays(state, 1)
		state.morale = math.min(100, state.morale + 2)
		local w = D.Voyage.weather(state.day, state.portId)
		return true, string.format("하루를 기다렸다. 오늘 날씨: %s", w.name)
	end

	return { handlers = handlers, preview = preview, regionBlock = regionBlock, activateTrackedSchool = activateTrackedSchool,
		closeTrackedSchool = closeTrackedSchool, activateTrackedRare = activateTrackedRare, resolveCaptureEncounter = resolveCaptureEncounter }
end

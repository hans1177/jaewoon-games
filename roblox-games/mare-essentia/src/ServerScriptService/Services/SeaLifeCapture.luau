--!nonstrict
-- Server-owned second fishing/capture activity. No client-seeded rules, receipt or species.
-- The current live adapter supplies no approved catch model, encounter provider or durable
-- settlement authority. The installed action fails closed rather than treating scenery as prey.
local OFFER_SECONDS = 45
local NETWORK_GRACE = 14
local ACTIONS = table.freeze({
	begin = "SeaLifeCaptureBegin",
	step = "SeaLifeCaptureStep",
	finish = "SeaLifeCaptureFinish",
})

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function token(value)
	return type(value) == "string" and #value >= 16 and #value <= 64 and value:match("^[%w%-]+$") ~= nil
end

local function fields(payload, expected, count)
	if type(payload) ~= "table" then return false end
	local size = 0
	for key in pairs(payload) do
		if not expected[key] then return false end
		size += 1
	end
	return size == count
end

local EMPTY, NONCE = {}, { nonce = true }
local STEP = { nonce = true, helm = true, line = true, haul = true, shoot = true }

return function(D, S)
	local rules, catalog = D.SeaLifeCaptureRules, D.SeaLifeCaptureCatalog
	-- Only the exact server-owned character state from this connection can access its encounter.
	-- Neither an active voyage event nor its nonce are serialized/reissued on reconnect.
	local records = setmetatable({}, { __mode = "k" })
	local service = { handlers = {} }
	local handlers = service.handlers

	local function current(state)
		local record = records[state]
		if not record or state.voyageEvent ~= record.event or state.voyageRoute ~= record.route
			or record.event.school ~= nil or state._voyageSchool or record.event.rareObservation or record.event.nativeSeaLegend
			or state.war or state.voyageChoice or state.campaignId ~= record.campaignId or state.portId ~= record.to then return nil end
		return record
	end

	local function resolveAsset(id, host, forBird)
		if type(id) ~= "string" then return nil end
		local entry = catalog and catalog.byId[id]
		local card = D.Cards.ById[id]
		local approval = D.SeaLifeCaptureApprovals and D.SeaLifeCaptureApprovals[id]
		if not (entry and card and card.field == "Zoology" and approval and approval.cardId == id) then return nil end
		if forBird then
			if not (entry.birdEncounter and entry.birdEncounter.mode == "in_game_shot") then return nil end
		elseif entry.captureClass ~= "large" or not entry.behavior or entry.requiredLifeStage ~= "adult" then
			return nil
		end
		local key = entry.modelAssetKey or entry.candidateModelAssetKey
		local assetId = key and D.AssetIds[key]
		local digest = approval.sourceSha256
		if type(key) ~= "string" or not key:match("^Animals/[%w_%-]+$") or key == entry.ambientModelAssetKey
			or key == "Animals/discovery_whale" or key == "Animals/discovery_seagull"
			or approval.modelAssetKey ~= key or not finite(assetId) or assetId <= 0 or assetId % 1 ~= 0
			or approval.assetId ~= assetId or approval.usePermissionGranted ~= true
			or approval.nativeCaptureVerified ~= true or type(digest) ~= "string" or #digest ~= 64
			or not digest:match("^[0-9a-f]+$") or host.modelReady(key, assetId) ~= true then return nil end
		-- Only explicitly approved EXISTING market cargo. A related card or ambient asset
		-- is not approval to sell a new species, give coins or turn it into generic fish.
		local goodId = approval.goodId
		if type(goodId) ~= "string" or not D.Ports.Goods[goodId] then return nil end
		return table.freeze({
			cardId = id, key = key, assetId = assetId, goodId = goodId,
			role = entry.behavior, legendary = card.rarity == "Legendary", routeCard = entry.inSeaCards,
		})
	end

	local function hostReady(host)
		return not not (rules and catalog and host and type(host.now) == "function" and type(host.nonce) == "function"
			and type(host.seed) == "function" and type(host.modelReady) == "function"
			and type(host.resolveEncounter) == "function" and type(host.commitCatch) == "function")
	end

	-- Read-only capability for the guide. Do not ask the provider to create a
	-- voyage encounter, do not emit an offer or touch a settlement.
	function service.guideStatus(host)
		if not hostReady(host) then return "provider" end
		for cardId in D.SeaLifeCaptureApprovals or {} do
			local ok, approved = pcall(resolveAsset, cardId, host, false)
			if ok and approved then return "ready" end
		end
		return "model"
	end

	-- Only Core calls this after the existing server Sail handler has actually succeeded.
	-- No inference from a previously discovered card, destination claim or client report.
	function service.noteSail(state, host, manualVoyage)
		records[state] = nil
		if manualVoyage ~= true or not hostReady(host) then return end
		local route, event = state.voyageRoute, state.voyageEvent
		if type(route) ~= "string" or #route > 128 or type(event) ~= "table" or type(event.kind) ~= "string"
			or event.kind == "school" or event.school ~= nil or state._voyageSchool
			or not token(state.campaignId) or state.pendingBattle or state.seaBoss then return end
		local from, to = route:match("^([%w_%-]+)>([%w_%-]+)$")
		if not (from and to and from ~= to and to == state.portId and D.Ports.Ports[from] and D.Ports.Ports[to]) then return end
		local encounter = host.resolveEncounter(state, route, event)
		if type(encounter) ~= "table" or encounter.lifeStage ~= "adult" or encounter.route ~= route
			or encounter.event ~= event then return end
		local target = resolveAsset(encounter.cardId, host, false)
		local eventRecord = D.Voyage.EventRecords[event.kind]
		if not target or not (target.routeCard or (eventRecord and eventRecord.cardId == target.cardId)) then return end
		local bird = nil
		if encounter.interferingBird == true and type(host.canShoot) == "function" then
			bird = resolveAsset(encounter.birdCardId, host, true)
		end
		local now = host.now()
		if not finite(now) then return end
		records[state] = {
			event = event, route = route, to = to, campaignId = state.campaignId, target = target, birdTarget = bird,
			host = host, offerUntil = now + OFFER_SECONDS,
			-- Real Sailing provider derives this from its private server track GUID.
			-- The separately injected host seed remains for existing isolated service fixtures.
			simSeed = if finite(encounter.seed) and encounter.seed >= 0 and encounter.seed <= 2147483647 and encounter.seed % 1 == 0 then encounter.seed else nil,
		}
	end

	local function expire(record, now)
		if record.state and record.state.status == "active" and now >= record.deadline then
			record.state.status = "escaped"
		end
	end

	local function project(record, now)
		local sim = record.state
		if not sim then
			if now >= record.offerUntil then return nil end
			return { status = "offered", role = record.target.role, modelAssetKey = record.target.key,
				secondsPerTurn = rules.TickSeconds }
		end
		expire(record, now)
		return {
			nonce = record.nonce, role = sim.role, cue = if sim.status == "active" then rules.cue(sim) else nil,
			distance = sim.distance, tension = sim.tension, turn = sim.turn, maxTurns = sim.maxTurns,
			bird = sim.bird, birdSide = if sim.bird == "warning" then sim.birdSide else nil,
			shotReady = sim.status == "active" and sim.birdMode == "shot" and sim.bird == "warning" and sim.turn == sim.birdUntil,
			status = sim.status, caught = sim.caught, finished = record.finished == true,
			modelAssetKey = record.target.key, birdModelAssetKey = record.birdTarget and record.birdTarget.key,
			secondsPerTurn = rules.TickSeconds,
			retryAfter = if sim.status == "active" then math.max(0, record.nextAt - now) else nil,
		}
	end

	function service.view(state)
		local record = current(state)
		if not record or record.finished or state.pendingBattle or state.seaBoss then return nil end
		local now = record.host.now()
		if not finite(now) then return nil end
		return project(record, now)
	end

	function service.hasUnconfirmedSettlement(state)
		-- Hold ordinary/final snapshots while the canonical owner cannot distinguish an
		-- uncommitted op from a committed receipt with a lost response.
		local record = state and records[state]
		return record ~= nil and record.reservation ~= nil and not record.finished
	end

	function handlers.SeaLifeCaptureBegin(state, p)
		if not fields(p, EMPTY, 0) then return false, "잘못된 시작 요청이에요." end
		local record = current(state)
		if not record or record.finished or state.pendingBattle or state.seaBoss then
			return false, "확인된 포획 대상이 없어요."
		end
		local host = record.host
		local now = host.now()
		if not finite(now) then return false, "서버 시간을 확인하지 못했어요." end
		if record.state then return true, "", project(record, now) end -- response retry, not a new draw
		if now >= record.offerUntil or host.modelReady(record.target.key, record.target.assetId) ~= true then
			return false, "확인된 포획 대상이 없어요."
		end
		local nonce = host.nonce()
		if not token(nonce) then return false, "포획 세션을 시작하지 못했어요." end
		local bird = record.birdTarget
		local canOfferBird = bird and host.modelReady(bird.key, bird.assetId) == true
			and host.canShoot(state, bird.cardId) == true
		if not canOfferBird then record.birdTarget = nil end
		local sim = rules.new(record.target.role, if record.simSeed ~= nil then record.simSeed else host.seed(), record.target.legendary, if canOfferBird then "shot" else "off")
		if not sim then return false, "포획 세션을 시작하지 못했어요." end
		record.state, record.nonce = sim, nonce
		record.nextAt = now + rules.TickSeconds
		record.deadline = now + sim.maxTurns * rules.TickSeconds + NETWORK_GRACE
		return true, "", project(record, now)
	end

	local function authorize(state, p, allowed, count)
		if not fields(p, allowed, count) or not token(p.nonce) then return nil end
		local record = current(state)
		if not record or not record.state or record.nonce ~= p.nonce or state.pendingBattle or state.seaBoss then return nil end
		local now = record.host.now()
		if not finite(now) then return nil end
		expire(record, now)
		return record, now
	end

	function handlers.SeaLifeCaptureStep(state, p)
		local record, now = authorize(state, p, STEP, 5)
		if not record then return false, "이 항해에 유효한 포획 기록이 없어요." end
		if record.state.status ~= "active" or now < record.nextAt then
			return false, "", project(record, now)
		end
		if p.shoot == true then
			local bird = record.birdTarget
			if not bird or record.state.bird ~= "warning" or record.state.turn ~= record.state.birdUntil
				or record.host.canShoot(state, bird.cardId) ~= true then
				return false, "지금은 사격할 수 없어요.", project(record, now)
			end
		end
		local ok = rules.step(record.state, { helm = p.helm, line = p.line, haul = p.haul, shoot = p.shoot })
		if not ok then return false, "처리할 수 없는 조작이에요.", project(record, now) end
		-- One command per elapsed tick, no client clock, replay batch or catch-up burst.
		record.nextAt = now + rules.TickSeconds
		return true, "", project(record, now)
	end

	function handlers.SeaLifeCaptureFinish(state, p, _, canWrite)
		local record, now = authorize(state, p, NONCE, 1)
		if not record then return false, "이 항해에 유효한 포획 기록이 없어요." end
		if record.finished then return record.finishOk, record.finishMessage, project(record, now) end
		if record.state.status == "active" then return false, "포획이 아직 끝나지 않았어요.", project(record, now) end
		if record.state.status ~= "caught" then
			record.finished, record.finishOk, record.finishMessage = true, true, "포획 없이 끝났어요."
			return record.finishOk, record.finishMessage, project(record, now)
		end
		local target = if record.state.caught == "bird" then record.birdTarget
			elseif record.state.caught == "fish" then record.target else nil
		if record.busy or not canWrite then return false, "장부를 확인한 뒤 다시 시도해 주세요.", project(record, now) end
		if not record.reservation then
			if not target or record.host.modelReady(target.key, target.assetId) ~= true then
				return false, "포획품의 사용 기록을 확인하지 못했어요.", project(record, now)
			end
			if S.State.cargoUsed(state) + 1 > S.State.cargoCapacity(state) then
				return false, "화물칸을 비운 뒤 다시 시도해 주세요.", project(record, now)
			end
			record.reservation = table.freeze({
				opId = record.nonce, campaignId = record.campaignId, voyageRoute = record.route,
				cardId = target.cardId, kind = record.state.caught, goodId = target.goodId, quantity = 1,
			})
		end
		-- Only an installed durable, idempotent server settlement owns cargo changes.
		-- Unknown/failed writes preserve this single reservation and never return success.
		record.busy = true
		local ok, decision = pcall(record.host.commitCatch, state, record.reservation)
		record.busy = false
		if not ok or (decision ~= "committed" and decision ~= "replay" and decision ~= "rejected") then
			return false, "같은 포획 기록으로 정산을 다시 확인해 주세요.", project(record, now)
		end
		record.finished, record.finishOk = true, decision ~= "rejected"
		record.finishMessage = if record.finishOk then "포획품을 화물칸에 실었어요." else "포획품을 적재하지 않았어요."
		return record.finishOk, record.finishMessage, project(record, now)
	end

	service.actions = ACTIONS
	return service
end

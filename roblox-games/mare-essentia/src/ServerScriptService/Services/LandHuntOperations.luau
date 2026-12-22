--!nonstrict
-- Land outing + exclusive intake contract. No production host is installed here.
-- All equipment and encounter data come from a server-owned game provider.
-- This module does not add cargo, credit a player, start a capture, or open a map by itself.
local Hunt = {}
local LIFETIME = 180

local profiles = table.freeze({
	stockholm_woods = table.freeze({
		portId = "stockholm", siteId = "stockholm_woods", cardId = "zoo_elk",
		-- Match the approved Alces alces model used by the Stockholm observation, not the zoo_elk wapiti asset.
		species = "alces_alces", animalKey = "Animals/am_moose", animalId = 119371467872322,
		sceneId = "stockholm_woods_elk",
		arena = "stockholm_woods_elk_rare",
		terrainKey = "Terrain/field_stockholm_woods", terrainId = 94035123259140,
		adventure = 1, investmentLevel = 2,
		materials = table.freeze({meat = true, hide = true}),
		-- A moose is not an approved husbandry candidate. No inferred domestication.
	}),
})
Hunt.profiles = profiles

local function validId(x)
	return type(x) == "string" and #x == 36
		and x:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

local function whole(n)
	return type(n) == "number" and n >= 0 and n < 1e9 and n == math.floor(n)
end

local function assetNumber(n)
	return type(n) == "number" and n > 0 and n < 2^53 and n == math.floor(n)
end

local function timeNow(host)
	local ok, n = pcall(host.now)
	return if ok and type(n) == "number" and n >= 0 and n < math.huge then n else nil
end

local function exactHash(x)
	return type(x) == "string" and #x == 64 and x:match("^[a-f0-9]+$") ~= nil
end

local function canPlay(state, p)
	return validId(state.campaignId) and state.portId == p.portId and not state.pendingBattle
		and not (state.lastBattle and state.lastBattle.pending == true)
end

local function surveyed(state, p)
	local origin = state.cardOrigins and state.cardOrigins[p.cardId]
	return type(origin) == "table" and origin.siteId == p.siteId and origin.portId == p.portId
		and origin.method == "explore" and whole(origin.day) and origin.day <= state.day
		and state.discovered and state.discovered[p.cardId] == true
end

local function investment(D, state, p)
	local n = state.harbor and state.harbor[p.portId]
	local threshold = D.Harbor.THRESHOLDS[p.investmentLevel]
	return if whole(n) then n else 0, threshold
end

-- Same-authority destination verifier for future wildlife with an explicitly
-- approved live-specimen handoff. Not a RemoteFunction; callers pass an
-- authored profile, a server-verified capture and existing permit/report.
function Hunt.studyDestination(D, p, state, result, host)
	if type(p.husbandry) ~= "table" or result.condition ~= "live"
		or result.verifiedLiving ~= true or not state.reported or state.reported[p.cardId] ~= true
		or type(host.studyIntake) ~= "function" then return nil end
	local ok, rec = pcall(host.studyIntake, state, p, result.captureId)
	if not ok or type(rec) ~= "table" or rec.specimen ~= p.species
		or rec.portId ~= p.portId or rec.siteId ~= p.siteId or rec.cardId ~= p.cardId
		or rec.campaignId ~= state.campaignId or rec.captureId ~= result.captureId
		or rec.facility ~= p.husbandry.facility or rec.permit ~= p.husbandry.permit
		or not (D.Ports.Ports[p.portId] and rec.reportVerified == true and rec.permitActive == true
			and rec.transferCapacity == true and whole(rec.reportDay) and rec.reportDay <= state.day) then return nil end
	return rec.facility
end

-- "Leather" is already tanned and "sealskin" is a different species. Neither
-- may stand in for raw hide. New raw goods require actual authored metadata.
local function materialPlan(D, p, profile)
	if type(profile) ~= "table" or #profile == 0 or #profile > 3 then return nil end
	local out, used = {}, {}
	for key, row in profile do
		local good = type(row) == "table" and D.Ports.Goods[row.goodId]
		if not whole(key) or key < 1 or key > #profile or not good or good.resourceKind ~= "animal" or not p.materials[row.kind] or used[row.kind] or not whole(row.units)
			or row.units < 1 or row.units > 3 then return nil end
		if row.goodId == "leather" or row.goodId == "sealskin"
			or (if row.kind == "fur" then row.goodId ~= "fur" else good.huntMaterial ~= row.kind) then return nil end
		used[row.kind] = true
		table.insert(out, table.freeze({ goodId = row.goodId, kind = row.kind, units = row.units }))
	end
	return table.freeze(out)
end

local function approvalRecord(D, p)
	local rec = D.LandHuntApprovals and D.LandHuntApprovals[p.siteId]
	if type(rec) ~= "table" or rec.siteId ~= p.siteId or rec.cardId ~= p.cardId or rec.species ~= p.species
		or rec.sceneId ~= p.sceneId or rec.arenaId ~= p.arena or rec.arenaMode ~= "private_1v1"
		or rec.usePermissionGranted ~= true or rec.nativeArenaVerified ~= true
		or rec.nativeEncounterVerified ~= true or not exactHash(rec.sourceSha256)
		or not whole(rec.materialVersion) or rec.materialVersion == 0
		or rec.animalId ~= p.animalId or D.AssetIds[p.animalKey] ~= p.animalId
		or rec.terrainId ~= p.terrainId or D.AssetIds[p.terrainKey] ~= p.terrainId then return nil end
	-- Live Core supplies the generated exact-registration receipt. Pure service
	-- callers without the runtime catalog retain their explicit host contract.
	if D.AnimalRegisteredProof then
		local receipt = D.AnimalRegisteredProof[p.animalKey]
		if not receipt or receipt.assetId ~= rec.animalId or receipt.sourceSha256 ~= rec.sourceSha256
			or receipt.usePermissionGranted ~= true then return nil end
	end
	return rec
end

local function approved(D, p, host)
	if not host or type(host.now) ~= "function"
		or type(host.nativeReady) ~= "function" or type(host.openEncounter) ~= "function"
		or type(host.rareOffer) ~= "function"
		or type(host.encounterResult) ~= "function"
		or (type(host.settleOnce) ~= "function" and host.materialSettlementReady ~= true)
		or type(host.leaveEncounter) ~= "function"
		or type(host.gearReady) ~= "function" or type(host.activeGear) ~= "function" then return nil end
	local rec = approvalRecord(D, p)
	if not rec then return nil end
	local ok, native = pcall(host.nativeReady, p, rec)
	return if ok and native == true then rec else nil
end

-- A rare sighting is issued elsewhere by the authoritative regional scenario.
-- An ordinary discovery, reload, or direct action cannot roll it here.
local function rareOffer(state, p, host)
	local now = timeNow(host)
	local ok, offer = pcall(host.rareOffer, state, p)
	if not now or not ok or type(offer) ~= "table" or not validId(offer.id)
		or offer.siteId ~= p.siteId or offer.campaignId ~= state.campaignId
		or offer.sceneId ~= p.sceneId or offer.arenaId ~= p.arena or offer.day ~= state.day
		or offer.rarity ~= "rare" or offer.verified ~= true or offer.status ~= "offered"
		or type(offer.expiresAt) ~= "number" or not (offer.expiresAt > now and offer.expiresAt < math.huge) then return nil end
	return offer.id
end

local function gearFor(D, state, p, year, host)
	-- This is lane #3, not the separate gun-only bird game. No gear fallback or provision.
	local called, active = pcall(host.activeGear, state, p)
	if not called or type(active) ~= "string" then return nil end
	local primary = D.Weapons.originWeapon(state.origin, year)
	local sidearm = D.Weapons.originSidearm(state.origin, year)
	if active ~= primary.id and active ~= sidearm.id then return nil end
	local weapon = D.Weapons.get(active)
	if not weapon or weapon.id ~= active or not weapon.model then return nil end
	local key = "Relics/" .. weapon.model
	local id = D.AssetIds[key]
	if not assetNumber(id) then return nil end
	local ok, present = pcall(host.gearReady, state, p, key, id)
	return if ok and present == true then weapon.id else nil
end

-- Server-only adapter foundation. Native callbacks must be owned by the exact
-- regional scene (never by a FieldCheckpoint, prompt or client result). No
-- outcome or settlement callback is installed here; Core does not mount this host.
function Hunt.privateHost(D, stateYear, native)
	if type(stateYear) ~= "function" or type(native) ~= "table" then return nil end
	for _, name in {"now", "nonce", "ready", "sighting", "start", "close", "activeGear", "gearReady"} do
		if type(native[name]) ~= "function" then return nil end
	end
	local p = profiles.stockholm_woods
	local slots = setmetatable({}, {__mode = "k"})
	local lastClosed = setmetatable({}, {__mode = "k"})
	local hasResult = type(native.captureResult) == "function"
	local host = {now = native.now, activeGear = native.activeGear, gearReady = native.gearReady,
		materialSettlementReady = hasResult}

	local function contextMatches(state, slot)
		return slots[state] == slot and state.campaignId == slot.campaign and state.day == slot.day
			and canPlay(state, p) and not slot.cancelled
	end

	function host.nativeReady(profile, rec)
		-- Production must use the generated exact registration receipt, even
		-- though the older detached service fixtures can omit the catalog.
		return profile == p and D.AnimalRegisteredProof ~= nil
			and rec == approvalRecord(D, p) and native.ready(p, rec) == true
	end

	local function slotFor(state)
		local slot = slots[state]
		if slot and (slot.cancelled or slot.busy or slot.outing or contextMatches(state, slot)) then return slot end
		slot = {campaign = state.campaignId, day = state.day, seen = {}, ids = {}, count = 0}
		slots[state] = slot
		return slot
	end

	-- Called by the server scene upon a real rare sighting. A status read
	-- never rolls a sighting. One witness can produce at most one offer.
	function host.issueOffer(state)
		if not canPlay(state, p) or not whole(state.day) then return nil end
		local slot = slotFor(state)
		if slot.busy or slot.outing or not contextMatches(state, slot) or slot.count >= 64 then return nil end
		slot.busy = true
		local ok, offer = pcall(function()
			local now = timeNow(host)
			local rec = approvalRecord(D, p)
			if not now or not rec or not host.nativeReady(p, rec) then return nil end
			if slot.offer and slot.offer.expiresAt > now and slot.offer.sourceSha256 == rec.sourceSha256
				and slot.offer.materialVersion == rec.materialVersion then return slot.offer end
			local seen = native.sighting(state, p)
			now = timeNow(host)
			if not now or not contextMatches(state, slot) or approvalRecord(D, p) ~= rec
				or type(seen) ~= "table" or not validId(seen.id) or slot.seen[seen.id]
				or seen.verified ~= true or seen.rarity ~= "rare" or seen.campaignId ~= slot.campaign
				or seen.day ~= slot.day or seen.siteId ~= p.siteId or seen.sceneId ~= p.sceneId
				or seen.arenaId ~= p.arena or seen.species ~= p.species or seen.assetId ~= p.animalId
				or seen.sourceSha256 ~= rec.sourceSha256 or type(seen.expiresAt) ~= "number"
				or not (seen.expiresAt > now and seen.expiresAt < math.huge) then return nil end
			local id = native.nonce()
			if not validId(id) or slot.ids[id] or not contextMatches(state, slot) then return nil end
			slot.ids[id] = true
			slot.seen[seen.id] = true
			slot.count += 1
			return table.freeze({id = id, campaignId = slot.campaign, day = slot.day,
				siteId = p.siteId, sceneId = p.sceneId, arenaId = p.arena, witnessId = seen.id,
				sourceSha256 = rec.sourceSha256, materialVersion = rec.materialVersion, rarity = "rare", verified = true, status = "offered",
				expiresAt = math.min(seen.expiresAt, now + LIFETIME)})
		end)
		slot.busy = false
		if not ok or not contextMatches(state, slot) or not offer then return nil end
		slot.offer = offer
		return offer
	end

	function host.rareOffer(state, profile)
		local slot = slots[state]
		local now = timeNow(host)
		local offer = slot and slot.offer
		return if profile == p and now and offer and not slot.busy and not slot.outing
			and contextMatches(state, slot) and offer.expiresAt > now then offer else nil
	end

	local function closeOuting(state, slot, outing)
		outing.closing = true
		slot.busy = true
		local ok, closed = pcall(native.close, state, p, outing.id)
		slot.busy = false
		if not ok or closed ~= true then return false end
		if slots[state] == slot and slot.outing == outing then
			lastClosed[state] = outing.id
			slot.outing = nil
		end
		return true
	end

	function host.openEncounter(state, profile, gearId, offerId)
		local offer = host.rareOffer(state, profile)
		local slot = slots[state]
		if not offer or slot.offer ~= offer or slot.busy or offer.id ~= offerId or type(gearId) ~= "string" then return nil end
		slot.busy = true
		local ok, ack = pcall(function()
			local rec = approvalRecord(D, p)
			if not rec or offer.sourceSha256 ~= rec.sourceSha256 or offer.materialVersion ~= rec.materialVersion
				or not host.nativeReady(p, rec) then return nil end
			local year = stateYear(state)
			local level = state.careers and state.careers.adventure and state.careers.adventure.level
			local paid, threshold = investment(D, state, p)
			if not whole(level) or level < p.adventure or not surveyed(state, p) or not whole(threshold)
				or paid < threshold or not D.PortEras.isOpen(p.portId, year)
				or gearFor(D, state, p, year, host) ~= gearId then return nil end
			local id = native.nonce()
			local now = timeNow(host)
			if not now or not validId(id) or slot.ids[id] or not contextMatches(state, slot)
				or approvalRecord(D, p) ~= rec or offer.expiresAt <= now then return nil end
			-- Consume before entering the native provider. Even if it yields
			-- or throws, there is a single ID to close and no second start.
			slot.offer = nil
			slot.ids[id] = true
			slot.outing = {id = id, expiresAt = now + LIFETIME, offerId = offer.id,
				sourceSha256 = rec.sourceSha256, materialVersion = rec.materialVersion}
			local start = native.start(state, p, gearId, offer, id)
			now = timeNow(host)
			if not now or not contextMatches(state, slot) or approvalRecord(D, p) ~= rec
				or now >= slot.outing.expiresAt or type(start) ~= "table" or start.id ~= id
				or start.campaignId ~= slot.campaign or start.siteId ~= p.siteId or start.arenaId ~= p.arena
				or start.sceneId ~= p.sceneId or start.species ~= p.species or start.assetId ~= p.animalId
				or start.sourceSha256 ~= rec.sourceSha256 or start.offerId ~= offer.id or start.nativeStarted ~= true
				or start.private1v1 ~= true then return nil end
			return table.freeze({id = start.id, campaignId = start.campaignId, siteId = start.siteId,
				arenaId = start.arenaId, assetId = start.assetId, offerId = start.offerId,
				nativeStarted = start.nativeStarted, private1v1 = start.private1v1, offerConsumed = true})
		end)
		slot.busy = false
		if ok and ack then
			slot.outing.acknowledged = true
			return ack
		end
		if slot.outing then closeOuting(state, slot, slot.outing) end
		return nil
	end

	-- Only a server-owned arena callback may supply a capture. Staging or a
	-- client command is not a capture, and a callback cannot mint an outing.
	if hasResult then
		function host.encounterResult(state, id)
			local slot = slots[state]
			local outing = slot and slot.outing
			if not outing or slot.busy or outing.closing or not outing.acknowledged or outing.id ~= id then return nil end
			-- Own the result read before calling any provider. The lease probe
			-- may yield, so it participates in the same single-flight guard.
			slot.busy = true
			local function validContext(rec)
				local now = timeNow(host)
				return now ~= nil and now < outing.expiresAt and slot.outing == outing and not outing.closing
					and contextMatches(state, slot) and approvalRecord(D, p) == rec
			end
			local function currentLease()
				return type(native.isEncounterCurrent) ~= "function" or native.isEncounterCurrent(state, p, id) == true
			end
			local ok, result, cached = pcall(function()
				local rec = approvalRecord(D, p)
				if not rec or rec.sourceSha256 ~= outing.sourceSha256 or rec.materialVersion ~= outing.materialVersion
					or not validContext(rec) or not currentLease() or not validContext(rec) then return nil end
				if outing.result then return outing.result, true end
				local captured = native.captureResult(state, p, id)
				if not currentLease() or not validContext(rec) then return nil end
				return captured, false
			end)
			slot.busy = false
			if not ok then return nil end
			if cached then return result end
			if type(result) ~= "table" or result.verified ~= true or result.encounterId ~= id
				or not validId(result.captureId) or slot.ids[result.captureId]
				or result.campaignId ~= slot.campaign or result.siteId ~= p.siteId or result.sceneId ~= p.sceneId
				or result.arenaId ~= p.arena or result.offerId ~= outing.offerId or result.species ~= p.species
				or result.assetId ~= p.animalId or result.sourceSha256 ~= outing.sourceSha256
				or result.materialVersion ~= outing.materialVersion
				or (result.condition ~= "live" and result.condition ~= "secured") then return nil end
			slot.ids[result.captureId] = true
			outing.result = table.freeze({verified = true, encounterId = id, captureId = result.captureId,
				campaignId = slot.campaign, siteId = p.siteId, arenaId = p.arena, offerId = outing.offerId,
				species = p.species, assetId = p.animalId, condition = result.condition})
			return outing.result
		end
	end

	function host.leaveEncounter(state, id)
		local slot = slots[state]
		local outing = slot and slot.outing
		if outing then
			return not slot.busy and outing.id == id and closeOuting(state, slot, outing)
		end
		-- The outer operation may acknowledge an expired outing after the
		-- host already cleaned it. Never close or acknowledge a newer outing.
		return type(id) == "string" and lastClosed[state] == id
	end

	-- Only the server owner calls this on departure or timeout. A failed
	-- close deliberately retains the reservation so a retry can reconcile it.
	function host.cleanup(state, departing)
		local slot = slots[state]
		if not slot then
			if departing == true then slots[state] = {cancelled = true} end
			return true
		end
		if departing == true then slot.cancelled = true end
		if slot.busy then return false end
		local now = timeNow(host)
		if slot.outing then
			if slot.outing.closing or not contextMatches(state, slot) or (now and now >= slot.outing.expiresAt) then
				return closeOuting(state, slot, slot.outing)
			end
			return false
		end
		-- Keep a weak-key tombstone for this disconnected owner state so late
		-- scene callbacks cannot issue new offers. A new login has a new state.
		if not slot.cancelled and not contextMatches(state, slot) then slots[state] = nil end
		return true
	end

	return table.freeze(host)
end

-- Optional construction for a trusted Stockholm scene owner. Staged assets
-- are inputs to that authority, never a readiness or private-start receipt.
-- A future trusted caller supplies ActionArena.stageStockholmHunt from the
-- server composition root; the detached host never resolves Roblox globals.
function Hunt.stockholmStagedHost(D, stateYear, native, ownerForState, stageStockholmHunt)
	if type(ownerForState) ~= "function" or type(stageStockholmHunt) ~= "function" or type(native) ~= "table"
		or type(native.start) ~= "function" or type(native.close) ~= "function" then return nil end
	local adapted = table.clone(native)
	local prepared = setmetatable({}, {__mode = "k"})

	local function stageCurrent(state, lease)
		if not lease or prepared[state] ~= lease or lease.sceneClosed then return false end
		local ok, current = pcall(lease.stage.isCurrent)
		return ok and current == true
	end

	function adapted.start(state, profile, gearId, offer, id)
		if prepared[state] then return nil end
		local stage = stageStockholmHunt(ownerForState(state), id)
		if type(stage) ~= "table" or type(stage.clear) ~= "function" then return nil end
		local lease = {id = id, stage = stage}
		prepared[state] = lease
		if not stageCurrent(state, lease) then return nil end
		-- Only the real scene owner's return can satisfy privateHost, and only
		-- while the same staged Roblox asset pair is still owned by this outing.
		lease.sceneInvoked = true
		local started = native.start(state, profile, gearId, offer, id, stage)
		return if stageCurrent(state, lease) then started else nil
	end

	function adapted.isEncounterCurrent(state, profile, id)
		local lease = prepared[state]
		return lease ~= nil and lease.id == id and stageCurrent(state, lease)
	end

	if type(native.captureResult) == "function" then
		function adapted.captureResult(state, profile, id)
			local lease = prepared[state]
			if not lease or lease.id ~= id or not stageCurrent(state, lease) then return nil end
			local result = native.captureResult(state, profile, id, lease.stage)
			return if stageCurrent(state, lease) then result else nil
		end
	end

	function adapted.close(state, profile, id)
		local lease = prepared[state]
		if not lease then return true end
		if lease.id ~= id then return false end
		-- Keep the reservation after a failed/uncertain close so a later
		-- retry can reconcile it; never free a different encounter's lease.
		if not lease.sceneClosed then
			if lease.sceneInvoked and native.close(state, profile, id) ~= true then return false end
			lease.sceneClosed = true
		end
		if lease.stage.clear() ~= true then return false end
		prepared[state] = nil
		return true
	end

	return Hunt.privateHost(D, stateYear, adapted)
end

local function exactResult(result, entry)
	return type(result) == "table" and result.verified == true and result.encounterId == entry.id
		and validId(result.captureId) and result.campaignId == entry.campaign and result.siteId == entry.profile.siteId
		and result.species == entry.profile.species and result.assetId == entry.assetId
		and result.arenaId == entry.profile.arena and result.offerId == entry.offerId
		and (result.condition == "live" or result.condition == "secured")
end

local function confirms(result, plan)
	if type(result) ~= "table" or result.durable ~= true or result.campaignId ~= plan.campaignId
		or result.captureId ~= plan.captureId or result.encounterId ~= plan.encounterId
		or result.portId ~= plan.portId or result.siteId ~= plan.siteId or result.arenaId ~= plan.arenaId
		or result.offerId ~= plan.offerId
		or result.disposition ~= plan.disposition or result.studyFacility ~= plan.studyFacility then return false end
	if not plan.goods then return result.goods == nil end
	if type(result.goods) ~= "table" or #result.goods ~= #plan.goods then return false end
	for i, expected in plan.goods do
		local got = result.goods[i]
		if type(got) ~= "table" or got.goodId ~= expected.goodId or got.kind ~= expected.kind or got.units ~= expected.units then return false end
	end
	return true
end

local function inputShape(payload)
	if type(payload) ~= "table" then return false end
	local verb = payload.verb
	if verb ~= "choose" and verb ~= "leave" and verb ~= "materials" and verb ~= "study" then return false end
	if verb == "choose" then
		if type(payload.siteId) ~= "string" or #payload.siteId > 60 or not validId(payload.offerId) then return false end
	elseif not validId(payload.id) then
		return false
	end
	for k in payload do
		if k ~= "verb" and k ~= (if verb == "choose" then "siteId" else "id")
			and not (verb == "choose" and k == "offerId") then return false end
	end
	return true
end

function Hunt.new(D, stateYear)
	local api = {profiles = profiles}
	local entries = setmetatable({}, {__mode = "k"})
	local calls = setmetatable({}, {__mode = "k"})
	local usedOffers = setmetatable({}, {__mode = "k"})
	local function usedToday(state)
		local bucket = usedOffers[state]
		if bucket and bucket.campaign == state.campaignId and bucket.day == state.day then return bucket end
		return nil
	end

	function api.view(state, siteId, host)
		local p = profiles[siteId]
		if not p or state.portId ~= p.portId then return nil end
		local level = state.careers and state.careers.adventure and state.careers.adventure.level
		local paid, threshold = investment(D, state, p)
		local year = stateYear(state)
		local row = { siteId = p.siteId, cardId = p.cardId, invested = paid, threshold = threshold }
		local siteValid = false
		for _, s in D.Sites.Sites do
			if s.id == p.siteId and s.portId == p.portId and table.find(s.pool, p.cardId) then siteValid = true; break end
		end
		if not (siteValid and D.Ports.Ports[p.portId] and D.Cards.ById[p.cardId]
			and D.Cards.ById[p.cardId].field == "Zoology" and D.PortEras.isOpen(p.portId, year)) then return nil end
		local proof = approved(D,p,host)
		if not proof then row.status = "native_pending"; return row end
		local goods = materialPlan(D,p,proof.materials)
		if not goods and not (p.husbandry and type(host.studyIntake) == "function") then
			row.status = "destination_pending"; return row
		end
		-- Preview only. The exact approved bundle is not awarded until a durable encounter receipt.
		row.materialGoods = goods
		if type(level) ~= "number" or level < p.adventure or not surveyed(state,p) then
			row.status = "discover"; return row
		end
		if not whole(threshold) or paid < threshold then row.status = "invest"; return row end
		if not canPlay(state,p) then row.status = "busy"; return row end
		local id = rareOffer(state,p,host)
		local used = usedToday(state)
		if id and used and (used.ids[id] or used.count >= 64) then id = nil end
		row.status = if id then "offer" else "no_rare_offer"
		row.offerId = id
		return row
	end

	-- Canonical view of an active outing. Only the server provider may certify a result.
	function api.active(state, host)
		local e = entries[state]
		if not e or not e.profile or not canPlay(state, e.profile) or e.campaign ~= state.campaignId then return nil end
		local row = {id = e.id, siteId = e.profile.siteId, status = "active", expiresAt = e.expires}
		if e.plan then row.status = "settlement_pending"; row.disposition = e.plan.disposition; return row end
		local proof = approved(D, e.profile, host)
		local now = proof and timeNow(host)
		if not now or now >= e.expires or state.day ~= e.day then row.status = "expired"; return row end
		local ok, result = pcall(host.encounterResult, state, e.id)
		if ok and exactResult(result, e) then
			row.status = "result"
			local materialGoods = materialPlan(D, e.profile, proof.materials)
			row.materials = materialGoods ~= nil
			row.materialGoods = materialGoods
			row.study = Hunt.studyDestination(D, e.profile, state, result, host) ~= nil
		end
		return row
	end

	local function input(state, payload, host)
		if not inputShape(payload) then return false, "BAD_INPUT" end
		local e = entries[state]
		if payload.verb == "choose" then
			local p = profiles[payload.siteId]
			local ready = p and api.view(state, p.siteId, host)
			if not ready or ready.status ~= "offer" or ready.offerId ~= payload.offerId then
				return false, if ready and ready.status ~= "offer" then ready.status else "NO_RARE_OFFER"
			end
			local now = timeNow(host)
			if not now then return false, "BAD_CLOCK" end
			if e and (e.working or e.plan or now < e.expires) then return false, "OUTING_ACTIVE" end
			if e then
				e.working = true
				local ok, closed = pcall(host.leaveEncounter, state, e.id)
				e.working = false
				if not ok or closed ~= true then return false, "OUTING_ACTIVE" end
				entries[state] = nil
			end
			local proof = approved(D,p,host)
			local gearId = proof and gearFor(D,state,p,stateYear(state),host)
			if not gearId then return false, "GEAR_PENDING" end
			local campaign, day = state.campaignId, state.day
			local reserved = { working = true }
			entries[state] = reserved
			local ok, encounter = pcall(host.openEncounter, state, p, gearId, payload.offerId)
			if not ok or type(encounter) ~= "table" or not validId(encounter.id) or not canPlay(state,p)
				or encounter.siteId ~= p.siteId or encounter.assetId ~= proof.animalId
				or encounter.campaignId ~= campaign or state.campaignId ~= campaign or state.day ~= day
				or encounter.nativeStarted ~= true
				or encounter.arenaId ~= p.arena or encounter.offerId ~= payload.offerId or encounter.private1v1 ~= true
				or encounter.offerConsumed ~= true then
				if entries[state] == reserved then entries[state] = nil end
				return false, "NO_NATIVE_ENCOUNTER"
			end
			local used = usedToday(state) or {campaign = campaign, day = day, ids = {}, count = 0}
			used.ids[payload.offerId] = true
			used.count += 1
			usedOffers[state] = used
			entries[state] = { id = encounter.id, profile = p, campaign = campaign, day = day,
				expires = now + LIFETIME, assetId = proof.animalId, materialVersion = proof.materialVersion,
				offerId = payload.offerId }
			return true, {id = encounter.id}
		end

		if not e or e.working or e.id ~= payload.id or not canPlay(state,e.profile) or e.campaign ~= state.campaignId then
			return false, "NO_OUTING"
		end
		local p = e.profile
		if payload.verb == "leave" then
			if e.plan then return false, "SETTLEMENT_PENDING" end
			if not host or type(host.leaveEncounter) ~= "function" then return false, "OUTING_ACTIVE" end
			e.working = true
			local ok, closed = pcall(host.leaveEncounter, state, e.id)
			e.working = false
			if not ok or closed ~= true then return false, "OUTING_ACTIVE" end
			entries[state] = nil
			return true, "LEFT"
		end
		if not host or type(host.settleOnce) ~= "function" then return false, "SETTLEMENT_PENDING" end
		if e.plan and payload.verb ~= e.plan.disposition then return false, "DISPOSITION_LOCKED" end
		if not e.plan then
			e.working = true
			local proof = approved(D,p,host)
			local now = timeNow(host)
			if not proof or proof.animalId ~= e.assetId or proof.materialVersion ~= e.materialVersion
				or state.day ~= e.day or not now or now >= e.expires then
				e.working = false; return false, "OUTING_STALE"
			end
			local readOk, result = pcall(host.encounterResult, state, e.id)
			now = timeNow(host)
			if not readOk or not exactResult(result,e) or not canPlay(state,p) or e.campaign ~= state.campaignId
				or state.day ~= e.day or not now or now >= e.expires then
				e.working = false; return false, "NO_CAPTURE_PROOF"
			end
			local goods = if payload.verb == "materials" then materialPlan(D,p,proof.materials) else nil
			local facility = if payload.verb == "study" then Hunt.studyDestination(D,p,state,result,host) else nil
			if (not goods and not facility) or not canPlay(state,p) or state.day ~= e.day then
				e.working = false; return false, "DESTINATION_PENDING"
			end
			e.plan = table.freeze({ captureId = result.captureId, encounterId = e.id, campaignId = e.campaign,
				portId = p.portId, siteId = p.siteId, cardId = p.cardId, species = p.species,
				arenaId = p.arena, offerId = e.offerId,
				disposition = payload.verb, condition = result.condition, goods = goods, studyFacility = facility })
		end
		-- If a save acknowledgement is lost, the verified provider must reconcile the
		-- same immutable receipt; it must not apply a second bundle or other choice.
		e.working = true
		local ok, result = pcall(host.settleOnce, state, e.plan)
		e.working = false
		if not ok or not confirms(result, e.plan) then return false, "SETTLEMENT_PENDING" end
		entries[state] = nil
		-- A durable receipt is final even if scene teardown needs a retry. The
		-- private host retains a closing lease for its owner cleanup to retry.
		pcall(host.leaveEncounter, state, e.id)
		return true, {captureId = result.captureId, disposition = result.disposition}
	end

	-- Lifecycle cleanup is separate from settlement. Never cancel an already
	-- selected material bundle merely because an acknowledgement or scene was lost.
	function api.cleanup(state,host,departing)
		if type(host)~="table" or type(host.cleanup)~="function" or calls[state] then return false end
		local entry=entries[state]
		if entry and entry.working then return false end
		if entry and entry.plan and departing~=true then return false end
		if departing~=true and entry and entry.profile and canPlay(state,entry.profile)
			and entry.day==state.day and entry.campaign==state.campaignId then
			local now=timeNow(host)
			if now and now<entry.expires then return false end
		end
		calls[state]=true
		local ok,closed=pcall(host.cleanup,state,departing==true)
		calls[state]=nil
		if not ok or closed~=true then return false end
		if entries[state]==entry and (not entry or not entry.plan) then entries[state]=nil end
		if departing==true then usedOffers[state]=nil end
		return true
	end

	function api.input(state, payload, host)
		if calls[state] then return false, "OUTING_BUSY" end
		calls[state] = true -- One canonical port/session mutation at a time, including yielding providers.
		local ok, accepted, result = pcall(input, state, payload, host)
		calls[state] = nil
		if not ok then return false, "PROVIDER_PENDING" end
		return accepted, result
	end

	return api
end

return Hunt

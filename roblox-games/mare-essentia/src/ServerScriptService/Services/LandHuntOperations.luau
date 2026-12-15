--!nonstrict
-- Land outing + exclusive intake contract. No production host is installed here.
-- All equipment and encounter data come from a server-owned game provider.
-- This module does not add cargo, credit a player, start a capture, or open a map by itself.
local Hunt = {}
local BOW_ID = "bow"
local LIFETIME = 180

local profiles = table.freeze({
	stockholm_woods = table.freeze({
		portId = "stockholm", siteId = "stockholm_woods", cardId = "zoo_elk",
		species = "alces_alces", animalKey = "Animals/zoo_elk", sceneId = "stockholm_woods_elk",
		terrainKey = "Terrain/field_stockholm_woods", terrainId = 140008174830480,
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

local function approved(D, p, host)
	local rec = D.LandHuntApprovals and D.LandHuntApprovals[p.siteId]
	if type(rec) ~= "table" or not host or type(host.now) ~= "function"
		or type(host.nativeReady) ~= "function" or type(host.openEncounter) ~= "function"
		or type(host.encounterResult) ~= "function" or type(host.settleOnce) ~= "function"
		or type(host.leaveEncounter) ~= "function"
		or type(host.gearReady) ~= "function" or type(host.activeGear) ~= "function"
		or rec.siteId ~= p.siteId or rec.cardId ~= p.cardId or rec.species ~= p.species
		or rec.sceneId ~= p.sceneId or rec.usePermissionGranted ~= true
		or rec.nativeEncounterVerified ~= true or not exactHash(rec.sourceSha256)
		or not whole(rec.materialVersion) or rec.materialVersion == 0
		or D.AssetIds[p.animalKey] ~= rec.animalId or not assetNumber(rec.animalId)
		or rec.terrainId ~= p.terrainId or D.AssetIds[p.terrainKey] ~= p.terrainId then return nil end
	local ok, native = pcall(host.nativeReady, p, rec)
	return if ok and native == true then rec else nil
end

local function gearFor(D, state, p, year, host)
	local called, active = pcall(host.activeGear, state, p)
	local weapon = if called and type(active) == "string" then D.Weapons.get(active) else nil
	local primary = D.Weapons.originWeapon(state.origin, year)
	local sidearm = D.Weapons.originSidearm(state.origin, year)
	-- Crossbow shares an old family label; require the exact game ID instead.
	local allowed = active == "flintlock_musket" or active == "gun" or active == "bow"
	local function ready(item)
		if not item or not item.model or (item.id == "bow" and item.model ~= "weapon-bow") then return nil end
		local key = "Relics/" .. item.model
		local id = D.AssetIds[key]
		if not assetNumber(id) then return nil end
		local ok, present = pcall(host.gearReady, state, p, key, id)
		return if ok and present == true then item.id else nil
	end
	if allowed and weapon and weapon.id == active and (active == primary.id or active == sidearm.id) then
		local chosen = ready(weapon)
		if chosen then return chosen end
	end
	return ready(D.Weapons.get(BOW_ID)) -- outing-only and never owned/granted
end

local function exactResult(result, entry)
	return type(result) == "table" and result.verified == true and result.encounterId == entry.id
		and validId(result.captureId) and result.campaignId == entry.campaign and result.siteId == entry.profile.siteId
		and result.species == entry.profile.species and result.assetId == entry.assetId
		and (result.condition == "live" or result.condition == "secured")
end

local function confirms(result, plan)
	if type(result) ~= "table" or result.durable ~= true or result.campaignId ~= plan.campaignId
		or result.captureId ~= plan.captureId or result.encounterId ~= plan.encounterId
		or result.portId ~= plan.portId or result.siteId ~= plan.siteId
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
		if type(payload.siteId) ~= "string" or #payload.siteId > 60 then return false end
	elseif not validId(payload.id) then
		return false
	end
	for k in payload do
		if k ~= "verb" and k ~= (if verb == "choose" then "siteId" else "id") then return false end
	end
	return true
end

function Hunt.new(D, stateYear)
	local api = {}
	local entries = setmetatable({}, {__mode = "k"})
	local calls = setmetatable({}, {__mode = "k"})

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
		if type(level) ~= "number" or level < p.adventure or not surveyed(state,p) then
			row.status = "discover"; return row
		end
		if not whole(threshold) or paid < threshold then row.status = "invest"; return row end
		if not canPlay(state,p) then row.status = "busy"; return row end
		row.status = "ready"
		return row
	end

	local function input(state, payload, host)
		if not inputShape(payload) then return false, "BAD_INPUT" end
		local e = entries[state]
		if payload.verb == "choose" then
			local p = profiles[payload.siteId]
			local ready = p and api.view(state, p.siteId, host)
			if not ready or ready.status ~= "ready" then return false, if ready then ready.status else "BAD_SITE" end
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
			local reserved = { working = true }
			entries[state] = reserved
			local ok, encounter = pcall(host.openEncounter, state, p, gearId)
			if not ok or type(encounter) ~= "table" or not validId(encounter.id) or not canPlay(state,p)
				or encounter.siteId ~= p.siteId or encounter.assetId ~= proof.animalId
				or encounter.campaignId ~= state.campaignId or encounter.nativeStarted ~= true then
				if entries[state] == reserved then entries[state] = nil end
				return false, "NO_NATIVE_ENCOUNTER"
			end
			entries[state] = { id = encounter.id, profile = p, campaign = state.campaignId, day = state.day,
				expires = now + LIFETIME, assetId = proof.animalId, materialVersion = proof.materialVersion }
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
				disposition = payload.verb, condition = result.condition, goods = goods, studyFacility = facility })
		end
		-- If a save acknowledgement is lost, the verified provider must reconcile the
		-- same immutable receipt; it must not apply a second bundle or other choice.
		e.working = true
		local ok, result = pcall(host.settleOnce, state, e.plan)
		e.working = false
		if not ok or not confirms(result, e.plan) then return false, "SETTLEMENT_PENDING" end
		entries[state] = nil
		return true, {captureId = result.captureId, disposition = result.disposition}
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

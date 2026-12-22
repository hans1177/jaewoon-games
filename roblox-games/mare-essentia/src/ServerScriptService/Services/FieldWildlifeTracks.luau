--!nonstrict
-- Optional land signs. Discovery and ordinary exploration retain their existing
-- authority. Registration for scenery, ownership and shape alone do not
-- approve a dedicated wildlife encounter.
local LIFETIME = 100
-- These are existing game site/card pairs, not a claim of wild-animal
-- occurrence at a precise real location. Small scout and apex are distinct.
-- No profile can appear without its own separately verified provider proof.
local profiles = table.freeze({
	gothenburg_beaver_lake=table.freeze({siteId="gothenburg_beaver_lake",portId="gothenburg",cardId="zoo_beaver",sceneId="beaver_lake_scout",tier="scout",signs=table.freeze({"shore_tracks","water_ripple"})}),
	bergen_kelp_coast = table.freeze({
		siteId = "bergen_kelp_coast", portId = "bergen", cardId = "zoo_arctic_fox",
		sceneId = "arctic_fox_shore_scout", tier = "scout",
		signs = table.freeze({ "small_paw_marks", "coastal_shadow" }),
	}),
	calcutta_delta = table.freeze({
		siteId = "calcutta_delta", portId = "calcutta", cardId = "zoo_bengal_tiger",
		sceneId = "bengal_tiger_territory", tier = "apex",
		signs = table.freeze({ "broad_paw_marks", "shifting_reeds" }),
	}),
})

local function finite(n)
	return type(n) == "number" and n == n and n >= 0 and n < math.huge
end

local function timestamp(ctx)
	if not ctx or type(ctx.now) ~= "function" then return nil end
	local ok, now = pcall(ctx.now)
	return if ok and finite(now) then now else nil
end

local function validId(id)
	return type(id) == "string" and #id == 36
		and tostring(id):match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

return function(D)
	local W = { profiles = profiles }
	local active = setmetatable({}, { __mode = "k" })

	local function supported(profile, ctx)
		local host = ctx and ctx.fieldWildlife
		if type(host) ~= "table" or type(host.approvals) ~= "table"
			or type(host.issueId) ~= "function" or type(host.ready) ~= "function" then return nil end
		local proof = host.approvals[profile.siteId]
		if type(proof) ~= "table" or proof.siteId ~= profile.siteId or proof.cardId ~= profile.cardId
			or proof.sceneId ~= profile.sceneId or proof.usePermissionGranted ~= true
			or proof.nativeEncounterVerified ~= true or type(proof.sourceSha256) ~= "string"
			or #proof.sourceSha256 ~= 64 or not string.match(tostring(proof.sourceSha256), "^[0-9a-f]+$") then return nil end

		-- Both exact canonical assets must be verified, not a nearby species,
		-- livestock visual, old discovery actor or generic forest fallback.
		local animalKey, terrainKey = "Animals/" .. profile.cardId, "Terrain/field_" .. profile.siteId
		local animal, terrain = D.AssetIds and D.AssetIds[animalKey], D.AssetIds and D.AssetIds[terrainKey]
		if not finite(animal) or animal == 0 or animal % 1 ~= 0 or animal ~= proof.assetId
			or not finite(terrain) or terrain == 0 or terrain % 1 ~= 0 or terrain ~= proof.terrainAssetId then return nil end
		-- This is a read-only native/provider check, never a launch or payment.
		if D.AnimalRegisteredProof then
			local receipt = D.AnimalRegisteredProof[animalKey]
			if not receipt or receipt.assetId ~= animal or receipt.sourceSha256 ~= proof.sourceSha256
				or receipt.usePermissionGranted ~= true then return nil end
		end
		local ok, ready = pcall(host.ready, profile.siteId, profile.sceneId, animalKey, animal, terrainKey, terrain)
		return if ok and ready == true then host else nil
	end

	local function surveyProof(state, profile)
		local origin = state.cardOrigins and state.cardOrigins[profile.cardId]
		local card = D.Cards.ById[profile.cardId]
		if not origin or not card or card.field ~= "Zoology" or not state.discovered
			or state.discovered[profile.cardId] ~= true or origin.method ~= "explore"
			or origin.siteId ~= profile.siteId or origin.portId ~= profile.portId
			or origin.day ~= state.day or state.portId ~= profile.portId then return nil end
		return origin
	end

	local function current(state, now)
		local record = active[state]
		if not record or not now or now < record.since or now >= record.untilTime
			or state.campaignId ~= record.campaignId or state.day ~= record.day
			or state.pendingBattle or state.war or surveyProof(state, record.profile) ~= record.origin then return nil end
		return record
	end

	local function public(record)
		if not record then return nil end
		local row = record.profile
		return {
			id = record.id, phase = record.phase, siteId = row.siteId, tier = row.tier, expiresAt = record.untilTime,
			signs = if record.phase == "offer" then table.clone(row.signs) else nil,
			sceneId = if record.phase == "selected" then row.sceneId else nil,
		}
	end

	-- Only Discovery calls this after a *new* canonical site observation grants
	-- the existing Zoology card. A preview, visited port or raw field signal
	-- is not evidence that the player has discovered the clue.
	function W.recordDiscovery(state, site, cardId, ctx)
		local profile = profiles[site.id]
		if not profile or site.portId ~= profile.portId or profile.cardId ~= cardId
			or not table.find(site.pool, cardId) or type(state.campaignId) ~= "string" or state.campaignId == ""
			or state.pendingBattle or state.war then return end
		local now, origin = timestamp(ctx), surveyProof(state, profile)
		if not now or not origin or current(state, now) then return end
		local host = supported(profile, ctx)
		if not host then return end
		local ok, id = pcall(host.issueId)
		if not ok or not validId(id) then return end
		active[state] = {
			id = id, profile = profile, origin = origin, phase = "offer",
			day = state.day, campaignId = state.campaignId, since = now, untilTime = now + LIFETIME,
		}
	end

	function W.view(state, ctx)
		local record = current(state, timestamp(ctx))
		return if record and (record.phase == "offer" or record.phase == "selected") and supported(record.profile, ctx) then public(record) else nil
	end

	function W.decide(state, payload, ctx)
		if type(payload) ~= "table" or not validId(payload.id)
			or (payload.action ~= "choose" and payload.action ~= "pass") then return false, "유효한 지상 흔적이 없어요." end
		for key in payload do
			if key ~= "id" and key ~= "action" then return false, "잘못된 지상 요청이에요." end
		end
		local record = current(state, timestamp(ctx))
		if not record or payload.id ~= record.id then return false, "현재 현장에서 확인한 흔적이 아니에요." end
		if payload.action == "pass" and (record.phase == "offer" or record.phase == "passed") then
			record.phase = "passed"
			return true, "", public(record)
		end
		if payload.action ~= "choose" or record.phase == "passed" or not supported(record.profile, ctx) then
			return false, "이 현장의 참여 조건이 열리지 않았어요."
		end
		-- A choice only issues the same scoped entry receipt; it never grants
		-- equipment, wins, experience, a new clue or loot. No chase is started.
		record.phase = "selected"
		return true, "", public(record)
	end

	return W
end

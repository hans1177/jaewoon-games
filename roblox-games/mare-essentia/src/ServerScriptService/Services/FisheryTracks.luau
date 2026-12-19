--!nonstrict
-- Optional organized fishing receipt, bound to a single successful real manual
-- voyage. Existing fishing/capture/observation handlers remain reward owners.
local LIFETIME, LEAD_DELAY, SECOND_DELAY = 150, 2.5, 1.2
local signals = table.freeze({
	zoo_sperm_whale = table.freeze({ first = "spout", second = "spout_ripple" }),
	zoo_orca = table.freeze({ first = "fin", second = "fin_pair" }),
	zoo_squid_giant = table.freeze({ first = "shadow", second = "shadow_turn" }),
})

local function clock(ctx)
	if not ctx or type(ctx.now) ~= "function" then return nil end
	local ok, now = pcall(ctx.now)
	if ok and type(now) == "number" and now == now and now >= 0 and now < math.huge then return now end
	return nil
end

local function idOK(id)
	return type(id) == "string" and #id == 36
		and string.match(tostring(id), "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

return function(D, S)
	local T = {}
	local active = setmetatable({}, { __mode = "k" })

	local function rareGuideStatus(state, ctx, portId)
		local rules = D.RareSeaObservation
		if not rules or not D.AssetIds or type(ctx.rareSeaModelReady) ~= "function" then return "model" end
		local models = {}
		for id, approval in rules.approvals do
			local profile = signals[id] and rules.profile(id)
			local assetId = profile and D.AssetIds[profile.assetKey]
			if assetId then
				local ok, available = pcall(ctx.rareSeaModelReady, profile.assetKey, assetId)
				if ok and rules.canOffer(approval, assetId, available == true) then models[id] = true end
			end
		end
		if not next(models) then return "model" end
		local year = S.State.year(state)
		for to in D.Ports.Ports do
			if to ~= portId and D.PortEras.isOpen(to, year) then
				for _, id in rules.pool(portId, to) or {} do
					if models[id] then return "ready" end
				end
			end
		end
		return "route"
	end

	-- Guide capability is not a receipt or a spawn forecast. It says only what
	-- this port can attempt on a later voluntary manual voyage.
	function T.guide(state, ctx, portId)
		local fishery = S.Harbor.fishery(state, portId)
		if not fishery or (not fishery.basicOpen and not fishery.open) or not ctx or portId ~= state.portId then return fishery end
		local schoolReady = false
		if type(ctx.fisherySchoolReady) == "function" then
			local ok, ready = pcall(ctx.fisherySchoolReady)
			schoolReady = ok and ready == true
		end
		local capture = S.SeaLifeCapture
		fishery.activities = {
			shoal = if schoolReady then "ready" else "model",
			capture = if not fishery.open then "development" elseif capture and capture.guideStatus then capture.guideStatus(ctx.seaLifeCapture) else "provider",
			rare = if not fishery.open then "development" else rareGuideStatus(state, ctx, portId),
		}
		return fishery
	end

	function T.prepare(state, p, ctx, portId)
		if p.fisheryTracks ~= true or p.fishSchool ~= true then return nil end -- opt-in only
		local plan = { origin = portId, open = false, basic = p.basicFishery == true }
		if not S.Harbor or type(S.Harbor.fishery) ~= "function" or type(ctx.fisheryTrackId) ~= "function"
			or state.portId ~= portId or type(state.campaignId) ~= "string"
			or state.pendingBattle or state.war then return plan end
		local ok, fishery = pcall(S.Harbor.fishery, state, portId)
		if not ok or type(fishery) ~= "table" or fishery.portId ~= portId or (fishery.basicOpen ~= true and fishery.open ~= true) then return plan end
		local issued, id = pcall(ctx.fisheryTrackId)
		if not issued or not idOK(id) then return plan end
		plan.open, plan.id, plan.advanced = true, id, fishery.open == true and p.basicFishery ~= true
		return plan
	end

	local function current(state)
		local rec = active[state]
		if not rec or state.voyageEvent ~= rec.event or state.voyageRoute ~= rec.route
			or state.campaignId ~= rec.campaign or state.portId ~= rec.to then return nil end
		return rec
	end

	local function clearRoute(state, merchantChoice)
		return state.pendingBattle == nil and state.seaBoss == nil and state.war == nil
			and ((merchantChoice == nil and state.voyageChoice == nil) or (merchantChoice ~= nil
				and state.voyageChoice == merchantChoice and merchantChoice.kind == "merchant"))
	end

	local function put(rec, cue)
		if rec.state ~= "search" or #rec.cues >= 2 or rec.cuesById[cue.id] then return end
		table.insert(rec.cues, cue)
		rec.cuesById[cue.id] = cue
	end

	function T.beginVoyage(state, plan, ctx, schoolSide, rare)
		active[state] = nil -- only called after a new successful Sail
		if not plan then return end
		local now = clock(ctx)
		local route = state.voyageRoute
		local from, to
		if type(route) == "string" then from, to = route:match("^([%w_%-]+)>([%w_%-]+)$") end
		-- Only the explicit basic shoal can coexist with the exact original safe merchant choice.
		-- Do not open rare/ordinary capture or allow a changed choice, blockade, war or battle.
		local merchantChoice = if plan.basic and (schoolSide == -1 or schoolSide == 1)
			and state.voyageChoice and state.voyageChoice.kind == "merchant" then state.voyageChoice else nil
		local open = plan.open == true and now ~= nil and clearRoute(state, merchantChoice) and from == plan.origin
			and to == state.portId and state.voyageEvent ~= nil and type(state.campaignId) == "string"
		local rec = { id = plan.id, event = state.voyageEvent, route = route, campaign = state.campaignId, to = state.portId,
			ctx = ctx, advanced = plan.advanced == true, merchantChoice = merchantChoice, state = if open then "search" else "closed", at = now,
			expires = if now then now + LIFETIME else 0, cues = {}, cuesById = {} }
		active[state] = rec -- opted-in closed receipt suppresses native auto-entry too
		if not open then S.Sailing.closeTrackedSchool(state); return end
		if schoolSide == -1 or schoolSide == 1 then
			put(rec, { id = "shoal", kind = "shoal", side = schoolSide, signal = "split" })
		end
		local signal = rec.advanced and rare and signals[rare.cardId]
		if signal and (rare.side == -1 or rare.side == 1) then
			put(rec, { id = "rare", kind = "rare", side = rare.side, signal = signal.first,
				signal2 = signal.second, hintSide = if rare.lookout == true then rare.side else nil })
		end
	end

	function T.allowOrdinaryPreparation(state)
		local rec = current(state)
		return active[state] == nil or (rec ~= nil and rec.advanced and rec.state == "search")
	end

	local function ordinaryEntry(state, ctx)
		local service = S.SeaLifeCapture
		local offer = service and service.view(state)
		local host = ctx and ctx.seaLifeCapture
		local key = offer and offer.modelAssetKey
		local id = key and D.AssetIds and D.AssetIds[key]
		if not (offer and offer.status == "offered" and type(key) == "string" and type(id) == "number"
			and host and type(host.modelReady) == "function") then return nil end
		local ok, available = pcall(host.modelReady, key, id)
		return if ok and available == true then offer else nil
	end

	function T.includeOrdinary(state, ctx)
		local rec = current(state)
		if not rec or not rec.advanced or rec.state ~= "search" or not ordinaryEntry(state, ctx) then return end
		local side = if string.byte(rec.id, 1) % 2 == 0 then -1 else 1
		put(rec, { id = "capture", kind = "ordinary", side = side, signal = "v_wake" })
	end

	function T.allowsOrdinary(state)
		if active[state] == nil then return true end -- existing unrequested voyage
		local rec = current(state)
		return rec ~= nil and rec.state == "selected" and rec.selected == "capture"
	end

	local function project(rec)
		if not rec or #rec.cues == 0 then return nil end
		local cues = {}
		for _, v in rec.cues do
			local phase = if v.foundAt then "found" elseif v.firstAt then "second" else "first"
			table.insert(cues, {
				id = v.id, kind = v.kind, side = v.side, signal = v.signal, phase = phase,
				discovered = v.foundAt ~= nil, closed = v.closed == true,
				signal2 = if phase == "second" then v.signal2 else nil,
				hintSide = if phase == "second" then v.hintSide else nil,
			})
		end
		return { id = rec.id, status = rec.state, expiresAt = rec.expires, cues = cues }
	end

	function T.view(state)
		local rec = current(state)
		local now = rec and clock(rec.ctx)
		return if now and now < rec.expires then project(rec) else nil
	end

	function T.input(state, payload, ctx)
		if type(payload) ~= "table" or not idOK(payload.id)
			or (payload.action ~= "discover" and payload.action ~= "choose" and payload.action ~= "skip") then
			return false, "유효한 조업 흔적이 없어요."
		end
		local action = payload.action
		if (action == "skip" and payload.cueId ~= nil) or (action ~= "skip" and type(payload.cueId) ~= "string") then
			return false, "선택한 조업 흔적을 확인하지 못했어요."
		end
		for key in payload do
			if key ~= "id" and key ~= "action" and key ~= "cueId" then return false, "잘못된 조업 요청이에요." end
		end
		local rec, now = current(state), clock(ctx)
		if not rec or not now or rec.id ~= payload.id or not clearRoute(state, rec.merchantChoice) or not rec.at or now < rec.at then
			return false, "이 항로에 유효한 조업 흔적이 없어요."
		end
		if rec.state == "selected" then
			if action == "choose" and payload.cueId == rec.selected and now < rec.expires then
				return true, "", project(rec), rec.entry -- acknowledgement retry, never rearm
			end
			return false, "이미 조업 대상을 골랐어요.", project(rec)
		end
		if rec.state == "skipped" and action == "skip" then return true, "", project(rec) end
		if rec.state ~= "search" then return false, "진행 중인 추적이 없어요.", project(rec) end
		if action == "skip" or now >= rec.expires then
			rec.state = "skipped"
			local gained = S.Sailing.closeTrackedSchool(state) -- only legacy passive voyage fallback; voluntary livelihood requires net retrieval
			return action == "skip", if action == "skip" then "" else "조업 흔적을 놓쳤어요.", project(rec), nil, gained > 0
		end
		local cue = rec.cuesById[payload.cueId]
		if not cue or cue.closed then return false, "이미 사라진 조업 흔적이에요.", project(rec) end
		if action == "discover" then
			if cue.foundAt then return true, "", project(rec) end
			if now < rec.at + LEAD_DELAY then return false, "조금 더 가까이 흔적을 따라가요.", project(rec) end
			if cue.signal2 then
				if not cue.firstAt then cue.firstAt = now; return true, "", project(rec) end
				if now < cue.firstAt + SECOND_DELAY then return false, "다음 징후를 살펴봐요.", project(rec) end
			end
			cue.foundAt = now
			return true, "", project(rec)
		end
		if not cue.foundAt then return false, "흔적을 먼저 발견해야 해요.", project(rec) end

		local entry
		if cue.kind == "shoal" then
			local school = S.Sailing.activateTrackedSchool(state, ctx, now, rec.advanced)
			if school then entry = { kind = "shoal", school = school } end
		elseif cue.kind == "rare" then
			local rare = S.Sailing.activateTrackedRare(state, ctx, now)
			if rare then entry = { kind = "rare", rareObservation = rare } end
		elseif cue.kind == "ordinary" then
			local offer = ordinaryEntry(state, ctx)
			if offer then entry = { kind = "ordinary", seaLifeCapture = offer } end
		end
		if not entry then cue.closed = true; return false, "대상이 사라져 원래 항로를 이어가요.", project(rec) end
		rec.state, rec.selected, rec.entry = "selected", cue.id, entry
		return true, "", project(rec), entry
	end

	return T
end

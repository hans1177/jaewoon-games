--!nonstrict
-- Server-owned encounter roll for experienced manual fishing voyages.
-- Uses the existing server-issued FisheryTracks GUID, not the discovery/world RNG.
-- Never grants a card, cargo, model approval or encounter on its own.
local M = {}
local function finite(x) return type(x) == "number" and x == x and math.abs(x) < math.huge end
local function guid(x)
	return type(x) == "string" and #x == 36 and x:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

function M.safeEvent(state, event)
	return type(event) == "table" and state.voyageEvent == event
		and (event.kind == "none" or event.kind == "calm")
		and type(event.all) == "table" and #event.all == 1 and event.all[1] == event.kind
		and not event.school and not event.fisherySchool and not event.rareObservation and not event.nativeSeaLegend
		and not state._voyageSchool and not state.pendingBattle and not state.seaBoss and not state.war and not state.voyageChoice
end

function M.select(D, S, state, host, payload, pursuit, from, to, days, departureDay, freshCard, trackedRare)
	-- No approvals means no roll and no model checks. The existing manual navigation
	-- and discovery outcomes remain exactly as they were.
	if not D.SeaLifeCaptureApprovals or not next(D.SeaLifeCaptureApprovals) then return nil end
	if not (type(payload) == "table" and payload.fishSchool == true and payload.fisheryTracks == true
		and payload.basicFishery ~= true and payload.rareSeaObservation ~= true and payload.storyQuestId == nil
		and type(pursuit) == "table" and pursuit.open == true and pursuit.advanced == true and not pursuit.basic
		and guid(pursuit.id) and not trackedRare and guid(state.campaignId)
		and from and to and from.id ~= to.id and pursuit.origin == from.id and state.portId == to.id
		and state.voyageRoute == from.id .. ">" .. to.id and M.safeEvent(state, state.voyageEvent)
		and finite(days) and days > 0 and finite(departureDay)
		and finite(from.lat) and finite(from.lon) and finite(to.lat) and finite(to.lon)
		and D.RoomClock and type(D.RoomClock.hash01) == "function" and D.SeaCards and type(D.SeaCards.contains) == "function"
		and S.SeaLifeCaptureReceipts and type(host) == "table" and type(host.modelReady) == "function") then return nil end
	if not D.Ports or not D.Ports.Ports or D.Ports.Ports[from.id] ~= from or D.Ports.Ports[to.id] ~= to then return nil end

	-- Same midpoint/antimeridian definition as SeaCards.roll, but never use discovered
	-- to suppress legitimate repeat encounters or alter the existing discovery call.
	local lat, lon = (from.lat + to.lat) / 2, (from.lon + to.lon) / 2
	if math.abs(from.lon - to.lon) > 180 then
		lon = (from.lon + to.lon + 360) / 2
		if lon > 180 then lon -= 360 end
	end
	local pool, seen, fresh = {}, {}, nil
	for _, row in D.SeaCards.Rows do
		if type(row.id) ~= "string" or seen[row.id] or not row.box or not D.SeaCards.contains(row.box, lat, lon)
			or (row.event ~= nil and row.event ~= state.voyageEvent.kind) or not finite(row.chance) or row.chance <= 0 or row.chance > 1 then continue end
		local approval = S.SeaLifeCaptureReceipts.approved(D, row.id)
		if not approval then continue end
		local ok, ready = pcall(host.modelReady, approval.modelAssetKey, approval.assetId)
		if not ok or ready ~= true then continue end
		seen[row.id] = true
		local entry = {cardId=row.id, chance=row.chance, lifeStage=approval.lifeStage}
		table.insert(pool, entry)
		if row.id == freshCard then fresh = entry end
	end
	if #pool == 0 then return nil end
	table.sort(pool, function(a,b) return a.cardId < b.cardId end)
	local key = state.campaignId .. ":" .. pursuit.id .. ":" .. state.voyageRoute
	local function roll(tag)
		return D.RoomClock.hash01(117701, "sea_capture:" .. tag .. ":" .. key, departureDay)
	end
	local selected, mode = fresh, "fresh"
	if not selected then
		local pick, chance = roll("species"), roll("encounter")
		if not finite(pick) or pick < 0 or pick >= 1 or not finite(chance) or chance < 0 or chance >= 1 then return nil end
		selected, mode = pool[math.floor(pick * #pool) + 1], "repeat"
		local scale = if days >= 10 then 1.5 elseif days >= 5 then 1 else 0.6
		if chance >= math.min(1, selected.chance * scale) then return nil end
	end
	local sim = roll("simulation")
	if not finite(sim) or sim < 0 or sim >= 1 then return nil end
	return {cardId=selected.cardId, lifeStage=selected.lifeStage, mode=mode, seed=math.floor(sim * 2147483647)}
end
return table.freeze(M)

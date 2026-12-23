--!nonstrict
-- Read-only links for the local activity menus. Quest, Discovery, Battle and Cardbook
-- still own all conditions, battle sessions, story progress and rewards.
local M = {}

function M.using(D, S)
	local Q, card = D.Quests, D.Quests.CardAcquisition
	local byPort, regionalWar, special = {}, {}, {}
	local function put(map, key, q)
		if not key then return end
		local list = map[key] or {}
		map[key] = list
		table.insert(list, q)
	end
	local function authoredPort(q)
		if q.portId then return q.portId end
		-- A chapter's port-less battle remains available from the journal wherever
		-- its original handler permits it; the local list uses its last named scene.
		local previous = q
		for _ = 1, 16 do
			local nextQuest = previous.after and Q.ById[previous.after]
			if not nextQuest or not q.chapter or nextQuest.chapter ~= q.chapter then return end
			if nextQuest.portId then return nextQuest.portId end
			previous = nextQuest
		end
		return nil
	end
	for _, q in Q.Quests do
		if q.kind == "win" or q.kind == "war_clear" or q.kind == "duel_leader" then
			if q.kind == "war_clear" and not q.warId and q.regionId then put(regionalWar, q.regionId, q)
			elseif not q.cardAcquisitionRegion then put(byPort, authoredPort(q), q) end
		end
	end
	for _, route in card.Challenges or {} do
		if route.hunt then table.insert(special, route) end
	end
	local function order(a,b)
		if a.main ~= b.main then return a.main end
		if a.active ~= b.active then return a.active end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end
	return function(state, view)
		local out = { explore = {}, naval = {}, fleet = {}, cards = {} }
		local seen = {}
		local function add(mode,q,data)
			if not q or seen[mode..":"..q.id] or state.quests.done[q.id] or q.cardAcquisitionPaused then return end
			seen[mode..":"..q.id]=true
			data.id,data.name=q.id,q.name
			data.main=q.chapter~=nil or q.strand=="main"
			data.active=state.quests.active[q.id]~=nil
			table.insert(out[mode],data)
		end
		for _, site in view.sites or {} do
			if site.portId ~= state.portId then continue end
			local rescue=site.storyWarRescue
			if rescue and not rescue.locked and not rescue.recordReady then
				add("explore",Q.ById[rescue.questId],{siteId=site.id,warRescue=true})
			end
			local localQuest = site.fieldStory
			local inquiry=site.storyInquiry
			if inquiry and not inquiry.locked and not inquiry.recordReady then
				add("explore",Q.ById[inquiry.questId],{siteId=site.id})
			end
			if site.unlocked and site.left > 0 and localQuest and (not inquiry or inquiry.questId~=localQuest.questId)
				and table.find(site.observableCards or {},localQuest.cardId) then
				local q=Q.ById[localQuest.questId]
				if q and S.Quest.visible(state,q) then add("explore",q,{siteId=site.id}) end
			end
			for id, gate in site.cardAcquisitions or {} do
				if not gate.locked then
					local route=card.ByQuest[id]
					add("explore",Q.ById[id],{siteId=site.id,acquisition=true,region=route and (route.displayRegion or route.region)})
				end
			end
			if site.courtSurvey and not site.courtSurvey.locked then
				add("explore",Q.ById[site.courtSurvey.id],{siteId=site.id,court=true})
			end
		end

		local deckReady = view.cardbook and not view.cardbook.duelId
		local navalReady = not state.pendingBattle and not state.war and view.ship
		local huntsReady = navalReady and view.ship.hull >= view.ship.maxHull * 0.30
		local availableWars, regionWars = {}, {}
		if navalReady then
			for _, op in view.wars or {} do
				if op.atPort and not op.blocked then
					availableWars[op.id] = op
					if op.region and not op.questOnly and not regionWars[op.region] then regionWars[op.region]=op end
				end
			end
		end
		for _, q in byPort[state.portId] or {} do
			if q.kind=="win" and huntsReady and S.Quest.readyForAction(state,q,"hunt") then
				add("naval",q,{})
			elseif q.kind=="war_clear" and availableWars[q.warId] and S.Quest.readyForAction(state,q,"war") then
				add("fleet",q,{opId=q.warId})
			elseif q.kind=="duel_leader" and deckReady then
				local leader=D.BoardingCards.Leaders[q.leaderId]
				local faction=q.duelFaction or (leader and leader.faction)
				if leader and faction and faction~="lost" and D.BoardingCards.Factions[faction] and S.Quest.readyForAction(state,q,"duel") then
					add("cards",q,{})
				end
			end
		end
		if deckReady then
			for id in state.quests.active do
				local q=Q.ById[id]
				if q and q.cardAcquisitionRegion and q.kind=="duel_leader" and S.Quest.visible(state,q) then
					local foe=Q.Kit.duelFoe(D,state,id)
					local route=card.ByQuest[id]
					if foe and foe.faction~="lost" then add("cards",q,{region=route and (route.displayRegion or route.region)}) end
				end
			end
		end
		for region, op in regionWars do
			for _, q in regionalWar[region] or {} do
				if S.Quest.readyForAction(state,q,"war") then add("fleet",q,{opId=op.id}) end
			end
		end
		if huntsReady then
			for _, route in special do
				if S.Quest.cardNavalRoute(state,route.id,route.hunt) then
					add("naval",Q.ById[route.id],{hunt=route.hunt,region=route.displayRegion or route.region})
				end
			end
		end
		for _, rows in out do table.sort(rows,order) end
		return out
	end
end

return M

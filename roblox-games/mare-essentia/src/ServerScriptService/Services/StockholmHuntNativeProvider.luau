--!nonstrict
-- Server-only glue for the exact Stockholm native scene owner. The abstract
-- preview's success cannot certify a capture; the independent native owner
-- must supply the exact registered-scene proof and durable sighting.
local Hunt=require(script.Parent.LandHuntOperations)
local M={}
function M.build(D,stateYear,ownerForState,stageFactory,deps)
	if type(deps)~="table" or type(ownerForState)~="function" then return nil end
	for _,key in {"now","nonce","sceneReady","sighting","captureProof","activeGear","gearReady"} do
		if type(deps[key])~="function" then return nil end
	end
	local runs=setmetatable({}, {__mode="k"})
	local function approval(profile)
		local rec=D.LandHuntApprovals and D.LandHuntApprovals[profile.siteId]
		local receipt=D.AnimalRegisteredProof and D.AnimalRegisteredProof[profile.animalKey]
		if not rec or not receipt or rec.usePermissionGranted~=true or rec.nativeArenaVerified~=true or rec.nativeEncounterVerified~=true
			or rec.siteId~=profile.siteId or rec.cardId~=profile.cardId or rec.species~=profile.species
			or rec.sceneId~=profile.sceneId or rec.arenaId~=profile.arena or rec.arenaMode~="private_1v1"
			or rec.animalId~=profile.animalId or rec.terrainId~=profile.terrainId or receipt.assetId~=rec.animalId
			or receipt.sourceSha256~=rec.sourceSha256 or receipt.usePermissionGranted~=true then return nil end
		return rec
	end
	local native={now=deps.now,nonce=deps.nonce,sighting=deps.sighting,activeGear=deps.activeGear,gearReady=deps.gearReady}
	function native.ready(profile,rec)
		return rec~=nil and approval(profile)==rec and deps.sceneReady(profile,rec)==true
	end
	function native.start(state,profile,gear,offer,id,stage)
		local rec=approval(profile)
		local owner=ownerForState(state)
		if not owner or runs[state] or not rec or not native.ready(profile,rec) or offer.sourceSha256~=rec.sourceSha256
			or type(stage.presentVerified)~="function" or stage.isCurrent()~=true then return nil end
		if stage.presentVerified(owner,id,rec)~=true or stage.isCurrent()~=true then return nil end
		runs[state]={id=id,owner=owner,stage=stage,rec=rec,offerId=offer.id,campaign=state.campaignId,day=state.day}
		return {id=id,campaignId=state.campaignId,siteId=profile.siteId,arenaId=profile.arena,sceneId=profile.sceneId,
			species=profile.species,assetId=profile.animalId,sourceSha256=rec.sourceSha256,offerId=offer.id,nativeStarted=true,private1v1=true}
	end
	function native.captureResult(state,profile,id,stage)
		local run=runs[state]
		if not run or run.id~=id or run.stage~=stage or run.owner~=ownerForState(state)
			or run.campaign~=state.campaignId or run.day~=state.day or approval(profile)~=run.rec
			or stage.isCurrent()~=true or type(stage.playSucceeded)~="function" or stage.playSucceeded(run.owner,id)~=true then return nil end
		-- Independently verified capture proof must originate in the actual approved
		-- native arena. An abstract minigame, proximity prompt or client success
		-- cannot supply it; without this callback's real proof there is no reward.
		local proof=deps.captureProof(state,profile,id,stage)
		if type(proof)~="table" or proof.verified~=true or proof.encounterId~=id or proof.campaignId~=run.campaign
			or proof.siteId~=profile.siteId or proof.sceneId~=profile.sceneId or proof.arenaId~=profile.arena
			or proof.offerId~=run.offerId or proof.species~=profile.species or proof.assetId~=profile.animalId
			or proof.sourceSha256~=run.rec.sourceSha256 or proof.materialVersion~=run.rec.materialVersion
			or stage.isCurrent()~=true or approval(profile)~=run.rec then return nil end
		return proof
	end
	function native.close(state,profile,id)
		local run=runs[state]
		if not run then return true end
		if run.id~=id then return false end
		runs[state]=nil
		return true -- the staged host clears the exact owned scene lease.
	end
	return Hunt.stockholmStagedHost(D,stateYear,native,ownerForState,stageFactory)
end
return table.freeze(M)

--!nonstrict
-- In-game Studio diagnostics. All inputs come from one actually active port.
-- This classifier neither opens scenes nor treats missing evidence as success.
local D={}

function D.result(status,code,evidence)
	return {status=status,code=code,evidence=evidence or {}}
end

local function parse(report,label)
	if type(report)~="string" then return nil end
	local header, body=report:match("^([^\n]+)\n(.*)$")
	if not header then header=report end
	if header:sub(1,#label+1)~=label.." " then return nil end
	local values={}
	for k,v in header:gmatch("(%a[%w_]*)=(%d+)") do values[k]=tonumber(v) end
	return values,body
end

function D.inventory(report,decode,scope)
	local v,body=parse(report,"PORT_INVENTORY")
	local meta=body and decode(body)
	if not v or type(meta)~="table" or type(meta.facilities)~="table" or type(meta.mountedObservation)~="table"
		or v.residents==nil or v.buildings==nil or v.empty==nil then
		local failed=D.result("FAIL","inventory_probe_invalid")
		return failed,failed
	end

	local m=meta.mountedObservation
	local _,required=report:match("outfit=(%d+)/(%d+)")
	required=tonumber(required) or 0
	local outfitEvidence={residents=v.residents,required=required,lodHidden=v.lodHidden or 0,missing=v.missing or 0,
		meshMounts=m.visible or 0,verifiedResidents=m.residents or 0,claimedResidents=m.expectedVisibleResidents or 0,
		bootPairs=m.shoePairs or 0,hair=m.hairResidents or 0,garments=m.garmentResidents or 0,
		bootMarkers=v.boots or 0,hairMarkers=v.hair or 0,fitQuality="manual_review"}
	local fitFailed,invalidWearable=0,0
	for code,n in meta.outfitMissing or {} do
		if type(code)=="string" and code:sub(1,10)=="fit_failed" then fitFailed+=n
		elseif code=="invisible" or code=="no_bone" or code=="bad_source"
			or (type(code)=="string" and code:sub(1,6)=="parts_") then invalidWearable+=n end
	end
	outfitEvidence.fitErrors=fitFailed
	outfitEvidence.invalidWearables=invalidWearable
	local outfit
	if v.residents==0 then outfit=D.result("NOT_RUN","no_resident_models",outfitEvidence)
	elseif fitFailed>0 or invalidWearable>0 then outfit=D.result("FAIL","wearable_fit_or_geometry_error",outfitEvidence)
	elseif outfitEvidence.verifiedResidents < outfitEvidence.claimedResidents then
		outfit=D.result(if meta.loaderSettled then "FAIL" else "PENDING","mounted_geometry_not_observed",outfitEvidence)
	elseif outfitEvidence.missing>0 then
		outfit=D.result("PENDING","expected_slots_unconfirmed",outfitEvidence)
	elseif required==0 or outfitEvidence.verifiedResidents==0 then outfit=D.result("NOT_RUN","wearables_not_exercised",outfitEvidence)
	elseif outfitEvidence.lodHidden>0 or (v.unlisted or 0)>0 or outfitEvidence.verifiedResidents<v.residents or outfitEvidence.garments<v.residents then
		outfit=D.result("PENDING","limited_by_lod_or_roster",outfitEvidence)
	else outfit=D.result("PASS","mounted_geometry_observed",outfitEvidence) end

	-- Only unconditional buildings and optional slots actually requested by this
	-- active renderer can fail. Nominal level-based guesses cannot create a row.
	local expected={trade=true,board=true,codex=true}
	for key in scope.expected or {} do expected[key]=true end
	local wanted,found=0,0
	local hard,pending={},{}
	local readable={}
	for key in expected do wanted+=1 end
	for _,row in meta.facilities do
		local key,status=row[1],row[2]
		if type(key)~="string" or not expected[key] or readable[key] then continue end
		readable[key]=status
		found+=1
		if status=="missing_entry" or status=="missing_exterior" or status=="yard_frame_only" then
			table.insert(hard,key..":"..status)
		elseif status=="registered_not_replicated" then
			table.insert(if meta.loaderSettled then hard else pending,key..":"..status)
		elseif status=="registered_pending" or status=="unregistered_original" or status=="template_loaded_not_placed" or status=="older_original" then
			table.insert(pending,key..":"..status)
		elseif status~="original" and status~="existing_fallback" and status~="era_excluded" then
			-- An optional scene gate differing from the old census level does
			-- not prove a broken building; preserve it as unconfirmed.
			table.insert(pending,key..":not_confirmed")
		end
	end
	table.sort(hard); table.sort(pending)
	local f=meta.namedFeatures or {}
	local buildingEvidence={models=v.buildings,empty=v.empty,checkedSlots=found,expectedSlots=wanted,
		originals=v.originals or 0,roof=f.roof or 0,window=f.window or 0,door=f.door or 0,
		surface=f.surface or 0,colorMap=f.colorMap or 0,materialVariant=f.materialVariant or 0,
		builderAudit=scope.builderAudit,failures=hard,pending=pending,geometryQuality="manual_review"}
	if type(scope.builderAudit)=="string" and scope.builderAudit:sub(1,4)=="FAIL" then
		return outfit,D.result("FAIL","scene_overlap_probe_error",buildingEvidence)
	elseif v.buildings==0 then return outfit,D.result("NOT_RUN","no_building_models",buildingEvidence)
	elseif v.empty>0 or #hard>0 then return outfit,D.result("FAIL","missing_building_geometry_or_entry",buildingEvidence)
	elseif #pending>0 or found<wanted or scope.registeredLandmarkPending then
		return outfit,D.result("PENDING","building_sources_unconfirmed",buildingEvidence)
	elseif buildingEvidence.roof==0 or buildingEvidence.window==0 or buildingEvidence.door==0 then
		return outfit,D.result("PENDING","opaque_or_unobserved_building_features",buildingEvidence)
	end
	return outfit,D.result("PASS","structures_and_entries_observed",buildingEvidence)
end

function D.motion(report,decode)
	local v,body=parse(report,"PORT_MOTION")
	if not v then return D.result("FAIL","motion_probe_invalid") end
	if v.sampledPairs==nil then return D.result("NOT_RUN","no_pose_pairs") end
	local evidence={pairs=v.sampledPairs,gait=v.gait or 0,turn=v.turn or 0,work=v.job or 0,idle=v.idle or 0,
		noRig=v.noRig or 0,replaced=v.replaced or 0,stalled=v.stalled or 0,drift=v.drift or 0,unexercised=v.notExercised or 0,
		rigidSlots=v.rigidFollow or 0,layeredSlots=v.wrapLayerSlots or 0,coverage="passive_window_only"}
	if body and type(decode)=="function" then
		local ok,meta=pcall(decode,body)
		if ok and type(meta)=="table" and meta.wearEvidenceScope=="RIGID_ATTACHMENT_MOTION_ONLY" and type(meta.rigidAssetObservations)=="table" then
			evidence.rigidAssetObservations=meta.rigidAssetObservations
			evidence.rigidAssetObservationCount=meta.rigidAssetObservationCount
			evidence.wearEvidenceScope=meta.wearEvidenceScope
		end
	end
	if evidence.replaced>0 then return D.result("PENDING","resident_roster_changed",evidence) end
	if evidence.noRig>0 or evidence.stalled>0 or evidence.drift>0 then return D.result("FAIL","rig_motion_or_attachment_error",evidence) end
	if evidence.pairs==0 or evidence.gait+evidence.turn+evidence.work+evidence.idle==0 then
		return D.result("NOT_RUN","no_motion_observed",evidence)
	end
	if evidence.gait==0 or evidence.unexercised>0 then return D.result("PENDING","partial_motion_coverage",evidence) end
	return D.result("PASS","gait_sample_observed",evidence)
end

return D

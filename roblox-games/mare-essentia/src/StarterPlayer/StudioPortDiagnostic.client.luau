--!nonstrict
-- Opt-in observer for ordinary Studio Play. Does not drive visits or gameplay.
if not game:GetService("RunService"):IsStudio() then return end

local Workspace=game:GetService("Workspace")
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local HttpService=game:GetService("HttpService")
local ENABLE="MareStudioPortDiagnostics"
local TARGET="MareStudioPortDiagnosticsPort"
local VERBOSE="MareStudioPortDiagnosticsVerbose"

local current,readout,lastWarning=nil,nil,{}
local viewSignals={}
local generation=0
local busy,rerun=false,false
local firstDone=false
local watchedAssetSettlement,watchedFacilityRefresh=false,false
local diagnostic,checks,assetIds,ports

local function enabled()
	return Workspace:GetAttribute(ENABLE)==true
end
local function modules()
	if diagnostic then return true end
	local shared=ReplicatedStorage:WaitForChild("Shared",8)
	if not shared or not enabled() then return false end
	local api=assert(shared:WaitForChild("StudioPortDiagnostic",4),"studio_classifier_missing")
	local real=assert(shared:WaitForChild("DevChecks",4),"studio_probe_missing")
	local knownAssets=assert(shared:WaitForChild("AssetIds",4),"studio_asset_index_missing")
	local knownPorts=assert(shared:WaitForChild("Ports",4),"studio_port_index_missing")
	if not enabled() then return false end
	local classifier=require(api)
	checks=require(real)
	assetIds=require(knownAssets)
	ports=require(knownPorts).Ports
	diagnostic=classifier -- publish only the fully prepared bridge
	return true
end
local function panel()
	if readout and readout.Parent then return readout end
	local player=Players.LocalPlayer
	local objects=player and (player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui",4))
	if not objects then return nil end
	readout=Instance.new("Folder")
	readout.Name="MareStudioPortDiagnostics"
	readout:SetAttribute("Scope","local Studio player; loaded port only")
	readout.Parent=objects
	return readout
end
local function note(status,reason)
	local p=panel()
	if p then
		p:SetAttribute("State",status);p:SetAttribute("Reason",reason)
	end
end
local function publish(slot,port,key,result)
	slot:SetAttribute(key,result.status)
	slot:SetAttribute(key.."Reason",result.code)
	slot:SetAttribute(key.."Evidence",HttpService:JSONEncode(result.evidence))
	local warningKey=port..":"..key
	if result.status=="FAIL" and lastWarning[warningKey]~=result.code then
		warn(("[Mare Studio] %s %s: %s"):format(port,key,result.code))
		lastWarning[warningKey]=result.code
	elseif result.status=="PASS" then
		lastWarning[warningKey]=nil
	end
	if Workspace:GetAttribute(VERBOSE)==true then
		print(("[Mare Studio] %s %s: %s (%s)"):format(port,key,result.status,result.code))
	end
end
local function stable(f,port,ticket)
	return enabled() and ticket==generation and current==f and f.Parent==Workspace
		and f:GetAttribute("PortSceneActive")==true and f:GetAttribute("CityPortVisualIdentity")==port
end
local function targetPort()
	local v=Workspace:GetAttribute(TARGET)
	return if type(v)=="string" and v~="" then v else nil
end
local function request()
	if not enabled() then return end
	if busy then rerun=true;return end
	local scene=current
	if not scene or scene:GetAttribute("PortSceneActive")~=true then note("NOT_RUN","no_active_port");return end
	local port=scene:GetAttribute("CityPortVisualIdentity")
	if type(port)~="string" or port=="" then note("NOT_RUN","missing_port_identity");return end
	local target=targetPort()
	if target and target~=port then note("NOT_RUN","waiting_for_selected_port");return end
	if type(scene:GetAttribute("BuildMaxSpanMs"))~="number" then
		note("PENDING","waiting_for_native_build_completion");return
	end
	local ticket=generation
	busy=true
	task.spawn(function()
		local ok,reason=pcall(function()
			if not modules() then return end
			if not stable(scene,port,ticket) then return end
			if not ports[port] then note("NOT_RUN","unknown_port_identity");return end
			local p=panel()
			if not p then return end
			local slot=p:FindFirstChild(port)
			if not slot then
				slot=Instance.new("Folder");slot.Name=port;slot.Parent=p
			end
			local level=scene:GetAttribute("CitySourceLevel") or scene:GetAttribute("CityDevelopmentTier")
			if type(level)~="number" or level<1 then
				local r=diagnostic.result("NOT_RUN","missing_real_development_level")
				for _,key in {"Outfits","Buildings","Motion"} do publish(slot,port,key,r) end
				note("NOT_RUN","missing_real_development_level")
				return
			end
			p:SetAttribute("LastObservedPort",port)
			slot:SetAttribute("Development",level)
			note("PENDING","native_sample_in_progress")
			local pending=diagnostic.result("PENDING","native_sample_in_progress")
			for _,key in {"Outfits","Buildings","Motion"} do publish(slot,port,key,pending) end
			-- Let the actual renderer link late child models; never call a scene
			-- builder, clock modifier, asset loader, remote, or interaction.
			task.wait(0.55)
			if not stable(scene,port,ticket) then
				local skipped=diagnostic.result("NOT_RUN","scene_replaced_before_sample")
				if slot.Parent then for _,key in {"Outfits","Buildings","Motion"} do publish(slot,port,key,skipped) end end
				return
			end
			local expected={}
			local prefix="CityPortExpectedFacility_"
			for name,value in scene:GetAttributes() do
				if name:sub(1,#prefix)==prefix and type(value)=="string" and value~="" then expected[name:sub(#prefix+1)]=true end
			end
			local landmark=scene:GetAttribute("CityPortMissingLandmark")
			local invOk,outfits,buildings=pcall(function()
				local census=checks.portInventory(port,level,"studio_passive",true)
				return diagnostic.inventory(census,function(data) return HttpService:JSONDecode(data) end,{
					expected=expected,builderAudit=scene:GetAttribute("PropOverlapAudit"),
					registeredLandmarkPending=type(landmark)=="string" and assetIds["Town/"..landmark]~=nil,
				})
			end)
			if not invOk then outfits=diagnostic.result("FAIL","inventory_probe_error");buildings=outfits end
			publish(slot,port,"Outfits",outfits);publish(slot,port,"Buildings",buildings)
			local motionOk,observed=pcall(checks.portMotion,port,true)
			if not stable(scene,port,ticket) then
				if slot.Parent then publish(slot,port,"Motion",diagnostic.result("NOT_RUN","scene_replaced_during_sample")) end
				return
			end
			local motion=if motionOk then diagnostic.motion(observed,function(data) return HttpService:JSONDecode(data) end) else diagnostic.result("FAIL","motion_probe_error")
			publish(slot,port,"Motion",motion)
			firstDone=true
			note("COMPLETE","sample_finished_read_each_subsystem")
		end)
		busy=false
		if not ok and enabled() and ticket==generation then
			warn("[Mare Studio] diagnostic setup error: "..tostring(reason):sub(1,120))
			note("FAIL","diagnostic_setup_error")
		end
		if rerun then rerun=false;request() end
	end)
end

local function watchCurrent()
	local f=Workspace:FindFirstChild("PortScene")
	if f~=current then
		for _,c in viewSignals do c:Disconnect() end
		table.clear(viewSignals)
		current,generation,firstDone,watchedAssetSettlement,watchedFacilityRefresh=f,generation+1,false,false,false
		if f then
			for _,key in {"PortSceneActive","CityPortVisualIdentity","BuildMaxSpanMs"} do
				table.insert(viewSignals,f:GetAttributeChangedSignal(key):Connect(function()
					if not firstDone then request() end
				end))
			end
			table.insert(viewSignals,f.AttributeChanged:Connect(function(key)
				local prefix="CityPortAppliedFacility_"
				if firstDone and not watchedFacilityRefresh and key:sub(1,#prefix)==prefix and f:GetAttribute(key) then
					watchedFacilityRefresh=true
					request() -- only a genuine newly applied model
				end
			end))
		end
	end
	if not firstDone then request() end
end

Workspace.ChildAdded:Connect(function(child) if child.Name=="PortScene" and enabled() then watchCurrent() end end)
Workspace.ChildRemoved:Connect(function(child) if child==current and enabled() then watchCurrent() end end)
Workspace:GetAttributeChangedSignal(ENABLE):Connect(function()
	generation+=1; firstDone,watchedAssetSettlement,watchedFacilityRefresh=false,false,false
	if enabled() then watchCurrent()
	else
		if readout then readout:Destroy();readout=nil end
		table.clear(lastWarning)
	end
end)
Workspace:GetAttributeChangedSignal(TARGET):Connect(function()
	if enabled() then generation+=1;firstDone,watchedAssetSettlement,watchedFacilityRefresh=false,false,false;watchCurrent() end
end)
ReplicatedStorage:GetAttributeChangedSignal("MareAssetsSettled"):Connect(function()
	if enabled() and current and not watchedAssetSettlement and ReplicatedStorage:GetAttribute("MareAssetsSettled")==true then
		watchedAssetSettlement=true
		request() -- one bounded re-observation, never marks an unloaded asset as passed
	end
end)
if enabled() then watchCurrent() end

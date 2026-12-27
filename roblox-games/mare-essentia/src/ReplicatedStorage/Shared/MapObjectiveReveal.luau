--!nonstrict
-- Client presentation only: one brief look at an anchored objective in a newly entered map.
-- No progress, combat, scene generation, input ownership beyond the cue, or server calls.
local M={}

function M.using(api)
	local world,V,C,E=api.workspace,api.Vector3,api.CFrame,api.Enum
	local function tell(option,text,duration)
		if option.message then pcall(option.message,text,duration) end
	end

	local function play(option)
		local scene,target,camera=option.scene,option.target,option.camera
		if not scene or not scene.Parent or scene:GetAttribute("MapObjectiveEntryShown") then return false end
		local title=if type(option.title)=="string" and #option.title>0 then option.title else nil
		if not title then return false end
		scene:SetAttribute("MapObjectiveEntryShown",true)
		-- Unavailable/reduced motion/capture keeps the actual goal in text, not an invented camera target.
		if not target or not target:IsA("BasePart") or not target:IsDescendantOf(scene)
			or not camera or camera~=world.CurrentCamera or api.GuiService.ReducedMotionEnabled
			or world:GetAttribute("ShotCF") or (option.cancelled and option.cancelled()) then
			tell(option,"목표: "..title,3.5)
			return false
		end

		local character=option.player and option.player.Character
		local root=character and character:FindFirstChild("HumanoidRootPart")
		local origin=option.approachFrom -- Sea uses its actual flagship position, not the docked avatar.
		if not origin and root and root:IsA("BasePart") then origin=root.Position end
		if not origin then tell(option,"목표: "..title,3.5);return false end
		local point=target.Position+V.new(0,1.3,0)
		local back=V.new(origin.X-point.X,0,origin.Z-point.Z)
		if back.Magnitude<2 then back=V.new(0,0,1) end
		back=back.Unit
		local flank=V.new(-back.Z,0,back.X)
		local query=api.RaycastParams.new()
		local excluded={target}
		if character then table.insert(excluded,character) end
		query.FilterType,query.FilterDescendantsInstances,query.RespectCanCollide,query.IgnoreWater=E.RaycastFilterType.Exclude,excluded,true,false
		local eye
		local distance=math.clamp(tonumber(option.frameDistance) or 15,15,64)
		for _,side in {0,1,-1} do
			local delta=back*distance+V.new(0,math.clamp(distance*0.46,7,24),0)+flank*side*math.clamp(distance*0.51,8,24)
			local obstruction=world:Raycast(point,delta,query)
			if not obstruction then eye=point+delta;break end
			local clear=(obstruction.Position-point).Magnitude
			if clear>=6 then eye=point+delta.Unit*(clear-1.4);break end
		end
		if not eye then tell(option,"목표: "..title,3.5);return false end

		local shown=C.lookAt(eye,point)
		local wasType,wasSubject,wasFrame,wasFocus,wasFov=camera.CameraType,camera.CameraSubject,camera.CFrame,camera.Focus,camera.FieldOfView
		local listener,lamp,resume,skipped
		local committed=false
		local ok=pcall(function()
			if option.suspendControls then resume=option.suspendControls() end
			listener=api.UserInputService.InputBegan:Connect(function() skipped=true end)
			lamp=api.Instance.new("PointLight")
			lamp.Name="MapObjectiveRevealLamp"
			lamp.Color=api.Color3.fromRGB(255,221,158)
			lamp.Brightness,lamp.Range,lamp.Shadows=1.35,15,false
			lamp.Parent=target
			scene:SetAttribute("MapObjectiveEntryPresenting",true)
			camera.CameraType=E.CameraType.Scriptable
			camera.CFrame,camera.Focus=shown,C.new(point)
			camera.FieldOfView=math.clamp(wasFov,55,70)
			committed=true
			tell(option,"목표: "..title.." · 탭/키로 건너뛰기",2.8)
			if option.cue then pcall(option.cue) end
			local elapsed=0
			for _=1,80 do
				if skipped or not scene.Parent or not target.Parent or world.CurrentCamera~=camera or world:GetAttribute("ShotCF")
					or (option.cancelled and option.cancelled()) then break end
				local step=api.RunService.Heartbeat:Wait()
				elapsed+=math.clamp(tonumber(step) or 0.016,0.016,0.2)
				if elapsed>=0.85 then break end
			end
		end)
		if listener then listener:Disconnect() end
		if lamp then lamp:Destroy() end
		if scene.Parent then scene:SetAttribute("MapObjectiveEntryPresenting",nil) end
		-- If another scene or debug camera has taken over, don't overwrite it on exit.
		if world.CurrentCamera==camera and camera.CameraType==E.CameraType.Scriptable
			and not world:GetAttribute("ShotCF") and (camera.CFrame.Position-shown.Position).Magnitude<0.05 then
			camera.CFrame,camera.Focus,camera.FieldOfView=wasFrame,wasFocus,wasFov
			camera.CameraSubject,camera.CameraType=wasSubject,wasType
			if scene.Parent and option.restoreCamera and not (option.cancelled and option.cancelled()) then pcall(option.restoreCamera) end
		end
		if resume then pcall(resume) end
		if not ok then tell(option,"목표: "..title,3.5) end
		return ok and committed
	end
	-- The marker belongs to the current route step, not a future scene.
	local function selectLand(scene,step,total,bossRoom,dockInquiry)
		if step>=total then return nil,"귀환 지점 확인" end
		local function active(name)
			local part=scene:FindFirstChild(name)
			local prompt=part and part:IsA("BasePart") and part:FindFirstChildOfClass("ProximityPrompt")
			return if prompt and prompt.Enabled then part else nil,prompt
		end
		if bossRoom and step==0 then
			local entrance=active("FieldStoryBossEntrance")
			return if bossRoom.geometryReady and bossRoom.guardReady then entrance else nil,"별도 보스방 입구"
		end
		local anchor,prompt=active("Discovery"..tostring(step+1))
		if anchor then
			local label=prompt.ObjectText
			if type(label)~="string" or label=="" then label=anchor:GetAttribute("FieldZoneName") end
			return anchor,label
		end
		local count=scene:GetAttribute("FieldRareTraceTotal") or 0
		local current=(scene:GetAttribute("FieldRareTraceFound") or 0)+1
		if step==0 and current<=count then
			local clue=active("FieldEvidence"..tostring(current))
			local art=scene:FindFirstChild((if dockInquiry then "FieldDockRecord" else "FieldEvidenceStone")..tostring(current))
			return if art then clue else nil,if dockInquiry then (if current==1 then "선원들의 노래 수첩" else "밤의 목격 기록") else "첫 현장 단서"
		end
		return nil,if prompt then prompt.ObjectText else nil
	end

	return {play=play,selectLand=selectLand}
end

return M

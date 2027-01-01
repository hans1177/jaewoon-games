--!nonstrict
-- A visit is a local walkable room, not a replacement for the approved port façade or a server service.
local Room = {}

-- The existing PortCultures equivalents already use these two registered wall/arch families.
-- A missing cultural match must keep the old service entrance; do not invent a regional original.
local families = {
	britain="wood", north="wood", nordic="wood", hanse="wood", brick="wood",
	france="grey", iberia="grey", italy="grey", stone="grey", med="grey", ottoman="grey",
}
local floorKey = "Town/floor_base"
local plans = {
	trade = { tile=16, counter="Interior/tablecross", action="교역 장부 보기",
		props={{"Cargo/box-open",-.70,-.62,2.8,true},{"Cargo/barrel",.71,-.66,3.0,true},
			{"Interior/bookcaseopenlow",.74,-.18,4,true},{"Interior/rugrectangle",0,.03,8}} },
	board = { tile=17, counter="Interior/tablecrosscloth", action="주점 이용",
		props={{"Interior/tableround",-.51,-.23,4.2,true},{"Interior/tableround",.53,.02,4.2,true},
			{"Interior/stoolbar",-.52,.17,2,true},{"Interior/stoolbar",.53,.40,2,true},
			{"Cargo/barrel",.75,-.61,2.9,true},{"Interior/ruground",0,-.10,6.5}} },
	route = { tile=15, counter="Interior/tablecloth", action="항로 장부 보기",
		counterProp="Relics/map-rolled",
		props={{"Interior/bookcaseopenlow",-.72,-.61,4.3,true},{"Interior/sidetabledrawers",.72,-.41,3.5,true},
			{"Interior/coatrack",.75,.22,3.2},{"Interior/rugrectangle",0,-.08,7}} },
	harbor = { tile=15, counter="Interior/tablecross", action="은행 업무 보기",
		counterProp="Relics/journal-open",
		props={{"Interior/bookcaseclosedwide",-.67,-.64,4.7,true},{"Interior/sidetabledrawers",.72,-.55,3.8,true},
			{"Cargo/gems-sack",.73,-.15,1.4},{"Interior/rugrectangle",0,-.07,8}} },
	market = { tile=18, counter="Interior/tablecrosscloth", action="길드 업무 보기",
		counterProp="Relics/journal-open",
		props={{"Interior/tablecross",.57,-.22,5.2,true},{"Interior/stoolbar",.56,.24,2.0,true},
			{"Interior/bookcaseopenlow",-.73,-.40,4.3,true},{"Cargo/bag",-.78,.18,2.3,true},
			{"Interior/rugrectangle",0,-.03,9}} },
	tech = { tile=15, counter="Interior/tablecloth", action="학자에게 보고",
		counterProp="Relics/journal-open",
		props={{"Interior/bookcaseclosed",-.66,-.68,4.4,true},{"Interior/bookcaseopenlow",.72,-.58,4.6,true},
			{"Cargo/mortar-pestle",.72,-.15,1.9},{"Interior/stoolbar",-.64,-.17,2,true},
			{"Interior/ruground",0,.05,7}} },
	-- Only two confirmed wooden shipyard cultures. Functional tools are mandatory for a workroom.
	yard = { tile=18, counter="Interior/tablecross", action="조선소 업무 보기",
		counterProp="Relics/saw",
		required={"Relics/saw","Cargo/wood-planks-stack-small","Relics/rope-bundle-a"},
		props={{"Cargo/wood-planks-stack-small",-.70,-.50,4.8,true},
			{"Cargo/wood-log-stack",.70,-.58,4.5,true},{"Relics/rope-bundle-a",.72,.10,2.2,true},
			{"Interior/tablecross",-.70,.17,4.5,true}} },
	-- London original only: an audience waiting/administration room, not an invented throne hall.
	royal_london = { tile=18, counter="Interior/tablecrosscloth", action="왕궁 알현 업무 보기",
		counterProp="Relics/journal-open",
		required={"Relics/journal-open","Town/london-column-leg-bench-source","Interior/rugrectangle"},
		props={{"Town/london-column-leg-bench-source",-.60,.03,5.1,true},
			{"Town/london-column-leg-bench-source",.60,.03,5.1,true},
			{"Interior/sidetabledrawers",.74,-.59,3.9,true},{"Interior/rugrectangle",0,.04,11}} },
	codex = { tile=18, counter="Interior/tableround", action="도감 열기",
		counterProp="Relics/journal-open",
		props={{"Interior/bookcaseclosedwide",-.70,-.64,6,true},{"Interior/bookcaseclosedwide",.70,-.64,6,true},
			{"Interior/bookcaseclosed",-.74,-.11,4.6,true},{"Interior/bookcaseclosed",.74,-.11,4.6,true},
			{"Interior/rugrectangle",0,.04,10}} },
}

function Room.plan(role, culture)
	local plan, family = plans[role], families[culture]
	if not plan or not family then return nil end
	if role == "yard" and culture ~= "britain" and culture ~= "brick" then return nil end
	if role == "royal_london" then
		if culture ~= "britain" then return nil end
		family = "grey" -- Tudor audience anteroom stone/arch; no unsupported regional substitutions.
	end
	return plan, "Town/kenney_"..family.."_wall_01", "Town/kenney_"..family.."_arch_01", family
end

function Room.open(ctx)
	if ctx.role == "yard" and ctx.port ~= "london" and ctx.port ~= "amsterdam" then return nil, "CULTURE_OR_ROLE_UNSUPPORTED" end
	if ctx.role == "royal_london" and ctx.port ~= "london" then return nil, "CULTURE_OR_ROLE_UNSUPPORTED" end
	local plan, wallKey, archKey, family = Room.plan(ctx.role, ctx.culture)
	if not plan then return nil, "CULTURE_OR_ROLE_UNSUPPORTED" end
	local E = ctx.engine
	local Instance, V, CFrame = E.Instance, E.Vector3, E.CFrame
	local player, workspace = ctx.player, ctx.workspace
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid and humanoid.Health > 0 and ctx.isCurrent()) then return nil, "NOT_AT_ENTRY" end
	if (root.Position - ctx.door.Position).Magnitude > 13.5 then return nil, "NOT_AT_ENTRY" end
	if workspace:FindFirstChild("MareVisitInterior") then return nil, "ALREADY_OPEN" end

	local function template(key)
		local id = ctx.assetIds[key]
		if type(id) ~= "number" or id <= 0 then return nil end
		local kind, name = string.match(key,"^(%w+)/(.+)$")
		local lib = ctx.storage:FindFirstChild("MareAssets")
		local group = lib and lib:FindFirstChild(kind)
		local m = group and group:FindFirstChild(name)
		return if m and m:IsA("Model") and m:FindFirstChildWhichIsA("BasePart",true) then m else nil
	end
	local required = { floorKey, wallKey, archKey, plan.counter }
	for _, key in plan.required or {} do table.insert(required, key) end
	for _, key in required do if not template(key) then return nil, "REGISTERED_TEMPLATE_UNAVAILABLE" end end

	-- Scene-local space out of the exterior camera/path. All visible geometry comes from the registered meshes.
	local origin = V.new(1650,80,1650)
	local folder = Instance.new("Folder")
	folder.Name = "MareVisitInterior"
	local function worldBox(m)
		local cf, s = m:GetBoundingBox()
		local u,r,f = cf.UpVector,cf.RightVector,cf.LookVector
		local x = math.abs(r.X)*s.X + math.abs(u.X)*s.Y + math.abs(f.X)*s.Z
		local y = math.abs(r.Y)*s.X + math.abs(u.Y)*s.Y + math.abs(f.Y)*s.Z
		local z = math.abs(r.Z)*s.X + math.abs(u.Z)*s.Y + math.abs(f.Z)*s.Z
		return cf.Position,V.new(x,y,z)
	end
	local function invisible(name, size, at, solid)
		-- Physics and prompt anchors only. No unregistered primitive is used as visible art.
		local p=Instance.new("Part")
		p.Name=name; p.Size=size; p.CFrame=CFrame.new(at); p.Transparency=1
		p.Anchored=true; p.CanCollide=solid; p.CanQuery=solid; p.CanTouch=false; p.CastShadow=false
		p.Parent=folder
		return p
	end
	local function put(key, at, span, axis, yaw, solid)
		local source=template(key)
		if not source then return nil end
		local m=source:Clone()
		local _, original=worldBox(m)
		local length = if axis=="x" then original.X elseif axis=="wall" then math.max(original.X,original.Z)
		 else math.max(original.X,original.Y,original.Z)
		if length < .01 then m:Destroy(); return nil end
		if axis=="wall" and original.Z>original.X then yaw+=math.pi/2 end
		m:ScaleTo(m:GetScale()*span/length)
		m:PivotTo(CFrame.Angles(0,yaw,0)*m:GetPivot())
		local center, b=worldBox(m)
		m:PivotTo(m:GetPivot() + (at+V.new(0,b.Y*.5,0)-center))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false; d.CanTouch=false; d.CanQuery=false
			elseif d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then d:Destroy() end
		end
		m:SetAttribute("MareRegisteredModelKey",key)
		m.Parent=folder
		if solid then invisible("RoomFurnitureCollision", b, at+V.new(0,b.Y*.5,0), true) end
		return m,b
	end

	local buildOK, spec=pcall(function()
		local b
		do
			local _, live=put(floorKey,origin,plan.tile,"x",0,false)
			assert(live and live.X>4 and live.Z>4 and live.Y>0)
			b=live
			folder:FindFirstChildWhichIsA("Model"):Destroy()
		end
		local halfX,halfZ=b.X,b.Z
		for _, x in {-1,1} do for _, z in {-1,1} do
			assert(put(floorKey,origin+V.new(x*halfX/2,-b.Y,z*halfZ/2),plan.tile,"x",0,false))
		end end
		invisible("RoomFloorCollision",V.new(2*halfX,.35,2*halfZ+1.2),origin+V.new(0,-.175,0),true)
		local height=math.huge
		for _, side in {-1,1} do
			for n=-1,1 do
				local panel = if n==0 and side==1 then archKey else wallKey
				local _, dim=put(panel,origin+V.new(n*2*halfX/3,0, side*halfZ),2*halfX/3+.12,"wall",
					if side==1 then math.pi else 0,false)
				assert(dim);height=math.min(height,dim.Y)
			end
			for n=-1,1 do
				local _, dim=put(wallKey,origin+V.new(side*halfX,0,n*2*halfZ/3),2*halfZ/3+.12,"wall",
					side*math.pi/2,false)
				assert(dim);height=math.min(height,dim.Y)
			end
		end
		assert(height>=4.75)
		for _,x in {-1,1} do for _,z in {-1,1} do
			assert(put(floorKey,origin+V.new(x*halfX/2,height-.04,z*halfZ/2),plan.tile,"x",0,false))
		end end
		-- Keep the front-center doorway clear; the short threshold itself is a normal exit.
		local gap=3.0
		for _,side in {-1,1} do
			invisible("RoomSideCollision",V.new(.42,height,2*halfZ),origin+V.new(side*halfX,height*.5,0),true)
			invisible("RoomFrontCollision",V.new(halfX-gap,height,.42),origin+V.new(side*(halfX+gap)/2,height*.5,halfZ),true)
		end
		invisible("RoomBackCollision",V.new(2*halfX,height,.42),origin+V.new(0,height*.5,-halfZ),true)
		local service=origin+V.new(0,0,-halfZ+3.9)
		local _, desk=put(plan.counter,service,5.6,"max",0,true)
		assert(desk)
		if plan.counterProp then
			local placed = put(plan.counterProp,service+V.new(.40,desk.Y,-.17),1.35,"max",0,false)
			if table.find(plan.required or {}, plan.counterProp) then assert(placed) end
		end
		local props=0
		for _, v in plan.props do
			local p=put(v[1],origin+V.new(v[2]*halfX,.02,v[3]*halfZ),v[4],"max",0,v[5]==true)
			if table.find(plan.required or {}, v[1]) then assert(p) end
			if p then props+=1 end
		end
		for _, z in {-.45,.48} do
			local pos=origin+V.new(-halfX+.85,height*.60,z*halfZ)
			local lamp=put("Interior/lampwall",pos,1.15,"max",math.pi/2,false)
			if lamp then
				local base=lamp:FindFirstChildWhichIsA("BasePart",true)
				local light=Instance.new("PointLight")
				light.Color=E.Color3.fromRGB(255,203,139);light.Brightness=1.8;light.Range=22;light.Parent=base
			end
		end
		return {halfX=halfX,halfZ=halfZ,service=service,props=props}
	end)
	if not buildOK or not ctx.isCurrent() then folder:Destroy();return nil, "ROOM_BUILD_UNAVAILABLE" end

	local function footLift()
		local h=root.Size.Y*.5+humanoid.HipHeight
		if humanoid.RigType==E.Enum.HumanoidRigType.R6 then
			local leg=character:FindFirstChild("Left Leg")
			if leg and leg:IsA("BasePart") then h+=leg.Size.Y end
		end
		return h+.06
	end
	local threshold=origin+V.new(0,0,spec.halfZ)
	local spawn=origin+V.new(0,footLift(),spec.halfZ-3.8)
	local back=ctx.door.CFrame:ToObjectSpace(character:GetPivot())
	local camera=workspace.CurrentCamera
	local oldType,oldSubject,oldFov = nil,nil,nil
	if camera then oldType,oldSubject,oldFov=camera.CameraType,camera.CameraSubject,camera.FieldOfView end
	local oldAnchored=root.Anchored
	local function move(cf, anchor)
		root.AssemblyLinearVelocity=V.zero
		root.AssemblyAngularVelocity=V.zero
		character:PivotTo(cf)
		root.Anchored=anchor
	end
	local room={folder=folder,character=character}
	local closed=false
	local monitor
	function room.leave(reason)
		if closed then return end
		closed=true
		if monitor then monitor:Disconnect() end
		local sameCharacter=player.Character==character and root.Parent and humanoid.Health>0
		local returned=sameCharacter and ctx.canReturn()
		if returned then move(ctx.door.CFrame*back,oldAnchored)
		elseif sameCharacter then root.Anchored=true end -- the next valid port spawn will release it
		if camera and workspace.CurrentCamera==camera then
			camera.CameraType=oldType;camera.CameraSubject=oldSubject;camera.FieldOfView=oldFov
		end
		folder:Destroy()
		ctx.onExit(room,reason,returned)
	end
	local function bind(name,action,at,callback)
		local anchor=invisible(name,V.new(1,1,1),at,false)
		local prompt=Instance.new("ProximityPrompt")
		prompt.ObjectText=ctx.label;prompt.ActionText=action;prompt.MaxActivationDistance=7
		prompt.HoldDuration=0;prompt.RequiresLineOfSight=false;prompt.Parent=anchor
		prompt.Triggered:Connect(function(who)
			if not closed and who==player and player.Character==character and root.Parent and humanoid.Health>0
				and ctx.isCurrent() and (root.Position-at).Magnitude<=8 then callback() end
		end)
	end
	bind("RoomExit","나가기",threshold+V.new(0,2.6,-1.5),function() room.leave("door") end)
	bind("RoomService",plan.action,spec.service+V.new(0,2.6,3.1),ctx.onService)
	folder:SetAttribute("MareRoomPort",ctx.port)
	folder:SetAttribute("MareRoomRole",ctx.role)
	folder:SetAttribute("MareRoomCulture",ctx.culture)
	folder:SetAttribute("MareRoomStructure",family)
	folder:SetAttribute("MareRoomAssetMode","REGISTERED_REUSABLE_INTERIOR_KIT")
	folder:SetAttribute("MareRoomPropsPlaced",spec.props)
	folder:SetAttribute("MareRoomPropsExpected",#plan.props)
	folder.Parent=workspace
	move(CFrame.lookAt(spawn,spawn-V.new(0,0,1)),false)
	if camera then camera.CameraType=E.Enum.CameraType.Custom;camera.CameraSubject=humanoid;camera.FieldOfView=70 end
	local elapsed=0
	monitor=ctx.run.Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<.15 then return end
		elapsed=0
		if not (folder.Parent and player.Character==character and root.Parent and humanoid.Health>0 and ctx.isCurrent()) then
			room.leave("scene-change");return
		end
		local pos=root.Position-origin
		if pos.Z>=spec.halfZ+.25 and math.abs(pos.X)<=3.0 and pos.Y>=-1 then room.leave("door")
		elseif pos.Y < -2.5 or math.abs(pos.X)>spec.halfX+2 or math.abs(pos.Z)>spec.halfZ+2 then
			move(CFrame.lookAt(spawn,spawn-V.new(0,0,1)),false)
		end
	end)
	return room
end

return Room

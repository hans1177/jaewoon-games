--!nonstrict
-- Physical room using existing registered stone assets. Only collision/navigation proxies are Parts.
-- The scene supplies Roblox APIs; the module does not need engine globals at load time.
return function(Instance,Vector3,CFrame,Color3,Enum)
	local Room = {}
	Room.Id = "pompeii_ash_archive"

	local function proxy(parent,name,position,size,collide)
		local p=Instance.new("Part")
		p.Name,p.Size,p.CFrame=name,size,CFrame.new(position)
		p.Anchored,p.CanCollide,p.CanQuery=true,collide,collide
		p.Transparency,p.CanTouch,p.CastShadow=1,false,false
		p.Parent=parent
		return p
	end

	local function door(parent,at,name,action,mount,angle)
		local arch=mount(parent,"Town","kenney_grey_door_round_01",at,11,angle)
		local anchor=proxy(parent,name,at+Vector3.new(0,3.5,0),Vector3.new(1,1,1),false)
		local lamp=Instance.new("PointLight")
		lamp.Color,lamp.Range,lamp.Brightness=Color3.fromRGB(255,171,95),21,2
		lamp.Parent=anchor
		local prompt=Instance.new("ProximityPrompt")
		prompt.Name,prompt.ActionText,prompt.ObjectText=name.."Prompt",action,"재 아래 집의 서재"
		prompt.KeyboardKeyCode,prompt.MaxActivationDistance=Enum.KeyCode.T,12
		prompt.HoldDuration,prompt.RequiresLineOfSight=0.45,false
		prompt.Parent=anchor
		return prompt,arch
	end

	function Room.create(parent,origin,exteriorHalf,mount)
		local model=Instance.new("Folder")
		model.Name,model.Parent="PompeiiAshArchiveBossRoom",parent
		-- A 106 stud gap to the navigable exterior; no shared floor.
		local center,half=origin+Vector3.new(exteriorHalf+154,0,0),48
		local floor=proxy(model,"AshArchiveFloor",center-Vector3.new(0,2,0),Vector3.new(2*half,4,2*half),true)
		local ready,sideGates=true,{}
		local function source(group,id,at,scale,angle)
			local mesh=mount(model,group,id,at,scale,angle)
			if not mesh then ready=false end
			return mesh
		end
		for _, side in {-1,1} do
			proxy(model,"ArchiveEndWall",center+Vector3.new(0,13,side*half),Vector3.new(2*half+2,26,2),true)
			proxy(model,"ArchiveSideWall",center+Vector3.new(side*half,13,0),Vector3.new(2,26,2*half),true)
			for _, segment in {-24,24} do
				local tile=source("Town","kenney_plate_pavement_01",center+Vector3.new(side*24,0,segment),48,0)
				if tile then
					local _,ext=tile:GetBoundingBox()
					tile:PivotTo(tile:GetPivot()+Vector3.new(0,0.05-ext.Y,0))
				end
				source("Town","kenney_grey_wall_01",center+Vector3.new(segment,0,side*half),48,90)
				source("Town","kenney_grey_wall_01",center+Vector3.new(side*half,0,segment),48,0)
			end
			proxy(model,"ArchiveLanePier",center+Vector3.new(side*20,4,0),Vector3.new(5,8,5),true)
			source("Terrain","ruins-pillar-decorated",center+Vector3.new(side*20,0,0),8,0)
			table.insert(sideGates,{
				collider=proxy(model,"ArchiveSideGate",center+Vector3.new(side*35,5,0),Vector3.new(24,10,3),true),
				mesh=source("Town","kenney_grey_broken_wall_01",center+Vector3.new(side*35,0,0),24,90),
			})
		end
		parent:SetAttribute("FieldStoryBossRoom",Room.Id)
		return {model=model,floor=floor,center=center,half=half,active=false,guardReady=false,geometryReady=ready,defeated=false,recorded=false,sideGates=sideGates}
	end

	function Room.bind(room, scene, entry, player, acknowledge, notify, isFinished, onTraverse, mount)
		local exitAt = room.center + Vector3.new(0,0,room.half-10)
		room.entryAt,room.exitAt=entry,exitAt
		local entrance,entryModel = door(scene,entry,"FieldStoryBossEntrance","보스방 들어가기",mount,90)
		local exit,exitModel = door(room.model,exitAt,"FieldStoryBossExit","외곽 조사로 돌아가기",mount,270)
		room.geometryReady=room.geometryReady and entryModel~=nil and exitModel~=nil
		exit.Enabled = false
		local busy = false
		local function currentAt(who, pos)
			if isFinished() or who ~= player or not scene.Parent or busy then return nil end
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") or (root.Position-pos).Magnitude>14 then return nil end
			return char,root
		end
		local function travel(char,root,pos,facing)
			char:PivotTo(CFrame.lookAt(pos,pos+facing))
			root.AssemblyLinearVelocity,root.AssemblyAngularVelocity=Vector3.zero,Vector3.zero
		end
		entrance.Triggered:Connect(function(who)
			local char,root=currentAt(who,entry)
			if not char or room.active or room.recorded then return end
			if not room.geometryReady then notify("서재 지형 원본이 아직 준비되지 않았어요. 원본이 로드된 뒤 다시 입장해 주세요."); return end
			if not room.guardReady then notify("화산재 거상 원본이 준비되지 않았어요. 잠시 뒤 현장에 다시 입장해 주세요."); return end
			busy=true
			local ok, accepted=pcall(acknowledge)
			busy=false
			if not currentAt(who,entry) or player.Character~=char then return end
			if not ok or accepted~=true then notify("보스방 입장을 확인하지 못했어요. 문에서 다시 시도해 주세요."); return end
			room.active=true
			scene:SetAttribute("FieldStoryBossRoomActive",true)
			entrance.Enabled=false
			travel(char,root,exitAt+Vector3.new(0,4,-6),Vector3.new(0,0,-1))
			onTraverse(true)
		end)
		exit.Triggered:Connect(function(who)
			local char,root=currentAt(who,exitAt)
			if not char or not room.active or not room.recorded then return end
			room.active=false
			scene:SetAttribute("FieldStoryBossRoomActive",false)
			exit.Enabled=false
			travel(char,root,entry+Vector3.new(0,4,6),Vector3.new(0,0,-1))
			onTraverse(false)
		end)
		room.exit=exit
	end

	function Room.openSideLanes(room)
		if room.lanesOpen then return false end
		room.lanesOpen=true
		for _, gate in room.sideGates do
			gate.collider.CanCollide=false
			gate.collider.CanQuery=false
			if gate.mesh then gate.mesh:PivotTo(gate.mesh:GetPivot()-Vector3.new(0,26,0)) end
		end
		room.model:SetAttribute("FieldStoryBossLanesOpen",true)
		return true
	end

	function Room.record(room)
		room.recorded=true
		if room.exit then room.exit.Enabled=true end
	end

	return Room
end

--!nonstrict
-- One existing CardAcquisitionWindow body: filtered stories, registered world chart, known artwork/rewards.
local Index=require(script.Parent.StoryJournalIndex)
local StoryNarrative=require(script.Parent.QuestNarrative)
local IronEpisode=require(script.Parent.StockholmIronEpisode)
local P={}
local CHAPTER_PRIORITY={active=1,available=2,done=3,clue=4}

-- Branch alternatives share a single numbered chip. A locked sibling must
-- never stand in for the selected or currently playable branch.
local function chapterRepresentatives(row,chosen)
	local byChapter={}
	local function priority(n)
		if n.status=="clue" then return CHAPTER_PRIORITY.clue end
		if n.id==chosen.id then return -2 end
		if n.id==row.next.id then return -1 end
		return CHAPTER_PRIORITY[n.status] or CHAPTER_PRIORITY.clue
	end
	for _, n in row.nodes do
		local previous=byChapter[n.index]
		if not previous or priority(n)<priority(previous) then byChapter[n.index]=n end
	end
	return byChapter
end
function P.using(rt)
	local Instance,Color3,Enum,UDim,UDim2,Vector2,task=rt.Instance,rt.Color3,rt.Enum,rt.UDim,rt.UDim2,rt.Vector2,rt.task
	local NAVY=Color3.fromRGB(40,29,21)
	local PANEL=Color3.fromRGB(55,40,28)
	local FILL=Color3.fromRGB(66,47,33)
	local INK=Color3.fromRGB(241,227,193)
	local PALE=Color3.fromRGB(216,193,157)
	local GOLD=Color3.fromRGB(228,190,113)
	local BRASS=Color3.fromRGB(153,111,62)
	local PAPER=Color3.fromRGB(231,216,181)
	local PAPER_INK=Color3.fromRGB(51,36,26)
	local DIALOGUE_PAPER=Color3.fromRGB(218,198,154)
	local PAPER_META=Color3.fromRGB(109,76,44)
	local SHELF=Color3.fromRGB(28,40,35)
	local ROW=Color3.fromRGB(38,53,45)
	local ROW_PICKED=Color3.fromRGB(63,59,38)
	local STATUS_LABEL={active="진행 중",available="새로 열림",clue="단서",done="완료",locked="잠김"}
	local STATUS_COLOR={active=Color3.fromRGB(53,83,65),available=Color3.fromRGB(103,74,40),
		clue=Color3.fromRGB(80,63,61),done=Color3.fromRGB(55,69,60),locked=Color3.fromRGB(53,59,55)}
	local CATEGORY_LABEL={main="본편",companion="동료",research="연구",battle="독립",explore="독립",history="역사",legend="세계 전설",
		origin="출신 이야기",sea="바다 전설·해적",monster="괴물 이야기",discovery="발견·보물",career="직업 과업",home="내 집",patron="후원",life="생활 순환"}
	local MUTED=Color3.fromRGB(114,139,133)
	local STATUS={{false,"모든 상태"},{"active","진행 중"},{"available","새로 열림"},{"clue","단서"},{"done","완료"}}
	local GROUPS={{false,"모든 분야"},{"main","본편"},{"origin","출신 이야기"},{"legend","세계 전설"},{"sea","바다 전설·해적"},{"monster","괴물 이야기"},
		{"discovery","발견·보물"},{"career","직업 과업"},{"home","내 집"},{"patron","후원"},{"life","생활 순환"},{"history","역사"},{"companion","동료"},{"research","연구"},{"independent","독립 사건"}}
	local AREAS={{false,"모든 대륙"},{"europe","유럽"},{"east_asia","동아시아"},{"new_world","신대륙"},{"middle_east","중동"},
		{"southeast_asia","남·동남아"},{"africa","아프리카"},{"pacific","오세아니아"},{"shared","공통 해역"}}
	local function block(parent,name,position,size,color)
		local f=Instance.new("Frame")
		f.Name,f.Position,f.Size,f.BackgroundColor3,f.BorderSizePixel=name,position,size,color,0;f.Parent=parent
		return f
	end
	local function border(frame,tint)
		local c=Instance.new("UICorner");c.CornerRadius,c.Parent=UDim.new(0,5),frame
		local st=Instance.new("UIStroke");st.Color,st.Thickness,st.ApplyStrokeMode,st.Parent=tint or BRASS,1,Enum.ApplyStrokeMode.Border,frame
	end
	local function txt(parent,name,copy,px,strong,color,pos,size)
		local x=Instance.new("TextLabel")
		x.Name,x.Text,x.TextSize,x.Font,x.TextColor3=name,tostring(copy or ""),px,if strong then Enum.Font.Garamond else Enum.Font.Gotham,color or INK
		x.Position,x.Size,x.BackgroundTransparency=pos or UDim2.new(),size or UDim2.fromScale(1,1),1
		x.TextXAlignment,x.TextYAlignment,x.TextWrapped=Enum.TextXAlignment.Left,Enum.TextYAlignment.Center,true
		x.Parent=parent
		return x
	end
	local function baseButton(parent,name,copy,pos,size,hot,action)
		local b=Instance.new("TextButton")
		b.Name,b.Text,b.Position,b.Size,b.BackgroundColor3=name,copy,pos,size,if hot then Color3.fromRGB(66,61,46) else FILL
		b.TextColor3,b.Font,b.TextSize,b.TextWrapped,b.BorderSizePixel=if hot then GOLD else INK,Enum.Font.Gotham,14,true,0
		b.Parent=parent;border(b,if hot then GOLD else BRASS);b.Activated:Connect(action)
		return b
	end
	local function list(parent,name,pos,size,direction)
		local s=Instance.new("ScrollingFrame")
		s.Name,s.Position,s.Size,s.BorderSizePixel,s.BackgroundTransparency=name,pos,size,0,1
		s.ScrollBarThickness,s.CanvasSize,s.Parent=3,UDim2.new(),parent
		local l=Instance.new("UIListLayout");l.Padding,l.SortOrder,l.Parent=UDim.new(0,6),Enum.SortOrder.LayoutOrder,s
		if direction=="x" then s.ScrollingDirection,s.AutomaticCanvasSize,l.FillDirection=Enum.ScrollingDirection.X,Enum.AutomaticSize.X,Enum.FillDirection.Horizontal
		else s.ScrollingDirection,s.AutomaticCanvasSize=Enum.ScrollingDirection.Y,Enum.AutomaticSize.Y end
		return s
	end
	local function picture(parent,name,id,pos,size,fit)
		if not id then return nil end
		local art=Instance.new("ImageLabel")
		art.Name,art.Image,art.Position,art.Size=name,"rbxassetid://".. tostring(id),pos,size
		art.BackgroundTransparency,art.ScaleType,art.Parent=1,if fit then Enum.ScaleType.Fit else Enum.ScaleType.Crop,parent
		return art
	end
	local function line(parent,name,ax,ay,bx,by,col,px)
		local x,y=bx-ax,by-ay
		local f=block(parent,name,UDim2.fromOffset((ax+bx)/2,(ay+by)/2),UDim2.fromOffset(math.sqrt(x*x+y*y),px),col)
		f.AnchorPoint,f.Rotation=Vector2.new(.5,.5),math.deg(math.atan2(y,x))
		return f
	end
	local FILTERS={
		{"region","StoryContinentFilter","대륙",AREAS},
		{"category","StoryCategoryFilter","분야",GROUPS},
		{"status","StoryStatus_Filter","상태",STATUS},
		{"localOnly","StoryCurrentPort","현재 항구",{{false,"모든 항구"},{true,"현재 항구만"}}},
		{"sort","StoryContinueOrder","정렬",{{false,"이어갈 순서"},{"name","이름 순"}}},
	}
	local function titleFor(options,key)
		for _,x in options do if x[1]==key or (x[1]==false and key==nil) then return x[2] end end
		return options[1][2]
	end

	return function(root,ctx,state,openExisting,services)
		-- Reuse the registered shared tab artwork. Map pins and the actual reward cards keep their own silhouettes.
		local buttonIcons={StoryContinentFilter=2,StoryCategoryFilter=7,StoryCurrentPort=3,StoryContinueOrder=7,
			ReadStoryKnowledge=5,ReadStoryBattleCard=8,ClaimExistingStoryBattleChest=0}
		local function btn(parent,name,copy,pos,size,hot,action,compact)
			local b=baseButton(parent,name,copy,pos,size,hot,action)
			if compact then b.TextSize=12 end
			local filter=name=="StoryAll" or name=="StoryStatus_Filter"
				or name=="StoryContinentFilter" or name=="StoryCategoryFilter" or name=="StoryCurrentPort" or name=="StoryContinueOrder"
			local isAction=parent.Name=="StoryJournalDetailBody" and copy~=""
			if not (filter or isAction) then return b end
			local ids=ctx.AssetIds
			local checked, idle=ids["CardArt/ui_frame_tab_on"],ids["CardArt/ui_frame_tab_off"]
			if not (checked and idle) then return b end
			local skin=picture(b,"SharedJournalFrame",if hot then checked else idle,UDim2.new(),UDim2.fromScale(1,1),false)
			skin.ScaleType=Enum.ScaleType.Stretch
			skin.Active,skin.ZIndex=false,b.ZIndex+1
			local cell=buttonIcons[name]
			local atlas=ids["CardArt/ui_facility_icons"]
			local hasIcon=cell~=nil and atlas~=nil and not compact
			if hasIcon then
				local icon=picture(b,"SharedJournalIcon",atlas,UDim2.new(0,9,0.5,-10),UDim2.fromOffset(20,20),true)
				icon.ImageRectOffset=Vector2.new((cell%4)*128,math.floor(cell/4)*128)
				icon.ImageRectSize=Vector2.new(128,128)
				icon.ZIndex=b.ZIndex+2
			end
			local left=if hasIcon then 33 elseif compact then 3 else 5
			local words=txt(b,"SharedJournalCaption",copy,if compact then 12 else 14,false,if hot then Color3.fromRGB(52,34,21) else INK,
				UDim2.fromOffset(left,0),UDim2.new(1,-left-(if compact then 3 else 6),1,0))
			words.TextXAlignment=if hasIcon then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
			words.Font,words.ZIndex=Enum.Font.GothamBold,b.ZIndex+3
			b.TextTransparency=1
			return b
		end
		local mounted=block(root,"StoryJournalExistingPane",UDim2.new(),UDim2.fromScale(1,1),NAVY)
		mounted.ClipsDescendants=true
		local redraw,wasWide,wasFilterMode,wasCompactSummary
		local shownList,shownDetail
		local function update(change,transition)
			if not mounted.Parent then return end
			change()
			redraw(transition)
		end
		local motions={}
		local function stopMotions(finish)
			for target,motion in motions do
				motions[target]=nil
				motion.tween:Cancel()
				if finish and target.Parent then
					for key,value in motion.goal do target[key]=value end
				end
			end
		end
		local function playMotion(target,duration,start,goal)
			if not (rt.GuiService and rt.TweenService and rt.TweenInfo) or rt.GuiService.ReducedMotionEnabled then return end
			for key,value in start do target[key]=value end
			local tween=rt.TweenService:Create(target,rt.TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goal)
			local motion={tween=tween,goal=goal}
			motions[target]=motion
			tween.Completed:Once(function() if motions[target]==motion then motions[target]=nil end end)
			tween:Play()
		end
		local function slide(target,pixels,speed)
			local position=target.Position
			playMotion(target,speed,{Position=position+UDim2.fromOffset(0,pixels)},{Position=position})
		end
		local motionSetting
		if rt.GuiService then
			motionSetting=rt.GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
				if rt.GuiService.ReducedMotionEnabled then stopMotions(true) end
			end)
		end
		mounted.Destroying:Once(function()
			if motionSetting then motionSetting:Disconnect() end
			stopMotions(false)
		end)

		local LEFT=.38
		local function layoutMode(w,h)
			local wide=w>=480 and w>h
			local railWidth=if wide then w*LEFT else w
			-- The short landscape journal needs room for the story list/details, not stacked status chrome.
			return wide,if railWidth>=700 then 4 elseif railWidth>=430 then 3 elseif railWidth>=300 then 2 else 1,
				wide and w>=640 and h<=420
		end
		local short={
			region={southeast_asia="남동남아",pacific="대양주",shared="공통"},
			status={active="진행 중",available="새로 열림"},
		}
		local function cycle(options,current)
			for i,option in options do
				if option[1]==(current or false) then return options[i%#options+1][1] or nil end
			end
			return options[1][1] or nil
		end
		local function drawControls(mode,wide)
			local rail=list(mounted,"StoryJournalFilters",UDim2.new(),UDim2.new(1,0,0,50),"x")
			local width=if mounted.AbsoluteSize.X>=660 then 110 else 91
			local size=UDim2.fromOffset(width,44)
			local compact=false
			local hasFilter=false
			for i,f in FILTERS do
				local key,current=f[1],state[f[1]]
				hasFilter=hasFilter or current~=nil
				local kind=if compact and key=="localOnly" then "항구" else f[3]
				local name=titleFor(f[4],current)
				if compact then
					if key=="sort" then name=if current then "이름 순" else "이어갈 순"
					elseif key=="localOnly" then name=if current then "현재만" else "전체"
					elseif not current then name="전체"
					else name=(short[key] and short[key][current]) or name end
				end
				-- Each button remains the only surface for its own value; a press advances it immediately.
				btn(rail,f[2],kind.."\n"..name,UDim2.new(),size,current~=nil,function()
					local next=cycle(f[4],state[key])
					if next==state[key] then return end
					update(function() state[key]=next end,"filter")
				end,compact).LayoutOrder=i
			end
			if hasFilter then
				btn(rail,"StoryAll","전체\n초기화",UDim2.new(),size,not hasFilter,function()
					if not hasFilter then return end
					update(function() for _,f in FILTERS do state[f[1]]=nil end end,"filter")
				end,compact).LayoutOrder=#FILTERS+1
			end
			return rail
		end
		local function pick(n,hostKey,branchKey)
			if n.status=="clue" then return end
			update(function()
				state.key,state.variant,state.node,state.showMap=hostKey,branchKey,n.id,false
				if wasWide then state.expanded=hostKey end
			end,"detail")
		end
		local function placeMap(box,row,selected,hostKey,docked)
			local world=ctx.AssetIds["CardArt/event_chart_world"]
			local map=block(box,"StoryWorldChartViewport",if docked then UDim2.new() else UDim2.fromOffset(6,54),
				if docked then UDim2.fromScale(1,1) else UDim2.new(1,-12,1,-110),Color3.fromRGB(36,51,56))
			map.ClipsDescendants=true
			if not docked then border(map) end
			local good,extent={},{}
			local calibrated=world~=nil
			local function editorialPoint(id,port)
				local px,py=Index.worldArtAnchor(id)
				if not px then calibrated=false end
				local p={port=port,px=px,py=py}
				p.geoX,p.geoY=Index.project(port.lat,port.lon)
				table.insert(extent,p)
				return p
			end
			for _,n in (row and row.nodes) or {} do
				-- Hidden steps keep independent numbers below; their coordinates and names stay secret.
				local port=n.status~="clue" and n.portId and ctx.Ports.Ports[n.portId]
				if port then
					local p=editorialPoint(n.portId,port);p.n=n
					local from=n.fromPortId and ctx.Ports.Ports[n.fromPortId]
					if from and n.fromPortId~=n.portId then p.from=editorialPoint(n.fromPortId,from) end
					table.insert(good,p)
				end
			end
			if not calibrated and #extent>0 then
				for _,key in {"CardArt/event_chart_north_america","CardArt/event_chart_oceania","CardArt/event_chart_cape_indian_ocean"} do
					local asset=ctx.AssetIds[key]
					if not asset then continue end
					local usable=true
					for _,p in extent do
						p.px,p.py=Index.regionalAnchor(key,p.port.lat,p.port.lon)
						if not p.px then usable=false;break end
					end
					if usable then world,calibrated=asset,true;break end
				end
			end
			for _,p in extent do p.x,p.y=if calibrated then p.px else p.geoX,if calibrated then p.py else p.geoY end
			local function drawChart()
				if not map.Parent or map.AbsoluteSize.X<=0 or map.AbsoluteSize.Y<=0 then return end
				for _, t in map:GetChildren() do if t:IsA("GuiObject") then t:Destroy() end end
				local w,h=map.AbsoluteSize.X,map.AbsoluteSize.Y
				if #good==0 or (docked and not calibrated) then
					if docked and world then picture(map,"ExistingNavigationWorldChart",world,UDim2.new(),UDim2.fromScale(1,1),true) end
					local note=if #good>0 then "해도에서 확인된 위치를 표시할 수 없어요."
						elseif row and row.openKind=="legend" and row.id=="ghost_ship" then "정해진 항구가 없어요. 실제 항해 중 안개에서 목격하는 전설입니다."
						else "기록으로 확인된 장소가 아직 없어요."
					if row or not world then
						local msg=txt(map,"NoConfirmedLocation",note,14,false,PALE,
							if docked then UDim2.new(0,8,1,-37) else UDim2.fromOffset(12,6),
							if docked then UDim2.new(1,-16,0,29) else UDim2.new(1,-24,1,-12))
						if docked then msg.BackgroundColor3,msg.BackgroundTransparency=NAVY,.13 end
					end
					return
				end
				local loX,hiX,loY,hiY=1,0,1,0
				for _,p in extent do loX,hiX,loY,hiY=math.min(loX,p.x),math.max(hiX,p.x),math.min(loY,p.y),math.max(hiY,p.y) end
				local ratio=if calibrated then 1920/1080 else 1587/991
				local ww=math.min(w/math.max(.052,(hiX-loX)*1.43),h*ratio/math.max(.062,(hiY-loY)*1.54))
				ww=math.max(math.min(w,h*ratio),ww)
				local wh=ww/ratio
				local function origin(extent,art,centre)
					return if art<extent then (extent-art)/2 else math.clamp(extent*.5-centre*art,extent-art,0)
				end
				local ox,oy=origin(w,ww,(loX+hiX)*.5),origin(h,wh,(loY+hiY)*.5)
				if calibrated then
					local art=picture(map,"RegisteredStoryWorldChart",world,UDim2.fromOffset(ox,oy),UDim2.fromOffset(ww,wh),false)
					art.ScaleType=Enum.ScaleType.Stretch
				else
					-- The schematic is honest for regions whose raster shoreline hasn't been calibrated.
					for i=1,5 do
						line(map,"ReadOnlyChartGrid",0,h*i/6,w,h*i/6,MUTED,1).BackgroundTransparency=.76
						line(map,"ReadOnlyChartGrid",w*i/6,0,w*i/6,h,MUTED,1).BackgroundTransparency=.76
					end
				end
				block(map,"ChartInkContrast",UDim2.new(),UDim2.fromScale(1,1),NAVY).BackgroundTransparency=.77
				local caption=txt(map,"ExactChartLegend",if docked then "기존 해도 · 이야기 장소" elseif calibrated then "기존 해도 · 이야기 연결선" else "항구 좌표 · 이야기 연결선",11,false,PALE,
					UDim2.fromOffset(5,math.max(0,h-16)),UDim2.fromOffset(math.max(40,w-10),15))
				caption.ZIndex=2
				local placed={}
				local priority=table.clone(good)
				table.sort(priority,function(a,b)
					if a==b then return false end
					if a.n.id==row.next.id or b.n.id==row.next.id then return a.n.id==row.next.id end
					if a.n.id==selected.id or b.n.id==selected.id then return a.n.id==selected.id end
					return a.n.index==b.n.index and a.n.id<b.n.id or a.n.index<b.n.index
				end)
				for _,p in priority do
					local rawX,rawY=ox+p.x*ww,oy+p.y*wh
					-- Clustered real points get individually tappable pins and a short stem to the exact port.
					local candidates={}
					local function addPin(x,y)
						x,y=math.clamp(x,23,math.max(23,w-23)),math.clamp(y,23,math.max(23,h-23))
						table.insert(candidates,{x=x,y=y,d=(rawX-x)^2+(rawY-y)^2})
					end
					addPin(rawX,rawY)
					for i=0,15 do
						local turn=i*math.pi/4
						local span=46*(1+math.floor(i/8))
						addPin(rawX+math.cos(turn)*span,rawY+math.sin(turn)*span)
					end
					for x=23,w-23,46 do for y=23,h-23,46 do addPin(x,y) end end
					table.sort(candidates,function(a,b) return a.d<b.d end)
					if w>=46 and h>=46 then
						for _,c in candidates do
							local free=true
							for _,q in placed do if (q.ax-c.x)^2+(q.ay-c.y)^2<44^2 then free=false;break end end
							if free then placed[p.n.id]={ax=c.x,ay=c.y,x=rawX,y=rawY,p=p};break end
						end
					end
					-- When the map is too short even at 44px, this stage still has its exact accessible lower chip.
				end
				for _,edge in (if docked then {} else row.edges) do
					local a,b=placed[edge.from],placed[edge.to]
					if a and b and a.p.n.status=="done" and math.abs(a.p.x-b.p.x)<.52 then
						-- These strokes are chapter order, not sailing claims; the existing chart retains actual nautical routes.
						if services.connect then
							local cue=ctx.motion
							local motionId=cue and (cue.clue and (cue.id..":clue") or cue.id)
							local sameStage=cue and cue.step and a.p.n.questId==cue.id and a.p.n.index==cue.step
							local animate=not ctx.motionUsed and (motionId==a.p.n.id or sameStage) and row.next.id==b.p.n.id
							if animate then ctx.motionUsed=true end
							services.connect(map,{a.ax/w,a.ay/h},{b.ax/w,b.ay/h},if b.p.n.status=="done" then MUTED else GOLD,animate)
						else line(map,"ObservedStoryConnector",a.ax,a.ay,b.ax,b.ay,GOLD,2) end
					end
				end
				for _, p in good do
					local at=placed[p.n.id]
					if not at then continue end
					if p.from then
						local x,y=ox+p.from.x*ww,oy+p.from.y*wh
						if not docked and math.abs(p.from.x-p.x)<.52 then line(map,"ExistingVoyageOriginLeg",x,y,at.x,at.y,MUTED,1) end
						local mark=block(map,"ExactVoyageOrigin",UDim2.fromOffset(x-4,y-4),UDim2.fromOffset(8,8),GOLD)
						local circ=Instance.new("UICorner");circ.CornerRadius,circ.Parent=UDim.new(0,4),mark
						if selected.id==p.n.id then
							txt(map,"ExactVoyageDeparture",p.from.port.name,12,true,PALE,UDim2.fromOffset(
								math.clamp(x-34,4,math.max(4,w-92)),math.clamp(y+8,4,math.max(4,h-35))),UDim2.fromOffset(90,17))
						end
					end
					local current=row.status~="done" and row.next.id==at.p.n.id
					local reading=selected.id==at.p.n.id
					if math.abs(at.x-at.ax)+math.abs(at.y-at.ay)>7 then line(map,"ExactPortStem",at.x,at.y,at.ax,at.ay,MUTED,1) end
					local suffix=(row.shownBranches[p.n.index] or 0)>1 and p.n.suffix
					local number=tostring(p.n.index)..(suffix and string.upper(suffix) or "")
					local pin=btn(map,"StoryStagePin_"..p.n.id,number,UDim2.fromOffset(at.ax-22,at.ay-22),UDim2.fromOffset(44,44),current,function() pick(p.n,hostKey,row.key) end)
					pin.TextSize=15;pin.ZIndex=4
					pin:SetAttribute("QuestStageId",p.n.id)
					pin:SetAttribute("QuestStageState",p.n.status)
					pin:SetAttribute("QuestStageCurrent",current)
					if p.n.status=="done" and not current then pin.TextColor3=MUTED end
					if reading then
						local tx=math.clamp(at.ax+25,4,math.max(4,w-118))
						local name=txt(map,"ExactSelectedPortLabel",p.n.place or p.port.name,14,false,INK,UDim2.fromOffset(tx,math.max(1,at.ay-35)),UDim2.fromOffset(114,22))
						name.ZIndex=5;name.BackgroundColor3=NAVY;name.BackgroundTransparency=.13
					end
				end
			end
			map:GetPropertyChangedSignal("AbsoluteSize"):Connect(drawChart)
			task.defer(drawChart)
			return map
		end

		redraw=function(transition)
			local w=mounted.AbsoluteSize.X
			if not mounted.Parent or w<=0 or mounted.AbsoluteSize.Y<=0 then return end
			wasWide,wasFilterMode,wasCompactSummary=layoutMode(w,mounted.AbsoluteSize.Y)
			local entering=not state.journalPresented
			state.journalPresented=true
			local function scrollByName(name)
				local old=mounted:FindFirstChild(name,true)
				return if old and old:IsA("ScrollingFrame") then old.CanvasPosition else nil
			end
			local oldFilters=scrollByName("StoryJournalFilters")
			local oldList,oldSteps,oldBody=scrollByName("StoryRows"),scrollByName("EveryActualStage"),scrollByName("StoryJournalMobileScroll")
			local oldDetails=scrollByName("StoryJournalDetailBody")
			local function restore(frame,pos)
				if pos then task.defer(function() if frame.Parent then frame.CanvasPosition=pos end end) end
			end
			stopMotions(false)
			for _, child in mounted:GetChildren() do child:Destroy() end
			local view=ctx.view()
			local gathered=Index.collect(ctx,view)
			local focusKey=if entering and state.key and state.node and not oldList then state.key else nil
			if state.questId then
				local focus=Index.focusQuest(gathered,state.questId)
				state.questId=nil
				if focus then
					state.key,state.variant,state.node,state.showMap=focus.key,focus.variant,focus.node,false
					state.expanded=focus.key
					focusKey=focus.key
				end
			end
			if entering and state.key and state.node then state.expanded=state.key end
			local rows=Index.filtered(gathered,state)
			local host
			for _, r in rows do if r.key==state.key then host=r;break end end
			-- A temporary filter can hide the selected story without losing its exact reading position.
			local retained=host~=nil or state.key==nil
			host=host or rows[1]
			if host and state.key==nil then state.key=host.key end
			local function activeBranch(item,override)
				local fallback
				for _,variant in item.variants or {item} do
					if (not state.status or variant.status==state.status) and (not state.localOnly or variant.here) then
						if variant.key==override then return variant end
						fallback=fallback or variant
					end
				end
				return fallback or item
			end
			local row=host and activeBranch(host,if retained then state.variant else nil)
			local recorded,branches={},{}
			local listChanged=not shownList or #shownList~=#rows
			for i,item in rows do
				local branch=activeBranch(item,if item==host and retained then state.variant else nil)
				branches[i]=branch
				recorded[i]=item.key..":"..branch.key..":"..branch.status
				if not listChanged and recorded[i]~=shownList[i] then listChanged=true end
			end
			shownList=recorded
			restore(drawControls(wasFilterMode,wasWide),oldFilters)
			local tall=not wasWide
			local firstCatch=view.quests and view.quests.firstBasicFisherySupplies
			local receiptHeight=0
			if type(firstCatch)=="number" and firstCatch>=1 and firstCatch<=25 and firstCatch%1==0 then
				receiptHeight=24
				txt(mounted,"FirstBasicFisheryReceipt","첫 조업 기록 · 보급품 +"..tostring(firstCatch),14,false,PALE,
					UDim2.fromOffset(9,51),UDim2.new(1,-18,0,22))
			end
			-- [지금 이야기 / I3] 실제 서버 view의 기록만 표시한다. 보상·저장·진행 조건에는 관여하지 않는다.
			local dr=if type(view.drama)=="table" then view.drama else nil
			local questView=if type(view.quests)=="table" then view.quests else {}
			local function rowsOf(key)
				return if type(questView[key])=="table" then questView[key] else {}
			end
			local function whole(value)
				if type(value)=="number" and value==value and value~=math.huge
					and value~=-math.huge and value>=0 and value%1==0 then return value end
				return nil
			end
			local nationId=dr and dr.nationId
			-- 구 저장에 drama가 없더라도 서버가 보낸 정확한 국가 이름만 ID로 매핑한다.
			local nations=ctx.Ports and ctx.Ports.Nations
			if type(nationId)~="string" and type(nations)=="table" and type(view.player)=="table"
				and type(view.player.nation)=="string" then
				local matched,count=nil,0
				for id,nation in nations do
					if type(id)=="string" and type(nation)=="table" and nation.name==view.player.nation then
						matched,count=id,count+1
					end
				end
				if count==1 then nationId=matched end
			end
			if type(nationId)~="string" or type(nations)~="table" or not nations[nationId] then nationId=nil end

			local stageOrder={{"trade","교역"},{"battle","전투"},{"gather","채집"},{"make","요리·제작"}}
			local stageById={}
			local wantedStage={trade=true,battle=true,gather=true,make=true}
			if dr and type(dr.stages)=="table" then
				for _,st in dr.stages do
					if type(st)=="table" and wantedStage[st.id] and type(st.done)=="boolean" then
						stageById[st.id]=st
					end
				end
			end
			local stageDone,stageKnown=0,0
			local nextStageName=nil
			for _,pair in stageOrder do
				local st=stageById[pair[1]]
				if st then
					stageKnown+=1
					if st.done then stageDone+=1
					elseif not nextStageName then nextStageName=if type(st.text)=="string" then st.text else pair[2] end
				end
			end
			local chapters={}
			local chapterDone=0
			if nationId then
				local prefix="pr_"..nationId.."_"
				local function rememberChapter(record,status)
					if type(record)~="table" or type(record.id)~="string" then return end
					if string.sub(record.id,1,#prefix)~=prefix then return end
					local suffix=string.sub(record.id,#prefix+1)
					if not string.match(suffix,"^[1-4]$") then return end
					local number=tonumber(suffix)
					if not chapters[number] then chapters[number]={status=status,name=record.name} end
				end
				-- 완료 > 진행 > 열림. 배열 순서 대신 정확한 나라·장 번호로 정렬한다.
				for _,q in rowsOf("done") do rememberChapter(q,"done") end
				for _,q in rowsOf("active") do rememberChapter(q,"active") end
				for _,q in rowsOf("available") do rememberChapter(q,"available") end
				-- 최종 완료 flag 역시 서버가 정확한 nation의 4장 완료 여부로 제공한다.
				if type(view.cardAcquisition)=="table" and view.cardAcquisition.prologue==true then
					chapters[4]={status="done",name=chapters[4] and chapters[4].name}
				end
			end
			local currentChapter,currentChapterRecord
			for chapter=1,4 do
				local record=chapters[chapter]
				if record and record.status=="done" then chapterDone+=1
				elseif record and record.status=="active" and not currentChapter then
					currentChapter,currentChapterRecord=chapter,record
				end
			end
			if not currentChapter then
				for chapter=1,4 do
					local record=chapters[chapter]
					if record and record.status=="available" then
						currentChapter,currentChapterRecord=chapter,record
						break
					end
				end
			end
			local chapterSummary
			if chapterDone==4 then chapterSummary="나라 서막 4/4 완료 기록"
			elseif currentChapter then
				local verb=if currentChapterRecord.status=="active" then "진행 중" else "열림"
				chapterSummary=string.format("서막 %d/4장 %s · 완료 기록 %d/4",currentChapter,verb,chapterDone)
			elseif chapters[4] and chapters[4].status=="done" then
				chapterSummary="서막 마지막 장 완료 확인 · 확인된 장 "..tostring(chapterDone).."/4"
			elseif dr and dr.paid==false and type(dr.daysLeft)=="number" and dr.daysLeft>=0 then
				chapterSummary="서막 아직 잠김 · 빚 정리 필요"
			elseif nationId and type(questView.done)=="table" then
				chapterSummary="서막 현재 장 미확인 · 완료 기록 "..tostring(chapterDone).."/4"
			else chapterSummary="서막 진행 기록 미확인" end

			local line1,line2
			if dr and dr.paid==false then
				local dette=whole(dr.debt)
				local deadline=if dr.failed==true then "기한 경과 · 집 압류 기록"
					elseif type(dr.daysLeft)=="number" and dr.daysLeft==dr.daysLeft
						and dr.daysLeft~=math.huge and dr.daysLeft~=-math.huge then
						(if dr.daysLeft<0 then "기한 경과" else "남은 날 "..tostring(dr.daysLeft).."일")
					else "기한 미확인"
				line1="지금 이야기 · 빚 "..(if dette~=nil then "금화 "..tostring(dette) else "미확인").." · "..deadline
				if dr.failed==true then line2=chapterSummary
				elseif stageKnown==4 and stageDone==4 then line2="네 단계 조건 달성 · 처음 떠난 항구에서 빚 갚기"
				elseif nextStageName then line2="다음 할 일: "..nextStageName
				else line2="빚 튜토리얼 단계 기록 미확인" end
			elseif dr and dr.paid==true then
				line1="지금 이야기 · 빚 갚음"..(if dr.failed==true then " · 기한 경과 기록" else "")
					..(if whole(dr.clues)~=nil then " · 붉은 닻 단서 "..tostring(dr.clues).."개" else "")
				line2=if currentChapterRecord and type(currentChapterRecord.name)=="string"
					then "서막 "..tostring(currentChapter).."장: "..currentChapterRecord.name else chapterSummary
			else
				line1="지금 이야기 · 빚 기록 미확인"
				line2=chapterSummary
			end
			-- Compact landscape: current objective and status record share one responsive summary row.
			-- Both remain visible and all text/state is the existing authoritative content.
			local summaryY=51+receiptHeight
			local summaryHeight=if wasCompactSummary then 74 else 44
			local nowWidth=math.floor((w-18)*0.48)
			local card=block(mounted,"StoryNowCard",UDim2.fromOffset(6,summaryY),
				if wasCompactSummary then UDim2.fromOffset(nowWidth,summaryHeight) else UDim2.new(1,-12,0,44),Color3.fromRGB(70,34,26))
			border(card,GOLD)
			for _,x in {txt(card,"StoryNowLine1",line1,14,true,GOLD,UDim2.fromOffset(10,3),UDim2.new(1,-20,0,if wasCompactSummary then 34 else 20)),
				txt(card,"StoryNowLine2",line2,13,false,INK,UDim2.fromOffset(10,if wasCompactSummary then 37 else 22),UDim2.new(1,-20,0,if wasCompactSummary then 34 else 19))} do
				x.TextWrapped,x.TextTruncate=wasCompactSummary,Enum.TextTruncate.AtEnd
			end
			if not wasCompactSummary then receiptHeight+=48 end

			-- 실제 생활 퀘스트의 완료 건수/단일 진행량만 표시. 서로 다른 목표의 진행량은 합산하지 않는다.
			local byId=ctx.Quests and ctx.Quests.ById
			local function actualLifeQuest(kind)
				local completed=0
				local seen={}
				for _,q in rowsOf("done") do
					local meta=type(q)=="table" and type(q.id)=="string" and byId and byId[q.id]
					if meta and meta.kind==kind and not seen[q.id] then
						seen[q.id]=true;completed+=1
					end
				end
				local current
				for _,q in rowsOf("active") do
					if type(q)=="table" and q.kind==kind and type(q.id)=="string"
						and not seen[q.id] and whole(q.progress)~=nil and whole(q.amount)~=nil and q.amount>0 then
						if not current or q.id<current.id then current=q end
					end
				end
				if current then return tostring(math.min(current.progress,current.amount)).."/"..tostring(current.amount) end
				if completed>0 then return "완료 "..tostring(completed).."건" end
				return nil
			end
			local fishText=actualLifeQuest("catch")
			if not fishText and whole(firstCatch) and firstCatch>=1 and firstCatch<=25 then
				fishText="첫 조업 기록"
			end
			local huntText=actualLifeQuest("hunt")
			local outing=view.landHuntActive
			if not huntText and type(outing)=="table" then
				if outing.status=="settlement_pending" then huntText="정산 대기"
				elseif outing.status=="active" then huntText="활동 진행 중" end
			end
			local cookText=actualLifeQuest("cook")
			local kitchen=view.tavernKitchen
			if not cookText and type(kitchen)=="table" then
				local xp=whole(kitchen.xp)
				if kitchen.phase=="guest_serve" then cookText="제공 대기"
				elseif kitchen.phase=="regional_done" or kitchen.phase=="permit_claim"
					or kitchen.phase=="open" or kitchen.phase=="running" then cookText="제공 기록"
				elseif xp and xp>0 then cookText="경험 "..tostring(xp)
				elseif kitchen.phase=="recipe" then cookText="조리법 단계"
				elseif kitchen.phase=="guest_cook" then cookText="요리 준비" end
			end
			-- 3줄, 58px 증가. 모든 상태는 서버가 제공한 근거 또는 미확인.
			-- 익숙한 좁은 화면에서도 전체 가로폭을 사용하고 새 버튼・탭・원격 호출 없음.
			local progressX=if wasCompactSummary then nowWidth+12 else 6
			local progress=block(mounted,"StoryNowProgress",UDim2.fromOffset(progressX,51+receiptHeight),
				if wasCompactSummary then UDim2.new(1,-progressX-6,0,summaryHeight) else UDim2.new(1,-12,0,54),PANEL)
			border(progress,BRASS)
			local function progressText(name,copy,color,pos,size)
				local t=txt(progress,name,copy,12,false,color,pos,size)
				t.TextWrapped,t.TextTruncate=false,Enum.TextTruncate.AtEnd
				t.TextXAlignment=Enum.TextXAlignment.Center
				return t
			end
			for i,pair in stageOrder do
				local st=stageById[pair[1]]
				local status=if not st then "미확인" elseif st.done then "완료" else "미달"
				local progressWidth=if wasCompactSummary then w-progressX-6 else w
				local label=if pair[1]=="make" and progressWidth<410 then "제작" else pair[2]
				progressText("DebtStage_"..pair[1],label.." "..status,if st and st.done then GOLD else INK,
					UDim2.new((i-1)/4,4,0,if wasCompactSummary then 5 else 1),UDim2.new(1/4,-8,0,if wasCompactSummary then 20 else 16))
			end
			local chapterLine=progressText("CurrentPrologueProgress",chapterSummary,PALE,
				UDim2.fromOffset(8,if wasCompactSummary then 27 else 18),UDim2.new(1,-16,0,if wasCompactSummary then 20 else 17))
			chapterLine.TextXAlignment=Enum.TextXAlignment.Left
			local lifeRows={{"catch","조업",fishText},{"hunt","사냥",huntText},{"cook","요리",cookText}}
			for i,pair in lifeRows do
				progressText("LifeRecord_"..pair[1],pair[2].." "..(pair[3] or "미확인"),if pair[3] then INK else PALE,
					UDim2.new((i-1)/3,4,0,if wasCompactSummary then 50 else 36),UDim2.new(1/3,-8,0,if wasCompactSummary then 20 else 16))
			end
			receiptHeight+=if wasCompactSummary then summaryHeight+4 else 58

			if not row then
				shownDetail=nil
				local empty=txt(mounted,"EmptyActualStories","현재 조건에 맞는 이야기 기록이 없어요.",18,false,PALE,
					UDim2.fromOffset(13,58+receiptHeight),UDim2.new(if tall then 1 else LEFT,-26,0,48))
				if entering then slide(empty,4,.16)
				elseif transition=="filter" and listChanged then playMotion(empty,.15,{TextTransparency=.33},{TextTransparency=0}) end
				return
			end
			local chosen=(retained and row.byId[state.node]) or row.next
			local showMap=retained and state.showMap and row.status~="clue"
			local expanded=true
			local detailKey=host.key..":"..row.key..":"..chosen.id..":"..tostring(showMap==true)..":"..tostring(expanded==true)
			local detailChanged=shownDetail~=detailKey
			shownDetail=detailKey
			local animateDetail=detailChanged and (transition=="detail" or transition=="filter")
			local selectedVisible=chosen.status~="clue"
			local contents=block(mounted,"StoryJournalWidePanels",UDim2.fromOffset(0,53+receiptHeight),UDim2.new(1,0,1,-54-receiptHeight),NAVY)
			local roomHeight=math.max(0,mounted.AbsoluteSize.Y-54-receiptHeight)
			local shelfHeight=math.clamp(math.floor(roomHeight*.35),100,188)
			if tall then shelfHeight=math.min(shelfHeight,math.max(34,roomHeight-68)) end
			if entering then slide(contents,6,.18) end
			local function area(name,pos,size,order)
				local f=block(contents,name,pos,size,PANEL);f.LayoutOrder=order;border(f);return f
			end
			local left=LEFT
			do
				local shelf=area("OneRowPerStory",UDim2.new(),if tall then UDim2.new(1,-6,0,shelfHeight) else UDim2.new(LEFT,-4,1,-1),1)
				shelf.BackgroundColor3=SHELF
				txt(shelf,"StoryListHeader","이야기 "..tostring(#rows).."개",17,true,INK,UDim2.fromOffset(9,2),UDim2.new(1,-18,0,26))
				local sc=list(shelf,"StoryRows",UDim2.fromOffset(5,30),UDim2.new(1,-10,1,-34),"y")
				local listPosition=oldList
				-- An explicit guide/journal deep link must reveal the selected row, not only its detail.
				-- Normal redraws and reading-scene returns retain the player's current scroll.
				if focusKey then
					for i,item in rows do
						if item.key==focusKey then
							local canvasHeight=math.max(0,#rows*68-6)
							-- Fixed 62px rows + 6px gaps: seed the actual canvas before the deferred scroll.
							sc.CanvasSize=UDim2.fromOffset(0,canvasHeight)
							local windowHeight=if tall then shelfHeight-34 else math.max(0,mounted.AbsoluteSize.Y-89-receiptHeight)
							listPosition=Vector2.new(0,math.clamp((i-1)*68,0,math.max(0,canvasHeight-windowHeight)))
							break
						end
					end
				end
				-- Bounded to the visible list around the retained scroll, not every recorded story.
				local firstRow=math.floor((listPosition and listPosition.Y or 0)/68)+1
				local visibleRows=math.ceil((if tall then shelfHeight-34 else math.max(0,mounted.AbsoluteSize.Y-100-receiptHeight))/68)+1
				local endRow=math.min(#rows,math.max(1,firstRow)+visibleRows-1)
				if firstRow>endRow then firstRow=math.max(1,endRow-visibleRows+1) end
				for i, item in rows do
					local branch=branches[i]
					local next=branch.next
					local b=btn(sc,"StoryRow_"..item.key,"",UDim2.new(),UDim2.new(1,-5,0,62),item==host,function()
						update(function()
							if state.key~=item.key then state.node,state.variant=nil,nil end
							state.key,state.expanded,state.showMap=item.key,item.key,false
						end,"detail")
					end)
					b.LayoutOrder=i*2;b:SetAttribute("StoryUniqueKey",item.key)
					b.BackgroundColor3=if item==host then ROW_PICKED else ROW
					local locked=branch.status=="clue" and not branch.teaser
					local status=if locked then "locked" else branch.status
					local category=txt(b,"StoryRowCategory",if locked then "잠김" else CATEGORY_LABEL[item.category] or "독립",12,false,GOLD,UDim2.fromOffset(8,38),UDim2.new(1,-90,0,20))
					category.TextWrapped=false
					local title=if locked then "아직 알려지지 않은 이야기" elseif branch.status=="clue" then branch.teaser
						elseif item.category=="companion" and next.status~="clue" then next.title else item.name
					local name=txt(b,"StoryRowName",title,16,true,INK,UDim2.fromOffset(8,3),UDim2.new(1,-16,0,34))
					name.TextWrapped=true;name.TextTruncate=Enum.TextTruncate.AtEnd
					local badge=block(b,"StoryRowStatusPill",UDim2.new(1,-76,0,37),UDim2.fromOffset(68,21),STATUS_COLOR[status] or ROW)
					local badgeCorner=Instance.new("UICorner");badgeCorner.CornerRadius,badgeCorner.Parent=UDim.new(0,6),badge
					local badgeText=txt(badge,"StoryRowStatus",STATUS_LABEL[status] or "",12,false,INK)
					badgeText.TextXAlignment=Enum.TextXAlignment.Center
					if transition=="filter" and listChanged and i>=firstRow and i<=endRow then
						playMotion(b,.15,{BackgroundTransparency=.27},{BackgroundTransparency=0})
						playMotion(name,.15,{TextTransparency=.33},{TextTransparency=0})
					end

				end
				restore(sc,listPosition)
			end
			if showMap then
			local map=area("StoryJournalMap",if tall then UDim2.fromOffset(0,shelfHeight+6) else UDim2.fromScale(LEFT,0),if tall then UDim2.new(1,-6,1,-shelfHeight-6) else UDim2.new(1-LEFT,-1,1,-1),2)
			btn(map,"ReturnToStoryDetail","기록 보기",UDim2.new(1,-100,0,4),UDim2.fromOffset(93,44),false,function()
				update(function() state.showMap=false end,"detail")
			end)
			txt(map,"StoryMapTitle",if row.status=="done" then "이야기 지도  ·  완료" else "이야기 지도  ·  "..row.next.index.." / "..row.total.." 단계",19,true,INK,UDim2.fromOffset(9,3),UDim2.new(1,-96,0,33))
			local viewport=placeMap(map,row,chosen,host.key)
			if animateDetail then slide(viewport,3,.14) end
			local stages=list(map,"EveryActualStage",UDim2.new(0,6,1,-50),UDim2.new(1,-12,0,45),"x")
			restore(stages,oldSteps)
			local mapWidth=if tall then w-6 else math.floor(w*(1-left))-6
			local stepWidth=math.clamp(math.floor((mapWidth-17-6*(#row.nodes-1))/math.max(1,#row.nodes)),54,112)
			local lockedBranchShown={}
			for i,n in row.nodes do
				local actualBranches=row.shownBranches[n.index] or 0
				if n.suffix and n.status=="clue" then
					if actualBranches>0 or lockedBranchShown[n.index] then continue end
					lockedBranchShown[n.index]=true
				end
				local port=n.portId and ctx.Ports.Ports[n.portId]
				local suffix=actualBranches>1 and n.suffix
				local text=tostring(n.index)..(suffix and string.upper(suffix) or "") .. (if n.status=="clue" then " · 잠김" elseif (n.place or port) then " "..(n.place or port.name) elseif n.status=="done" then " · 완료" else "")
				local b=btn(stages,"StoryStage_"..n.id,text,UDim2.new(),UDim2.fromOffset(stepWidth,44),n.id==chosen.id,function() pick(n,host.key,row.key) end)
				b.LayoutOrder=i;b:SetAttribute("QuestStageId",n.id);b.Active=n.status~="clue"
			end
			return
			end
			local details=area("StoryJournalRightDetail",if tall then UDim2.fromOffset(0,shelfHeight+6) else UDim2.fromScale(LEFT,0),
				if tall then UDim2.new(1,-6,1,-shelfHeight-6) else UDim2.new(1-LEFT,-1,1,-1),3)
			details.BackgroundColor3=PAPER
			local sc=list(details,"StoryJournalDetailBody",UDim2.fromOffset(7,7),UDim2.new(1,-14,1,-13),"y")
			if not detailChanged then restore(sc,oldDetails) end
			if animateDetail then slide(sc,5,.14) end
			if not sc then return end
			local idx=0
			local function right(name,copy,height,px,strong,color)
				idx+=1
				local t=txt(sc,name,copy,px,strong,color or PAPER_INK,UDim2.new(),UDim2.new(1,-5,0,height));t.LayoutOrder=idx
				t.TextYAlignment=Enum.TextYAlignment.Top
				t.AutomaticSize=Enum.AutomaticSize.Y
				return t
			end
			local function rightButton(name,copy,command)
				idx+=1
				local b=btn(sc,name,copy,UDim2.new(),UDim2.new(1,-6,0,44),true,command);b.LayoutOrder=idx
				return b
			end
			local statusText=STATUS_LABEL[row.status] or "단서"
			if not selectedVisible then
				right("SelectedStoryName",if row.teaser then "확인된 단서" else "아직 알려지지 않은 이야기",35,23,true,PAPER_INK)
				local note=right("StoryKnownText",row.teaser or "확인된 단서가 아직 없어요.",42,16,false,PAPER_META)
				if expanded and animateDetail then playMotion(note,.15,{TextTransparency=.33},{TextTransparency=0}) end
				return
			end
			local port=chosen.portId and ctx.Ports.Ports[chosen.portId]
			local place=chosen.place or (port and port.name)
			local category=CATEGORY_LABEL[row.category] or "독립"
			local kicker=right("StoryDetailKicker",category.." 이야기  /  "..(place or row.location or titleFor(AREAS,row.region)).."   ·   "..statusText,23,14,false,PAPER_META)
			right("SelectedStoryName",host.name,30,23,true,PAPER_INK)
			if animateDetail then playMotion(kicker,.15,{TextTransparency=.33},{TextTransparency=0}) end
			if chosen.id==row.next.id and row.status~="done" then
				right("ActualNextObjective","지금 할 일 · "..(chosen.goal or chosen.title),30,17,true,PAPER_INK)
			end
			local companionPortrait=row.artCompanion and ctx.companionArt(row.artCompanion)
			right("SelectedStageHeading",chosen.title.."  ·  "..chosen.index.." / "..row.total.."장",24,15,true,PAPER_META)

			local cue=ctx.motion
			if cue and cue.id and (chosen.questId==cue.id or chosen.id==cue.id or row.id==cue.id) then
				local cueKey=tostring(cue.id)..":"..tostring(cue.step or "")..":"..tostring(cue.clue or false)
				if state.detailCue~=cueKey then
					state.detailCue=cueKey
					local seal=right("StoryNewRecordCue",if cue.clue then "새 단서가 기록됐어요" else "새 기록이 열렸어요",22,14,true,PAPER_META)
					playMotion(seal,.25,{TextTransparency=1},{TextTransparency=0})
				end
			end
			local track=list(sc,"StoryProgressChapters",UDim2.new(),UDim2.new(1,-7,0,46),"x")
			idx+=1;track.LayoutOrder=idx
			local chapters=chapterRepresentatives(row,chosen)
			for index=1,row.total do
				local n=chapters[index]
				if not n then continue end
				local label=tostring(index).."장 · "..(if n.status=="clue" then "잠김" else (STATUS_LABEL[n.status] or "기록"))
				local chapter=btn(track,"StoryChapterProgress_"..index,label,UDim2.new(),UDim2.fromOffset(92,44),n.id==chosen.id,function() pick(n,host.key,row.key) end)
				chapter.Active=n.status~="clue"
				chapter.LayoutOrder=index
			end
			do
				rightButton("ShowStoryReadOnlyMap","현장 지도 보기",function()
					update(function() state.key,state.variant,state.node,state.showMap=host.key,row.key,chosen.id,true end,"detail")
				end)
			end
			local artworkId, artworkAction, monochrome
			local artKnowledge=chosen.knowledge or (row.artKnowledge and ctx.ownsKnowledge(row.artKnowledge) and row.artKnowledge)
			if artKnowledge then
				artworkId=ctx.rewardArtwork(artKnowledge)
				if artworkId then artworkAction=function() ctx.onReward(artKnowledge,false) end end
			end
			if not artworkId and (chosen.battle or (selectedVisible and row.artBattle)) then
				local id=chosen.battle or row.artBattle
				local owned=(view.cardbook or {}).owned or {}
				monochrome=not chosen.battleOwned and (owned[id] or 0)<=0 and id or nil
				if not monochrome then artworkId=ctx.cardArt(id) end
				local proof=chosen.chest or row.route
				if proof or (owned[id] or 0)>0 then artworkAction=function() ctx.onReward(id,true,proof) end end
			end
			if not artworkId and selectedVisible then
				if row.historical then artworkId=ctx.historyArt(row.historical)
				end
			end
			if artworkId or monochrome then
				idx+=1
				local hero=block(sc,"ExistingRightStoryArtwork",UDim2.new(),UDim2.new(1,-5,0,if tall then 122 else 144),NAVY);hero.LayoutOrder=10000
				if monochrome and ctx.drawUnownedBattle then
					local face=block(hero,"ExistingGrayRewardFace",UDim2.fromScale(.5,.5),UDim2.new(1,-8,1,-6),NAVY)
					face.AnchorPoint=Vector2.new(.5,.5);face.ClipsDescendants=true
					local aspect=Instance.new("UIAspectRatioConstraint");aspect.AspectRatio,aspect.Parent=.70,face
					ctx.drawUnownedBattle(face,monochrome)
				else picture(hero,"RegisteredStoryOriginal",artworkId,UDim2.new(),UDim2.fromScale(1,1),true) end
				if artworkAction then
					local inspect=btn(hero,"ReadOriginalStoryArtwork","",UDim2.new(),UDim2.fromScale(1,1),false,artworkAction)
					inspect.BackgroundTransparency=1;inspect.ZIndex=8
					local st=inspect:FindFirstChildOfClass("UIStroke");if st then st.Enabled=false end
				end
			end
			if row.openKind=="portobeloSilver" and selectedVisible and chosen.id==row.next.id and row.status~="done"
				and ctx.Quests.PortobeloSilver and ctx.onPortobeloSilverAction then
				for i,a in ctx.Quests.PortobeloSilver.actions(chosen.questId,view) do
					rightButton("PortobeloSilverAction_"..i,a.label,function()
						ctx.onPortobeloSilverAction(chosen.questId,a.kind,a.value)
					end)
				end
			end
			if selectedVisible and chosen.id==row.next.id and row.status~="done" then
				if row.openKind=="stockholmIron" and ctx.onStockholmIron then
					if chosen.ironBlocked then right("IronActualBlock",chosen.ironBlocked,28,14,false,PAPER_META) end
					local verb=chosen.ironAction
					local navigation=({tavern="주점 단서 열기",field="스톡홀름 철광 보기",sample="철광 표본판 보기"})[verb]
					if navigation then
						rightButton("IronOpenNativeActivity",navigation,function() ctx.onStockholmIron(verb) end)
					elseif verb=="review" or verb=="record" then
						local feedback=right("IronServerFeedback","",18,14,false,PAPER_META)
						local function submit(value)
							local message=ctx.onStockholmIron(verb,value)
							if feedback.Parent and message then feedback.Text=message end
						end
						if verb=="review" then
							for _,find in IronEpisode.Findings do
								rightButton("IronReview_"..find.id,find.label,function() submit(find.id) end)
							end
						else
							for _,key in {"public","sealed"} do
								local path=IronEpisode.Conclusions[key]
								rightButton("IronRecord_"..key,path[3],function() submit(key) end)
							end
						end
					end
				end
				local genericClaim=row.openKind=="localQuest" or row.openKind=="localActivity" or row.openKind=="prologueQuest" or row.openKind=="quest"
				if genericClaim and chosen.questId and chosen.id==chosen.questId and ctx.onClaimJournalQuest and Index.claimableQuest(ctx.Quests,view,chosen.questId) then
					local feedback=right("JournalQuestSettlementFeedback","실제 조건 달성 · 완료 기록을 확인하세요.",22,14,false,PAPER_META)
					rightButton("ClaimActualJournalQuest","완료 기록 및 보상 받기",function()
						local message=ctx.onClaimJournalQuest(chosen.questId)
						if feedback.Parent and message then feedback.Text=message end
					end)
				end
				if genericClaim and chosen.questId and chosen.id==chosen.questId and ctx.onDeliverJournalQuest then
					local delivery,quantity=Index.deliveryTarget(ctx.Quests,view,chosen.questId)
					if delivery then
						local feedback=right("JournalDeliveryFeedback","실제 보유 화물 · "..tostring(quantity).."개 납품 가능",22,14,false,PAPER_META)
						rightButton("TurnInActualJournalQuest",tostring(quantity).."개 납품하기",function()
							local message=ctx.onDeliverJournalQuest(chosen.questId)
							if feedback.Parent and message then feedback.Text=message end
						end)
					end
				end
				local activity=chosen.questId and ctx.journalActivity and ctx.journalActivity(chosen.questId)
				if row.openKind=="tavernRecipe" and ctx.onTavernRecipe then
					rightButton("OpenEarlyTavernKitchen","요리 개발 열기",function() ctx.onTavernRecipe(chosen.portId) end)
				elseif activity and ctx.onOpenJournalActivity then
					rightButton("OpenLinkedJournalActivity",activity,function() ctx.onOpenJournalActivity(chosen.questId) end)
				elseif genericClaim and chosen.questId and chosen.id==chosen.questId and Index.ordinaryQuest(ctx.Quests,chosen.questId) and ctx.journalQuestGoal and ctx.onJournalQuestGoal then
					local action=ctx.journalQuestGoal(chosen.questId)
					if action then rightButton("OpenActualPrologueGoal",action,function() ctx.onJournalQuestGoal(chosen.questId) end) end
				end
			end
			if row.elminaGold then
				local episode=view.elminaGoldEpisode
				local nextAction=episode and episode.nextAction
				if chosen.picked then right("ElminaRecordedDecision",chosen.picked,24,15,false,PAPER_META) end
				if chosen.blocked then right("ElminaFieldBlock",chosen.blocked,24,15,false,PAPER_META) end
				if nextAction and nextAction.id==chosen.id and chosen.id==row.next.id and ctx.onElminaEpisode then
					if nextAction.kind=="choice" then
						for _, option in nextAction.choices do
							rightButton("ElminaDecision_"..option.value,option.label,function() ctx.onElminaEpisode(chosen.id,nextAction.kind,option.value) end)
						end
					else
						local copy=if nextAction.kind=="claim" then "확인한 산지 기록 연결" elseif nextAction.kind=="resurvey" then "사금터에서 산지 재확인" else "사금터 현장 조사"
						rightButton("ElminaFieldRecord",copy,function() ctx.onElminaEpisode(chosen.id,nextAction.kind) end)
					end
				end
			end
			if chosen.knowledge then
				local k=ctx.knowledgeDef(chosen.knowledge)
				if k then right("StoryKnowledgeName","발견 기록 · "..k.name,21,15,true,PAPER_INK) end
				rightButton("ReadStoryKnowledge","백과에서 보기",function() ctx.onReward(chosen.knowledge,false) end)
			end
			if chosen.battle then
				local b=ctx.CB.def(chosen.battle)
				if b then right("StoryBattleRewardName",(chosen.battleSourceLabel or "배틀 카드").." · "..b.name,21,15,true,PAPER_INK) end
			end
			if chosen.battleOwned then rightButton("ReadStoryBattleCard","배틀 카드 자세히",function() ctx.onReward(chosen.battle,true) end)
			elseif chosen.battle and chosen.chest then rightButton("ReadStoryBattleCard","배틀 카드 자세히 · 미보유",function()
				ctx.onReward(chosen.battle,true,chosen.chest)
			end)
			elseif monochrome and artworkAction then rightButton("ReadStoryBattleCard","배틀 카드 자세히 · 미보유",artworkAction) end
			if chosen.chest and ctx.onBattleChest then
				rightButton("ClaimExistingStoryBattleChest",(ctx.Quests.BattleChest.Names[chosen.chestTier] or "배틀 카드").." 상자 열기",function()
					ctx.onBattleChest(chosen.chest,row.storyRegion or row.region,if row.openKind=="legend" then row.id else nil,
						{key=host.key,variant=row.key,node=chosen.id,status="done"})
				end)
			end
			if host.variants then
				local visible={}
				for _,variant in host.variants do
					if variant.rewardCard and variant.status~="clue" and (not state.status or variant.status==state.status)
						and (not state.localOnly or variant.here) then table.insert(visible,variant) end
				end
				if #visible>1 then
					right("SharedStoryBattlePaths","이 이야기의 배틀 경로",22,14,true,PAPER_META)
					for _,variant in visible do
						local b=ctx.CB.def(variant.rewardCard)
						if b then rightButton("ReadActualBattleBranch_"..variant.key,(if variant==row then "•  " else "")..b.name,function()
							update(function() state.key,state.variant,state.node=host.key,variant.key,nil end,"detail")
						end) end
					end
				end
			end
			-- Opening a known existing path only changes this window's reading state, never an action remote.
			if selectedVisible and row.openKind=="rouenOrchard" and chosen.journalDestination and ctx.onRouenOrchard then
				rightButton("OpenRouenOrchardDestination",chosen.journalButton,function()
					ctx.onRouenOrchard(chosen.id,chosen.journalDestination)
				end)
			elseif selectedVisible and row.openKind=="firstWorkshop" and chosen==row.next and chosen.journalDestination and ctx.onFirstWorkshop then
				rightButton("OpenFirstWorkshopDestination",chosen.journalButton,function()
					ctx.onFirstWorkshop(chosen.id,chosen.journalDestination)
				end)
			elseif selectedVisible and row.openKind=="charlestonRice" and chosen==row.next and chosen.journalDestination and ctx.onCharlestonRice then
				rightButton("OpenCharlestonRiceDestination",chosen.journalButton,function()
					ctx.onCharlestonRice(chosen.id,chosen.journalDestination)
				end)
			elseif selectedVisible and openExisting and row.openKind~="charlestonRice" and row.openKind~="firstWorkshop" and row.openKind~="localActivity" and row.openKind~="localQuest" and row.openKind~="rouenOrchard" and row.openKind~="portobeloSilver" and row.openKind~="portugalFishery" and row.openKind~="tavernRecipe" and row.openKind~="stockholmIron" and row.openKind~="prologueQuest" then
				rightButton("ReadExactExistingStoryPath","이야기 경로 보기",function() openExisting(row,chosen) end)
			end
			if row.openKind=="portugalFishery" then
				local portugal=ctx.Quests.PortugalFishery
				if chosen.portugalLanding then right("PortugalActualFisheryLanding",chosen.portugalLanding,24,15,false,PAPER_META) end
				if chosen.portugalDecision then right("PortugalRecordedChoice",chosen.portugalDecision,26,15,false,PAPER_META) end
				if chosen==row.next and chosen.status~="done" then
					local q=ctx.Quests.ById[chosen.questId]
					local here=view.player and view.player.portId
					if here==q.portId and chosen.progressReady and ctx.onPortugalFishery then
						rightButton("RecordPortugalFishery",if q.id==portugal.Voyage then "항해 확인 적기" else "선택 기록하기",
							function() ctx.onPortugalFishery("Claim",q.id) end)
					elseif here==q.portId and q.kind=="choice" and ctx.onPortugalFishery then
						for _, option in q.choices do
							rightButton("PortugalFisheryChoice_"..option.value,option.label,
								function() ctx.onPortugalFishery("StoryChoose",q.id,option.value) end)
						end
					elseif q.id==portugal.Voyage and here==portugal.Origin and chosen.status=="available" and ctx.onNavigate then
						rightButton("PlotPortugalFisheryCrossing","푼샬 항로 보기",function()
							ctx.onNavigate(portugal.Destination,row.region,chosen.index,q.id)
						end)
					end
				end
			end
			-- The selected story's original artwork and full prose follow the actual goal/actions.
			if companionPortrait then
				local portrait=block(sc,"CompanionPortraitFrame",UDim2.new(),UDim2.new(1,-5,0,118),NAVY)
				idx+=1;portrait.LayoutOrder=idx;border(portrait)
				picture(portrait,"RegisteredCompanionPortrait",companionPortrait,UDim2.fromOffset(4,4),UDim2.new(1,-8,1,-8),true)
			end
			right("StoryKnownText",chosen.text or row.teaser or chosen.goal or chosen.title,27,16,false,PAPER_INK)
			-- The current selected node and server-derived status are the only reading authority.
			-- Keep actionable goals, artwork and buttons above the long text, on mobile and wide layouts.
			local scene=chosen.recipeNarrative or StoryNarrative.forStage(chosen.questId,chosen.id,chosen.status)
				or (row.openKind=="portobeloSilver" and ctx.Quests.PortobeloSilver and ctx.Quests.PortobeloSilver.scene(chosen.questId,chosen.status))
			-- Pure read-only scene from the selected, already-visible record. No hidden choices or future rewards.
			local cinematic = scene or chosen.recordedNarrative
			if not cinematic and chosen.questId == chosen.id then
				cinematic=StoryNarrative.forQuest(ctx.Quests,chosen.questId,chosen.status)
			end
			local presentationLines=StoryNarrative.presentation(cinematic)
			if #presentationLines>0 and ctx.onReadJournalScene then
				local readButton
				local function feedback(message)
					if not readButton or not readButton.Parent then return end
					local caption=readButton:FindFirstChild("SharedJournalCaption") or readButton
					caption.Text=message
					task.delay(2.5,function()
						if caption.Parent and caption.Text==message then caption.Text="장면 보기" end
					end)
				end
				readButton=rightButton("ReadJournalAuthoredScene","장면 보기",function()
					local ok,message=ctx.onReadJournalScene(host.key,row.key,chosen.id,chosen.status,chosen.title,chosen.portId,cinematic,feedback)
					if ok==false then feedback(message or "잠시 후 다시 시도") end
				end)
			end
			if cinematic then
				scene=cinematic
				right("StoryNarrativeHeading",if chosen.status=="done" then "마무리 기록" else "이야기 본문",25,18,true,PAPER_META)
				for i,paragraph in scene.prose do
					right("StoryNarrativeParagraph_"..i,paragraph,27,16,false,PAPER_INK)
				end
				for i,line in scene.lines do
					local callout=block(sc,"StoryNarrativeDialogue_"..i,UDim2.new(),UDim2.new(1,-5,0,0),DIALOGUE_PAPER)
					idx+=1;callout.LayoutOrder,callout.AutomaticSize=idx,Enum.AutomaticSize.Y
					local pad=Instance.new("UIPadding")
					pad.PaddingLeft,pad.PaddingRight,pad.PaddingTop,pad.PaddingBottom=UDim.new(0,12),UDim.new(0,8),UDim.new(0,6),UDim.new(0,7)
					pad.Parent=callout
					local flow=Instance.new("UIListLayout");flow.SortOrder,flow.Padding,flow.Parent=Enum.SortOrder.LayoutOrder,UDim.new(0,3),callout
					local speaker=txt(callout,"StoryDialogueSpeaker",line.speaker,14,true,PAPER_META,UDim2.new(),UDim2.new(1,0,0,20))
					local words=txt(callout,"StoryDialogueWords",line.text,16,false,PAPER_INK,UDim2.new(),UDim2.new(1,0,0,25))
					speaker.LayoutOrder,words.LayoutOrder=1,2
					speaker.AutomaticSize,words.AutomaticSize=Enum.AutomaticSize.Y,Enum.AutomaticSize.Y
					words.TextYAlignment=Enum.TextYAlignment.Top
				end
			end
		end
		local queued=false
		local function queueLayout()
			if queued then return end
			queued=true
			task.defer(function()
				queued=false
				local wide,mode,compactSummary=layoutMode(mounted.AbsoluteSize.X,mounted.AbsoluteSize.Y)
				if mounted.Parent and (wide~=wasWide or mode~=wasFilterMode or compactSummary~=wasCompactSummary) then redraw() end
			end)
		end
		mounted:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueLayout)
		queueLayout()
		return mounted
	end
end
return P

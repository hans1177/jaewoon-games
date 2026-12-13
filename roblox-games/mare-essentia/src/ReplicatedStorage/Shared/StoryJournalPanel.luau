--!nonstrict
-- One existing CardAcquisitionWindow body: filtered stories, registered world chart, known artwork/rewards.
local Index=require(script.Parent.StoryJournalIndex)
local P={}
function P.using(rt)
	local Instance,Color3,Enum,UDim,UDim2,Vector2,task=rt.Instance,rt.Color3,rt.Enum,rt.UDim,rt.UDim2,rt.Vector2,rt.task
	local NAVY=Color3.fromRGB(40,29,21)
	local PANEL=Color3.fromRGB(55,40,28)
	local FILL=Color3.fromRGB(66,47,33)
	local INK=Color3.fromRGB(241,227,193)
	local PALE=Color3.fromRGB(216,193,157)
	local GOLD=Color3.fromRGB(228,190,113)
	local BRASS=Color3.fromRGB(153,111,62)
	local MUTED=Color3.fromRGB(114,139,133)
	local STATUS={{"active","진행 중"},{"available","새로 열림"},{"clue","단서"},{"done","완료"}}
	local GROUPS={{false,"모든 이야기"},{"main","본편"},{"battle","배틀"},{"companion","동료"},{"research","연구"},{"history","역사"},{"legend","전설"},{"explore","탐험"}}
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
	local function setVal(options,value)
		for i,v in options do if v[1]==value or (v[1]==false and value==nil) then return options[i%#options+1] end end
		return options[1]
	end
	local function titleFor(options,key)
		for _,x in options do if x[1]==key or (x[1]==false and key==nil) then return x[2] end end
		return options[1][2]
	end

	return function(root,ctx,state,openExisting,services)
		-- Reuse the registered shared tab artwork. Map pins and the actual reward cards keep their own silhouettes.
		local buttonIcons={StoryContinentFilter=2,StoryCategoryFilter=7,StoryCurrentPort=3,StoryContinueOrder=7,
			ReadStoryKnowledge=5,ReadStoryBattleCard=8,ClaimExistingStoryBattleChest=0}
		local function btn(parent,name,copy,pos,size,hot,action)
			local b=baseButton(parent,name,copy,pos,size,hot,action)
			local filter=name:sub(1,12)=="StoryStatus_" or name=="StoryContinentFilter" or name=="StoryCategoryFilter"
				or name=="StoryCurrentPort" or name=="StoryContinueOrder"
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
			local hasIcon=cell~=nil and atlas~=nil
			if hasIcon then
				local icon=picture(b,"SharedJournalIcon",atlas,UDim2.new(0,9,0.5,-10),UDim2.fromOffset(20,20),true)
				icon.ImageRectOffset=Vector2.new((cell%4)*128,math.floor(cell/4)*128)
				icon.ImageRectSize=Vector2.new(128,128)
				icon.ZIndex=b.ZIndex+2
			end
			local left=if hasIcon then 33 else 5
			local words=txt(b,"SharedJournalCaption",copy,14,false,if hot then Color3.fromRGB(52,34,21) else INK,UDim2.fromOffset(left,0),UDim2.new(1,-left-6,1,0))
			words.TextXAlignment=if hasIcon then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
			words.Font,words.ZIndex=Enum.Font.GothamBold,b.ZIndex+3
			b.TextTransparency=1
			return b
		end
		local mounted=block(root,"StoryJournalExistingPane",UDim2.new(),UDim2.fromScale(1,1),NAVY)
		local redraw
		local function update(change)
			change()
			if mounted.Parent then redraw() end
		end
		local function pick(n)
			if n.status=="clue" then return end
			update(function() state.node=n.id end)
		end
		local function placeMap(box,row,selected)
			local world=ctx.AssetIds["CardArt/event_chart_world"]
			local map=block(box,"StoryWorldChartViewport",UDim2.fromOffset(6,38),UDim2.new(1,-12,1,-94),Color3.fromRGB(36,51,56))
			map.ClipsDescendants=true;border(map)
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
			for _,n in row.nodes do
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
				if #good==0 then
					local note=if row.openKind=="legend" and row.id=="ghost_ship" then "정해진 항구가 없어요. 실제 항해 중 안개에서 목격하는 전설입니다." else "기록으로 확인된 장소가 아직 없어요."
					txt(map,"NoConfirmedLocation",note,15,false,PALE,UDim2.fromOffset(12,6),UDim2.new(1,-24,1,-12))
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
				local caption=txt(map,"ExactChartLegend",if calibrated then "기존 해도 · 이야기 연결선" else "항구 좌표 · 이야기 연결선",11,false,PALE,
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
				for _,edge in row.edges do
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
						if math.abs(p.from.x-p.x)<.52 then line(map,"ExistingVoyageOriginLeg",x,y,at.x,at.y,MUTED,1) end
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
					local pin=btn(map,"StoryStagePin_"..p.n.id,number,UDim2.fromOffset(at.ax-22,at.ay-22),UDim2.fromOffset(44,44),current,function() pick(p.n) end)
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
		end

		redraw=function()
			if not mounted.Parent then return end
			local function scrollByName(name)
				local old=mounted:FindFirstChild(name,true)
				return if old and old:IsA("ScrollingFrame") then old.CanvasPosition else nil
			end
			local oldFilters,oldList,oldSteps,oldBody=scrollByName("StoryJournalFilters"),scrollByName("StoryRows"),
				scrollByName("EveryActualStage"),scrollByName("StoryJournalMobileScroll")
			local function restore(frame,pos)
				if pos then task.defer(function() if frame.Parent then frame.CanvasPosition=pos end end) end
			end
			for _, child in mounted:GetChildren() do child:Destroy() end
			local view=ctx.view()
			local gathered=Index.collect(ctx,view)
			if not state.status then
				for _, o in STATUS do
					if #Index.filtered(gathered,{status=o[1]})>0 then state.status=o[1];break end
				end
				state.status=state.status or "active"
			end
			local rows=Index.filtered(gathered,state)
			local host
			for _, r in rows do if r.key==state.key then host=r;break end end
			host=host or rows[1];if host then state.key=host.key end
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
			local row=host and activeBranch(host,state.variant)
			local controls=list(mounted,"StoryJournalFilters",UDim2.fromOffset(0,0),UDim2.new(1,0,0,48),"x")
			restore(controls,oldFilters)
			for i,o in STATUS do
				btn(controls,"StoryStatus_"..o[1],o[2],UDim2.new(),UDim2.fromOffset(76,44),state.status==o[1],function()
					update(function() state.status=o[1];state.key,state.node=nil,nil end)
				end).LayoutOrder=i
			end
			btn(controls,"StoryContinentFilter",titleFor(AREAS,state.region).." ›",UDim2.new(),UDim2.fromOffset(125,44),state.region~=nil,function()
				update(function() local t=setVal(AREAS,state.region); state.region=t[1] or nil;state.node=nil end)
			end).LayoutOrder=5
			btn(controls,"StoryCategoryFilter",titleFor(GROUPS,state.category).." ›",UDim2.new(),UDim2.fromOffset(125,44),state.category~=nil,function()
				update(function() local t=setVal(GROUPS,state.category); state.category=t[1] or nil;state.node=nil end)
			end).LayoutOrder=6
			btn(controls,"StoryCurrentPort","현재 항구",UDim2.new(),UDim2.fromOffset(114,44),state.localOnly,function()
				update(function() state.localOnly=not state.localOnly;state.node=nil end)
			end).LayoutOrder=7
			btn(controls,"StoryContinueOrder",if state.sort=="name" then "이름 순" else "이어갈 순서",UDim2.new(),UDim2.fromOffset(130,44),true,function()
				update(function() state.sort=if state.sort=="name" then nil else "name" end)
			end).LayoutOrder=8
			if not row then
				txt(mounted,"EmptyActualStories","현재 조건에 맞는 이야기 기록이 없어요.",18,false,PALE,UDim2.fromOffset(13,58),UDim2.new(1,-26,0,48))
				return
			end
			local w=math.max(0,mounted.AbsoluteSize.X)
			local tall=w<570
			local chosen=row.byId[state.node] or row.next
			local selectedVisible=chosen.status~="clue"
			local contents
			if tall then contents=list(mounted,"StoryJournalMobileScroll",UDim2.fromOffset(0,53),UDim2.new(1,0,1,-54),"y");restore(contents,oldBody)
			else contents=block(mounted,"StoryJournalWidePanels",UDim2.fromOffset(0,53),UDim2.new(1,0,1,-54),NAVY) end
			local function area(name,pos,size,order)
				local f=block(contents,name,if tall then UDim2.new() else pos, size,PANEL);f.LayoutOrder=order;border(f);return f
			end
			local left,mapFrac=.23,.45
			do
				local shelf=area("OneRowPerStory",UDim2.new(),if tall then UDim2.new(1,-6,0,167) else UDim2.new(left,-6,1,-1),1)
				txt(shelf,"StoryListHeader","이어갈 이야기  ·  "..tostring(#rows),19,true,INK,UDim2.fromOffset(9,3),UDim2.new(1,-18,0,34))
				local sc=list(shelf,"StoryRows",UDim2.fromOffset(5,41),UDim2.new(1,-10,1,-45),"y")
				restore(sc,oldList)
				for i, item in rows do
					local branch=activeBranch(item,if item==host then state.variant else nil)
					local next=branch.next
					local b=btn(sc,"StoryRow_"..item.key,"",UDim2.new(),UDim2.new(1,-5,0,76),item==host,function()
						update(function() state.key,state.node,state.variant=item.key,nil,nil end)
					end)
					b.LayoutOrder=i;b:SetAttribute("StoryUniqueKey",item.key)
					local region=item.location or titleFor(AREAS,item.region)
					txt(b,"StoryRowRegion",region.."   "..branch.progress.." / "..branch.total,12,false,PALE,UDim2.fromOffset(7,3),UDim2.new(1,-14,0,17))
					txt(b,"StoryRowName",item.name,19,true,INK,UDim2.fromOffset(7,22),UDim2.new(1,-14,0,24))
					txt(b,"StoryRowNext",if next.status=="clue" then "단서 확인 필요" else (next.goal or next.title),12,false,PALE,UDim2.fromOffset(7,48),UDim2.new(1,-14,0,25))
				end
			end
			local map=area("StoryJournalMap",UDim2.fromScale(left,0),if tall then UDim2.new(1,-6,0,301) else UDim2.new(mapFrac,-6,1,-1),2)
			txt(map,"StoryMapTitle",if row.status=="done" then "이야기 지도  ·  완료" else "이야기 지도  ·  "..row.next.index.." / "..row.total.." 단계",19,true,INK,UDim2.fromOffset(9,3),UDim2.new(1,-96,0,33))
			placeMap(map,row,chosen)
			local stages=list(map,"EveryActualStage",UDim2.new(0,6,1,-50),UDim2.new(1,-12,0,45),"x")
			restore(stages,oldSteps)
			local mapWidth=if tall then w-6 else math.floor(w*mapFrac)-6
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
				local b=btn(stages,"StoryStage_"..n.id,text,UDim2.new(),UDim2.fromOffset(stepWidth,43),n.id==chosen.id,function() pick(n) end)
				b.LayoutOrder=i;b:SetAttribute("QuestStageId",n.id);b.Active=n.status~="clue"
			end
			local details=area("StoryJournalRightDetail",UDim2.fromScale(left+mapFrac,0),if tall then UDim2.new(1,-6,0,384) else UDim2.new(1-left-mapFrac,-1,1,-1),3)
			local sc=list(details,"StoryJournalDetailBody",UDim2.fromOffset(7,7),UDim2.new(1,-14,1,-13),"y")
			local idx=0
			local function right(name,copy,height,px,strong,color)
				idx+=1
				local t=txt(sc,name,copy,px,strong,color,UDim2.new(),UDim2.new(1,-5,0,height));t.LayoutOrder=idx
				t.TextYAlignment=Enum.TextYAlignment.Top
				t.AutomaticSize=Enum.AutomaticSize.Y
				return t
			end
			local function rightButton(name,copy,command)
				idx+=1
				local b=btn(sc,name,copy,UDim2.new(),UDim2.new(1,-6,0,44),true,command);b.LayoutOrder=idx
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
				elseif row.artCompanion then artworkId=ctx.companionArt(row.artCompanion) end
			end
			if artworkId or monochrome then
				idx+=1
				local hero=block(sc,"ExistingRightStoryArtwork",UDim2.new(),UDim2.new(1,-5,0,if tall then 122 else 144),NAVY);hero.LayoutOrder=idx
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
			right("SelectedStoryName",host.name,26,22,true,INK)
			right("SelectedStageHeading",if selectedVisible then chosen.title else "다음 단계 미확인",22,18,true,GOLD)
			right("StoryKnownText",if selectedVisible then chosen.text or row.teaser or "" elseif row.progress==0 then row.teaser or "확인된 단서가 아직 없어요." else "앞의 기록을 완료하면 다음 장소를 알 수 있어요.",35,14,false,PALE)
			if selectedVisible and chosen.id==row.next.id and row.status~="done" then
				right("ActualNextObjective","지금 할 일 · "..(chosen.goal or chosen.title),25,15,false,INK)
			end
			if chosen.knowledge then
				local k=ctx.knowledgeDef(chosen.knowledge)
				if k then right("StoryKnowledgeName","발견 기록 · "..k.name,21,15,true,INK) end
				rightButton("ReadStoryKnowledge","백과에서 보기",function() ctx.onReward(chosen.knowledge,false) end)
			end
			if chosen.battle then
				local b=ctx.CB.def(chosen.battle)
				if b then right("StoryBattleRewardName",(chosen.battleSourceLabel or "배틀 카드").." · "..b.name,21,15,true,INK) end
			end
			if chosen.battleOwned then rightButton("ReadStoryBattleCard","배틀 카드 자세히",function() ctx.onReward(chosen.battle,true) end)
			elseif chosen.battle and chosen.chest then rightButton("ReadStoryBattleCard","배틀 카드 자세히 · 미보유",function()
				ctx.onReward(chosen.battle,true,chosen.chest)
			end)
			elseif monochrome and artworkAction then rightButton("ReadStoryBattleCard","배틀 카드 자세히 · 미보유",artworkAction) end
			if chosen.chest and ctx.onBattleChest then
				rightButton("ClaimExistingStoryBattleChest","확정 배틀 카드 상자",function()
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
					right("SharedStoryBattlePaths","이 이야기의 배틀 경로",22,14,true,PALE)
					for _,variant in visible do
						local b=ctx.CB.def(variant.rewardCard)
						if b then rightButton("ReadActualBattleBranch_"..variant.key,(if variant==row then "•  " else "")..b.name,function()
							update(function() state.variant,state.node=variant.key,nil end)
						end) end
					end
				end
			end
			-- Opening a known existing path only changes this window's reading state, never an action remote.
			if row.tavernJob and ctx.onTavernAction then
				local job=row.tavernJob
				if job.left then right("TavernDeadline",string.format("기한 %d일 남음",job.left),24,14,true,PALE) end
				if job.blocked then
					right("TavernBlocked",job.blocked,32,14,false,PALE)
				elseif job.kind=="event" then
					for i, choice in job.choices or {} do
						if not choice.locked then
							rightButton("TavernChoice_"..i,choice.label,function()
								ctx.onTavernAction(job,i)
								update(function() end)
							end)
						end
					end
				else
					right("TavernReward",string.format("보상 %d코인 · 명성 +%d",job.coins or 0,job.fame or 0),25,14,true,GOLD)
					rightButton("ContinueTavernStory",if job.kind=="hunt" then "출격" else "납품",function()
						ctx.onTavernAction(job)
						update(function() end)
					end)
				end
				if row.tavernActive then
					local caption=if job.shady then string.format("포기 · 명성 -%d",job.failFame or 0) else "포기"
					rightButton("AbandonTavernStory",caption,function()
						ctx.onTavernAction(job,nil,true)
						update(function() end)
					end)
				end
			elseif selectedVisible and openExisting then
				rightButton("ReadExactExistingStoryPath","이야기 경로 보기",function() openExisting(row,chosen) end)
			end
		end
		local wasWide
		mounted:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local wide=mounted.AbsoluteSize.X>=570
			if wide~=wasWide then wasWide=wide;task.defer(redraw) end
		end)
		task.defer(redraw)
		return mounted
	end
end
return P

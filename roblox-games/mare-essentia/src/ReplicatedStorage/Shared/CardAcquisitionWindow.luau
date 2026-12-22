--!nonstrict
-- A standalone card centre. Both tabs receive authoritative data from the existing game.
local A = require(script.Parent.CardAcquisition)
local JournalPanel = require(script.Parent.StoryJournalPanel)
local Module = {}
-- UI host supplies Roblox constructors; the shared module remains loadable by the existing standalone checks.
function Module.using(runtime: any)
local Instance, Color3, Enum = runtime.Instance, runtime.Color3, runtime.Enum
local UDim, UDim2, Vector2, task = runtime.UDim, runtime.UDim2, runtime.Vector2, runtime.task
local TweenService=runtime.TweenService
local mountJournal = JournalPanel.using(runtime)
local Window = {}
local INK, PALE = Color3.fromRGB(238, 224, 189), Color3.fromRGB(174, 163, 141)
local BACK, PANEL = Color3.fromRGB(26, 31, 34), Color3.fromRGB(36, 43, 46)
local GOLD, EDGE = Color3.fromRGB(168, 125, 68), Color3.fromRGB(112, 100, 80)
local GOOD = Color3.fromRGB(140, 198, 150)
local COLORS = {
	europe = Color3.fromRGB(109, 78, 51), east_asia = Color3.fromRGB(128, 64, 53),
	new_world = Color3.fromRGB(94, 78, 46), middle_east = Color3.fromRGB(113, 92, 39),
	southeast_asia = Color3.fromRGB(57, 96, 72), africa = Color3.fromRGB(102, 71, 46),
	lost = Color3.fromRGB(73, 65, 106), shared = EDGE, neutral = Color3.fromRGB(93,79,77),
}
local CHART = { europe = "west_europe", east_asia = "east_asia", new_world = "south_america", middle_east = "indian_ocean", southeast_asia = "southeast_asia", africa = "mediterranean", pacific = "pacific" }
local PAGE_SIZE = 16
local function block(parent, name, pos, size, bg)
	local f = Instance.new("Frame")
	f.Name, f.Position, f.Size = name, pos, size
	f.BackgroundColor3, f.BorderSizePixel = bg, 0
	f.Parent = parent
	return f
end
local function round(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(0, radius), parent
end
local function label(parent, copy, pos, size, px, bold, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Position, l.Size = 1, pos, size
	l.Text, l.TextSize, l.TextColor3 = copy, px, color or INK
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextXAlignment, l.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Center
	l.TextWrapped, l.TextTruncate = true, Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end
local function button(parent, name, copy, pos, size, bg, action)
	local b = Instance.new("TextButton")
	b.Name, b.Text, b.Position, b.Size = name, copy, pos, size
	b.TextSize, b.Font, b.TextColor3 = 15, Enum.Font.GothamBold, INK
	b.BorderSizePixel, b.BackgroundColor3, b.TextWrapped = 0, bg, true
	b.Parent = parent
	round(b, 7)
	b.Activated:Connect(action)
	return b
end
local function art(parent, id, pos, size, fit)
	if not id then return end
	local image = Instance.new("ImageLabel")
	image.Name, image.Position, image.Size = "RegisteredCardArtwork", pos, size
	image.BackgroundTransparency, image.Image = 1, "rbxassetid://" .. tostring(id)
	image.ScaleType, image.Parent = if fit then Enum.ScaleType.Fit else Enum.ScaleType.Crop, parent
	round(image, 5)
	return image
end
local function clear(parent)
	for _, x in parent:GetChildren() do x:Destroy() end
end
local function scroll(parent, name, pos, size)
	local p = Instance.new("ScrollingFrame")
	p.Name, p.Position, p.Size = name, pos, size
	p.BackgroundTransparency, p.BorderSizePixel = 1, 0
	p.CanvasSize, p.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	p.ScrollingDirection, p.ScrollBarThickness = Enum.ScrollingDirection.Y, 4
	p.Parent = parent
	return p
end
local function layout(parent, distance)
	local l = Instance.new("UIListLayout")
	l.Padding, l.SortOrder, l.Parent = UDim.new(0, distance), Enum.SortOrder.LayoutOrder, parent
end

local function routeLine(row, view, ports)
	if row.leader then
		return if row.source == "archive" then "전투 상황 전용" elseif row.selected then "현재 선택" elseif row.eligible then "선택 가능" else "해당 진영 전용", row.note
	end
	local prefix = if row.owned > 0 then "보유 " .. row.owned .. "장" else "미보유"
	local portDef = row.portId and ports.Ports[row.portId]
	local port = portDef and " · " .. portDef.name or ""
	if row.source == "quest" then
		if row.goal and row.owned > 0 then prefix ..= " · 소장 완료"
		elseif row.questStatus == "done" then prefix ..= " · 퀘스트 완료"
		elseif row.questStatus == "active" then prefix ..= string.format(" · 진행 %d/%d", row.progress or 0, row.amount or 1)
		elseif row.questStatus == "available" then prefix ..= " · 이야기 열림"
		elseif view.player and row.portId ~= view.player.portId then prefix ..= " · 지정 항구 필요"
		else prefix ..= " · 서막 이후 열림" end
		return prefix, row.note .. port
	end
	return prefix, row.note .. port
end

local LONG_POINTS = { {0.10,0.68},{0.29,0.40},{0.48,0.67},{0.68,0.29},{0.88,0.48} }
local SHORT_POINTS = { {0.13,0.68},{0.48,0.43},{0.86,0.61} }
local ICONS = { Voyage={"nav","⛵"}, Cargo={"tradeg","⚖"}, Ground={"explore","⛰"}, Naval={"war","⚔"}, Duel={"gwent","♜"}, Choice={"log","선택"} }
local function connect(parent, a, b, tint, animate)
	-- Render direction a→b. Only a server-confirmed new stage supplies animate.
	local f=block(parent,"RouteConnector",UDim2.new(),UDim2.new(),tint)
	f.AnchorPoint=Vector2.new(0.5,0.5)
	f.BackgroundTransparency=0.18
	round(f,2)
	local t=if animate then 0 else 1
	local function update()
		if not f.Parent then return end
		local w,h=parent.AbsoluteSize.X,parent.AbsoluteSize.Y
		local dx,dy=(b[1]-a[1])*w,(b[2]-a[2])*h
		f.Position=UDim2.fromScale(a[1]+(b[1]-a[1])*t/2,a[2]+(b[2]-a[2])*t/2)
		f.Size=UDim2.fromOffset(math.sqrt(dx*dx+dy*dy)*t,3)
		f.Rotation=math.deg(math.atan2(dy,dx))
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	task.defer(update)
	if animate and TweenService then
		local driver=Instance.new("NumberValue"); driver.Value=0; driver.Parent=f
		driver:GetPropertyChangedSignal("Value"):Connect(function() t=driver.Value; update() end)
		local tween=TweenService:Create(driver,runtime.TweenInfo.new(0.38,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Value=1})
		tween.Completed:Once(function()
			if driver.Parent then t=1; update(); driver:Destroy() end
		end)
		tween:Play()
	end
end

local function pathBlock(list: any, row: any, view: any, ctx: any, accent: any, compact: boolean, picker: any)
	local strip = block(list, "FactionRewardPath_" .. row.id, UDim2.new(), UDim2.new(1, -5, 0, if compact then 264 else 196), PANEL)
	strip.LayoutOrder = -5
	round(strip, 8)
	local route = row.route
	if not route then return end
	local map = block(strip, "ConnectedActivityMap", UDim2.fromOffset(3,3),
		if compact then UDim2.new(1,-6,0,150) else UDim2.new(0.69,-6,1,-32), BACK)
	round(map,6)
	local rights = if compact then block(strip, "SelectedActivity", UDim2.fromOffset(6,153), UDim2.new(1,-12,0,80), BACK)
		else block(strip, "SelectedActivity", UDim2.new(0.69,1,0,3), UDim2.new(0.31,-5,1,-32), BACK)
	round(rights,6)
	local chart = CHART[route.region]
	if chart then
		art(map, ctx.AssetIds["CardArt/event_chart_" .. chart], UDim2.new(), UDim2.fromScale(1, 1))
		local veil = block(map, "CardRewardContrast", UDim2.new(), UDim2.fromScale(1, 1), BACK)
		veil.BackgroundTransparency = 0.54
	end
	picker(map)
	local here = view.player and view.player.portId
	local done, active = row.questStatus == "done", row.questStatus == "active"
	local steps = A.steps(route)
	local finish = #steps
	local mapPoints=if finish==3 then SHORT_POINTS elseif finish==5 then LONG_POINTS else table.create(finish)
	if finish~=3 and finish~=5 then
		for i=1,finish do mapPoints[i]={(i-0.48)/finish,if i%2==1 then 0.68 else 0.34} end
	end
	local progress = if done then finish else if active then (row.progress or 0) else 0
	local origin,relay=ctx.Ports.Ports[route.port].name,ctx.Ports.Ports[route.relay].name
	local finishPort=A.finishPort(route,row.choice)
	local finishName=ctx.Ports.Ports[finishPort].name
	local opensGround=A.groundPort(route)
	local observation=route.observation and ctx.knowledgeDef(route.observation)
	local cargoPort=A.cargoPort(route,row.choice)
	local cargoName=cargoPort and ctx.Ports.Ports[cargoPort].name or relay
	local listing=route.good and ctx.Ports.Goods[route.good]
	local good=listing and listing.name or ""
	local site = ctx.site(route.site,row.questId)
	local leader = ctx.BC.Leaders[route.leader]
	local featured=if not row.goal and route.story=="Don Quixote" then A.FeaturedStory.DonQuixote elseif not row.goal and route.authoredLocal then route else nil
	local descriptions = {
		Voyage = { "항해", origin .. "에서 " .. relay .. "까지 항해" },
		Cargo = { "교역", string.format("%s에 %s %d개 납품", cargoName, good, route.qty or 0) },
		Ground={"지상 탐험",(site and site.name or ctx.Ports.Ports[opensGround].name).." · "..(if observation then observation.name.." 기록 확인" else "탐험 후 귀환")},
		Naval = { "해전", (route.enemy or "정본 해상 조우") .. (route.hunt == "smuggler" and " 나포" or "") },
		Duel = { "진영 대결", finishName .. " · " .. (leader and leader.name or "") .. " 덱에 1승" },
		Choice={"이야기 속 선택",route.Choice or "남은 기록을 누구에게 건넬지 결정한다."},
	}
	for i=1,finish-1 do
		local new=ctx.motion and not ctx.motionUsed and ctx.motion.id==row.questId and ctx.motion.step==i and progress>=i
		if new then ctx.motionUsed=true end
		connect(map,mapPoints[i],mapPoints[i+1],if progress>=i then GOOD else EDGE,new)
	end
	local visual=(route.openingArt and ctx.AssetIds[route.openingArt]) or (featured and featured.artCard and ctx.cardArt(featured.artCard))
		or (if route.authoredLocal then chart and ctx.AssetIds["CardArt/event_chart_"..chart] else ctx.leaderArt(route.leader) or (chart and ctx.AssetIds["CardArt/event_chart_"..chart]))
	if visual then
		art(rights,visual,UDim2.new(1,-47,0,4),UDim2.fromOffset(43,if compact then 38 else 52))
	end
	local status = label(rights, "", UDim2.fromOffset(7,3), UDim2.new(1,-(if visual then 58 else 14),0,21),14,true,GOOD)
	local details = label(rights, "", UDim2.fromOffset(7,25), UDim2.new(1,-(if visual then 58 else 14),0,if compact then 24 else 62),14,true)
	local chests=view.cardAcquisition and view.cardAcquisition.battleChests
	local sealed=chests and chests[row.questId]
	local difficulty=route.difficulty or 4
	local tier=if sealed then sealed.tier elseif difficulty>=5 and #A.steps(route)>=6 then 5 else ctx.Quests.BattleChest.grade(difficulty)
	label(strip,"보상 · "..ctx.Quests.BattleChest.Names[tier].." 배틀 카드 상자",UDim2.new(0,8,1,-29),UDim2.new(1,-138,0,27),13,false,PALE)
	if done and sealed then
		local chest=button(strip,"EarnedStoryBattleChest","상자 열기",UDim2.new(1,-128,1,-37),UDim2.fromOffset(121,34),accent,function()
			ctx.onBattleChest(row.questId,row.region)
		end)
		local key=ctx.Quests.BattleChest.Art[tier]
		art(chest,ctx.AssetIds["CardArt/ui_chest_"..key],UDim2.fromOffset(5,3),UDim2.fromOffset(30,27))
	elseif done and row.owned>0 then
		local reward=button(strip,"ReadExactBattleReward","전투 카드 보기",UDim2.new(1,-111,1,-31),UDim2.fromOffset(104,28),accent,function()
			ctx.onReward(row.id,true)
		end)
		local id=ctx.cardArt(row.id)
		if id then art(reward,id,UDim2.fromOffset(3,3),UDim2.fromOffset(16,22),true) end
	end
	local actionButton, actionFn
	local strokes = {}
	local function pick(i)
		for n, stroke in strokes do stroke.Enabled = n == i end
		local stage = steps[i]
		local current = (not done and i == math.min(progress + 1, finish))
		status.Text = if done and i == finish then "획득 완료" elseif progress >= i or (row.doneSteps and row.doneSteps[stage]) then "완료" elseif current then "지금 할 일" else "앞 단계 필요"
		local afterChoice=route.choiceAfter and route.choiceAfter[row.choice or 0]
		details.Text=if i==finish and (done or progress==finish) and not row.goal then (afterChoice or (featured and featured.ending) or A.routeEnding(route) or descriptions[stage][2])
			elseif featured then (if i==1 then featured.opening else featured[stage] or descriptions[stage][2])
			elseif i==1 and progress==0 then A.routeOpening(route) else descriptions[stage][2]
		actionFn = nil
		local caption = ""
		local function go(id)
			caption = ctx.Ports.Ports[id].name .. " 방향"
			actionFn = function() ctx.onNavigate(id, row.region, i, row.questId) end
		end
		if current then
			if not active and row.questStatus~="available" and stage~="Voyage" then
				if here~=route.port then go(route.port)
				else status.Text=(view.cardAcquisition and view.cardAcquisition.gates and view.cardAcquisition.gates[row.questId]) or "앞 이야기 필요" end
			elseif progress==finish then
				if here~=finishPort then go(finishPort)
				else caption,actionFn="이야기 마무리",function() ctx.onRouteAction("Claim",row,i) end end
			elseif stage == "Voyage" then
				if not active then
					local a=view.cardAcquisition
					if row.goal and row.owned>0 then details.Text="이미 보유한 카드예요"
					elseif row.goal and a and a.tracked~=row.questId then
						caption,actionFn="목표로 지정",function() ctx.onTrackGoal(row.questId,row.region,i) end
					elseif here~=route.port then go(route.port)
					elseif row.questStatus=="available" then
						go(route.relay)
					else
						status.Text=(a and a.gates and a.gates[row.questId]) or "시작 국가 서막 필요"
					end
				elseif here == route.port then go(route.relay)
				else go(route.port) end
			elseif stage=="Duel" then
				if here==finishPort then
					caption,actionFn="대결 시작",function() ctx.onDuel(row.questId,row.region,i) end
				else go(finishPort) end
			elseif stage=="Ground" and here~=opensGround then go(opensGround)
			elseif stage=="Cargo" and cargoPort and here~=cargoPort then go(cargoPort)
			elseif stage~="Ground" and stage~="Cargo" and here~=route.relay then go(route.relay)
			elseif stage == "Cargo" and cargoPort then
				caption, actionFn = "납품하기", function() ctx.onRouteAction("CardAcquisitionDeliver", row, i) end
			elseif stage == "Ground" then
				local info = site and site.cardAcquisition
				if info and info.locked then details.Text = info.locked
				elseif info and info.id == row.questId then
					caption, actionFn = "지상맵 입장", function() ctx.onGround(site, row.region, i) end
				end
			elseif stage=="Naval" then
				caption,actionFn="해상맵 출격",function() ctx.onRouteAction("Hunt",row,i) end
			elseif stage=="Choice" and route.choiceEventId and ctx.onRouteChoice then
				caption,actionFn="이어지는 장면 보기",function() ctx.onRouteChoice(route,route.choiceEventId,row.region,i) end
			end
		end
		if i==finish and progress==finish and not done then status.Text=if here==finishPort then "보상 수령 가능" else finishName.."의 장부에서 수령" end
		actionButton.Text, actionButton.Visible = caption, actionFn ~= nil
	end
	for i, xy in mapPoints do
		local stage = steps[i]
		local finished, ready = progress >= i or (row.doneSteps and row.doneSteps[stage]), not done and i == math.min(progress+1,finish)
		local p = button(map, "RewardActivity_" .. i, "", UDim2.fromScale(xy[1],xy[2]), UDim2.fromOffset(45,45),
			if finished then Color3.fromRGB(43,80,60) elseif ready then accent else Color3.fromRGB(57,64,64), function() pick(i) end)
		p.AnchorPoint = Vector2.new(0.5,0.5)
		round(p,23)
		local used = ctx.activityIcon and ctx.activityIcon(p, ICONS[stage][1])
		if not used then
			local symbol = label(p, ICONS[stage][2], UDim2.new(), UDim2.fromScale(1,1), 25, true)
			symbol.TextXAlignment = Enum.TextXAlignment.Center
		end
		local badge = label(p, if finished then "✓" elseif ready then "•" else "–", UDim2.new(1,-14,1,-14), UDim2.fromOffset(16,16), 12, true)
		badge.TextXAlignment, badge.BackgroundTransparency, badge.BackgroundColor3 = Enum.TextXAlignment.Center, 0, BACK
		round(badge,8)
		local tag = label(map, descriptions[stage][1], UDim2.new(xy[1],-34,xy[2],24), UDim2.fromOffset(68,19), 12, true)
		tag.TextXAlignment = Enum.TextXAlignment.Center
		local stroke = Instance.new("UIStroke")
		stroke.Enabled, stroke.ApplyStrokeMode = false, Enum.ApplyStrokeMode.Border
		stroke.Thickness, stroke.Color, stroke.Parent = 2, Color3.fromRGB(237,196,114), p
		strokes[i] = stroke
	end
	actionButton = button(rights, "CardNextRealAction", "", UDim2.new(0,6,1,-35), UDim2.new(1,-12,0,34), accent, function()
		if actionFn then actionFn() end
	end)
	local initial: number? = tonumber(ctx.initialNode)
	local current: number = math.min(progress + 1,finish)
	pick(if ctx.initialRegion==row.region and initial and strokes[initial] then math.max(initial,current) else current)
end

local function discoveryPath(list: any, story: any, view: any, ctx: any, accent: any, picker: any, region: string, compact: boolean)
	local strip=block(list,"ExistingFieldStory_"..story.key,UDim2.new(),UDim2.new(1,-5,0,237),PANEL)
	strip.LayoutOrder=-5; round(strip,8)
	local map=block(strip,"DiscoveryActivities",UDim2.fromOffset(3,3),if compact then UDim2.new(1,-6,0,129) else UDim2.new(0.73,-6,0,129),BACK)
	round(map,6)
	local chart=story.region and CHART[story.region]
	if chart and not compact then
		local panel=block(strip,"UpperRightStoryHeaderArt",UDim2.new(0.73,3,0,3),UDim2.new(0.27,-6,0,129),BACK)
		round(panel,6)
		art(panel,ctx.AssetIds["CardArt/event_chart_"..chart],UDim2.new(),UDim2.fromScale(1,1))
	end
	if chart then
		art(map,ctx.AssetIds["CardArt/event_chart_"..chart],UDim2.new(),UDim2.fromScale(1,1))
		local contrast=block(map,"ExistingChartContrast",UDim2.new(),UDim2.fromScale(1,1),BACK)
		contrast.BackgroundTransparency=0.49
	end
	picker(map)
	local clue = story.clue
	local initial = story.steps[1] and story.steps[1].q
	local clues = view.cardAcquisition and view.cardAcquisition.clues
	if clue and initial and not (clues and clues[initial.id]) then
		local site=ctx.site(clue.siteId,initial.id)
		local def=ctx.knowledgeDef(clue.cardId)
		local hand=block(map,"UnsolvedStoryClue",UDim2.new(0.16,0,0.55,0),UDim2.fromOffset(45,45),accent)
		round(hand,23)
		ctx.activityIcon(hand,"explore")
		label(map,"첫 발견",UDim2.new(0.16,-2,0.82,0),UDim2.fromOffset(75,20),13,true)
		local mark=label(map,"이야기 잠김",UDim2.new(0.64,0,0.55,0),UDim2.fromOffset(110,38),14,true,PALE)
		mark.TextXAlignment=Enum.TextXAlignment.Center
		connect(map,{0.28,0.72},{0.66,0.72},EDGE)
		local here=view.player and view.player.portId
		local port=ctx.Ports.Ports[initial.portId]
		label(strip,story.teaser,UDim2.fromOffset(8,132),UDim2.new(1,-15,0,48),15,true)
		local entry=if site and site.locked then site.locked else (if site then site.name else port.name).." · "..(def and def.name or "")
		label(strip,entry,UDim2.fromOffset(8,185),UDim2.new(1,-141,0,37),12,false,PALE)
		if here~=initial.portId then
			button(strip,"GoToDiscoveryCluePort",port.name.." 방향",UDim2.new(1,-135,0,184),UDim2.fromOffset(126,44),accent,function()
				ctx.onNavigate(initial.portId,region,1,initial.id)
			end)
		elseif site and site.unlocked and (site.left or 0)>0 then
			button(strip,"ExploreFirstDiscoveryClue","현장 답사",UDim2.new(1,-135,0,184),UDim2.fromOffset(126,44),accent,function()
				ctx.onClue(initial,site,region)
			end)
		end
		return
	end
	local stages=table.clone(story.steps)
	if clue and initial then table.insert(stages,1,{q=initial,firstClue=true}) end
	if story.report then table.insert(stages,{q={id=story.report.id,name=story.report.name},report=story.report}) end
	local reportView=view.cardAcquisition and view.cardAcquisition.report
	local states, ready = {}, nil
	for i, mission in stages do
		local q=mission.q
		local report=mission.report
		states[i]=if mission.firstClue then "done"
			elseif report then (if A.questStatus(view,report.after)=="done" and reportView and reportView.id==report.cardId then reportView.status else "locked")
			else A.questStatus(view,q.id,q)
		if not ready and states[i]~="done" then ready=i end
	end
	local count=#stages
	local dx=1/count
	local points, indexes={},{}
	for i=1,count do
		points[i]={(i-0.5)*dx,0.66}
		if not stages[i].firstClue then indexes[stages[i].q.id]=i end
	end
	if clue and count>1 then
		local new=ctx.motion and not ctx.motionUsed and ctx.motion.clue and ctx.motion.id==initial.id
		if new then ctx.motionUsed=true end
		connect(map,points[1],points[2],GOOD,new)
	end
	for _, edge in story.edges or {} do
		local from,to=indexes[edge.from],indexes[edge.to]
		if from and to then
			local new=ctx.motion and not ctx.motionUsed and not ctx.motion.clue and ctx.motion.id==edge.from and states[from]=="done" and states[to]~="done"
			if new then ctx.motionUsed=true end
			connect(map,points[from],points[to],if states[from]=="done" then GOOD else EDGE,new)
		end
	end
	local details=label(strip,"",UDim2.fromOffset(8,131),UDim2.new(1,-16,0,50),15,true)
	local reward=label(strip,"",UDim2.fromOffset(8,184),UDim2.new(1,-142,0,42),13,false,PALE)
	local buttonAction, doAction, displayedReward
	local function pick(i)
		if displayedReward then displayedReward:Destroy(); displayedReward=nil end
		local mission,q=stages[i],stages[i].q
		if mission.report then
			local report=mission.report
			local def=ctx.knowledgeDef(report.cardId)
			local caption=""
			doAction=nil
			details.Text=if states[i]=="done" then report.closing else report.teaser
			reward.Text=(def and def.name or report.name)
			if states[i]=="done" then
				caption="백과 자세히"; doAction=function() ctx.onReward(report.cardId,false) end
			elseif i==ready and states[i]=="ready" and reportView.facility then
				caption="서재에 보고"; doAction=function() ctx.onReport(report.cardId,region,i,report.after) end
			elseif i==ready and states[i]=="ready" then reward.Text="서재가 있는 항구에서 보고"
			elseif i==ready and reportView and reportView.need~="" then reward.Text="선행 보고: "..reportView.need
			elseif i~=ready then reward.Text="앞 이야기 완료 후 보고" end
			buttonAction.Text,buttonAction.Visible=caption,doAction~=nil
			return
		end
		local fieldId=if mission.firstClue then clue.siteId else q.exploreSite
		local expected=fieldId and ctx.site(fieldId,q.id) or ctx.localDiscovery()
		local port=q.portId and ctx.Ports.Ports[q.portId]
		local here=view.player and view.player.portId
		local id=if mission.firstClue then clue.cardId else q.cardId
		local def=id and ctx.knowledgeDef(id)
		local caption=""
		doAction=nil
		local _,ending=ctx.Quests.Story(q,nil,port and port.name)
		details.Text=if mission.firstClue then story.clueScene or story.teaser
			elseif states[i]=="done" then ending
			else (if story.first then story.teaser else q.story or story.teaser or q.name)
		reward.Text=if states[i]=="done" and def then def.name
			elseif expected then expected.name elseif port then port.name else q.name
		if def and states[i]=="done" then
			displayedReward=button(strip,"ReadExactKnowledgeReward","백과 자세히",UDim2.new(1,-135,0,184),UDim2.fromOffset(126,44),accent,function()
				ctx.onReward(id,false)
			end)
			local artId=ctx.rewardArtwork(id)
			if artId then art(displayedReward,artId,UDim2.fromOffset(3,3),UDim2.fromOffset(22,37),true) end
		end
		if i==ready then
			if port and here~=port.id then
				caption=port.name.." 방향"
				doAction=function() ctx.onNavigate(port.id,region,i,q.id) end
 			elseif expected and expected.unlocked and (expected.left or 0)>0 and (states[i]=="active" or states[i]=="available" or story.first) then
				caption="현장 조사"
				doAction=function() ctx.onDiscover(q,expected,region,i) end
			elseif expected and expected.locked then
				reward.Text=expected.locked
			elseif states[i]=="locked" and not story.first then
				local gates=view.cardAcquisition and view.cardAcquisition.gates
				reward.Text=(gates and gates[q.id]) or "앞 이야기 또는 현장 조건 필요"
			end
		end
		buttonAction.Text,buttonAction.Visible=caption,doAction~=nil
	end
	for i, mission in stages do
		local p=points[i]
		local diameter=if count>6 and compact then 33 else 43
		local node=button(map,"ExistingFieldNode_"..(if mission.firstClue then "clue_" else "")..mission.q.id,"",UDim2.fromScale(p[1],p[2]),UDim2.fromOffset(diameter,diameter),
			if states[i]=="done" then Color3.fromRGB(43,80,60) elseif i==ready then accent else EDGE,function() pick(i) end)
		node.AnchorPoint=Vector2.new(0.5,0.5)
		round(node,22)
		ctx.activityIcon(node,if mission.report then "log" else "explore")
		local badge=label(node,if states[i]=="done" then "✓" elseif i==ready then "•" else "–",UDim2.new(1,-13,1,-13),UDim2.fromOffset(15,15),11,true)
		badge.TextXAlignment,badge.BackgroundTransparency,badge.BackgroundColor3=Enum.TextXAlignment.Center,0,BACK
		round(badge,7)
		local caption=label(map,if mission.firstClue then "첫 발견" else mission.q.name,UDim2.new((i-1)*dx,2,0,108),UDim2.new(dx,-4,0,18),12,true)
		caption.TextXAlignment=Enum.TextXAlignment.Center
	end
	buttonAction=button(strip,"ExploreExistingQuest","",UDim2.new(1,-135,0,184),UDim2.fromOffset(126,44),accent,function()
		if doAction then doAction() end
	end)
	local exact=if ctx.exactLink and ctx.initialQuest then indexes[ctx.initialQuest] else nil
	pick(exact or ready or math.clamp(tonumber(ctx.initialNode) or count,1,count))
end

-- Main campaign uses the original quest, all its original edges and the saved decision.
local function campaignPath(list,story,view,ctx,accent,picker,compact)
	local strip=block(list,"CampaignPath_"..story.key,UDim2.new(),UDim2.new(1,-5,0,296),PANEL)
	strip.LayoutOrder=-5; round(strip,8)
	local map=block(strip,"CampaignActivities",UDim2.fromOffset(3,3),if compact then UDim2.new(1,-6,0,141) else UDim2.new(0.73,-6,0,141),BACK)
	round(map,6)
	local chart=CHART[story.origin]
	if chart then
		art(map,ctx.AssetIds["CardArt/event_chart_"..chart],UDim2.new(),UDim2.fromScale(1,1))
		block(map,"ExistingChartContrast",UDim2.new(),UDim2.fromScale(1,1),BACK).BackgroundTransparency=0.49
	end
	if not compact then
		local picture=block(strip,"UpperRightStoryHeaderArt",UDim2.new(0.73,3,0,3),UDim2.new(0.27,-6,0,141),BACK)
		round(picture,6)
		local chosen=story.artCard and ctx.ownsKnowledge(story.artCard) and ctx.rewardArtwork(story.artCard)
		if not chosen and chart then chosen=ctx.AssetIds["CardArt/event_chart_"..chart] end
		if chosen then art(picture,chosen,UDim2.new(),UDim2.fromScale(1,1)) end
	end
	picker(map)
	local points,states,records,nodes={}, {}, {}, {}
	local active, available, completed
	local decisions=(view.quests and view.quests.choices) or {}
	local endings={}
	for _, id in story.endings do endings[id]=true end
	for _, quest in story.steps do
		local s,live=A.questStatus(view,quest.id,quest)
		local k,val=string.match(quest.needChoice or "","^([%w_]+)=(.+)$")
		if k and decisions[k]~=nil and decisions[k]~=val then continue end
		local num=tonumber(string.match(quest.id,"_(%d)")) or 1
		local fork=if endings[quest.id] and not (k and decisions[k]~=nil) then (string.sub(quest.id,-1)=="a" and 0.46 or 0.86) else 0.65
		points[quest.id]={0.11+(num-1)*0.192,fork}
		states[quest.id],records[quest.id]=s,live
		if s=="active" and not active then active=quest end
		if s=="available" and not available then available=quest end
		if s=="done" then completed=quest end
		table.insert(nodes,quest)
	end
	for _, edge in story.edges do
		local from,to=points[edge.from],points[edge.to]
		if from and to then
			local new=ctx.motion and not ctx.motionUsed and not ctx.motion.clue and ctx.motion.id==edge.from
				and states[edge.from]=="done" and (states[edge.to]=="active" or states[edge.to]=="available")
			if new then ctx.motionUsed=true end
			connect(map,from,to,if states[edge.from]=="done" then GOOD else EDGE,new)
		end
	end
	local body=label(strip,"",UDim2.fromOffset(8,148),UDim2.new(1,-16,0,71),15,true)
	local info=label(strip,"",UDim2.fromOffset(8,224),UDim2.new(1,-145,0,62),13,false,PALE)
	local commands=block(strip,"CampaignActionSlot",UDim2.new(1,-134,0,220),UDim2.fromOffset(126,70),BACK)
	commands.BackgroundTransparency=1
	local function action(name,caption,callback,index)
		button(commands,name,caption,UDim2.fromOffset(0,(index or 0)*34),UDim2.fromOffset(126,if index~=nil then 32 else 46),accent,callback)
	end
	local function pick(q)
		clear(commands)
		local s,live=states[q.id],records[q.id]
		local p=q.portId and ctx.Ports.Ports[q.portId]
		local start,ending=ctx.Quests.Story(q,nil,p and p.name)
		body.Text=if s=="done" then ending elseif q.id==story.first and s=="locked" then story.teaser else start
		info.Text=if s=="done" then (q.result or "이야기 기록 완료") else (q.speaker or story.name)
		local prereq=not q.after or A.questStatus(view,q.after)=="done"
		if q.afterAny then
			local met=false
			for _, id in q.afterAny do if A.questStatus(view,id)=="done" then met=true; break end end
			prereq=prereq and met
		end
		local prologue=view.cardAcquisition and view.cardAcquisition.prologue
		if p and view.player.portId~=p.id and (s=="active" or s=="locked" and prereq and (not q.afterPrologue or prologue)) then
			info.Text=p.name
			action("CampaignNavigate",p.name.." 방향",function() ctx.onNavigate(p.id,"campaign",nil,q.id) end)
		elseif s=="active" or s=="available" then
			if live and (live.progress or 0)>=(q.amount or math.huge) then
				action("CampaignClaim","결과 확인",function() ctx.onCampaign("Claim",q) end)
			elseif q.kind=="deliver" then
				local owned=0
				for _, g in view.goods or {} do if g.id==q.goodId then owned=g.owned or 0; break end end
				local good=ctx.Ports.Goods[q.goodId]
				info.Text=(good and good.name or "").." · "..tostring(owned).."개 보유"
				if owned>0 then action("CampaignDelivery","납품",function() ctx.onCampaign("TurnIn",q) end)
				else action("CampaignTrade","교역소 보기",function() ctx.onCampaign("Trade",q) end) end
			elseif q.kind=="discover_card" then
				local site=ctx.site(q.exploreSite,q.id)
				local inquiry=site and site.storyInquiry
				local fieldReady=inquiry and inquiry.questId==q.id and not inquiry.locked and not inquiry.recordReady
				info.Text=if fieldReady then site.name else (site and ((inquiry and inquiry.locked) or site.locked or site.name) or "현장으로 이동")
				if site and (fieldReady or (site.unlocked and (site.left or 0)>0)) then
					action("CampaignField","현장 조사",function() ctx.onDiscover(q,site,"campaign",nil,false) end)
				end
			elseif q.kind=="choice" and live and live.story2 and not live.story2.picked then
				for i, opt in live.story2.choices or {} do
					action("CampaignChoice_"..opt.value,opt.label,function() ctx.onCampaign("StoryChoose",q,opt.value) end,i-1)
				end
			elseif q.kind=="duel_leader" then
				action("CampaignDuel","대결 시작",function() ctx.onDuel(q.id,"campaign",nil) end)
			elseif q.kind=="war_clear" then
				local running=view.war
				if running and running.id==q.warId and running.next then
					action("CampaignWarNext","해전 이어하기",function() ctx.onCampaign("WarNext",q) end)
				elseif not running then
					local site=q.fieldWarRescue and ctx.site(q.fieldWarRescue.siteId,q.id)
					local rescue=site and site.storyWarRescue
					local index
					if rescue and rescue.questId==q.id then
						if rescue.recordReady then info.Text="절벽 구조 기록 완료 · 함대전은 별개"
						elseif rescue.locked then info.Text=rescue.locked
						else
							info.Text="절벽 구조 · 선택 지상 작전"
							action("CampaignWarRescue","절벽 구조",function() ctx.onDiscover(q,site,"campaign",nil) end,0)
							index=1
						end
					end
					for _, war in view.wars or {} do
						if war.id~=q.warId then continue end
						if war.blocked then info.Text=war.blocked
						else action("CampaignWar",if q.fieldWarRescue then "함대전 출격" else "출격",function() ctx.onCampaign("WarStart",q) end,index) end
						break
					end
				else info.Text="진행 중인 함대전 확인" end
			elseif q.kind=="win" and not view.war then
				action("CampaignSeaBattle","해상 전투",function() ctx.onCampaign("Hunt",q) end)
			end
		elseif s=="done" then
			local prize=q.rewardCardId or q.cardId
			if prize and ctx.ownsKnowledge(prize) then
				action("CampaignExactKnowledge","백과 자세히",function() ctx.onReward(prize,false) end)
			elseif endings[q.id] then
				for _, nextId in ctx.Quests.Followups[q.id] or {} do
					local nextQuest=ctx.Quests.ById[nextId]
					if nextQuest and A.mainChapterOf(nextQuest) and A.mainChapterOf(nextQuest)~=A.mainChapterOf(q) then
						action("CampaignNextChapter","다음 이야기",function() ctx.onStoryLink("quest",nextId) end)
						break
					end
				end
			end
		elseif s=="locked" then
			local hints=view.cardAcquisition and view.cardAcquisition.gates
			info.Text=(hints and hints[q.id]) or "앞 이야기 완료 후 열려요"
		end
	end
	local icon={deliver="tradeg",discover_card="explore",war_clear="war",win="war",choice="log",duel_leader="gwent"}
	for _, q in nodes do
		local p=points[q.id]
		local s=states[q.id]
		local dot=button(map,"Campaign_"..q.id,"",UDim2.fromScale(p[1],p[2]),UDim2.fromOffset(36,36),
			if s=="done" then Color3.fromRGB(43,80,60) elseif s=="active" or s=="available" then accent else EDGE,function() pick(q) end)
		dot.AnchorPoint=Vector2.new(0.5,0.5); round(dot,18)
		ctx.activityIcon(dot,icon[q.kind] or "log")
		local badge=label(dot,if s=="done" then "✓" elseif s=="active" or s=="available" then "•" else "–",
			UDim2.new(1,-13,1,-13),UDim2.fromOffset(15,15),11,true)
		badge.TextXAlignment,badge.BackgroundTransparency,badge.BackgroundColor3=Enum.TextXAlignment.Center,0,BACK
		round(badge,7)
	end
	local exact=ctx.initialQuest and points[ctx.initialQuest] and ctx.Quests.ById[ctx.initialQuest]
	pick(exact or active or available or completed or ctx.Quests.ById[story.first])
end

local function lostChartPath(list,view,ctx,accent,picker,compact)
	local arc=view.lostChartArc
	if not arc then return end
	local pane=block(list,"LostChartJourney",UDim2.new(),UDim2.new(1,-5,0,279),PANEL)
	pane.LayoutOrder=-5; round(pane,8)
	local map=block(pane,"LostChartActualMap",UDim2.fromOffset(3,3),if compact then UDim2.new(1,-6,0,138) else UDim2.new(0.73,-6,0,138),BACK)
	round(map,6)
	local chart=ctx.AssetIds["CardArt/event_chart_west_europe"]
	art(map,chart,UDim2.new(),UDim2.fromScale(1,1))
	block(map,"ExistingChartContrast",UDim2.new(),UDim2.fromScale(1,1),BACK).BackgroundTransparency=0.46
	if not compact then
		local paper=block(pane,"UpperRightStoryHeaderArt",UDim2.new(0.73,3,0,3),UDim2.new(0.27,-6,0,138),BACK)
		round(paper,6)
		local localArt=if ctx.ownsKnowledge("relic_lostchart") then ctx.rewardArtwork("relic_lostchart") elseif ctx.ownsKnowledge("site_pompeii") then ctx.rewardArtwork("site_pompeii") else chart
		art(paper,localArt or chart,UDim2.new(),UDim2.fromScale(1,1))
	end
	picker(map)
	local q=ctx.Quests.ById.q_lost_chart_house
	local e=arc.events
	local clues=arc.clue
	local accepted=e.lc_3 and e.lc_3.done==true
	local legacy=e.lc_1 and e.lc_1.done and arc.edition~=2 and not arc.declined
	local steps={
		{event=e.lc_1,icon="log"},
		{event=e.lc_2,icon="nav"},
		{event=e.lc_3,icon="tradeg"},
		{port="naples",name="화산암 흔적",icon="explore",kind="clue",done=clues,
			text="베네치아 조각의 검은 얼룩은 그을음이 아니었다. 수집가는 나폴리로 떠나기 전, 같은 결의 돌을 베수비오 기슭에서 본 적이 있다고 말했다."},
		{port="naples",name="재 아래 집의 서재",icon="battle",kind="house",done=arc.houseDone,
			text="화산재 거상이 벽화 뒤 서재의 발굴 기록을 막고 있다. 다른 보물이 아닌, 셋째 조각을 꺼낸 바로 그 집의 기록을 확인하자."},
		{event=e.lc_4,icon="log"},
		{event=e.lc_5,icon="log"},
	}
	local ready
	local active=ctx.initialNode
	if ctx.initialQuest==q.id then active=5 end
	for i, s in steps do
		s.met=s.done==true or (s.event and s.event.done==true)
		if not ready and not s.met and not (legacy and (i==4 or i==5)) then ready=i end
	end
	local points={}
	for i=1,7 do points[i]={(i-.5)/7,0.65} end
	for i=1,6 do
		local completed=steps[i].met
		local motion=ctx.motion
		local questEdge=motion and motion.id==q.id and ((i==4 and motion.clue) or (i==5 and not motion.clue))
		local animate=questEdge and completed and ready==i+1 and not ctx.motionUsed
		if animate then ctx.motionUsed=true end
		connect(map,points[i],points[i+1],if completed then GOOD else EDGE,animate)
	end
	local title=label(pane,"",UDim2.fromOffset(8,142),UDim2.new(1,-16,0,24),16,true)
	local body=label(pane,"",UDim2.fromOffset(8,168),UDim2.new(1,-16,0,56),14,false)
	local hint=label(pane,"",UDim2.fromOffset(8,227),UDim2.new(1,-150,0,46),13,false,PALE)
	local control, perform
	local function pick(i)
		local s=steps[i]
		if not s then return end
		local event=s.event
		title.Text=(event and event.title or s.name) or "잃어버린 해도"
		body.Text=(event and (event.ending or event.opening)) or s.text or ""
		hint.Text=if arc.declined and i>1 then "밀사의 의뢰를 거절한 기록이 남았어요" elseif s.met then "이야기 기록 완료"
			elseif legacy and (i==4 or i==5) then "예전 장부로 시작한 항로의 보충 기록"
			elseif i==ready then "지금 이어갈 장" else "앞 이야기와 연결됩니다"
		local caption=""
		perform=nil
		local here=view.player.portId
		local portId=s.port or (event and event.portId)
		if s.met then
			if event and event.reward and ctx.ownsKnowledge(event.reward.id) then
				hint.Text=(if event.reward.rarity=="Legendary" then "전설 · " else "")..event.reward.name
				caption="백과 자세히"; perform=function() ctx.onReward(event.reward.id,false) end
			elseif i==5 and ctx.ownsKnowledge("site_pompeii") then
				caption="현장 기록"; perform=function() ctx.onReward("site_pompeii",false) end
			end
		elseif not arc.declined and (i==ready or (accepted and legacy and (i==4 or i==5))) then
			local port=portId and ctx.Ports.Ports[portId]
			if port and here~=portId then
				caption=port.name.." 방향"
				perform=function() ctx.onLostChartMap(portId,i) end
			elseif s.kind=="clue" then
				local site=ctx.site(q.discoveryClue.siteId,q.id)
				hint.Text=(site and (site.locked or site.name)) or "베수비오 기슭"
				if site and site.unlocked and (site.left or 0)>0 then
					caption="화산암 현장 조사"; perform=function() ctx.onClue(q,site,"europe",i) end
				end
			elseif s.kind=="house" then
				local state=A.questStatus(view,q.id,q)
				local site=ctx.site(q.exploreSite,q.id)
				local room=site and site.storyBossRoom
				if state=="active" and room and room.questId==q.id and room.recordReady then
					caption="조사 결과 확인"; perform=function() ctx.onLostChartClaim(q.id) end
				elseif (state=="available" or state=="active") and room and room.questId==q.id and room.locked==nil then
					caption="폼페이 보스방으로"; perform=function() ctx.onDiscover(q,site,"europe",i,false) end
				else
					local reason=view.cardAcquisition and view.cardAcquisition.gates and view.cardAcquisition.gates[q.id]
					hint.Text=reason or (site and site.locked) or "화산암의 근거부터 확인"
				end
			elseif event and event.blocked==nil then
				caption="장면 이어보기"; perform=function() ctx.onLostChartEvent(event.id,i) end
			elseif event and event.blocked then hint.Text=event.blocked end
		end
		control.Text,control.Visible=caption,perform~=nil
	end
	for i,s in steps do
		local pos=points[i]
		local size=if compact then 33 else 42
		local node=button(map,"LostChartStep_"..tostring(i),"",UDim2.fromScale(pos[1],pos[2]),UDim2.fromOffset(size,size),
			if s.met then Color3.fromRGB(43,80,60) elseif i==ready and not arc.declined then accent else EDGE,function() pick(i) end)
		node.AnchorPoint=Vector2.new(0.5,0.5); round(node,21); ctx.activityIcon(node,s.icon)
		local badge=label(node,if s.met then "✓" elseif i==ready and not arc.declined then "•" else "–",UDim2.new(1,-13,1,-13),UDim2.fromOffset(15,15),11,true)
		badge.TextXAlignment,badge.BackgroundTransparency,badge.BackgroundColor3=Enum.TextXAlignment.Center,0,BACK; round(badge,7)
	end
	control=button(pane,"ProceedLostChart","",UDim2.new(1,-134,0,228),UDim2.fromOffset(126,44),accent,function() if perform then perform() end end)
	pick(math.clamp(tonumber(active) or ready or 7,1,7))
end

local function seaLegendPath(list,legend,view,ctx,accent,picker,compact)
	local strip=block(list,"SeaLegendPath_"..legend.id,UDim2.new(),UDim2.new(1,-5,0,263),PANEL)
	strip.LayoutOrder=-5; round(strip,8)
	local map=block(strip,"LegendActivityMap",UDim2.fromOffset(3,3),if compact then UDim2.new(1,-6,0,130) else UDim2.new(0.73,-6,0,130),BACK)
	round(map,6)
	local chart = if legend.id=="siren" then "mediterranean" else "west_europe"
	art(map,ctx.AssetIds["CardArt/event_chart_"..chart],UDim2.new(),UDim2.fromScale(1,1))
	block(map,"ExistingChartContrast",UDim2.new(),UDim2.fromScale(1,1),BACK).BackgroundTransparency=0.54
	local boss=ctx.Bosses.ById[legend.id]
	if not compact then
		local header=block(strip,"UpperRightStoryHeaderArt",UDim2.new(0.73,3,0,3),UDim2.new(0.27,-6,0,130),BACK)
		round(header,6)
		local existing=if boss and (legend.stage=="tracked" or legend.stage=="complete") then ctx.rewardArtwork(boss.cardId) else nil
		art(header,existing or ctx.AssetIds["CardArt/event_chart_"..chart],UDim2.new(),UDim2.fromScale(1,1))
	end
	picker(map)
	local points={{0.20,0.66},{0.50,0.66},{0.80,0.66}}
	local current=if legend.stage=="unread" then 1 elseif legend.stage=="clue" then 2 elseif legend.stage=="tracked" then 3 else 4
	for i=1,2 do
		local move=ctx.legendMotion and ctx.legendMotion.id==legend.id and ctx.legendMotion.stage==i and current>i
		connect(map,points[i],points[i+1],if current>i then GOOD else EDGE,move)
	end
	local prose=label(strip,"",UDim2.fromOffset(9,133),UDim2.new(1,-18,0,62),15,true)
	local summary=label(strip,"",UDim2.fromOffset(9,199),UDim2.new(1,-138,0,47),13,false,PALE)
	local action, callback
	local function pick(i)
		callback=nil
		local title=""
		prose.Text=if i==1 then legend.clue elseif i==2 then legend.lead elseif current==4 then legend.ending else (boss and boss.summary or legend.lead)
		summary.Text=if i<current then "기록 완료" elseif i>current then "앞 이야기 완료 후 열려요" else legend.blocked or legend.region
		if i==1 and current==1 then
			if legend.canRead then title="단서 확인"; callback=function() ctx.onLegend("read",legend.id) end
			elseif legend.ports and legend.ports[1] then title="항해 지도"; callback=function() ctx.onLegendMap(legend.id,legend.ports[1]) end end
		elseif i==2 and current==2 then
			title="항해 지도"
			callback=function() ctx.onLegendMap(legend.id,legend.ports and legend.ports[1]) end
		elseif i==3 and current==3 then
			if legend.canEncounter then title="전설의 조우"; callback=function() ctx.onLegend("encounter",legend.id) end
			else title="항로 확인"; callback=function() ctx.onLegendMap(legend.id,legend.ports and legend.ports[1]) end end
		elseif i==3 and current==4 and boss and ctx.ownsKnowledge(boss.cardId) then
			title="백과 자세히"; callback=function() ctx.onReward(boss.cardId,false) end
		end
		action.Text,action.Visible=title,callback~=nil
	end
	for i,p in points do
		local node=button(map,"SeaLegendNode_"..tostring(i),"",UDim2.fromScale(p[1],p[2]),UDim2.fromOffset(42,42),
			if i<current then Color3.fromRGB(43,80,60) elseif i==current then accent else EDGE,function() pick(i) end)
		node.AnchorPoint=Vector2.new(0.5,0.5); round(node,21)
		ctx.activityIcon(node,({"log","nav","war"})[i])
		local badge=label(node,if i<current then "✓" elseif i==current then "•" else "–",UDim2.new(1,-13,1,-13),UDim2.fromOffset(15,15),11,true)
		badge.TextXAlignment,badge.BackgroundTransparency,badge.BackgroundColor3=Enum.TextXAlignment.Center,0,BACK
		round(badge,7)
	end
	action=button(strip,"ContinueSeaLegend","",UDim2.new(1,-127,0,200),UDim2.fromOffset(119,46),accent,function()
		if callback then callback() end
	end)
	pick(math.min(3,current))
	if current==4 and legend.canEncounter then
		local revisit=block(list,"LegendReturnVoyage",UDim2.new(),UDim2.new(1,-5,0,59),PANEL)
		revisit.LayoutOrder=-3; round(revisit,8)
		label(revisit,"같은 전설의 항로로 다시 나설 수 있어요.",UDim2.fromOffset(8,4),UDim2.new(1,-143,0,48),13,false,PALE)
		button(revisit,"RevisitStoryEncounter","항로 다시 확인",UDim2.new(1,-135,0,7),UDim2.fromOffset(126,44),accent,function()
			ctx.onLegend("encounter",legend.id)
		end)
	end
	local study=legend.study
	if current==4 and study then
		local turns={
			kraken="기관사는 사라진 촉수보다 부러진 수심계부터 장부에 그렸다. 지나갈 배가 같은 소리에 놀라지 않도록 실제 항로와 목격 시각을 맞춰 적자.",
			sea_serpent="갑판에 남은 두 물자국의 간격이 서로 달랐다. 두 선원의 증언을 대조해, 파도와 바다뱀을 착각한 기록을 새 항로에 남기지 않기로 했다.",
			siren="선원마다 다른 노래를 들었다고 말했다. 선장은 가장 큰 목소리 대신, 암초 밖까지 끝까지 이어진 항적을 보고서에 옮겼다.",
		}
		local appendix=block(list,"SeaLegendAftermath_"..legend.id,UDim2.new(),UDim2.new(1,-5,0,119),PANEL)
		appendix.LayoutOrder=-4; round(appendix,8)
		label(appendix,"후일담 · 돌아온 배의 기록",UDim2.fromOffset(8,3),UDim2.new(1,-16,0,24),15,true)
		label(appendix,turns[legend.id] or legend.ending,UDim2.fromOffset(8,27),UDim2.new(1,-149,0,80),14,false,PALE)
		if study.chest then
			local box=button(appendix,"SeaLegendEarnedBattleChest","상자 열기",UDim2.new(1,-135,0,45),UDim2.fromOffset(126,44),accent,function()
				ctx.onBattleChest(study.chest,"sea_legend",legend.id)
			end)
			art(box,ctx.AssetIds["CardArt/ui_chest_legend"],UDim2.fromOffset(3,5),UDim2.fromOffset(32,33))
		elseif study.done and study.cardId then
			button(appendix,"SeaLegendExactBattleCard","전투 카드 보기",UDim2.new(1,-135,0,45),UDim2.fromOffset(126,44),accent,function()
				ctx.onReward(study.cardId,true)
			end)
		elseif study.canRecord then
			button(appendix,"FinishSeaLegendAftermath","후일담 기록하기",UDim2.new(1,-135,0,45),UDim2.fromOffset(126,44),accent,function()
				ctx.onLegend("record",legend.id)
			end)
		elseif study.canReport then
			button(appendix,"SubmitSeaLegendReport","이야기 안에서 보고",UDim2.new(1,-135,0,45),UDim2.fromOffset(126,44),accent,function()
				ctx.onLegend("report",legend.id)
			end)
		elseif not study.withinRegion or not study.atScholar then
			button(appendix,"FollowSeaLegendReport","전설 해역의 서재",UDim2.new(1,-135,0,45),UDim2.fromOffset(126,44),accent,function()
				ctx.onLegendMap(legend.id,legend.ports and legend.ports[1])
			end)
		else
			label(appendix,if study.needed and study.needed~="" then "선행 보고: "..study.needed else "아직 보고할 조건이 필요해요",
				UDim2.new(1,-131,0,38),UDim2.fromOffset(121,65),12,true,PALE)
		end
	end
end

local function scholarStoryPath(list,story,view,ctx,accent,picker,compact)
	local r=view.scholarStories and view.scholarStories[story.id]
	if not r then return end
	local step=if r.final.found then 4 elseif r.eligible and r.middle.reported then 3 elseif r.eligible then 2 else 1
	local strip=block(list,"ScholarPath_"..story.id,UDim2.new(),UDim2.new(1,-5,0,329),PANEL)
	strip.LayoutOrder=-5; round(strip,8)
	local map=block(strip,"ScholarStoryMap",UDim2.fromOffset(3,3),if compact then UDim2.new(1,-6,0,120) else UDim2.new(0.73,-6,0,120),BACK)
	round(map,6)
	local chart=ctx.AssetIds["CardArt/event_chart_west_europe"]
	art(map,chart,UDim2.new(),UDim2.fromScale(1,1))
	block(map,"ChartContrast",UDim2.new(),UDim2.fromScale(1,1),BACK).BackgroundTransparency=0.54
	if not compact then
		local header=block(strip,"UpperRightStoryHeaderArt",UDim2.new(0.73,3,0,3),UDim2.new(0.27,-6,0,120),BACK)
		round(header,6)
		art(header,ctx.rewardArtwork(if r.final.found then story.final elseif r.middle.found then story.middle else story.entry) or chart,UDim2.new(),UDim2.fromScale(1,1))
	end
	picker(map)
	local nodes={{0.20,0.68},{0.50,0.68},{0.80,0.68}}
	for i=1,2 do
		local active=ctx.studyMotion and ctx.studyMotion.id==story.id and ctx.studyMotion.stage==i and step>i
		connect(map,nodes[i],nodes[i+1],if step>i then GOOD else EDGE,active)
	end
	local prose=label(strip,"",UDim2.fromOffset(8,130),UDim2.new(1,-17,0,58),15,true)
	local status=label(strip,"",UDim2.fromOffset(8,191),UDim2.new(1,-17,0,44),13,false,PALE)
	local action,extra,actionFn,extraFn
	local function run(cb)
		if not cb then return end
		local err=cb()
		if err and status.Parent then status.Text=err end
	end
	local function pick(i)
		actionFn,extraFn=nil,nil
		local caption,choice="",""
		local data=({r.entry,r.middle,r.final})[i]
		local name=ctx.knowledgeDef(data.id)
		prose.Text=if i==1 then (if r.entry.found then story.evidence else story.opening)
			elseif i==2 then story.middleText elseif r.final.found then story.ending else story.finalText
		status.Text=if i<step then "기록 완료" elseif i>step then "앞 이야기를 마치면 열려요" else ""
		if i>step then
			-- The next passage is not narrated before its real prior action.
			prose.Text="앞 장에서 남긴 기록을 갖고 다시 와 주세요."
		elseif data.found and (i<step or r.final.found) then
			caption="백과 자세히"; actionFn=function() ctx.onReward(data.id,false) end
		elseif r.atScholar then
			if i==1 and not data.found then
				status.Text=story.question
				caption,choice=story.answers[1],story.answers[2]
				actionFn=function() return ctx.onStudy("inspect",story.id,1) end
				extraFn=function() return ctx.onStudy("inspect",story.id,2) end
			elseif (i==1 or i==2) and data.canReport then
				status.Text=(name and name.name or "발견 자료").." · 서재 보고"
				caption="한 번에 보고"; actionFn=function() return ctx.onStudy("report",story.id,data.id) end
			elseif i>1 and not data.found then
				caption=if i==2 then "원문 직접 해독" else "대조 연구 마치기"
				actionFn=function() return ctx.onStudy("research",story.id,data.id) end
			elseif data.needs~="" then
				status.Text="먼저 이해: "..data.needs
			else
				status.Text="서재 보고 조건을 확인해 주세요."
			end
		else
			local p=ctx.Ports.Ports[story.port]
			status.Text=(p and p.name or story.port).." 서재에서 이어집니다."
			caption="항해 지도"; actionFn=function() ctx.onStudyMap(story.id,story.port) end
		end
		action.Text,action.Visible=caption,actionFn~=nil
		extra.Text,extra.Visible=choice,extraFn~=nil
	end
	for i,pos in nodes do
		local n=button(map,"ScholarStep_"..tostring(i),"",UDim2.fromScale(pos[1],pos[2]),UDim2.fromOffset(40,40),
			if i<step then Color3.fromRGB(43,80,60) elseif i==step then accent else EDGE,function() pick(i) end)
		n.AnchorPoint=Vector2.new(0.5,0.5); round(n,21); ctx.activityIcon(n,if i==1 then "explore" else "log")
		local badge=label(n,if i<step then "✓" elseif i==step then "•" else "–",UDim2.new(1,-13,1,-13),UDim2.fromOffset(15,15),11,true)
		badge.TextXAlignment,badge.BackgroundTransparency,badge.BackgroundColor3=Enum.TextXAlignment.Center,0,BACK; round(badge,7)
	end
	action=button(strip,"ScholarPrimaryAction","",UDim2.fromOffset(8,241),UDim2.new(1,-16,0,37),accent,function() run(actionFn) end)
	extra=button(strip,"ScholarAlternativeEvidence","",UDim2.fromOffset(8,284),UDim2.new(1,-16,0,37),EDGE,function() run(extraFn) end)
	pick(math.min(3,step))
	local result=r.result
	if result and result.applied then
		local note=block(list,"ScholarResearchOutcome_"..story.id,UDim2.new(),UDim2.new(1,-5,0,132),PANEL)
		note.LayoutOrder=-4; round(note,8)
		label(note,result.nation.." 연구 채택 · 법학",UDim2.fromOffset(8,4),UDim2.new(1,-16,0,25),15,true,GOOD)
		local lines={string.format("연구 원래 명성 +%d · 현재 교역 우호 %d",result.fame,result.reputation)}
		for _, t in result.technology do
			table.insert(lines,string.format("%s 법학 %d점 · 기술 %d단계",t.name,t.points,t.level))
		end
		local lm=result.landmark
		if lm then
			local progress=if lm.built then "완공" elseif lm.eligible then string.format("조건 충족 · 기존 건축비 %d코인",lm.cost)
				else string.format("항구 %d/%d · 기술 %d/%d",lm.harbor,lm.needHarbor,lm.technology,lm.needTechnology)
			table.insert(lines,lm.name.." · "..progress)
		end
		label(note,table.concat(lines,"\n"),UDim2.fromOffset(8,31),UDim2.new(1,-16,0,94),13,false,PALE)
	end
end

local function companionPath(list,story,view,ctx,accent,picker,compact)
	local record=view.companionStories and view.companionStories[story.id]
	if not record then return end
	local pre=record.pre
	local step=if record.done then 5 elseif record.joined or record.active then 4 elseif pre.done or pre.legacy then 3 elseif record.played then 2 else 1
	local pane=block(list,"CrewStory_"..story.id,UDim2.new(),UDim2.new(1,-5,0,275),PANEL)
	pane.LayoutOrder=-5; round(pane,8)
	local map=block(pane,"CompanionStoryMap",UDim2.fromOffset(3,3),if compact then UDim2.new(1,-6,0,126) else UDim2.new(0.73,-6,0,126),BACK)
	round(map,6)
	local chart=CHART[story.region]
	if chart then art(map,ctx.AssetIds["CardArt/event_chart_"..chart],UDim2.new(),UDim2.fromScale(1,1)) end
	block(map,"MapTint",UDim2.new(),UDim2.fromScale(1,1),BACK).BackgroundTransparency=0.53
	if not compact then
		local header=block(pane,"UpperRightStoryHeaderArt",UDim2.new(0.73,3,0,3),UDim2.new(0.27,-6,0,126),BACK)
		round(header,6)
		local id,offset,size=ctx.companionArt(story.id)
		local picture=art(header,id,UDim2.new(),UDim2.fromScale(1,1))
		if picture and offset and size then picture.ImageRectOffset,picture.ImageRectSize=offset,size end
	end
	picker(map)
	local nodes={{0.13,0.68},{0.38,0.68},{0.63,0.68},{0.88,0.68}}
	for i=1,3 do
		local new=ctx.companionMotion and ctx.companionMotion.id==story.id and ctx.companionMotion.stage==i and step>i
		connect(map,nodes[i],nodes[i+1],if step>i then GOOD else EDGE,new)
	end
	local intent=label(pane,"",UDim2.fromOffset(8,130),UDim2.new(1,-17,0,69),15,true)
	local status=label(pane,"",UDim2.fromOffset(8,205),UDim2.new(1,-131,0,62),13,false,PALE)
	local action,callback
	local function pick(index)
		callback=nil
		local title=""
		status.Text=""
		if index>step then intent.Text="먼저 앞 장에서 실제로 만나야 해요."
		elseif index==1 then
			intent.Text=story.opening
			if step>1 then status.Text="첫 만남 기록 완료"
			elseif record.sceneReady then title="원래 장면 보기"; callback=function() ctx.onCompanionScene(story.id) end
			elseif not record.atHome then
				title="항해 지도"; callback=function() ctx.onCompanionMap(story.id,record.home) end
			else status.Text=record.sceneBlocked or "항구에서 사연을 들을 조건을 확인해요" end
		elseif index==2 then
			intent.Text=if pre.done then story.join.ending else story.join.beat
			if pre.legacy and not pre.done then status.Text="이전 정상 합류 기록 보존"
			elseif pre.done or record.joined then status.Text="만남의 현장 기록 완료"
			elseif not record.atHome then
				title="항해 지도"; callback=function() ctx.onCompanionMap(story.id,record.home) end
				status.Text=story.join.hint
			elseif pre.active and pre.progress>=pre.amount then
				title="의뢰 마무리"; callback=function() return ctx.onCompanionAction(story.id,"PreClaim") end
			elseif pre.canDeliver then
				title="실제 납품"; callback=function() return ctx.onCompanionAction(story.id,"PreTurnIn") end
				status.Text=story.join.hint
			elseif (pre.active or pre.available) and pre.site and pre.site.ready then
				title=if pre.site.archive then "현장 재확인" else "현장 조사"
				callback=function() ctx.onCompanionField(story.id) end
			else status.Text=if pre.site and pre.site.blocked then pre.site.blocked else story.join.hint end
		elseif index==3 then
			intent.Text=story.aboard
			if step>3 then status.Text="함께 항해하는 동료"
			elseif record.canRecruit then
				status.Text=string.format("이 동료의 기존 영입비 %d코인",record.fee)
				title="주점에서 영입"; callback=function() ctx.onCompanionRecruit(story.id) end
			else status.Text=record.recruitBlock or "기존 영입 조건을 충족해 주세요" end
		else
			intent.Text=if record.done then record.ending else story.aboard
			if not record.done then
				status.Text=string.format("%s · %d/%d",record.goal,math.min(record.progress,record.amount),record.amount)
				if record.active or record.available then
					if record.active and record.progress>=record.amount then title="결말 기록"; callback=function() return ctx.onCompanionAction(story.id,"Claim") end
					elseif record.canDeliver then title="실제 화물 납품"; callback=function() return ctx.onCompanionAction(story.id,"TurnIn") end
					elseif record.kind=="deliver" and record.goalPort then title="목적지 지도"; callback=function() ctx.onCompanionMap(story.id,record.goalPort) end
					elseif record.kind=="field" then title="탐험 열기"; callback=function() ctx.onCompanionActivity(story.id,"explore") end
					else title="항해 지도"; callback=function() ctx.onCompanionMap(story.id,nil) end end
				else status.Text=string.format("실제 동료 인연 %d/%d · 함께 항해하며 가까워지기",record.affinity,record.needAffinity) end
			else status.Text="동료의 이야기 기록 완료" end
		end
		action.Text,action.Visible=title,callback~=nil
	end
	for i,pos in nodes do
		local n=button(map,"CompanionStoryNode_"..tostring(i),"",UDim2.fromScale(pos[1],pos[2]),UDim2.fromOffset(40,40),
			if i<step then Color3.fromRGB(43,80,60) elseif i==step then accent else EDGE,function() pick(i) end)
		n.AnchorPoint=Vector2.new(0.5,0.5); round(n,21)
		ctx.activityIcon(n,if i==2 then (if story.join.site then "explore" else "tradeg")
			elseif i==4 and record.kind=="deliver" then "tradeg" elseif i==4 and record.kind=="field" then "explore"
			elseif i==4 then "nav" else "log")
		local badge=label(n,if i<step then "✓" elseif i==step then "•" else "–",UDim2.new(1,-13,1,-13),UDim2.fromOffset(15,15),11,true)
		badge.TextXAlignment,badge.BackgroundTransparency,badge.BackgroundColor3=Enum.TextXAlignment.Center,0,BACK; round(badge,7)
	end
	action=button(pane,"ContinueCompanionStory","",UDim2.new(1,-121,0,211),UDim2.fromOffset(112,45),accent,function()
		local err=if callback then callback() else nil
		if err and status.Parent then status.Text=err end
	end)
	pick(math.min(4,step))
end

local function historicalStories(list, view, ctx, accent)
	local history=view.history or {}
	local pending=history.pending
	local selected
	local function show(event, live, order)
		local paper=block(list,"HistoricalStory_"..event.id,UDim2.new(),UDim2.new(1,-6,0,210),PANEL)
		paper.LayoutOrder=order; round(paper,8)
		local visual=ctx.historyArt(event)
		if visual then art(paper,visual,UDim2.new(1,-120,0,4),UDim2.fromOffset(112,69)) end
		label(paper,string.format("%d년 · %s",event.year,event.title),UDim2.fromOffset(8,6),UDim2.new(1,-124,0,35),19,true)
		label(paper,event.text,UDim2.fromOffset(8,51),UDim2.new(1,-17,0,101),14,false)
		if live then
			button(paper,"EnterOriginalHistoricalEvent","기존 사건 장면",UDim2.new(1,-134,1,-52),UDim2.fromOffset(126,43),accent,function()
				ctx.onHistory(event.id)
			end)
		else
			local result=if event.choice then "기록된 선택 · "..event.choice else "역사서 기록 · 선택·보상 없음"
			if event.id=="great_fire" and event.choiceIndex==1 then
				result..=if ctx.ownsKnowledge("arch_baroque") then "\n재건 장부에 이미 보유한 바로크 건축 지식이 남았다." else "\n기금 선택 기록 · 현재 카드 보유 여부 미확인."
				if ctx.ownsKnowledge("arch_baroque") then
					button(paper,"OpenRebuildingArchitecture","백과 자세히",UDim2.new(1,-134,1,-52),UDim2.fromOffset(126,43),accent,function()
						ctx.onReward("arch_baroque",false)
					end)
				end
			elseif event.id=="great_fire" and event.choiceIndex==2 then
				result..="\n재건 장부에 목재 운반을 기록했다."
			end
			label(paper,result,UDim2.fromOffset(8,153),UDim2.new(1,-144,0,47),13,true,PALE)
		end
	end
	if pending then show(pending,true,-2) end
	for _, event in history.chronicle or {} do
		if event.id and event.id==ctx.initialEvent and (not pending or pending.id~=event.id) then selected=event; break end
	end
	if selected then show(selected,false,-1) end
	local order=0
	for _, event in history.chronicle or {} do
		if event.id and event.known and event~=selected and (not pending or pending.id~=event.id) then
			order+=1
			local row=button(list,"HistoricalRecord_"..event.id,string.format("%d년 · %s",event.year,event.title),UDim2.new(),UDim2.new(1,-6,0,46),PANEL,function()
				ctx.onStoryLink("history",event.id)
			end)
			row.LayoutOrder=order
		end
	end
	if not pending and not selected and order==0 then
		label(list,"아직 확인한 역사 이야기가 없어요.",UDim2.new(),UDim2.new(1,-6,0,44),15,true)
	end
end

function Window.mount(root: any, ctx: any)
	local view = ctx.view()
	local regions={}
	for _, id in ctx.BC.FactionOrder do if id~="lost" and id~="neutral" then table.insert(regions,id) end end
	table.insert(regions,"pacific")
	if view.seaLegends then table.insert(regions,"sea_legend") end
	if view.scholarStories then table.insert(regions,"scholar_story") end
	table.insert(regions, "neutral")
	table.insert(regions, "shared")
	table.insert(regions, "history")
	table.insert(regions, "campaign")
	local region = ctx.initialRegion or (view.cardbook or {}).faction or "europe"
	if not table.find(regions, region) then region = "europe" end
	local grade, page, tab = "all", 1, ctx.initialTab or "quests"
	-- The same existing story tab opens the journal by default; authored deep-links keep the original route.
	local journal = ctx.initialJournalFocus~=nil or not (ctx.initialRegion or ctx.initialQuest or ctx.initialEvent or ctx.initialLegend or ctx.initialScholar or ctx.exactLink)
	local journalState = table.clone(ctx.initialJournalFocus or {})
	local initialRoute = ctx.initialQuest and A.ByQuest[ctx.initialQuest]
	local knowledgeStories, knowledgeByQuest = A.knowledgeStories(ctx.Quests)
	local initialKnowledge = ctx.initialQuest and knowledgeByQuest[ctx.initialQuest]
	local chapters,chapterByQuest=A.authoredChapters(ctx.Quests)
	local campaign=ctx.initialQuest and chapterByQuest[ctx.initialQuest]
	local storyKey=if ctx.initialEvent=="lost-chart" or ctx.initialQuest=="q_lost_chart_house" then "lost-chart"
		elseif ctx.initialLegend then "legend:"..ctx.initialLegend
		elseif ctx.initialScholar then "study:"..ctx.initialScholar
		elseif ctx.initialEvent and string.sub(ctx.initialEvent,1,10)=="companion:" then ctx.initialEvent else initialRoute and initialRoute.story or (initialKnowledge and initialKnowledge.key) or (campaign and campaign.key)
	local firstDiscovery = knowledgeByQuest.q_first_discovery
	if not (ctx.initialQuest or ctx.initialRegion or ctx.initialTab) and firstDiscovery and A.questStatus(view,"q_first_discovery")~="done" then
		storyKey=firstDiscovery.key
	end
	if initialKnowledge and initialKnowledge.region then region=initialKnowledge.region end
	if campaign then region="campaign" end
	local targetQuest = initialRoute and initialRoute.goal and initialRoute.id
	local shell = block(root, "CardAcquisitionCentre", UDim2.new(), UDim2.fromScale(1, 1), BACK)
	local header = block(shell, "CardAcquisitionHeader", UDim2.new(), UDim2.new(1, 0, 0, 55), PANEL)
	local headerTitle = label(header, "이야기와 물품 상자", UDim2.fromOffset(12, 0), UDim2.new(1, -104, 1, 0), 24, true)
	local closeButton = button(header, "CloseCardAcquisition", "닫기", UDim2.new(1, -88, 0, 6), UDim2.fromOffset(78, 44), EDGE, ctx.close)
	local activities = ctx.initialJournalFocus and ctx.initialJournalFocus.activities == true or false
	local draw
	local activityButton
	if ctx.mountJournalActivities then
		activityButton = button(header, "JournalActivitiesButton", "활동 안내", UDim2.new(1, -174, 0, 6), UDim2.fromOffset(80, 44), EDGE, function()
			activities = not activities
			draw()
		end)
	end
	local tabs = block(shell, "CardAcquisitionTabs", UDim2.fromOffset(8, 58), UDim2.new(1, -16, 0, 43), BACK)
	local pane = block(shell, "CardAcquisitionBody", UDim2.fromOffset(8, 105), UDim2.new(1, -16, 1, -112), BACK)
	local compactJournalChrome,verticalTabs,lastTabLeft,lastTabTop
	local function coreClearance()
		-- GetInsetArea rects share the CoreUISafeInsets origin, while this shell
		-- fills DeviceSafeInsets. Their difference is the actual clearance.
		local guiService=runtime.GuiService
		if not guiService then return 0,8,0 end
		local ok,device,core,topbar=pcall(function()
			return guiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets),
				guiService:GetInsetArea(Enum.ScreenInsets.CoreUISafeInsets),
				guiService:GetInsetArea(Enum.ScreenInsets.TopbarSafeInsets)
		end)
		if not ok or not device or not core or not topbar then return 0,8,0 end
		return math.max(0,math.ceil(core.Min.Y-device.Min.Y)),
			math.max(8,math.ceil(topbar.Min.X-device.Min.X)+4),
			math.max(0,math.ceil(device.Max.X-topbar.Max.X))
	end
	local function layoutJournalChrome(isStoryJournal)
		local size=shell.AbsoluteSize
		local safeTop,safeLeft,safeRight=coreClearance()
		local vertical=size.X>=780 and size.X>size.Y and size.Y-safeTop>=250
		local compact=isStoryJournal and size.X>=480 and size.X>size.Y
		local reservedRight=if activityButton then 176 else 90
		-- Keep the body height on compact screens if the free part of the Roblox top bar
		-- has room for three readable buttons. Otherwise place the row below CoreGui.
		local topbarFits=compact and safeRight<=8 and size.X-safeLeft-reservedRight>=276
		local left=if not vertical and topbarFits then safeLeft else 8
		local top=if vertical then safeTop+4 elseif compact then (if topbarFits then 4 else safeTop+4) else math.max(58,safeTop+4)
		if compact==compactJournalChrome and vertical==verticalTabs and left==lastTabLeft and top==lastTabTop then return false end
		compactJournalChrome,verticalTabs,lastTabLeft,lastTabTop=compact,vertical,left,top
		-- Only the navigation chrome moves; the vertical journal body stays full height.
		header.Visible=not compact
		local buttonHost=if compact then shell else header
		closeButton.Parent=buttonHost
		closeButton.Position=UDim2.new(1,-88,0,if compact then top else 6)
		if activityButton then
			activityButton.Parent=buttonHost
			activityButton.Position=UDim2.new(1,-174,0,if compact then top else 6)
		end
		tabs.Position=UDim2.fromOffset(left,top)
		tabs.Size=UDim2.new(1,if compact then -left-reservedRight else -16,0,44)
		local bodyTop=top+(if compact then 48 else 47)
		pane.Position=UDim2.fromOffset(8,bodyTop)
		pane.Size=UDim2.new(1,-16,1,-bodyTop-(if compact then 8 else 7))
		if vertical then
			header.Visible=false
			closeButton.Parent=shell
			closeButton.Position=UDim2.new(0,8,1,-52)
			closeButton.Size=UDim2.fromOffset(108,44)
			if activityButton then
				activityButton.Parent=shell
				activityButton.Position=UDim2.fromOffset(8,top+148)
				activityButton.Size=UDim2.fromOffset(108,44)
			end
			tabs.Position,tabs.Size=UDim2.fromOffset(8,top),UDim2.fromOffset(108,144)
			pane.Position,pane.Size=UDim2.fromOffset(124,4),UDim2.new(1,-132,1,-12)
		else
			closeButton.Size=UDim2.fromOffset(78,44)
			if activityButton then activityButton.Size=UDim2.fromOffset(80,44) end
		end
		return true
	end
	local function readExistingPath(row, selected)
		-- This changes only the current reading view. No navigation, acceptance or advance is performed.
		journal, page, targetQuest = false, 1, nil
		ctx.initialNode, ctx.initialQuest,ctx.initialEvent = selected.index,selected.questId,nil
		ctx.exactLink=true
		if row.openKind=="lost" then
			region,storyKey,ctx.initialQuest="europe","lost-chart",nil
		elseif row.openKind=="history" then
			region,storyKey,ctx.initialEvent="history",nil,row.id
		elseif row.openKind=="legend" then
			region,storyKey="sea_legend",row.key
		elseif row.openKind=="scholar" then
			region,storyKey="scholar_story",row.key
		elseif row.openKind=="companion" or row.openKind=="opening" then
			region,storyKey=row.region,row.key
		elseif row.route then
			local def=A.ByQuest[row.route]
			region,storyKey,targetQuest=row.storyRegion or row.region,def and def.story,row.route
		else
			region,storyKey=if row.category=="main" then "campaign" else (if table.find(regions,row.region) then row.region else "europe"),row.key
		end
		ctx.initialRegion=region
		draw()
	end
	local function drawTabs()
		clear(tabs)
		local function tabPosition(index)
			return if verticalTabs then UDim2.fromOffset(0,(index-1)*48) else UDim2.fromScale((index-1)*.34,0)
		end
		local size=if verticalTabs then UDim2.fromOffset(108,44) else UDim2.fromScale(.32,1)
		button(tabs, "QuestTab", "내 저널", tabPosition(1), size, if tab == "quests" then GOLD else PANEL, function()
			if tab ~= "quests" or not journal or activities then tab,journal,activities = "quests",true,false; draw() end
		end)
		button(tabs, "KnowledgeCollectionTab", "지식 수집 보상", tabPosition(2), size, if tab=="knowledge" then GOLD else PANEL, function()
			if tab~="knowledge" then tab="knowledge"; draw() end
		end)
		button(tabs, "CardBoxTab", "물품 상자", tabPosition(3), size, if tab == "box" then GOLD else PANEL, function()
			if tab ~= "box" then tab = "box"; draw() end
		end)
	end
	draw = function()
		if not root.Parent then return end
		local isStoryJournal=tab=="quests" and journal
		layoutJournalChrome(isStoryJournal)
		drawTabs()
		clear(pane)
		pane.BackgroundColor3 = BACK
		headerTitle.Text=if isStoryJournal then "내 저널 · 이야기" else "이야기와 물품 상자"
		headerTitle.TextTransparency=if isStoryJournal then 1 else 0
		if activityButton then
			activityButton.Visible = isStoryJournal
			activityButton.Text = if activities then "활동 닫기" else "활동 안내"
			headerTitle.Size = UDim2.new(1, if activityButton.Visible then -190 else -104, 1, 0)
		end
		if tab == "box" then
			label(pane, "카드 · 개인물품 · 의상", UDim2.fromOffset(9, 0), UDim2.new(1, -18, 0, 44), 15, true)
			local box = block(pane, "CardBoxMount", UDim2.fromOffset(0, 46), UDim2.new(1, 0, 1, -46), BACK)
			if not ctx.mountBox or ctx.mountBox(box) == false then
				label(box, "상자를 열 수 없어요. 잠시 뒤 다시 시도해 주세요.", UDim2.fromOffset(10, 6), UDim2.new(1, -20, 0, 42), 16, true)
			end
			return
		end
		view = ctx.view()
		if tab=="knowledge" then
			headerTitle.Text="지식 수집 보상"
			local chest=ctx.Quests.BattleChest
			local ledger=view.cardAcquisition.knowledgeCollection or {}
			local contents=scroll(pane,"KnowledgeCollectionGrades",UDim2.new(),UDim2.fromScale(1,1))
			layout(contents,5)
			local line=label(contents,"어느 지역이든 같은 등급 · 서로 다른 분야 5장\n서재에 보고하면 같은 등급 상자 · 카드는 그대로",UDim2.new(),UDim2.new(1,-5,0,56),14,true)
			line.LayoutOrder=0
			for tier,name in chest.Names do
				local key=chest.collectionKey(tier)
				local row=block(contents,"KnowledgeCollectionGrade_"..tier,UDim2.new(),UDim2.new(1,-5,0,68),PANEL)
				row.LayoutOrder=tier
				local item=(ledger.progress or {})[key]
				local pending=(view.cardAcquisition.battleChests or {})[key]
				local taken=(ledger.taken or {})[key]
				local count=if taken then 5 else math.min(item and item.count or 0,5)
				label(row,name.." 상자 · "..count.."/5",UDim2.fromOffset(8,3),UDim2.new(1,-115,0,26),16,true)
				local names={}
				for _,id in (if type(taken)=="table" then taken else item and item.ids or {}) do
					local def=ctx.knowledgeDef(id)
					if def then table.insert(names,def.name) end
				end
				local detail=label(row,if #names>0 then table.concat(names," · ") else "등급이 같은 지식카드가 필요해요",
					UDim2.fromOffset(8,32),UDim2.new(1,-16,0,34),12,false,PALE)
				detail.TextWrapped=true
				if pending or (not taken and count==5 and ledger.atScholar) then
					button(row,"OpenKnowledgeCollectionChest",if pending then "상자 열기" else "학자에게 보고",UDim2.new(1,-108,0,4),UDim2.fromOffset(101,28),
						GOLD,function() ctx.onBattleChest(key,region) end)
				elseif taken or count==5 then
					label(row,if taken then "수령 완료" else "서재에서 보고",UDim2.new(1,-108,0,4),UDim2.fromOffset(101,28),13,true,PALE)
				end
			end
			return
		end
		if journal then
			if activities and ctx.mountJournalActivities then
				pane.BackgroundColor3 = Color3.fromRGB(237, 220, 179)
				ctx.mountJournalActivities(pane)
				return
			end
			pane.BackgroundColor3 = BACK
			mountJournal(pane,ctx,journalState,readExistingPath,{connect=connect})
			return
		end
		local width = pane.AbsoluteSize.X
		local railW = if width >= 690 then 166 else 91
		local rail = scroll(pane, "CardAcquisitionRegions", UDim2.new(), UDim2.new(0, railW, 1, 0))
		layout(rail, 5)
		for i, key in regions do
			local b = button(rail, "CardRegion_" .. key, A.RegionNames[key], UDim2.new(), UDim2.new(1, -6, 0, 44),
				if key == region then COLORS[key] or GOLD else PANEL, function()
				region, page, storyKey, targetQuest = key, 1, nil, nil
				draw()
			end)
			b.LayoutOrder = i
		end
		local main = block(pane, "RegionalAcquisitionPage", UDim2.fromOffset(railW + 6, 0), UDim2.new(1, -railW - 6, 1, 0), BACK)
		local faction = ctx.BC.Factions[region]
		local accent = COLORS[region] or EDGE
		local hero = block(main, "RegionalCardIdentity", UDim2.new(), UDim2.new(1, 0, 0, 50), accent)
		round(hero, 7)
		local badge = faction and faction.leader and ctx.leaderArt(faction.leader)
		if badge then art(hero, badge, UDim2.fromOffset(6, 4), UDim2.fromOffset(39, 43)) end
		local x = if badge then 54 else 10
		label(hero, A.RegionNames[region], UDim2.fromOffset(x, 4), UDim2.new(1, -x - 5, 0, 24), 19, true)
		label(hero, if faction then "대륙의 이야기와 현장 기록" else "기록 · 발견 · 전투", UDim2.fromOffset(x, 28), UDim2.new(1, -x - 5, 0, 20), 13, false)
		if region=="history" then
			local records=scroll(main,"HistoricalStoryRecords",UDim2.fromOffset(0,56),UDim2.new(1,0,1,-58))
			layout(records,5); historicalStories(records,view,ctx,accent)
			return
		end
		local route = A.ByRegion[region]
		local choices, series = {}, nil
		for _, arc in A.CompanionStories do
			if arc.region==region and view.companionStories and view.companionStories[arc.id] then
				local choice={key="companion:"..arc.id,name=arc.name,teaser=arc.opening,origin=arc.region,companion=arc}
				table.insert(choices,choice)
				if storyKey==choice.key then series=choice end
			end
		end
		if region=="europe" and view.lostChartArc then
			local chart={key="lost-chart",name="잃어버린 해도",teaser="왕립학회의 밀사가 문을 닫았다. 대서양 너머로 이어진 항로를 본 사람은 한 장의 해도를 셋으로 나눴다고 했다.",lostChart=true}
			table.insert(choices,chart)
			if storyKey==chart.key then series=chart end
		end
		if region=="scholar_story" or region=="europe" then
			for _, arc in A.ScholarStories do
				if view.scholarStories and view.scholarStories[arc.id] then
					local choice={key="study:"..arc.id,name=arc.name,teaser=arc.opening,origin=arc.region,study=arc}
					table.insert(choices,choice)
					if storyKey==choice.key or (region=="scholar_story" and not storyKey) then series=choice; storyKey=choice.key end
				end
			end
		end
		if region=="campaign" then
			for _, story in chapters do
				table.insert(choices,story)
				if storyKey==story.key then series=story end
			end
			if not series and chapters[1] then series=chapters[1]; storyKey=series.key end
		else
			table.insert(choices,{key="journal",name="이어갈 이야기",teaser="선장의 장부에 끝내지 못한 이야기가 남아 있다."})
		end
		for _, story in knowledgeStories do
			local nation=story.startNation and ctx.Ports.Nations[story.startNation]
			if nation and (not view.player or view.player.nation~=nation.name) then continue end
			if region~="campaign" and (story.first or story.region==region) then
				table.insert(choices,story)
				if storyKey==story.key then series=story end
			end
		end
		if route then table.insert(choices,{key="",name=route.name,route=route,teaser=A.RouteTeasers[region]}) end
		if region=="sea_legend" then
			for _, id in {"kraken","sea_serpent","siren","ghost_ship"} do
				local legend=view.seaLegends and view.seaLegends[id]
				if legend then
					local routeChoice={key="legend:"..id,name=legend.title or legend.name,teaser=legend.clue,legend=legend}
					table.insert(choices,routeChoice)
					if storyKey==routeChoice.key or not storyKey then series=routeChoice; storyKey=routeChoice.key end
				end
			end
		end
		local storyList = A.stories(ctx.BC,ctx.CB,region)
		if region == "neutral" and not storyKey and storyList[1] then storyKey=storyList[1].key end
		for _, story in storyList do
			table.insert(choices,story)
			if storyKey == story.key then series = story end
		end
		local currentStoryName = "이야기 선택"
		for _, story in choices do if story.key == (storyKey or "") then currentStoryName = story.name end end
		local function picker(parent)
			local flyout
			local control = button(parent,"StorySelector",currentStoryName,UDim2.fromOffset(8,5),UDim2.fromOffset(168,34),accent,function()
				if flyout then flyout:Destroy(); flyout=nil; return end
				flyout = Instance.new("ScrollingFrame")
				flyout.Name,flyout.Position,flyout.Size = "StoryCandidates",UDim2.fromOffset(8,42),UDim2.new(0.92,0,0,math.min(145,#choices*73+5))
				flyout.BackgroundColor3,flyout.BorderSizePixel,flyout.ScrollBarThickness = BACK,0,3
				flyout.ZIndex = 24
				flyout.CanvasSize,flyout.AutomaticCanvasSize = UDim2.new(),Enum.AutomaticSize.Y
				flyout.Parent = parent
				round(flyout,6)
				for i, story in choices do
					local child = button(flyout,"StoryChannel_"..story.key,story.name,UDim2.fromOffset(4,(i-1)*73+2),UDim2.new(1,-9,0,69),PANEL,function()
						storyKey,page,targetQuest = story.key ~= "" and story.key or nil,1,nil
						draw()
					end)
					child.ZIndex = 25
					child.Text = ""
					local storyName = label(child,story.name,UDim2.fromOffset(7,3),UDim2.new(1,-14,0,20),15,true)
					local route = story.route
					local origin = route and ctx.Ports.Ports[route.port]
					local relay = route and ctx.Ports.Ports[route.relay]
					local where = if origin and relay then (if origin.id==relay.id then origin.name else origin.name .. " → " .. relay.name)
						elseif story.origin and A.RegionNames[story.origin] then A.RegionNames[story.origin] else ""
					local location = label(child,where,UDim2.fromOffset(7,21),UDim2.new(1,-14,0,15),11,false,PALE)
					local teaser = label(child,story.teaser or "",UDim2.fromOffset(7,37),UDim2.new(1,-14,0,27),12,false,INK)
					storyName.ZIndex,location.ZIndex,teaser.ZIndex = 26,26,26
				end
			end)
			control.ZIndex = 20
			control.Visible = #choices > 0
		end
		local rows = {}
		for _, row in A.catalog(ctx, view) do
			local inStory = if series then (series.series and table.find(series.series,row.id)~=nil or false)
				else row.region==region
			if inStory and (grade == "all" or row.grade == grade) then table.insert(rows, row) end
		end
		local list = scroll(main, "CardAcquisitionList", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -102))
		layout(list, 5)
		local filters = block(list,"CardAcquisitionGrades",UDim2.new(),UDim2.new(1,-6,0,38),BACK)
		filters.LayoutOrder = -2
		for i, filter in A.Bands do
			button(filters,"CardGrade_"..filter[1],filter[2],UDim2.fromScale((i-1)/#A.Bands,0),UDim2.new(1/#A.Bands,-2,1,0),
				if grade == filter[1] then accent else PANEL,function() grade,page=filter[1],1; draw() end)
		end
		-- The region path is a short connected sequence, separate from the reference cards below.
		local routeQuest = targetQuest or (if series then (series.route and series.route.id) else A.questId(region))
		if storyKey=="journal" then
			journal=true;draw();return
		elseif series and series.lostChart then
			filters.Visible=false
			lostChartPath(list,view,ctx,accent,picker,width<520)
			return
		elseif series and series.companion then
			filters.Visible=false
			companionPath(list,series.companion,view,ctx,accent,picker,width<520)
			return
		elseif series and series.study then
			filters.Visible=false
			scholarStoryPath(list,series.study,view,ctx,accent,picker,width<520)
			return
		elseif series and series.campaign then
			filters.Visible=false
			campaignPath(list,series,view,ctx,accent,picker,width<520)
			return
		elseif series and series.knowledge then
			filters.Visible=false
			discoveryPath(list,series,view,ctx,accent,picker,region,width<520)
		elseif series and series.legend then
			filters.Visible=false
			seaLegendPath(list,series.legend,view,ctx,accent,picker,width<520)
			return
		elseif routeQuest then
			for _, row in A.catalog(ctx,view) do
				if row.questId == routeQuest then pathBlock(list,row,view,ctx,accent,width < 520,picker); break end
			end
		elseif series then
			local pending = block(list,"PendingStory",UDim2.new(),UDim2.new(1,-6,0,92),PANEL)
			pending.LayoutOrder = -5
			picker(pending)
			label(pending,(series.teaser or series.name) .. " · 확정 항로 준비 중",UDim2.fromOffset(8,44),UDim2.new(1,-16,0,42),13,true)
		end
		local total = math.max(1, math.ceil(#rows / PAGE_SIZE))
		page = math.clamp(page, 1, total)
		if #rows == 0 and not (series and series.knowledge) then
			label(list, "이 등급의 확인된 카드가 없어요.", UDim2.fromOffset(8, 4), UDim2.new(1, -16, 0, 44), 16, true)
		end
		for i = (page - 1) * PAGE_SIZE + 1, math.min(#rows, page * PAGE_SIZE) do
			local row = rows[i]
			local box = block(list, "CardAcquisition_" .. (if row.leader then "leader_" else "battle_") .. row.id, UDim2.new(), UDim2.new(1, -5, 0, 100), PANEL)
			box.LayoutOrder = i
			round(box, 6)
			local asset = if row.leader then ctx.leaderArt(row.id) else ctx.cardArt(row.id)
			if asset then art(box, asset, UDim2.fromOffset(5, 7), UDim2.fromOffset(50, 84), true) end
			local indent = if asset then 60 else 9
			local status, detail = routeLine(row, view, ctx.Ports)
			label(box, A.BandNames[row.grade] .. " · " .. row.name, UDim2.fromOffset(indent, 5), UDim2.new(1, -indent - 5, 0, 27), 17, true)
			label(box, status, UDim2.fromOffset(indent, 34), UDim2.new(1, -indent - 6, 0, 19), 14, true, (row.owned or 0) > 0 and GOOD or PALE)
			label(box, detail, UDim2.fromOffset(indent, 54), UDim2.new(1, -indent - (if row.questId then 83 else 6), 0, 40), 14, false)
			if row.questId then
				button(box, "OpenActualQuest", if row.goal then "목표" else "항로", UDim2.new(1,-74,0,54), UDim2.fromOffset(67,42),accent,function()
					targetQuest = row.questId
					draw()
					local current = pane:FindFirstChild("RegionalAcquisitionPage")
					local currentList = current and current:FindFirstChild("CardAcquisitionList")
					if currentList then currentList.CanvasPosition = Vector2.zero end
				end)
			end
		end
		if series and series.knowledge then return end
		local nav = block(main, "AcquisitionPages", UDim2.new(0, 0, 1, -46), UDim2.new(1, 0, 0, 43), BACK)
		button(nav, "PreviousAcquisitionPage", "이전", UDim2.new(), UDim2.fromOffset(61, 42), PANEL, function()
			if page > 1 then page -= 1; draw() end
		end)
		label(nav, page .. " / " .. total, UDim2.fromOffset(69, 0), UDim2.new(1, -138, 1, 0), 14, false)
		button(nav, "NextAcquisitionPage", "다음", UDim2.new(1, -62, 0, 0), UDim2.fromOffset(62, 42), PANEL, function()
			if page < total then page += 1; draw() end
		end)
	end
	task.defer(draw)
	local function refreshChrome()
		if root.Parent and layoutJournalChrome(tab=="quests" and journal) then drawTabs() end
	end
	shell:GetPropertyChangedSignal("AbsoluteSize"):Connect(refreshChrome)
	if runtime.GuiService and runtime.GuiService.GetPropertyChangedSignal then
		local insetChanged=runtime.GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(refreshChrome)
		shell.Destroying:Connect(function() insetChanged:Disconnect() end)
	end
	local lastCompact
	pane:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local compact = pane.AbsoluteSize.X < 690
		if compact ~= lastCompact then lastCompact = compact; if tab ~= "box" then task.defer(draw) end end
	end)
	return shell
end

return Window
end
return Module

--!nonstrict
-- Read-only journal projection of existing authored stories; never accepts, travels or awards.
local J = {}
local ORDER = { Voyage="항해", Cargo="교역", Ground="현장 조사", Naval="해전", Duel="카드 대결" }
local rank={active=1,available=2,clue=3,done=4}
function J.project(lat,lon)
	-- Logical position only. Never map this uncorrected coordinate onto an illustrated shore.
	return (31+(lon+180)*1522/360)/1587,(98+(80.6-lat)*822/145.4)/991
end

-- Painted world chart anchors sampled against the exact 1920x1080 original; presentation only.
-- Uncalibrated cities still retain authoritative lat/lon in the journal's separate schematic.
local PAINTED_WORLD={london={897,272},lisbon={827,368},amsterdam={923,263},venice={960,327},naples={969,358},
	barcelona={885,344},valencia={875,356}}
function J.worldArtAnchor(portId)
	local p=PAINTED_WORLD[portId]
	if p then return p[1]/1920,p[2]/1080 end
	return nil,nil
end

-- Registration-gated optional originals. Formula and extents match each rendered coastline.
local REGIONAL={
	["CardArt/event_chart_north_america"]={31,53,43,-100,-4000,2301.815144766147,.2245},
	["CardArt/event_chart_oceania"]={-15,-39,-25,149,-4550,2071.002227171492,.19736263736263737},
	["CardArt/event_chart_cape_indian_ocean"]={-7,-31,-17,39.5,-4420,2363.8307349665924,.20316742081447964},
}
function J.regionalAnchor(key,lat,lon)
	local t=REGIONAL[key]
	if not t then return nil,nil end
	if key=="CardArt/event_chart_north_america" then
		if lat<12 or lat>72 or lon<-171 or lon>-49 then return nil,nil end
	elseif key=="CardArt/event_chart_oceania" then
		if lat>6 or lat<-54 or (lon<107 and lon>-162) then return nil,nil end
	elseif lat<-43 or lat>13 or lon<8 or lon>72 then return nil,nil end
	local rad=math.rad
	local u=function(p) return math.tan(math.pi*.25+p*.5) end
	local p1,p2=rad(t[1]),rad(t[2])
	local n=math.log(math.cos(p1)/math.cos(p2))/math.log(u(p2)/u(p1))
	local f=6371.0088*math.cos(p1)*u(p1)^n/n
	local rho,rho0=f*u(rad(lat))^(-n),f*u(rad(t[3]))^(-n)
	local w=n*rad((lon-t[4]+540)%360-180)
	local x=62+(rho*math.sin(w)-t[5])*t[7]
	local y=76+(t[6]-(rho0-rho*math.cos(w)))*t[7]
	if x>=62 and x<=1858 and y>=76 and y<=1004 then return x/1920,y/1080 end
	return nil,nil
end

local function node(id,index,title,port,status,text)
	return {id=id,index=index,title=title,portId=port,status=status or "clue",text=text}
end

local function stageStatus(base)
	return if base=="active" or base=="done" or base=="available" then base else "clue"
end

local function normalPort(ctx,id)
	return type(id)=="string" and ctx.Ports.Ports[id] and id or nil
end

local function linear(nodes)
	local e={}
	for i=2,#nodes do table.insert(e,{from=nodes[i-1].id,to=nodes[i].id}) end
	return e
end

local function questNode(ctx,A,view,q,index)
	local status, live=A.questStatus(view,q.id,q)
	local text=q.story or q.summary
	if text and text~="" then text=string.match(text,"^[^%.!?]+[%.!?]") or text end
	local done=status=="done"
	local port=q.portId
	if q.exploreSite and ctx.site then
		local found=ctx.site(q.exploreSite,q.id)
		port=found and found.portId or port
	end
	local n=node(q.id,index,q.name,normalPort(ctx,port),stageStatus(status),if done and live then live.ending or text else text)
	n.goal=q.summary
	n.questId=q.id
	n.knowledge=if done then ((live and live.receipt and live.receipt.discovery and live.receipt.discovery.id) or q.cardId or q.rewardCardId) else nil
	n.battle=if done then ((live and live.receipt and live.receipt.card and live.receipt.card.id) or q.battleCardRewardId) else nil
	n.chest=if done then q.id else nil
	return n
end

function J.collect(ctx,view)
	local A=ctx.Quests.CardAcquisition or ctx.A
	local out,used={},{}
	local battleGroups={}
	local here=view.player and view.player.portId
	local chests=(view.cardAcquisition or {}).battleChests or {}
	local owned=(view.cardbook or {}).owned or {}
	local known={}
	for _, c in (view.codex or {}).cards or {} do if c.found then known[c.id]=true end end
	local function add(row)
		if used[row.key] or #row.nodes==0 then return end
		used[row.key]=true
		local unique,done,by={}, {}, {}
		local firstLive, firstOpen, firstClue, lastDone
		for _, n in row.nodes do
			by[n.id]=n; unique[n.index]=true
			if n.status=="done" then done[n.index]=true; lastDone=n
			elseif n.status=="active" and not firstLive then firstLive=n
			elseif n.status=="available" and not firstOpen then firstOpen=n
			elseif n.status=="clue" and not firstClue then firstClue=n end
			-- No real/preview reward until it is actually earned or owned at an observed story node.
			if n.status=="done" then
				n.knowledge=if n.knowledge and known[n.knowledge] then n.knowledge else nil
				local sealed=n.chest and chests[n.chest]
				n.chest=if type(sealed)=="table" then n.chest else nil
				n.chestTier=if n.chest then sealed.tier else nil
				local battle=n.battle
				n.battle=if battle and ctx.CB.def(battle) and (owned[battle] or 0)>0 then battle else nil
				n.battleOwned=n.battle~=nil
			else n.knowledge,n.battle,n.chest=nil,nil,nil end
		end
		local nDone,total=0,0
		local indices,display={}, {}
		for i in unique do table.insert(indices,i) end
		table.sort(indices)
		for _, i in indices do total+=1; display[i]=total; if done[i] then nDone+=1 end end
		row.shownBranches={}
		for _, n in row.nodes do
			n.index=display[n.index]
			if n.suffix and n.status~="clue" then row.shownBranches[n.index]=(row.shownBranches[n.index] or 0)+1 end
		end
		local complete=row.complete==true or total>0 and nDone==total
		row.status=if complete then "done" elseif firstLive then "active" elseif firstOpen then "available" else "clue"
		row.next=if complete then lastDone or row.nodes[#row.nodes] else firstLive or firstOpen or firstClue or row.nodes[1]
		row.byId,row.edges,row.total,row.progress=by,row.edges or linear(row.nodes),total,nDone
		local actionPort=row.next.fromPortId or row.next.portId
		row.here=actionPort~=nil and here==actionPort and row.next.status~="clue"
		table.insert(out,row)
	end

	-- A personal opening is shown only for the player's selected start nation.
	for _, start in {
		{"denmark","copenhagen","물속에서도 울린 종","닐스는 주점 탁자에 물에 젖은 호박 한 조각을 내려놓는다. 그날 종은 묶여 있었는데 외레순 해안에서 세 번 울렸다고 한다."},
		{"sweden","gothenburg","아버지가 남긴 흠집","에리크는 누가 보면 부끄러워하겠다며, 아버지가 만든 의자의 손잡이에 박힌 못을 가린다."},
		{"venice","venice","물이 기억한 높이","마르코가 빈 공방에 물컵을 내려놓는다. 주인이 돌아오지 않아도 매일 컵을 채우는 사람이 있다."},
	} do
		local nation=ctx.Ports.Nations and ctx.Ports.Nations[start[1]]
		if not nation or not view.player or nation.name~=view.player.nation then continue end
		local ns={}
		for i=1,4 do
			local q=ctx.Quests.ById["pr_"..start[1].."_"..i]
			if q then table.insert(ns,questNode(ctx,A,view,q,i)) end
		end
		add({key="opening:"..start[1],name=start[3],region="europe",category="main",nodes=ns,
			teaser=start[4],openKind="opening"})
	end

	for _, chapter in A.authoredChapters(ctx.Quests) do
		local ns={}
		for i,q in chapter.steps do
			local order=tonumber(string.match(q.id,"_(%d+)")) or i
			local n=questNode(ctx,A,view,q,order); n.suffix=string.match(q.id,"%d([ab])$")
			table.insert(ns,n)
		end
		table.sort(ns,function(a,b) return a.index==b.index and a.id<b.id or a.index<b.index end)
		add({key=chapter.key,name=chapter.name,region=chapter.origin,category="main",nodes=ns,edges=chapter.edges,
			teaser=chapter.teaser,artKnowledge=chapter.artCard,openKind="quest"})
	end

	for _, story in A.knowledgeStories(ctx.Quests) do
		if story.startNation then continue end -- shown once in the main opening group above
		local ns,edges={},{}
		local usedClue=false
		for i,s in story.steps do
			local q=s.q
			if i==1 and q.discoveryClue then
				local met=(view.cardAcquisition or {}).clues
				local site=ctx.site and ctx.site(q.discoveryClue.siteId,q.id)
				local qStatus=A.questStatus(view,q.id,q)
				local cStatus=if met and met[q.id] then "done" elseif qStatus=="active" then "active" elseif qStatus=="available" then "available" else "clue"
				local clue=node(q.id..":clue",1,"현장 단서 확인",normalPort(ctx,site and site.portId or q.portId),cStatus,story.clueScene)
				clue.questId=q.id; table.insert(ns,clue); table.insert(edges,{from=clue.id,to=q.id}); usedClue=true
			end
			table.insert(ns,questNode(ctx,A,view,q,i+(if usedClue then 1 else 0)))
		end
		for _, link in story.edges or {} do table.insert(edges,link) end
		local report=story.report
		if report then
			local r=(view.cardAcquisition or {}).report
			local status=if r and r.status=="done" then "done" elseif r and r.status=="ready" then "available" else "clue"
			local n=node(report.id,#ns+1,report.name,nil,status,if status=="done" then report.closing else report.teaser)
			n.knowledge=report.cardId; n.questId=report.after;table.insert(ns,n)
		end
		add({key=story.key,name=story.name,region=story.region or "shared",category="explore",nodes=ns,
			edges=if #edges>0 then edges else nil,teaser=story.teaser,openKind="quest"})
	end

	for _, route in A.ByQuest do
		local q=ctx.Quests.ById[route.id]
		if not q or route.proofPending or q.cardAcquisitionPaused then continue end
		local status,live=A.questStatus(view,q.id,q)
		local count=live and tonumber(live.progress) or 0
		local written=live and live.cardSteps
		local ns={}
		local steps=A.steps(route)
		local featured=if route.authoredLocal then route else route.story and A.FeaturedStory[(route.story:gsub(" ",""))]
		local choice=(view.cardAcquisition and view.cardAcquisition.storyChoices or {})[route.id]
		for i,k in steps do
			local port=if k=="Voyage" or k=="Naval" then route.relay
				elseif k=="Cargo" then A.cargoPort(route,choice)
				elseif k=="Ground" then A.groundPort(route)
				elseif k=="Choice" then route.decision and route.decision.portId or route.relay
				elseif route.choicePorts and not choice then nil
				else A.finishPort(route,choice)
			local ok=status=="done" or (written and written[k]==true) or (not written and i<=count)
			local s=if ok then "done" elseif status=="active" and i==count+1 then "active" elseif status=="available" and i==1 then "available" else "clue"
			local n=node(route.id..":"..k,i,ORDER[k] or q.name,normalPort(ctx,port),s,featured and featured[k])
			n.questId=route.id
			n.fromPortId=if k=="Voyage" then normalPort(ctx,route.port) else nil
			local at=n.portId and ctx.Ports.Ports[n.portId]
			local from=n.fromPortId and ctx.Ports.Ports[n.fromPortId]
			local goodDef=route.good and ctx.Ports.Goods and ctx.Ports.Goods[route.good]
			local site=route.site and ctx.site and ctx.site(route.site,q.id)
			if k=="Voyage" and from and at then n.goal=from.name.."에서 "..at.name.."까지 항해"
			elseif k=="Cargo" and goodDef and at then n.goal=at.name.."에서 "..goodDef.name.." "..route.qty.."개 제출"
			elseif k=="Ground" then n.goal=site and (site.name.." 현장 조사") or nil; n.place=site and site.name
			elseif k=="Naval" then n.goal=route.enemy and (if route.hunt=="escort" then route.enemy.." 완료" else route.enemy.." 격파") or nil
			elseif k=="Duel" and at then n.goal=at.name.."에서 진영 카드 대결 승리"
			elseif k=="Choice" then n.goal=route.Choice end
			if i==#steps then n.battle,n.chest=route.reward,route.id end
			table.insert(ns,n)
		end
		local row={key="route:"..q.id,name=route.name,region=route.region,location=route.displayRegion and A.RegionNames[route.displayRegion],
			category="battle",nodes=ns,teaser=featured and featured.opening or A.routeOpening(route),openKind="quest",route=route.id,
			storyRegion=route.displayRegion or route.region,artBattle=route.story and route.reward,
			rewardCard=route.reward,isBaseRoute=not route.goal}
		add(row)
		local host=route.story and A.ByStory[route.story]
		if host and host.id~=q.id then
			local key="route:"..host.id
			battleGroups[key]=battleGroups[key] or {};table.insert(battleGroups[key],row)
		end
	end

	for _, arc in A.CompanionStories do
		local r=(view.companionStories or {})[arc.id]
		if not r then continue end
		local pre=r.pre or {}
		local ns={
			node(arc.scene,1,"동료의 사연",normalPort(ctx,r.home or arc.home),if r.played then "done" elseif r.sceneReady then "available" else "clue",arc.opening),
			node(arc.joinQuest,2,"합류의 단서",normalPort(ctx,arc.home),if r.joined or pre.done or pre.legacy then "done" elseif pre.active then "active" elseif pre.available then "available" else "clue",r.recruitBlock),
			node("recruit:"..arc.id,3,"주점에서 합류",normalPort(ctx,arc.home),if r.joined or r.done then "done" elseif r.canRecruit then "available" else "clue",arc.aboard),
			node(arc.quest,4,"동료와 함께한 이야기",normalPort(ctx,r.goalPort or arc.home),if r.done then "done" elseif r.active then "active" elseif r.available then "available" else "clue",if r.done then r.ending else r.goal),
		}
		local q=ctx.Quests.ById[arc.quest]; if q then ns[4].knowledge=q.cardId or q.rewardCardId end
		add({key="companion:"..arc.id,id=arc.id,name=arc.name,region=arc.region,category="companion",nodes=ns,teaser=arc.opening,openKind="companion",complete=r.done,artCompanion=arc.id})
	end

	for _, arc in A.ScholarStories do
		local r=(view.scholarStories or {})[arc.id]
		if not r then continue end
		local ns={}
		for i,key in {"entry","middle","final"} do
			local s=r[key]
			local done=s and (if key=="entry" then s.reported elseif key=="middle" then r.eligible and s.reported else s.found)
			local usable=if key=="entry" then s and (s.canReport or r.eligible) elseif key=="middle" then r.eligible and r.atScholar
				else r.eligible and r.atScholar and r.middle and r.middle.reported
			local state=if done then "done" elseif usable then (if r.eligible then "active" else "available") else "clue"
			local id=arc[key]
			local card=ctx.knowledgeDef(id)
			local n=node(id,i,card and card.name or "학자 연구",normalPort(ctx,arc.port),state,s and s.needs)
			n.knowledge=id; table.insert(ns,n)
		end
		add({key="study:"..arc.id,id=arc.id,name=arc.name,region=arc.region,category="research",nodes=ns,teaser=arc.opening,openKind="scholar"})
	end

	for _, id in {"kraken","sea_serpent","siren","ghost_ship"} do
		local r=(view.seaLegends or {})[id]
		if not r then continue end
		local inRegion=not r.atSea and r.ports and table.find(r.ports,here)
		local c=r.stage=="complete"
		-- The current service exports eligible harbors, not historical fight positions. Only use the real
		-- local reading/follow-up destination; never label the first eligible harbor as a past encounter.
		local cluePort=if r.canRead and inRegion then here else nil
		local nextPort=if r.canEncounter and inRegion and not c then here else nil
		local ns={
			node(id..":clue",1,"항해 수기 읽기",cluePort,if r.stage~="unread" then "done" elseif r.canRead then "available" else "clue",r.clue),
			node(id..":voyage",2,"항해 기록 확인",nil,if c or r.stage=="tracked" then "done" elseif r.stage=="clue" then "active" else "clue",r.lead),
			node(id..":encounter",3,"전설의 조우",nextPort,if c then "done" elseif r.stage=="tracked" then "active" else "clue",if c then r.ending else r.blocked),
		}
		local b=ctx.Bosses.ById[id]; ns[3].knowledge=b and b.cardId
		ns[3].battle=r.study and r.study.cardId;ns[3].chest=r.study and r.study.chest
		ns[3].battleSourceLabel=if r.study then "후일담 편찬 보상" else nil
		if id=="ghost_ship" then for _, n in ns do n.portId=nil end end
		add({key="legend:"..id,id=id,name=r.title or r.name,region="shared",location=r.region,category="legend",nodes=ns,teaser=r.clue,openKind="legend"})
	end
	local arc=view.lostChartArc
	if arc and arc.events then
		local ns={}
		local ids={"lc_1","lc_2","lc_3","clue","house","lc_4","lc_5"}
		local house=ctx.Quests.ById.q_lost_chart_house
		local houseStatus=if house then A.questStatus(view,house.id,house) else "clue"
		local previous=true
		for i,id in ids do
			local e=arc.events[id]
			if e then
				local n=node(e.id,i,e.title,normalPort(ctx,e.portId),if e.done then "done" elseif previous and not arc.declined and e.blocked==nil then "available" else "clue",if e.done then e.ending else e.opening)
				n.knowledge=e.reward and e.reward.id
				if e.done and id=="lc_5" then n.knowledge=n.knowledge or "relic_lostchart" end
				table.insert(ns,n)
				previous=e.done
			elseif id=="clue" then
				local site=house and house.discoveryClue and ctx.site and ctx.site(house.discoveryClue.siteId,house.id)
				local clue=node("lost-chart:q_lost_chart_house:clue",i,"화산암의 흔적",normalPort(ctx,(site and site.portId) or (house and house.portId)),if arc.clue then "done" elseif previous then "active" else "clue","베수비오 기슭에서 같은 결의 돌을 확인한다.")
				clue.place=site and site.name
				table.insert(ns,clue); previous=arc.clue
			elseif id=="house" then
				local n=node(house and house.id or "q_lost_chart_house",i,"재 아래 집의 서재",normalPort(ctx,house and house.portId),if arc.houseDone then "done" elseif previous then stageStatus(houseStatus) else "clue",house and house.summary)
				local site=house and house.exploreSite and ctx.site and ctx.site(house.exploreSite,house.id)
				n.place=site and site.name
				n.knowledge=house and house.cardId
				table.insert(ns,n); previous=arc.houseDone
			end
		end
		add({key="lost-chart",name="잃어버린 해도",region="europe",category="main",nodes=ns,openKind="lost",id="lost-chart",
			complete=arc.events.lc_5 and arc.events.lc_5.done,teaser=arc.events.lc_1 and arc.events.lc_1.opening,artKnowledge="relic_lostchart"})
	end

	local history=view.history or {}
	local function historical(e,live)
		if not (e and e.id) then return end
		local n=node(e.id,1,e.title,normalPort(ctx,e.portId),if live then "active" else "done",e.text)
		if e.id=="great_fire" and e.choiceIndex==1 then n.knowledge="arch_baroque" end
		add({key="history:"..e.id,id=e.id,name=e.title,region=e.region or "shared",category="history",nodes={n},teaser=e.text,openKind="history",historical=e})
	end
	historical(history.pending,true)
	for _, event in history.chronicle or {} do if event.known then historical(event,false) end end

	local case=view.quests and view.quests.newSpainIndependence
	local q=ctx.Quests.ById.q_new_spain_independence
	if case and q then
		local port=normalPort(ctx,q.portId)
		local clue=node(q.id..":archive",1,"서기의 서랍",port,if case.archive then "done" elseif case.here then "available" else "clue",
			"베라크루스 서기의 지역 기록을 읽는다. 옛 유물 기록은 오늘의 정치적 동의를 대신하지 않는다.")
		clue.goal="베라크루스 서기의 기록 확인"
		local politicsText="현지 정세에 실제 변화가 있는지 살핀다."
		local nextGoal="현지와 스페인의 정세 확인"
		local stepPort=port
		if case.archive then
			if case.native then politicsText="청원을 내기 전에 이미 종속 관계가 끝났다는 사실을 세계 기록에서 확인했다."
			elseif case.verified then
				politicsText=if case.charter then "스페인 왕실이 두 도시의 요청을 심사해 독립을 인정했다." else "공용 세계에서 종속 관계가 끝났음을 확인했다."
			elseif case.action=="petition" then
				politicsText="현지의 실제 불안과 종주국의 약화가 확인됐다. 현지 청원을 공용 세계에서 심사한다."
				nextGoal="현지의 청원 제출"
			elseif case.comparisonOpen and not case.compared then
				politicsText="베라크루스의 자료만으로 두 도시를 대신할 수 없다. 캄페체의 교역 이야기를 듣고 장부 내용을 대조한다."
				nextGoal="캄페체에서 교역 기록 확인"
				stepPort=normalPort(ctx,"campeche")
			elseif case.compared and case.nextPort=="veracruz" then
				politicsText="캄페체 자료를 대조했다. 두 기록을 베라크루스로 가져가 왕실의 현재 입장을 확인한다."
				nextGoal="베라크루스로 돌아가 협상 조건 확인"
			elseif case.action=="charter_petition" then
				politicsText="두 도시의 자료와 현재 교역·통치 조건을 확인했다. 베라크루스에서 스페인 왕실에 자발적 인정을 요청할 수 있다."
				nextGoal="협상을 통한 독립 인준 요청"
			elseif case.politics=="pending" or case.charterStatus=="pending" then
				politicsText="세계 기록을 확인 중이다. 다시 확인하기 전에는 어떤 독립도 확정되지 않는다."
			elseif type(case.notes)=="table" and #case.notes>0 then politicsText=table.concat(case.notes," ") end
		end
		local petition=node(q.id..":petition",2,"두 도시의 청원",stepPort,if case.verified then "done" elseif case.archive then "active" else "clue",politicsText)
		petition.goal=nextGoal
		local record=node(q.id..":record",3,"독립의 기록",port,if case.done then "done" elseif case.verified then "active" else "clue",
			if case.verified then (if case.native then "세계에서 이미 일어난 독립의 경위를 기록한다." elseif case.charter then "왕실이 협상을 통해 인정한 독립을 내 저널에 남긴다." else "공용 세계에서 확인한 독립을 내 저널에 남긴다.") else "세계 기록으로 확인하기 전에는 결과를 알 수 없다.")
		record.goal="공용 세계의 결과를 내 저널에 기록"
		clue.questId,petition.questId,record.questId=q.id,q.id,q.id
		add({key="independence:"..q.id,id=q.id,name=q.name,region="new_world",category="history",nodes={clue,petition,record},teaser=q.story,openKind="independence"})
	end
	-- Some older local activities were only shown in an activity menu. Surface the same
	-- live server quest in the journal once, without inventing quests or changing a state.
	local indexed={}
	for _, row in out do
		for _, n in row.nodes do if n.questId then indexed[n.questId]=true end end
	end
	local function appendLocal(activity, mode)
		local q=ctx.Quests.ById[activity.id]
		if not here or not q or indexed[q.id] then return end
		local n=questNode(ctx,A,view,q,1)
		if n.status=="done" then return end
		if n.status=="clue" then n.status=if activity.active then "active" else "available" end
		n.portId=normalPort(ctx,here)
		local category=if mode=="explore" then "explore" elseif mode~="port" then "battle"
			elseif q.companionId then "companion" elseif q.kind=="research" or q.kind=="understand" or q.kind=="understand_card" then "research" else "explore"
		add({key="local:"..q.id,name=q.name,region="shared",category=category,nodes={n},teaser=q.summary,
			openKind=if mode=="port" then "localQuest" else "localActivity"})
		indexed[q.id]=true
	end
	for _, mode in {"explore","naval","fleet","cards"} do
		for _, activity in (view.portStoryActions and view.portStoryActions[mode]) or {} do appendLocal(activity,mode) end
	end
	for _, activity in (view.quests and view.quests.localOpen) or {} do appendLocal(activity,"port") end
	-- Keep a story once in the list. Its exact authored card paths are choices inside that same right panel.
	local stories,byKey,grouped={}, {}, {}
	for _,row in out do byKey[row.key]=row end
	for key,variants in battleGroups do
		local host=byKey[key]
		if host then
			table.sort(variants,function(l,r)
				if rank[l.status]~=rank[r.status] then return rank[l.status]<rank[r.status] end
				return l.key<r.key
			end)
			host.variants={host}
			for _,alt in variants do
				grouped[alt.key]=true
				table.insert(host.variants,alt)
			end
		end
	end
	for _,row in out do if not grouped[row.key] then table.insert(stories,row) end end
	return stories
end

-- Guides focus an already collected exact story key; unknown/legacy IDs leave the normal list.
function J.focusQuest(stories, id)
	if type(id)~="string" or id=="" then return nil end
	local match,best= nil, math.huge
	for _,host in stories do
		for _,path in host.variants or {host} do
			for _,n in path.nodes do
				if n.questId==id or n.id==id then
					local order=rank[n.status] or math.huge
					if order<best then
						best=order
						match={key=host.key,variant=path.key,node=n.id}
					end
				end
			end
		end
	end
	return match
end

function J.filtered(stories,filter)
	local out={}
	for _, r in stories do
		if (not filter.region or r.region==filter.region) and (not filter.category or r.category==filter.category) then
			for _, path in r.variants or {r} do
				if (not filter.status or path.status==filter.status) and (not filter.localOnly or path.here) then
					table.insert(out,r)
					break
				end
			end
		end
	end
	table.sort(out,function(a,b)
		if filter.sort=="name" then return if a.name~=b.name then a.name<b.name else a.key<b.key end
		if rank[a.status]~=rank[b.status] then return rank[a.status]<rank[b.status] end
		if a.here~=b.here then return a.here end
		if a.progress~=b.progress then return a.progress>b.progress end
		return a.key<b.key
	end)
	return out
end

return J

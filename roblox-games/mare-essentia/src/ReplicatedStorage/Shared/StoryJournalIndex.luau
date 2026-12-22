--!nonstrict
-- Read-only journal projection of existing authored stories; never accepts, travels or awards.
local J = {}
local IronEpisode=require(script.Parent.StockholmIronEpisode)
local RouenOrchard = require(script.Parent.RouenOrchardJournal)
local TavernRecipes = require(script.Parent.TavernRecipeCards)
local StartingNationScenes = require(script.Parent.StartingNationScenes)
local ORDER = { Voyage="항해", Cargo="교역", Ground="현장 조사", Naval="해전", Duel="카드 대결" }
local rank={active=1,available=2,clue=3,done=4,reference=5}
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

local EarlyScenes=require(script.Parent.EarlyQuestScenes)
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

local function questNode(ctx,A,view,q,index,knownStatus,knownLive)
	local status, live=knownStatus,knownLive
	if not status then status,live=A.questStatus(view,q.id,q) end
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

-- Local operations are not quests or permits. Use only current server view, and make no requests.
-- Ordinary quest settlement remains the existing server Claim operation.
-- Only surface an explicit button when the current server record confirms
-- the exact requirement; specialized activities retain their own handoffs.
function J.ordinaryQuest(quests,id)
	if type(id)~="string" then return nil end
	local q=quests.ById[id]
	if not q or q.courtLetter or q.cardAcquisitionRegion or q.cardAcquisitionGoal
		or q.cardAcquisitionPaused or q.cardAcquisitionLegacy or q.id=="q_lost_chart_house"
		or string.sub(q.id,1,9)=="q_tavern_" then return nil end
	local acquisition=quests.CardAcquisition
	if acquisition and acquisition.CompanionJoinByQuest and acquisition.CompanionJoinByQuest[id] then return nil end
	if quests.PortugalFishery and quests.PortugalFishery.contains(id) then return nil end
	if quests.ElminaGoldEpisode and quests.ElminaGoldEpisode.isQuest(id) then return nil end
	if quests.PortobeloSilver and quests.PortobeloSilver.ById[id] then return nil end
	if type(q.amount)~="number" or q.amount<=0 or q.amount>=math.huge then return nil end
	return q
end

function J.claimableQuest(quests,view,id)
	if not view or not view.player or not view.quests then return nil end
	local q=J.ordinaryQuest(quests,id)
	if not q or (q.portId and q.portId~=view.player.portId) then return nil end
	for _, record in view.quests.done or {} do if record.id==id then return nil end end
	for _, status in {"active","available"} do
		for _, record in view.quests[status] or {} do
			if record.id==id then
				if type(record.progress)=="number" and record.progress>=q.amount and record.progress<math.huge
					and record.amount==q.amount then return q end
				return nil
			end
		end
	end
	return nil
end

-- The server's localOpen is the uncapped existing local commission list.
-- Show only the exact owned cargo quantity for an eligible local delivery.
function J.deliveryTarget(quests,view,id)
	if not view or not view.player or not view.quests then return nil end
	local q=J.ordinaryQuest(quests,id)
	if not q or q.kind~="deliver" or not q.goodId or q.portId~=view.player.portId then return nil end
	for _, record in view.quests.done or {} do if record.id==id then return nil end end
	local count, found = 0, false
	for _, status in {"active","available"} do
		for _, record in view.quests[status] or {} do
			if record.id==id then
				if record.amount~=q.amount or type(record.progress)~="number"
					or record.progress<0 or record.progress>=q.amount then return nil end
				count, found=record.progress,true
				break
			end
		end
		if found then break end
	end
	if not found then
		for _, record in view.quests.localOpen or {} do
			if record.id==id and record.active==false then found=true;break end
		end
	end
	if not found then return nil end
	for _, good in view.goods or {} do
		if good.id==q.goodId and type(good.owned)=="number" and good.owned>0 and good.owned<math.huge then
			local quantity=math.min(q.amount-count,good.owned)
			if quantity>0 then return q,quantity end
		end
	end
	return nil
end

function J.workshopLocalAction(view)
	local here=view and view.player and view.player.portId
	local workshop=view and view.workshopOperator
	if type(here)~="string" or not workshop or not workshop.quest
		or workshop.quest.id~="workshop_first_cloth_delivery" or workshop.quest.stage~="licensed" then return end
	local facilities=view.facilities or {}
	local canMarket=type(view.goods)=="table"
	local canStudy=table.find(facilities,"scholar")~=nil
	local ready, report, study
	for _, recipe in workshop.recipes or {} do
		if workshop.ownsHere==true and recipe.learned and not (recipe.civic and recipe.civic.why) then
			for _, variant in recipe.variants or {} do
				if type(variant.maxBatch)=="number" and variant.maxBatch>0 then ready=ready or recipe.name; break end
			end
		end
		if recipe.researchAction=="WorkshopResearchReport" then report=report or recipe.name
		elseif recipe.researchAction=="WorkshopResearchStart" then study=study or recipe.name end
	end
	local id="workshop_local:"..here
	if canMarket and ready then
		return id,"market","공방 장부 열기",ready.." 가공에 필요한 원료와 비용이 준비됐어요."
	elseif canMarket and workshop.openRecipe and not workshop.ownsHere then
		return id,"market","공방 개설 장부 열기","이 항구에 보고한 가공법이 있어요. 교역소 장부에서 공방을 열 수 있어요."
	elseif canStudy and report then
		return id,"report","공방 연구 보고 열기",report.."의 현지 연구를 서재에 보고하세요."
	elseif canStudy and study then
		return id,"paper","가공법 연구 열기",study.."의 가공법을 이 항구 서재에서 연구할 수 있어요."
	elseif canMarket and workshop.ownsHere==true then
		return id,"market","공방 장부 열기","공방 장부에서 원료·가공비와 각 가공법의 조건을 확인하세요."
	end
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
		local firstLive, firstOpen, firstClue, lastDone, firstReference
		for _, n in row.nodes do
			by[n.id]=n; unique[n.index]=true
			if n.status=="done" then done[n.index]=true; lastDone=n
			elseif n.status=="active" and not firstLive then firstLive=n
			elseif n.status=="available" and not firstOpen then firstOpen=n
			elseif n.status=="clue" and not firstClue then firstClue=n
			elseif n.status=="reference" and not firstReference then firstReference=n end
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
		row.status=if complete then "done" elseif firstLive then "active" elseif firstOpen then "available" elseif firstClue then "clue" elseif firstReference then "reference" else "clue"
		row.next=if complete then lastDone or row.nodes[#row.nodes] else firstLive or firstOpen or firstClue or firstReference or row.nodes[1]
		row.byId,row.edges,row.total,row.progress=by,row.edges or linear(row.nodes),total,nDone
		local actionPort=row.next.fromPortId or row.next.portId
		row.here=actionPort~=nil and here==actionPort and row.next.status~="clue" and row.next.status~="reference"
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

	-- Other twelve countries already have a four-step authored prologue in the same quest table.
	-- Only show the chosen country; the three native local discovery openings above are not duplicated.
	for nationId, nation in ctx.Ports.Nations or {} do
		if nationId=="denmark" or nationId=="sweden" or nationId=="venice" then continue end
		if not view.player or nation.name~=view.player.nation then continue end
		local first=ctx.Quests.ById["pr_"..nationId.."_1"]
		if not first then continue end
		local ns={}
		for step=1,4 do
			local quest=ctx.Quests.ById["pr_"..nationId.."_"..step]
			if quest then table.insert(ns,questNode(ctx,A,view,quest,step)) end
		end
		local region=if nationId=="japan" or nationId=="korea" or nationId=="china" then "east_asia"
			elseif nationId=="ottoman" then "middle_east" elseif nationId=="swahili" then "africa"
			elseif nationId=="malabar" then "southeast_asia" elseif nationId=="new_spain" then "new_world" else "europe"
		local name=string.match(first.summary,"^서막 · (.-) —") or first.name
		local passage=ctx.Quests.AuthoredStory and ctx.Quests.AuthoredStory(first.id,false)
		local hint=if type(passage)=="string" then (string.match(tostring(passage),"^[^%.!?]+[%.!?]") or passage) else first.summary
		add({key="opening:"..nationId,name=name,region=region,category="main",nodes=ns,
			teaser=hint,openKind="prologueQuest"})
	end

	-- Starter commissions use the original facility giver and actual quest status, not a second tutorial.
	-- Only opened/completed records are visible; each keeps its original exact goal route.
	for _, q in ctx.Quests.Quests do
		if not q.starterGiver then continue end
		local n=questNode(ctx,A,view,q,1)
		if n.status=="clue" then continue end
		local category=if q.starterGiver=="scholar" or q.starterGiver=="tech" then "research"
			elseif q.starterGiver=="board" then "companion" else "explore"
		add({key="starter:"..q.id,name=q.name,region="shared",category=category,nodes={n},
			teaser=q.summary,openKind="prologueQuest"})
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

	local portugal=ctx.Quests.PortugalFishery
	if portugal then
		local ns={}
		local choices=(view.quests and view.quests.choices) or {}
		for i,q in portugal.Quests do
			local n=questNode(ctx,A,view,q,i)
			local status,live=A.questStatus(view,q.id,q)
			n.progressReady=status=="active" and live and (tonumber(live.progress) or 0)>=q.amount
			if q.id==portugal.Voyage then
				if n.status=="available" then n.fromPortId=portugal.Origin end
				local use=choices[portugal.LandingKey]
				n.portugalLanding=if use=="cargo" then "실제 그물 회수 · 교역용 생선 적재"
					elseif use=="supply" then "실제 그물 회수 · 선박 보급" else nil
			elseif q.choiceKey and n.status=="done" then
				for _, option in q.choices or {} do
					if choices[q.choiceKey]==option.value then n.portugalDecision=option.result; break end
				end
			end
			table.insert(ns,n)
		end
		add({key=portugal.Key,name=portugal.Title,region="europe",category="explore",nodes=ns,
			teaser="퐁타델가다에 같은 무게가 두 번 적혀 있다. 선창의 로자가 다른 종이를 꺼낸다.",openKind="portugalFishery"})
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
			-- Only an authored step passage; generic objective strings are not a cinematic.
			if s~="clue" and featured and type(featured[k])=="string" and featured[k]~="" then
				n.recordedNarrative={prose={featured[k]},lines={}}
			end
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

	-- One narrative line: the unchosen ending is never shown as a second quest.
	local silver=ctx.Quests.PortobeloSilver
	if silver and (here==silver.port or A.questStatus(view,silver.lead)=="done") then
		local ns={}
		for i,id in silver.nodes(view) do
			local q=id and ctx.Quests.ById[id]
			if q then
				local n=questNode(ctx,A,view,q,i)
				if id==silver.compare and n.status=="done" then n.knowledge=silver.ledger end
				table.insert(ns,n)
			else
				table.insert(ns,node(silver.key..":ending",i,"남겨야 할 기록",silver.port,"clue","사본을 받을 사람을 먼저 정하세요."))
			end
		end
		add({key=silver.key,id=silver.key,name=silver.title,region="new_world",category="history",location="포르토벨로",
			nodes=ns,edges=linear(ns),teaser=silver.teaser,openKind="portobeloSilver"})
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
		-- These are the authored companion passages, not a new recruitment or reward path.
		local texts={arc.opening,if pre.done then arc.join.ending elseif not pre.legacy then arc.join.beat else nil,
			if r.joined or r.done then arc.aboard else nil,if r.done then r.ending else q and q.story}
		for idx,n in ns do
			local passage=texts[idx]
			if n.status~="clue" and type(passage)=="string" and passage~="" then
				n.recordedNarrative=EarlyScenes.companion(arc.id,idx,n.status=="done",passage,n.title)
					or (if idx~=3 then {prose={passage},lines={}} else nil)
			end
		end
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
			n.knowledge=id
			-- Match the existing scholar chapter's evidence/reading text only after the real prerequisite.
			local passage = if i==1 then (if r.entry and r.entry.found then arc.evidence else arc.opening)
				elseif i==2 then arc.middleText elseif r.final and r.final.found then arc.ending else arc.finalText
			if state~="clue" and type(passage)=="string" and passage~="" then
				n.recordedNarrative=EarlyScenes.scholar(arc.id,i,state=="done" or (i==1 and r.entry and r.entry.found),passage,n.title)
			end
			table.insert(ns,n)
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
		for idx,n in ns do
			-- Encounter blockers are gameplay guidance, not authored prose. Only show a real ending.
			if n.status~="clue" and (idx~=3 or c) and type(n.text)=="string" and n.text~="" then
				n.recordedNarrative={prose={n.text},lines={}}
			end
		end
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
				if n.status~="clue" and type(n.text)=="string" and n.text~="" then
					n.recordedNarrative={prose={n.text},lines={}}
				end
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

	local elmina=ctx.Quests.ElminaGoldEpisode
	local elminaView=view.elminaGoldEpisode
	if elmina and elminaView then
		local stages={}
		for i, stage in elminaView.stages do
			local q=ctx.Quests.ById[stage.id]
			if q and elmina.ids[i]==q.id then
				local n=questNode(ctx,A,view,q,i)
				n.status=stage.status
				n.blocked=stage.blocked
				n.picked=stage.picked
				n.knowledge=if stage.status=="done" then q.cardId else nil
				table.insert(stages,n)
			end
		end
		if #stages==3 then
			add({key=elmina.key,id=elmina.key,name=elmina.name,region="africa",category="history",nodes=stages,
				teaser=elmina.teaser,openKind="localQuest",elminaGold=true})
		end
	end

	local history=view.history or {}
	local function historical(e,live)
		if not (e and e.id) then return end
		local n=node(e.id,1,e.title,normalPort(ctx,e.portId),if live then "active" elseif type(e.choiceIndex)=="number" and e.choiceIndex>0 then "done" else "reference",e.text)
		if type(e.text)=="string" and e.text~="" then n.recordedNarrative={prose={e.text},lines={}} end
		local ns={n}
		-- The funding branch only links the already-owned history card.
		-- Reading the historical record is not another quest or reward.
		if not live and e.id=="great_fire" and e.choiceIndex==1 then
			local ownedCard=known["arch_baroque"]==true
			local prose=if ownedCard then "재건 기금 선택 기록에 연결된 바로크 건축 지식은 이미 내 백과에 있어요. 기존 카드에서 건축 기록을 읽을 수 있어요."
				else "재건 기금 선택 기록은 남아 있지만 바로크 건축의 실제 보유 기록은 확인되지 않아요. 백과의 기존 발견 경로를 확인하세요."
			local card=node("great_fire:rebuild-register",2,"재건 장부와 바로크 건축","london",if ownedCard then "done" else "reference",prose)
			card.knowledge=if ownedCard then "arch_baroque" else nil
			card.recordedNarrative={prose={prose},lines={}}
			table.insert(ns,card)
		end
		-- The recorded historic choice is the entry step, not a new grant.
		-- Only actual server quest statuses represent the two follow-ups.
		local followup=not live and e.id=="great_fire" and e.choiceIndex==2
		if followup then
			for i,id in {"q_great_fire_timber_london","q_great_fire_iron_london"} do
				local quest=ctx.Quests.ById[id]
				if quest then
					local nextNode=questNode(ctx,A,view,quest,i+1)
					local status,record=A.questStatus(view,id,quest)
					local passage=record and (if status=="done" then record.ending else record.story)
					if record and status~="done" and type(record.progress)=="number" and type(record.amount)=="number" then
						nextNode.goal=quest.summary.." · "..tostring(record.progress).."/"..tostring(record.amount)
					end
					if nextNode.status~="clue" and type(passage)=="string" and passage~="" then
						nextNode.recordedNarrative={prose={passage},lines={}}
					end
					table.insert(ns,nextNode)
				end
			end
		end
		add({key="history:"..e.id,id=e.id,name=e.title,region=e.region or "shared",category="history",nodes=ns,teaser=e.text,openKind="history",historical=e,historyFollowup=followup})
	end
	historical(history.pending,true)
	for _, event in history.chronicle or {} do if event.known then historical(event,false) end end
	local orchard = view.rouenOrchardJournal
	if type(orchard)=="table" and type(orchard.done)=="number" and orchard.done%1==0
		and orchard.done>=0 and orchard.done<=#RouenOrchard.stages then
		local ns={}
		for i,stage in RouenOrchard.stages do
			local status=if i<=orchard.done then "done" elseif i==orchard.done+1 and orchard.active then "active"
				elseif i==orchard.done+1 and orchard.action==stage.action then "available" else "clue"
			local n=node(stage.id,i,stage.title,RouenOrchard.portId,status,if status=="clue" then nil else stage.goal)
			n.questId=stage.id
			if i==1 and status=="done" then n.knowledge="bot_apple" end
			if i==orchard.done+1 then
				if here==RouenOrchard.portId and orchard.action==stage.action then
					n.journalDestination,n.journalButton=stage.action,stage.button
				end
				if orchard.researchDaysLeft and i==2 then n.goal=stage.goal.." · 남은 게임 날 "..tostring(orchard.researchDaysLeft)
				elseif orchard.targetDay and (i==4 or i==5) then n.goal=stage.goal.." · 장부상 목표 게임 날 "..tostring(orchard.targetDay)
				elseif here~=RouenOrchard.portId then n.goal="루앙에 돌아가 이어가세요. "..stage.goal
				else n.goal=stage.goal end
			end
			table.insert(ns,n)
		end
		add({key="production:rouen_orchard",name=RouenOrchard.title,region="europe",category="research",nodes=ns,
			openKind="rouenOrchard",teaser=RouenOrchard.teaser})
	end
	local workshop = view.workshopOperator
	local firstWorkshop = workshop and workshop.quest
	local workshopStudy = workshop and workshop.initialResearch
	-- Read-only view of real research, the sealed sample and the server-confirmed permit.
	if firstWorkshop and firstWorkshop.id=="workshop_first_cloth_delivery" and workshopStudy and workshopStudy.configured
		and normalPort(ctx,"london") and normalPort(ctx,"amsterdam")
		and (here=="london" or here=="amsterdam" or firstWorkshop.stage~="clue") then
		local passed = ({clue=if workshopStudy.verifiedHere then 1 else 0,order=2,packed=3,licensed=4})[firstWorkshop.stage]
		if passed then
			local steps = {
				{"런던에서 양모 직조 연구","london","런던 서재에서 양모 직조를 연구하고 보고하세요.","scholar","런던 서재 열기"},
				{"첫 직물 주문 받기","london","연구 보고 뒤 런던 교역소에서 첫 견본 주문을 받으세요.","market","런던 교역소 열기"},
				{"견본 직물 두 상자 짜기","london","화물에 양모 4개를 실은 상태로 런던에서 견본을 짜세요.","market","견본 작업 열기"},
				{"암스테르담에 견본 납품","amsterdam","암스테르담 교역소에 봉인된 두 상자를 넘기면 런던 첫 공방이 열려요.","market","납품 창 열기"},
			}
			local stages={}
			for i, step in ipairs(steps) do
				local now=i==passed+1
				local status=if i<=passed then "done" elseif now and passed>=2 then "active"
					elseif now and here==step[2] then "available" else "clue"
				local n=node(firstWorkshop.id..":"..tostring(i),i,step[1],step[2],status,
					if status~="clue" then step[3] else nil)
				if now then
					n.goal=step[3]
					if i==3 and here==step[2] then n.goal ..= " · 양모 "..tostring(workshop.trialWool or 0).."/4" end
					if here==step[2] and (i==1 or i==3 or firstWorkshop.action) then
						n.journalDestination,n.journalButton = step[4],step[5]
					end
				end
				table.insert(stages,n)
			end
			add({key="production:first_workshop",name=firstWorkshop.name,region="europe",category="research",nodes=stages,
				openKind="firstWorkshop",complete=passed==4,teaser="런던의 첫 직물을 짜서 암스테르담 주문처에 납품하세요."})
		end
	end
	local localWorkshopId, localWorkshopPage, localWorkshopButton, localWorkshopGoal=J.workshopLocalAction(view)
	if localWorkshopId and normalPort(ctx,here) then
		local n=node(localWorkshopId,1,"이 항구의 공방 운영",here,"available",localWorkshopGoal)
		n.goal,n.journalDestination,n.journalButton=localWorkshopGoal,localWorkshopPage,localWorkshopButton
		add({key=localWorkshopId,name=n.title,region="shared",category="research",nodes={n},
			openKind="firstWorkshop",teaser=localWorkshopGoal})
	end
	local riceFarm = view.farmOperator
	local riceRouteMatches = type(riceFarm)=="table" and (riceFarm.research=="held"
		or (riceFarm.observationSite=="charleston_rice"
			and riceFarm.observationCard=="bot_charleston_rice_specimen"
			and riceFarm.studyCard=="bot_charleston_rice_cultivation"))
	-- Read-only view of Charleston's existing rice study/farm route (#20548); never invents completion or submits actions.
	if here=="charleston" and normalPort(ctx,"charleston") and type(riceFarm)=="table"
		and riceFarm.siteId=="charleston_rice" and riceRouteMatches then
		local function nonNegInt(v)
			return type(v)=="number" and v==v and v>=0 and v<math.huge and v%1==0
		end
		local hasSite=false
		for _, site in view.sites or {} do
			if site.id=="charleston_rice" and site.portId=="charleston" then hasSite=true; break end
		end
		local hasScholar=type(view.facilities)=="table" and table.find(view.facilities,"scholar")~=nil
		local researchDone=riceFarm.research=="ready"
		local stage1
		if researchDone then
			stage1=node("charleston_rice:1",1,"연구 해금","charleston","done",
				"찰스턴 쌀밭 현지 관찰과 재배 장부 연구가 확인돼 농장을 운영할 수 있어요.")
			stage1.knowledge="bot_charleston_rice_cultivation"
		elseif riceFarm.research=="observe" then
			local goal=if hasSite then "찰스턴 쌀밭에서 현지 관찰 표본을 직접 살펴보세요."
				else "찰스턴 쌀밭 탐험지를 열 수 있는지 항구에서 확인하세요."
			stage1=node("charleston_rice:1",1,"연구 해금","charleston","available",goal)
			stage1.goal=goal
			if hasSite then stage1.journalDestination,stage1.journalButton="explore","찰스턴 쌀밭 열기" end
		elseif riceFarm.research=="report" then
			local goal=if hasScholar then "찰스턴 서재에서 현지 관찰 표본을 학자에게 보고하세요."
				else "찰스턴 서재가 열린 뒤 현지 관찰 표본을 보고할 수 있어요."
			stage1=node("charleston_rice:1",1,"연구 해금","charleston","active",goal)
			stage1.goal=goal
			if hasScholar then stage1.journalDestination,stage1.journalButton="scholar_report","서재 보고 열기" end
		elseif riceFarm.research=="study" then
			local goal=if hasScholar then "찰스턴 서재에서 찰스턴 쌀밭과 재배 장부 연구를 마치세요."
				else "찰스턴 서재가 열린 뒤 재배 장부 연구를 마칠 수 있어요."
			stage1=node("charleston_rice:1",1,"연구 해금","charleston","active",goal)
			stage1.goal=goal
			if hasScholar then stage1.journalDestination,stage1.journalButton="scholar_paper","서재 연구 열기" end
		else
			local goal=riceFarm.notice or "찰스턴 쌀밭 연구 조건을 아직 확인하지 못했어요."
			stage1=node("charleston_rice:1",1,"연구 해금","charleston","clue",goal)
			stage1.goal=goal
		end
		local receipt=riceFarm.firstHarvest
		local day=view.player and view.player.day
		local harvested=researchDone and riceFarm.owned==true and type(receipt)=="table"
			and nonNegInt(day) and nonNegInt(receipt.day) and receipt.day<=day
			and nonNegInt(receipt.quantity) and receipt.quantity>0
		local stage2,stage3
		if harvested then
			stage2=node("charleston_rice:2",2,"파종/성장","charleston","done",
				"내 논에서 파종하고 돌봄과 성장을 마쳤어요.")
			stage3=node("charleston_rice:3",3,"수확","charleston","done",
				string.format("게임 %d일째 내 논에서 수확한 쌀 %d개를 화물칸에 실었어요.",receipt.day,receipt.quantity))
		elseif not researchDone then
			stage2=node("charleston_rice:2",2,"파종/성장","charleston","clue",nil)
			stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
		elseif riceFarm.actionReady~=true then
			local goal=riceFarm.notice or "현재 농장 장부를 확인할 수 없어요. 항구 농장 화면에서 상태를 확인하세요."
			stage2=node("charleston_rice:2",2,"파종/성장","charleston","active",goal)
			stage2.goal=goal
			stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
			stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
		else
			local permit=riceFarm.quest
			local permitHere=type(permit)=="table" and permit.siteId=="charleston_rice"
			local permitOther=type(permit)=="table" and permit.siteId~="charleston_rice" and riceFarm.phase~="licensed"
			local hasBatch=nonNegInt(riceFarm.starts)
			local isTended=nonNegInt(riceFarm.readyDay)
			local validDay=nonNegInt(day)
			local growthComplete=hasBatch and isTended and (riceFarm.canGather==true or (validDay and day>=riceFarm.readyDay))
			if permitOther then
				local goal="다른 농장("..tostring(permit.siteName or permit.siteId)..")의 운영권 실습을 먼저 마쳐야 해요."
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","clue",goal)
				stage2.goal=goal
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			elseif permitHere and riceFarm.phase=="in_escrow" then
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","done",
					"실습 파종·돌봄·성장을 마쳐 실습 수확물이 장부에 보관됐어요.")
				local goal=if riceFarm.canReport==true then "농장 화면에서 실습 수확물을 제출해 운영권을 받으세요."
					else (riceFarm.notice or "농장 화면에서 실습 수확물 제출 조건을 확인하세요.")
				stage3=node("charleston_rice:3",3,"수확","charleston","active",goal)
				stage3.goal=goal
				stage3.journalDestination,stage3.journalButton="farm","농장 화면 열기"
			elseif growthComplete then
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","done",
					string.format("파종(게임 %d일)과 돌봄·성장을 마쳤어요.",riceFarm.starts))
				local canGather=riceFarm.canGather==true
				local goal=if canGather then (if permitHere and riceFarm.phase~="licensed" then "수확할 때가 됐어요. 농장 화면에서 실습 수확물을 거두세요."
						else "수확할 때가 됐어요. 빈 화물칸을 확인한 뒤 농장 화면에서 수확하세요.")
					else string.format("수확 가능일(게임 %d일)이 됐어요. 빈 화물칸 등 수확 조건을 농장 화면에서 확인하세요.",riceFarm.readyDay)
				stage3=node("charleston_rice:3",3,"수확","charleston",if canGather then "available" else "active",goal)
				stage3.goal=goal
				stage3.journalDestination,stage3.journalButton="farm","농장 화면 열기"
			elseif hasBatch and isTended then
				local goal=if validDay and riceFarm.readyDay>day
					then string.format("자라는 중 · 게임 %d일 뒤(게임 %d일째)에 수확할 수 있어요.",riceFarm.readyDay-day,riceFarm.readyDay)
					else string.format("자라는 중 · 수확 가능 게임 날: %d일째",riceFarm.readyDay)
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","active",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			elseif hasBatch then
				local goal=if riceFarm.canTend==true then "보급품 1개를 써서 농장 화면에서 작물을 돌보세요."
					elseif validDay and day>=riceFarm.starts+1 then "돌볼 날이 됐어요. 보급품 1개를 준비한 뒤 농장 화면에서 작물을 돌보세요."
					else string.format("게임 %d일째 파종했어요. 다음 게임 날에 보급품 1개로 돌볼 수 있어요.",riceFarm.starts)
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","active",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			elseif riceFarm.canPermit==true then
				local goal="농장 화면에서 찰스턴 논 운영권 실습을 맡으세요."
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","available",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			elseif permitHere and riceFarm.phase=="assigned" then
				local goal=if riceFarm.canPlant==true then "농장 화면에서 실습 재배를 시작(파종)하세요."
					else (riceFarm.notice or "농장 화면에서 실습 재배 시작 조건을 확인하세요.")
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","active",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			elseif riceFarm.phase=="licensed" and riceFarm.owned~=true then
				local goal=if riceFarm.canOpen==true then "농장 화면에서 찰스턴 논 운영 자리를 여세요."
					else (riceFarm.notice or "수확 경험을 쌓아 운영 자리를 늘린 뒤 찰스턴 논을 열 수 있어요.")
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","available",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			elseif riceFarm.owned==true then
				local goal=if riceFarm.canPlant==true then "농장 화면에서 찰스턴 논 재배를 시작(파종)하세요."
					else (riceFarm.notice or "농장 화면에서 파종 조건을 확인하세요.")
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","available",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			else
				local goal=riceFarm.notice or "농장 화면에서 현재 상태를 확인하세요."
				stage2=node("charleston_rice:2",2,"파종/성장","charleston","active",goal)
				stage2.goal=goal
				stage2.journalDestination,stage2.journalButton="farm","농장 화면 열기"
				stage3=node("charleston_rice:3",3,"수확","charleston","clue",nil)
			end
		end
		-- Existing saves with no receipt are never inferred from inventory, XP, or training escrow.
		add({key="production:charleston_rice",name="찰스턴 쌀밭과 논 운영",region="new_world",category="research",
			nodes={stage1,stage2,stage3},openKind="charlestonRice",complete=harvested,
			teaser="찰스턴 쌀밭의 현지 연구 해금부터 파종·성장·수확까지의 현재 단계를 확인하세요."})
	end
	local kitchen = view.tavernKitchen
	local recipe, lessonDone = TavernRecipes.progress(kitchen, here)
	local lessonQuest = recipe and ctx.Quests.ById[recipe.questId]
	if recipe and lessonQuest and lessonQuest.portId == here and normalPort(ctx, here) then
		local titles = {"주점 주인에게 배우기", "첫 한 그릇 조리", "첫 손님에게 대접"}
		local goals = {lessonQuest.summary, "배운 조리법으로 지금 가진 화물을 써 첫 그릇을 조리하세요.",
			"만든 음식을 기다리는 손님에게 내고 시식 이야기를 마무리하세요."}
		local stages = {}
		for index, title in ipairs(titles) do
			local status = if index <= lessonDone then "done" elseif index == lessonDone+1 then "available" else "clue"
			local stageId = if index == 1 then recipe.questId else recipe.questId .. ":" .. tostring(index)
			local n=node(stageId,index,title,here,status,if status=="clue" then nil else goals[index])
			n.goal=if status=="clue" then nil else goals[index]
			if index == 1 then n.questId, n.knowledge = recipe.questId, recipe.cardId end
			if status ~= "clue" then
				local prose=if index==1 then (if status=="done" then lessonQuest.result else lessonQuest.story)
					elseif index==2 then recipe.description else "아직 따뜻한 그릇을 손님에게 내자. 주점의 첫 평가는 장부가 아니라 식탁에서 시작된다."
				n.recipeNarrative = { prose={prose or goals[index]}, lines={} }
			end
			table.insert(stages,n)
		end
		-- Read-only continuation for Amsterdam's licensed paid kitchen (#20543); never cooks, serves or collects.
		local permitQuestId = kitchen.permitQuestId
		local permitQuest = type(permitQuestId)=="string" and ctx.Quests.ById[permitQuestId]
		local amsterdamRunning = here=="amsterdam" and kitchen.portId=="amsterdam" and not kitchen.regional
			and kitchen.phase=="running" and permitQuestId=="q_tavern_amsterdam_first_order" and permitQuest~=nil
			and A.questStatus(view,permitQuestId,permitQuest)=="done"
		local entryName = recipe.dish.." · 주점 첫 수업"
		local entryTeaser = lessonQuest.summary
		if amsterdamRunning then
			local function nonNegInt(v)
				return if type(v)=="number" and v==v and v>=0 and v<math.huge and v%1==0 then v else 0
			end
			local orderAvailable = kitchen.orderAvailable==true
			local pendingRevenue = nonNegInt(kitchen.pendingRevenue)
			local canCollect = kitchen.canCollect==true and pendingRevenue>0
			local operatingXp = nonNegInt(kitchen.operatingXp)
			local orderLine = if orderAvailable then "오늘 유료 주문 1건 가능" else "오늘 주문 마감"
			local payoutLine = if canCollect then string.format("받을 매출 %d코인 수금 가능",pendingRevenue)
				elseif pendingRevenue>0 then string.format("받을 매출 %d코인 (수금 조건 확인)",pendingRevenue)
				else "받을 매출 0코인"
			local orderStatus = if operatingXp>0 then "done" elseif orderAvailable then "available" else "active"
			local orderNode = node(recipe.questId..":4",4,"첫 유료 주문",here,orderStatus,
				string.format("%s · %s · 운영 경험치 %d",orderLine,payoutLine,operatingXp))
			orderNode.goal = if operatingXp>0 then string.format("운영 경험치 %d · %s",operatingXp,orderLine)
				elseif orderAvailable then "기존 주방 화면에서 수프를 준비해 오늘의 첫 유료 주문을 대접하세요."
				else "오늘 주문은 마감됐어요. 주방 화면에서 현재 운영 상태를 확인하세요."
			table.insert(stages,orderNode)
			-- Server saves do not persist a first-collection flag, so never mark this ledger step done.
			local ledgerStatus = if canCollect then "available" elseif pendingRevenue>0 or operatingXp>0 then "active" else "available"
			local ledgerText = if canCollect then string.format("%s · %s · 운영 경험치 %d. 기존 주방 화면에서 매출을 확인하고 받을 수 있어요.",orderLine,payoutLine,operatingXp)
				elseif pendingRevenue>0 then string.format("%s · %s · 운영 경험치 %d. 지금은 수금할 수 없어요. 코인 보유 한도 등 수금 조건을 주방 장부에서 확인하세요.",orderLine,payoutLine,operatingXp)
				elseif operatingXp>0 then string.format("%s · 받을 매출 0코인 · 운영 경험치 %d. 수금 완료 이력은 별도로 기록되지 않아 주방 장부에서 확인하세요.",orderLine,operatingXp)
				else string.format("%s · 받을 매출 0코인 · 운영 경험치 0. 아직 기록된 수금 가능 매출이 없어요.",orderLine)
			local ledgerNode = node(recipe.questId..":5",5,"매출 장부",here,ledgerStatus,ledgerText)
			ledgerNode.goal = if canCollect then string.format("주방 장부에서 받을 매출 %d코인을 확인하세요.",pendingRevenue)
				elseif pendingRevenue>0 then "코인 보유 한도 등 수금 조건을 확인한 뒤 주방 장부에서 매출을 확인하세요."
				else string.format("%s · 주방 장부에서 운영 상태를 확인하세요.",orderLine)
			table.insert(stages,ledgerNode)
			entryName = recipe.dish.." · 암스테르담 주방"
			entryTeaser = "허가받은 암스테르담 주방의 오늘 유료 주문과 매출 장부를 확인하세요."
		end
		add({key="tavern-recipe:"..here,name=entryName,region="shared",category="research",
			nodes=stages,openKind="tavernRecipe",teaser=entryTeaser,complete=lessonDone==3 and not amsterdamRunning})
	end
	local mineCase=view.stockholmIronEpisode
	if mineCase and mineCase.id==IronEpisode.id and normalPort(ctx,IronEpisode.port) then
		local nodes={}
		for i,stage in IronEpisode.Stages do
			local current=mineCase.stage==i
			local n=node(stage[1],i,stage[2],IronEpisode.port,if mineCase.stage>i then "done" elseif current then "available" else "clue",stage[3])
			n.questId,n.goal=stage[1],stage[3] -- only the native authored-narrative lookup, not a second quest.
			if mineCase.stage>2 and i==2 then n.knowledge=IronEpisode.card end
			if current then n.ironAction,n.ironBlocked=mineCase.action,mineCase.blocked end
			table.insert(nodes,n)
		end
		local ending=mineCase.ending and IronEpisode.Conclusions[mineCase.ending]
		local last=ending or {"iron_decision","증언을 남기는 법","항만청에 정정본을 접수할 방식을 골라 주세요."}
		local finish=node(last[1],5,last[2],IronEpisode.port,if ending then "done" elseif mineCase.stage==5 then "available" else "clue",last[3])
		finish.questId,finish.goal=last[1],last[3]
		if mineCase.stage==5 then finish.ironAction,finish.ironBlocked=mineCase.action,mineCase.blocked end
		table.insert(nodes,finish)
		add({key=IronEpisode.id,name=IronEpisode.title,region="europe",category="research",nodes=nodes,
			complete=ending~=nil,teaser=IronEpisode.teaser,openKind="stockholmIron"})
	end
	-- All starting countries have one region-authored livelihood story.
	-- Only the current server projection supplies activity and learning evidence.
	local livelihood=view.startingLivelihood
	if type(livelihood)=="table" and type(livelihood.key)=="string" and type(livelihood.stages)=="table" then
		local ns={}
		for i,stage in livelihood.stages do
			if type(stage.id)~="string" or type(stage.title)~="string" then continue end
			local n=node(stage.id,i,stage.title,normalPort(ctx,stage.portId),stage.status,stage.goal)
			n.goal,n.blocked=stage.goal,stage.blocked
			n.knowledge=stage.cardId
			n.livelihoodAction=stage.action
			if stage.status~="clue" then
				n.recordedNarrative=StartingNationScenes.forStage(livelihood.nation,livelihood.home,stage.id,stage.status,stage.goal)
					or {prose={stage.goal},lines={}}
			end
			table.insert(ns,n)
		end
		add({key=livelihood.key,name=livelihood.title,region=livelihood.region,category="explore",nodes=ns,
			teaser=livelihood.teaser,openKind="startingLivelihood"})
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
	-- The server retains active and completed quests across ports. The local
	-- activity view is deliberately current-port only; do not lose those
	-- saved quests when the captain sails away. Reuse the existing records,
	-- not an invented unlock, reward, or accept action.
	local function appendRecorded(record, status)
		if type(record)~="table" or type(record.id)~="string" or indexed[record.id] then return end
		local q=ctx.Quests.ById[record.id]
		if not q or q.cardAcquisitionRegion or q.cardAcquisitionGoal or q.cardAcquisitionPaused or q.cardAcquisitionLegacy then return end
		-- An untouched remote commission is still offered only at its native
		-- destination. Active and completed evidence remains global.
		if status=="available" and q.portId and q.portId~=here then return end
		local n=questNode(ctx,A,view,q,1,status,record)
		local target=record.discoveryDestination
		if status=="active" and not n.portId and type(target)=="table" then
			n.portId=normalPort(ctx,target.portId)
			n.place=target.name
		end
		if status~="done" and type(record.progress)=="number" and type(record.amount)=="number"
			and record.amount>0 and record.progress>=0 then
			n.goal=(n.goal or q.name).." · "..tostring(record.progress).."/"..tostring(record.amount)
		end
		local passage=if status=="done" then record.ending else record.story
		if type(passage)=="string" and passage~="" then n.recordedNarrative={prose={passage},lines={}} end
		local strand=q.strand
		local category=if strand=="main" or strand=="history" or strand=="legend" or strand=="research" or strand=="companion" then strand
			elseif q.companionId then "companion"
			elseif q.kind=="win" or q.kind=="war_clear" or q.kind=="duel_leader" then "battle"
			elseif q.kind=="research" or q.kind=="understand" or q.kind=="understand_card" then "research" else "explore"
		add({key="local:"..q.id,name=q.name,region="shared",category=category,nodes={n},
			teaser=q.summary,openKind="prologueQuest"})
		indexed[q.id]=true
	end
	local records=view.quests or {}
	-- Completed wins over stale duplicate active/available records.
	for _, status in {"done","active","available"} do
		for _, record in records[status] or {} do appendRecorded(record,status) end
	end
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

local INDEPENDENT_CATEGORY={battle=true,explore=true,history=true,legend=true}

function J.filtered(stories,filter)
	local out={}
	for _, r in stories do
		if (not filter.region or r.region==filter.region) and (not filter.category or r.category==filter.category or (filter.category=="independent" and INDEPENDENT_CATEGORY[r.category])) then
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

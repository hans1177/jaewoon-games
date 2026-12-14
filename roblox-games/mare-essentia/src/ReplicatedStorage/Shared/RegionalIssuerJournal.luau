--!nonstrict
-- Read-only Journal adapters for actual issuer/service states, not a quest owner.
local M={}
local Yard=require(script.Parent.MareJournalStarterYardFork)
local COURT="q_royal_sound_survey"
local CP="copenhagen"
local CS="copenhagen_sound"
local Y=Yard.orderedIds
local YK={"starter_repair","starter_supply","starter_plating"}
local YA={"intro_admiral_2","intro_yard_1","intro_yard_1"}
local COURT_PHASES={"sealed_letter","field_log","palace_report","filed_chart"}
local COURT_LABELS={"봉인된 왕실 서신","외레순에 남은 두 표식","두 기록을 왕궁에 보고","장부에 남은 측량도"}
local COURT_GOALS={
	"코펜하겐 왕궁에서 받은 서신을 확인하고 외레순 해협 현장으로 이동",
	"외레순 해협의 지정 기준 지점을 조사하고 최종 구역을 마친 뒤 귀환",
	"코펜하겐 왕궁의 왕실 서기관에게 실제 귀환 기록과 측량 결과를 보고",
	"왕궁 장부에 남긴 외레순 측량도를 다시 읽기",
}
local function courtDocument(view)
	for _,entry in view.mailDocuments or {} do
		local doc=entry.document
		if doc and doc.kind=="court" and doc.id==COURT and doc.portId==CP then return true end
	end
	return false
end
local function localCourtState(view)
	local letter=view.palace and view.palace.courtLetter
	if letter and letter.id==COURT and letter.portId==CP and letter.siteId==CS then return letter.phase end
	return nil
end
local function court(ctx,view,A,node)
	local q=ctx.Quests.ById[COURT]
	if not q or q.kind~="court_survey" or q.portId~=CP or q.exploreSite~=CS or q.amount~=1
		or not q.courtLetter or q.courtLetter.observation~="site_copenhagen_castle"
		or not ctx.Ports.Ports[CP] then return nil end
	local status,live=A.questStatus(view,COURT,q)
	local exact=localCourtState(view)
	local completion=status=="done" and type(live)=="table" and live.id==COURT
	local active=status=="active" and type(live)=="table" and live.id==COURT
	local progress=active and live.progress
	local returned=active and ((type(progress)=="number" and progress>=q.amount) or exact=="report")
	local sent=exact=="letter" or courtDocument(view)
	if exact=="legacy" and not completion then return nil end
	if not (completion or active or sent) then return nil end
	local phases={
		if completion or active then "done" else "available",
		if completion or returned then "done" elseif active then "active" else "clue",
		if completion then "done" elseif returned then "active" else "clue",
		if completion then "done" else "clue",
	}
	local ns={}
	for i,key in COURT_PHASES do
		local stage=node(COURT..":"..key,i,COURT_LABELS[i],CP,phases[i],nil)
		stage.questId=COURT
		stage.goal=COURT_GOALS[i]
		if i==2 then stage.place="외레순 해협" end
		-- A completed View row is historical evidence, not a new receipt.
		-- Even its original award icon remains subject to the existing ownership filter.
		if i==4 and completion then
			stage.text=live.ending
			stage.knowledge=(live.receipt and live.receipt.discovery and live.receipt.discovery.id) or q.rewardCardId
		end
		table.insert(ns,stage)
	end
	return {key="issuer:copenhagen_sound",id=COURT,name=q.name,region="europe",category="explore",
		nodes=ns,teaser="같은 여울을 그린 두 장의 해도가 서로 다른 위치를 가리킨다.",openKind="localQuest",issuerKind="court"}
end
local function yard(ctx,view,node)
	local entries=view.quests and view.quests.starter and view.quests.starter.entries
	if not entries then return nil end
	local observed={}
	for _,record in entries do if table.find(Y,record.id) then observed[record.id]=record end end
	local here=view.player and view.player.portId
	local registered=here and ctx.Ports.Ports[here]
	local atYard=registered and registered.shipyard==true and view.shipyard and view.shipyard.available==true
	local ns, visible={},false
	for i,id in Y do
		local q=ctx.Quests.ById[id]
		local live=observed[id]
		if not q or q.kind~=YK[i] or q.after~=YA[i] or q.starterTab~="yard" or q.starterGiver~="harbor"
			or (i==3 and q.starterPage~="refit") or not live or live.giver~="harbor" or live.tab~="yard"
			or live.after~=YA[i] or (i==3 and live.page~="refit") then return nil end
		local status=live.status
		if status=="done" or atYard and (status=="active" or status=="available") then visible=true else status="clue" end
		local n=node(id,i,q.name,if atYard and (status=="active" or status=="available") then here else nil,status,nil)
		n.questId=id
		n.goal=q.summary
		table.insert(ns,n)
	end
	if not visible then return nil end
	return {key=Yard.id,id=Yard.first,name=Yard.title,region="shared",category="explore",
		nodes=ns,edges=Yard.edges,
		teaser="고친 배를 다시 내보내기 전에 먹을 것과 선체를 각각 살핀다.",openKind="localQuest",issuerKind="yard"}
end

local function guild(ctx,view,A,node)
	local source=ctx.Quests.GuildStory
	if not source or source.Port~="lisbon" or source.Key~="discovery:local_lisbon_guild" or not ctx.Ports.Ports.lisbon then return nil end
	local ids={"q_side_lisbon_guild_1","q_side_lisbon_guild_2","q_side_lisbon_guild_3"}
	if source.FieldQuest~=ids[1] or source.ContractQuest~=ids[2] or source.CloseQuest~=ids[3] then return nil end
	local kinds={"discover_card","guild_contract","deliver"}
	local ns,visible={},false
	for i,id in ids do
		local q=ctx.Quests.ById[id]
		if not q or q.kind~=kinds[i] or q.facilityGiver~="guild" or q.portId~="lisbon"
			or (i>1 and q.storyAfter~=ids[i-1])
			or (i==1 and (q.exploreSite~="auto_relic_lisbon_low" or q.cardId~="relic_ship_log"))
			or (i==3 and (q.goodId~="timber" or q.amount~=1)) then return nil end
		local status,live=A.questStatus(view,id,q)
		if status~="done" and status~="active" and status~="available" then status="clue" else visible=true end
		local port,goal="lisbon",q.summary
		if i==2 and status=="active" then
			local contract=view.guild and view.guild.contract
			if contract and contract.storyQuestId==id and type(contract.daysLeft)=="number" and contract.daysLeft>=0
				and contract.toPortId~="lisbon" and ctx.Ports.Ports[contract.toPortId] then
				port=contract.toPortId
				goal="지정 납품항: "..ctx.Ports.Ports[port].name.." · 기존 계약 납품 후 리스본 상인 길드에 보고"
			elseif live and (tonumber(live.progress) or 0)>=q.amount then
				goal="목적지 인수 기록 확인 완료 · 리스본 상인 길드에 계약 결과 보고"
			end
		end
		local stage=node(id,i,q.name,port,status,if status=="done" and live then live.ending else q.story)
		stage.questId=id
		stage.goal=goal
		table.insert(ns,stage)
	end
	if not visible then return nil end
	return {key=source.Key,id=ids[1],name=source.ArcName,region="europe",category="history",
		nodes=ns,teaser="출항 장부에는 물건이 남았는데 받을 사람의 이름만 없다.",openKind="localQuest",issuerKind="guild"}
end

function M.collect(ctx,view,A,node)
	local result={}
	local first=court(ctx,view,A,node)
	if first then table.insert(result,first) end
	local second=yard(ctx,view,node)
	if second then table.insert(result,second) end
	local third=guild(ctx,view,A,node)
	if third then table.insert(result,third) end
	return result
end
return M

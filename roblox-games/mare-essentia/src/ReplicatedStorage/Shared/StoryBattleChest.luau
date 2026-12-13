--!nonstrict
-- The table rolls the highest offered grade once, never once per candidate.
local Taxonomy=require(script.Parent.KnowledgeTaxonomy)
local M = {}
M.Names = {"일반", "고급", "희귀", "영웅", "전설"}
M.Art = {"common", "uncommon", "rare", "epic", "legend"}
M.Weights = {{70,25,5,0,0},{20,65,14,1,0},{0,30,60,9,1},{0,0,35,62,3},{0,0,0,90,10}}
local Grade = {Common=1,Uncommon=2,Rare=3,Epic=4,Legendary=5}
function M.grade(difficulty)
	return math.clamp((difficulty or 3)-1, 1, 5)
end
function M.highest(tier,rng)
	local roll=math.clamp(math.floor(rng()*100)+1,1,100)
	for grade,weight in M.Weights[tier] do
		roll-=weight
		if roll<=0 then return grade end
	end
end
function M.pool(D, region)
	local BC=D.BoardingCards
	local out,neutral={},{}
	local function add(id)
		local def=BC.Units[id] or BC.Specials[id]
		if not def or def.knowledge or def.journey or (D.Cards and D.Cards.ById[id]) then return end
		local name=BC.collectionRarity and BC.collectionRarity(id) or def.rarity
		out[id]=Grade[name] or (if def.hero then 4 else 1)
	end
	local fac=region~="lost" and BC.Factions[region]
	for _,id in fac and fac.roster or {} do add(id) end
	for _,id in BC.NeutralRoster do
		add(id)
		if out[id] then neutral[id]=true end
	end
	return out,neutral
end
function M.draw(pool, tier, rng, neutral)
	local highest=M.highest(tier,rng)
	local top, lower, lowNeutral={},{},{}
	for id,grade in pool do
		if grade==highest then table.insert(top,id)
		elseif grade<highest then table.insert(lower,id) end
		if tier==1 and neutral and neutral[id] and grade<=math.min(highest,2) then table.insert(lowNeutral,id) end
	end
	if #top==0 or #top+#lower<3 then return nil end
	table.sort(top)
	table.sort(lower)
	local function take(list)
		return table.remove(list,math.clamp(math.floor(rng()*#list)+1,1,#list))
	end
	local ids={take(top)}
	if tier==1 and not (neutral and neutral[ids[1]] and pool[ids[1]]<=2) and #lowNeutral>0 then
		table.sort(lowNeutral)
		local id=take(lowNeutral)
		table.insert(ids,id)
		local list=if pool[id]==highest then top else lower
		local at=table.find(list,id)
		if at then table.remove(list,at) end
	end
	while #ids<3 do table.insert(ids,take(if #lower>0 then lower else top)) end
	for i=#ids,2,-1 do
		local j=math.clamp(math.floor(rng()*i)+1,1,i)
		ids[i],ids[j]=ids[j],ids[i]
	end
	return ids
end
M.CollectionRegions={"europe","east_asia","new_world","middle_east","southeast_asia","africa"}
local WorldRegion = {atlantic_europe="europe",mediterranean="europe",north_sea="europe",
	red_sea="middle_east",west_africa="africa",east_africa="africa",americas="new_world",
	east_asia="east_asia",south_asia="southeast_asia",southeast_asia="southeast_asia"}
local LocalRegion={levant="middle_east",cyprus="middle_east",egypt="africa",morocco="africa",
	algeria="africa",tunisia="africa",tripoli="africa",mauritius="africa",canary="africa",
	st_helena="africa",russian_america="new_world",new_guinea=false,marianas=false,fiji=false,
	polynesia=false,hawaii=false,new_zealand=false,australia=false,tasmania=false}
local Physical={discover=true,explore=true,visit=true}
local function regionOf(D,id)
	local port=id and D.Ports.Ports[id]
	if not port then return nil end
	local manual=LocalRegion[port.country]
	if manual~=nil then return if manual then manual else nil end
	if port.country=="ottoman" then return "middle_east" end
	return WorldRegion[D.CultureRegions.ofPort(D.Ports.Ports,id)]
end
function M.collectionKey(region,tier) return ("knowledge:%s:%d"):format(region,tier) end
function M.collectionParts(source)
	if type(source)~="string" then return nil end
	local region,tier=source:match("^knowledge:([a-z_]+):([1-5])$")
	if not region or not table.find(M.CollectionRegions,region) then return nil end
	return region,tonumber(tier)
end
function M.collectionProgress(D,state)
	local found={}
	for id,owned in state.discovered do
		local card=owned==true and D.Cards.ById[id]
		if not card or card.field=="Lost" or card.field=="Military" then continue end
		local origin=state.cardOrigins and state.cardOrigins[id]
		if origin and origin.method=="card" then continue end
		local meta=card.meta or {}
		local source=meta.region or card.visitPort
		if not source and origin and Physical[origin.method] then source=origin.portId end
		if not source and origin and origin.method=="quest" then
			local q=origin.questId and D.Quests.ById[origin.questId]
			if q and state.quests.done[q.id] and (q.rewardCardId==id or q.cardId==id) then source=q.portId end
		end
		local region=regionOf(D,source)
		local tier=Grade[card.rarity]
		local discipline=meta.discipline or Taxonomy.DisciplineOfField[card.field]
		if region and tier and type(discipline)=="string" then
			local key=M.collectionKey(region,tier)
			local fields=found[key] or {}
			if not fields[discipline] or id<fields[discipline] then fields[discipline]=id end
			found[key]=fields
		end
	end
	local out={}
	for key,fields in found do
		local ids={}
		for _,id in fields do table.insert(ids,id) end
		table.sort(ids)
		out[key]={count=#ids, ids={ids[1],ids[2],ids[3],ids[4],ids[5]}}
	end
	return out
end
function M.spec(D,state,source,legacy,recovery)
	local collectionRegion,collectionTier=M.collectionParts(source)
	if collectionRegion then
		if legacy==nil and state.stats.knowledgeChestTaken and state.stats.knowledgeChestTaken[source]==true then
			return collectionRegion,collectionTier
		end
		return nil
	end
	local q=D.Quests.ById[source]
	if q and state.quests.done[source] and q.cardAcquisitionRegion and not q.cardAcquisitionPaused
		and (not q.cardAcquisitionGoal or recovery) and q.cardAcquisitionRegion~="lost"
		and (legacy==nil or legacy==q.battleCardRewardId) then
		local route=D.Quests.CardAcquisition.ByQuest[source]
		local difficulty=q.difficulty or (route and route.difficulty) or 4
		local longFinal=difficulty>=5 and (q.amount or 0)>=6
		return q.cardAcquisitionRegion, if longFinal then 5 else M.grade(difficulty)
	end
	local bossId=string.match(source,"^sea%-study:([%w_]+)$")
	local boss=bossId and D.Bosses.ById[bossId]
	local rec=bossId and state.bosses[bossId]
	local id=bossId and D.CardBook.BOSS_CARD[bossId]
	if boss and rec and rec.defeated>0 and rec.legend and rec.legend.studyDone
		and state.reported[boss.cardId] and (legacy==nil or legacy==id) then
		local region=D.CardBook.continentOf(id) or "neutral"
		return if region=="lost" then "neutral" else region, 4
	end
	return nil
end
function M.restore(D,state,source,value)
	if type(source)~="string" or #source>96 then return nil end
	local legacy=if type(value)=="string" then value else nil
	if not legacy and type(value)~="table" then return nil end
	local region,tier=M.spec(D,state,source,legacy,true)
	if not region then return nil end
	if not legacy and value.region==region and type(value.tier)=="number"
		and value.tier>=1 and value.tier<=5 and value.tier==math.floor(value.tier) then tier=value.tier end
	local ids={}
	if not legacy and type(value.ids)=="table" then
		local pool=M.pool(D,region)
		for _,id in value.ids do
			if #ids>=3 then break end
			if type(id)=="string" and pool[id] and not table.find(ids,id) then table.insert(ids,id) end
		end
	end
	return {region=region,tier=tier,ids=if #ids==3 then ids else nil}
end
return M

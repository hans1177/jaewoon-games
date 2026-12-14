--!nonstrict
-- The table rolls the highest offered grade once, never once per candidate.
local Taxonomy=require(script.Parent.KnowledgeTaxonomy)
local M = {}
M.Names = {"일반", "고급", "희귀", "영웅", "전설"}
M.Art = {"common", "uncommon", "rare", "epic", "legend"}
M.ShopRegions={"europe","east_asia","new_world","middle_east","southeast_asia","africa","neutral"}
-- Keep old epochs immutable: future price changes append a new epoch instead of
-- repricing a receipt. Only this server-side quote is charged or refunded.
local CURRENT_SHOP_EPOCH=1
local shopPriceEpochs=table.freeze({ [1]=table.freeze({180,450,1100,2600,6000}) })
M.ShopPrices=shopPriceEpochs[CURRENT_SHOP_EPOCH]
M.ShopTradeRequired={0,0,5000,15000,30000}
local function shopNumber(value)
	return type(value)=="number" and value>=1 and value<=1000000000 and value%1==0
end
function M.newShopPayment(tier,order,token)
	local amount=shopNumber(tier) and shopPriceEpochs[CURRENT_SHOP_EPOCH][tier]
	if not amount or not shopNumber(order) or not shopNumber(token) then return nil end
	return {epoch=CURRENT_SHOP_EPOCH,amount=amount,order=order,token=token}
end
function M.shopPaidAmount(box)
	local paid=box.payment
	if type(paid)~="table" or not shopNumber(paid.epoch) or not shopNumber(box.tier) or not shopNumber(box.order) or not shopNumber(box.token)
		or paid.order~=box.order or paid.token~=box.token then return nil end
	local schedule=shopPriceEpochs[paid.epoch]
	local amount=schedule and schedule[box.tier]
	return if amount and paid.amount==amount then amount else nil
end
function M.creditTrade(state,country,profit)
	if type(country)~="string" or type(profit)~="number" or profit~=profit or math.abs(profit)==math.huge then return {} end
	state.stats.cardShopTradeProfit=state.stats.cardShopTradeProfit or {}
	local records=state.stats.cardShopTradeProfit
	local current=records[country] or { net=0, peak=0 }
	local previous=current.peak
	current.net=math.clamp(current.net+profit,-1000000000,1000000000)
	current.peak=math.max(current.peak,current.net,0)
	records[country]=current
	local unlocked={}
	for _,threshold in M.ShopTradeRequired do 
		if previous<threshold and current.peak>=threshold then table.insert(unlocked,threshold) end
	end
	return unlocked
end
local CultureShop={north_sea="europe",atlantic_europe="europe",mediterranean="europe",
	east_asia="east_asia",southeast_asia="southeast_asia",south_asia="southeast_asia",
	red_sea="middle_east",west_africa="africa",east_africa="africa",americas="new_world"}
local RegionalOverride={ottoman="middle_east",levant="middle_east",cyprus="middle_east",egypt="africa",
	morocco="africa",algeria="africa",tripoli="africa",tunisia="africa",mauritius="africa",
	canary="africa",st_helena="africa",russian_america="new_world",new_guinea=false,marianas=false,
	fiji=false,polynesia=false,hawaii=false,new_zealand=false,australia=false,tasmania=false}
function M.shopRegion(D,port)
	local fixed=RegionalOverride[port.country]
	if fixed~=nil then return if fixed then fixed else nil end
	return CultureShop[D.CultureRegions.ofPort(D.Ports.Ports,port.id)]
end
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
function M.pool(D, region, includeJourney)
	local BC=D.BoardingCards
	local out,neutral={},{}
	local function add(id)
		local def=BC.Units[id] or BC.Specials[id]
		if not def or def.knowledge or (def.journey and not includeJourney) or (D.Cards and D.Cards.ById[id]) then return end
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
function M.canBuy(pool,tier,neutral)
	for highest,weight in M.Weights[tier] do
		if weight>0 then
			local exact,eligible,lowNeutral=false,0,false
			for id,grade in pool do
				if grade<=highest then eligible+=1 end
				if grade==highest then exact=true end
				if neutral[id] and grade<=math.min(highest,2) then lowNeutral=true end
			end
			if not exact or eligible<3 or (tier==1 and not lowNeutral) then return false end
		end
	end
	return true
end
function M.draw(pool, tier, rng, neutral,owned,existingHighest)
	-- Replacing wholly unusable choices must not roll the box's grade a second time.
	local highest=existingHighest or M.highest(tier,rng)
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
	local ids={}
	if highest==5 and owned then
		local fresh={}
		for _,id in top do if (owned[id] or 0)==0 then table.insert(fresh,id) end end
		if #fresh>0 then
			local id=take(fresh)
			table.insert(ids,id)
			table.remove(top,assert(table.find(top,id)))
		end
	end
	if #ids==0 then ids[1]=take(top) end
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
function M.restoreShop(_D,box,order)
	if type(box)~="table" or not table.find(M.ShopRegions,box.region)
		or not shopNumber(box.tier) or not M.Names[box.tier] or not shopNumber(box.token)
		or not shopNumber(order) or order~=box.order or type(box.ids)~="table" or #box.ids~=3 then return nil end
	local ids={}
	for i in box.ids do
		if type(i)~="number" or i%1~=0 or i<1 or i>3 then return nil end
	end
	for i=1,3 do
		local id=box.ids[i]
		-- A changed catalogue may retire a real paid candidate. Preserve its
		-- original position/token; only current eligible pool IDs can be granted.
		if type(id)~="string" or #id>80 or not id:match("^[%w_.%-]+$") or table.find(ids,id) then return nil end
		ids[i]=id
	end
	local amount=M.shopPaidAmount(box)
	local payment=if amount then {epoch=box.payment.epoch,amount=amount,order=order,token=box.token} else nil
	return {region=box.region,tier=box.tier,token=box.token,order=order,ids=ids,payment=payment}
end
function M.collectionKey(tier) return ("knowledge:%d"):format(tier) end
function M.collectionTier(source)
	if type(source)~="string" then return nil end
	local tier=source:match("^knowledge:([1-5])$")
	return tonumber(tier)
end
function M.collectionFaction(D,state)
	local faction=D.BoardingCards.factionOf(state.nationId)
	return if faction~="lost" and D.BoardingCards.Factions[faction] then faction else "neutral"
end
function M.collectionProgress(D,state)
	local found,used={},{}
	for _,receipt in state.stats.knowledgeChestTaken or {} do
		if type(receipt)=="table" then for _,id in receipt do used[id]=true end end
	end
	for id,owned in state.discovered do
		if used[id] then continue end
		local card=owned==true and D.Cards.ById[id]
		if not card or card.field=="Lost" or card.field=="Military" or id=="relic_lostchart" then continue end
		local origin=state.cardOrigins and state.cardOrigins[id]
		if origin and origin.method=="card" then continue end
		local meta=card.meta or {}
		local tier=Grade[card.rarity]
		local discipline=meta.discipline or Taxonomy.DisciplineOfField[card.field]
		if tier and type(discipline)=="string" then
			local key=M.collectionKey(tier)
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
	local collectionTier=M.collectionTier(source)
	if collectionTier then
		if legacy==nil and state.stats.knowledgeChestTaken and state.stats.knowledgeChestTaken[source]~=nil then
			return M.collectionFaction(D,state),collectionTier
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

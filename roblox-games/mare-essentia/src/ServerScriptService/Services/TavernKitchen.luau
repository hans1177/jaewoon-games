--!nonstrict
-- Server-only kitchen accounting. All authority and durable snapshot writes
-- belong to the existing server action lock/PlayerSnapshotGuard, not the client.
local M = {}
local PORT, DISH = "amsterdam", "amsterdam_milk_cheese_soup"
local RECIPE, PERMIT = "q_tavern_amsterdam_recipe", "q_tavern_amsterdam_first_order"
local MAX_DAY, MAX_COIN, MAX_STOCK, MAX_XP, MAX_SITES = 365000, 1e9, 4, 10000, 5
local MAX_REGIONAL_ORDER=1000
local ingredients = table.freeze({ "milk", "cheese" })
-- Region-specific learned menus share the existing five-venue operating ledger.
local function lesson(portId,dishName,...)
	local inputs=table.freeze({...})
	return table.freeze({portId=portId,dishName=dishName,dishId=portId.."_house_dish",recipeQuestId="q_tavern_"..portId.."_recipe",permitQuestId="q_tavern_"..portId.."_first_order",inputs=inputs})
end
-- All regional starter taverns have an initial lesson and a licensed paid order.
-- Do not infer ingredient origin from cargo (the current ledger has no lot provenance).
local regional = table.freeze({
	london=lesson("london","우유 생선 스튜","fish","milk"),
	lisbon=lesson("lisbon","올리브유 소금 생선","salt","fish","olive_oil"),
	venice=lesson("venice","석호 생선 국물","olive_oil","fish"),
	istanbul=lesson("istanbul","사프란 쌀밥","saffron","rice"),
	busan=lesson("busan","생선 쌀죽","rice","fish"),
	nagasaki=lesson("nagasaki","소금 생선 주먹밥","rice","fish","salt"),
	rouen=lesson("rouen","사과 우유 수프","apple","milk"),
	copenhagen=lesson("copenhagen","소금 생선 국물","fish","salt"),
	gothenburg=lesson("gothenburg","치즈 생선 스튜","fish","cheese"),
	stockholm=lesson("stockholm","군도 소금 생선국","fish","salt"),
	zanzibar=lesson("zanzibar","정향 생선밥","cloves","rice","fish"),
	calicut=lesson("calicut","후추 생선밥","pepper","rice","fish"),
	veracruz=lesson("veracruz","카카오 단맛 음료","cocoa","sugar"),
	havana=lesson("havana","선창의 소금 생선구이","fish","salt"),
	canton=lesson("canton","차 향 생선국","tea","fish","rice"),
	seville=lesson("seville","후추 올리브유 생선","pepper","fish","olive_oil"),
	osaka=lesson("osaka","생선 쌀국","rice","fish"),
	cadiz=lesson("cadiz","오렌지 시럽 절임","orange","sugar"),
	marseille=lesson("marseille","오렌지 올리브유 생선","orange","olive_oil","fish"),
	genoa=lesson("genoa","오렌지 올리브유 접시","orange","olive_oil"),
	mombasa=lesson("mombasa","코코넛 생선밥","coconut","rice","fish"),
	edo=lesson("edo","쌀 생선 덮밥","rice","fish"),
	incheon=lesson("incheon","쌀 생선죽","rice","fish"),
	cochin=lesson("cochin","후추 코코넛밥","rice","pepper","coconut"),
	charleston=lesson("charleston","쌀 생선 스튜","rice","fish"),
})
function M.recipeForPort(portId) return regional[portId] end
function M.ingredientsForPort(portId) return if portId==PORT then ingredients else regional[portId] and regional[portId].inputs end
function M.permitForPort(portId) return if portId==PORT then PERMIT elseif regional[portId] then regional[portId].permitQuestId else nil end
local actions = { TavernCook=true, TavernServeGuest=true, TavernOpenKitchen=true, TavernServeOrder=true, TavernCollect=true }
M.actions = table.freeze(actions)
M.pilot = table.freeze({ portId=PORT, dishId=DISH, dishName="치즈 우유 수프", recipeQuestId=RECIPE, permitQuestId=PERMIT, maxSites=MAX_SITES })

local function int(n, lo, hi) return type(n)=="number" and n >= lo and n <= hi and n % 1 == 0 end
local function finite(n) return type(n)=="number" and n==n and n>=0 and n<=MAX_COIN end
local function guid(s)
	return type(s)=="string" and #s==36 and s:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$")~=nil
end
local function snapTable(x,k)
	return if type(x)=="table" and type(x[k])=="table" then x[k] else nil
end
local function questFlag(s,id)
	local done=snapTable(snapTable(s,"quests"),"done")
	return done~=nil and done[id]==true
end
function M.guestEvidence(state,portId)
	local x=M.restore(snapTable(state,"tavernKitchen"))
	local port=portId or PORT
	local row=x and x.regional and x.regional[port]
	return if x and int(x.xp,1,MAX_XP) and (if port==PORT then x.guestServed==true else row and row.served==true) then 1 else 0
end
local function harvestStamp(port,row)
	local menu=M.ingredientsForPort(port)
	if not menu or type(row)~="table" or type(row.plotId)~="string" or #row.plotId>64
		or type(row.product)~="string" or not table.find(menu,row.product)
		or not int(row.harvestDay,0,MAX_DAY) or not int(row.harvestRevision,1,10000000)
		or not int(row.cookDay,row.harvestDay,MAX_DAY) or not guid(row.cookRequest) then return nil end
	return {plotId=row.plotId,product=row.product,harvestDay=row.harvestDay,harvestRevision=row.harvestRevision,
		cookDay=row.cookDay,cookRequest=row.cookRequest}
end

local function fishStamp(port,row)
	local menu=M.ingredientsForPort(port)
	if not menu or not table.find(menu,"fish") or type(row)~="table" or row.catchFrom~=port
		or type(row.catchTo)~="string" or #row.catchTo>64 or row.catchTo==port
		or not int(row.catchDay,0,MAX_DAY) or not int(row.quantity,1,4)
		or not int(row.cookDay,row.catchDay,MAX_DAY) or not guid(row.cookRequest) then return nil end
	return {catchFrom=port,catchTo=row.catchTo,catchDay=row.catchDay,quantity=row.quantity,cookDay=row.cookDay,cookRequest=row.cookRequest}
end

function M.restore(raw)
	if raw==nil then return { revision=0, xp=0, operatingXp=0, prepared=0, basis=0, guestServed=false, outlets={} } end
	if type(raw)~="table" or not int(raw.revision,1,MAX_COIN) or not int(raw.xp,0,MAX_XP) or not int(raw.operatingXp,0,MAX_XP)
		or not int(raw.prepared,0,MAX_STOCK) or not finite(raw.basis)
		or (raw.prepared==0 and raw.basis~=0) or type(raw.guestServed)~="boolean"
		or (raw.guestServed and raw.xp==0) or not guid(raw.lastRequest)
		or not actions[raw.lastAction] or type(raw.outlets)~="table" then return nil end
	local out,count={},0
	for id,row in pairs(raw.outlets) do
		if (id~=PORT and not regional[id]) or type(row)~="table" or not int(row.pending,0,MAX_COIN)
			or not int(row.lastDay,-1,MAX_DAY) then return nil end
		count+=1
		if count>MAX_SITES then return nil end
		out[id]={pending=row.pending,lastDay=row.lastDay}
	end
	if out[PORT] and not raw.guestServed then return nil end
	local lessons
	if raw.regional~=nil then
		if type(raw.regional)~="table" then return nil end
		lessons={}
		for portId,row in pairs(raw.regional) do
			local opened=out[portId]~=nil
			if not regional[portId] or type(row)~="table" or not int(row.prepared,0,if opened then MAX_STOCK else 1)
				or type(row.served)~="boolean" or (opened and not row.served)
				or (not opened and ((row.served and row.prepared~=0) or (not row.served and row.prepared~=1))) or raw.xp<1
				or (opened and row.prepared>0 and (not finite(row.basis) or row.basis<=0))
				or (row.basis~=nil and (not finite(row.basis) or (row.prepared==0 and row.basis~=0))) then return nil end
			lessons[portId]={prepared=row.prepared,served=row.served,basis=row.basis}
		end
	end
	for id in pairs(out) do
		if id~=PORT and not (lessons and lessons[id] and lessons[id].served==true) then return nil end
	end
	local pending,completed
	if raw.farmDish~=nil then
		if type(raw.farmDish)~="table" then return nil end
		pending={}
		for port,row in raw.farmDish do
			local stamp=harvestStamp(port,row)
			local quantity=if port==PORT then raw.prepared else lessons and lessons[port] and lessons[port].prepared
			if not stamp or not quantity or quantity<1 or raw.xp<1 then return nil end
			pending[port]=stamp
		end
	end
	if raw.farmMeals~=nil then
		if type(raw.farmMeals)~="table" then return nil end
		completed={}
		for port,row in raw.farmMeals do
			local stamp=harvestStamp(port,row)
			local served=if port==PORT then raw.guestServed else lessons and lessons[port] and lessons[port].served
			if not served or not stamp or (pending and pending[port]) or not int(row.serveDay,stamp.cookDay,MAX_DAY)
				or not guid(row.serveRequest) then return nil end
			stamp.serveDay,stamp.serveRequest=row.serveDay,row.serveRequest
			completed[port]=stamp
		end
	end
	local fishPending,fishCompleted
	if raw.fishDish~=nil then
		if type(raw.fishDish)~="table" then return nil end
		fishPending={}
		for port,row in raw.fishDish do
			local stamp=fishStamp(port,row)
			local quantity=if port==PORT then raw.prepared else lessons and lessons[port] and lessons[port].prepared
			if not stamp or not quantity or quantity<1 then return nil end
			fishPending[port]=stamp
		end
	end
	if raw.fishMeals~=nil then
		if type(raw.fishMeals)~="table" then return nil end
		fishCompleted={}
		for port,row in raw.fishMeals do
			local stamp=fishStamp(port,row)
			local served=if port==PORT then raw.guestServed else lessons and lessons[port] and lessons[port].served
			if not served or not stamp or (fishPending and fishPending[port]) or not int(row.serveDay,stamp.cookDay,MAX_DAY)
				or not guid(row.serveRequest) then return nil end
			stamp.serveDay,stamp.serveRequest=row.serveDay,row.serveRequest
			fishCompleted[port]=stamp
		end
	end
	return { revision=raw.revision, lastRequest=raw.lastRequest, lastAction=raw.lastAction, xp=raw.xp, operatingXp=raw.operatingXp,
		prepared=raw.prepared, basis=raw.basis, guestServed=raw.guestServed, outlets=out, regional=lessons,
		farmDish=if pending and next(pending) then pending else nil,farmMeals=if completed and next(completed) then completed else nil,
		fishDish=if fishPending and next(fishPending) then fishPending else nil,fishMeals=if fishCompleted and next(fishCompleted) then fishCompleted else nil }
end

local function slots(xp)
	local count=1
	for _, needed in ipairs({10,25,50,90}) do if xp>=needed then count+=1 end end
	return count
end
-- Amsterdam's licensed kitchen accepts one local paid order per game day.
-- Price is based on validated same-port ingredient quotes, not on client input.
function M.marketOrder(save, port, dish, quote)
	local recipe=regional[port]
	local menu=if port==PORT then DISH else recipe and recipe.dishId
	local inputs=if port==PORT then ingredients else recipe and recipe.inputs
	if not menu or dish~=menu or type(save)~="table" or save.portId~=port
		or not int(save.day,0,MAX_DAY) or type(quote)~="function" then return nil end
	local total=0
	for _,id in ipairs(inputs) do
		local price=quote(save,port,id)
		if not int(price,1,10000) then return nil end
		total+=price
	end
	return {portId=port,dishId=menu,day=save.day,payout=math.min(if port==PORT then 150 else MAX_REGIONAL_ORDER,math.floor(total*6/5))}
end
local function copyForCraft(save,inputIds)
	if type(save.cargo)~="table" or type(save.basis)~="table" or type(save.stats)~="table" then return nil end
	local draft=table.clone(save)
	draft.cargo, draft.basis, draft.stats=table.clone(save.cargo),table.clone(save.basis),table.clone(save.stats)
	local fun=snapTable(save.stats,"tradeFun")
	if fun then
		draft.stats.tradeFun=table.clone(fun)
		if type(fun.rare)=="table" then
			draft.stats.tradeFun.rare=table.clone(fun.rare)
			for _, id in ipairs(inputIds) do
				if type(fun.rare[id])=="table" then draft.stats.tradeFun.rare[id]=table.clone(fun.rare[id]) end
			end
		end
	end
	return draft
end

local function prepareRegional(save,x,recipe,action,host)
	local port=recipe.portId
	local row=x.regional and x.regional[port]
	local outlet=x.outlets[port]
	local permitted=questFlag(save,recipe.permitQuestId)
	if (outlet or action=="TavernOpenKitchen" or action=="TavernServeOrder" or action=="TavernCollect")
		and (not permitted or not host.validQuest(recipe.permitQuestId,port,"starter_event")) then return nil,"PERMIT_QUEST_REQUIRED" end
	if type(host.validGood)~="function" then return nil,"PORT_OR_QUEST_UNVERIFIED" end
	for _,id in ipairs(recipe.inputs) do if not host.validGood(id) then return nil,"PORT_OR_QUEST_UNVERIFIED" end end
	local draft
	if action=="TavernCook" then
		if (not outlet and row) or (outlet and (not row or row.prepared>=MAX_STOCK)) then return nil,"CAPACITY_OR_MARKET" end
		if type(host.removeCargo)~="function" then return nil,"MISSING_CARGO" end
		draft=copyForCraft(save,recipe.inputs)
		if not draft then return nil,"MISSING_CARGO" end
		local cost=0
		for _,id in ipairs(recipe.inputs) do
			if not int(draft.cargo[id],1,1e8) then return nil,"MISSING_REGIONAL_INGREDIENTS" end
			if outlet then
				if type(host.quote)~="function" then return nil,"CAPACITY_OR_MARKET" end
				local price=host.quote(save,port,id)
				local basis=draft.basis[id]
				if not int(price,1,10000) or (basis~=nil and not finite(basis)) then return nil,"MISSING_INGREDIENTS_OR_QUOTE" end
				cost+=if basis and basis>0 then basis else price
				if cost>MAX_COIN then return nil,"INVALID_BASIS" end
			end
		end
		for _,id in ipairs(recipe.inputs) do
			local before=draft.cargo[id]
			host.removeCargo(draft,id,1)
			if (draft.cargo[id] or 0)~=before-1 then return nil,"CARGO_NOT_DEBITED" end
		end
		if outlet then
			row.basis=((row.basis or 0)*row.prepared+cost)/(row.prepared+1)
			row.prepared+=1
		else row={prepared=1,served=false} end
		x.xp=math.min(MAX_XP,x.xp+1)
	elseif action=="TavernServeGuest" then
		if outlet or permitted or not row or row.served or row.prepared~=1 then return nil,"NO_GUEST_ORDER" end
		draft=table.clone(save)
		row={prepared=0,served=true}
	elseif action=="TavernOpenKitchen" then
		if outlet or not row or not row.served then return nil,"PERMIT_QUEST_REQUIRED" end
		local count=0;for _ in pairs(x.outlets) do count+=1 end
		if count>=slots(x.operatingXp) or count>=MAX_SITES then return nil,"SITE_CAP" end
		draft=table.clone(save)
		x.outlets[port]={pending=0,lastDay=-1}
	elseif action=="TavernServeOrder" then
		if not outlet or not row or row.prepared<1 or outlet.lastDay>=save.day or type(host.order)~="function" then return nil,"NO_ORDER" end
		local order=host.order(save,port,recipe.dishId)
		if type(order)~="table" or order.portId~=port or order.dishId~=recipe.dishId or order.day~=save.day
			or not int(order.payout,1,MAX_REGIONAL_ORDER) or outlet.pending>MAX_COIN-order.payout then return nil,"ORDER_UNVERIFIED" end
		draft=table.clone(save)
		row.prepared-=1
		if row.prepared==0 then row.basis=0 end
		outlet.lastDay=save.day;outlet.pending+=order.payout
		x.operatingXp=math.min(MAX_XP,x.operatingXp+1)
	elseif action=="TavernCollect" then
		if not outlet or not row or outlet.pending<1 or save.coins>=MAX_COIN then return nil,"NO_PENDING_PAYOUT" end
		draft=table.clone(save)
		local paid=math.min(outlet.pending,MAX_COIN-save.coins)
		outlet.pending-=paid;draft.coins+=paid
	else return nil,"INVALID" end
	x.regional=x.regional or {}
	x.regional[port]=row
	return draft,"READY"
end

-- host is SERVER-ONLY configuration:
-- validQuest saves known exact IDs/port/kinds from D.Quests; canVisit reflects
-- existing tavern access; quote is a real same-port market unit quote;
-- order is a verified local guest demand/price, not a client invoice.
function M.prepare(save, request, host)
	if type(save)~="table" or type(host)~="table" or type(request)~="table"
		or not actions[request.action] or not guid(request.id) or not int(request.revision,0,MAX_COIN) then return nil,"INVALID" end
	for k in pairs(request) do if k~="action" and k~="id" and k~="revision" then return nil,"INVALID" end end
	local port=save.portId
	local recipe=regional[port]
	local lessonId=if recipe then recipe.recipeQuestId else RECIPE
	if (port~=PORT and not recipe) or not guid(save.campaignId) or not int(save.day,0,MAX_DAY) or not int(save.coins,0,MAX_COIN)
		or type(host.validQuest)~="function" or type(host.canVisit)~="function"
		or not host.canVisit(save,port) or not host.validQuest(lessonId,port,"deliver",if recipe then recipe.inputs[1] else nil)
		or (not recipe and not host.validQuest(PERMIT,PORT,"starter_event")) then return nil,"PORT_OR_QUEST_UNVERIFIED" end
	local x=M.restore(save.tavernKitchen)
	if not x then return nil,"CORRUPT" end
	local action=request.action
	if x.lastRequest==request.id and x.lastAction==action and x.revision==request.revision+1 then return save,"ALREADY" end
	if x.revision~=request.revision or x.lastRequest==request.id then return nil,"STALE" end
	if not questFlag(save,lessonId) then return nil,"RECIPE_QUEST_REQUIRED" end
	local outlet=x.outlets[PORT]
	local draft
	if recipe then
		local reason
		draft,reason=prepareRegional(save,x,recipe,action,host)
		if not draft then return nil,reason end
	elseif action=="TavernCook" then
		if outlet and not questFlag(save,PERMIT) then return nil,"PERMIT_QUEST_REQUIRED" end
		if not outlet and (x.prepared>0 or x.guestServed) then return nil,"GUEST_KITCHEN_LIMIT" end
		if x.prepared>=MAX_STOCK or type(host.quote)~="function" or type(host.removeCargo)~="function" then return nil,"CAPACITY_OR_MARKET" end
		draft=copyForCraft(save,ingredients)
		if not draft then return nil,"MISSING_CARGO" end
		local cost=0
		for _, id in ipairs(ingredients) do
			local qty=draft.cargo[id]
			local price=host.quote(save,PORT,id)
			if not int(qty,1,1e8) or not int(price,1,10000) then return nil,"MISSING_INGREDIENTS_OR_QUOTE" end
			local basis=draft.basis[id]
			if basis~=nil and not finite(basis) then return nil,"INVALID_BASIS" end
			cost += if basis and basis>0 then basis else price
			if cost>MAX_COIN then return nil,"INVALID_BASIS" end
		end
		for _, id in ipairs(ingredients) do
			local before=draft.cargo[id]
			host.removeCargo(draft,id,1) -- the real State.removeCargo; preserves rare/cost bookkeeping
			if (draft.cargo[id] or 0)~=before-1 then return nil,"CARGO_NOT_DEBITED" end
		end
		x.basis=(x.basis*x.prepared+cost)/(x.prepared+1)
		x.prepared+=1
		x.xp=math.min(MAX_XP,x.xp+1)
	elseif action=="TavernServeGuest" then
		if x.guestServed or outlet or x.prepared~=1 or questFlag(save,PERMIT) then return nil,"NO_GUEST_ORDER" end
		draft=table.clone(save)
		x.guestServed,x.prepared,x.basis=true,0,0
		-- No coins or Quest.done written. The Quest server uses this durable evidence.
	elseif action=="TavernOpenKitchen" then
		if outlet or not x.guestServed or not questFlag(save,PERMIT) then return nil,"PERMIT_QUEST_REQUIRED" end
		local count=0
		for _ in pairs(x.outlets) do count+=1 end
		if count>=slots(x.operatingXp) or count>=MAX_SITES then return nil,"SITE_CAP" end
		draft=table.clone(save)
		x.outlets[PORT]={pending=0,lastDay=-1}
	elseif action=="TavernServeOrder" then
		if not outlet or not questFlag(save,PERMIT) or x.prepared<1 or outlet.lastDay>=save.day
			or type(host.order)~="function" then return nil,"NO_ORDER" end
		local order=host.order(save,PORT,DISH)
		if type(order)~="table" or order.portId~=PORT or order.dishId~=DISH or order.day~=save.day
			or not int(order.payout,1,150) or outlet.pending>MAX_COIN-order.payout then return nil,"ORDER_UNVERIFIED" end
		draft=table.clone(save)
		x.prepared-=1
		if x.prepared==0 then x.basis=0 end
		outlet.lastDay=save.day
		outlet.pending+=order.payout
		x.operatingXp=math.min(MAX_XP,x.operatingXp+1)
	elseif action=="TavernCollect" then
		if not outlet or not questFlag(save,PERMIT) or outlet.pending<1 or save.coins>=MAX_COIN then return nil,"NO_PENDING_PAYOUT" end
		draft=table.clone(save)
		local paid=math.min(outlet.pending,MAX_COIN-save.coins)
		outlet.pending-=paid
		draft.coins+=paid
	end
	if not draft or x.revision>=MAX_COIN then return nil,"INVALID" end
	-- One tracked dish per port is sufficient for the first farm-food story.
	-- Ingredient lots are not tracked: a prior actual farm harvest and a
	-- subsequent debit of the same commodity are separate facts.
	if action=="TavernCook" and not (x.farmDish and x.farmDish[port]) and not (x.farmMeals and x.farmMeals[port])
		and type(host.farmEvidence)=="function" then
		for _,product in M.ingredientsForPort(port) or {} do
			local evidence=host.farmEvidence(save,product)
			if type(evidence)=="table" and evidence.port==port and evidence.product==product then
				local stamp=harvestStamp(port,{plotId=evidence.plotId,product=product,harvestDay=evidence.day,
					harvestRevision=evidence.revision,cookDay=save.day,cookRequest=request.id})
				if stamp then x.farmDish=x.farmDish or {};x.farmDish[port]=stamp;break end
			end
		end
	elseif (action=="TavernServeGuest" or action=="TavernServeOrder") and x.farmDish and x.farmDish[port] then
		local stamp=x.farmDish[port]
		x.farmDish[port]=nil
		if not next(x.farmDish) then x.farmDish=nil end
		stamp.serveDay,stamp.serveRequest=save.day,request.id
		x.farmMeals=x.farmMeals or {};x.farmMeals[port]=stamp
	end
	if action=="TavernCook" and not (x.fishDish and x.fishDish[port]) and not (x.fishMeals and x.fishMeals[port]) then
		local catch=save.stats and save.stats.startLivelihoodFishCargo
		if catch and catch.use=="cargo" then
			local stamp=fishStamp(port,{catchFrom=catch.from,catchTo=catch.to,catchDay=catch.day,quantity=catch.quantity,cookDay=save.day,cookRequest=request.id})
			if stamp then x.fishDish=x.fishDish or {};x.fishDish[port]=stamp end
		end
	elseif (action=="TavernServeGuest" or action=="TavernServeOrder") and x.fishDish and x.fishDish[port] then
		local stamp=x.fishDish[port]
		x.fishDish[port]=nil
		if not next(x.fishDish) then x.fishDish=nil end
		stamp.serveDay,stamp.serveRequest=save.day,request.id
		x.fishMeals=x.fishMeals or {};x.fishMeals[port]=stamp
	end
	x.revision,x.lastRequest,x.lastAction=x.revision+1,request.id,action
	draft.tavernKitchen=x
	return draft,"READY"
end

local function equal(a,b,depth)
	if a==b then return true end
	if depth==0 or type(a)~="table" or type(b)~="table" then return false end
	for k,v in pairs(a) do if not equal(v,b[k],depth-1) then return false end end
	for k in pairs(b) do if a[k]==nil then return false end end
	return true
end
-- A lost response is not a retry to pay again. The existing save lock must
-- supply freshly persisted snapshots; this subcheck never writes a datastore.
function M.writeDecision(previous,before,nextSave)
	if type(previous)~="table" or type(before)~="table" or type(nextSave)~="table"
		or previous.campaignId~=before.campaignId or nextSave.campaignId~=before.campaignId then return "STALE" end
	local current, old, changed=M.restore(previous.tavernKitchen),M.restore(before.tavernKitchen),M.restore(nextSave.tavernKitchen)
	if not current or not old or not changed or changed.revision~=old.revision+1 then return "STALE" end
	if current.revision==changed.revision and current.lastRequest==changed.lastRequest
		and current.lastAction==changed.lastAction and equal(current,changed,5) then return "ALREADY" end
	local recipe=regional[before.portId]
	local lessonId=if recipe then recipe.recipeQuestId else RECIPE
	if (before.portId~=PORT and not recipe) or not equal(current,old,5) or previous.portId~=before.portId
		or previous.day~=before.day or previous.coins~=before.coins
		or questFlag(previous,lessonId)~=questFlag(before,lessonId)
		or questFlag(previous,if recipe then recipe.permitQuestId else PERMIT)~=questFlag(before,if recipe then recipe.permitQuestId else PERMIT) then return "STALE" end
	if changed.lastAction=="TavernCook" and (not equal(previous.cargo,before.cargo,4)
		or not equal(previous.basis,before.basis,4) or not equal(previous.stats,before.stats,8)) then return "STALE" end
	local port=before.portId
	for id,line in old.farmMeals or {} do
		if not changed.farmMeals or not equal(line,changed.farmMeals[id],3) then return "STALE" end
	end
	for id,line in old.farmDish or {} do
		local nextDish=changed.farmDish and changed.farmDish[id]
		if not nextDish then
			local meal=changed.farmMeals and changed.farmMeals[id]
			if id~=port or (changed.lastAction~="TavernServeGuest" and changed.lastAction~="TavernServeOrder") or not meal
				or not equal(line,harvestStamp(id,meal),3) or meal.serveDay~=before.day or meal.serveRequest~=changed.lastRequest then return "STALE" end
		elseif not equal(line,nextDish,3) then return "STALE" end
	end
	for id,line in changed.farmDish or {} do
		if not (old.farmDish and old.farmDish[id]) then
			local prior=previous.farmOperator and previous.farmOperator.parcels and previous.farmOperator.parcels[line.plotId]
			local sample=prior and prior.firstHarvest
			if id~=port or changed.lastAction~="TavernCook" or line.cookRequest~=changed.lastRequest or line.cookDay~=before.day
				or not sample or sample.day~=line.harvestDay or sample.revision~=line.harvestRevision then return "STALE" end
		end
	end
	for id,line in changed.farmMeals or {} do
		if not (old.farmMeals and old.farmMeals[id]) then
			if id~=port or not (old.farmDish and old.farmDish[id]) then return "STALE" end
		end
	end
	for id,line in old.fishMeals or {} do
		if not changed.fishMeals or not equal(line,changed.fishMeals[id],3) then return "STALE" end
	end
	for id,line in old.fishDish or {} do
		local nextDish=changed.fishDish and changed.fishDish[id]
		if not nextDish then
			local meal=changed.fishMeals and changed.fishMeals[id]
			if id~=port or (changed.lastAction~="TavernServeGuest" and changed.lastAction~="TavernServeOrder") or not meal
				or not equal(line,fishStamp(id,meal),3) or meal.serveDay~=before.day or meal.serveRequest~=changed.lastRequest then return "STALE" end
		elseif not equal(line,nextDish,3) then return "STALE" end
	end
	for id,line in changed.fishDish or {} do
		if not (old.fishDish and old.fishDish[id]) then
			local catch=previous.stats and (previous.stats.startLivelihoodFishCargo or previous.stats.startLivelihoodCatch)
			if id~=port or changed.lastAction~="TavernCook" or line.cookRequest~=changed.lastRequest or line.cookDay~=before.day
				or not catch or catch.use~="cargo" or catch.from~=line.catchFrom or catch.to~=line.catchTo
				or catch.day~=line.catchDay or catch.quantity~=line.quantity then return "STALE" end
		end
	end
	for id in changed.fishMeals or {} do
		if not (old.fishMeals and old.fishMeals[id]) and (id~=port or not (old.fishDish and old.fishDish[id])) then return "STALE" end
	end
	return "READY"
end
function M.applyUpdate(previous,before,nextSave)
	local result=M.writeDecision(previous,before,nextSave)
	if result=="ALREADY" then return previous,result end
	if result~="READY" then return nil,result end
	-- Preserve unrelated persisted fields. The shared CAS caller handles campaign,
	-- connection and pending-event guards around this selector.
	local out=table.clone(previous)
	out.tavernKitchen=nextSave.tavernKitchen
	if nextSave.tavernKitchen.lastAction=="TavernCook" then
		out.cargo,out.basis,out.stats=nextSave.cargo,nextSave.basis,nextSave.stats
	elseif nextSave.tavernKitchen.lastAction=="TavernCollect" then out.coins=nextSave.coins end
	return out,result
end
function M.fishMealEvidence(state,port)
	local x=not state._tavernKitchenInvalid and M.restore(state.tavernKitchen)
	return x and x.fishMeals and x.fishMeals[port] or nil
end
function M.farmMealEvidence(state,port)
	local x=not state._tavernKitchenInvalid and M.restore(state.tavernKitchen)
	return x and x.farmMeals and x.farmMeals[port] or nil
end
function M.view(state, quests, goods)
	local recipe=regional[state.portId]
	if recipe then
		local q=quests[recipe.recipeQuestId]
		if state._tavernKitchenInvalid or not q or q.kind~="deliver" or q.portId~=recipe.portId
			or q.goodId~=recipe.inputs[1] or q.amount~=1 or type(goods)~="table" then return nil end
		local x=M.restore(state.tavernKitchen)
		if not x then return nil end
		local learned=questFlag(state,recipe.recipeQuestId)
		local active=state.quests and state.quests.active and state.quests.active[recipe.recipeQuestId]
		local row=x.regional and x.regional[recipe.portId]
		local permit=quests[recipe.permitQuestId]
		local permitted=permit and permit.kind=="starter_event" and permit.portId==recipe.portId and questFlag(state,recipe.permitQuestId)
		local outlet=x.outlets[recipe.portId]
		local count=0;for _ in pairs(x.outlets) do count+=1 end
		local stock, ready={}, true
		for _, id in ipairs(recipe.inputs) do
			if not goods[id] or goods[id].id~=id then return nil end
			local have=state.cargo[id] or 0
			if not int(have,0,1e8) then return nil end
			if have<1 then ready=false end
			table.insert(stock,{id=id,have=have,need=1})
		end
		return {portId=recipe.portId,regional=true,revision=x.revision,dishName=recipe.dishName,xp=x.xp,
			phase=if not learned then "recipe" elseif outlet and permitted then "running" elseif permitted then "open"
				elseif not row then "guest_cook" elseif row.served then (if permit then "permit_claim" else "regional_done") else "guest_serve",
			recipeQuestId=recipe.recipeQuestId,permitQuestId=recipe.permitQuestId,lessonGoodId=recipe.inputs[1],ingredients=stock,enough=ready,
			prepared=row and row.prepared or 0,pendingRevenue=if outlet and permitted then outlet.pending else 0,
			orderAvailable=outlet~=nil and permitted==true and int(state.day,0,MAX_DAY) and outlet.lastDay<state.day,
			canCollect=outlet~=nil and permitted==true and outlet.pending>0 and int(state.coins,0,MAX_COIN-1),
			operatingXp=x.operatingXp,opened=count,slotLimit=slots(x.operatingXp),maxSites=MAX_SITES,
			lessonReady=active~=nil and (active.delivered or 0)>=1}
	end
	if state.portId~=PORT or state._tavernKitchenInvalid or not quests[RECIPE] or not quests[PERMIT] then return nil end
	local x=M.restore(state.tavernKitchen)
	if not x then return nil end
	local learned, permitted=questFlag(state,RECIPE),questFlag(state,PERMIT)
	local phase="recipe"
	if learned then
		phase=if x.outlets[PORT] then "running" elseif permitted then "open"
			elseif x.guestServed then "permit_claim" elseif x.prepared>0 then "guest_serve" else "guest_cook"
	end
	local active=state.quests and state.quests.active and state.quests.active[RECIPE]
	local outlet=x.outlets[PORT]
	return { portId=PORT, phase=phase, revision=x.revision, lessonReady=active~=nil and (active.delivered or 0)>=1,
		orderAvailable=outlet~=nil and learned and permitted and int(state.day,0,MAX_DAY) and outlet.lastDay<state.day,
		pendingRevenue=if outlet and permitted then outlet.pending else 0,
		canCollect=outlet~=nil and learned and permitted and outlet.pending>0 and int(state.coins,0,MAX_COIN-1),
		milk=state.cargo.milk or 0, cheese=state.cargo.cheese or 0, learned=learned, prepared=x.prepared,
		xp=x.xp, operatingXp=x.operatingXp, maxSites=MAX_SITES, dishName=if learned then M.pilot.dishName else nil,
		recipeQuestId=RECIPE, permitQuestId=PERMIT }
end
return table.freeze(M)

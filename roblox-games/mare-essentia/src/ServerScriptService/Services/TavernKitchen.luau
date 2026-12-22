--!nonstrict
-- Server-only kitchen accounting. All authority and durable snapshot writes
-- belong to the existing server action lock/PlayerSnapshotGuard, not the client.
local M = {}
local PORT, DISH = "amsterdam", "amsterdam_milk_cheese_soup"
local RECIPE, PERMIT = "q_tavern_amsterdam_recipe", "q_tavern_amsterdam_first_order"
local MAX_DAY, MAX_COIN, MAX_STOCK, MAX_XP, MAX_SITES = 365000, 1e9, 4, 10000, 5
local ingredients = table.freeze({ "milk", "cheese" })
local sites = table.freeze({ amsterdam = true }) -- operating permit remains Amsterdam-only
local function lesson(portId,dishName,...)
	local inputs=table.freeze({...})
	return table.freeze({portId=portId,dishName=dishName,recipeQuestId="q_tavern_"..portId.."_recipe",inputs=inputs})
end
-- All regional starter taverns are training kitchens only.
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
})
function M.recipeForPort(portId) return regional[portId] end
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
function M.guestEvidence(state)
	local x=M.restore(snapTable(state,"tavernKitchen"))
	return if x and x.guestServed==true and int(x.xp,1,MAX_XP) then 1 else 0
end
function M.restore(raw)
	if raw==nil then return { revision=0, xp=0, operatingXp=0, prepared=0, basis=0, guestServed=false, outlets={} } end
	if type(raw)~="table" or not int(raw.revision,1,MAX_COIN) or not int(raw.xp,0,MAX_XP) or not int(raw.operatingXp,0,MAX_XP)
		or not int(raw.prepared,0,MAX_STOCK) or not finite(raw.basis)
		or (raw.prepared==0 and raw.basis~=0) or type(raw.guestServed)~="boolean"
		or (raw.guestServed and raw.xp==0) or not guid(raw.lastRequest)
		or not actions[raw.lastAction] or type(raw.outlets)~="table" then return nil end
	local out, count = {}, 0
	for id, row in pairs(raw.outlets) do
		if not sites[id] or type(row)~="table" or not int(row.pending,0,MAX_COIN)
			or not int(row.lastDay,-1,MAX_DAY) or not raw.guestServed then return nil end
		count += 1
		if count>MAX_SITES then return nil end
		out[id] = { pending=row.pending, lastDay=row.lastDay }
	end
	local lessons
	if raw.regional ~= nil then
		if type(raw.regional)~="table" then return nil end
		lessons={}
		for portId, row in pairs(raw.regional) do
			if not regional[portId] or type(row)~="table" or not int(row.prepared,0,1)
				or type(row.served)~="boolean" or (row.served and row.prepared~=0)
				or (not row.served and row.prepared~=1) or raw.xp<1 then return nil end
			lessons[portId]={prepared=row.prepared,served=row.served}
		end
	end
	return { revision=raw.revision, lastRequest=raw.lastRequest, lastAction=raw.lastAction, xp=raw.xp, operatingXp=raw.operatingXp,
		prepared=raw.prepared, basis=raw.basis, guestServed=raw.guestServed, outlets=out, regional=lessons }
end

local function slots(xp)
	local count=1
	for _, needed in ipairs({10,25,50,90}) do if xp>=needed then count+=1 end end
	return count
end
-- Amsterdam's licensed kitchen accepts one local paid order per game day.
-- Price is based on validated same-port ingredient quotes, not on client input.
function M.marketOrder(save, port, dish, quote)
	if port~=PORT or dish~=DISH or type(save)~="table" or save.portId~=PORT
		or not int(save.day,0,MAX_DAY) or type(quote)~="function" then return nil end
	local total=0
	for _, id in ipairs(ingredients) do
		local price=quote(save,port,id)
		if not int(price,1,10000) then return nil end
		total+=price
	end
	return {portId=PORT,dishId=DISH,day=save.day,payout=math.min(150,math.floor(total*6/5))}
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
	if action~="TavernCook" and action~="TavernServeGuest" then return nil,"REGIONAL_LESSON_ONLY" end
	if type(host.validGood)~="function" then return nil,"PORT_OR_QUEST_UNVERIFIED" end
	for _, id in ipairs(recipe.inputs) do
		if not host.validGood(id) then return nil,"PORT_OR_QUEST_UNVERIFIED" end
	end
	local row=x.regional and x.regional[recipe.portId]
	local draft
	if action=="TavernCook" then
		if row then return nil,"REGIONAL_SAMPLE_LIMIT" end
		if type(host.removeCargo)~="function" then return nil,"MISSING_CARGO" end
		draft=copyForCraft(save,recipe.inputs)
		if not draft then return nil,"MISSING_CARGO" end
		for _, id in ipairs(recipe.inputs) do
			if not int(draft.cargo[id],1,1e8) then return nil,"MISSING_REGIONAL_INGREDIENTS" end
		end
		for _, id in ipairs(recipe.inputs) do
			local before=draft.cargo[id]
			host.removeCargo(draft,id,1)
			if (draft.cargo[id] or 0)~=before-1 then return nil,"CARGO_NOT_DEBITED" end
		end
		row={prepared=1,served=false}
		x.xp=math.min(MAX_XP,x.xp+1)
	else
		if not row or row.served or row.prepared~=1 then return nil,"NO_GUEST_ORDER" end
		draft=table.clone(save)
		row={prepared=0,served=true}
	end
	x.regional=x.regional or {}
	x.regional[recipe.portId]=row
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
		or (not recipe and questFlag(previous,PERMIT)~=questFlag(before,PERMIT)) then return "STALE" end
	if changed.lastAction=="TavernCook" and (not equal(previous.cargo,before.cargo,4)
		or not equal(previous.basis,before.basis,4) or not equal(previous.stats,before.stats,8)) then return "STALE" end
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
		local stock, ready={}, true
		for _, id in ipairs(recipe.inputs) do
			if not goods[id] or goods[id].id~=id then return nil end
			local have=state.cargo[id] or 0
			if not int(have,0,1e8) then return nil end
			if have<1 then ready=false end
			table.insert(stock,{id=id,have=have,need=1})
		end
		return {portId=recipe.portId,regional=true,revision=x.revision,dishName=recipe.dishName,xp=x.xp,
			phase=if not learned then "recipe" elseif not row then "guest_cook" elseif row.served then "regional_done" else "guest_serve",
			recipeQuestId=recipe.recipeQuestId,lessonGoodId=recipe.inputs[1],ingredients=stock,enough=ready,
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

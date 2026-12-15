--!nonstrict
-- Server-only accounting prototype. All authority and durable snapshot writes
-- belong to the existing server action lock/PlayerSnapshotGuard, not the client.
local M = {}
local PORT, DISH = "amsterdam", "amsterdam_milk_cheese_soup"
local RECIPE, PERMIT = "q_tavern_amsterdam_recipe", "q_tavern_amsterdam_first_order"
local MAX_DAY, MAX_COIN, MAX_STOCK, MAX_XP, MAX_SITES = 365000, 1e9, 4, 10000, 5
local ingredients = table.freeze({ "milk", "cheese" })
local sites = table.freeze({ amsterdam = true }) -- only a real configured venue is initially eligible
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
	return { revision=raw.revision, lastRequest=raw.lastRequest, lastAction=raw.lastAction, xp=raw.xp, operatingXp=raw.operatingXp,
		prepared=raw.prepared, basis=raw.basis, guestServed=raw.guestServed, outlets=out }
end

local function slots(xp)
	local count=1
	for _, needed in ipairs({10,25,50,90}) do if xp>=needed then count+=1 end end
	return count
end
local function copyForCraft(save)
	if type(save.cargo)~="table" or type(save.basis)~="table" or type(save.stats)~="table" then return nil end
	local draft=table.clone(save)
	draft.cargo, draft.basis, draft.stats=table.clone(save.cargo),table.clone(save.basis),table.clone(save.stats)
	local fun=snapTable(save.stats,"tradeFun")
	if fun then
		draft.stats.tradeFun=table.clone(fun)
		if type(fun.rare)=="table" then
			draft.stats.tradeFun.rare=table.clone(fun.rare)
			for _, id in ipairs(ingredients) do
				if type(fun.rare[id])=="table" then draft.stats.tradeFun.rare[id]=table.clone(fun.rare[id]) end
			end
		end
	end
	return draft
end

-- host is SERVER-ONLY configuration:
-- validQuest saves known exact IDs/port/kinds from D.Quests; canVisit reflects
-- existing tavern access; quote is a real same-port market unit quote;
-- order is a verified local guest demand/price, not a client invoice.
function M.prepare(save, request, host)
	if type(save)~="table" or type(host)~="table" or type(request)~="table"
		or not actions[request.action] or not guid(request.id) or not int(request.revision,0,MAX_COIN) then return nil,"INVALID" end
	for k in pairs(request) do if k~="action" and k~="id" and k~="revision" then return nil,"INVALID" end end
	if save.portId~=PORT or not guid(save.campaignId) or not int(save.day,0,MAX_DAY) or not int(save.coins,0,MAX_COIN)
		or type(host.validQuest)~="function" or type(host.canVisit)~="function"
		or not host.canVisit(save,PORT) or not host.validQuest(RECIPE,PORT,"deliver")
		or not host.validQuest(PERMIT,PORT,"starter_event") then return nil,"PORT_OR_QUEST_UNVERIFIED" end
	local x=M.restore(save.tavernKitchen)
	if not x then return nil,"CORRUPT" end
	local action=request.action
	if x.lastRequest==request.id and x.lastAction==action and x.revision==request.revision+1 then return save,"ALREADY" end
	if x.revision~=request.revision or x.lastRequest==request.id then return nil,"STALE" end
	if not questFlag(save,RECIPE) then return nil,"RECIPE_QUEST_REQUIRED" end
	local outlet=x.outlets[PORT]
	local draft
	if action=="TavernCook" then
		if outlet and not questFlag(save,PERMIT) then return nil,"PERMIT_QUEST_REQUIRED" end
		if not outlet and (x.prepared>0 or x.guestServed) then return nil,"GUEST_KITCHEN_LIMIT" end
		if x.prepared>=MAX_STOCK or type(host.quote)~="function" or type(host.removeCargo)~="function" then return nil,"CAPACITY_OR_MARKET" end
		draft=copyForCraft(save)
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
	if not equal(current,old,5) or previous.portId~=before.portId or previous.day~=before.day or previous.coins~=before.coins
		or questFlag(previous,RECIPE)~=questFlag(before,RECIPE) or questFlag(previous,PERMIT)~=questFlag(before,PERMIT) then return "STALE" end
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
function M.view(state, quests)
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
	return { portId=PORT, phase=phase, revision=x.revision, lessonReady=active~=nil and (active.delivered or 0)>=1,
		milk=state.cargo.milk or 0, cheese=state.cargo.cheese or 0, learned=learned, prepared=x.prepared,
		xp=x.xp, operatingXp=x.operatingXp, maxSites=MAX_SITES, dishName=if learned then M.pilot.dishName else nil,
		recipeQuestId=RECIPE, permitQuestId=PERMIT }
end
return table.freeze(M)

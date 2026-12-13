local E = require("./Shared/Economy")
local N = require("./Shared/Nations")
local Charter = require("./Shared/RegionalCharters")
local Catalog = require("./Shared/ColonialCharterRegions")

local checks = 0
local function check(ok, why)
	assert(ok, why)
	checks += 1
end

local function owner(st, id, town)
	return N.portOwner(st, { towns = { [id] = town } }, id)
end
local function log(st, actor, kind, line)
	table.insert(st.log, { actor = actor, kind = kind, text = line })
end
local function at(w, day, prior)
	w.day, w.nations.day = day, day
	Charter.step(w, w.nations, owner, prior or {}, log)
end
local function ready(w, id)
	local t = w.towns[id]
	t.stability, t.stage, t.cov.market = 0.85, 3, 1
	t.bld.market = E.buildingTargets(t).market
	w.nations.ports[id] = w.nations.ports[id] or { fam = "latin", assim = 1, unrest = 0.1 }
	w.nations.ports[id].unrest = 0.15
	return t
end
local function pact(w, country, partner, untilDay, both)
	local A, B = w.nations.states[country], w.nations.states[partner]
	A.war, B.war, A.honor, B.honor = nil, nil, 0.85, 0.85
	A.rel[partner], B.rel[country] = 65, 64
	A.pacts[partner] = { kind = "trade", untilDay = untilDay }
	B.pacts[country] = if both then { kind = "trade", untilDay = untilDay } else nil
	return A, B
end
local function trade(w, from, to, day, amount)
	w.day, w.nations.day = day, day
	local a, b = w.towns[from], w.towns[to]
	local good = "cloth"
	a.stock[good], b.stock[good] = (a.stock[good] or 0) + amount, b.stock[good] or 0
	E.tradeTake(a, good, amount)
	E.tradeGive(b, good, amount)
	N.noteRegionalTransfer(w, a, b, amount)
end

local w = E.newWorld({ seed = 17, year = 1650 })
local st = w.nations
for _, cfg in ipairs(Catalog) do
	check(N.portOwner(st,w,cfg.portId) == cfg.localCountry and st.liege[cfg.localCountry] == nil and st.owner[cfg.portId] == nil,
		"unchanged initial authority: " .. cfg.portId)
	check(N.portView(st, w, cfg.portId).regionalCharter == nil, "no starting agreement: " .. cfg.portId)
end
check(N.portOwner(st,w,"goa") == "portugal" and N.portOwner(st,w,"sao_tome") == "portugal" and N.portOwner(st,w,"ternate") == "netherlands",
	"existing separate jurisdictions can serve routes")
ready(w, "elmina")
ready(w, "calicut")
ready(w, "makassar")
at(w, 30)
check(Charter.view(w,st,"elmina",owner).kind == "autonomy", "confirmed local administration precedes agreements")
local A, B = pact(w, "gold_coast", "portugal", 400, false)
for day = 31, 36 do
	trade(w, "elmina", "sao_tome", day, 2)
	trade(w, "sao_tome", "elmina", day, 2)
end
at(w, 60)
check(Charter.view(w,st,"elmina",owner).kind == "autonomy", "no agreement from substantial trade alone or one-sided paper")
A, B = pact(w, "gold_coast", "portugal", 400, true)
local baseline = N.tariffPolicy(st,w,"elmina","portugal").mult
at(w, 90)
check(Charter.view(w,st,"elmina",owner).kind == "trade_post", "reciprocal proof and transfer create finite trade post")
local policy = N.tariffPolicy(st,w,"elmina","portugal")
check(policy.regionalApplied and math.abs(policy.mult - baseline * 0.92) < 1e-9, "existing lawful tariff consumes exact scoped multiplier")
check(not N.tariffPolicy(st,w,"elmina","spain").regionalApplied and not N.tariffPolicy(st,w,"sao_tome","gold_coast").regionalApplied,
	"no global or reverse tariff spillover")
check(N.portOwner(st,w,"elmina") == "gold_coast" and st.liege.gold_coast == nil and st.owner.elmina == nil,
	"no transfer of control after agreement")
local snapshot = E.snapshot(w)
local restored = assert(E.restoreWorld(snapshot))
local again = assert(Charter.view(restored,restored.nations,"elmina",owner))
check(again.kind == "trade_post" and again.remaining > 0, "existing world snapshot retains actual policy and evidence")
local news = #restored.nations.log
at(restored, 90)
check(#restored.nations.log == news, "same restored monthly state emits no duplicate transition")
local corrupted = E.snapshot(restored)
corrupted.nations.regionalCharters.traffic.elmina.sao_tome.inDays = -2
local bad = assert(E.restoreWorld(corrupted))
check(Charter.view(bad,bad.nations,"elmina",owner).kind == "suspended", "corrupted shipping proof cannot create a trade benefit")
check(not N.tariffPolicy(bad.nations,bad,"elmina","portugal").regionalApplied, "invalid recovery is fail closed")

for day = 91, 101 do
	trade(w, "elmina", "sao_tome", day, 2)
	trade(w, "sao_tome", "elmina", day, 2)
end
A.allies.portugal = true
at(w, 120)
check(Charter.view(w,st,"elmina",owner).kind == "trade_post", "one-way alliance cannot become protection")
B.allies.gold_coast = true
for day = 121, 143 do
	trade(w, "elmina", "sao_tome", day, 2)
	trade(w, "sao_tome", "elmina", day, 2)
end
at(w, 150)
check(Charter.view(w,st,"elmina",owner).kind == "protection", "real existing mutual alliance and maturing trade allow scoped protection")
check(N.portOwner(st,w,"elmina") == "gold_coast" and st.liege.gold_coast == nil, "protection is not annexation or protector faction control")

B.pacts.gold_coast = nil
check(Charter.view(w,st,"elmina",owner).kind == "suspended" and not N.tariffPolicy(st,w,"elmina","portugal").regionalApplied,
	"revocation immediately suspends effect before the monthly state tick")
at(w, 180)
check(Charter.view(w,st,"elmina",owner).kind == "reasserted" and st.regionalCharters.traffic.elmina == nil,
	"local reassertion closes old evidence without declaring independence")
st.owner.elmina = "portugal"
check(not Charter.view(w,st,"elmina",owner), "foreign controller suppresses any local agreement")
local before = Charter.capture(w,st,owner)
st.owner.elmina = nil -- existing N.stepPorts may already have ended occupation before the observer runs.
at(w, 210, before)
check(Charter.view(w,st,"elmina",owner).kind == "reasserted" and N.portOwner(st,w,"elmina") == "gold_coast",
	"actual port return is not national independence when there was no liege change")
st.liege.gold_coast = "portugal"
before = Charter.capture(w,st,owner)
st.liege.gold_coast = nil -- represent verified native liege result; charter does not make this change.
at(w, 240, before)
check(Charter.view(w,st,"elmina",owner).kind == "independent", "national independence is witnessed only after actual prior liege ends")

-- Physical base-Economy route: observe the simulation's real transfer, not a fabricated trade count.
do
	local sim = E.newWorld({ seed = 4, year = 1650 })
	local localTown, remote = sim.towns.calicut, sim.towns.goa
	check(N.portOwner(sim.nations,sim,"goa") == "portugal", "Calicut route trading counterparty is actually Portuguese governed")
	localTown.neighbors = { { id = remote.id, d = 530 } }
	localTown.goods, remote.goods = { "cloth" }, { "cloth" }
	localTown.stock.cloth, localTown.price.cloth = 10000, 40
	remote.stock.cloth, remote.price.cloth = 0, 200
	E.step(sim)
	local regional = sim.nations.regionalCharters
	local routes = regional and regional.traffic.calicut
	check(routes and routes.goa and routes.goa.outbound > 0 and routes.goa.partner == "portugal", "real ordinary Econ shipment enters the exact bilateral proof")
	check(not Charter.view(sim,sim.nations,"calicut",owner), "shipment does not immediately manufacture a political agreement")
end
do
	local early = E.newWorld({ seed = 9, year = 1517 })
	ready(early,"makassar")
	pact(early, "celebes", "netherlands", 350, true)
	at(early, 30)
	for day = 31, 42 do
		trade(early, "makassar", "ternate", day, 7)
		trade(early, "ternate", "makassar", day, 7)
	end
	at(early, 60)
	check(Charter.view(early,early.nations,"makassar",owner).kind == "autonomy"
		and early.nations.regionalCharters.traffic.makassar == nil, "per-route historically unavailable sponsor, no global start date rule")
end
do
	local alt = E.newWorld({ seed = 19, year = 1650 })
	local nat = alt.nations
	ready(alt, "calicut")
	local A, B = nat.states.malabar, nat.states.portugal
	A.stab, B.stab, A.honor, B.honor = 0.76, 0.77, 0.81, 0.83
	A.war, B.war, A.rel.portugal, B.rel.malabar = nil, nil, 46, 15
	A.focus.trade, B.focus.trade = 0.17, 0.07
	at(alt, 30)
	for day = 32, 38 do
		trade(alt, "calicut", "goa", day, 3)
		trade(alt, "goa", "calicut", day, 3)
	end
	at(alt, 60)
	check(Charter.view(alt,nat,"calicut",owner).kind == "autonomy", "an interested local government cannot sign for a reluctant partner")
	B.focus.trade = 0.19
	at(alt, 90)
	local scoped = Charter.view(alt,nat,"calicut",owner)
	check(scoped and scoped.kind == "trade_post" and scoped.authority == "regional",
		"both actual NPC economies consent independently on current lawful trade evidence")
	check(A.pacts.portugal == nil and B.pacts.malabar == nil and A.rel.portugal == 46 and B.rel.malabar == 15,
		"signatures apply to this port only; no new general treaty or artificial trust")
	check(N.tariffPolicy(nat,alt,"calicut","portugal").regionalApplied and not N.tariffPolicy(nat,alt,"cochin","portugal").regionalApplied,
		"no benefit at another city with the same sovereign government")
end
do
	local alt = E.newWorld({ seed = 11, year = 1650 })
	local nat = alt.nations
	ready(alt,"makassar")
	local A, B = pact(alt, "celebes", "netherlands", 365, true)
	A.pacts.netherlands.kind, B.pacts.celebes.kind = "passage", "passage"
	at(alt,30)
	for day = 32, 38 do
		trade(alt, "makassar", "ternate", day, 3)
		trade(alt, "ternate", "makassar", day, 3)
	end
	at(alt,60)
	check(Charter.view(alt,nat,"makassar",owner).authority == "native:passage"
		and A.pacts.netherlands.kind == "passage" and B.pacts.celebes.kind == "passage",
		"valid reciprocal passage proves authority without replacing the existing native pact")
end
do
	local clash = E.newWorld({ seed = 13, year = 1650 })
	local nat = clash.nations
	local city = ready(clash, "elmina")
	nat.owner.elmina = "portugal"
	city.stability, nat.ports.elmina.unrest = 0.41, 0.77
	clash.day, nat.day = 30, 30
	Charter.observeResistance(clash,nat,owner,log)
	local observed = Charter.conflictView(clash,nat,"elmina",owner)
	check(observed and observed.stage == "resistance" and observed.active, "real simultaneously measured local unrest and foreign authority open the resistance record")
	check(not nat.states.portugal.war and nat.owner.elmina == "portugal", "resistance does not start war or change occupation")
	check(not Charter.noteRebellion(clash,nat,"elmina","portugal","gold_coast"), "no fabricated same-day escalation")
	clash.day, nat.day = 60, 60
	nat.owner.elmina = nil -- native verified port revolt's result supplied to observer hook in production
	check(Charter.noteRebellion(clash,nat,"elmina","portugal","gold_coast"), "only an exact native uprising with prior resistance advances")
	at(clash,60)
	check(Charter.conflictView(clash,nat,"elmina",owner).stage == "rebellion" and not nat.states.gold_coast.war, "verified local rebellion alone is not a national war")
	nat.states.gold_coast.war, nat.states.portugal.war = { foe = "portugal" }, { foe = "gold_coast" }
	at(clash,90)
	check(Charter.conflictView(clash,nat,"elmina",owner).stage == "rebellion", "war pointers without a new sourced native declaration do not extend this case")
	table.insert(nat.log,{ day = 120, kind = "war", id = "portugal", text = "기존 선언 확인" })
	at(clash,120)
	local war = Charter.conflictView(clash,nat,"elmina",owner)
	check(war.stage == "war" and war.active and war.opponent == "portugal" and war.nativeEventDay == 60, "already-declared matching native mutual war can be observed")
	local recovered = assert(E.restoreWorld(E.snapshot(clash)))
	local record = Charter.conflictView(recovered,recovered.nations,"elmina",owner)
	check(record and record.stage == "war" and record.nativeEventDay == 60, "native conflict evidence is retained in existing world snapshot")
	nat.states.gold_coast.war, nat.states.portugal.war = nil, nil
	check(not Charter.conflictView(clash,nat,"elmina",owner).active, "cleared war stops live status without inventing peace negotiations")
	nat.states.gold_coast.war, nat.states.portugal.war = { foe = "portugal" }, { foe = "gold_coast" }
	nat.owner.elmina = "spain"
	check(not Charter.conflictView(clash,nat,"elmina",owner).active, "the same parties' existing war cannot authorize combat in third-party control")
end
do
	local clash = E.newWorld({ seed = 31, year = 1650 })
	local nat = clash.nations
	local city = ready(clash, "calicut")
	city.stability, nat.ports.calicut.unrest = 0.38, 0.77
	local A = nat.states.malabar
	A.stab, A.soc.unrest = 0.22, 0.76
	clash.day, nat.day = 30, 30
	Charter.observeResistance(clash,nat,owner,log)
	clash.day, nat.day = 60, 60
	Charter.noteRevolution(nat, "malabar", "absolute", "absolute")
	check(Charter.conflictView(clash,nat,"calicut",owner).stage == "resistance", "same regime is not proof of revolution")
	Charter.noteRevolution(nat, "malabar", "absolute", "parliament")
	check(Charter.conflictView(clash,nat,"calicut",owner).stage == "revolution", "existing revolution with actual regime change can be observed")
	nat.states.malabar.war, nat.states.portugal.war = { foe = "portugal" }, { foe = "malabar" }
	table.insert(nat.log,{ day = 90, kind = "war", id = "malabar", text = "다른 전쟁" })
	at(clash,90)
	check(Charter.conflictView(clash,nat,"calicut",owner).stage == "revolution", "independent later war is not attributed to domestic regime change")
end
-- Native state mutations, not injected event labels or player input. Seed fixtures merely exercise existing predicates.
do
	local actual = E.newWorld({ seed = 3, year = 1650 })
	local s, t = actual.nations, actual.towns.elmina
	s.owner.elmina, t.stability = "portugal", 0.41
	s.ports.elmina = { fam = "west_africa", assim = 0.3, unrest = 0.99 }
	actual.day, s.day = 30, 30
	Charter.observeResistance(actual,s,owner,log)
	check(Charter.conflictView(actual,s,"elmina",owner).stage == "resistance", "native uprising fixture starts only from measured unrest")
	actual.day = 60
	N.step(actual)
	local revolt = Charter.conflictView(actual,s,"elmina",owner)
	check(revolt and revolt.stage == "rebellion" and revolt.nativeEventDay == 60 and s.owner.elmina == nil,
		"native stepPorts performed a real revolt and supplied source proof")
	s.seed, actual.day = 31, 420
	s.states.portugal.rel.gold_coast, s.states.gold_coast.rel.portugal = -95, -85
	s.states.portugal.stab = 0.90
	N.step(actual)
	local war = Charter.conflictView(actual,s,"elmina",owner)
	check(war and war.stage == "war" and war.warDay == 420 and s.states.portugal.war.foe == "gold_coast",
		"native diplomacy declared the actual matching war; observer never triggered it")
end
do
	local actual = E.newWorld({ seed = 13, year = 1650 })
	local s, t = actual.nations, actual.towns.calicut
	local A = s.states.malabar
	s.ports.calicut = { fam = "indian", assim = 0.4, unrest = 0.99 }
	t.stability, A.stab, A.soc.unrest = 0.34, 0.10, 0.90
	actual.day, s.day = 30, 30
	Charter.observeResistance(actual,s,owner,log)
	local old = A.regime
	actual.day = 60
	N.step(actual)
	local revolt = Charter.conflictView(actual,s,"calicut",owner)
	check(old ~= A.regime and revolt and revolt.stage == "revolution" and revolt.nativeEventDay == 60,
		"native stepState actually changed government; no election observed or created")
end
print(string.format("regional charter politics: %d checks passed", checks))

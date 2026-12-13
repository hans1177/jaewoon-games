--!nonstrict
-- The actual Story and Quest service entry points; the world CAS has its own native suite.
local buildQuest=require("./Services/Quest")
local buildStory=require("./Services/Story")
local PortEras=require("./Shared/PortEras")
local Quests=require("./Shared/Quests")
local Story=require("./Shared/Story")
local Cards=require("./Shared/KnowledgeCards")
local Q="q_new_spain_independence"
local EVENT="npc_veracruz_clerk"
local CARD="am_aztec_calendar"
local actor={userId=431}
local D={Quests=Quests,Story=Story,Cards=Cards,PortEras=PortEras}
local S={State={year=function(st) return st.year end,campaignKey=function(st) return st.campaignId end},
	Discovery={grantCard=function(st,id,_,input)
		if st.discovered[id] then return false end
		st.discovered[id]=true
		st.cardOrigins[id]={portId=st.portId,eventId=input.eventId,method=input.method}
		return true
	end}}
local political="waiting"
local resultAfterSubmit="pending"
local submitted=0
local charterStatus="waiting"
local expectedPhase="eligible_petition"
S.Econ={
	newSpainCharterView=function() return {status=charterStatus,reasons={"실제 교역·왕실 여건 확인"}} end,
	newSpainIndependenceView=function() return {status=political,reasons={"실제 지역 정세를 확인하고 있다."}} end,
	confirmNewSpainIndependence=function(st,proof)
		local exact=S.Quest.newSpainIndependenceProof(st,actor.userId,proof.phase)
		assert(exact and proof.userId==exact.userId and proof.portId=="veracruz" and proof.questId==Q)
		assert(proof.phase==expectedPhase and proof.campaignId==st.campaignId)
		submitted+=1
		return {status=resultAfterSubmit}
	end,
}
S.Story=buildStory(D,S)
S.Quest=buildQuest(D,S)
local function state(nation,port,year)
	return {nationId=nation,portId=port,year=year,campaignId="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
		quests={active={},done={}}, story={},storySeen={},discovered={},cardOrigins={},reported={},stats={},fame=0,coins=100}
end
local function action(st,op)
	return S.Quest.handlers.NewSpainIndependence(st,{op=op,userId=999999,portId="havana",outcome="confirmed"},actor)
end
local journal=S.Quest.newSpainIndependenceJournal
local clerk=S.Story.handlers.PlayStory
local localPort=state("new_spain","veracruz",1519)
assert(Quests.ById[Q].amount==3 and Quests.ById[Q].rewardCoins==0)
assert(journal(localPort).action=="archive")
assert(not action(localPort,"petition"))
assert(not action(localPort,"record"))
assert(not action(localPort,"archive"))
localPort.discovered[CARD],localPort.reported[CARD]=true,true
assert(not S.Quest.newSpainIndependenceProof(localPort,actor.userId),"ownership/report must not fabricate a local archive")
assert(clerk(localPort,{eventId=EVENT,choice=1}))
assert(journal(localPort).archive and journal(localPort).action==nil)
assert(not action(localPort,"petition") and submitted==0,"archive alone is not political eligibility")
assert(not S.Quest.handlers.Claim(localPort,{questId=Q}),"generic claim cannot make sovereignty happen")
assert(not S.Quest.visible(localPort,Quests.ById[Q]),"generic journal source would duplicate the one chain")
local fallback=state("new_spain","havana",1517)
assert(clerk(fallback,{eventId=EVENT,choice=1}),"preserve original fallback story")
assert(not journal(fallback) and not action(fallback,"archive"))
fallback.portId,fallback.year="veracruz",1519
assert(journal(fallback).action=="archive_record" and not journal(fallback).archive)
assert(action(fallback,"archive") and journal(fallback).archive,"explicit Veracruz recheck, no extra archive reward")
assert(fallback.coins==100)
local visitor=state("spain","veracruz",1519)
assert(not journal(visitor) and not action(visitor,"petition"))
political="eligible"
assert(journal(localPort).action=="petition")
assert(not S.Quest.handlers.NewSpainIndependence(localPort,{op="petition",userId=431},{}),"remote user ID is not authority")
assert(not action(localPort,"petition") and submitted==1 and not localPort.quests.done[Q],"pending is not a completion")
assert(not action(localPort,"record"))
resultAfterSubmit="confirmed"
assert(action(localPort,"petition") and submitted==2 and not localPort.quests.done[Q],"request success requires a separate shared-world confirmation")
political="confirmed"
assert(journal(localPort).action=="record" and action(localPort,"petition") and submitted==2,"lost ACK recovery does not resubmit")
local oldCoins,oldFame=localPort.coins,localPort.fame
assert(action(localPort,"record") and journal(localPort).done)
assert(action(localPort,"record") and localPort.coins==oldCoins and localPort.fame==oldFame)
assert(not journal(localPort).native)
political="already_independent"
assert(journal(fallback).action=="record" and action(fallback,"record") and journal(fallback).native,"record native outcome as observed, not as player-caused")
assert(submitted==2)

-- Negotiation is a second server-authorized path, not a lower crisis threshold.
political,expectedPhase="waiting","charter_petition"
charterStatus,resultAfterSubmit="ready","pending"
local negotiator=state("new_spain","veracruz",1650)
assert(clerk(negotiator,{eventId=EVENT,choice=1}))
local read=journal(negotiator)
assert(read.action=="charter_travel" and read.nextPort=="campeche")
assert(not action(negotiator,"charter_petition") and not action(negotiator,"charter_record"))
negotiator.portId="campeche"
negotiator.discovered.am_logwood_tree=true
assert(journal(negotiator).action=="campeche_archive")
assert(not action(negotiator,"charter_record"),"only owning the card cannot counterfeit a local meeting")
assert(clerk(negotiator,{eventId="npc_campeche_cutter",choice=1}))
assert(journal(negotiator).action=="campeche_record")
assert(not S.Quest.newSpainIndependenceProof(negotiator,actor.userId,"charter_petition"))
assert(action(negotiator,"charter_record"))
assert(not action(negotiator,"charter_petition"),"the comparison port cannot exercise sovereign authority")
assert(journal(negotiator).nextPort=="veracruz")
negotiator.portId="veracruz"
charterStatus="waiting"
assert(not action(negotiator,"charter_petition"))
assert(not journal(negotiator).action and not negotiator.quests.done[Q])
charterStatus="ready"
assert(journal(negotiator).action=="charter_petition")
assert(not S.Quest.newSpainIndependenceProof(negotiator,actor.userId,"eligible_petition"))
assert(not S.Quest.newSpainIndependenceProof(negotiator,actor.userId,"faked"))
assert(not action(negotiator,"charter_petition") and submitted==3)
assert(not action(negotiator,"record"))
resultAfterSubmit="confirmed"
assert(action(negotiator,"charter_petition") and submitted==4 and not negotiator.quests.done[Q])
political="confirmed"
S.Econ.newSpainIndependenceView=function() return {status=political,basis="charter",reasons={}} end
assert(journal(negotiator).action=="record" and journal(negotiator).charter)
assert(action(negotiator,"charter_petition") and submitted==4)
assert(action(negotiator,"record") and journal(negotiator).done and journal(negotiator).charter)
local tooEarly=state("new_spain","veracruz",1539)
assert(clerk(tooEarly,{eventId=EVENT,choice=1}))
tooEarly.portId="campeche"
assert(clerk(tooEarly,{eventId="npc_campeche_cutter",choice=1}))
assert(not journal(tooEarly).comparisonOpen)
assert(not action(tooEarly,"charter_record"),"an earlier scene cannot enable the 1540+ documentary comparison")

print("PASS New Spain independence journal")

-- Same RPC entry, real political evaluator, and the cross-server world CAS.
do
	local Econ = require("./Shared/Economy")
	local buildEcon = require("./Services/Econ")
	D.Economy = Econ
	local w = Econ.newWorld({ seed = 45, year = 1650 })
	w.day, w.nations.day = 60, 60
	w.nations.states.spain.stab = 0.2
	w.nations.ports.veracruz = { fam = "native", assim = 0.4, unrest = 0.7 }
	for _, t in pairs(w.towns) do
		if t.country == "new_spain" then t.stability = 0.25 end
	end
	local saved = Econ.snapshot(w)
	saved.revision = 1
	local writes = 0
	local store = {}
	function store:GetAsync(key)
		assert(key == "world")
		return saved
	end
	function store:UpdateAsync(key, mutate)
		assert(key == "world")
		local nextSnap = mutate(saved)
		if not nextSnap then return nil end
		saved, writes = nextSnap, writes + 1
		return saved
	end
	S.Econ = buildEcon(D, S)
	S.Econ.bindStore(store, "joint:test")
	local exact = state("new_spain", "veracruz", 1650)
	exact.startYear, exact.day = 1650, 60
	assert(not action(exact, "petition") and writes == 0)
	assert(clerk(exact, { eventId = EVENT, choice = 1 }))
	local archiveCoins, archiveFame = exact.coins, exact.fame
	assert(journal(exact).action == "petition")
	assert(action(exact, "petition") and saved.revision == 2 and not exact.quests.done[Q])
	local world = Econ.restoreWorld(saved)
	assert(world.nations.liege.new_spain == nil and Econ.Nations.portOwner(world.nations, world, "veracruz") == "new_spain")
	S.Econ = buildEcon(D, S)
	S.Econ.bindStore(store, "joint:restart")
	assert(journal(exact).action == "record")
	assert(action(exact, "record") and action(exact, "record") and exact.quests.done[Q] and writes == 1)
	assert(exact.coins == archiveCoins and exact.fame == archiveFame)
end
print("PASS New Spain real world + journal")

-- Early alternate recognition driven by unmodified production seed and actual
-- two original dialogues. The player archive may inform consent; it never makes it.
do
	local Econ = require("./Shared/Economy")
	local buildEcon = require("./Services/Econ")
	local buildDiplomacy = require("./Services/Diplomacy")
	local Ports = require("./Shared/Ports")
	local Specialties = require("./Shared/Specialties")
	D.Economy, D.Ports, D.Specialties = Econ, Ports, Specialties
	local original = Econ.newWorld({ seed = 20260 + 1650, year = 1650 })
	assert(Econ.Nations.newSpainIndependenceView(original).status == "waiting", "no injected crisis")
	assert(Econ.Nations.newSpainCharterView(original).status == "ready")
	local saved = Econ.snapshot(original)
	saved.revision = 1
	local hits = 0
	local store = {}
	function store:GetAsync(key)
		assert(key == "world")
		return saved
	end
	function store:UpdateAsync(key, mutate)
		assert(key == "world")
		local nextSnap = mutate(saved)
		if not nextSnap then return nil end
		saved, hits = nextSnap, hits + 1
		return saved
	end
	S.Econ = buildEcon(D, S)
	S.Econ.bindStore(store, "joint:early")
	local exact = state("new_spain", "veracruz", 1650)
	exact.startYear, exact.day = 1650, 0
	local foreign = state("korea", "veracruz", 1650)
	foreign.startYear, foreign.day = 1650, 0
	local colonial = S.Econ.tariffPolicy(foreign, "veracruz")
	assert(colonial and colonial.colony and colonial.mult == 1.25)
	local diplo = buildDiplomacy(D, S)
	assert(diplo.viewOf(exact).power.id == "spain")
	assert(not action(exact, "charter_petition") and hits == 0)
	assert(clerk(exact, { eventId = EVENT, choice = 1 }))
	assert(journal(exact).action == "charter_travel" and journal(exact).nextPort == "campeche")
	assert(not action(exact, "charter_record") and not action(exact, "charter_petition"))
	exact.portId = "campeche"
	assert(journal(exact).action == "campeche_archive")
	assert(clerk(exact, { eventId = "npc_campeche_cutter", choice = 1 }))
	assert(journal(exact).action == "campeche_record")
	assert(action(exact, "charter_record") and not action(exact, "charter_petition"))
	assert(journal(exact).action == "charter_travel" and journal(exact).nextPort == "veracruz")
	exact.portId = "veracruz"
	assert(journal(exact).action == "charter_petition")
	local archiveCoins, archiveFame = exact.coins, exact.fame
	assert(action(exact, "charter_petition") and hits == 1 and not exact.quests.done[Q])
	local independent = Econ.restoreWorld(saved)
	assert(independent.nations.liege.new_spain == nil and independent.nations.newSpainIndependence.basis == "charter")
	assert(Econ.Nations.portOwner(independent.nations, independent, "havana") == "spain")
	S.Econ = buildEcon(D, S)
	S.Econ.bindStore(store, "joint:early-restart")
	assert(journal(exact).action == "record" and journal(exact).charter)
	assert(action(exact, "record") and journal(exact).done and journal(exact).charter)
	assert(action(exact, "charter_petition") and hits == 1 and exact.coins == archiveCoins and exact.fame == archiveFame)
	local own = diplo.viewOf(exact)
	assert(own.power.id == "new_spain" and own.here.status == "own" and not own.here.canGift)
	local policy = S.Econ.tariffPolicy(foreign, "veracruz")
	assert(policy and not policy.colony and policy.mult == 1)
	assert(S.Econ.newSpainPower(exact, "havana") == nil)
end
print("PASS New Spain fresh world early legal exception")

return true

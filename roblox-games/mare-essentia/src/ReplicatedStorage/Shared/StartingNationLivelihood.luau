--!nonstrict
-- Country-specific fictional livelihood stories. Existing server evidence is
-- the only completion authority. No automatic grants, rewards, travel or menus.
local M = {}
M.ByNation = {
	england={ region="europe", port="london", site="london_fields", card="bot_oak", study="bot_oak", discipline="botany", activity="kitchen", activityPort="london", title="폭풍 뒤 선창 식탁", lead="수리할 노가 젖어 있고 저녁 냄비는 비었다. 목재의 성질과 직접 확보한 바다의 몫을 구분하자." },
	netherlands={ region="europe", port="amsterdam", site="amsterdam_polder", card="geo_polder", study="phy_refraction", discipline="physics", activity="kitchen", activityPort="amsterdam", title="간척지와 물빛 장부", lead="간척지의 물높이와 부두의 빛이 다르게 보인다. 실제 물길과 관찰의 착시를 구분하고, 저녁 식탁까지 기록하자." },
	france={ region="europe", port="rouen", site="norman_orchards", card="bot_apple", study=nil, discipline="botany", activity="orchard", activityPort="rouen", title="노르망디 빈 바구니", lead="마리의 젖은 과수원 장부에는 이름 하나가 비었다. 관찰과 실제 돌봄, 거둔 열매를 따로 적는 법을 배운다." },
	denmark={ region="europe", port="copenhagen", site="copenhagen_shore", card="min_amber", study="min_amber", discipline="mineralogy", activity="held", activityPort="copenhagen", title="종이 젖은 외레순", lead="닐스가 물에 젖은 호박을 가져왔다. 물가에서 본 것과 그물로 거둔 몫을 한 줄에 적지 않기로 한다." },
	sweden={ region="europe", port="gothenburg", site="gothenburg_forest", card="bot_oak", study="bot_oak", discipline="botany", activity="hunt", activityPort="stockholm", title="아버지의 목공 장부", lead="에리크는 아버지가 남긴 목재의 흠집을 가리킨다. 숲에서 관찰한 기록과 실제 사냥 산물은 반드시 구분해야 한다." },
	venice={ region="europe", port="venice", site="venice_lagoon", card="zoo_lagoon_birds", study="phy_buoyancy", discipline="physics", activity="kitchen", activityPort="venice", title="물높이와 빈 그릇", lead="마르코가 빈 공방의 물컵을 내밀었다. 석호 생물과 물에 뜨는 원리를 관찰한 뒤 손님에게 실제 한 그릇을 내자." },
	ottoman={ region="middle_east", port="istanbul", site="istanbul_bosphorus", card="geo_estuary", study="relic_astrolabe", discipline="navigation", activity="kitchen", activityPort="istanbul", title="해협 끝의 따뜻한 밥", lead="카심의 지도에는 해협의 흐름과 우물의 위치가 겹쳐 있다. 바다의 관찰을 기구와 식탁 기록으로 분리하자." },
	swahili={ region="africa", port="zanzibar", site="zanzibar_stone", card="bot_clove_tree", study="geo_monsoon", discipline="geography", activity="held", activityPort="zanzibar", title="할머니의 바람 노래", lead="주마는 정향 냄새를 맡으면 바람의 노래를 떠올린다. 열매가 자란 기록과 계절풍, 실제 어획을 각각 남기자." },
	malabar={ region="southeast_asia", port="calicut", site="calicut_pepper", card="bot_pepper_vine", study="geo_monsoon", discipline="geography", activity="farm_hold", activityPort="cochin", title="쿠티의 후추 종소리", lead="쿠티는 창고의 젖은 후추와 바닷길의 비를 다르게 기록하고 싶어 한다. 후추밭, 계절풍과 코친 논농사까지 연결한다." },
	japan={ region="east_asia", port="nagasaki", site="nagasaki_kuroshio", card="geo_kuroshio", study="geo_kuroshio", discipline="geography", activity="kitchen", activityPort="nagasaki", title="겐지의 물살 장부", lead="겐지는 흐르는 물과 항구의 소리를 같은 줄에 적지 않는다. 해류를 읽고, 실제 잡은 몫과 주먹밥 수업을 연결한다." },
	new_spain={ region="new_world", port="veracruz", site="survey_am_c", card="am_limestone_cenote", study=nil, discipline="mineralogy", activity="farm_hold", activityPort="veracruz", title="돌에 새긴 밭의 날", lead="마테오는 돌과 물의 흔적을 밭의 수확 숫자와 섞지 않으려 한다. 현지 조사와 재배 기록을 구별하는 이야기다." },
	china={ region="east_asia", port="canton", site="canton_tea", card="bot_tea_plant", study="bot_tea_plant", discipline="botany", activity="workshop_hold", activityPort="canton", title="비에 젖은 차와 자기", lead="린이 비 맞은 차잎과 비어 있는 자기 그릇을 가리킨다. 식물학 관찰, 바다의 몫과 실제 차 가공을 구별하자." },
	spain={ region="europe", port="seville", site="seville_groves", card="bot_cork_oak", study="bot_cork_oak", discipline="botany", activity="workshop_hold", activityPort="seville", title="강변 물금과 일한 손", lead="강변의 나무와 항구에 남은 물금이 하루의 일을 기록한다. 나무 관찰, 조업과 가공품을 실제 근거로 연결하자." },
	korea={ region="east_asia", port="busan", site="busan_waegwan", card="bot_ginseng_root", study="bot_ginseng_root", discipline="botany", activity="busan_farm", activityPort="busan", title="도현의 들판과 생선죽", lead="도현은 장부가 말하는 소리와 밭에서 들은 소리를 구분한다. 현지 식물 기록, 논농사 실습과 첫 생선죽을 잇는다." },
	portugal={ region="europe", port="lisbon", site="auto_relic_lisbon_low", card="relic_ship_log", study="relic_ship_log", discipline="archaeology", activity="kitchen", activityPort="lisbon", title="페드루의 돌아온 저녁", lead="페드루가 낡은 항해 일지의 한 칸을 가리킨다. 바다에서 확보한 몫과 식탁에 낸 한 그릇을 구분해 남기자." },
}
local fallback = {
	stockholm={site="stockholm_mine",card="min_swedish_iron",study="min_swedish_iron",discipline="mineralogy"},
	osaka={site="osaka_market",card="bot_rice_paddy",study="bot_rice_paddy",discipline="botany"},
	havana={site="havana_orchard",card="am_pineapple",discipline="botany"},
}
local function startPort(D,state)
	local nation=D.Ports.Nations[state.nationId]
	return nation and D.PortEras.startPortFor(nation,state.startYear)
end
local function int(n,min,max)
	return type(n)=="number" and n==n and n>=min and n<=max and n%1==0
end
function M.restoreCatch(D,state,raw)
	if type(raw)~="table" or raw.from~=startPort(D,state) or not D.Ports.Ports[raw.from]
		or not D.Ports.Ports[raw.to] or raw.to==raw.from or not int(raw.day,0,state.day)
		or not int(raw.quantity,1,25) or (raw.use~="cargo" and raw.use~="supply")
		or not D.PortEras.isOpen(raw.to,state.startYear+math.floor(raw.day/365))
		or not D.SeaRoutes or type(D.SeaRoutes.hasNativeRoute)~="function"
		or not D.SeaRoutes.hasNativeRoute(raw.from,raw.to) then return nil end
	local visual=D.SchoolFishProfiles and D.SchoolFishProfiles.get(raw.visualFishId)
	if visual and not D.SchoolFishProfiles.eligible(D,raw.from,raw.to,visual) then visual=nil end
	return {from=raw.from,to=raw.to,day=raw.day,quantity=raw.quantity,use=raw.use,visualFishId=visual and visual.id}
end
-- Called only after the existing school recall has actually granted goods or supplies.
function M.restoreFishCargo(D,state,raw)
	local receipt=M.restoreCatch(D,state,raw)
	return if receipt and receipt.use=="cargo" and int(receipt.quantity,1,4) then receipt else nil
end
function M.recordCatch(D,state,run,gained)
	if not run or not run.manualOnly or state._voyageSchool~=run or not int(gained,1,25)
		or type(state.voyageRoute)~="string" then return end
	local from,to=state.voyageRoute:match("^([%w_]+)>([%w_]+)$")
	if not from or to~=state.portId or run.destination~=to then return end
	local proof=M.restoreCatch(D,state,{from=from,to=to,day=state.day,quantity=gained,use=run.use,visualFishId=run.visualFish and run.visualFish.id})
	if proof then
		if not state.stats.startLivelihoodCatch then state.stats.startLivelihoodCatch=proof end
		if not state.stats.startLivelihoodFishCargo and M.restoreFishCargo(D,state,proof) then state.stats.startLivelihoodFishCargo=proof end
	end
end
local function kitchenServed(S,state,port)
	if not S.TavernKitchen or state._tavernKitchenInvalid then return false end
	local x=S.TavernKitchen.restore(state.tavernKitchen)
	if not x then return false end
	if port=="amsterdam" then return x.guestServed==true end
	local row=x.regional and x.regional[port]
	return type(row)=="table" and row.served==true
end
local function farmPermit(state,site)
	local permit=not state._farmOperatorInvalid and state.farmOperator and state.farmOperator.permit
	return type(permit)=="table" and permit.siteId==site and (permit.phase=="licensed" or permit.phase=="in_escrow")
end
local FARM = {
	england={port="london",plot="london_sheep",label="양모"},
	netherlands={port="amsterdam",plot="amsterdam_dairy",label="우유"},
	korea={port="busan",plot="busan_rice",label="쌀"},
	japan={port="osaka",plot="osaka_rice",label="쌀"},
	malabar={port="cochin",plot="cochin_rice",label="쌀"},
	spain={port="barcelona",plot="barcelona_sheep",label="양모"},
	ottoman={port="thessaloniki",plot="thessaloniki_sheep",label="양모"},
}
local HOME_FARM = {
	copenhagen={port="copenhagen",plot="copenhagen_dairy",label="우유"},
	gothenburg={port="gothenburg",plot="gothenburg_sheep",label="양모"},
	stockholm={port="stockholm",plot="stockholm_sheep",label="양모"},
	venice={port="venice",plot="venice_dairy",label="우유"},
	canton={port="canton",plot="canton_rice",label="쌀"},
	zanzibar={port="zanzibar",plot="zanzibar_coconut",label="코코넛"},
	lisbon={port="lisbon",plot="lisbon_orange",label="오렌지"},
	seville={port="seville",plot="seville_orange",label="오렌지"},
	istanbul={port="istanbul",plot="istanbul_sheep",label="양모"},
	nagasaki={port="nagasaki",plot="nagasaki_rice",label="쌀"},
	cadiz={port="cadiz",plot="cadiz_orange",label="오렌지"},
	calicut={port="calicut",plot="calicut_coconut",label="코코넛"},
	osaka={port="osaka",plot="osaka_rice",label="쌀"},
	veracruz={port="veracruz",plot="veracruz_maize",label="옥수수"},
	havana={port="havana",plot="havana_maize",label="옥수수"},
}
local WORKSHOP = {
	london={port="london",recipe="farm_wool_cloth",input="wool",output="p_cloth_wool"},
	amsterdam={port="amsterdam",recipe="farm_milk_cheese",input="milk",output="cheese"},
	canton={port="canton",recipe="r_tea_cure",input="tea",output="p_tea_cure"},
	rouen={port="rouen",recipe="r_fish_cure",input="fish",output="p_fish_cure",extra="salt"},
	copenhagen={port="copenhagen",recipe="r_amber_craft",input="amber",output="p_amber_craft"},
	gothenburg={port="gothenburg",recipe="r_fish_cure",input="fish",output="p_fish_cure",extra="salt"},
	stockholm={port="stockholm",recipe="r_fur_goods",input="fur",output="p_fur_goods"},
	venice={port="venice",recipe="r_fine_glass",input="glass",output="p_fine_glass"},
	istanbul={port="istanbul",recipe="r_spice_blend",input="saffron",output="p_spice_blend"},
	zanzibar={port="zanzibar",recipe="r_spice_blend",input="cloves",output="p_spice_blend"},
	calicut={port="calicut",recipe="r_spice_blend",input="pepper",output="p_spice_blend"},
	nagasaki={port="nagasaki",recipe="r_silver_coin",input="silver",output="p_silver_coin"},
	osaka={port="osaka",recipe="r_sake",input="rice",output="p_sake"},
	busan={port="busan",recipe="r_ginseng_medicine",input="ginseng",output="p_ginseng_medicine"},
	veracruz={port="veracruz",recipe="r_tea_cure",input="cocoa",output="p_tea_cure"},
	havana={port="havana",recipe="r_fine_wood",input="mahogany",output="p_fine_wood"},
	seville={port="seville",recipe="r_spice_blend",input="pepper",output="p_spice_blend"},
	lisbon={port="lisbon",recipe="r_spice_blend",input="pepper",output="p_spice_blend"},
}
local function farmDone(S,state,plot)
	return S.FarmOperations and S.FarmOperations.harvestEvidenceForPlot(state,plot)~=nil
end
local function workshopDone(state,def)
	local ledger=state.workshopOperator
	if state._workshopOperatorInvalid or type(ledger)~="table" then return false end
	local proof=ledger.production and ledger.production[def.port]
	if type(proof)=="table" and proof.recipeId==def.recipe and proof.input==def.input and proof.output==def.output
		and proof.extra==def.extra and int(proof.units,1,5) and type(proof.operationId)=="string" then return true end
	return def.port=="london" and ledger.stage=="licensed" and ledger.ports and ledger.ports.london==true
end
local function kitchenAvailable(S,port)
	return S.TavernKitchen and (port=="amsterdam" or (S.TavernKitchen.recipeForPort and S.TavernKitchen.recipeForPort(port)~=nil))
end
local function huntReceipt(D,state,port)
	if state._landHuntReceiptsInvalid then return false end
	for _, receipt in state.stats.landHuntReceipts or {} do
		local approval=D.LandHuntApprovals and D.LandHuntApprovals[receipt.siteId]
		if receipt.portId==port and receipt.campaignId==state.campaignId and receipt.durable==true
			and receipt.disposition=="materials" and approval and approval.nativeArenaVerified==true
			and approval.nativeEncounterVerified==true and approval.usePermissionGranted==true
			and receipt.arenaId==approval.arenaId then return true end
	end
	return false
end
local function stage(id,title,port,goal,done,action,blocked,site,card)
	return {id=id,title=title,portId=port,goal=goal,status=if done then "done" elseif blocked then "clue" elseif action then "available" else "active",
		action=if done or blocked then nil else action,blocked=blocked,siteId=site,cardId=card}
end
-- Re-observe a known card locally without replacing its first discovery or
-- awarding the same card twice. A receipt is scoped to one starter story.
function M.surveySpec(D,state)
	local def=M.ByNation[state.nationId]
	local home=startPort(D,state)
	local localDef=def and home and (if home~=def.port then fallback[home] else def)
	if not localDef or not state.discovered[localDef.card] then return nil end
	for _,site in D.Sites.Sites do
		if site.id==localDef.site and site.portId==home and table.find(site.pool,localDef.card) then
			return {siteId=site.id,portId=home,cardId=localDef.card}
		end
	end
	return nil
end
function M.restoreSurvey(D,state,raw)
	local spec=M.surveySpec(D,state)
	if not spec or type(raw)~="table" or raw.siteId~=spec.siteId or raw.portId~=spec.portId
		or raw.cardId~=spec.cardId or raw.campaignId~=state.campaignId or not int(raw.day,0,state.day)
		or not D.PortEras.isOpen(spec.portId,state.startYear+math.floor(raw.day/365)) then return nil end
	return {siteId=spec.siteId,portId=spec.portId,cardId=spec.cardId,campaignId=state.campaignId,day=raw.day}
end
function M.recordSurvey(D,state,site,cardId)
	local spec=M.surveySpec(D,state)
	if not spec or spec.siteId~=site.id or spec.portId~=state.portId or spec.cardId~=cardId then return false end
	if M.restoreSurvey(D,state,state.stats.startLivelihoodSurvey) then return false end
	local row=M.restoreSurvey(D,state,{siteId=site.id,portId=site.portId,cardId=cardId,campaignId=state.campaignId,day=state.day})
	if not row then return false end
	state.stats.startLivelihoodSurvey=row
	return true
end
local function fieldEvidence(D,state,spec)
	local origin=state.cardOrigins and state.cardOrigins[spec.cardId]
	if origin and origin.method=="explore" and origin.portId==spec.portId and origin.siteId==spec.siteId
		and int(origin.day,0,state.day) then return origin.day end
	local revisit=M.restoreSurvey(D,state,state.stats.startLivelihoodSurvey)
	return revisit and revisit.day
end
function M.reportSpec(D,state)
	local spec=M.surveySpec(D,state)
	if not spec then return nil end
	local def=M.ByNation[state.nationId]
	local localDef=if spec.portId~=def.port then fallback[spec.portId] else def
	if not localDef then return nil end
	spec.studyCardId=localDef.study or spec.cardId
	spec.discipline=localDef.discipline
	spec.fieldDay=fieldEvidence(D,state,spec)
	spec.ready=spec.fieldDay~=nil and D.Cards.ById[spec.studyCardId]~=nil and state.discovered[spec.studyCardId]==true
	return spec
end
function M.restoreReport(D,state,raw)
	local spec=M.reportSpec(D,state)
	if not spec or not spec.ready or type(raw)~="table" or raw.siteId~=spec.siteId or raw.portId~=spec.portId
		or raw.cardId~=spec.cardId or raw.studyCardId~=spec.studyCardId or raw.discipline~=spec.discipline
		or raw.campaignId~=state.campaignId or not int(raw.day,spec.fieldDay,state.day) then return nil end
	return {siteId=spec.siteId,portId=spec.portId,cardId=spec.cardId,studyCardId=spec.studyCardId,
		discipline=spec.discipline,campaignId=state.campaignId,day=raw.day}
end
function M.recordReport(D,state,cardId)
	local spec=M.reportSpec(D,state)
	if not spec or not spec.ready or spec.studyCardId~=cardId or state.portId~=spec.portId or state.pendingBattle or state.war
		or M.restoreReport(D,state,state.stats.startLivelihoodReport) then return false end
	local row=M.restoreReport(D,state,{siteId=spec.siteId,portId=spec.portId,cardId=spec.cardId,studyCardId=spec.studyCardId,
		discipline=spec.discipline,campaignId=state.campaignId,day=state.day})
	if not row then return false end
	state.stats.startLivelihoodReport=row
	return true
end
function M.view(D,S,state)
	local def=M.ByNation[state.nationId]
	local home=startPort(D,state)
	if not def or not home then return nil end
	local localDef=if home~=def.port then fallback[home] else def
	if not localDef then return nil end
	local id="livelihood:"..state.nationId
	local stages={}
	local card=localDef.card
	local owned=state.discovered[card]==true
	local origin=state.cardOrigins and state.cardOrigins[card]
	local exact=owned and ((origin and origin.portId==home and origin.siteId==localDef.site and origin.method=="explore") or M.restoreSurvey(D,state,state.stats.startLivelihoodSurvey)~=nil)
	local site
	for _, candidate in D.Sites.Sites do
		if candidate.id==localDef.site and candidate.portId==home and table.find(candidate.pool,card) then site=candidate;break end
	end
	local name=D.Cards.ById[card] and D.Cards.ById[card].name or card
	local fieldGoal=if exact then "이 지역에서 실제 관찰한 "..name.." 기록을 확인했다."
		elseif owned then "이미 가진 "..name.." 지식을 현지에서 다시 조사하세요. 카드 보상은 반복되지 않아요."
		else (site and site.name or "지역 조사").."에서 "..name.." 자료를 찾아보세요."
	local fieldStage=stage(id..":field","지역의 단서",home,fieldGoal,exact==true,if state.portId==home then "field" else "route",
		if not site then "정확한 현장 경로 준비 중" else nil,localDef.site,if owned then card else nil)
	fieldStage.resurvey=owned and not exact
	table.insert(stages,fieldStage)
	local caught=M.restoreCatch(D,state,state.stats.startLivelihoodCatch)
	local fishGoal=if caught then string.format("실제 출항지 %s · 도착지 %s · 그물 회수 %d개 (%s).",
		D.Ports.Ports[caught.from].name,D.Ports.Ports[caught.to].name,caught.quantity,if caught.use=="cargo" then "생선" else "보급품")
		else D.Ports.Ports[home].name.."에서 수동 출항해 직접 어군을 따라가고 그물을 실제 회수하세요."
	if caught and caught.visualFishId and D.SchoolFishProfiles then
		local fish=D.SchoolFishProfiles.get(caught.visualFishId)
		if fish then fishGoal..=" · 표현 어군: "..fish.name end
	end
	table.insert(stages,stage(id..":fish","바다에서 거둔 몫",home,fishGoal,caught~=nil,"route",nil))
	local studyId=localDef.study or localDef.card
	local reportSpec=M.reportSpec(D,state)
	local reported=M.restoreReport(D,state,state.stats.startLivelihoodReport)~=nil
	-- Preserve an existing, separately verified local Rouen orchard report.
	if def.activity=="orchard" and S.FarmOperations and S.FarmOperations.rouenStory then
		local orchard=S.FarmOperations.rouenStory(state)
		if orchard and orchard.done>=2 then reported=true end
	end
	local skill=D.Cards.ById[studyId] and D.Cards.ById[studyId].name or localDef.discipline
	local reportGoal=if reported then "현지 서재의 "..skill.." 기록 대조를 마쳤다."
		elseif not exact then "먼저 "..D.Ports.Ports[home].name.."의 현지 조사 기록을 마치세요."
		elseif not reportSpec or not reportSpec.ready then skill.." 관련 지식을 먼저 확보하고 현지 서재에서 비교하세요."
		else "현지 조사 기록과 "..skill.." 자료를 같은 항구 서재에서 대조·보고하세요."
	local studyStage=stage(id..":study","학자와 기록 대조",home,reportGoal,reported,if state.portId==home then "scholar" else "route",nil)
	studyStage.reportReady=reportSpec and reportSpec.ready==true and not reported
	studyStage.studyCardId=studyId
	table.insert(stages,studyStage)
	local activity=def.activity
	local country=state.nationId
	local farm=HOME_FARM[home] or FARM[country]
	local workshop=WORKSHOP[home]
	local used={}
	local function append(kind, sid, title, location, goal, done, localAction, blocked)
		used[kind]=true
		local nextStage=stage(id..":"..sid,title,location,goal,done==true,
			if state.portId~=location then "route" else localAction,blocked)
		table.insert(stages,nextStage)
		return nextStage
	end
	local function meal(sid)
		append("kitchen",sid,"한 그릇의 결말",home,
			"현지 조리법을 배우고 실제 재료를 소비해 손님에게 대접하세요.",kitchenServed(S,state,home),"kitchen",
			if kitchenAvailable(S,home) then nil else "현지 주점 조리 기능 연결 준비 중")
	end
	local function farming(sid)
		local plot=if country=="france" then "apple:rouen" else farm and farm.plot
		local location=if country=="france" then "rouen" else farm and farm.port
		if plot and location and S.FarmOperations and S.FarmOperations.openedEvidenceForPlot then
			append("farmpermit","farmpermit","첫 농장의 운영권",location,"현지 연구와 실습 수확물 제출로 운영권을 얻고 실제 농장 자리를 개설하세요.",
				S.FarmOperations.openedEvidenceForPlot(state,plot)~=nil,if country=="france" then "orchard" else "farm",nil)
		end
		if country=="france" then
			local orchard=S.FarmOperations and S.FarmOperations.rouenStory and S.FarmOperations.rouenStory(state)
			append("farm",sid,"나무를 돌본 사람들","rouen","현지 연구·운영·돌봄 뒤 실제 사과를 수확하세요.",orchard and orchard.done==5,"orchard",nil)
		elseif farm then
			append("farm",sid,"첫 농장의 장부",farm.port,"현지 농업 연구를 끝내고 실제 "..farm.label.." 생산 또는 수확을 완료하세요.",
				farmDone(S,state,farm.plot),"farm",nil)
		else
			append("farm",sid,"흙과 재배의 장부",home,"현지 작물·가축 연구와 실제 수확을 연결해요.",false,nil,"정확한 현지 농지와 재배 연구 연결 준비 중")
		end
	end
	local function manufacture(sid)
		if workshop and (workshop.port=="london" or (S.WorkshopOperator and S.WorkshopOperator.regionalFirst and S.WorkshopOperator.regionalFirst[workshop.port])) then
			local input=D.Ports.Goods[workshop.input]
			local output=D.Ports.Goods[workshop.output]
			local lead=if workshop.port=="amsterdam" then "시장 치즈 견본과 현지 서재 연구 뒤 " elseif workshop.port=="canton" then "차밭 상품 기록과 광저우 서재 연구 뒤 " else "현지 가공법을 연구하고 "
			local regional=S.WorkshopOperator and S.WorkshopOperator.regionalFirst and S.WorkshopOperator.regionalFirst[workshop.port]
			local extra=workshop.extra and D.Ports.Goods[workshop.extra]
			local source=regional and regional.baseCardId
			local sourceOrigin=source and state.cardOrigins and state.cardOrigins[source]
			local observed=source and state.discovered[source] and ((state.reported and state.reported[source]) or
				(sourceOrigin and sourceOrigin.portId==workshop.port and sourceOrigin.siteId==regional.siteId and sourceOrigin.method=="explore"))
			local done=workshopDone(state,workshop)
			local nextStage=append("workshop",sid,"장인의 제작 장부",workshop.port,lead..(input and input.name or workshop.input)..
				(if extra then "과 "..extra.name else "").."을 직접 사용해 "..(output and output.name or workshop.output).."을 생산하세요.",
				done,if regional and not observed then "field" else "workshop",nil)
			if regional and not observed and not done then
				nextStage.siteId=regional.siteId
				for _, site in D.Sites.Sites do
					if site.id==regional.siteId and site.portId==workshop.port then nextStage.goal="먼저 "..site.name.."에서 원료 자료를 조사하세요. "..nextStage.goal;break end
				end
			end
		else
			append("workshop",sid,"장인의 제작 장부",home,"관련 학문 연구 뒤 실제 공방 가공 결과를 기록해요.",false,nil,"정확한 지역 공방 생산·연구 연결 준비 중")
		end
	end
	local function hunting(sid)
		if country=="sweden" then
			append("hunt",sid,"숲에서 돌아온 기록","stockholm","실제 사냥 현장에 참가해서 재료 인수 기록까지 마치세요.",
				huntReceipt(D,state,"stockholm"),"hunt",nil)
		else
			append("hunt",sid,"숲과 들의 사냥 기록",home,"지역의 야생동물 흔적을 조사하고 실제 사냥과 재료 인수를 진행해요.",
				false,nil,"해당 지역의 정확한 사냥종·사냥 현장·정산 연결 준비 중")
		end
	end
	if activity=="orchard" or activity=="busan_farm" or activity=="farm_hold" then farming("life")
	elseif activity=="workshop_hold" then manufacture("life")
	elseif activity=="hunt" then hunting("life")
	else meal("life") end
	-- Every starter story has distinct livelihood paths; incomplete local
	-- implementations stay explicitly unavailable and never award completion.
	if not used.farm then farming("farm") end
	if country=="spain" and home~="cadiz" then
		append("orchard","orchard","카디스 오렌지 과수원","cadiz","현지 오렌지나무 조사·서재 연구 뒤 기존 과수원을 돌보고 실제 열매를 수확하세요.",farmDone(S,state,"cadiz_orange"),"farm",nil)
	elseif country=="malabar" then
		if farm and farm.plot=="calicut_coconut" then
			append("farm_secondary","farm_secondary","코친 논의 물길 장부","cochin","논벼의 현지 연구와 돌봄 뒤 실제 쌀을 수확하세요.",farmDone(S,state,"cochin_rice"),"farm",nil)
		else
			append("orchard","orchard","캘리컷 코코넛 과수원","calicut","현지 코코넛나무 조사와 전문 연구, 성숙 과수 돌봄과 실제 수확을 마치세요.",farmDone(S,state,"calicut_coconut"),"farm",nil)
		end
	elseif country=="swahili" then
		append("orchard","orchard","몸바사 코코넛 과수원","mombasa","몸바사의 현지 자료를 조사하고 기존 코코넛나무를 돌봐 실제 열매를 수확하세요.",farmDone(S,state,"mombasa_coconut"),"farm",if state.startYear+math.floor(state.day/365)<1593 then "1593년 이후 현지 조사 열림" else nil)
	elseif country=="japan" and home~="edo" then
		append("farm_secondary","farm_secondary","에도 논두렁의 장부","edo","에도의 논벼 연구와 실제 돌봄·수확을 완료하세요.",farmDone(S,state,"edo_rice"),"farm",nil)
	elseif country=="korea" and home~="incheon" then
		append("farm_secondary","farm_secondary","인천 논의 물길","incheon","인천 논에서 현지 연구와 실제 쌀 수확을 완료하세요.",farmDone(S,state,"incheon_rice"),"farm",nil)
	elseif country=="france" then
		append("orchard","orchard","마르세유 오렌지 과수원","marseille","현지 오렌지 관리 연구 뒤 실제 열매를 수확하세요.",farmDone(S,state,"marseille_orange"),"farm",nil)
	end
	-- A farm-to-workshop story is fulfilled only by a later durable production
	-- operation matching the local farm's recorded commercial harvest.
	local farmSource=S.FarmOperations and S.FarmOperations.processingSource
	local chosenPlot=if country=="france" then "apple:rouen" else farm and farm.plot
	local source=chosenPlot and farmSource and farmSource(chosenPlot)
	local products={wool={"r_cloth_wool","모직"},milk={"farm_milk_cheese","치즈"},rice={"r_rice_flour","쌀가루"},maize={"r_cornmeal","옥수수가루"},
		orange={"r_orange_preserve","오렌지 절임"},coconut={"r_coconut_oil","코코넛 기름"},apple={"r_apple_preserve","사과 절임"}}
	local processing=source and products[source.product]
	if source and processing then
		local harvest=S.FarmOperations.harvestEvidenceForPlot(state,chosenPlot)
		local records=not state._workshopOperatorInvalid and state.workshopOperator and state.workshopOperator.farmProduction
		local receipt=records and records[source.port]
		local done=harvest and receipt and receipt.plotId==chosenPlot and receipt.recipeId==processing[1]
			and receipt.harvestDay==harvest.day and receipt.harvestRevision==harvest.revision and receipt.processedDay>=harvest.day
		append("farmprocess","farmprocess","농산물에서 완성품까지",source.port,
			(if not harvest then "현지 농장의 운영권을 얻고 첫 실제 생산물을 거두세요."
			else "같은 품목의 화물을 현지 공방에서 연구·가공해 실제 "..processing[2].." 생산 기록을 남기세요."),
			done,if harvest then "workshop" elseif country=="france" then "orchard" else "farm",nil)
	end
	-- The first farm-food receipt is created only when a subsequent real cooked
	-- dish is served. It does not assume provenance of a purchased ingredient.
	local foodInputs=source and S.TavernKitchen and S.TavernKitchen.ingredientsForPort and S.TavernKitchen.ingredientsForPort(source.port)
	if foodInputs and table.find(foodInputs,source.product) then
		local harvest=S.FarmOperations.harvestEvidenceForPlot(state,chosenPlot)
		local feast=S.TavernKitchen.farmMealEvidence(state,source.port)
		local done=harvest and feast and feast.plotId==chosenPlot and feast.product==source.product
			and feast.harvestDay==harvest.day and feast.harvestRevision==harvest.revision and feast.serveDay>=harvest.day
		append("farmfood","farmfood","농장과 식탁의 기록",source.port,
			if harvest then "수확했던 것과 같은 종류의 화물을 실제 주점에서 조리하고 손님에게 대접하세요."
			else "먼저 현지 농장의 첫 실제 수확을 기록하세요.",done,
			if harvest then "kitchen" elseif country=="france" then "orchard" else "farm",nil)
	end
	if not used.hunt then hunting("hunt") end
	if not used.workshop then manufacture("workshop") end
	if not used.kitchen then meal("meal") end
	local homeInputs=S.TavernKitchen and S.TavernKitchen.ingredientsForPort and S.TavernKitchen.ingredientsForPort(home)
	if homeInputs and table.find(homeInputs,"fish") then
		local catch=M.restoreFishCargo(D,state,state.stats.startLivelihoodFishCargo or state.stats.startLivelihoodCatch)
		local feast=S.TavernKitchen.fishMealEvidence and S.TavernKitchen.fishMealEvidence(state,home)
		local done=catch and feast and feast.catchFrom==catch.from and feast.catchTo==catch.to and feast.catchDay==catch.day
			and feast.quantity==catch.quantity and feast.serveDay>=catch.day
		local fishStage=append("fishfood","fishfood","그물에서 식탁까지",home,
			if catch then "그물로 화물에 실은 생선 기록이 있어요. 현지 주방에서 실제 생선을 조리하고 손님에게 내세요."
			else "이 항구에서 수동 출항해 생선 적재를 선택하고 실제 그물 회수로 화물을 확보하세요.",
			done,if catch then "kitchen" else "route",nil)
		fishStage.needsCatch=catch==nil
	end
	local kitchen=S.TavernKitchen and S.TavernKitchen.restore(state.tavernKitchen)
	local outlet=kitchen and kitchen.outlets and kitchen.outlets[home]
	append("restaurant","restaurant","첫 식당의 유료 주문",home,"첫 손님 의뢰를 완료해 운영권을 받고 실제 요리를 조리한 뒤 유료 주문을 대접하세요.",
		outlet and outlet.lastDay>=0,"kitchen",if kitchenAvailable(S,home) then nil else "지역 식당 연결 준비 중")
	local farmMeal=({spain="cadiz",france="marseille",swahili="mombasa",japan="edo",korea="incheon",malabar="cochin"})[country]
	if farmMeal and farmMeal~=home and D.PortEras.isOpen(farmMeal,S.State.year(state)) and kitchenAvailable(S,farmMeal) then
		local lesson=S.TavernKitchen.recipeForPort(farmMeal)
		local plot=({cadiz="cadiz_orange",marseille="marseille_orange",mombasa="mombasa_coconut",edo="edo_rice",incheon="incheon_rice",cochin="cochin_rice"})[farmMeal]
		local harvest=plot and S.FarmOperations.harvestEvidenceForPlot(state,plot)
		local feast=S.TavernKitchen.farmMealEvidence(state,farmMeal)
		local done=harvest and feast and feast.plotId==plot and feast.product==harvest.product
			and feast.harvestDay==harvest.day and feast.harvestRevision==harvest.revision and feast.serveDay>=harvest.day
		append("farmmeal","farmmeal","수확물로 차리는 식탁",farmMeal,
			if harvest then "현지 수확과 같은 품목을 사용해 "..lesson.dishName.."을 조리하고 손님에게 대접하세요."
			else "먼저 현지 농장을 개설하고 실제 첫 수확을 기록하세요.",done,if harvest then "kitchen" else "farm",nil)
	end
	return {key=id,nation=state.nationId,home=home,title=def.title,teaser=def.lead,region=def.region,stages=stages}
end
return M

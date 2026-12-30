--!nonstrict
-- Existing 1517 Gold Coast setting, fictional people/ledger dispute. Historic references:
-- https://whc.unesco.org/en/list/34
-- https://americanhistory.si.edu/collections/object/nmah_1068508
local E = {portId="elmina", siteId="elmina_goldfields", cardId="min_gold_nugget", goodId="gold",
	key="local_elmina_gold", name="저울에 남은 이름", teaser="사금 거래 장부에 같은 붉은 끈이 두 번 나온다. 두 줄이 같은 거래인지, 아직 아무도 증명하지 못했다."}
E.ids = {"q_side_elmina_gold_1","q_side_elmina_gold_2","q_side_elmina_gold_3"}
E.rows = {
	{id=E.ids[1],portId=E.portId,kind="choice",name="붉은 끈 두 매듭",amount=1,strand="history",
		summary="두 장부의 기록 순서부터 정하기",story="금 저울 옆에 같은 붉은 끈으로 묶인 거래 두 줄이 남았어요.",
		result="서로 다른 두 기록을 한 장에 포개지 않고 그대로 보존했어요. 이제 사금터에서 장부가 말하지 못하는 것을 확인합니다.",
		loreCardId="relic_gold_weights",rewardCoins=0,rewardFame=0,rewardXp=0,choices={
			{value="river_first",label="채집조의 기록부터 펼친다",result="사금 채집조의 기록부터 놓고, 장부의 거래 시각을 옆에 적었어요."},
			{value="weigh_first",label="계량인의 사본부터 펼친다",result="계량인의 사본부터 놓고, 채집조가 남긴 자루 표시를 옆에 적었어요."},
		}},
	{id=E.ids[2],portId=E.portId,kind="discover_card",name="모래와 추의 무게",amount=1,strand="history",
		storyAfter=E.ids[1],exploreSite=E.siteId,cardId=E.cardId,loreCardId=E.cardId,
		summary="엘미나 사금터에서 금 알갱이의 현지 산지를 확인하기",
		story="거래에 올라간 무게와 현장에서 확인한 표본은 다른 질문에 답해요.",
		result="엘미나 산지에 남은 증거를 확인했어요. 표본만으로 어느 거래가 중복됐는지는 판정하지 않았어요.",
		rewardCoins=0,rewardFame=0,rewardXp=0},
	{id=E.ids[3],portId=E.portId,kind="choice",name="서로의 빈칸",amount=1,strand="history",
		storyAfter=E.ids[2],loreCardId="relic_gold_weights",summary="누구의 어떤 기록을 남길지 정하기",
		story="금이 엘미나에서 왔다는 사실과 그날 누구에게 얼마가 갔는지는 다른 이야기예요.",
		result="두 사람의 기록과 확인할 수 없었던 내용을 장부에 함께 남겼어요.",
		rewardCoins=0,rewardFame=0,rewardXp=0,choices={
			{value="two_columns",label="두 기록을 장부에 나란히 적는다",result="채집조와 계량인의 기록을 나란히 두었어요. 증거 없는 중복 결론은 빈칸으로 남겼어요."},
			{value="two_copies",label="서로의 사본에 상대 기록을 덧붙인다",result="두 사람에게 사본 한 부씩 돌려주었어요. 서로의 날짜와 계량 기록이 양쪽 종이에 모두 남았어요."},
		}},
}

E.narrative = {
	[E.ids[1]]={
		opened={prose={
			"해 질 무렵 엘미나의 무게 재는 탁자는 빛보다 소리를 먼저 잃었다. 놋쇠 추가 나무판에 닿자, 낮 동안 그 소리를 들었던 두 사람이 동시에 고개를 들었다.",
			"채집조의 기록 담당자는 닳은 붉은 끈을 펴 놓았다. 계량인이 펼친 종이에도 같은 끈을 그린 표시가 두 줄 있었다. 하나를 지우면 오늘 거래는 정리되겠지만, 채집조는 밤새 두 번째 자루를 메고 걸었다고 했다.",
			"계량인은 누구한테도 두 번 돈을 준 적이 없다고 했다. 더 조용한 목소리로, 돈을 받은 사람이 누구인지는 적지 않았다고 덧붙였다. 손님이 줄을 서 있을 때 빈칸을 나중에 메울 생각이었다.",
			"채집조의 기록 담당자가 두 종이에서 손을 뗐다. 그가 바란 것은 외지 선장이 저울을 판정하는 일이 아니었다. 자기들이 어떤 순서로 보고 어떤 말을 했는지, 둘 다 들을 증인이 필요했다.",
		},lines={{speaker="채집조 기록 담당",text="이미 적힌 숫자부터 믿으면 내 이야기는 또 나중이 되겠지요. 어느 종이부터 펼칠 건가요?"}}},
		completed={prose={
			"먼저 펼친 장부에서 어느 줄도 긋지 않았다. 두 번째 장부는 첫 번째 바로 옆에 두었다. 한 종이를 다른 종이로 덮어 버리면 다시는 둘이 어디서 갈라졌는지 볼 수 없기 때문이다.",
			"붉은 끈은 자루를 가리키고, 저울추 아래의 표시는 잰 일을 가리켰다. 같은 표시가 보인다고 같은 일을 두 번 적었다고 할 수는 없었다.",
			"채집조 기록 담당자는 길 안내를 맡기로 했다. 거래의 양을 가려 달라는 말 대신, 먼저 어떤 금이 그 사금터의 기록이라 부를 만한지 직접 보아 달라고 했다.",
		},lines={{speaker="계량인",text="내 사본도 두고 갑니다. 돌아왔을 때 첫 줄이 그대로 있으면 좋겠어요."}}},
	},
	[E.ids[2]]={
		opened={prose={
			"사금터에 이르자 기록 담당자는 탁자에서 보던 종이보다 먼저 빈 천을 내밀었다. 바람이 불면 천 위의 모래가 먼저 움직였다. 남는 것이 있다고 해서 그것만 보라는 뜻은 아니었다.",
			"옆자리의 채집자는 작업 중에 쓴 자루와 해 질 무렵 장터에 보낸 자루를 구분했다. 두 자루를 묶은 줄이 같을 수 있다는 사실은, 장부에 그려진 매듭을 보는 것만으로는 알 수 없었다.",
			"이번 확인은 시장에서 이미 금을 사 본 경험과 다르다. 가져온 금만 보여 주고 이곳에서 나왔다고 할 순 없다. 사금터의 실제 관찰로 엘미나 현지의 표본임을 남기자.",
			"기록 담당자는 현장을 급히 나가려던 선장을 붙잡지 않았다. 대신 빈 천 한 쪽을 걷어 옆 사람이 앉을 자리를 만들었다. 오늘 기록에도 아직 이름 한 줄이 남아 있었다.",
		},lines={{speaker="사금 채집자",text="금인 줄 아는 것과 어디서 본 금인지 아는 건 다른 일이지요. 다음 사람에게는 둘 다 말해 줘요."}}},
		completed={prose={
			"가지고 돌아온 기록에는 금 알갱이를 본 곳이 적혀 있다. 어느 자루가 어느 사람 손에서 넘어갔는지는 적혀 있지 않다. 둘을 섞어 쓰면 종이는 그럴듯해지겠지만, 보지 못한 거래를 본 척하게 된다.",
			"사금터를 실제로 확인했으므로 이 증거는 엘미나 금의 정상 산지 기록에도 남는다. 교역소에서 살 때는 실제 재고와 다른 거래 조건을 확인해야 한다. 오늘 조사했다고 화물칸에 금이 생긴 것은 아니다.",
			"계량인은 기록을 한참 보다가 자신이 기다리던 답이 아니라며 웃었다. 그래도 그 종이를 치우진 않았다. 틀린 질문을 접어 두고 다른 질문을 쓸 자리가 생겼다고 말했다.",
		},lines={{speaker="채집조 기록 담당",text="오늘은 여기까지 확인했어요. 모르는 칸은 모른다고, 우리 둘 이름을 붙여 두죠."}}},
	},
	[E.ids[3]]={
		opened={prose={
			"처음엔 두 줄을 가르는 일이면 끝날 줄 알았다. 하지만 같은 금이라는 말로 금의 산지, 자루의 번호, 실제로 받은 몫을 한꺼번에 써 온 것도 문제였다.",
			"사금 채집조는 자기 기록이 계량인을 고발하는 종이로만 남는 것을 원치 않았다. 다음에 같은 일이 생겼을 때 다른 작업자도 어느 자루를 들고 왔는지 말할 수 있어야 했다.",
			"계량인은 장터 장부를 한 권으로 두는 편이 다음 거래에서 빠르다고 했다. 채집조 기록 담당자는 장부가 한 권뿐이면 닫는 사람이 내용을 결정하는 셈이라고 답했다.",
			"어느 형식이든 사금터에서 본 것만 사실로 쓰고, 증명하지 못한 거래는 그대로 표시할 수 있다. 마지막 선택은 누가 이 기록을 받아 다음 날 다시 펼칠 수 있을지에 관한 것이다.",
		},lines={{speaker="계량인",text="내가 쉬는 날에도 읽을 수 있어야겠지요. 내 기억에만 맡기지 맙시다."}}},
		completed={prose={
			"거래가 중복됐다고 판결하거나 아무 일도 없었다고 지우지 않았다. 하나의 기록으로 읽든 서로 사본을 가지든, 현장에서 확인한 사실과 아직 확인하지 못한 일이 구별되어 있다.",
			"채집조 기록 담당자는 종이를 다 접기 전에 계량인의 이름이 빠지지 않았는지 살폈다. 둘은 싸움에 이긴 쪽의 이름이 아니라, 다음 사람이 물을 수 있는 이름을 남겼다.",
			"이것은 한 탁자의 약속이다. 시장의 가격이나 도시의 법이 바뀐 것은 아니다. 다음 거래의 끈을 그릴 자리 옆에는 누가 어떻게 재었는지 쓸 칸이 먼저 생겼다.",
		},lines={{speaker="사금 채집자",text="앞으로도 끈은 붉은 걸 써요. 대신 내 이름이 어디 적혔는지 나한테도 보여 주세요."}}},
	},
}

function E.isQuest(id)
	return table.find(E.ids,id)~=nil
end

local function configured(D)
	local source=D.Sites.MarketSources and D.Sites.MarketSources[E.siteId]
	local port=D.Ports.Ports[E.portId]
	return source and port and table.find(port.produces,E.goodId)~=nil and source.portId==E.portId
		and source.marketSource and source.marketSource.goodId==E.goodId
		and table.find(source.marketSource.cardIds,E.cardId)~=nil and table.find(source.pool,E.cardId)~=nil
		and D.Cards.ById[E.cardId]~=nil
end

function E.sourceConfirmed(D,S,state)
	return configured(D) and S.Discovery and S.Discovery.marketSourceFor and S.Discovery.marketSourceLock
		and S.Discovery.marketSourceFor(E.portId,E.goodId)==D.Sites.MarketSources[E.siteId]
		and S.Discovery.marketSourceLock(state,E.portId,E.goodId)==nil or false
end

function E.blockReason(D,S,state,id)
	if not E.isQuest(id) then return nil end
	if not configured(D) or not D.PortEras.isOpen(E.portId,S.State.year(state)) then return "엘미나의 현장 기록이 아직 열리지 않았어요." end
	if state.portId~=E.portId then return "엘미나 교역소에서 이야기를 이어갈 수 있어요." end
	if id==E.ids[3] and not E.sourceConfirmed(D,S,state) then return "먼저 엘미나 사금터에서 산지 기록을 확인해 주세요." end
	return nil
end

-- Read-only: read the same authoritative Find/Survey and Quest gates that accept player input.
function E.project(D,S,state,view)
	if not configured(D) then return nil end
	local atPort=state.portId==E.portId
	local started=state.quests.done[E.ids[1]]==true
	if not started and (not atPort or not D.PortEras.isOpen(E.portId,S.State.year(state))) then return nil end
	local stages, nextAction = {},nil
	local previous=true
	for index,id in E.ids do
		local q=D.Quests.ById[id]
		if not q then return nil end
		local done=previous and state.quests.done[id]==true
		local visible=previous and not done and atPort and S.Quest.visible(state,q)
		local status=if done then "done" elseif visible and state.quests.active[id] then "active" elseif visible then "available" else "clue"
		local stage={id=id,status=status}
		table.insert(stages,stage)
		local picked=if done and q.choices then D.Quests.Kit.choice(state,q.choiceKey or id) else nil
		if picked then
			for _,option in q.choices do if option.value==picked then stage.picked=option.label; break end end
		end
		if visible then
			if index~=2 then
				local options={}
				for _,option in q.choices do table.insert(options,{value=option.value,label=option.label}) end
				nextAction={id=id,kind="choice",choices=options}
			elseif E.sourceConfirmed(D,S,state) then
				nextAction={id=id,kind="claim"}
			else
				for _,site in view.sites or {} do
					if site.id~=E.siteId or site.portId~=E.portId then continue end
					local survey=site.marketSurvey
					if survey and survey.observation==E.cardId then
						stage.blocked=survey.locked
						if not survey.locked then nextAction={id=id,kind="resurvey"} end
					elseif site.unlocked and table.find(site.observableCards or {},E.cardId) then
						nextAction={id=id,kind="field"}
					else stage.blocked=site.locked or "현재 이 현장의 산지 표본을 관찰할 수 없어요." end
					break
				end
			end
		end
		previous=done
	end
	return {stages=stages,nextAction=nextAction}
end

return E

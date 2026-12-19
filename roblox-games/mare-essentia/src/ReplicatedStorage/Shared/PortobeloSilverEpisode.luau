--!nonstrict
-- Fictional commercial episode. This desk records silver cargo; it is not an ore source.
local E={}
E.port="portobelo"
E.key="episode:portobelo_silver"
E.title="은 한 상자의 두 무게"
E.teaser="비가 그치자 은 상자 밑에서 인수표가 두 장 나왔다. 같은 봉인인데 한 장에는 일꾼들 이름이, 다른 한 장에는 무게가 적혀 있었다."
E.ledger="lang_ledger"
E.good="silver"
E.lead="q_portobelo_silver_wharf"
E.compare="q_portobelo_silver_ledger"
E.choose="q_portobelo_silver_decision"
E.archive="q_portobelo_silver_archive"
E.supply="q_portobelo_silver_supply"
E.choice="portobelo_silver_ending"

local lines={
	{
		id=E.lead, name="빗물에 번진 인수표", kind="choice", choiceKey="portobelo_silver_read", leadSource="포르토벨로 부두의 소문",
		summary="부두 서기 이네스가 건넨 두 장의 인수표를 읽는다.",
		story="비가 그치자 은 상자 밑에서 인수표가 두 장 나왔다. 젖은 종이를 펴던 부두 서기 이네스는 두 표의 봉인을 번갈아 가리켰다. 같은 봉인이었다. 하나에는 내일 일을 못 구하면 돛을 팔겠다는 사공 마테오의 이름이 있었고, 다른 하나에는 무게만 남았다.\n“오늘 해가 지기 전에 숫자 하나를 지우래요. 그러면 내일 누가 이 상자를 옮겼는지는 아무도 안 묻겠죠.”\n이네스가 말린 종이를 건넨다. 상자를 쫓기 전에, 두 표를 받아 적자.",
		result="이네스는 종이가 마를 때까지 모서리를 손으로 누르고 있었다. 선장은 두 장을 포개지 않고 각각 펼쳐, 다른 사람이 글씨를 이어 쓴 자리를 표시했다.",
		choices={{value="read",label="소문을 듣고 두 인수표 읽기",result="무게 한 줄과 사공 이름 한 줄을 따로 적었다."}},
	},
	{
		id=E.compare, name="상자째 잰 무게", kind="choice", choiceKey="portobelo_silver_ledger", after=E.lead, rewardCardId=E.ledger,
		summary="포르토벨로 하역 장부에서 상자째 잰 무게와 은만의 무게를 대조한다.",
		story="시장 창고 안에서 빈 상자가 저울에 먼저 올라왔다. 마테오는 장부에 새겨진 긁힌 획을 보여 주었다. 윗줄은 상자째 받은 무게이고, 아랫줄은 포장을 빼고 계산한 은의 무게였다. 서로 다른 숫자가 틀린 계산은 아니었다.\n“이 값으로 어느 광산인지 알 수 있어요?” 이네스가 물었다.\n“아니. 저울이 말해 준 건 얼마나 들어왔는지뿐이야.” 선장은 누가 무엇을 언제 적었는지 세 칸으로 나눴다. 잘못 붙은 고발과 밀린 품삯은 그때서야 서로 다른 문제가 되었다.",
		result="두 무게 옆에 각각 ‘상자 포함’과 ‘은만’을 적어 하역 장부에 남겼다. 광산 산지·은의 순도·원광석은 이 장부로 확인할 수 없다고 덧붙였다.",
		choices={{value="compare",label="두 무게를 구분해 장부에 적기",result="장부 기록을 정리했다. 광맥을 찾은 것은 아니다."}},
	},
	{
		id=E.choose, name="사본을 받을 사람", kind="choice", choiceKey=E.choice, after=E.compare,
		summary="이름을 보존할 서재 보고와, 실물 은을 내는 부두 결말 중 하나를 고른다.",
		story="상관장은 잔금을 다음 배가 올 때까지 늦추자고 했다. 마테오는 닳은 매듭만 만지작거렸다. 오늘 배에 빈손으로 돌아가면 배 삯부터 밀린다.\n이네스는 사본을 서재에 봉인해 두면 나중에 누가 무게를 고치더라도 증언을 지킬 수 있다고 했다. 선장이 실제 은 한 단위를 내서 인부에게 맡기는 길도 있다. 사정을 덮는 대가가 아니라, 품삯부터 메우겠다는 별도의 기록을 붙이는 일이다.",
		result="이네스는 고른 길 옆에 선장의 이름을 온전히 적었다. 지금 한 약속은 아직 실행한 일이 아니었다.",
		choices={
			{value="archive",label="서재에 사본을 봉인한다",result="서재에서 두 무게를 직접 대조해 사본을 봉인할 차례다. 화물을 내지 않는다."},
			{value="supply",label="내 화물에서 은 1개를 낸다",result="교역소의 실제 은을 구하거나 이미 실은 은을 납품한다. 선택만으로는 은이 지급되거나 차감되지 않는다."},
		},
	},
	{
		id=E.archive, name="이름을 남기는 장부", kind="choice", choiceKey="portobelo_silver_archive",
		after=E.choose, needChoice=E.choice.."=archive", speaker="서재 기록관",
		summary="포르토벨로 서재에서 두 인수표를 직접 대조하고 증언을 넣은 사본을 봉인한다.",
		story="기록관은 두 장을 겹치지 않고 각각 읽었다. 은의 숫자보다 먼저 사공의 이름을 소리 내어 불렀다. 마테오는 이야기 내내 가만히 앉아 있었다. 자기 이름이 증거로 쓰이는 것은 처음이라는 얼굴이었다.\n빈칸이 세 개 남았다. 선장은 상자째 무게, 은만의 무게, 짐을 넘긴 사람을 각자의 칸에 적었다. 확인하지 않은 산지는 비워 두었다.",
		result="기록관은 무게를 쓴 손과 인수한 사람이 다를 수 있다고 적었다. 사본에는 누가 상자를 옮겼는지 남았다. 이 현지 기록은 범용 학문 보고나 새 화물을 대신하지 않는다.",
		choices={{value="seal",label="두 무게를 각각 기록하고 사본 봉인",result="포장 포함과 제외를 구별했다. 서재에 증언 사본을 봉인했다."}},
	},
	{
		id=E.supply, name="한 단위의 품삯", kind="deliver", goodId=E.good,
		after=E.choose, needChoice=E.choice.."=supply", speaker="부두 서기 이네스",
		summary="포르토벨로에서 실제 소지한 은 1개를 품삯으로 낸다. 새 재고나 대금은 지급되지 않는다.",
		story="이네스는 새 장부의 맨 위에 ‘밀린 품삯’이라고 적었다. 처음의 은 상자와는 다른 줄이었다. 장부를 고쳐 숫자를 맞춘다 해도 어제 일한 사람이 없었던 일이 되지 않도록, 오늘 내는 것은 선장의 화물이어야 했다.",
		result="실제 은 한 단위가 화물에서 빠지고 품삯 장부에 새 인수표가 붙었다. 마테오는 집이 아니라 함께 짐을 들었던 두 사람을 먼저 찾아갔다. 새 광산이나 추가 재고가 생긴 것은 아니다.",
	},
}

local byId={}
for _,q in lines do
	q.portId,q.amount,q.strand=E.port,1,"history"
	q.routeName,q.loreCardId=E.title,E.ledger
	q.rewardCoins,q.rewardFame,q.rewardXp=0,0,0
	q.speaker=q.speaker or "부두 서기 이네스"
	q.loreText=q.result
	byId[q.id]=q
end
E.Quests,E.ById=lines,byId

-- The journal chooses exactly one ending, without predicting a missing choice.
function E.nodes(view)
	local selected=view.quests and view.quests.choices and view.quests.choices[E.choice]
	return {E.lead,E.compare,E.choose,
		if selected=="archive" then E.archive elseif selected=="supply" then E.supply else false}
end

-- The shared journal reads only the selected opened or completed act.
function E.scene(qId,status)
	local q=byId[qId]
	if not q then return nil end
	if status=="done" then return {prose={q.result},lines={}} end
	if status=="available" or status=="active" then return {prose=string.split(q.story,"\n"),lines={}} end
	return nil
end

-- Presentation only; the existing authenticated quest, book and trade handlers still decide.
function E.actions(qId, view)
	local q=byId[qId]
	if not q or not view.player or view.player.portId~=E.port then return {} end
	local current
	for _,key in {"available","active"} do
		for _,r in (view.quests and view.quests[key]) or {} do
			if r.id==qId then current=r;break end
		end
		if current then break end
	end
	if not current then return {} end
	if (current.progress or 0)>=q.amount then return {{kind="Claim",label="현지 기록 마무리"}} end
	if q.kind=="choice" then
		local out={}
		for _,pick in q.choices do table.insert(out,{kind="StoryChoose",value=pick.value,label=pick.label}) end
		return out
	elseif q.kind=="deliver" then
		for _,r in view.goods or {} do
			if r.id==E.good and (r.owned or 0)>=q.amount then return {{kind="TurnIn",label="내 은 1개 납품"}} end
		end
		return {{kind="Trade",label="교역소의 실제 은 재고 보기"}}
	end
	return {}
end

return E

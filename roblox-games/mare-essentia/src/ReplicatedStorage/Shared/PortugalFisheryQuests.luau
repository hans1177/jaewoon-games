--!strict
-- Fictional local episode. Native Journal checks the crossing; the existing fishing
-- service alone can add the optional landing annotation, and only on actual recall.
local Origin, Destination = "ponta_delgada", "funchal"
local First, Voyage, Last = "q_portugal_fishery_1", "q_portugal_fishery_2", "q_portugal_fishery_3"
local title = "바다에서 사라진 한 상자"
local definitions = {
	{ id=First, name="두 줄에 적힌 같은 상자", kind="choice", portId=Origin, amount=1,
		routeName=title, speaker="로자", choiceKey="azores_fish_questions",
		summary="퐁타델가다에서 로자의 부엌 기록과 선창 기록 중 먼저 대조할 것을 고른다.",
		story="분명 한 상자인데, 장부대로라면 시장으로도 갔고 일하던 사람들의 저녁에도 올랐다.",
		result="무엇을 먼저 확인할지 적었다. 장부의 다른 절반은 푼샬에 있다.",
		choices={
			{value="kitchen", label="부엌에 넘어간 몫부터 묻는다", result="먹은 몫을 누락하지 않도록 부엌 쪽 기록부터 대조하기로 했다."},
			{value="hold", label="선창의 무게표부터 대조한다", result="같은 무게표가 두 번 옮겨 적혔는지부터 확인하기로 했다."},
		}, rewardCoins=0, rewardFame=0, rewardXp=0 },
	{ id=Voyage, name="두 섬 사이에서 남는 몫", kind="starter_event", portId=Destination, amount=1, storyAfter=First,
		routeName=title, speaker="로자", loreCardId="relic_ship_log",
		summary="이야기 지도에서 퐁타델가다를 출발해 푼샬에 도착한다. 실제 조업은 선택이다.",
		story="빈 장부 한 장을 배에 올린다. 이번에는 사람이 먹을 몫과 내릴 화물을 서로 다른 줄에 적는다.",
		result="퐁타델가다에서 푼샬까지의 항해를 확인했다. 실제 그물 회수 기록이 있다면 항해 기록과 따로 남는다.",
		rewardCoins=0, rewardFame=0, rewardXp=0 },
	{ id=Last, name="빈칸에는 누구의 이름도 적지 않는다", kind="choice", portId=Destination, amount=1, storyAfter=Voyage,
		routeName=title, speaker="토마스", choiceKey="azores_fish_ledger",
		summary="푼샬의 토마스와 대조한 뒤, 어긋난 기록을 어떤 방식으로 남길지 결정한다.",
		story="토마스가 재촉한다. 장부를 오늘 내면 내일 상인들이 보고, 기다리면 양쪽 사람이 말을 보탤 수 있다.",
		result="목격한 것과 아직 확인하지 못한 것을 나눠 적었다. 누가 틀렸다고 단정하지 않았다.",
		choices={
			{value="separate", label="확인된 두 몫을 먼저 따로 공개한다", result="곧바로 볼 수 있게 두 몫을 나눠 냈다. 아직 다투는 옛 수치는 보류라고 표시했다."},
			{value="witness", label="양쪽 확인을 기다리는 초안으로 남긴다", result="두 사람을 같은 자리에 부르기로 했다. 그때까지 이 장부는 확정 숫자로 돌지 않는다."},
		}, rewardCoins=0, rewardFame=0, rewardXp=0 },
}
local narrative = {
	[First]={
		opened={prose={
			"퐁타델가다 아침 선창에선 빈 소쿠리가 비 맞은 지붕처럼 차례로 울렸다. 로자는 막 내려놓은 소쿠리 밑에서 젖은 계산 쪽지를 꺼냈다. 그녀가 손톱으로 짚은 숫자는 어제 장부의 마지막 생선 상자와 같았다.",
			"한쪽에는 시장 몫이라고 적혀 있었다. 다른 쪽에는 파도가 높아 출항이 미뤄진 날, 선원들에게 건넨 저녁이라고 했다. 한 줄을 지우면 두 장은 곧 맞아떨어지겠지만, 어느 쪽을 지우든 무언가를 받아야 할 사람이 거짓말쟁이가 된다.",
			"푼샬의 기록 담당자 토마스가 보낸 봉투에는 추궁도 변명도 없었다. 그가 적은 말은 한 줄이었다. ‘무게가 같은 두 상자인지, 누구도 세지 않은 한 상자인지 알려 주십시오.’ 로자는 네게 어느 쪽에 먼저 귀를 기울일지 물었다.",
		}, lines={{speaker="로자",text="내 말이라서 먼저 믿을 필요는 없어. 다만 밥으로 나간 몫은 빈 상자로 돌아오니까, 보기에도 쉽게 없던 일이 되더라."}}},
		completed={prose={
			"네가 맨 먼저 확인하고 싶은 줄을 짚자, 로자는 두 종이를 포개려다 그만두었다. 하나를 위에 두면 밑에 있는 글씨가 아예 보이지 않았다. 그녀는 대신 나란히 묶을 수 있게 끈을 길게 풀었다.",
			"누가 상자를 가져갔는지 단정할 수 있는 증거는 아직 없다. 그래도 퐁타델가다에서 어디까지 알고 있는지는 분명해졌다. 푼샬로 가져갈 종이에는 찾고 싶은 답이 아니라, 먼저 물을 질문이 적혔다.",
			"로자는 선창 계단 아랫단에 종이를 올려놓고 네가 챙길 때까지 기다렸다. 마지막에 하나를 덧붙였다. 이번 항해에 어군을 만나지 않아도 앞선 사람의 빚이 생기는 건 아니었다.",
		}, lines={{speaker="로자",text="빈손이면 빈손이라고 적어. 빈칸이 부끄러워 아무것이나 채우는 순간부터 이 장부가 이렇게 된 거야."}}},
	},
	[Voyage]={
		opened={prose={
			"푼샬까지 갈 빈 종이에는 처음부터 두 줄이 있다. 선상에서 쓸 몫, 육지에 내릴 몫. 둘 다 같은 바다를 지나지만, 배에서 먹은 생선이 도착한 상자 속에 있을 수는 없다.",
			"수산업이 열린 퐁타델가다에서 직접 조업으로 나가면, 물 위 흔적을 따라가 발견한 어군에 들어갈지 네가 고른다. 흔적이 보이지 않거나 그냥 지나가기로 했다면 그대로 푼샬로 건너면 된다. 로자가 부탁한 일은 상자를 가득 채우는 게 아니라 두 칸을 섞지 않는 것이다.",
			"조업을 골랐다면 그물을 던진 때가 아니라 실제로 회수한 뒤 기록한다. 배에 모자란 보급품이 있다면 선원 몫으로 쓸 수 있고, 화물칸에 자리가 있다면 교역용 생선으로 따로 실을 수 있다.",
		}, lines={{speaker="로자",text="배에서 쓰기로 했으면 시장에 올릴 무게는 아니야. 두 줄 가운데 어느 쪽을 택했는지, 그건 네가 제일 잘 알지."}}},
		completed={prose={
			"푼샬의 부두에서 토마스가 물었다. ‘오늘의 항해와 지난 상자의 행방 중 먼저 확인할 것은 뭡니까?’ 너는 방금 도착한 항해 기록부터 펼쳤다. 그 기록에 어제 배의 숫자를 옮겨 적지는 않았다.",
			"확인할 수 있는 일은 각자 알맞은 줄에 놓였다. 퐁타델가다에서 출발해 이 부두까지 온 사실은 지금 이 장부에 들어간다. 그물을 실제로 회수해 쓴 것이 있다면, 항해 자체와 다른 기록이다. 관찰하지 못한 것은 값을 매기지 않는다.",
			"한 차례의 항해로 지난 상자의 주인을 밝혀낸 것은 아니다. 다만 토마스가 두 칸 위에 새 제목을 쓰는 손에 망설임이 없어졌다. 틀린 숫자를 찾아가는 일보다, 아직 모르는 숫자를 그대로 둘 자리를 마련하는 일이 먼저였다.",
		}, lines={{speaker="토마스",text="여기까지 왔다는 사실에까지 생선 무게를 적으려고 했네요. 둘은 전혀 다른 기록인데."}}},
	},
	[Last]={
		opened={prose={
			"푼샬의 시장 문이 닫힐 시간이 다가오자 누군가 덧문의 걸쇠를 시험했다. 토마스는 마른 책상 위에 옛 두 장과 새 한 장을 펼쳤다. 무엇을 보았는지는 적을 수 있다. 누구의 이름으로 지난 한 상자를 정산할지는 아직 다른 문제다.",
			"당장 확인된 두 몫을 나눠 알리면 다음 장사를 준비하는 사람은 새 장부를 쓸 수 있다. 하지만 사람들이 문서의 첫 줄만 읽고 옛 기록까지 판결났다고 받아들일 수도 있다. 기다리면 당사자 앞에서 말이 엇갈리는 지점을 들을 수 있지만, 시장은 내일도 열린다.",
			"토마스가 종이 끝을 눌렀다. 그는 자신의 서명만 먼저 해 두지 않았다. 어느 방식으로 남기든, 모르는 답을 적어 누구 탓으로 돌리지는 말자는 약속만 같은 자리에 있었다.",
		}, lines={{speaker="토마스",text="이름을 쓰지 않는다고 외면하는 건 아닙니다. 누구를 먼저 만나야 하는지, 아니면 지금 어디까지 말할 수 있는지 고르는 거죠."}}},
		completed={prose={
			"토마스는 네가 정한 방식을 마지막 줄 아래에 덧붙였다. 지나간 상자의 주인을 찾아냈다고 쓰지는 않았다. 오늘 확인한 것과 다음에 다시 물을 것을 다른 여백에 남겼다.",
			"시장 걸쇠가 닫히는 소리가 났다. 계산 쪽지는 아직 젖은 자국이 남아 있었고, 그 위에 올린 새 종이는 깨끗했다. 토마스는 둘 다 보관했다. 새 기록을 남기려면 오래된 기록을 지워야 한다고, 그는 더는 생각하지 않았다.",
			"로자에게 갈 답장에도 액수 대신 같은 지워지지 않은 두 줄을 넣었다. 언젠가 두 사람이 한 책상에 앉으면, 누가 잃어버린 한 상자를 찾았다고 자랑하기보다 어떤 기록을 두 번 읽었는지 먼저 말할 수 있을 것이다.",
		}, lines={{speaker="토마스",text="오늘 끝난 것은 셈이 아니라, 모르는 것을 아는 척하던 일이겠죠."}}},
	},
}
local ids={ [First]=true, [Voyage]=true, [Last]=true }
local function contains(id: unknown): boolean
	return type(id) == "string" and ids[id] == true
end
return table.freeze({
	Key="portugal-fishery-ledger", Title=title, Origin=Origin, Destination=Destination,
	First=First, Voyage=Voyage, Last=Last, LandingKey="azores_fish_landing",
	Quests=definitions, Narrative=narrative, contains=contains,
})

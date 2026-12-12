--!nonstrict
-- 동아시아의 독립 이야기 두 편. 기존 정본 사이트·상품·배틀 카드만 참조한다.
-- 부산: 국립중앙도서관 『춘향전』 이본의 신분과 약속 모티프(남원 이야기를 부산에 옮기지 않는다).
-- https://www.nl.go.kr/NL/search/printAbsPop.do?contentKey=1160148&offerDbcode1s=AH1
-- 고려 청자: 국립중앙박물관 https://www.museum.go.kr/MUSEUM/contents/M0502000000.do?relicId=492&schM=view&searchId=search
-- 중국: 정화의 항해는 당대 재연이 아니라 이미 남은 옛 기록을 비교하는 이야기다.
-- https://collections.si.edu/search/detail/edanmdm%3Asiris_sil_843382?print=yes
return {
	{
		key = "east_asia_joseon_fan", story = "Joseon Fan Promise", region = "east_asia", nation = "korea",
		port = "busan", relay = "busan", groundPort = "busan", site = "busan_waegwan", observation = "relic_fan",
		good = "silk", qty = 2, steps = { "Cargo", "Ground", "Choice" },
		leader = "yisunsin", reward = "ea_11", name = "조선 · 부채에 남은 약속",
		opening = "부산 왜관의 비단 장사 연옥은 푸른 청자에 늦은 저녁의 빛이 비치기를 기다렸다. 배 일을 배우러 떠날 서린은 배웅 때 부채를 돌려주겠다고 했으나, 글을 쓴 것은 서린 혼자였다. 비단 두 필을 인계하고 연옥이 끝내 꺼내지 못한 말을 들어 보자.",
		Cargo = "비단 두 필을 내리자 연옥이 비워 둔 짐표를 보여 주었다. 집안에서는 결정을 칸 하나에 적어 두었지만, 연옥은 이름을 넣지 않았다. 왜관 마루에 두고 간 부채를 찾아보자.",
		Ground = "부채살 사이에는 두 사람이 서로의 이름만 적어 둔 종이가 있었다. 다른 손으로 쓰인 약속 날짜는 아직 비어 있었다. 청자 옆으로 돌아가 연옥에게 종이를 건네고, 서린에게 전할 말을 정하자.",
		Choice = "연옥은 청자 옆에서 종이를 펼쳐 놓았다. ‘함께 돌아갈 날짜는 정할 수 없지요. 그래도 오늘 우리가 정할 일은 있겠지요?’",
		choiceEventId = "story_busan_fan_promise", choicePorts = { "busan", "busan" },
		decision = {
			id = "story_busan_fan_promise", cardRouteChoice = true, portId = "busan", title = "부채에 남은 약속", art = "harbor", npc = "연옥",
			lines = {
				"연옥은 푸른 청자 옆에서 부채를 펴고, 두 사람의 이름 아래 남은 빈칸을 짚었다.",
				"서린이 바다로 나가면 돌아오는 날은 정할 수 없었다. 연옥은 기다리겠다고 하거나 기다려 달라고 하는 사람이 생기지 않았으면 했다.",
				"연옥은 종이를 밀어 놓았다. ‘오늘 여기서 우리 이름으로 한 줄을 쓸까요, 날짜는 비워 두고 각자 할 일을 먼저 끝낼까요?’",
			},
			choices = {
				{ text = "두 사람이 함께 고른 한 줄을 적는다", effect = {}, result = "연옥이 먼저 붓을 들고 서린도 같은 줄에 이름을 적었다. 두 사람은 돌아오는 날 자신이 다시 고를 수 있도록 빈칸을 남겼다. 청자는 그 종이가 마를 때까지 바람을 막아 주었다." },
				{ text = "날짜를 비워 둔 채 부채를 돌려준다", effect = {}, result = "서린은 날짜 없는 부채를 받아 떠나는 배에 올랐다. 연옥은 자신의 가게로 돌아와 다음 장을 폈다. 기다림을 약속하지 않았기에, 다음 만남은 두 사람이 다시 고를 일이 되었다." },
			},
		},
		ending = "부산 부두에 저녁 종이 울렸다. 청자는 창고의 빛을 고스란히 담고 있었다. 선장은 두 사람이 스스로 고른 오늘의 말을 그릇 곁 장부에 남겼다.",
	},
	{
		key = "east_asia_china_zheng_ledger", story = "Zheng He Harbor Ledger", region = "east_asia", nation = "china",
		port = "shanghai", relay = "amoy", groundPort = "amoy", site = "amoy_harbor", observation = "geo_south_china_sea",
		good = "cotton", qty = 2, steps = { "Voyage", "Cargo", "Ground" },
		leader = "qinshi", reward = "ea_32", name = "중국 · 바다를 두 번 그린 장부",
		opening = "상하이 부두의 필경사는 한 장에 두 항로를 그려 놓고도 같은 배의 기록이라 적었다. 정화 함대의 옛 기항지를 오늘 샤먼으로 가는 면포 배의 인수표에 옮겨 적어 버린 것이다. 먼저 면포를 실을 배의 실제 항로를 따라 샤먼으로 가자.",
		Voyage = "상하이에서 샤먼으로 향한 배가 항구에 닿았다. 선장은 이번 항차에서 실제 지나온 길을 별도 종이에 그려 두었다. 이제 면포 두 필을 인계하고 오늘의 하역표를 받을 차례다.",
		Cargo = "샤먼에서 면포 두 필을 넘기자 창고지기가 오늘 날짜와 창고 위치를 찍었다. 오래된 사본의 점과 지금 인수표의 점은 다른 곳에 찍혀 있었다. 샤먼 항구를 직접 조사해 남중국해 해안의 위치와 대조하자.",
		Ground = "샤먼에서 확인한 남중국해 연안의 기록을 펴니 두 항로가 같은 목적일 수 없었다. 한쪽은 예전 대원정의 기항 기록, 다른 쪽은 이번 면포 운송의 작업표였다. 어느 쪽에도 없던 경유지는 기록에서 빼기로 했다.",
		ending = "필경사는 샤먼의 하역표를 오늘 날짜가 적힌 장에 붙였다. 정화의 이름은 대원정의 옛 기록으로 돌려놓았다. 잉크는 같았지만, 한 배가 두 시대를 항해한 것처럼 보이던 오류는 이제 사라졌다.",
	},
}

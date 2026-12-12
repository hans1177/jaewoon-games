--!strict
-- Original fictional stories; gameplay uses only canonical ports, sites and existing native rewards.
-- Natural-historical context (not a transcription or alternate-world claim):
-- Smithsonian NMAI, Inka khipu: https://americanindian.si.edu/exhibitions/infinityofnations/andes/143866.html
-- UNESCO, Qhapaq Ñan, Andean Road System: https://whc.unesco.org/en/list/1459/
-- "andes_route" is a real field expedition reached from the existing Buenos Aires port.
-- It is not the Pacific survey at Callao or Valparaíso; no new sites or antiquities are manufactured.
return {
	{
		key = "peru_the_nineteenth_name", story = "Peru: The Nineteenth Name", branchCargo = true,
		region = "new_world", port = "callao", relay = "buenos_aires", groundPort = "buenos_aires",
		site = "andes_route", observation = "am_inca_quipu",
		good = "cloth", qty = 2, leader = "pachacuti", reward = "nw_13",
		name = "열아홉 번째 이름", difficulty = 3,
		steps = { "Voyage", "Ground", "Choice", "Cargo" },
		summary = "동생이 지워진 종이와 매듭을 대조한다. 증거를 누구에게 남길지에 따라 마지막 기록처가 달라진다.",
		opening = "카야오의 새벽, 루시아 키스페는 저울 위에 동생의 물 묻은 작업패를 놓았다. “일꾼마다 자루 하나를 맡았어요. 자루는 열아홉인데 돌아온 일꾼은 열여덟. 그런데 종이에는 처음부터 열여덟을 보냈다고 쓰여 있어요.” 창고 주인이 동생 이름을 못 본 척하자 루시아는 그 자리에서 일을 그만둔다. 빈 작업패 하나를 당신 쪽으로 민다. “끈을 찾아요. 이름은 제가 지킬 테니.”",
		Voyage = "카야오에서 출항해 부에노스아이레스의 안데스 원정에 닿는다. 돌아온 일꾼의 진술이 적힌 종이를 챙긴다.",
		Ground = "부에노스아이레스에서 안데스 횡단 현장에 들어가 실제 키푸를 기록하고 귀환한다. 묶음의 수와 각 증언을 대조한다.",
		Choice = "현장 귀환 후 루시아와 기록을 펼친다. 카야오에 공개할지, 과야킬의 귀환 연락망에 맡길지 정한다.",
		Cargo = "선택한 항구에 천 2개를 실제 납품한다. 공개용 기록 꾸러미 또는 친족에게만 전달할 봉인을 만든다.",
		choiceEventId = "ev_peru_the_nineteenth_name",
		choicePorts = { "callao", "guayaquil" },
		choiceAfter = {
			"카야오의 창고 문에 열아홉 번째 이름이 붙었다. 창고는 누락한 품삯을 내놓았다. 루시아는 동생의 몫을 받되 빈 의자는 치우지 않았다. 공개 기록에는 여전히 돌아오지 않았다는 한 줄이 남았다.",
			"과야킬에서 천으로 감싼 기록은 귀환 연락망을 도는 가족들의 손에만 넘어갔다. 창고의 장부는 그대로였다. 대신 어느 낯선 친족이 작업패 뒷면의 흠집을 알아보고, 북쪽 마을에서 그를 보았다고 알려왔다. 루시아는 임금 대신 주소를 들고 떠난다.",
		},
		decision = {
			id = "ev_peru_the_nineteenth_name", cardRouteChoice = true, portId = "buenos_aires",
			title = "한 줄을 어디에 남길까?", npc = "루시아 키스페", art = "chart_south_america",
			lines = {
				"안데스에서 돌아온 루시아가 서로 다른 매듭을 한 자리에 놓는다.",
				"“이 끈이 귀환 명부라는 건 증명하지 못했어요. 다만 동생 이름을 지운 종이는 내가 봤어요.”",
				"“시청에 내면 품삯은 되찾겠지만, 말해 준 사람들의 이름도 드러나요. 가족들 손에만 맡기면 당장은 아무도 책임지지 않겠죠.”",
			},
			choices = {
				{ text = "카야오에 증거를 공개한다", result = "루시아가 창고 주인의 봉인 옆에 자기 이름을 쓴다. 다음 일은 카야오에서 기록을 감쌀 천 두 개를 납품하는 것이다.", effect = {} },
				{ text = "과야킬의 귀환 연락망에 맡긴다", result = "루시아는 진술자의 이름을 따로 말아 숨긴다. 다음 일은 과야킬에서 꾸러미를 봉할 천 두 개를 납품하는 것이다.", effect = {} },
			},
		},
		ending = "루시아는 어떤 기록을 남겼는지, 어떤 이름을 끝까지 지켰는지 마지막 장에 적었다.",
	},
	{
		key = "chile_the_bell_that_waited", story = "Chile: The Bell That Waited",
		region = "new_world", port = "valparaiso", relay = "buenos_aires", groundPort = "buenos_aires",
		site = "andes_route", observation = "geo_andes",
		good = "wool", qty = 2, leader = "pachacuti", reward = "nw_32",
		name = "두 번째 종은 울리지 않았다", difficulty = 4,
		steps = { "Voyage", "Ground", "Choice", "Duel" },
		summary = "끊어진 전령길을 지금 닫을지 다시 이을지 고른다. 다른 항구 지도판에서 선택을 입증해야 한다.",
		opening = "발파라이소 게시판에서 마부 아나 로하스가 종 두 개를 떼어낸다. 한 번 울리면 첫 역참 출발, 두 번째면 다음 역참 인계다. 사흘째 두 번째 소리가 없다. 조합장은 새 마부를 내보내라고 하지만 아나는 아버지의 빈 안장을 조합장 앞에 끌어다 놓는다. “이걸 타고 먼저 올라가겠다면, 남은 사람도 보내죠.” 아무도 고삐를 잡지 않는다.",
		Voyage = "발파라이소에서 부에노스아이레스로 가 안데스 원정 안내인을 만난다. 전령이 마지막으로 신호를 받은 구간을 확인한다.",
		Ground = "부에노스아이레스에서 출발하는 실제 안데스 횡단을 끝낸다. 현장에서 안데스의 고개와 대체 통로 방향을 기록하고 귀환한다.",
		Choice = "조사 뒤 아나에게 결과를 건넨다. 아래 포구에서 길을 닫아 사람부터 지킬지, 북쪽 역참과 낮은 구간을 이어 다시 열지 결정한다.",
		Duel = "선택한 항구의 지도판 대결에서 경로를 검증한다. 실제 대결 승리로 조합 또는 북쪽 역참단의 동의를 얻는다.",
		choiceEventId = "ev_chile_the_bell_that_waited",
		choicePorts = { "valparaiso", "callao" },
		choiceAfter = {
			"발파라이소 조합은 증명된 대피로에 인부를 보냈다. 높은 고개를 닫아 석 달치 수수료를 잃었지만, 밤마다 사람이 들어가던 줄은 끊겼다. 아나는 첫 번째 종을 포구 입구에 달았다. 이제 그 소리는 출발이 아니라 귀환을 알린다.",
			"카야오의 역참단은 낮은 길의 짧은 인계안에 동의했다. 아나는 아버지의 흔적을 더 찾는 대신 다음 전령들의 교대표를 썼다. 며칠 뒤 아래 마을에 첫 소포가 도착했다. 새 종을 달지 않고, 받은 사람이 다음 사람의 손에 직접 건넸다.",
		},
		decision = {
			id = "ev_chile_the_bell_that_waited", cardRouteChoice = true, portId = "buenos_aires",
			title = "고개를 닫을 권리", npc = "아나 로하스", art = "chart_south_america",
			lines = {
				"아나는 지도 위 높은 통로에 끊어진 고삐를 놓는다. “여기부터 흔적을 놓쳤어요.”",
				"“발파라이소에 돌아가 닫는 길을 입증하면 남은 사람을 뺄 수 있어요. 대신 아래 마을에 약이 늦겠죠.”",
				"“카야오의 전령들을 설득하면 낮은 길을 나눠 달릴 수 있어요. 그 경우 아버지 쪽으로는 더 아무도 돌아가지 못해요.”",
			},
			choices = {
				{ text = "발파라이소에서 높은 길을 닫는다", result = "아나는 높은 구간을 검은 선으로 긋고 대피 지점을 표시한다. 발파라이소 지도판에서 기존 길을 닫을 근거를 증명한다.", effect = {} },
				{ text = "카야오에서 새 인계망을 잇는다", result = "아나는 아버지의 이름 대신 새 전령이 쉴 역참 세 곳을 표시한다. 카야오 지도판에서 이 교대안을 증명한다.", effect = {} },
			},
		},
		ending = "아나는 자기 이름 없는 새 교대표를 남겼다. 그다음 사람이 고쳐 쓸 자리를 비워 둔다.",
	},
}

--!nonstrict
-- Individual early journal passages. Original scene/quest text is supplied by the existing authoritative path.
-- Pure presentation: no stores, remotes, new quests, accepted/claimed state or rewards.
local E={}
local companion={
	h_portugal={"이네스","빗물로 지워진 마지막 계류선 이름을 다시 읽고 싶어요.","견본의 인수 표시가 아버지 일지와 닮았어요. 날짜와 배 이름을 먼저 확인해요.","누명은 풀렸지만 마지막 항구는 여전히 몰라요. 그 빈칸은 남겨 둘게요.","새 장에는 제 이름으로 항구를 적겠습니다.","아버지의 길을 그대로 따라가기보다 제가 갈 곳을 기록할래요.","아버지의 일지와 제 방문 기록을 나란히 두었어요."},
	h_japan={"하루카","책에는 이름이 있지만 젖은 잎은 다른 모양이에요.","칠기를 한 개 구해 표본을 물에서 지킬 수 있게 해 주세요.","말린 잎과 빈 이름표를 칠기 안에 같이 묶었어요.","이제 모르는 식물도 함께 기록하고 싶어요.","낯선 식물을 배우면서 확실하지 않은 특징은 따로 적겠어요.","책에 모르는 부분을 적어도 되는 거였군요."},
	h_swahili={"아민","두 선장이 같은 바람 이름으로 서로 다른 말을 했소.","맹그로브 물길에서 방향과 계절을 관찰해 보세.","두 이름을 지우지 않았소. 쓰인 계절과 방향을 함께 적었지.","다른 항구에서 돛을 거두는 때도 기록하고 싶소.","실제 방문 기록으로 우리 바람 지도를 보완해 보세.","스승의 길 밖에도 배울 길이 있다는 걸 알았소."},
	h_ottoman={"레일라","빈 저울도 기울어져요. 가게를 다시 열고 싶습니다.","철 두 개로 기울어진 저울대부터 제대로 고치겠습니다.","빈 두 그릇이 같은 높이에서 멈췄어요.","다른 항구에서 향신료를 가져와 제 손으로 저울을 달겠어요.","우리 가게의 후추 납품 기록을 제 이름으로 남기고 싶습니다.","가게 문을 닫은 날도 숨기지 않고 새 장부를 쓰겠어요."},
	h_malabar={"라마","같은 후추 자루인데 농부가 받는 값과 시장 값은 달라요.","후추밭과 수확 기록에서 자루에 남은 표식을 확인해 주세요.","누가 기른 후추인지 자루에 적었어요.","암스테르담까지 이 표식이 지워지지 않는지 보고 싶어요.","후추를 직접 납품하고 농가의 이름도 장부에 남겨 주세요.","모든 거래가 공정해진 것은 아니지만 다음 흥정에서는 물을 것이 생겼어요."},
	h_new_spain={"페르난도","상자의 도장은 남았지만 마을 사람들의 이름이 비었소.","베라크루스에서 은 한 단위를 떼어 공개 장부와 대조해 보시오.","은의 무게는 같았소. 이번 줄에는 마을 이름도 남겼소.","세비야에 도착하면 이 장부를 보여 주고 싶소.","은을 납품하되 이름까지 사라지지 않게 해 주시오.","빚이 모두 사라진 건 아니오. 그래도 다음 거래에서 몫을 묻겠소."},
}
local scholar={
	["antwerp-words"]={"견습 서기","같은 거래인데 두 수량이 왜 다르죠? 먼저 어떤 단위를 비교할까요?","장부 번호와 묶음 안의 장수를 확인했습니다.","원본 두 장의 단위는 같은 칸에 쓰면 안 되겠습니다.","장부 번호와 단위를 따로 적었습니다.","단위를 함께 표시하되 원래 거래 조건은 바꾸지 않겠습니다.","서로 다른 단위로 기록한 두 영수증 모두 남겼습니다."},
	["lisbon-sea-law"]={"서기","지도에 경계가 있어도 화물 손실 책임까지 정하는 걸까요?","조약 사본과 법전이 다루는 일이 다르다는 걸 확인했소.","국경, 항구 관습, 거래 계약을 구별해 봅시다.","법전의 실제 거래 기록과 조약의 경계를 각각 표시했소.","다른 항구 사례도 따로 적어 검토하겠소.","두 서류가 서로 다른 봉인을 받았소. 정치적 경계가 현지 권리를 정하지는 않소."},
	["venice-rite"]={"필경사","전례문에는 적힌 순서가 있는데 주민이 기억한 종소리와 달라요.","직접 본 종소리와 입장, 낭독의 순서를 따로 표시했습니다.","전례문과 주민이 실제로 참여한 모습을 한데 섞지 않겠어요.","정해진 문구와 실제 참여 모습을 다른 잉크로 적었습니다.","다른 공동체 문서를 대조해도 같은 몸짓의 뜻을 단정하지 않겠습니다.","본 것과 전해 들은 내용을 나누어 적었습니다."},
	["london-assembly"]={"기록 담당자","통지를 전한 사람과 결정을 내린 기관은 같은 걸까요?","의결 문건과 전달 통지에 다른 줄을 그었어요.","서명이 다르면 어떤 기관의 권한인지 확인해야 합니다.","결정한 기관과 전달한 기관을 나누어 기록했습니다.","세금이 내려갈 거라고 약속하기보다 이의 제기할 곳을 찾읍시다.","창고 주인은 두 문서를 들고 돌아갔어요. 전달권과 결정권을 나누어 남겼습니다."},
	["seville-festival"]={"인쇄공","두 집의 후렴이 다르니 어느 하나만 책에 실으면 될까요?","두 노래는 각각 누가 어디에서 불렀는지 적었습니다.","같은 축제를 누구에게서 배웠는지도 물어보겠습니다.","옛 필사본과 광장의 두 후렴을 나란히 기록했어요.","다른 항구의 노래를 틀린 판본이라 단정하지 않겠습니다.","어느 쪽도 지우지 않았어요. 두 후렴을 각각의 이름과 함께 남겼습니다."},
}

local independent={
	q_side_korea_2={"왜관 필사자","혼자 갯벌에 들어가기는 두렵소. 두루미가 내려서는 돌을 먼저 확인해 줍시다.","두루미가 부채의 돌 쪽에 섰지만 다른 길은 여전히 물 아래요. 펼치는 순서를 다시 봅시다."},
	q_side_korea_3={"왜관 필사자","가마우지가 머무는 물과 두루미가 딛는 자리를 비교하시오.","부채를 반만 펼치니 어머니가 아이를 업고 쉬어 가던 길이 보였소. 돌에 표시를 남기겠소."},
	q_side_japan_1={"목판공","같은 지명이 거꾸로 찍혔소. 판과 종이를 나란히 보시오.","판이 거꾸로인 건 인쇄 과정이오. 문제는 서로 다른 두 곳이 같은 이름을 쓴다는 것이었소."},
	q_side_japan_2={"광부","이 돌이 우리 마을에서 나왔소. 은이 없다고 지도에서 빼는 건 옳지 않지.","은이 안 난다고 우리가 인쇄비까지 안 낸 줄 아쇼? 우리 마을도 표에 적어 주시오."},
	q_side_japan_3={"광부","두 마을에서 나온 은과 구리의 표식을 나눠 볼 수 있겠소?","새 지도에는 두 이름이 모두 남았소. 이제 길을 묻지 않고 두 곳을 찾아갈 수 있겠군."},
	q_side_malabar_1={"길드 상인","저울추가 깨졌소. 붉은 돌 두 개의 결부터 비교합시다.","색이 같다고 같은 돌이라는 보장은 없소. 무게를 잰 사람의 이름부터 적읍시다."},
	q_side_malabar_2={"후추 농부","우리 자루는 반얀나무 그늘에서 먼저 달았소. 밭과 계량 자리도 살펴보시오.","시장 저울뿐 아니라 그늘의 첫 기록도 증거로 남겨 주시오."},
	q_side_malabar_3={"후추 농부","밭에서 잰 값과 말린 뒤의 값이 달라지는 이유를 직접 봐 주시오.","두 무게를 따로 적었소. 장부에 이제 우리 이름도 쓰겠소."},
	q_side_swahili_2={"스톤 타운 장인","마당에서 정향을 말릴 때 냄새가 돌아오오. 그 시간을 확인해 보시오.","그때를 맞춰 문을 열어 두고 어릴 적 친구에게 쪽지를 보내겠소."},
	q_side_swahili_3={"스톤 타운 장인","옛 놀이 끝자리였던 맹그로브 물길에서 밀물이 닿는 때를 적어 보시오.","누가 문을 두드렸는지는 아직 모르오. 다음 손님이 오면 이 작은 자리에 앉히리다."},
	q_side_new_spain_2={"광산 감독","장부마다 물이 사라진 날짜가 다르오. 석공의 달력을 조사해 주시오.","다른 표기라고 그날이 없었던 것은 아니었군. 동생이 쓰던 날짜를 내가 몰랐소."},
	q_side_new_spain_3={"광산 감독","검은 돌을 가져가기 전에 어디서 왔는지 알아봅시다.","동생 이름을 지우지 않고 내 이름을 옆에 적겠소. 아이들의 말도 혼내지 않으리다."},
	q_side_dejima_interpreter_1={"치요","두 인수표가 같은 짐인데 다른 이름을 불러요. 창고와 문서가 오간 자리를 봐 주세요.","창고의 수령인과 신고 화주가 달랐어요. 서류보다 구리 자체를 함께 살펴보죠."},
	q_side_dejima_interpreter_2={"치요","한 표식이 두 방향으로 적혀 있어요. 구리 묶음의 실제 표식을 대조해 주세요.","제가 판에서 본 모양을 그대로 옮겼군요. 도장을 바꾼 증거는 아직 없습니다."},
	q_side_dejima_interpreter_3={"치요","찍기 전과 찍은 뒤 왼쪽·오른쪽을 확인하고 다음 필사공에게 이유를 남기고 싶어요.","받은 사람과 신고한 사람을 따로 써 둡니다. 제가 거꾸로 본 이유도 이름과 함께 적을게요."},
}

local function packet(passage,speaker,line,caption)
	if type(passage)~="string" or passage=="" or not line then return nil end
	return {prose=if passage==line then {} else {passage},lines={{speaker=speaker,text=line}},
		visual={painting="CardArt/event_chart_world",caption=caption}}
end

function E.companion(id,index,complete,passage,title)
	local d=companion[id]
	if not d then return nil end
	-- Do not show the boarded dialogue until the server's joined status is true.
	local line=if index==1 then d[2] elseif index==2 then (if complete then d[4] else d[3])
		elseif index==3 then (if complete then d[5] else nil)
		elseif index==4 then (if complete then d[7] else d[6]) else nil
	return packet(passage,d[1],line,title)
end
function E.scholar(id,index,complete,passage,title)
	local d=scholar[id]
	if not d or index<1 or index>3 then return nil end
	return packet(passage,d[1],d[index*2+(if complete then 1 else 0)],title)
end
function E.quest(q,complete,passage)
	if not q then return nil end
	local authored=independent[q.id]
	if authored then return packet(passage,authored[1],authored[if complete then 3 else 2],q.name) end
	if q.starterGiver and q.speaker and q.line and q.result then
		-- The real quest giver's own authored opening and result lines are already in Quests.
		return packet(passage,q.speaker,if complete then q.result else q.line,q.name)
	end
	local join=string.match(q.id,"^q_join_(h_[%w_]+)$")
	local companionId=string.match(q.id,"^cq_(h_[%w_]+)$")
	if join then return E.companion(join,2,complete,passage,q.name) end
	if companionId then return E.companion(companionId,4,complete,passage,q.name) end
	return nil
end
return E

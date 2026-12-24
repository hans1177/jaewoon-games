--!strict
-- [첫 시작 드라마 2026-12-23 오너 "드라마틱한 요소가 부족해, 첫 시작 장면부터 / 나라별 특색 살려서, 인과관계"]
-- 모든 나라가 같은 뼈대: ① 폭풍 전야(약속·유품·복선) → ② 잃음(불타는 배·남은 단서) → ③ 압류(빚·기한·라이벌·선택) → ④ 낡은 배로 출항.
-- 무대·인물·재난·빚쟁이·라이벌·유품은 나라마다 다르다. 모든 나라의 단서는 같은 비밀 상회 "붉은 닻"으로 이어진다(메인 수수께끼).
-- {port} 는 실제 시작 항구 이름으로 바뀐다. 서버 보상·전투값은 없다. 빚(debt)·기한(days)은 첫 장 목표로 쓴다.
local D = {}

export type Nation = {
	mentor: string, mentorRole: string, ship: string, keepsake: string, promise: string,
	omen: string, disaster: string, clue: string,
	creditor: string, creditorTitle: string, rival: string, demand: string, rivalTaunt: string, emblemFlash: string,
	keeper: string, keeperLine: string, debt: number, days: number, music: string?,
}

D.Nations = {
	england = { mentor = "토머스 레인", mentorRole = "외삼촌", ship = "그레이 헤런", keepsake = "반쪽짜리 은화 목걸이",
		promise = "이번에 런던의 항해술을 연구하는 학자들에게 해류 기록을 넘기면 빚도 끝이다. 돌아오면 네 배를 사 주마.",
		omen = "안개 속 부두 끝에서 검은 외투의 사내가 장부에 그레이 헤런의 출항 시각을 적고 사라진다.",
		disaster = "템스 하구에서 그레이 헤런호가 화약고부터 터지며 불기둥이 솟는다.",
		clue = "떠밀려 온 보트엔 젖은 해류 기록 반쪽뿐. 뒷면에 번진 잉크로 \"붉은 닻을 믿지 마라.\"",
		creditor = "에드먼드 크레인", creditorTitle = "런던 무역상회 채권 대리인", rival = "아서 크레인",
		demand = "레인의 보증 빚, 약정 채무 3,000. 집과 남은 화물이 담보요. 30일.",
		rivalTaunt = "학자 흉내는 그만두고 부두에서 짐이나 나르시지.",
		emblemFlash = "아서의 반지에 붉은 닻이 새겨져 있다.",
		keeper = "마사", keeperLine = "레인 선장이 쓰던 연락선이야. 돛은 기워 놨어. 줄은 네 손으로 당겨.", debt = 3000, days = 30 },
	netherlands = { mentor = "얀 데 브리스", mentorRole = "길드 스승", ship = "블라우 스완", keepsake = "날짜가 비어 있는 장부 한 장",
		promise = "향신료를 정해진 날 넘기기로 한 계약만 지키면 너를 조합에 정식으로 올려 주마.",
		omen = "운하 다리 위에서 낯선 중개인이 블라우 스완의 선하증권을 두 번 베껴 쓴다.",
		disaster = "북해에서 돌아오던 블라우 스완호가 항구 입구에서 불타며 기운다.",
		clue = "건져 낸 장부 반쪽에 얀의 필체로 \"붉은 닻이 내 이름으로 인도분 계약을 팔았다.\"",
		creditor = "헨드릭 보스", creditorTitle = "환어음 상회 주인", rival = "요하너스 보스",
		demand = "데 브리스 이름으로 발행된 어음이 금화 3,000. 30일 안에 결제하지 않으면 공방과 견습 증서를 압류하오.",
		rivalTaunt = "장부 한 장 가지고 상인이 될 줄 알았나?",
		emblemFlash = "요하너스의 어음 도장 끝에 작은 붉은 닻.",
		keeper = "베르트", keeperLine = "얀이 화물을 나르던 작은 연안 화물선이다. 느리지만 가라앉진 않아.", debt = 3000, days = 30 },
	france = { mentor = "드 몽클레르 백작", mentorRole = "영주이자 후견인", ship = "생트 클레르", keepsake = "가문 인장 반지 틀",
		promise = "이 포도주 계약이 성사되면 영지를 되찾는다. 돌아오면 네게 인장을 넘기마.",
		omen = "성문 앞에서 세리가 영지 지도를 몰래 접어 품에 넣는다.",
		disaster = "라로셸 앞바다에서 생트 클레르호가 불타고, 영지 쪽 하늘도 붉게 물든다.",
		clue = "불탄 상자 안 편지 반쪽. \"증서는 위조다. 붉은 닻이 영지를 노린다.\"",
		creditor = "뒤발", creditorTitle = "영지의 담보 채권 대리인", rival = "가스파르 뒤발",
		demand = "백작의 담보 채무, 약정 채무 3,000. 30일 뒤 영지 수입과 담보 토지에 대한 재판을 청구하오.",
		rivalTaunt = "이름만 남은 귀족의 시종이 바다를 아나?",
		emblemFlash = "가스파르의 칼자루에 붉은 닻이 감겨 있다.",
		keeper = "로랑", keeperLine = "백작님이 마지막으로 남긴 쌍돛배입니다. 영지를 다시 보려면 이걸로 가야 해요.", debt = 3000, days = 30 },
	portugal = { mentor = "주앙 페레이라", mentorRole = "아버지", ship = "산타 루치아", keepsake = "반쪽짜리 아스트롤라베",
		promise = "아프리카 해안 해도를 마무리하면 왕실 선단의 도선사에게 너를 견습으로 맡기마.",
		omen = "리스본 왕실 조선소에서 누군가 아버지의 일지 마지막 장을 찢어 갔다.",
		disaster = "리스본 앞바다 등대 아래에서 산타 루치아호가 불길에 휩싸인다.",
		clue = "떠밀려 온 아스트롤라베 반쪽. 안쪽에 새긴 글귀 \"붉은 닻은 왕실 선단 안에 있다.\"",
		creditor = "두아르트 코엘류", creditorTitle = "카자 다 인디아 회계관", rival = "누누 코엘류",
		demand = "선단 출자금 금화 3,000을 갚지 못하면 30일 뒤 집과 항해 면허를 몰수한다.",
		rivalTaunt = "아버지처럼 지도 한 장에 목숨 거는 건가?",
		emblemFlash = "누누의 망토 고리가 붉은 닻 모양이다.",
		keeper = "베아트리스", keeperLine = "주앙이 젊을 때 몰던 카라벨이야. 썩은 데는 내가 고쳤다. 돛은 네가 달아라.", debt = 3000, days = 30 },
	spain = { mentor = "디에고 알바레스", mentorRole = "왕실 무역선 선장이자 대부", ship = "누에스트라 세뇨라", keepsake = "낯선 각인이 찍힌 은괴 조각",
		promise = "이번 귀금속 화물을 무사히 들여오면 너를 정식 선원으로 추천하마.",
		omen = "카디스 세관에서 은괴 무게표가 두 장으로 갈라져 적힌다.",
		disaster = "카디스 만 입구에서 누에스트라 세뇨라호가 불타며 은 상자가 바다로 쏟아진다.",
		clue = "건져 낸 은괴 조각에 왕실 각인 대신 붉은 닻이 찍혀 있다.",
		creditor = "로드리고 데 메나", creditorTitle = "세비야 통상원 화물 검사관", rival = "이녜스 데 메나",
		demand = "사라진 은 금화 3,000어치. 30일 안에 메우지 못하면 횡령범으로 고발하겠소.",
		rivalTaunt = "은을 잃은 배의 대자가 감히 배를 몰아?",
		emblemFlash = "이녜스의 부채살 끝에 붉은 닻이 그려져 있다.",
		keeper = "알론소", keeperLine = "디에고 선장의 연락선이에요. 은광 냄새가 아직 나요.", debt = 3000, days = 30 },
	venice = { mentor = "조반니 모로", mentorRole = "유리 공방 스승", ship = "라 세레니시마", keepsake = "금이 간 물컵",
		promise = "알렉산드리아에 유리 비법을 팔지 않고 돌아오면 공방을 네게 주마.",
		omen = "리알토 다리 위에서 가면 쓴 사내가 공방 열쇠 본을 뜬다.",
		disaster = "석호 입구에서 라 세레니시마호가 불타고 공방 창고에도 불이 번진다.",
		clue = "불탄 유리 조각에 새겨진 문양, 붉은 닻.",
		creditor = "로렌초 단돌로", creditorTitle = "무라노 길드 채권 대리인", rival = "카테리나 단돌로",
		demand = "공방이 길드에 진 빚 금화 3,000. 30일 뒤 공방과 비법 문서를 몰수하오.",
		rivalTaunt = "물컵이나 닦던 견습생이 무역을?",
		emblemFlash = "카테리나의 가면 뒤에 붉은 닻 자수.",
		keeper = "마르코", keeperLine = "스승님이 쓰던 갤리선이에요. 노는 우리가 저을게요.", debt = 3000, days = 30 },
	sweden = { mentor = "올로프 에릭손", mentorRole = "아버지이자 조선공", ship = "노르스트렘", keepsake = "아버지가 깎던 미완성 키 손잡이",
		promise = "약속한 선박 납품을 마치면 빚도 끝이다. 그다음 배는 네 손으로 깎아라.",
		omen = "조선소에서 누군가 노르스트렘호 용골에 몰래 톱질을 해 두었다.",
		disaster = "{port} 앞바다에서 노르스트렘호가 두 동강 나며 불이 붙는다.",
		clue = "부서진 용골 조각에 새로 새긴 표식, 붉은 닻.",
		creditor = "구스타프 렌", creditorTitle = "선박 납품 계약 대리인", rival = "카린 렌",
		demand = "선수금 금화 3,000. 30일 안에 배를 다시 들이지 못하면 조선소를 압류한다.",
		rivalTaunt = "망가진 배를 만든 집 아들이 배를 몰겠다고?",
		emblemFlash = "카린의 장갑 단추가 붉은 닻이다.",
		keeper = "에리크", keeperLine = "아버지가 처음 만든 작은 배야. 흠집은 있어도 물은 안 새.", debt = 3000, days = 30 },
	denmark = { mentor = "한스 빙에", mentorRole = "해협에서 배를 안내하는 도선사 할아버지", ship = "외레순 클로케", keepsake = "젖은 호박 한 조각",
		promise = "헬싱외르에 통행세 장부 사본을 넘겨주면 나를 따라 도선술을 배울 수 있다.",
		omen = "묶어 둔 종이 바람도 없는데 세 번 울린다.",
		disaster = "외레순 해협에서 외레순 클로케호가 불타고, 기다리던 해안의 불빛도 사라진다.",
		clue = "건져 낸 통행세 장부 반쪽에 붉은 닻 도장이 찍힌 거짓 통행증.",
		creditor = "페데르 스코우", creditorTitle = "해협 세관장", rival = "잉에르 스코우",
		demand = "미납 통행세, 약정 채무 3,000. 30일 뒤 배와 담보를 넘기게 될 것이오.",
		rivalTaunt = "종소리나 세던 아이가 해협을 건너?",
		emblemFlash = "잉에르의 망토 핀이 붉은 닻이다.",
		keeper = "닐스", keeperLine = "등대 보급선이야. 종 하나 달아 뒀어. 위험하면 세 번 울려.", debt = 3000, days = 30 },
	ottoman = { mentor = "메흐메트 레이스", mentorRole = "연안 무역선 선장이자 대상 교역을 맡은 큰아버지", ship = "하이레딘", keepsake = "방향이 틀어진 놋쇠 나침반",
		promise = "이번 후추 대상만 무사히 들이면 이스탄불 바자르에 네 가게를 내주마.",
		omen = "대상 숙소 우물가에서 누군가 지도에 가짜 우물을 그려 넣는다.",
		disaster = "이즈미르 항구에서 하이레딘호가 불타고 후추 자루가 바다에 떠다닌다.",
		clue = "불탄 지도 반쪽, 가짜 우물 표시 옆에 붉은 닻.",
		creditor = "세빔 아아", creditorTitle = "후추 화물의 징세 청부인 겸 채권자", rival = "레일라 하늠",
		demand = "후추 대금, 약정 채무 3,000. 30일 안에 지급하지 못하면 카디에게 담보 회수를 청하겠소.",
		rivalTaunt = "길 잃은 대상의 조카가 바다 길을 찾는다고?",
		emblemFlash = "레일라의 터번 보석이 붉은 닻 모양이다.",
		keeper = "카심", keeperLine = "큰아버지가 연안 무역에 쓰던 배다. 바람만 읽으면 가.", debt = 3000, days = 30 },
	swahili = { mentor = "바카리 빈 살림", mentorRole = "할아버지이자 다우선 선장", ship = "음왕가자", keepsake = "바람 노래가 새겨진 나무판",
		promise = "계절풍이 바뀌기 전에 인도에서 돌아오면 이 다우선은 네 것이다.",
		omen = "항구에 낯선 깃발의 배가 들어오고, 노인들의 바람 노래가 한 소절 틀린다.",
		disaster = "몸바사 앞바다에서 음왕가자호가 낯선 배의 포격에 불타 가라앉는다.",
		clue = "떠밀려 온 나무판 반쪽 뒷면에 칼로 새긴 붉은 닻.",
		creditor = "아흐메드 알 바르와니", creditorTitle = "몸바사의 선박 출자 상인", rival = "자이납 알 바르와니",
		demand = "출항 자금, 약정 채무 3,000. 30일 안에 갚지 못하면 집과 약정한 배 지분을 넘겨라.",
		rivalTaunt = "노래로 바다를 건널 셈인가?",
		emblemFlash = "자이납의 팔찌가 붉은 닻 모양이다.",
		keeper = "주마", keeperLine = "할아버지 작은 다우선이야. 노래 첫 소절은 네가 불러.", debt = 3000, days = 30 },
	malabar = { mentor = "라만 메논", mentorRole = "후추 상인이자 외삼촌", ship = "칼리캇 라니", keepsake = "하루 먼저 울린 시장 종의 추",
		promise = "이번 후추 수확을 직접 팔면 중간상 빚을 다 갚는다.",
		omen = "시장 종이 하루 먼저 울리고, 중개상들이 값을 미리 정해 둔다.",
		disaster = "코친 앞바다에서 칼리캇 라니호가 불타고 후추 창고가 잠긴다.",
		clue = "불탄 거래 장부 반쪽에 붉은 닻 상회의 선매 계약서.",
		creditor = "바스쿠 로부", creditorTitle = "코친 포르투갈 상관장(페이토르)", rival = "실바 로부",
		demand = "계약 선급금, 약정 채무 3,000. 30일 안에 돌려주지 않으면 담보로 약정한 후추 수확물을 넘겨라.",
		rivalTaunt = "후추 냄새나 맡던 녀석이 상인 흉내야?",
		emblemFlash = "실바의 지팡이 손잡이가 붉은 닻이다.",
		keeper = "라마", keeperLine = "외삼촌이 강을 오가던 배야. 바다까지는 버텨.", debt = 3000, days = 30 },
	china = { mentor = "린 웨이", mentorRole = "아버지이자 정크선 선주", ship = "마조호", keepsake = "바늘이 어긋난 나침반",
		promise = "해금이 엄하니 이번에는 연안 항해만 하자. 돌아오면 네게 배를 맡기마.",
		omen = "마조 사당의 향이 거꾸로 타고, 관아 서리가 연안 선박 등록 문서를 다시 베낀다.",
		disaster = "샤먼 앞바다에서 마조호가 관선에 쫓기다 불타 가라앉는다.",
		clue = "건져 낸 나침반 받침에 새로 박힌 붉은 닻 쇠못. 바늘을 일부러 틀어 놓았다.",
		creditor = "왕 대인", creditorTitle = "해방 관아의 아전", rival = "왕샤오",
		demand = "밀무역 혐의로 은 3,000에 해당하는 벌금과 담보금을 물리겠다. 기한은 30일.",
		rivalTaunt = "해금을 어긴 집 아들이 바다에 또 나가?",
		emblemFlash = "왕샤오의 부채 고리가 붉은 닻이다.",
		keeper = "린", keeperLine = "아버지가 숨겨 둔 작은 정크선이야. 나침반은 내가 다시 맞췄어.", debt = 3000, days = 30 },
	korea = { mentor = "도정우", mentorRole = "아버지이자 수군 군관", ship = "수군 군선 해운", keepsake = "반쪽 난 호패",
		promise = "왜관 교역선을 무사히 호송하면 밀린 빚을 갚고 네가 수군에 지원할 길을 알아보마.",
		omen = "부산포 뒷골목 아이들의 북이 세 번이 아니라 네 번 울린다.",
		disaster = "부산포 앞바다에서 해운호가 왜구 배와 함께 불타 가라앉는다.",
		clue = "떠밀려 온 호패 반쪽 뒷면에 붉은 닻 낙인.",
		creditor = "허 첨지", creditorTitle = "동래 상인 객주", rival = "허윤",
		demand = "교역에 빌린 밑천, 약정 채무 3,000. 30일 안에 갚지 못하면 약정 담보를 넘기시오.",
		rivalTaunt = "군관 집 자식이 장사로 빚을 갚겠다고?",
		emblemFlash = "허윤의 갓끈 장식이 붉은 닻 모양이다.",
		keeper = "도현", keeperLine = "아버지가 쓰던 작은 협선이오. 노는 내가 젓겠소.", debt = 3000, days = 30 },
	japan = { mentor = "다케다 시게모리", mentorRole = "주군", ship = "아카네마루", keepsake = "낮게 우는 칼집",
		promise = "이번 연안 교역선 항해에서 돌아오면 너를 가신으로 삼으마.",
		omen = "사카이 포구의 창고 아래에서 칼집이 밤새 낮게 운다.",
		disaster = "오사카 만에서 아카네마루가 불타고 다케다 가문의 깃발이 내려진다.",
		clue = "불탄 선주 문서 반쪽 뒷면에 붉은 닻 도장.",
		creditor = "요도야", creditorTitle = "사카이 무역상", rival = "요도야 신자에몬",
		demand = "출자금, 약정 채무 3,000. 30일 안에 갚지 못하면 담보로 내놓은 배와 가산을 넘겨라.",
		rivalTaunt = "주인 잃은 낭인이 무역선을?",
		emblemFlash = "신자에몬의 부채에 붉은 닻 문장.",
		keeper = "겐지", keeperLine = "주군의 작은 배요. 칼은 내려놓고 노를 잡으시오.", debt = 3000, days = 30 },
	-- [1517 고증] Veracruz 창설 전에는 PortEras의 Havana 대체 항구. 현재 구시가지/부왕청은 아직 없었다.
	-- INAH: 1517 칸 페치의 마야 교역지와 유카탄 연안 카카오·직물·소금 교역; 첫 부왕은 1535년.
	-- https://revistas.inah.gob.mx/index.php/glifos/article/download/13055/14178/26109
	-- https://lugares.inah.gob.mx/en/pagina-de-elemento/2062
	new_spain = { mentor = "마테오 루이스", mentorRole = "연안 교역 상인이자 아버지", ship = "산 크리스토발", keepsake = "점 네 개가 새겨진 나무 짐표 반쪽",
		promise = "이번 카카오와 직물 주문만 마치면 항해 밑천의 빚을 갚을 수 있단다. 돌아오면 네게 배를 맡기마.",
		omen = "{port}의 화물 정박지에서 낯선 사람이 카카오 꾸러미에 달린 네 점의 짐표를 베껴 적고 사라진다.",
		disaster = "{port} 부근의 바닷길에서 산 크리스토발호에 불이 붙고, 함께 실었던 꾸러미들이 파도에 흩어진다.",
		clue = "물가의 빈 꾸러미에서 붉은 닻이 새겨진 나무 조각이 발견된다. 아버지가 가진 짐표의 나머지 반쪽은 보이지 않는다.",
		creditor = "돈 페르난도", creditorTitle = "연안 교역 출자 상인", rival = "이사벨 페르난도",
		demand = "잃은 화물의 약정 채무 3,000. 30일 안에 갚지 못하면 담보로 약정한 집과 남은 배 지분을 넘기시오.",
		rivalTaunt = "꾸러미 하나도 지키지 못한 상인의 자식이 바다에 다시 나가겠다고?",
		emblemFlash = "이사벨의 목걸이가 붉은 닻 모양이다.",
		keeper = "이츠엘", keeperLine = "아버지가 따로 마련해 둔 연안선이야. 함께 거래하던 선원들이 도와주겠대.", debt = 3000, days = 30 },
}

-- 장면 연출: 각 장면은 화면 효과·음악·효과음과 대사로 이뤄진다.
D.SCENES = { "eve", "fire", "seizure", "departure" }

function D.forNation(nationId: string?): any
	return D.Nations[nationId or ""] or D.Nations.portugal
end

-- [빚 30일 사건 2026-12-23 오너 "다양한 사건 전개 및 효과 음향+시각적 디테일, 초반 스토리 몰입"]
-- 빚 기간 중 날짜가 되면 찾아오는 장면. {creditor} {rival} {keeper} {mentor} {keepsake} {ship} 는 나라별 인물로 바뀐다.
D.EVENTS = {
	{ id = "threat", day = 3, fx = "knock", speaker = "{creditor}의 심부름꾼", role = "빚 독촉",
		text = "문을 세 번 두드린다. 문틈으로 채무를 적은 표가 밀려온다.\n\n\"{creditor} 측에서 남은 날을 세라고 하셨소. 약정한 담보도 잊지 마시오.\"\n\n문을 닫는데도 세 번의 소리가 오래 귓가에 맴돈다.", button = "숨을 고른다" },
	{ id = "undercut", day = 7, fx = "coin", speaker = "{rival}", role = "라이벌",
		text = "교역소에서 {rival}의 목소리가 들린다. 네가 살펴보던 짐을 가리키며 웃돈을 내겠다고 한다.\n\n\"너한텐 시간이 없잖아. 그걸 모르는 상인이 있을까?\"\n\n분하지만 여기서 매달릴수록 귀한 시간을 잃는다. 다른 항구에도 길은 있다.", button = "다른 거래처를 생각한다" },
	{ id = "letter", day = 12, fx = "letter", speaker = "{keeper}", role = "전갈", clue = 1,
		text = "{keeper}의 전갈이다.\n\n\"{ship}가 불타기 전날 밤, 붉은 닻 표식을 단 작은 배가 옆에 있었다더라. {mentor}이(가) {keepsake}의 다른 반쪽을 챙기는 걸 본 사람도 있대. 아직 찾을 수 있을지 몰라.\"\n\n(단서 +1)", button = "전갈을 챙긴다" },
	{ id = "storm", day = 18, fx = "storm", speaker = "이야기", role = "폭풍 징조",
		text = "하늘이 낮게 깔리고 바람이 뒤틀린다. 번개가 번쩍일 때 수평선에서 붉은 닻 표식이 스친다. 다음 번개 때는 아무것도 보이지 않는다.\n\n곁의 선원이 떨리는 목소리로 말한다. \"배를 잃은 사람들은 저 표식을 잊지 못하더군요.\"", button = "마음을 다잡는다" },
	{ id = "ultimatum", day = 25, fx = "ultimatum", speaker = "{creditor}", role = "최후통첩",
		text = "{creditor}의 전갈이다. \"남은 기한은 닷새. 약정 채무를 갚지 못하면 담보의 회수를 청하겠소.\"\n\n끝에 붉은 닻과 닮은 작은 얼룩이 있다. 우연일까. 네게 남은 시간은 짧다.", button = "남은 날을 센다" },
}
-- 날짜 칸마다 여러 장면 중 나라별로 하나가 고정 선택된다.
D.VARIANTS = {
	{ slot = 5, list = {
		{ id = "parrot", fx = "coin", speaker = "{keeper}", role = "부두의 소동 (코믹)",
			text = "부두의 짐꾼이 {creditor}의 심부름꾼을 흉내 내며 말한다. \"바람도 빚졌다고요? 그럼 파도한테 받아 가시오!\"\n\n{keeper}도 웃음을 참지 못한다. 오랜만에 어깨에 힘이 풀린다.", button = "같이 웃는다" },
		{ id = "cat_thief", fx = "coin", speaker = "이야기", role = "갈매기 징수관 (코믹)",
			text = "배 위에 잘 말려 둔 생선 한 토막. 눈을 떼자마자 갈매기가 채 가 버린다.\n\n한 선원이 바다를 향해 소리친다. \"이보시오, 징수관 나리! 영수증은 주고 가야지!\" 잠시 모두 웃는다.", button = "갈매기에게 손을 흔든다" },
	} },
	{ slot = 10, list = {
		{ id = "ghost_bell", fx = "storm", speaker = "이야기", role = "밤바다의 종 (호러)",
			text = "한밤중, 바람이 멎는다. 아무것도 없는 수평선에서 종소리만 세 번 들린다. 물 위의 어른거리는 불빛은 꼭 그날의 {ship} 같다.\n\n불빛이 꺼지자 뱃전의 물자국이 {keepsake}를 떠올리게 한다. 눈을 감으면 다시 종이 울릴 것 같다.", button = "등불을 켠다" },
		{ id = "drowned_voice", fx = "knock", speaker = "이야기", role = "선창 아래 (호러)",
			text = "배 바닥에서 긁는 소리가 난다. 판자 틈에 젖은 밧줄이 끼어 있고 끝에는 붉은 닻을 닮은 작은 표식이 보인다.\n\n바람에 밧줄이 스친 소리였을까. 그런데 바람은 방금 멎었다.", button = "표식을 기억한다" },
	} },
	{ slot = 15, list = {
		{ id = "dagger_note", fx = "knock", speaker = "이야기", role = "문틈의 경고 (스릴)",
			text = "숙소 문틈에 쪽지 하나가 끼어 있다. \"붉은 닻을 더 캐고 싶다면 {mentor}에게 무슨 일이 있었는지부터 생각해 봐.\"\n\n문을 열자 골목 끝에서 서둘러 멀어지는 발소리가 들린다.", button = "쪽지의 글을 기억한다" },
		{ id = "tailed", fx = "knock", speaker = "이야기", role = "미행 (스릴)",
			text = "골목을 돌 때마다 붉은 실로 묶은 짐이 시야에 들어온다. 걸음을 재촉하자 뒤에서 발소리도 빨라진다.\n\n시장 기둥 뒤로 몸을 숨기자 누군가 속삭인다. \"반쪽을 그 사람이 먼저 찾아서는 안 돼.\"\n\n한참이 지나서야 숨을 내쉰다.", button = "숨을 고른다" },
	} },
	{ slot = 20, list = {
		{ id = "rival_gift", fx = "letter", speaker = "이야기", role = "뜻밖의 손 (반전)", clue = 1,
			text = "배 옆에 이름 없는 꾸러미가 놓여 있다. 안에는 찢긴 거래표와 짧은 전갈뿐이다.\n\n\"붉은 닻의 거래표를 {creditor} 측 기록과 대조해. 내가 본 건 여기까지야.\"\n\n{rival}의 손글씨다. 그토록 비웃던 사람이 왜 나를 돕지?\n\n(단서 +1)", button = "전갈을 품에 넣는다" },
		{ id = "creditor_debt", fx = "letter", speaker = "이야기", role = "거래표의 뒷면 (반전)", clue = 1,
			text = "버려진 거래표 한쪽에 {creditor}의 이름과 또 다른 채무가 적혀 있다. 보내는 쪽의 표식은 붉은 닻이다.\n\n네 등을 몰아세우던 그 사람도 누군가에게 쫓기고 있었던 걸까.\n\n(단서 +1)", button = "거래표를 챙긴다" },
	} },
	{ slot = 22, list = {
		{ id = "history_news", fx = "letter", speaker = "항구 소식", role = "1517년 세상 (역사)",
			text = "{news}\n\n항구 사람들이 제각기 다른 바닷길을 떠올린다. 멀리서 온 소식 하나가 값을 바꾸고 배를 움직인다. 너에게도 아직 길이 남았다.", button = "소식을 기억한다" },
	} },
}
-- 나라마다 실제 1517년 무렵 소식
D.News = {
	england = "헨리 8세가 왕실 군함을 늘리고 있다. 포츠머스에서 건조한 메리 로즈호 이야기가 선원들 사이에서 끊이지 않는다.",
	netherlands = "합스부르크의 젊은 카를이 에스파냐 왕위에 올랐다. 이베리아로 떠날 준비에 저지대 궁정이 분주하다고 한다.",
	france = "지난해 프랑수아 1세의 초청으로 레오나르도 다 빈치가 앙부아즈에 왔다. 왕궁에서 그가 그릴 그림과 설계에 대한 소문이 돈다.",
	portugal = "마누엘 왕이 명나라와 공식 통교를 열 사절을 보내려 한다. 인도양 상인들은 중국행 항로에 귀를 기울인다.",
	spain = "카를로스 1세가 왕위에 올랐지만 아직 저지대에 머물러 있다. 궁정은 젊은 왕의 첫 방문을 기다린다.",
	venice = "긴 전쟁 끝에 베로나를 다시 얻을 길이 열렸다는 소식이다. 리알토의 상인들은 육상 교역길이 다시 열리기를 바란다.",
	sweden = "섭정 스텐 스투레와 트롤레 대주교의 갈등이 깊어졌다. 덴마크 왕의 움직임에도 항구마다 경계가 높다.",
	denmark = "크리스티안 2세와 스웨덴 섭정의 대립이 계속된다. 외레순 상인들은 통행세와 전쟁 소문을 함께 걱정한다.",
	ottoman = "셀림 1세가 맘루크가 다스리던 시리아를 얻고 이집트로 진군했다. 카이로와 향료길의 앞날에 상인들의 관심이 쏠린다.",
	swahili = "동아프리카 해안에서 포르투갈과 오랜 무역 공동체의 경쟁이 이어진다. 몸바사 상인들은 지난 공격의 기억을 잊지 못했다.",
	malabar = "자모린과 포르투갈 세력 사이의 협정 이후 캘리컷의 후추 교역을 두고 상인들의 셈이 복잡해졌다.",
	china = "광둥 해역에 포랑기라 불리는 포르투갈 상선이 드나든다는 말이 들린다. 관아는 교역과 조공 절차를 살피고 있다.",
	korea = "한양에서 조광조를 비롯한 젊은 선비들이 중종에게 바른 정치를 아뢴다는 소식이 부산포에까지 전해진다.",
	japan = "서쪽의 다이묘와 상인들에게 명나라 감합 무역의 권한은 중요한 문제다. 허가를 얻은 배가 언제 떠날지 주목한다.",
	new_spain = "남쪽 바다를 오가는 카카오 교역 카누의 상인들이 몇 해 전 만났다는 낯선 이방인의 큰 배 이야기를 전한다.",
}
-- 이 나라 빚 기간에 실제로 나오는 장면 목록 (기본 5개 + 날짜 칸마다 1개)
function D.eventsFor(nationId: string?): { any }
	local out: { any } = table.clone(D.EVENTS :: { any })
	local h = 0
	local key = nationId or ""
	for i = 1, #key do h = (h * 31 + string.byte(key, i)) % 997 end
	for k, v in D.VARIANTS :: { any } do
		local pick = v.list[((h + k) % #v.list) + 1]
		local ev: any = table.clone(pick)
		ev.day = v.slot
		table.insert(out, ev)
	end
	table.sort(out, function(a: any, b: any) return (a.day :: number) < (b.day :: number) end)
	return out
end

function D.fill(text: string, n: any, nationId: string?): string
	return (string.gsub(text, "{(%a+)}", function(k)
		if k == "news" then return D.News[nationId or ""] or "먼 나라에서 큰 소식이 들려온다." end
		return tostring(n[k] or k)
	end))
end
function D.eventById(id: string): any
	for _, ev in D.EVENTS do if ev.id == id then return ev end end
	for _, v in D.VARIANTS :: { any } do for _, ev in v.list do if ev.id == id then return ev end end end
	return nil
end

-- [빚 30일 튜토리얼] 처음 30일 동안 게임의 핵심을 한 번씩 해 보게 하는 단계.
-- 모두 기존 저장 값에서 계산한다. 새로 저장하는 건 stats.drama 안의 firstProfit/rewarded/failed 뿐.
-- life: LifeLog.count, cooked: 주점 요리를 해 본 적 있는지
D.STAGES = {
	{ id = "trade", text = "첫 교역으로 이익 내기", why = "싸게 사서 다른 항구에 비싸게 팔아.", tab = "trade", reward = 150 },
	{ id = "battle", text = "바다에서 첫 전투 이기기", why = "붉은 닻이 보낸 해적이 바다를 떠돌아. 항해 중 만나면 싸워 이겨.", tab = "route", reward = 200 },
	{ id = "gather", text = "고향 요리 재료를 직접 잡기 (조업·사냥)", why = "주점 주인이 고향 맛을 부탁했어. 탐험 메뉴에서 부두 어선으로 그물질하거나 사냥터에서 사냥해. 산 물건은 안 쳐.", tab = "explore", reward = 150 },
	{ id = "make", text = "시작 항구 주점에서 고향 요리 내기 (또는 공방 제작)", why = "주점 주인에게 표본을 건네 조리법을 배우고, 잡은 재료로 한 그릇 내. 공방에서 지역 자원으로 물건을 만들어도 돼.", tab = "board", reward = 150 },
}

function D.stageDone(id: string, state: any, life: (string) -> number, cooked: boolean): boolean
	local dr = type(state.stats) == "table" and state.stats.drama
	if type(dr) ~= "table" then return false end
	if id == "trade" then return (tonumber(dr.firstProfit) or 0) > 0 end
	if id == "battle" then return (tonumber(state.stats.battlesWon) or 0) > (tonumber(dr.baseWins) or 0) end
	if id == "gather" then return life("catch") + life("hunt") > 0 end
	if id == "make" then return cooked or life("craft") + life("cook") > 0 end
	return false
end

-- 매 응답마다: 새로 끝난 단계에 작은 보상, 기한이 지나면 한 번 실패 처리. 알림 문장 목록을 돌려준다.
function D.settle(state: any, life: (string) -> number, cooked: boolean): { string }
	local out = {}
	local dr = type(state.stats) == "table" and state.stats.drama
	if type(dr) ~= "table" then return out end
	dr.rewarded = if type(dr.rewarded) == "table" then dr.rewarded else {}
	local n = D.forNation(state.nationId)
	for _, st in D.STAGES do
		if not dr.rewarded[st.id] and D.stageDone(st.id, state, life, cooked) then
			dr.rewarded[st.id] = true
			if not dr.paid then
				state.coins = (state.coins or 0) + st.reward
				table.insert(out, string.format("작은 승리! %s — %s의 옛 선원들이 금화 %d을 보탰다.", st.text, n.keeper, st.reward))
			end
		end
	end
	if not dr.paid and dr.deadlineDay then
		dr.events = if type(dr.events) == "table" then dr.events else {}
		dr.pendingEvents = if type(dr.pendingEvents) == "table" then dr.pendingEvents else {}
		local start = dr.deadlineDay - (n.days or 30)
		for _, ev in D.eventsFor(state.nationId) do
			if not dr.events[ev.id] and (state.day or 0) >= start + ev.day and (state.day or 0) <= dr.deadlineDay then
				dr.events[ev.id] = true
				table.insert(dr.pendingEvents, ev.id)
				if ev.clue then dr.clues = (dr.clues or 0) + ev.clue end
			end
		end
	end
	if not dr.paid and not dr.failed and dr.deadlineDay and (state.day or 0) > dr.deadlineDay then
		dr.failed = true
		table.insert(out, string.format("기한이 지났다. %s이(가) 집을 압류했다. 빚은 아직 남았고, 붉은 닻을 쫓는 길이 열렸다.", n.creditor))
	end
	return out
end

return D

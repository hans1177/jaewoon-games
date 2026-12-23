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
		promise = "왕실에 납품할 배를 끝내면 빚도 끝이다. 그다음 배는 네 손으로 깎아라.",
		omen = "조선소에서 누군가 노르스트렘호 용골에 몰래 톱질을 해 두었다.",
		disaster = "괴타강 어귀에서 노르스트렘호가 두 동강 나며 불이 붙는다.",
		clue = "부서진 용골 조각에 새로 새긴 표식, 붉은 닻.",
		creditor = "구스타프 렌", creditorTitle = "왕실 선박 납품 감독관", rival = "카린 렌",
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
	new_spain = { mentor = "마테오 루이스", mentorRole = "광산 감독이자 아버지", ship = "산 크리스토발", keepsake = "점 네 개가 새겨진 광차 쐐기",
		promise = "이번 은 수송만 마치면 광산 빚을 털고 너를 바다로 보내 주마.",
		omen = "빈 광차 밑에 누군가 점 네 개를 새겨 두었다.",
		disaster = "베라크루스 앞바다에서 산 크리스토발호가 해적에게 불타 가라앉는다.",
		clue = "광차 쐐기 반쪽에 붉은 닻 낙인. 해적 깃발과 같은 문양이다.",
		creditor = "돈 페르난도", creditorTitle = "부왕청 은 감독관", rival = "이사벨 페르난도",
		demand = "잃은 은 금화 3,000어치. 30일 안에 메우지 못하면 광산 일꾼 모두를 빚노예로 삼겠소.",
		rivalTaunt = "광부의 아들이 은 대신 바다를 캐겠다고?",
		emblemFlash = "이사벨의 목걸이가 붉은 닻 모양이다.",
		keeper = "이츠엘", keeperLine = "아버지가 숨겨 둔 연안선이야. 광부들이 함께 노를 젓겠대.", debt = 3000, days = 30 },
}

-- 장면 연출: 각 장면은 화면 효과·음악·효과음과 대사로 이뤄진다.
D.SCENES = { "eve", "fire", "seizure", "departure" }

function D.forNation(nationId: string?): any
	return D.Nations[nationId or ""] or D.Nations.portugal
end

-- [빚 30일 튜토리얼] 처음 30일 동안 게임의 핵심을 한 번씩 해 보게 하는 단계.
-- 모두 기존 저장 값에서 계산한다. 새로 저장하는 건 stats.drama 안의 firstProfit/rewarded/failed 뿐.
-- life: LifeLog.count, cooked: 주점 요리를 해 본 적 있는지
D.STAGES = {
	{ id = "trade", text = "첫 교역으로 이익 내기", why = "싸게 사서 다른 항구에 비싸게 팔아.", tab = "trade", reward = 150 },
	{ id = "battle", text = "바다에서 첫 전투 이기기", why = "붉은 닻이 보낸 해적이 바다를 떠돌아. 항해 중 만나면 싸워 이겨.", tab = "route", reward = 200 },
	{ id = "gather", text = "고향 요리 재료를 직접 잡기 (조업·사냥)", why = "주점 주인이 고향 맛을 부탁했어. 생선은 항해 중 바다 생물을 잡고, 고기는 항구 탐험에서 사냥해. 산 물건은 안 쳐.", tab = "explore", reward = 150 },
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
	if not dr.paid and not dr.failed and dr.deadlineDay and (state.day or 0) > dr.deadlineDay then
		dr.failed = true
		table.insert(out, string.format("기한이 지났다. %s이(가) 집을 압류했다. 빚은 아직 남았고, 붉은 닻을 쫓는 길이 열렸다.", n.creditor))
	end
	return out
end

return D

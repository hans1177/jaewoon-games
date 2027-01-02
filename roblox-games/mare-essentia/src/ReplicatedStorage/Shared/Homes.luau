--!strict
-- Homes.luau · 집(L-HOME) 1단계 (2026-12-24 오너 "집구매 퀘스트 연결 · 집내부 구성 디테일하게")
-- 모든 항구에서 1채씩 살 수 있다. 무료(은화) 3종. 유료 외형 3종은 PremiumCosmetics 쪽(외형만)으로 분리.
-- 시설은 집마다 칸 수만큼 설치한다. 1단계에서 시설은 생활 콘텐츠 연결 예정 표시만 하고 경제·보상 수치를 바꾸지 않는다.
-- 내부 구성: 방마다 가구 목록 + 문화권별 지역 소품. 3D 실내 원본은 Interior 자산 주문으로 채운다.

export type Room = { id: string, name: string, furniture: { string } }
export type HomeType = { id: string, name: string, price: number, minFame: number, slots: number, summary: string, rooms: { Room } }
export type Facility = { id: string, name: string, price: number, link: string, summary: string, tiers: { string }, field: string?, need: { number } }

local Types: { HomeType } = {
	{ id = "cottage", name = "오두막", price = 3000, minFame = 0, slots = 2,
		summary = "항구 뒷골목의 작은 한 칸 집. 짐을 풀고 잠잘 곳이 생긴다.",
		rooms = {
			{ id = "main", name = "한 칸 방", furniture = { "짚 매트리스 침상", "무쇠 솥이 걸린 화덕", "나무 궤짝(항해 짐)", "삼발이 의자", "벽걸이 기름등잔", "말린 허브 다발" } },
			{ id = "yard", name = "좁은 마당", furniture = { "빗물 통", "장작 더미", "빨랫줄" } },
		} },
	{ id = "stone_house", name = "석조 소가옥", price = 8000, minFame = 30, slots = 4,
		summary = "두꺼운 돌벽의 2칸 집. 부엌과 침실이 나뉘고 작은 서재 구석이 있다.",
		rooms = {
			{ id = "hall", name = "응접 겸 식당", furniture = { "참나무 식탁과 긴 의자", "석조 벽난로", "주석 접시 선반", "벽걸이 해도", "양초 샹들리에" } },
			{ id = "kitchen", name = "부엌", furniture = { "벽돌 오븐", "구리 냄비 걸이", "절임 항아리", "물 항아리", "도마와 식칼" } },
			{ id = "bedroom", name = "침실", furniture = { "커튼 달린 침대", "옷 궤짝", "세면대와 물병", "작은 성상 또는 부적" } },
			{ id = "nook", name = "서재 구석", furniture = { "경사진 필기대", "깃펜과 잉크병", "항해 일지 책장" } },
		} },
	{ id = "timber_house", name = "목조 2층집", price = 15000, minFame = 80, slots = 6,
		summary = "기둥과 들보가 드러난 2층집. 진열장과 지도 탁자를 둘 넓은 공간이 있다.",
		rooms = {
			{ id = "parlor", name = "1층 응접실", furniture = { "카펫 깐 바닥", "가죽 안락의자", "지구의", "벽걸이 태피스트리", "트로피 진열 선반", "괘종 모래시계" } },
			{ id = "kitchen", name = "1층 부엌·식료품실", furniture = { "대형 화덕과 꼬챙이", "향신료 서랍장", "훈제 고기 걸이", "포도주 통", "식료품 선반" } },
			{ id = "study", name = "2층 서재", furniture = { "지도 탁자", "천구의", "책장(백과·항해서)", "아스트롤라베 진열", "망원경 창가" } },
			{ id = "bedroom", name = "2층 침실", furniture = { "닫집 침대", "조각 옷장", "거울", "여행 가방 더미" } },
			{ id = "attic", name = "다락 창고", furniture = { "화물 견본 상자", "낡은 돛 천", "밧줄 더미", "쥐덫" } },
			{ id = "courtyard", name = "뒤뜰", furniture = { "우물", "텃밭 이랑", "닭장", "벤치" } },
		} },
}

local Facilities: { Facility } = {
	{ id = "kitchen", name = "부엌 화덕", price = 800, link = "요리", summary = "집에서 요리를 만든다(요리 콘텐츠 연결)", tiers = { "화덕", "벽돌 오븐", "향신료 저장고" }, field = "Goods", need = { 0, 4, 12 } },
	{ id = "workbench", name = "작업대", price = 900, link = "공방", summary = "작은 물건을 손질·제작한다(공방 연결)" , tiers = { "나무 작업대", "선반 공방", "장인 공방" }, field = "Relic", need = { 0, 5, 15 } },
	{ id = "garden", name = "텃밭", price = 700, link = "농사", summary = "허브와 채소를 기른다(농사 연결)" , tiers = { "허브 이랑", "유리 온실", "작은 식물원" }, field = "Botany", need = { 0, 6, 18 } },
	{ id = "beehive", name = "벌통", price = 700, link = "양봉", summary = "꿀과 밀랍(양봉 연결)" , tiers = { "짚 벌통", "나무 벌집 상자", "양봉장" }, field = "Botany", need = { 0, 4, 12 } },
	{ id = "mulberry", name = "뽕나무와 누에 선반", price = 900, link = "양잠", summary = "누에를 친다(양잠 연결)" , tiers = { "뽕나무 한 그루", "누에 선반", "양잠실" }, field = "Botany", need = { 0, 5, 15 } },
	{ id = "study_desk", name = "서재 책상", price = 1000, link = "학자 보고", summary = "집에서 발견 기록을 정리한다(학자 보고 연결)" , tiers = { "필기대", "서재 책상", "학자의 서재" }, field = "Site", need = { 0, 5, 15 } },
	{ id = "map_table", name = "지도 탁자", price = 1200, link = "항로", summary = "항로 계획을 펼쳐 둔다(항로 연결)" , tiers = { "지도 탁자", "해도 탁자", "항해 지도실" }, field = "Geography", need = { 0, 6, 18 } },
	{ id = "kennel", name = "사육장", price = 1000, link = "동물 동료", summary = "개·매·맹수를 기르고 훈련한다(동물 동료·품종 개량 연결)", tiers = { "개집", "매 횃대", "맹수 우리" }, field = "Zoology", need = { 0, 6, 18 } },
	{ id = "display_case", name = "수집 진열장", price = 1100, link = "수집 진열", summary = "직접 얻은 박제·표본·유물을 진열한다(백과 연결)" , tiers = { "진열 선반", "유리 진열장", "개인 박물관" }, field = "Zoology", need = { 0, 6, 18 } },
}

-- 문화권별 집 이름과 지역 소품(내부에 더해진다). CultureRegions.ofPort 의 값과 같은 키.
local Culture: { [string]: { names: { [string]: string }, props: { string } } } = {
	north_sea = { names = { cottage = "초가 오두막", stone_house = "벽돌 박공집", timber_house = "반목조 운하집" }, props = { "델프트 타일 벽난로", "청어 통", "튤립 화분", "맥주 조끼" } },
	atlantic_europe = { names = { cottage = "석회벽 오두막", stone_house = "회반죽 석조집", timber_house = "발코니 2층집" }, props = { "아줄레주 타일", "코르크 바닥", "포도주 항아리", "성인 조각상" } },
	mediterranean = { names = { cottage = "석회암 오두막", stone_house = "테라코타 지붕집", timber_house = "로지아 2층집" }, props = { "올리브유 항아리", "모자이크 바닥", "무라노 유리 등", "레몬나무 화분" } },
	red_sea = { names = { cottage = "흙벽돌 오두막", stone_house = "안뜰 석조집", timber_house = "마슈라비야 창 2층집" }, props = { "카펫과 쿠션", "구리 커피 주전자", "물담배", "격자 나무창" } },
	west_africa = { names = { cottage = "흙벽 원형집", stone_house = "안뜰 흙벽집", timber_house = "2층 교역관" }, props = { "켄테 직물", "나무 가면", "칼라바시 그릇", "젬베 북" } },
	east_africa = { names = { cottage = "야자잎 오두막", stone_house = "산호석 집", timber_house = "조각 문 저택" }, props = { "조각된 나무 문", "다우선 모형", "정향 자루", "스와힐리 의자" } },
	south_asia = { names = { cottage = "초가 오두막", stone_house = "회랑 석조집", timber_house = "베란다 2층집" }, props = { "놋쇠 등잔", "향신료 함", "목면 해먹", "신상 감실" } },
	southeast_asia = { names = { cottage = "고상 오두막", stone_house = "고상 목조집", timber_house = "상인 숍하우스" }, props = { "대나무 발", "가믈란 징", "쌀 바구니", "랑다 가면" } },
	east_asia = { names = { cottage = "초가집", stone_house = "기와집", timber_house = "2층 상가 기와집" }, props = { "온돌 또는 다다미", "병풍", "청화백자", "먹과 벼루" } },
	americas = { names = { cottage = "통나무 오두막", stone_house = "어도비 흙벽집", timber_house = "식민지풍 2층집" }, props = { "해먹", "옥수수 다발", "카카오 항아리", "원주민 직물" } },
}

-- [파고들기] 진열품: 직접 얻은 카드·격파한 바다 보스·이야기 유물로만 열린다. 세트를 모두 진열하면 방 이름이 바뀐다.
local Decor = {
	{ id = "fish_board", name = "물고기 판", set = "angler", spot = "wall", need = { field = "Zoology", count = 3 }, summary = "직접 낚은 물고기 박제 판" },
	{ id = "giant_fish_wall", name = "거대 물고기 벽", set = "angler", spot = "wall", need = { card = "zoo_swordfish" }, summary = "황새치 박제가 벽 한 면을 채운다" },
	{ id = "antler_head", name = "박제 사슴뿔", set = "hunter", spot = "wall", need = { card = "zoo_elk" }, summary = "엘크 뿔 박제" },
	{ id = "feather_frame", name = "깃털 액자", set = "hunter", spot = "wall", need = { card = "zoo_bird_paradise" }, summary = "극락조 깃털 액자" },
	{ id = "pressed_flowers", name = "압화 액자", set = "botanist", spot = "wall", need = { field = "Botany", count = 5 }, summary = "직접 찾은 꽃 압화" },
	{ id = "seed_cabinet", name = "씨앗 표본장", set = "botanist", spot = "shelf", need = { field = "Botany", count = 12 }, summary = "서랍마다 씨앗 표본" },
	{ id = "herb_bundles", name = "말린 허브 다발", set = "botanist", spot = "ceiling", need = { field = "Medicine", count = 3 }, summary = "천장에 매단 약초" },
	{ id = "mineral_shelf", name = "광물 진열 선반", set = "geologist", spot = "shelf", need = { field = "Mineral", count = 5 }, summary = "직접 캔 광물 표본" },
	{ id = "glowing_gem", name = "조명 받침 보석", set = "geologist", spot = "shelf", need = { card = "min_ruby" }, summary = "루비를 등불 받침에" },
	{ id = "relic_stand", name = "유물 진열대", set = "antiquarian", spot = "shelf", need = { field = "Relic", count = 5 }, summary = "탐험에서 찾은 유물" },
	{ id = "wonder_model", name = "원더 축소 모형", set = "antiquarian", spot = "table", need = { field = "Site", count = 8 }, summary = "순례한 원더의 축소 모형" },
	{ id = "star_globe", name = "천구의 장식", set = "astronomer", spot = "table", need = { field = "Astronomy", count = 4 }, summary = "별자리가 새겨진 천구의" },
	{ id = "kraken_specimen", name = "크라켄 촉수 표본", set = "monster_hunter", spot = "wall", need = { boss = "kraken" }, summary = "유리병에 담긴 촉수" },
	{ id = "serpent_scale", name = "바다뱀 비늘", set = "monster_hunter", spot = "wall", need = { boss = "sea_serpent" }, summary = "방패만 한 비늘" },
	{ id = "siren_shell", name = "세이렌의 소라", set = "monster_hunter", spot = "shelf", need = { boss = "siren" }, summary = "귀에 대면 노래가 들린다" },
	{ id = "pirate_flags", name = "해적 깃발 전리품", set = "pirate_captain", spot = "wall", need = { boss = "blackbeard" }, summary = "검은 수염의 깃발" },
	{ id = "barbarossa_scimitar", name = "붉은 수염의 언월도", set = "pirate_captain", spot = "wall", need = { boss = "barbarossa" }, summary = "벽에 건 굽은 칼" },
	{ id = "relic_pedestal", name = "이야기 유물 받침대", set = "pirate_captain", spot = "table", need = { gearAny = true }, summary = "이야기 유물을 올려 두는 받침대" },
	{ id = "myth_bestiary", name = "괴물 도감 벽화", set = "monster_hunter", spot = "wall", need = { field = "Myth", count = 4 }, summary = "직접 본 괴물들의 목판화" },
	{ id = "chart_wall", name = "해도 벽", set = "navigator", spot = "wall", need = { field = "Geography", count = 10 }, summary = "직접 그린 해도들" },
	{ id = "lost_land_globe", name = "잃어버린 땅 지구의", set = "navigator", spot = "table", need = { field = "Lost", count = 3 }, summary = "전설의 섬이 그려진 지구의" },
	-- [후원 걸작] 후원 이야기 마지막 장(대작 의뢰)을 마치면 진열할 수 있다.
	{ id = "mp_titian", name = "걸작 · 황제의 초상화", set = "patron_art", spot = "wall", need = { quest = "pt_titian_3" }, summary = "카를 5세 기마 초상 같은 대작" },
	{ id = "mp_durer", name = "걸작 · 동판화 「멜렌콜리아」", set = "patron_art", spot = "wall", need = { quest = "pt_durer_3" }, summary = "마방진과 다각형이 새겨진 수수께끼 같은 판화" },
	{ id = "mp_holbein", name = "걸작 · 궁정 초상화", set = "patron_art", spot = "wall", need = { quest = "pt_holbein_3" }, summary = "비밀 상징이 숨은 궁정 초상화" },
	{ id = "mp_bruegel", name = "걸작 · 「바벨탑」 습작", set = "patron_art", spot = "wall", need = { quest = "pt_bruegel_3" }, summary = "하늘로 오르다 멈춘 거대한 탑 그림" },
	{ id = "mp_rembrandt", name = "걸작 · 빛과 그림자의 초상", set = "patron_art", spot = "wall", need = { quest = "pt_rembrandt_3" }, summary = "어둠 속에서 얼굴만 빛나는 초상" },
	{ id = "mp_el_greco", name = "걸작 · 폭풍 속 도시 풍경", set = "patron_art", spot = "wall", need = { quest = "pt_el_greco_3" }, summary = "번개 치는 하늘 아래 성곽 도시" },
	{ id = "mp_sinan", name = "걸작 · 모스크 돔 설계도", set = "patron_art", spot = "wall", need = { quest = "pt_sinan_3" }, summary = "거대한 돔과 첨탑의 설계도" },
	{ id = "mp_eitoku", name = "걸작 · 금박 병풍", set = "patron_art", spot = "wall", need = { quest = "pt_eitoku_3" }, summary = "금빛 바탕에 노송이 그려진 병풍" },
	{ id = "mp_monteverdi", name = "걸작 · 오페라 악보", set = "patron_music", spot = "wall", need = { quest = "pt_monteverdi_3" }, summary = "저승에 내려간 가수의 오페라 악보" },
	{ id = "mp_byrd", name = "걸작 · 건반곡집", set = "patron_music", spot = "wall", need = { quest = "pt_byrd_3" }, summary = "버지널 건반곡 필사본" },
	{ id = "mp_dowland", name = "걸작 · 류트와 노래집", set = "patron_music", spot = "wall", need = { quest = "pt_dowland_3" }, summary = "슬픈 류트 노래집" },
	{ id = "mp_vivaldi", name = "걸작 · 협주곡 「사계」 필사본", set = "patron_music", spot = "wall", need = { quest = "pt_vivaldi_3" }, summary = "계절마다 바뀌는 바이올린 협주곡" },
	{ id = "mp_handel", name = "걸작 · 「수상 음악」 악보", set = "patron_music", spot = "wall", need = { quest = "pt_handel_3" }, summary = "강 위 뱃놀이를 위한 관현악 악보" },
	{ id = "mp_bach", name = "걸작 · 오르간 푸가 필사본", set = "patron_music", spot = "wall", need = { quest = "pt_bach_3" }, summary = "얽히고설킨 선율의 오르간 푸가" },
	{ id = "mp_shakespeare", name = "걸작 · 희곡 「템페스트」 초고", set = "patron_letters", spot = "wall", need = { quest = "pt_shakespeare_3" }, summary = "난파와 마법의 섬 이야기" },
	{ id = "mp_cervantes", name = "걸작 · 「돈키호테」 원고", set = "patron_letters", spot = "wall", need = { quest = "pt_cervantes_3" }, summary = "풍차에 돌격하는 기사의 이야기" },
	{ id = "mp_camoes", name = "걸작 · 서사시 「우스 루지아다스」", set = "patron_letters", spot = "wall", need = { quest = "pt_camoes_3" }, summary = "대항해를 노래한 서사시" },
	{ id = "mp_montaigne", name = "걸작 · 「수상록」 필사본", set = "patron_letters", spot = "wall", need = { quest = "pt_montaigne_3" }, summary = "자신을 관찰한 짧은 글 모음" },
	{ id = "mp_erasmus", name = "걸작 · 「우신예찬」 초판", set = "patron_letters", spot = "wall", need = { quest = "pt_erasmus_3" }, summary = "어리석음의 여신이 세상을 비웃는 책" },
	{ id = "mp_basho", name = "걸작 · 하이쿠 여행기", set = "patron_letters", spot = "wall", need = { quest = "pt_basho_3" }, summary = "북쪽 길을 걸으며 쓴 짧은 시들" },
	{ id = "mp_machiavelli", name = "걸작 · 「군주론」 원고", set = "patron_thought", spot = "wall", need = { quest = "pt_machiavelli_3" }, summary = "권력을 냉정하게 분석한 책" },
	{ id = "mp_galileo", name = "걸작 · 망원경과 별 관측 기록", set = "patron_thought", spot = "wall", need = { quest = "pt_galileo_3" }, summary = "목성의 위성을 그린 관측 노트" },
	{ id = "mp_bacon", name = "걸작 · 「신기관」 초고", set = "patron_thought", spot = "wall", need = { quest = "pt_bacon_3" }, summary = "관찰과 실험으로 진리를 찾는 방법" },
	{ id = "mp_descartes", name = "걸작 · 「방법서설」", set = "patron_thought", spot = "wall", need = { quest = "pt_descartes_3" }, summary = "모든 것을 의심하는 방법" },
	{ id = "mp_spinoza", name = "걸작 · 「에티카」 필사본", set = "patron_thought", spot = "wall", need = { quest = "pt_spinoza_3" }, summary = "기하학처럼 증명한 윤리학" },
	{ id = "mp_campanella", name = "걸작 · 「태양의 도시」 원고", set = "patron_thought", spot = "wall", need = { quest = "pt_campanella_3" }, summary = "모두가 평등한 이상 도시 이야기" },
	{ id = "mp_wang_yangming", name = "걸작 · 「전습록」 필사본", set = "patron_thought", spot = "wall", need = { quest = "pt_wang_yangming_3" }, summary = "앎과 행함이 하나라는 가르침" },
	{ id = "mp_yi_hwang", name = "걸작 · 「성학십도」 병풍", set = "patron_thought", spot = "wall", need = { quest = "pt_yi_hwang_3" }, summary = "배움의 길을 열 폭 그림으로 풀어낸 병풍" },
	{ id = "gp_trophy_art", name = "세계 학예 대상 트로피 · 미술", set = "grand_prize", spot = "table", need = { quest = "gp_art_noble_3" }, summary = "미술 부문 대상의 금빛 트로피" },
	{ id = "gp_trophy_music", name = "세계 학예 대상 트로피 · 음악", set = "grand_prize", spot = "table", need = { quest = "gp_music_noble_3" }, summary = "음악 부문 대상의 금빛 트로피" },
	{ id = "gp_trophy_letters", name = "세계 학예 대상 트로피 · 문학", set = "grand_prize", spot = "table", need = { quest = "gp_letters_noble_3" }, summary = "문학 부문 대상의 금빛 트로피" },
	{ id = "gp_trophy_thought", name = "세계 학예 대상 트로피 · 사상", set = "grand_prize", spot = "table", need = { quest = "gp_thought_noble_3" }, summary = "사상 부문 대상의 금빛 트로피" },
}
local Sets = {
	grand_prize = "학예 대상의 전당",
	patron_art = "후원자의 화랑",
	patron_music = "후원자의 음악실",
	patron_letters = "후원자의 서고",
	patron_thought = "사상가의 응접실",
	angler = "어부의 방",
	hunter = "사냥꾼의 방",
	botanist = "식물학자의 온실",
	geologist = "광물학자의 방",
	antiquarian = "고고학자의 방",
	astronomer = "천문학자의 다락",
	monster_hunter = "괴물 사냥꾼의 방",
	pirate_captain = "해적 선장의 방",
	navigator = "항해가의 지도실",
}
local DecorById = {}
for _, d in Decor do DecorById[d.id] = d end
-- 집 종류별 진열 칸
local DecorSlots = { cottage = 6, stone_house = 12, timber_house = 30 }

local ById: { [string]: HomeType } = {}
for _, t in Types do ById[t.id] = t end
local FacilityById: { [string]: Facility } = {}
for _, f in Facilities do FacilityById[f.id] = f end

-- [시설 효과 2026-12-24 오너 "미구현 구현"] 시설 단계당 상시 효과(모든 항구 집 합산, 기존 효과 키만). 상한은 Perk 쪽에서 묶는다.
local FacilityPerk: { [string]: { [string]: any } } = {
	kitchen = { healMult = 0.03 },
	workbench = { discoverBonus = 0.01, discoverFields = { "Relic", "Architecture" } },
	garden = { discoverBonus = 0.01, discoverFields = { "Botany", "Medicine" } },
	beehive = { sellBonus = 0.002 },
	mulberry = { sellBonus = 0.002 },
	study_desk = { discoverBonus = 0.01, discoverFields = { "Site", "Language", "Philosophy" } },
	map_table = { speedMult = 0.005 },
	display_case = { discoverBonus = 0.01, discoverFields = { "Zoology", "Mineral", "Myth" } },
}

return { FacilityPerk = FacilityPerk, Types = Types, ById = ById, Facilities = Facilities, FacilityById = FacilityById, Culture = Culture, Decor = Decor, DecorById = DecorById, Sets = Sets, DecorSlots = DecorSlots }

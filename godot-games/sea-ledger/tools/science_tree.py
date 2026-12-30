#!/usr/bin/env python3
"""학문 → 융합 → 기술 → 건축물 → 교역품 한 줄기 자료(data/science_tree.json).
학문·건물·가공품은 로블록스 원본(KnowledgeTree·EconomyBuildings·ProductionChains) 그대로이고, 여기서 새로 정하는 것은 '이어 주는 줄'뿐이다.
숫자(값·비용·효과)는 만들지 않는다. 새 학문·건물·교역품을 더할 때는 이 파일에 한 줄을 더하면 이어지고, 빠진 고리가 있으면 실패한다.
사용: python3 tools/science_tree.py <know.json: tools/export_science.luau 결과>"""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
K = json.load(open(sys.argv[1]))
# 전문 학문 = 앞 학문(원본의 부모) + 짝 학문. 둘을 모두 이해해야 열린다. 약용식물학은 원본에 있던 조합
FUSE = {'medicinal_botany': 'botany', 'pharmacology': 'chemistry', 'trigonometry': 'astronomy', 'navigation': 'geography', 'cartography': 'geometry', 'optics': 'geometry', 'mechanics': 'mathematics',
 'metallurgy': 'chemistry', 'mining': 'mechanics', 'civil_engineering': 'mechanics', 'shipbuilding': 'navigation', 'gunnery': 'metallurgy', 'naval_warfare': 'navigation', 'agronomy': 'meteorology', 'forestry': 'geography',
 'ecology': 'geography', 'oceanography': 'meteorology', 'paleontology': 'zoology', 'public_health': 'political_science', 'brewing': 'agronomy', 'cooking': 'zoology', 'textiles': 'crafts', 'crafts': 'commerce', 'economics': 'mathematics',
 'law': 'history', 'political_science': 'history', 'historiography': 'philology', 'philology': 'history', 'religious_studies': 'ethics', 'anthropology': 'linguistics', 'sculpture': 'geometry', 'painting': 'optics', 'trade_craft': 'linguistics',
 'sailing_craft': 'meteorology', 'geology': 'geography', 'biology': 'botany', 'military_science': 'history', 'lostland': 'oceanography'}
# 기술: id, 이름, 한 줄, 필요한 학문, 앞선 기술, 건물, 가공품, 배·항해에 닿는 것
T = [
 ('watermill', '물레방아 제분', '흐르는 물로 맷돌을 돌린다', 'agronomy mechanics', '', 'food_01', '', ''),
 ('granary', '곡물 저장법', '습기와 쥐를 막아 해를 넘긴다', 'agronomy', '', 'food_03 food_14 food_15 c_31 c_32 c_33', '', '보급품'),
 ('manure', '거름 배합', '흙의 힘을 되살린다', 'agronomy chemistry', 'granary', '', 'r_fertilizer', ''),
 ('press', '나사 압착기', '나사로 눌러 기름과 즙을 짠다', 'agronomy mechanics', 'watermill', 'food_09 c_30', 'r_olive', ''),
 ('curing', '염장과 건조', '소금과 바람으로 고기와 생선을 지킨다', 'cooking zoology', 'salt', 'food_05 food_06 food_18', 'r_fish_cure', '보급품'),
 ('ferment', '발효와 숙성', '시간이 맛을 만든다', 'cooking chemistry', '', 'food_10 food_19', 'r_aged_cheese', ''),
 ('brew', '양조', '곡식과 과일을 술로 바꾼다', 'brewing', 'ferment', 'food_07 food_08', 'r_wine r_beer r_sake', ''),
 ('distill', '증류와 통 숙성', '끓여 모으고 참나무통에 재운다', 'brewing chemistry', 'brew sugar', '', 'r_sugar_rum r_vintage_wine r_aged_beer', ''),
 ('salt', '소금 증발지', '볕과 바람으로 소금을 얻는다', 'chemistry', '', 'food_16 food_17 c_23', '', '보급품'),
 ('sugar', '설탕 정제', '사탕수수 즙을 맑게 끓인다', 'chemistry agronomy', 'press', 'food_12 c_35', '', ''),
 ('spice', '향신료 감별과 배합', '산지와 등급을 코로 가른다', 'botany trade_craft', '', 'food_11 food_20 c_25', 'r_spice_blend', ''),
 ('leafcure', '찻잎·콩 덖기', '덖고 볶아 먼 길을 견디게 한다', 'botany cooking', 'spice', 'food_13', 'r_tea_cure', ''),
 ('loom', '물레와 베틀', '실을 고르게 잣고 천을 짠다', 'textiles', '', 'cloth_21 cloth_23 cloth_27', 'r_cloth_wool r_cloth_cotton', '돛천'),
 ('sericulture', '양잠', '누에를 길러 비단을 얻는다', 'textiles biology', 'loom', 'cloth_24 c_26', '', ''),
 ('dye', '매염 염색', '백반으로 색을 붙든다', 'textiles chemistry', 'loom', 'cloth_22', 'r_dye', ''),
 ('tanning', '무두질', '날가죽을 부드럽고 질기게 한다', 'chemistry zoology', '', 'cloth_25 cloth_26 cloth_28', 'r_leather r_fur_goods', ''),
 ('frame', '목골과 기와', '기둥과 들보로 집을 세운다', 'architecture', '', 'home_29 home_31 home_32 home_33', '', ''),
 ('masonry', '벽돌과 석회', '굽고 쌓아 불을 이긴다', 'civil_engineering mineralogy', 'frame', 'home_30 home_34 home_35', '', ''),
 ('dome', '아치와 돔', '돌의 무게를 곡선으로 흘려보낸다', 'architecture geometry', 'masonry', 'c_16 c_17 c_18 c_19 c_20 c_21', '', ''),
 ('carving', '석조 조각', '망치와 끌로 돌에 숨을 넣는다', 'sculpture', 'masonry', '', 'r_marble_carving', ''),
 ('waterwork', '수로와 펌프', '물을 끌어오고 더러운 물을 내보낸다', 'civil_engineering', 'masonry', 'public_49 public_51 c_03 c_04', '', '배수 펌프'),
 ('polder', '풍차 간척', '바람으로 바닷물을 퍼내 땅을 얻는다', 'civil_engineering agronomy', 'waterwork watermill', 'food_02 c_29', '', ''),
 ('sawmill', '풍차 제재', '바람으로 톱을 돌려 널을 켠다', 'mechanics forestry', 'watermill', 'home_36', 'r_timber_plank', '선체 널'),
 ('cabinet', '가구 세공', '귀한 나무를 짜 맞춘다', 'crafts forestry', 'sawmill', '', 'r_fine_wood', ''),
 ('carvel', '맞댄이음 선체', '널을 맞대어 큰 배를 짓는다', 'shipbuilding geometry', 'loom forge', 'industry_43 c_24', '', '큰 배'),
 ('crane', '발바퀴 기중기', '사람 몇이 큰 짐을 들어 올린다', 'civil_engineering mechanics', 'frame', 'industry_48', '', '짐 싣기'),
 ('beacon', '등대와 부표', '밤바다에 길을 낸다', 'navigation optics', 'masonry', 'public_59', '', '야간 항해'),
 ('forge', '단조', '달군 쇠를 두드려 벼린다', 'metallurgy', '', 'industry_38', 'r_smelt_iron', '선체 못'),
 ('furnace', '용광로', '높은 불로 광석을 녹인다', 'metallurgy mining', 'forge', 'industry_39 c_34', 'r_smelt_copper', '대포'),
 ('refine', '금은 정련', '섞인 쇠붙이를 갈라 낸다', 'metallurgy chemistry', 'furnace', '', 'r_silver_coin', ''),
 ('jewel', '보석과 뼈 세공', '깎고 박아 빛을 낸다', 'crafts geometry', 'refine', '', 'r_jewelry r_amber_craft r_ivory_carving', ''),
 ('powder', '화약 알갱이 만들기', '고르게 터지는 화약을 만든다', 'chemistry gunnery', 'refine', 'industry_42', 'r_gunpowder', '대포'),
 ('glass', '유리 불기', '녹은 모래에 숨을 불어 넣는다', 'chemistry crafts', '', 'industry_40 c_28', 'r_glass', ''),
 ('lens', '렌즈 연마', '빛을 모으고 벌린다', 'optics', 'glass', '', 'r_fine_glass', '망원경'),
 ('kiln', '고온 가마', '흙을 돌처럼 굽는다', 'crafts chemistry', 'masonry', 'industry_41', '', ''),
 ('perfume', '향료 증류', '꽃과 나무의 향을 뽑는다', 'medicinal_botany chemistry', 'glass', '', 'r_perfume', ''),
 ('apothecary', '약재 조제', '재고 달여 약을 짓는다', 'pharmacology medicinal_botany', '', 'c_15', 'r_ginseng_medicine', '선원 치료'),
 ('anatomy', '해부와 외과', '몸속을 알고 상처를 꿰맨다', 'medicine biology', 'apothecary', 'public_52 c_13 c_14', '', '선원 치료'),
 ('hygiene', '검역과 목욕', '병을 항구 밖에서 멈춘다', 'public_health', 'waterwork', 'public_50 c_01 c_02', '', '역병 막기'),
 ('oil_lamp', '기름 정제', '그을음 없는 불을 얻는다', 'chemistry sailing_craft', '', '', 'r_whale_oil', '야간 항해'),
 ('printing', '활판 인쇄', '같은 책을 수백 권 찍는다', 'linguistics mechanics', 'press forge', 'industry_45', 'r_resin', '지식 퍼짐'),
 ('academy', '학교와 서원', '배움을 다음 세대로 잇는다', 'philology', '', 'public_57 c_09 c_10', '', '지식 퍼짐'),
 ('ledger', '복식 부기', '들어온 돈과 나간 돈을 맞춘다', 'commerce mathematics', '', 'home_37 public_60 industry_46 c_05 c_22 c_27', '', '장부'),
 ('port_law', '항구법과 계량', '저울과 규칙을 하나로 맞춘다', 'law commerce', 'ledger', 'industry_47 public_54 c_08', '', '관세'),
 ('council', '시정 제도', '도시가 스스로 살림을 꾸린다', 'political_science', 'port_law', 'public_53 c_06 c_07', '', '치안'),
 ('star_nav', '천문 항법', '별의 높이로 위도를 잰다', 'navigation trigonometry', '', '', '', '먼 항로'),
 ('projection', '해도 도법', '둥근 바다를 평평한 종이에 옮긴다', 'cartography trigonometry', 'star_nav printing', '', '', '해도'),
 ('squadron', '함대 진형', '여러 배가 한 몸처럼 싸운다', 'naval_warfare gunnery', 'powder carvel', '', '', '함대전'),
 # 정치·예술·문화·학문(오너 15:32 "기술표 정치 예술 문화 학문 은?")
 ('village_pact', '마을 약속', '어른들이 모여 물길과 품앗이를 정한다', 'ethics', '', '', '', ''),
 ('city_ledger', '도시 살림 장부', '거둔 것과 쓴 것을 광장에 내붙인다', 'political_science mathematics', 'council ledger', 'public_56 food_04', '', '세금'),
 ('embassy', '외교 문서', '말과 도장으로 먼 나라와 약속한다', 'political_science linguistics', 'council', '', '', '동맹'),
 ('charter', '의회와 헌장', '다스리는 이도 지켜야 할 글을 남긴다', 'law political_science', 'city_ledger printing', '', '', '치안'),
 ('song', '노래와 춤', '장단에 맞춰 함께 일하고 논다', 'art', '', '', '', '사기'),
 ('pigment', '물감 만들기', '돌과 벌레와 풀에서 빛깔을 얻는다', 'painting chemistry', '', '', '', ''),
 ('perspective', '원근법', '평평한 판에 깊은 거리를 그린다', 'painting geometry', 'pigment', '', '', ''),
 ('engraving', '판화', '한 번 새겨 여러 장을 찍는다', 'art crafts', 'perspective printing', '', '', '해도'),
 ('stagecraft', '무대와 극장', '움직이는 배경 앞에서 이야기를 펼친다', 'art mechanics', 'song perspective', '', '', ''),
 ('rites', '명절과 의례', '철마다 모여 고마움을 나눈다', 'religious_studies', '', 'public_61', '', '사기'),
 ('feast', '잔치 상차림', '고장의 맛을 한 상에 차린다', 'cooking anthropology', 'curing', '', '', ''),
 ('collection', '박물 수집', '먼 곳의 것을 모아 이름을 붙인다', 'zoology archaeology', 'dome', 'public_58', '', ''),
 ('exposition', '박람회', '여러 나라의 솜씨를 한자리에 겨룬다', 'commerce history', 'collection port_law', '', '', ''),
 ('letters', '글자와 셈', '아이들이 처음 배우는 두 가지', 'linguistics mathematics', '', '', '', ''),
 ('translation', '번역과 필사', '다른 말로 쓰인 앎을 옮겨 적는다', 'linguistics philology', 'academy', 'c_11 c_12', '', '지식 퍼짐'),
 ('experiment', '실험과 관찰', '되풀이해 보고 적는다', 'physics philosophy', 'academy glass', '', '', '연구'),
 ('society', '학술원', '학자들이 모여 논문을 돌려 읽는다', 'philosophy historiography', 'experiment printing', '', '', '연구'),
 # 빠졌던 바탕 기술(오너 15:42 "부족한 거 없어?") — 얻는 기술 → 손질 기술로 자원과 잇는다
 ('husbandry', '목축과 품종', '좋은 짐승을 골라 대를 잇는다', 'zoology agronomy', '', '', '', ''),
 ('grafting', '접붙이기와 온실', '한 뿌리에 두 열매를 맺게 한다', 'agronomy botany', 'manure', '', '', ''),
 ('mining', '갱도 채굴', '버팀목을 세우고 물을 퍼내며 판다', 'mining geology', 'forge', '', '', ''),
 ('papermaking', '종이 뜨기', '껍질과 헌 천을 풀어 얇게 뜬다', 'crafts botany', '', '', '', ''),
 ('clockwork', '시계와 태엽', '톱니와 태엽으로 때를 센다', 'mechanics metallurgy', 'forge lens', '', '', ''),
 ('caravan', '길과 역참', '짐승과 수레가 쉬어 가며 내륙을 잇는다', 'geography commerce', '', '', '', ''),
 ('insurance', '해상 보험과 은행', '잃을 때를 여럿이 나누어 진다', 'economics law', 'ledger port_law', '', '', ''),
 ('fishing', '그물과 주낙', '물때와 고기 길에 맞춰 내린다', 'oceanography zoology', '', '', '', ''),
 ('rigging', '밧줄과 돛', '꼬고 깁고 매어 바람을 붙잡는다', 'sailing_craft textiles', 'loom', 'industry_44', '', ''),
 ('cannon', '대포 주조', '종 만드는 솜씨로 포신을 붓는다', 'gunnery metallurgy', 'furnace powder', '', '', ''),
 ('diving', '잠수와 인양', '종을 뒤집어 쓰고 가라앉은 배에 닿는다', 'oceanography physics', 'rigging', '', '', ''),
 ('midwifery', '산파와 아기 돌보기', '새 목숨을 여럿이 함께 받는다', 'medicine public_health', '', '', '', ''),
 ('seahealth', '뱃사람 건강', '신 열매와 맑은 물로 긴 뱃길을 버틴다', 'medicine cooking', 'apothecary curing', '', '', ''),
 ('watch', '야경과 소방', '밤마다 등을 들고 불씨를 살핀다', 'law ethics', 'village_pact', 'public_55', '', ''),
 ('drill', '창과 총 진형', '긴 창과 총이 한 몸으로 움직인다', 'military_science geometry', 'fortress powder', '', '', ''),
 ('cavalry', '기병 조련', '말과 사람이 함께 발을 맞춘다', 'military_science zoology', 'husbandry forge', '', '', ''),
 ('supply', '병참 수레', '굶지 않는 군대가 멀리 간다', 'military_science commerce', 'caravan', '', '', '보급품'),
 ('marine', '배 위 싸움 훈련', '흔들리는 갑판에서 버티고 건너뛴다', 'naval_warfare', 'rigging', '', '', '접현전'),
 ('signal', '함대 신호기', '깃발과 등불로 배끼리 말한다', 'naval_warfare optics', 'beacon marine', '', '', '함대전'),
 ('civil_exam', '벼슬아치 뽑기', '집안보다 셈과 글로 관리를 고른다', 'political_science law', 'letters council', '', '', ''),
 ('fortress', '성곽 축성', '각진 벽으로 빈틈없이 지킨다', 'military_science geometry', 'masonry', '', '', ''),
 ('instrument', '악기 제작', '나무와 줄과 가죽에서 소리를 꺼낸다', 'art crafts', 'song cabinet', '', '', ''),
 ('costume', '고장 옷차림', '옷 한 벌에 고장과 나이와 하는 일을 담는다', 'textiles anthropology', 'loom', '', '', ''),
 ('calendar', '달력과 천문대', '해와 달을 재어 씨 뿌릴 날을 정한다', 'astronomy mathematics', 'letters', '', '', ''),
 ('hunting', '사냥과 덫', '발자국을 읽고 필요한 만큼만 잡는다', 'zoology ecology', '', '', '', ''),
 ('logging', '벌목과 숲 가꾸기', '벤 자리에 다시 심는다', 'forestry', '', '', '', ''),
 ('herbgarden', '약초밭 가꾸기', '약이 되는 풀을 담장 안에 모은다', 'medicinal_botany botany', '', '', '', ''),
]
D = {d['id']: d for d in K['disciplines']}
B = {b['id'].removeprefix('b_'): b for b in K['buildings']}
R = {r['id']: r for r in K['recipes']}
def tier(i, seen=()):
    assert i not in seen, ('돌고 도는 학문', i)
    q = [x for x in (D[i].get('parent'), FUSE.get(i)) if x]
    return 1 + max((tier(x, seen + (i,)) for x in q), default=0)
out = {'note': __doc__, 'domains': K['domains'], 'disciplines': [], 'planned': [{k: p.get(k) for k in ('id', 'name', 'parent', 'domain', 'summary')} for p in K['planned']], 'techs': [], 'buildings': [], 'goods': []}
used_b, used_r, bad = {}, {}, []
for t in T:
    i, name, line, need, after, bs, rs, ship = t
    need, after, bs, rs = need.split(), after.split(), bs.split(), rs.split()
    for x in need:
        if x not in D: bad.append((i, '없는 학문', x))
    for x in after:
        if x not in [q[0] for q in T]: bad.append((i, '없는 기술', x))
    for x in bs:
        if x not in B or x in used_b: bad.append((i, '건물', x))
        used_b[x] = i
    for x in rs:
        if x not in R or x in used_r: bad.append((i, '가공품', x))
        used_r[x] = i
    out['techs'].append({'id': i, 'name': name, 'line': line, 'needs': need, 'after': after, 'buildings': bs, 'goods': rs, 'ship': ship})
miss = [B[x]['name'] for x in B if x not in used_b] + [r['output'] for r in K['recipes'] if r['id'] not in used_r]
for d in K['disciplines']:
    i = d['id']
    out['disciplines'].append({'id': i, 'name': d['name'], 'domain': K['domainOf'][i], 'parent': d.get('parent'), 'with': FUSE.get(i), 'kind': 'special' if i in FUSE else 'basic', 'tier': tier(i), 'summary': d.get('summary', ''),
        'facilities': K['facilities'].get(i, []), 'techs': [t['id'] for t in out['techs'] if i in t['needs']], 'goods_up': K['goods'].get(i, [])})
out['buildings'] = [{'id': x, 'name': b['name'], 'category': b['category'], 'minLevel': b['minLevel'], 'where': b['where'], 'effect': b['effect'], 'tech': used_b.get(x)} for x, b in B.items()]
out['goods'] = [{'id': r['id'], 'name': r['output'], 'from': r['inputs'], 'building': r['building'], 'minLevel': r['minLevel'], 'tech': used_r.get(r['id'])} for r in K['recipes']]
lone = [d['name'] for d in out['disciplines'] if not d['techs'] and not any(x['with'] == d['id'] or x['parent'] == d['id'] for x in out['disciplines'])]
print('학문', len(D), '전문', len(FUSE), '기술', len(T), '건물', len(used_b), '/', len(B), '가공품', len(used_r), '/', len(R)); print('막다른 학문(기술도 다음 학문도 없음):', lone)
if bad or miss: sys.exit('빠진 고리: %s %s' % (bad, miss))
json.dump(out, open(P + '/data/science_tree.json', 'w'), ensure_ascii=False, indent=1)

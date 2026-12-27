#!/usr/bin/env python3
"""항구 구역과 발전(data/port_growth.json). 구역 스물넷(바다·물가·성안·성문 밖·내륙)과 항구 181곳의 자원 길을 만든다.
항구 특산품(원본 Ports.produces)을 거꾸로 따라가 어디서 나는지(어장·밭·광산…) 정하고, 원본 가공법(ProductionChains)과 건물 최소 단계로 1~5단계를 채운다.
내륙에서 오는 자원은 길(강배·수레·노새·낙타·야크)로 이어진다. 값·생산량 숫자는 만들지 않는다. 게임 연결 전 설계 자료."""
import json, os, sys, hashlib
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = json.load(open(P + '/data/ports.json')); N = json.load(open(P + '/data/nation_tech.json')); R = json.load(open(P + '/data/port_regions.json'))
# 구역: 이름, 둘레, 나타나는 단계, 한 줄
Z = {
 'fishery': ['어장', 'sea', 1, '그물배와 자망, 갈매기'], 'salt': ['염전', 'sea', 1, '볕에 말리는 네모 소금밭'], 'reef': ['산호·진주 바다', 'sea', 1, '잠수부와 작은 배'],
 'quay': ['하역 부두', 'water', 1, '짐꾼·기중기·쌓인 통'], 'fisher': ['어민 마을', 'water', 1, '그물 말리는 장대, 염장 통'], 'yard': ['조선소', 'water', 2, '갈비뼈 드러난 배, 톱밥, 송진 솥'], 'store': ['창고 거리', 'water', 2, '도르래 달린 긴 창고'], 'customs': ['세관·계량소', 'water', 2, '저울과 도장'], 'fort': ['등대·포대', 'water', 3, '바다를 보는 돌벽과 불'],
 'market': ['시장 거리', 'town', 1, '특산품 가판, 흥정 소리'], 'home': ['서민 마을', 'town', 1, '빨래·우물·아이들'], 'holy': ['종교 구역', 'town', 1, '종소리·기도 소리, 가장 높은 지붕'], 'civic': ['광장·관청', 'town', 2, '깃발·포고문·분수'], 'public': ['공공·의술', 'town', 2, '우물·목욕탕·병원·구빈원'], 'guild': ['장인 골목', 'town', 2, '깨끗한 손일: 옷·책·세공'], 'inn': ['여관·놀이', 'town', 2, '선원 노래, 탁자 놀이'], 'learn': ['학문 구역', 'town', 3, '서원·도서관·관측대'], 'foreign': ['외국인 거리', 'town', 3, '다른 나라 상관과 깃발'], 'rich': ['상인 저택', 'town', 4, '안뜰·담장·마차'], 'bank': ['거래소 거리', 'town', 4, '장부·환전·시세판'],
 'gate': ['성문·역참', 'edge', 2, '수레·노새 줄, 통행패'], 'smell': ['물가 공업', 'edge', 2, '무두질·염색·양조: 하류'], 'fire': ['불 공업', 'edge', 2, '대장간·가마·유리: 바람 아래'],
 'farm': ['밭·논', 'inland', 1, '철마다 빛깔이 바뀌는 들'], 'orchard': ['과수원·특산밭', 'inland', 1, '포도·올리브·차·향신료'], 'pasture': ['목장', 'inland', 1, '양·소·말'], 'forest': ['숲·벌목장', 'inland', 1, '도끼 소리, 뗏목'], 'mine': ['광산·채석장', 'inland', 1, '갱도·물레·광차'], 'river': ['강나루', 'inland', 2, '강배와 뗏목이 닿는 곳'], 'inland': ['내륙 장터 마을', 'inland', 3, '닷새마다 서는 장'], 'caravan': ['대상 숙소', 'inland', 3, '낙타와 짐, 먼 길 손님']}
FROM = {'fishery': 'fish whale_oil ambergris sealskin capture_mahi capture_swordfish', 'reef': 'coral pearls pearl_shell', 'salt': 'salt', 'farm': 'rice maize potato cotton linen indigo sugar beer sake rum', 'orchard': 'apple brazilwood cinnamon cloves cochineal cocoa coffee dates ginseng nutmeg olive_oil palm_oil pepper raisins saffron spice tea vanilla wine silk lacquer',
 'pasture': 'cheese milk wool leather', 'forest': 'camphor ebony fur kauri logwood mahogany sandalwood sandalwood_hi timber', 'mine': 'coal copper gems gold iron jade marble nitrate silver tin guano amber', 'caravan': 'carpet feathers gum_arabic incense ivory', 'fire': 'glass porcelain', 'guild': 'cloth'}
SITE = {g: s for s, l in FROM.items() for g in l.split()}
raw = [g for g in G['Goods'] if not g.startswith(('p_', 'b_'))]
miss = [g for g in raw if g not in SITE]
if miss: sys.exit('나는 곳이 없는 교역품: %s' % miss)
BZ = {'quay': 'industry_48 c_24', 'fisher': 'food_05 food_06', 'yard': 'industry_43 industry_44', 'store': 'food_03 food_11 c_27 c_25', 'customs': 'industry_47', 'fort': 'public_59', 'market': 'food_13 food_14 food_17 food_18 food_19 food_20 cloth_28 public_60 c_05 c_22 c_23', 'home': 'home_29 home_32 home_33 public_49 public_51 c_04', 'holy': 'public_61 c_16 c_17 c_18 c_19 c_20 c_21', 'civic': 'food_04 public_53 public_54 public_55 c_03 c_06 c_07 c_08',
 'public': 'public_50 public_52 public_56 c_01 c_02 c_13 c_14 c_15', 'guild': 'cloth_21 cloth_23 cloth_24 cloth_26 cloth_27 industry_45 food_10 c_26', 'inn': 'home_37', 'learn': 'public_57 public_58 c_09 c_10 c_11 c_12', 'foreign': '', 'rich': 'home_30', 'bank': 'industry_46', 'gate': 'home_31', 'smell': 'food_07 food_08 food_09 food_12 cloth_22 cloth_25 c_30 c_35', 'fire': 'industry_38 industry_40 industry_41 industry_42 home_34 c_28',
 'farm': 'food_01 food_02 food_15 c_29 c_31 c_32 c_33', 'forest': 'home_36', 'mine': 'home_35 industry_39 c_34', 'salt': 'food_16'}
ZB = {b: z for z, l in BZ.items() for b in l.split()}
if set(ZB) ^ set(N['buildings']): sys.exit('구역 없는 건물: %s' % (set(ZB) ^ set(N['buildings'])))
KIN = {'atlantic_europe': 'portugal', 'mediterranean': 'venice', 'north_sea': 'netherlands', 'red_sea': 'ottoman', 'east_asia': 'china', 'southeast_asia': 'malabar', 'south_asia': 'malabar', 'east_africa': 'swahili', 'west_africa': 'swahili', 'americas': 'new_spain'}
TYPE = {'portugal': 'hill', 'spain': 'hill', 'venice': 'hill', 'france': 'hill', 'netherlands': 'canal', 'england': 'canal', 'denmark': 'canal', 'sweden': 'canal', 'ottoman': 'bazaar', 'china': 'axis', 'korea': 'axis', 'japan': 'axis', 'malabar': 'coral', 'swahili': 'coral', 'new_spain': 'plaza'}
PORT_TYPE = {'venice': 'canal', 'bangkok': 'canal', 'osaka': 'canal', 'batavia': 'canal', 'ningbo': 'canal', 'recife': 'canal', 'basra': 'canal'}   # 물길로 사는 항구(나라 꼴보다 먼저)
ROAD = {'hill': '노새', 'canal': '강배', 'bazaar': '낙타', 'axis': '수레와 강배', 'coral': '짐꾼과 나귀', 'plaza': '짐꾼과 노새'}
# 자리(가로 -180~180, 세로 0 물가 → 안쪽). 강은 오른쪽을 흘러 내려온다
BASE = {'salt': [-178, -26, -128, -4], 'fishery': [-116, -44, -30, -14], 'reef': [36, -44, 106, -16], 'fort': [126, -30, 158, -4],
 'fisher': [-150, 12, -104, 34], 'yard': [-98, 12, -52, 32], 'quay': [-46, 12, 34, 24], 'customs': [40, 12, 66, 28], 'store': [72, 12, 122, 32],
 'market': [-34, 30, 34, 56], 'foreign': [40, 34, 80, 58], 'inn': [-76, 38, -40, 60], 'home': [-150, 40, -82, 84], 'guild': [40, 62, 84, 88],
 'civic': [-32, 62, 32, 84], 'public': [-76, 66, -38, 90], 'bank': [86, 38, 122, 60], 'learn': [-34, 90, 8, 112], 'holy': [14, 92, 58, 118], 'rich': [-88, 96, -40, 122], 'gate': [-22, 126, 22, 142],
 'smell': [150, 14, 178, 56], 'fire': [150, 62, 178, 104], 'river': [150, 110, 178, 130],
 'farm': [-178, 92, -98, 136], 'orchard': [-92, 130, -30, 160], 'pasture': [-178, 142, -98, 182], 'inland': [-30, 162, 30, 186], 'caravan': [38, 130, 88, 150], 'forest': [96, 136, 178, 160], 'mine': [96, 164, 178, 186]}
OVER = {'axis': {'civic': [-32, 90, 32, 116], 'learn': [-34, 62, -2, 84], 'holy': [40, 92, 88, 122], 'public': [2, 62, 34, 84]}, 'bazaar': {'market': [-34, 30, 34, 72], 'civic': [-32, 76, 8, 96], 'holy': [12, 76, 36, 112], 'learn': [-34, 100, 8, 120]}, 'plaza': {'civic': [-32, 60, 32, 72], 'holy': [-26, 76, 26, 104], 'learn': [32, 92, 66, 116]}, 'coral': {'holy': [-34, 88, 0, 108], 'learn': [6, 90, 40, 112]}, 'canal': {'holy': [-34, 88, 4, 112], 'learn': [10, 90, 52, 114]}, 'hill': {}}
OVER['axis']['public'] = [-76, 66, -38, 90]
bad = []
for k, o in OVER.items():
    r = list({**BASE, **o}.items())
    for i, (a, p) in enumerate(r):
        for b, q in r[i + 1:]:
            if p[0] < q[2] and q[0] < p[2] and p[1] < q[3] and q[1] < p[3]: bad.append((k, a, b))
if bad: sys.exit('겹치는 구역: %s' % bad)
nm = {g: v['name'] for g, v in G['Goods'].items()}
out = {}
for p, v in G['Ports'].items():
    n = v['country'] if v['country'] in N['nations'] else KIN[R[p]]
    ty = PORT_TYPE.get(p, TYPE[n]); res = {}
    for g in v['produces']:
        if g in SITE: res.setdefault(SITE[g], []).append(g)
    crafts = []   # 원본 가공법 가운데 이 항구 재료로 되는 것
    for i, r in N['goods'].items():
        have = [g for g in r['from'] if g in v['produces']]
        b = next((b for b, d in N['buildings'].items() if d['name'] == r['building'] and (n in d['at'])), None) if 'building' in r else None
        if have: crafts.append([i, r['min'], ZB.get(next((b for b, d in N['buildings'].items() if d['name'] == r['building']), ''), 'guild'), have])
    blds = {z: sorted([[d['min'], b] for b, d in N['buildings'].items() if ZB[b] == z and n in d['at']]) for z in Z}
    zones = {}
    for z, q in Z.items():
        if z in ('salt', 'reef', 'mine', 'forest', 'orchard', 'pasture', 'caravan') and z not in res:
            if z == 'caravan' and ty == 'bazaar': pass
            elif z in ('forest', 'pasture'): zones[z] = 3; continue      # 특산이 아니어도 도시가 크면 땔감·고기가 필요하다
            else: continue
        zones[z] = q[2]
    out[p] = {'type': ty, 'kin': n, 'flip': int(hashlib.md5(p.encode()).hexdigest(), 16) % 2, 'zones': zones, 'res': res, 'craft': [[c[0], c[1], c[2], c[3]] for c in sorted(crafts, key=lambda c: c[1])], 'b': {z: l for z, l in blds.items() if l and z in zones}, 'road': ROAD[ty] if any(z in res for z in ('mine', 'forest', 'pasture', 'orchard', 'caravan')) else ''}
json.dump({'note': __doc__, 'zones': Z, 'base': BASE, 'over': OVER, 'ports': out}, open(P + '/data/port_growth.json', 'w'), ensure_ascii=False, separators=(',', ':'))
inland = sum(any(z in q['res'] for z in ('mine', 'forest', 'pasture', 'orchard', 'farm', 'caravan')) for q in out.values())
print('항구', len(out), '내륙 자원이 있는 항구', inland, '바다 자원', sum(any(z in q['res'] for z in ('fishery', 'reef', 'salt')) for q in out.values()), '가공 줄', sum(len(q['craft']) for q in out.values()))
print('자원 없는 항구', [G['Ports'][p]['name'] for p, q in out.items() if not q['res']])

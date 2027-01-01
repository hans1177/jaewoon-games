#!/usr/bin/env python3
"""발전 표(data/growth_table.json): 나무 아홉(농업·공예·상업·바다·의술·정치·예술·문화·학문) × 발전 1~5단계. 칸 = 기술 → 건축 → 직업 → 교역품.
기술 92·건물 96·직업 56·가공품 33·명품 15 가 한 번씩 꼭 들어간다(빠지면 실패). new=True 는 빈 단계를 잇느라 새로 제안한 이름이다(원본에 없음, 값·효과 없음)."""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = json.load(open(P + '/data/nation_tech.json')); G = json.load(open(P + '/data/ports.json'))['Goods']
F = {'agri': '농업', 'craft': '공예', 'commerce': '상업', 'sea': '바다', 'medicine': '의술', 'politics': '정치', 'art': '예술', 'culture': '문화', 'learning': '학문'}
ST = {1: 'husbandry fishing rigging hunting logging herbgarden watermill salt curing ferment frame masonry forge loom ledger spice waterwork village_pact song rites letters', 2: 'cavalry supply marine mining papermaking caravan midwifery watch costume council granary press brew tanning port_law sawmill beacon carvel apothecary hygiene academy carving pigment feast', 3: 'signal civil_exam grafting fortress instrument calendar manure sugar polder distill sericulture dye dome cabinet furnace refine glass kiln leafcure crane oil_lamp star_nav anatomy powder city_ledger embassy perspective translation', 4: 'drill clockwork insurance cannon diving seahealth jewel lens perfume projection printing squadron engraving collection experiment', 5: 'charter stagecraft exposition society'}
stage = {t: s for s, l in ST.items() for t in l.split()}
T = {t['id']: t for t in N['techs']}
if set(stage) != set(T): sys.exit('단계 없는 기술 %s' % (set(stage) ^ set(T)))
for t in T.values():
    for a in t['after']:
        if stage[a] > stage[t['id']]: sys.exit('앞선 기술이 더 늦다: %s ← %s' % (t['name']['ko'], T[a]['name']['ko']))
FREE = {'watchman': 'politics', 'farmer': 'agri', 'shepherd': 'agri', 'porter': 'commerce', 'grocer': 'commerce', 'washer': 'medicine', 'fisher': 'sea', 'oyster': 'sea', 'deckhand': 'sea'}
JF = {'cartographer': 'sea', 'shipwright': 'sea', 'ropemaker': 'sea', 'sailmaker': 'sea', 'netmaker': 'sea', 'musketeer': 'sea', 'officer': 'sea', 'jeweler': 'art'}
BRAND = {'art': '', 'culture': '', 'politics': '', 'learning': '', 'agri': 'aged_cheese vintage_wine sugar_rum aged_beer sake', 'craft': 'cloth_cotton cloth_wool smelt_copper leather fine_glass', 'commerce': 'tea_cure spice_blend', 'medicine': 'ginseng_medicine'}
NEW = {('agri', 4): ['씨앗 고르기', '시험 밭·종자 창고', '농학자', ''], ('agri', 5): ['산지 이름과 등급', '명산지 조합관', '감정사', ''],
 ('craft', 5): ['태엽과 톱니', '시계탑', '', '탁상시계'], ('commerce', 4): ['환어음', '', '환전상', ''], ('commerce', 5): ['바닷길 보험', '국제 상관 거리', '보험 중개인', ''],
 ('sea', 1): ['나무배 짓기', '작은 배 대는 곳', '', ''], ('sea', 5): ['먼 바다 큰 배', '왕립 조선창', '조선 설계사', ''], ('medicine', 4): ['약초 도감', '약초원', '약초학자', ''], ('medicine', 5): ['의학 강의', '의학교', '의학 교수', ''], ('politics', 1): ['', '마을 회관', '', ''], ('politics', 3): ['', '외국 사절관', '사절', ''], ('politics', 4): ['호적과 지적도', '등기소', '측량 서기', ''], ('politics', 5): ['', '의사당', '', ''],
 ('art', 1): ['', '놀이마당', '', ''], ('art', 2): ['', '물감 공방', '', ''], ('art', 3): ['', '화실', '', '그림 두루마리'], ('art', 4): ['', '판화 공방', '판화가', ''], ('art', 5): ['', '극장', '배우', ''], ('culture', 2): ['', '잔치 마당', '잔치 요리사', ''], ('culture', 3): ['', '', '', '향로와 제기'], ('culture', 4): ['', '', '수집가', ''], ('culture', 5): ['', '박람회장', '안내인', ''], ('learning', 1): ['', '글방', '', ''], ('learning', 3): ['', '번역원', '', ''], ('learning', 4): ['', '', '', '']}
C = {(f, s): {'tech': [], 'build': [], 'job': [], 'good': []} for f in F for s in range(1, 6)}
for t in T.values(): C[t['field'], stage[t['id']]]['tech'].append([t['name']['ko'], 0])
seen = set()
for i, b in N['buildings'].items():
    c = C[T[b['tech']]['field'], max(b['min'], stage[b['tech']])]['build']
    if b['name'] not in [x[0] for x in c]: c.append([b['name'], 0])
    seen.add(i)
jobs = {}
for i, j in N['jobs'].items():
    f = JF.get(i) or (T[j['tech']]['field'] if j['tech'] else FREE.get(i))
    if not f: sys.exit('나무 없는 직업 ' + i)
    C[f, max(j['stage'], stage.get(j['tech'], 1))]['job'].append([j['name']['ko'], 0])
for i, g in N['goods'].items():
    t = next(t for t in T.values() if i in t['goods']); C[t['field'], max(g['min'], stage[t['id']])]['good'].append([g['name'], 0])
used = set()
for f, l in BRAND.items():
    for k in l.split():
        for g, v in G.items():
            if g.startswith('b_') and g.endswith(k) and g not in used: C[f, 5]['good'].append([v['name'], 2]); used.add(g)
left = [g for g in G if g.startswith('b_') and g not in used]
if left: sys.exit('자리 없는 명품 %s' % left)
for k, v in NEW.items():
    for n, q in zip(('tech', 'build', 'job', 'good'), v):
        if q: C[k][n].append([q, 1])
for k, l in {('sea', 4): ['천문대'], ('learning', 4): ['연구소'], ('art', 5): ['미술관'], ('culture', 4): ['박물관'], ('learning', 5): ['학술원']}.items():   # 원본 KnowledgeTree.Landmarks
    C[k]['build'] += [[x, 0] for x in l]
empty = [(F[f], s, n) for (f, s), c in C.items() for n in ('tech', 'build', 'job') if not c[n]]
json.dump({'note': __doc__, 'fields': F, 'stage': stage, 'cells': [{'field': f, 'stage': s, **c} for (f, s), c in C.items()]}, open(P + '/data/growth_table.json', 'w'), ensure_ascii=False, indent=0)
print('빈 칸:', empty)
print('합계', {n: sum(len([x for x in c[n] if x[1] != 1]) for c in C.values()) for n in ('tech', 'build', 'job', 'good')}, '새 제안', sum(len([x for x in c[n] if x[1] == 1]) for c in C.values() for n in c))

#!/usr/bin/env python3
"""세부 분류(data/catalog/*.txt → data/catalog.json, docs/CATALOG.md): 자원·학문·기술을 대분류 → 소분류 → 세부로. 오너 2026-12-27 15:34 "자원 기준부터 추가하면 볼륨 언제나 펌핑 가능하게 디테일 분류".
늘리는 법: txt 한 줄에 이름 하나를 더 적고 이 도구를 돌린다. 기술·건물·직업·완성품은 소분류에서 물려받는다. 끊어진 것·겹친 것·빠진 것이 있으면 실패한다."""
import collections, json, os, re, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
N, B, S, D = J('nation_tech'), J('base_resources'), J('science_tree'), J('ports')
FN = dict(zip(['agri', 'craft', 'commerce', 'sea', 'medicine', 'politics', 'art', 'culture', 'learning'], ['농업', '공예', '상업', '바다', '의술', '정치', '예술', '문화', '학문']))
T = {t['name']['ko']: t for t in N['techs']}; DN = {d['name']: d for d in S['disciplines']}; BD = {b['name'] for b in N['buildings'].values()}; JB = {j['name']['ko'] for j in N['jobs'].values()}; PO = {v['name'] for v in D['Ports'].values()}; BR = {r['name']: r for r in B['rows']}
bad = []; ok = lambda c, *m: c or bad.append(' '.join(map(str, m)))
def rows(n): return [l.split('|') for l in open(f'{P}/data/catalog/{n}.txt').read().split('\n') if l and l[0] != '#']
def items(s): return [x.strip() for x in s.split(',') if x.strip()]
def once(l, w):
    for k, n in collections.Counter(l).items(): ok(n == 1, w, '겹침', k)
def base(s):   # 이름에 띄어쓰기가 있어 긴 것부터 맞춘다
    o = []
    while s:
        k = next((x for x in sorted(BR, key=len, reverse=True) if s.startswith(x)), None)
        if not k: ok(False, '모르는 대표 자원', s); break
        o.append(k); s = s[len(k):].strip()
    return o
R = []
for g, sub, get, t, b, j, fin, rep, more in rows('자원'):
    ok(get in T, sub, '얻는 기술', get); ok(t in T, sub, '기술', t); ok(b in BD, sub, '건물', b); ok(j in JB, sub, '직업', j); v = []
    for x in items(more):
        n, _, p = x.partition('@'); ok(p in PO, sub, n, '항구', p); v.append({'name': n, 'port': p})
    R.append({'group': g, 'sub': sub, 'get': T[get]['id'] if get in T else '', 'get_name': get, 'tech': T[t]['id'] if t in T else '', 'tech_name': t, 'build': b, 'job': j, 'make': fin.split('·'), 'base': base(rep.strip()), 'more': v})
once([b for r in R for b in r['base']] + [m['name'] for r in R for m in r['more']], '자원'); ok({b for r in R for b in r['base']} == set(BR), '빠진 대표 자원', set(BR) - {b for r in R for b in r['base']})
def two(n, src, w):
    o = [{'group': g, 'name': k, 'items': items(v)} for g, k, v in rows(n)]; once([x['name'] for x in o], w); ok({x['name'] for x in o} == set(src), w, '빠짐/남음', set(src) ^ {x['name'] for x in o})
    for x in o: once(x['items'], x['name']); ok(x['group'] in FN.values(), w, x['name'], x['group'])
    return o
K, H = two('학문', DN, '학문'), two('기술', T, '기술')
for x in H: ok(FN[T[x['name']]['field']] == x['group'], '기술', x['name'], '나무가 다름')
USE = json.load(open(P + '/data/catalog/기술_자원.json'))   # 품종 표에 바로 안 나오는 기술도 무슨 자원을 쓰는지
direct = {r['get_name'] for r in R} | {r['tech_name'] for r in R}; subs = {r['sub'] for r in R}
for t in T: ok(t in direct or USE.get(t), '자원과 안 이어진 기술', t)
for t, l in USE.items(): [ok(x in subs, '기술_자원', t, x) for x in l]; ok(t in T, '기술_자원 없는 기술', t)
for x in H: x['uses'] = list(dict.fromkeys([r['sub'] for r in R if x['name'] in (r['get_name'], r['tech_name'])] + USE.get(x['name'], [])))
# 해금: 학문 → (연구) → 얻는 기술 → 새 품종 → 손질 기술·건물 → 완성품. 바탕 자원과 지금 있는 교역품은 잠그지 않는다(오너 15:46)
DK = {d['id']: d['name'] for d in S['disciplines']}; TI = {t['id']: t for t in N['techs']}
for r in R:
    if r['get'] and r['tech']: r['unlock'] = {'study': TI[r['get']]['needs'], 'tech': r['get'], 'tier': TI[r['get']]['tier'], 'then': r['tech'], 'ways': ['우리 나라가 연구한다', '아는 나라에서 배운다', '이름난 항구에 직접 간다']}
# 새 품종이 물려받는 틀과, 한 번에 더하는 볼륨 묶음(오너 15:47 "나중에 볼륨 추가 자연스럽게")
MV = set(re.findall(r'^\t"(\w+)":', open(P + '/scripts/work_moves.gd').read().split('const JOBS')[1][:9000], re.M)); FR = {}
for sub, a, b, when, rare, card, line in rows('자원_틀'):
    ok(a in MV and b in MV, '틀', sub, '움직임', a, b); ok(card in DN, '틀', sub, '학문', card); ok(rare in ('흔함', '보통', '귀함', '보배'), '틀', sub, rare); ok('{것}' in line and '{항구}' in line, '틀', sub, '글틀')
    FR[sub] = {'get_move': a, 'make_move': b, 'season': when, 'rare': rare, 'card': card, 'errand': line}
ok(set(FR) == subs, '틀 빠짐/남음', set(FR) ^ subs)
for r in R: r['frame'] = FR.get(r['sub'], {})
def josa(w, l):   # 를·은·이·과 를 이름 끝 받침에 맞춘다
    e = (ord(w[-1]) - 0xAC00) % 28 != 0
    for a, b in (('을', '를'), ('은', '는'), ('이라는', '라는'), ('이 ', '가 '), ('이라', '라')): l = l.replace('{것}' + a, w + (a if e else b))
    if e and (ord(w[-1]) - 0xAC00) % 28 != 8: l = l.replace('{것}으로', w + '으로')
    return l.replace('{것}으로', w + '로').replace('{것}', w)
SEED = [{'name': m['name'], 'port': m['port'], 'sub': r['sub'], 'group': r['group'], 'tech': r['get_name'], 'build': r['build'], 'job': r['job'], 'make': r['make'], **{k: v for k, v in r['frame'].items() if k != 'errand'}, 'errand': josa(m['name'], r['frame'].get('errand', '')).replace('{항구}', m['port'])} for r in R for m in r['more']]
VN = {x['name'] for x in SEED}; HI = {i for x in H for i in x['items']}; PK = []
for n, story, a, b, c_, d, f, at in rows('묶음'):
    for l, src, w in ((items(a), VN, '품종'), (items(b), set(T), '기술'), (items(c_), BD, '건물'), (items(d), JB, '직업'), (items(f), HI, '잔치')): [ok(x in src, '묶음', n, w, x) for x in l]
    PK.append({'name': n, 'story': story, 'res': items(a), 'tech': items(b), 'build': items(c_), 'job': items(d), 'fest': items(f), 'at': at})
SAY = {x[0]: x[1] for x in rows('자원_설명')}; once([x[0] for x in rows('자원_설명')], '자원_설명')
ok(set(SAY) == VN, '설명 빠짐/남음', set(SAY) ^ VN)
for x in SEED: x['line'] = SAY.get(x['name'], '')
EFF = {x[0]: (x[1], x[2]) for x in rows('학문_영향')}; ok(set(EFF) == set(DN), '영향 빠짐/남음', set(EFF) ^ set(DN))
# 건축·정치·문화: 대분류 → 소분류 → 세부(이름=참고 문서), 소분류마다 학문·기술·자원·단계를 잇는다
LK = {(x[0], x[1]): x[2:] for x in rows('분류_연결')}; MORE = {}
for w in ('건축', '정치', '문화'):
    MORE[w] = []
    for g, sub, l in rows(w):
        it = [[y.strip() for y in x.split('=', 1)] for x in l.split(';')]; k = LK.pop((w, sub), None); ok(k, '분류_연결 빠짐', w, sub)
        if not k: continue
        ok(k[0] in DN, w, sub, '학문', k[0]); ok(k[1] in T, w, sub, '기술', k[1]); us = items(k[2]); [ok(u in subs, w, sub, '자원', u) for u in us]; ok(k[3] in '12345', w, sub, '단계', k[3])
        MORE[w].append({'group': g, 'sub': sub, 'items': [x[0] for x in it], 'ref': {x[0]: x[1] for x in it}, 'study': k[0], 'tech': k[1], 'uses': us, 'stage': int(k[3]), 'see': k[4]})
    once([i for x in MORE[w] for i in x['items']], w); once([x['sub'] for x in MORE[w]], w)
ok(not LK, '분류_연결 남음', list(LK))
ERA = {x[0]: (int(x[1]), x[2]) for x in rows('시대')}; ALL_N = {i for w in MORE for x in MORE[w] for i in x['items']} | {x['name'] for x in SEED}   # 1517년에 아직 없는 이름
for k, (y, _) in ERA.items(): ok(k in ALL_N, '시대 표에만 있는 이름', k); ok(y > 1517, '시대', k, y)
for x in SEED:
    if x['name'] in ERA: x['since'], x['before'] = ERA[x['name']]
# 들여오기: 다른 대륙 자원을 우리 땅에. 기후는 이름난 항구의 식생(landforms.json)에서 저절로 안다
IMP = {x[0]: x[1:] for x in rows('자원_들여오기')}; ok(set(IMP) == subs, '들여오기 빠짐/남음', set(IMP) ^ subs)
for k, x in IMP.items(): ok(x[0] in ('심기', '기르기', '본뜨기', '찾기', '못 옮김'), '들여오기', k, x[0]); ok(x[1] in T, '들여오기', k, '기술', x[1]); ok(x[2] in ('한 철', '몇 해', '십 년'), '들여오기', k, x[2])
LF = J('landforms'); VEG = {D['Ports'][q]['name']: LF[q]['veg'] for q in D['Ports'] if q in LF}; CN = {'temperate': '온대', 'med': '지중해', 'boreal': '추운 땅', 'heath': '서늘한 들', 'eastasia': '동아시아', 'bamboo': '덥고 비 많은 땅', 'jungle': '열대 숲', 'palm': '열대 바닷가', 'savanna': '더운 들', 'eucalypt': '마른 들', 'desert': '사막'}
KINV = {'temperate': 'temperate eastasia heath med boreal', 'med': 'med temperate eucalypt desert', 'boreal': 'boreal heath temperate eastasia', 'heath': 'heath temperate boreal', 'eastasia': 'eastasia temperate bamboo med', 'bamboo': 'bamboo eastasia jungle palm', 'jungle': 'jungle palm bamboo savanna', 'palm': 'palm jungle savanna bamboo', 'savanna': 'savanna palm eucalypt desert jungle', 'eucalypt': 'eucalypt savanna med', 'desert': 'desert med savanna'}
for x in SEED:
    m = IMP.get(x['sub']); v = VEG.get(x['port'], 'temperate')
    if m: x['bring'] = {'way': m[0], 'tech': m[1], 'time': m[2], 'hard': m[3], 'climate': [CN[q] for q in KINV[v].split()] if m[0] in ('심기', '기르기') else [], 'ports': sum(w in KINV[v].split() for w in VEG.values()) if m[0] in ('심기', '기르기') else 0}
FC = {}   # 생활 시설 다섯 단계(오너 16:32 "모든 생활시설도 단계별로")
for f, lv, look, plot, hand, power, tech in rows('시설_단계'):
    ok(tech in T, '시설', f, '기술', tech); FC.setdefault(f, []).append({'lv': int(lv), 'look': look, 'plots': int(plot), 'hands': int(hand), 'power': int(power), 'tech': tech})
for f, l in FC.items(): ok([x['lv'] for x in l] == [1, 2, 3, 4, 5], '시설', f, '단계가 다섯이 아님'); ok(all(a['plots'] <= b['plots'] and a['power'] < b['power'] for a, b in zip(l, l[1:])), '시설', f, '단계마다 커지지 않음')
if bad: sys.exit('\n'.join(bad))
c = {'자원': [len({r['group'] for r in R}), len(R), len(BR), sum(len(r['more']) for r in R)], '학문': [9, len(K), 0, sum(len(x['items']) for x in K)], '기술': [9, len(H), 0, sum(len(x['items']) for x in H)]}
TU = {x['name']: x['uses'] for x in H}
for x in K:   # 학문 하나의 물결: 뿌리 → 전문 → 기술 → 자원 → 건물·직업 → 문화·예술 → 거리
    d = DN[x['name']]; ts = [t for t in N['techs'] if d['id'] in t['needs']]
    x['root'] = [DK[q] for q in (d['parent'], d['with']) if q]; x['branch'] = [q['name'] for q in S['disciplines'] if d['id'] in (q['parent'], q['with'])]; x['tier'] = d['tier']
    x['tech'] = [t['name']['ko'] for t in ts]; x['res'] = list(dict.fromkeys(u for t in ts for u in TU[t['name']['ko']])); x['build'] = [N['buildings'][b]['name'].split('(')[0] for t in ts for b in t['buildings']]
    x['culture'], x['street'] = EFF[x['name']]
for w, l in MORE.items(): c[w] = [len({x['group'] for x in l}), len(l), 0, sum(len(x['items']) for x in l)]
json.dump({'note': __doc__, 'resource': R, 'study': K, 'craft': H, 'seeds': SEED, 'packs': PK, 'facility': FC, 'era': ERA, 'building': MORE['건축'], 'politics': MORE['정치'], 'culture': MORE['문화'], 'count': c}, open(P + '/data/catalog.json', 'w'), ensure_ascii=False, indent=0)
full = lambda x: x[2] + x[3]
seats = full(c['자원']) * 6 + full(c['학문']) * 3 + full(c['기술']) * 3
UNLOCK = ''.join(f"| {' · '.join(DK[x] for x in TI[t]['needs'])} | {TI[t]['name']['ko']} | {' · '.join(r['sub'] for r in R if r['get'] == t)} |\n" for t in dict.fromkeys(r['get'] for r in R))
BRING = ''.join(f"| **{w}** | {' · '.join(k + '(' + x[2] + ')' for k, x in IMP.items() if x[0] == w)} |\n" for w in ('심기', '기르기', '본뜨기', '찾기', '못 옮김'))
PACKS = ''.join(f"| **{x['name']}** | {x['story']} | {' · '.join(x['res'])} | {' · '.join(x['tech'])} | {' · '.join(x['build'])} / {' · '.join(x['job'])} | {' · '.join(x['fest'])} | {x['at']} |\n" for x in PK)
DRAFT = ''.join(f"- **{x['name']}** ({x['port']} · {x['season']} · {x['rare']}): {x['tech']} → {x['build']} → {' · '.join(x['make'])}. “{x['errand']}”\n" for x in SEED[::29])
md = f'''# 세부 분류 — 콘텐츠를 언제든 늘리는 틀 (자동 생성: tools/catalog.py)

**늘리는 법**: `data/catalog/자원.txt`·`학문.txt`·`기술.txt` 한 줄에 이름을 더 적고 `python3 tools/catalog.py`. 나머지는 소분류에서 물려받는다.

| | 대분류 | 소분류 | 세부 | 하나마다 나오는 자리 |
|---|---|---|---|---|
| 자원 | {c['자원'][0]} | {c['자원'][1]} | {full(c['자원'])} (바탕 {c['자원'][2]} + 새 품종 {c['자원'][3]}) | 얻는 장면 · 교역품 · 공방 제법 · 지식 카드 · 심부름 · 항구 특산 |
| 학문 | 9 | {c['학문'][1]} | {c['학문'][3]} | 수업 · 지식 카드 · 책이나 편지 |
| 기술 | 9 | {c['기술'][1]} | {c['기술'][3]} | 공방 제법 · 건물 겉모습 · 일하는 움직임 |

지금 적힌 것만으로 콘텐츠 자리 **{seats}개**. 새 품종은 모두 제안이며 게임에 들어간 것은 `docs/STATUS_BOARD.md` 에서 본다.

## 볼륨 더하는 순서
1. **묶음 하나를 고른다**(아래 표). 이야기·자원·기술·건물·직업·잔치가 한 덩어리라서 따로 놀지 않는다.
2. 묶음에 없는 것을 더하고 싶으면 `자원.txt` 의 맞는 줄에 `이름@항구` 를 적는다. 얻는 움직임, 만드는 움직임, 제철, 귀한 정도, 카드 학문, 심부름 첫 문장까지 `자원_틀.txt` 에서 저절로 나온다(`data/catalog.json` 의 `seeds`).
3. 도구를 돌린다. 끊어진 것·겹친 것이 있으면 멈추고 이름을 알려 준다.
4. 그림(GPT) → 3D → 게임 연결 → 현황판 색 바꾸기. 하나라도 빠지면 현황판에 노랑으로 남는다.
5. 값·보상 숫자는 로블록스 원본에서만 가져온다. 원본에 없으면 오너에게 묻는다.

### 볼륨 묶음 {len(PK)}
| 묶음 | 이야기 | 새 자원 | 기술 | 건물 · 직업 | 잔치 | 자리 |
|---|---|---|---|---|---|---|
{PACKS}
### 저절로 나오는 초안(보기)
{DRAFT}
## 들여오기 (다른 대륙 자원을 우리 땅에)
씨앗·묘목·산 짐승·솜씨를 배로 가져와 우리 항구에서 연구한다. 기후가 맞으면 새 특산이 되고, 안 맞으면 온실이 있어야 한다. 성공하면 원래 산지와 경쟁한다.

| 길 | 갈래 |
|---|---|
{BRING}
## 해금 (학문 → 기술 → 자원)
- 바탕 자원과 지금 사고파는 교역품 122개는 **잠그지 않는다**. 새 품종만 해금된다.
- 길은 셋: 우리 나라가 연구한다 · 아는 나라에서 배운다 · 이름난 항구에 직접 간다.
- 아직 게임에서 켜지 않았다(서막 뒤).

| 배울 학문 | 열리는 기술 | 얻게 되는 새 자원 갈래 |
|---|---|---|
{UNLOCK}
## 자원
'''
for g in dict.fromkeys(r['group'] for r in R):
    md += f'\n### {g}\n| 소분류 | 바탕 자원 | 새 품종(이름난 항구) | 얻는 기술 → 손질 기술 → 건물 → 직업 → 완성품 |\n|---|---|---|---|\n' + ''.join(f"| **{r['sub']}** | {' · '.join(r['base']) or '—'} | {' · '.join(m['name'] + '(' + m['port'] + ')' for m in r['more'])} | {r['get_name']} → {r['tech_name']} → {r['build']} → {r['job']} → {' · '.join(r['make'])} |\n" for r in R if r['group'] == g)
for w, l in (('학문', K), ('기술', H)):
    md += f'\n## {w}\n'
    for g in FN.values(): md += f'\n### {g}\n' + ''.join(f"- **{x['name']}**: {' · '.join(x['items'])}{(' ← ' + ' · '.join(x['uses'])) if x.get('uses') else ''}\n" for x in l if x['group'] == g)
NA = {v['name']: v.get('country', '') for v in D['Ports'].values()}
sm = '''# 학문의 물결 (자동 생성: tools/catalog.py)

학문이 한 단계 자라면 **기술만 열리는 게 아니라 자원·문화·예술·건물까지 바뀐다**. 바탕 학문 둘이 만나 전문 학문이 갈라져 나온다.

| 단계 | 플레이어가 하는 일 | 항구에서 보이는 것 |
|---|---|---|
| 1 관심 | 주제 카드 한 장을 모은다 | 그 이야기를 하는 주민이 생긴다 |
| 2 배움 | 주제를 절반 모은다 | 잇는 기술이 우리 나라 연구 목록에 오른다 |
| 3 전문 | 바탕 학문 둘을 모두 3단계까지 | 전문 학문이 갈라지고 새 자원이 열린다 |
| 4 꽃핌 | 학술회에 논문을 낸다 | 노래·그림·잔치에 그 학문이 스민다 |
| 5 이름난 고장 | 다른 나라에 가르친다 | 거리와 건물 겉모습이 바뀐다 |

아직 게임에서 켜지 않았다(서막 뒤). 단계 수치는 로블록스 원본의 학문·학술회 규칙(academy.gd)을 쓴다.
'''
for g in FN.values():
    sm += f'\n## {g}\n| 학문 | 뿌리 | 갈라져 나올 전문 | 열리는 기술 | 자원 | 문화·예술 | 건물과 거리 |\n|---|---|---|---|---|---|---|\n' + ''.join(f"| **{x['name']}** | {' + '.join(x['root']) or '바탕'} | {' · '.join(x['branch']) or '—'} | {' · '.join(x['tech']) or '—'} | {' · '.join(x['res'][:6]) or '—'} | {x['culture']} | {x['street']} |\n" for x in K if x['group'] == g)
open(P + '/docs/STUDY_WAVES.md', 'w').write(sm)
rm = f'# 자원 장부 — {full(c["자원"])}가지 (자동 생성: tools/catalog.py)\n\n한 가지마다 한 줄. ● 바탕 자원(게임에 있음) · ○ 새 품종(제안). 고치는 곳: `data/catalog/자원.txt`, `자원_설명.txt`, `자원_틀.txt`, `tools/base_resources.py`.\n'
for g in dict.fromkeys(r['group'] for r in R):
    rm += f'\n## {g}\n'
    for r in [r for r in R if r['group'] == g]:
        m = IMP[r['sub']]; rm += f"\n### {r['sub']}\n**들여오기**: {m[0]} · 돕는 기술 {m[1]} · {m[2]} · {m[3]}\n\n{r['get_name']} → {r['tech_name']} → {r['build']} → {r['job']} → {' · '.join(r['make'])} · 카드 학문 {r['frame']['card']}\n\n| | 이름 | 한 줄 | 때 | 귀한 정도 | 이름난 항구 |\n|---|---|---|---|---|---|\n"
        rm += ''.join(f"| ● | **{b}** | {BR[b]['how']} | {BR[b]['season']} | {r['frame']['rare']} | {' · '.join(BR[b]['ports']) or '바다'} |\n" for b in r['base']) + ''.join(f"| ○ | {x['name']} | {x['line']} | {x['season']} | {x['rare']} | {x['port']} |\n" for x in SEED if x['sub'] == r['sub'])
RF = json.load(open(P + '/data/catalog/refs.json')) if os.path.exists(P + '/data/catalog/refs.json') else {}
def link(w, i):   # 이름 뒤에 참고 문서
    r = RF.get(w, {}).get(i); return f"[{i}]({r['url']})" if r else i
os.makedirs(P + '/docs/encyclopedia', exist_ok=True); EN = {'건축': 'BUILDINGS', '정치': 'POLITICS', '문화': 'CULTURE'}
for w, l in MORE.items():
    em = f"# {w} 분류 — 대분류 {c[w][0]} · 소분류 {c[w][1]} · 세부 {c[w][3]} (자동 생성: tools/catalog.py)\n\n고치는 곳: `data/catalog/{w}.txt`(이름=참고 문서 제목), `data/catalog/분류_연결.txt`(학문·기술·자원·단계). 이름을 누르면 참고 문서가 열린다.\n"
    for g in dict.fromkeys(x['group'] for x in l):
        em += f'\n## {g}\n| 소분류 | 세부 | 학문 → 기술 | 쓰는 자원 | 단계 | 항구에서 보이는 것 |\n|---|---|---|---|---|---|\n' + ''.join(f"| **{x['sub']}** | {' · '.join(link(w, i) for i in x['items'])} | {x['study']} → {x['tech']} | {' · '.join(x['uses'])} | {x['stage']} | {x['see']} |\n" for x in l if x['group'] == g)
    open(P + f'/docs/encyclopedia/{EN[w]}.md', 'w').write(em)
fm = '# 생활 시설 다섯 단계 (자동 생성: tools/catalog.py)\n\n고치는 곳: `data/catalog/시설_단계.txt`. 생산 힘은 크기 비교일 뿐 게임 값이 아니다. 필지 수는 3D 규모(scripts/port_country.gd)가 그대로 읽는다.\n'
for f, l in FC.items(): fm += f'\n## {f}\n| 단계 | 모습 | 필지 | 일손 | 생산 힘 | 기술 |\n|---|---|---|---|---|---|\n' + ''.join(f"| {x['lv']} | {x['look']} | {x['plots']} | {x['hands']} | {'■' * x['power']} | {x['tech']} |\n" for x in l)
open(P + '/docs/FACILITIES.md', 'w').write(fm)
open(P + '/docs/RESOURCES.md', 'w').write(rm); open(P + '/docs/CATALOG.md', 'w').write(md); print('세부 분류', c, '콘텐츠 자리', seats)
if len(sys.argv) > 1:
    col = {'밭': '#93843a', '열매': '#7f9a3f', '숲': '#4d7a3e', '짐승': '#8a6238', '바다': '#3f7fa0', '땅속': '#5d6b78', '흙과 돌': '#9a5a3a', '약초와 물감': '#7a55a0'}; c2 = dict(zip(FN.values(), ['#7f9a3f', '#b5502f', '#c08227', '#3f7fa0', '#4f9a80', '#8467a8', '#b8597c', '#a0762e', '#4a6fb0']))
    css = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:19px/1.4 "Noto Sans KR",sans-serif;padding:20px;width:2000px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 14px;font-size:21px}table{border-collapse:separate;border-spacing:4px;width:100%}th{background:#3a2412;color:#ffdf9a;padding:9px;border-radius:7px;font-size:21px}td{background:#2a1a0e;border-radius:7px;padding:7px 11px;vertical-align:middle}td.v{width:56px;text-align:center;font:700 25px "Noto Serif KR",serif;color:#fff}td.s{font-weight:700;color:#ffe9b8;white-space:nowrap;font-size:20px}b{color:#a9dc78}.n{color:#e6d2a4}.w{color:#ffc978}</style>'
    tag = lambda g, n, c: f'<td class=v rowspan={n} style="background:{c}">{"<br>".join(g.replace(" ", ""))}</td>'
    h = css + f'<h1>자원 세부 분류 — 한 줄만 더 적으면 늘어나는 틀</h1><p>대분류 {c["자원"][0]} → 소분류 {c["자원"][1]} → 세부 {full(c["자원"])}. <b>초록 = 바탕 자원</b>, 흰 글씨 = 새로 넣을 품종(제안). 기술·건물·직업·완성품은 소분류에서 물려받는다.</p><table><tr><th></th><th>소분류</th><th>세부 품종</th><th>얻는 기술 → 손질 기술 → 건물 → 직업</th><th>완성품</th></tr>'; last = ''
    for r in R:
        h += '<tr>' + (tag(r['group'], sum(x['group'] == r['group'] for x in R), col[r['group']]) if r['group'] != last else ''); last = r['group']
        h += f"<td class=s>{r['sub']}</td><td>{' · '.join(['<b>%s</b>' % x for x in r['base']] + [m['name'] for m in r['more']])}</td><td class=n>{r['get_name']} → {r['tech_name']} → {r['build'].split('(')[0]} → {r['job']}</td><td class=w>{' · '.join(r['make'])}</td></tr>"
    open(sys.argv[1] + '_res.html', 'w').write(h + '</table>')
    h = css + f'<h1>학문·기술 세부 분류</h1><p>학문 {c["학문"][1]} → 주제 {c["학문"][3]} · 기술 {c["기술"][1]} → 기법 {c["기술"][3]}. 주제 하나는 수업·지식 카드·책이 되고, 기법 하나는 공방·건물·움직임이 된다. <b>← 초록 = 쓰는 자원</b></p><table><tr><th></th><th style="width:47%">학문 → 주제</th><th>기술 → 기법</th></tr>'
    cell = lambda l, g: ''.join(f"<div style='margin:3px 0'><span style='font-weight:700;color:#ffe9b8'>{x['name']}</span> <span class=n>{' · '.join(x['items'])}</span>{(' <b>← ' + ' · '.join(x['uses']) + '</b>') if x.get('uses') else ''}</div>" for x in l if x['group'] == g)
    for g in FN.values(): h += f'<tr>{tag(g, 1, c2[g])}<td>{cell(K, g)}</td><td>{cell(H, g)}</td></tr>'
    open(sys.argv[1] + '_know.html', 'w').write(h + '</table>')
    h = css + f'<h1>볼륨 묶음 {len(PK)} — 하나씩 꺼내 더하는 콘텐츠</h1><p>묶음마다 이야기·자원·기술·건물·직업·잔치가 한 덩어리다. 순서는 자유. 서막이 끝나면 하나씩 붙인다.</p><table><tr><th style="width:230px">묶음</th><th>이야기</th><th>새 자원</th><th>기술</th><th>건물 / 직업</th><th>잔치</th><th>자리</th></tr>' + ''.join(f"<tr><td class=s style='white-space:normal'>{x['name']}</td><td>{x['story']}</td><td><b>{' · '.join(x['res'])}</b></td><td class=n>{' · '.join(x['tech'])}</td><td class=n>{' · '.join(x['build'])}<br><span class=w>{' · '.join(x['job'])}</span></td><td>{' · '.join(x['fest'])}</td><td class=n>{x['at']}</td></tr>" for x in PK) + '</table>'
    h += '<h1 style="margin-top:26px">새 품종 하나가 저절로 물려받는 것 (보기)</h1><table><tr><th>품종</th><th>항구 · 때 · 귀한 정도</th><th>얻는 기술 → 건물 → 완성품</th><th>카드 학문</th><th>심부름 첫 문장</th></tr>' + ''.join(f"<tr><td class=s>{x['name']}</td><td>{x['port']} · {x['season']} · {x['rare']}</td><td class=n>{x['tech']} → {x['build'].split('(')[0]} → {' · '.join(x['make'])}</td><td class=n>{x['card']}</td><td class=w>{x['errand']}</td></tr>" for x in SEED[5::23]) + '</table>'
    open(sys.argv[1] + '_pack.html', 'w').write(h)
    h = css.replace('width:2000px', 'width:2600px') + f'<style>.g{{columns:4;column-gap:10px}}.k{{break-inside:avoid;background:#2a1a0e;border-radius:9px;padding:9px 12px;margin-bottom:10px}}.k h3{{font:700 22px "Noto Serif KR",serif;padding:4px 10px;border-radius:7px;color:#fff;margin-bottom:5px}}.k small{{color:#cdb78c;font-size:15px;display:block;margin-bottom:6px}}.k div{{font-size:16.5px;margin:3px 0;color:#e6d2a4}}.k i{{font-style:normal;font-weight:700;color:#ffe9b8}}.k em{{font-style:normal;color:#8fb8cc;font-size:14.5px}}</style><h1>자원 장부 — {full(c["자원"])}가지, 하나마다 한 줄</h1><p><b>초록 = 바탕 자원</b> · 노랑 = 새 품종(제안) · 파랑 = 이름난 항구</p><div class=g>'
    for r in R:
        h += f"<div class=k><h3 style='background:{col[r['group']]}'>{r['group']} · {r['sub']}</h3><small>{r['get_name']} → {r['tech_name']} → {r['build'].split('(')[0]} → {' · '.join(r['make'])}</small>" + ''.join(f"<div><b>{b}</b> {BR[b]['how']} <em>{' · '.join(BR[b]['ports'][:2])}</em></div>" for b in r['base']) + ''.join(f"<div><i>{x['name']}</i> {x['line']} <em>{x['port']}</em></div>" for x in SEED if x['sub'] == r['sub']) + '</div>'
    open(sys.argv[1] + '_all.html', 'w').write(h + '</div>')
    h = css.replace('width:2000px', 'width:2400px').replace('font:19px', 'font:17px') + '<h1>학문의 물결 — 학문이 자라면 무엇이 바뀌나</h1><p>바탕 학문 둘이 만나 <b>전문 학문</b>이 갈라지고, 기술 → 자원 → 문화·예술 → 거리까지 번진다.</p><table><tr><th></th><th>학문</th><th>뿌리 → 갈라져 나올 전문</th><th>열리는 기술</th><th>자원</th><th>문화·예술에 남는 것</th><th>건물과 거리에 보이는 것</th></tr>'; last = ''
    for x in K:
        h += '<tr>' + (tag(x['group'], sum(y['group'] == x['group'] for y in K), c2[x['group']]) if x['group'] != last else ''); last = x['group']
        h += f"<td class=s>{x['name']}</td><td class=n>{' + '.join(x['root']) or '바탕 학문'}{(' → <b>' + ' · '.join(x['branch']) + '</b>') if x['branch'] else ''}</td><td>{' · '.join(x['tech']) or '—'}</td><td class=n>{' · '.join(x['res'][:5]) or '—'}</td><td style='color:#f4b0c8'>{x['culture']}</td><td class=w>{x['street']}</td></tr>"
    open(sys.argv[1] + '_wave.html', 'w').write(h + '</table>')
    W3 = {'건축': '#b5502f', '정치': '#8467a8', '문화': '#a0762e'}
    for w, l in MORE.items():
        h = css.replace('width:2000px', 'width:2300px') + f'<h1>{w} 백과 분류 — 대분류 {c[w][0]} · 소분류 {c[w][1]} · 세부 {c[w][3]}</h1><p>소분류마다 학문 → 기술 → <b>쓰는 자원</b> → 나타나는 단계 → 항구에서 보이는 것까지 이어진다. 세부마다 참고 문서가 붙어 있다.</p><table><tr><th style="width:150px">대분류</th><th>소분류</th><th>세부</th><th>학문 → 기술</th><th>자원</th><th>단계</th><th>항구에서 보이는 것</th></tr>'; last = ''
        for x in l:
            h += '<tr>' + (f'<td rowspan={sum(y["group"] == x["group"] for y in l)} style="background:{W3[w]};color:#fff;font:700 23px Noto Serif KR,serif;text-align:center">{x["group"]}</td>' if x['group'] != last else ''); last = x['group']
            h += f"<td class=s>{x['sub']}</td><td>{' · '.join(x['items'])}</td><td class=n>{x['study']} → {x['tech']}</td><td><b>{' · '.join(x['uses'])}</b></td><td class=w style='text-align:center'>{x['stage']}</td><td class=n>{x['see']}</td></tr>"
        open(sys.argv[1] + '_' + EN[w] + '.html', 'w').write(h + '</table>')
    h = css.replace('width:2000px', 'width:2400px').replace('font:19px', 'font:17px') + '<h1>생활 시설 다섯 단계 — 규모·필지·일손·생산 힘</h1><p>항구가 자라면 시설마다 모습이 바뀌고 필지가 는다. <b>■ = 생산 힘</b>(크기 비교, 게임 값 아님)</p><table><tr><th>시설</th>' + ''.join(f'<th style="width:18%">{i}단계</th>' for i in range(1, 6)) + '</tr>'
    for f, l in FC.items(): h += f'<tr><td class=s>{f}</td>' + ''.join(f"<td>{x['look']}<br><span class=n>필지 {x['plots']} · 일손 {x['hands']}</span> <b>{'■' * x['power']}</b><br><span class=w>{x['tech']}</span></td>" for x in l) + '</tr>'
    open(sys.argv[1] + '_fac.html', 'w').write(h + '</table>')

#!/usr/bin/env python3
"""항구 특산 후보(data/port_specialty.json, docs/SPECIALTIES.md): 그 항구에서 나는 자원 × 서 있는 공방 → 새 특산물. 오너 2026-12-27 16:20.
이름·재료·공방·단계만 정한다. 값과 생산량은 만들지 않는다(원본에 있는 교역품이면 그 값을 쓰고, 없으면 오너에게 묻는다).
원본 가공법으로 이미 되는 것은 '있음', 새로 제안한 것은 '제안'으로 적는다. 게임에서는 서막 뒤에 켠다."""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
C, D, G, N, PL = J('catalog'), J('port_growth'), J('ports'), J('nation_tech'), J('port_plots'); PO = G['Ports']; GN = {k: v['name'] for k, v in G['Goods'].items()}; BN = N['buildings']; TN = {t['id']: t['name']['ko'] for t in N['techs']}
BR = {r['name']: r for r in J('base_resources')['rows']}
SUB = {}   # 교역품 id → 소분류
for r in C['resource']:
    for b in r['base']:
        for g in BR[b]['mat']: SUB[g] = r
# 만들어지는 것(data/catalog/특산_꼴.txt)과 거기 붙는 고장 솜씨 말
WHAT = {l.split('|')[0]: l.strip().split('|')[1].split(',') for l in open(P + '/data/catalog/특산_꼴.txt') if l[0] != '#' and l.strip()}
STY = {'hill': ['포도 넝쿨 무늬', '금빛 상감', '파도 무늬'], 'canal': ['튤립 무늬', '푸른 물레방아 무늬', '격자 무늬'], 'axis': ['학 무늬', '매화 무늬', '구름 무늬'], 'bazaar': ['여덟모 별무늬', '덩굴 무늬', '은실 박은'], 'coral': ['물고기뼈 무늬', '조가비 무늬', '정향꽃 무늬'], 'plaza': ['해와 달 무늬', '깃 뱀 무늬', '계단 무늬']}
miss = [g for p in PO.values() for g in p['produces'] if g in SUB and g not in WHAT and g not in ('capture_mahi', 'capture_swordfish')]
if miss: sys.exit('꼴이 없는 교역품: %s' % sorted(set(miss)))
out = {}; seen = {}
for p, v in PO.items():
    q = D['ports'][p]; have = {PL['buildings'][l[5]]: l[4] for l in PL['ports'][p]['lots'] if l[5] >= 0}; l = []
    for r in q['craft']:   # 원본 가공법: 재료가 이 항구에서 난다
        d = N['goods'][r[0]]; l.append({'name': d['name'], 'from': [GN[g] for g in r[3]], 'shop': next((b['name'] for b in BN.values() if b['name'] == d['building']), d['building']), 'stage': r[1], 'kind': '있음'})
    st = STY[q['type']]; k = 0
    for g in v['produces']:
        r = SUB.get(g)
        if not r: continue
        b = next((i for i, x in BN.items() if x['name'] == r['build']), None); lv = max(have.get(b, 0) or BN[b]['min'], 2)
        for i, m in enumerate(WHAT[g]):
            if '~' in m: m = m.replace('~', st[k % 3]); k += 1
            nm = f"{v['name']} {m}"
            if nm in seen: continue
            seen[nm] = p; l.append({'name': nm, 'from': [GN[g]], 'shop': r['build'], 'stage': min(5, lv + i), 'kind': '제안', 'tech': r['tech_name'], 'job': r['job']})
    out[p] = sorted(l, key=lambda x: (x['stage'], x['kind'] != '있음'))
bad = [PO[p]['name'] for p, l in out.items() if not l]
if bad: sys.exit('특산이 하나도 없는 항구: %s' % bad)
# 메이커: 같은 교역품이라도 품종 × 기법 × 공방 도장 × 묵힘으로 갈린다(오너 16:21)
MK = {}
for l in open(P + '/data/catalog/메이커.txt'):
    if l[0] == '#' or not l.strip(): continue
    g, a, b, shop, tech, mark = l.strip().split('|'); MK[g] = {'kinds': a.split(','), 'ways': b.split(','), 'shop': shop, 'tech': tech, 'mark': mark}
raw = {g for p in PO.values() for g in p['produces'] if not g.startswith(('p_', 'b_', 'capture_'))}; techs = set(TN.values())
err = ['메이커 없는 교역품 ' + GN[g] for g in raw - set(MK)] + ['없는 교역품 ' + g for g in set(MK) - set(GN)] + [f"{g} 기술 {m['tech']}" for g, m in MK.items() if m['tech'] not in techs]
if err: sys.exit('\n'.join(err))
for p, l in out.items():   # 그 항구가 가장 잘할 품종과 기법은 항구 이름이 씨앗
    import random; r = random.Random(p); PO[p]['mk'] = {g: [r.choice(MK[g]['kinds']), r.choice(MK[g]['ways'])] for g in PO[p]['produces'] if g in MK}
combo = sum(len(m['kinds']) * len(m['ways']) for m in MK.values()); sig = sum(len(PO[p]['mk']) for p in out)
json.dump({'note': '메이커: tools/port_specialty.py. 등급 = 0 보통 · 1 품종을 가림 · 2 기법을 익힘 · 3 특수 공방 · 4 명장 표. 값 숫자는 없다', 'goods': MK, 'home': {p: PO[p]['mk'] for p in out}}, open(P + '/data/makers.json', 'w'), ensure_ascii=False, separators=(',', ':'))
hm = f'''# 교역품별 메이커 (자동 생성: tools/port_specialty.py)

같은 교역품이라도 **품종 × 기법 × 공방 × 명장 표**로 갈린다. 교역품 {len(MK)} · 갈래 {combo} · 항구마다 으뜸 솜씨 {sig}.

| 등급 | 열리는 때 | 보이는 것 |
|---|---|---|
| 보통 | 처음부터 | 이름만 |
| 품종 | 학문이 2단계 | 품종 이름이 붙는다 |
| 기법 | 기술을 연구했다 | 기법 이름이 붙고 진열이 달라진다 |
| 특수 공방 | 그 항구에 공방이 섰다 | 공방 간판이 걸리고 상자가 바뀐다 |
| 명장 | 같은 공방에서 오래 만들었다 | 명장의 표가 찍히고 이웃 나라가 찾아온다 |

이름 짓는 법: `항구 + 품종 + 기법 + 교역품`. 예: 부산 산삼 찐 붉은 삼, 베네치아 색유리 실무늬.

| 교역품 | 품종 | 기법 | 특수 공방 | 연구 | 명장의 표 |
|---|---|---|---|---|---|
''' + ''.join(f"| **{GN[g]}** | {' · '.join(m['kinds'])} | {' · '.join(m['ways'])} | {m['shop']} | {m['tech']} | {m['mark']} |\n" for g, m in MK.items())
open(P + '/docs/MAKERS.md', 'w').write(hm); print('메이커 교역품', len(MK), '갈래', combo, '항구 으뜸 솜씨', sig)
if len(sys.argv) > 1:
    h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:17px/1.35 "Noto Sans KR",sans-serif;padding:20px;width:2200px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 12px;font-size:20px}b{color:#a9dc78}table{border-collapse:separate;border-spacing:3px;width:100%}th{background:#3a2412;color:#ffdf9a;padding:7px;border-radius:6px;font-size:19px}td{background:#2a1a0e;border-radius:6px;padding:5px 9px}.s{font-weight:700;color:#ffe9b8;white-space:nowrap}.w{color:#ffc978}.n{color:#e6d2a4}.g{display:grid;grid-template-columns:1fr 1fr;gap:12px}</style>'
    h += f'<h1>교역품별 메이커 — 같은 물건도 연구와 공방에 따라 갈린다</h1><p>보통 → <b>품종</b>(학문) → 기법(기술 연구) → <span style="color:#ffc978">특수 공방</span>(항구에 건물) → 명장의 표(오래 만들면). 교역품 {len(MK)} · 갈래 {combo}.</p><div class=g>'; it = list(MK.items()); mid = (len(it) + 1) // 2
    for part in (it[:mid], it[mid:]): h += '<table><tr><th>교역품</th><th>품종</th><th>기법</th><th>특수 공방</th><th>명장의 표</th></tr>' + ''.join(f"<tr><td class=s>{GN[g]}</td><td><b>{' · '.join(m['kinds'])}</b></td><td class=n>{' · '.join(m['ways'])}</td><td class=w>{m['shop']}</td><td class=n>{m['mark']}</td></tr>" for g, m in part) + '</table>'
    open(sys.argv[1], 'w').write(h + '</div>')
json.dump({'note': __doc__, 'ports': out}, open(P + '/data/port_specialty.json', 'w'), ensure_ascii=False, separators=(',', ':'))
n = [sum(x['kind'] == k for l in out.values() for x in l) for k in ('있음', '제안')]
md = f'# 항구 특산 후보 (자동 생성: tools/port_specialty.py)\n\n항구 {len(out)} · 원본 가공법으로 되는 것 {n[0]} · 새 제안 {n[1]}. **공방이 서야 특산이 나온다.** 값은 정하지 않았다.\n\n| 항구 | 2단계까지 | 3단계 | 4·5단계 |\n|---|---|---|---|\n'
f = lambda l: '<br>'.join(f"{'●' if x['kind'] == '있음' else '○'} {x['name']} ← {'·'.join(x['from'])} · {x['shop'].split('(')[0]}" for x in l) or '—'
md += ''.join(f"| **{PO[p]['name']}** | {f([x for x in l if x['stage'] <= 2])} | {f([x for x in l if x['stage'] == 3])} | {f([x for x in l if x['stage'] >= 4])} |\n" for p, l in out.items())
open(P + '/docs/SPECIALTIES.md', 'w').write(md); print('항구', len(out), '있음', n[0], '제안', n[1])

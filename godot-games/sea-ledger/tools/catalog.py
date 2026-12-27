#!/usr/bin/env python3
"""세부 분류(data/catalog/*.txt → data/catalog.json, docs/CATALOG.md): 자원·학문·기술을 대분류 → 소분류 → 세부로. 오너 2026-12-27 15:34 "자원 기준부터 추가하면 볼륨 언제나 펌핑 가능하게 디테일 분류".
늘리는 법: txt 한 줄에 이름 하나를 더 적고 이 도구를 돌린다. 기술·건물·직업·완성품은 소분류에서 물려받는다. 끊어진 것·겹친 것·빠진 것이 있으면 실패한다."""
import collections, json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
N, B, S, D, SB = J('nation_tech'), J('base_resources'), J('science_tree'), J('ports'), J('status_board')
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
for g, sub, t, b, j, fin, rep, more in rows('자원'):
    ok(t in T, sub, '기술', t); ok(b in BD, sub, '건물', b); ok(j in JB, sub, '직업', j); v = []
    for x in items(more):
        n, _, p = x.partition('@'); ok(p in PO, sub, n, '항구', p); v.append({'name': n, 'port': p})
    R.append({'group': g, 'sub': sub, 'tech': T[t]['id'] if t in T else '', 'tech_name': t, 'build': b, 'job': j, 'make': fin.split('·'), 'base': base(rep.strip()), 'more': v})
once([b for r in R for b in r['base']] + [m['name'] for r in R for m in r['more']], '자원'); ok({b for r in R for b in r['base']} == set(BR), '빠진 대표 자원', set(BR) - {b for r in R for b in r['base']})
def two(n, src, w):
    o = [{'group': g, 'name': k, 'items': items(v)} for g, k, v in rows(n)]; once([x['name'] for x in o], w); ok({x['name'] for x in o} == set(src), w, '빠짐/남음', set(src) ^ {x['name'] for x in o})
    for x in o: once(x['items'], x['name']); ok(x['group'] in FN.values(), w, x['name'], x['group'])
    return o
K, H = two('학문', DN, '학문'), two('기술', T, '기술')
for x in H: ok(FN[T[x['name']]['field']] == x['group'], '기술', x['name'], '나무가 다름')
seat = {f: {i[0] for i in SB['cells'][f]['disc']} for f in FN}
for x in K: ok(x['name'] in seat[next(f for f in FN if FN[f] == x['group'])], '학문', x['name'], '나무가 다름')
if bad: sys.exit('\n'.join(bad))
c = {'자원': [len({r['group'] for r in R}), len(R), len(BR), sum(len(r['more']) for r in R)], '학문': [9, len(K), 0, sum(len(x['items']) for x in K)], '기술': [9, len(H), 0, sum(len(x['items']) for x in H)]}
json.dump({'note': __doc__, 'resource': R, 'study': K, 'craft': H, 'count': c}, open(P + '/data/catalog.json', 'w'), ensure_ascii=False, indent=0)
full = lambda x: x[2] + x[3]
seats = full(c['자원']) * 6 + full(c['학문']) * 3 + full(c['기술']) * 3
md = f'''# 세부 분류 — 콘텐츠를 언제든 늘리는 틀 (자동 생성: tools/catalog.py)

**늘리는 법**: `data/catalog/자원.txt`·`학문.txt`·`기술.txt` 한 줄에 이름을 더 적고 `python3 tools/catalog.py`. 나머지는 소분류에서 물려받는다.

| | 대분류 | 소분류 | 세부 | 하나마다 나오는 자리 |
|---|---|---|---|---|
| 자원 | {c['자원'][0]} | {c['자원'][1]} | {full(c['자원'])} (바탕 {c['자원'][2]} + 새 품종 {c['자원'][3]}) | 얻는 장면 · 교역품 · 공방 제법 · 지식 카드 · 심부름 · 항구 특산 |
| 학문 | 9 | {c['학문'][1]} | {c['학문'][3]} | 수업 · 지식 카드 · 책이나 편지 |
| 기술 | 9 | {c['기술'][1]} | {c['기술'][3]} | 공방 제법 · 건물 겉모습 · 일하는 움직임 |

지금 적힌 것만으로 콘텐츠 자리 **{seats}개**. 새 품종은 모두 제안이며 게임에 들어간 것은 `docs/STATUS_BOARD.md` 에서 본다.

## 자원
'''
for g in dict.fromkeys(r['group'] for r in R):
    md += f'\n### {g}\n| 소분류 | 바탕 자원 | 새 품종(이름난 항구) | 기술 → 건물 → 직업 → 완성품 |\n|---|---|---|---|\n' + ''.join(f"| **{r['sub']}** | {' · '.join(r['base']) or '—'} | {' · '.join(m['name'] + '(' + m['port'] + ')' for m in r['more'])} | {r['tech_name']} → {r['build']} → {r['job']} → {' · '.join(r['make'])} |\n" for r in R if r['group'] == g)
for w, l in (('학문', K), ('기술', H)):
    md += f'\n## {w}\n'
    for g in FN.values(): md += f'\n### {g}\n' + ''.join(f"- **{x['name']}**: {' · '.join(x['items'])}\n" for x in l if x['group'] == g)
open(P + '/docs/CATALOG.md', 'w').write(md); print('세부 분류', c, '콘텐츠 자리', seats)
if len(sys.argv) > 1:
    col = {'밭': '#93843a', '열매': '#7f9a3f', '숲': '#4d7a3e', '짐승': '#8a6238', '바다': '#3f7fa0', '땅속': '#5d6b78', '흙과 돌': '#9a5a3a', '약초와 물감': '#7a55a0'}; c2 = dict(zip(FN.values(), ['#7f9a3f', '#b5502f', '#c08227', '#3f7fa0', '#4f9a80', '#8467a8', '#b8597c', '#a0762e', '#4a6fb0']))
    css = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:19px/1.4 "Noto Sans KR",sans-serif;padding:20px;width:2000px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 14px;font-size:21px}table{border-collapse:separate;border-spacing:4px;width:100%}th{background:#3a2412;color:#ffdf9a;padding:9px;border-radius:7px;font-size:21px}td{background:#2a1a0e;border-radius:7px;padding:7px 11px;vertical-align:middle}td.v{width:56px;text-align:center;font:700 25px "Noto Serif KR",serif;color:#fff}td.s{font-weight:700;color:#ffe9b8;white-space:nowrap;font-size:20px}b{color:#a9dc78}.n{color:#e6d2a4}.w{color:#ffc978}</style>'
    tag = lambda g, n, c: f'<td class=v rowspan={n} style="background:{c}">{"<br>".join(g.replace(" ", ""))}</td>'
    h = css + f'<h1>자원 세부 분류 — 한 줄만 더 적으면 늘어나는 틀</h1><p>대분류 {c["자원"][0]} → 소분류 {c["자원"][1]} → 세부 {full(c["자원"])}. <b>초록 = 바탕 자원</b>, 흰 글씨 = 새로 넣을 품종(제안). 기술·건물·직업·완성품은 소분류에서 물려받는다.</p><table><tr><th></th><th>소분류</th><th>세부 품종</th><th>기술 → 건물 → 직업</th><th>완성품</th></tr>'; last = ''
    for r in R:
        h += '<tr>' + (tag(r['group'], sum(x['group'] == r['group'] for x in R), col[r['group']]) if r['group'] != last else ''); last = r['group']
        h += f"<td class=s>{r['sub']}</td><td>{' · '.join(['<b>%s</b>' % x for x in r['base']] + [m['name'] for m in r['more']])}</td><td class=n>{r['tech_name']} → {r['build'].split('(')[0]} → {r['job']}</td><td class=w>{' · '.join(r['make'])}</td></tr>"
    open(sys.argv[1] + '_res.html', 'w').write(h + '</table>')
    h = css + f'<h1>학문·기술 세부 분류</h1><p>학문 {c["학문"][1]} → 주제 {c["학문"][3]} · 기술 {c["기술"][1]} → 기법 {c["기술"][3]}. 주제 하나는 수업·지식 카드·책이 되고, 기법 하나는 공방·건물·움직임이 된다.</p><table><tr><th></th><th style="width:47%">학문 → 주제</th><th>기술 → 기법</th></tr>'
    cell = lambda l, g: ''.join(f"<div style='margin:3px 0'><span style='font-weight:700;color:#ffe9b8'>{x['name']}</span> <span class=n>{' · '.join(x['items'])}</span></div>" for x in l if x['group'] == g)
    for g in FN.values(): h += f'<tr>{tag(g, 1, c2[g])}<td>{cell(K, g)}</td><td>{cell(H, g)}</td></tr>'
    open(sys.argv[1] + '_know.html', 'w').write(h + '</table>')

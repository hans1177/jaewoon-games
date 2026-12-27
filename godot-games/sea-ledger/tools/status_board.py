#!/usr/bin/env python3
"""한눈 현황(data/status_board.json): 나무 아홉 × 학문·자원·기술·건축·직업·교역품. 0 아직 · 1 일부 · 2 게임에서 됨. 오너 2026-12-27 15:29.
됨/일부의 기준: 학문 = 스팀판에서 얻을 수 있는 카드 8장 이상/1장 이상. 자원·교역품 = 사고팔 수 있고, 가공품은 만드는 과정까지 있어야 됨.
기술 = 발전 나무에서 보기만 되면 일부. 건축 = 그 건물의 일이 게임에 있으면 됨, 겉모습만 있으면 일부. 직업 = 부두에 나와 일하면 됨. 새로 만들면 아래 표를 고친다."""
import collections, json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
G, N, S, L, B, K = J('ports')['Goods'], J('nation_tech'), J('science_tree'), J('link_map'), J('base_resources'), J('knowledge')
F = ['agri', 'craft', 'commerce', 'sea', 'medicine', 'politics', 'art', 'culture', 'learning']; FN = dict(zip(F, ['농업', '공예', '상업', '바다', '의술', '정치', '예술', '문화', '학문']))
T = {t['id']: t for t in N['techs']}
BLD = {'public_60': 2, 'industry_43': 2, 'cloth_21': 2, **{k: 1 for k in 'food_01 food_03 industry_48 public_59 home_29 home_31 home_32 home_33 c_16 c_17 c_18 c_19 industry_47 public_53 public_57 c_31'.split()}}
JOB = {'porter': 2, 'fisher': 2, 'watchman': 2, 'carpenter': 2, 'deckhand': 2, 'farmer': 1, 'grocer': 1}
MADE = {'p_cloth_wool': 2}
FREE = {'watchman': 'politics', 'farmer': 'agri', 'shepherd': 'agri', 'porter': 'commerce', 'grocer': 'commerce', 'washer': 'medicine', 'fisher': 'sea', 'oyster': 'sea', 'deckhand': 'sea'}
JF = {'cartographer': 'sea', 'shipwright': 'sea', 'ropemaker': 'sea', 'sailmaker': 'sea', 'netmaker': 'sea', 'musketeer': 'sea', 'officer': 'sea', 'jeweler': 'art'}
have = set(); [have.update(J(f).get('cards', {})) for f in ('sea_cards', 'life', 'explore', 'story')]
cnt = collections.Counter(n['disc'] for n in K['nodes'] if n['id'] in have)
for i, l in K['belongs'].items():
    if i in have: cnt.update(l)
D = {d['id']: d for d in S['disciplines']}
def tree(d, seen=()):
    c = collections.Counter(T[t]['field'] for t in D[d]['techs'])
    if c: return c.most_common(1)[0][0]
    if d in L['disc_tech']: return T[L['disc_tech'][d]]['field']
    for x in D.values():
        if d in (x['parent'], x['with']) and x['id'] not in seen: return tree(x['id'], seen + (d,))
    return 'learning'
C = {f: {k: [] for k in ('disc', 'res', 'tech', 'build', 'job', 'good')} for f in F}
for d in D: C[tree(d)]['disc'].append([D[d]['name'], 2 if cnt[d] >= 8 else 1 if cnt[d] else 0])
for g, t in L['good_tech'].items():
    tier = B['tier'][g]; f = T[t]['field']
    if tier == 2: C[f]['res'].append([G[g]['name'], 0 if g.startswith('capture_') else 2])
    else: C[f]['good'].append([G[g]['name'], MADE.get(g, 1)])
nf = {'밀가루': 'agri', '밧줄': 'sea', '닥종이': 'learning', '대나무': 'craft', '코르크': 'agri', '역청': 'sea', '꿀': 'agri', '밀랍': 'sea', '유황': 'sea', '명반': 'craft', '석회': 'craft', '대황': 'medicine'}
for r in B['rows']:
    for m in r['mat_new']: C[nf[m]]['res'].append([m, 0])
for t in T.values(): C[t['field']]['tech'].append([t['name']['ko'], 1])
seen = set()
for i, b in N['buildings'].items():
    f = T[b['tech']]['field']; n = b['name'].split('(')[0]
    if (f, n) in seen: continue
    seen.add((f, n)); C[f]['build'].append([n, BLD.get(i, 0)])
for i, j in N['jobs'].items(): C[JF.get(i) or (T[j['tech']]['field'] if j['tech'] else FREE[i])]['job'].append([j['name']['ko'], JOB.get(i, 0)])
for c in C.values(): [v.sort(key=lambda x: -x[1]) for v in c.values()]
tot = {k: [sum(x[1] == s for c in C.values() for x in c[k]) for s in (2, 1, 0)] for k in ('disc', 'res', 'tech', 'build', 'job', 'good')}
json.dump({'note': __doc__, 'cells': C, 'total': tot}, open(P + '/data/status_board.json', 'w'), ensure_ascii=False, indent=0); print(tot)
KO = {'disc': '학문', 'res': '자원', 'tech': '기술', 'build': '건축', 'job': '직업', 'good': '교역품·명품'}
md = '# 현황판 (자동 생성: tools/status_board.py)\n\n🟢 게임에서 됨 · 🟡 일부만(보이거나 사고팔 수만) · ⚪ 아직. 손으로 고치지 말고 도구의 표를 고친 뒤 다시 돌린다.\n\n| | ' + ' | '.join(KO.values()) + ' |\n|' + '---|' * 7 + '\n| 합계 | ' + ' | '.join('🟢%d 🟡%d ⚪%d' % tuple(tot[k]) for k in KO) + ' |\n'
for f in F: md += '\n## %s 나무\n' % FN[f] + ''.join('- **%s**: %s\n' % (KO[k], ' · '.join('🟢🟡⚪'[2 - x[1]] + x[0] for x in C[f][k]) or '—') for k in KO)
open(P + '/docs/STATUS_BOARD.md', 'w').write(md)
if len(sys.argv) > 1:
    KN = {'disc': ['학문', '뿌리'], 'res': ['자원', '흙과 물'], 'tech': ['기술', '줄기'], 'build': ['건축', '가지'], 'job': ['직업', '가지'], 'good': ['교역품·명품', '열매']}; col = dict(zip(F, ['#7f9a3f', '#b5502f', '#c08227', '#3f7fa0', '#4f9a80', '#8467a8', '#b8597c', '#a0762e', '#4a6fb0']))
    pill = lambda x: f'<span class="p s{x[1]}">{x[0]}</span>'
    h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:17px/1.3 "Noto Sans KR",sans-serif;padding:20px;width:2400px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 14px;font-size:21px}table{border-collapse:separate;border-spacing:6px;width:100%;table-layout:fixed}th{background:#3a2412;color:#ffdf9a;padding:10px;border-radius:9px;font:700 24px "Noto Serif KR",serif}th small{display:block;font:400 16px "Noto Sans KR";color:#cdb78c}th i{font-style:normal;display:block;height:12px;border-radius:6px;overflow:hidden;margin-top:7px;background:#6d655c;text-align:left;font-size:0}th i b{display:inline-block;height:12px;vertical-align:top}td{background:#2a1a0e;border-radius:9px;padding:8px;vertical-align:top}td.f{width:74px;color:#fff;font:700 27px "Noto Serif KR",serif;text-align:center;vertical-align:middle}.p{display:inline-block;border-radius:8px;padding:3px 9px;margin:0 5px 6px 0;font-weight:700}.s2{background:#7fbf4d;color:#13240a}.s1{background:#f2c14e;color:#3a2405}.s0{background:#4b443d;color:#bdb2a2;font-weight:400}</style><h1>한눈에 보는 발전 나무 — 된 것과 안 된 것</h1><p><span class="p s2">초록 = 게임에서 됨</span><span class="p s1">노랑 = 일부만 (보이거나 사고팔 수만 있음)</span><span class="p s0">회색 = 아직</span></p><table><colgroup><col style="width:74px"><col style="width:13%"><col style="width:17%"><col style="width:15%"><col style="width:21%"><col style="width:14%"><col></colgroup><tr><th></th>'
    for k, (n, s) in KN.items():
        a = tot[k]; z = sum(a); h += f'<th>{n}<small>{s} · 됨 {a[0]} · 일부 {a[1]} · 아직 {a[2]}</small><i><b style="width:{a[0]/z*100}%;background:#7fbf4d"></b><b style="width:{a[1]/z*100}%;background:#f2c14e"></b></i></th>'
    for f in F: h += f'</tr><tr><td class=f style="background:{col[f]}">{"<br>".join(FN[f])}</td>' + ''.join('<td>' + ''.join(pill(x) for x in C[f][k]) + '</td>' for k in KN)
    open(sys.argv[1], 'w').write(h + '</tr></table>')

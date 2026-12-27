#!/usr/bin/env python3
"""건축물 단계표(docs/BUILDINGS_BY_STAGE.md): 게임 건물 96 + 발전 표 새 제안 + 시설 다섯 단계를 단계 × 구역으로 한 장에. 오너 2026-12-27 16:34 "건축물 모두 정리"."""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
N, PG, GT, C, PL = J('nation_tech')['buildings'], J('port_growth'), J('growth_table'), J('catalog'), J('port_plots'); Z = PG['zones']
zone = {}
for q in PG['ports'].values():
    for z, l in q['b'].items():
        for lv, b in l: zone.setdefault(b, z)
GRP = {'살림과 시장': ['home', 'market', 'inn', 'rich'], '물가와 일터': ['quay', 'fisher', 'yard', 'store', 'customs', 'salt', 'fishery', 'guild', 'smell', 'fire'], '나라와 이웃': ['civic', 'public', 'fort', 'gate', 'bank', 'foreign'], '믿음·배움·예술': ['holy', 'learn'], '들과 내륙': ['farm', 'orchard', 'pasture', 'forest', 'mine', 'river', 'inland', 'caravan']}
FG = {'살림과 시장': ['살림집', '먹고 자는 곳', '거리 꾸밈'], '물가와 일터': ['공방', '어장', '염전', '창고와 곳간', '세관과 항만청', '돈과 은행', '해군'], '나라와 이웃': ['나라 관청', '법과 치안', '지키는 곳', '육군', '병원과 돌봄', '우편과 소식', '물', '길과 탈것'], '믿음·배움·예술': ['믿음의 집', '배움터', '박물과 책', '공연과 놀이마당', '그림과 조각', '광장과 기념물', '뜰과 나무(조경)', '잔치터'], '들과 내륙': ['논밭', '과수원', '목장', '마을 짐승', '숲', '광산']}
G2F = {'art': '믿음·배움·예술', 'culture': '믿음·배움·예술', 'learning': '믿음·배움·예술', 'politics': '나라와 이웃', 'medicine': '나라와 이웃', 'agri': '들과 내륙', 'sea': '물가와 일터', 'craft': '물가와 일터', 'commerce': '살림과 시장'}
T = {(g, s): {'b': [], 'n': [], 'f': []} for g in GRP for s in range(1, 6)}
if set(sum(FG.values(), [])) != set(C['facility']): sys.exit('묶음에 없는 시설: %s' % (set(sum(FG.values(), [])) ^ set(C['facility'])))
for i, b in N.items():
    z = zone.get(i, 'guild'); g = next(k for k, l in GRP.items() if z in l); T[g, min(5, max(1, b['min']))]['b'].append(b['name'].split('(')[0])
for c in GT['cells']:
    for n, new in c['build']:
        if new: T[G2F[c['field']], c['stage']]['n'].append(n)
for g, l in FG.items():
    for f in l:
        for x in C['facility'][f]: T[g, x['lv']]['f'].append((f, x['look']))
SN = GT['stage'] if isinstance(GT['stage'], list) else ['어촌', '항구 마을', '항구 도시', '큰 도시', '이름난 도시']
tot = [sum(len(v['b']) + len(v['n']) + len(v['f']) for (g, s), v in T.items() if s == k) for k in range(1, 6)]
md = f'# 발전도별 건축물 (자동 생성: tools/building_stages.py)\n\n● 게임 건물 {len(N)} · ○ 새 제안 · 나머지는 시설 모습(`docs/FACILITIES.md`). 단계별 가짓수 {tot}\n'
for g in GRP:
    md += f'\n## {g}\n' + ''.join(f"\n**{s}단계** — " + ' · '.join(['●' + x for x in dict.fromkeys(T[g, s]['b'])] + ['○' + x for x in T[g, s]['n']]) + '\n' + ''.join(f'- {f}: {l}\n' for f, l in T[g, s]['f']) for s in range(1, 6))
open(P + '/docs/BUILDINGS_BY_STAGE.md', 'w').write(md); print('건축물 단계표', tot)
if len(sys.argv) > 1:
    col = dict(zip(GRP, ['#b5502f', '#3f7fa0', '#8467a8', '#a0762e', '#7f9a3f']))
    h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:17px/1.4 "Noto Sans KR",sans-serif;padding:20px;width:2600px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 12px;font-size:20px}table{border-collapse:separate;border-spacing:5px;width:100%;table-layout:fixed}th{background:#3a2412;color:#ffdf9a;padding:9px;border-radius:7px;font:700 23px "Noto Serif KR",serif}td{background:#2a1a0e;border-radius:7px;padding:8px 10px;vertical-align:top}.b{color:#a9dc78;font-weight:700}.n{color:#ffc978}.f{color:#e6d2a4;margin-top:3px}.f i{font-style:normal;color:#8fb8cc}</style>'
    h += f'<h1>발전도별 건축물 — 한 장으로</h1><p><span class=b>초록 = 게임 건물 {len(N)}</span> · <span class=n>노랑 = 새 제안</span> · 아래 글 = 시설이 그 단계에서 보이는 모습</p><table><colgroup><col style="width:62px"><col><col><col><col><col></colgroup><tr><th></th>' + ''.join(f'<th>{s}단계</th>' for s in range(1, 6)) + '</tr>'
    for g in GRP:
        h += f'<tr><td style="background:{col[g]};color:#fff;font:700 22px Noto Serif KR,serif;text-align:center;vertical-align:middle">{"<br>".join(g.replace(" ", ""))}</td>' + ''.join('<td><span class=b>' + ' · '.join(dict.fromkeys(T[g, s]['b'])) + '</span>' + (' <span class=n>' + ' · '.join(T[g, s]['n']) + '</span>' if T[g, s]['n'] else '') + ''.join(f'<div class=f><i>{f}</i> {l}</div>' for f, l in T[g, s]['f']) + '</td>' for s in range(1, 6)) + '</tr>'
    open(sys.argv[1], 'w').write(h + '</table>')

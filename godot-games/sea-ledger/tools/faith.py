#!/usr/bin/env python3
"""항구마다 1517년의 믿음과 다섯 단계 예배 건물(data/faith.json, docs/FAITH.md). 고치는 곳: data/catalog/믿음.txt. 오너 2026-12-27 16:37 "종교는 대륙마다 틀리지?" """
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D = json.load(open(P + '/data/ports.json'))['Ports']; C = {v['country'] for v in D.values()}
T, own, near, bad = [], {}, {}, []
for l in open(P + '/data/catalog/믿음.txt').read().split('\n'):
    if not l or l[0] == '#': continue
    q = l.split('|')
    if l[0] == '@':
        for p in q[1].split(','): near.setdefault(p, []).append(q[0][1:]) if p in D else bad.append('모르는 항구 ' + p)
        continue
    if len(q) != 10: bad.append('칸 수 ' + q[0]); continue
    for k in q[9].split(','):
        if k not in C and k not in D: bad.append('모르는 곳 ' + k)
        if k in own: bad.append('두 번 ' + k)
        own[k] = len(T)
    T.append({'name': q[0], 'shape': q[1], 'steps': q[2:7], 'feast': q[7], 'school': q[8]})
port = {p: own.get(p, own.get(v['country'], -1)) for p, v in D.items()}; bad += ['믿음 없는 항구 ' + p for p, i in port.items() if i < 0]
if bad: sys.exit('\n'.join(bad))
json.dump({'note': __doc__, 'kinds': T, 'ports': port, 'near': near}, open(P + '/data/faith.json', 'w'), ensure_ascii=False, separators=(',', ':'))
md = '# 항구의 믿음 (자동 생성: tools/faith.py)\n\n1517년 무렵 기준. 항구 하나에 여러 믿음이 함께 산다. 게임은 어느 믿음도 높거나 낮게 다루지 않는다.\n'
for i, t in enumerate(T): md += f"\n## {t['name']}\n" + ' → '.join(t['steps']) + f"\n\n- 명절: {t['feast']}\n- 배움·돌봄: {t['school']}\n- 항구: " + ' · '.join(D[p]['name'] + (f"({', '.join(near[p])})" if p in near else '') for p in port if port[p] == i) + '\n'
open(P + '/docs/FAITH.md', 'w').write(md); print('믿음', len(T), '항구', len(port), '이웃 믿음 있는 항구', len(near))
if len(sys.argv) > 1:
    h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:17px/1.4 "Noto Sans KR",sans-serif;padding:20px;width:2500px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 12px;font-size:20px}table{border-collapse:separate;border-spacing:4px;width:100%}th{background:#3a2412;color:#ffdf9a;padding:8px;font:700 20px "Noto Serif KR",serif}td{background:#2a1a0e;padding:7px 9px;vertical-align:top}.n{color:#ffc978;font-weight:700;width:230px}.p{color:#c9b288;font-size:15px;width:520px}i{font-style:normal;color:#8fd0c0}</style><h1>항구의 믿음 — 1517년, 땅마다 다르게</h1><p>초록 글 = 같은 항구에 함께 사는 이웃 믿음. 어느 믿음도 높거나 낮게 다루지 않는다.</p><table><tr><th>믿음</th>' + ''.join(f'<th>{i}단계</th>' for i in range(1, 6)) + '<th>큰 명절</th><th>항구</th></tr>'
    for i, t in enumerate(T): h += f"<tr><td class=n>{t['name']}</td>" + ''.join(f'<td>{x}</td>' for x in t['steps']) + f"<td>{t['feast']}</td><td class=p>" + ' · '.join(D[p]['name'] + (f" <i>{'·'.join(near[p])}</i>" if p in near else '') for p in port if port[p] == i) + '</td></tr>'
    open(sys.argv[1], 'w').write(h + '</table>')

#!/usr/bin/env python3
"""고장 주점 상차림(data/tavern_menu.json). 고치는 곳: data/catalog/주점.txt. 오너 2026-12-27 17:26 "문화별 틀리지? 메뉴 요리나 차?" """
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); L = ('ko', 'en', 'ja', 'zh_CN'); T, bad = {}, []
for l in open(P + '/data/catalog/주점.txt').read().split('\n'):
    if not l or l[0] == '#': continue
    q = l.split('|')
    if len(q) != 5: bad.append('칸 수 ' + l[:30]); continue
    m = lambda s: dict(zip(L, s.split(';')))
    for s in q[3:]:
        if len(s.split(';')) != 4: bad.append('네 언어 아님 ' + s[:30])
    if q[1]: T[q[0]] = {'name': m(q[1]), 'menu': []}
    T[q[0]]['menu'].append({'id': f"{q[0]}_{len(T[q[0]]['menu'])}", 'k': q[2], 'name': m(q[3]), 'line': m(q[4])})
if bad: sys.exit('\n'.join(bad))
json.dump({'note': __doc__, 'kinds': T}, open(P + '/data/tavern_menu.json', 'w'), ensure_ascii=False, separators=(',', ':')); print('주점', len(T), '음식', sum(len(t['menu']) for t in T.values()))

#!/usr/bin/env python3
"""항구마다 1517년 나라 정보(data/countries.json, docs/COUNTRIES.md): 대륙·다스림·벼슬·육군·해군·돈·믿음. 고치는 곳: data/catalog/나라.txt, 믿음.txt.
오너 2026-12-27 16:39 "종교 정치 나라 정보 대륙 항구별 분포도 분류", 16:40 "해군 육군 나눠서", 16:41 "행정도", 16:42 "금융"."""
import json, os, re, struct, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json')); D, F = J('ports')['Ports'], J('faith'); C = {v['country'] for v in D.values()}
KEY = ['name', 'land', 'rule', 'court', 'town', 'harbor', 'army', 'navy', 'money']; T, own, bad = [], {}, []
for l in open(P + '/data/catalog/나라.txt').read().split('\n'):
    if not l or l[0] == '#': continue
    q = l.split('|')
    if len(q) != 10: bad.append('칸 수 ' + q[0]); continue
    for k in q[9].split(','):
        if k not in C and k not in D: bad.append('모르는 곳 ' + k)
        if k in own: bad.append('두 번 ' + k)
        own[k] = len(T)
    T.append(dict(zip(KEY, q)))
port = {p: own.get(p, own.get(v['country'], -1)) for p, v in D.items()}; bad += [f"나라 정보 없음 {p} {D[p]['country']}" for p, i in port.items() if i < 0]
if bad: sys.exit('\n'.join(bad))
json.dump({'note': __doc__, 'states': T, 'ports': port}, open(P + '/data/countries.json', 'w'), ensure_ascii=False, separators=(',', ':'))
FN = lambda p: F['kinds'][F['ports'][p]]['name']; LAND = list(dict.fromkeys(t['land'] for t in T)); G = lambda s: re.sub(r'\(.*\)', '', s)
md = f'# 1517년 나라와 항구 (자동 생성: tools/countries.py)\n\n나라 {len(T)} · 항구 {len(port)}. 지금 도시 이름은 뒷날 이름인 곳도 있고, 표에는 그때 그 땅을 다스린 쪽을 적었다.\n'
for L in LAND:
    md += f'\n## {L}\n'
    for i, t in enumerate(T):
        if t['land'] == L: ps = [p for p in port if port[p] == i]; md += f"\n**{t['name']}** ({t['rule']})\n- 행정: {t['court']} → {t['town']} → 항구 {t['harbor']}\n- 육군: {t['army']} · 해군: {t['navy']} · 돈: {t['money']}\n- 항구: " + ', '.join(f"{D[p]['name']}[{FN(p)}]" for p in ps) + '\n'
open(P + '/docs/COUNTRIES.md', 'w').write(md); print('나라', len(T), {L: sum(T[i]['land'] == L for i in port.values()) for L in LAND})
if len(sys.argv) > 1:
    W, H = 1240, 640; X = lambda lon: (lon + 180) / 360 * W; Y = lambda lat: (78 - lat) / 134 * H
    RG = {'가톨릭': '#5b8fe0', '정교회': '#a07be0', '이슬람': '#4fb36b', '힌두': '#f08a3c', '불교': '#f2c33d', '중국 삼교': '#e0524a', '조선': '#e88fb0', '일본': '#d2457e', '조상과 섬의 믿음': '#a9885a', '뱃사람': '#9aa4ad'}
    def rg(n):
        for k, w in (('가톨릭', '가톨릭'), ('정교', '정교회'), ('이슬람', '이슬람'), ('힌두', '힌두'), ('남방', '불교'), ('베트남', '불교'), ('중국', '중국 삼교'), ('조선', '조선'), ('일본', '일본'), ('사람 없던', '뱃사람')):
            if n.startswith(k): return w
        return '조상과 섬의 믿음'
    RL = {'왕국': '#5b8fe0', '제국': '#e0524a', '술탄국': '#4fb36b', '상인·도시': '#f2c33d', '제후·기사단·무사': '#a07be0', '식민 거점': '#f08a3c', '부족·추장': '#a9885a', '빈 섬': '#9aa4ad'}
    def rl(r):
        for k, w in (('술탄', '술탄국'), ('제국', '제국'), ('공화국', '상인·도시'), ('도시', '상인·도시'), ('식민', '식민 거점'), ('기사단', '제후·기사단·무사'), ('제후', '제후·기사단·무사'), ('대공', '제후·기사단·무사'), ('무사', '제후·기사단·무사'), ('추장', '부족·추장'), ('부족', '부족·추장'), ('씨족', '부족·추장'), ('어른', '부족·추장'), ('빈', '빈 섬'), ('왕국', '왕국')):
            if k in r: return w
        sys.exit('모르는 다스림 ' + r)
    import base64, math

    def world(col, key, ttl):   # 땅은 바다의 장부 해도 자료(위도 비율은 메르카토르)
        y0, y1 = 0.1122594, 0.7096004; mh = W * (y1 - y0); M = lambda lat: ((0.5 - math.log(math.tan(math.pi / 4 + math.radians(lat) / 2)) / (2 * math.pi)) - y0) * W
        dots = ''.join(f'<circle cx="{X(D[p]["lon"]):.1f}" cy="{M(D[p]["lat"]):.1f}" r="6" fill="{col[key(p)]}" stroke="#140b05" stroke-width="1.4"/>' for p in port); n = {k: sum(key(p) == k for p in port) for k in col}
        return f'<div class=m><h2>{ttl}</h2><div class=l>' + ''.join(f'<span><i style="background:{c}"></i>{k} {n[k]}</span>' for k, c in col.items() if n[k]) + f'</div><svg viewBox="0 0 {W} {mh:.0f}" width="100%"><image href="LANDPNG" width="{W}" height="{mh:.1f}" preserveAspectRatio="none"/>{dots}</svg></div>'
    lp = os.path.join(os.path.dirname(sys.argv[1]), 'land.png'); land = 'data:image/png;base64,' + base64.b64encode(open(lp, 'rb').read()).decode() if os.path.exists(lp) else ''
    css = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:17px/1.4 "Noto Sans KR",sans-serif;padding:20px;width:2600px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}h2{font:700 25px "Noto Serif KR",serif;color:#ffdf9a}.g{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:12px 0}.m{background:#2a1a0e;border-radius:9px;padding:12px}.l span{margin-right:16px;font-size:18px}.l i{display:inline-block;width:14px;height:14px;border-radius:7px;margin-right:5px}table{border-collapse:separate;border-spacing:4px;width:100%}th{background:#3a2412;color:#ffdf9a;padding:7px;font:700 19px "Noto Serif KR",serif}td{background:#2a1a0e;padding:5px 8px;vertical-align:top;font-size:16px}.n{color:#ffc978;font-weight:700}.p{color:#c9b288;font-size:15px}</style>'
    open(sys.argv[1], 'w').write((css + '<h1>1517년 항구 분포 — 믿음과 다스림</h1><div class=g>' + world(RG, lambda p: rg(FN(p)), '믿음') + world(RL, lambda p: rl(T[port[p]]['rule']), '다스림의 꼴') + '</div>').replace('LANDPNG', land))
    h = css + '<h1>1517년 나라 정보 — 행정·육군·해군·돈·믿음</h1><table><tr><th>대륙</th><th>그때 다스린 쪽</th><th>꼴</th><th>중앙 벼슬</th><th>고을 벼슬</th><th>항구 벼슬</th><th>육군</th><th>해군</th><th>돈</th><th>믿음</th><th>항구</th></tr>'
    for L in LAND:
        l = [i for i, t in enumerate(T) if t['land'] == L]
        for j, i in enumerate(l): t = T[i]; ps = [p for p in port if port[p] == i]; h += '<tr>' + (f'<td rowspan={len(l)} class=n style="background:#3a2412">{L}</td>' if j == 0 else '') + f"<td class=n>{t['name']}</td>" + ''.join(f'<td>{t[k]}</td>' for k in KEY[2:]) + f"<td>{', '.join(dict.fromkeys(G(FN(p)) for p in ps))}</td><td class=p>{'·'.join(D[p]['name'] for p in ps)}</td></tr>"
    open(sys.argv[1].replace('.html', '_t.html'), 'w').write(h + '</table>')

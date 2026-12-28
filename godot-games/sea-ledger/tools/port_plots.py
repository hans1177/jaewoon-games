#!/usr/bin/env python3
"""항구 필지 자동 설계(data/port_plots.json). 땅 모양 → 길 → 필지 → 구역 → 건물 → 짓는 순서. 오너 2026-12-27 16:02 "발전도에 따른 항구 배치 필지 설계 자동화".
쓰는 법: python3 tools/port_plots.py [미리보기.html]. 규칙은 아래 TYPE·RULE, 구역 자리는 port_growth.json, 언덕은 port_relief.json 이 정한다.
필지 한 칸 = [x, 안쪽 깊이, 너비, 구역 번호, 서는 단계, 건물 번호(-1 = 집, -2 부터는 시설 -2-fac 번호), 돌림(도)]. 같은 항구는 늘 같은 설계다(항구 이름이 씨앗).
서막까지는 이 순서가 고정이고, 그 뒤 나라 경쟁(nation_race.gd)이 켜지면 같은 필지 안에서 다음에 지을 것을 고른다."""
import base64, hashlib, json, math, os, random, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
D, G, R, N = J('port_growth'), J('ports')['Ports'], J('port_relief'), J('nation_tech'); Z = D['zones']; ZI = list(Z); BI = list(N['buildings'])
# 길의 꼴: 줄 간격, 집 너비(가장 좁음·넓음), 세로길 자리, 세로길 너비, 비뚤기(도), 막다른 골목
TYPE = {'hill': (21, 12, 17, [-118, -62, 4, 66, 122], 9, 7, 0.10), 'axis': (22, 13, 17, [-144, -96, -48, 0, 48, 96, 144], 8, 0, 0.0), 'canal': (24, 9, 12, [-132, -78, -26, 26, 78, 132], 8, 1, 0.0),
        'bazaar': (19, 10, 15, [-105, -40, 12, 70, 130], 6, 11, 0.22), 'plaza': (22, 13, 18, [-126, -84, -42, 42, 84, 126], 9, 0, 0.04), 'coral': (18, 9, 14, [-110, -52, 0, 58, 116], 6, 10, 0.18)}
BIG = {'holy': 2, 'civic': 2, 'learn': 1, 'rich': 1, 'store': 1, 'foreign': 1}   # 옆 필지까지 쓰는 구역
# 이름 있는 건물 말고도 단계마다 있어야 할 시설. 시설: [자리 구역들, 이미 그 몫을 하는 구역, 처음 단계, 5단계 필지, 골고루 흩는가, 집 없이 트인 터인가]
FAC = {'먹고 자는 곳': [['inn', 'gate', 'quay'], ['inn'], 1, 5, 0, 0], '공방': [['guild', 'smell', 'fire'], ['guild', 'smell', 'fire'], 2, 13, 0, 0], '믿음의 집': [['holy'], ['holy'], 1, 4, 1, 0], 
       '나라 관청': [['civic'], ['civic'], 2, 5, 0, 0], '세관과 항만청': [['customs', 'store'], ['customs'], 2, 3, 0, 0], '법과 치안': [['civic', 'gate'], [], 2, 4, 1, 0], '지키는 곳': [['fort', 'gate'], ['fort', 'gate'], 2, 4, 1, 0], '병원과 돌봄': [['public'], [], 2, 4, 1, 0],
       '배움터': [['learn', 'holy'], ['learn'], 2, 5, 0, 0], '창고와 곳간': [['store', 'yard'], ['store'], 2, 6, 0, 0], '우편과 소식': [['gate', 'inn'], [], 3, 2, 0, 0], '공연과 놀이마당': [['inn', 'market'], [], 2, 3, 1, 0], '그림과 조각': [['guild', 'learn'], [], 3, 3, 0, 0],
       '박물과 책': [['learn', 'foreign'], [], 3, 3, 0, 0], '뜰과 나무(조경)': [['rich', 'learn'], [], 2, 6, 1, 1], '광장과 기념물': [['home', 'civic'], [], 3, 3, 1, 1],
       '돈과 은행': [['bank', 'market', 'customs'], ['bank'], 2, 3, 0, 0], '육군': [['gate', 'fort'], [], 2, 3, 0, 0], '해군': [['yard', 'fort', 'customs'], [], 2, 3, 0, 0], '잔치터': [['farm', 'gate'], [], 3, 2, 1, 1]}
FI = list(FAC); CF = J('catalog')['facility']
if [f for f in FI if f not in CF]: sys.exit('시설 표에 없는 이름')
def need(f, lv, n):   # 그 단계에 있어야 할 필지 수(작은 항구는 적게)
    _, _, v0, top, _, _ = FAC[f]; return 0 if lv < v0 else max(1, round(top * CF[f][lv - 1]['plots'] / CF[f][4]['plots'] * min(1.0, n / 160)))
def have(f, lv, lots): return sum(l[4] <= lv and (l[5] == -2 - FI.index(f) or (l[5] >= 0 and l[3] in FAC[f][1])) for l in lots)
def wells(lots):   # 우물·물통: 어느 집에서든 60 걸음 안. 필지를 안 먹고 집 앞 골목에 선다 [x, 깊이, 단계]
    out = []
    for lv in range(1, 6):
        hs = [l for l in lots if l[4] <= lv and l[1] > 3]
        while True:
            dry = [l for l in hs if all(math.hypot(l[0] - w[0], l[1] - w[1]) > 60 for w in out)]
            if len(dry) <= 0.06 * len(hs): break
            c = max(dry, key=lambda l: sum(math.hypot(l[0] - m[0], l[1] - m[1]) < 55 for m in dry)); out.append([round(c[0] + c[2] / 2), round(c[1] - 8), lv])
    return out
def furnish(lots, rect, fl):   # 집 필지를 시설로 돌린다. 단계마다 새로 서는 필지에서만 고르고, 적어도 열에 여섯은 집으로 남긴다
    n = len(lots); lack = []
    for lv in range(1, 6):
        dead = set()
        while True:   # 가장 모자란 시설부터 하나씩
            want = [f for f in FI if f not in dead and have(f, lv, lots) < need(f, lv, n)]
            if not want: break
            f = min(want, key=lambda f: (have(f, lv, lots) / need(f, lv, n), FI.index(f))); z, _, _, _, spread, _ = FAC[f]; k = next((k for k in z if k in rect), 'home'); a, b, c, e = rect.get(k, (-20, 40, 20, 90)); cx, cd = fl * (a + c) / 2, min(150, max(20, depth((b + e) / 2)))
            free = [l for l in lots if (l[4] == lv or not have(f, lv, lots) and l[4] == lv - 1) and l[5] == -1 and l[1] > 5]
            if not free or sum(l[4] <= lv and l[5] == -1 for l in lots) <= (0.5 if have(f, lv, lots) else 0.36) * sum(l[4] <= lv for l in lots) + 1:
                lack.append((f, lv)); dead.add(f); continue
            mine = [l for l in lots if l[5] == -2 - FI.index(f) or (l[5] >= 0 and l[3] in FAC[f][1])]; far = lambda l: min([math.hypot(l[0] - m[0], l[1] - m[1]) for m in mine] or [90])
            best = max(free, key=lambda l: (far(l) if spread else 0) - math.hypot(l[0] - cx, l[1] - cd) * (0.3 if spread else 1) - (60 if f == '공방' and any(m[3] == 'holy' and m[5] >= 0 and math.hypot(l[0] - m[0], l[1] - m[1]) < 34 for m in lots) else 0)); best[5] = -2 - FI.index(f); best[4] = lv
    return lack
depth = lambda z: (z - 30) * 1.35
def bend(x): return math.sin(x * 0.021) * 6 + math.sin(x * 0.047 + 1.3) * 3
def ground(p):   # 도시 자리의 높이 어림(집을 못 세울 가파른 곳·물을 거른다)
    if p not in R['ports']: return lambda x, d: 5.0
    q = base64.b64decode(R['ports'][p]['g']); nx, nz = R['nx'], R['nz']
    def f(x, d):
        i = min(nx - 1, max(0, round((x / 660 + 0.5) * (nx - 1)))); j = min(nz - 1, max(0, round((0.08 + 0.92 * d / 330) * (nz - 1)))); v = q[j * nx + i]
        return -9.0 if v == 0 else 68 * (1 - math.exp(-((v - 1) / 4) ** 2 / 150))
    return f
CANAL = {'venice': 3, 'amsterdam': 3, 'osaka': 2, 'bangkok': 3, 'batavia': 2, 'stockholm': 1, 'copenhagen': 1, 'ningbo': 2, 'recife': 1, 'basra': 2, 'rotterdam': 2, 'st_petersburg': 2, 'antwerp': 1, 'hamburg': 2}   # 물길 많은 정도
def water(p, ty, fl):   # 도시 안 물길 [x0, d0, x1, d1, 너비 …] 꺾은선. 가로 물길은 집 줄 사이, 큰 물길은 S 자
    n = CANAL.get(p, 0); out = []
    if not n: return out
    gap = TYPE[ty][0]
    for k in range(min(n, 3)): d = 9 + (3 * k + 2) * gap - 8; out.append([8, [[-186, d], [186, d]]])
    if p == 'venice': out.append([17, [[fl * (30 + 74 * math.sin(d * 0.030 + 0.4)), d] for d in range(-4, 236, 8)]])
    else: out.append([9, [[fl * 78, -4], [fl * 78, 176]]])
    if n >= 2: out.append([7, [[-fl * 78, -4], [-fl * 78, 152]]])
    return out
def river(p, g, fl):   # 내륙에서 바다로. 낮은 데를 골라 굽이친다
    pts = []; x = 206.0
    for d in range(-36, 337, 12):
        if d > 24:
            want = 206 - 44 * min(1, max(0, (d - 70) / 60)) + 16 * math.sin(d * 0.031); best = min((x + k for k in (-9, -6, -3, 0, 3, 6, 9)), key=lambda q: max(0.0, g(fl * q, d)) + abs(q - want) * 0.35); x = min(250, max(150 if d > 110 else 198, best))
        pts.append([round(fl * x), d])
    return pts
def road(ty, fl, g):   # 부두에서 성문을 지나 내륙으로. 도시 안은 세로길, 밖은 굽은 길
    c = min(TYPE[ty][3], key=abs) if ty != 'plaza' else 0; out = []
    for d in range(4, 337, 10):
        w = max(0.0, (d - 170) / 60); out.append([round(c + (bend(d * 2 + c) * 0.8 if ty == 'hill' else 0) + w * 16 * math.sin(d * 0.034 + 1.0) - fl * w * 9), d])
    return out
def seg(x, d, pts):   # 꺾은선까지 거리
    b = 1e9
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        t = min(1, max(0, ((x - ax) * (bx - ax) + (d - ay) * (by - ay)) / (((bx - ax) ** 2 + (by - ay) ** 2) or 1))); b = min(b, math.hypot(x - ax - t * (bx - ax), d - ay - t * (by - ay)))
    return b
LACK, WELL = {}, {}
def design(p):
    q = D['ports'][p]; ty = q['type']; gap, w0, w1, cross, cw, skew, dead = TYPE[ty]; r = random.Random(hashlib.md5(p.encode()).hexdigest()); fl = -1 if q['flip'] else 1; zs = q['zones']
    rect = {k: v for k, v in {**D['base'], **D['over'].get(ty, {})}.items() if k in zs}; g = ground(p); lots = []
    def zone(x, d):
        for k, (a, b, c, e) in rect.items():
            if a - 3 <= x * fl <= c + 3 and depth(b) - 4 <= d <= depth(e) + 4 and Z[k][1] in ('town', 'edge'): return k
        return 'home'
    can, riv, way = water(p, ty, fl), river(p, g, fl), road(ty, fl, g)
    cs = [c + (r.uniform(-9, 9) if ty in ('hill', 'bazaar', 'coral') else 0) for c in cross]
    for row in range(10):
        d0 = 9 + row * gap; half = 186 - row * 7 - (26 if row > 6 else 0); x = -half
        while x < half:
            w = r.uniform(w0, w1); c = x + w / 2
            hit = next((k for k in cs if abs(c - (k + (bend(d0 * 2 + k) * 0.8 if ty == 'hill' else 0))) < (w + cw) / 2 and r.random() > dead), None)   # 세로길은 비운다(막다른 골목이면 막힌다)
            if hit is not None: x += 2.5; continue
            d = d0 + (bend(c) if ty == 'hill' else r.uniform(-2.2, 2.2) if ty in ('bazaar', 'coral') else 0); h = g(c, d); slope = max(abs(g(c + 8, d) - h), abs(g(c, d + 10) - h))
            if ty == 'canal' and row % 3 == 2: d += 5   # 운하 자리
            if any(seg(c, d + 0, w_[1]) < w_[0] / 2 + (6.5 if len(w_[1]) == 2 and w_[1][0][1] == w_[1][1][1] else w / 2 + 1.5) for w_ in can) or seg(c, d, riv) < 17 + w / 2 or seg(c, d, way) < 3.2 + w / 2: x += 3.0; continue   # 물길·강·큰길
            if (h < 0 and abs(c) > 150) or slope > 15 or (abs(c) < 27 and row < 1) or (ty in ('plaza', 'axis') and abs(c) < 24 and 1 <= row <= 1): x += w; continue   # 물·벼랑·광장
            lots.append([c, d, w, zone(c, d), 0, -1, r.uniform(-skew, skew)]); x += w + r.choice([0.4, 0.6, 1.0, 1.4])
    # 물가 구역: 부두 뒤 양옆
    for k in ('fisher', 'yard', 'customs', 'store', 'fort', 'quay'):
        if k not in rect: continue
        a, b, c, e = rect[k]; n = max(1, int((c - a) / (24 if k in ('yard', 'fort') else 15)))
        for i in range(n):
            x = fl * (a + (c - a) * (i + 0.5) / n)
            if abs(x) < 52 or k == 'quay': continue
            lots.append([x, depth(e) - 15 - (8 if k == 'yard' else 0), (c - a) / n - 1, k, 0, -1, 0.0])
    # 짓는 순서: 부두와 시장에서 가까운 데부터 번진다
    for l in lots:
        far = math.hypot(l[0] * 0.62, max(0.0, l[1])) / 185; l[4] = max(zs.get(l[3], 1), min(5, 1 + int(max(0.0, far * 5.2 - 0.62 + r.uniform(-0.35, 0.5)))))
    for l in sorted((l for l in lots if zs.get(l[3], 1) == 1 and l[1] > 0), key=lambda l: math.hypot(l[0] * 0.62, l[1]))[:15]: l[4] = 1   # 어느 항구든 처음에 이만큼은 서 있다
    # 건물: 구역 한가운데 필지부터. 낮은 단계 건물이 좋은 자리를 먼저 고른다
    miss = []
    for k, bl in q['b'].items():
        if Z[k][1] == 'inland' or k in ('salt', 'quay', 'reef', 'fishery'): continue
        a, b, c, e = rect[k]; cx, cd = fl * (a + c) / 2, depth((b + e) / 2)
        for lv, bid in sorted(bl):
            free = [l for l in lots if l[5] < 0 and l[3] == k] or [l for l in lots if l[5] < 0 and l[3] == 'home' and math.hypot(l[0] - cx, l[1] - cd) < 75] or [l for l in lots if l[5] < 0 and l[1] > 5 and l[3] not in ('holy', 'market')]
            if not free: miss.append((k, bid)); continue
            best = max(free, key=lambda l: (g(l[0], l[1]) * 0.5 if k in ('holy', 'learn', 'fort') else 0) - math.hypot(l[0] - cx, l[1] - cd)); best[5] = BI.index(bid); best[4] = lv; best[3] = k; best[6] = 0.0
            for _ in range(BIG.get(k, 0)):   # 큰 건물은 옆 필지를 합친다
                side = [l for l in lots if l is not best and l[5] < 0 and abs(l[1] - best[1]) < 6 and abs(l[0] - best[0]) < (l[2] + best[2]) / 2 + 3]
                if not side: break
                s = min(side, key=lambda l: abs(l[0] - best[0])); lo, hi = min(s[0] - s[2] / 2, best[0] - best[2] / 2), max(s[0] + s[2] / 2, best[0] + best[2] / 2); best[0], best[2] = (lo + hi) / 2, hi - lo; lots.remove(s)
    for lv, part in ((1, 0.15), (2, 0.43), (3, 0.66), (4, 0.86)):   # 일터가 늘면 살 집도 같이 는다: 가까운 빈 필지를 앞당긴다
        late = sorted((l for l in lots if l[4] > lv and l[5] < 0 and l[1] > 5), key=lambda l: math.hypot(l[0] * 0.62, l[1])); short = int(len(lots) * part) - sum(l[4] <= lv for l in lots)
        named = sum(l[4] <= lv and l[5] >= 0 for l in lots); short = max(short, int(named * 2.2) - sum(l[4] <= lv for l in lots))
        for l in late[:max(0, short)]: l[4] = lv; l[3] = l[3] if zs.get(l[3], 1) <= lv else 'home'
    LACK[p] = furnish(lots, rect, fl)
    WELL[p] = wells(lots)
    field = [[round(fl * (v[0] + v[2]) / 2), round(depth((v[1] + v[3]) / 2)), v[2] - v[0], round((v[3] - v[1]) * 1.35), ZI.index(k), zs[k]] for k, v in rect.items() if Z[k][1] == 'inland']
    return lots, field, miss, g, {'road': way, 'river': riv if zs.get('river') else [], 'canal': can, 'fl': fl}
def check(p, lots, miss):   # 어기면 멈춘다
    bad = [f'{p} 자리 없는 건물 {m}' for m in miss]; by = [sum(l[4] <= v for l in lots) for v in range(1, 6)]
    if not all(a < b for a, b in zip(by, by[1:])): bad.append(f'{p} 단계마다 늘지 않음 {by}')
    if by[0] < 10: bad.append(f'{p} 1단계 집이 너무 적음 {by}')
    ho = [l for l in lots if l[3] == 'holy' and l[5] >= 0]; dirty = [l for l in lots if l[3] in ('smell', 'fire') and l[5] >= 0]
    for a in ho:
        for b in dirty:
            if math.hypot(a[0] - b[0], a[1] - b[1]) < 34: bad.append(f'{p} 사원 옆 더러운 공방'); break
    s = sorted(lots, key=lambda l: l[1])
    for i, a in enumerate(s):
        for b in s[i + 1:]:
            if b[1] - a[1] > 9: break
            if abs(a[0] - b[0]) < (a[2] + b[2]) / 2 - 1.6: bad.append(f'{p} 겹침 {a[:3]} {b[:3]}')
    return bad, by
AUD = {}   # 점검표: 항목 → 모자란 항구 이름들
def audit(p, lots):
    def bad(k): AUD.setdefault(k, set()).add(p)
    for lv in range(1, 6):
        now = [l for l in lots if l[4] <= lv]; hs = [l for l in now if l[5] == -1]; near = lambda f, r: sum(any(math.hypot(a[0] - b[0], a[1] - b[1]) < r for b in now if b[5] == -2 - FI.index(f) or (b[5] >= 0 and b[3] in FAC[f][1])) for a in hs) / max(1, len(hs))
        for f in FI:
            if FAC[f][2] <= lv and not have(f, lv, lots): bad(f'{lv}단계에 {f} 없음')
        if len(hs) < 0.35 * len(now): bad(f'{lv}단계 집이 셋에 하나도 안 됨')
        if lv > 3 and near('법과 치안', 130) < 0.7: bad('불이 나면 소방이 너무 멂')
        if lv > 3 and near('뜰과 나무(조경)', 110) < 0.7: bad('쉴 나무 그늘이 너무 멂')
out, bad, cnt = {}, [], []
for p in G:
    lots, field, miss, g, way = design(p); b, by = check(p, lots, miss); bad += b; cnt.append(by); audit(p, lots)
    out[p] = {'t': D['ports'][p]['type'], 'lots': [[round(l[0]), round(l[1]), round(l[2]), ZI.index(l[3]), l[4], l[5], round(l[6])] for l in sorted(lots, key=lambda l: (l[4], l[1]))], 'field': field, 'well': WELL[p], **way}
print('항구', len(out), '필지', sum(len(v['lots']) for v in out.values()), '단계별 평균', [round(sum(c[i] for c in cnt) / len(cnt)) for i in range(5)], '어긋남', len(bad))
for k, v in sorted(AUD.items(), key=lambda t: -len(t[1])): print(f'  점검 {k}: {len(v)}곳 ' + ' '.join(sorted(G[x]['name'] for x in v)[:6]))
print('  시설 필지', sum(l[5] < -1 for v in out.values() for l in v['lots']), '이름 있는 건물', sum(l[5] >= 0 for v in out.values() for l in v['lots']), '집', sum(l[5] == -1 for v in out.values() for l in v['lots']))
if bad: print('\n'.join(bad[:25])); sys.exit(1)
json.dump({'note': __doc__, 'zones': ZI, 'buildings': BI, 'fac': FI, 'open': [int(FAC[f][5]) for f in FI], 'ports': out}, open(P + '/data/port_plots.json', 'w'), ensure_ascii=False, separators=(',', ':'))
if len(sys.argv) > 1:
    COL = {'home': '#c9a877', 'market': '#e0803a', 'holy': '#e9e2c8', 'civic': '#c94f3f', 'public': '#5fa89a', 'guild': '#b0793a', 'inn': '#d8b04a', 'learn': '#5a7fc0', 'foreign': '#b05fa0', 'rich': '#8a5fc0', 'bank': '#d0c040', 'gate': '#8a8a8a', 'smell': '#7a8a3a', 'fire': '#a0402a', 'fisher': '#5a90b0', 'yard': '#8a6a4a', 'customs': '#a0a0b0', 'store': '#7a6a5a', 'fort': '#6a6a6a'}
    show = ['lisbon', 'busan', 'venice', 'amsterdam', 'istanbul', 'havana', 'zanzibar', 'canton']; h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:18px "Noto Sans KR",sans-serif;padding:20px;width:2000px}h1{font:700 38px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:6px 0 12px;font-size:20px}.g{display:grid;grid-template-columns:repeat(5,1fr);gap:8px}.c{background:#2a1a0e;border-radius:8px;padding:5px}.c b{color:#ffe9b8}</style><h1>항구 필지 자동 설계 — 같은 항구가 1단계에서 5단계로</h1><p>규칙: 부두와 시장에서 번진다 · 사원은 높은 데 · 냄새나는 공방과 불 쓰는 공방은 사원에서 멀리 · 가파른 벼랑과 물에는 안 짓는다. 빛나는 테두리 = 이름 있는 건물.</p><p>' + ' '.join(f'<span style="background:{c};color:#1b1009;padding:2px 8px;border-radius:5px;font-size:16px">{Z[k][0]}</span>' for k, c in COL.items()) + '</p><div class=g>'
    for p in show:
        if p not in out: continue
        g = ground(p)
        bg = ''.join(f'<rect x="{x}" y="{232 - d - 12}" width="12.4" height="12.4" fill="{"#2f5a70" if g(x + 200 - 200, d) < 0 else "rgb(%d,%d,%d)" % tuple(int(a + (b - a) * min(1, g(x, d) / 60)) for a, b in ((74, 150), (84, 122), (48, 84)))}"/>' for x in range(-200, 200, 12) for d in range(0, 228, 12))
        for lv in range(1, 6):
            s = ''.join(f'<rect x="{l[0] - l[2] / 2:.0f}" y="{232 - l[1] - 6}" width="{l[2] - 0.6}" height="12" rx="1" transform="rotate({l[6]} {l[0]} {232 - l[1]})" fill="{COL.get(ZI[l[3]], "#c9a877")}" stroke="{"#fff2b0" if l[5] >= 0 else "#2a1a0e"}" stroke-width="{1.6 if l[5] >= 0 else 0.5}"/>' for l in out[p]['lots'] if l[4] <= lv)
            fd = ''.join(f'<rect x="{f[0] - f[2] / 2}" y="{232 - f[1] - f[3] / 2}" width="{f[2]}" height="{f[3]}" fill="#a8b04a" opacity=".45"/>' for f in out[p]['field'] if f[5] <= lv)
            pl = lambda q: ' '.join(f'{a},{232 - b}' for a, b in q); o = out[p]
            wy = ''.join(f'<polyline points="{pl(c_[1])}" fill="none" stroke="#3d7391" stroke-width="{c_[0]}"/>' for c_ in o['canal']) + (f'<polyline points="{pl(o["river"])}" fill="none" stroke="#3d7391" stroke-width="15"/>' if o['river'] else '') + f'<polyline points="{pl(o["road"])}" fill="none" stroke="#d8c08a" stroke-width="4"/>'
            h += f'<div class=c><b>{G[p]["name"]}</b> {lv}단계 · {sum(l[4] <= lv for l in out[p]["lots"])}채<svg viewBox="-220 0 440 285" width="100%">{bg}{fd}{wy}<rect x="-200" y="232" width="400" height="53" fill="#2f5a70"/><rect x="-120" y="230" width="240" height="{[30, 32, 34, 36, 38][lv - 1]}" fill="{["#6b5236", "#7c6a50", "#8a7f6c", "#a09684", "#b5a98f"][lv - 1]}"/>{s}</svg></div>'
    open(sys.argv[1], 'w').write(h + '</div>')

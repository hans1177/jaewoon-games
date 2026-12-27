#!/usr/bin/env python3
"""자원 백 가지(data/resource_table.json): 갈래 열셋 → 자원 → 기술 → 건축 → 직업 → 가공품·명품. 오너 2026-12-27 14:51 "대표 자원 24개? 너무 적어".
있는 원료는 하나도 빠지지 않는다(빠지면 실패). new=True 는 새로 넣자는 제안이다(값·무게 없음, 게임 자료에는 아직 없음)."""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
D, N, L, Q = J('ports'), J('nation_tech'), J('link_map'), J('port_growth'); G = D['Goods']
OLD = {'곡식·밭': 'rice maize potato sugar', '과일·기름': 'apple raisins dates olive_oil palm_oil', '술': 'wine beer sake rum', '젖·고기': 'milk cheese', '바다 먹을거리': 'fish capture_mahi capture_swordfish salt', '옷감': 'wool cotton linen silk cloth carpet', '물감': 'indigo cochineal brazilwood logwood', '가죽·털': 'leather fur sealskin feathers', '쇠붙이': 'iron copper tin gold silver coal', '보석·뼈': 'gems pearls coral jade amber ivory pearl_shell', '돌·흙·불': 'marble porcelain glass nitrate guano', '나무·칠': 'timber kauri ebony mahogany lacquer gum_arabic', '향신료·마실거리': 'pepper cinnamon cloves nutmeg saffron vanilla spice tea coffee cocoa', '향·약·등불': 'incense sandalwood sandalwood_hi camphor ambergris ginseng whale_oil'}
NEW = '''곡식·밭|밀|watermill|런던 그단스크 알렉산드리아
곡식·밭|보리|brew|로테르담 코펜하겐
곡식·밭|콩|ferment|부산 톈진
과일·기름|꿀|ferment|스톡홀름 이스탄불
과일·기름|호두와 밤|press|제노바 이스탄불
젖·고기|버터|ferment|더블린 코펜하겐
젖·고기|말|council|이스탄불 바스라
바다 먹을거리|청어|curing|로테르담 베르겐
바다 먹을거리|대구|curing|베르겐 보르도
바다 먹을거리|김과 미역|curing|부산 나가사키
바다 먹을거리|해삼과 전복|curing|나가사키 부산
옷감|삼(밧줄감)|carvel|리가 부산
물감|명반|dye|이스탄불 나폴리
물감|홍화|dye|닝보 캘리컷
가죽·털|사슴가죽|tanning|나가사키 마닐라
쇠붙이|납|furnace|런던 카르타헤나
쇠붙이|수은|refine|세비야 베네치아
돌·흙·불|유황|powder|나폴리 나가사키
돌·흙·불|석회|masonry|아테네 잔지바르
보석·뼈|흑요석|jewel|베라크루스
나무·칠|송진과 역청|carvel|스톡홀름 리가
나무·칠|코르크|brew|리스본 세비야
나무·칠|대나무|frame|광저우 캘리컷
나무·칠|닥종이|printing|부산 닝보
향신료·마실거리|생강|spice|캘리컷 광저우
향신료·마실거리|강황|spice|캘리컷
향신료·마실거리|고추|spice|베라크루스
향·약·등불|사향|perfume|광저우 이스탄불
향·약·등불|대황|apothecary|톈진 이스탄불
향·약·등불|밀랍|oil_lamp|리가 스톡홀름'''
raw = [g for g in G if not g.startswith(('p_', 'b_'))]; got = [g for l in OLD.values() for g in l.split()]
if set(raw) != set(got) or len(got) != len(set(got)): sys.exit('빠지거나 겹친 원료: %s' % (set(raw) ^ set(got)))
T = {t['id']: t for t in N['techs']}; pn = {v['name'] for v in D['Ports'].values()}
short = lambda s: s.split('(')[0]
job = lambda t: [j['name']['ko'] for j in N['jobs'].values() if j['tech'] == t][:2]
def bld(t):
    o = list(dict.fromkeys(short(N['buildings'][b]['name']) for b in T[t]['buildings'])); return o[:2]
FJ = {'jewel': '도자기 가마', 'oil_lamp': '대장간', 'distill': '포도주 저장고·양조장', 'manure': '곡물 창고', 'refine': '제련소·광산', 'perfume': '향신료 창고', 'carving': '석재 채석장', 'cabinet': '목조 주택·기와 가마', 'lens': '유리 공방'}   # 원본 가공법이 쓰는 건물
FB = {'salt': '물장수', 'furnace': '대장장이', 'refine': '대장장이', 'sugar': '통 메우는 사람', 'distill': '통 메우는 사람', 'sericulture': '베 짜는 사람', 'press': '농부', 'granary': '농부', 'manure': '농부', 'leafcure': '여관 주인', 'perfume': '약재상', 'sawmill': '목수', 'cabinet': '목수', 'carving': '석공', 'carvel': '밧줄 꼬는 사람'}
TJ = {'ferment': '목동', 'dye': '베 짜는 사람', 'printing': '인쇄공', 'council': '목동', 'brew': '통 메우는 사람'}; NJ = {'쌀': '농부', '꿀': '벌치기', '콩': '농부', '와인': '포도원 주인', '건포도': '포도원 주인', '대추야자': '농부', '보리': '농부', '사과': '농부', '생선': '어부', '진주': '굴 따는 사람', '산호': '굴 따는 사람', '진주 자개': '굴 따는 사람', '해삼과 전복': '굴 따는 사람', '옥수수': '농부', '코르크': '통 메우는 사람'}
NB = {'옥수수': '옥수수·감자 저장고', '감자': '옥수수·감자 저장고', '맥주': '맥주 양조장', '보리': '맥주 양조장', '면화': '면직 공방', '쌀': '쌀 시장·도정소', '모피': '깃털·모피 교역소', '타조 깃털': '깃털·모피 교역소', '말': '중정 주택·카라반사라이', '콩': '곡물 창고', '꿀': '시장 광장', '석회': '벽돌 가마', '대추야자': '기장·야자 저장고', '야자유': '기장·야자 저장고', '청주': '쌀 시장·도정소'}
assert set(NB.values()) <= {short(b['name']) for b in N['buildings'].values()}
rows = []
for k, l in OLD.items():
    for g in l.split():
        t = L['good_tech'][g]; made = [i for i, r in N['goods'].items() if g in r['from']]
        rows.append({'group': k, 'id': g, 'name': G[g]['name'], 'new': False, 'tech': t, 'site': Q['zones'][L['good_site'][g]][0], 'made': [N['goods'][i]['name'] for i in made], 'brand': [v['name'] for b, v in G.items() if b.startswith('b_') and any(b.endswith(i[1:]) for i in made)][:2]})
    for l2 in NEW.split('\n'):
        a, n, t, ps = l2.split('|')
        if a == k:
            assert t in T, t
            bad = [p for p in ps.split() if p not in pn]
            if bad: sys.exit('없는 항구 %s' % bad)
            rows.append({'group': k, 'id': '', 'name': n, 'new': True, 'tech': t, 'site': '', 'made': [], 'brand': [], 'ports': ps.split()})
for r in rows:
    r['build'] = bld(r['tech']) or [FJ[r['tech']]]; r['job'] = [NJ[r['name']]] if r['name'] in NJ else ([TJ[r['tech']]] if r['tech'] in TJ else job(r['tech']) or [FB[r['tech']]]); r['build'] = [NB[r['name']]] if r['name'] in NB else r['build']; r['tech_name'] = T[r['tech']]['name']['ko']
json.dump({'note': __doc__, 'rows': rows}, open(P + '/data/resource_table.json', 'w'), ensure_ascii=False, indent=0)
print('자원', len(rows), '있는 것', len(raw), '새 제안', len(rows) - len(raw))
if len(sys.argv) > 1:
    C = ['#7f9a3f', '#93843a', '#8b4a63', '#b08a54', '#3f7fa0', '#b5502f', '#7a55a0', '#80603f', '#5d6b78', '#b8703a', '#9a5a3a', '#4d7a3e', '#c08227', '#4f9a80']
    cols = [[], [], []]; hs = [0, 0, 0]
    for i, k in enumerate(OLD):
        rr = [r for r in rows if r['group'] == k]; j = hs.index(min(hs)); hs[j] += len(rr) + 1.6
        cols[j].append(f'<table><tr><th colspan=5 style="background:{C[i]}">{k} <small>{len(rr)}</small></th></tr>' + ''.join(f'<tr class="{"n" if r["new"] else ""}"><td class=a>{r["name"]}</td><td class=t>{r["tech_name"]}</td><td>{r["build"][0]}</td><td>{r["job"][0]}</td><td class=g>{" · ".join(r["made"][:2]) or ("새 자원" if r["new"] else "그대로 판다")}{"<b> ★" + r["brand"][0] + "</b>" if r["brand"] else ""}</td></tr>' for r in rr) + '</table>')
    h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:16px/1.35 "Noto Sans KR",sans-serif;padding:18px;width:2580px}h1{font:700 36px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:4px 0 12px;font-size:20px}.g3{display:grid;grid-template-columns:repeat(3,1fr);gap:16px;align-items:start}table{border-collapse:separate;border-spacing:3px;width:100%%;margin-bottom:10px;table-layout:fixed}th{color:#fff;padding:6px 12px;border-radius:7px;font:700 21px "Noto Serif KR",serif;text-align:left}td{background:#f4e6c4;color:#3a210d;border-radius:5px;padding:5px 8px}td.a{font-weight:700;font-size:18px;width:17%%}td.t{background:#f6d79a;width:18%%}td.g{background:#d9e7c1;width:30%%}td.g b{color:#9a5b00}tr.n td{background:#ffe3d8}tr.n td.a{color:#c0392b}</style><h1>자원 %d가지</h1><p>자원 → 기술 → 건축 → 직업 → 만드는 물건(★ 명품). 크림색 = 지금 게임에 있는 자원 %d, <b style="color:#ff9c86">분홍색 = 새로 넣자는 제안 %d</b></p><div class=g3>' % (len(rows), len(raw), len(rows) - len(raw))
    open(sys.argv[1], 'w').write(h + ''.join('<div>' + ''.join(c) + '</div>' for c in cols) + '</div>')

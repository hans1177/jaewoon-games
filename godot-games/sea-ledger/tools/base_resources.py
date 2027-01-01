#!/usr/bin/env python3
"""기초 자원(data/base_resources.json): 자연에서 바로 얻는 것만. 층 넷 = 기초 자원 → 손질한 재료 → 완성품 → 명품.
오너 2026-12-27 15:03 "자원 기초자원부터 정리 후 디테일하게". 얻는 법·제철은 널리 알려진 큰 줄기만 적었다. 재료 칸의 *이름 은 새 제안(게임 자료에 없음).
있는 교역품 122개가 어느 층인지 모두 정해지지 않으면 실패한다."""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
D, N = J('ports'), J('nation_tech'); G = D['Goods']
# 갈래 | 이름 | 얻는 법 | 제철 | 손질한 재료(있는 id 또는 *새 이름) | 덧붙여 이름난 항구(없으면 자료에서)
R = '''밭|벼|물 댄 논에 모를 심어 거둔다|가을|rice|
밭|밀|갈아엎은 밭에 뿌려 낫으로 벤다|여름|*밀가루|그단스크 알렉산드리아
밭|보리|서늘한 땅에서도 자란다. 싹을 틔워 엿기름을 낸다|초여름|beer|
밭|옥수수|두둑에 콩과 함께 심는다|가을|maize|
밭|감자|서늘한 산비탈에서 캔다|가을|potato|
밭|사탕수수|대를 베어 하루 안에 즙을 짜야 한다|겨울|sugar|
밭|목화|터진 송이에서 솜을 딴다|가을|cotton|
밭|아마|줄기를 물에 담가 실을 뽑는다|여름|linen|
밭|삼|키 큰 대를 삶아 벗겨 밧줄감으로 쓴다|여름|*밧줄|리가 부산
밭|쪽|잎을 물에 담가 푸른 앙금을 얻는다|여름|indigo|
열매|포도|송이째 따서 밟아 즙을 낸다|가을|wine raisins|
열매|올리브|장대로 털어 맷돌에 간다|늦가을|olive_oil|
열매|사과|손으로 하나씩 돌려 딴다|가을|apple|
열매|대추야자|야자나무에 올라 송이를 내린다|늦여름|dates|
열매|기름야자|열매를 삶아 짠다|사철|palm_oil|
열매|찻잎|새순만 골라 딴다|봄|tea|
열매|커피 열매|붉게 익은 것만 딴다|겨울|coffee|
열매|카카오|꼬투리를 갈라 씨를 삭힌다|사철|cocoa|
열매|후추|덩굴에서 덜 익은 송이를 따서 말린다|겨울|pepper|
열매|정향|피기 전 꽃봉오리를 따서 말린다|여름|cloves|
열매|육두구|열매 속 씨를 여러 주 말린다|여름|nutmeg|
열매|바닐라|꼬투리를 데치고 여러 달 재운다|겨울|vanilla|
열매|갖은 양념 씨앗|생강·고추·씨앗을 말려 섞는다|사철|spice|
숲|참나무와 소나무|겨울에 베어 물길로 띄워 보낸다|겨울|timber|
숲|카우리 나무|곧고 굵은 줄기를 켠다|사철|kauri|
숲|흑단|속이 검은 단단한 나무를 고른다|건기|ebony|
숲|마호가니|붉은 나무를 강으로 내려보낸다|건기|mahogany|
숲|옻나무|껍질을 그어 진을 받는다|여름|lacquer|
숲|백단나무|뿌리째 캐서 속나무를 쓴다|사철|sandalwood sandalwood_hi|
숲|녹나무|나무를 쪄서 흰 결정을 얻는다|사철|camphor|
숲|유향나무|껍질을 긁어 굳은 진을 떼어 낸다|봄|incense|
숲|아라비아 고무나무|건기에 맺힌 진을 줍는다|건기|gum_arabic|
숲|계피나무|새 가지 껍질을 벗겨 돌돌 만다|우기 뒤|cinnamon|
숲|닥나무|껍질을 삶아 두드려 종이를 뜬다|겨울|*닥종이|부산 닝보
숲|대나무|단단해진 줄기를 베어 말린다|겨울|*대나무|광저우 캘리컷
숲|코르크참나무|아홉 해마다 껍질을 벗긴다|여름|*코르크|리스본 세비야
숲|소나무 진|줄기에 홈을 파 진을 받고 끓인다|여름|*역청|스톡홀름 리가
짐승|양|봄에 털을 깎는다|봄|wool|
짐승|소|젖을 짜고 가죽을 얻는다|사철|milk leather|
짐승|누에|뽕잎을 먹여 고치를 켠다|봄|silk|
짐승|벌|벌집에서 꿀을 뜨고 밀랍을 녹인다|가을|*꿀 *밀랍|리가 스톡홀름
짐승|연지벌레|선인장에서 쓸어 말린다|건기|cochineal|
짐승|들짐승 털|겨울털이 가장 두껍다|겨울|fur|
짐승|타조|빠진 깃과 기른 깃을 모은다|사철|feathers|
짐승|코끼리 엄니|죽은 코끼리의 엄니까지 오래 모아 판다|건기|ivory|
바다|생선 떼|그물과 주낙으로 잡는다|철마다 다름|fish|
바다|만새기|떠 있는 것 밑에 모일 때 낚는다|여름|capture_mahi|
바다|황새치|작살과 굵은 줄로 잡는다|여름|capture_swordfish|
바다|고래|여러 배가 함께 쫓는다|여름|whale_oil|
바다|물개|바위섬에서 잡는다|봄|sealskin|
바다|바닷물|볕에 말려 소금을 긁는다|여름|salt|
바다|진주조개|숨을 참고 물속에서 줍는다|봄|pearls pearl_shell|
바다|산호|그물 달린 나무틀로 훑는다|여름|coral|
바다|용연향|바닷가로 떠밀려 온 덩이를 줍는다|사철|ambergris|
땅속|철광석|갱도에서 캐고 숯불로 녹인다|사철|iron|
땅속|구리 광석|돌을 부수어 여러 번 녹인다|사철|copper|
땅속|주석 광석|냇바닥 모래를 일어 얻는다|사철|tin|
땅속|사금|물에 흔들어 무거운 알갱이를 고른다|건기|gold|
땅속|은 광석|빻아서 다른 쇠와 갈라 낸다|사철|silver|
땅속|석탄|드러난 층부터 캐 들어간다|사철|coal|
땅속|보석 자갈|강바닥 자갈을 체로 거른다|건기|gems|
땅속|옥돌|강에 굴러 온 돌을 가을에 고른다|가을|jade|
땅속|호박|폭풍 뒤 바닷가에서 줍는다|겨울|amber|
땅속|초석|마른 땅 거죽의 흰 가루를 긁는다|건기|nitrate|
땅속|유황|화산 둘레에서 노란 덩이를 뜯는다|사철|*유황|나폴리 나가사키
땅속|명반석|구워서 물에 녹여 굳힌다|사철|*명반|이스탄불 나폴리
땅속|구아노|바닷새 섬에 쌓인 것을 퍼 담는다|건기|guano|
흙과 돌|대리석|쐐기를 박아 덩이로 떼어 낸다|사철|marble|
흙과 돌|고령토|흰 흙을 물에 가라앉혀 곱게 거른다|사철|porcelain|
흙과 돌|흰 모래|재와 소금을 섞어 녹인다|사철|glass|
흙과 돌|석회석|가마에 구워 물에 푼다|사철|*석회|아테네 잔지바르
약초와 물감|인삼|여러 해 그늘에서 기른다|가을|ginseng|
약초와 물감|사프란|새벽에 꽃술만 뽑는다|가을|saffron|
약초와 물감|브라질나무|붉은 속나무를 깎아 우린다|사철|brazilwood|
약초와 물감|로그우드|자줏빛 속나무를 깎아 우린다|사철|logwood|
약초와 물감|대황|뿌리를 캐서 말린다|가을|*대황|톈진 이스탄불'''
MADE = {'cheese': '소', 'rum': '사탕수수', 'sake': '벼', 'cloth': '양', 'carpet': '양'}   # 이미 만들어진 것 → 어느 기초 자원에서
rows, tier = [], {}
for l in R.split('\n'):
    g, n, how, when, mats, ps = l.split('|'); ids = [m for m in mats.split() if not m.startswith('*')]; new = [m[1:] for m in mats.split() if m.startswith('*')]
    for i in ids:
        assert i in G and i not in tier, i; tier[i] = 2
    done = [k for k, b in MADE.items() if b == n]
    fin = ['p_' + r[2:] for r, q in N['goods'].items() if any(x in q['from'] for x in ids + done)]
    ports = [p for p, v in D['Ports'].items() if any(x in v['produces'] for x in ids)]
    ports.sort(key=lambda p: (D['Ports'][p]['country'] not in N['nations'], p))
    for x in ps.split(): assert any(v['name'] == x for v in D['Ports'].values()), x
    rows.append({'group': g, 'name': n, 'how': how, 'season': when, 'mat': ids, 'mat_new': new, 'done': done + fin, 'brand': sorted({b for b in G for f in fin if b.startswith('b_') and b.endswith(f[1:])}), 'ports': [D['Ports'][p]['name'] for p in ports[:4]] or ps.split(), 'count': len(ports)})
    for d in done: tier[d] = 3
for g in G:
    if g.startswith('p_'): tier[g] = 3
    if g.startswith('b_'): tier[g] = 4
if set(tier) != set(G): sys.exit('층이 없는 교역품: %s' % [G[g]['name'] for g in set(G) - set(tier)])
json.dump({'note': __doc__, 'rows': rows, 'tier': tier}, open(P + '/data/base_resources.json', 'w'), ensure_ascii=False, indent=0)
print('기초 자원', len(rows), '· 손질한 재료', sum(v == 2 for v in tier.values()), '+새', sum(len(r['mat_new']) for r in rows), '· 완성품', sum(v == 3 for v in tier.values()), '· 명품', sum(v == 4 for v in tier.values()))
if len(sys.argv) > 1:
    C = {'밭': '#93843a', '열매': '#7f9a3f', '숲': '#4d7a3e', '짐승': '#8a6238', '바다': '#3f7fa0', '땅속': '#5d6b78', '흙과 돌': '#9a5a3a', '약초와 물감': '#7a55a0'}; nm = lambda l: ' · '.join(dict.fromkeys(G[x]['name'] for x in l))
    h = '<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font:18px/1.35 "Noto Sans KR",sans-serif;padding:20px;width:2000px}h1{font:700 36px "Noto Serif KR",serif;color:#ffdf9a}p{color:#d9c496;margin:4px 0 12px;font-size:20px}table{border-collapse:separate;border-spacing:3px;width:100%%}th{background:#3a2412;color:#ffdf9a;padding:8px;border-radius:6px;font:700 20px "Noto Serif KR",serif}td{background:#f4e6c4;color:#3a210d;border-radius:5px;padding:5px 10px}td.a{color:#fff;font:700 20px "Noto Serif KR",serif;white-space:nowrap}td.v{color:#fff;font:700 24px "Noto Serif KR",serif;text-align:center;width:52px}td.s{white-space:nowrap;text-align:center}td.m{background:#f6d79a;font-weight:700}td.d{background:#d9e7c1}td.b{background:#ffe08a;font-weight:700}i{font-style:normal;color:#c0392b}small{color:#8a6238}</style><h1>① 기초 자원 %d가지 — 자연에서 바로 얻는 것</h1><p>기초 자원 → ② 손질한 재료 → ③ 완성품 → ④ 명품. <b style="color:#ff9c86">빨간 글씨</b> = 새로 넣자는 제안</p><table><tr><th>갈래</th><th>기초 자원</th><th>얻는 법</th><th>제철</th><th>이름난 항구</th><th>② 손질한 재료</th><th>③ 완성품</th><th>④ 명품</th></tr>' % len(rows)
    last = ''
    for r in rows:
        k = r['group']; n = sum(x['group'] == k for x in rows); h += '<tr>' + (f'<td class=v rowspan={n} style="background:{C[k]}">{"<br>".join(k.replace(" ", ""))}</td>' if k != last else ''); last = k
        mat = ' · '.join([G[x]['name'] for x in r['mat']] + [f'<i>{x}</i>' for x in r['mat_new']])
        h += f'<td class=a style="background:{C[k]}">{r["name"]}</td><td>{r["how"]}</td><td class=s>{r["season"]}</td><td>{" · ".join(r["ports"]) or "바다에서 직접 잡는다"}{f" <small>외 {r["count"] - 4}</small>" if r["count"] > 4 else ""}</td><td class=m>{mat}</td><td class=d>{nm(r["done"]) or "—"}</td><td class=b>{nm(r["brand"]) or "—"}</td></tr>'
    open(sys.argv[1], 'w').write(h + '</table>')

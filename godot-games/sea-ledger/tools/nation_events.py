#!/usr/bin/env python3
"""나라 사이의 큰 사건(data/nation_events.json). 바탕은 실제 역사이고, 조건(if)이 맞으면 다른 결말(alt)로 흐른다.
한 줄: id|갈래|해|그해 며칠|나라들|제목|Title|역사 결말|History|조건|다른 결말|Alternate|효과(역사)|효과(다른 결말)
조건: 나라.점수>=수 · 나라:기술 · 나라+우의(우리와 나눈 기술 수)>=수. 여러 개는 '&'.
효과: 나라 힘에 곱하는 값@며칠, 나라:기술 은 그 기술을 얻음. 돈·값·세금은 없다."""
import json, os
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
E = '''gimyo|politics|1519|320|korea|기묘사화|The Purge of 1519|조광조와 젊은 선비들이 쫓겨나고, 마을과 학당을 고치던 일이 멈췄다.|Jo Gwang-jo and the young scholars are purged, and reform halts.|korea.politics>=78|중종이 상소를 물리쳤다. 조광조의 개혁이 이어지고 학당이 늘었다.|The king rejects the petition; reform goes on and schools multiply.|korea 0.85@500|korea 1.2@700
smallpox|disaster|1520|270|new_spain|천연두가 바다를 건너다|Smallpox Crosses the Sea|처음 보는 병이 도시를 휩쓸었다. 셀 수 없는 사람이 떠났다.|An unknown disease sweeps the city. Countless people are lost.|new_spain:hygiene|배워 둔 검역 덕에 앓는 이를 따로 돌볼 수 있었다. 많은 목숨이 남았다.|Quarantine, learned in time, saves many lives.|new_spain 0.6@900|new_spain 0.9@300
tenochtitlan|war|1521|225|new_spain spain|테노치티틀란의 마지막 날|The Fall of Tenochtitlan|석 달의 포위 끝에 호수 위의 도시가 무너졌다. 새로운 주인이 그 돌로 다시 도시를 세운다.|After a long siege the city on the lake falls; a new one rises from its stones.|new_spain.army>=45|둑길이 끝내 뚫리지 않았다. 두 나라는 호숫가에서 약조를 맺고 장을 열었다.|The causeways hold. The two sides make terms and open a market.|new_spain 0.7@700,spain 1.1@700|new_spain 1.25@900
vasa|revolution|1521|120|sweden denmark|스웨덴이 일어서다|Sweden Rises|구스타브 바사가 농민들을 이끌고 일어섰고, 두 해 뒤 스웨덴은 홀로 선 나라가 되었다.|Gustav Vasa leads a rising; within two years Sweden stands alone.|sweden+우의>=2&denmark+우의>=2|두 나라 모두와 가까운 상인들이 다리를 놓아, 피 흘리지 않고 갈라서기로 했다.|Merchants trusted by both sides broker a peaceful parting.|sweden 0.9@400,denmark 0.85@500|sweden 1.15@600,denmark 1.05@400
ningbo|trade|1523|150|china japan|닝보의 다툼|The Ningbo Incident|일본의 두 가문 사절이 닝보에서 맞붙었다. 명나라는 장사 문을 걸어 닫았다.|Two rival Japanese missions clash at Ningbo, and Ming closes the trade.|china.politics>=70&japan+우의>=1|항구 관리가 두 사절의 차례를 미리 정해 두어 다툼이 없었다. 장삿길이 그대로 열려 있다.|Port officials settle the order of the missions; trade stays open.|china 0.95@500,japan 0.88@700|china 1.08@500,japan 1.12@700
rhodes|war|1522|355|ottoman venice|로도스섬의 여섯 달|Six Months at Rhodes|긴 포위 끝에 기사단이 섬을 내주고 떠났다. 지중해 동쪽 뱃길이 오스만의 것이 되었다.|After a long siege the knights leave; the eastern lanes become Ottoman.|venice.army>=82|베네치아 배가 줄지어 막아서 섬은 버텼다. 동쪽 뱃길은 누구의 것도 아니다.|Venetian ships hold the line and the island stands.|ottoman 1.12@700,venice 0.93@500|venice 1.1@600
pavia|war|1525|55|france spain|파비아 싸움|The Battle of Pavia|프랑수아 1세가 싸움터에서 붙잡혔다. 프랑스는 비싼 몸값을 치렀다.|Francis I is captured, and France pays dearly.|france.army>=88|총병이 먼저 자리를 잡아 왕은 무사히 물러났다.|The king withdraws in good order.|france 0.85@500,spain 1.08@400|france 1.05@400
mohacs|war|1526|241|ottoman|모하치 들판|The Field of Mohács|쉴레이만의 군대가 하루 만에 헝가리의 문을 열었다.|Suleiman's army opens the gate of Hungary in a day.|||| ottoman 1.1@600|
flood1530|disaster|1530|309|netherlands|성 펠릭스의 큰물|St Felix's Flood|둑이 터져 바다가 마을을 삼켰다. 질란트의 들이 물에 잠겼다.|The dikes break, and the sea takes the fields of Zeeland.|netherlands:polder&netherlands.politics>=75|미리 높여 둔 둑과 풍차가 밤새 버텼다. 물은 사흘 만에 빠졌다.|Raised dikes and windmills hold through the night.|netherlands 0.72@600|netherlands 1.05@400
lisbon1531|disaster|1531|26|portugal|리스본 큰 지진|The Lisbon Earthquake|새벽에 땅이 흔들려 집들이 무너지고 테주강이 넘쳤다.|The ground shakes at dawn; houses fall and the Tagus floods.|portugal:waterwork&portugal.politics>=82|넓힌 길과 튼튼한 벽 덕에 사람들이 빠져나왔다. 항구는 한 달 만에 다시 열렸다.|Wide streets and strong walls spare many; the port reopens in a month.|portugal 0.72@600|portugal 0.92@200
preveza|war|1538|271|ottoman venice spain|프레베자 바다 싸움|The Battle of Preveza|바르바로스의 함대가 동맹 함대를 흩어 놓았다.|Barbarossa's fleet scatters the league.|venice:squadron|배운 진형대로 줄을 지킨 베네치아 배들이 길목을 지켜 냈다.|Venetian ships keep formation and hold the strait.|ottoman 1.12@600,venice 0.88@500|venice 1.1@600
tanegashima|trade|1543|236|japan portugal|다네가시마의 총|Guns at Tanegashima|떠밀려 온 배의 상인이 총 두 자루를 팔았다. 대장장이들이 한 해 만에 똑같이 만들었다.|Drifting traders sell two guns; smiths copy them within a year.||||japan:powder,japan 1.1@600|
shaanxi|disaster|1556|23|china|산시 큰 지진|The Shaanxi Earthquake|한겨울 새벽, 황토 언덕의 굴집들이 무너졌다. 사람이 기억하는 가장 큰 지진이었다.|On a winter dawn the cave homes collapse, the deadliest quake in memory.|china.politics>=88|관창이 곧바로 열리고 나무집을 새로 지어 주었다. 고을이 다시 섰다.|Granaries open at once and timber homes are raised.|china 0.75@700|china 0.92@300
vasa_iron|craft|1540|100|sweden|구스타브의 쇠막대|Gustav's Iron|독일에서 부른 장인들이 막대쇠 굽는 법을 가르쳤다. 스웨덴 쇠가 온 바다로 나간다.|German smiths teach bar iron, and Swedish iron goes to every sea.||||sweden 1.12@700|
revolt|revolution|1568|144|netherlands spain|저지대가 들고일어나다|The Revolt of the Low Countries|세금과 믿음 때문에 저지대가 에스파냐에 맞섰다. 여든 해 싸움의 시작이다.|Taxes and faith set the Low Countries against Spain: eighty years of war begin.|spain.politics>=92|마드리드가 세금을 거두고 도시들의 약속을 지켜 주었다. 싸움은 비켜 갔다.|Madrid withdraws the tax and honors the towns' charters.|netherlands 1.08@900,spain 0.88@900|netherlands 1.1@700,spain 1.08@700
lepanto|war|1571|280|ottoman venice spain|레판토 바다 싸움|The Battle of Lepanto|노 젓는 배들의 마지막 큰 싸움. 동맹 함대가 이겼다.|The last great galley battle; the league prevails.|ottoman.army>=95|오스만 함대가 초승달 진을 지켜 싸움은 비겼다.|The Ottoman crescent holds; the battle is drawn.|ottoman 0.85@500,venice 1.1@500,spain 1.08@500|ottoman 1.05@400
venice_plague|disaster|1575|200|venice|베네치아의 역병|The Plague of Venice|두 해 동안 도시 사람 넷 가운데 하나가 떠났다.|In two years a quarter of the city is lost.|venice:hygiene&venice:anatomy|검역섬과 의원들이 병을 섬 밖에서 막았다.|Quarantine islands and physicians keep it offshore.|venice 0.7@700|venice 0.93@250
armada|war|1588|210|england spain|무적함대|The Armada|바람과 화공선이 에스파냐 함대를 흩었다.|Wind and fireships scatter the Spanish fleet.|spain:squadron&spain.army>=90|함대는 진형을 지킨 채 돌아갔고, 두 나라는 장삿길을 나누기로 했다.|The fleet returns in order, and the two agree to share the lanes.|england 1.12@800,spain 0.85@700|england 1.05@500,spain 1.05@500
imjin|war|1592|143|korea japan|임진년의 바다|The Sea in 1592|왜군이 부산에 올랐다. 온 나라가 불탔지만, 남쪽 바다는 이순신의 함대가 지켰다.|Japanese forces land at Busan. The land burns, but Yi Sun-sin holds the southern sea.|korea.army>=80|봉수가 제때 올랐고 조선 함대가 먼저 나가 막았다. 싸움은 바다에서 끝났다.|The beacons are lit in time; the Joseon fleet ends it at sea.|korea 0.6@1500,japan 0.85@900|korea 1.1@700,japan 0.9@400
trade_eic|trade|1600|365|england|동쪽으로 가는 회사|A Company for the East|런던 상인들이 돈을 모아 동쪽 바다로 갈 회사를 세웠다.|London merchants pool their money for the eastern seas.||||england 1.15@900|'''
F = json.load(open(P + '/data/nation_tech.json')); T = {t['id'] for t in F['techs']}
def cond(s):
    out = []
    for c in filter(None, (x.strip() for x in s.split('&'))):
        if '+우의' in c: a, b = c.split('+우의>='); out.append(['bond', a, int(b)])
        elif ':' in c: a, b = c.split(':'); assert b in T, b; out.append(['tech', a, b])
        else: a, b = c.split('.'); k, v = b.split('>='); assert k in 'politics economy army culture art tech'.split(); out.append(['score', a, k, int(v)])
    for c in out: assert c[1] in F['nations'], c
    return out
def eff(s):
    out = []
    for c in filter(None, (x.strip() for x in s.split(','))):
        if ':' in c: a, b = c.split(':'); assert b in T; out.append(['tech', a, b])
        else: a, b = c.split(' '); m, d = b.split('@'); out.append(['power', a, float(m), int(d)])
    for c in out: assert c[1] in F['nations'], c
    return out
rows = []
for l in E.split('\n'):
    q = [x.strip() for x in l.split('|')]; assert len(q) == 14, (len(q), q[0])
    rows.append({'id': q[0], 'kind': q[1], 'day': (int(q[2]) - 1517) * 365 + int(q[3]), 'nations': q[4].split(), 'title': [q[5], q[6]], 'text': [q[7], q[8]], 'if': cond(q[9]), 'alt': [q[10], q[11]], 'do': eff(q[12]), 'alt_do': eff(q[13])})
rows.sort(key=lambda r: r['day'])
json.dump(rows, open(P + '/data/nation_events.json', 'w'), ensure_ascii=False, indent=0); print(len(rows))

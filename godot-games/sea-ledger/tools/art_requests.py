#!/usr/bin/env python3
"""없는 그림·모델을 모아 제작 요청서를 만든다. 순서: ① 지식카드 그림(=괴물 원화) → ② 그 그림을 기준으로 3D 괴물.
지식카드 그림은 ChatGPT 직접 제작만 허용(assets/cardart/DISABLED.md) — 바이브·클로드는 만들지 않고 요청만 한다. 그림이 assets/cardart 에 들어오면 이 표에서 저절로 빠진다.
사용: python3 tools/art_requests.py <저장소 루트> → docs/ART_REQUESTS.md, docs/ART_REQUESTS.json"""
import json, os, re, sys
R = sys.argv[1] + '/roblox-games/mare-essentia'; P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(P)
J = lambda f: json.load(open(f, encoding='utf-8'))
cards = {}
for f in ('explore', 'story', 'sea_cards', 'life'):
    for i, c in J(f'data/{f}.json')['cards'].items(): cards.setdefault(i, c)
have = {f[:-5] for f in os.listdir('assets/cards') if f.endswith('.webp')}
need = [i for i in cards if i not in have]
used = {}
def walk(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if k in ('cardId', 'rewardCardId', 'card') and isinstance(v, str): used[v] = used.get(v, 0) + 1
            walk(v)
    elif isinstance(o, list):
        for v in o: walk(v)
walk(J('data/quests.json')); walk(J('data/story.json')['story'])
raw = open(R + '/src/ReplicatedStorage/Shared/RegionalBestiary.luau', encoding='utf-8').read(); mons = []
for part, sea in ((raw[raw.index('B.entries'):raw.index('B.sea =')], False), (raw[raw.index('B.sea ='):raw.index('local function has')], True)):
    for l in part.splitlines():
        m = re.match(r'\s*\{ id = "(\w+)", name = "([^"]+)", kind = "(\w+)"', l) or re.match(r'\s*\{ id = "(\w+)", name = "([^"]+)"()', l)
        if not m: continue
        g = lambda k: (re.search(k + r' = "([^"]*)"', l) or [None, ''])[1]
        cs = re.search(r'cards = \{([^}]*)\}', l)
        mons.append({'id': m[1], 'name': m[2], 'sea': sea, 'form': g('form') or 'SEA', 'height': float((re.search(r'height = ([\d.]+)', l) or [0, 0])[1]), 'asset': g('asset'),
            'cards': re.findall(r'"(\w+)"', cs[1]) if cs else [], 'brief': g('prompt')})
FIRST = ('tiger', 'lion', 'jaguar', 'wolf', 'bear', 'boar')   # 눈에 가장 많이 띄고 품질이 낮은 것
S = 'data/monster_assets.json'; ready = J(S) if os.path.exists(S) else {}
art = {f.split('.')[0] for f in os.listdir(R + '/assets/cardart')}
RANK = {'Legendary': 0, 'Epic': 1, 'Rare': 2, 'Uncommon': 3, 'Common': 4}
mc = {c: m['name'] for m in mons for c in m['cards']}
need.sort(key=lambda i: (0 if i in mc else 1, -used.get(i, 0), RANK.get(cards[i].get('rarity'), 5), i))
out = {'cards': [{'id': i, 'name': cards[i]['name'], 'field': cards[i].get('field', ''), 'rarity': cards[i].get('rarity', ''), 'quests': used.get(i, 0), 'monster': mc.get(i, ''), 'desc': cards[i].get('description', '')} for i in need],
    'monsters': [m | {'art': 'mon_' + m['id'] in art, 'model': ready.get(m['id'], '')} for m in mons],
    'animals': [{'id': i, 'name': a['name'], 'first': i in FIRST} for i, a in sorted(J('data/life.json')['species'].items(), key=lambda x: x[0] not in FIRST)],
    'models': [{'id': 'boar', 'what': '멧돼지(사냥터)·거대 멧돼지 — 지금은 곰 모델이 대신 섬'}, {'id': 'frigate', 'what': '프리깃(배) — 모델 없음, 캐러크가 대신 뜸'}] + [{'id': i, 'what': '배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)'} for i in ('brigantine', 'privateer', 'corvette', 'east_indiaman', 'fluyt', 'galley', 'junk', 'xebec', 'ironclad_frigate', 'paddle_steamer', 'ship-pirate-small')]}
json.dump(out, open('docs/ART_REQUESTS.json', 'w'), ensure_ascii=False, indent=1)
L = ['# 제작 요청서 (자동 생성 · tools/art_requests.py)', '', '순서는 오너 지시(2026-12-26 13:01): **지식카드 그림 완료 → 그 그림을 원화로 3D 괴물 제작.**', '지식카드 그림은 ChatGPT 직접 제작만 허용. 완성본은 `roblox-games/mare-essentia/assets/cardart/<id>.png` + `.license.json`(PROJECT_ORIGINAL_ART).', '',
    '## 괴물 원화 규격', '- 파일 이름 `mon_<id>.png`. 엮인 카드는 대부분 유물·유적 그림이라 괴물 모습이 없다 → 괴물이 직접 나오는 카드 그림을 따로 그린다.', '- 카드 그림 한 장이 그대로 원화다: 전신이 다 보이게, 3/4 정면, 배경은 사는 곳. 무엇인지 알아볼 특징(뿔·꼬리·무늬)을 가리지 않는다.', '- 3D 는 그림의 실루엣·대표색 5개·특징 3개를 맞춘다. 동작 7개(Idle·Walk·Run·Attack·Attack_Heavy·Hit·Death), 삼각형 1만 안팎, 표면은 색칠 한 겹이 아니라 색·요철·거칠기 그림(1024) 세 장. 도형을 이어 붙인 티, 한 덩어리 색은 불합격(기존 15종이 이래서 전부 뺐다).', '- 사람 모습인 것은 옷을 다 갖춰 입힌다(노출 없음).', '',
    f"## ① 지식카드 그림 {len(out['cards'])}장", '괴물이 걸린 것 → 의뢰에 많이 나오는 것 → 등급 순.', '', '| # | id | 이름 | 분야 | 등급 | 의뢰 | 괴물 |', '|--|--|--|--|--|--|--|']
L += [f"| {n} | {c['id']} | {c['name']} | {c['field']} | {c['rarity']} | {c['quests']} | {c['monster']} |" for n, c in enumerate(out['cards'], 1)]
todo = [m for m in out['monsters'] if not m['model']]
L += ['', f'## ② 괴물 카드 그림(원화) {sum(not m["art"] for m in todo)}장 → ③ 3D 괴물 {len(todo)}종 (원화가 끝난 것부터)', '', '| id | 이름 | 몸 | 키(m) | 엮인 이야기 카드 | 원화 | 그림 주문 |', '|--|--|--|--|--|--|--|']
L += [f"| {m['id']} | {m['name']} | {m['form']} | {m['height']} | {', '.join(m['cards'])} | {'O' if m['art'] else '-'} | {m['brief']} |" for m in sorted(todo, key=lambda m: (not m['art'], not m['cards'], not m['asset']))]
L += ['', f"## ④ 사냥 동물 다시 만들기 {len(out['animals'])}종 (기존 것은 전부 불합격 → 뺐음. 합격한 것을 data/animal_ready.json 에 적으면 그 동물부터 사냥이 열림)", '', '털·근육·발·눈이 보이게, 색이 튀지 않게(호랑이가 새빨갛고 늑대 다리가 꺾여 있음). 먼저: ' + ', '.join(a['name'] for a in out['animals'] if a['first']) + '. 다음: ' + ', '.join(a['name'] for a in out['animals'] if not a['first'])]
L += ['', '## ⑤ 그 밖의 모델', ''] + [f"- `{m['id']}`: {m['what']}" for m in out['models']]
open('docs/ART_REQUESTS.md', 'w').write('\n'.join(L) + '\n')
print('카드', len(out['cards']), '괴물', len(todo), '/', len(mons), '원화 준비된 괴물', sum(m['art'] for m in todo))

#!/usr/bin/env python3
"""로블록스판 저장소에 이미 있는 자산을 고도판에 연결한다(크기만 줄임). 새로 만들지 않는다.
- 도감 카드 원화: license.json 이 PROJECT_ORIGINAL_ART·CC0 인 것만. SEALED.json(봉인)·출처 파일 없는 그림은 쓰지 않는다(assets/cardart/SEALED.md 규칙).
- 배 모델: 배 id 와 같은 이름의 v5(없으면 custom). - 소품: 머스킷.
사용: python3 tools/adopt_assets.py <저장소 루트>"""
import json, os, re, shutil, sys
from PIL import Image
A = os.path.join(sys.argv[1], 'roblox-games/mare-essentia/assets'); P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(P)
J = lambda f: json.load(open(f, encoding='utf-8'))
OK = {'PROJECT_ORIGINAL_ART', 'CC0', 'CC0-1.0', 'Public Domain'}
ids = set(J('data/explore.json')['cards']) | set(J('data/story.json')['cards']) | set(J('data/sea_cards.json')['cards']) | set(J('data/life.json')['cards'])
# 위키미디어 그림: 출처·허가는 CardArtCredits.luau 가 정본. 오너 지시(2026-12-26 "퀄 나쁘면 제거, 그 외 사용 가능하면 사용")로 눈으로 고른 것만.
# 뺀 것(주제 불일치·현대 물건·저화질): 식물 해부도·공기 펌프(에어컨)·산과 염기(비누)·천연 염료·무역풍 지도·천연두(전자현미경)·리바이어던(홉스 책 표지)·바다뱀·부표·측심줄·수리남 곤충
WIKI = '''ast_aurora ast_comet ast_halley_comet ast_halley_prediction ast_jupiter_moons ast_saturn_rings ast_venus bot_potato bot_systema_naturae bot_tea_plant bot_tulip chem_mercury chem_oxygen
geo_north_notes med_cell_observation med_cinchona med_opium min_marble min_slate nav_portolan phi_natural_law phi_skepticism phi_utopia phi_vacuum phy_papin_digester phy_refraction relic_runestone
site_belem_tower site_hadrian_wall site_newgrange site_pont_du_gard site_skara_brae zoo_cod zoo_redi_experiment zoo_salmon zoo_seal zoo_stork'''.split()
raw = open(sys.argv[1] + '/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/CardArtCredits.luau', encoding='utf-8').read(); credit = {}
for i in WIKI:
    m = re.search(r'(?:\["%s"\]|\b%s\b)\s*=\s*\{\s*credit\s*=\s*"([^"]*)",\s*license\s*=\s*"([^"]*)"' % (i, i), raw)
    if m and re.match(r'(Public domain|CC0|CC BY( |$))', m.group(2), re.I): credit[i] = {'by': m.group(1), 'license': m.group(2)}
sealed = set(J(f'{A}/cardart/SEALED.json')['sealed']); os.makedirs('assets/cards', exist_ok=True); n = 0; skip = []
for i in sorted(ids):
    p = next((x for x in (f'{A}/cardart/{i}.{e}' for e in ('jpg', 'png', 'webp')) if os.path.exists(x)), None)
    if not p: continue
    lic = J(p + '.license.json').get('license') if os.path.exists(p + '.license.json') else None
    if i in sealed or (lic not in OK and i not in credit): skip.append(i); continue
    im = Image.open(p); a = im.mode in ('RGBA', 'LA', 'P') and im.convert('RGBA').getchannel('A').getextrema()[0] < 250; im = im.convert('RGBA' if a else 'RGB'); s = min(1, 512 / max(im.size)); im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS).save(f'assets/cards/{i}.webp', quality=80, method=6); n += 1
json.dump(credit, open('data/card_credits.json', 'w'), ensure_ascii=False, indent=0)
ships = J('data/ports.json')['Ships']; no = []; m = 0; os.makedirs('assets/ships', exist_ok=True)
for s in list(ships) + ['flying_dutchman']:
    p = next((x for x in (f'{A}/naval/{s}-v5.glb', f'{A}/naval/{s}-custom.glb') if os.path.exists(x)), None)
    if not p: no.append(s); continue
    shutil.copy(p, f'assets/ships/{s}.glb'); m += 1
os.makedirs('assets/props', exist_ok=True); shutil.copy(f'{A}/relics/weapon-flintlock-musket.glb', 'assets/props/musket.glb')
print('WIKI', len(credit), [i for i in WIKI if i not in credit]); print('CARDS', n, '제외(봉인·출처 없음)', len(skip), '/ 원화 없는 카드', len(ids) - n - len(skip)); print('SHIPS', m, '없음', no)

#!/usr/bin/env python3
"""교역품 3D 모델 고르기(2026-12-26 오너 "3D 교역품으로 대체"): 원판 그대로 우선순위
1) 로블록스판 assets/cargo/<상품>.glb  2) 원판 Game.client GOOD_ICON 의 Cargo 대체 모델
3) 원판 RESTRICTED_CARGO_ICON: 술·가공 술·술 브랜드 = barrel(통)  4) 특산 브랜드 = 그 브랜드 레시피 가공품의 모델
5) 원판에 3D 대체가 없는 기본 상품 몇 개만 같은 물건의 기존 Cargo 모델(아래 SAME_THING, 새 모델 없음)
결과: data/goods3d.json {상품: cargo 모델 이름}. 사용: python3 goods3d_map.py <저장소 루트>"""
import json, os, re, sys
root = sys.argv[1]
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(root, 'roblox-games/mare-essentia')
goods = json.load(open(os.path.join(proj, 'data/ports.json')))['Goods']
cargo = {f[:-4] for f in os.listdir(os.path.join(R, 'assets/cargo')) if f.endswith('.glb')}
src = open(os.path.join(R, 'src/StarterPlayer/Game.client.luau'), encoding='utf-8').read()
icon = dict(re.findall(r'\b(\w+)\s*=\s*\{\s*"Cargo",\s*"([\w-]+)"', src))
ALCOHOL = {'beer', 'sake', 'wine', 'rum', 'p_beer', 'p_aged_beer', 'p_wine', 'p_vintage_wine', 'p_sake', 'p_sugar_rum'}
SAME_THING = {'salt': 'bag', 'pepper': 'pepper-mill', 'tea': 'cup-tea', 'coffee': 'cup-coffee', 'cloth': 'textiles-stack-large',
              'iron': 'iron-bars', 'olive_oil': 'bottle-oil', 'timber': 'wood-log-stack', 'capture_mahi': 'fish-large',
              'capture_swordfish': 'fish-large', 'p_ginseng_medicine': 'ginseng'}
out = {}
def pick(g):
    if g in cargo: return g
    if g in ALCOHOL: return 'barrel'
    if g in icon and icon[g] in cargo: return icon[g]
    if g in SAME_THING and SAME_THING[g] in cargo: return SAME_THING[g]
    return None
for g in sorted(goods):
    m = pick(g)
    if not m and g.startswith('b_'):
        base = 'p_' + g.split('_', 2)[2]
        m = pick(base)
    if m: out[g] = m
json.dump(out, open(os.path.join(proj, 'data/goods3d.json'), 'w'), ensure_ascii=False, indent=1, sort_keys=True)
miss = [g for g in goods if g not in out]
print('GOODS3D', len(out), '/', len(goods), 'missing', miss)

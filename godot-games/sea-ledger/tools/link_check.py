#!/usr/bin/env python3
"""모든 자원·학문·기술·건축·직업·교역품이 한 줄로 이어졌는지 세어 본다. 외딴 것이 있으면 이름을 찍고 실패한다.
RAW: 가공법이 없는 원료도 '캐고 기르는 기술'에는 걸린다. MORE: 원본에 이어진 기술이 없던 학문 여덟을 기술에 거는 줄."""
import json, os, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = lambda n: json.load(open(f'{P}/data/{n}.json'))
G, N, S, Q = J('ports')['Goods'], J('nation_tech'), J('science_tree'), J('port_growth')
RAW = {'fishery': 'curing', 'reef': 'jewel', 'salt': 'salt', 'farm': 'granary', 'orchard': 'press', 'pasture': 'tanning', 'forest': 'sawmill', 'mine': 'furnace', 'caravan': 'ledger', 'fire': 'kiln', 'guild': 'loom'}
BY = {'pepper': 'spice', 'cinnamon': 'spice', 'cloves': 'spice', 'nutmeg': 'spice', 'saffron': 'spice', 'vanilla': 'spice', 'fur': 'tanning', 'sealskin': 'tanning', 'raisins': 'brew', 'dates': 'brew', 'maize': 'brew', 'ebony': 'cabinet', 'mahogany': 'cabinet', 'sandalwood_hi': 'cabinet', 'iron': 'forge', 'apple': 'granary', 'milk': 'ferment', 'cheese': 'ferment', 'wool': 'loom', 'silk': 'sericulture', 'lacquer': 'cabinet', 'spice': 'spice', 'tea': 'leafcure', 'coffee': 'leafcure', 'cocoa': 'leafcure', 'sugar': 'sugar', 'cotton': 'loom', 'linen': 'loom', 'indigo': 'dye', 'cochineal': 'dye', 'brazilwood': 'dye', 'logwood': 'dye', 'ginseng': 'apothecary', 'camphor': 'perfume', 'sandalwood': 'perfume', 'incense': 'perfume', 'ambergris': 'perfume', 'glass': 'glass', 'whale_oil': 'oil_lamp',
 'beer': 'brew', 'wine': 'brew', 'sake': 'brew', 'rum': 'distill', 'marble': 'carving', 'nitrate': 'powder', 'gems': 'jewel', 'jade': 'jewel', 'amber': 'jewel', 'ivory': 'jewel', 'gold': 'refine', 'silver': 'refine', 'feathers': 'tanning', 'gum_arabic': 'printing', 'carpet': 'loom', 'guano': 'manure', 'capture_mahi': 'curing', 'capture_swordfish': 'curing'}
MORE = {'economics': 'port_law', 'ecology': 'manure', 'paleontology': 'anatomy', 'lostland': 'projection'}
site = {}
for p in Q['ports'].values():
    for z, l in p['res'].items():
        for g in l: site[g] = z
site.update({'capture_mahi': 'fishery', 'capture_swordfish': 'fishery'})
T = {t['id']: t for t in N['techs']}; made = {}
for t in T.values():
    for g in t['goods']: made['p_' + g[2:]] = t['id']
link, lone = {}, []
for g in G:
    if g.startswith('b_'): t = next((v for k, v in made.items() if g.endswith(k[2:])), None)
    elif g.startswith('p_'): t = made.get(g)
    else: t = BY.get(g) or RAW.get(site.get(g))
    if t in T: link[g] = t
    else: lone.append(G[g]['name'])
D = {d['id']: d for d in S['disciplines']}; ok = {}
for d in D:
    kids = [x['id'] for x in D.values() if d in (x['parent'], x['with'])]
    ok[d] = bool(D[d]['techs']) or d in MORE or any(D[k]['techs'] or k in MORE for k in kids) or any(D[q]['techs'] for k in kids for q in [x['id'] for x in D.values() if k in (x['parent'], x['with'])])
ld = [D[d]['name'] for d in D if not ok[d]]
bare = [t['name']['ko'] for t in T.values() if not t['buildings'] and not t['goods']]
print('교역품 %d/%d · 학문 %d/%d · 건물 %d/%d · 직업 %d · 기술 %d (배·바다에만 쓰이는 기술: %s)' % (len(link), len(G), sum(ok.values()), len(D), len([b for b in N['buildings'].values() if b['tech'] in T]), len(N['buildings']), len(N['jobs']), len(T), ', '.join(bare)))
if lone or ld: sys.exit('외딴 것: %s %s' % (lone, ld))
json.dump({'note': __doc__, 'good_tech': link, 'good_site': site, 'disc_tech': MORE}, open(P + '/data/link_map.json', 'w'), ensure_ascii=False, separators=(',', ':'))

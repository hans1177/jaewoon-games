"""원판 WorldEvents.luau(재해·호황)와 Specialties.luau 의 Voyagers(떠도는 항해자)를 data/world_life.json 으로. 숫자·이름 그대로.
사용: python3 tools/world_life.py <WorldEvents.luau> <Specialties.luau>"""
import json, re, sys
def val(s):
    s = re.sub(r'(\w+) = ', r'"\1": ', s)
    while re.search(r'\{((?:\s*"[^"]*"\s*,?)*)\s*\}', s):
        n = re.sub(r'\{((?:\s*"[^":]*"\s*,?)+)\s*\}', lambda m: '[' + m.group(1).strip().rstrip(',') + ']', s)
        if n == s: break
        s = n
    s = re.sub(r'"follow": \{(.*)\} ?\}$', r'"follow": [\1] }', s)
    return json.loads(re.sub(r',\s*([}\]])', r'\1', s))
W = [val(l.strip().rstrip(',')) for l in open(sys.argv[1], encoding='utf-8') if l.strip().startswith('{ id = "')]
s = open(sys.argv[2], encoding='utf-8').read(); s = s[s.index('local Voyagers = {'):s.index('local VoyagerById')]
V = [val(l.strip().rstrip(',')) for l in s.splitlines() if l.strip().startswith('{ id = "')]
EN = {'v_hendrik': 'Hendrik van der Bull', 'v_maria': 'Maria de Sousa', 'v_giovanni': 'Giovanni Mocenigo', 'v_ahmed': 'Ahmed Reis', 'v_nakamura': 'Nakamura Zen\'emon', 'v_suleiman': 'Suleiman al-Harthi', 'v_vasco': 'Vasco Afonso', 'v_anne': 'Anne Willoughby', 'v_cartier': 'Jacques de La Rochelle', 'v_diego': 'Diego de la Vega', 'v_hartmann': 'Major Hartmann', 'v_james': 'Captain James Quinn', 'v_beatrice': 'Beatrice de Montmorency', 'v_barbarossa': 'Kara Ali Reis', 'v_drake': 'Edward Purcell', 'v_dirk': 'Dirk de Zwart', 'v_red': 'Red-Beard Angelo', 'v_jade': 'Madam Zhang of Jade', 'v_caleb': 'Caleb Hill (Black Flag Company)', 'v_tomas': 'Father Tomas'}
FX = {'fx_edo_fire': 'Great Meireki Fire of Edo', 'fx_port_royal': 'Port Royal Earthquake', 'fx_fuji': 'Hoei Eruption of Mount Fuji', 'fx_marseille_plague': 'Great Plague of Marseille', 'fx_calcutta_cyclone': 'Calcutta Cyclone', 'fx_irish_famine': 'Irish Frost and Famine', 'fx_bengal_famine': 'Great Bengal Famine', 'fx_great_hurricane': 'Great Hurricane of 1780', 'fx_calabria_quake': 'Calabrian Earthquakes', 'fx_mocha_boom': 'Mocha Coffee Boom', 'fx_1715_fleet': 'Wreck of the 1715 Treasure Fleet', 'fx_diamantina': 'Diamonds Found in Brazil', 'fx_huaynaputina': 'Eruption of Huaynaputina', 'fx_venice_plague': 'Venetian Plague of 1630', 'fx_vesuvius': 'Eruption of Vesuvius, 1631', 'fx_chile_quake': 'Chilean Earthquake of 1647', 'fx_bank_amsterdam': 'Bank of Amsterdam Founded', 'fx_nystad': 'Peace of Nystad', 'fx_madras_founded': 'Fort St George Founded at Madras'}
old = {e['id']: e['en'] for e in json.load(open('data/world_sim.json'))['events']}
TITLE = {'yellow_fever': 'Yellow fever in {r}', 'tsunami': 'Tsunami in {r}', 'hard_winter': 'Hard winter in {r}', 'uprising': 'Uprising in {r}', 'bank_crash': 'Speculative bubble bursts in {r}', 'new_plant': 'New crop in {r}', 'canal_opened': 'Canal opened in {r}'}
for e in W: e['en'] = old.get(e['id']) or FX.get(e['id']) or TITLE.get(e['id']) or e['title']
for v in V: v['en'] = EN[v['id']]
P = json.load(open('data/ports.json')); bad = [(v['id'], c) for v in V for c in v['circuit'] if c not in P['Ports']]
print('events', len(W), 'voyagers', len(V), 'no port', bad, 'no en', [e['id'] for e in W if e['en'] == e['title']], 'goods?', sorted({g for e in W for g in e['goods'] if g not in P['Goods']}))
json.dump({'note': '원판 WorldEvents·Voyagers (tools/world_life.py)', 'events': W, 'voyagers': V}, open('data/world_life.json', 'w'), ensure_ascii=False, indent=0)

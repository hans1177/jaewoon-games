"""원판 LifeDetail.luau 의 글·문턱을 그대로 뽑아 data/life_detail.json 을 만든다. 사용: python3 tools/life_detail.py <LifeDetail.luau>"""
import json, re, sys
s = open(sys.argv[1], encoding='utf-8').read()
def block(name):
    i = s.index('M.%s = {' % name); d = 0
    for j in range(s.index('{', i), len(s)):
        d += (s[j] == '{') - (s[j] == '}')
        if d == 0: return s[s.index('{', i):j + 1]
def strs(t): return re.findall(r'"([^"]*)"', t)
kv = lambda t: {k: v for k, v in re.findall(r'(\w+) = "([^"]*)"', t)}
o = {'seasons': strs(block('SEASONS')), 'days': int(re.search(r'DAYS_PER_SEASON = (\d+)', s)[1])}
o['season_notes'] = {k: strs(v) for k, v in re.findall(r'(\w+) = \{([^{}]*)\}', block('SEASON_NOTES'))}
o['weather_notes'] = {k: kv(v) for k, v in re.findall(r'(\w+) = \{([^{}]*)\}', block('WEATHER_NOTES'))}
o['tools'] = kv(block('TOOLS'))
rows = lambda n: [{'need': int(a), 'name': b} for a, b in re.findall(r'need = (\d+), name = "([^"]*)"', block(n))]
o['tool_tiers'] = rows('TOOL_TIERS'); o['bond'] = rows('BOND'); o['neighbors'] = strs(block('NEIGHBORS'))
o['traits'] = [kv(t) for t in re.findall(r'\{ (id = [^{}]*)\}', block('TRAITS'))]
o['critique'] = [{'need': int(a), 'name': b} for a, b in re.findall(r'\{ (\d+), "([^"]*)" \}', block('CRITIQUE'))]
o['salvage'] = kv(block('SALVAGE'))
i = s.index('function M.rhythmPraise'); o['praise'] = {a: b for a, b in re.findall(r'combo >= (\d+) then return "([^"]*)"', s[i:i + 400])}
json.dump(o, open('data/life_detail.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print({k: len(v) if hasattr(v, '__len__') else v for k, v in o.items()})

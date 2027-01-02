#!/usr/bin/env python3
"""참고자료 받기: data/catalog 의 이름마다 짝지은 영어 위키백과 글 머리말을 받아 임시 폴더에 둔다. 저장소에는 제목·주소·판 번호·한국어 제목만 남긴다(data/catalog/refs.json).
쓰는 법: python3 tools/refs_fetch.py 임시폴더. 글은 CC BY-SA 4.0 이라 문장을 옮기지 않고 사실만 확인해 새로 쓴다. 한 번에 스무 개씩 묻고, 쉬라는 시간(Retry-After)을 지킨다."""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); C = P + '/data/catalog/'; O = sys.argv[1]; os.makedirs(O, exist_ok=True); kind = ''; T = []
for l in open(C + '참고_제목.txt'):
    l = l.strip()
    if not l or l[0] == '#': continue
    if l[0] == '[': kind = l[1:-1]; continue
    T += [(kind, *x.split('=', 1)) for x in l.split('|')]
for k in ('건축', '정치', '문화'):
    for l in open(C + k + '.txt'):
        if l.strip() and l[0] != '#': T += [(k, *[y.strip() for y in x.split('=', 1)]) for x in l.strip().split('|')[2].split(';')]
F = O + '/pages.json'; got = json.load(open(F)) if os.path.exists(F) else {}
def ask(q):
    u = 'https://en.wikipedia.org/w/api.php?' + urllib.parse.urlencode({'action': 'query', 'format': 'json', 'formatversion': 2, 'redirects': 1, **q})
    for i in range(12):
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'SeaLedgerCatalog/1.0 (https://github.com/hans1177/jaewoon-games)'}), timeout=40))
        except urllib.error.HTTPError as e: time.sleep(int(e.headers.get('retry-after') or 30) + 3)
        except Exception: time.sleep(10)
    sys.exit('너무 자주 물어서 쉬어야 한다')
todo = [t for t in dict.fromkeys(x[2] for x in T) if t not in got]
for i in range(0, len(todo), 20):
    part = todo[i:i + 20]; pages, cont = {}, {}
    while True:
        r = ask({'titles': '|'.join(part), 'prop': 'extracts|info|langlinks', 'exintro': 1, 'explaintext': 1, 'exlimit': 20, 'lllang': 'ko', 'lllimit': 500, 'inprop': 'url', **cont})
        for p in r['query']['pages']: pages.setdefault(p['title'], {}).update(p)
        go = {**{x['from']: x['to'] for x in r['query'].get('normalized', [])}}; re = {x['from']: x['to'] for x in r['query'].get('redirects', [])}
        cont = r.get('continue')
        if not cont: break
    for t in part:
        n = go.get(t, t); n = re.get(n, n); p = pages.get(n, {})
        got[t] = None if p.get('missing') or not p else {'title': n, 'url': p.get('fullurl', ''), 'rev': p.get('lastrevid', 0), 'ko': (p.get('langlinks') or [{}])[0].get('title', ''), 'text': p.get('extract', '')}
    json.dump(got, open(F, 'w'), ensure_ascii=False); print(min(i + 20, len(todo)), '/', len(todo), flush=True); time.sleep(3)
R, bad = {}, []
for k, n, t in T:
    g = got.get(t)
    if not g or len(g['text']) < 80: bad.append(f'{k} {n}={t}')
    if g: R.setdefault(k, {})[n] = {x: g[x] for x in ('title', 'url', 'rev', 'ko')}
json.dump({'note': __doc__, 'license': 'Wikipedia contributors, CC BY-SA 4.0', **R}, open(C + 'refs.json', 'w'), ensure_ascii=False, indent=0)
print({k: len(v) for k, v in R.items()}, '못 찾음', len(bad)); print('\n'.join(bad))

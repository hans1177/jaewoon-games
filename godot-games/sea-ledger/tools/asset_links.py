#!/usr/bin/env python3
"""자산 연결 검사: 코드에 적힌 res:// 경로와 자료가 부르는 그림·모델이 실제로 있는지, 아이콘·초상·동물·교역품·항구 부품까지 전부 본다.
빠진 것이 하나라도 있으면 종료코드 1. 사용: python3 tools/asset_links.py [--unused 원본저장소]"""
import glob, json, os, re, sys
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(P)
miss = {}
def need(kind, path):
    if not os.path.exists(path): miss.setdefault(kind, set()).add(path)
code = {f: open(f, encoding='utf-8').read() for f in glob.glob('scripts/*.gd')}
for f, s in code.items():
    for m in re.findall(r'"res://([^"%]+\.\w+)"', s): need('코드 경로 ' + os.path.basename(f), m)
icons = set()
for s in code.values():
    icons |= set(re.findall(r'UISkin\.icon\("(\w+)"\)', s)) | set(re.findall(r'UISkin\.pair\("(\w+)"', s))
    for d in re.findall(r'UISkin\.icon\((\{[^}]*\})', s): icons |= set(re.findall(r':\s*"(\w+)"', d))
icons |= {v[0] for v in re.findall(r'"\w+": \["(\w+)", "WHY_(\w+)"\]', code['scripts/explore.gd'])}
for i in icons:
    if not os.path.exists(f'assets/ui/icons3d/{i}.png') and not os.path.exists(f'assets/ui/icons/{i}.svg'): miss.setdefault('아이콘', set()).add(i)
por = json.load(open('data/portraits.json'))
for f in [x for v in por['hero'].values() for x in v] + list(por['crew'].values()) + [x for v in por['cast'].values() for x in v] + [x['f'] for x in por['npc']]: need('초상', 'assets/portraits/' + f)
st = json.load(open('data/story.json'))
for c in st['companions']:
    if c['id'] not in por['crew']: miss.setdefault('동료 초상', set()).add(c['id'])
for n in json.load(open('data/ports.json'))['Nations']:
    need('깃발', f'assets/ui/flags/{n}.png')
    if len(por['hero'].get(n, [])) < 6 or len(por['cast'].get(n, [])) != 4: miss.setdefault('나라 초상', set()).add(n)
life = json.load(open('data/life.json'))
for a in json.load(open('data/animal_ready.json')): need('동물', f'assets/animals/{a}.glb')   # 합격한 것만
for f in set(re.findall(r'"(zoo_\w+)"', code['scripts/fishing_view.gd'])): need('물고기', f'assets/animals/{f}.glb')
for k, kit in json.load(open('data/port_kits.json'))['kits'].items():
    for n in [kit.get('plaza'), kit.get('landmark')] + (kit.get('stalls') or []):
        if n: need('항구 부품', f'assets/shared/town/{n}.glb')
need('소품', 'assets/props/musket.glb')
for s_ in json.load(open('data/ports.json'))['Ships']:
    if s_ != 'frigate': need('배', f'assets/ships/{s_}.glb')   # 프리깃은 원본에도 모델이 없어 캐랙으로 보인다
print('도감 원화 연결', len(glob.glob('assets/cards/*.webp')))
goods = json.load(open('data/ports.json'))['Goods']; ok3 = {os.path.basename(p)[:-4] for p in glob.glob('assets/goods3d_glb/*.glb')}; img = {os.path.basename(p).split('.')[0] for p in glob.glob('assets/goods*/*.*')}
no_img = [g for g in goods if g not in img]; no_glb = [g for g in goods if g not in ok3]
for k, v in sorted(miss.items()): print('없음', k, sorted(v)[:12], f'({len(v)})')
print('교역품', len(goods), '· 자기 그림 없음', len(no_img), no_img[:12], '· 3D 없음', len(no_glb), no_glb[:12])
print('ASSET_LINKS missing=%d' % sum(map(len, miss.values())))
if '--unused' in sys.argv:
    A = sys.argv[sys.argv.index('--unused') + 1] + '/roblox-games/mare-essentia/assets'
    for d in sorted(os.listdir(A)):
        if os.path.isdir(f'{A}/{d}'):
            fs = [f for f in glob.glob(f'{A}/{d}/**/*', recursive=True) if f.endswith(('.glb', '.png', '.jpg', '.webp')) and os.path.getsize(f) > 1000]
            print('원본', d, len(fs), [os.path.basename(x) for x in fs[:6]])
sys.exit(1 if miss else 0)

#!/usr/bin/env python3
"""인물 초상 분류표와 게임용 그림. 원본: roblox-games/mare-essentia/assets/portraits (PROJECT_ORIGINAL_ART, 오너 제공).
갈래: hero(주인공, 나라별 6) · crew(동료 52) · cast(나라별 이야기 주역) · npc(항구 인물: 문화권·직업·성별·나이).
사용: python3 tools/portraits.py <원본 저장소 루트>  →  assets/portraits/{hero,crew,npc}/*.webp, data/portraits.json"""
import json, os, sys, glob
from PIL import Image
root = sys.argv[1]; src = os.path.join(root, 'roblox-games/mare-essentia/assets/portraits')
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); out = os.path.join(here, 'assets/portraits')
for k in ('hero', 'crew', 'npc'): os.makedirs(os.path.join(out, k), exist_ok=True)

def save(path, dst, h):
    im = Image.open(path).convert('RGB'); w = round(im.width * h / im.height)
    im.resize((w, h), Image.LANCZOS).save(dst, quality=80, method=6)

cat = {'hero': {}, 'crew': {}, 'cast': {}, 'npc': []}
for p in sorted(glob.glob(src + '/hero_*_v2_0[1-6].png')):
    n = os.path.basename(p)[5:-10]; i = p[-6:-4]; f = f'hero/{n}_{i}.webp'
    save(p, f'{out}/{f}', 460); cat['hero'].setdefault(n, []).append(f)
for p in sorted(glob.glob(src + '/comp_[chnt]_*.png') + glob.glob(src + '/comp_n_*.jpg')):
    i = os.path.basename(p)[5:-4]
    save(p, f'{out}/crew/{i}.webp', 420); cat['crew'][i] = f'crew/{i}.webp'

# 직업: nav 항해 · mer 상인 · sch 학자·서기 · art 장인·목수·직공 · wrk 일꾼·농부·어부 · nob 귀족·관리 · mil 군인 · med 의사·연금 · bot 식물·정원 · mus 예인 · rel 성직
# (번호, 직업, 성별, 나이 y 젊음 / m 중년 / o 노인). 상의를 입지 않은 그림은 넣지 않는다.
T = {
 ('event_europe', 'europe'): '1 nav m m|2 wrk m y|3 sch m m|4 sch m y|5 wrk m y|6 mer m m|7 nob m m|8 mer m m|9 wrk m m|10 nav m m|11 art m m|12 wrk m m|13 sch m m|14 art m m|15 mer f y|16 sch f y|17 mer f m|18 sch f y|19 nob f m|20 wrk f y',
 ('event_europe_med_bg', 'europe'): '1 med m m|2 rel m y|3 wrk m y|4 sch m m|5 mer m m|6 art m m|7 nob m y|8 bot m y|9 mil m m|10 art m m|11 nob m y|12 nav m y|13 art m m|14 sch m m|15 sch f y|16 mer f m|17 mus f y|18 wrk m y|19 art f y|20 nav m y',
 ('jobs_europe', 'europe'): '1 nav f y|2 mer m y|3 mer f y|4 bot m y|5 art f y|6 nav m m|7 art f m|8 mer m m|9 sch f m|10 sch m m|11 nav f o|12 art m o|13 sch f m|14 sch m o|15 med f o|16 nav m o|17 art f o|18 mer m o|19 sch f o|20 art m o',
 ('event_middle_east', 'middle_east'): '1 nav m m|2 wrk m m|3 sch m m|4 mer m m|5 wrk m m|6 mer m m|7 wrk m y|8 mer m m|9 wrk m y|10 nav m m|11 art m m|12 mer m m|13 sch m m|14 art m m|15 mer f y|16 sch f y|17 mer f m|18 sch f y|19 nob f m|20 wrk f y',
 ('jobs_middle_east', 'middle_east'): '1 nav f y|2 wrk m y|3 sch f y|4 bot m y|5 art f y|6 nav m m|7 art f y|8 mer m m|9 sch f y|10 art m m|11 sch m o|12 art m o|13 mer f o|14 sch m m|15 med f m|16 sch f o|17 art m o|18 mer m o|19 bot f o|20 med m o',
 ('event_africa', 'africa'): '1 nav m m|2 wrk m m|3 sch m m|5 nob m m|6 mer m o|7 wrk m m|8 mer m m|9 wrk m y|10 nav m m|11 art m m|12 mer m m|13 sch m m|15 mer f y|16 sch f y|17 mer f m|18 sch f y|19 nob f m|20 wrk f y',
 ('jobs_africa', 'africa'): '1 nav m m|2 art f y|3 mer m m|4 bot f y|5 sch m y|6 nav f m|7 art m m|8 mer f m|9 sch m m|10 med m m|11 nav m o|12 art f o|13 mer m o|14 mer f o|15 sch m o|16 sch f o|17 art m o|18 mer f o|19 sch m o|20 wrk m o',
 ('event_east_asia', 'east_asia'): '1 nav m m|2 wrk m m|3 sch m m|4 wrk m m|5 mil m m|6 mer m m|7 wrk m m|8 mer m m|9 wrk m y|10 nav m m|11 art m m|12 wrk m m|13 sch m m|14 art m m|15 nob f y|16 sch f y|17 mer f y|18 sch f m|19 nob f m',
 ('jobs_east_asia', 'east_asia'): '1 nav f y|2 art m y|3 mer f y|4 bot m y|5 art f y|6 nav m m|7 wrk f y|8 mer m m|9 sch f y|10 med m m|11 nav f m|12 art m m|13 mer f m|14 mer m m|15 art f m|16 sch m o|17 art m o|18 mer f o|19 sch m o|20 wrk f o',
 ('event_new_world_bg', 'new_world'): '1 nav m m|3 sch m m|4 wrk m y|5 nob m m|7 nav m m|8 mer m o|10 nav m m|11 art m m|12 wrk m m|13 sch m m|17 mer f m|18 sch f y|19 wrk f y|20 wrk f y',
 ('jobs_new_world', 'new_world'): '1 nav f y|2 wrk m y|3 mer f y|5 sch m y|6 nav m m|7 art f y|8 mer f m|9 wrk m m|10 art f y|11 nav m m|12 art m o|13 mer f o|14 bot f m|15 med m o|16 sch f o|17 wrk f o|18 mer m o|19 wrk f o|20 sch m o',
 ('event_oceania_work_bg', 'oceania'): '1 nav m y|3 wrk m y|4 wrk f y|5 nob m o|6 nav m m|8 art m y|9 wrk m y|10 wrk m y|11 nav f y|12 mil m m|13 mer m m|15 nav m y|16 mer f y|18 wrk f y|20 wrk f y',
 ('clergy_europe', 'europe'): '1 rel m y|2 rel m y|3 rel m m', ('clergy_east_asia', 'east_asia'): '1 rel m y|2 rel m m|3 rel m m', ('clergy_south_asia_mideast', 'middle_east'): '1 rel m m|2 rel m m|3 rel m m',
}
for (fam, cul), rows in T.items():
    for r in rows.split('|'):
        i, job, sex, age = r.split(); f = f'npc/{fam}_{int(i):02d}.webp'
        save(f'{src}/{fam}_{int(i):02d}.png', f'{out}/{f}', 300)
        cat['npc'].append({'f': f, 'c': cul, 'j': job, 's': sex, 'a': age})

# 나라별 주역: 스승 · 빚쟁이 · 라이벌 · 지킴이. (같은 인물이 동료면 동료 그림을 쓴다)
def npc(fam, i): return f'npc/{fam}_{i:02d}.webp'
E, M, J, ME, JM, A, JA, EA, JE, N, JN = 'event_europe', 'event_europe_med_bg', 'jobs_europe', 'event_middle_east', 'jobs_middle_east', 'event_africa', 'jobs_africa', 'event_east_asia', 'jobs_east_asia', 'event_new_world_bg', 'jobs_new_world'
C = lambda i: f'crew/{i}.webp'
cat['cast'] = {
 'portugal': [npc(E, 10), npc(J, 10), npc(M, 11), npc(J, 1)], 'spain': [npc(E, 1), npc(J, 8), npc(E, 19), C('n_spain')],
 'england': [npc(J, 16), npc(E, 8), npc(E, 2), npc(J, 15)], 'netherlands': [npc(J, 14), npc(M, 5), npc(M, 4), npc(E, 9)],
 'france': [npc(E, 7), npc(E, 5), npc(M, 7), C('n_france')], 'denmark': [npc(J, 18), npc(M, 9), npc(E, 20), C('n_denmark')],
 'sweden': [npc(J, 20), npc(J, 2), npc(J, 13), C('n_sweden')], 'venice': [npc(M, 13), npc(M, 14), npc(E, 15), C('n_venice')],
 'ottoman': [npc(ME, 6), npc(JM, 8), npc(ME, 19), C('n_ottoman')], 'swahili': [npc(JA, 13), npc(A, 6), npc(A, 19), C('n_swahili')],
 'malabar': [npc(JM, 18), npc(E, 13), npc(E, 4), npc(ME, 2)], 'china': [npc(JE, 16), npc(EA, 3), npc(EA, 13), C('n_china')],
 'korea': [npc(EA, 5), npc(JE, 19), npc(EA, 10), C('n_korea')], 'japan': [npc(JE, 17), npc(JE, 8), npc(JE, 2), C('n_japan')],
 'new_spain': [npc(N, 5), npc(E, 7), npc(JN, 7), npc(JN, 3)],
}
json.dump(cat, open(f'{here}/data/portraits.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print('PORTRAITS hero', sum(map(len, cat['hero'].values())), 'crew', len(cat['crew']), 'npc', len(cat['npc']))

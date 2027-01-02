#!/usr/bin/env python3
"""로블록스(Luau 원본) ↔ 고도(GDScript 이식) 동등성 검사. 같은 입력표(cases.json)를 양쪽에 넣고 결과를 비교한다.
정수(가격·일수·보급)는 정확히 같아야 하고, 실수는 1e-6 상대오차 안이어야 한다. 하나라도 다르면 종료코드 1.
사용: python3 parity.py <저장소 루트> <luau 실행파일> <godot 실행파일>"""
import json, os, re, shutil, subprocess, sys, tempfile

root, luau, godot = sys.argv[1:4]
here = os.path.dirname(os.path.abspath(__file__))
proj = os.path.abspath(os.path.join(here, '..', '..'))
shared = os.path.join(root, 'roblox-games/mare-essentia/src/ReplicatedStorage/Shared')
cases = json.load(open(os.path.join(here, 'cases.json')))
extra_drift = []  # 도감·해전 데이터 표류도 DRIFT 요약에 넣어 보드 알림이 가게

def lua(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, list): return '{' + ','.join(lua(x) for x in v) + '}'
    if isinstance(v, dict): return '{' + ','.join(f"[{json.dumps(k, ensure_ascii=False)}]={lua(x)}" for k, x in v.items()) + '}'
    return 'nil'

tmp = tempfile.mkdtemp()
# 로블록스 전용 require(script.Parent.X) 를 CLI 용 require("./X") 로만 바꿔 복사한다(로직은 그대로).
for f in os.listdir(shared):
    if f.endswith('.luau'):
        code = open(os.path.join(shared, f), encoding='utf-8').read()
        code = re.sub(r'require\(script\.Parent\.(\w+)\)', r'require("./\1")', code)
        open(os.path.join(tmp, f), 'w', encoding='utf-8').write(code)
src = open(os.path.join(here, 'run_luau.luau')).read()
exp = open(os.path.join(proj, 'tools/export_data.luau')).read()
enc = exp[exp.index('local function enc('):exp.index('\nlocal keys = {}')].replace('%.6g', '%.17g')  # 비교용은 전체 정밀도
src = src.replace('local CASES = nil --@@CASES@@', 'local CASES = ' + lua(cases)).replace('--@@ENC@@', enc)
open(os.path.join(tmp, 'parity_run.luau'), 'w').write(src)
# 해상 도감(data/sea_cards.json)도 원본 SeaCards·KnowledgeCards 에서 매번 새로 뽑는다
sx = open(os.path.join(proj, 'tools/export_seacards.luau')).read().replace('--@@ENC@@', enc)
open(os.path.join(tmp, 'export_seacards_run.luau'), 'w').write(sx)
rs = subprocess.run([luau, 'export_seacards_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
sl = next((l for l in rs.stdout.splitlines() if l.startswith('SEACARDS ')), None)
if not sl:
    print('SEACARDS_EXPORT_FAILED', rs.stderr[-800:]); sys.exit(2)
snew = json.loads(sl[9:]); spath = os.path.join(proj, 'data/sea_cards.json')
sold = json.load(open(spath)) if os.path.exists(spath) else None
if sold != snew:
    if '--write-drift' in sys.argv or sold is None:
        json.dump(snew, open(spath, 'w'), ensure_ascii=False, indent=0); print('SEACARDS_DATA_WRITTEN')
    else:
        print('DRIFT_SEACARDS data/sea_cards.json 이 원본과 다름 → --write-drift'); extra_drift.append('sea_cards.json: 원본 SeaCards/KnowledgeCards 변경')
# 퀘스트(data/quests.json)도 원본 Quests.luau 에서 매번 새로 뽑는다
qx = open(os.path.join(proj, 'tools/export_quests.luau')).read().replace('--@@ENC@@', enc.replace('%.17g', '%.6g'))
open(os.path.join(tmp, 'export_quests_run.luau'), 'w').write(qx)
rq = subprocess.run([luau, 'export_quests_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
ql = next((l for l in rq.stdout.splitlines() if l.startswith('QUESTS ')), None)
if not ql:
    print('QUESTS_EXPORT_FAILED', rq.stderr[-800:]); sys.exit(2)
qnew = json.loads(ql[7:]); qpath = os.path.join(proj, 'data/quests.json')
qold = json.load(open(qpath)) if os.path.exists(qpath) else None
if qold != qnew:
    if '--write-drift' in sys.argv or qold is None:
        json.dump(qnew, open(qpath, 'w'), ensure_ascii=False, separators=(',', ':')); print('QUESTS_DATA_WRITTEN')
    else:
        print('DRIFT_QUESTS data/quests.json 이 원본과 다름 → --write-drift'); extra_drift.append('quests.json: 원본 Quests 변경')
# 탐험 장소·카드(data/explore.json)도 원본 Sites·KnowledgeCards 에서 매번 새로 뽑는다
ex = open(os.path.join(proj, 'tools/export_explore.luau')).read().replace('--@@ENC@@', enc.replace('%.17g', '%.6g'))
open(os.path.join(tmp, 'export_explore_run.luau'), 'w').write(ex)
re_ = subprocess.run([luau, 'export_explore_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
el = next((l for l in re_.stdout.splitlines() if l.startswith('EXPLORE ')), None)
if not el:
    print('EXPLORE_EXPORT_FAILED', re_.stderr[-800:]); sys.exit(2)
enew = json.loads(el[8:]); epath = os.path.join(proj, 'data/explore.json')
eold = json.load(open(epath)) if os.path.exists(epath) else None
if eold != enew:
    if '--write-drift' in sys.argv or eold is None:
        json.dump(enew, open(epath, 'w'), ensure_ascii=False, separators=(',', ':')); print('EXPLORE_DATA_WRITTEN', len(enew['sites']), len(enew['cards']))
    else:
        print('DRIFT_EXPLORE data/explore.json 이 원본과 다름 → --write-drift'); extra_drift.append('explore.json: 원본 Sites/KnowledgeCards 변경')
# 이야기 자료(data/story.json)도 원본에서 매번 새로 뽑는다
ex = open(os.path.join(proj, 'tools/export_story.luau')).read().replace('--@@ENC@@', enc.replace('%.17g', '%.6g'))
open(os.path.join(tmp, 'export_story_run.luau'), 'w').write(ex)
re_ = subprocess.run([luau, 'export_story_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
el = next((l for l in re_.stdout.splitlines() if l.startswith('STORY ')), None)
if not el:
    print('STORY_EXPORT_FAILED', re_.stderr[-800:]); sys.exit(2)
enew = json.loads(el[6:]); epath = os.path.join(proj, 'data/story.json')
eold = json.load(open(epath)) if os.path.exists(epath) else None
if eold != enew:
    if '--write-drift' in sys.argv or eold is None:
        json.dump(enew, open(epath, 'w'), ensure_ascii=False, separators=(',', ':')); print('STORY_DATA_WRITTEN', len(enew['story']), len(enew['cards']))
    else:
        print('DRIFT_STORY data/story.json 이 원본과 다름 → --write-drift'); extra_drift.append('story.json: 원본 이야기 자료 변경')
# 생활 자료(data/life.json)도 원본에서 매번 새로 뽑는다
shutil.copy(os.path.join(root, 'roblox-games/mare-essentia/src/ServerScriptService/Services/WorkshopCatalog.luau'), tmp)   # 공방 목록은 서버 모듈
ex = open(os.path.join(proj, 'tools/export_life.luau')).read().replace('--@@ENC@@', enc.replace('%.17g', '%.6g'))
open(os.path.join(tmp, 'export_life_run.luau'), 'w').write(ex)
re_ = subprocess.run([luau, 'export_life_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
el = next((l for l in re_.stdout.splitlines() if l.startswith('LIFE ')), None)
if not el:
    print('LIFE_EXPORT_FAILED', re_.stderr[-800:]); sys.exit(2)
enew = json.loads(el[5:]); epath = os.path.join(proj, 'data/life.json')
eold = json.load(open(epath)) if os.path.exists(epath) else None
if eold != enew:
    if '--write-drift' in sys.argv or eold is None:
        json.dump(enew, open(epath, 'w'), ensure_ascii=False, separators=(',', ':')); print('LIFE_DATA_WRITTEN', len(enew['ports']), len(enew['cards']))
    else:
        print('DRIFT_LIFE data/life.json 이 원본과 다름 → --write-drift'); extra_drift.append('life.json: 원본 생활 자료 변경')
# 지식 이해(data/knowledge.json)도 원본 KnowledgeTree·KnowledgeCards·Facilities 에서 매번 새로 뽑는다
kx = open(os.path.join(proj, 'tools/export_knowledge.luau')).read().replace('--@@ENC@@', enc.replace('%.17g', '%.6g'))
open(os.path.join(tmp, 'export_knowledge_run.luau'), 'w').write(kx)
rk = subprocess.run([luau, 'export_knowledge_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
kl = next((l for l in rk.stdout.splitlines() if l.startswith('KNOWLEDGE ')), None)
if not kl:
    print('KNOWLEDGE_EXPORT_FAILED', rk.stderr[-800:]); sys.exit(2)
knew = json.loads(kl[10:]); kpath = os.path.join(proj, 'data/knowledge.json')
kold = json.load(open(kpath)) if os.path.exists(kpath) else None
if kold != knew:
    if '--write-drift' in sys.argv or kold is None:
        json.dump(knew, open(kpath, 'w'), ensure_ascii=False, separators=(',', ':')); print('KNOWLEDGE_DATA_WRITTEN')
    else:
        print('DRIFT_KNOWLEDGE data/knowledge.json 이 원본과 다름 → --write-drift'); extra_drift.append('knowledge.json: 원본 KnowledgeTree 변경')
# 바다 전설(data/bosses.json)도 원본에서 매번 새로 뽑는다
ex = open(os.path.join(proj, 'tools/export_bosses.luau')).read().replace('--@@ENC@@', enc.replace('%.17g', '%.6g'))
open(os.path.join(tmp, 'export_bosses_run.luau'), 'w').write(ex)
re_ = subprocess.run([luau, 'export_bosses_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
el = next((l for l in re_.stdout.splitlines() if l.startswith('BOSSES ')), None)
if not el:
    print('BOSSES_EXPORT_FAILED', re_.stderr[-800:]); sys.exit(2)
enew = json.loads(el[7:]); epath = os.path.join(proj, 'data/bosses.json')
eold = json.load(open(epath)) if os.path.exists(epath) else None
if eold != enew:
    if '--write-drift' in sys.argv or eold is None:
        json.dump(enew, open(epath, 'w'), ensure_ascii=False, separators=(',', ':')); print('BOSSES_DATA_WRITTEN', len(enew['bosses']), len(enew['cards']))
    else:
        print('DRIFT_BOSSES data/bosses.json 이 원본과 다름 → --write-drift'); extra_drift.append('bosses.json: 원본 Bosses 변경')
# 해전 스킬 표(data/combat.json)는 원본 Skills.luau 에서 매번 새로 뽑는다(고도에서 손대지 않음)
cx = open(os.path.join(proj, 'tools/export_combat.luau')).read().replace('--@@ENC@@', enc)
open(os.path.join(tmp, 'export_combat_run.luau'), 'w').write(cx)
rc = subprocess.run([luau, 'export_combat_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=120)
cl = next((l for l in rc.stdout.splitlines() if l.startswith('COMBAT ')), None)
if not cl:
    print('COMBAT_EXPORT_FAILED', rc.stderr[-800:]); sys.exit(2)
cnew = json.loads(cl[7:]); cpath = os.path.join(proj, 'data/combat.json')
cold = json.load(open(cpath)) if os.path.exists(cpath) else None
if cold != cnew:
    if '--write-drift' in sys.argv or cold is None:
        json.dump(cnew, open(cpath, 'w'), ensure_ascii=False, indent=0); print('COMBAT_DATA_WRITTEN')
    else:
        print('DRIFT_COMBAT data/combat.json 이 원본 Skills 와 다름 → --write-drift'); extra_drift.append('combat.json: 원본 Skills 변경')
r = subprocess.run([luau, 'parity_run.luau'], cwd=tmp, capture_output=True, text=True, timeout=300)
line = next((l for l in r.stdout.splitlines() if l.startswith('PARITY ')), None)
if not line:
    print('PARITY_LUAU_FAILED', r.stderr[-1500:]); sys.exit(2)
L = json.loads(line[7:])
gout = os.path.join(tmp, 'godot.json')
r = subprocess.run([godot, '--headless', '--path', proj, '--script', 'res://tools/parity/run_godot.gd', '--', os.path.join(here, 'cases.json'), gout],
                   capture_output=True, text=True, timeout=300)
if not os.path.exists(gout):
    print('PARITY_GODOT_FAILED', (r.stdout + r.stderr)[-1500:]); sys.exit(2)
G = json.load(open(gout))
bad, total = [], 0
for sec in L:
    for k, lv in L[sec].items():
        total += 1
        gv = G.get(sec, {}).get(k)
        def same(a, b):
            if isinstance(a, dict):
                return isinstance(b, dict) and all(same(a[x], b.get(x)) for x in a)
            if isinstance(a, str): return a == b
            if b is None: return False
            return abs(float(a) - float(b)) <= 1e-6 * max(1.0, abs(float(a)))
        if not same(lv, gv):
            bad.append((sec, k, lv, gv))
print(f'PARITY total={total} mismatch={len(bad)}')
by = {}
for sec, k, lv, gv in bad:
    by.setdefault(sec, []).append((k, lv, gv))
for sec, rows in by.items():
    print(f'  [{sec}] {len(rows)}개 다름, 예: ' + '; '.join(f'{k}: 원본 {lv} / 고도 {gv}' for k, lv, gv in rows[:3]))

# ---- 데이터 표류 감지(A4): 지금 Luau 원본에서 추출한 값 vs 고도에 커밋된 data/ports.json ----
open(os.path.join(tmp, 'export_now.luau'), 'w').write(exp)
r = subprocess.run([luau, 'export_now.luau'], cwd=tmp, capture_output=True, text=True, timeout=300)
jl = next((l for l in r.stdout.splitlines() if l.startswith('JSON ')), None)
drift = []
if jl:
    now = json.loads(jl[5:])
    old = json.load(open(os.path.join(proj, 'data/ports.json')))
    # 작위 투자 공헌 기준(원판 Services/Facility.luau 지역 상수 TITLE_INVESTMENT)은 모듈 밖으로 안 나와 원문에서 읽는다
    fac = open(os.path.join(root, 'roblox-games/mare-essentia/src/ServerScriptService/Services/Facility.luau')).read()
    mt = re.search(r'local TITLE_INVESTMENT = \{([^}]*)\}', fac)
    if mt:
        now['TitleInvestment'] = {'value': [int(x) for x in mt.group(1).split(',')]}
    for sec in ('Ports', 'Goods', 'Nations', 'Ships', 'Trade', 'Licenses', 'Harbormaster', 'Palace', 'Titles', 'TitleSellBonus', 'HarborInvest', 'TitleInvestment', 'HarborGrow', 'Permits', 'PortOrder', 'GoodsInfo'):
        a, b = now.get(sec, {}), old.get(sec, {})
        if isinstance(a, list): a = {str(i): v for i, v in enumerate(a)}
        if isinstance(b, list): b = {str(i): v for i, v in enumerate(b)}
        add = sorted(set(a) - set(b)); rem = sorted(set(b) - set(a))
        chg = sorted(k for k in set(a) & set(b) if json.dumps(a[k], sort_keys=True) != json.dumps(b[k], sort_keys=True))
        if add or rem or chg:
            drift.append(f'{sec}: 추가 {len(add)} {add[:4]} · 삭제 {len(rem)} {rem[:4]} · 변경 {len(chg)} {chg[:4]}')
    if drift and '--write-drift' in sys.argv:
        keep = {k: v for k, v in old.items() if k not in now}
        now.update(keep)
        json.dump(now, open(os.path.join(proj, 'data/ports.json'), 'w'), ensure_ascii=False)
        print('DRIFT_WRITTEN data/ports.json')
else:
    drift.append('추출 실패: ' + r.stderr[-300:])
drift += extra_drift
print('DRIFT ' + ('없음' if not drift else str(len(drift)) + '개 구역'))
for d in drift:
    print('  ' + d)
sys.exit(1 if bad else 0)

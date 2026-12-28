#!/usr/bin/env python3
"""수석코치(교역품 3D) — 생성기와 분리된 검사관. 오너 2026-12-26 "정책 수정: 사람 대신 감독이나 수석코치가 가능".
생성기(goods3d_gen)는 증거를 쓰지 않는다. 코치가 실제로 잰 결과로만 학습 궤적을 쓰고, 하나라도 실패하면 아무것도 안 쓴다.
python3 goods3d_coach.py <풀어 놓은 결과 폴더> <Godot 실행 파일> <원판 원화 폴더>
검사(모두 실측):
  runtime     : 결과 폴더 godot-check.jsonl — 채택분이 고도 4.3 에서 실제로 열렸나(ok, 오류 없음)
  qa          : goods3d_score.json — 채택분 새 점수 ≥ 게임 점수, 원화 닮음(생성기 점수) ≥ 0.6, 삼각형 ≤ 12000
  exactSource : 채택분 메타의 원화 sha256 == 지금 원판 원화 파일 sha256
  protected   : git 변경이 assets/goods3d_glb·assets/goods3d_ai·data/goods3d_params.json 밖을 건드리지 않음(경제·저장·규칙 보존)
  regression  : 반영된 프로젝트로 고도 스모크(--test-events) 실제 실행 → bad=0
통과하면 company-learning/vibe3-trajectories/sea-ledger-goods3d-<sha>-<receipt_sha256>.json (기존 Vibe3 수집 경로, 실패 후보는 정답 승격 안 됨)."""
import hashlib, json, os, re, subprocess, sys

src, godot, art_dir = sys.argv[1:4]
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
repo = subprocess.check_output(['git', '-C', proj, 'rev-parse', '--show-toplevel'], text=True).strip()
sha = subprocess.check_output(['git', '-C', repo, 'rev-parse', 'HEAD'], text=True).strip()
score = json.load(open(os.path.join(src, 'goods3d_score.json')))
adopted = [g for g, v in score.items() if v['verdict'] == '채택']
fail = []

rows = {}
import glob
gc = os.path.join(src, 'godot-check.jsonl')
for extra in sorted(glob.glob(os.path.join(src, 'godot-check-*.jsonl'))):   # 4대 나눠 돌린 결과(대마다 따로)
    for l in open(extra):
        r = json.loads(l); rows[os.path.basename(r['path'])[:-4]] = r
if not rows and not os.path.isfile(gc):   # 결과 묶음에 없으면 코치가 직접 고도 4.3 으로 다시 연다(실측)
    import tempfile, shutil
    tp = tempfile.mkdtemp(); open(os.path.join(tp, 'project.godot'), 'w').write('config_version=5\n')
    shutil.copy(os.path.join(proj, 'tools/glb_check.gd'), tp)
    lst = os.path.join(tp, 'list.txt'); open(lst, 'w').write('\n'.join(os.path.abspath(os.path.join(src, g + '.glb')) for g in adopted))
    subprocess.run([godot, '--headless', '--path', tp, '--script', 'res://glb_check.gd', '--', lst, gc], capture_output=True, timeout=1800)
if os.path.isfile(gc):
    for l in open(gc):
        r = json.loads(l); rows[os.path.basename(r['path'])[:-4]] = r
runtime_ok = bool(adopted) and all(rows.get(g, {}).get('ok') and not rows.get(g, {}).get('error') for g in adopted)
if not runtime_ok:
    fail.append('runtime: 고도 검사 결과 없음 또는 실패 ' + ' '.join(g for g in adopted if not rows.get(g, {}).get('ok'))[:300])

CASK = {'beer': 'oak_cask_barley', 'sake': 'oak_cask_rice', 'wine': 'oak_cask_grape', 'rum': 'oak_cask_cane',
        'p_aged_beer': 'oak_cask_barley_reserve', 'p_vintage_wine': 'oak_cask_grape_reserve', 'p_sake': 'oak_cask_rice',
        'p_sugar_rum': 'oak_cask_cane', 'p_beer': 'oak_cask_maize', 'p_wine': 'oak_cask_dried_fruit'}
qa_bad, src_bad = [], []
for g in adopted:
    m = json.load(open(os.path.join(src, g + '.json'))); v = score[g]
    if (v['current'] is not None and (v['new'] or 0) < v['current']) or m.get('score', 0) < 0.6 or m.get('tris', 0) > 12000:
        qa_bad.append(g)
    ap = os.path.join(art_dir, CASK.get(g, g) + '.png')
    if not os.path.isfile(ap) or hashlib.sha256(open(ap, 'rb').read()).hexdigest() != m.get('art_sha256'):
        src_bad.append(g)
if qa_bad:
    fail.append('qa: ' + ' '.join(qa_bad))
if src_bad:
    fail.append('exactSource: ' + ' '.join(src_bad))

changed = subprocess.check_output(['git', '-C', repo, 'status', '--porcelain', '--untracked-files=all'], text=True).splitlines()
allow = ('godot-games/sea-ledger/assets/goods3d_glb/', 'godot-games/sea-ledger/assets/goods3d_ai/',
         'godot-games/sea-ledger/data/goods3d_params.json', 'godot-games/sea-ledger/.godot/')
outside = [c[3:] for c in changed if not c[3:].startswith(allow) and not c[3:].endswith('.import')]
if outside:
    fail.append('protected: 범위 밖 변경 ' + ' '.join(outside)[:300])

smoke = subprocess.run(['xvfb-run', '-a', godot, '--path', proj, '--rendering-method', 'gl_compatibility', '--', '--test-events'],
                       capture_output=True, text=True, timeout=400)
mm = re.search(r'SMOKE_EVENTS ok=(\d+) bad=(\d+)', smoke.stdout + smoke.stderr)
reg_ok = bool(mm) and int(mm.group(2)) == 0 and int(mm.group(1)) > 0
if not reg_ok:
    fail.append('regression: ' + (mm.group(0) if mm else '스모크 결과 없음'))

print('COACH', json.dumps({'adopted': len(adopted), 'runtime': runtime_ok, 'qa': not qa_bad, 'exactSource': not src_bad,
                            'protected': not outside, 'regression': reg_ok, 'smoke': mm.group(0) if mm else None}, ensure_ascii=False))
if fail:
    print('COACH_REJECT 학습 궤적 안 씀:', ' | '.join(fail)); sys.exit(1)

cands = [{'id': 'sea-ledger:goods3d:' + sha[:12], 'eligible': True, 'adopted': sorted(adopted)}]
for g in sorted(adopted):
    m = json.load(open(os.path.join(src, g + '.json')))
    for c in m.get('candidates', []):
        if c['params'] != m.get('chosen'):
            cands.append({'id': f"{g}:{c['id']}", 'eligible': False, 'failure': 'lower-art-similarity', 'score': c['score']})
traj = {'version': 1, 'authority': 'verified-development-trajectory', 'outcome': 'VERIFIED_WINNER',
        'request': '원판 상품 원화 → 무료 TripoSR 3D 재제작. 원화와 덜 닮으면 설정 후보를 더 만들어 가장 닮은 것을 고르고, 게임 썸네일보다 나을 때만 채택.',
        'selectedCandidateId': cands[0]['id'], 'candidates': cands,
        'learningUse': {'positiveWinnerAllowed': True},
        'reviewer': {'role': '수석코치', 'tool': 'godot-games/sea-ledger/tools/goods3d_coach.py', 'separateFromGenerator': True,
                     'ownerDecision': '2026-12-26 오너: 사람 대신 감독·수석코치가 검증 가능'},
        'metadata': {'taskType': 'godot', 'project': 'sea-ledger', 'sourceRevision': sha,
                     'winnerOutput': f'교역품 3D {len(adopted)}종 채택(원화 닮음 채점·설정 자동 선택)',
                     'tags': ['3d-asset', 'self-tuning', 'free-model'], 'sourcePaths': ['godot-games/sea-ledger/tools/goods3d_gen.py']},
        'finalEvidence': {'runtimePassed': runtime_ok, 'qaPassed': not qa_bad, 'regressionPassed': reg_ok,
                          'exactRevision': not src_bad, 'protectedStatePreserved': not outside,
                          'runtime': 'PASS', 'independentQa': 'PASS', 'browserQa': 'NOT_APPLICABLE',
                          'measured': {'smoke': mm.group(0), 'godotChecked': len(rows), 'adopted': len(adopted)}}}
# Content-address the actual verified run, not merely the worktree SHA.
# Timings and prior-use flags do not identify a different asset/recipe.
def attach_trajectory_identity(trajectory, adopted, score, source_dir):
    inputs = {}
    for gid in sorted(adopted):
        with open(os.path.join(source_dir, gid + '.json'), encoding='utf-8') as f:
            meta = json.load(f)
        with open(os.path.join(source_dir, gid + '.glb'), 'rb') as f:
            glb_sha256 = hashlib.sha256(f.read()).hexdigest()
        inputs[gid] = {
            'art_sha256': meta['art_sha256'], 'glb_sha256': glb_sha256,
            'model': meta.get('model'), 'mc_resolution': meta.get('mc_resolution'),
            'smooth': meta.get('smooth'), 'texture': meta.get('texture'),
            'roughness': meta.get('roughness'), 'tris': meta.get('tris'),
            'chosen': meta.get('chosen'), 'candidates': meta.get('candidates', []),
            'measured_score': score[gid],
        }
    trajectory['metadata']['resultReceiptInputs'] = inputs
    encoded = json.dumps(trajectory, sort_keys=True, ensure_ascii=False,
                         separators=(',', ':'), allow_nan=False).encode('utf-8')
    receipt_sha = hashlib.sha256(encoded).hexdigest()
    trajectory['metadata']['resultReceiptSha256'] = receipt_sha
    trajectory['trajectoryId'] = ('sea-ledger-goods3d-' +
                                  trajectory['metadata']['sourceRevision'][:12] + '-' + receipt_sha)
    return trajectory['trajectoryId']

trajectory_id = attach_trajectory_identity(traj, adopted, score, src)
td = os.path.join(repo, 'company-learning/vibe3-trajectories'); os.makedirs(td, exist_ok=True)
out = os.path.join(td, trajectory_id + '.json')
# Preserve earlier evidence and make an identical rerun a no-op.
if os.path.exists(out):
    with open(out, encoding='utf-8') as f:
        if json.load(f) != traj:
            raise RuntimeError('trajectory receipt identity conflict: ' + trajectory_id)
else:
    with open(out, 'x', encoding='utf-8') as f:
        json.dump(traj, f, ensure_ascii=False, indent=1)
print('COACH_PASS', os.path.relpath(out, repo))

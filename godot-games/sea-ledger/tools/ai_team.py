#!/usr/bin/env python3
"""무료 AI 부서 실행기. ai_team.json 의 부서마다 공개 모델(Gemma 3 4B 비전)을 돌려 한 장짜리 보고서로 묶는다.
사용: python3 ai_team.py <ai_team.json> <shots 폴더> <모델 폴더> <출력.md>
모델 폴더: bin/llama-mtmd-cli, model.gguf, mmproj.gguf. 키·요금 없음. 결과는 제안이며 채택은 총괄(Claude)·대행(GPT)."""
import json, os, subprocess, sys, time

cfg, shots, mdir, out = sys.argv[1:5]
team = json.load(open(cfg))
cli = os.path.join(mdir, 'bin', 'llama-mtmd-cli')
env = dict(os.environ, LD_LIBRARY_PATH=os.path.join(mdir, 'bin'))
sha = os.environ.get('GITHUB_SHA', '')[:12]
repo = os.environ.get('GITHUB_REPOSITORY', '')
lines = [f"## [무료 AI 부서 회의] 바다의 장부 빌드 {sha}",
         f"총괄 {team['governance']['director']} · 대행 {team['governance']['deputy']} · 모델 {team['model']['id']}(공개·무료, 빌드 서버 CPU) · "
         f"화면: [미리보기 출시](https://github.com/{repo}/releases/tag/sea-ledger-latest)", ""]
done = 0
budget = float(os.environ.get('AI_TEAM_BUDGET_SEC', '1800'))
t0 = time.time()
for d in team['departments']:
    img = os.path.join(shots, d['image'])
    if not os.path.isfile(img):
        lines += [f"### {d['name']}", f"_화면 {d['image']} 없음 — 건너뜀_", ""]
        continue
    left = budget - (time.time() - t0)
    if left < 120:
        lines += [f"### {d['name']}", "_시간 예산 초과 — 다음 빌드에서_", ""]
        continue
    try:
        r = subprocess.run([cli, '-m', os.path.join(mdir, 'model.gguf'), '--mmproj', os.path.join(mdir, 'mmproj.gguf'),
                            '--image', img, '-p', d['prompt'], '-n', '320', '-t', str(os.cpu_count() or 2), '--temp', '0.3'],
                           capture_output=True, text=True, timeout=min(600, left), env=env)
        text = r.stdout.strip()
    except subprocess.TimeoutExpired:
        text = ''
    secs = int(time.time() - t0)
    if text:
        done += 1
        lines += [f"### {d['name']} · 화면 {d['image']}", text[-1800:], ""]
    else:
        lines += [f"### {d['name']}", "_응답 없음_", ""]
    print(f"AI_TEAM {d['id']} chars={len(text)} t={secs}s", flush=True)
lines += ["_작은 공개 모델의 자동 의견이라 틀릴 수 있어. 총괄 Claude가 채택/기각을 이 보드에 답하고, Claude가 멈추면 대행 GPT가 정해._"]
open(out, 'w').write('\n'.join(lines))
print(f"AI_TEAM_DONE {done}/{len(team['departments'])}")
sys.exit(0 if done else 3)

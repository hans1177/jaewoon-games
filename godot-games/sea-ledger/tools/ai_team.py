#!/usr/bin/env python3
"""무료 AI 부서 실행기. ai_team.json 의 부서마다 공개 모델(Gemma 3 4B 비전)을 돌려 한 장짜리 보고서로 묶는다.
사용: python3 ai_team.py <ai_team.json> <shots 폴더> <모델 폴더> <출력.md>
모델 폴더: bin/llama-mtmd-cli, model.gguf, mmproj.gguf. 키·요금 없음. 결과는 제안이며 채택은 총괄(Claude)·대행(GPT)."""
import json, os, re, subprocess, sys, time


# b13642 mtmd single-turn prints generated token pieces with LOG (stdout).
# Severity logs go to stderr. Remove only recognizable CLI framing or an exact
# leading prompt echo, not arbitrary lines of Korean/other review text.
_ANSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
_CLI_LINES = re.compile(
    r"^(?:Loading model\.\.\.[ /\\|\-]*|Exiting\.\.\.|"
    r"Interrupted by user|Running in chat mode, available commands:|"
    r"available commands:|(?:assistant|user|model):|>|"
    r"<(?:start|end)_of_turn>(?:user|model)?|"
    r"/(?:image|audio|video|clear|quit|exit|regen|read|glob)\b.*|"
    r"/quit or /exit\b.*|/exit or Ctrl\+C\b.*|"
    r"build\s*:\s*b\d+[\w-]*|model\s*:\s*.*\.gguf|"
    r"ftype\s*:\s*\w+|modalities\s*:\s*(?:text|vision|audio|video)(?:[ ,]+\w+)*|"
    r"\[\s*Prompt:.*Generation:.*\]|"
    r"WARN: This is an experimental CLI for testing multimodal capability\.|"
    r"For normal use cases, please use the standard llama-cli|"
    r"(?:llama_model_loader|llama_model_load_from_file|llama_perf_context_print|"
    r"ggml_backend_load_all):.*|main: loading model:.*)$", re.IGNORECASE)


def answer_text(stdout, prompt):
    text = _ANSI.sub('', stdout or '').replace('\b', '')
    # The interruption marker is emitted even if generated tokens preceded it.
    if any(line.strip() == 'Interrupted by user' for line in text.splitlines()):
        return ''
    lines = [line for line in text.splitlines()
             if not _CLI_LINES.fullmatch(line.strip())
             and not (line.strip() and all(c in ' ▄█▀▐▌▛▜▟▙░▒▓' for c in line))]
    text = '\n'.join(lines).strip()
    for prefix in (prompt.strip(), '> ' + prompt.strip(), 'User: ' + prompt.strip()):
        if prefix.strip() and (text == prefix or text.startswith(prefix + '\n')):
            text = text[len(prefix):].strip()
            break
    # Generic llama-cli may display a truncated echo; never count the echo alone.
    echo = re.fullmatch(r'>?\s*(.*?)\s*\.\.\.\s*\(truncated\)', text, re.DOTALL)
    if echo and prompt.strip().startswith(echo.group(1).strip()):
        return ''
    # Keep very short valid answers such as '없음'; punctuation/empty is not a review.
    return text if any(c.isalpha() for c in text) else ''


def failure_detail(stderr):
    # Only fixed diagnostic categories are publishable. Never echo stderr,
    # environment values, paths, model logs, or an exception's raw message.
    stderr = stderr or ''
    sample = (stderr[:2048] + stderr[-2048:]).lower()
    for patterns, reason in (
        (('out of memory', 'cannot allocate memory', 'bad_alloc'), '메모리 부족'),
        (('failed to load vision model', 'failed to load model', 'error loading model'), '모델 로드 실패'),
        (('missing --mmproj',), '비전 프로젝터 인수 누락'),
        (('unable to tokenize', 'failed to encode', 'unable to eval', 'unable to decode', 'failed to decode'), '모델 추론 실패'),
        (('permission denied',), '파일 접근 실패'),
        (('no such file or directory',), '파일 없음'),
    ):
        if any(p in sample for p in patterns):
            return reason
    return 'stderr 진단 있음(원문 비공개)' if stderr.strip() else 'stderr 진단 없음'


cfg, shots, mdir, out = sys.argv[1:5]
team = json.load(open(cfg))
cli = os.path.join(mdir, 'bin', 'llama-mtmd-cli')
env = dict(os.environ, LD_LIBRARY_PATH=os.path.join(mdir, 'bin'))
sha = os.environ.get('AI_REVIEW_SOURCE_SHA', os.environ.get('GITHUB_SHA', ''))[:12]
repo = os.environ.get('GITHUB_REPOSITORY', '')
source_url = os.environ.get('AI_REVIEW_SOURCE_URL', f'https://github.com/{repo}/releases/tag/sea-ledger-latest')
model_id = team['model']['id']
if os.environ.get('AI_REVIEW_MODEL_DIR'):
    model_id = 'Qwen2.5-VL-7B-Instruct-Q4_K_M' if os.path.basename(os.environ['AI_REVIEW_MODEL_DIR']) == 'qwen' else 'Gemma 3 4B Q4_K_M'
lines = [f"## [무료 AI 부서 회의] 바다의 장부 빌드 {sha}",
         f"총괄 {team['governance']['director']} · 대행 {team['governance']['deputy']} · 모델 {model_id}(공개·무료, CPU) · "
         f"화면: [원본 촬영 실행]({source_url})", ""]


def past_lessons(dep):
    """지난 작업 사례(병합 기록에서 자동으로 찾음)를 부서 질문에 덧붙인다. 기록을 못 읽으면 조용히 원래 질문만."""
    tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'tools', 'vibe_case_search.py')
    try:
        r = subprocess.run([sys.executable, tool, dep['name'] + ' ' + dep['prompt'][:200], '--fix', '--n=3', '--json'], capture_output=True, text=True, timeout=60)
        c = [x for x in json.loads(r.stdout) if not x['corrected_later']]
    except Exception:
        return ''
    print(f"AI_TEAM_CASES {dep['id']} {[x['pr'] for x in c]}", flush=True)
    return ('\n(참고: 이미 고친 문제이니 다시 지적하지 말 것 — ' + ' / '.join(x['title'][:90] for x in c) + ')') if c else ''


done = 0
counts = {'failed': 0, 'timeout': 0, 'skip_image': 0, 'skip_budget': 0}
budget = float(os.environ.get('AI_TEAM_BUDGET_SEC', '1800'))
t0 = time.monotonic()
# [글쓰기부] 돌 때마다 차례로 몇 건씩: 나라 × 할 일. 말풍선 초안일 뿐, 고르는 건 총괄·대행
w = team.get('writing')
if w:
    jobs = [(k, n) for k in w['kinds'] for n in w['nations']]
    k0 = int(os.environ.get('GITHUB_RUN_NUMBER', '0') or 0) * w['per_run']
    team['departments'] = [{'id': 'write', 'name': f"글쓰기부 · {n[0]} · {k['name']}", 'image': w['image'], 'max': 700, 'prompt': k['prompt'].replace('{나라}', n[0]).replace('{항구}', n[1]) + w['rules']}
                           for k, n in (jobs[(k0 + i) % len(jobs)] for i in range(w['per_run']))] + team['departments']
for d in team['departments']:
    img = os.path.join(shots, d['image'])
    if not os.path.isfile(img):
        lines += [f"### {d['name']}", f"_화면 {d['image']} 없음 — 건너뜀_", ""]
        counts['skip_image'] += 1
        print(f"AI_TEAM {d['id']} chars=0 t={int(time.monotonic() - t0)}s status=skip_image", flush=True)
        continue
    left = budget - (time.monotonic() - t0)
    if left < 120:
        lines += [f"### {d['name']}", "_시간 예산 초과 — 다음 빌드에서_", ""]
        counts['skip_budget'] += 1
        print(f"AI_TEAM {d['id']} chars=0 t={int(time.monotonic() - t0)}s status=skip_budget", flush=True)
        continue
    status, reason, text = 'failed', '', ''
    timeout = min(600, left)
    ask = d['prompt'] + past_lessons(d)
    try:
        r = subprocess.run([cli, '-m', os.path.join(mdir, 'model.gguf'), '--mmproj', os.path.join(mdir, 'mmproj.gguf'),
                            '--image', img, '-p', ask, '-n', str(d.get('max', 320)), '-t', str(os.cpu_count() or 2), '--temp', '0.3'],
                           capture_output=True, text=True, errors='replace', timeout=timeout, env=env)
        if r.returncode == 0:
            text = answer_text(r.stdout, ask)
            if text:
                status = 'completed'
            else:
                reason = f'실제 답변 없음 · {failure_detail(r.stderr)}'
        else:
            reason = f'종료 코드 {r.returncode} · {failure_detail(r.stderr)}'
    except subprocess.TimeoutExpired:
        status = 'timeout'
        reason = f'시간 초과({int(timeout)}초) · 부분 응답 미채택'
    except OSError as exc:
        reason = f'실행 실패(errno {exc.errno})'
    secs = int(time.monotonic() - t0)
    if status == 'completed':
        done += 1
        lines += [f"### {d['name']} · 화면 {d['image']}", text[-1800:], ""]
    else:
        counts[status] += 1
        lines += [f"### {d['name']}", f"_{reason}_", ""]
    print(f"AI_TEAM {d['id']} chars={len(text)} t={secs}s status={status}"
          + (f" reason={reason}" if reason else ''), flush=True)
lines += [f"완료 {done}/{len(team['departments'])} · 실패 {counts['failed']} · "
          f"시간 초과 {counts['timeout']} · 화면 없음 {counts['skip_image']} · "
          f"예산 초과 {counts['skip_budget']}", ""]
lines += ["_작은 공개 모델의 자동 의견이라 틀릴 수 있어. 총괄 Claude가 채택/기각을 이 보드에 답하고, Claude가 멈추면 대행 GPT가 정해._"]
open(out, 'w').write('\n'.join(lines))
print(f"AI_TEAM_DONE {done}/{len(team['departments'])}")
sys.exit(0 if done else 3)

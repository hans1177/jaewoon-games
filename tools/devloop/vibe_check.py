#!/usr/bin/env python3
"""검사 한 번에 (바이브 엔진 v6 · 2026-11-29: "기존 체크 강화").

변경 묶음을 올리기 전에 이것 하나만 돌린다. 바뀐 것만 빠르게 본다(기본 기준 origin/main).
  1. 린트(lint_luau --diff)  2. 컴파일·최상위 local 여유(바뀐 .luau)  3. 코드 함정(바뀐 줄)  4. 화면 글자
  5. 새 실패만(바뀐 파일 관련 qa)  6. luau 빠른 시험(주민 생활·주민 미리 돌리기·저장 호환) — --full 이면 tests/run.sh 전체
  7. 진짜 CI 단계 그대로: .github/workflows/devloop-gates.yml 의 gates 단계를 읽어 같은 명령을 돌린다
     (설치 단계 제외, 오래 걸리는 run.sh 단계는 --full 일 때만). 여기서 통과 = CI gates 통과에 가깝게.
     2026-11-29: 16017 이 에셋 등록 검사에서만 떨어진 일이 계기.
사용: vibe_check.py [--base origin/main] [--full]
종료 코드: 하나라도 실패면 1
"""
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
HERE = os.path.dirname(os.path.abspath(__file__))
LUAU = shutil.which("luau") or "/tmp/luau/luau"
COMPILE = shutil.which("luau-compile") or "/tmp/luau/luau-compile"
GAME = os.path.join(ROOT, "roblox-games", "mare-essentia")


def run(name, cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, cwd=ROOT, **kw)
    ok = r.returncode == 0
    tail = (r.stdout + r.stderr).strip().splitlines()[-3:]
    print(f"{'✅' if ok else '❌'} {name}" + ("" if ok else "\n    " + "\n    ".join(tail)))
    return ok


def quick_luau():
    tmp = tempfile.mkdtemp()
    try:
        os.makedirs(os.path.join(tmp, "Shared"))
        for f in os.listdir(os.path.join(GAME, "src/ReplicatedStorage/Shared")):
            if f.endswith(".luau"):
                shutil.copy(os.path.join(GAME, "src/ReplicatedStorage/Shared", f), os.path.join(tmp, "Shared", f))
        for f in ("resident_life.test.luau", "resident_sim.test.luau"):
            shutil.copy(os.path.join(GAME, "tests", f), tmp)
        ok = True
        for f in ("resident_life.test.luau", "resident_sim.test.luau"):
            r = subprocess.run([LUAU, f], cwd=tmp, capture_output=True, text=True)
            good = r.returncode == 0
            ok &= good
            print(f"{'✅' if good else '❌'} luau {f}" + ("" if good else "\n    " + (r.stdout + r.stderr).strip().splitlines()[-1]))
        return ok
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def ci_steps(full, env):
    """CI gates 단계를 워크플로 파일에서 그대로 읽어 돌린다(목록을 따로 베끼지 않는다).
    (v10) GitHub 실행기 흉내: 단계끼리 같은 RUNNER_TEMP, GITHUB_OUTPUT 으로 단계 출력 주고받기, 간단한 if 조건 계산,
    묶음 바뀐 파일 목록(gh api …/pulls/<번호>/files)은 로컬 git diff 로 대신 답하는 gh 대역."""
    try:
        import yaml
    except ImportError:
        print("⚠️ yaml 없음 → CI 단계 건너뜀")
        return True
    import tempfile
    import re as _re
    wf = os.path.join(ROOT, ".github", "workflows", "devloop-gates.yml")
    steps = yaml.safe_load(open(wf, encoding="utf-8"))["jobs"]["gates"]["steps"]
    temp = tempfile.mkdtemp(prefix="runner_temp_")
    # gh 대역: PR 바뀐 파일 목록만 로컬로 답하고 나머지는 진짜 gh 로 넘긴다
    shim = os.path.join(temp, "_bin")
    os.makedirs(shim, exist_ok=True)
    real_gh = subprocess.run(["bash", "-lc", "command -v gh"], capture_output=True, text=True).stdout.strip() or "gh"
    open(os.path.join(shim, "gh"), "w").write(
        "#!/bin/bash\n"
        "if [[ \"$*\" == *\"/pulls/local/files\"* ]]; then git -C \"$GITHUB_WORKSPACE\" diff --name-only origin/main...HEAD; exit 0; fi\n"
        f"exec {real_gh} \"$@\"\n")
    os.chmod(os.path.join(shim, "gh"), 0o755)
    sha = subprocess.run(["git", "rev-parse", "HEAD"], capture_output=True, text=True, cwd=ROOT).stdout.strip()
    outputs = {}
    ok = True
    for st in steps:
        cmd, name = st.get("run"), st.get("name", "?")
        if not cmd or "Install" in name:
            continue
        if "run.sh" in cmd and not full:
            continue
        cond = str(st.get("if") or "").strip()
        if cond:
            expr = cond.replace("github.event_name", "'pull_request'")
            expr = _re.sub(r"steps\.(\w+)\.outputs\.(\w+)", lambda m: repr(outputs.get(m.group(1), {}).get(m.group(2), "")), expr)
            expr = expr.replace("&&", " and ").replace("||", " or ")
            try:
                if not eval(expr, {"__builtins__": {}}, {}):
                    print(f"⏭ CI: {name} (조건 아님: {cond})")
                    continue
            except Exception:
                print(f"⏭ CI: {name} (조건 계산 못 함: {cond})")
                continue
        out_file = os.path.join(temp, f"out_{len(outputs)}_{st.get('id') or 'x'}")
        open(out_file, "w").close()
        gh_env = {"RUNNER_TEMP": temp, "GITHUB_WORKSPACE": ROOT, "GITHUB_OUTPUT": out_file, "GITHUB_REPOSITORY": "hans1177/jaewoon-games",
                  "GITHUB_SHA": sha, "GITHUB_EVENT_NAME": "pull_request", "GITHUB_BASE_REF": "main", "CI": "true", "LUAU_DIR": "/tmp/luau",
                  "PR_NUMBER": "local", "PATH": shim + os.pathsep + env.get("PATH", os.environ.get("PATH", ""))}
        step_env = {k: str(v) for k, v in (st.get("env") or {}).items() if "${{" not in str(v)}
        ok &= run(f"CI: {name}", ["bash", "-e", "-c", cmd], env=dict(env, **step_env, **gh_env))
        if st.get("id"):
            outputs[st["id"]] = dict(l.split("=", 1) for l in open(out_file).read().splitlines() if "=" in l)
    return ok


def main(argv):
    base = argv[argv.index("--base") + 1] if "--base" in argv else "origin/main"
    changed = subprocess.run(["git", "diff", "--name-only", base], capture_output=True, text=True, cwd=ROOT).stdout.split()
    luau = [f for f in changed if f.endswith(".luau") and os.path.exists(os.path.join(ROOT, f))]
    ok = True
    env = dict(os.environ, PATH=f"/tmp/luaubin:/tmp/luau:{os.environ.get('PATH', '')}")
    # 기존 검사 전 동일 내용으로 증명된 원본 이동의 시험 경로만 갱신한다.
    ok &= run("공통 QA 자동 동기화", ["node", "tools/game-development-qa-runner.mjs", "--sync-only", "--apply-sync", f"--sync-base={base}"], env=env)
    ok &= run("린트", [sys.executable, os.path.join(HERE, "lint_luau.py"), "roblox-games/mare-essentia", "--diff", base], env=env)
    # 린터 R5가 동일 컴파일러로 검사한 게임 src 파일만 중복 컴파일 제외.
    lint_compiler = shutil.which("luau-compile", path=env["PATH"])
    same_compiler = lint_compiler and os.path.realpath(lint_compiler) == os.path.realpath(COMPILE)
    for f in luau:
        if same_compiler and f.startswith("roblox-games/mare-essentia/src/"):
            continue
        ok &= run(f"컴파일 {os.path.basename(f)}", [COMPILE, "--null", f])
    budget = os.path.join(GAME, "tools", "luau_local_budget.py")
    for f in luau:
        if f.endswith(("Game.client.luau", "PortScene.luau")):
            ok &= run(f"local 여유 {os.path.basename(f)}", [sys.executable, budget, "check", f, "--min", "3"], env=env)
    ok &= run("코드 함정(바뀐 줄)", [sys.executable, os.path.join(HERE, "luau_pitfalls.py"), "--diff", base])
    ok &= run("화면 글자", [sys.executable, os.path.join(HERE, "text_check.py")])
    # (v9) Studio 스크립트의 바이트 자르기(string.sub(글,1,N)) → 한글 깨짐 → Studio 도구 응답 망가짐(시간 초과)
    ok &= run("Studio 스크립트 한글 자르기", [sys.executable, os.path.join(HERE, "studio_utf8_cut.py"), "--check"])
    ok &= run("새 실패만(qa)", [sys.executable, os.path.join(HERE, "qa_new_failures.py"), "qa/mare-*.test.mjs", "qa/vibe-*.test.mjs"])
    # --full 이면 CI 의 run.sh 단계까지 그대로 돈다(따로 run.sh 를 또 돌리지 않는다)
    ok &= ci_steps("--full" in argv, env)
    if "--full" not in argv:
        ok &= quick_luau()
    print("검사 한 번에:", "모두 통과" if ok else "실패 있음")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

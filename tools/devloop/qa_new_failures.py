#!/usr/bin/env python3
"""새로 생긴 실패만 보기 (바이브 엔진 v3 · 2026-11-29).

본판에서 원래 실패하던 시험은 qa/KNOWN_FAILURES.txt 에 이름으로 적어 둔다.
이 도구는 node 시험을 돌려 '새 실패'(목록에 없는 실패)와 '고쳐진 것'(목록에 있는데 통과)을 따로 보여 준다.
사용: qa_new_failures.py [시험 파일 글롭 ...]   (기본 qa/mare-*.test.mjs)
      qa_new_failures.py --no-main      # 본판 다시 돌리기 생략(v9 기본: 새 실패는 본판에서도 실패하는지 확인)
      qa_new_failures.py --update   # 지금 실패 목록으로 KNOWN_FAILURES.txt 를 새로 쓴다(본판에서만)
종료 코드: 새 실패가 있으면 1
"""
import glob
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
KNOWN = os.path.join(ROOT, "qa", "KNOWN_FAILURES.txt")


def run(globs):
    files = sorted({f for g in globs for f in glob.glob(os.path.join(ROOT, g))})
    r = subprocess.run(["node", "--test", *files], capture_output=True, text=True, cwd=ROOT)
    out = r.stdout + r.stderr
    fails = {re.sub(r"^not ok \d+ - ", "", l).strip() for l in out.splitlines() if re.match(r"^not ok \d+ - ", l)}
    passes = {re.sub(r"^ok \d+ - ", "", l).strip() for l in out.splitlines() if re.match(r"^ok \d+ - ", l)}
    return fails, passes


def fails_on_main(globs, names):
    """origin/main 을 임시 작업 폴더로 꺼내 같은 시험을 돌린다(브랜치 전환 없음)."""
    import tempfile
    import shutil
    d = tempfile.mkdtemp(prefix="qa_main_")
    wt = os.path.join(d, "wt")
    try:
        subprocess.run(["git", "fetch", "-q", "origin", "main"], cwd=ROOT, capture_output=True)
        r = subprocess.run(["git", "worktree", "add", "-q", "--detach", wt, "origin/main"], cwd=ROOT, capture_output=True, text=True)
        if r.returncode != 0:
            return set()
        files = sorted({os.path.relpath(f, ROOT) for g in globs for f in glob.glob(os.path.join(ROOT, g))})
        # 실패 이름이 들어 있는 파일만 다시 돌린다. 파일당 한 번만 읽고 모든 이름을 대조한다.
        pick = []
        for f in files:
            if not os.path.exists(os.path.join(wt, f)):
                continue
            with open(os.path.join(ROOT, f), encoding="utf-8") as source:
                body = source.read()
            if any(n in body for n in names):
                pick.append(f)
        if not pick:
            return set()
        out = subprocess.run(["node", "--test", *pick], capture_output=True, text=True, cwd=wt)
        txt = out.stdout + out.stderr
        return {re.sub(r"^not ok \d+ - ", "", l).strip() for l in txt.splitlines() if re.match(r"^not ok \d+ - ", l)}
    finally:
        subprocess.run(["git", "worktree", "remove", "--force", wt], cwd=ROOT, capture_output=True)
        shutil.rmtree(d, ignore_errors=True)


def known():
    if not os.path.exists(KNOWN):
        return set()
    return {l.strip() for l in open(KNOWN, encoding="utf-8") if l.strip() and not l.startswith("#")}


def main(argv):
    update = "--update" in argv
    globs = [a for a in argv if not a.startswith("--")] or ["qa/mare-*.test.mjs"]
    fails, passes = run(globs)
    if update:
        with open(KNOWN, "w", encoding="utf-8") as f:
            f.write("# 본판에서 원래 실패하던 시험 이름(qa_new_failures.py --update 로 갱신). 새 실패만 눈에 띄게 하려고 둔다.\n")
            f.write("\n".join(sorted(fails)) + "\n")
        print(f"KNOWN_FAILURES.txt 갱신: {len(fails)}건")
        return 0
    k = known()
    new = sorted(fails - k)
    others = []
    if new and "--no-main" not in argv:
        # (v9) KNOWN 에 없는 실패는 본판(origin/main)에서도 실패하는지 바로 확인 → 내 변경 탓이 아닌 것은 따로 보인다
        main_fails = fails_on_main(globs, new)
        others = [n for n in new if n in main_fails]
        new = [n for n in new if n not in main_fails]
    fixed = sorted(k & passes)
    print(f"실패 {len(fails)} (원래 {len(fails & k)} · 본판도 실패 {len(others)} · 새로 {len(new)}) · 고쳐짐 {len(fixed)}")
    for n in new:
        print(f"  ❌ 새 실패: {n}")
    for n in others:
        print(f"  · 본판에서도 실패(내 탓 아님): {n}")
    for n in fixed:
        print(f"  ✅ 고쳐짐: {n}")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

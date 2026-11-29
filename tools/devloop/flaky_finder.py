#!/usr/bin/env python3
"""불안정한 시험 찾기 (바이브 엔진 v5 · 2026-11-29).

같은 시험 파일을 여러 번 돌려, 돌릴 때마다 결과가 바뀌는 시험(시간·순서·무작위에 기대는 것)을 찾는다.
사용: flaky_finder.py [--times 3] [시험 글롭 ...]   (기본 qa/mare-*.test.mjs)
종료 코드: 불안정한 시험이 있으면 1
"""
import glob
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."


def results(files):
    r = subprocess.run(["node", "--test", *files], capture_output=True, text=True, cwd=ROOT)
    got = {}
    for l in r.stdout.splitlines():
        m = re.match(r"^(not ok|ok) \d+ - (.+)$", l)
        if m:
            got[m.group(2).strip()] = m.group(1) == "ok"
    return got


def main(argv):
    times = int(argv[argv.index("--times") + 1]) if "--times" in argv else 3
    globs = [a for i, a in enumerate(argv) if not a.startswith("--") and (i == 0 or argv[i - 1] != "--times")] or ["qa/mare-*.test.mjs"]
    files = sorted({f for g in globs for f in glob.glob(os.path.join(ROOT, g))})
    runs = [results(files) for _ in range(times)]
    names = set().union(*runs)
    flaky = sorted(n for n in names if len({r.get(n) for r in runs}) > 1)
    for n in flaky:
        print(f"  ⚠ 불안정: {n}  " + " ".join("✅" if r.get(n) else "❌" for r in runs))
    print(f"{len(files)}개 파일 × {times}번 · 시험 {len(names)}개 · 불안정 {len(flaky)}개")
    return 1 if flaky else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""합치기 전 영향 미리보기 (바이브 엔진 v5 · 2026-11-29: 다른 작업 #15976 이 본판 시험 6개를 깨뜨림).

지금 가지가 본판과 비교해 바꾼 파일을 읽는 시험(qa/*.test.mjs)만 골라 돌리고,
원래부터 실패하던 것(qa/KNOWN_FAILURES.txt)을 뺀 '이 변경 때문에 깨질 시험'과 고칠 줄 후보(pin_doctor)를 보여 준다.
사용: impact_preview.py [--base origin/main]
종료 코드: 깨질 시험이 있으면 1
"""
import glob
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
HERE = os.path.dirname(os.path.abspath(__file__))


def main(argv):
    base = argv[argv.index("--base") + 1] if "--base" in argv else "origin/main"
    changed = subprocess.run(["git", "diff", "--name-only", f"{base}...HEAD"], capture_output=True, text=True, cwd=ROOT).stdout.split()
    changed += subprocess.run(["git", "diff", "--name-only"], capture_output=True, text=True, cwd=ROOT).stdout.split()
    # (v6 빠르게) 파일 이름만 맞는 시험이 아니라, 지운/바꾼 줄 조각을 실제로 찾는 시험만 고른다
    diff = subprocess.run(["git", "diff", "-U0", base], capture_output=True, text=True, cwd=ROOT).stdout
    removed = []
    for l in diff.splitlines():
        if l.startswith("-") and not l.startswith("---"):
            frag = l[1:].strip()
            frag = re.sub(r"\s+", " ", frag)
            if len(frag) >= 18:
                removed.append(frag[:60])
    tests = []
    for t in sorted(glob.glob(os.path.join(ROOT, "qa", "*.test.mjs"))):
        src = open(t, encoding="utf-8").read()
        plain = re.sub(r"\\(.)", r"\1", src)  # 정규식 \. \( 같은 것을 풀어 비교
        if os.path.relpath(t, ROOT) in changed or any(fr[:30] in plain for fr in removed):
            tests.append(t)
    print(f"바뀐 파일 {len(set(changed))}개 · 지운 줄 조각 {len(removed)}개 → 그 줄을 찾는 시험 {len(tests)}개")
    if not tests:
        return 0
    r = subprocess.run(["node", "--test", *tests], capture_output=True, text=True, cwd=ROOT)
    fails = {re.sub(r"^not ok \d+ - ", "", l).strip() for l in r.stdout.splitlines() if re.match(r"^not ok \d+ - ", l)}
    kpath = os.path.join(ROOT, "qa", "KNOWN_FAILURES.txt")
    known = {l.strip() for l in open(kpath, encoding="utf-8")} if os.path.exists(kpath) else set()
    new = sorted(fails - known)
    for n in new:
        print(f"  ❌ 깨질 시험: {n}")
    if new:
        bad_files = [t for t in tests if any(n in open(t, encoding="utf-8").read() for n in new)]
        subprocess.run([sys.executable, os.path.join(HERE, "pin_doctor.py"), *bad_files], cwd=ROOT)
    print(f"영향: 깨질 시험 {len(new)}개 (원래 실패 {len(fails & known)}개는 제외)")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

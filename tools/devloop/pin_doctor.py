#!/usr/bin/env python3
"""낡은 시험 고정값 찾기 (바이브 엔진 v4 · 2026-11-29: 오늘만 5번 '코드 바꿈 → 옛 줄을 찾는 시험이 깨짐').

node 시험을 돌려 "did not match the regular expression /…/" 로 깨진 고정값을 모으고,
그 시험이 읽는 원본 파일에서 가장 비슷한 줄을 찾아 '새 고정값 후보'를 보여 준다(자동으로 고치지는 않음).
사용: pin_doctor.py [시험 파일 ...]   (기본: KNOWN_FAILURES 에 없는 실패가 난 qa/mare-*.test.mjs)
"""
import difflib
import glob
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."


def regex_to_text(rx):
    t = re.sub(r"\\([.()\[\]{}+*?^$|/\\-])", r"\1", rx)
    t = t.replace("\\s*", " ").replace("\\s+", " ").replace("\\n", "\n").replace("\\t", "\t")
    return re.sub(r"\\[dwsS]", "", t)


def sources_of(test_file):
    src = open(test_file, encoding="utf-8").read()
    files = re.findall(r"readFileSync\(\s*[`'\"]([^`'\"]+)[`'\"]", src)
    root = re.search(r"const root = '([^']+)'", src)
    out = []
    for f in files:
        f = f.replace("${root}", root.group(1) if root else "")
        if "${" in f:
            continue
        p = os.path.join(ROOT, f)
        if os.path.exists(p):
            out.append(p)
    # read('ReplicatedStorage/...') 꼴
    for f in re.findall(r"read\('([^']+)'\)", src):
        p = os.path.join(ROOT, "roblox-games/mare-essentia/src", f)
        if os.path.exists(p):
            out.append(p)
    return out


def main(argv):
    files = argv or sorted(glob.glob(os.path.join(ROOT, "qa/mare-*.test.mjs")))
    found = 0
    for tf in files:
        r = subprocess.run(["node", "--test", tf], capture_output=True, text=True, cwd=ROOT)
        rxs = re.findall(r"did not match the regular expression /(.+?)/[gimsuy]*\. Input", r.stdout + r.stderr)
        rxs += re.findall(r"includes?\('([^']{12,})'\)[^\n]*\n[^\n]*false", r.stdout)
        if not rxs:
            continue
        srcs = sources_of(tf)
        # 원본을 못 찾았거나 엉뚱한 파일이면 게임 소스 전체에서 찾는다
        srcs += [os.path.join(dp, f) for dp, _, fs in os.walk(os.path.join(ROOT, "roblox-games")) if "/src/" in dp + "/" for f in fs if f.endswith(".luau")]
        srcs = list(dict.fromkeys(srcs))
        lines = []
        for sp in srcs:
            lines += [(sp, i + 1, l.rstrip("\n")) for i, l in enumerate(open(sp, encoding="utf-8"))]
        for rx in rxs:
            want = regex_to_text(rx).strip()
            best = sorted(((difflib.SequenceMatcher(None, want, l.strip()).ratio(), sp, n, l) for sp, n, l in lines), reverse=True)[:2]
            found += 1
            print(f"\n■ {os.path.relpath(tf, ROOT)}\n  찾던 것: {want[:160]}")
            for score, sp, n, l in best:
                print(f"  후보 {score:.2f}  {os.path.relpath(sp, ROOT)}:{n}  {l.strip()[:160]}")
    print(f"\n깨진 고정값 {found}건")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

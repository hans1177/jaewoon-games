#!/usr/bin/env python3
"""로블록스(Luau) 코드 함정 검사 (바이브 엔진 v5 · 2026-11-29 실제 사고에서).

1. and-호출 잘림: `local a, b, c = X and f(...)` → f 의 여러 반환값 중 첫 값만 남는다.
   (2026-11-29 동료 잡담 초상이 얼굴 20개 시트 전체로 보인 원인: `local img, off, size = H.portraitFor and H.portraitFor(...)`)
2. 촬영 스크립트 한 줄 코드 속 `--`: 한 줄 문자열이라 뒤가 모두 주석이 되어 return 까지 사라진다.
3. or-호출 잘림: `local a, b = f() or g()` 도 첫 값만 남는다.
사용: luau_pitfalls.py [경로 ...]   (기본: roblox-games/*/src 와 studio-scripts)  --diff origin/main 이면 바뀐 줄만
종료 코드: 함정이 있으면 1
"""
import glob
import json
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
MULTI_AND = re.compile(r"^\s*local\s+\w+\s*(?:,\s*\w+\s*)+=\s*[^=]*?\b(and|or)\b\s*[\w.:]+\(")
MULTI_OR_CALL = re.compile(r"^\s*local\s+\w+\s*(?:,\s*\w+\s*)+=\s*[\w.:]+\([^)]*\)\s*or\b")


def changed_lines(base):
    out = subprocess.run(["git", "diff", "-U0", base, "--", "*.luau"], capture_output=True, text=True, cwd=ROOT).stdout
    got, cur = {}, None
    for l in out.splitlines():
        if l.startswith("+++ b/"):
            cur = l[6:]
        m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))?", l)
        if m and cur:
            a, n = int(m.group(1)), int(m.group(2) or 1)
            got.setdefault(cur, set()).update(range(a, a + n))
    return got


def top_level(rhs):
    """괄호 밖(깊이 0) 글자만 남긴다(문자열 제거)."""
    rhs = re.sub(r'"[^"]*"|\'[^\']*\'', '""', rhs)
    out, depth = [], 0
    for ch in rhs:
        if ch in "([{":
            depth += 1
            out.append(ch if depth == 1 else " ")
            continue
        if ch in ")]}":
            depth -= 1
            out.append(ch if depth == 0 else " ")
            continue
        out.append(ch if depth == 0 else " ")
    return "".join(out)


def risky(code):
    m = re.match(r"^\s*local\s+\w+\s*(?:,\s*\w+\s*)+=(.*)$", code)
    if not m:
        return None
    rhs = top_level(m.group(1))
    if "," in rhs:  # 변수마다 식이 따로 있음
        return None
    if re.search(r"\b(and|or)\b\s*[\w.:]+\s*\(", rhs):
        return "and/or-호출 잘림: 여러 값을 받는데 `X and f()` 꼴이라 첫 값만 남음"
    if re.search(r"[\w.:]+\s*\(\s*\)\s*or\b", rhs) or re.search(r"\)\s*or\b", rhs):
        return "or-호출 잘림: `f() or g()` 는 첫 값만 남음"
    return None


def scan_luau(path, only=None):
    hits = []
    for i, line in enumerate(open(path, encoding="utf-8", errors="replace"), 1):
        if only is not None and i not in only:
            continue
        code = line.split("--", 1)[0]
        why = risky(code)
        if why:
            hits.append((i, why, line.strip()))
    return hits


def scan_script(path):
    hits = []
    try:
        steps = json.load(open(path, encoding="utf-8"))
    except Exception:
        return hits
    for k, st in enumerate(steps if isinstance(steps, list) else []):
        code = st.get("code") if isinstance(st, dict) else None
        if not code or "\n" in code:
            continue
        # 문자열 안의 -- 는 괜찮다(작은따옴표 안)
        stripped = re.sub(r"'[^']*'", "''", code)
        stripped = re.sub(r'"[^"]*"', '""', stripped)
        if "--" in stripped:
            hits.append((k, "촬영 스크립트 한 줄 코드 속 `--` → 뒤(return 포함)가 주석이 됨", code[:120]))
    return hits


def main(argv):
    base = argv[argv.index("--diff") + 1] if "--diff" in argv else None
    paths = [a for a in argv if not a.startswith("--") and a != base]
    luau = [p for p in paths if p.endswith(".luau")] or glob.glob(os.path.join(ROOT, "roblox-games/*/src/**/*.luau"), recursive=True)
    scripts = [p for p in paths if p.endswith(".json")] or glob.glob(os.path.join(ROOT, "roblox-games/*/tools/devloop/studio-scripts/*.json"))
    only_map = changed_lines(base) if base else None
    total = 0
    for p in luau:
        rel = os.path.relpath(p, ROOT)
        only = only_map.get(rel, set()) if only_map is not None else None
        if only_map is not None and not only:
            continue
        for i, why, src in scan_luau(p, only):
            total += 1
            print(f"{rel}:{i}: {why}\n    {src[:160]}")
    for p in scripts:
        if os.path.basename(p).startswith("_"):
            continue
        for k, why, src in scan_script(p):
            total += 1
            print(f"{os.path.relpath(p, ROOT)} 단계 {k}: {why}\n    {src}")
    print(f"코드 함정 {total}건")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

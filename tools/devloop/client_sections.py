#!/usr/bin/env python3
"""큰 클라이언트 파일 쪼개기 계획 (바이브 엔진 v4 · 2026-11-29).

Game.client.luau(2만여 줄, 최상위 local 여유 8)를 구역별로 나눠 크기·최상위 local 사용·밖에서 쓰는 이름을 세고,
'먼저 떼어 내기 쉬운 순서'(작고, 바깥 local 을 적게 쓰는 구역부터)로 표를 만든다.
사용: client_sections.py [파일] [--md 출력.md]
"""
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
DEFAULT = "roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau"


def sections(lines):
    """최상위(들여쓰기 0) do / (function() / local function 블록을 구역으로 본다."""
    out, i, n = [], 0, len(lines)
    while i < n:
        l = lines[i]
        m = re.match(r"^(do|;?\(function\(\)|local function (\w+)|function (H\.\w+))\b", l)
        if m:
            start = i
            title = ""
            for k in range(max(0, i - 3), i):
                c = re.match(r"^--\s*(.+)", lines[k])
                if c:
                    title = c.group(1)[:60]
            name = m.group(2) or m.group(3) or title or l.strip()[:40]
            depth = 0
            j = i
            while j < n:
                if re.match(r"^(end|end\)\(\))\s*$", lines[j]) and j > i:
                    break
                j += 1
            out.append((name, start + 1, j + 1))
            i = j + 1
        else:
            i += 1
    return out


def top_locals(lines):
    names = {}
    for i, l in enumerate(lines):
        m = re.match(r"^local (?:function )?([A-Za-z_][\w, ]*)", l)
        if m:
            for nm in m.group(1).split(","):
                nm = nm.strip().split(":")[0].strip()
                if nm:
                    names.setdefault(nm, i + 1)
    return names


def main(argv):
    path = os.path.join(ROOT, next((a for a in argv if not a.startswith("--") and a.endswith(".luau")), DEFAULT))
    lines = open(path, encoding="utf-8").read().split("\n")
    secs = sections(lines)
    tl = top_locals(lines)
    rows = []
    for name, a, b in secs:
        body = "\n".join(lines[a - 1:b])
        uses = sorted({nm for nm in tl if tl[nm] < a and re.search(r"\b" + re.escape(nm) + r"\b", body)})
        rows.append((name, a, b, b - a + 1, uses))
    easy = sorted([r for r in rows if r[3] >= 80], key=lambda r: (len(r[4]), r[3]))
    L = [f"# {os.path.basename(path)} 쪼개기 계획", "",
         f"- 전체 {len(lines)}줄 · 최상위 local {len(tl)}개 · 구역 {len(rows)}개(80줄 이상 {len(easy)}개)", "",
         "떼어 내기 쉬운 순서(바깥 local 을 적게 쓰고 작은 구역부터). 떼어 낸 모듈은 필요한 것만 인자/표(ctx)로 넘겨 받는다.", "",
         "| 순서 | 구역 | 줄 | 크기 | 바깥 local 사용 수 | 사용하는 이름(앞 8개) |", "|---|---|---|---|---|---|"]
    for k, (name, a, b, size, uses) in enumerate(easy[:40], 1):
        L.append(f"| {k} | {name} | {a}–{b} | {size} | {len(uses)} | {', '.join(uses[:8])} |")
    md = "\n".join(L) + "\n"
    if "--md" in argv:
        out = argv[argv.index("--md") + 1]
        open(os.path.join(ROOT, out), "w", encoding="utf-8").write(md)
        print(f"계획 → {out}")
    else:
        print(md)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""바뀐 파일로 촬영 고르기 (바이브 엔진 v4 · 2026-11-29).

<게임>/tools/devloop/studio-scripts/_map.json 의 규칙(파일 글롭 → 스크립트)으로, 기준과 대상 사이에 바뀐 파일에 맞는
촬영 스크립트만 고른다(최대 max 개). studio_queue.py --auto 가 이걸 쓴다.
사용: studio_pick.py [--base origin/main] [--head HEAD] [--game mare-essentia]
출력: 한 줄에 스크립트 경로 하나
"""
import fnmatch
import json
import os
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."


def arg(argv, name, default):
    return argv[argv.index(name) + 1] if name in argv else default


def pick(base, head, game):
    files = subprocess.run(["git", "diff", "--name-only", f"{base}...{head}"], capture_output=True, text=True, cwd=ROOT).stdout.split()
    sdir = f"roblox-games/{game}/tools/devloop/studio-scripts"
    m = json.load(open(os.path.join(ROOT, sdir, "_map.json"), encoding="utf-8"))
    out = []
    # (v9) Studio 스크립트 파일 자체가 바뀌면 그 스크립트를 먼저 다시 돌린다(바뀐 줄 많은 순)
    changed = [f for f in files if f.startswith(sdir + "/") and f.endswith(".json") and not os.path.basename(f).startswith("_")]
    if changed:
        stat = subprocess.run(["git", "diff", "--numstat", f"{base}...{head}", "--", *changed], capture_output=True, text=True, cwd=ROOT).stdout
        size = {}
        for line in stat.splitlines():
            a, d, f = (line.split("\t") + ["", "", ""])[:3]
            size[f] = (int(a) if a.isdigit() else 0) + (int(d) if d.isdigit() else 0)
        for f in sorted(changed, key=lambda x: -size.get(x, 0)):
            if os.path.exists(os.path.join(ROOT, f)) and f not in out:
                out.append(f)
    for rule in m["rules"]:
        if any(fnmatch.fnmatch(f, g) or fnmatch.fnmatch("/" + f, g) for f in files for g in rule["match"]):
            for sc in rule["scripts"]:
                p = f"{sdir}/{sc}"
                if p not in out and os.path.exists(os.path.join(ROOT, p)):
                    out.append(p)
    return out[: m.get("max", 3)]


def main(argv):
    for p in pick(arg(argv, "--base", "origin/main"), arg(argv, "--head", "HEAD"), arg(argv, "--game", "mare-essentia")):
        print(p)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

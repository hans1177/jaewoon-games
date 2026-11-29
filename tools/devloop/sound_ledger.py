#!/usr/bin/env python3
"""소리 장부 (바이브 엔진 v6 사운드 · 2026-11-29).

코드에서 부르는 소리 이름(Sfx.play / firstReady / music_*·sfx_* 문자열)과 등록된 소리(AudioIds.luau)를 맞춰 본다.
  - 등록 안 됐는데 부르는 소리(조용히 안 남 → 대체 소리도 없으면 무음)
  - 등록됐는데 아무 데서도 안 부르는 소리
사용: sound_ledger.py [--md 출력.md]
"""
import glob
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
G = os.path.join(ROOT, "roblox-games/mare-essentia/src")


def main(argv):
    ids_src = open(os.path.join(G, "ReplicatedStorage/Shared/AudioIds.luau"), encoding="utf-8").read() if os.path.exists(os.path.join(G, "ReplicatedStorage/Shared/AudioIds.luau")) else ""
    registered = set(re.findall(r'\[?"?((?:sfx|music|amb|voice)_[a-z0-9_]+)"?\]?\s*=', ids_src))
    used = {}
    for p in glob.glob(os.path.join(G, "**/*.luau"), recursive=True):
        if p.endswith("AudioIds.luau"):
            continue
        for i, l in enumerate(open(p, encoding="utf-8", errors="replace"), 1):
            for name in re.findall(r'"((?:sfx|music|amb)_[a-z0-9_]+)"', l):
                used.setdefault(name, f"{os.path.relpath(p, ROOT)}:{i}")
    dynamic = {n for n in used if n.endswith("_")}
    missing = sorted(n for n in used if n not in registered and n not in dynamic)
    unused = sorted(n for n in registered if n not in used)
    print(f"소리 장부: 등록 {len(registered)} · 코드에서 부름 {len(used)} · 등록 안 됐는데 부름 {len(missing)} · 안 쓰는 등록 {len(unused)}")
    for n in missing[:30]:
        print(f"  ⚠ 미등록: {n}  ({used[n]})")
    if "--md" in argv:
        with open(argv[argv.index("--md") + 1], "w", encoding="utf-8") as f:
            f.write("# 소리 장부\n\n## 등록 안 됐는데 부름\n" + "\n".join(f"- {n} ({used[n]})" for n in missing) +
                    "\n\n## 안 쓰는 등록\n" + "\n".join(f"- {n}" for n in unused) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

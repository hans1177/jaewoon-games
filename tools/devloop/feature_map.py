#!/usr/bin/env python3
"""기능 지도 (바이브 엔진 v6 기획 · 2026-11-29).

docs/data/features.json 의 기능마다 관련 파일·시험·촬영 스크립트와, 최근 변경 묶음 중 그 기능 이름이 들어간 것의
화면 확인 상태(verify_ledger)를 한 표로 만든다.
사용: feature_map.py [--days 3] [--md 출력.md]
"""
import json
import os
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import verify_ledger  # noqa: E402


def main(argv):
    days = int(argv[argv.index("--days") + 1]) if "--days" in argv else 3
    spec = json.load(open(os.path.join(ROOT, "roblox-games/mare-essentia/docs/data/features.json"), encoding="utf-8"))["features"]
    rows = verify_ledger.ledger(days, None, None)
    L = ["# 기능 지도", "", "| 기능 | 시험 | 촬영 스크립트 | 최근 묶음 | 화면 미확인 | 미검증 항목 |", "|---|---|---|---|---|---|"]
    for name, f in spec.items():
        rel = [r for r in rows if any(w in r["title"] for w in f.get("words", [name]))]
        un = [r for r in rel if r["screen"] != "✅ 확인" and r["state"] != "닫힘"]
        todo = "; ".join(r["todo"] for r in un if r["todo"])[:120]
        L.append(f"| {name} | {len(f['tests'])} | {', '.join(f['scripts']) or '-'} | {len(rel)} | {len(un)} | {todo} |")
    md = "\n".join(L) + "\n"
    if "--md" in argv:
        open(argv[argv.index("--md") + 1], "w", encoding="utf-8").write(md)
    print(md)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""연출 흐름 비교 (바이브 엔진 v6 기획 · 2026-11-29).

자동 플레이 로봇(mare-playbot.json)이 단계마다 남기는 'FLOW 화면층들 || calls 요청=횟수' 줄을 보고서에서 뽑아
기준(docs/data/flow_baseline.txt)과 비교한다. 화면 순서가 바뀌었거나 서버 요청이 2배 넘게 늘면 알린다.
사용: flow_diff.py <REPORT.md> [--save]   (--save 면 지금 흐름을 기준으로 저장)
"""
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
BASE = os.path.join(ROOT, "roblox-games/mare-essentia/docs/data/flow_baseline.txt")


def flow_of(report):
    out = []
    for l in open(report, encoding="utf-8"):
        m = re.search(r"FLOW ([^|]+?) \|\| (?:\S+ \S+ )?calls ?(.*?)(?: text)?$", l.strip())
        if m:
            calls = dict(kv.split("=") for kv in m.group(2).split() if "=" in kv)
            out.append((m.group(1).strip(), {k: int(v) for k, v in calls.items() if v.isdigit()}))
    return out


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    cur = flow_of(argv[0])
    if "--save" in argv:
        with open(BASE, "w", encoding="utf-8") as f:
            for screens, calls in cur:
                f.write(screens + " | " + " ".join(f"{k}={v}" for k, v in sorted(calls.items())) + "\n")
        print(f"기준 저장: {len(cur)}단계")
        return 0
    if not os.path.exists(BASE):
        print("기준 없음 → --save 로 먼저 저장")
        return 0
    base = []
    for l in open(BASE, encoding="utf-8"):
        s, _, c = l.strip().partition(" | ")
        base.append((s, {kv.split("=")[0]: int(kv.split("=")[1]) for kv in c.split() if "=" in kv}))
    bad = 0
    for i, ((s0, c0), (s1, c1)) in enumerate(zip(base, cur)):
        if s0 != s1:
            bad += 1
            print(f"  단계 {i + 1}: 화면 {s0} → {s1}")
        for k, v in c1.items():
            if v > max(2, c0.get(k, 0) * 2):
                bad += 1
                print(f"  단계 {i + 1}: 서버 요청 {k} {c0.get(k, 0)} → {v}")
    if len(base) != len(cur):
        print(f"  단계 수 {len(base)} → {len(cur)}")
    print(f"연출 흐름 차이 {bad}건")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

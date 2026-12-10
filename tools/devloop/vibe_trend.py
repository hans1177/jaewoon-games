#!/usr/bin/env python3
"""검사 결과 추세 (바이브 엔진 v6 · 2026-11-29).

하루 한 줄씩 지표를 docs/data/vibe_trend.jsonl 에 쌓고(같은 날은 덮어씀), 최근 14일을 표·막대로 보여 준다.
지표: qa 실패(원래/새로) · 코드 함정 · 화면 글자 오류 · 화면 미확인 묶음 수 · 자동 판정 통과율(최근 보고서)
사용: vibe_trend.py [--record] [--report .studio/xxx/REPORT.md]
"""
import json
import os
import re
import subprocess
import sys
import time

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(ROOT, "roblox-games", "mare-essentia", "docs", "data", "vibe_trend.jsonl")


def num(cmd, pat):
    out = subprocess.run(cmd, capture_output=True, text=True, cwd=ROOT).stdout
    m = re.search(pat, out)
    return [int(x) for x in m.groups()] if m else None


def measure(report=None):
    d = {"date": time.strftime("%Y-%m-%d")}
    q = num([sys.executable, os.path.join(HERE, "qa_new_failures.py"), "qa/mare-*.test.mjs", "qa/vibe-*.test.mjs"], r"원래 (\d+) · 새로 (\d+)")
    if q:
        d["qa_known"], d["qa_new"] = q
    p = num([sys.executable, os.path.join(HERE, "luau_pitfalls.py")], r"코드 함정 (\d+)건")
    if p:
        d["pitfalls"] = p[0]
    t = num([sys.executable, os.path.join(HERE, "text_check.py")], r"오류 (\d+)")
    if t:
        d["text_errors"] = t[0]
    if report and os.path.exists(report):
        m = re.search(r"자동 판정 (\d+)/(\d+) 통과", open(report, encoding="utf-8").read())
        if m:
            d["checks_pass"], d["checks_total"] = int(m.group(1)), int(m.group(2))
    led = os.path.join(ROOT, ".studio", "LEDGER.md")
    if os.path.exists(led):
        m = re.search(r"화면 미확인/불합격 (\d+)개", open(led, encoding="utf-8").read())
        if m:
            d["unverified"] = int(m.group(1))
    return d


def load():
    if not os.path.exists(DATA):
        return []
    return [json.loads(l) for l in open(DATA, encoding="utf-8") if l.strip()]


def main(argv):
    rows = load()
    if "--record" in argv:
        rep = argv[argv.index("--report") + 1] if "--report" in argv else None
        today = measure(rep)
        rows = [r for r in rows if r["date"] != today["date"]] + [today]
        os.makedirs(os.path.dirname(DATA), exist_ok=True)
        open(DATA, "w", encoding="utf-8").write("\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n")
    rows = rows[-14:]
    print("| 날짜 | qa 새 실패 | 원래 실패 | 코드 함정 | 글자 오류 | 화면 미확인 | 판정 통과 |")
    print("|---|---|---|---|---|---|---|")
    for r in rows:
        ck = f"{r.get('checks_pass', '-')}/{r.get('checks_total', '-')}"
        print(f"| {r['date']} | {r.get('qa_new', '-')} | {r.get('qa_known', '-')} | {r.get('pitfalls', '-')} | {r.get('text_errors', '-')} | {r.get('unverified', '-')} | {ck} |")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

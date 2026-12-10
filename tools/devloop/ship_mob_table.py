#!/usr/bin/env python3
"""배·몹 점검표 (바이브 엔진 v7 · 2026-11-29 오너: "선박 몹 제작 중 … 모두 적용").

Studio 촬영(mare-ship-gallery-*, mare-mob-check) 출력에서
  - SHIPS / STAGE 줄 → 배마다 길이·폭·높이·부품·돛·대포·잠김 비율과 문제(떨어진조각·안붙은조각·공중에뜸·너무잠김), 긴 축(다른 배와 다르면 표시)
  - CHECK mobs / crowd 줄 → 몹 관절·발·맞는 범위·무기, 렉
  - RIGS 줄 → 몹·동물 뼈대 표준(필수 뼈·뼈 수·Root·정면·애니 이름)
  - MOBTRACE 줄 → 몹 상태 순서와 경고(멈춤·왔다갔다)
를 한 장의 표로 만든다.
사용: ship_mob_table.py <REPORT.md|실행번호> [--md 출력.md]
"""
import re
import subprocess
import sys

SHIP = re.compile(r"(\S+) len=([\d.]+) w=([\d.]+) h=([\d.]+) parts=(\d+) sails=(\d+) guns=(\d+) sink=(-?[\d.]+) loose=(\d+) far=(\d+)(?: axis=(\w))? \[([^\]]*)\]")


def text_of(src):
    if src.isdigit():
        t = subprocess.run(["gh", "run", "view", src, "-R", "hans1177/jaewoon-games", "--log"], capture_output=True, text=True).stdout
    else:
        t = open(src, encoding="utf-8").read()
    # (v9) Studio 400자 자름 → DevChecks.page 나눔 장을 이어 붙인다
    import os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import studio_pages
    return studio_pages.join(t)


def parse(text):
    ships = {}
    for m in SHIP.finditer(text):
        name = m.group(1)
        ships[name] = {
            "len": float(m.group(2)), "w": float(m.group(3)), "h": float(m.group(4)), "parts": int(m.group(5)),
            "sails": int(m.group(6)), "guns": int(m.group(7)), "sink": float(m.group(8)), "bad": [b for b in m.group(12).split(",") if b], "axis": m.group(11) or "?",
        }
    mobs = re.findall(r"CHECK (mobs|crowd)=(PASS|FAIL) ([^|\n]*)", text)
    rigs = []
    for chunk in re.findall(r"RIGS \d+ fail=\d+ \|\| ([^\n]*)", text):
        rigs += [re.sub(r"\s+text$", "", x.strip()) for x in chunk.split(" || ") if x.strip()]
    traces = []
    for chunk in re.findall(r"MOBTRACE mobs=\d+ warn=(\d+) \|\| ([^\n]*)", text):
        for item in chunk[1].split(" || "):
            item = re.sub(r"\s+text$", "", item.strip())
            if item:
                traces.append(item)
    return ships, mobs, traces, rigs


def report(ships, mobs, traces, rigs=()):
    L = ["# 배·몹 점검표", ""]
    bad_ships = [n for n, s in ships.items() if [b for b in s["bad"] if b != "돛없음?"]]
    L.append(f"- 배 {len(ships)}척 · 문제 {len(bad_ships)}척")
    if ships:
        lens = sorted(s["len"] for s in ships.values())
        axes = [s["axis"] for s in ships.values() if s["axis"] != "?"]
        majority = max(set(axes), key=axes.count) if axes else None
        med = lens[len(lens) // 2]
        L += ["", "| 배 | 길이 | 폭 | 높이 | 부품 | 돛 | 대포 | 잠김 | 문제 |", "|---|---|---|---|---|---|---|---|---|"]
        for n in sorted(ships):
            s = ships[n]
            issues = list(s["bad"])
            # 크기 튐: 길이가 가운데값의 1/3 아래거나 3배 위면(확대 비율 실수 의심)
            if s["len"] < med / 3 or s["len"] > med * 3:
                issues.append("크기튐")
            if majority and s["axis"] not in ("?", majority):
                issues.append(f"긴축{s['axis']}(다른 배는 {majority})")
            if s["parts"] > 600:
                issues.append("부품많음(렉)")
            L.append(f"| {n} | {s['len']:.1f} | {s['w']:.1f} | {s['h']:.1f} | {s['parts']} | {s['sails']} | {s['guns']} | {s['sink']:.2f} | {', '.join(issues) or '-'} |")
    L += ["", "## 몹", ""]
    for name, res, detail in mobs:
        clean = re.sub(r"\s+text$", "", detail.strip())[:300]
        mark = "✅" if res == "PASS" else "❌"
        L.append(f"- {mark} {name}: {clean}")
    if not mobs:
        L.append("- (몹 검사 출력 없음)")
    L += ["", "## 뼈대 표준 (ANIMAL_RIG_MOTION)", ""]
    for r in rigs[:40]:
        bad = not r.endswith("[]")
        L.append(f"- {'❌ ' if bad else ''}{r[:260]}")
    if not rigs:
        L.append("- (뼈대 검사 출력 없음)")
    L += ["", "## 몹 행동 기록", ""]
    for t in traces[:20]:
        L.append(f"- {'⚠️ ' if '⚠' in t else ''}{t[:300]}")
    if not traces:
        L.append("- (행동 기록 없음)")
    return "\n".join(L) + "\n"


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    ships, mobs, traces, rigs = parse(text_of(argv[0]))
    md = report(ships, mobs, traces, rigs)
    if "--md" in argv:
        open(argv[argv.index("--md") + 1], "w", encoding="utf-8").write(md)
    print(md)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

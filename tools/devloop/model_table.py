#!/usr/bin/env python3
"""모델 점검표 (바이브 엔진 v6 아트 · 2026-11-29).

mare-model-audit.json 촬영의 'MODELS … || 그룹/이름 가로x세로x깊이 p=부품수 long=긴축 pivot=원점치우침' 줄을 표로 만들고
문제 후보를 표시한다: 같은 그룹 크기 12배 튐(v9), 부품 12개 초과(손 소품으로 못 씀), 원점이 상자 밖으로 크게 치우침(pivot>0.6, 손에 들면 어긋남),
너무 납작/가는 것(가장 짧은 변 < 긴 변의 2%).
사용: model_table.py <REPORT.md|실행번호> [--md 출력.md]
"""
import re
import subprocess
import sys


def lines_of(src):
    if src.isdigit():
        out = subprocess.run(["gh", "run", "view", src, "-R", "hans1177/jaewoon-games", "--log"], capture_output=True, text=True).stdout
    else:
        out = open(src, encoding="utf-8").read()
    # (v9) Studio 400자 자름 → DevChecks.page 나눔 장을 이어 붙인다
    import os, sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import studio_pages
    out = studio_pages.join(out)
    rows = []
    for chunk in re.findall(r"MODELS \d+ \|\| (.*)", out):
        for item in chunk.split(" || "):
            m = re.match(r"(\S+) ([\d.]+)x([\d.]+)x([\d.]+) p=(\d+) long=(\w) pivot=([\d.]+)", item.strip())
            if m:
                rows.append((m.group(1), float(m.group(2)), float(m.group(3)), float(m.group(4)), int(m.group(5)), m.group(6), float(m.group(7))))
    return rows


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    rows = lines_of(argv[0])
    L = ["# 모델 점검표", "", f"- 모델 {len(rows)}개", "", "| 모델 | 크기 | 부품 | 긴 축 | 원점 치우침 | 문제 |", "|---|---|---|---|---|---|"]
    bad = 0
    # (v9) 크기 튐: 같은 그룹 가운데값보다 12배 크거나 1/12 보다 작으면(확대 비율 실수 — 닭 227·소 917 스터드를 놓친 일)
    import statistics
    groups = {}
    for name, x, y, z, *_ in rows:
        groups.setdefault(name.split("/")[0], []).append(max(x, y, z))
    med = {g: statistics.median(v) for g, v in groups.items()}
    for name, x, y, z, p, long, pivot in sorted(rows):
        issues = []
        m = med.get(name.split("/")[0], 0)
        big = max(x, y, z)
        if m > 0 and len(groups[name.split("/")[0]]) >= 3 and (big > m * 12 or big < m / 12):
            issues.append((f"크기튐(그룹 가운데 {m:.1f}의 {big / m:.0f}배)" if big > m else f"크기튐(가운데 {m:.1f}보다 아주 작음)") + " — 놓을 때 크기 맞추면 괜찮음, 손 소품·그대로 쓰는 곳이면 문제")
        if p > 12:
            issues.append("부품 12↑")
        if pivot > 0.6:
            issues.append("원점 치우침")
        if min(x, y, z) < max(x, y, z) * 0.02:
            issues.append("너무 납작")
        bad += bool(issues)
        L.append(f"| {name} | {x:.2f}×{y:.2f}×{z:.2f} | {p} | {long} | {pivot:.2f} | {', '.join(issues)} |")
    L.insert(2, f"- 문제 후보 {bad}개")
    md = "\n".join(L) + "\n"
    if "--md" in argv:
        open(argv[argv.index("--md") + 1], "w", encoding="utf-8").write(md)
    print(md if len(rows) < 80 else "\n".join(L[:12]) + f"\n… (전체는 --md)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

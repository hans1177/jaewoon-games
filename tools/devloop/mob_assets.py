#!/usr/bin/env python3
"""배·몹 만들 것 목록 (바이브 엔진 v7 · 2026-11-29 오너: "선박 몹 제작 중 … 모두 적용").

지시서(BOSS_BRIEF·FIELD_COMBAT_BRIEF·NAVAL_QUEST_EXPANSION_BRIEF)와 auto_placement_needed.csv 에 적힌
Monsters/·Naval/ 파일 중 아직 AssetIds 에 등록 안 된 것을 모은다 → "지금 만들 것" 목록.
반대로 등록됐는데 어디에서도 안 부르는 몹 모델도 알려 준다.
사용: mob_assets.py [--md 출력.md]   종료 코드 항상 0(보고용)
"""
import csv
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GAME = os.path.join(ROOT, "roblox-games", "mare-essentia")
IDS = os.path.join(GAME, "src", "ReplicatedStorage", "Shared", "AssetIds.luau")
BRIEFS = ["docs/BOSS_BRIEF.md", "docs/FIELD_COMBAT_BRIEF.md", "docs/NAVAL_QUEST_EXPANSION_BRIEF.md"]
GROUPS = ("Monsters", "Naval")


def registered():
    return set(re.findall(r'\["((?:%s)/[\w.-]+)"\]' % "|".join(GROUPS), open(IDS, encoding="utf-8").read()))


def wanted():
    want = {}
    for b in BRIEFS:
        p = os.path.join(GAME, b)
        if os.path.exists(p):
            for key in re.findall(r"((?:%s)/[a-z0-9_\-]+)\.glb" % "|".join(GROUPS), open(p, encoding="utf-8").read()):
                want.setdefault(key, os.path.basename(b))
    csvp = os.path.join(GAME, "docs", "auto_placement_needed.csv")
    if os.path.exists(csvp):
        for row in csv.DictReader(open(csvp, encoding="utf-8")):
            f = (row.get("file") or "").strip()
            if f.startswith(GROUPS) and f.endswith(".glb"):
                want.setdefault(f[:-4], "auto_placement_needed.csv" + (" (필수)" if row.get("required") == "필수" else ""))
    return want


def used_names():
    text = ""
    for f in glob.glob(os.path.join(GAME, "src", "**", "*.luau"), recursive=True):
        if not f.endswith("AssetIds.luau"):
            text += open(f, encoding="utf-8").read()
    return text


def main(argv):
    reg = registered()
    want = wanted()
    allmiss = sorted(k for k in want if k not in reg)
    # 바다 배경(sea_/voyage_ … near·mid·far)은 배·몹이 아니라 개수만 알린다
    back = [k for k in allmiss if re.match(r"Naval/(sea|voyage)_.*_(near|mid|far)$", k)]
    missing = [k for k in allmiss if k not in back]
    src = used_names()
    idle = sorted(k for k in reg if k.startswith("Monsters/") and k.split("/", 1)[1] not in src)
    L = ["# 배·몹 만들 것 목록", "", f"- 배·몹·해상 소품 아직 없음 {len(missing)}개 (바다 배경 near·mid·far 없음 {len(back)}개는 따로)", ""]
    for g in GROUPS:
        rows = [k for k in missing if k.startswith(g + "/")]
        if rows:
            L.append(f"## {g} ({len(rows)})")
            L += [f"- `{k}.glb` ← {want[k]}" for k in rows[:60]]
            if len(rows) > 60:
                L.append(f"- … 외 {len(rows) - 60}개")
            L.append("")
    L.append("## 등록됐는데 코드에서 안 부르는 몹 모델")
    L += [f"- `{k}`" for k in idle] or ["- 없음"]
    md = "\n".join(L) + "\n"
    if "--md" in argv:
        open(argv[argv.index("--md") + 1], "w", encoding="utf-8").write(md)
    print(md)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

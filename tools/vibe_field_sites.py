#!/usr/bin/env python3
"""Map Mare Essentia exploration sites that still lack a horizon backdrop to a generator archetype.

Reads the site names (Sites.luau), the port culture regions (PortCultures.luau) and the missing
`Terrain/field_<site>` rows of docs/auto_placement_needed.csv. Built places (archives, temples,
ruins, forts...) are left out on purpose: the vibe generator makes natural landscapes only.

  python3 tools/vibe_field_sites.py            # summary
  python3 tools/vibe_field_sites.py --json     # full plan
  python3 tools/vibe_field_sites.py --spec 40  # first 40 as site:archetype:palette for the workflow
"""
import argparse
import csv
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "roblox-games" / "mare-essentia"

BUILT = re.compile(r"(회관|길드|보관소|진열실|약방|기록실|수도원|궁|성채|성벽|성당|사원|신전|탑|학교|대학|천문대|도서관|공방|시장|교회|모스크|요새|부두|창고|"
                   r"작업장|실험|조선소|병원|저택|광장|거리|관측|학회|아카데미|유적|방벽|발굴|무덤|피라미드|기념|마을|항구|도시|관청|"
                   r"상관|성$|성 |궁전|사당|절$|불탑|유물 조사|자료실|서고|박물|극장|원형경기장|수로교|등대|채석장|광산|갱|제련|"
                   r"선돌|고인돌|스톤|석상|조각|정원|농원)")
RULES = [  # first match wins
    ("volcano", r"(화산|베수비오|에트나|분화구|용암|칼데라)"),
    ("fjord", r"(피오르|협만)"),
    ("mountain", r"(고지$|산맥|산봉|고원|알프스|봉우리|빙하|설산|고개|안데스|히말라야|산$|산 |산기슭|기슭)"),
    ("islands", r"(어장|군도|제도|암초|섬|스케리|앞바다|외해|산호|환초)"),
    ("dunes", r"(사하라|사막|사구|모래언덕|오아시스|모래 ?바다)"),
    ("wetland", r"(염호|수로$|늪|습지|갯벌|염전|석호|맹그로브|라군|소택|삼각주|하구|간척|폴더)"),
    ("jungle", r"(밀림|정글|열대 ?우림|우림|열대림)"),
    ("savanna", r"(사바나|초원|스텝|대초원|팜파)"),
    ("coast_cliff", r"(희망봉|헤라클레스의 기둥|절벽|해안|곶|해변|칼랑크|해협|만$|만 |포구|바위|모래톱|해식)"),
    ("fields", r"(히스|언덕$|밭|농장|과수원|포도|올리브|라벤더|평원|들판|목초지|논밭|논$|플랜테이션|재배지)"),
    ("river_forest", r"(강|강변|계곡|숲|폭포|호수|개울|시내|버드나무|삼림)"),
]
PALETTE = {"tropic": "tropical", "desert": "arid", "nordic": "nordic", "hanse": "nordic", "britain": "temperate",
           "italy": "mediterranean", "iberia": "mediterranean", "med": "mediterranean", "france": "mediterranean",
           "stone": "temperate", "brick": "temperate"}
DEFAULT_BY_REGION = {"tropical": "jungle", "arid": "dunes", "nordic": "islands", "mediterranean": "coast_cliff"}


def load():
    sites = {}
    src = (ROOT / "src/ReplicatedStorage/Shared/Sites.luau").read_text(encoding="utf-8")
    for m in re.finditer(r'id = "([a-z0-9_]+)", name = "([^"]+)", portId = "([a-z0-9_]+)"', src):
        sites[m.group(1)] = (m.group(2), m.group(3))
    region = {}
    pc = (ROOT / "src/ReplicatedStorage/Shared/PortCultures.luau").read_text(encoding="utf-8")
    block = re.search(r"local REGION\s*=\s*\{(.*?)\n\}", pc, re.S)
    for k, v in re.findall(r'(\w+)\s*=\s*"(\w+)"', block.group(1) if block else ""):
        region[k] = v
    missing = []
    with open(ROOT / "docs/auto_placement_needed.csv", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if row["group"] == "Terrain" and row["status"] == "없음" and row["name"].startswith("field_"):
                missing.append(row["name"][len("field_"):])
    return sites, region, missing


CROP_RULES = [("lavender", r"라벤더"), ("olive", r"올리브"), ("vineyard", r"(포도|와인)"), ("rice", r"(논|쌀|벼|계단식)"),
              ("sugarcane", r"(사탕수수|제당)"), ("tea", r"(차밭|찻잎|다원)"), ("wheat", r"(밀밭|보리|곡물|밀 )")]


def crop_for(name):
    for crop, pat in CROP_RULES:
        if re.search(pat, name):
            return crop
    return "meadow"


def classify(site, name, port, region):
    if BUILT.search(name):
        return None, "built"
    palette = PALETTE.get(region.get(port, ""), "temperate")
    for arch, pat in RULES:
        if re.search(pat, name):
            if arch == "fields" and palette in ("tropical", "arid") and re.search(r"(평원|초원)", name):
                arch = "savanna"
            if arch == "volcano" and palette == "tropical":
                palette = "tropical"
            elif arch == "volcano":
                palette = "volcanic"
            if arch == "mountain" and palette in ("temperate", "nordic"):
                palette = "alpine"
            if arch == "river_forest" and palette == "temperate" and "버드나무" in name:
                palette = "willow"
            row = dict(site=site, name=name, port=port, archetype=arch, palette=palette)
            if arch == "fields":
                row["crop"] = crop_for(name)
            if arch == "coast_cliff":
                row["coast"] = ("cliff" if re.search(r"(절벽|바위|칼랑크|희망봉|기둥|해식)", name)
                                else "bluff" if re.search(r"(곶|만$|만 |해협)", name) else "low")
            return row, "keyword"
    if re.search(r"(유물|전설|조사|탐사|소문|모으기|기록|열람|사본|대화|답사|관찰|연구|회의|학자|방문|문자판|강의|문서)", name):
        return None, "generic"
    # Only clearly outdoor names fall back to the region's typical landscape.
    if not re.search(r"(해역|바다|길|지대|일대|평야|벌판|풍경|골짜기|들$|숲길|오솔길|항로|고요)", name):
        return None, "unclear"
    if re.search(r"(해역|바다|항로|고요)", name):
        return dict(site=site, name=name, port=port, archetype="islands", palette=palette), "region-sea"
    arch = DEFAULT_BY_REGION.get(palette, "river_forest")
    return dict(site=site, name=name, port=port, archetype=arch, palette=palette), "region-default"


SEA_LOOK = {  # natural part of each sea's horizon brief (buildings left out): palette, volcanic cones, terraces
    "arabian": ("arid", False, False), "atlantic_islands": ("volcanic", True, True), "red_sea": ("arid", False, False),
    "swahili": ("tropical", False, False), "caribbean": ("tropical", False, False), "spice_islands": ("tropical", True, False),
    "japan_sea": ("temperate", True, False), "north_pacific": ("nordic", True, False), "baltic": ("nordic", False, False),
    "north_sea": ("nordic", False, False), "med_east": ("mediterranean", False, True), "med_west": ("mediterranean", False, True),
}


def naval_plan():
    rows = []
    with open(ROOT / "docs/auto_placement_needed.csv", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            name = row["name"]
            m = re.fullmatch(r"sea_([a-z_]+)_far", name)
            if row["group"] == "Naval" and row["status"] == "없음" and row.get("required") == "필수" and m:
                pal, cones, terr = SEA_LOOK.get(m.group(1), ("temperate", False, False))
                rows.append(dict(site=name, name=name, archetype="sea_far", palette=pal,
                                 flags=("cones" if cones else "") + ("+terraces" if terr else "")))
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--spec", type=int, default=0)
    a = ap.parse_args()
    sites, region, missing = load()
    plan, skipped = [], Counter()
    for sid in missing:
        name, port = sites.get(sid, ("", ""))
        if not name:
            skipped["unknown-site"] += 1
            continue
        row, why = classify(sid, name, port, region)
        if row is None:
            skipped[why] += 1
            continue
        row["rule"] = why
        plan.append(row)
    plan = naval_plan() + plan
    if a.json:
        print(json.dumps(plan, ensure_ascii=False, indent=1))
    elif a.spec:
        print(",".join(f'{r["site"]}:{r["archetype"]}:{r["palette"]}:{r.get("crop") or r.get("coast") or r.get("flags") or "-"}'
                       for r in plan[:a.spec]))
    else:
        print("missing", len(missing), "natural", len(plan), "skipped", dict(skipped))
        print("archetypes", dict(Counter(r["archetype"] for r in plan)))
        print("rules", dict(Counter(r["rule"] for r in plan)))


if __name__ == "__main__":
    main()

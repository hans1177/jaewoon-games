#!/usr/bin/env python3
"""Vibe autofill: route every still-missing game asset slot to the generator that can make it, and dispatch it.

Owner 2026-12-22: "미구현 자산 제작기로 자동제작 자산등록 게임 연결까지 모두 자동화".
The chain already exists piece by piece; this is the router that keeps it moving without a person:

  docs/auto_placement_needed.csv (slots the game asks for, by name)
    -> vibe generator (town props / field+sea backdrops / animals)
    -> its workflow's QA + submit (candidate PR, auto-merge)
    -> registrar (owner-scope vibe manifests) -> AssetIds
    -> game: the same slot name is looked up at runtime (PortScene.cultureSlot, FieldScene, NavalBattle), so a
       registered file is connected the moment its id lands. Nothing is wired by hand.

Routes (one line each in the board):
  Town  <port>_street_lamp        -> vibe-town-props  lamp:<port>      (port-seeded variant of its culture group)
  Town  <port>_stall_<good>       -> vibe-town-props  stall:<name>     (exact good on the counter)
  Town  <port>_plaza_center       -> covered: culture-group plaza (same design per group, nothing new to make)
  Terrain field_* / Naval sea_*   -> vibe-field-backdrops (own 3-hourly schedule; counted, not dispatched here)
  Town  houses/landmarks/workshops/buildings -> no generator yet (buildings come last, owner order)
  Animals                          -> vibe-animals only for species the generator knows; others listed as "generator needed"

  python3 tools/vibe_autofill.py                 # write docs/assets/vibe_autofill_board.md, print plan
  python3 tools/vibe_autofill.py --dispatch 24   # also dispatch up to N town items (needs GH_TOKEN, gh)
"""
import argparse
import csv
import sys
import datetime
import glob
import json
import os
import re
import subprocess

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GAME = os.path.join(REPO, "roblox-games", "mare-essentia")
CSV = os.path.join(GAME, "docs", "auto_placement_needed.csv")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
BOARD = os.path.join(GAME, "docs", "assets", "vibe_autofill_board.md")
MAJOR = ("london", "lisbon", "amsterdam", "seville", "venice", "istanbul", "alexandria", "goa", "calicut", "malacca",
         "canton", "nagasaki", "havana", "cape_town", "zanzibar", "batavia", "manila", "boston")
GROUPS = ("west", "south", "levant", "tropical", "eastasia", "japan")


def registered():
    reg = json.load(open(os.path.join(GAME, "assets-registered.json"), encoding="utf-8"))
    return set(reg.get("assets", reg))


def on_disk(group, name):
    for folder in (group.lower(), os.path.join("inbox", group), os.path.join("inbox-hold", group)):
        if os.path.isfile(os.path.join(GAME, "assets", folder, name + ".glb")):
            return True
    return False


def open_candidates(title_prefix):
    try:
        out = subprocess.check_output(["gh", "api", "repos/" + os.environ.get("GITHUB_REPOSITORY", "hans1177/jaewoon-games")
                                       + "/pulls?state=open&base=main&per_page=100", "--jq",
                                       f'[.[]|select(.title|startswith("{title_prefix}"))]|length'], text=True, timeout=60)
        return int(out.strip() or 0)
    except (OSError, subprocess.SubprocessError, ValueError):
        return 0


def plan():
    reg = registered()
    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    routes = {"lamp": [], "stall": [], "plaza_group": [], "field_schedule": [], "sea_schedule": [], "building": [],
              "animal_generator_needed": [], "other": []}
    seen = set()
    for r in rows:
        group, name = r["group"], r["name"]
        key = group + "/" + name
        if key in seen or key in reg or on_disk(group, name):
            continue
        seen.add(key)
        if group == "Town":
            port = name.split("_", 1)[0] if "_" in name else ""
            if re.fullmatch(r"[a-z][a-z0-9_]*_street_lamp", name) and not name.startswith(GROUPS):
                routes["lamp"].append(name)
            elif re.fullmatch(r"[a-z][a-z0-9_]*_stall_[a-z0-9_]+", name) and not name.startswith(GROUPS):
                routes["stall"].append(name)
            elif name.endswith("_plaza_center"):
                routes["plaza_group"].append(name)
            else:
                routes["building"].append(name)
        elif group == "Terrain" and name.startswith("field_"):
            routes["field_schedule"].append(name)
        elif group == "Naval" and (name.startswith("sea_") or name.startswith("voyage_")):
            routes["sea_schedule"].append(name)
        elif group == "Animals":
            routes["animal_generator_needed"].append(name)
        else:
            routes["other"].append(key)
    # most visible first: major ports, then the rest by name
    rank = lambda n: (0 if n.startswith(MAJOR) else 1, n)
    for k in ("lamp", "stall"):
        routes[k].sort(key=rank)
    return routes


COLD_PALETTES = ("temperate", "nordic", "alpine", "willow", "meadow", "wheat")


def winter_sites(limit):
    """[계절 원경] 등록된 바이브 원경 중 추운 팔레트 지점의 겨울 변형(field_<지점>_winter) 사양."""
    reg = registered()
    out = []
    for lic in sorted(glob.glob(os.path.join(GAME, "assets", "terrain", "field_*.glb.license.json"))):
        name = os.path.basename(lic)[:-len(".glb.license.json")]
        if name.endswith("_winter") or ("Terrain/" + name + "_winter") in reg or on_disk("Terrain", name + "_winter"):
            continue
        try:
            params = json.load(open(lic, encoding="utf-8")).get("params") or {}
        except (OSError, ValueError):
            continue
        arch, pal = params.get("archetype"), params.get("palette")
        if ("Terrain/" + name) in reg and arch and pal in COLD_PALETTES:
            out.append(f"{name[len('field_'):]}_winter:{arch}:winter")
        if len(out) >= limit:
            break
    return out


BLD_GROUPS = ("west", "south", "levant", "tropical", "eastasia", "japan")
BLD_KINDS = ("house_1", "house_2", "house_3", "bld_well", "bld_market_stalls", "bld_mill", "bld_chapel", "bld_temple",
             "bld_dock_shed", "bld_warehouse", "bld_lighthouse") + tuple("workshop_" + f for f in (
                 "press", "brewery", "loom", "kiln", "smithy", "carver", "tannery", "fishery", "drying", "saltworks", "dairy"))


def building_items(routes):
    """문화권 묶음 건물(132)은 항구 빈칸 대신 묶음 이름으로, 랜드마크는 항구 이름 그대로(vibe_town_landmark)."""
    reg = registered()
    shared = [f"{g}_{k}" for g in BLD_GROUPS for k in BLD_KINDS if f"Town/{g}_{k}" not in reg and not on_disk("Town", f"{g}_{k}")]
    rank = lambda n: (0 if n.startswith(MAJOR) else 1, n)
    marks = sorted((n for n in routes["building"] if re.search(r"_landmark_(base|full)$", n)), key=rank)
    # [원경 단순판] 등록된 _landmark_full 마다 _landmark_lod(같은 형태·면 약 40%)를 만든다. 필드 원경이 우선 사용.
    lods = sorted((k[5:-5] + "_lod" for k in reg if k.startswith("Town/") and k.endswith("_landmark_full")
                   and k[:-5] + "_lod" not in reg and not on_disk("Town", k[5:-5] + "_lod")), key=rank)
    return ["bld:" + n for n in shared], ["lm:" + n for n in marks + lods]


def refresh_items():
    """[개정판] 제작기 버전이 올라간 등록 자산 → 다시 만들어 <이름>_rN 으로 등록(AssetLoader가 같은 이름으로 교체)."""
    try:
        import vibe_revision_loop as vibe_revision
    except ImportError:
        return []
    out = []
    for row in vibe_revision.outdated():
        if row["dir"] != "town":
            continue
        n = row["name"]
        kind = ("stall" if "_stall_" in n else "plaza" if n.endswith("_plaza_center") else "lm" if "_landmark_" in n
                else "bld" if any(t in n for t in ("_house_", "_bld_", "_workshop_")) else "lamp")
        out.append(f"{kind}:" + (n.rsplit("_street_lamp", 1)[0] if kind == "lamp" else n.rsplit("_plaza_center", 1)[0] if kind == "plaza" else n))
    return out


def town_items(routes, limit):
    # interleave: one lamp per three stalls so every port gets its street lamp early; then shared buildings, landmarks,
    # then revisions of already registered assets whose generator improved
    items, lamps, stalls = [], list(routes["lamp"]), list(routes["stall"])
    blds, marks = building_items(routes)
    while (lamps or stalls) and len(items) < limit * 0.5:
        if lamps:
            items.append("lamp:" + lamps.pop(0).rsplit("_street_lamp", 1)[0])
        for _ in range(3):
            if stalls and len(items) < limit * 0.5:
                items.append("stall:" + stalls.pop(0))
    for pool in (blds, marks, refresh_items(), ["lamp:" + x.rsplit("_street_lamp", 1)[0] for x in lamps] + ["stall:" + x for x in stalls]):
        for it in pool:
            if len(items) >= limit:
                return items
            items.append(it)
    return items


def board(routes, dispatched):
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    label = {"lamp": "가로등 → vibe-town-props(항구 씨앗 변형)", "stall": "특산 가판대 → vibe-town-props(진열 품목 그대로)",
             "plaza_group": "광장 → 문화권 묶음 공용으로 이미 채움", "field_schedule": "탐험 지형 → vibe-field-backdrops 3시간 순환",
             "sea_schedule": "바다 원경 → vibe-field-backdrops 3시간 순환", "building": "건물 → 문화권 묶음 132(vibe_town_building) + 항구 랜드마크(vibe_town_landmark)",
             "animal_generator_needed": "동물 → 생성기 종 추가 필요", "other": "기타"}
    md = ["# 바이브 자동 채우기 라우터", "", f"갱신: {now} · `tools/vibe_autofill.py` (6시간마다 `vibe-autofill.yml`)", "",
          "> 슬롯 이름 = 자산 이름이라 등록되는 순간 게임이 그 이름으로 찾아 연결한다(항구 `PortScene.cultureSlot`, 탐험 `FieldScene`, 해전 `NavalBattle`).", "",
          "| 경로 | 남은 슬롯 |", "|---|---:|"]
    for k, v in routes.items():
        md.append(f"| {label[k]} | {len(v)} |")
    md += ["", f"## 이번 순환에 보낸 것 ({len(dispatched)})", ""] + [f"- `{x}`" for x in dispatched]
    md += ["", "## 생성기 종 추가가 필요한 동물", ""] + [f"- `{x}`" for x in routes["animal_generator_needed"][:60]]
    os.makedirs(os.path.dirname(BOARD), exist_ok=True)
    open(BOARD, "w", encoding="utf-8").write("\n".join(md) + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dispatch", type=int, default=0, help="dispatch up to N town items (0 = plan only)")
    a = ap.parse_args()
    routes = plan()
    items = town_items(routes, a.dispatch) if a.dispatch else []
    sent = []
    if items:
        waiting = open_candidates("Mare Essentia: vibe town props")
        if waiting:
            print("VIBE_AUTOFILL_WAIT_OPEN_CANDIDATE", waiting)
        else:
            subprocess.check_call(["gh", "workflow", "run", "vibe-town-props.yml", "--ref", "main",
                                   "-f", "items=" + ",".join(items), "-f", "submit=true"])
            sent = items
    if a.dispatch:
        winters = winter_sites(6)
        if winters and not open_candidates("Mare Essentia: vibe field backdrops"):
            subprocess.check_call(["gh", "workflow", "run", "vibe-field-backdrops.yml", "--ref", "main",
                                   "-f", "sites=" + ",".join(winters), "-f", "submit=true"])
            sent += winters
    board(routes, sent)
    print("VIBE_AUTOFILL " + json.dumps({k: len(v) for k, v in routes.items()}, ensure_ascii=False) + f" dispatched={len(sent)}")


if __name__ == "__main__":
    main()

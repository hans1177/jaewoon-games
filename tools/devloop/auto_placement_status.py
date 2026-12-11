#!/usr/bin/env python3
"""자동 배치 현황판·오늘 만들 것·무료 원본 찾기 목록·안 쓰는 자산 (2026-11-28 오너 지시: 자동 채우기·배치·수정 모두 적용).

luau 없이 돈다(드롭박스 인입 단계에서 매번 실행):
  1) docs/auto_placement_needed.csv 의 등록 여부를 assets-registered.json 으로 다시 매긴다.
  2) 현황판(장면별 채움 %)·오늘 만들 것 상위 10개 → docs/assets/auto_fill_board.md
  3) 오늘 목록을 assets-wanted.auto.json 에 'auto-slot-…' 항목으로 쓴다(기존 장부 assets_wanted.py 가 seed 와 합쳐 읽음)
     → 기존 무료 원본(CC0) 자동 탐색이 같은 이름으로 찾는다. 찾으면 드롭박스·inbox 와 같은 등록 경로.
  4) 확실히 안 쓰는 등록 자산(동적 이름 규칙에도 안 걸리는 것) → docs/assets/unused_assets.md
사용: python3 tools/devloop/auto_placement_status.py
"""
import csv, datetime, glob, hashlib, json, os, re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GAME = os.path.join(REPO, "roblox-games", "mare-essentia")
CSV = os.path.join(GAME, "docs", "auto_placement_needed.csv")
SEED = os.path.join(GAME, "assets-wanted.auto.json")  # 기존 장부(seed)는 손대지 않고 자동 항목만 따로 둔다
BOARD = os.path.join(GAME, "docs", "assets", "auto_fill_board.md")
UNUSED = os.path.join(GAME, "docs", "assets", "unused_assets.md")

MAJOR_PORTS = {"london", "lisbon", "amsterdam", "seville", "venice", "istanbul", "alexandria", "goa", "calicut",
               "malacca", "canton", "nagasaki", "havana", "cape_town", "zanzibar", "batavia", "manila", "boston"}
# 파일명: tools/devloop/auto_placement_status.py
# 장면·슬롯별 우선순위(높을수록 먼저). 많이 보이고 한 번에 넓게 바뀌는 것부터.
def priority(row):
    scene, name = row["scene"], row["name"]
    port = name.split("_", 1)[0] if scene == "항구" else ""
    if scene == "해전":
        return 110 if name.endswith("_far") else 70
    if scene == "항구":
        major = 25 if any(name.startswith(p + "_") for p in MAJOR_PORTS) else 0
        if "_landmark_full" in name: return 80 + major
        if "_landmark_base" in name: return 55 + major
        if re.search(r"_house_[123]$", name): return 60 + major
        if name.endswith("_street_lamp"): return 50 + major
        if name.endswith(("_bld_well", "_plaza_center", "_bld_market_stalls")): return 40 + major
        if "_workshop_" in name or "_stall_" in name: return 20 + major
        return 30 + major
    if scene == "백과 실물":
        return 65
    if scene == "지상 탐험":
        return 35
    if scene == "항해":
        return 10
    return 0


# 공용 배치와 원본 수급은 실제 게임 문화권 표 및 등록번호를 함께 사용한다.
def town_reuse_targets(game, registry):
    shared = os.path.join(game, "src", "ReplicatedStorage", "Shared")
    try:
        with open(os.path.join(shared, "PortCultures.luau"), encoding="utf-8") as handle:
            source = handle.read()
        with open(os.path.join(shared, "AssetIds.luau"), encoding="utf-8") as handle:
            ids = dict(re.findall(r'\["([^"]+)"\]\s*=\s*([1-9][0-9]*)\s*,', handle.read()))
    except OSError:
        return {}
    region = re.search(r"local REGION = \{(.*?)\n\}", source, re.S)
    overrides = re.search(r"for key, list in \{(.*?)\n\} do", source, re.S)
    donors = re.search(r"local TOWN_REUSE_PORTS = \{([^}]+)\}", source)
    slots = re.search(r"local TOWN_REUSE_SLOTS = \{([^}]+)\}", source)
    if not all((region, overrides, donors, slots)):
        return {}
    regions = dict(re.findall(r'([a-z0-9_]+)\s*=\s*"([a-z0-9_]+)"', region[1]))
    for culture, ports in re.findall(r"([a-z0-9_]+)\s*=\s*\{([^}]+)\}", overrides[1]):
        for port in re.findall(r'"([a-z0-9_]+)"', ports):
            regions[port] = culture
    donor_ports = dict(re.findall(r'([a-z0-9_]+)\s*=\s*"([a-z0-9_]+)"', donors[1]))
    roles = re.findall(r"([a-z0-9_]+)\s*=\s*true", slots[1])
    result = {}
    for port, culture in regions.items():
        for slot in roles:
            key = "Town/" + port + "_" + slot
            common = "Town/" + culture + "_" + slot
            donor = donor_ports.get(culture)
            candidates = [common]
            if donor and regions.get(donor) == culture:
                candidates.append("Town/" + donor + "_" + slot)
            for candidate in candidates:
                record = registry.get(candidate, {})
                if (candidate != key and record.get("assetType") == "Model"
                        and record.get("license") == "CC0-1.0"
                        and record.get("usePermissionGranted") is True
                        and ids.get(candidate) == str(record.get("assetId") or "")):
                    result[key] = candidate
                    break
    return result


def main():
    reg = json.load(open(os.path.join(GAME, "assets-registered.json"), encoding="utf-8"))["assets"]
    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    for r in rows:
        r["status"] = "등록됨" if f'{r["group"]}/{r["name"]}' in reg else "없음"
    with open(CSV, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)

    # 기존 CSV는 전용 등록 여부를 뜻하는 호환 장부로 유지한다.
    # 현황판과 수급 목록은 실제 코드의 공용 대체 규칙을 별도로 대조한다.
    # 등록번호와 권한은 정적 증거이며 실제 Studio 배치 성공을 뜻하지 않는다.
    ready = {key for key, item in reg.items()
             if re.fullmatch(r"[1-9][0-9]*", str(item.get("assetId", "")))
             and item.get("usePermissionGranted") is True
             and item.get("assetType") == "Model"}
    # 등록된 동일 종은 재수급하지 않는다. 연결·검수 완료로 판단하지 않는다.
    acquired_discovery = set()
    for key in ready:
        if not re.fullmatch(r"Animals/[a-zA-Z0-9_-]+", key):
            continue
        item = reg[key]
        digest = item.get("sourceSha256", "")
        if item.get("license") != "CC0-1.0" or not re.fullmatch(r"[a-f0-9]{64}", str(digest)):
            continue
        model = os.path.join(GAME, "assets", "animals", key.split("/", 1)[1] + ".glb")
        try:
            with open(model + ".license.json", encoding="utf-8") as handle:
                proof = json.load(handle)
            card = proof.get("discoveryCardId")
            if (not isinstance(card, str) or not re.fullmatch(r"(?:am|pac|zoo)_[a-z0-9_]+", card)
                    or proof.get("license") != "CC0-1.0" or proof.get("sourceSha256") != digest):
                continue
            with open(model, "rb") as handle:
                if hashlib.sha256(handle.read()).hexdigest() != digest:
                    continue
            acquired_discovery.add(card)
        except (OSError, ValueError, AttributeError, TypeError):
            continue

    shared_town = town_reuse_targets(GAME, reg)
    supply = {}
    for r in rows:
        key = f'{r["group"]}/{r["name"]}'
        targets = [key]
        if key not in reg:
            if r["scene"] == "항구" and r["group"] == "Town":
                if key in shared_town:
                    targets = [shared_town[key]]
                elif r["name"].endswith("_bld_well"):
                    targets = ["Town/village-well"]
                elif r["name"].endswith("_bld_mill"):
                    targets = ["Town/village-mill"]
                elif (r["name"].endswith("_bld_market_stalls") and
                      r["name"].removesuffix("_bld_market_stalls") not in MAJOR_PORTS):
                    targets = ["Town/stall-red", "Town/stall-green"]
            elif r["scene"] == "항해" and r["group"] == "Naval" and r["name"].startswith("voyage_"):
                targets = ["Naval/sea_" + r["name"][len("voyage_"):]]
        unresolved = []
        for target in targets:
            if target in ready:
                continue
            group, name = target.split("/", 1)
            if (target in reg or
                    (r["scene"] == "백과 실물" and group == "Animals" and name in acquired_discovery)):
                state = "권한·등록정보 확인"
            elif any(os.path.isfile(os.path.join(GAME, "assets", folder, name + ".glb"))
                     for folder in (group.lower(), os.path.join("inbox", group),
                                    os.path.join("inbox-hold", group))):
                state = "원본 있음·등록 대기"
            else:
                state = "원본 필요"
            unresolved.append((target, state))
        supply[key] = (targets, unresolved)

    scenes = ["항구", "지상 탐험", "해전", "항해", "백과 실물"]
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    md = ["# 자동 채우기 현황판", "", f"갱신: {now} · 원본: `docs/auto_placement_needed.csv` (드롭박스 인입 때마다 자동 갱신)", "",
          "> 배치 슬롯 수와 실제 수급할 고유 자산 수는 별개다. 공용 재사용은 기존 코드의 확인된 대체 경로만 집계하며 Studio 실배치는 미검증이다. 동일 종 등록 원본의 연결·검수 대기는 권한·등록정보 확인에 포함하며 재수급하지 않는다.", "",
          "| 장면 | 배치 슬롯 | 전용 등록·권한 | 공용 재사용 가능 | 등록 대기 | 권한·정보 확인 | 원본 필요 |",
          "|---|---:|---:|---:|---:|---:|---:|"]
    demand = {}
    for sc in scenes:
        sel = [r for r in rows if r["scene"] == sc and r["required"] == "필수"]
        direct = reuse = pending = permission = missing = 0
        for r in sel:
            key = f'{r["group"]}/{r["name"]}'
            targets, unresolved = supply[key]
            if not unresolved:
                if targets == [key]: direct += 1
                else: reuse += 1
            elif any(state == "원본 필요" for _, state in unresolved): missing += 1
            elif any(state == "권한·등록정보 확인" for _, state in unresolved): permission += 1
            else: pending += 1
            for target, state in unresolved:
                if target not in demand:
                    demand[target] = {"state": state, "rows": []}
                demand[target]["rows"].append(r)
        md.append(f"| {sc} | {len(sel)} | {direct} | {reuse} | {pending} | {permission} | {missing} |")
    md += ["", "## 실제 고유 자산 수급", "",
           "| 상태 | 고유 자산 수 |", "|---|---:|"]
    for state in ("원본 필요", "원본 있음·등록 대기", "권한·등록정보 확인"):
        md.append(f'| {state} | {sum(item["state"] == state for item in demand.values())} |')
    # 원본이 있는 항목은 다시 제작하지 않는다. 기존 등록·검수 경로의 책임은 그대로 둔다.
    # 공용 이름 하나가 여러 슬롯에 필요해도 수급 요청은 한 번만 생성한다.
    ranked = []
    for target, item in demand.items():
        if item["state"] != "원본 필요":
            continue
        consumers = item["rows"]
        r = dict(max(consumers, key=priority))
        group, name = target.split("/", 1)
        r.update(group=group, name=name, file=target + ".glb",
                 purpose=r["purpose"] + f" · 필요 슬롯 {len(consumers)}개")
        ranked.append(r)
    ranked.sort(key=lambda r: (-priority(r), r["group"], r["name"]))
    # 기존 장면별 처리 한도와 전체 10개 한도 유지.
    quota = {"항구": 4, "해전": 3, "백과 실물": 2, "지상 탐험": 1}
    todo = []
    for r in ranked:
        if quota.get(r["scene"], 0) > 0:
            todo.append(r); quota[r["scene"]] -= 1
        if len(todo) == 10: break
    for r in ranked:
        if len(todo) == 10: break
        if r not in todo: todo.append(r)
    todo.sort(key=lambda r: -priority(r))
    md += ["", "## 오늘 만들 것 (상위 10개)", "",
           "드롭박스 `/Vibe2Transfer/inbox/<그룹>/<파일>` 로 이 이름 그대로 올리면 자동 등록·배치된다. 양식은 각 지시서(`docs/READ_FIRST.md` 3-2절).", "",
           "| 순위 | 파일 | 장면 | 어디/무엇 | 용도 |", "|---|---|---|---|---|"]
    for i, r in enumerate(todo, 1):
        md.append(f'| {i} | `{r["file"]}` | {r["scene"]} | {r["owner"]} | {r["purpose"]} |')
    os.makedirs(os.path.dirname(BOARD), exist_ok=True)
    # 내용 변화 없는 정기 회차는 기존 갱신 시각과 파일 바이트를 보존한다.
    previous = []
    if os.path.isfile(BOARD):
        with open(BOARD, encoding="utf-8") as handle:
            previous = handle.read().splitlines()
    if not (len(previous) > 2 and previous[2].startswith("갱신: ") and
            previous[:2] == md[:2] and previous[3:] == md[3:]):
        with open(BOARD, "w", encoding="utf-8") as handle:
            handle.write("\n".join(md) + "\n")

    # 무료 원본 자동 탐색 장부와 맞추기(기존 형식 유지, auto-slot- 항목만 교체)
    seed = []
    for r in todo:
        seed.append({
            "id": "auto-slot-" + r["name"], "kind": r["group"], "purpose": f'{r["scene"]} 자동 배치 · {r["owner"]} · {r["purpose"]}',
            "status": "missing",
            "candidates": ["Quaternius (CC0)", "Kenney (CC0)", "Poly Pizza CC0 모델", "오너 드롭박스 업로드"],
            "inboxPath": f'assets/inbox/{r["group"]}/{r["name"]}.glb',
            "rule": "이름 그대로 등록하면 게임이 자동 배치. 다른 대상(종·건물)을 사칭하는 대체물 금지",
        })
    json.dump(seed, open(SEED, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    open(SEED, "a", encoding="utf-8").write("\n")

    # 확실히 안 쓰는 등록 자산: 코드 문자열에도, 동적 이름 규칙 그룹에도 없는 것
    src = ""
    for p in glob.glob(os.path.join(GAME, "src", "**", "*.luau"), recursive=True):
        if not p.endswith("AssetIds.luau"):
            src += open(p, encoding="utf-8").read()
    dynamic_groups = {"Animals", "CardArt", "Cargo", "Goods", "Menu", "Naval", "People", "Portraits", "Relics", "Terrain", "Town"}
    unused = sorted(k for k in reg if k.split("/", 1)[0] not in dynamic_groups and k.split("/", 1)[-1] not in src)
    open(UNUSED, "w", encoding="utf-8").write(
        "# 안 쓰는 것으로 보이는 등록 자산\n\n> 자동 생성. 코드 어디에도 이름이 없고 이름 규칙 자동 배치 그룹도 아닌 것. **지우기 전에 오너 확인.**\n\n"
        + "\n".join(f"- `{k}`" for k in unused) + f"\n\n총 {len(unused)}개\n")
    print("AUTO_FILL", {sc: sum(1 for r in rows if r["scene"] == sc and r["status"] == "등록됨") for sc in scenes}, "todo", len(todo), "unused", len(unused))


if __name__ == "__main__":
    main()

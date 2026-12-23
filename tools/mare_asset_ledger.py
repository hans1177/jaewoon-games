#!/usr/bin/env python3
"""마레 에센티아 자산 장부(AI 없음): 등록 자산을 분류·번호 매기고, 실제 사용 여부와 재등록 대상을 정리한다.

2026-12-22 오너 "계정 바꿨으니 기존 자산 제대로 정리, 사용하는 자산만 다시 제대로 등록, 자산 번호·장부 자산분류 제대로".
입력: assets-registered.json(등록 원장), src/**/*.luau(실제 참조), Ports.luau(항구 id).
출력: asset-ledger.json(자산별 한 줄) + docs/ASSET_LEDGER.md(분류별 요약). 게임 코드·등록 원장은 바꾸지 않는다.

자산마다:
  ledgerNo   분류코드-일련번호(예: TWN-STL-0012). 같은 분류 안에서 키 이름순 → 자산이 늘어도 기존 번호는 유지(기존 장부를 읽어 이어 붙임).
  group/category/categoryName  대분류(등록 그룹)·중분류(쓰임새)
  used, evidence   static(코드에 키 그대로) / name(이름 조각 언급) / port(항구·문화권 조합) / card(카드 id) / none
  action    CHECK_RUNTIME(그룹 이름만으로 동적 조회 → Studio 실행 조회 기록으로 확정, 그 전엔 유지)
            REUPLOAD(사용·원본 있음·재배포 가능) / KEEP_PUBLIC(로블록스 공개 원본) / RETIRE(미사용) / MISSING_SOURCE
  oldAssetId, newAssetId(재등록 후 채움), source, sha256, license

  python3 tools/mare_asset_ledger.py
"""
import glob
import json
import os
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "roblox-games" / "mare-essentia"
OUT = GAME / "asset-ledger.json"
DOC = GAME / "docs" / "ASSET_LEDGER.md"
GROUPS = ("west", "south", "levant", "tropical", "eastasia", "japan")
REDISTRIBUTABLE = {"PROJECT_ORIGINAL_ART", "CC0-1.0", "CC-BY-3.0", "CC-BY-4.0", "PUBLIC-DOMAIN"}
PUBLIC_PLATFORM = {"ROBLOX_PLATFORM_TEMPLATE"}

# 대분류 코드 + 중분류 규칙(위에서부터 처음 맞는 것)
GROUP_CODE = {"CardArt": "CRD", "Town": "TWN", "Naval": "NAV", "People": "PPL", "Terrain": "TER", "Portraits": "POR",
              "Cargo": "CGO", "Goods": "GDS", "Animals": "ANI", "Menu": "MNU", "Relics": "REL", "Castle": "CAS",
              "Monsters": "MON", "Interior": "INT", "Materials": "MAT"}
RULES = {
    "CardArt": [("EVT", "이벤트 카드", r"^event_"), ("UI", "UI 장식", r"^ui_"), ("BOX", "상자·보상", r"^item_box_"),
                ("LDR", "인물 카드", r"^leader_"), ("ZOO", "동물 도감", r"^zoo_"), ("REG", "지역 카드", r"^[a-z]{2}_\d+$"),
                ("ETC", "기타 카드", r"")],
    "Town": [("STL", "가판대", r"_stall_"), ("LMP", "가로등", r"_street_lamp$"), ("PLZ", "광장", r"_plaza_center$"),
             ("LMK", "랜드마크", r"_landmark_"), ("CUL", "문화권 건물", r"^(%s)_(house|bld|workshop)_" % "|".join(GROUPS)),
             ("BLD", "항구 건물", r"_(house|bld|workshop)_"), ("KEN", "공용 소품(Kenney 등)", r"^(kenney_|[a-z]+-)"),
             ("PRP", "마을 소품", r"")],
    "People": [("RIG", "골격·기본 몸", r"rig|body"), ("HAT", "모자·머리장식", r"hat|cap|helm|turban|bonnet|kofia|gele"),
               ("HAR", "헤어", r"hair"), ("CLO", "의상", r"shirt|pants|coat|robe|dress|garment|kimono|cloth|shoes|boot"),
               ("ACC", "장신구", r"")],
    "Terrain": [("TRE", "나무·식생", r"tree|veg_|palm|pine|birch|bamboo|willow"), ("RCK", "바위", r"rock|stone"),
                ("CLF", "절벽·언덕", r"cliff|hill|mountain"), ("FLD", "필드 원경", r"^field_"), ("ETC", "기타 지형", r"")],
    "Animals": [("VIB", "바이브 생성 동물", r"^(zoo|am|pac)_"), ("FRM", "가축·기타 동물", r"")],
    "Monsters": [("PRD", "포식자", r"^pred_"), ("INS", "거대 곤충", r"^insect_"), ("BOS", "보스", r"^boss_"), ("ETC", "기타 몹", r"")],
}


def registry():
    data = json.loads((GAME / "assets-registered.json").read_text())
    return data.get("assets", data)


def category(group, name):
    for code, label, pat in RULES.get(group, []):
        if re.search(pat, name):
            return code, label
    return "GEN", "일반"


def usage(reg):
    kinds = sorted({k.split("/")[0] for k in reg})
    files = [f for f in glob.glob(str(GAME / "src" / "**" / "*.luau"), recursive=True) if not f.endswith("AssetIds.luau")]
    text = "\n".join("\n".join(l for l in open(f, encoding="utf-8").read().splitlines() if not l.lstrip().startswith("--"))
                     for f in files)
    static = {k for k in re.findall(r'["\']((?:%s)/[\w.-]+)["\']' % "|".join(kinds), text) if k in reg}
    names = set(re.findall(r'["\']([A-Za-z0-9_.-]{3,})["\']', text))
    ports = set(re.findall(r'\bid\s*=\s*"([a-z_]+)",\s*name\s*=\s*"[^"]+",\s*country\s*=',
                           (GAME / "src/ReplicatedStorage/Shared/Ports.luau").read_text(encoding="utf-8")))
    cards = set(re.findall(r'\bid\s*=\s*"([a-z0-9_]+)"', text))
    # 동적 조합 참조: "Group/접두사" .. 변수. 접두사가 구체적이면 그 접두사로 시작하는 키는 사용 후보,
    # 그룹 이름만 있는 "Group/" .. 변수 는 정적으로 판단 불가 → 그 그룹의 나머지는 CHECK_RUNTIME(실행 중 조회 기록으로 확정).
    dyn = set(re.findall(r'["\']((?:%s)/[\w.-]*)["\']\s*\.\.' % "|".join(kinds), text))
    if re.search(r'"field_"\s*\.\.', text):
        dyn.add("Terrain/field_")
    specific = {d for d in dyn if not d.endswith("/")}
    rootdyn = {d[:-1] for d in dyn if d.endswith("/")}
    ev = {}
    for k in reg:
        group, name = k.split("/", 1)
        stem = re.sub(r"_r[2-9]$", "", name)   # 개정판은 원본 이름으로 판단
        if k in static:
            ev[k] = "static"
        elif name in names or stem in names:
            ev[k] = "name"
        elif group == "Town" and stem.split("_")[0] in ports | set(GROUPS):
            ev[k] = "port"
        elif group == "CardArt" and stem in cards:
            ev[k] = "card"
        elif any(k.startswith(d) for d in specific):
            ev[k] = "prefix"
        elif group in rootdyn:
            ev[k] = "dynamic"
        else:
            ev[k] = "none"
    return ev, len(ports)


def main():
    reg = registry()
    ev, nports = usage(reg)
    old = {}
    if OUT.exists():
        try:
            old = {r["key"]: r for r in json.loads(OUT.read_text()).get("assets", [])}
        except ValueError:
            old = {}
    rows, seq = [], defaultdict(int)
    for r in old.values():   # 기존 번호 유지: 분류별 최대 일련번호부터 이어 붙인다
        m = re.match(r"^([A-Z]+-[A-Z]+)-(\d+)$", r.get("ledgerNo", ""))
        if m:
            seq[m.group(1)] = max(seq[m.group(1)], int(m.group(2)))
    for key in sorted(reg):
        rec = reg[key]
        group, name = key.split("/", 1)
        code, label = category(group, name)
        prefix = f"{GROUP_CODE.get(group, group[:3].upper())}-{code}"
        prev = old.get(key, {})
        if prev.get("ledgerNo", "").startswith(prefix + "-"):
            no = prev["ledgerNo"]
        else:
            seq[prefix] += 1
            no = f"{prefix}-{seq[prefix]:04d}"
        src = rec.get("source", "")
        exists = bool(src) and (ROOT / src).exists()
        lic = rec.get("license", "?")
        used = ev[key] != "none"
        action = ("CHECK_RUNTIME" if ev[key] == "dynamic" else "RETIRE" if not used else "KEEP_PUBLIC" if lic in PUBLIC_PLATFORM
                  else "REUPLOAD" if exists and lic in REDISTRIBUTABLE else "MISSING_SOURCE" if not exists else "REVIEW_LICENSE")
        rows.append({"ledgerNo": no, "key": key, "group": group, "category": code, "categoryName": label,
                     "used": used, "evidence": ev[key], "action": action, "assetType": rec.get("assetType"),
                     "oldAssetId": str(rec.get("assetId", "")), "newAssetId": prev.get("newAssetId"),
                     "source": src, "sha256": rec.get("sourceSha256"), "license": lic})
    summary = {"total": len(rows), "used": sum(r["used"] for r in rows), "ports": nports,
               "actions": dict(Counter(r["action"] for r in rows)), "evidence": dict(Counter(r["evidence"] for r in rows))}
    OUT.write_text(json.dumps({"schema": 1, "tool": "tools/mare_asset_ledger.py", "summary": summary, "assets": rows},
                              ensure_ascii=False, indent=1) + "\n")
    # 요약 문서
    by = defaultdict(Counter)
    for r in rows:
        by[(r["group"], r["category"], r["categoryName"], r["ledgerNo"].rsplit("-", 1)[0])][r["action"]] += 1
    lines = ["# 자산 장부 요약 (자동 생성: tools/mare_asset_ledger.py)", "",
             f"- 등록 {summary['total']}개 · 사용 {summary['used']}개 · 항구 {nports}곳",
             "- 처리: " + ", ".join(f"{k} {v}" for k, v in sorted(summary["actions"].items())),
             "- 사용 근거: " + ", ".join(f"{k} {v}" for k, v in sorted(summary["evidence"].items())), "",
             "| 장부번호 | 대분류 | 중분류 | 재등록 | 실행확인 필요 | 공개유지 | 정리(미사용) | 원본없음/검토 |",
             "|---|---|---|---|---|---|---|---|"]
    for (g, c, label, pre), cnt in sorted(by.items()):
        lines.append(f"| {pre}-#### | {g} | {label} | {cnt['REUPLOAD']} | {cnt['CHECK_RUNTIME']} | {cnt['KEEP_PUBLIC']} | {cnt['RETIRE']} | "
                     f"{cnt['MISSING_SOURCE'] + cnt['REVIEW_LICENSE']} |")
    lines += ["", "- 장부번호는 한 번 정해지면 바뀌지 않는다(새 자산은 분류 끝에 이어 붙음).",
              "- RETIRE는 등록 목록에서만 빼고 원본 파일은 보관한다. 다시 쓰면 같은 장부번호로 재등록.",
              "- 재등록 뒤 newAssetId가 채워지고, oldAssetId는 되돌리기용으로 남긴다."]
    DOC.write_text("\n".join(lines) + "\n")
    print("MARE_ASSET_LEDGER=" + json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    sys.exit(main())

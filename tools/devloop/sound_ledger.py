#!/usr/bin/env python3
# 파일명: tools/devloop/sound_ledger.py
"""정적 음향 참조·제작 원본 지시·등록 영수증 대조. 실제 재생 검증과는 별개다."""
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "roblox-games/mare-essentia"
NAME = r"(?:sfx|music|amb|voice)_[a-z0-9_]+"


def audit_audio(game_root=GAME, required=()):
    """누락 원본과 등록/권한 복구를 구분해 중복 제작을 막는다."""
    game_root = Path(game_root)
    src = game_root / "src"
    ids_path = src / "ReplicatedStorage/Shared/AudioIds.luau"
    ids_src = ids_path.read_text(encoding="utf-8")
    registered = {a or b: c for a, b, c in re.findall(
        rf'^\s*(?:\["({NAME})"\]|({NAME}))\s*=\s*"rbxassetid://([1-9][0-9]*)"',
        ids_src, re.M
    )}
    manifest = json.loads((game_root / "audio/manifest.json").read_text(encoding="utf-8"))
    tracks = manifest["tracks"]
    names = {row["name"] for row in tracks}
    if len(names) != len(tracks):
        raise ValueError("AUDIO_MANIFEST_DUPLICATE_NAME")
    receipts = json.loads((game_root / "audio/uploaded.json").read_text(encoding="utf-8"))
    universe = str(json.loads((game_root / "experience-target.json").read_text(encoding="utf-8"))["universeId"])
    used = {}
    for p in sorted(src.rglob("*.luau")):
        if p == ids_path:
            continue
        for i, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith("--"):
                continue
            for name in re.findall(rf'["\x27]({NAME})["\x27]', line):
                used.setdefault(name, f"{p.relative_to(game_root)}:{i}")
    dynamic = {n for n in used if n.endswith("_")}
    required = set(required)
    if any(not re.fullmatch(NAME, n) or n.endswith("_") for n in required):
        raise ValueError("AUDIO_REQUIRED_NAME_INVALID")
    rows = {}
    for name in sorted((set(used) - dynamic) | required | names | set(registered)):
        receipt = receipts.get(name) or {}
        asset = registered.get(name)
        # 원본 지시가 존재해도 실제 파일/재생이 검증됐다는 뜻은 아니다.
        if name not in names and not asset and not receipt:
            state = "SOURCE_REQUIRED"
        elif name not in names:
            state = "MANIFEST_REPAIR_REQUIRED"
        elif not asset:
            state = "REGISTRATION_OR_BINDING_REQUIRED"
        elif (receipt.get("granted") is not True
              or str(receipt.get("grantedUniverseId", "")) != universe
              or str(receipt.get("assetId", "")) != asset
              or not re.fullmatch(r"[a-f0-9]{64}", str(receipt.get("sha256", "")))):
            state = "RECEIPT_OR_PERMISSION_REPAIR_REQUIRED"
        else:
            state = "REGISTERED_RECEIPT_MATCH_RUNTIME_PENDING"
        rows[name] = {"state": state, "staticReference": used.get(name),
                      "explicitDemand": name in required}
    return {"scope": "STATIC_AUDIO_DEMAND_NOT_RUNTIME_PLAYBACK", "nativeRuntimeVerified": False,
            "registeredCount": len(registered), "literalReferenceCount": len(set(used) - dynamic),
            "dynamicPrefixes": sorted(dynamic), "rows": rows,
            "missingReferences": sorted(n for n in set(used) - dynamic if n not in registered),
            "unusedCandidates": sorted(n for n in registered if n not in used
                                       and not any(n.startswith(prefix) for prefix in dynamic))}


def main(argv):
    report = audit_audio()
    missing = report["missingReferences"]
    unused = report["unusedCandidates"]
    rows = report["rows"]
    print(f"소리 장부: 등록 {report['registeredCount']} · 코드에서 부름 {report['literalReferenceCount']} · 등록 안 됐는데 부름 {len(missing)} · 안 쓰는 등록 후보 {len(unused)}")
    for name in missing[:30]:
        print(f"  미등록: {name} ({rows[name]['state']}, {rows[name]['staticReference']})")
    if "--md" in argv:
        with open(argv[argv.index("--md") + 1], "w", encoding="utf-8") as f:
            f.write("# 소리 장부 (실제 재생 미검증)\n\n## 등록 안 됐는데 부름\n"
                    + "\n".join(f"- {n} [{rows[n]['state']}] ({rows[n]['staticReference']})" for n in missing)
                    + "\n\n## 안 쓰는 등록 후보\n" + "\n".join(f"- {n}" for n in unused) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

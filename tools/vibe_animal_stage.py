"""Stage generator output as held project originals for the existing animal visual-review route.

For each species whose report has no problems and that has no file, registry row or manifest entry yet, copies
<out>/<id>.glb into assets/inbox-hold/Animals/ with the receipt the existing held-original intake expects
(owner-directed-original-production, OWNER_AUTHORIZED_PUBLIC_REVIEW, HOLD_VISUAL_FIT_QA) and records the exact
hash in assets/inbox-hold/Animals/vibe-animal-manifest.json (owner directive 2026-12-21: no-human automation).
Visual review, registration and AssetIds still go through tools/mare-essentia-upload-assets.mjs.

  python3 tools/vibe_animal_stage.py <out-dir> [run-id] [commit]   -> prints the staged ids
"""
import hashlib
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vibe_material_audit import color_loss  # noqa: E402
import vibe_revision_loop as vibe_revision  # noqa: E402  (제작기 버전·튜닝 지문 기록만; 동물 교체는 기존 시각 검토 경로)

GAME = Path("roblox-games/mare-essentia")
HOLD = GAME / "assets" / "inbox-hold" / "Animals"
NAMES = {"zoo_dolphin": "Delphinus/Tursiops (dolphin)", "zoo_tuna": "Thunnus thynnus (Atlantic bluefin tuna)",
         "zoo_whale": "Megaptera novaeangliae (humpback whale)", "zoo_dugong": "Dugong dugon (dugong)",
         "zoo_stingray": "Dasyatis pastinaca (common stingray)", "zoo_gannet": "Morus bassanus (northern gannet)",
         "zoo_gull": "Larus argentatus (European herring gull)", "am_bald_eagle": "Haliaeetus leucocephalus (bald eagle)",
         "zoo_lobster": "Homarus gammarus (European lobster)", "zoo_oyster": "Ostrea edulis (European flat oyster)",
         "zoo_giant_panda": "Ailuropoda melanoleuca (giant panda)", "zoo_beaver": "Castor fiber (Eurasian beaver)",
         "am_cod_grand": "Gadus morhua (Atlantic cod, Grand Banks)",
         "am_piranha": "Pygocentrus nattereri (red-bellied piranha)",
         "pac_great_barrier_fish": "Scarus ghobban (blue-barred parrotfish)",
         "zoo_koi": "Cyprinus rubrofuscus (koi carp)",
         "pac_humpback": "Megaptera novaeangliae (humpback whale, Pacific)",
         "zoo_blue_whale": "Balaenoptera musculus (blue whale)",
         "zoo_manta": "Mobula birostris (giant oceanic manta ray)",
         "zoo_skate": "Raja clavata (thornback skate)",
         "zoo_manatee": "Trichechus senegalensis (West African manatee)",
         "am_manatee_carib": "Trichechus manatus (West Indian manatee)",
         "zoo_seal": "Phoca vitulina (harbour seal)",
         "zoo_sea_lion": "Zalophus californianus (California sea lion)"}


def main():
    out = Path(sys.argv[1])
    run = sys.argv[2] if len(sys.argv) > 2 else "local"
    head = sys.argv[3] if len(sys.argv) > 3 else ""
    registry = json.loads((GAME / "assets-registered.json").read_text())
    registry = registry.get("assets", registry)
    mpath = HOLD / "vibe-animal-manifest.json"
    manifest = json.loads(mpath.read_text()) if mpath.exists() else {"generator": "tools/vibe_animal.py", "files": []}
    have = {row["file"] for row in manifest["files"]}
    # an owner-listed exact hash means another original already holds that card: never compete with it
    doc = (GAME / "docs" / "ASSET_MANAGEMENT.md").read_text(encoding="utf-8")
    owner_keys = set(re.findall(r"(?m)^- `(Animals/[a-z0-9_-]+)` `[0-9a-f]{64}`", doc))
    staged = []
    for report_path in sorted(out.glob("*.json")):
        r = json.loads(report_path.read_text())
        sid = r.get("species")
        if not isinstance(sid, str) or sid.startswith(("pred_", "insect_")):
            continue  # Monsters use the private review handoff, never Animals public staging.
        ident = NAMES.get(sid) or r.get("scientific")   # 새 종은 생성기 보고서의 학명을 쓴다
        if not sid or r.get("problems") or not ident:
            continue
        name = sid + ".glb"
        key = "Animals/" + sid
        if (name in have or key in registry or key in owner_keys or any((GAME / "assets" / d / f).exists() for f in (name, name + ".license.json")
                                                   for d in ("animals", "inbox/Animals", "inbox-hold/Animals"))):
            continue
        data = (out / name).read_bytes()
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        proof = {
            "source": "owner-directed-original-production", "author": "Mare Essentia project original (vibe animal generator)",
            "license": "PROJECT_ORIGINAL_ART", "targetAssetKey": key, "scientificIdentity": ident,
            "ownerDirective": "2026-12-14", "generatorDirective": "2026-12-21-vibe-animal-generator",
            "publicReviewOwnerDirective": "2026-12-20", "intakeMode": "OWNER_AUTHORIZED_PUBLIC_REVIEW",
            "projectOriginal": True, "derived": False, "commercialUseAllowed": True, "redistributionAllowed": True,
            "externalInputs": [], "tool": "tools/vibe_animal.py (Blender 4.2 LTS, procedural)", "date": "2026-12-21",
            "generatorCommit": head, "workflowRun": run, "sourceScript": "tools/vibe_animal.py",
            "generatorVersion": vibe_revision.version_of("tools/vibe_animal.py"),
            "tuneHash": vibe_revision.tune_hash("tools/vibe_animal.py", sid),
            "sourceSha256": sha, "sha256": sha, "sourceGitBlobSha1": blob, "bytes": len(data),
            "triangles": r["triangles"], "rigBones": r["bones"], "animations": r["clips"],
            "registrationStatus": "HOLD_VISUAL_FIT_QA", "registrationApproved": False,
            "automatedQa": {"result": "PASS", "triangles": r["triangles"], "bones": r["bones"], "clips": r["clips"],
                            "fullyMapped": r.get("fullyMapped"), "unweightedVertices": r.get("unweightedVertices")},
        }
        # [재질 색 손실 검사] Roblox 수입이 버리는 색(배율만·흰 텍스처×배율)이 있으면 등록하지 않는다.
        loss = color_loss(data)
        if loss:
            print('VIBE_MATERIAL_GATE_FAIL', name, len(loss), file=sys.stderr)
            continue
        HOLD.mkdir(parents=True, exist_ok=True)
        (HOLD / name).write_bytes(data)
        (HOLD / (name + ".license.json")).write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
        manifest["files"].append({"file": name, "sha256": sha, "gitBlobSha1": blob, "bytes": len(data), "qa": "PASS",
                                  "source": "vibe-animal-generator", "ownerDirective": "2026-12-21-vibe-animal-generator",
                                  "triangles": r["triangles"], "bones": r["bones"], "workflowRun": run})
        staged.append(sid)
    if staged:
        mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")
    print(" ".join(staged))


main()

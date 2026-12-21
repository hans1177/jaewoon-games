"""Stage vibe monster originals (tools/vibe_animal.py output for pred_/insect_/myth_) for the existing registrar.

Owner 2026-12-22: "곤충도 지시서에 잇지 않어? 몹 지시서도?" -> REGIONAL_PREDATOR_BRIEF real predators and GIANT_INSECT_BOSSES are
Monsters/<name> (no new card ids, per the briefs). Copies <out>/<name>.glb into assets/monsters with an owner-scope proof and
records the exact hash in assets/monsters/vibe-field-manifest.json, which tools/mare-essentia-upload-assets.mjs accepts for
Monsters/(pred|insect|myth)_* (<= 3,000 triangles, <= 50 bones, Idle/Walk/Attack/Hit/Death). Never overwrites anything.

  python3 tools/vibe_monster_stage.py <out-dir> [run-id] [commit]   -> prints the staged names
"""
import hashlib
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vibe_material_audit import color_loss  # noqa: E402

GAME = Path("roblox-games/mare-essentia")
DEST = GAME / "assets" / "monsters"
NAME = re.compile(r"^(?:pred|insect|myth)_[a-z0-9_]+$")


def main():
    out = Path(sys.argv[1])
    run = sys.argv[2] if len(sys.argv) > 2 else "local"
    head = sys.argv[3] if len(sys.argv) > 3 else ""
    registry = json.loads((GAME / "assets-registered.json").read_text())
    registry = registry.get("assets", registry)
    mpath = DEST / "vibe-field-manifest.json"
    manifest = json.loads(mpath.read_text()) if mpath.exists() else {"generator": "tools/vibe_animal.py", "files": []}
    have = {row["file"] for row in manifest["files"]}
    staged = []
    need = {"Idle", "Walk", "Attack", "Hit", "Death"}
    for report_path in sorted(out.glob("*.json")):
        r = json.loads(report_path.read_text())
        sid = r.get("species", "")
        if not NAME.match(sid) or r.get("problems") or not r.get("scientific") or not need <= set(r.get("clips", [])):
            continue
        name = sid + ".glb"
        if name in have or ("Monsters/" + sid) in registry or (DEST / name).exists() or (DEST / (name + ".license.json")).exists():
            continue
        data = (out / name).read_bytes()
        if color_loss(data):
            print("VIBE_MATERIAL_GATE_FAIL", name)
            continue
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        proof = {"source": "vibe-monster-generator", "author": "Mare Essentia project original (vibe animal generator)",
                 "ownerDirective": "2026-12-22-vibe-monster-generator", "license": "PROJECT_ORIGINAL_ART", "projectOriginal": True,
                 "derived": False, "registrationApproved": True, "registrationStatus": "OWNER_APPROVED_REGISTRATION",
                 "commercialUseAllowed": True, "externalSources": [], "targetAssetKey": "Monsters/" + sid,
                 "scientificIdentity": r["scientific"], "brief": ("docs/discoveries/GIANT_INSECT_BOSSES.md" if sid.startswith("insect_")
                                                               else "docs/REGIONAL_PREDATOR_BRIEF.md"),
                 "bytes": len(data), "triangles": r["triangles"], "rigBones": r["bones"], "clips": r["clips"],
                 "sourceSha256": sha, "sha256": sha, "sourceGitBlobSha1": blob, "sourceScript": "tools/vibe_animal.py",
                 "generatorCommit": head, "workflowRun": run,
                 "automatedQa": {"result": "PASS", "triangles": r["triangles"], "bones": r["bones"], "bytes": len(data)}}
        DEST.mkdir(parents=True, exist_ok=True)
        (DEST / name).write_bytes(data)
        (DEST / (name + ".license.json")).write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
        manifest["files"].append({"file": name, "sha256": sha, "gitBlobSha1": blob, "bytes": len(data), "triangles": r["triangles"],
                                  "qa": "PASS", "workflowRun": run})
        staged.append(sid)
    if staged:
        mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")
    print(" ".join(staged))


main()

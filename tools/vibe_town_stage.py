"""Stage vibe town props (tools/vibe_town_prop.py output) for the existing registrar.

Copies <out>/<port>_street_lamp.glb into assets/town with an owner-scope receipt (owner directive 2026-12-21:
no-human automation) and records the exact hash in assets/town/vibe-field-manifest.json, which
tools/mare-essentia-upload-assets.mjs accepts for Town/<port>_street_lamp (<= 1,500 triangles, <= 2 MB).
Never overwrites an existing file, registry row or manifest entry.

  python3 tools/vibe_town_stage.py <out-dir> [run-id] [commit]   -> prints the staged asset names
"""
import hashlib
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vibe_material_audit import color_loss  # noqa: E402

GAME = Path("roblox-games/mare-essentia")
DEST = GAME / "assets" / "town"
BUILDING = lambda n: any(t in n for t in ("_house_", "_bld_", "_workshop_"))   # vibe_town_building.py 산출물
LANDMARK = lambda n: "_landmark_" in n                                          # vibe_town_landmark.py 산출물


def main():
    out = Path(sys.argv[1])
    run = sys.argv[2] if len(sys.argv) > 2 else "local"
    head = sys.argv[3] if len(sys.argv) > 3 else ""
    registry = json.loads((GAME / "assets-registered.json").read_text())
    registry = registry.get("assets", registry)
    mpath = DEST / "vibe-field-manifest.json"
    manifest = json.loads(mpath.read_text()) if mpath.exists() else {"generator": "tools/vibe_town_prop.py", "files": []}
    have = {row["file"] for row in manifest["files"]}
    staged = []
    for report_path in sorted(out.glob("*.json")):
        r = json.loads(report_path.read_text())
        if not str(r.get("asset", "")).startswith("Town/"):
            continue
        name = r["asset"].split("/")[1] + ".glb"
        if r.get("problems") or name in have or r["asset"] in registry or (DEST / name).exists() \
                or (DEST / (name + ".license.json")).exists() \
                or (GAME / "assets" / "inbox-hold" / "Town" / name).exists():
            continue
        data = (out / name).read_bytes()
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        proof = {"source": "vibe-town-prop-generator", "author": "Mare Essentia project original (vibe town generator)",
                 "ownerDirective": "2026-12-21-vibe-town-generator", "license": "PROJECT_ORIGINAL_ART",
                 "projectOriginal": True, "derived": False, "registrationStatus": "OWNER_APPROVED_REGISTRATION",
                 "commercialUseAllowed": True, "externalSources": [], "targetAssetKey": r["asset"],
                 "bytes": len(data), "triangles": r["triangles"], "sourceSha256": sha, "sha256": sha, "sourceGitBlobSha1": blob,
                 "sourceScript": ("tools/vibe_town_stall.py" if "_stall_" in name else "tools/vibe_town_plaza.py"
                                  if "_plaza_center" in name else "tools/vibe_town_landmark.py" if LANDMARK(name)
                                  else "tools/vibe_town_building.py" if BUILDING(name)
                                  else "tools/vibe_town_prop.py"), "generatorCommit": head, "workflowRun": run,
                 "params": {k: r[k] for k in ("port", "style", "height", "good", "kind", "archetype") if k in r},
                 "prompt": "docs/port_asset_prompts.csv (category=" + ("goods" if "_stall_" in name else "plaza" if "_plaza_center" in name
                                                                 else "landmark" if LANDMARK(name) else "building" if BUILDING(name)
                                                                 else "lamp") + ")",
                 "automatedQa": {"result": "PASS", "triangles": r["triangles"], "bytes": len(data)}}
        # [재질 색 손실 검사] Roblox 수입이 버리는 색(배율만·흰 텍스처×배율)이 있으면 등록하지 않는다.
        loss = color_loss(data)
        if loss:
            print('VIBE_MATERIAL_GATE_FAIL', name, len(loss))
            continue
        DEST.mkdir(parents=True, exist_ok=True)
        (DEST / name).write_bytes(data)
        (DEST / (name + ".license.json")).write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
        manifest["files"].append({"file": name, "sha256": sha, "gitBlobSha1": blob, "bytes": len(data),
                                  "triangles": r["triangles"], "qa": "PASS", "workflowRun": run})
        staged.append(name[:-4])
    if staged:
        mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")
    print(" ".join(staged))


main()

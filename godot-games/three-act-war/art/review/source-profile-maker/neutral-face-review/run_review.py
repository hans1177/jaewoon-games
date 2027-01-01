#!/usr/bin/env python3
"""Optional ordered review of the exact existing neutral shield face; never bake or approve."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import numpy
import scipy
import PIL

HERE = Path(__file__).resolve().parent
MAKER = HERE.parent
REPO = HERE.parents[5]
OWNER = REPO / "tools/review/three-act-war/source-owner-atlas"
sys.path.insert(0, str(MAKER))
from source_profile_maker import BusyOutput, bind_output, dump, exclusive_output, key, sha
sys.path.insert(0, str(MAKER / "source-fidelity"))
import run_cached_review as fidelity

PINNED_SUPPORT_PROFILE = "a5b1cc9b0dce7c00702ac343149571303a975bc44aad39b14d63993badefd300"
PRIOR_SUPPORT_RECEIPT = "886c3db66499fff5806356b70705ac1dfb693cd4d34f5695e25ce924ae096671"
HOLD = "HOLD_AMBIGUOUS_SIDE_CORRESPONDENCE_AND_FRONT_OWNERSHIP"
FILES = ("receipt.json",) + tuple(
    f"{v}-{s}.npz" for v in ("side_primary", "side_sensitivity")
    for s in ("support-audit", "raw-source-coordinates")
)

def support_receipt(folder, expected):
    paths = [folder / n for n in FILES]
    if folder.is_symlink() or set(p.name for p in folder.iterdir()) != set(FILES) or any(
        p.is_symlink() or not p.is_file() for p in paths
    ):
        raise ValueError("missing or unsafe source-support outputs")
    r = json.loads(paths[0].read_text())
    if any(r.get(k) != v for k, v in expected.items()) or r.get("status") != HOLD or (
        r.get("semantic_mask_status") != "UNVERIFIED_SIDE_CORRESPONDENCE_HOLD"
        or any(r.get(k) is not False for k in ("actual_blending_invoked", "base_atlas_modified",
            "visual_approval", "game_registration", "production_activation"))
    ):
        raise ValueError("unexpected support receipt or non-HOLD status")
    for v in ("side_primary", "side_sensitivity"):
        for s, field in (("support-audit", "bundle_sha256"), ("raw-source-coordinates", "coordinates_sha256")):
            if sha(folder / f"{v}-{s}.npz") != r["bundles"][v][field]:
                raise ValueError("source-support bundle hash mismatch")
    return r

def run(a):
    owner_profile = OWNER / "shield-neutral-support.profile.json"
    owner_tool = OWNER / "emit_support.py"
    fidelity_tool = MAKER / "source-fidelity/source_fidelity.py"
    if sha(owner_profile) != PINNED_SUPPORT_PROFILE:
        raise ValueError("exact neutral source profile changed")
    p = json.loads(owner_profile.read_text())
    inputs = {"source_sha256": a.source, "candidate_sha256": a.glb, "atlas_sha256": a.atlas,
        "xatlas_sha256": a.xat, "uvat_sha256": a.uvat, "geometry_loader_sha256": fidelity_tool}
    expected = {k: sha(v) for k, v in inputs.items()}
    if any(p[k] != v for k, v in expected.items()):
        raise ValueError("exact neutral source/model/UV input mismatch")
    expected.update(profile_sha256=sha(owner_profile), tool_sha256=sha(owner_tool))
    identity = {"schema": 1, "asset_id": "shield", "component": "neutral_face_review_pipeline", **expected}
    deps = {"python": sys.version.split()[0], "numpy": numpy.__version__, "scipy": scipy.__version__,
           "pillow": PIL.__version__}
    support_key = key({"stage": "source_owner_support", "inputs": expected, "dependencies": deps,
                       "adapter_sha256": sha(__file__), "helpers_sha256": sha(MAKER / "source_profile_maker.py")})
    out = a.out.resolve()
    if a.out.is_symlink():
        raise ValueError("symlink output not supported")
    with exclusive_output(out):
        manifest = out / "manifest.json"
        if manifest.is_symlink(): raise ValueError("symlink manifest not supported")
        prior = json.loads(manifest.read_text()) if manifest.exists() else {}
        bind_output(out, identity, prior)
        for sub in ("fidelity", "support"):
            if (out / sub).is_symlink(): raise ValueError("symlink stage directory not supported")
        # This calls the existing maker cache, preserving its independent stage lock/key.
        f = fidelity.execute(a.source, a.glb, MAKER / "source-fidelity/shield.profile.json", out / "fidelity")
        f_receipt = json.loads((out / "fidelity/receipt.json").read_text())
        support = out / "support"
        old = prior.get("stages", {}).get("source_owner_support", {})
        hit = False
        if old.get("cache_key") == support_key and set(old.get("files", {})) == set(FILES) and support.is_dir():
            try:
                r = support_receipt(support, expected)
                hit = all(sha(support / n) == old["files"][n] for n in FILES)
            except (ValueError, OSError, KeyError):
                hit = False
        if hit:
            stage = old
            notice = "CACHE_HIT"
        else:
            # An exact previously observed source-support result can be retained without re-running its audit.
            with tempfile.TemporaryDirectory(prefix=".support-stage-", dir=out) as tmp:
                work = Path(tmp) / "support"
                if a.retained_support:
                    retained = a.retained_support.resolve()
                    if a.retained_support.is_symlink() or sha(retained / "receipt.json") != PRIOR_SUPPORT_RECEIPT:
                        raise ValueError("retained support is not the exact observed receipt")
                    support_receipt(retained, expected)
                    shutil.copytree(retained, work)
                    notice = "RETAINED_EXACT_OBSERVED"
                else:
                    cmd = [sys.executable, "-B", str(owner_tool), "--source", str(a.source.resolve()),
                        "--glb", str(a.glb.resolve()), "--atlas", str(a.atlas.resolve()),
                        "--xat", str(a.xat.resolve()), "--uvat", str(a.uvat.resolve()),
                        "--fidelity-tool", str(fidelity_tool), "--profile", str(owner_profile),
                        "--out", str(work)]
                    subprocess.run(cmd, check=True, capture_output=True, timeout=120)
                    notice = "BUILT"
                r = support_receipt(work, expected)
                stage = {"cache_key": support_key, "state": HOLD,
                    "files": {n: sha(work / n) for n in FILES},
                    "origin": notice}
                support.mkdir(exist_ok=True)
                if any(p.name not in FILES or p.is_symlink() or not p.is_file() for p in support.iterdir()):
                    raise ValueError("unowned support stage output")
                for n in FILES:
                    os.replace(work / n, support / n)
        print("source_owner_support:", notice)
        # There is no independently reviewed semantic side/feature map in this profile.
        # Even apparent overlap cannot authorize the OpenCV path.
        result = {**identity, "dependencies": deps, "stages": {
            "source_view_fidelity": f["stages"]["source_view_fidelity"],
            "source_owner_support": stage,
            "opencv_seam_blend": {"state": "BLOCKED_HOLD", "executed": False,
                "reason": r["semantic_mask_status"]}},
            "geometry_diagnostics": {v: {"body_iou": x["body_nominal_threshold18"]["iou"]}
                for v, x in f_receipt["views"].items()},
            "source_support": {"uv_unique_valid": r["uv_unique_valid"],
                "skin_overlap_both_side_hypotheses": r["skin_overlap_both_side_hypotheses"],
                "side_primary": r["bundles"]["side_primary"]["counts"],
                "side_sensitivity": r["bundles"]["side_sensitivity"]["counts"]},
            "status": "REVIEW_ONLY_HOLD", "model_modified": False, "texture_modified": False,
            "visual_approval": False, "game_registration": False, "production_activation": False}
        if any(sha(v) != expected[k] for k, v in inputs.items()):
            raise ValueError("input changed during review")
        dump(manifest, result)
        print("opencv_seam_blend: BLOCKED_HOLD; no model, texture, registry or game write")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for n in ("source", "glb", "atlas", "xat", "uvat", "out"):
        parser.add_argument("--" + n, type=Path, required=True)
    parser.add_argument("--retained-support", type=Path, help="optional exact previously observed source-support folder")
    try:
        run(parser.parse_args())
    except BusyOutput as e:
        print(e, file=sys.stderr); return 75
    except (ValueError, OSError, KeyError, subprocess.SubprocessError) as e:
        print("HOLD:", e, file=sys.stderr); return 2
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Optional cached source-view diagnostic for exact, already-made shield GLBs.

Uses the existing maker's output lock, binding, hash keys and atomic manifest.
Never invokes model production, never approves or registers a candidate.
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy
import scipy
import PIL

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from source_profile_maker import BusyOutput, bind_output, dump, exclusive_output, key, sha

PROFILE_SHA256 = "33e2f05f9788cb833a3b950156e564fbbf9ad6082d51904315a203e77f3df9e1"
STAGE = "source_view_fidelity"
FILES = ("receipt.json",) + tuple(
    f"{view}-{part}-overlay.png"
    for view in ("front", "side", "rear")
    for part in ("body", "head-raw", "head-visible")
)

def receipt(path, expected):
    r = json.loads(path.read_text())
    if r.get("status") != "GEOMETRY_PROJECTION_DIAGNOSTIC_ONLY" or any(
        r.get(k) != v for k, v in expected.items()
    ) or set(r.get("views", {})) != {"front", "side", "rear"}:
        raise ValueError("exact diagnostic receipt mismatch")
    return r

def execute(source, candidate, profile, out):
    # Exact measured source/profile/candidate pins; no inferred substitute.
    source, candidate, profile, out = map(Path, (source, candidate, profile, out))
    profile_sha = sha(profile)
    if profile_sha != PROFILE_SHA256:
        raise ValueError("measured shield fidelity profile hash mismatch")
    p = json.loads(profile.read_text())
    source_sha, candidate_sha = sha(source), sha(candidate)
    if source_sha != p["source_sha256"] or candidate_sha not in p["candidate_sha256"]:
        raise ValueError("source or candidate not pinned in measured shield profile")
    tool = HERE / "source_fidelity.py"
    maker = HERE.parent / "source_profile_maker.py"
    expected = {"source_sha256": source_sha, "candidate_sha256": candidate_sha,
                "profile_sha256": profile_sha, "tool_sha256": sha(tool)}
    identity = {"schema": 1, "asset_id": "shield",
                "component": "source_view_fidelity_diagnostic",
                "source_sha256": source_sha, "candidate_sha256": candidate_sha,
                "profile_sha256": profile_sha}
    dependency = {"python": sys.version.split()[0], "numpy": numpy.__version__,
                  "scipy": scipy.__version__, "pillow": PIL.__version__}
    adapter = sha(__file__)
    helper = sha(maker)
    cache_key = key({"name": STAGE, "adapter": adapter,
                     "maker_helpers": helper, "inputs": expected, "dependencies": dependency})
    with exclusive_output(out):
        manifest = out / "manifest.json"
        if manifest.is_symlink():
            raise ValueError("symlink manifest not supported")
        prior = json.loads(manifest.read_text()) if manifest.exists() else {}
        bind_output(out, identity, prior)
        paths = [out / name for name in FILES]
        if any(path.is_symlink() for path in paths):
            raise ValueError("symlink diagnostic output not supported")
        old = prior.get("stages", {}).get(STAGE, {})
        exact = (old.get("state") == "GEOMETRY_PROJECTION_DIAGNOSTIC_ONLY"
                 and old.get("cache_key") == cache_key
                 and set(old.get("files", {})) == set(FILES)
                 and all(path.is_file() and sha(path) == old["files"][path.name] for path in paths))
        if exact:
            receipt(out / "receipt.json", expected)
            stage = old
            notice = "CACHE_HIT"
        else:
            with tempfile.TemporaryDirectory(prefix=".fidelity-stage-", dir=out) as tmp:
                work = Path(tmp) / "diagnostic"
                proc = subprocess.run(
                    [sys.executable, "-B", str(tool), "--source", str(source.resolve()),
                     "--glb", str(candidate.resolve()), "--profile", str(profile.resolve()),
                     "--out", str(work.resolve())],
                    capture_output=True, text=True, timeout=120,
                )
                if proc.returncode:
                    raise ValueError("source fidelity diagnostic rejected input: " + proc.stderr[-900:])
                if set(f.name for f in work.iterdir()) != set(FILES) or any(
                    not (work / name).is_file() or (work / name).is_symlink() for name in FILES
                ):
                    raise ValueError("missing or unsupported diagnostic outputs")
                receipt(work / "receipt.json", expected)
                stage = {"cache_key": cache_key, "state": "GEOMETRY_PROJECTION_DIAGNOSTIC_ONLY",
                         "files": {name: sha(work / name) for name in FILES}}
                # Manifest written last: interrupted publication cannot validate as a hit.
                for name in FILES:
                    os.replace(work / name, out / name)
            notice = "BUILT"
        result = {**identity, "adapter_sha256": adapter, "maker_helpers_sha256": helper,
                  "tool_sha256": expected["tool_sha256"], "dependencies": dependency,
                  "stages": {STAGE: stage}, "visual_approval": False,
                  "game_registration": False, "production_activation": False,
                  "hold_reason": "geometry projection only; no semantic, material, motion or visual approval"}
        dump(manifest, result)
        print(f"{STAGE}: {notice}")
        print("VISUAL_HOLD; no registry/game writes")
        return result

def main():
    a = argparse.ArgumentParser(description=__doc__)
    a.add_argument("--source", type=Path, required=True)
    a.add_argument("--glb", type=Path, required=True, help="existing explicitly pinned review model")
    a.add_argument("--profile", type=Path, default=HERE / "shield.profile.json")
    a.add_argument("--out", type=Path, required=True, help="separate diagnostic-only output directory")
    args = a.parse_args()
    try:
        execute(args.source, args.glb, args.profile, args.out)
    except BusyOutput as exc:
        print(str(exc), file=sys.stderr)
        return 75
    except (ValueError, OSError, subprocess.TimeoutExpired) as exc:
        print(str(exc), file=sys.stderr)
        return 2
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

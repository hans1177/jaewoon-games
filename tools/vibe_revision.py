#!/usr/bin/env python3
"""List optional local revision candidates for exact registered Vibe Town originals.

This tool is an inventory only: it never writes assets, changes a registry,
dispatches a job, grants rights, or decides that a revision may be registered.
Requires an explicit generator and a proposed version; does not invent a
version for older receipts without a recorded generator commit.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

GAME = Path(__file__).resolve().parents[1] / "roblox-games" / "mare-essentia"
GENERATORS = tuple(
    f"tools/vibe_town_{family}.py"
    for family in ("prop", "stall", "plaza", "building", "landmark")
)
STEM = re.compile(r"[a-z0-9_][a-z0-9_-]*")
REV = re.compile(r"(.+)_r([2-9])")
SHA256 = re.compile(r"[0-9a-f]{64}")
GIT_SHA = re.compile(r"[0-9a-f]{40}")
MAX_BYTES = 5_000_000


def exact_receipt(game, name, row, generator):
    path = game / "assets" / "town" / (name + ".glb")
    proof_path = path.with_suffix(".glb.license.json")
    if (not isinstance(row, dict) or row.get("assetType") != "Model"
            or row.get("usePermissionGranted") is not True
            or not re.fullmatch(r"[1-9][0-9]*", str(row.get("assetId", "")))
            or row.get("license") != "PROJECT_ORIGINAL_ART"
            or row.get("source") != f"roblox-games/mare-essentia/assets/town/{name}.glb"):
        return None
    try:
        if any(p.resolve() != p or not p.is_file() for p in (path, proof_path)):
            return None
        if not (20 <= path.stat().st_size <= MAX_BYTES) or proof_path.stat().st_size > 262144:
            return None
        proof = json.loads(proof_path.read_text(encoding="utf-8"))
        digest = row.get("sourceSha256")
        if (not isinstance(proof, dict) or not isinstance(digest, str) or not SHA256.fullmatch(digest)
                or proof.get("source") != "vibe-town-prop-generator"
                or proof.get("license") != row["license"]
                or proof.get("ownerDirective") != "2026-12-21-vibe-town-generator"
                or proof.get("projectOriginal") is not True or proof.get("derived") is not False
                or proof.get("commercialUseAllowed") is not True or proof.get("externalSources") != []
                or proof.get("derivativesAllowed") is False or proof.get("redistributionAllowed") is False
                or proof.get("targetAssetKey") != f"Town/{name}" or proof.get("sourceScript") != generator
                or proof.get("registrationStatus") != "OWNER_APPROVED_REGISTRATION"
                or proof.get("sourceSha256") != digest or proof.get("sha256") != digest
                or not GIT_SHA.fullmatch(str(proof.get("generatorCommit", "")))):
            return None
        with path.open("rb") as handle:
            raw = handle.read(MAX_BYTES + 1)
        if (len(raw) > MAX_BYTES or raw[:8] != b"glTF\x02\0\0\0"
                or int.from_bytes(raw[8:12], "little") != len(raw)
                or proof.get("bytes") != len(raw) or hashlib.sha256(raw).hexdigest() != digest):
            return None
        blob = hashlib.sha1(f"blob {len(raw)}\0".encode() + raw).hexdigest()
        if proof.get("sourceGitBlobSha1") != blob:
            return None
        version = proof.get("generatorVersion", 1)
        if type(version) is int and version >= 1:
            return version, digest
    except (OSError, ValueError, RuntimeError):
        return None
    return None


def plan(game, registry, generator, desired_version):
    """Produce source-pinned suggestions only; existing revision names remain reserved."""
    folders = [game / "assets" / d for d in ("town", "inbox/Town", "inbox-hold/Town")]
    occupied = {key.removeprefix("Town/") for key in registry if key.startswith("Town/")}
    for folder in folders:
        for pattern, suffix in (("*.glb", ".glb"), ("*.glb.license.json", ".glb.license.json")):
            occupied.update(p.name.removesuffix(suffix) for p in folder.glob(pattern))
    for key, row in sorted(registry.items()):
        if not key.startswith("Town/"):
            continue
        name = key.removeprefix("Town/")
        if not STEM.fullmatch(name) or REV.fullmatch(name):
            continue
        # Leave any existing or pending revision series to a separate review.
        if any(f"{name}_r{i}" in occupied for i in range(2, 10)):
            continue
        candidate = exact_receipt(game, name, row, generator)
        if candidate and candidate[0] < desired_version:
            yield {"key": key, "proposedKey": f"Town/{name}_r2", "sourceSha256": candidate[1],
                   "generator": generator, "have": candidate[0], "want": desired_version}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--generator", choices=GENERATORS, required=True)
    parser.add_argument("--version", type=int, required=True, help="Proposed generator version (2 or higher)")
    args = parser.parse_args()
    if args.version < 2:
        parser.error("--version must be 2 or higher")
    registry = json.loads((GAME / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    print(json.dumps({"mode": "read-only", "items": list(plan(GAME, registry, args.generator, args.version))}))


if __name__ == "__main__":
    main()

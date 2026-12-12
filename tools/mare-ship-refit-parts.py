#!/usr/bin/env python3
"""Split validated Mare refit GLBs into swappable visual modules.

Use the existing ship-v5 --refit-preview first. Modules keep the assembled
ship's origin (do not recenter on import). They are source candidates only.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

import numpy as np
import trimesh

SLOTS = {
    "hull": "hull", "armor": "armor", "cannons": "cannon_visual",
    "deck": "deck", "railings": "deck", "fittings": "deck",
    "windows": "cabin_trim", "ornament": "decoration", "flags": "flags",
    "sails": "sails", "masts": "rigging", "rigging": "rigging", "oars": "oars",
}

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def split(src, output):
    proof = json.loads(Path(str(src) + ".license.json").read_text(encoding="utf-8"))
    ship, variant = proof["shipBlueprintId"], proof["variant"]
    if not re.fullmatch(r"[a-z0-9_]+", ship) or variant not in ("full", "mobile"):
        raise ValueError(f"Invalid ship identity: {src}")
    digest = sha(src)
    if digest != proof["sourceSha256"] or proof["license"] != "PROJECT_ORIGINAL_ART":
        raise ValueError(f"Candidate hash/license mismatch: {src}")
    if not proof["referenceComparisonVerified"]:
        raise ValueError(f"Base ship not verified: {src}")
    scene = trimesh.load(src, force="scene", process=False)
    groups, role_set = {}, set()
    for node in scene.graph.nodes_geometry:
        transform, geom = scene.graph[node]
        if not geom.startswith(ship + "_"):
            raise ValueError(f"Geometry outside ship namespace: {geom}")
        role, _, _ = geom[len(ship) + 1:].partition("_")
        if role not in SLOTS:
            raise ValueError(f"Unmapped geometry: {geom}")
        role_set.add(role)
        groups.setdefault(SLOTS[role], []).append((node, geom, transform, role))
    if role_set != set(proof["meshRoles"]):
        raise ValueError(f"Geometry roles did not match source manifest: {src}")
    kit = output / ship / f'{proof["cannon"]}-p{int(proof["plating"])}' / variant
    kit.mkdir(parents=True, exist_ok=True)
    receipt = {"ship": ship, "variant": variant, "sourceSHA256": digest,
               "baseSHA256": proof["parentSha256"], "sourceLicense": proof["license"],
               "cannon": proof["cannon"], "plating": proof["plating"],
               "anchor": "source-ship-origin", "robloxRegistered": False,
               "runtimeVerified": False, "parts": []}
    triangles = 0
    for slot, rows in sorted(groups.items()):
        module = trimesh.Scene()
        original_count = 0
        for node, geom, matrix, _ in rows:
            mesh = scene.geometry[geom]
            module.add_geometry(mesh, geom_name=geom, node_name=node, transform=matrix)
            original_count += len(mesh.faces)
        file = kit / (slot + ".glb")
        file.write_bytes(module.export(file_type="glb", include_normals=True))
        check = trimesh.load(file, force="scene", process=False)
        count = sum(len(check.geometry[check.graph[node][1]].faces) for node in check.graph.nodes_geometry)
        if count != original_count or not np.allclose(check.bounds, module.bounds, atol=1e-4, rtol=0):
            raise ValueError(f"Part did not preserve geometry and alignment: {file}")
        triangles += count
        receipt["parts"].append({"slot": slot, "file": file.name, "sha256": sha(file),
                                 "triangles": count, "roles": sorted({row[-1] for row in rows})})
    if triangles != proof["triangles"]:
        raise ValueError(f"Part triangle totals do not match the assembled source: {src}")
    (kit / "kit.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return len(groups)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True, help="Ship V5 refit output root")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    candidates = sorted(args.source.glob("models*/*-refit-*.glb"))
    if not candidates:
        parser.error("no refit GLBs found")
    print(f"{sum(split(src, args.output) for src in candidates)} modules from {len(candidates)} GLBs")

if __name__ == "__main__":
    main()

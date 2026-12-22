#!/usr/bin/env python3
"""Local, platform-neutral cloth skin-weight refinement; writes a new GLB candidate only."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from glb_tool import Glb


def relax_weights(pos, triangles, joints, weights, strength=.30, passes=3):
    """Relax existing multi-joint weights without crossing seams or introducing joints."""
    pos, joints, weights = np.asarray(pos, float), np.asarray(joints, int), np.asarray(weights, float)
    triangles = np.asarray(triangles, int)
    n = len(pos)
    if (pos.shape != (n, 3) or joints.shape != (n, 4) or weights.shape != (n, 4)
            or triangles.ndim != 2 or triangles.shape[1] != 3 or not len(triangles)
            or not n or not np.isfinite(pos).all() or not np.isfinite(weights).all()
            or triangles.min() < 0 or triangles.max() >= n or joints.min() < 0
            or np.any(weights < 0) or np.any(np.abs(weights.sum(1)-1) > 1e-4)
            or not 0 < strength <= .4 or not 1 <= passes <= 5):
        raise ValueError("Invalid cloth refinement input")
    scale = float(np.linalg.norm(np.ptp(pos, axis=0)))
    if scale < 1e-10:
        raise ValueError("Zero-sized mesh")
    # UV seams and overlapping separate shells often have duplicate vertex positions.
    _, ix, counts = np.unique(np.round(pos / (scale * 1e-7)).astype(np.int64),
                              axis=0, return_inverse=True, return_counts=True)
    protected = counts[ix.reshape(-1)] > 1
    slots = []
    for j, w in zip(joints, weights):
        mapping = {int(k): i for i, k in enumerate(j) if w[i] > 1e-8}
        if len(mapping) != np.count_nonzero(w > 1e-8):
            raise ValueError("Duplicate active joint index")
        slots.append(mapping)
    edges = {}
    for a, b, c in triangles:
        if len({int(a), int(b), int(c)}) != 3:
            raise ValueError("Degenerate face")
        for x, y in ((a, b), (b, c), (c, a)):
            key = tuple(sorted((int(x), int(y))))
            edges[key] = edges.get(key, 0) + 1
    # Preserve open garment hems, cuffs, non-manifold edges, and rigid pieces.
    for (a, b), count in edges.items():
        if count != 2:
            protected[[a, b]] = True
    protected |= np.array([len(x) < 2 for x in slots])
    adjacent = [[] for _ in range(n)]
    pairs = []
    for a, b in edges:
        if slots[a].keys() != slots[b].keys() or len(slots[a]) < 2:
            continue
        distance = np.linalg.norm(pos[a]-pos[b])
        if distance < scale*1e-9:
            continue
        k = sorted(slots[a])
        ia = [slots[a][j] for j in k]
        ib = [slots[b][j] for j in k]
        # Keep an explicit correspondence even when glTF joint order differs.
        adjacent[a].append((b, ia, ib, 1/distance))
        adjacent[b].append((a, ib, ia, 1/distance))
        if not (protected[a] and protected[b]):
            pairs.append((a, b, ia, ib))
    current = weights.copy()
    def energy(values):
        return float(sum(np.sum((values[a, ia]-values[b, ib])**2) for a,b,ia,ib in pairs))
    before = energy(current)
    for _ in range(passes):
        trial = current.copy()
        for a in np.flatnonzero(~protected):
            if not adjacent[a]:
                continue
            accum = np.zeros(4)
            denominator = 0.
            for b, ia, ib, coefficient in adjacent[a]:
                accum[ia] += current[b, ib] * coefficient
                denominator += coefficient
            proposal = current[a] + strength * (accum/denominator-current[a])
            delta = proposal - weights[a]
            # Bound total weight redistribution across all passes, preserving anatomy.
            amount = float(np.abs(delta).sum())
            trial[a] = weights[a] + delta * min(1., .24/max(amount,1e-15))
        if energy(trial) >= energy(current) - 1e-12:
            break
        current = trial
    moved = np.abs(current-weights).sum(1) > 1e-8
    if np.any(current < -1e-9) or np.any(np.abs(current.sum(1)-1) > 1e-4):
        raise ValueError("Invalid normalized weights")
    return current, {"vertices": n, "protected": int(protected.sum()), "changed": int(moved.sum()),
                     "energyBefore": before, "energyAfter": energy(current),
                     "maxL1Change": float(np.abs(current-weights).sum(1).max())}


def refine_candidate(src, out, mesh_index, primitive_index, strength=.30, passes=3):
    if src.resolve() == out.resolve() or out.exists():
        raise FileExistsError("Choose a new candidate path")
    original = src.read_bytes()
    g = Glb(original)
    if len(g.j.get("buffers", [])) != 1 or g.j["buffers"][0].get("uri"):
        raise ValueError("Single embedded GLB buffer required")
    p = g.j["meshes"][mesh_index]["primitives"][primitive_index]
    a = p["attributes"]
    if (p.get("mode", 4) != 4 or "indices" not in p or p.get("extensions")
            or p.get("targets") or not {"POSITION","JOINTS_0","WEIGHTS_0"} <= a.keys()
            or any(k.startswith(("JOINTS_","WEIGHTS_")) and not k.endswith("_0") for k in a)):
        raise ValueError("Explicit indexed, single-set skinned triangle primitive required")
    for k in ("POSITION","JOINTS_0","WEIGHTS_0"):
        acc = g.j["accessors"][a[k]]
        if acc.get("sparse") or acc.get("extensions") or "bufferView" not in acc:
            raise ValueError("Sparse or compressed accessor unsupported")
        if g.j["bufferViews"][acc["bufferView"]].get("extensions"):
            raise ValueError("Compressed buffer view unsupported")
    for ai in (a["JOINTS_0"], a["WEIGHTS_0"]):
        if g.j["accessors"][ai]["type"] != "VEC4":
            raise ValueError("VEC4 skin attribute required")
    index = g.j["accessors"][p["indices"]]
    if index.get("sparse") or index.get("extensions") or "bufferView" not in index or g.j["bufferViews"][index["bufferView"]].get("extensions"):
        raise ValueError("Unsupported index accessor")
    pos, joints, weights = (g.accessor(a[k]) for k in ("POSITION","JOINTS_0","WEIGHTS_0"))
    if not np.equal(joints, np.floor(joints)).all():
        raise ValueError("Noninteger joint indices")
    triangles = g.accessor(p["indices"]).astype(np.int64).reshape(-1,3)
    result, report = relax_weights(pos, triangles, joints.astype(int), weights, strength, passes)
    if report["changed"] == 0:
        return {"status":"NO_IMPROVEMENT", **report}
    # Append a float32 accessor instead of rewriting shared/quantized original buffers.
    a["WEIGHTS_0"] = g.add_accessor(result, 5126, "VEC4", 34962)
    candidate = g.to_bytes()
    if not candidate:
        raise ValueError("Empty candidate")
    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("xb") as f:
        f.write(candidate)
    return {"status":"CANDIDATE", "sourceSha256":hashlib.sha256(original).hexdigest(),
            "candidateSha256":hashlib.sha256(candidate).hexdigest(), "sourcePreserved":src.read_bytes()==original, **report}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("source", type=Path)
    ap.add_argument("-o","--out", type=Path, required=True)
    ap.add_argument("--mesh-index", type=int, required=True)
    ap.add_argument("--primitive-index", type=int, required=True)
    ap.add_argument("--strength", type=float, default=.30)
    ap.add_argument("--passes", type=int, default=3)
    args=ap.parse_args()
    if args.mesh_index < 0 or args.primitive_index < 0:
        ap.error("Explicit non-negative indices required")
    print(json.dumps(refine_candidate(args.source,args.out,args.mesh_index,args.primitive_index,args.strength,args.passes),indent=2))


if __name__ == "__main__":
    main()

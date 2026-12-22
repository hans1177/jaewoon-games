#!/usr/bin/env python3
"""Offline static GLB unit/axis/pivot normalization. Never overwrite a source.

Examples:
  python static_asset_normalize.py building.glb -o building.meters.glb --up Z --height 12
  python static_asset_normalize.py prop.glb -o prop.centered.glb --yaw 45 --longest 2
Distances use glTF meters, not engine-specific units. No upload or deployment.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path

import numpy as np

from glb_tool import Glb, node_local


def world_positions(g):
    j = g.j
    scenes = j.get("scenes", [])
    if len(scenes) != 1 or j.get("scene", 0) != 0:
        raise ValueError("exactly one explicit scene required")
    if j.get("skins") or j.get("animations"):
        raise ValueError("static assets only; rigged or animated source unchanged")
    if any("uri" in x for x in j.get("buffers", []) + j.get("images", [])):
        raise ValueError("self-contained GLB required")
    nodes = j.get("nodes", [])
    seen = set()
    points = []
    def walk(i, parent):
        if type(i) is not int or not 0 <= i < len(nodes) or i in seen:
            raise ValueError("invalid or shared scene node")
        seen.add(i)
        n = nodes[i]
        if n.get("extensions") or "skin" in n or "camera" in n:
            raise ValueError("unsupported node transform")
        mat = parent @ node_local(n)
        if not np.isfinite(mat).all() or not np.allclose(mat[3], [0, 0, 0, 1]):
            raise ValueError("invalid transform")
        if "mesh" in n:
            mesh = j["meshes"][n["mesh"]]
            if mesh.get("weights"):
                raise ValueError("morph geometry unsupported")
            for p in mesh["primitives"]:
                if p.get("extensions") or p.get("targets") or "POSITION" not in p["attributes"]:
                    raise ValueError("unsupported primitive")
                a = j["accessors"][p["attributes"]["POSITION"]]
                if (a.get("sparse") or a.get("extensions") or a.get("type") != "VEC3"
                        or a.get("componentType") != 5126 or "bufferView" not in a):
                    raise ValueError("ordinary float POSITION required")
                v = g.accessor(p["attributes"]["POSITION"])
                if len(v) == 0 or not np.isfinite(v).all():
                    raise ValueError("invalid positions")
                points.append(v @ mat[:3, :3].T + mat[:3, 3])
        for c in n.get("children", []):
            walk(c, mat)
    for i in scenes[0].get("nodes", []):
        walk(i, np.eye(4))
    if not points:
        raise ValueError("no scene geometry")
    return np.concatenate(points)


def normalize(src, out, up="Y", yaw=0.0, height=None, longest=None):
    src, out = Path(src), Path(out)
    if src.resolve() == out.resolve() or out.exists() or out.suffix.lower() != ".glb":
        raise ValueError("new GLB output required")
    if height is not None and longest is not None:
        raise ValueError("choose height or longest")
    if not math.isfinite(yaw) or any(
        x is not None and (not math.isfinite(x) or x <= 0) for x in (height, longest)
    ):
        raise ValueError("positive finite target size and finite yaw required")
    raw = src.read_bytes()
    g = Glb(raw)
    v = world_positions(g)
    # Proper rotations: convert source up vector to +Y, then turn around +Y.
    basis = {
        "Y": np.eye(3),
        "Z": np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]]),
        "X": np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1]]),
    }[up]
    a = math.radians(yaw % 360)
    c, s = math.cos(a), math.sin(a)
    rot = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]) @ basis
    rotated = v @ rot.T
    lo, hi = rotated.min(0), rotated.max(0)
    size = hi - lo
    scale = 1.0
    if height is not None or longest is not None:
        extent = size[1] if height is not None else size.max()
        target = height if height is not None else longest
        if extent < 1e-9:
            raise ValueError("zero-size target axis")
        scale = float(target / extent)
    if not math.isfinite(scale) or not 1e-6 <= scale <= 1e6:
        raise ValueError("unsafe scale factor")
    center = np.array([(lo[0]+hi[0])/2, lo[1], (lo[2]+hi[2])/2])
    mat = np.eye(4)
    mat[:3, :3] = rot * scale
    mat[:3, 3] = -center * scale
    roots = list(g.j["scenes"][0]["nodes"])
    g.j["nodes"].append({"name": "VibeNormalizedRoot", "children": roots,
                          "matrix": mat.T.reshape(-1).tolist()})
    g.j["scenes"][0]["nodes"] = [len(g.j["nodes"])-1]
    after = world_positions(g)
    expected = rotated * scale - center * scale
    if not np.isfinite(after).all() or not np.allclose(after, expected, atol=1e-8, rtol=1e-8):
        raise ValueError("unexpected geometry after transform")
    b = g.to_bytes()
    # Exclusive creation prevents accidentally replacing any existing output.
    with out.open("xb") as f:
        f.write(b)
    return {"source_sha256": hashlib.sha256(raw).hexdigest(),
            "candidate_sha256": hashlib.sha256(b).hexdigest(),
            "before_size_m": (v.max(0)-v.min(0)).tolist(),
            "after_size_m": (after.max(0)-after.min(0)).tolist(),
            "floor_m": float(after[:,1].min()),
            "center_xz_m": ((after.min(0)+after.max(0))/2)[[0,2]].tolist(),
            "up": up, "yaw": yaw, "scale": scale}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("src")
    p.add_argument("-o", "--out", required=True)
    p.add_argument("--up", choices=("X", "Y", "Z"), default="Y")
    p.add_argument("--yaw", type=float, default=0)
    size = p.add_mutually_exclusive_group()
    size.add_argument("--height", type=float)
    size.add_argument("--longest", type=float)
    a = p.parse_args()
    try:
        print(json.dumps(normalize(a.src, a.out, a.up, a.yaw, a.height, a.longest), ensure_ascii=False))
    except (ValueError, OSError, KeyError, IndexError, TypeError) as e:
        p.exit(1, f"normalize: {e}\n")


if __name__ == "__main__":
    main()

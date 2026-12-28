"""Vibe sail panels: where each individual sail sits inside a ship's combined sail mesh.

Studio 2026-12-22 (run 50853867967): a ship's sails are one MeshPart per material (`<ship>_sails_<mat>`) holding 2-4 sails,
and the SurfaceGui covers that whole bounding box, so an emblem placed at the box centre floated between sails.
This measures every sail (connected component, >= 6% of the mesh area) in the approved V5 GLB as fractions of the mesh
bounds - area-weighted centre (cx, cy) and its own width/height (w, h) along the length (glTF X) and height (Y) - and
writes Shared/SailPanels.luau so Flags.drawSailDesign can put the emblem on each sail instead.

  python3 tools/vibe_sail_panels.py [--write]
"""
import argparse
from pathlib import Path

import numpy as np
import trimesh

GAME = Path("roblox-games/mare-essentia")


def panels(geom):
    lo, hi = geom.bounds
    ext = np.maximum(hi - lo, 1e-6)
    parts = geom.split(only_watertight=False)
    total = sum(p.area for p in parts) or 1
    out = []
    for p in sorted(parts, key=lambda p: -p.area):
        if p.area < total * 0.06 or len(out) >= 6:
            continue
        c = (p.triangles_center * p.area_faces[:, None]).sum(0) / p.area_faces.sum()
        plo, phi = p.bounds
        f = (c - lo) / ext
        out.append([round(float(f[0]), 3), round(float(f[1]), 3),
                    round(float((phi[0] - plo[0]) / ext[0]), 3), round(float((phi[1] - plo[1]) / ext[1]), 3)])
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    a = ap.parse_args()
    table = {}
    for glb in sorted((GAME / "assets/naval").glob("*-v5.glb")):
        ship = glb.name[:-len("-v5.glb")]
        scene = trimesh.load(glb, force="scene")
        for name, geom in scene.geometry.items():
            if name.startswith(ship + "_sails_"):
                rows = panels(geom)
                if rows:
                    table.setdefault(ship, {})[name[len(ship) + 7:]] = rows
    lines = ["--!strict", "-- 자동 생성: tools/vibe_sail_panels.py (수정 금지 · 다시 생성).",
             "-- 배별 돛 메시(<배>_sails_<재질>) 안의 낱돛 위치: {중심 x, 중심 y, 폭, 높이} (메시 경계 비율, x=길이·y=높이).",
             "return {"]
    for ship in sorted(table):
        mats = ", ".join(f"{m} = {{ " + ", ".join("{ " + ", ".join(str(v) for v in r) + " }" for r in rows) + " }"
                         for m, rows in sorted(table[ship].items()))
        lines.append(f"\t{ship} = {{ {mats} }},")
    lines.append("}")
    text = "\n".join(lines) + "\n"
    print("VIBE_SAIL_PANELS ships=%d meshes=%d panels=%d" % (len(table), sum(len(v) for v in table.values()),
                                                           sum(len(r) for v in table.values() for r in v.values())))
    if a.write:
        (GAME / "src/ReplicatedStorage/Shared/SailPanels.luau").write_text(text, encoding="utf-8")
    else:
        print(text[:800])


if __name__ == "__main__":
    main()

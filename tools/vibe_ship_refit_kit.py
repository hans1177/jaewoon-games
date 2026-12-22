"""Vibe ship refit kit: real refit geometry for all 36 ships with ~40 assets instead of 720 full ship variants.

Ship upgrades (Ships.Cannons x Ships.Plating = 5 x 4 = 20 combinations per ship) used to need one complete ship
model per combination (`<ship>-refit-<cannon>-p<level>`, 720 models). This kit instead makes:
  * 4 shared barrel meshes  Naval/refitkit_cannon_<culverin|demi|carronade|steam_gun>  (unit length along +Z)
  * 1 hull band overlay per ship  Naval/refitkit_plate_<ship>  cut from the ship's own approved V5 hull mesh
  * ShipRefitKit.luau  mount data: every barrel stub of `<ship>_cannons_iron` (centre, side, length) and the
    overlay box, all as fractions of the reference MeshPart so the game can place kits on any scaled ship.
The game hides the original barrel stubs, puts the chosen barrel on every gun port, and shows the overlay with the
plating level's material (wood strakes / copper sheathing / riveted iron). Pure geometry, no new stats or saves.

  python3 tools/vibe_ship_refit_kit.py --out build/refitkit [--stage]
"""
import argparse
import hashlib
import json
import math
from pathlib import Path

import numpy as np
import trimesh

GAME = Path("roblox-games/mare-essentia")
NAVAL = GAME / "assets" / "naval"

NO_PLATE = {"nile_papyrus", "pirogue", "prau", "coracora", "mtepe"}
IRON = [0.24, 0.25, 0.27, 1.0]
DARK = [0.13, 0.13, 0.14, 1.0]
BRASS = [0.72, 0.55, 0.26, 1.0]
COPPER = [0.62, 0.36, 0.2, 1.0]


def mat(rgba, metal=0.85, rough=0.45):
    return trimesh.visual.material.PBRMaterial(baseColorFactor=rgba, metallicFactor=metal, roughnessFactor=rough)


def lathe(profile, sections=12, color=IRON, metal=0.85, rough=0.45):
    """Surface of revolution around +Z: profile [(radius, z)], z from breech (0) to muzzle (1)."""
    verts, faces = [], []
    n = len(profile)
    for r, z in profile:
        for k in range(sections):
            a = 2 * math.pi * k / sections
            verts.append((r * math.cos(a), r * math.sin(a), z))
    for i in range(n - 1):
        for k in range(sections):
            a, b = i * sections + k, i * sections + (k + 1) % sections
            c, d = (i + 1) * sections + (k + 1) % sections, (i + 1) * sections + k
            faces += [(a, b, c), (a, c, d)]
    for idx, rev in ((0, True), (n - 1, False)):   # caps
        centre = len(verts)
        verts.append((0, 0, profile[idx][1]))
        for k in range(sections):
            a, b = idx * sections + k, idx * sections + (k + 1) % sections
            faces.append((centre, b, a) if rev else (centre, a, b))
    m = trimesh.Trimesh(vertices=np.array(verts, float), faces=np.array(faces), process=False)
    m.visual = trimesh.visual.TextureVisuals(material=mat(color, metal, rough))
    return m


def barrel(kind):
    """Barrel kits authored along +Z with length 1 (breech at 0, muzzle at 1)."""
    parts = []
    if kind == "culverin":     # long, slender, bell muzzle, several reinforce rings
        parts.append(lathe([(0.02, -0.04), (0.035, -0.03), (0.05, 0.0), (0.05, 0.08), (0.045, 0.1), (0.042, 0.55), (0.036, 0.6),
                            (0.034, 0.93), (0.046, 0.97), (0.042, 1.0)], 12))
        for z in (0.1, 0.34, 0.6):
            parts.append(lathe([(0.052, z - 0.012), (0.052, z + 0.012)], 12))
    elif kind == "demi":       # heavy, thick-walled, strong breech
        parts.append(lathe([(0.03, -0.06), (0.05, -0.04), (0.085, 0.0), (0.085, 0.15), (0.075, 0.18), (0.07, 0.6), (0.062, 0.65),
                            (0.06, 0.93), (0.074, 0.97), (0.068, 1.0)], 14))
        for z in (0.18, 0.62):
            parts.append(lathe([(0.088, z - 0.02), (0.088, z + 0.02)], 14))
    elif kind == "carronade":  # short and fat with a big chamber and a ring loop under the breech
        parts.append(lathe([(0.04, -0.08), (0.11, -0.03), (0.12, 0.12), (0.1, 0.25), (0.095, 0.85), (0.11, 0.92), (0.105, 1.0)], 14,
                           DARK))
        loop = trimesh.creation.torus(major_radius=0.06, minor_radius=0.018, major_sections=12, minor_sections=6)
        loop.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [0, 1, 0]))
        loop.apply_translation([0, -0.13, 0.12])
        loop.visual = trimesh.visual.TextureVisuals(material=mat(DARK))
        parts.append(loop)
    else:                      # steam_gun: brass body with two pressure tanks and feed pipes
        parts.append(lathe([(0.04, -0.06), (0.075, -0.02), (0.08, 0.2), (0.065, 0.3), (0.06, 0.95), (0.07, 1.0)], 14, BRASS, 0.9, 0.3))
        for s in (-1, 1):
            tank = lathe([(0.01, 0.0), (0.045, 0.03), (0.05, 0.08), (0.05, 0.36), (0.045, 0.41), (0.01, 0.44)], 10, BRASS, 0.9, 0.3)
            tank.apply_translation([s * 0.13, 0.03, 0.0])
            parts.append(tank)
            pipe = lathe([(0.012, 0.0), (0.012, 1.0)], 6, COPPER, 0.9, 0.35)
            pipe.apply_scale([1, 1, 0.12])
            pipe.apply_transform(trimesh.transformations.rotation_matrix(-s * math.pi / 2, [0, 1, 0]))
            pipe.apply_translation([s * 0.08, 0.03, 0.22])
            parts.append(pipe)
        for z in (0.3, 0.55, 0.8):
            parts.append(lathe([(0.068, z - 0.012), (0.068, z + 0.012)], 14, COPPER, 0.9, 0.35))
    # radial scale so one uniform game scale gives the intended look on every ship's gun port
    # (diameter / length: culverin slim 0.25, demi 0.55, carronade 1.0, steam 0.5)
    radial = {"culverin": 2.4, "demi": 3.1, "carronade": 4.2, "steam_gun": 3.1}[kind]
    for p in parts:
        p.apply_scale([radial, radial, 1.0])
    scene = trimesh.Scene()
    for i, p in enumerate(parts):
        scene.add_geometry(p, node_name=f"Barrel_{i}", geom_name=f"Barrel_{i}")
    return scene


def ship_mounts(ship, scene):
    """Barrel stubs of <ship>_cannons_iron as fractions of that geometry's bounding box."""
    key = f"{ship}_cannons_iron"
    if key not in scene.geometry:
        return None
    g = scene.geometry[key]
    lo, hi = g.bounds
    size = np.maximum(hi - lo, 1e-6)
    centre = (lo + hi) / 2
    mounts = []
    for part in g.split(only_watertight=False):
        ext = part.extents
        if part.vertices.shape[0] < 8:
            continue
        c = (part.bounds[0] + part.bounds[1]) / 2
        axis = 2 if ext[2] >= ext[0] else 0         # barrels point across the beam (Z), a few chasers along X
        side = 1 if c[axis] >= centre[axis] else -1
        frac = ((c - centre) / size).round(4).tolist()
        mounts.append({"f": frac, "axis": "z" if axis == 2 else "x", "side": side,
                       "len": round(float(ext[axis] / size[axis]), 4), "rad": round(float(max(ext[1], ext[2 - axis]) / size[1]) / 2, 4)})
    return {"ref": key, "refSize": size.round(3).tolist(), "mounts": mounts}


def hull_band(ship, scene, lo_frac=0.3, hi_frac=0.8, push=1.0, slice_band=False):
    """Band cut from the ship's own outer hull planking between lo_frac..hi_frac of the hull height, pushed outward.
    Plate: 30-80%% (armour). Trim: 84-92%% (★3 painted strake, ★4+ gilded rail)."""
    names = [n for n in (f"{ship}_hull_hull", f"{ship}_hull_hull2", f"{ship}_hull_darkwood") if n in scene.geometry]
    ref = f"{ship}_hull_hull" if f"{ship}_hull_hull" in scene.geometry else (names[0] if names else None)
    if not ref:
        return None, None
    hull = trimesh.util.concatenate([scene.geometry[n] for n in names])
    lo, hi = scene.geometry[ref].bounds
    h = hi[1] - lo[1]
    normals = hull.face_normals
    cy = hull.triangles_center[:, 1]
    keep = (np.abs(normals[:, 2]) > 0.45) & (cy > lo[1] + lo_frac * h) & (cy < lo[1] + hi_frac * h)
    if keep.sum() < 20 and not slice_band:
        return None, None
    band = hull.submesh([np.nonzero(keep)[0]], append=True)
    if slice_band:
        # 낮은 폴리 선체는 면이 높이 전체에 걸쳐 있어 면 선택만으로는 가는 띠가 안 된다 → 두 평면으로 실제로 자른다.
        side = hull.submesh([np.nonzero(np.abs(normals[:, 2]) > 0.45)[0]], append=True)
        band = side.slice_plane([0, lo[1] + lo_frac * h, 0], [0, 1, 0])
        band = band.slice_plane([0, lo[1] + hi_frac * h, 0], [0, -1, 0]) if band is not None and len(band.faces) else band
        if band is None or len(band.faces) < 8:
            return None, None
    band.fix_normals()
    band.vertices = band.vertices + band.vertex_normals * max(0.04, 0.006 * (hi[0] - lo[0])) * push
    if len(band.faces) > 2400:
        band = band.simplify_quadric_decimation(face_count=2400) if hasattr(band, "simplify_quadric_decimation") else band
    band.visual = trimesh.visual.TextureVisuals(material=mat([0.6, 0.6, 0.6, 1.0], 0.2, 0.7))
    rsize = np.maximum(hi - lo, 1e-6)
    rcentre = (lo + hi) / 2
    blo, bhi = band.bounds
    info = {"ref": ref, "f": (((blo + bhi) / 2 - rcentre) / rsize).round(4).tolist(),
            "s": ((bhi - blo) / rsize).round(4).tolist(), "tris": int(len(band.faces))}
    return band, info


def export(scene_or_mesh, path, node="PlateOverlay"):
    if isinstance(scene_or_mesh, trimesh.Trimesh):
        s = trimesh.Scene()
        s.add_geometry(scene_or_mesh, node_name=node, geom_name=node)
        scene_or_mesh = s
    data = scene_or_mesh.export(file_type="glb")
    path.write_bytes(data)
    tris = sum(len(g.faces) for g in scene_or_mesh.geometry.values())
    return data, tris


def luau(table, indent="\t"):
    def val(v, d):
        if isinstance(v, dict):
            inner = ", ".join(f"{k} = {val(x, d + 1)}" for k, x in v.items())
            return "{ " + inner + " }"
        if isinstance(v, list):
            return "{ " + ", ".join(val(x, d + 1) for x in v) + " }"
        if isinstance(v, str):
            return json.dumps(v)
        return repr(v)
    lines = ["--!strict", "-- 자동 생성: tools/vibe_ship_refit_kit.py (수정 금지 · 다시 생성).",
             "-- 선박 강화 실물 키트 장착 좌표. 모든 값은 기준 MeshPart 크기에 대한 비율이라 배 크기·배율과 무관하다.",
             "return {"]
    for ship, row in sorted(table.items()):
        lines.append(f"{indent}{ship} = {val(row, 1)},")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="build/refitkit")
    ap.add_argument("--stage", action="store_true", help="copy into assets/naval with receipts + manifest and write ShipRefitKit.luau")
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    produced = []
    for kind in ("culverin", "demi", "carronade", "steam_gun"):
        name = f"refitkit_cannon_{kind}"
        data, tris = export(barrel(kind), out / f"{name}.glb")
        produced.append((name, data, tris, {"kind": "cannon", "cannon": kind}))
    kit = {}
    for glb in sorted(NAVAL.glob("*-v5.glb")):
        ship = glb.name[:-len("-v5.glb")]
        scene = trimesh.load(glb, force="scene")
        row = {}
        mounts = ship_mounts(ship, scene)
        if mounts and mounts["mounts"]:
            row["guns"] = mounts
        # reed, sewn and outrigger hulls keep their own lashing: no plate overlay (docs/ships/grades.md)
        parent = hashlib.sha256(glb.read_bytes()).hexdigest()
        band, info = (None, None) if ship in NO_PLATE else hull_band(ship, scene)
        if band is not None and info["tris"] <= 2500:
            name = f"refitkit_plate_{ship}"
            data, tris = export(band, out / f"{name}.glb")
            produced.append((name, data, tris, {"kind": "plate", "ship": ship, "parent": str(glb), "parentSha256": parent}))
            row["plate"] = info
        if ship not in NO_PLATE:
            # [★ 띠] 뱃전 바로 아래 가는 띠: ★3 칠한 띠, ★4 이상 금박 띠(ShipRefitMount)
            trim, tinfo = hull_band(ship, scene, 0.84, 0.90, 1.3, True)
            if trim is not None and tinfo["tris"] <= 2500 and tinfo["s"][1] < 0.2:
                tname = f"refitkit_trim_{ship}"
                tdata, ttris = export(trim, out / f"{tname}.glb")
                produced.append((tname, tdata, ttris, {"kind": "plate", "ship": ship, "parent": str(glb), "parentSha256": parent, "band": "trim"}))
                row["trim"] = tinfo
        if row:
            kit[ship] = row
    report = {"assets": [{"name": n, "triangles": t, "bytes": len(d)} for n, d, t, _ in produced],
              "ships": {s: {"guns": len(r.get("guns", {}).get("mounts", [])), "plate": "plate" in r, "trim": "trim" in r} for s, r in kit.items()}}
    (out / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=1))
    (out / "ShipRefitKit.luau").write_text(luau(kit), encoding="utf-8")
    print("VIBE_SHIP_KIT assets=%d ships=%d guns=%d plates=%d trims=%d" % (len(produced), len(kit),
          sum(1 for r in kit.values() if "guns" in r), sum(1 for r in kit.values() if "plate" in r), sum(1 for r in kit.values() if "trim" in r)))
    if not a.stage:
        return
    mpath = NAVAL / "vibe-field-manifest.json"
    manifest = json.loads(mpath.read_text()) if mpath.exists() else {"generator": "tools/vibe_field_backdrop.py", "files": []}
    have = {r["file"] for r in manifest["files"]}
    registry = json.loads((GAME / "assets-registered.json").read_text())
    registry = registry.get("assets", registry)
    for name, data, tris, meta in produced:
        fn = name + ".glb"
        if fn in have or ("Naval/" + name) in registry or (NAVAL / fn).exists():
            continue
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        import sys as _sys
        _sys.path.insert(0, str(Path(__file__).resolve().parent))
        from vibe_material_audit import color_loss   # [재질 색 손실 검사] 다른 스테이지와 같은 관문
        loss = color_loss(data)
        if loss:
            print("VIBE_MATERIAL_GATE_FAIL", fn, len(loss))
            continue
        (NAVAL / fn).write_bytes(data)
        proof = {"source": "vibe-ship-kit-generator", "author": "Mare Essentia project original (vibe ship refit kit)",
                 "ownerDirective": "2026-12-21-vibe-ship-generator", "license": "PROJECT_ORIGINAL_ART", "projectOriginal": True,
                 "derived": meta["kind"] == "plate", "registrationStatus": "OWNER_APPROVED_REGISTRATION", "commercialUseAllowed": True,
                 "externalSources": [], "targetAssetKey": "Naval/" + name, "bytes": len(data), "triangles": tris,
                 "sourceSha256": sha, "sha256": sha, "sourceGitBlobSha1": blob, "sourceScript": "tools/vibe_ship_refit_kit.py",
                 "params": meta, "automatedQa": {"result": "PASS", "triangles": tris, "bytes": len(data)}}
        if meta["kind"] == "plate":
            proof["originalFiles"] = [{"repositoryPath": meta["parent"], "sha256": meta["parentSha256"], "license": "PROJECT_ORIGINAL_ART"}]
        (NAVAL / (fn + ".license.json")).write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
        manifest["files"].append({"file": fn, "sha256": sha, "gitBlobSha1": blob, "bytes": len(data), "triangles": tris, "qa": "PASS"})
    mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")
    (GAME / "src/ReplicatedStorage/Shared/ShipRefitKit.luau").write_text(luau(kit), encoding="utf-8")


if __name__ == "__main__":
    main()

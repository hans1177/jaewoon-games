"""Vibe ship cannon generator v2 (Blender 4.2, headless): commercial-detail refit guns + gun-port lid.

Owner 2026-12-22: "대포 및 부품도 제작 필요, 아이디어 적용". The v1 kit barrels (tools/vibe_ship_refit_kit.py) are plain
flat-colour lathes. This makes the replacements the game prefers when registered:

  Naval/refitkit_cannon2_culverin   long bronze culverin: cascabel, base ring, dolphins (lifting handles), trunnions,
                                    reinforce rings, muzzle swell + astragal, dark bore
  Naval/refitkit_cannon2_demi       heavy cast-iron demi-cannon: thick breech, vent field, trunnions, rings, bore
  Naval/refitkit_cannon2_carronade  short blackened carronade: big chamber, breeching loop, elevating screw, slide lug
  Naval/refitkit_cannon2_steam_gun  brass steam gun: riveted copper bands, twin pressure tanks, feed pipes, gauge
  Naval/refitkit_portlid            hinged gun-port lid (tarred oak outside, red inside, iron straps, lanyard), opened

Conventions (same as v1 so ShipRefitMount needs no new maths): barrel axis glTF +Z, breech z=0, muzzle z=1, axis on
x=y=0. The lid is authored at size 1 with the hinge on the glTF X axis through the origin; closed it would hang to -Y,
here it is opened 130 degrees outward (+Z) and up. One shared PBR atlas (base colour, metal-roughness, normal).

  blender -b --factory-startup --python tools/vibe_ship_cannon.py -- --out build/cannon2 [--preview] [--stage]
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vibe_town_prop as kit  # noqa: E402  (Builder, image, make_material, smooth; tile_uv reads kit.TILES)

kit.TILES = {"bronze": (0, 0), "iron": (1, 0), "brass": (2, 0), "copper": (3, 0),
             "oak": (0, 1), "red": (1, 1), "bore": (2, 1), "strap": (3, 1)}
GAME = Path("roblox-games/mare-essentia")
NAVAL = GAME / "assets" / "naval"
LID_OPEN = math.radians(130)


def atlas(res=1024, seed=7):
    t = res // 4
    rng = np.random.default_rng(seed)
    col = np.zeros((res // 2, res, 3))
    height = np.zeros((res // 2, res))
    metal = np.zeros((res // 2, res))
    rough = np.full((res // 2, res), 0.8)
    base = {"bronze": (156, 124, 64), "iron": (44, 44, 46), "brass": (190, 146, 70), "copper": (160, 88, 52),
            "oak": (58, 44, 34), "red": (138, 34, 28), "bore": (10, 10, 10), "strap": (36, 35, 36)}
    mr = {"bronze": (0.9, 0.42), "iron": (0.7, 0.55), "brass": (0.95, 0.28), "copper": (0.9, 0.38),
          "oak": (0.0, 0.82), "red": (0.0, 0.6), "bore": (0.3, 0.9), "strap": (0.7, 0.6)}
    for name, (cx, cy) in kit.TILES.items():
        y0, x0 = cy * t, cx * t
        v, u = np.mgrid[0:t, 0:t] / t
        fine = kit.smooth(rng.normal(0, 1, (t, t)), 1)
        blot = kit.smooth(rng.normal(0, 1, (t, t)), 10)
        c = np.array(base[name], float) / 255.0
        tile = np.ones((t, t, 3)) * c * (1 + 0.06 * fine[..., None])
        h = 0.08 * fine
        m0, r0 = mr[name]
        mt = np.full((t, t), m0)
        rf = np.full((t, t), r0) + 0.06 * blot
        if name == "bronze":      # verdigris in the low spots, rubbed highlights along the barrel (v)
            verd = np.clip(blot * 2.2 - 0.9, 0, 1)
            tile = tile * (1 - 0.6 * verd[..., None]) + np.array([0.27, 0.5, 0.42]) * 0.6 * verd[..., None]
            mt -= 0.6 * verd
            rf += 0.35 * verd
            tile *= (0.9 + 0.2 * np.abs(np.sin(u * np.pi))[..., None])
        elif name in ("iron", "strap"):   # blackened cast iron: casting pits, rust bloom, rubbed edges
            rust = np.clip(blot * 2 - 1.0, 0, 1)
            pits = rng.random((t, t)) > 0.985
            tile = tile * (1 - 0.45 * rust[..., None]) + np.array([0.36, 0.18, 0.09]) * 0.45 * rust[..., None]
            tile = np.where(pits[..., None], tile * 0.5, tile)
            h += 0.25 * kit.smooth(rng.normal(0, 1, (t, t)), 3) - 0.6 * pits
            mt -= 0.4 * rust
            rf += 0.3 * rust
        elif name == "brass":     # polished with tarnish and a rivet row every 1/8
            tile = tile * (1 + 0.12 * blot[..., None])
            rivet = ((u * 16) % 1 - 0.5) ** 2 + ((v * 8) % 1 - 0.5) ** 2 < 0.03
            h += 0.7 * rivet
            tile = np.where(rivet[..., None], tile * 1.15, tile)
        elif name == "copper":    # copper bands with rivets and brown patina
            tile = tile * (0.85 + 0.3 * np.clip(blot, -0.5, 0.5)[..., None])
            rivet = ((u * 12) % 1 - 0.5) ** 2 + ((v * 4) % 1 - 0.5) ** 2 < 0.04
            h += 0.8 * rivet
        elif name == "oak":       # tarred planks across u with grain and nail heads
            grain = np.sin(v * 90 + 8 * blot) * 0.5 + 0.5
            seam = np.abs((u * 5) % 1 - 0.5) > 0.46
            tile = tile * (0.8 + 0.3 * grain[..., None])
            tile = np.where(seam[..., None], tile * 0.45, tile)
            h += 0.4 * grain - 0.9 * seam
        elif name == "red":       # red lead paint over planks, chipped to oak
            seam = np.abs((u * 5) % 1 - 0.5) > 0.46
            chip = np.clip(blot * 2.5 - 1.3, 0, 1)
            tile = tile * (1 - chip[..., None]) + np.array([0.24, 0.17, 0.12]) * chip[..., None]
            tile = np.where(seam[..., None], tile * 0.55, tile)
            h += -0.9 * seam + 0.2 * chip
        col[y0:y0 + t, x0:x0 + t] = tile
        height[y0:y0 + t, x0:x0 + t] = h
        metal[y0:y0 + t, x0:x0 + t] = np.clip(mt, 0, 1)
        rough[y0:y0 + t, x0:x0 + t] = np.clip(rf, 0.05, 1)
    return np.clip(col, 0, 1) ** 2.2, height, metal, rough


def materials():
    col, height, metal, rough = atlas()
    h = kit.smooth(height, 1)
    gy, gx = np.gradient(np.clip(h, -1, 1) * 1.4)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm = nrm / np.linalg.norm(nrm, axis=2, keepdims=True) * 0.5 + 0.5
    mr = np.stack([np.ones_like(h), rough, metal], axis=2)
    return kit.make_material("Cannon", kit.image("cannon_base", col), kit.image("cannon_mr", mr, True), kit.image("cannon_normal", nrm, True))


def bore(B, r, depth, z1, sides):
    """Dark muzzle mouth: a short inward tube so the muzzle reads as hollow from any angle."""
    B.lathe([(r, z1 - depth), (r, z1 + 0.002)], "bore", sides, cap_top=False, cap_bottom=True)


def trunnions(B, r, z, mat, length):
    for s in (-1, 1):
        B.tube([(s * r * 0.8, 0, z), (s * (r + length), 0, z)], r * 0.28, mat, 10)
        B.tube([(s * (r + length), 0, z), (s * (r + length + 0.004), 0, z)], r * 0.33, mat, 10)


def dolphin(B, r, z, mat):
    """Cast lifting handle on top of a bronze gun (a small arch along the barrel)."""
    for s in (-1, 1):
        pts = []
        for i in range(9):
            a = math.pi * i / 8
            pts.append((s * r * 0.35, r * 0.92 + r * 0.45 * math.sin(a), z - r * 0.55 * math.cos(a)))
        B.tube(pts, r * 0.09, mat, 6)


def culverin(B):
    m, n = "bronze", 20
    r = 0.075
    B.lathe([(0.0, -0.105), (0.03, -0.1), (0.038, -0.085), (0.03, -0.065), (0.02, -0.05), (0.03, -0.03)], m, 12,
            cap_bottom=False)                                         # cascabel knob and neck
    B.lathe([(0.03, -0.03), (0.105, -0.012), (r * 1.45, 0.0), (r * 1.45, 0.025), (r * 1.3, 0.035), (r * 1.3, 0.11),
             (r * 1.4, 0.12), (r * 1.4, 0.135), (r * 1.22, 0.145), (r * 1.15, 0.42), (r * 1.25, 0.43), (r * 1.25, 0.445),
             (r * 1.05, 0.455), (r * 0.95, 0.86), (r * 1.06, 0.9), (r * 1.22, 0.955), (r * 1.25, 0.975), (r * 1.12, 0.985),
             (r * 1.15, 1.0), (r * 0.55, 1.0)], m, n, cap_top=False)
    bore(B, r * 0.55, 0.14, 1.0, n)
    trunnions(B, r * 1.15, 0.42, m, 0.04)
    dolphin(B, r * 1.15, 0.33, m)


def demi(B):
    m, n = "iron", 22
    r = 0.15
    B.lathe([(0.0, -0.12), (0.06, -0.115), (0.07, -0.095), (0.05, -0.075), (0.06, -0.05)], m, 12, cap_bottom=False)
    B.lathe([(0.06, -0.05), (0.19, -0.02), (r * 1.4, 0.0), (r * 1.4, 0.03), (r * 1.3, 0.04), (r * 1.3, 0.2), (r * 1.38, 0.21),
             (r * 1.38, 0.235), (r * 1.18, 0.245), (r * 1.12, 0.45), (r * 1.2, 0.46), (r * 1.2, 0.48), (r * 1.02, 0.49),
             (r * 0.92, 0.88), (r * 1.0, 0.92), (r * 1.12, 0.965), (r * 1.08, 1.0), (r * 0.5, 1.0)], m, n, cap_top=False)
    bore(B, r * 0.5, 0.12, 1.0, n)
    trunnions(B, r * 1.12, 0.45, m, 0.05)
    B.tube([(0, r * 1.2, 0.09), (0, r * 1.42, 0.09)], 0.022, "strap", 8)        # vent boss on top of the breech


def carronade(B):
    m, n = "iron", 22
    r = 0.19
    B.lathe([(0.0, -0.13), (0.07, -0.125), (r * 1.15, -0.07), (r * 1.25, 0.02), (r * 1.25, 0.22), (r * 1.08, 0.3),
             (r * 1.0, 0.84), (r * 1.08, 0.88), (r * 1.16, 0.94), (r * 1.14, 1.0), (r * 0.62, 1.0)], m, n, cap_top=False)
    bore(B, r * 0.62, 0.12, 1.0, n)
    for z in (0.3, 0.86):
        B.lathe([(r * 1.1, z - 0.015), (r * 1.1, z + 0.015)], m, n, cap_top=False, cap_bottom=False)
    # breeching loop under the breech and an elevating screw behind it
    pts = [(0, -r * 1.1 - 0.06 * math.sin(math.pi * i / 10), -0.04 + 0.14 * i / 10) for i in range(11)]
    B.tube(pts, 0.02, "strap", 6)
    B.tube([(0, -r * 0.5, -0.12), (0, -r * 1.4, -0.17)], 0.022, "strap", 8)
    # slide lug: an iron block under the barrel instead of trunnions
    B.box((0, -r * 1.25, 0.24), (r * 1.0, 0.08, 0.2), "strap")


def steam_gun(B):
    n = 20
    r = 0.13
    B.lathe([(0.0, -0.12), (0.08, -0.11), (r * 1.3, -0.04), (r * 1.35, 0.0), (r * 1.35, 0.25), (r * 1.15, 0.3), (r * 1.05, 0.95),
             (r * 1.15, 0.97), (r * 1.12, 1.0), (r * 0.5, 1.0)], "brass", n, cap_top=False)
    bore(B, r * 0.5, 0.12, 1.0, n)
    for z in (0.32, 0.5, 0.68, 0.86):
        B.lathe([(r * 1.14, z - 0.018), (r * 1.14, z + 0.018)], "copper", n, cap_top=False, cap_bottom=False)
    for s in (-1, 1):
        B.lathe([(0.0, 0.0), (0.05, 0.01), (0.07, 0.04), (0.07, 0.3), (0.05, 0.33), (0.0, 0.34)], "copper", 14,
                offset=(s * r * 1.85, r * 0.2, 0.02))
        B.tube([(s * r * 1.85, r * 0.2, 0.33), (s * r * 1.85, r * 0.2, 0.4), (s * r * 1.2, r * 0.4, 0.45), (s * r * 0.9, r * 0.6, 0.5)],
               0.014, "brass", 6)
    B.tube([(0, r * 1.3, 0.12), (0, r * 1.7, 0.12)], 0.012, "brass", 6)            # gauge stem
    B.tube([(0, r * 1.7, 0.12), (0, r * 1.78, 0.12)], 0.05, "brass", 12)           # gauge dial


def portlid(B):
    """Lid in its own frame: hinge along X at the origin, plane spans y in [-1, 0] when closed, thickness +Z."""
    w = 1.0
    B.box((0, -0.5, 0.0), (w, 1.0, 0.06), "oak")            # box() takes (x, y) footprint + z height: thin slab
    for x in (-0.3, 0.3):                                     # iron hinge straps on the outside face
        B.box((x, -0.42, 0.04), (0.07, 0.84, 0.02), "strap")
    B.box((0, -0.97, -0.035), (w * 0.96, 0.05, 0.012), "red")   # painted inner lip
    B.box((0, -0.5, -0.033), (w * 0.9, 0.9, 0.006), "red")      # red inner face


GUNS = {"culverin": culverin, "demi": demi, "carronade": carronade, "steam_gun": steam_gun}


def build(name, mat):
    B = kit.Builder()
    if name == "portlid":
        portlid(B)
    else:
        GUNS[name](B)
    ob = B.to_object(name, [mat])
    if name == "portlid":
        # closed lid hangs down (-Y in glTF): Blender -Z. Open outward (+Z glTF = Blender -Y) by LID_OPEN.
        ob.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))   # slab normal (Blender Z) -> glTF +Z
        ob.data.transform(Matrix.Rotation(-LID_OPEN, 4, "X"))
        # lanyard from the lid's free edge back up to the hull side
        # final Blender frame: glTF up = Blender +Z, glTF outward +Z = Blender -Y
        tip = Vector((0, -math.sin(LID_OPEN), -math.cos(LID_OPEN))) * 0.97
        L = kit.Builder()
        L.tube([tuple(tip), (0, -0.03, 1.15)], 0.012, "strap", 5)
        rope = L.to_object("lanyard", [mat])
        bpy.context.view_layer.objects.active = ob
        for o in bpy.context.scene.objects:
            o.select_set(o in (ob, rope))
        bpy.ops.object.join()
    else:
        ob.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))   # barrel axis Blender Z -> -Y = glTF +Z
    return ob


def export(ob, path):
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_image_format="JPEG",
                              export_jpeg_quality=88, export_yup=True)
    raw = path.read_bytes()
    doc = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
    tris = sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"])
    pos = [doc["accessors"][p["attributes"]["POSITION"]] for m in doc["meshes"] for p in m["primitives"]]
    lo = np.min([a["min"] for a in pos], axis=0)
    hi = np.max([a["max"] for a in pos], axis=0)
    return raw, tris, lo, hi


def preview(path, objs):
    scene = bpy.context.scene
    for i, o in enumerate(objs):
        o.location = (i * 0.95 - (len(objs) - 1) * 0.475, 0, 0)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 4.6
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(45), 0, math.radians(35))
    scene.collection.objects.link(sun)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.4, 0.5, 0.6, 1)
    scene.world = w
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 560
    target = Vector((0, -0.5, 0.2))
    cam.location = target + Vector((2.6, -4.0, 2.4))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="build/cannon2")
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--stage", action="store_true")
    a = ap.parse_args(argv)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = materials()
    objs, produced = [], []
    for name in ("culverin", "demi", "carronade", "steam_gun", "portlid"):
        ob = build(name, mat)
        asset = "refitkit_portlid" if name == "portlid" else f"refitkit_cannon2_{name}"
        raw, tris, lo, hi = export(ob, out / f"{asset}.glb")
        produced.append((asset, raw, tris, [round(float(x), 4) for x in lo], [round(float(x), 4) for x in hi]))
        print("VIBE_CANNON", asset, "tris", tris, "bytes", len(raw), "lo", lo.round(3).tolist(), "hi", hi.round(3).tolist())
        objs.append(ob)
    (out / "report.json").write_text(json.dumps([{"asset": n, "triangles": t, "bytes": len(r), "lo": l, "hi": h}
                                                 for n, r, t, l, h in produced], indent=1))
    if a.preview:
        preview(out / "cannon2_preview.png", objs)
    if not a.stage:
        return
    mpath = NAVAL / "vibe-field-manifest.json"
    manifest = json.loads(mpath.read_text())
    have = {r["file"] for r in manifest["files"]}
    for name, data, tris, lo, hi in produced:
        fn = name + ".glb"
        if fn in have or (NAVAL / fn).exists():
            continue
        assert tris <= 3000, (name, tris)
        from vibe_material_audit import color_loss
        assert not color_loss(data), (name, "ROBLOX_COLOR_LOSS")
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        (NAVAL / fn).write_bytes(data)
        proof = {"source": "vibe-ship-kit-generator", "author": "Mare Essentia project original (vibe ship cannon v2)",
                 "ownerDirective": "2026-12-21-vibe-ship-generator", "license": "PROJECT_ORIGINAL_ART", "projectOriginal": True,
                 "derived": False, "registrationStatus": "OWNER_APPROVED_REGISTRATION", "commercialUseAllowed": True,
                 "externalSources": [], "targetAssetKey": "Naval/" + name, "bytes": len(data), "triangles": tris,
                 "sourceSha256": sha, "sha256": sha, "sourceGitBlobSha1": blob, "sourceScript": "tools/vibe_ship_cannon.py",
                 "params": {"kind": "lid" if name.endswith("portlid") else "cannon", "boundsMin": lo, "boundsMax": hi},
                 "automatedQa": {"result": "PASS", "triangles": tris, "bytes": len(data)}}
        (NAVAL / (fn + ".license.json")).write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
        manifest["files"].append({"file": fn, "sha256": sha, "gitBlobSha1": blob, "bytes": len(data), "triangles": tris, "qa": "PASS"})
    mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()

"""Vibe animal generator (Blender 4.2, headless) - SWIM body plan.

Builds a skinned, textured, animated swimmer for Mare Essentia `Animals/<id>.glb` following
docs/discoveries/ANIMAL_RIG_MOTION.md: standard SWIM bones (Root -> Body1..4 -> Head/Jaw, Tail1..3 ->
TailFin, Fin_Pectoral_L/R, Fin_Dorsal, rays: Wing_L/R 1..3), 1-3k triangles, full-colour UV texture,
and the required clips with markers (Idle, Idle_Look, Swim_Slow, Swim_Fast, Alert, Flee_Start,
Threat, Attack, Hit, Death; Walk/Run alias the swim cycles; whales and dolphins add Breach).

Axes: Blender +Y is the animal's front; the glTF export turns that into Roblox -Z (front), Z up -> +Y.

  blender -b --factory-startup --python tools/vibe_animal.py -- --species zoo_dolphin --out build/animals --preview
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Quaternion, Vector

# --------------------------------------------------------------------------- species ---
# length in studs (1 stud ~ 0.28 m), girth profile (t: 0 nose .. 1 tail end -> radius / length),
# height/width ratio of the cross-section, tail fin kind, colours (back, flank, belly, accent).
SPECIES = {
    "zoo_dolphin": dict(length=8.5, profile=[(0, .0), (.04, .045), (.1, .07), (.18, .1), (.4, .12), (.62, .09), (.8, .045), (.92, .022), (1, .012)],
                        hw=1.05, tail="fluke", dorsal=(0.45, 0.14, "falcate"), pectoral=(0.24, 0.12), beak=0.06,
                        back=(78, 88, 104), flank=(126, 136, 150), belly=(216, 220, 226), accent=None, breach=True),
    "zoo_tuna": dict(length=7.0, profile=[(0, .0), (.05, .07), (.15, .12), (.35, .15), (.55, .13), (.75, .07), (.88, .025), (1, .012)],
                     hw=1.25, tail="lunate", dorsal=(0.38, 0.12, "sail"), pectoral=(0.24, 0.13), beak=0.0,
                     back=(28, 44, 92), flank=(150, 160, 176), belly=(226, 228, 232), accent=(222, 186, 54), finlets=True, breach=False),
    "zoo_whale": dict(length=48.0, profile=[(0, .0), (.03, .07), (.12, .12), (.3, .13), (.5, .12), (.7, .08), (.86, .035), (1, .012)],
                      hw=1.0, tail="fluke", dorsal=(0.62, 0.035, "hump"), pectoral=(0.26, 0.2), beak=0.0,
                      back=(52, 58, 68), flank=(74, 80, 90), belly=(168, 170, 172), accent=None, grooves=True, breach=True),
    "zoo_dugong": dict(length=10.0, profile=[(0, .05), (.06, .1), (.2, .14), (.45, .16), (.7, .12), (.88, .05), (1, .02)],
                       hw=0.95, tail="fluke_flat", dorsal=None, pectoral=(0.2, 0.1), beak=0.0, snout=True,
                       back=(118, 108, 98), flank=(142, 132, 120), belly=(176, 166, 152), accent=None, breach=False),
    "zoo_stingray": dict(length=7.0, profile=[(0, .0), (.06, .06), (.2, .09), (.4, .07), (.55, .03), (.7, .012), (1, .006)],
                         hw=0.35, tail="whip", dorsal=None, pectoral=None, beak=0.0, ray=True,
                         back=(112, 96, 74), flank=(124, 108, 86), belly=(226, 222, 214), accent=(70, 58, 44), spots=True, breach=False),
}

RING = 20      # vertices around the body
STATIONS = 36  # rings along the body


def girth(profile, t):
    ts = [p[0] for p in profile]
    rs = [p[1] for p in profile]
    return float(np.interp(t, ts, rs))


# --------------------------------------------------------------------------- texture ---
def build_texture(sp, res=512):
    """u = around the body (0 = belly, 0.5 = back), v = nose (0) .. tail (1). Fins use the strip u>0.92."""
    v, u_atlas = np.mgrid[0:res, 0:res] / (res - 1)
    u = np.clip(u_atlas / 0.9, 0, 1)  # the body uses u 0..0.9 of the atlas
    up = 0.5 - 0.5 * np.cos(u * 2 * np.pi)  # 0 at the belly, 1 on the back
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(sum(map(ord, sp.get("name", "x"))))
    noise = rng.normal(0, 0.025, (res, res, 1))
    back_mix = np.clip((up - 0.45) / 0.35, 0, 1)[..., None]
    belly_mix = np.clip((0.4 - up) / 0.3, 0, 1)[..., None]
    col = c("flank") * (1 - back_mix) + c("back") * back_mix
    col = col * (1 - belly_mix) + c("belly") * belly_mix
    if sp.get("spots"):
        back = (up > 0.3)[..., None]  # a ray's whole upper disc is its back
        col = col * (1 - back) + c("back") * back
        sx, sy = (u * 22) % 1 - 0.5, (v * 18 + np.floor(u * 22) * 0.37) % 1 - 0.5
        spot = (np.hypot(sx, sy) < 0.22)[..., None] * back
        col = col * (1 - spot * 0.7) + c("accent") * spot * 0.7
    if sp.get("grooves"):
        groove = ((np.sin(u * 2 * np.pi * 34) > 0.6) & (up < 0.3) & (v < 0.45))[..., None]
        col = col * (1 - groove * 0.25)
    if sp.get("finlets"):
        stripe = ((np.abs(up - 0.62) < 0.03) & (v > 0.3) & (v < 0.75))[..., None]
        col = col * (1 - stripe * 0.5) + c("accent") * stripe * 0.5
    # eye: a dark spot on both sides near the head
    for side in (0.25, 0.75):
        eye = (np.hypot((u - side) * 3.0, (v - 0.07) * 6.0) < 0.06)[..., None]
        col = col * (1 - eye) + np.array([0.05, 0.05, 0.06]) * eye
    # fin strip on the right edge of the atlas: darker back colour
    fin = (u_atlas > 0.92)[..., None]
    col = col * (1 - fin) + c("back") * 0.85 * fin
    return np.clip(col * (1 + noise), 0, 1) ** 2.2  # sRGB design colours -> linear float image


def image_from_array(name, arr):
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.pixels.foreach_set(np.concatenate([arr, np.ones((h, w, 1))], axis=2).astype(np.float32).ravel())
    img.pack()
    return img


def material(img):
    m = bpy.data.materials.new("skin")
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.45
    return m


# --------------------------------------------------------------------------- body ---
def build_body(sp):
    L = sp["length"]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rings = []
    centre_z = girth(sp["profile"], 0.4) * L * sp["hw"] + 0.05 * L  # body sits above Root (floor)
    for i in range(STATIONS):
        t = (i / (STATIONS - 1)) ** 0.9
        y = (0.5 - t) * L  # nose at +Y
        r = max(girth(sp["profile"], t) * L, 0.004 * L)
        ring = []
        for k in range(RING):
            a = -math.pi / 2 + k / RING * 2 * math.pi  # k=0 on the belly, RING/2 on the back
            # superellipse cross-section; rays are flat discs widened by their wings
            ca, sa = math.cos(a), math.sin(a)
            p = 2.6
            rx = r * (1.0 / sp["hw"] if sp.get("ray") else 1.0)
            if sp.get("ray"):
                rx = r + (L * 0.42 * max(0.0, 1 - abs(t - 0.25) / 0.25)) * (1 if t < 0.55 else 0)
            x = rx * math.copysign(abs(ca) ** (2 / p), ca)
            z = r * sp["hw"] * math.copysign(abs(sa) ** (2 / p), sa)
            if sp.get("snout") and t < 0.08:
                z -= (0.08 - t) * L * 0.35
            if sp.get("beak") and t < 0.1:
                s = (0.1 - t) / 0.1
                x *= 1 - 0.55 * s
                z = z * (1 - 0.55 * s) - s * r * 0.15
            ring.append(bm.verts.new((x, y, centre_z + z)))
        rings.append(ring)
    for i in range(STATIONS - 1):
        for k in range(RING):
            k2 = (k + 1) % RING
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k2 if k2 else RING), (i + 1, k2 if k2 else RING), (i + 1, k)]):
                loop[uv].uv = (kk / RING * 0.9, ii / (STATIONS - 1))
            f.smooth = True
    # nose and tail caps
    for ring, rev in ((rings[0], True), (rings[-1], False)):
        c = bm.verts.new(sum((v.co for v in ring), Vector()) / RING)
        for k in range(RING):
            a, b = ring[k], ring[(k + 1) % RING]
            f = bm.faces.new((c, b, a) if rev else (c, a, b))
            for loop in f.loops:
                loop[uv].uv = (0.45, 0.01 if rev else 0.99)
            f.smooth = True
    return bm, uv, centre_z


def fin(bm, uv, pts, thickness=0.02):
    """Thin two-sided fin from an outline (list of 3D points), UV on the fin strip of the atlas."""
    top = [bm.verts.new(p) for p in pts]
    bot = [bm.verts.new(Vector(p) + Vector((thickness, 0, 0))) for p in pts]
    faces = [bm.faces.new(top), bm.faces.new(list(reversed(bot)))]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new((top[i], top[j], bot[j], bot[i])))
    for f in faces:
        for loop in f.loops:
            loop[uv].uv = (0.96, 0.5)
    return faces


def add_fins(bm, uv, sp, cz):
    L = sp["length"]
    tail_y = -0.5 * L
    if sp["tail"] in ("fluke", "fluke_flat"):  # horizontal fluke (mammals)
        w = 0.15 * L if sp["tail"] == "fluke" else 0.12 * L
        for s in (1, -1):
            pts = [(0, tail_y + 0.02 * L, cz), (s * w, tail_y - 0.05 * L, cz), (s * w * 0.9, tail_y - 0.09 * L, cz),
                   (s * 0.02 * L, tail_y - 0.04 * L, cz)]
            top = [bm.verts.new(p) for p in pts]
            bot = [bm.verts.new((p[0], p[1], p[2] - 0.012 * L)) for p in pts]
            for f in (bm.faces.new(top), bm.faces.new(list(reversed(bot)))):
                for loop in f.loops:
                    loop[uv].uv = (0.96, 0.5)
    elif sp["tail"] == "lunate":  # vertical crescent (tuna)
        h = 0.16 * L
        fin(bm, uv, [(0, tail_y + 0.02 * L, cz), (0, tail_y - 0.08 * L, cz + h), (0, tail_y - 0.05 * L, cz),
                     (0, tail_y - 0.08 * L, cz - h)], 0.01 * L)
    elif sp["tail"] == "whip":  # ray: long thin tail
        fin(bm, uv, [(0, tail_y, cz), (0, tail_y - 0.35 * L, cz + 0.005 * L), (0, tail_y - 0.35 * L, cz - 0.005 * L)], 0.008 * L)
    if sp.get("dorsal"):
        t0, h, kind = sp["dorsal"]
        y0 = (0.5 - t0) * L
        top_z = cz + girth(sp["profile"], t0) * L * sp["hw"] * 0.9
        hh = h * L
        if kind == "falcate":
            pts = [(0, y0 + 0.07 * L, top_z), (0, y0 - 0.06 * L, top_z + hh), (0, y0 - 0.03 * L, top_z + hh * 0.8), (0, y0 - 0.06 * L, top_z)]
        elif kind == "sail":
            pts = [(0, y0 + 0.05 * L, top_z), (0, y0 - 0.01 * L, top_z + hh), (0, y0 - 0.06 * L, top_z)]
        else:
            pts = [(0, y0 + 0.04 * L, top_z), (0, y0, top_z + hh), (0, y0 - 0.06 * L, top_z)]
        fin(bm, uv, pts, 0.012 * L)
    if sp.get("pectoral"):
        t0, ln = sp["pectoral"]
        y0 = (0.5 - t0) * L
        r = girth(sp["profile"], t0) * L
        for s in (1, -1):
            pts = [(s * r * 0.85, y0 + 0.03 * L, cz - r * 0.3), (s * (r + ln * L), y0 - 0.06 * L, cz - r * 0.55),
                   (s * (r + ln * L * 0.7), y0 - 0.09 * L, cz - r * 0.5), (s * r * 0.85, y0 - 0.03 * L, cz - r * 0.35)]
            top = [bm.verts.new(p) for p in pts]
            bot = [bm.verts.new((p[0], p[1], p[2] - 0.01 * L)) for p in pts]
            for f in (bm.faces.new(top), bm.faces.new(list(reversed(bot)))):
                for loop in f.loops:
                    loop[uv].uv = (0.96, 0.5)


# --------------------------------------------------------------------------- rig ---
def build_rig(sp, cz):
    L = sp["length"]
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        if parent:
            b.parent = eb[parent]
        return b
    y = lambda t: (0.5 - t) * L
    bone("Root", (0, 0, 0), (0, 0.05 * L, 0))
    chain = [("Body1", .42, .3), ("Body2", .3, .18), ("Body3", .18, .1), ("Body4", .1, .04)]
    bone("Body1", (0, y(.55), cz), (0, y(.42), cz), "Root")
    prev = "Body1"
    for name, a, b in chain[1:]:
        bone(name, (0, y(a), cz), (0, y(b), cz), prev)
        prev = name
    bone("Head", (0, y(.1), cz), (0, y(.0), cz), "Body4")
    bone("Jaw", (0, y(.08), cz - .03 * L), (0, y(.01), cz - .04 * L), "Head")
    bone("Tail1", (0, y(.55), cz), (0, y(.7), cz), "Body1")
    bone("Tail2", (0, y(.7), cz), (0, y(.85), cz), "Tail1")
    bone("Tail3", (0, y(.85), cz), (0, y(.97), cz), "Tail2")
    bone("TailFin", (0, y(.97), cz), (0, y(1.08), cz), "Tail3")
    if sp.get("ray"):
        for s, side in ((1, "L"), (-1, "R")):
            p = "Body2"
            for k in range(1, 4):
                bone(f"Wing_{side}{k}", (s * .12 * k * L, y(.25), cz), (s * .12 * (k + 1) * L, y(.27), cz), p)
                p = f"Wing_{side}{k}"
    if sp.get("pectoral"):
        t0 = sp["pectoral"][0]
        r = girth(sp["profile"], t0) * L
        for s, side in ((1, "L"), (-1, "R")):
            bone(f"Fin_Pectoral_{side}", (s * r, y(t0), cz - r * .4), (s * (r + sp["pectoral"][1] * L), y(t0 + .06), cz - r * .5), "Body3")
    if sp.get("dorsal"):
        t0 = sp["dorsal"][0]
        top = cz + girth(sp["profile"], t0) * L * sp["hw"]
        bone("Fin_Dorsal", (0, y(t0), top), (0, y(t0 + .05), top + sp["dorsal"][1] * L), "Body1" if t0 > .42 else "Body2")
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


# --------------------------------------------------------------------------- motion ---
FPS = 30


def key_clip(arm, name, frames, poses, markers=(), loop=True):
    """poses(frame_index) -> {bone: Euler}; keys every frame in `frames`."""
    if arm.animation_data is None:
        arm.animation_data_create()
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    for f in frames:
        rot = poses(f)
        for pb in arm.pose.bones:
            e = rot.get(pb.name, (0, 0, 0))
            pb.rotation_euler = Euler(e)
            pb.keyframe_insert("rotation_euler", frame=f + 1, group=pb.name)
        loc = rot.get("__root_loc")
        if loc is not None:
            arm.pose.bones["Root"].location = Vector(loc)
            arm.pose.bones["Root"].keyframe_insert("location", frame=f + 1, group="Root")
    for mf, label in markers:
        m = action.pose_markers.new(label)
        m.frame = mf + 1
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, action)
    track.mute = True
    arm.animation_data.action = None
    return action


def add_motion(arm, sp):
    chain = ["Body1", "Body2", "Body3", "Body4", "Head"]
    tail = ["Tail1", "Tail2", "Tail3", "TailFin"]
    vertical = sp["tail"] in ("fluke", "fluke_flat")  # mammals beat up and down, fish sweep sideways
    ray = sp.get("ray")
    L = sp["length"]

    def wave(f, n, amp, speed):
        out = {}
        for i, b in enumerate(tail + ["Body1", "Body2"]):
            ph = 2 * math.pi * (f / n) * speed - i * 0.9
            a = amp * (0.3 + 0.25 * i if b in tail else 0.15) * math.sin(ph)
            out[b] = (a, 0, 0) if vertical else (0, 0, a)
        if ray:
            for side, s in (("L", 1), ("R", -1)):
                for k in range(1, 4):
                    out[f"Wing_{side}{k}"] = (0, s * amp * 0.6 * k * math.sin(2 * math.pi * f / n * speed - k * 0.8), 0)
        for side, s in (("L", 1), ("R", -1)):
            out[f"Fin_Pectoral_{side}"] = (0, s * 0.15 * math.sin(2 * math.pi * f / n), 0)
        return out

    n = 36
    key_clip(arm, "Swim_Slow", range(0, n + 1, 3), lambda f: wave(f, n, 0.28, 1), [(0, "Splash")])
    key_clip(arm, "Swim_Fast", range(0, 19, 2), lambda f: wave(f, 18, 0.45, 1), [(0, "Splash")])
    key_clip(arm, "Walk", range(0, n + 1, 3), lambda f: wave(f, n, 0.28, 1))  # aliases for shared code paths
    key_clip(arm, "Run", range(0, 19, 2), lambda f: wave(f, 18, 0.45, 1))
    key_clip(arm, "Idle", range(0, 121, 10), lambda f: wave(f, 120, 0.1, 1))

    def look(f):
        k = math.sin(math.pi * f / 72)
        return {"Head": (0, 0, 0.35 * k), "Body4": (0, 0, 0.18 * k)}
    key_clip(arm, "Idle_Look", range(0, 73, 6), look, loop=False)
    key_clip(arm, "Alert", range(0, 25, 4), lambda f: {"Head": (-0.2 * min(1, f / 8), 0, 0), "Body1": (0.08 * min(1, f / 8), 0, 0)}, loop=False)
    key_clip(arm, "Flee_Start", range(0, 13, 2), lambda f: {**wave(f, 12, 0.7, 1), "Body3": (0, 0, 0.5 * math.sin(math.pi * f / 12))}, loop=False)
    key_clip(arm, "Threat", range(0, 31, 3), lambda f: {"Jaw": (0.4 * math.sin(math.pi * f / 30), 0, 0), "Head": (-0.15 * math.sin(math.pi * f / 30), 0, 0)}, loop=False)

    def attack(f):  # 0.45 s wind-up (14 frames) then the strike
        if f < 14:
            k = f / 14
            return {"Head": (0, 0, -0.3 * k), "Body3": (0, 0, -0.2 * k), "Jaw": (0.3 * k, 0, 0)}
        k = min(1, (f - 14) / 6)
        return {"Head": (0, 0, 0.35 * (1 - k) - 0.3 * (1 - k)), "Body3": (0, 0, 0.25 * k * (1 - k) * 4), "Jaw": (0.3 * (1 - k), 0, 0)}
    key_clip(arm, "Attack", range(0, 31, 2), attack, [(17, "Hit")], loop=False)
    key_clip(arm, "Hit", range(0, 13, 2), lambda f: {"Body2": (0, 0.25 * math.sin(math.pi * f / 12), 0), "Head": (0.2 * math.sin(math.pi * f / 12), 0, 0)}, loop=False)
    key_clip(arm, "Death", range(0, 49, 4), lambda f: {"Root": (0, min(1, f / 40) * math.pi, 0),  # rolls belly-up and stays
                                                       "Tail1": (0, 0, 0.2 * (1 - f / 48))}, loop=False)
    if sp.get("breach"):
        def breach(f):
            k = f / 60
            return {"__root_loc": (0, 0, L * 0.6 * math.sin(math.pi * k)), "Root": (-0.9 * math.sin(math.pi * k) + 0.6 * k, 0, 0),
                    **wave(f, 20, 0.5, 1)}
        key_clip(arm, "Breach", range(0, 61, 4), breach, [(0, "Splash"), (58, "Splash")], loop=False)


# --------------------------------------------------------------------------- preview ---
def preview(path, sp):
    scene = bpy.context.scene
    L = sp["length"]
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.location = (L * 1.25, L * 0.7, L * 0.55)
    cam.rotation_euler = (Vector((0, 0, L * 0.08)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 32
    cam.data.clip_end = L * 20
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(45), 0, math.radians(35))
    scene.collection.objects.link(sun)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.55, 0.7, 1)
    scene.world = w
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 800, 450
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


# --------------------------------------------------------------------------- main ---
def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--species", required=True, choices=sorted(SPECIES))
    ap.add_argument("--out", default="build/animals")
    ap.add_argument("--preview", action="store_true")
    a = ap.parse_args(argv)
    sp = dict(SPECIES[a.species], name=a.species)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS

    bm, uv, cz = build_body(sp)
    add_fins(bm, uv, sp, cz)
    me = bpy.data.meshes.new(a.species)
    bm.to_mesh(me)
    bm.free()
    body = bpy.data.objects.new(a.species, me)
    scene.collection.objects.link(body)
    body.data.materials.append(material(image_from_array(a.species + "_skin", build_texture(sp))))

    arm = build_rig(sp, cz)
    for o in scene.objects:
        o.select_set(False)
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    add_motion(arm, sp)

    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    unweighted = sum(1 for v in body.data.vertices if not v.groups or max(g.weight for g in v.groups) < 1e-3)
    glb = out / f"{a.species}.glb"
    for o in scene.objects:
        o.select_set(o in (body, arm))
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_image_format="JPEG", export_jpeg_quality=90)
    report = dict(species=a.species, length=sp["length"], triangles=tris, bones=len(arm.data.bones),
                  clips=sorted(t.name for t in arm.animation_data.nla_tracks), unweightedVertices=unweighted,
                  bytes=glb.stat().st_size)
    problems = []
    if not 1000 <= tris <= 3000:
        problems.append(f"triangles {tris} outside 1000-3000")
    if len(arm.data.bones) > 50:
        problems.append("more than 50 bones")
    if unweighted:
        problems.append(f"{unweighted} unweighted vertices")
    need = {"Idle", "Idle_Look", "Swim_Slow", "Alert", "Flee_Start", "Threat", "Attack", "Hit", "Death", "Walk", "Run"}
    if not need <= set(report["clips"]):
        problems.append("missing clips " + ",".join(sorted(need - set(report["clips"]))))
    report["problems"] = problems
    if a.preview:
        preview(out / f"{a.species}.png", sp)
    (out / f"{a.species}.json").write_text(json.dumps(report))
    print("VIBE_ANIMAL=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


main()

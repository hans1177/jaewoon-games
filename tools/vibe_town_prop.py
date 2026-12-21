"""Vibe town prop generator (Blender 4.2, headless): port street lamps for Mare Essentia `Town/<port>_street_lamp`.

Follows docs/port_asset_prompts.csv (category=lamp): early-modern street lighting per culture, pivot at ground
centre facing -Z, ~12 studs tall, <= 1,500 triangles, PBR (base colour, metal-roughness, normal). The lit glass is a
separate mesh named "LampGlass" with an emissive material so the game can hang its night light on it.

Styles: iron_north (London/Amsterdam/Rouen/Copenhagen/Gothenburg), iron_venice (ornate scrolls), iron_iberia
(swan-neck bracket with a hanging lantern), iron_colonial (wooden post, iron lantern), ottoman (stone post, pierced
brass lantern), toro (Japanese granite stone lantern), paper (wooden post, small roof, hanging paper lantern).

  blender -b --factory-startup --python tools/vibe_town_prop.py -- --port amsterdam --out build/town --preview
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Vector

PORTS = {
    # culture groups (PortScene PROP_GROUP) cover every port without its own lamp
    "west": dict(style="iron_north", height=12, crown="ball", seed=21),
    "south": dict(style="iron_iberia", height=12, crown="ball", seed=22),
    "levant": dict(style="ottoman", height=11, crown="ball", seed=23),
    "tropical": dict(style="iron_colonial", height=11, crown="spike", seed=24, carved=True),
    "eastasia": dict(style="paper", height=10, seed=25, paper=((200, 60, 30), (200, 60, 30))),
    "japan": dict(style="toro", height=6, seed=26),
    "amsterdam": dict(style="iron_north", height=12, crown="ball", seed=1),
    "rouen": dict(style="iron_north", height=12, crown="spike", seed=2, hexagonal=True),
    "copenhagen": dict(style="iron_north", height=12, crown="crown", seed=3),
    "gothenburg": dict(style="iron_north", height=11.5, crown="ball", seed=4, hexagonal=True),
    "venice": dict(style="iron_venice", height=12, crown="spike", seed=5),
    "seville": dict(style="iron_iberia", height=12, crown="ball", seed=6),
    "lisbon": dict(style="iron_iberia", height=12, crown="spike", seed=7, hexagonal=True),
    "veracruz": dict(style="iron_colonial", height=11, crown="ball", seed=8),
    "zanzibar": dict(style="iron_colonial", height=11, crown="spike", seed=9, carved=True),
    "calicut": dict(style="iron_colonial", height=11, crown="crown", seed=10, carved=True),
    "istanbul": dict(style="ottoman", height=11, crown="ball", seed=11),
    "nagasaki": dict(style="toro", height=6, seed=12),
    "canton": dict(style="paper", height=10, seed=13, paper=((196, 34, 30), (196, 34, 30))),
    "busan": dict(style="paper", height=10, seed=14, paper=((40, 70, 150), (190, 36, 40))),   # cheongsa-chorong: blue over red
}

# [자동 항구 변형] 2026-12-22 오너 "미구현 자산 제작기로 자동제작·등록·게임 연결까지 모두 자동화".
# 전용 설계가 없는 항구는 문화권 묶음(PortCultures REGION → PROP_GROUP) 설계를 바탕으로
# 항구 이름 씨앗으로 머리 장식·육각 여부·종이 색을 바꿔 항구별 변형을 만든다.
GAME_SHARED = Path(__file__).resolve().parent.parent / "roblox-games/mare-essentia/src/ReplicatedStorage/Shared"


def port_group(port):
    import re as _re
    text = (GAME_SHARED / "PortCultures.luau").read_text(encoding="utf-8")
    region = text.split("local REGION = {", 1)[1].split("\n}", 1)[0]
    culture = "north"
    for m in _re.finditer(r"\b([a-z_][a-z0-9_]*)\s*=\s*\"([a-z]+)\"", region):
        if m.group(1) == port:
            culture = m.group(2)
    groups = text.split("local PROP_GROUP = {", 1)[1].split("}", 1)[0]
    table = dict(_re.findall(r"([a-z]+)\s*=\s*\"([a-z]+)\"", groups))
    return table.get(culture, "west")


def port_seed(port):
    return sum(ord(ch) * (i + 7) for i, ch in enumerate(port)) % 997 + 100


def ensure_port(port):
    """Register a derived lamp design for a port without its own entry; returns the group used."""
    if port in PORTS:
        return None
    group = port_group(port)
    seed = port_seed(port)
    d = dict(PORTS[group])
    d["seed"] = seed
    if "crown" in d:
        d["crown"] = ("ball", "spike", "crown")[seed % 3]
        d["hexagonal"] = bool(seed % 2)
    if d.get("style") == "paper":
        hues = ((196, 34, 30), (200, 60, 30), (40, 70, 150), (170, 40, 90), (60, 120, 80))
        d["paper"] = (hues[seed % 5], hues[(seed // 5) % 5])
    d["height"] = round(d["height"] * (0.94 + (seed % 7) * 0.02), 2)
    PORTS[port] = d
    return group


# atlas tiles (4 x 2): material name -> (column, row)
TILES = {"iron": (0, 0), "stone": (1, 0), "wood": (2, 0), "brass": (3, 0),
         "paper_a": (0, 1), "paper_b": (1, 1), "roof": (2, 1), "cap": (3, 1)}


def smooth(a, n=2):
    for _ in range(n):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a


def atlas(port, res=1024):
    """Base colour + height per tile; returns linear colour, height."""
    t = res // 4
    rng = np.random.default_rng(PORTS[port]["seed"])
    col = np.zeros((res // 2, res, 3))
    height = np.zeros((res // 2, res))
    pa, pb = PORTS[port].get("paper", ((190, 40, 36), (190, 40, 36)))
    base = {"iron": (34, 34, 36), "stone": (150, 146, 136), "wood": (104, 70, 44), "brass": (176, 136, 64),
            "paper_a": pa, "paper_b": pb, "roof": (60, 58, 56), "cap": (40, 40, 42)}
    for name, (cx, cy) in TILES.items():
        y0, x0 = cy * t, cx * t
        v, u = np.mgrid[0:t, 0:t] / t
        fine = smooth(rng.normal(0, 1, (t, t)), 1)
        blot = smooth(rng.normal(0, 1, (t, t)), 8)
        c = np.array(base[name], dtype=float) / 255.0
        tile = np.ones((t, t, 3)) * c
        h = 0.1 * fine
        if name == "iron":       # blackened iron with rust bloom and hammer marks
            rust = np.clip(blot * 2 - 0.8, 0, 1)[..., None]
            tile = tile * (1 - 0.5 * rust) + np.array([0.42, 0.22, 0.12]) * 0.5 * rust
            h += 0.3 * smooth(rng.normal(0, 1, (t, t)), 3)
        elif name == "stone":    # granite speckle and chisel courses
            tile = tile * (1 + 0.12 * blot[..., None] + 0.08 * fine[..., None])
            speck = rng.random((t, t)) > 0.92
            tile = np.where(speck[..., None], tile * 0.7, tile)
            course = np.abs((v * 4) % 1 - 0.5) > 0.47
            h += 0.4 * fine - 0.8 * course
            tile = np.where(course[..., None], tile * 0.8, tile)
        elif name == "wood":     # grain along v
            grain = np.sin(u * 80 + 6 * blot) * 0.5 + 0.5
            tile = tile * (0.85 + 0.25 * grain[..., None])
            h += 0.5 * grain
        elif name == "brass":    # tarnish in the recesses
            tile = tile * (1 + 0.15 * blot[..., None])
            pierce = (np.sin(u * 2 * np.pi * 6) * np.sin(v * 2 * np.pi * 6)) > 0.55
            tile = np.where(pierce[..., None], np.array([0.98, 0.78, 0.4]), tile)
            h += 0.8 * pierce
        elif name.startswith("paper"):   # paper over bamboo ribs
            rib = np.abs((v * 8) % 1 - 0.5) > 0.44
            tile = np.where(rib[..., None], tile * 0.7, tile * (1 + 0.05 * fine[..., None]))
            h += 0.6 * rib
        elif name == "roof":     # tile rows
            row = np.abs((v * 6) % 1 - 0.5) > 0.4
            tile = np.where(row[..., None], tile * 0.7, tile)
            h += np.where(row, -0.6, 0.3 * np.sin(u * 40))
        col[y0:y0 + t, x0:x0 + t] = tile
        height[y0:y0 + t, x0:x0 + t] = h
    return np.clip(col, 0, 1) ** 2.2, height


def tile_uv(mat, u, v):
    cx, cy = TILES[mat]
    m = 0.02
    return ((cx + m + (1 - 2 * m) * (u % 1)) / 4, (cy + m + (1 - 2 * m) * min(max(v, 0), 1)) / 2)


class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def lathe(self, profile, mat, sides=8, offset=(0, 0, 0), rot=0.0, scale_xy=(1, 1), cap_top=True, cap_bottom=True):
        """profile: [(radius, z)] bottom to top; revolved around Z at offset."""
        o = Vector(offset)
        rings = []
        for r, z in profile:
            ring = []
            for k in range(sides):
                a = rot + k * 2 * math.pi / sides
                ring.append(self.bm.verts.new(o + Vector((r * math.cos(a) * scale_xy[0], r * math.sin(a) * scale_xy[1], z))))
            rings.append(ring)
        zs = [p[1] for p in profile]
        span = (max(zs) - min(zs)) or 1
        for i in range(len(rings) - 1):
            for k in range(sides):
                k2 = (k + 1) % sides
                f = self.bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
                f.smooth = sides > 6
                for loop, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                    loop[self.uv].uv = tile_uv(mat, kk / sides, (zs[ii] - min(zs)) / span)
        for ring, on, rev in ((rings[0], cap_bottom, True), (rings[-1], cap_top, False)):
            if not on or len(ring) < 3:
                continue
            c = self.bm.verts.new(sum((v.co for v in ring), Vector()) / len(ring))
            for k in range(sides):
                a, b = ring[k], ring[(k + 1) % sides]
                f = self.bm.faces.new((c, b, a) if rev else (c, a, b))
                for loop in f.loops:   # planar disc UVs: no zero-area UV triangles (they break tangents)
                    d = loop.vert.co - c.co
                    rr = max((x.co - c.co).length for x in ring) or 1
                    loop[self.uv].uv = tile_uv(mat, 0.5 + 0.45 * d.x / rr, 0.5 + 0.45 * d.y / rr)
        return rings

    def tube(self, pts, r, mat, sides=6):
        n = len(pts)
        rings = []
        for i, p in enumerate(pts):
            p = Vector(p)
            d = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
            a = d.orthogonal().normalized()
            b = d.cross(a).normalized()
            rings.append([self.bm.verts.new(p + (a * math.cos(k * 2 * math.pi / sides) + b * math.sin(k * 2 * math.pi / sides)) * r)
                          for k in range(sides)])
        for i in range(n - 1):
            for k in range(sides):
                k2 = (k + 1) % sides
                f = self.bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
                f.smooth = True
                for loop, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                    loop[self.uv].uv = tile_uv(mat, kk / sides, ii / (n - 1))

    def box(self, c, size, mat):
        return self.lathe([(size[0] * 0.7071, c[2] - size[2] / 2), (size[0] * 0.7071, c[2] + size[2] / 2)], mat, 4,
                          offset=(c[0], c[1], 0), rot=math.pi / 4, scale_xy=(1, size[1] / size[0]))

    def to_object(self, name, materials):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        for m in materials:
            ob.data.materials.append(m)
        return ob


def scroll(B, origin, side, size, mat):
    """Decorative S-scroll bracket as a thin iron tube in the plane x/z."""
    o = Vector(origin)
    pts = []
    for i in range(14):
        t = i / 13
        a = t * 2.6 * math.pi
        r = size * (0.15 + 0.85 * (1 - t))
        pts.append(o + Vector((side * (size * 0.9 * t + 0.25 * r * math.cos(a)), 0, size * 0.6 * t + 0.25 * r * math.sin(a))))
    B.tube(pts, 0.05, mat, 5)


def iron_lantern(B, G, base_z, w, h, sides, crown):
    """Glazed iron lantern: tapered glass body (separate glass builder G), iron frame, cap and finial."""
    rot = math.pi / sides
    r0, r1 = w * 0.42, w * 0.6
    B.lathe([(r0 * 0.7, base_z - 0.25), (r0 * 0.9, base_z - 0.1), (r0 * 1.05, base_z)], "iron", sides, rot=rot)
    G.lathe([(r0, base_z), (r1, base_z + h)], "cap", sides, rot=rot, cap_top=False, cap_bottom=True)
    for k in range(sides):  # corner bars
        a = rot + k * 2 * math.pi / sides
        B.tube([(r0 * 1.03 * math.cos(a), r0 * 1.03 * math.sin(a), base_z), (r1 * 1.03 * math.cos(a), r1 * 1.03 * math.sin(a), base_z + h)],
               0.04, "iron", 4)
    B.lathe([(r1 * 1.12, base_z + h), (r1 * 1.18, base_z + h + 0.08), (r1 * 0.55, base_z + h + 0.55), (0.12, base_z + h + 0.75)],
            "iron", sides, rot=rot)
    top = base_z + h + 0.75
    if crown == "ball":
        B.lathe([(0.06, top), (0.16, top + 0.12), (0.18, top + 0.24), (0.12, top + 0.38), (0.01, top + 0.45)], "iron", 8)
    elif crown == "spike":
        B.lathe([(0.08, top), (0.13, top + 0.1), (0.02, top + 0.7)], "iron", 6)
    else:  # crown of small spikes
        B.lathe([(0.1, top), (0.22, top + 0.12), (0.22, top + 0.2)], "iron", 8)
        for k in range(6):
            a = k * math.pi / 3
            B.tube([(0.2 * math.cos(a), 0.2 * math.sin(a), top + 0.2), (0.26 * math.cos(a), 0.26 * math.sin(a), top + 0.5)], 0.025, "iron", 3)
    return top


def build(port):
    P = PORTS[port]
    H = P["height"]
    style = P["style"]
    B, G = Builder(), Builder()
    sides = 6 if P.get("hexagonal") else 4
    if style in ("iron_north", "iron_venice", "iron_colonial"):
        if style == "iron_colonial":   # carved or turned wooden post on a stone plinth
            B.lathe([(0.75, 0), (0.75, 0.6), (0.6, 0.7)], "stone", 4, rot=math.pi / 4)
            prof = [(0.32, 0.7), (0.28, 1.4)] + ([(0.34, 1.6), (0.24, 1.9), (0.3, 2.1)] if P.get("carved") else []) + \
                   [(0.22, H * 0.74), (0.3, H * 0.76), (0.18, H * 0.8)]
            B.lathe(prof, "wood", 8)
        else:                          # cast-iron column: plinth, fluted shaft, collar
            B.lathe([(0.55, 0), (0.55, 0.35), (0.42, 0.5), (0.36, 0.9), (0.26, 1.2), (0.2, 1.4)], "iron", 8)
            B.lathe([(0.2, 1.4), (0.16, H * 0.45), (0.19, H * 0.47), (0.14, H * 0.5), (0.12, H * 0.76),
                     (0.2, H * 0.78), (0.14, H * 0.8)], "iron", 8)
            if style == "iron_north":  # ladder rest arms
                B.tube([(-0.55, 0, H * 0.72), (0.55, 0, H * 0.72)], 0.05, "iron", 4)
                B.lathe([(0.08, H * 0.72 - 0.05), (0.08, H * 0.72 + 0.05)], "iron", 6, offset=(-0.6, 0, 0))
                B.lathe([(0.08, H * 0.72 - 0.05), (0.08, H * 0.72 + 0.05)], "iron", 6, offset=(0.6, 0, 0))
            else:                      # Venetian scrolls supporting the lantern
                for s in (-1, 1):
                    scroll(B, (0, 0, H * 0.6), s, 0.9, "iron")
        iron_lantern(B, G, H * 0.8, 1.5, H * 0.13, sides, P.get("crown", "ball"))
    elif style == "iron_iberia":       # post with a swan-neck bracket and a hanging lantern
        B.lathe([(0.5, 0), (0.5, 0.4), (0.3, 0.6), (0.22, 1.0)], "stone", 8)
        B.lathe([(0.15, 1.0), (0.13, H * 0.9), (0.2, H * 0.92), (0.05, H * 0.98)], "iron", 8)
        pts = [(0, 0, H * 0.86)] + [(1.6 * t, 0, H * 0.86 + 0.6 * math.sin(math.pi * t) + 0.1) for t in (0.2, 0.4, 0.6, 0.8, 1.0)]
        B.tube(pts, 0.07, "iron", 5)
        scroll(B, (0.05, 0, H * 0.72), 1, 0.7, "iron")
        hang = Vector((1.6, 0, H * 0.86 + 0.1))
        B.tube([hang, hang - Vector((0, 0, 0.45))], 0.04, "iron", 4)
        base = hang.z - 0.45 - 0.75 - H * 0.12
        B_off = Builder()
        top = iron_lantern(B_off, G, 0, 1.3, H * 0.12, sides, P.get("crown", "ball"))
        # move the hanging lantern geometry under the bracket
        for v in B_off.bm.verts:
            v.co += Vector((1.6, 0, base))
        bm2 = B_off.bm
        tmp = bpy.data.meshes.new("tmp")
        bm2.to_mesh(tmp)
        bm2.free()
        B.bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        for v in G.bm.verts:
            v.co += Vector((1.6, 0, base))
    elif style == "ottoman":           # octagonal stone post, pierced brass lantern with an onion cap
        B.lathe([(1.05, 0), (1.05, 0.5), (0.825, 0.65), (0.6, 0.8)], "stone", 8, rot=math.pi / 8)
        B.lathe([(0.51, 0.8), (0.45, H * 0.6), (0.63, H * 0.62), (0.63, H * 0.66), (0.45, H * 0.68)], "stone", 8, rot=math.pi / 8)
        z0 = H * 0.68
        B.lathe([(0.45, z0), (0.675, z0 + 0.25)], "brass", 6)
        G.lathe([(0.63, z0 + 0.25), (0.825, z0 + 0.9), (0.63, z0 + 1.6)], "cap", 6, cap_bottom=True, cap_top=False)
        B.lathe([(0.705, z0 + 0.25), (0.9, z0 + 0.9), (0.705, z0 + 1.6)], "brass", 6, cap_top=False, cap_bottom=False)
        B.lathe([(0.75, z0 + 1.6), (0.93, z0 + 1.85), (0.75, z0 + 2.15), (0.3, z0 + 2.5), (0.09, z0 + 2.75), (0.15, z0 + 2.9),
                 (0.015, z0 + 3.1)], "brass", 12)
    elif style == "toro":              # kasuga-style granite lantern
        B.lathe([(0.95, 0), (0.95, 0.35), (0.7, 0.5)], "stone", 6)
        B.lathe([(0.32, 0.5), (0.28, 2.2), (0.32, 2.4)], "stone", 8)
        B.lathe([(0.32, 2.4), (0.8, 2.6), (0.8, 2.9), (0.55, 3.0)], "stone", 6)
        G.lathe([(0.45, 3.0), (0.45, 3.9)], "cap", 6, cap_bottom=True, cap_top=True)
        for k in range(6):             # firebox posts around the windows
            a = k * math.pi / 3 + math.pi / 6
            B.box((0.52 * math.cos(a), 0.52 * math.sin(a), 3.45), (0.14, 0.14, 0.9), "stone")
        B.lathe([(0.6, 3.9), (1.25, 4.1), (1.1, 4.35), (0.5, 4.9), (0.3, 5.0)], "stone", 6)       # curved roof
        for k in range(6):             # warabite curls at the roof corners
            a = k * math.pi / 3
            B.lathe([(0.07, 4.05), (0.11, 4.2), (0.04, 4.35)], "stone", 5, offset=(1.25 * math.cos(a), 1.25 * math.sin(a), 0))
        B.lathe([(0.25, 5.0), (0.3, 5.15), (0.2, 5.3), (0.26, 5.5), (0.24, 5.65), (0.01, H)], "stone", 8)   # hoju jewel
    elif style == "paper":             # wooden post, small tiled roof, hanging paper lantern
        B.box((0, 0, 0.25), (0.9, 0.9, 0.5), "stone")
        B.box((0, 0, H * 0.45), (0.32, 0.32, H * 0.82), "wood")
        B.box((0.9, 0, H * 0.82), (2.2, 0.22, 0.22), "wood")
        B.lathe([(1.5, H * 0.86), (1.2, H * 0.93), (0.15, H * 1.0)], "roof", 4, offset=(0.55, 0, 0), rot=math.pi / 4,
                scale_xy=(1.0, 0.8))
        for s in (-1, 1):              # upturned eaves
            B.tube([(0.55 + s * 1.05, -0.85, H * 0.86), (0.55 + s * 1.3, -1.05, H * 0.9)], 0.06, "roof", 4)
            B.tube([(0.55 + s * 1.05, 0.85, H * 0.86), (0.55 + s * 1.3, 1.05, H * 0.9)], 0.06, "roof", 4)
        hx = 1.6
        B.tube([(hx, 0, H * 0.81), (hx, 0, H * 0.72)], 0.03, "wood", 4)
        zc = H * 0.58
        B.lathe([(0.25, zc + 0.95), (0.3, zc + 1.05), (0.1, zc + 1.12)], "cap", 10, offset=(hx, 0, 0))
        prof_a = [(0.3, zc + 0.95), (0.55, zc + 0.75), (0.68, zc + 0.45), (0.7, zc + 0.15)]
        prof_b = [(0.7, zc + 0.15), (0.66, zc - 0.2), (0.52, zc - 0.5), (0.3, zc - 0.7)]
        G.lathe(prof_a, "paper_a", 12, offset=(hx, 0, 0), cap_top=False, cap_bottom=False)
        G.lathe(prof_b, "paper_b", 12, offset=(hx, 0, 0), cap_top=False, cap_bottom=False)
        B.lathe([(0.3, zc - 0.7), (0.32, zc - 0.82), (0.05, zc - 0.85)], "cap", 10, offset=(hx, 0, 0))
        B.tube([(hx, 0, zc - 0.85), (hx, 0, zc - 1.4)], 0.04, "paper_a", 4)   # tassel
    return B, G


def make_material(name, base, mr, nrm, emissive=None, glow=1.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = base
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    t2 = nt.nodes.new("ShaderNodeTexImage")
    t2.image = mr
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t2.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    t3 = nt.nodes.new("ShaderNodeTexImage")
    t3.image = nrm
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.6
    nt.links.new(t3.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if emissive:
        bsdf.inputs["Emission Color"].default_value = (*emissive, 1)
        bsdf.inputs["Emission Strength"].default_value = glow
    return m


def image(name, arr, data=False):
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.pixels.foreach_set(np.concatenate([arr, np.ones((h, w, 1))], axis=2).astype(np.float32).ravel())
    img.pack()
    if data:   # after packing: changing the colour space of an unpacked generated image clears its pixels
        img.colorspace_settings.name = "Non-Color"
    return img


def preview(path, objs, H):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.lens = 50
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scene.collection.objects.link(sun)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.5, 0.62, 1)
    scene.world = w
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 450, 600
    centre = Vector((0.3, 0, H * 0.5))
    cam.location = centre + Vector((H * 0.9, -H * 1.3, H * 0.25))
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", required=True)
    ap.add_argument("--out", default="build/town")
    ap.add_argument("--preview", action="store_true")
    a = ap.parse_args(argv)
    if not __import__("re").fullmatch(r"[a-z][a-z0-9_]*", a.port):
        raise SystemExit("bad port " + a.port)
    ensure_port(a.port)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    H = PORTS[a.port]["height"]
    col, height = atlas(a.port)
    h = smooth(height, 1)
    gy, gx = np.gradient(np.clip(h, -1, 1) * 1.2)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm = nrm / np.linalg.norm(nrm, axis=2, keepdims=True) * 0.5 + 0.5
    metal = np.zeros_like(h)
    rough = np.full_like(h, 0.75)
    tw = h.shape[1] // 4
    metal[:tw, 0:tw] = 0.6               # iron tile
    rough[:tw, 0:tw] = 0.55
    metal[:tw, 3 * tw:4 * tw] = 0.85     # brass tile
    rough[:tw, 3 * tw:4 * tw] = 0.35
    mr = np.stack([np.ones_like(h), rough, metal], axis=2)
    base_img, mr_img, n_img = image("lamp_base", col), image("lamp_mr", mr, True), image("lamp_normal", nrm, True)
    body_mat = make_material("Lamp", base_img, mr_img, n_img)
    glass_col = np.ones((64, 64, 3)) * (np.array([1.0, 0.82, 0.5]) ** 2.2)
    style = PORTS[a.port]["style"]
    B, G = build(a.port)
    body = B.to_object("LampBody", [body_mat])
    if style == "paper":
        glass_mat = make_material("LampGlass", base_img, mr_img, n_img, emissive=(1.0, 0.5, 0.3), glow=0.15)
    else:
        g_img = image("glass", glass_col)
        glass_mat = make_material("LampGlass", g_img, image("glass_mr", np.stack([np.ones((64, 64)), np.full((64, 64), 0.1), np.zeros((64, 64))], axis=2), True),
                                  image("glass_n", np.ones((64, 64, 3)) * np.array([0.5, 0.5, 1.0]), True), emissive=(1.0, 0.75, 0.4))
        for loop_face in G.bm.faces:
            for loop in loop_face.loops:
                loop[G.uv].uv = (0.5, 0.5)
    glass = G.to_object("LampGlass", [glass_mat])
    glb = out / f"{a.port}_street_lamp.glb"
    for o in bpy.context.scene.objects:
        o.select_set(o in (body, glass))
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_image_format="JPEG",
                              export_jpeg_quality=88, export_yup=True)
    raw = glb.read_bytes()
    doc = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
    tris = sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"])
    dims = [round(x, 2) for x in (Vector(body.dimensions) if True else ())]
    problems = []
    if tris > 1500:
        problems.append(f"triangles {tris} > 1500")
    if len(raw) > 2_000_000:
        problems.append("over 2 MB")
    if not all(m.get("pbrMetallicRoughness") for m in doc["materials"]):
        problems.append("material without PBR")
    if "LampGlass" not in [n.get("name") for n in doc["nodes"]]:
        problems.append("no LampGlass node")
    report = dict(port=a.port, asset=f"Town/{a.port}_street_lamp", style=style, triangles=tris, bytes=len(raw),
                  height=H, dimensions=dims, problems=problems)
    if a.preview:
        preview(out / f"{a.port}_street_lamp.png", (body, glass), H)
    (out / f"{a.port}_street_lamp.json").write_text(json.dumps(report))
    print("VIBE_TOWN=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()

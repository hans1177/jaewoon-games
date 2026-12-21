"""Vibe plaza centrepiece generator (Blender 4.2, headless): `Town/<port>_plaza_center` for Mare Essentia.

Follows docs/port_asset_prompts.csv (category=plaza): a 20x20-stud cobbled square with benches and the port's
own centrepiece (market cross, canal quay, fountain, wellhead, sadirvan, dhow quay, temple tank, sampan quay,
zelkova tree, arcades ...). Pivot at ground centre, front -Z (glTF), <= 1,500 triangles, PBR atlas.
PortScene already places `<port>_plaza_center` in the existing plaza slot when it is registered.

  blender -b --factory-startup --python tools/vibe_town_plaza.py -- --port venice --out build/town --preview
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vibe_town_prop as lamp  # noqa: E402

# culture groups shared by many ports (PortScene PROP_GROUP): reuse one port design each
GROUP_DESIGN = {"west": "london", "south": "seville", "levant": "istanbul", "tropical": "busan", "eastasia": "busan", "japan": "venice"}
PORTS = list(GROUP_DESIGN) + ["london", "amsterdam", "rouen", "copenhagen", "gothenburg", "venice", "istanbul", "zanzibar", "calicut",
         "nagasaki", "veracruz", "canton", "seville", "busan", "lisbon"]
TILES = {"cobble": (0, 0), "stone": (1, 0), "wood": (2, 0), "water": (3, 0), "swatch": (0, 1), "azulejo": (1, 1),
         "leaves": (2, 1), "bark": (3, 1)}
SWATCH = {"iron": (40, 40, 42), "rope": (180, 150, 100), "white": (236, 232, 222), "red": (170, 40, 36), "gold": (200, 160, 60),
          "brass": (176, 136, 64), "hull": (96, 66, 40), "sail": (230, 220, 196), "mat": (170, 140, 90), "orange": (230, 130, 30),
          "dark": (50, 44, 40), "green": (60, 100, 50), "blue": (40, 80, 150), "tile_roof": (60, 64, 66), "terracotta": (170, 90, 56),
          "lime": (230, 222, 200)}
SW = list(SWATCH)


def tile_uv(mat, u, v):
    cx, cy = TILES[mat]
    m = 0.02
    return ((cx + m + (1 - 2 * m) * (u % 1)) / 4, (cy + m + (1 - 2 * m) * min(max(v, 0), 1)) / 2)


def sw(name):
    i = SW.index(name)
    return tile_uv("swatch", (i % 4 + 0.5) / 4, (i // 4 + 0.5) / 4)


def atlas(port, res=1024):
    t = res // 4
    rng = np.random.default_rng(sum(map(ord, port)))
    col = np.zeros((res // 2, res, 3))
    height = np.zeros((res // 2, res))
    stone_c = {"west": (160, 156, 146), "south": (220, 204, 170), "levant": (210, 198, 170), "tropical": (180, 150, 116),
               "eastasia": (150, 146, 140), "japan": (140, 138, 132), "istanbul": (206, 196, 176), "calicut": (150, 120, 96), "nagasaki": (140, 138, 132), "busan": (150, 146, 140),
               "seville": (214, 196, 160), "lisbon": (220, 212, 196), "veracruz": (210, 190, 160)}.get(port, (170, 164, 152))
    for name, (cx, cy) in TILES.items():
        v, u = np.mgrid[0:t, 0:t] / t
        fine = lamp.smooth(rng.normal(0, 1, (t, t)), 1)
        blot = lamp.smooth(rng.normal(0, 1, (t, t)), 8)
        h = 0.1 * fine
        if name == "cobble":       # rounded setts with mortar joints
            gu, gv = u * 10, v * 10 + (np.floor(u * 10) % 2) * 0.5
            d = np.maximum(np.abs(gu % 1 - 0.5), np.abs(gv % 1 - 0.5))
            stone = (d < 0.42)
            base = np.array(stone_c) / 255 * (0.85 + 0.2 * blot[..., None])
            tile = np.where(stone[..., None], base * (0.9 + 0.15 * np.sin(np.floor(gu) * 7 + np.floor(gv) * 3))[..., None],
                            np.array([0.32, 0.3, 0.27]))
            h = np.where(stone, 0.5 - d, -0.5)
        elif name == "stone":      # dressed blocks
            joint = (np.abs((v * 4) % 1 - 0.5) > 0.47) | (np.abs((u * 3 + (np.floor(v * 4) % 2) * 0.5) % 1 - 0.5) > 0.48)
            tile = np.array(stone_c) / 255 * (0.95 + 0.1 * blot[..., None] + 0.05 * fine[..., None])
            tile = np.where(joint[..., None], tile * 0.7, tile)
            h += -0.8 * joint + 0.2 * fine
        elif name == "wood":
            grain = np.sin(v * 70 + 5 * blot) * 0.5 + 0.5
            plank = np.abs((u * 5) % 1 - 0.5) > 0.46
            tile = np.array([0.46, 0.32, 0.2]) * (0.8 + 0.3 * grain[..., None])
            tile = np.where(plank[..., None], tile * 0.55, tile)
            h += 0.4 * grain - 0.8 * plank
        elif name == "water":
            ripple = np.sin(u * 40 + 3 * blot) * np.sin(v * 33 - 2 * blot)
            tile = np.array([0.16, 0.34, 0.4]) * (1 + 0.15 * ripple[..., None])
            h += 0.3 * ripple
        elif name == "swatch":
            tile = np.zeros((t, t, 3))
            for i, key in enumerate(SW):
                gx, gy = i % 4, i // 4
                tile[gy * t // 4:(gy + 1) * t // 4, gx * t // 4:(gx + 1) * t // 4] = np.array(SWATCH[key]) / 255
            tile = tile * (1 + 0.04 * fine[..., None])
        elif name == "azulejo":    # blue-and-white tiles
            gu, gv = (u * 6) % 1, (v * 6) % 1
            motif = (np.abs(gu - 0.5) + np.abs(gv - 0.5) < 0.3) | (np.hypot(gu - 0.5, gv - 0.5) < 0.1)
            tile = np.where(motif[..., None], np.array([0.15, 0.3, 0.65]), np.array([0.92, 0.9, 0.84]))
            joint = (gu < 0.03) | (gv < 0.03)
            tile = np.where(joint[..., None], tile * 0.8, tile)
            h += -0.5 * joint
        elif name == "leaves":
            clump = lamp.smooth(rng.normal(0, 1, (t, t)), 2)
            tile = np.array([0.2, 0.36, 0.14]) * (0.75 + 0.5 * (clump > 0)[..., None]) * (1 + 0.1 * blot[..., None])
            h += 0.8 * clump
        else:                      # bark
            ridge = np.sin(u * 50 + 4 * blot) * 0.5 + 0.5
            tile = np.array([0.32, 0.25, 0.18]) * (0.7 + 0.4 * ridge[..., None])
            h += 0.8 * ridge
        col[cy * t:(cy + 1) * t, cx * t:(cx + 1) * t] = tile
        height[cy * t:(cy + 1) * t, cx * t:(cx + 1) * t] = h
    return np.clip(col, 0, 1) ** 2.2, height


class P(lamp.Builder):
    def paint(self, before, colour):
        uvp = sw(colour)
        for f in self.bm.faces:
            if f not in before:
                for loop in f.loops:
                    loop[self.uv].uv = uvp

    def item(self, colour, fn, *args, **kw):
        before = set(self.bm.faces)
        fn(*args, **kw)
        self.paint(before, colour)

    def cube(self, c, size, mat, rot=0.0):
        return self.lathe([(0.7071, c[2] - size[2] / 2), (0.7071, c[2] + size[2] / 2)], mat, 4, offset=(c[0], c[1], 0),
                          rot=math.pi / 4 + rot, scale_xy=(size[0], size[1]))

    def quad(self, pts, mat, uvs=((0, 0), (1, 0), (1, 1), (0, 1))):
        vs = [self.bm.verts.new(p) for p in pts]
        f = self.bm.faces.new(vs)
        for loop, uv in zip(f.loops, uvs):
            loop[self.uv].uv = tile_uv(mat, *uv)


def bench(B, x, y, rot):
    c, s = math.cos(rot), math.sin(rot)
    B.cube((x, y, 0.55), (2.4 * abs(c) + 0.6 * abs(s), 2.4 * abs(s) + 0.6 * abs(c), 0.12), "wood")
    for k in (-1, 1):
        B.cube((x + k * 0.9 * c, y + k * 0.9 * s, 0.27), (0.25, 0.25, 0.5), "stone")


def tree(B, x, y, h, r, orange=False):
    B.tube([(x, y, 0), (x, y, h * 0.35), (x + 0.2, y, h * 0.6)], r * 0.12, "bark", 7)
    blobs = ((0, 0, 0.72, 0.5), (0.35, 0.1, 0.6, 0.36), (-0.3, -0.2, 0.62, 0.36), (0.05, 0.35, 0.85, 0.32))
    for dx, dy, dz, rr in (blobs[:2] if orange else blobs):
        B.lathe([(0.01, h * (dz - rr * 0.6)), (r * rr * 1.6, h * (dz - rr * 0.3)), (r * rr * 1.8, h * dz),
                 (r * rr * 1.3, h * (dz + rr * 0.35)), (0.01, h * (dz + rr * 0.55))], "leaves", 7, offset=(x + dx * r, y + dy * r, 0))
    if orange:
        for k in range(4):
            a = k * 1.6
            B.item("orange", B.lathe, [(0.01, h * 0.62), (0.16, h * 0.62 + 0.15), (0.01, h * 0.62 + 0.3)], "leaves", 4,
                   offset=(x + math.cos(a) * r * 0.75, y + math.sin(a) * r * 0.75, 0))


def boat(B, x, y, length, kind):
    """Small hull lofted as a tube; dhow (lateen sail) or sampan (arched mat roof)."""
    pts = [(x - length / 2 + length * k / 6, y, 0.55 - 0.25 * math.sin(math.pi * k / 6)) for k in range(7)]
    B.item("hull", B.tube, pts, length * 0.11, "wood", 7)
    if kind == "dhow":
        B.item("hull", B.tube, [(x + 0.2, y, 0.6), (x + 0.4, y, 4.2)], 0.07, "wood", 5)
        B.item("sail", B.quad, [(x - 1.8, y, 1.0), (x + 2.6, y, 4.4), (x + 0.4, y, 4.2), (x - 1.0, y, 1.2)], "swatch",
               uvs=[(0.0, 0.0)] * 4)
    else:
        for k in range(4):
            a = math.pi * k / 3
            pass
        B.item("mat", B.lathe, [(0.5, 0.9), (0.5, 1.5)], "wood", 6, offset=(x, y, 0), scale_xy=(2.2, 1.0), cap_top=True, cap_bottom=False)


def build(port):
    group = port
    port = GROUP_DESIGN.get(port, port)
    B = P()
    # cobbled square with a kerb
    quay = port in ("amsterdam", "gothenburg", "copenhagen", "nagasaki", "canton", "zanzibar", "lisbon")
    for i in range(5):              # paving in 4-stud cells so the setts keep their size (atlas tiles do not repeat)
        for j in range(5):
            x0, y0 = -10 + 4 * i, -10 + 4 * j
            if quay and y0 >= 2:
                continue
            if port == "calicut" and abs(x0 + 2) < 6 and abs(y0 + 2) < 6:
                continue
            B.quad([(x0, y0, 0.15), (x0 + 4, y0, 0.15), (x0 + 4, y0 + 4, 0.15), (x0, y0 + 4, 0.15)], "cobble")
    for (x0, y0, x1, y1) in ((-10, -10, 10, -10), (10, -10, 10, 10), (10, 10, -10, 10), (-10, 10, -10, -10)):
        B.quad([(x0, y0, 0.0), (x1, y1, 0.0), (x1, y1, 0.15), (x0, y0, 0.15)], "stone", uvs=((0, 0), (1, 0), (1, 0.05), (0, 0.05)))
    for x, y, rot in ((-7.5, -7.5, math.pi / 4), (7.5, -7.5, -math.pi / 4), (7.5, 7.5, math.pi / 4), (-7.5, 7.5, -math.pi / 4)):
        bench(B, x, y, rot)
    if port == "london":            # market cross on stepped base
        for k, r in enumerate((3.2, 2.5, 1.8)):
            B.lathe([(r, 0.15 + 0.4 * k), (r, 0.55 + 0.4 * k)], "stone", 8, rot=math.pi / 8)
        B.lathe([(0.5, 1.35), (0.4, 6.5), (0.55, 6.8)], "stone", 8)
        B.cube((0, 0, 7.6), (0.3, 0.3, 1.6), "stone")
        B.cube((0, 0, 7.8), (1.1, 0.3, 0.3), "stone")
    elif port in ("amsterdam", "gothenburg", "copenhagen", "nagasaki", "canton", "zanzibar", "lisbon"):
        # quay edge: water channel along the back with mooring posts
        B.quad([(-10, 2, -0.5), (10, 2, -0.5), (10, 10, -0.5), (-10, 10, -0.5)], "water")
        B.quad([(-10, 2, 0.15), (-10, 2, -0.6), (10, 2, -0.6), (10, 2, 0.15)], "stone", uvs=((0, 0), (0, 0.2), (1, 0.2), (1, 0)))
        for x in (-7, -3.5, 0, 3.5, 7):
            B.item("iron" if port != "canton" else "dark", B.lathe, [(0.22, 0.15), (0.2, 0.8), (0.3, 0.9), (0.18, 1.0)], "stone", 6,
                   offset=(x, 1.5, 0))
        if port == "amsterdam":     # wooden quay crane
            B.cube((-4.5, 1.5, 3.0), (0.5, 0.5, 6.0), "wood")
            B.tube([(-4.5, 1.5, 5.5), (-4.5, 5.5, 7.0)], 0.18, "wood", 5)
            B.item("rope", B.tube, [(-4.5, 5.5, 7.0), (-4.5, 5.5, 2.5)], 0.04, "wood", 4)
            B.cube((-4.5, 5.5, 2.2), (0.7, 0.7, 0.6), "wood")
            B.cube((2.5, 1.0, 0.6), (1.2, 1.0, 0.9), "wood")
        elif port == "gothenburg":  # small wooden arched footbridge over the canal
            pts = [(2.0 + 0.0, 1.0 + 9.0 * k / 6, 0.4 + 1.4 * math.sin(math.pi * k / 6)) for k in range(7)]
            for i in range(6):
                (x0, y0, z0), (x1, y1, z1) = pts[i], pts[i + 1]
                B.quad([(x0 - 1.2, y0, z0), (x0 + 1.2, y0, z0), (x1 + 1.2, y1, z1), (x1 - 1.2, y1, z1)], "wood")
            for s in (-1, 1):
                B.tube([(2.0 + s * 1.2, p[1], p[2] + 0.8) for p in pts], 0.06, "wood", 4)
        elif port == "copenhagen":  # anchor and coiled hawser
            B.item("iron", B.tube, [(0, 0, 0.2), (0, 0, 3.0)], 0.15, "stone", 6)
            B.item("iron", B.tube, [(-1.2, 0, 0.9), (-0.8, 0, 0.3), (0, 0, 0.2), (0.8, 0, 0.3), (1.2, 0, 0.9)], 0.13, "stone", 6)
            B.item("iron", B.cube, (0, 0, 2.8), (1.4, 0.25, 0.25), "stone")
            B.item("rope", B.lathe, [(0.5, 0.15), (0.9, 0.3), (0.5, 0.45)], "stone", 10, offset=(3, 1, 0))
        elif port == "nagasaki":    # stone steps down to the water
            for k in range(4):
                B.cube((0, 2.25 + 0.5 * k, 0.0 - 0.15 * k), (6, 0.5, 0.3), "stone")
        elif port == "canton":
            boat(B, -2, 7.0, 5.0, "sampan")
            boat(B, 4, 6.5, 4.0, "sampan")
        elif port == "zanzibar":
            boat(B, 1, 7.0, 6.5, "dhow")
            tree(B, -6, 1, 6.5, 1.4)
        elif port == "lisbon":      # arcade along the front of the river square
            for k in range(5):
                x = -8 + k * 4
                B.cube((x, -4.5, 2.5), (0.7, 0.7, 5.0), "stone")
            B.cube((0, -4.5, 5.4), (17.0, 1.2, 0.8), "stone")
            B.lathe([(0.6, 0.15), (0.45, 1.0), (0.3, 4.5), (0.45, 4.8), (0.01, 5.4)], "stone", 8, offset=(0, 0.5, 0))
    elif port in ("rouen", "seville", "veracruz"):   # fountain (seville tiled, with orange trees)
        rim = "azulejo" if port == "seville" else "stone"
        B.lathe([(3.0, 0.15), (3.0, 0.95), (2.7, 0.95), (2.7, 0.55)], rim, 8, rot=math.pi / 8, cap_top=False)
        B.quad([(-2.6, -2.6, 0.6), (2.6, -2.6, 0.6), (2.6, 2.6, 0.6), (-2.6, 2.6, 0.6)], "water")
        B.lathe([(0.5, 0.6), (0.35, 2.2), (1.3, 2.6), (1.3, 2.8), (0.25, 2.9), (0.2, 3.8), (0.5, 4.0), (0.05, 4.6)], "stone", 8)
        if port == "seville":
            for x, y in ((-6, -2), (6, -2), (-6, 4), (6, 4)):
                tree(B, x, y, 4.5, 1.0, orange=True)
        if port == "veracruz":      # arcade (portales) behind the plaza de armas
            for k in range(6):
                B.cube((-8.5 + k * 3.4, 7.5, 2.2), (0.6, 0.6, 4.4), "stone")
            B.cube((0, 7.5, 4.8), (18.5, 1.0, 0.8), "stone")
            B.item("terracotta", B.quad, [(-9.4, 6.8, 5.2), (9.4, 6.8, 5.2), (9.4, 9.2, 5.9), (-9.4, 9.2, 5.9)], "swatch", uvs=[(0, 0)] * 4)
    elif port == "venice":          # vera da pozzo: carved octagonal wellhead with an iron frame
        B.lathe([(2.0, 0.15), (2.0, 0.45), (1.6, 0.45)], "stone", 8, rot=math.pi / 8)
        B.lathe([(1.3, 0.45), (1.45, 0.7), (1.35, 1.6), (1.5, 1.8), (1.5, 2.0)], "stone", 8, rot=math.pi / 8, cap_top=False)
        B.lathe([(1.15, 2.0), (1.15, 1.2)], "water", 8, rot=math.pi / 8, cap_top=False)
        for s in (-1, 1):
            B.item("iron", B.tube, [(s * 1.2, 0, 2.0), (s * 1.2, 0, 3.6), (s * 0.6, 0, 4.1), (0, 0, 4.2)], 0.06, "stone", 4)
        B.item("iron", B.lathe, [(0.18, 3.7), (0.18, 3.9)], "stone", 6)
        for k in range(4 if group == "venice" else 0):   # flag poles of the Venetian piazza only
            a = k * math.pi / 2 + math.pi / 4
            B.tube([(7 * math.cos(a), 7 * math.sin(a), 0.15), (7 * math.cos(a), 7 * math.sin(a), 6.5)], 0.08, "wood", 5)
    elif port == "istanbul":        # sadirvan: octagonal ablution fountain under a wide eave on columns
        B.lathe([(2.6, 0.15), (2.6, 0.6), (2.2, 0.7)], "stone", 8, rot=math.pi / 8)
        B.lathe([(1.6, 0.7), (1.6, 1.8), (1.3, 1.9)], "stone", 8, rot=math.pi / 8, cap_top=False)
        B.lathe([(1.3, 1.8), (1.3, 1.6)], "water", 8, rot=math.pi / 8, cap_top=False)
        for k in range(8):
            a = k * math.pi / 4 + math.pi / 8
            B.lathe([(0.18, 0.7), (0.16, 3.9), (0.26, 4.1)], "stone", 6, offset=(2.3 * math.cos(a), 2.3 * math.sin(a), 0))
            B.item("brass", B.tube, [(1.62 * math.cos(a), 1.62 * math.sin(a), 1.4), (1.85 * math.cos(a), 1.85 * math.sin(a), 1.3)], 0.04, "stone", 4)
        B.item("tile_roof", B.lathe, [(3.6, 4.1), (3.6, 4.3), (2.0, 5.0), (1.2, 5.6), (0.4, 6.2), (0.05, 6.4)], "stone", 8, rot=math.pi / 8)
        B.item("brass", B.lathe, [(0.08, 6.3), (0.2, 6.6), (0.02, 7.2)], "stone", 6)
    elif port == "calicut":         # temple tank: stepped square pool
        for k in range(4):
            r = 6.0 - k * 1.0
            B.lathe([(r * 1.414, 0.15 - 0.3 * k), (r * 1.414, -0.15 - 0.3 * k)], "stone", 4, rot=math.pi / 4, cap_bottom=False,
                    cap_top=True)
        B.quad([(-2.0, -2.0, -0.95), (2.0, -2.0, -0.95), (2.0, 2.0, -0.95), (-2.0, 2.0, -0.95)], "water")
        for x, y in ((-7.0, 0), (7.0, 0)):   # small lamp pillars (deepastambha)
            B.lathe([(0.4, 0.15), (0.25, 0.6), (0.2, 3.4), (0.5, 3.5), (0.05, 3.9)], "stone", 6, offset=(x, y, 0))
    elif port == "busan":           # zelkova tree with a stone ring seat and a market mat
        B.lathe([(2.3, 0.15), (2.3, 0.7), (1.9, 0.7)], "stone", 10, cap_top=True)
        if group == "tropical":     # tall palm-like crown instead of a broad zelkova
            tree(B, 0, 0, 10.0, 2.2)
        else:
            tree(B, 0, 0, 9.0, 3.2)
        B.item("mat" if group != "eastasia" else "red", B.quad, [(3.5, -5.5, 0.17), (7.5, -5.5, 0.17), (7.5, -2.5, 0.17), (3.5, -2.5, 0.17)], "swatch", uvs=[(0, 0)] * 4)
    return B


def preview(path):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.lens = 30
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.5, 0.62, 1)
    scene.world = w
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 640, 480
    centre = Vector((0, 0, 1.5))
    cam.location = centre + Vector((14, -22, 13))
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", required=True, choices=PORTS)
    ap.add_argument("--out", default="build/town")
    ap.add_argument("--preview", action="store_true")
    a = ap.parse_args(argv)
    lamp.tile_uv = tile_uv
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    B = build(a.port)
    col, height = atlas(a.port)
    h = lamp.smooth(np.clip(height, -1, 1), 1)
    gy, gx = np.gradient(h * 1.2)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm = nrm / np.linalg.norm(nrm, axis=2, keepdims=True) * 0.5 + 0.5
    tw = h.shape[1] // 4
    rough = np.full_like(h, 0.85)
    rough[:tw, 3 * tw:] = 0.08      # water
    mr = np.stack([np.ones_like(h), rough, np.zeros_like(h)], axis=2)
    mat = lamp.make_material("Plaza", lamp.image("plaza_base", col), lamp.image("plaza_mr", mr, True), lamp.image("plaza_normal", nrm, True))
    ob = B.to_object("Plaza", [mat])
    name = f"{a.port}_plaza_center"
    glb = out / f"{name}.glb"
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_image_format="JPEG",
                              export_jpeg_quality=88, export_yup=True)
    raw = glb.read_bytes()
    doc = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
    tris = sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"])
    problems = []
    if tris > 1500:
        problems.append(f"triangles {tris} > 1500")
    if len(raw) > 2_000_000:
        problems.append("over 2 MB")
    report = dict(port=a.port, asset=f"Town/{name}", style="plaza", triangles=tris, bytes=len(raw),
                  dimensions=[round(x, 2) for x in ob.dimensions], problems=problems)
    if a.preview:
        preview(out / f"{name}.png")
    (out / f"{name}.json").write_text(json.dumps(report))
    print("VIBE_TOWN=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()

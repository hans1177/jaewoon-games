"""Vibe town building generator (Blender 4.2, headless): shared culture-group buildings for Mare Essentia.

Owner 2026-12-22: "건물도 제작기 자동 제작, 건축물 너무 많으면 줄여(가공 포함)". Instead of 2,434 per-port slots
(<port>_house_1..3, _bld_*, _workshop_<good>), the game falls back (PortScene.cultureSlot) to one model per culture group:

  <group>_house_1 / _house_2 / _house_3                  cottage, two-storey, three-storey merchant house
  <group>_bld_well / market_stalls / mill / chapel / temple / dock_shed / warehouse / lighthouse
  <group>_workshop_<family>                               11 process families incl. processing goods (PortScene.workshopFamily)

  groups: west south levant tropical eastasia japan   -> 6 x (3 + 8 + 11) = 132 models
Each port still looks different: PortScene tints culture slots per region and places them by its own layout.
Pivot at ground centre, front -Y in Blender (-Z after glTF export), <= 3,000 triangles, PBR atlas (colour, metal-roughness, normal).

  blender -b --factory-startup --python tools/vibe_town_building.py -- --asset west_house_2 --out build/town --preview
"""
import argparse
import json
import math
import os
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vibe_town_prop as lamp  # noqa: E402  (Builder, image, make_material, smooth)

GROUPS = ("west", "south", "levant", "tropical", "eastasia", "japan")
KINDS = ("house_1", "house_2", "house_3", "bld_well", "bld_market_stalls", "bld_mill", "bld_chapel", "bld_temple",
         "bld_dock_shed", "bld_warehouse", "bld_lighthouse")
FAMILIES = ("press", "brewery", "loom", "kiln", "smithy", "carver", "tannery", "fishery", "drying", "saltworks", "dairy")

# group style: wall, trim/timber, roof, accent, base stone, roof form, pitch, eave lift, overhang
STYLE = {
    "west": dict(wall=(232, 222, 198), trim=(70, 48, 32), roof=(112, 64, 50), accent=(40, 70, 60), base=(128, 126, 120),
                 form="gable", pitch=1.0, lift=0.0, over=0.4, timber=True, chimney=True),
    "south": dict(wall=(240, 228, 200), trim=(120, 84, 52), roof=(186, 94, 58), accent=(50, 100, 70), base=(196, 178, 140),
                  form="gable", pitch=0.42, lift=0.0, over=0.5, shutters=True, balcony=True),
    "levant": dict(wall=(222, 202, 162), trim=(110, 76, 48), roof=(214, 196, 156), accent=(40, 110, 140), base=(186, 166, 126),
                   form="flat", pitch=0.0, lift=0.0, over=0.0, parapet=True, arches=True),
    "tropical": dict(wall=(176, 136, 92), trim=(92, 64, 40), roof=(170, 140, 84), accent=(190, 120, 50), base=(120, 96, 70),
                     form="thatch", pitch=1.15, lift=0.0, over=1.0, stilts=True),
    "eastasia": dict(wall=(236, 232, 220), trim=(160, 34, 30), roof=(70, 74, 78), accent=(200, 160, 50), base=(120, 120, 118),
                     form="gable", pitch=0.6, lift=0.45, over=0.9, posts=True),
    "japan": dict(wall=(236, 230, 214), trim=(60, 46, 36), roof=(58, 62, 70), accent=(150, 40, 36), base=(130, 128, 122),
                  form="gable", pitch=0.65, lift=0.25, over=0.9, veranda=True),
}

TILES = {"wall": (0, 0), "stone": (1, 0), "roof": (2, 0), "wood": (3, 0), "swatch": (0, 1), "thatch": (1, 1), "brick": (2, 1),
         "metal": (3, 1)}
SWATCH = {"dark": (34, 30, 28), "glass": (60, 78, 96), "white": (240, 238, 232), "gold": (212, 170, 64), "copper": (180, 104, 60),
          "iron": (70, 72, 76), "red": (170, 40, 34), "blue": (40, 80, 150), "green": (60, 110, 60), "cloth_a": (190, 60, 50),
          "cloth_b": (230, 200, 120), "cloth_c": (60, 90, 150), "barrel": (120, 80, 46), "hay": (210, 180, 100), "salt": (246, 246, 242),
          "fish": (170, 166, 150), "hide": (150, 100, 60), "cheese": (228, 186, 70), "coal": (36, 34, 34), "log": (130, 92, 58),
          "spice_r": (180, 70, 30), "spice_y": (220, 170, 40), "spice_g": (110, 120, 50), "leaf": (70, 110, 50), "water": (60, 100, 120),
          "fire": (240, 140, 40), "trim": (0, 0, 0), "accent": (0, 0, 0), "base": (0, 0, 0), "wallc": (0, 0, 0), "roofc": (0, 0, 0),
          "plaster": (250, 248, 240)}
SW_KEYS = list(SWATCH)


# 바이브 튜너(tools/vibe_tuner.py --generator building)가 찾은 문화권별 형태 수치(지붕 경사·처마 길이·처마 들림)만 덮어쓴다.
# 색과 지붕 형식·정체성 플래그는 절대 바꾸지 않는다. VIBE_TUNE={"west": {...}} 는 튜너 시험용.
TUNABLE = ("pitch", "over", "lift")


def _apply_tune():
    if os.environ.get("VIBE_TUNE_BASE"):   # 튜너가 손으로 쓴 원래 수치를 읽을 때
        return
    path = Path(__file__).resolve().parent / "vibe_tuned" / "building.json"
    try:
        tuned = json.loads(path.read_text()) if path.exists() else {}
        trial = json.loads(os.environ.get("VIBE_TUNE") or "{}")
    except ValueError:
        return
    for group, st in STYLE.items():
        for k, v in {**tuned.get(group, {}).get("params", {}), **(trial.get(group) or {})}.items():
            if k in TUNABLE and isinstance(v, (int, float)) and isinstance(st.get(k), (int, float)):
                st[k] = float(v)


_apply_tune()

def tile_uv(mat, u, v):
    cx, cy = TILES[mat]
    m = 0.02
    return ((cx + m + (1 - 2 * m) * (u % 1)) / 4, (cy + m + (1 - 2 * m) * min(max(v, 0), 1)) / 2)


lamp.tile_uv = tile_uv


def swatch_uv(name):
    i = SW_KEYS.index(name)
    gx, gy = i % 8, i // 8
    return tile_uv("swatch", (gx + 0.5) / 8, (gy + 0.5) / 8)


def atlas(group, res=1024):
    st = STYLE[group]
    t = res // 4
    rng = np.random.default_rng(sum(map(ord, group)))
    col = np.zeros((res // 2, res, 3))
    height = np.zeros((res // 2, res))
    rgb = lambda c: np.array(c) / 255
    for name, (cx, cy) in TILES.items():
        v, u = np.mgrid[0:t, 0:t] / t
        fine = lamp.smooth(rng.normal(0, 1, (t, t)), 1)
        blot = lamp.smooth(rng.normal(0, 1, (t, t)), 8)
        h = 0.1 * fine
        if name == "wall":         # plaster / mud render: soft blotches, darker grime at the foot (v=0)
            tile = rgb(st["wall"]) * (1 + 0.07 * blot[..., None] + 0.03 * fine[..., None])
            tile = tile * (0.82 + 0.18 * np.clip(v / 0.25, 0, 1))[..., None]
            h += 0.25 * blot
        elif name == "stone":      # coursed ashlar blocks
            row = np.floor(v * 6)
            joint = (np.abs((v * 6) % 1 - 0.5) > 0.44) | (np.abs(((u * 4 + row * 0.5) % 1) - 0.5) > 0.46)
            tile = rgb(st["base"]) * (1 + 0.12 * blot[..., None]) * (0.9 + 0.2 * ((row * 7) % 3 / 3))[..., None]
            tile = np.where(joint[..., None], tile * 0.55, tile)
            h += np.where(joint, -0.8, 0.3 * blot)
        elif name == "roof":       # tile courses (rows along v) with alternating tabs
            row = np.abs((v * 10) % 1 - 0.5) > 0.4
            tab = np.abs(((u * 12 + np.floor(v * 10) * 0.5) % 1) - 0.5) > 0.45
            tile = rgb(st["roof"]) * (1 + 0.1 * blot[..., None]) * (0.9 + 0.1 * np.sin(u * 75)[..., None])
            tile = np.where((row | tab)[..., None], tile * 0.6, tile)
            h += np.where(row | tab, -0.7, 0.4 * np.sin(u * 75))
        elif name == "wood":       # planks
            grain = np.sin(v * 60 + 5 * blot) * 0.5 + 0.5
            plank = np.abs((u * 5) % 1 - 0.5) > 0.46
            tile = rgb(st["trim"]) * 1.35 * (0.8 + 0.3 * grain[..., None])
            tile = np.where(plank[..., None], tile * 0.55, tile)
            h += 0.4 * grain - 0.8 * plank
        elif name == "thatch":
            straw = np.sin(u * 220 + 3 * blot) * 0.5 + 0.5
            layer = np.abs((v * 6) % 1 - 0.5) > 0.42
            tile = rgb(st["roof"] if st["form"] == "thatch" else (170, 140, 84)) * (0.7 + 0.4 * straw[..., None])
            tile = np.where(layer[..., None], tile * 0.7, tile)
            h += 0.7 * straw - 0.5 * layer
        elif name == "brick":
            row = np.floor(v * 12)
            joint = (np.abs((v * 12) % 1 - 0.5) > 0.4) | (np.abs(((u * 6 + row * 0.5) % 1) - 0.5) > 0.45)
            tile = rgb((150, 76, 54) if group != "eastasia" else (110, 112, 114)) * (1 + 0.12 * blot[..., None])
            tile = np.where(joint[..., None], np.array([0.75, 0.72, 0.66]), tile)
            h += np.where(joint, -0.6, 0.2 * fine)
        elif name == "swatch":
            tile = np.zeros((t, t, 3))
            fixed = {"trim": st["trim"], "accent": st["accent"], "base": st["base"], "wallc": st["wall"], "roofc": st["roof"]}
            for i, key in enumerate(SW_KEYS):
                gx, gy = i % 8, i // 8
                tile[gy * t // 8:(gy + 1) * t // 8, gx * t // 8:(gx + 1) * t // 8] = rgb(fixed.get(key, SWATCH[key]))
            tile = tile * (1 + 0.04 * fine[..., None])
        else:                      # metal
            tile = np.array([0.46, 0.5, 0.54]) * (1 + 0.1 * blot[..., None])     # 납·청동 지붕 회청색(검게 보이지 않게)
            h += 0.2 * blot
        col[cy * t:(cy + 1) * t, cx * t:(cx + 1) * t] = tile
        height[cy * t:(cy + 1) * t, cx * t:(cx + 1) * t] = h
    return np.clip(col, 0, 1) ** 2.2, height


class B_(lamp.Builder):
    def paint(self, before, colour):
        uvp = swatch_uv(colour)
        for f in self.bm.faces:
            if f not in before:
                for loop in f.loops:
                    loop[self.uv].uv = uvp

    def item(self, colour, fn, *args, **kw):
        before = set(self.bm.faces)
        fn(*args, **kw)
        self.paint(before, colour)

    def cube(self, c, size, mat, rot=0.0):
        sx, sy, sz = size
        return self.lathe([(0.7071, c[2] - sz / 2), (0.7071, c[2] + sz / 2)], mat, 4, offset=(c[0], c[1], 0),
                          rot=math.pi / 4 + rot, scale_xy=(sx, sy), cap_bottom=False)

    def col(self, colour, c, size):
        self.item(colour, self.cube, c, size, "swatch")

    def quad(self, pts, mat, uvs=((0, 0), (1, 0), (1, 1), (0, 1))):
        vs = [self.bm.verts.new(p) for p in pts]
        f = self.bm.faces.new(vs)
        for loop, uvv in zip(f.loops, uvs):
            loop[self.uv].uv = tile_uv(mat, uvv[0] * 0.999, uvv[1]) if mat != "swatch" else swatch_uv("dark")
        return f


# --------------------------------------------------------------------------- parts ---
def roof(B, st, w, d, z, mat=None, pitch=None, over=None, lift=None, hip=False):
    """Gable (ridge along X) or hip roof over a w x d footprint at eave height z, with thickness and eave lift."""
    mat = mat or ("thatch" if st["form"] == "thatch" else "roof")
    pitch = st["pitch"] if pitch is None else pitch
    over = st["over"] if over is None else over
    lift = st["lift"] if lift is None else lift
    W, D = w / 2 + over, d / 2 + over
    rz = z + pitch * d / 2
    thick = 0.35 if mat == "thatch" else 0.14
    inset = (D * 0.8 if hip else 0.0)
    P = [(-W, -D, z + lift), (W, -D, z + lift), (W - inset, 0, rz), (-W + inset, 0, rz), (-W, D, z + lift), (W, D, z + lift)]
    if lift:   # upturned eaves: corners rise more than the middle of the eave
        P = [(x, y, zz + (0.25 * lift if abs(x) == W else -0.3 * lift if abs(y) == D else 0)) for x, y, zz in P]
    top = [B.bm.verts.new(p) for p in P]
    bot = [B.bm.verts.new((p[0], p[1], p[2] - thick)) for p in P]
    for q in ((0, 1, 2, 3), (3, 2, 5, 4)):
        for layer, rev in ((top, False), (bot, True)):
            fv = [layer[i] for i in q]
            f = B.bm.faces.new(fv[::-1] if rev else fv)
            for loop, uvv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                loop[B.uv].uv = tile_uv(mat, uvv[0] * 0.999, uvv[1])
    for a, b in ((0, 1), (4, 5)):
        f = B.bm.faces.new((top[a], top[b], bot[b], bot[a]) if a == 0 else (top[b], top[a], bot[a], bot[b]))
        for loop in f.loops:
            loop[B.uv].uv = tile_uv(mat, 0.5, 0.05)
    for side in ((0, 3, 4), (1, 2, 5)):    # gable ends / hip ends
        if hip:
            for layer, rev in ((top, side[0] == 1), (bot, side[0] == 0)):
                fv = [layer[i] for i in side]
                f = B.bm.faces.new(fv if rev else fv[::-1])
                for loop, uvv in zip(f.loops, ((0, 0), (0.5, 1), (1, 0))):
                    loop[B.uv].uv = tile_uv(mat, uvv[0], uvv[1])
        else:
            fv = [top[i] for i in side]
            f = B.bm.faces.new(fv if side[0] == 1 else fv[::-1])
            for loop in f.loops:
                loop[B.uv].uv = tile_uv("wall" if mat != "thatch" else "wood", 0.5, 0.7)
    if not hip and mat != "thatch":    # ridge cap
        B.item("roofc", B.cube, (0, 0, rz + 0.05), (2 * (W - inset) + 0.1, 0.35, 0.2), "swatch")
    return rz


def gable_walls(B, w, d, z, pitch):
    """Fill the triangle under a gable roof at both ends (wall material)."""
    rz = z + pitch * d / 2
    for x in (-w / 2, w / 2):
        vs = [B.bm.verts.new(p) for p in ((x, -d / 2, z), (x, d / 2, z), (x, 0, rz))]
        f = B.bm.faces.new(vs if x > 0 else vs[::-1])
        for loop, uvv in zip(f.loops, ((0, 0.6), (1, 0.6), (0.5, 1))):
            loop[B.uv].uv = tile_uv("wall", *uvv)


def window(B, st, x, y, z, w=0.9, h=1.2, face=-1, arch=False):
    """Window on a wall plane at y (face -1 = front, +1 = back): dark glass, frame, sill, shutters or lattice."""
    yy = y + face * 0.04
    B.col("glass", (x, yy, z), (w, 0.08, h))
    B.col("trim", (x, yy + face * 0.03, z - h / 2 - 0.06), (w + 0.25, 0.18, 0.12))        # sill
    B.col("trim", (x, yy + face * 0.03, z + h / 2 + 0.06), (w + 0.2, 0.12, 0.12))         # lintel
    B.col("trim", (x, yy + face * 0.05, z), (0.08, 0.06, h))                              # mullion
    if arch:
        B.item("trim", B.lathe, [(w * 0.5, 0), (w * 0.5, 0.05)], "swatch", 8, offset=(x, yy + face * 0.02, z + h / 2), cap_bottom=False)
    if st.get("shutters"):
        for s in (-1, 1):
            B.col("accent", (x + s * (w / 2 + 0.25), yy + face * 0.02, z), (0.45, 0.06, h))
    if st.get("posts") or st.get("veranda"):   # lattice
        for k in (-1, 1):
            B.col("trim", (x, yy + face * 0.05, z + k * h * 0.25), (w, 0.05, 0.05))


def door(B, st, x, y, z0=0.0, w=1.2, h=2.2, face=-1, colour="trim"):
    yy = y + face * 0.04
    B.col("dark", (x, yy, z0 + h / 2), (w, 0.08, h))
    B.col(colour, (x, yy + face * 0.03, z0 + h / 2 - 0.05), (w - 0.15, 0.05, h - 0.15))
    B.col("trim", (x, yy + face * 0.05, z0 + h + 0.1), (w + 0.4, 0.15, 0.2))
    if st.get("arches"):
        B.item("trim", B.lathe, [(w * 0.55, 0), (w * 0.55, 0.06)], "swatch", 8, offset=(x, yy + face * 0.02, z0 + h), cap_bottom=False)


def timber_frame(B, w, d, z0, h):
    """Half-timbering: posts, rails and braces on the front and sides."""
    for x in np.linspace(-w / 2, w / 2, 4):
        B.col("trim", (x, -d / 2 - 0.04, z0 + h / 2), (0.16, 0.08, h))
    B.col("trim", (0, -d / 2 - 0.04, z0 + 0.08), (w, 0.08, 0.16))
    B.col("trim", (0, -d / 2 - 0.04, z0 + h - 0.08), (w, 0.08, 0.16))
    for x0 in (-w / 2, w / 4):
        B.col("trim", (x0 + w / 8, -d / 2 - 0.05, z0 + h / 2), (0.12, 0.06, h * 0.9), )


def body(B, st, w, d, h, z0=0.0, mat="wall"):
    """Walls as a closed box with a stone plinth."""
    B.cube((0, 0, z0 + h / 2), (w, d, h), mat)
    B.cube((0, 0, z0 + 0.3), (w + 0.12, d + 0.12, 0.6), "stone")


def flat_top(B, st, w, d, z):
    B.cube((0, 0, z + 0.1), (w + 0.2, d + 0.2, 0.2), "wall")
    if st.get("parapet"):
        for (cx, cy, sx, sy) in ((0, -d / 2, w + 0.2, 0.25), (0, d / 2, w + 0.2, 0.25), (-w / 2, 0, 0.25, d), (w / 2, 0, 0.25, d)):
            B.cube((cx, cy, z + 0.55), (sx, sy, 0.7), "wall")
        for x in np.linspace(-w / 2 + 0.6, w / 2 - 0.6, 5):   # crenel-like merlons
            B.cube((x, -d / 2, z + 1.0), (0.35, 0.28, 0.3), "wall")


def stilts(B, w, d, h):
    for x in (-w / 2 + 0.3, 0, w / 2 - 0.3):
        for y in (-d / 2 + 0.3, d / 2 - 0.3):
            B.item("trim", B.lathe, [(0.18, 0), (0.16, h)], "swatch", 6, offset=(x, y, 0))
    B.cube((0, -d / 2 - 0.7, h - 0.1), (w, 1.4, 0.2), "wood")    # front platform
    for k in range(4):                                             # ladder steps
        B.col("trim", (0, -d / 2 - 1.5 - k * 0.15, h - 0.3 - k * h / 4), (1.0, 0.25, 0.08))


def chimney(B, x, y, z, h=1.8):
    B.cube((x, y, z + h / 2), (0.7, 0.7, h), "brick")
    B.col("dark", (x, y, z + h + 0.05), (0.5, 0.5, 0.1))


def house(B, st, group, tier, rng):
    w, d = (6.0, 5.0) if tier == 1 else (7.0, 6.0) if tier == 2 else (8.5, 7.0)
    storey = 3.0
    floors = tier
    z0 = 2.0 if st.get("stilts") else 0.0
    if st.get("stilts"):
        stilts(B, w, d, z0)
        floors = 1
        w, d = w * (1 + 0.15 * (tier - 1)), d * (1 + 0.1 * (tier - 1))
    h = storey * floors
    body(B, st, w, d, h, z0, "wood" if group == "tropical" else "wall")
    if group == "japan":   # dark wooden lower band
        B.cube((0, 0, z0 + 0.9), (w + 0.05, d + 0.05, 1.2), "wood")
    for f in range(floors):
        zc = z0 + f * storey + storey * 0.55
        n = 2 + (tier >= 2) + (tier == 3)
        for i in range(n):
            x = -w / 2 + w * (i + 0.5) / n
            if f == 0 and i == n // 2:
                door(B, st, x, -d / 2, z0)
            else:
                window(B, st, x, -d / 2, zc, arch=bool(st.get("arches")))
            if f > 0 or i != n // 2:
                window(B, st, x, d / 2, zc, face=1)
        if f > 0:   # string course between floors
            B.col("trim", (0, -d / 2 - 0.05, z0 + f * storey), (w + 0.1, 0.12, 0.16))
    if st.get("timber") and tier >= 2:
        timber_frame(B, w, d, z0 + storey, h - storey)
    if st.get("balcony") and tier >= 2:
        B.cube((0, -d / 2 - 0.5, z0 + storey + 0.1), (w * 0.5, 1.0, 0.15), "stone")
        for k in range(7):
            B.col("iron", (-w * 0.25 + k * w * 0.5 / 6, -d / 2 - 0.95, z0 + storey + 0.6), (0.05, 0.05, 0.9))
        B.col("iron", (0, -d / 2 - 0.95, z0 + storey + 1.05), (w * 0.5, 0.06, 0.06))
    if st.get("posts"):     # red lacquer columns along the front
        for x in np.linspace(-w / 2 + 0.3, w / 2 - 0.3, 4):
            B.item("trim", B.lathe, [(0.16, z0), (0.16, z0 + h)], "swatch", 6, offset=(x, -d / 2 - 0.6, 0))
    if st.get("veranda"):
        B.cube((0, -d / 2 - 0.6, z0 + 0.4), (w, 1.2, 0.15), "wood")
    if st["form"] == "flat":
        flat_top(B, st, w, d, z0 + h)
        if tier >= 2:     # roof kiosk + wind catcher
            B.cube((w / 4, d / 4, z0 + h + 1.0), (2.0, 2.0, 1.8), "wall")
            B.cube((w / 4, d / 4, z0 + h + 2.2), (0.9, 0.9, 1.2), "wall")
    else:
        hip = group in ("eastasia", "japan") and tier >= 2
        if not hip:
            gable_walls(B, w, d, z0 + h, st["pitch"])
        else:   # hip roof: close the attic under the sloped ends with a low box
            B.cube((0, 0, z0 + h + 0.3), (w, d, 0.6), "wall")
        roof(B, st, w, d, z0 + h, hip=hip)
        if st.get("chimney"):
            chimney(B, w / 3, d / 5, z0 + h + st["pitch"] * d / 4)
        if group == "eastasia" and tier == 3:     # second eave skirt
            roof(B, st, w + 0.6, d + 0.6, z0 + storey, pitch=0.25, over=0.6, lift=0.3, hip=True)
    return h


def well(B, st, group):
    B.lathe([(1.2, 0), (1.25, 0.9), (1.05, 0.95), (1.0, 0.2)], "stone", 12)
    B.item("water", B.lathe, [(1.0, 0.5), (1.0, 0.52)], "swatch", 12, cap_bottom=False)
    for x in (-1.1, 1.1):
        B.cube((x, 0, 1.5), (0.2, 0.2, 3.0), "wood")
    B.item("trim", B.tube, [(-1.2, 0, 2.6), (1.2, 0, 2.6)], 0.1, "swatch", 6)
    B.item("barrel", B.lathe, [(0.22, 1.5), (0.26, 1.75), (0.22, 2.0)], "swatch", 8)
    B.item("iron", B.tube, [(0, 0, 2.6), (0, 0, 2.0)], 0.02, "swatch", 3)
    if st["form"] == "flat":
        B.item("trim", B.lathe, [(1.6, 3.0), (0.2, 3.8)], "swatch", 8)        # small dome canopy
    else:
        roof(B, st, 2.6, 2.4, 3.0, pitch=0.8, over=0.3, lift=st["lift"] * 0.5)


def market(B, st, group):
    for i, x in enumerate((-4.5, 0, 4.5)):
        W, D, top = 3.6, 1.8, 1.1
        B.cube((x, 0, top), (W, D, 0.12), "wood")
        B.cube((x, -D / 2, top / 2), (W, 0.1, top), "wood")
        for px in (x - W / 2, x + W / 2):
            for py in (-D / 2 - 0.4, D / 2 + 0.4):
                B.cube((px, py, 1.4), (0.14, 0.14, 2.8), "wood")
        cloth = ("cloth_a", "cloth_b", "cloth_c")[i]
        if st["form"] in ("thatch",) or group in ("eastasia", "japan"):
            B.item(cloth if group != "tropical" else "hay", B.quad, [(x - W / 2 - 0.2, -D / 2 - 0.8, 2.6), (x + W / 2 + 0.2, -D / 2 - 0.8, 2.6),
                                                                  (x + W / 2 + 0.2, D / 2 + 0.6, 3.3), (x - W / 2 - 0.2, D / 2 + 0.6, 3.3)], "swatch")
        else:
            B.item(cloth, B.quad, [(x - W / 2 - 0.2, -D / 2 - 0.9, 2.5), (x + W / 2 + 0.2, -D / 2 - 0.9, 2.5),
                                   (x + W / 2 + 0.2, D / 2 + 0.6, 3.2), (x - W / 2 - 0.2, D / 2 + 0.6, 3.2)], "swatch")
        for k in range(3):     # produce heaps and crates
            B.item(("spice_r", "spice_y", "leaf")[(i + k) % 3], B.lathe, [(0.35, top + 0.06), (0.05, top + 0.45)], "swatch", 7,
                   offset=(x - 1.1 + k * 1.1, 0.1, 0))
        B.item("barrel", B.cube, (x + 1.2, -D / 2 - 0.6, 0.35), (0.6, 0.6, 0.7), "swatch")


def mill(B, st, group):
    if group in ("west", "south", "levant"):    # windmill: tapered tower, cap, four lattice sails
        prof = [(2.4, 0), (2.2, 3), (1.8, 7), (1.6, 8.5)]
        B.lathe(prof, "wall" if group != "west" else "stone", 10)
        door(B, st, 0, -2.3, 0)
        window(B, st, 0, -1.95, 5.0, 0.6, 0.8)
        if group == "levant" or group == "south":
            B.lathe([(1.7, 8.5), (1.2, 9.6), (0.1, 10.3)], "roof", 10)
        else:
            B.lathe([(1.7, 8.5), (1.5, 9.4), (0.2, 10.4)], "thatch", 10)
        hub = Vector((0, -1.9, 9.0))
        B.item("trim", B.tube, [hub, hub + Vector((0, -0.7, 0))], 0.25, "swatch", 6)
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            dirv = Vector((math.cos(a), 0, math.sin(a)))
            tip = hub + Vector((0, -0.6, 0)) + dirv * 5.0
            B.item("trim", B.tube, [hub + Vector((0, -0.6, 0)), tip], 0.08, "swatch", 4)
            side = Vector((-math.sin(a), 0, math.cos(a)))
            c0, c1 = hub + Vector((0, -0.65, 0)) + dirv * 1.2, tip
            B.item("cloth_b" if group != "west" else "white", B.quad, [c0, c1, c1 + side * 1.1, c0 + side * 1.1], "swatch")
    else:                                       # water mill: house with a big wheel in a race
        house(B, st, group, 1, random.Random(1))
        c = Vector((3.4, 0, 1.8))
        B.item("water", B.cube, (3.4, 0, 0.1), (1.4, 6.0, 0.2), "swatch")
        rim = [c + Vector((0, 1.7 * math.cos(k * math.pi / 8), 1.7 * math.sin(k * math.pi / 8))) for k in range(17)]
        for dx in (-0.35, 0.35):
            B.item("trim", B.tube, [p + Vector((dx, 0, 0)) for p in rim], 0.08, "swatch", 4)
        for k in range(8):
            a = k * math.pi / 4
            B.item("trim", B.cube, (3.4, 1.4 * math.cos(a), 1.8 + 1.4 * math.sin(a)), (0.75, 0.1, 0.55), "swatch", )
        B.item("iron", B.tube, [c + Vector((-0.6, 0, 0)), c + Vector((0.6, 0, 0))], 0.12, "swatch", 6)


def sacred(B, st, group, big):
    s = 1.35 if big else 1.0
    if group in ("west", "south"):              # church: nave, tower with spire/belfry, rose or arched windows
        w, d, h = 7 * s, 13 * s, 6.5 * s
        B.cube((0, 0, h / 2), (w, d, h), "stone" if group == "west" else "wall")
        gable_walls(B, w, d, h, 0.9)
        # nave runs along Y: build roof rotated by swapping footprint (ridge along X is fine for a wide hall)
        roof(B, st, w, d, h, pitch=0.9, over=0.3)
        for y in np.linspace(-d / 2 + 2, d / 2 - 2, 3):
            for x in (-w / 2, w / 2):
                B.col("glass", (x - 0.02 * np.sign(x), y, h * 0.55), (0.1, 0.9, 2.4))
        door(B, st, 0, -d / 2, 0, 1.8, 3.2)
        tw = 3.2 * s
        th = h + 6 * s
        B.cube((0, -d / 2 - tw / 2 + 0.2, th / 2), (tw, tw, th), "stone" if group == "west" else "wall")
        for x in (-tw / 2, tw / 2):
            B.col("dark", (x - 0.02 * np.sign(x), -d / 2 - tw / 2 + 0.2, th - 1.4), (0.1, 0.8, 1.6))
        B.col("dark", (0, -d / 2 - tw + 0.15, th - 1.4), (0.8, 0.1, 1.6))
        if group == "west":
            B.lathe([(tw * 0.72, th), (0.05, th + 5 * s)], "roof", 8, offset=(0, -d / 2 - tw / 2 + 0.2, 0), rot=math.pi / 8)
        else:
            B.lathe([(tw * 0.55, th), (tw * 0.5, th + 0.8), (0.1, th + 2.4 * s)], "roof", 8, offset=(0, -d / 2 - tw / 2 + 0.2, 0))
        B.item("gold" if big else "iron", B.cube, (0, -d / 2 - tw / 2 + 0.2, th + (5.6 if group == "west" else 2.9) * s), (0.1, 0.1, 1.0), "swatch")
    elif group == "levant":                     # mosque: prayer hall, dome on drum, minaret
        w, d, h = 10 * s, 10 * s, 5 * s
        B.cube((0, 0, h / 2), (w, d, h), "wall")
        flat_top(B, st, w, d, h)
        r = 3.6 * s
        B.lathe([(r * 1.05, h), (r * 1.05, h + 1.2)], "wall", 16)
        B.item("accent" if big else "wallc", B.lathe, [(r, h + 1.2), (r * 0.98, h + 1.2 + r * 0.45), (r * 0.8, h + 1.2 + r * 0.8),
                                                     (r * 0.45, h + 1.2 + r * 1.02), (0.05, h + 1.2 + r * 1.12)], "swatch", 16)
        B.item("gold", B.tube, [(0, 0, h + 1.2 + r * 1.1), (0, 0, h + 2.2 + r * 1.1)], 0.06, "swatch", 4)
        for i in range(5):
            x = -w / 2 + w * (i + 0.5) / 5
            door(B, st, x, -d / 2, 0, 1.2, 2.6) if i == 2 else window(B, st, x, -d / 2, 2.4, 0.9, 1.6, arch=True)
        mx = w / 2 + 1.2
        B.lathe([(1.0, 0), (0.9, 10 * s), (1.2, 10 * s + 0.3), (0.8, 10.6 * s), (0.75, 12.5 * s), (0.05, 14 * s)], "wall", 8,
                offset=(mx, -d / 2 + 1, 0))
        B.item("trim", B.lathe, [(1.25, 10 * s), (1.25, 10 * s + 0.25)], "swatch", 8, offset=(mx, -d / 2 + 1, 0), cap_bottom=False)
    elif group in ("eastasia", "japan"):        # temple hall on a podium, multi-eave; big = pagoda beside the hall
        w, d, h = 9 * s, 7 * s, 4 * s
        B.cube((0, 0, 0.6), (w + 2, d + 2, 1.2), "stone")
        for k in range(4):
            B.cube((0, -d / 2 - 1.2 - k * 0.3, 0.15 + k * 0.28), (3.0, 0.4, 0.3), "stone")
        B.cube((0, 0, 1.2 + h / 2), (w, d, h), "wall")
        for x in np.linspace(-w / 2, w / 2, 6):
            B.item("trim", B.lathe, [(0.22, 1.2), (0.22, 1.2 + h)], "swatch", 6, offset=(x, -d / 2 - 0.3, 0))
        door(B, st, 0, -d / 2, 1.2, 2.0, 2.8, colour="trim")
        roof(B, st, w + 0.6, d + 0.6, 1.2 + h, pitch=0.25, over=1.0, lift=st["lift"] + 0.3, hip=True)
        roof(B, st, w - 1, d - 1, 1.2 + h + 1.6, pitch=0.7, over=0.9, lift=st["lift"] + 0.3, hip=True)
        if big:
            px = w / 2 + 4
            for k in range(4 if group == "eastasia" else 3):
                ww = 4.2 - k * 0.7
                z = 1.2 + k * 3.0
                B.cube((px, 0, z + 1.2), (ww, ww, 2.4), "wall")
                B.item("trim", B.cube, (px, -ww / 2 - 0.03, z + 1.2), (0.9, 0.06, 1.6), "swatch")
                before = set(B.bm.verts)
                roof(B, st, ww, ww, z + 2.4, pitch=0.3, over=0.9, lift=st["lift"] + 0.2, hip=True)
                for v in B.bm.verts:
                    if v not in before:
                        v.co.x += px
            B.item("gold", B.lathe, [(0.15, 1.2 + 12.4), (0.1, 1.2 + 15)], "swatch", 6, offset=(px, 0, 0))
        else:   # torii / gate in front
            gy = -d / 2 - 4.5
            for x in (-1.8, 1.8):
                B.item("accent" if group == "japan" else "trim", B.lathe, [(0.22, 0), (0.2, 4.2)], "swatch", 8, offset=(x, gy, 0))
            B.item("accent" if group == "japan" else "trim", B.cube, (0, gy, 4.3), (5.2, 0.4, 0.35), "swatch")
            B.item("dark", B.cube, (0, gy, 4.65), (5.8, 0.45, 0.25), "swatch")
            B.item("accent" if group == "japan" else "trim", B.cube, (0, gy, 3.6), (4.2, 0.25, 0.25), "swatch")
    else:                                       # tropical: stepped tower shrine (big) / open thatched chapel
        if big:
            for k in range(5):
                ww = 8 - k * 1.4
                B.cube((0, 0, k * 2.2 + 1.1), (ww, ww * 0.8, 2.2), "stone")
                B.col("dark", (0, -ww * 0.4 - 0.02, k * 2.2 + 1.1), (ww * 0.3, 0.06, 1.2))
            B.lathe([(0.8, 11), (0.05, 13.5)], "roof", 8)
            door(B, st, 0, -3.2, 0, 1.6, 2.4)
            B.item("gold", B.lathe, [(0.12, 13.4), (0.05, 14.4)], "swatch", 6)
        else:
            stilts(B, 7, 9, 1.0)
            B.cube((0, 0, 1.0 + 1.6), (7, 9, 3.2), "wood")
            door(B, st, 0, -4.5, 1.0)
            roof(B, st, 7, 9, 4.2, pitch=1.2)
            B.item("trim", B.cube, (0, -4.6, 7.2), (0.12, 0.12, 2.0), "swatch")
            B.item("trim", B.cube, (0, -4.6, 7.6), (1.0, 0.12, 0.12), "swatch")


def shed(B, st, group, w, d, h, wide_door=True, storeys=1):
    body(B, st, w, d, h * storeys, 0, "wood" if group in ("tropical", "japan") else "wall" if group != "west" else "brick")
    for f in range(storeys):
        zc = f * h + h * 0.55
        for i in range(3):
            x = -w / 2 + w * (i + 0.5) / 3
            if f == 0 and i == 1 and wide_door:
                B.col("dark", (x, -d / 2 - 0.04, 1.6), (w * 0.3, 0.08, 3.2))
                for k in range(4):   # plank doors
                    B.col("trim", (x - w * 0.12 + k * w * 0.08, -d / 2 - 0.08, 1.6), (0.06, 0.05, 3.0))
            else:
                window(B, st, x, -d / 2, zc, 0.8, 1.0)
    if st["form"] == "flat":
        flat_top(B, st, w, d, h * storeys)
    else:
        gable_walls(B, w, d, h * storeys, st["pitch"] * 0.8)
        roof(B, st, w, d, h * storeys, pitch=st["pitch"] * 0.8)


def lighthouse(B, st, group):
    B.lathe([(3.0, 0), (3.0, 1.2)], "stone", 12)
    mat = "stone" if group in ("west", "levant") else "wall"
    B.lathe([(2.2, 1.2), (1.6, 13)], mat, 12)
    for k in range(4):   # red bands on the white tower (south/east) or stone courses
        if group not in ("west", "levant"):
            B.item("red", B.lathe, [(2.2 - 0.6 * (2 + k * 2.6) / 11.8, 2 + k * 2.6), (2.2 - 0.6 * (3.2 + k * 2.6) / 11.8, 3.2 + k * 2.6)],
                   "swatch", 12, cap_bottom=False, cap_top=False)
    door(B, st, 0, -2.15, 1.2, 1.0, 2.0)
    B.cube((0, 0, 13.2), (4.2, 4.2, 0.4), "stone")
    for k in range(12):
        a = k * math.pi / 6
        B.col("iron", (2.0 * math.cos(a), 2.0 * math.sin(a), 13.9), (0.06, 0.06, 1.0))
    B.item("glass", B.lathe, [(1.2, 13.4), (1.2, 15.2)], "swatch", 8)
    B.item("fire", B.lathe, [(0.5, 13.6), (0.2, 14.6)], "swatch", 6)
    B.item("iron", B.lathe, [(1.4, 15.2), (0.1, 16.4)], "swatch", 8)


def workshop(B, st, group, fam, rng):
    shed(B, st, group, 8.0, 6.0, 3.6)
    yard = -5.0     # work yard in front-left, props show the process from the street
    if fam == "press":
        for x in (-3.0, -1.6):
            B.item("trim", B.cube, (x, yard, 1.4), (0.3, 0.3, 2.8), "swatch")
        B.item("trim", B.cube, (-2.3, yard, 2.7), (1.8, 0.35, 0.35), "swatch")
        B.item("iron", B.tube, [(-2.3, yard, 2.6), (-2.3, yard, 1.3)], 0.1, "swatch", 6)
        B.item("barrel", B.lathe, [(0.8, 0), (0.85, 0.6), (0.8, 1.0)], "swatch", 10, offset=(-2.3, yard, 0))
        for k in range(3):
            B.item("barrel", B.lathe, [(0.4, 0), (0.46, 0.5), (0.4, 1.0)], "swatch", 8, offset=(1.0 + k * 0.95, yard + 0.5, 0))
    elif fam == "brewery":
        B.item("copper", B.lathe, [(0.9, 0), (1.1, 0.9), (0.9, 1.6), (0.3, 2.1), (0.25, 2.8)], "swatch", 10, offset=(-2.5, yard, 0))
        B.item("copper", B.tube, [(-2.5, yard, 2.8), (-1.2, yard, 2.6), (-0.6, yard, 1.4)], 0.08, "swatch", 5)
        B.item("barrel", B.lathe, [(0.5, 0), (0.6, 0.7), (0.5, 1.3)], "swatch", 8, offset=(-0.6, yard, 0))
        for k in range(4):
            B.item("barrel", B.tube, [(1.0 + k * 0.85, yard - 0.4, 0.42), (1.0 + k * 0.85, yard + 0.6, 0.42)], 0.4, "swatch", 8)
        chimney(B, 2.4, 1.2, 3.6 + 1.0, 2.4)
    elif fam == "loom":
        for x in (-3.2, -1.0):
            for y in (yard - 0.6, yard + 0.6):
                B.item("trim", B.cube, (x, y, 1.0), (0.12, 0.12, 2.0), "swatch")
        B.item("trim", B.cube, (-2.1, yard, 1.0), (2.2, 1.2, 0.1), "swatch")
        B.item("cloth_c", B.quad, [(-3.0, yard, 1.1), (-1.2, yard, 1.1), (-1.2, yard + 0.5, 1.9), (-3.0, yard + 0.5, 1.9)], "swatch")
        for x in (0.6, 3.6):     # drying line with dyed cloth
            B.item("trim", B.cube, (x, yard, 1.4), (0.1, 0.1, 2.8), "swatch")
        for k, c in enumerate(("cloth_a", "cloth_b", "cloth_c", "spice_r")):
            x0 = 0.8 + k * 0.7
            B.item(c, B.quad, [(x0, yard, 2.7), (x0 + 0.6, yard, 2.7), (x0 + 0.6, yard, 1.2), (x0, yard, 1.2)], "swatch")
    elif fam == "kiln":
        B.lathe([(1.6, 0), (1.6, 1.0), (1.2, 2.2), (0.4, 2.9)], "brick", 10, offset=(-2.4, yard, 0))
        B.item("fire", B.cube, (-2.4, yard - 1.55, 0.6), (0.7, 0.1, 0.8), "swatch")
        chimney(B, -2.4, yard, 2.9, 1.6)
        for k in range(5):
            B.item("glass" if k % 2 else "white", B.lathe, [(0.12, 0), (0.25, 0.25), (0.08, 0.55), (0.12, 0.7)], "swatch", 7,
                   offset=(0.6 + k * 0.6, yard, 0.9))
        B.cube((1.8, yard, 0.45), (3.4, 0.8, 0.9), "wood")
    elif fam == "smithy":
        B.cube((-2.4, yard, 0.5), (1.6, 1.2, 1.0), "stone")
        B.item("fire", B.cube, (-2.4, yard, 1.02), (1.0, 0.7, 0.06), "swatch")
        B.lathe([(0.9, 1.0), (0.3, 2.6), (0.3, 4.6)], "brick", 6, offset=(-2.4, yard + 0.3, 0))
        B.item("iron", B.lathe, [(0.25, 0), (0.18, 0.6), (0.35, 0.7), (0.35, 0.85)], "swatch", 6, offset=(-0.6, yard, 0))
        B.item("barrel", B.lathe, [(0.4, 0), (0.42, 0.7)], "swatch", 8, offset=(0.4, yard, 0))
        B.item("coal", B.lathe, [(0.8, 0), (0.05, 0.6)], "swatch", 7, offset=(2.0, yard, 0))
    elif fam == "carver":
        for k in range(4):
            B.item("log", B.tube, [(-3.2, yard - 0.6 + k * 0.4, 0.25 + (k % 2) * 0.4), (-0.8, yard - 0.6 + k * 0.4, 0.25 + (k % 2) * 0.4)], 0.22, "swatch", 6)
        for x in (0.6, 2.0):
            B.item("trim", B.cube, (x, yard, 0.45), (0.12, 0.9, 0.9), "swatch")
        B.item("log", B.tube, [(0.3, yard, 0.95), (2.3, yard, 0.95)], 0.2, "swatch", 6)
        B.item("white", B.lathe, [(0.25, 0), (0.2, 0.8), (0.3, 1.1), (0.12, 1.4)], "swatch", 7, offset=(3.2, yard, 0))
    elif fam == "tannery":
        for k in range(3):
            B.lathe([(0.7, 0), (0.7, 0.8)], "wood", 10, offset=(-3.0 + k * 1.6, yard, 0), cap_top=False)
            B.item(("water", "spice_y", "hide")[k], B.lathe, [(0.65, 0.7), (0.65, 0.72)], "swatch", 10, offset=(-3.0 + k * 1.6, yard, 0))
        B.item("trim", B.cube, (2.4, yard, 2.4), (3.0, 0.1, 0.1), "swatch")
        for k in range(3):
            B.item("hide", B.quad, [(1.2 + k * 0.9, yard, 2.35), (1.95 + k * 0.9, yard, 2.35), (1.85 + k * 0.9, yard, 1.2), (1.3 + k * 0.9, yard, 1.1)], "swatch")
    elif fam == "fishery":
        for x in (-3.4, -0.4):
            B.item("trim", B.cube, (x, yard, 1.2), (0.12, 0.12, 2.4), "swatch")
        for z in (1.6, 2.2):
            B.item("trim", B.cube, (-1.9, yard, z), (3.2, 0.08, 0.08), "swatch")
            for k in range(7):
                B.item("fish", B.lathe, [(0.02, z - 0.6), (0.1, z - 0.35), (0.06, z - 0.05)], "swatch", 4,
                       offset=(-3.2 + k * 0.45, yard, 0))
        B.item("dark", B.quad, [(0.6, yard + 0.5, 0.05), (3.6, yard + 0.5, 0.05), (3.6, yard - 1.0, 1.6), (0.6, yard - 1.0, 1.6)], "swatch")
        B.item("barrel", B.lathe, [(0.4, 0), (0.46, 0.5), (0.4, 1.0)], "swatch", 8, offset=(2.8, yard + 1.0, 0))
    elif fam == "drying":
        for k in range(3):
            x = -3.0 + k * 1.6
            for y in (yard - 0.7, yard + 0.7):
                B.item("trim", B.cube, (x, y, 0.4), (0.08, 0.08, 0.8), "swatch")
            B.item(("spice_r", "spice_y", "spice_g")[k], B.cube, (x + 0.6, yard, 0.82), (1.4, 1.5, 0.06), "swatch")
            for j in range(3):
                B.item(("spice_r", "spice_y", "spice_g")[k], B.lathe, [(0.18, 0.85), (0.05, 1.0)], "swatch", 5,
                       offset=(x + 0.2 + j * 0.4, yard + 0.2 * (j - 1), 0))
        for k in range(3):
            B.item("hay", B.lathe, [(0.3, 0), (0.36, 0.4), (0.25, 0.7)], "swatch", 7, offset=(2.4 + (k % 2) * 0.7, yard + 0.5 * k - 0.4, 0))
    elif fam == "saltworks":
        for k in range(3):
            B.cube((-3.0 + k * 2.0, yard, 0.06), (1.8, 2.4, 0.12), "stone")
            B.item("water" if k == 0 else "salt", B.cube, (-3.0 + k * 2.0, yard, 0.14), (1.5, 2.1, 0.04), "swatch")
        for k in range(3):
            B.item("salt", B.lathe, [(0.6, 0), (0.05, 0.9)], "swatch", 8, offset=(3.0, yard - 1 + k, 0))
    else:  # dairy
        B.cube((-2.0, yard, 0.9), (2.6, 0.7, 1.8), "wood")
        for r in range(3):
            for k in range(3):
                B.item("cheese", B.lathe, [(0.3, 0.1 + r * 0.6), (0.3, 0.35 + r * 0.6)], "swatch", 8, offset=(-2.8 + k * 0.8, yard - 0.4, 0))
        B.item("barrel", B.lathe, [(0.3, 0), (0.25, 1.0)], "swatch", 8, offset=(0.6, yard, 0))
        B.item("trim", B.tube, [(0.6, yard, 0.9), (0.6, yard, 1.4)], 0.04, "swatch", 4)
        B.item("hay", B.cube, (2.4, yard, 0.5), (1.8, 1.2, 1.0), "swatch")


def build(B, group, kind, rng):
    st = STYLE[group]
    if kind.startswith("house_"):
        house(B, st, group, int(kind[-1]), rng)
    elif kind == "bld_well":
        well(B, st, group)
    elif kind == "bld_market_stalls":
        market(B, st, group)
    elif kind == "bld_mill":
        mill(B, st, group)
    elif kind in ("bld_chapel", "bld_temple"):
        sacred(B, st, group, kind == "bld_temple")
    elif kind == "bld_dock_shed":
        shed(B, st, group, 12.0, 8.0, 4.5)
    elif kind == "bld_warehouse":
        shed(B, st, group, 12.0, 8.0, 3.6, storeys=2)
        B.item("trim", B.cube, (0, -4.8, 7.0), (0.2, 1.6, 0.2), "swatch")                    # hoist beam
        B.item("iron", B.tube, [(0, -5.5, 7.0), (0, -5.5, 4.0)], 0.03, "swatch", 3)
    elif kind == "bld_lighthouse":
        lighthouse(B, st, group)
    elif kind.startswith("workshop_"):
        workshop(B, st, group, kind[9:], rng)
    else:
        raise SystemExit("unknown kind " + kind)


def preview(path, ob):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.lens = 35
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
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
    scene.render.film_transparent = bool(os.environ.get("VIBE_PREVIEW_ALPHA"))  # 튜너 점수용 투명 배경
    dims = ob.dimensions
    L = max(dims) * 1.15
    centre = Vector((0, 0, dims.z * 0.42))
    cam.location = centre + Vector((0.55 * L, -1.05 * L, 0.45 * L))
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--asset", required=True)
    ap.add_argument("--out", default="build/town")
    ap.add_argument("--preview", action="store_true")
    a = ap.parse_args(argv)
    group, kind = a.asset.split("_", 1)
    if group not in GROUPS or not (kind in KINDS or (kind.startswith("workshop_") and kind[9:] in FAMILIES)):
        raise SystemExit("unknown building asset " + a.asset)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(a.asset)
    B = B_()
    build(B, group, kind, rng)
    col, height = atlas(group)
    h = lamp.smooth(np.clip(height, -1, 1), 1)
    gy, gx = np.gradient(h * 1.4)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm = nrm / np.linalg.norm(nrm, axis=2, keepdims=True) * 0.5 + 0.5
    tw = h.shape[1] // 4
    rough = np.full_like(h, 0.85)
    metal = np.zeros_like(h)
    metal[tw:, 3 * tw:] = 0.7
    rough[tw:, 3 * tw:] = 0.45
    rough[:tw, 2 * tw:3 * tw] = 0.6       # glazed roof tiles a little shinier
    mr = np.stack([np.ones_like(h), rough, metal], axis=2)
    mat = lamp.make_material("Building", lamp.image("bld_base", col), lamp.image("bld_mr", mr, True), lamp.image("bld_normal", nrm, True))
    ob = B.to_object("Building", [mat])
    glb = out / f"{a.asset}.glb"
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_image_format="JPEG",
                              export_jpeg_quality=88, export_yup=True)
    raw = glb.read_bytes()
    doc = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
    tris = sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"])
    problems = []
    if tris > 3000:
        problems.append(f"triangles {tris} > 3000")
    if len(raw) > 2_000_000:
        problems.append("over 2 MB")
    report = dict(port=group, kind=kind, asset=f"Town/{a.asset}", style=group, triangles=tris, bytes=len(raw),
                  dimensions=[round(x, 2) for x in ob.dimensions], problems=problems)
    if a.preview:
        preview(out / f"{a.asset}.png", ob)
    (out / f"{a.asset}.json").write_text(json.dumps(report))
    print("VIBE_TOWN=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()

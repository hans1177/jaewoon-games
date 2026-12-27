"""Vibe market stall generator (Blender 4.2, headless): `Town/<port>_stall_<good>` for Mare Essentia.

Follows docs/port_asset_prompts.csv (category=goods): an 8x5x6-stud stall in the port's local style with the
good on display. Pivot at ground centre, front -Z (glTF), <= 1,500 triangles, PBR atlas (colour, metal-roughness,
normal). The game swaps one workshop-front slot for this stall (PortScene `<port>_stall_<good>`).

  blender -b --factory-startup --python tools/vibe_town_stall.py -- --asset venice_stall_glass --out build/town --preview
"""
import argparse
import csv
import json
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vibe_town_prop as lamp  # noqa: E402  (Builder, image, make_material, smooth)

CSV = Path(__file__).resolve().parent.parent / "roblox-games/mare-essentia/docs/port_asset_prompts.csv"

# style per port, canvas colours (sRGB)
PORT_STYLE = {
    "west": ("north", (40, 80, 60), (236, 228, 210)), "south": ("iberia", (170, 60, 40), (238, 226, 196)),
    "levant": ("ottoman", (40, 90, 120), (170, 40, 40)), "tropical": ("thatch", (200, 120, 40), (40, 110, 100)),
    "eastasia": ("china", (176, 30, 30), (220, 170, 50)), "japan": ("japan", (40, 50, 90), (230, 226, 214)),
    "london": ("north", (150, 36, 34), (232, 222, 200)), "amsterdam": ("north", (220, 120, 30), (240, 232, 214)),
    "rouen": ("north", (40, 70, 130), (236, 228, 210)), "copenhagen": ("north", (160, 30, 40), (236, 232, 222)),
    "gothenburg": ("north", (30, 80, 140), (220, 186, 60)), "venice": ("med", (130, 30, 40), (226, 196, 120)),
    "seville": ("iberia", (200, 140, 40), (238, 226, 196)), "lisbon": ("iberia", (36, 90, 150), (238, 232, 216)),
    "istanbul": ("ottoman", (150, 34, 36), (40, 70, 120)), "zanzibar": ("thatch", (196, 100, 40), (40, 110, 100)),
    "calicut": ("thatch", (210, 150, 30), (170, 40, 40)), "nagasaki": ("japan", (40, 50, 90), (230, 226, 214)),
    "canton": ("china", (176, 30, 30), (220, 170, 50)), "busan": ("korea", (230, 226, 212), (60, 80, 120)),
    "veracruz": ("colonial", (40, 120, 110), (232, 210, 160)),
}

# shared stalls: culture group x display family (PortScene stallFamily) instead of one stall per port and good
GROUPS = ("west", "south", "levant", "tropical", "eastasia", "japan")
FAMILY_GOOD = {"barrel": "wine", "cloth": "cloth", "ceramic": "porcelain", "metal": "silver", "timber": "timber", "fish": "fish",
               "hides": "leather", "curio": "pearls", "sack": "spice", "crate": "crate"}

# swatch palette (8 x 8 solid colours): name -> sRGB
SWATCH = {
    "barrel": (120, 80, 46), "hoop": (60, 58, 56), "burlap": (176, 150, 104), "white": (236, 234, 228),
    "black": (28, 26, 26), "red": (176, 36, 30), "yellow": (224, 186, 50), "orange": (214, 110, 40),
    "green": (70, 110, 50), "brown": (96, 62, 36), "dark_brown": (58, 36, 22), "tan": (196, 160, 110),
    "grey": (140, 140, 136), "silver": (200, 204, 210), "copper": (184, 104, 60), "gold": (214, 170, 60),
    "blue": (40, 70, 150), "porcelain": (240, 242, 246), "cobalt": (30, 60, 150), "amber": (220, 130, 30),
    "ivory": (238, 226, 196), "pearl": (244, 240, 232), "teal": (30, 120, 120), "purple": (110, 50, 120),
    "pink": (210, 120, 140), "lacquer_red": (150, 20, 20), "lacquer_black": (22, 18, 18), "straw": (214, 190, 120),
    "salt": (246, 246, 244), "sugar": (244, 240, 228), "coal": (30, 30, 32), "pepper": (40, 34, 30),
    "clove": (80, 44, 30), "cinnamon": (150, 84, 44), "cochineal": (150, 20, 40), "vanilla": (54, 36, 24),
    "cocoa": (110, 64, 36), "cocoa_pod": (190, 120, 40), "saffron": (190, 30, 20), "spice_y": (220, 170, 40),
    "spice_r": (180, 60, 30), "spice_g": (110, 120, 50), "coffee": (70, 44, 28), "tea": (90, 100, 50),
    "rice": (236, 230, 210), "ginseng": (214, 190, 140), "fish": (170, 170, 160), "dried_fish": (150, 120, 80),
    "cheese": (230, 190, 70), "cheese_rind": (200, 150, 50), "wool": (226, 222, 206), "cotton": (248, 248, 246),
    "leather": (140, 84, 44), "timber": (196, 156, 104), "iron": (70, 72, 76), "tin": (168, 170, 168),
    "glass_g": (60, 150, 110), "glass_b": (60, 110, 190), "glass_r": (180, 50, 60), "silk_a": (190, 40, 90),
    "silk_b": (40, 140, 160), "silk_c": (230, 180, 40), "ambergris": (150, 150, 140), "beer": (150, 100, 50),
}
SW_KEYS = list(SWATCH)

TILES = {"wood": (0, 0), "canvas": (1, 0), "thatch": (2, 0), "rooftile": (3, 0), "swatch": (0, 1), "carpet": (1, 1),
         "plain": (2, 1), "metal": (3, 1)}


def tile_uv(mat, u, v):
    cx, cy = TILES[mat]
    m = 0.02
    return ((cx + m + (1 - 2 * m) * (u % 1)) / 4, (cy + m + (1 - 2 * m) * min(max(v, 0), 1)) / 2)


lamp.tile_uv = tile_uv   # the shared Builder writes UVs into this module's atlas layout


def swatch_uv(name):
    i = SW_KEYS.index(name)
    gx, gy = i % 8, i // 8
    return tile_uv("swatch", (gx + 0.5) / 8, (gy + 0.5) / 8)


def atlas(port, res=1024):
    t = res // 4
    rng = np.random.default_rng(sum(map(ord, port)))
    _, ca, cb = PORT_STYLE[port]
    col = np.zeros((res // 2, res, 3))
    height = np.zeros((res // 2, res))
    for name, (cx, cy) in TILES.items():
        v, u = np.mgrid[0:t, 0:t] / t
        fine = lamp.smooth(rng.normal(0, 1, (t, t)), 1)
        blot = lamp.smooth(rng.normal(0, 1, (t, t)), 8)
        h = 0.1 * fine
        if name == "wood":
            grain = np.sin(v * 70 + 5 * blot) * 0.5 + 0.5
            plank = np.abs((u * 5) % 1 - 0.5) > 0.46
            tile = np.array([0.5, 0.34, 0.2]) * (0.8 + 0.3 * grain[..., None])
            tile = np.where(plank[..., None], tile * 0.55, tile)
            h += 0.4 * grain - 0.8 * plank
        elif name == "canvas":     # stripes along u
            stripe = (np.floor(u * 8) % 2 == 0)[..., None]
            tile = np.where(stripe, np.array(ca) / 255, np.array(cb) / 255) * (1 + 0.06 * fine[..., None])
            h += 0.15 * np.sin(v * 300)
        elif name == "plain":      # plain cloth of colour A with fringe band near v=0
            tile = np.ones((t, t, 3)) * np.array(ca) / 255 * (1 + 0.05 * fine[..., None])
            band = (v < 0.12)[..., None]
            tile = np.where(band, np.array(cb) / 255, tile)
        elif name == "thatch":
            straw = np.sin(u * 220 + 3 * blot) * 0.5 + 0.5
            tile = np.array([0.62, 0.52, 0.32]) * (0.7 + 0.4 * straw[..., None]) * (1 + 0.1 * blot[..., None])
            h += 0.7 * straw
        elif name == "rooftile":
            row = np.abs((v * 8) % 1 - 0.5) > 0.42
            colc = {"china": (60, 64, 66), "japan": (52, 56, 62), "korea": (66, 66, 64), "colonial": (170, 84, 50)}.get(PORT_STYLE[port][0], (80, 70, 60))
            tile = np.ones((t, t, 3)) * np.array(colc) / 255 * (1 + 0.1 * np.sin(u * 60)[..., None])
            tile = np.where(row[..., None], tile * 0.6, tile)
            h += np.where(row, -0.7, 0.4 * np.sin(u * 60))
        elif name == "swatch":
            tile = np.zeros((t, t, 3))
            for i, key in enumerate(SW_KEYS):
                gx, gy = i % 8, i // 8
                tile[gy * t // 8:(gy + 1) * t // 8, gx * t // 8:(gx + 1) * t // 8] = np.array(SWATCH[key]) / 255
            tile = tile * (1 + 0.04 * fine[..., None])
        elif name == "carpet":     # kilim lattice
            d = np.abs(((u * 6) % 1) - 0.5) + np.abs(((v * 6) % 1) - 0.5)
            tile = np.where((d < 0.25)[..., None], np.array(cb) / 255, np.array(ca) / 255)
            tile = np.where((np.abs(d - 0.3) < 0.03)[..., None], np.array([0.9, 0.82, 0.6]), tile)
            border = (np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) < 0.06)[..., None]
            tile = np.where(border, np.array([0.2, 0.1, 0.08]), tile)
            h += 0.3 * fine
        else:                      # metal
            tile = np.ones((t, t, 3)) * 0.28 * (1 + 0.1 * blot[..., None])
            h += 0.2 * blot
        col[cy * t:(cy + 1) * t, cx * t:(cx + 1) * t] = tile
        height[cy * t:(cy + 1) * t, cx * t:(cx + 1) * t] = h
    return np.clip(col, 0, 1) ** 2.2, height


class S(lamp.Builder):
    """Builder whose parts can be painted with a single swatch colour."""

    def paint(self, faces_before, colour):
        uvp = swatch_uv(colour)
        for f in self.bm.faces:
            if f in faces_before:
                continue
            for loop in f.loops:
                loop[self.uv].uv = uvp

    def item(self, colour, fn, *args, **kw):
        before = set(self.bm.faces)
        fn(*args, **kw)
        self.paint(before, colour)

    def cube(self, c, size, mat, rot=0.0):
        sx, sy, sz = size
        return self.lathe([(0.7071, c[2] - sz / 2), (0.7071, c[2] + sz / 2)], mat, 4, offset=(c[0], c[1], 0),
                          rot=math.pi / 4 + rot, scale_xy=(sx, sy))


# --------------------------------------------------------------------------- goods ---
def barrel(B, x, y, z, r=0.42, h=1.0, lying=False, colour="barrel"):
    prof = [(r * 0.88, 0), (r, h * 0.5), (r * 0.88, h)]
    if lying:
        pts = [Vector((x - h / 2 + h * k / 4, y, z + r)) for k in range(5)]
        B.item(colour, B.tube, [tuple(p) for p in pts], r * 0.95, "wood", 8)
    else:
        B.item(colour, B.lathe, prof, "wood", 8, offset=(x, y, z))
        B.item("hoop", B.lathe, [(r * 0.96, h * 0.2 + z), (r * 0.98, h * 0.26 + z)], "wood", 8, offset=(x, y, 0), cap_top=False, cap_bottom=False)


def sack(B, x, y, z, r=0.38, h=0.7, fill=None, colour="burlap"):
    B.item(colour, B.lathe, [(r * 0.8, 0), (r, h * 0.4), (r * 0.95, h * 0.85), (r * 0.8, h)], "plain", 7, offset=(x, y, z),
           cap_top=False)
    if fill:
        B.item(fill, B.lathe, [(r * 0.8, h - 0.02), (r * 0.5, h + 0.12), (0.02, h + 0.2)], "plain", 7, offset=(x, y, z))


def crate(B, x, y, z, s=(0.8, 0.6, 0.5), colour="tan", rot=0.0):
    B.item(colour, B.cube, (x, y, z + s[2] / 2), s, "wood", rot)


def heap(B, x, y, z, r, h, colour, sides=7):
    B.item(colour, B.lathe, [(r, 0), (r * 0.7, h * 0.6), (0.02, h)], "plain", sides, offset=(x, y, z))


def bolt(B, x, y, z, length, r, colour, axis="x"):
    d = Vector((length / 2, 0, 0)) if axis == "x" else Vector((0, length / 2, 0))
    c = Vector((x, y, z + r))
    B.item(colour, B.tube, [tuple(c - d), tuple(c + d)], r, "plain", 7)


def vase(B, x, y, z, s=1.0, colour="porcelain", band="cobalt"):
    B.item(colour, B.lathe, [(0.12 * s, 0), (0.22 * s, 0.15 * s), (0.25 * s, 0.35 * s), (0.12 * s, 0.6 * s), (0.1 * s, 0.75 * s),
                             (0.14 * s, 0.8 * s)], "plain", 8, offset=(x, y, z), cap_top=False)
    B.item(band, B.lathe, [(0.255 * s, 0.3 * s), (0.25 * s, 0.4 * s)], "plain", 8, offset=(x, y, z), cap_top=False, cap_bottom=False)


def bowl(B, x, y, z, r, colour, fill=None):
    B.item(colour, B.lathe, [(r * 0.5, 0), (r, r * 0.5)], "plain", 8, offset=(x, y, z), cap_top=False)
    if fill:
        B.item(fill, B.lathe, [(r * 0.95, r * 0.45), (r * 0.5, r * 0.6), (0.02, r * 0.65)], "plain", 8, offset=(x, y, z))


def ingots(B, x, y, z, colour, n=6):
    k = 0
    for layer in range(2):
        for i in range(3 - layer):
            if k >= n:
                return
            crate(B, x + (i - (2 - layer) / 2) * 0.32, y, z + layer * 0.14, (0.28, 0.5, 0.14), colour)
            k += 1


def hanging(B, xs, y, z, colour, length=0.9, w=0.25, flat=True):
    for x in xs:
        B.item(colour, B.cube, (x, y, z - length / 2), (w, 0.05 if flat else w, length), "plain")


def goods_for(B, good, top, rng):
    """Displays the good on the counter (top = counter height) and in front of it."""
    fz = 0.0
    if good in ("wine", "beer", "whale_oil"):
        for i, x in enumerate((-2.6, -1.7)):
            barrel(B, x, -1.9, fz)
        barrel(B, 1.0, -0.3, top, 0.36, 0.9, lying=True, colour="barrel")
        if good == "wine":
            for x in (2.1, 2.5, 2.9):
                vase(B, x, -2.0, fz, 1.2, "orange", "brown")
        elif good == "beer":
            for x in (-0.6, -0.2, 0.2):
                B.item("barrel", B.lathe, [(0.1, 0), (0.12, 0.25)], "wood", 6, offset=(x, -0.6, top))
        else:
            barrel(B, 2.4, -1.9, fz, 0.4, 0.95)
    elif good in ("spice", "pepper", "cloves", "coffee", "cocoa", "cochineal", "rice", "salt", "coal", "tea"):
        fill = {"spice": None, "pepper": "pepper", "cloves": "clove", "coffee": "coffee", "cocoa": "cocoa", "cochineal": "cochineal",
                "rice": "rice", "salt": "salt", "coal": "coal", "tea": "tea"}[good]
        colours = ["spice_y", "spice_r", "spice_g", "orange", "brown"] if good == "spice" else [fill] * 5
        for i, x in enumerate((-2.6, -1.8, -1.0)):
            sack(B, x, -1.9, fz, fill=colours[i])
        for i, x in enumerate((-2.2, -1.2, -0.2, 0.8, 1.8)):
            bowl(B, x, -0.6, top, 0.34, "barrel" if good != "spice" else "gold", colours[i % 5])
        if good == "rice":
            for x in (1.6, 2.6):
                B.item("straw", B.tube, [(x, -1.9, 0.4), (x, -1.9 + 0.01, 0.41)], 0.4, "thatch", 8)
                B.item("straw", B.lathe, [(0.38, 0), (0.45, 0.45), (0.38, 0.9)], "thatch", 8, offset=(x, -1.9, 0))
        elif good == "salt":
            for x in (1.4, 2.0, 2.6):
                heap(B, x, -1.9, fz, 0.28, 0.9, "salt", 8)
        elif good == "coal":
            heap(B, 2.0, -1.9, fz, 0.9, 0.7, "coal", 8)
            B.tube([(2.4, -1.5, 0.2), (2.9, -1.2, 1.2)], 0.04, "wood", 4)
        elif good == "coffee":
            B.item("copper", B.lathe, [(0.3, top), (0.35, top + 0.3), (0.2, top + 0.45), (0.05, top + 0.6)], "plain", 8, offset=(2.6, -0.6, 0))
        elif good == "cocoa":
            for x in (1.6, 2.2, 2.8):
                B.item("cocoa_pod", B.lathe, [(0.05, 0), (0.18, 0.12), (0.16, 0.3), (0.02, 0.42)], "plain", 6, offset=(x, -1.9, 0))
        elif good == "tea":
            for x, z in ((1.6, 0), (2.4, 0), (2.0, 0.6)):
                crate(B, x, -1.9, z, (0.7, 0.6, 0.6), "lacquer_red")
        elif good == "cochineal":
            for x in (1.8, 2.6):
                bolt(B, x, -1.9, fz, 0.6, 0.2, "cochineal", "y")
        else:
            heap(B, 2.1, -1.9, fz, 0.7, 0.5, fill or "spice_y", 8)
    elif good in ("silk", "cloth", "cotton", "wool", "carpet"):
        colours = {"silk": ["silk_a", "silk_b", "silk_c", "purple", "teal"], "cloth": ["blue", "red", "green", "tan", "purple"],
                   "cotton": ["cotton"] * 5, "wool": ["wool"] * 5, "carpet": ["red", "blue", "orange", "purple", "teal"]}[good]
        for i in range(5):
            bolt(B, -2.0 + i * 0.95, -0.6, top, 0.85, 0.17, colours[i], "y")
        if good in ("cotton", "wool"):
            for x in (-2.4, -1.4, 2.2):
                B.item(colours[0], B.cube, (x, -1.9, 0.45), (0.8, 0.7, 0.9), "plain")
        elif good == "carpet":
            for x in (-2.6, -1.9):
                B.item("red", B.tube, [(x, -1.9, 0.25), (x, -1.9 + 0.01, 1.8)], 0.22, "carpet", 8)
            before = set(B.bm.faces)
            B.cube((1.5, -1.6, 0.9), (2.2, 0.06, 1.6), "carpet")
        else:
            hanging(B, (-2.4, -1.2, 0.0, 1.2, 2.4), -2.4, 3.6, colours[0] if good != "silk" else "silk_a", 1.2, 0.5)
    elif good in ("porcelain", "glass", "lacquer"):
        if good == "lacquer":
            for i, x in enumerate((-2.2, -1.3, -0.4, 0.5, 1.4, 2.3)):
                crate(B, x, -0.6, top, (0.6, 0.5, 0.25 + 0.1 * (i % 2)), "lacquer_red" if i % 2 else "lacquer_black")
            for x in (-2.0, 2.0):
                crate(B, x, -1.9, fz, (0.9, 0.7, 0.7), "lacquer_black")
        else:
            cols = [("porcelain", "cobalt")] * 6 if good == "porcelain" else [("glass_g", "glass_g"), ("glass_b", "glass_b"), ("glass_r", "glass_r")] * 2
            for i, x in enumerate((-2.3, -1.4, -0.5, 0.4, 1.3, 2.2)):
                vase(B, x, -0.6, top, 0.9 + 0.3 * (i % 2), *cols[i])
            for x in (-2.0, 1.8):
                crate(B, x, -1.9, fz, (1.0, 0.8, 0.55), "straw")
                bowl(B, x, -1.9, 0.55, 0.3, cols[0][0])
    elif good in ("tin", "silver", "copper", "iron"):
        colour = {"tin": "tin", "silver": "silver", "copper": "copper", "iron": "iron"}[good]
        ingots(B, -1.2, -0.6, top, colour)
        ingots(B, 1.2, -0.6, top, colour)
        crate(B, -2.2, -1.9, fz, (1.0, 0.8, 0.6), "dark_brown")
        if good in ("silver", "copper"):
            for i in range(3):
                bowl(B, 1.6 + i * 0.5, -1.9, fz, 0.25, colour, colour)
        if good == "iron":
            for k in range(4):
                B.tube([(1.4 + 0.25 * k, -2.1, 0.0), (1.5 + 0.25 * k, -2.0, 1.6)], 0.05, "metal", 4)
    elif good in ("timber",):
        for layer in range(3):
            for i in range(4 - layer):
                crate(B, -1.0 + (i - 1.5 + layer / 2) * 0.55, -1.9, layer * 0.18, (0.5, 2.4, 0.18), "timber")
    elif good in ("fish",):
        for x in (-2.6, -1.8):
            barrel(B, x, -1.9, fz, 0.4, 0.85)
            heap(B, x, -1.9, 0.85, 0.36, 0.15, "fish")
        for i in range(6):
            B.item("fish", B.lathe, [(0.02, 0), (0.12, 0.2), (0.1, 0.45), (0.02, 0.6)], "plain", 5,
                   offset=(-2.0 + i * 0.7, -0.5, top - 0.6 + 0.6))
        hanging(B, (-1.0, -0.4, 0.2, 0.8), -2.4, 3.6, "dried_fish", 0.8, 0.22)
    elif good == "cheese":
        for i, x in enumerate((-2.2, -1.2, -0.2, 0.8, 1.8)):
            for k in range(2):
                B.item("cheese", B.lathe, [(0.38, top + k * 0.22), (0.4, top + k * 0.22 + 0.1), (0.38, top + k * 0.22 + 0.2)], "plain", 10,
                       offset=(x, -0.6, 0))
        crate(B, -2.2, -1.9, fz, (1.0, 0.8, 0.5), "tan")
    elif good in ("sugar",):
        for x in (-2.2, -1.5, -0.8, 0.0, 0.8):
            B.item("sugar", B.lathe, [(0.18, 0), (0.02, 0.6)], "plain", 8, offset=(x, -0.6, top))
        for x in (-2.4, -1.6):
            sack(B, x, -1.9, fz, fill="sugar")
    elif good in ("vanilla", "cinnamon", "ginseng"):
        colour = {"vanilla": "vanilla", "cinnamon": "cinnamon", "ginseng": "ginseng"}[good]
        for i, x in enumerate((-2.2, -1.2, -0.2, 0.8, 1.8)):
            for k in range(4):
                B.item(colour, B.tube, [(x - 0.25, -0.6 + k * 0.08 - 0.12, top + 0.06 + 0.06 * (k % 2)),
                                        (x + 0.25, -0.6 + k * 0.08 - 0.12, top + 0.06 + 0.06 * (k % 2))], 0.04, "plain", 4)
        crate(B, -2.2, -1.9, fz, (1.0, 0.7, 0.5), "straw")
        sack(B, 2.2, -1.9, fz, fill=colour)
    elif good in ("saffron",):
        for i, x in enumerate((-2.2, -1.5, -0.8, -0.1, 0.6, 1.3, 2.0)):
            bowl(B, x, -0.6, top, 0.22, "straw", "saffron")
        crate(B, -2.2, -1.9, fz, (0.9, 0.7, 0.5), "dark_brown")
    elif good in ("pearls", "amber", "ambergris", "ivory"):
        colour = {"pearls": "pearl", "amber": "amber", "ambergris": "ambergris", "ivory": "ivory"}[good]
        for i, x in enumerate((-1.6, 0.0, 1.6)):
            crate(B, x, -0.6, top, (1.2, 0.8, 0.12), "dark_brown")
            for k in range(5):
                B.item(colour, B.lathe, [(0.02, 0), (0.09, 0.06), (0.02, 0.13)], "plain", 5,
                       offset=(x - 0.4 + 0.2 * k, -0.6 + 0.15 * ((k % 2) - 0.5), top + 0.12))
        if good == "ivory":   # carved pieces only: small figures and a box, no tusks
            for x in (-0.8, 0.8):
                B.item("ivory", B.lathe, [(0.12, 0), (0.08, 0.3), (0.12, 0.4), (0.02, 0.55)], "plain", 6, offset=(x, -0.6, top))
        crate(B, 2.2, -1.9, fz, (0.8, 0.7, 0.6), "dark_brown")
    elif good == "leather":
        hanging(B, (-2.4, -1.3, -0.2, 0.9, 2.0), -2.4, 3.6, "leather", 1.3, 0.8)
        B.item("leather", B.cube, (-0.6, -0.6, top + 0.25), (1.0, 0.6, 0.5), "plain")
        B.item("dark_brown", B.lathe, [(0.3, top + 0.5), (0.36, top + 0.6), (0.1, top + 0.7)], "plain", 6, offset=(-0.6, -0.6, 0))
    else:
        for x in (-2.0, 0.0, 2.0):
            crate(B, x, -0.6, top, (0.8, 0.6, 0.5), "tan")


# --------------------------------------------------------------------------- stall ---
def stall(B, port, rng):
    style = PORT_STYLE[port][0]
    W, D, top = 7.2, 2.2, 1.6
    # counter: top board, front panel and legs
    B.cube((0, 0, top - 0.08), (W, D, 0.16), "wood")
    B.cube((0, -D / 2 + 0.05, top / 2), (W, 0.1, top - 0.2), "carpet" if style == "ottoman" else "wood")
    for x in (-W / 2 + 0.15, W / 2 - 0.15):
        for y in (-D / 2 + 0.1, D / 2 - 0.1):
            B.cube((x, y, top / 2), (0.16, 0.16, top), "wood")
    # back shelf
    B.cube((0, D / 2 + 0.3, 2.4), (W, 0.5, 0.1), "wood")
    # posts
    ph = 4.2 if style in ("north", "med", "iberia", "ottoman", "colonial") else 4.0
    posts = [(-W / 2, -D / 2 - 0.6), (W / 2, -D / 2 - 0.6), (-W / 2, D / 2 + 0.55), (W / 2, D / 2 + 0.55)]
    post_mat = "wood"
    for x, y in posts:
        if style == "china":
            B.item("lacquer_red", B.cube, (x, y, ph / 2), (0.2, 0.2, ph), "plain")
        else:
            B.cube((x, y, ph / 2), (0.18, 0.18, ph), post_mat)
    # canopy
    if style in ("north", "iberia", "colonial", "med", "ottoman"):
        mat = "canvas" if style in ("north", "iberia") else "plain" if style in ("med", "ottoman") else "rooftile"
        front, back = -D / 2 - 1.1, D / 2 + 0.7
        lo, hi = ph - 0.2, ph + 0.9
        if style == "colonial":
            B.lathe([(0.7071, lo), (0.7071, lo + 0.12)], "wood", 4, offset=(0, (front + back) / 2, 0), rot=math.pi / 4,
                    scale_xy=(W + 0.8, back - front))
        verts = [B.bm.verts.new(p) for p in ((-W / 2 - 0.4, front, lo), (W / 2 + 0.4, front, lo),
                                            (W / 2 + 0.4, back, hi), (-W / 2 - 0.4, back, hi))]
        f = B.bm.faces.new(verts)       # single sheet: the exported material is double-sided
        for loop, (u, v) in zip(f.loops, ((0, 1), (1, 1), (1, 0), (0, 0))):
            loop[B.uv].uv = tile_uv(mat, u * 0.999, v)
        if style in ("north", "iberia", "med", "ottoman"):  # scalloped valance at the front
            for k in range(9):
                x0 = -W / 2 - 0.4 + k * (W + 0.8) / 9
                x1 = x0 + (W + 0.8) / 9
                vs = [B.bm.verts.new(p) for p in ((x0, front, lo), (x1, front, lo), ((x0 + x1) / 2, front - 0.02, lo - 0.45))]
                f = B.bm.faces.new(vs)
                for loop, uvv in zip(f.loops, ((0.1, 0.05), (0.2, 0.05), (0.15, 0.1))):
                    loop[B.uv].uv = tile_uv("plain" if style in ("med", "ottoman") else "canvas", *uvv)
        if style == "ottoman":   # hanging brass lantern
            B.item("gold", B.lathe, [(0.05, lo - 0.9), (0.2, lo - 0.7), (0.2, lo - 0.45), (0.05, lo - 0.3)], "plain", 6, offset=(0, front + 0.6, 0))
            B.tube([(0, front + 0.6, lo - 0.3), (0, front + 0.6, lo + 0.2)], 0.02, "metal", 3)
    else:
        # small roof: thatch (swahili/malabar), tiled with upturned eaves (china), shingled with noren (japan), korea
        mat = "thatch" if style == "thatch" else "rooftile"
        ridge = ph + (1.6 if style == "thatch" else 1.1)
        front, back = -D / 2 - 1.4, D / 2 + 1.0
        eave = ph - 0.15
        lift = 0.35 if style in ("china", "korea") else 0.0
        P = [(-W / 2 - 0.8, front, eave + lift), (W / 2 + 0.8, front, eave + lift), (W / 2 + 0.6, (front + back) / 2, ridge),
             (-W / 2 - 0.6, (front + back) / 2, ridge), (-W / 2 - 0.8, back, eave + lift), (W / 2 + 0.8, back, eave + lift)]
        v = [B.bm.verts.new(p) for p in P]
        thick = 0.25 if style == "thatch" else 0.1
        v2 = [B.bm.verts.new((p[0], p[1], p[2] - thick)) for p in P]
        for quad in ((0, 1, 2, 3), (3, 2, 5, 4)):
            for layer, rev in ((v, False), (v2, True)):
                fv = [layer[i] for i in quad]
                f = B.bm.faces.new(fv[::-1] if rev else fv)
                for loop, uvv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                    loop[B.uv].uv = tile_uv(mat, uvv[0] * 0.999, uvv[1])
        for a, b2 in ((0, 1), (4, 5)):   # eave edges
            f = B.bm.faces.new((v[a], v[b2], v2[b2], v2[a]) if a == 0 else (v[b2], v[a], v2[a], v2[b2]))
            for loop in f.loops:
                loop[B.uv].uv = tile_uv(mat, 0.5, 0.1)
        for idx, side in ((0, (0, 3, 4)), (1, (1, 2, 5))):   # gable ends
            fv = [v[i] for i in side]
            f = B.bm.faces.new(fv if idx else fv[::-1])
            for loop in f.loops:
                loop[B.uv].uv = tile_uv("wood", 0.5, 0.5)
        if style == "japan":     # noren curtain strips across the front
            for k in range(5):
                x = -W / 2 + 0.7 + k * (W - 1.4) / 4
                B.item("cobalt" if k % 2 else "blue", B.cube, (x, -D / 2 - 0.62, ph - 0.7), (W / 5 - 0.1, 0.04, 1.0), "plain")
        if style == "china":     # red lantern pair
            for x in (-W / 2, W / 2):
                B.item("lacquer_red", B.lathe, [(0.05, eave - 1.0), (0.28, eave - 0.8), (0.28, eave - 0.6), (0.05, eave - 0.4)], "plain", 8,
                       offset=(x, front + 0.3, 0))
    return top


def preview(path):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.lens = 35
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
    centre = Vector((0, -0.4, 2.3))
    cam.location = centre + Vector((5.5, -10.5, 3.6))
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
    rows = {r["asset_id"]: r for r in csv.DictReader(open(CSV, encoding="utf-8")) if r["category"] == "goods" and "_stall_" in r["asset_id"]}
    port, good = a.asset.split("_stall_")
    if port not in PORT_STYLE:
        # [자동 항구 변형] 문화권 묶음 양식 + 항구 씨앗 색(차양 두 색을 묶음 팔레트 안에서 돌린다)
        group = lamp.port_group(port)
        style, ca, cb = PORT_STYLE[group]
        seed = lamp.port_seed(port)
        palette = [v[1] for v in PORT_STYLE.values() if v[0] == style] + [v[2] for v in PORT_STYLE.values() if v[0] == style]
        PORT_STYLE[port] = (style, palette[seed % len(palette)], palette[(seed // 3 + 1) % len(palette)])
    if port in GROUPS:
        if good not in FAMILY_GOOD:
            raise SystemExit("unknown stall family " + good)
        good = FAMILY_GOOD[good]   # shared family stall shows a representative display
    elif a.asset not in rows:
        # [자동 항구 변형] 배치 장부(auto_placement_needed.csv)의 특산 가판대 슬롯도 만든다.
        needed = CSV.parent / "auto_placement_needed.csv"
        names = {r["name"] for r in csv.DictReader(open(needed, encoding="utf-8")) if r.get("group") == "Town"}
        if a.asset not in names:
            raise SystemExit("unknown stall asset " + a.asset)
        known = ("wine", "beer", "whale_oil", "spice", "pepper", "cloves", "coffee", "cocoa", "cochineal", "rice", "salt", "coal", "tea",
                 "silk", "cloth", "cotton", "wool", "carpet", "porcelain", "glass", "lacquer", "tin", "silver", "copper", "iron", "timber",
                 "fish", "cheese", "sugar", "vanilla", "cinnamon", "ginseng", "saffron", "pearls", "amber", "ambergris", "ivory", "leather")
        if good.startswith("p_"):
            good = good[2:]
        if good not in known:
            # 복합 이름(cloth_cotton·jewelry_gold 등)은 아는 진열 품목 토큰으로
            good = next((t for t in reversed(good.split("_")) if t in known), next((t for t in good.split("_") if t in known), good))
        good = {"fur": "leather", "hides": "leather", "furs": "leather", "rum": "wine", "olive_oil": "wine", "wax": "cheese",
                "indigo": "cochineal", "dyes": "cochineal", "gold": "silver", "gems": "pearls", "coral": "pearls", "jewelry": "pearls",
                "incense": "spice", "dates": "sugar", "nutmeg": "cloves", "opium": "tea"}.get(good, good)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(a.asset)
    B = S()
    top = stall(B, port, rng)
    goods_for(B, good, top, rng)
    # the model faces -Y in Blender (front), which the glTF export turns into -Z
    col, height = atlas(port)
    h = lamp.smooth(np.clip(height, -1, 1), 1)
    gy, gx = np.gradient(h * 1.2)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm = nrm / np.linalg.norm(nrm, axis=2, keepdims=True) * 0.5 + 0.5
    tw = h.shape[1] // 4
    rough = np.full_like(h, 0.8)
    metal = np.zeros_like(h)
    metal[tw:, 3 * tw:] = 0.7      # metal tile
    rough[tw:, 3 * tw:] = 0.45
    mr = np.stack([np.ones_like(h), rough, metal], axis=2)
    mat = lamp.make_material("Stall", lamp.image("stall_base", col), lamp.image("stall_mr", mr, True), lamp.image("stall_normal", nrm, True))
    ob = B.to_object("Stall", [mat])
    glb = out / f"{a.asset}.glb"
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
    report = dict(port=port, good=a.asset.split("_stall_")[1], asset=f"Town/{a.asset}", style=PORT_STYLE[port][0], triangles=tris, bytes=len(raw),
                  dimensions=[round(x, 2) for x in ob.dimensions], problems=problems)
    if a.preview:
        preview(out / f"{a.asset}.png")
    (out / f"{a.asset}.json").write_text(json.dumps(report))
    print("VIBE_TOWN=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()

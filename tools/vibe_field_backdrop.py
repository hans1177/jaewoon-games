"""Vibe field backdrop generator (Blender 4.2, headless).

Builds one horizon landscape per exploration site for Mare Essentia `Terrain/field_<site>.glb`.
The game places this model ~400 studs away at ~85 studs wide, so the priorities are a readable,
site-specific silhouette, natural colour and clean shading, inside a small mobile budget.

All colour is baked into textures (no material colour factors): Roblox imports texture maps
reliably, while flat glTF colour factors arrive grey/white.

Run:
  blender -b --factory-startup --python tools/vibe_field_backdrop.py -- \
      --site antwerp_willow_river --archetype river_forest --out build/field --preview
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

# ---------------------------------------------------------------- noise ---


_M32 = np.uint64(0xFFFFFFFF)


def _hash2(ix, iy, seed):
    """Vectorised integer hash -> [0, 1]. uint64 arithmetic wraps, which is what we want."""
    with np.errstate(over="ignore"):
        h = (ix.astype(np.uint64) * np.uint64(374761393) + iy.astype(np.uint64) * np.uint64(668265263)
             + np.uint64((seed * 2654435761) & 0xFFFFFFFF)) & _M32
        h = ((h ^ (h >> np.uint64(13))) * np.uint64(1274126177)) & _M32
        h = (h ^ (h >> np.uint64(16))) & np.uint64(0xFFFFFF)
    return h.astype(np.float64) / float(0xFFFFFF)


def value_noise(x, y, seed):
    """Smooth value noise on numpy arrays."""
    x = np.asarray(x, dtype=np.float64)
    y = np.asarray(y, dtype=np.float64)
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    fx = x - x0
    fy = y - y0
    sx = fx * fx * (3 - 2 * fx)
    sy = fy * fy * (3 - 2 * fy)
    h = _hash2
    v00 = h(x0, y0, seed)
    v10 = h(x0 + 1, y0, seed)
    v01 = h(x0, y0 + 1, seed)
    v11 = h(x0 + 1, y0 + 1, seed)
    a = v00 + (v10 - v00) * sx
    b = v01 + (v11 - v01) * sx
    return a + (b - a) * sy


def fbm(x, y, seed, octaves=5, lac=2.0, gain=0.5):
    total = np.zeros_like(x, dtype=np.float64)
    amp, freq, norm = 1.0, 1.0, 0.0
    for o in range(octaves):
        total += amp * value_noise(x * freq, y * freq, seed + o * 17)
        norm += amp
        amp *= gain
        freq *= lac
    return total / norm


def ridged(x, y, seed, octaves=5):
    total = np.zeros_like(x, dtype=np.float64)
    amp, freq, norm = 1.0, 1.0, 0.0
    for o in range(octaves):
        n = 1.0 - np.abs(value_noise(x * freq, y * freq, seed + 101 + o * 31) * 2 - 1)
        total += amp * n * n
        norm += amp
        amp *= 0.5
        freq *= 2.1
    return total / norm


def smoothstep(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------ archetypes ---
# World units: X across the horizon (-W/2..W/2), Y depth (0 = front, D = back), Z up.
W, D = 100.0, 60.0

PALETTES = {
    # grass, dry grass, dirt, rock, sand, snow, water_shallow, water_deep, leaf, leaf2, bark
    "temperate": dict(grass=(86, 120, 58), dry=(140, 140, 82), dirt=(110, 88, 62), rock=(122, 118, 110), sand=(196, 182, 140),
                      snow=(236, 238, 240), wsh=(92, 140, 150), wdp=(40, 78, 98), leaf=(62, 98, 46), leaf2=(92, 122, 58), bark=(84, 66, 50)),
    "willow": dict(grass=(96, 128, 62), dry=(150, 148, 92), dirt=(104, 86, 60), rock=(120, 116, 108), sand=(188, 176, 136),
                   snow=(236, 238, 240), wsh=(96, 132, 128), wdp=(46, 80, 86), leaf=(110, 140, 70), leaf2=(140, 160, 86), bark=(96, 82, 64)),
    "mediterranean": dict(grass=(128, 134, 72), dry=(176, 160, 104), dirt=(150, 118, 82), rock=(208, 198, 176), sand=(222, 206, 166),
                          snow=(236, 238, 240), wsh=(70, 170, 180), wdp=(26, 92, 132), leaf=(72, 98, 52), leaf2=(104, 116, 66), bark=(92, 76, 58)),
    "volcanic": dict(grass=(104, 118, 62), dry=(150, 136, 92), dirt=(92, 74, 62), rock=(78, 70, 66), sand=(120, 104, 90),
                     snow=(214, 210, 206), wsh=(70, 130, 150), wdp=(30, 70, 100), leaf=(66, 92, 50), leaf2=(98, 114, 60), bark=(80, 64, 52)),
    "nordic": dict(grass=(78, 104, 66), dry=(132, 126, 88), dirt=(96, 82, 66), rock=(104, 106, 108), sand=(176, 168, 140),
                   snow=(238, 242, 246), wsh=(70, 104, 118), wdp=(30, 56, 72), leaf=(40, 70, 48), leaf2=(56, 86, 56), bark=(72, 58, 48)),
    "tropical": dict(grass=(70, 128, 52), dry=(150, 150, 80), dirt=(124, 88, 58), rock=(100, 96, 86), sand=(226, 208, 160),
                     snow=(236, 238, 240), wsh=(64, 186, 176), wdp=(20, 100, 140), leaf=(44, 110, 46), leaf2=(84, 140, 54), bark=(104, 84, 62)),
    "arid": dict(grass=(150, 140, 86), dry=(196, 168, 112), dirt=(176, 132, 88), rock=(168, 120, 86), sand=(222, 190, 136),
                 snow=(236, 238, 240), wsh=(70, 160, 170), wdp=(28, 90, 120), leaf=(96, 110, 60), leaf2=(124, 126, 70), bark=(110, 86, 62)),
    "savanna": dict(grass=(170, 156, 84), dry=(200, 176, 108), dirt=(160, 110, 72), rock=(150, 120, 96), sand=(214, 186, 134),
                    snow=(236, 238, 240), wsh=(80, 150, 150), wdp=(30, 84, 100), leaf=(84, 108, 52), leaf2=(110, 124, 60), bark=(96, 74, 56)),
    # [계절 원경] 겨울 변형: 눈 덮인 풀밭·회갈 마른풀·짙은 침엽·차가운 물 (field_<지점>_winter)
    "winter": dict(grass=(222, 228, 234), dry=(188, 190, 192), dirt=(132, 124, 116), rock=(120, 122, 128), sand=(206, 204, 198),
                   snow=(244, 246, 250), wsh=(96, 128, 142), wdp=(40, 64, 84), leaf=(44, 66, 56), leaf2=(70, 92, 80), bark=(76, 64, 56)),
    "alpine": dict(grass=(92, 120, 70), dry=(140, 134, 96), dirt=(110, 96, 80), rock=(118, 116, 116), sand=(170, 162, 140),
                   snow=(240, 244, 248), wsh=(80, 130, 150), wdp=(34, 70, 96), leaf=(46, 76, 52), leaf2=(62, 92, 58), bark=(76, 62, 50)),
}


CROPS = {
    "snowfield": dict(a=(214, 220, 226), b=(190, 186, 176), share=0.55, rows=0.2, hedge=0.5),   # [계절 원경] 눈 덮인 밭·드러난 그루터기

    # a = main crop colour, b = second crop/fallow colour, share = parcels of crop a,
    # rows = how strongly rows show, hedge = hedgerow strength, trees = orchard grid trees
    "lavender": dict(a=(128, 112, 152), b=(176, 160, 104), share=0.45, rows=1.0, hedge=0.0),
    "wheat": dict(a=(206, 180, 104), b=(160, 150, 92), share=0.5, rows=0.5, hedge=0.6),
    "vineyard": dict(a=(92, 116, 60), b=(140, 108, 74), share=0.55, rows=1.2, hedge=0.0),
    "olive": dict(a=(176, 158, 106), b=(150, 128, 92), share=0.6, rows=0.2, hedge=0.0, trees="olive"),
    "rice": dict(a=(112, 156, 84), b=(108, 142, 126), share=0.6, rows=0.3, hedge=0.3),
    "sugarcane": dict(a=(98, 142, 64), b=(150, 150, 84), share=0.6, rows=0.9, hedge=0.0),
    "tea": dict(a=(66, 108, 54), b=(96, 128, 60), share=0.6, rows=1.2, hedge=0.0),
    "meadow": dict(a=(110, 138, 70), b=(150, 146, 92), share=0.4, rows=0.0, hedge=0.8),
}


def heights_fields(X, Y, seed):
    # Cultivated valley: gentle slopes with crop rows; hills behind with a site-specific height.
    g = np.random.default_rng(seed)
    back, start, roll = g.uniform(5, 16), g.uniform(0.5, 0.72), g.uniform(2, 6)
    h = fbm(X / 40, Y / 40, seed) * roll + smoothstep(D * start, D, Y) * back * fbm(X / 22, Y / 22, seed + 4)
    return h, dict(water=-99, rows=True)


def heights_savanna(X, Y, seed):
    # Open grassland with scattered granite kopjes and a far escarpment.
    kop = np.maximum(fbm(X / 7, Y / 7, seed + 8) - 0.62, 0) * 22
    h = fbm(X / 40, Y / 40, seed) * 3 + kop + smoothstep(D * 0.7, D, Y) * 8 * ridged(X / 25, Y / 25, seed + 2)
    return h, dict(water=-99)


def heights_mountain(X, Y, seed):
    ridge = ridged(X / 26, Y / 22, seed) * 26 + fbm(X / 12, Y / 12, seed + 2) * 4
    h = ridge * smoothstep(D * 0.15, D * 0.75, Y) + fbm(X / 30, Y / 30, seed + 3) * 3
    return h, dict(water=-99, snow_line=21)


def heights_dunes(X, Y, seed):
    warp = fbm(X / 20, Y / 20, seed + 7) * 8
    dunes = (0.5 + 0.5 * np.sin((X + warp) / 6.5 + np.sin(Y / 11) * 2)) ** 2 * 4.5
    h = dunes * smoothstep(D * 0.05, D * 0.4, Y) + fbm(X / 35, Y / 35, seed) * 6 * smoothstep(D * 0.5, D, Y)
    return h, dict(water=-99, dunes=True)


def heights_wetland(X, Y, seed):
    # Flat marsh / salt pans / lagoon: water channels threading low islands.
    n = fbm(X / 14, Y / 14, seed) - 0.5
    h = n * 2.4 + fbm(X / 4, Y / 4, seed + 3, 3) * 0.5 + smoothstep(D * 0.75, D, Y) * 3
    return h, dict(water=0.05, marsh=True)


def heights_islands(X, Y, seed):
    bumps = np.maximum(fbm(X / 16, Y / 16, seed) - 0.5, 0) * 30 + ridged(X / 10, Y / 10, seed + 6) * 2
    h = bumps * smoothstep(D * 0.1, D * 0.35, Y) - 2.2 + smoothstep(D * 0.7, D, Y) * 6
    return h, dict(water=0.0)


def heights_fjord(X, Y, seed):
    walls = (np.abs(X + np.sin(Y / 9) * 6) / (W / 2)) ** 1.1 * 22 + ridged(X / 14, Y / 18, seed) * 6
    h = walls * smoothstep(D * 0.0, D * 0.25, Y) - 3 + smoothstep(D * 0.75, D, Y) * 10
    return h, dict(water=0.0, strata=True, snow_line=27)


def heights_jungle(X, Y, seed):
    h = fbm(X / 22, Y / 22, seed) * 9 + ridged(X / 14, Y / 14, seed + 3) * 5 * smoothstep(D * 0.4, D, Y)
    cy = D * 0.3 + np.sin(X / 13 + seed) * 4
    h = h - (1 - smoothstep(1.5, 5, np.abs(Y - cy))) * 4
    return h, dict(water=0.8)


def heights_sea_far(X, Y, seed):
    # Horizon coastline for naval battles: land rises from the waterline (front) to a mountain range behind.
    # No water mesh: the game supplies the sea. Volcanic cones when the sea's look asks for them.
    g = np.random.default_rng(seed)
    shore = D * g.uniform(0.12, 0.22) + np.sin(X / g.uniform(10, 20) + seed) * 3 + fbm(X / 8, Y / 8, seed, 3) * 3
    land = smoothstep(shore - 1.5, shore + 6, Y)
    hills = fbm(X / 18, Y / 18, seed + 2) * 6 + smoothstep(D * 0.45, D, Y) * ridged(X / 15, Y / 20, seed + 4) * g.uniform(16, 26)
    h = land * (1.5 + hills) - (1 - land) * 1.5
    if SEA_CONES:
        for _ in range(int(g.integers(2, 4))):
            cx, cy, rad, tall = g.uniform(-40, 40), D * g.uniform(0.55, 0.85), g.uniform(9, 16), g.uniform(14, 26)
            r = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2)
            h = np.maximum(h, np.clip(1 - r / rad, 0, 1) ** 1.4 * tall - np.exp(-(r / 2.2) ** 2) * 3)
    return h, dict(water=0.2, haze=True, terraces=SEA_TERRACES)


SEA_CONES = False
SEA_TERRACES = False


def heights_river_forest(X, Y, seed):
    # Low rolling banks; a river winds from left to right through the middle ground.
    g = np.random.default_rng(seed)
    base = fbm(X / 38, Y / 38, seed) * g.uniform(3, 7) + fbm(X / 12, Y / 12, seed + 5, 4) * 1.2
    back = smoothstep(D * 0.55, D, Y) * g.uniform(3, 12) * fbm(X / 25, Y / 25, seed + 9)
    cy = D * g.uniform(0.3, 0.55) + np.sin(X / g.uniform(11, 24) + seed) * g.uniform(3, 9) + np.sin(X / 7.3) * 1.5
    dist = np.abs(Y - cy)
    channel = (1 - smoothstep(2.5, 7.5, dist)) * 3.2
    h = base + back - channel
    return h, dict(water=0.6, river_center=cy)


COAST_STYLE = None  # set from --coast (site name hint); otherwise drawn per site


def heights_coast_cliff(X, Y, seed):
    # Headland rising from the sea. Every site draws its own shoreline, cliff height and steepness,
    # coves and headlands so two coasts of the same type never share a silhouette.
    r = np.random.default_rng(seed)
    base, amp, wave = r.uniform(0.16, 0.42), r.uniform(1.5, 8), r.uniform(8, 24)
    style = COAST_STYLE or r.choice(["cliff", "bluff", "low"], p=[0.4, 0.3, 0.3])
    if style == "cliff":      # sheer wall
        cliff, steep, tilt = r.uniform(7, 13), r.uniform(2.5, 5), r.uniform(-2, 6)
    elif style == "bluff":    # rounded headland hills
        cliff, steep, tilt = r.uniform(5, 10), r.uniform(8, 16), r.uniform(2, 12)
    else:                     # low shore: dunes/marsh edge rising gently to low hills inland
        cliff, steep, tilt = r.uniform(0.8, 2.5), r.uniform(14, 26), r.uniform(1, 5)
    shore = D * base + np.sin(X / wave + seed) * amp + fbm(X / 9, Y / 9, seed, 3) * 5
    for _ in range(int(r.integers(0, 3))):  # headlands pushing into the sea
        hx, hw, ha = r.uniform(-35, 35), r.uniform(6, 16), r.uniform(4, 12)
        shore = shore - np.exp(-((X - hx) / hw) ** 2) * ha
    land = smoothstep(shore - 1.0, shore + steep, Y) ** 1.6
    relief = {"cliff": 1.0, "bluff": 0.8}.get(str(style), 0.3)
    plateau = cliff + (fbm(X / 30, Y / 30, seed + 3) * 6 + ridged(X / 16, Y / 16, seed) * 5) * relief + (Y / D) * tilt
    talus = (1 - smoothstep(shore, shore + 3, Y)) * smoothstep(shore - 4, shore, Y) * 1.2
    h = land * plateau + talus - (1 - smoothstep(shore - 4, shore, Y)) * 2.5
    for _ in range(int(r.integers(0, 3))):  # calanque coves cut into the cliff
        ix, iw = r.uniform(-38, 38), r.uniform(12, 60)
        inlet = np.exp(-((X - ix) ** 2) / iw) * smoothstep(D * r.uniform(0.55, 0.85), shore.mean(), Y)
        h = h - inlet * r.uniform(5, 10) * land
    return h, dict(water=0.3, strata=bool(style == "cliff" or r.random() < 0.4), style=str(style))


def heights_volcano(X, Y, seed):
    g = np.random.default_rng(seed)
    cx, cy = g.uniform(-22, 22), D * g.uniform(0.55, 0.7)
    rad, tall, pit = g.uniform(38, 56), g.uniform(18, 30), g.uniform(3, 7)
    r = np.sqrt((X - cx) ** 2 + ((Y - cy) * 1.15) ** 2)
    cone = np.clip(1 - r / rad, 0, 1) ** g.uniform(1.2, 1.9) * tall
    if g.random() < 0.5:  # a parasitic side cone
        sx = cx + g.choice([-1, 1]) * g.uniform(14, 24)
        rs = np.sqrt((X - sx) ** 2 + ((Y - cy + 4) * 1.2) ** 2)
        cone = np.maximum(cone, np.clip(1 - rs / 16, 0, 1) ** 1.4 * tall * 0.45)
    crater = np.exp(-(r / pit) ** 2) * pit
    gullies = ridged(np.arctan2(Y - cy, X - cx) * 6, r / 8, seed) * np.clip(1 - r / 40, 0, 1) * 4
    plain = fbm(X / 30, Y / 30, seed + 2) * 3
    h = cone - crater + gullies + plain
    return h, dict(water=-99, ash=True, center=(cx, cy))


ARCHETYPES = {
    "river_forest": dict(forest=0.55, fn=heights_river_forest, palette="willow", trees=95, tree_kind="willow", rocks=8, regional_trees=True),
    "coast_cliff": dict(forest=0.25, fn=heights_coast_cliff, palette="mediterranean", trees=55, tree_kind="pine", rocks=14, regional_trees=True),
    "volcano": dict(forest=0.35, fn=heights_volcano, palette="volcanic", trees=50, tree_kind="broadleaf", rocks=10),
    "fields": dict(forest=0.12, fn=heights_fields, palette="temperate", trees=30, tree_kind="cypress", rocks=4, regional_trees=True),
    "mountain": dict(forest=0.45, fn=heights_mountain, palette="alpine", trees=70, tree_kind="conifer", rocks=16),
    "dunes": dict(forest=0.0, fn=heights_dunes, palette="arid", trees=8, tree_kind="palm", rocks=6),
    "wetland": dict(forest=0.12, fn=heights_wetland, palette="temperate", trees=26, tree_kind="broadleaf", rocks=2, regional_trees=True),
    "islands": dict(forest=0.35, fn=heights_islands, palette="nordic", trees=40, tree_kind="conifer", rocks=18),
    "fjord": dict(forest=0.45, fn=heights_fjord, palette="nordic", trees=60, tree_kind="conifer", rocks=12),
    "jungle": dict(forest=0.85, fn=heights_jungle, palette="tropical", trees=110, tree_kind="palm_mix", rocks=6, tree_scale=1.5, clump=0.25),
    "sea_far": dict(forest=0.2, fn=heights_sea_far, palette="arid", trees=20, tree_kind="palm", rocks=4, regional_trees=True, no_water=True),
    "savanna": dict(forest=0.04, fn=heights_savanna, palette="savanna", trees=22, tree_kind="acacia", rocks=10),
}

# --------------------------------------------------------------- texture ---


PLANAR_V = 0.75  # planar top-down map uses v 0..0.75, the cliff strip uses v 0.75..1


CANOPY_H = 1.8


def forest_mask(X, Y, H, info, density, seed):
    """Where woods grow: noise-shaped stands on gentle, dry, not-too-high ground."""
    if density <= 0:
        return np.zeros_like(H)
    n = fbm(X / 11, Y / 11, seed + 301, 4)
    thr = np.quantile(n, 1 - density) if density < 1 else n.min()
    m = smoothstep(thr - 0.03, thr + 0.05, n)
    dx = W / max(1, H.shape[1] - 1)
    dy = D / max(1, H.shape[0] - 1)
    gy, gx = np.gradient(H, dy, dx)
    m = m * (1 - smoothstep(0.45, 0.9, np.sqrt(gx * gx + gy * gy)))
    wl = info.get("water", -99)
    m = m * smoothstep(wl + 0.6, wl + 1.6, H)
    if "snow_line" in info:
        m = m * (1 - smoothstep(info["snow_line"] - 9, info["snow_line"] - 4, H))
    if info.get("ash"):
        m = m * (1 - smoothstep(6, 10, H))
    return m * smoothstep(D * 0.06, D * 0.14, Y)


def with_forest(fn, density, seed):
    """Raise the ground under woods by the canopy height so forests read as volumes on the horizon."""
    def wrapped(X, Y, s):
        h, inf = fn(X, Y, s)
        m = forest_mask(X, Y, h, inf, density, seed)
        crowns = fbm(X / 0.9, Y / 0.9, seed + 302, 2)
        inf["forest"] = m
        return h + m * (CANOPY_H + (crowns - 0.5) * 0.9), inf
    return wrapped


def bake_color(fn, seed, pal, info, res=1024):
    """Planar colour map (u=x, v=y) from height, slope and noise, plus a cliff strip (u=x, v=z)."""
    rows = int(res * PLANAR_V)
    ys, xs = np.mgrid[0:rows, 0:res]
    X = (xs / (res - 1) - 0.5) * W
    Y = (ys / (rows - 1)) * D
    H, tinfo = fn(X, Y, seed)
    gy, gx = np.gradient(H, D / rows, W / res)
    slope = np.sqrt(gx * gx + gy * gy)
    c = lambda k: np.array(pal[k], dtype=np.float64) / 255.0
    n1 = fbm(X / 6, Y / 6, seed + 40, 4)[..., None]
    n2 = fbm(X / 1.6, Y / 1.6, seed + 41, 3)[..., None]
    grass = c("grass") * (0.82 + 0.3 * n1) + (c("dry") - c("grass")) * smoothstep(0.55, 0.8, n1) * 0.7
    col = grass
    rockiness = smoothstep(0.55, 1.1, slope)[..., None]
    rock = c("rock") * (0.78 + 0.34 * n2)
    if info.get("strata"):
        bands = (0.5 + 0.5 * np.sin(H * 1.7 + n1[..., 0] * 3))[..., None]
        rock = rock * (0.86 + 0.16 * bands)
    col = col * (1 - rockiness) + rock * rockiness
    if info.get("rows"):
        # field parcels with rows in alternating directions and crop colours
        px = np.floor((X + fbm(X / 20, Y / 20, seed + 5) * 10) / 14)
        py = np.floor((Y + fbm(X / 18, Y / 18, seed + 6) * 6) / 9)
        parcel = _hash2(px.astype(np.int64), py.astype(np.int64), seed)
        angle = parcel * np.pi
        stripes = 0.5 + 0.5 * np.sin((X * np.cos(angle) + Y * np.sin(angle)) * 3.2)
        spec = CROPS[info.get("crop") or "meadow"]
        crop_a = np.array(spec["a"]) / 255.0
        crop_b = np.array(spec["b"]) / 255.0
        crop = np.where((parcel < spec["share"])[..., None], crop_a,
                        np.where((parcel < spec["share"] + 0.25)[..., None], crop_b, c("grass") * (0.9 + 0.2 * n1)))
        flat = (1 - smoothstep(0.25, 0.5, slope))[..., None] * (1 - smoothstep(D * 0.55, D * 0.7, Y))[..., None]
        k = spec["rows"]
        field = crop * (1 - k * 0.16 + k * 0.18 * stripes[..., None]) + c("dirt") * 0.15 * k * (1 - stripes[..., None])
        # hedgerows between parcels
        edge_x = np.abs(((X + fbm(X / 20, Y / 20, seed + 5) * 10) / 14) % 1 - 0.5) > 0.47
        edge_y = np.abs(((Y + fbm(X / 18, Y / 18, seed + 6) * 6) / 9) % 1 - 0.5) > 0.46
        hedge = (edge_x | edge_y)[..., None] * spec["hedge"]
        field = field * (1 - hedge) + c("leaf") * 0.9 * hedge
        if spec.get("trees"):
            gx2 = (X / 1.3) % 1 - 0.5
            gy2 = (Y / 1.2) % 1 - 0.5
            dot = (1 - smoothstep(0.18, 0.34, np.hypot(gx2, gy2)))[..., None] * (parcel < spec["share"])[..., None]
            field = field * (1 - dot) + np.array([112, 124, 86]) / 255.0 * (0.85 + 0.2 * n2) * dot
        col = col * (1 - flat) + field * flat
    if info.get("dunes"):
        ripple = 0.5 + 0.5 * np.sin((X + Y * 0.4) * 2.4 + n2[..., 0] * 3)
        sandc = c("sand") * (0.86 + 0.12 * ripple[..., None] + 0.1 * n1)
        col = sandc * (1 - rockiness * 0.5) + rock * rockiness * 0.5
    if "snow_line" in info:
        snow = smoothstep(info["snow_line"] - 3, info["snow_line"] + 2, H + n1[..., 0] * 5)[..., None]
        snow = snow * (1 - smoothstep(1.4, 2.2, slope))[..., None]
        col = col * (1 - snow) + c("snow") * (0.92 + 0.08 * n2) * snow
    wl = info.get("water", -99)
    beach = (1 - smoothstep(wl + 0.2, wl + 1.6, H))[..., None]
    shore = c("sand") * (0.9 + 0.15 * n2)
    if info.get("marsh"):
        beach = (1 - smoothstep(wl + 0.05, wl + 0.5, H))[..., None]
        shore = (c("grass") * 0.7 + c("dry") * 0.3) * (0.8 + 0.3 * n2)  # reed beds
    col = col * (1 - beach) + shore * beach
    if info.get("ash"):
        upper = smoothstep(8, 17, H)[..., None]
        col = col * (1 - upper) + (c("rock") * (0.85 + 0.25 * n2)) * upper
        rim = smoothstep(17, 20, H)[..., None]
        col = col * (1 - rim * 0.5) + c("dirt") * 0.6 * rim * 0.5
    fm = tinfo.get("forest")
    if fm is not None and fm.max() > 0:
        # canopy: many overlapping crowns in two greens with sunlit tops and darker stand edges
        cx = fbm(X / 0.55, Y / 0.55, seed + 310, 2)
        cell = 0.5 + 0.5 * np.sin(X * 3.4 + np.sin(Y * 2.9) * 2) * np.sin(Y * 3.1 + np.sin(X * 2.3) * 2)
        lit = np.clip(0.75 + 0.5 * (cell - 0.5) + 0.3 * (cx - 0.5), 0.45, 1.15)[..., None]
        tone = smoothstep(0.35, 0.65, fbm(X / 4, Y / 4, seed + 311, 3))[..., None]
        canopy = (c("leaf") * (1 - tone) + c("leaf2") * tone) * lit
        edge_dark = (1 - smoothstep(0.2, 0.6, fm))[..., None] * 0.25
        f = fm[..., None]
        col = col * (1 - f) + canopy * (1 - edge_dark) * f
    if info.get("terraces"):
        band = 0.5 + 0.5 * np.sin(H * 3.0)
        mid = (smoothstep(3, 6, H) * (1 - smoothstep(14, 18, H)))[..., None]
        col = col * (1 - mid * 0.35) + (np.array([96, 118, 60]) / 255.0 * (0.8 + 0.3 * band[..., None])) * mid * 0.35
    # cavity darkening: valleys a little darker, ridges a little lighter
    blur = fbm(X / 3, Y / 3, seed + 60, 2)
    lap = (np.roll(H, 3, 0) + np.roll(H, -3, 0) + np.roll(H, 3, 1) + np.roll(H, -3, 1) - 4 * H)
    cav = np.clip(lap * 0.35, -0.12, 0.12)[..., None]
    col = col * (1 - cav) * (0.97 + 0.06 * blur[..., None])
    # Cliff strip: rock seen from the side, with horizontal strata and weathering streaks.
    srows = res - rows
    zs, xs2 = np.mgrid[0:srows, 0:res]
    SX = (xs2 / (res - 1) - 0.5) * W
    SZ = zs / (srows - 1) * info["zrange"][1] + (1 - zs / (srows - 1)) * info["zrange"][0]
    sn = fbm(SX / 2.5, SZ / 0.9, seed + 90, 4)[..., None]
    streak = fbm(SX / 0.7, SZ / 9, seed + 91, 3)[..., None]
    strip = c("rock") * (0.72 + 0.3 * sn) * (0.9 + 0.14 * streak)
    if info.get("strata"):
        strip = strip * (0.88 + 0.14 * (0.5 + 0.5 * np.sin(SZ * 2.3 + sn[..., 0] * 4)))[..., None]
    top_moss = smoothstep(info["zrange"][1] * 0.8, info["zrange"][1], SZ)[..., None]
    strip = strip * (1 - top_moss * 0.5) + c("grass") * 0.8 * top_moss * 0.5
    if info.get("haze"):
        sky = np.array([0.66, 0.74, 0.84])
        hz = (smoothstep(D * 0.35, D, Y) * 0.35)[..., None]
        col = col * (1 - hz) + sky * hz
    return np.clip(np.concatenate([col, strip], axis=0), 0, 1)


def image_from_array(name, arr):
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    rgba = np.concatenate([arr, np.ones((h, w, 1))], axis=2).astype(np.float32)
    # Blender pixel rows go bottom-up; our v increases with Y (towards the back) so keep as is.
    img.pixels.foreach_set(rgba.ravel())
    img.pack()
    return img


def textured_material(name, img, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    return m


def terrain_detail_maps(fn, seed, info, res=512):
    """Independent macro-material masks + micro relief, not luminance-as-height.
    Same planar/cliff atlas as the existing color texture. World-space scales
    make the texture detail stable across resolutions and site seeds.
    """
    rows = int(res * PLANAR_V)
    ys, xs = np.mgrid[0:rows, 0:res]
    X = (xs / (res - 1) - 0.5) * W
    Y = ys / (rows - 1) * D
    H, tinfo = fn(X, Y, seed)
    dy, dx = D / (rows - 1), W / (res - 1)
    gy, gx = np.gradient(H, dy, dx)
    slope = np.hypot(gx, gy)
    rock = smoothstep(.55, 1.1, slope)
    if info.get("ash"):
        rock = np.maximum(rock, smoothstep(8, 17, H))
    wet = 1 - smoothstep(info.get("water", -99) + .15, info.get("water", -99) + 1.5, H)
    forest = tinfo.get("forest", np.zeros_like(H))
    snow = np.zeros_like(H)
    if "snow_line" in info:
        snow = smoothstep(info["snow_line"]-3,info["snow_line"]+2,H) * (1-smoothstep(1.4,2.2,slope))
    if info.get("palette") == "winter":
        snow = np.maximum(snow, 1-rock)
    # Rock grains are coarser than soil. Wet banks smooth micro-relief,
    # and under-canopy surfaces remain matte rather than mirror-like.
    soil = (fbm(X/.62,Y/.62,seed+810,3)-.5)*.045
    stone = (ridged(X/.95,Y/.95,seed+811,3)-.5)*.14
    micro = (soil*(1-rock) + stone*rock) * (1-.60*wet) * (1-.55*snow)
    micro *= 1-.25*forest
    rough = np.clip(.92-.09*rock-.32*wet-.10*snow+.03*forest, .48,.96)
    def normals(relief, sy, sx):
        ry,rx = np.gradient(relief,sy,sx)
        n = np.stack([-rx,-ry,np.ones_like(rx)],axis=2)
        n /= np.linalg.norm(n,axis=2,keepdims=True)
        return n*.5+.5
    top_normal = normals(micro, dy, dx)
    # Side-facing atlas has its own meters-per-texel and anisotropic strata.
    srows=res-rows
    zs,xs2=np.mgrid[0:srows,0:res]
    SX=(xs2/(res-1)-.5)*W
    zlo,zhi=info["zrange"]
    SZ=zlo+zs/(srows-1)*(zhi-zlo)
    stripe=(fbm(SX/1.8,SZ/.65,seed+812,3)-.5)*.09
    if info.get("strata"):
        stripe += .035*np.sin(SZ*2.3+fbm(SX/2.5,SZ/.9,seed+90,3)*3)
    side_normal=normals(stripe,max((zhi-zlo)/(srows-1),1e-4),dx)
    side_rough=np.clip(.84+.07*(fbm(SX/2.5,SZ/.9,seed+813,3)-.5),.75,.92)
    normal=np.concatenate([top_normal,side_normal],axis=0)
    # A one-pixel flat seam avoids cross-island normal sampling at atlas joins.
    normal[rows-1:rows+1,:,:]=(.5,.5,1)
    roughness=np.repeat(np.concatenate([rough,side_rough],axis=0)[...,None],3,axis=2)
    return normal, roughness


def add_terrain_detail(material, fn, seed, info):
    normal, rough = terrain_detail_maps(fn, seed, info)
    if not (np.isfinite(normal).all() and np.isfinite(rough).all()):
        raise ValueError("non-finite terrain detail")
    nt=material.node_tree
    bsdf=nt.nodes.get("Principled BSDF")
    for name,arr in (("terrain_micro_normal",normal),("terrain_roughness",rough)):
        image=image_from_array(name,arr)
        image.colorspace_settings.name="Non-Color"
        tex=nt.nodes.new("ShaderNodeTexImage")
        tex.image=image
        tex.interpolation="Linear"
        if name.endswith("normal"):
            n=nt.nodes.new("ShaderNodeNormalMap")
            n.inputs["Strength"].default_value=.65
            nt.links.new(tex.outputs["Color"],n.inputs["Color"])
            nt.links.new(n.outputs["Normal"],bsdf.inputs["Normal"])
        else:
            nt.links.new(tex.outputs["Color"],bsdf.inputs["Roughness"])


# ----------------------------------------------------------------- meshes ---


def terrain_mesh(fn, seed, nx=101, ny=61):
    xs = np.linspace(-W / 2, W / 2, nx)
    ys = np.linspace(0, D, ny)
    X, Y = np.meshgrid(xs, ys)
    H, info = fn(X, Y, seed)
    # Taper the edges into the ground so the backdrop sits on the game's voxel hill.
    edge = np.minimum.reduce([smoothstep(-W / 2, -W / 2 + 6, X), smoothstep(W / 2, W / 2 - 6, X),
                              smoothstep(D, D - 5, Y)])
    H = H * edge - (1 - edge) * 2.0
    info["zrange"] = (float(H.min()), float(H.max()))
    info["edge"] = edge
    z0, z1 = info["zrange"]
    # Cliff faces are chosen from a smoothed slope so the rock/grass boundary is a clean line, not teeth.
    Hs = H.copy()
    for _ in range(3):
        Hs = (Hs + np.roll(Hs, 1, 0) + np.roll(Hs, -1, 0) + np.roll(Hs, 1, 1) + np.roll(Hs, -1, 1)) / 5
    gy, gx = np.gradient(Hs, ys[1] - ys[0], xs[1] - xs[0])
    cell_slope = np.sqrt(gx * gx + gy * gy)
    me = bpy.data.meshes.new("terrain")
    bm = bmesh.new()
    verts = [[bm.verts.new((X[j, i], Y[j, i], H[j, i])) for i in range(nx)] for j in range(ny)]
    uv = bm.loops.layers.uv.new("UVMap")
    for j in range(ny - 1):
        for i in range(nx - 1):
            f = bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
            # shore banks stay on the planar map; only real rock walls above the waterline use the cliff strip
            steep = cell_slope[j:j + 2, i:i + 2].mean() > 1.15 and H[j:j + 2, i:i + 2].min() > info.get("water", -99) + 1.2
            for loop in f.loops:
                p = loop.vert.co
                if steep:
                    loop[uv].uv = ((p.x + W / 2) / W, PLANAR_V + (1 - PLANAR_V) * (p.z - z0) / max(1e-3, z1 - z0))
                else:
                    loop[uv].uv = ((p.x + W / 2) / W, PLANAR_V * p.y / D)
            f.smooth = True
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Terrain", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, H, info, xs, ys


def height_at(H, xs, ys, x, y):
    i = int(np.clip((x - xs[0]) / (xs[-1] - xs[0]) * (len(xs) - 1), 0, len(xs) - 1))
    j = int(np.clip((y - ys[0]) / (ys[-1] - ys[0]) * (len(ys) - 1), 0, len(ys) - 1))
    return float(H[j, i])


def atlas_image(pal):
    """4x4 swatch atlas for vegetation and rocks with gentle noise inside each swatch."""
    res, cells = 128, 4
    rng = np.random.default_rng(7)
    keys = ["leaf", "leaf2", "bark", "rock", "dry", "grass", "dirt", "sand", "leaf3"]
    arr = np.zeros((res, res, 3))
    cs = res // cells
    for k, key in enumerate(keys):
        cx, cy = k % cells, k // cells
        base = np.array(pal.get(key, pal["leaf"])) / 255.0
        if key == "leaf3":
            base = np.array(pal["leaf"]) / 255.0 * 0.72
        noise = rng.normal(0, 0.04, (cs, cs, 1))
        arr[cy * cs:(cy + 1) * cs, cx * cs:(cx + 1) * cs] = np.clip(base * (1 + noise), 0, 1)
    return arr, {key: ((k % cells + 0.5) / cells, (k // cells + 0.5) / cells) for k, key in enumerate(keys)}


def blob(bm, uvl, center, radius, squash, rng, uvxy, subdiv=2, jitter=0.22):
    geom = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)["verts"]
    for v in geom:
        d = v.co.normalized()
        n = 1 + jitter * (rng.random() * 2 - 1)
        v.co = Vector((d.x * radius * n, d.y * radius * n, d.z * radius * squash * n)) + Vector(center)
    faces = {f for v in geom for f in v.link_faces}
    for f in faces:
        f.smooth = True
        for loop in f.loops:
            loop[uvl].uv = uvxy


def trunk(bm, uvl, base, height, radius, uvxy, lean=(0, 0), segments=6):
    res = bmesh.ops.create_cone(bm, cap_ends=False, segments=segments, radius1=radius, radius2=radius * 0.6, depth=height)
    for v in res["verts"]:
        t = (v.co.z + height / 2) / height
        v.co = Vector((v.co.x + lean[0] * t * height, v.co.y + lean[1] * t * height, v.co.z + height / 2)) + Vector(base)
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.smooth = True
        for loop in f.loops:
            loop[uvl].uv = uvxy


# One low-poly crown per species for the horizon budget: (crown radius, vertical squash, crown height, trunk height)
LOW_TREES = {"willow": (1.5, 1.1, 2.6, 2.4), "pine": (1.6, 0.42, 3.5, 3.4), "conifer": (0.9, 2.6, 3.2, 1.2),
             "cypress": (0.7, 4.2, 3.0, 0.8), "palm": (1.3, 0.25, 5.2, 5.4), "acacia": (2.0, 0.28, 3.0, 2.8),
             "broadleaf": (1.3, 0.85, 2.6, 2.2)}


def plan_trees(H, xs, ys, info, arch, seed, count):
    """Every tree of the site: drawn into the canopy texture; the best silhouette ones become meshes."""
    rng = np.random.default_rng(seed + 5)
    wl = info.get("water", -99)
    out, tries = [], 0
    while len(out) < count and tries < count * 40:
        tries += 1
        x, y = rng.uniform(-W / 2 + 7, W / 2 - 7), rng.uniform(D * 0.1, D * 0.93)
        z = height_at(H, xs, ys, x, y)
        if z < wl + 0.8 or math.hypot(height_at(H, xs, ys, x + 1, y) - z, height_at(H, xs, ys, x, y + 1) - z) > 0.9:
            continue
        if info.get("ash") and z > 9:
            continue
        if value_noise(np.array([x / 9]), np.array([y / 9]), seed + 77)[0] < arch.get("clump", 0.42):
            continue
        out.append((x, y, z, rng.uniform(0.75, 1.3) * 0.5 * arch.get("tree_scale", 1.0)))
    return out


def paint_canopy(col, trees, pal, kind, seed):
    """Soft crowns with a shadow on the planar part of the terrain texture (v 0..PLANAR_V)."""
    res = col.shape[1]
    rows = int(res * PLANAR_V)
    rng = np.random.default_rng(seed + 9)
    leaf = [np.array(pal["leaf"]) / 255.0, np.array(pal["leaf2"]) / 255.0, np.array(pal["leaf"]) / 255.0 * 0.72]
    rad_k = LOW_TREES.get(kind, LOW_TREES["broadleaf"])[0]
    for x, y, z, s in trees:
        cx, cy = (x + W / 2) / W * (res - 1), y / D * (rows - 1)
        r = max(1.5, rad_k * s * 1.25 * res / W)
        x0, x1 = int(max(0, cx - r * 2)), int(min(res, cx + r * 2 + 1))
        y0, y1 = int(max(0, cy - r * 2)), int(min(rows, cy + r * 2 + 1))
        if x1 <= x0 or y1 <= y0:
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1]
        shadow = np.clip(1 - np.hypot(xx - cx - r * 0.5, yy - cy + r * 0.4) / (r * 1.2), 0, 1)[..., None]
        col[y0:y1, x0:x1] *= 1 - 0.35 * shadow
        d = np.hypot(xx - cx, yy - cy) / r
        crown = np.clip(1 - d, 0, 1)[..., None] ** 0.6
        shade = 0.82 + 0.3 * np.clip((xx - cx) / r * -0.5 + (yy - cy) / r * 0.5, -0.5, 0.5)[..., None]
        c = leaf[int(rng.integers(0, 3))] * shade
        col[y0:y1, x0:x1] = col[y0:y1, x0:x1] * (1 - crown) + c * crown
    return col


def low_vegetation(trees, H, xs, ys, info, arch, pal, seed, budget):
    """Mesh only the trees that read on the skyline (back rows and high ground), within the triangle budget."""
    rng = np.random.default_rng(seed + 11)
    kind = arch["tree_kind"]
    if arch.get("regional_trees"):
        kind = {"nordic": "conifer", "alpine": "conifer", "tropical": "palm", "arid": "palm",
                "savanna": "acacia", "mediterranean": arch["tree_kind"]}.get(info.get("palette"), "broadleaf")
    if kind == "palm_mix":
        kind = "palm"
    rad, squash, crown_h, trunk_h = LOW_TREES.get(kind, LOW_TREES["broadleaf"])
    per_tree = 20 + 8
    n = max(0, budget // per_tree)
    ranked = sorted(trees, key=lambda t: -(t[2] + t[1] * 0.35))[:n]
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    _, swatch = atlas_image(pal)
    greens = [swatch["leaf"], swatch["leaf2"], swatch["leaf3"]]
    for x, y, z, s in ranked:
        trunk(bm, uvl, (x, y, z - 0.2), trunk_h * s, 0.22 * s, swatch["bark"], segments=4,
              lean=(rng.uniform(-.15, .15), 0) if kind == "palm" else (0, 0))
        blob(bm, uvl, (x, y, z + crown_h * s), rad * s, squash, rng, greens[int(rng.integers(0, 3))], subdiv=1, jitter=0.18)
    if not bm.faces:
        bm.free()
        return [], 0, kind
    me = bpy.data.meshes.new("vegetation")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Vegetation", me)
    bpy.context.scene.collection.objects.link(ob)
    return [ob], len(ranked), kind


def vegetation(H, xs, ys, info, arch, pal, seed):
    rng = np.random.default_rng(seed)
    # Roblox caps triangles per mesh, so vegetation is split into strips across the horizon.
    bins = 4
    bms = [bmesh.new() for _ in range(bins)]
    uvls = [b.loops.layers.uv.new("UVMap") for b in bms]

    def strip_for(x):
        k = int(np.clip((x + W / 2) / W * bins, 0, bins - 1))
        return bms[k], uvls[k]
    _, swatch = atlas_image(pal)
    placed, tries = 0, 0
    wl = info.get("water", -99)
    target = int(arch["trees"] * 1.5)
    while placed < target and tries < target * 40:
        tries += 1
        x = rng.uniform(-W / 2 + 8, W / 2 - 8)
        y = rng.uniform(D * 0.12, D * 0.92)
        z = height_at(H, xs, ys, x, y)
        zx = height_at(H, xs, ys, x + 1, y) - z
        zy = height_at(H, xs, ys, x, y + 1) - z
        if z < wl + 0.8 or math.hypot(zx, zy) > 0.9:
            continue
        if info.get("ash") and z > 9:
            continue
        # clump: favour existing neighbourhoods via noise threshold
        if value_noise(np.array([x / 9]), np.array([y / 9]), seed + 77)[0] < arch.get("clump", 0.42):
            continue
        s = rng.uniform(0.75, 1.3) * 0.5 * arch.get("tree_scale", 1.0)
        bm, uvl = strip_for(x)
        kind = arch["tree_kind"]
        if arch.get("regional_trees"):
            kind = {"nordic": "conifer", "alpine": "conifer", "tropical": "palm_mix", "arid": "palm",
                    "savanna": "acacia", "mediterranean": arch["tree_kind"]}.get(info.get("palette"), "broadleaf")
        greens = [swatch["leaf"], swatch["leaf2"], swatch["leaf3"]]
        g = greens[int(rng.integers(0, 3))]
        if kind == "willow":
            trunk(bm, uvl, (x, y, z - 0.2), 2.6 * s, 0.28 * s, swatch["bark"], lean=(rng.uniform(-.15, .15), 0))
            # weeping crown: a rounded top with curtains hanging to the ground on all sides
            blob(bm, uvl, (x, y, z + 3.3 * s), 1.7 * s, 0.75, rng, g, subdiv=1, jitter=0.15)
            for k in range(5):
                a = k / 5 * math.tau + rng.uniform(-.3, .3)
                blob(bm, uvl, (x + math.cos(a) * 1.3 * s, y + math.sin(a) * 1.1 * s, z + 2.0 * s), 0.85 * s, 2.0, rng,
                     greens[(k + 1) % 3], subdiv=1, jitter=0.2)
        elif kind == "pine":
            trunk(bm, uvl, (x, y, z - 0.2), 3.4 * s, 0.22 * s, swatch["bark"], lean=(rng.uniform(-.25, .25), rng.uniform(-.1, .1)))
            # umbrella pine: tall bare trunk, wide flat crown made of a few lobes
            for k in range(4):
                a = k / 4 * math.tau + rng.uniform(-.4, .4)
                blob(bm, uvl, (x + math.cos(a) * 0.9 * s + 0.4 * s, y + math.sin(a) * 0.7 * s, z + 3.5 * s),
                     1.15 * s, 0.42, rng, greens[k % 3], subdiv=1, jitter=0.18)
        elif kind == "conifer":
            trunk(bm, uvl, (x, y, z - 0.2), 1.2 * s, 0.2 * s, swatch["bark"])
            h0 = rng.uniform(4.2, 6.0) * s
            for k in range(4):  # stacked narrowing tiers -> spire silhouette
                t = k / 4
                blob(bm, uvl, (x, y, z + 1.0 * s + t * h0), (1.15 - t * 0.85) * s, 0.9, rng, greens[k % 3], subdiv=1, jitter=0.12)
        elif kind == "cypress":
            trunk(bm, uvl, (x, y, z - 0.2), 0.8 * s, 0.18 * s, swatch["bark"])
            blob(bm, uvl, (x, y, z + 3.0 * s), 0.7 * s, 4.2, rng, swatch["leaf3"], subdiv=1, jitter=0.1)
        elif kind in ("palm", "palm_mix") and (kind == "palm" or rng.random() < 0.45):
            lean = (rng.uniform(-.3, .3), rng.uniform(-.2, .2))
            hgt = rng.uniform(4.5, 6.5) * s
            trunk(bm, uvl, (x, y, z - 0.2), hgt, 0.16 * s, swatch["bark"], lean=lean)
            top = (x + lean[0] * hgt, y + lean[1] * hgt, z + hgt - 0.2)
            for k in range(6):  # fronds: flat drooping ellipsoids radiating from the crown
                a = k / 6 * math.tau
                blob(bm, uvl, (top[0] + math.cos(a) * 1.1 * s, top[1] + math.sin(a) * 1.1 * s, top[2] - 0.25 * s),
                     0.95 * s, 0.22, rng, greens[k % 3], subdiv=1, jitter=0.15)
        elif kind == "acacia":
            trunk(bm, uvl, (x, y, z - 0.2), 2.8 * s, 0.2 * s, swatch["bark"], lean=(rng.uniform(-.2, .2), 0))
            blob(bm, uvl, (x, y, z + 3.0 * s), 2.2 * s, 0.28, rng, greens[int(rng.integers(0, 3))], subdiv=1, jitter=0.15)
        else:
            trunk(bm, uvl, (x, y, z - 0.2), 2.2 * s, 0.26 * s, swatch["bark"])
            for k in range(4):
                blob(bm, uvl, (x + rng.uniform(-.9, .9) * s, y + rng.uniform(-.7, .7) * s, z + (2.2 + rng.uniform(0, 1.1)) * s),
                     rng.uniform(0.9, 1.3) * s, 0.85, rng, greens[(k + int(rng.integers(0, 3))) % 3], subdiv=1, jitter=0.22)
        placed += 1
    spec = CROPS.get(info.get("crop") or "", {})
    if spec.get("trees"):
        olive = (np.array([118, 128, 90]) / 255.0)
        for gx in np.arange(-W / 2 + 6, W / 2 - 6, 2.6):
            for gy in np.arange(D * 0.08, D * 0.6, 2.4):
                x, y = gx + rng.uniform(-.3, .3), gy + rng.uniform(-.3, .3)
                z = height_at(H, xs, ys, x, y)
                if math.hypot(height_at(H, xs, ys, x + 1, y) - z, height_at(H, xs, ys, x, y + 1) - z) > 0.35:
                    continue
                if value_noise(np.array([x / 14]), np.array([y / 9]), seed + 3)[0] > 0.62:
                    continue  # leave some parcels open
                bm, uvl = strip_for(x)
                trunk(bm, uvl, (x, y, z - 0.1), 0.6, 0.09, swatch["bark"])
                blob(bm, uvl, (x, y, z + 0.75), 0.55, 0.75, rng, swatch["leaf2"], subdiv=1, jitter=0.2)
                placed += 1
    rocks = 0
    while rocks < arch["rocks"]:
        x = rng.uniform(-W / 2 + 6, W / 2 - 6)
        y = rng.uniform(D * 0.15, D * 0.9)
        z = height_at(H, xs, ys, x, y)
        if z < wl + 0.3:
            continue
        s = rng.uniform(0.6, 1.8) * 0.6
        bm, uvl = strip_for(x)
        blob(bm, uvl, (x, y, z + 0.1 * s), s, 0.6, rng, swatch["rock"], subdiv=1, jitter=0.35)
        rocks += 1
    obs = []
    for k, b in enumerate(bms):
        if not b.faces:
            b.free()
            continue
        me = bpy.data.meshes.new(f"vegetation_{k}")
        b.to_mesh(me)
        b.free()
        ob = bpy.data.objects.new(f"Vegetation{k + 1}", me)
        bpy.context.scene.collection.objects.link(ob)
        obs.append(ob)
    return obs, placed


def decimate_to(ob, target):
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris <= target:
        return tris
    for o in bpy.context.scene.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    mod = ob.modifiers.new("budget", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = target / tris
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def water_mesh(level, pal, H=None, xs=None, ys=None, edge=None, step=1):
    if level < -50:
        return None
    me = bpy.data.meshes.new("water")
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    cache = {}

    def vert(i, j):
        if (i, j) not in cache:
            cache[(i, j)] = bm.verts.new((xs[i], ys[j], level))
        return cache[(i, j)]
    cells = 0
    for j in range(0, len(ys) - step, step):
        for i in range(0, len(xs) - step, step):
            corner = H[j:j + step + 1, i:i + step + 1]
            if corner.min() < level and edge[j:j + step + 1, i:i + step + 1].min() > 0.35:
                f = bm.faces.new((vert(i, j), vert(i + step, j), vert(i + step, j + step), vert(i, j + step)))
                for loop in f.loops:
                    loop[uvl].uv = (0.5, float(np.clip(loop.vert.co.y / D, 0.02, 0.98)))
                cells += 1
    if not cells:
        bm.free()
        return None
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Water", me)
    bpy.context.scene.collection.objects.link(ob)
    res = 64
    v = np.linspace(0, 1, res)[:, None, None]
    sh, dp = np.array(pal["wsh"]) / 255.0, np.array(pal["wdp"]) / 255.0
    arr = np.broadcast_to(sh * (1 - v) + dp * v, (res, res, 3)).copy()
    ob.data.materials.append(textured_material("water_mat", image_from_array("water_tex", arr), rough=0.25))
    return ob

# ---------------------------------------------------------------- preview ---


def preview(objs, out_png, far=True):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
    scene.collection.objects.link(cam)
    if far:  # the game's horizon view: low and distant, whole model in frame
        cam.location = (0, -265, 16)
        cam.data.lens = 85
        target = Vector((0, D * 0.5, 7))
    else:
        cam.location = (-20, -62, 34)
        cam.data.lens = 35
        target = Vector((0, D * 0.45, 4))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.clip_end = 2000
    scene.camera = cam
    sun = bpy.data.objects.get("PreviewSun")
    if not sun:
        sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
        sun.data.energy = 3.2
        sun.data.angle = math.radians(3)
        sun.rotation_euler = (math.radians(55), math.radians(8), math.radians(-35))
        scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.62, 0.9, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    scene.world = world
    r = scene.render
    r.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.device = "CPU"
    scene.view_settings.view_transform = "AgX"
    r.resolution_x, r.resolution_y = 1100, 520
    r.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


# ------------------------------------------------------------------ main ---


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--site", required=True)
    ap.add_argument("--archetype", required=True, choices=sorted(ARCHETYPES))
    ap.add_argument("--palette", choices=sorted(PALETTES), default=None)
    ap.add_argument("--crop", choices=sorted(CROPS), default=None)
    ap.add_argument("--coast", choices=["cliff", "bluff", "low"], default=None)
    ap.add_argument("--cones", action="store_true", help="sea_far: volcanic cones")
    ap.add_argument("--terraces", action="store_true", help="sea_far: terraced vineyards")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--out", default="build/field")
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--pbr-detail", action="store_true", help="opt-in terrain height/slope micro-normal and roughness; private compare first")
    ap.add_argument("--budget", type=int, default=2400,
                    help="total triangles; the Mare registrar accepts horizon backdrops up to 2,500")
    a = ap.parse_args(argv)
    seed = a.seed if a.seed is not None else sum(ord(ch) * (i + 1) for i, ch in enumerate(a.site)) % 9973
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arch = ARCHETYPES[a.archetype]
    pal = PALETTES[a.palette or arch["palette"]]
    global COAST_STYLE, SEA_CONES, SEA_TERRACES
    COAST_STYLE, SEA_CONES, SEA_TERRACES = a.coast, a.cones, a.terraces
    # Naval horizon pieces keep their own key (sea_<area>_far); land backdrops are field_<site>.
    stem = a.site if a.site.startswith("sea_") else f"field_{a.site}"
    if a.pbr_detail and any((out / f"{stem}{suffix}").exists() for suffix in (".glb", ".json", "_near.png", "_far.png")):
        sys.exit("PBR_DETAIL_REQUIRES_NEW_CANDIDATE_DESTINATION")
    base_fn = arch["fn"]
    flip = -1.0 if (seed * 7919) % 2 else 1.0  # mirror half of the sites left/right

    def fn(X, Y, s, _f=base_fn):
        h, inf = _f(X * flip, Y, s)
        if a.crop:
            inf["crop"] = a.crop
        if (a.palette or arch["palette"]) == "winter":
            inf["crop"] = "snowfield"
        inf["palette"] = a.palette or arch["palette"]
        return h, inf

    fn = with_forest(fn, arch.get("forest", 0.0), seed)
    ter, H, info, xs, ys = terrain_mesh(fn, seed)
    col = bake_color(fn, seed, pal, info)
    planned = plan_trees(H, xs, ys, info, arch, seed, int(arch["trees"] * 2.2))
    water_budget = 160
    veg_budget = int(a.budget * 0.3)
    vegs, trees, kind = low_vegetation(planned, H, xs, ys, info, arch, pal, seed, veg_budget)
    col = paint_canopy(col, [t for t in planned if t[3] > 0.55], pal, kind, seed)  # a few lone trees outside woods
    terrain_mat = textured_material("terrain_mat", image_from_array("terrain_tex", col))
    if a.pbr_detail:
        add_terrain_detail(terrain_mat, fn, seed, info)
    ter.data.materials.append(terrain_mat)
    atlas, _ = atlas_image(pal)
    veg_mat = textured_material("vegetation_mat", image_from_array("vegetation_tex", atlas), rough=0.8)
    for v in vegs:
        v.data.materials.append(veg_mat)
    wat = None if arch.get("no_water") else water_mesh(info.get("water", -99), pal, H, xs, ys, info["edge"], step=4)
    if wat:
        decimate_to(wat, water_budget)
    used = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in [*vegs, wat] if o)
    decimate_to(ter, max(600, a.budget - used))
    objs = [o for o in [ter, *vegs, wat] if o]

    # Y-up glTF; pivot at the bottom centre of the front edge, as the game grounds the model.
    glb = out / f"{stem}.glb"
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True,
                              export_materials="EXPORT", export_image_format="JPEG", export_jpeg_quality=88,
                              export_apply=True)
    per_mesh = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
    tris = sum(per_mesh.values())
    # Silhouette signature for the batch review: skyline seen from the front, 32 columns, normalised.
    # interior columns only: the tapered edges are the same for every site and would dominate
    cols = np.linspace(int(H.shape[1] * 0.1), int(H.shape[1] * 0.9), 24).astype(int)
    norm = lambda v: ((v - v.mean()) / (v.std() + 1e-6))
    front = H[int(H.shape[0] * 0.3)]
    sky = np.concatenate([norm(np.array([H[:, c].max() for c in cols])), norm(np.array([H[:, c].mean() for c in cols])),
                          norm(front[cols])]).round(3).tolist()
    relief = round(float(H.max() - np.median(H)), 2)
    report = dict(site=a.site, archetype=a.archetype, palette=a.palette or arch["palette"], crop=a.crop, coast=a.coast, seed=seed,
                  triangles=tris, trees=trees, paintedTrees=len(planned), budget=a.budget,
                  silhouette=sky, relief=relief, forestShare=round(float((info.get("forest", np.zeros(1)) > 0.5).mean()), 3),
                  bytes=glb.stat().st_size, meshes=len(objs), maxMeshTriangles=max(per_mesh.values()))
    if a.pbr_detail:
        report["pbrDetail"] = "height-slope-micro-relief-v1"
    # Roblox mesh import limit: keep every single mesh under 20k triangles.
    if report["maxMeshTriangles"] > 20000 or tris > a.budget + 100 or report["bytes"] > 2_000_000:
        print("VIBE_FIELD_BACKDROP_FAILED=over budget " + json.dumps(dict(per_mesh, bytes=report["bytes"])))
        sys.exit(1)
    if a.preview:
        preview(objs, out / f"{stem}_far.png", far=True)
        preview(objs, out / f"{stem}_near.png", far=False)
    report["file"] = f"{stem}.glb"
    (out / f"{stem}.json").write_text(json.dumps(report))
    print("VIBE_FIELD_BACKDROP=" + json.dumps(report, separators=(",", ":")))


main()

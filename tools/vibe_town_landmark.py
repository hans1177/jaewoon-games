"""Vibe port landmark generator (Blender 4.2, headless): `Town/<port>_landmark_base|full` for all 181 Mare Essentia ports.

Owner 2026-12-22 "랜드마크 제작 필요 아이디어 필요 적용". Landmarks stay per port (they are the port's face), but are built
from 19 parametric archetypes so one generator covers every port:

  campanile cathedral keep star_fort manueline mosque pagoda tenshu stupa gopuram baroque steeple onion trade_fort
  longhouse town_hall pharos gate parthenon

  base = 2~3 stage (scaffolding, unfinished top, fewer details)   full = 4+ stage (finished, finials, flags, gilding)

PORTS maps each port to (archetype, culture group palette from vibe_town_building, params). Port-seeded proportions keep
two ports with the same archetype from looking identical. Pivot ground centre, front -Y (-Z after glTF), <= 3,000 triangles.

  blender -b --factory-startup --python tools/vibe_town_landmark.py -- --asset venice_landmark_full --out build/town --preview
"""
import argparse
import json
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vibe_town_building as bld  # noqa: E402  (B_, STYLE, atlas, roof, window, door, flat_top, lamp)

lamp = bld.lamp

# port -> (archetype, palette group, params)
A = lambda arch, group, **kw: (arch, group, kw)
PORTS = {
    # Italy / Adriatic / Med islands
    "venice": A("campanile", "south", domes=5, tall=1.3), "genoa": A("pharos", "south", stripes=True), "naples": A("keep", "south", round=True),
    "ancona": A("campanile", "south"), "livorno": A("star_fort", "south"), "palermo": A("cathedral", "south", domes=3),
    "messina": A("campanile", "south", tall=1.1), "syracuse": A("parthenon", "south", ruin=True), "cagliari": A("keep", "south"),
    "trieste": A("campanile", "south", tall=0.9), "ragusa": A("keep", "south", walls=True), "split": A("parthenon", "south", palace=True),
    "ajaccio": A("keep", "south", round=True), "palma": A("cathedral", "south", tall=1.2), "corfu": A("star_fort", "south"),
    "valletta": A("star_fort", "south", dome=True), "candia": A("star_fort", "south"), "rhodes": A("keep", "south", walls=True),
    "famagusta": A("cathedral", "levant", minaret=True), "athens": A("parthenon", "south"), "smyrna": A("mosque", "levant", minarets=2),
    "thessaloniki": A("keep", "south", round=True, white=True),
    # Iberia / Atlantic islands
    "lisbon": A("manueline", "south"), "porto": A("baroque", "south", tall=1.3), "seville": A("campanile", "south", giralda=True, tall=1.4),
    "cadiz": A("baroque", "south", dome=True), "malaga": A("cathedral", "south", one_tower=True), "valencia": A("campanile", "south", octagon=True),
    "barcelona": A("cathedral", "south", tall=1.1), "gibraltar": A("star_fort", "south", rock=True), "funchal": A("baroque", "south"),
    "ponta_delgada": A("gate", "south", arches=3), "las_palmas": A("baroque", "south"), "praia": A("trade_fort", "south"),
    "sao_tome": A("trade_fort", "south"),
    # France / Low countries / Britain / North
    "marseille": A("baroque", "south", dome=True), "toulon": A("star_fort", "west"), "bordeaux": A("cathedral", "west"),
    "la_rochelle": A("keep", "west", twin=True), "rouen": A("cathedral", "west", tall=1.3), "amsterdam": A("town_hall", "west", dome=True),
    "rotterdam": A("town_hall", "west"), "antwerp": A("cathedral", "west", one_tower=True, tall=1.4), "london": A("keep", "west", turrets=4),
    "plymouth": A("pharos", "west", striped=False), "hull": A("town_hall", "west"), "dublin": A("keep", "west"),
    "glasgow": A("cathedral", "west"), "edinburgh": A("keep", "west", rock=True), "hamburg": A("cathedral", "west", copper=True),
    "lubeck": A("gate", "west", holsten=True), "gdansk": A("gate", "west", crane=True), "koenigsberg": A("keep", "west", brick=True),
    "riga": A("cathedral", "west", copper=True, one_tower=True), "tallinn": A("keep", "west", round=True, walls=True),
    "copenhagen": A("town_hall", "west", spire=True, copper=True), "stockholm": A("keep", "west", copper=True),
    "gothenburg": A("star_fort", "west"), "oslo": A("keep", "west"), "bergen": A("town_hall", "west", wharf=True),
    "helsinki": A("star_fort", "west", sea=True), "visby": A("keep", "west", walls=True), "st_petersburg": A("onion", "west", spire=True),
    # Levant / Arabia / Persia / North Africa
    "istanbul": A("mosque", "levant", minarets=4, tall=1.3), "alexandria": A("pharos", "levant", ancient=True), "algiers": A("mosque", "levant", square=True),
    "tunis": A("mosque", "levant", square=True), "tripoli": A("keep", "levant", red=True), "benghazi": A("mosque", "levant"),
    "damietta": A("mosque", "levant", minarets=2), "acre": A("keep", "levant", walls=True), "beirut": A("mosque", "levant"),
    "jeddah": A("mosque", "levant", coral=True), "mocha": A("mosque", "levant", white=True), "aden": A("keep", "levant", rock=True),
    "muscat": A("keep", "levant", twin=True), "bandar_abbas": A("mosque", "levant", windcatchers=True), "basra": A("mosque", "levant", tile=True),
    "tangier": A("keep", "levant", walls=True), "casablanca": A("mosque", "levant", square=True), "safi": A("keep", "levant", walls=True),
    "agadir": A("keep", "levant", walls=True), "oran": A("star_fort", "levant"), "bone": A("mosque", "levant"),
    # East Africa / Indian Ocean
    "zanzibar": A("keep", "levant", white=True, stone_town=True), "kilwa": A("mosque", "levant", ruin=True, domes=6),
    "mogadishu": A("mosque", "levant", white=True), "mombasa": A("star_fort", "levant", red=True), "mozambique": A("star_fort", "south"),
    "port_louis": A("steeple", "west", tropical=True), "cape_town": A("star_fort", "west", pentagon=True),
    # West Africa
    "elmina": A("trade_fort", "south", big=True), "ouidah": A("trade_fort", "south"), "lagos": A("trade_fort", "tropical"),
    "calabar": A("longhouse", "tropical"), "bissau": A("trade_fort", "south"), "freetown": A("steeple", "west", tropical=True),
    "dakar": A("trade_fort", "south", round=True), "saint_louis": A("trade_fort", "south"), "benguela": A("trade_fort", "south"),
    "luanda": A("star_fort", "south"), "st_helena": A("steeple", "west"),
    # South Asia
    "calicut": A("gopuram", "tropical"), "cochin": A("gopuram", "tropical", church=True), "madras": A("gopuram", "tropical", tall=1.2),
    "goa": A("baroque", "south", red=True, tall=1.2), "surat": A("mosque", "levant", domes=3), "calcutta": A("steeple", "west", tropical=True),
    "diu": A("star_fort", "south"), "colombo": A("stupa", "tropical", white=True),
    # Southeast Asia / Indonesia
    "rangoon": A("stupa", "tropical", gold=True, tall=1.4), "bangkok": A("stupa", "tropical", prang=True), "malacca": A("trade_fort", "south", ruin=True),
    "singapore": A("steeple", "west", tropical=True), "batavia": A("town_hall", "west", tropical=True), "makassar": A("trade_fort", "west"),
    "ambon": A("trade_fort", "west"), "banda": A("trade_fort", "west"), "ternate": A("longhouse", "tropical", tiers=3),
    "brunei": A("mosque", "tropical", gold=True), "manila": A("baroque", "south", stone=True), "hoi_an": A("gate", "eastasia", bridge=True),
    # East Asia
    "canton": A("pagoda", "eastasia", tiers=9), "macau": A("baroque", "south", facade=True), "amoy": A("pagoda", "eastasia", tiers=5),
    "ningbo": A("pagoda", "eastasia", tiers=7), "shanghai": A("pagoda", "eastasia", tiers=7), "tianjin": A("gate", "eastasia", tiers=2),
    "tainan": A("star_fort", "west", dutch=True), "busan": A("gate", "eastasia", korean=True), "incheon": A("gate", "eastasia", korean=True),
    "nagasaki": A("pagoda", "japan", tiers=3), "edo": A("tenshu", "japan", tall=1.3), "osaka": A("tenshu", "japan"),
    "hakodate": A("star_fort", "japan", goryokaku=True),
    # Pacific / Australasia
    "guam": A("baroque", "south", small=True), "tahiti": A("longhouse", "tropical", marae=True), "suva": A("longhouse", "tropical"),
    "port_moresby": A("longhouse", "tropical", stilts=True), "honolulu": A("steeple", "west", palace=True), "auckland": A("steeple", "west"),
    "sydney": A("steeple", "west", sandstone=True), "hobart": A("steeple", "west"), "perth": A("steeple", "west"), "darwin": A("steeple", "west"),
    # Americas
    "acapulco": A("star_fort", "south", pentagon=True), "veracruz": A("star_fort", "south", sea=True), "campeche": A("star_fort", "south", walls=True),
    "havana": A("star_fort", "south", morro=True), "cartagena": A("star_fort", "south"), "cartagena_indias": A("star_fort", "south", walls=True),
    "san_juan": A("star_fort", "south", morro=True), "santo_domingo": A("cathedral", "south", one_tower=True), "portobelo": A("star_fort", "south"),
    "panama": A("baroque", "south", ruin=True), "la_guaira": A("baroque", "south"), "callao": A("star_fort", "south", round=True),
    "guayaquil": A("baroque", "south", wood=True), "valparaiso": A("baroque", "south"), "buenos_aires": A("town_hall", "south", arcade=True),
    "montevideo": A("baroque", "south", dome=True), "rio": A("baroque", "south", tall=1.2), "salvador": A("baroque", "south", gold=True),
    "recife": A("baroque", "south"), "belem": A("star_fort", "south"), "paramaribo": A("town_hall", "west", wood=True),
    "port_of_spain": A("steeple", "west", tropical=True), "bridgetown": A("steeple", "west", clock=True), "kingston": A("star_fort", "west"),
    "nassau": A("star_fort", "west"), "new_orleans": A("cathedral", "south", three_spires=True), "charleston": A("steeple", "west", tall=1.3),
    "philadelphia": A("steeple", "west", hall=True, brick=True), "new_york": A("star_fort", "west", round=True), "boston": A("steeple", "west", brick=True),
    "halifax": A("star_fort", "west", clock=True), "quebec": A("keep", "west", chateau=True), "st_johns": A("steeple", "west"),
    "sitka": A("onion", "west", wood=True), "san_francisco": A("baroque", "south", mission=True), "vancouver": A("steeple", "west", wood=True),
}


class LB(bld.B_):
    def at(self, dx, dy, fn, *args, **kw):
        """Run fn and move only the geometry it made by (dx, dy)."""
        before = set(self.bm.verts)
        r = fn(*args, **kw)
        for v in self.bm.verts:
            if v not in before:
                v.co.x += dx
                v.co.y += dy
        return r


def finial(B, z, colour="gold", h=1.2, x=0.0, y=0.0):
    B.item(colour, B.lathe, [(0.18, z), (0.12, z + h * 0.6), (0.3, z + h * 0.7), (0.02, z + h)], "swatch", 6, offset=(x, y, 0))


def flag(B, x, y, z, colour="red", h=3.0):
    B.item("iron", B.tube, [(x, y, z), (x, y, z + h)], 0.05, "swatch", 4)
    B.item(colour, B.quad, [(x, y, z + h - 0.1), (x + 1.6, y, z + h - 0.3), (x + 1.6, y, z + h - 1.2), (x, y, z + h - 1.0)], "swatch")


def scaffold(B, w, d, z0, z1):
    """Wooden scaffolding around an unfinished top (base stage)."""
    for x in (-w / 2 - 0.4, w / 2 + 0.4):
        for y in (-d / 2 - 0.4, d / 2 + 0.4):
            B.item("log", B.cube, (x, y, (z0 + z1) / 2), (0.12, 0.12, z1 - z0), "swatch")
    for z in np.linspace(z0 + 1.2, z1, max(2, int((z1 - z0) / 2))):
        B.item("log", B.cube, (0, -d / 2 - 0.4, z), (w + 1.0, 0.1, 0.1), "swatch")
        B.item("log", B.cube, (-w / 2 - 0.4, 0, z), (0.1, d + 1.0, 0.1), "swatch")
    B.item("log", B.cube, (0, -d / 2 - 0.5, z1), (w + 0.8, 0.8, 0.08), "swatch")


def square_tower(B, st, x, y, w, h, mat="stone", windows=True, belfry=True):
    B.at(x, y, B.cube, (0, 0, h / 2), (w, w, h), mat)
    if windows:
        for z in np.linspace(h * 0.3, h * 0.7, 2):
            B.col("dark", (x, y - w / 2 - 0.03, z), (0.35, 0.08, 0.9))
    if belfry:
        for sx, sy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            B.col("dark", (x + sx * (w / 2 + 0.03), y + sy * (w / 2 + 0.03), h - 1.3),
                  (0.08 if sx else w * 0.45, 0.08 if sy else w * 0.45, 1.6))
        B.at(x, y, B.cube, (0, 0, h + 0.15), (w + 0.4, w + 0.4, 0.3), mat)


# --------------------------------------------------------------------------- archetypes ---
def campanile(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    w, h = 4.0, 22 * tall * (1 if full else 0.65)
    mat = "brick" if not p.get("giralda") else "wall"
    square_tower(B, st, 6, 2, w, h, mat, belfry=full)
    if full:
        if p.get("giralda"):   # belfry stages + bronze figure
            B.at(6, 2, B.cube, (0, 0, h + 2.0), (w * 0.8, w * 0.8, 3.4), "wall")
            B.at(6, 2, B.cube, (0, 0, h + 4.2), (w * 0.55, w * 0.55, 1.6), "wall")
            finial(B, h + 5.0, "copper", 2.2, 6, 2)
        elif p.get("octagon"):
            B.lathe([(w * 0.55, h + 0.3), (w * 0.5, h + 3.5), (0.1, h + 5.0)], "stone", 8, offset=(6, 2, 0))
        else:
            B.lathe([(w * 0.6, h + 0.3), (0.05, h + 5.5 * tall)], "roof" if p.get("domes") else "brick", 4, offset=(6, 2, 0), rot=math.pi / 4)
            finial(B, h + 5.4 * tall, "gold", 1.5, 6, 2)
    else:
        B.at(6, 2, scaffold, B, w, w, h - 2, h + 1.0)
    # church / basilica beside the tower
    cw, cd, ch = 10, 14, 8
    B.cube((-3, 0, ch / 2), (cw, cd, ch), "wall")
    bld.roof(B, st, cw, cd, ch, pitch=0.35, over=0.3) if not p.get("domes") else bld.flat_top(B, st, cw, cd, ch)
    bld.door(B, st, -3, -cd / 2, 0, 2.2, 3.6, colour="accent")
    for x in (-6.5, 0.5):
        bld.window(B, st, x, -cd / 2, 5.0, 1.0, 2.0, arch=True)
    if p.get("domes"):
        n = p["domes"] if full else 1
        for k in range(n):
            dx, dy = [(0, 0), (-3, -4), (-3, 4), (3, -4), (3, 4)][k]
            r = 2.6 if k == 0 else 1.6
            B.lathe([(r, ch), (r, ch + 0.8), (r * 0.95, ch + 0.8 + r * 0.6), (r * 0.5, ch + 0.8 + r), (0.05, ch + 1 + r * 1.1)],
                    "metal" if k else "roof", 10, offset=(-3 + dx * 0.6, dy * 0.6, 0))
            if full:
                finial(B, ch + 1 + r * 1.1, "gold", 1.0, -3 + dx * 0.6, dy * 0.6)


def cathedral(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    w, d, h = 12, 18, 11
    mat = "stone"
    B.cube((0, 2, h / 2), (w, d, h), mat)
    bld.roof(B, st, w, d, h, pitch=0.9, over=0.3) if full else None
    if not full:
        B.at(0, 2, scaffold, B, w, d, h - 1, h + 2)
    for y in np.linspace(-4, 8, 4):         # buttresses with tall lancet windows
        for s in (-1, 1):
            B.cube((s * (w / 2 + 0.5), y + 2, h * 0.4), (1.0, 0.8, h * 0.8), mat)
            B.col("glass", (s * (w / 2 + 0.03), y + 3.2, h * 0.55), (0.08, 1.0, 4.5))
    towers = [0] if p.get("one_tower") else [-1, 1]
    tw = 4.2
    th = (h + 9 * tall) * (1 if full else 0.75)
    for s in towers:
        x = s * (w / 2 - tw / 2) if len(towers) > 1 else 0
        square_tower(B, st, x, -d / 2 + 2 - tw / 2, tw, th, mat, belfry=full)
        if full:
            spire = "metal" if p.get("copper") else "roof"
            B.lathe([(tw * 0.7, th + 0.3), (0.05, th + 8 * tall)], spire, 8, offset=(x, -d / 2 + 2 - tw / 2, 0), rot=math.pi / 8)
            finial(B, th + 7.9 * tall, "gold", 1.2, x, -d / 2 + 2 - tw / 2)
    B.col("glass", (0, -d / 2 + 2 - (tw if len(towers) == 1 else 0) - 0.06, h * 0.7), (3.0, 0.08, 3.0))    # rose window
    bld.door(B, st, 0, -d / 2 + 2 - (tw if len(towers) == 1 else 0), 0, 2.4, 4.0, colour="trim")
    if p.get("domes") and full:
        for k in range(p["domes"]):
            B.lathe([(2.0, h), (1.9, h + 1.4), (1.0, h + 2.6), (0.05, h + 3.0)], "roof", 10, offset=(0, 6 - k * 4, 0))
    if p.get("minaret") and full:
        B.lathe([(0.8, h), (0.7, h + 10), (0.05, h + 12.5)], "wall", 8, offset=(w / 2 - 1, -d / 2 + 1, 0))


def keep(B, st, p, full, rng):
    mat = "brick" if p.get("brick") else "wall" if p.get("white") or p.get("chateau") else "stone"
    if p.get("rock"):
        B.lathe([(16, 0), (13, 4), (9, 8), (8.5, 9)], "stone", 9, rot=rng.random())
    z0 = 9 if p.get("rock") else 0
    if p.get("walls") or p.get("chateau"):     # curtain wall ring with crenels
        for k in range(8):
            a = k * math.pi / 4
            B.at(11 * math.cos(a), 11 * math.sin(a), B.cube, (0, 0, z0 + 2.5), (2.2, 2.2, 5.0 + (1 if full else 0)), mat)
        for (x, y, sx, sy) in ((0, -11, 16, 1.2), (0, 11, 16, 1.2), (-11, 0, 1.2, 16), (11, 0, 1.2, 16)):
            B.at(x, y, B.cube, (0, 0, z0 + 2.0), (sx, sy, 4.0), mat)
    if p.get("round"):
        B.lathe([(6, z0), (5.6, z0 + 10), (6.3, z0 + 10.5), (6.3, z0 + 11.5)], mat, 14)
        if full:
            for k in range(14):
                a = k * 2 * math.pi / 14
                B.at(6.1 * math.cos(a), 6.1 * math.sin(a), B.cube, (0, 0, z0 + 12.0), (1.0, 1.0, 1.0), mat)
            flag(B, 0, 0, z0 + 11.5, "red")
        top = z0 + 11.5
    else:
        w, h = 11, 13 * (1 if full else 0.75)
        B.cube((0, 0, z0 + h / 2), (w, w, h), mat)
        for f in range(2):
            for x in (-3, 0, 3):
                bld.window(B, st, x, -w / 2, z0 + 4 + f * 4.5, 0.7, 1.4, arch=True)
        bld.door(B, st, 0, -w / 2, z0, 2.0, 3.0)
        turrets = p.get("turrets", 4 if full else 2)
        for k, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))[:turrets]):
            B.lathe([(1.5, z0), (1.5, z0 + h + 3)], mat, 8, offset=(sx * w / 2, sy * w / 2, 0))
            if full:
                B.lathe([(1.8, z0 + h + 3), (0.05, z0 + h + 6.5)], "metal" if p.get("copper") or p.get("chateau") else "roof", 8,
                        offset=(sx * w / 2, sy * w / 2, 0))
        if full:
            for k in range(7):
                for s in (-1, 1):
                    B.cube((-w / 2 + 0.8 + k * (w - 1.6) / 6, s * w / 2, z0 + h + 0.5), (0.8, 0.6, 1.0), mat)
            flag(B, 0, 0, z0 + h, "accent" if not p.get("red") else "red")
        else:
            scaffold(B, w, w, z0 + h - 2, z0 + h + 1.5)
        if p.get("twin") and full:
            B.lathe([(2.4, 0), (2.2, z0 + h + 4)], mat, 10, offset=(w / 2 + 4, -3, 0))
        top = z0 + h
    if p.get("stone_town") and full:     # carved door house beside the fort
        B.cube((12, -2, 3), (6, 5, 6), "wall")
        bld.door(B, st, 12, -4.5, 0, 1.6, 2.6, colour="trim")
    return top


def star_fort(B, st, p, full, rng):
    n = 5 if p.get("pentagon") or p.get("goryokaku") else 4
    R = 15
    mat = "stone" if not p.get("red") else "brick"
    h = 4.5 if full else 3.0
    pts = []
    for k in range(n):         # bastions (pointed) joined by curtain walls
        a = k * 2 * math.pi / n + math.pi / n
        b = Vector((R * math.cos(a), R * math.sin(a), 0))
        pts.append(b)
        B.lathe([(3.6, 0), (3.2, h), (3.4, h + 0.4)], mat, 4, offset=tuple(b), rot=a)
        if full:   # sentry box (garita) on the bastion tip
            tip = b * 1.18
            B.lathe([(0.6, h), (0.6, h + 1.4)], "wall", 6, offset=(tip.x, tip.y, 0))
            B.lathe([(0.75, h + 1.4), (0.05, h + 2.2)], "stone", 6, offset=(tip.x, tip.y, 0))
    for k in range(n):
        a_, b_ = pts[k], pts[(k + 1) % n]
        mid = (a_ + b_) / 2
        L = (b_ - a_).length - 5
        ang = math.atan2(b_.y - a_.y, b_.x - a_.x)
        B.cube((mid.x, mid.y, h / 2), (L, 2.2, h), mat, rot=ang)
    bld.door(B, st, 0, -R * math.cos(math.pi / n) - 1.1, 0, 2.2, 3.2)
    # inner building: barracks / chapel / tower
    if p.get("morro") or p.get("sea") or p.get("clock"):
        square_tower(B, st, 0, 0, 4.0, 14 if full else 9, "wall", belfry=False)
        if full:
            if p.get("clock"):
                B.col("white", (0, -2.05, 11), (1.6, 0.06, 1.6))
                B.lathe([(2.4, 14), (0.05, 17)], "roof", 8)
            else:
                B.item("glass", B.lathe, [(1.4, 14.2), (1.4, 16)], "swatch", 8)
                B.lathe([(1.7, 16), (0.1, 17.4)], "metal", 8)
    else:
        B.cube((0, 3, 2.5), (12, 6, 5), "wall")
        bld.roof(B, st, 12, 6, 5, pitch=0.5, over=0.4)
        if p.get("dome"):
            B.lathe([(2.4, 5), (2.3, 6.5), (1.2, 8), (0.05, 8.6)], "roof", 10, offset=(0, 3, 0))
    if full:
        flag(B, R * 0.6, 0, h, "red")
        for k in range(3):      # cannons on the front wall
            B.item("iron", B.tube, [(-4 + k * 4, -R * 0.62, h + 0.3), (-4 + k * 4, -R * 0.62 - 2.0, h + 0.4)], 0.22, "swatch", 6)
    else:
        B.item("log", B.cube, (R * 0.4, R * 0.3, 0.6), (3, 2, 1.2), "swatch")


def manueline(B, st, p, full, rng):
    w, h = 9, 9
    B.cube((0, 6, 3.5), (14, 9, 7), "wall")                       # bastion platform at the water
    B.cube((0, 0, h / 2), (w, w, h * (1 if full else 0.8)), "wall")
    th = 24 if full else 16
    B.cube((0, -1, th / 2), (6.5, 6.5, th), "wall")
    for f in range(3):
        bld.window(B, st, 0, -4.25, 8 + f * 4.5, 1.6, 2.0, arch=True)
        B.cube((0, -4.6, 7 + f * 4.5), (3.4, 0.9, 0.2), "stone")     # balconies
    if full:
        for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):         # corner sentry turrets with ribbed domes
            x, y = sx * 3.25, -1 + sy * 3.25
            B.lathe([(0.7, th - 1.5), (0.7, th + 0.6)], "wall", 8, offset=(x, y, 0))
            B.lathe([(0.8, th + 0.6), (0.05, th + 1.8)], "stone", 8, offset=(x, y, 0))
        for k in range(8):
            B.cube((-3 + k * 6 / 7, -4.3, th + 0.5), (0.5, 0.5, 1.0), "wall")
        B.item("accent", B.cube, (0, -4.3, 11.5), (1.6, 0.1, 1.8), "swatch")   # cross of the Order of Christ shield
        flag(B, 0, -1, th, "red")
    else:
        scaffold(B, 6.5, 6.5, th - 2, th + 1.5)


def mosque(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    w, d, h = 16, 16, 7
    mat = "stone" if p.get("ruin") else "wall"
    B.cube((0, 2, h / 2), (w, d, h), mat)
    bld.flat_top(B, st, w, d, h)
    r = 5.5 * tall
    if p.get("square"):    # Maghreb: square minaret with green tile top, low tiled roofs
        mh = 20 * (1 if full else 0.7)
        square_tower(B, st, w / 2 - 2, -d / 2 + 2, 4.2, mh, "wall", belfry=False)
        if full:
            B.at(w / 2 - 2, -d / 2 + 2, B.cube, (0, 0, mh + 1.4), (2.2, 2.2, 2.8), "wall")
            B.item("green", B.lathe, [(1.4, mh + 2.8), (0.05, mh + 4.0)], "swatch", 4, offset=(w / 2 - 2, -d / 2 + 2, 0), rot=math.pi / 4)
            finial(B, mh + 4.0, "gold", 1.4, w / 2 - 2, -d / 2 + 2)
        bld.roof(B, st, w - 2, d - 6, h, mat="roof", pitch=0.3, over=0.4)
    else:
        domes = p.get("domes", 1)
        for k in range(domes if full else 1):
            dx = 0 if domes == 1 else (k - (domes - 1) / 2) * (w / max(domes, 1))
            rr = r if domes == 1 else r * 0.45
            B.lathe([(rr * 1.05, h), (rr * 1.05, h + 1.0)], "wall", 16, offset=(dx, 2, 0))
            col = "gold" if p.get("gold") else "accent" if p.get("tile") else "wallc" if p.get("white") else "metal"
            prof = [(rr, h + 1.0), (rr * 0.98, h + 1.0 + rr * 0.45), (rr * 0.8, h + 1.0 + rr * 0.8), (rr * 0.45, h + 1.0 + rr * 1.02),
                    (0.05, h + 1.0 + rr * 1.12)]
            if col == "metal":
                B.lathe(prof, "metal", 16, offset=(dx, 2, 0))
            else:
                B.item(col, B.lathe, prof, "swatch", 16, offset=(dx, 2, 0))
            if full:
                finial(B, h + 1.0 + rr * 1.1, "gold", 1.2, dx, 2)
        nm = p.get("minarets", 1) if full else 1
        spots = [(w / 2 + 1, -d / 2), (-w / 2 - 1, -d / 2), (w / 2 + 1, d / 2 + 4), (-w / 2 - 1, d / 2 + 4)]
        for k in range(nm):
            x, y = spots[k]
            mh = 20 * tall * (1 if full else 0.6)
            B.lathe([(1.0, 0), (0.9, mh), (1.3, mh + 0.3), (0.8, mh + 0.7), (0.75, mh + 3.5), (0.05, mh + 6)], "wall", 8, offset=(x, y, 0))
            B.item("trim", B.lathe, [(1.35, mh), (1.35, mh + 0.3)], "swatch", 8, offset=(x, y, 0), cap_bottom=False)
    if p.get("windcatchers"):
        for x in (-5, 5):
            B.cube((x, d / 2 - 1, h + 3), (2.0, 2.0, 6), "wall")
            B.col("dark", (x, d / 2 - 2.05, h + 5), (1.2, 0.06, 2.5))
    for i in range(5):    # arcade (riwaq) in front
        x = -w / 2 + w * (i + 0.5) / 5
        bld.window(B, st, x, -d / 2 + 2, 3.0, 1.6, 3.0, arch=True) if i != 2 else bld.door(B, st, x, -d / 2 + 2, 0, 2.2, 4.0)
    if not full:
        scaffold(B, 6, 6, h + 1, h + 4)


def pagoda(B, st, p, full, rng):
    tiers = p.get("tiers", 7) if full else max(2, p.get("tiers", 7) // 2)
    B.cube((0, 0, 0.8), (12, 12, 1.6), "stone")
    z = 1.6
    w = 8.0
    for k in range(tiers):
        hh = 3.0 - k * 0.12
        if st is bld.STYLE["japan"]:
            B.cube((0, 0, z + hh / 2), (w, w, hh), "wall")
        else:
            B.lathe([(w * 0.6, z), (w * 0.58, z + hh)], "wall", 8, rot=math.pi / 8)
        B.item("trim", B.cube, (0, -w / 2 - 0.03, z + hh * 0.45), (w * 0.3, 0.06, hh * 0.6), "swatch")
        before = set(B.bm.verts)
        bld.roof(B, st, w, w, z + hh, pitch=0.25, over=1.1, lift=st["lift"] + 0.25, hip=True)
        z += hh + 0.55
        w *= 0.88
    if full:
        B.item("gold", B.lathe, [(0.25, z), (0.18, z + 3.0), (0.4, z + 3.2), (0.05, z + 4.5)], "swatch", 6)
        for k in range(5):
            B.item("gold", B.lathe, [(0.5 - k * 0.07, z + 0.4 + k * 0.5), (0.5 - k * 0.07, z + 0.55 + k * 0.5)], "swatch", 8)
    else:
        scaffold(B, w + 1, w + 1, z - 2, z + 1.0)


def tenshu(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    B.lathe([(13, 0), (10.5, 6 * tall), (10.5, 6.2 * tall)], "stone", 4, rot=math.pi / 4, scale_xy=(1, 0.8))   # battered stone base
    z = 6.2 * tall
    w, d = 12, 10
    floors = 5 if full else 2
    for k in range(floors):
        hh = 3.2
        B.cube((0, 0, z + hh / 2), (w, d, hh), "wall")
        for x in np.linspace(-w / 2 + 1.5, w / 2 - 1.5, 3):
            B.col("dark", (x, -d / 2 - 0.03, z + hh * 0.55), (1.0, 0.06, 1.0))
        bld.roof(B, st, w, d, z + hh, pitch=0.3, over=1.0, lift=st["lift"] + 0.2, hip=True)
        if k in (1, 3) and full:   # chidori gable on the front
            B.at(0, -d / 2, bld.roof, B, st, 4, 2.0, z + hh, pitch=0.9, over=0.4, lift=0.1)
        z += hh + 0.5
        w *= 0.84
        d *= 0.84
    if full:
        for s in (-1, 1):          # golden shachihoko on the ridge ends
            B.item("gold", B.lathe, [(0.35, z - 0.2), (0.2, z + 0.9), (0.05, z + 1.3)], "swatch", 6, offset=(s * w * 0.5, 0, 0))
    else:
        scaffold(B, w, d, z - 1.5, z + 1.5)


def stupa(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    col = "gold" if p.get("gold") else "wallc" if p.get("white") else "gold"
    for k in range(3):     # stepped terraces
        B.cube((0, 0, k * 1.4 + 0.7), (20 - k * 4, 20 - k * 4, 1.4), "stone" if not p.get("white") else "wall")
    z = 4.2
    if p.get("prang"):      # Khmer-style corncob tower with tiers
        prof = [(5.0, z), (4.6, z + 4), (3.4, z + 9), (2.2, z + 13), (0.9, z + 16), (0.1, z + 18 * tall)]
        if not full:
            prof = prof[:3]
        B.lathe(prof, "wall", 8)
        for k in range(4 if full else 2):
            B.item("accent", B.lathe, [(4.8 - k * 0.9, z + 2 + k * 3.5), (4.6 - k * 0.9, z + 2.4 + k * 3.5)], "swatch", 8, cap_bottom=False)
    else:                   # bell stupa with umbrella spire (hti)
        prof = [(6.5, z), (6.8, z + 2), (6.0, z + 5), (4.4, z + 8), (2.4, z + 11), (1.2, z + 14 * tall), (0.4, z + 18 * tall), (0.05, z + 21 * tall)]
        if not full:
            prof = prof[:4]
        B.item(col, B.lathe, prof, "swatch", 14)
        if full:
            B.item("gold", B.lathe, [(1.0, z + 18 * tall), (0.6, z + 19 * tall)], "swatch", 8)
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):    # corner stupas / chinthe
        B.item(col, B.lathe, [(1.1, 4.2), (0.9, 5.4), (0.05, 7.2)], "swatch", 8, offset=(sx * 7, sy * 7, 0))
    B.cube((0, -10.5, 1.4), (4, 3, 2.8), "wall")
    bld.roof(B, st, 4, 3, 2.8, pitch=0.9, over=0.6, lift=0.4)


def gopuram(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    B.cube((0, 0, 2.5), (14, 10, 5), "stone")
    bld.door(B, st, 0, -5, 0, 3.0, 4.5)
    z, w, d = 5, 13, 9
    tiers = 7 if full else 3
    for k in range(tiers):     # tapering storeys with sculpture bands (colour) and niches
        hh = 2.0 * tall
        B.cube((0, 0, z + hh / 2), (w, d, hh), "wall")
        B.item(("accent", "red", "gold", "green")[k % 4], B.cube, (0, -d / 2 - 0.05, z + hh * 0.55), (w * 0.85, 0.08, hh * 0.5), "swatch")
        for x in np.linspace(-w / 2 + 1, w / 2 - 1, 5):
            B.col("dark", (x, -d / 2 - 0.08, z + hh * 0.5), (0.5, 0.06, 0.9))
        z += hh
        w *= 0.86
        d *= 0.82
    if full:   # barrel-vault crown (shala) with kalasha finials
        B.cube((0, 0, z + 0.8), (w, d * 0.7, 1.6), "wall")
        for x in np.linspace(-w / 2 + 0.8, w / 2 - 0.8, 5):
            finial(B, z + 1.6, "gold", 1.3, x, 0)
    else:
        scaffold(B, w, d, z - 1, z + 1.5)
    if p.get("church") and full:   # St Francis church beside
        B.cube((11, 4, 3.5), (5, 9, 7), "wall")
        bld.roof(B, st, 5, 9, 7, pitch=0.5, over=0.3)


def baroque(B, st, p, full, rng):
    tall = p.get("tall", 1.0) * (0.7 if p.get("small") else 1.0)
    w, d, h = 12 * tall, 16, 9 * tall
    mat = "stone" if p.get("stone") or p.get("ruin") else "wall"
    if p.get("facade"):     # São Paulo ruins: facade only
        B.cube((0, 0, h * 0.9), (w, 1.2, h * 1.8), "stone")
        for f in range(3):
            for x in (-w / 4, 0, w / 4):
                B.col("dark", (x, -0.65, 2 + f * h * 0.55), (1.0, 0.08, 1.8))
        B.lathe([(w * 0.25, h * 1.8), (0.05, h * 2.1)], "stone", 3, rot=math.pi / 2)
        return
    B.cube((0, 3, h / 2), (w, d, h), mat)
    bld.roof(B, st, w, d, h, pitch=0.45, over=0.3) if not p.get("ruin") else None
    bld.door(B, st, 0, -d / 2 + 3, 0, 2.6, 4.2, colour="trim")
    bld.window(B, st, 0, -d / 2 + 3, h * 0.7, 1.6, 1.8, arch=True)
    # curved gable (volutes) on the facade
    B.cube((0, -d / 2 + 2.9, h + 1.5), (w * 0.5, 0.6, 3.0), mat)
    for s in (-1, 1):
        B.item("wallc", B.lathe, [(0.9, h), (0.9, h + 0.6)], "swatch", 8, offset=(s * w * 0.3, -d / 2 + 2.9, 0))
    if full:
        finial(B, h + 3.0, "gold" if p.get("gold") else "iron", 1.4, 0, -d / 2 + 2.9)
    tw = 3.2
    th = (h + 6 * tall) * (1 if full else 0.8)
    for s in ((-1, 1) if not p.get("mission") else (-1,)):
        x = s * (w / 2 + tw / 2 - 0.4)
        square_tower(B, st, x, -d / 2 + 3 + tw / 2 - 0.2, tw, th, mat, belfry=full)
        if full:
            B.lathe([(tw * 0.55, th + 0.3), (tw * 0.5, th + 1.2), (0.1, th + 2.8)], "roof" if not p.get("red") else "brick", 8,
                    offset=(x, -d / 2 + 3 + tw / 2 - 0.2, 0))
            finial(B, th + 2.8, "gold" if p.get("gold") else "iron", 1.0, x, -d / 2 + 3 + tw / 2 - 0.2)
        else:
            B.at(x, -d / 2 + 3 + tw / 2 - 0.2, scaffold, B, tw, tw, th - 1.5, th + 1.0)
    if p.get("dome") and full:
        B.lathe([(3.0, h), (3.0, h + 1.4), (2.8, h + 2.6), (1.6, h + 4.2), (0.05, h + 4.8)], "roof", 12, offset=(0, 7, 0))
        finial(B, h + 4.8, "gold", 1.0, 0, 7)


def steeple(B, st, p, full, rng):
    tall = p.get("tall", 1.0)
    mat = "brick" if p.get("brick") else "stone" if p.get("sandstone") else "wood" if p.get("wood") else "wall"
    w, d, h = 10, 14, 7
    if p.get("hall") or p.get("palace"):
        w, d, h = 18, 10, 9
    B.cube((0, 3, h / 2), (w, d, h), mat)
    bld.gable_walls(B, w, d, h, 0.5)
    bld.roof(B, st, w, d, h, pitch=0.5, over=0.3)
    for f in range(2 if h > 8 else 1):
        for x in np.linspace(-w / 2 + 1.5, w / 2 - 1.5, 5):
            bld.window(B, st, x, -d / 2 + 3, 3 + f * 4, 0.9, 1.8)
    # classical portico
    for x in np.linspace(-3, 3, 4):
        B.item("white", B.lathe, [(0.35, 0), (0.3, 5.5)], "swatch", 8, offset=(x, -d / 2 + 1.6, 0))
    B.cube((0, -d / 2 + 1.6, 6.0), (8, 2.6, 1.0), "wall")
    bld.door(B, st, 0, -d / 2 + 3, 0, 1.8, 3.2)
    # stacked steeple: square base, octagonal belfry, lantern, spire
    th = h + 4 * tall
    B.cube((0, -d / 2 + 4.5, th / 2), (3.6, 3.6, th), "wall" if mat != "brick" else "brick")
    if p.get("clock"):
        B.col("white", (0, -d / 2 + 2.67, th - 1.5), (1.5, 0.06, 1.5))
    if full:
        B.lathe([(1.7, th), (1.6, th + 2.6)], "wall", 8, offset=(0, -d / 2 + 4.5, 0))
        for k in range(8):
            a = k * math.pi / 4
            B.col("dark", (1.62 * math.cos(a), -d / 2 + 4.5 + 1.62 * math.sin(a), th + 1.4), (0.3, 0.3, 1.4))
        B.lathe([(1.2, th + 2.6), (1.1, th + 3.8)], "wall", 8, offset=(0, -d / 2 + 4.5, 0))
        B.lathe([(1.3, th + 3.8), (0.05, th + 3.8 + 7 * tall)], "roof", 8, offset=(0, -d / 2 + 4.5, 0))
        finial(B, th + 3.8 + 7 * tall, "gold", 1.0, 0, -d / 2 + 4.5)
    else:
        B.at(0, -d / 2 + 4.5, scaffold, B, 3.6, 3.6, th - 1, th + 2)
    if p.get("tropical"):        # verandas with deep eaves
        B.cube((0, 3, 3.2), (w + 3, d + 3, 0.2), "wood")


def onion(B, st, p, full, rng):
    mat = "wood" if p.get("wood") else "wall"
    w, d, h = 10, 14, 8
    B.cube((0, 3, h / 2), (w, d, h), mat)
    bld.roof(B, st, w, d, h, pitch=0.6, over=0.3)
    bld.door(B, st, 0, -d / 2 + 3, 0, 2.0, 3.2)
    def bulb(x, y, z, r, col):
        B.item(col, B.lathe, [(r * 0.6, z), (r, z + r * 0.6), (r * 0.9, z + r * 1.2), (r * 0.4, z + r * 1.7), (0.05, z + r * 2.3)], "swatch", 10,
               offset=(x, y, 0))
        B.item("gold", B.tube, [(x, y, z + r * 2.3), (x, y, z + r * 2.3 + 1.2)], 0.06, "swatch", 4)
        B.item("gold", B.tube, [(x - 0.4, y, z + r * 2.3 + 0.8), (x + 0.4, y, z + r * 2.3 + 0.8)], 0.05, "swatch", 4)
    B.lathe([(2.2, h), (2.2, h + 3.0)], mat, 10, offset=(0, 4, 0))
    if full:
        bulb(0, 4, h + 3.0, 2.0, "gold" if not p.get("wood") else "green")
        for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            B.lathe([(0.8, h), (0.8, h + 1.5)], mat, 8, offset=(sx * 3.5, 4 + sy * 4, 0))
            bulb(sx * 3.5, 4 + sy * 4, h + 1.5, 0.9, "blue" if not p.get("wood") else "green")
    else:
        B.at(0, 4, scaffold, B, 4.4, 4.4, h + 2, h + 4.5)
    if p.get("spire"):           # Peter and Paul: tall gilded needle bell tower
        th = 16 if full else 10
        square_tower(B, st, 0, -d / 2 + 1, 4.0, th, "wall", belfry=full)
        if full:
            B.item("gold", B.lathe, [(1.4, th + 0.3), (0.9, th + 3), (0.05, th + 14)], "swatch", 8, offset=(0, -d / 2 + 1, 0))


def trade_fort(B, st, p, full, rng):
    mat = "wall" if not p.get("ruin") else "stone"
    big = 1.3 if p.get("big") else 1.0
    w, d = 20 * big, 16 * big
    if p.get("round"):
        B.lathe([(9, 0), (9, 5), (9.4, 5.4)], mat, 14)
    else:
        for (x, y, sx, sy) in ((0, -d / 2, w, 1.6), (0, d / 2, w, 1.6), (-w / 2, 0, 1.6, d), (w / 2, 0, 1.6, d)):
            B.cube((x, y, 2.5), (sx, sy, 5.0), mat)
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            B.lathe([(2.2, 0), (2.2, 6.5)], mat, 4, offset=(sx * w / 2, sy * d / 2, 0), rot=math.pi / 4)
    # inner governor's house: two storeys, arched gallery
    B.cube((0, 2, 4), (w * 0.6, d * 0.45, 8), "wall")
    for x in np.linspace(-w * 0.25, w * 0.25, 4):
        bld.window(B, st, x, 2 - d * 0.225, 5.6, 1.0, 1.6, arch=True)
    if full:
        bld.roof(B, st, w * 0.6, d * 0.45, 8, mat="roof", pitch=0.4, over=0.5)
        B.cube((w * 0.2, 2, 10.5), (3, 3, 5), "wall")    # bell tower / lookout
        flag(B, w * 0.2, 2, 13.0, "red")
        for k in range(4):
            B.item("iron", B.tube, [(-w / 2 + 3 + k * 4, -d / 2 - 0.2, 4.6), (-w / 2 + 3 + k * 4, -d / 2 - 2.0, 4.7)], 0.2, "swatch", 6)
    else:
        scaffold(B, w * 0.6, d * 0.45, 7, 9.5)
    bld.door(B, st, 0, -d / 2, 0, 2.4, 3.4)


def longhouse(B, st, p, full, rng):
    if p.get("marae"):       # stepped stone platform (ahu) with carved posts
        for k in range(3 if full else 2):
            B.cube((0, 0, k * 1.2 + 0.6), (18 - k * 3, 8 - k * 1.5, 1.2), "stone")
        for k in range(5 if full else 2):
            B.item("log", B.lathe, [(0.4, 3.6), (0.35, 6.5), (0.6, 7.0), (0.05, 7.6)], "swatch", 6, offset=(-6 + k * 3, 0, 0))
        return
    lift = 2.0 if p.get("stilts") else 0.6
    w, d = 18, 9
    for x in np.linspace(-w / 2, w / 2, 6):
        for y in (-d / 2, d / 2):
            B.item("log", B.lathe, [(0.3, 0), (0.28, lift + 3.2)], "swatch", 6, offset=(x, y, 0))
    B.cube((0, 0, lift), (w, d, 0.4), "wood")
    B.cube((0, 0, lift + 1.6), (w - 1, d - 1, 3.0), "wood")
    tiers = p.get("tiers", 1)
    z = lift + 3.2
    for k in range(tiers if full else 1):
        bld.roof(B, st, w - k * 4, d - k * 2, z, mat="thatch", pitch=1.3, over=1.2)
        z += 2.2
    if full:
        for s in (-1, 1):   # carved gable horns
            B.item("trim", B.tube, [(s * (w / 2 - 0.5), 0, z + 2.0), (s * (w / 2 + 1.0), 0, z + 3.6)], 0.2, "swatch", 5)
    bld.door(B, st, 0, -d / 2 + 0.5, lift, 1.6, 2.4)


def town_hall(B, st, p, full, rng):
    w, d, h = 20, 10, 11
    mat = "wood" if p.get("wood") else "brick" if not p.get("arcade") else "wall"
    B.cube((0, 2, h / 2), (w, d, h), mat)
    for f in range(3):
        for x in np.linspace(-w / 2 + 1.5, w / 2 - 1.5, 7):
            if f == 0 and abs(x) < 1.5:
                continue
            bld.window(B, st, x, 2 - d / 2, 2.0 + f * 3.4, 0.9, 1.8, arch=p.get("arcade", False))
    bld.door(B, st, 0, 2 - d / 2, 0, 2.4, 3.2)
    if p.get("wharf"):     # Bryggen: row of tall gabled wooden warehouses instead of one hall
        for k in range(5):
            x = -8 + k * 4
            B.cube((x, 2, 5), (3.6, 10, 10), "wood")
        bld.roof(B, st, w, d, h, pitch=1.2, over=0.2)
    else:
        # stepped gables on both ends
        for s in (-1, 1):
            for k in range(4):
                B.cube((s * (w / 2 - 0.3), 2, h + 0.6 + k * 1.2), (0.6, d - k * 2.2, 1.2), mat)
        bld.roof(B, st, w - 0.6, d, h, pitch=0.9, over=0.0)
    th = h + 8
    if full:
        square_tower(B, st, 0, 2 - d / 2 - 0.5, 3.6, th, mat, belfry=True)
        if p.get("dome"):
            B.lathe([(2.0, th + 0.3), (1.9, th + 1.6), (1.0, th + 3.2), (0.05, th + 4)], "metal", 10, offset=(0, 2 - d / 2 - 0.5, 0))
        else:
            B.lathe([(2.2, th + 0.3), (0.05, th + (9 if p.get("spire") else 5))], "metal" if p.get("copper") else "roof", 8,
                    offset=(0, 2 - d / 2 - 0.5, 0))
        B.col("white", (0, 2 - d / 2 - 2.33, th - 2.2), (1.4, 0.06, 1.4))     # clock face
        finial(B, th + (9 if p.get("spire") else 5), "gold", 1.0, 0, 2 - d / 2 - 0.5)
    else:
        B.at(0, 2 - d / 2 - 0.5, scaffold, B, 3.6, 3.6, h - 1, h + 3)
    if p.get("tropical"):
        B.cube((0, 2 - d / 2 - 1.6, 3.4), (w, 3.0, 0.25), "wood")


def pharos(B, st, p, full, rng):
    if p.get("ancient"):   # three-stage Pharos: square, octagon, cylinder + fire
        B.cube((0, 0, 1.0), (18, 18, 2.0), "stone")
        B.lathe([(6, 2), (5.2, 18)], "stone", 4, rot=math.pi / 4)
        if full:
            B.lathe([(3.6, 18), (3.2, 27)], "stone", 8)
            B.lathe([(2.0, 27), (1.8, 32)], "stone", 12)
            B.item("fire", B.lathe, [(1.2, 32), (0.3, 34)], "swatch", 6)
            finial(B, 34, "gold", 2.0)
        else:
            scaffold(B, 7, 7, 16, 19)
        return
    th = 24 if full else 14
    B.cube((0, 0, 3), (8, 8, 6), "stone")
    B.lathe([(3.0, 6), (2.6, th)], "wall" if p.get("stripes", True) else "stone", 4 if p.get("stripes") else 10, rot=math.pi / 4)
    if p.get("stripes"):     # Lanterna: two stacked square stages with merlons
        B.cube((0, 0, th / 2 + 3), (5.4, 5.4, 0.6), "stone")
        for k in range(8):
            a = k * math.pi / 4
            B.cube((2.8 * math.cos(a), 2.8 * math.sin(a), th + 0.6), (0.7, 0.7, 0.8), "stone")
    if full:
        B.item("glass", B.lathe, [(1.4, th), (1.4, th + 2.2)], "swatch", 8)
        B.item("fire", B.lathe, [(0.6, th + 0.3), (0.2, th + 1.6)], "swatch", 6)
        B.lathe([(1.7, th + 2.2), (0.1, th + 3.6)], "metal", 8)
    else:
        scaffold(B, 6, 6, th - 2, th + 1)


def gate(B, st, p, full, rng):
    if p.get("holsten"):   # twin round towers with conical caps and a gate between
        for s in (-1, 1):
            B.lathe([(3.4, 0), (3.2, 12)], "brick", 12, offset=(s * 4, 0, 0))
            if full:
                B.lathe([(3.6, 12), (0.05, 17)], "metal", 12, offset=(s * 4, 0, 0))
        B.cube((0, 0, 6), (6, 6, 12), "brick")
        bld.door(B, st, 0, -3, 0, 3.0, 4.5)
        if full:
            bld.roof(B, st, 6, 6, 12, pitch=1.0, over=0.2)
        return
    if p.get("crane"):     # Gdańsk crane gate: brick towers + wooden crane house
        for s in (-1, 1):
            B.lathe([(3, 0), (3, 12)], "brick", 12, offset=(s * 4, 0, 0))
        B.cube((0, 1, 14), (10, 5, 6 if full else 3), "wood")
        if full:
            bld.roof(B, st, 10, 5, 17, pitch=1.0, over=0.4)
            B.item("log", B.cube, (0, -2.5, 16), (0.4, 4, 0.4), "swatch")
        bld.door(B, st, 0, -3, 0, 3.0, 4.5)
        return
    if p.get("bridge"):    # Hội An covered bridge with a temple roof
        B.cube((0, 0, 1.0), (16, 4, 2.0), "stone")
        B.cube((0, 0, 3.2), (16, 4, 2.4), "wood")
        bld.roof(B, st, 16, 4, 4.4, pitch=0.5, over=0.8, lift=st["lift"] + 0.2, hip=full)
        if full:
            B.cube((0, -3, 4.0), (5, 2, 3.2), "wood")
            bld.roof(B, st, 5, 2, 5.6, pitch=0.6, over=0.6, lift=st["lift"] + 0.2)
        return
    if p.get("arches"):    # Ponta Delgada city gates: three arches + pediment
        B.cube((0, 0, 4), (13, 2.4, 8), "stone")
        for x in (-4, 0, 4):
            B.col("dark", (x, -1.25, 2.4), (2.6, 0.08, 4.8))
        if full:
            B.lathe([(3, 8), (0.05, 11)], "stone", 3, rot=math.pi / 2, scale_xy=(2.0, 0.3))
            B.item("trim", B.cube, (0, -1.25, 9), (1.6, 0.1, 1.4), "swatch")
        return
    # East Asian city gate: battered stone gate base with a gate tower (Chinese) or pavilion (Korean)
    B.lathe([(12, 0), (11, 7), (11, 7.2)], "stone", 4, rot=math.pi / 4, scale_xy=(1, 0.5))
    B.item("dark", B.cube, (0, -4.2, 2.5), (3.4, 0.1, 5), "swatch")
    z = 7.2
    tiers = p.get("tiers", 1) if full else 1
    w, d = 13, 6
    for k in range(tiers):
        for x in np.linspace(-w / 2 + 0.6, w / 2 - 0.6, 6):
            B.item("trim", B.lathe, [(0.25, z), (0.25, z + 3.0)], "swatch", 6, offset=(x, -d / 2, 0))
        B.cube((0, 0, z + 1.5), (w - 1, d - 1, 3.0), "wall")
        bld.roof(B, st, w, d, z + 3.0, pitch=0.45, over=1.2, lift=st["lift"] + (0.35 if p.get("korean") else 0.2), hip=True)
        z += 3.8
        w *= 0.8
        d *= 0.85
    if not full:
        scaffold(B, w, d, z - 3, z)


def parthenon(B, st, p, full, rng):
    w, d = 20, 10 if p.get("palace") else 34 * 0.4
    B.cube((0, 0, 0.75), (w + 2, d + 2, 1.5), "stone")
    cols = 8
    for k in range(cols):
        for y in (-d / 2, d / 2):
            x = -w / 2 + 1 + k * (w - 2) / (cols - 1)
            if p.get("ruin") and (k * 7 + int(y)) % 3 == 0:
                hh = 3.0
            else:
                hh = 9.0 if full else 6.0
            B.item("wallc" if not p.get("ruin") else "base", B.lathe, [(0.75, 1.5), (0.62, 1.5 + hh)], "swatch", 10, offset=(x, y, 0))
    if full and not p.get("ruin"):
        B.cube((0, 0, 11.2), (w + 1, d + 1, 1.4), "stone")
        B.lathe([(w * 0.55, 11.9), (0.05, 14.5)], "stone", 3, rot=math.pi / 2, scale_xy=(1, 0.36))   # pediment prism
    B.cube((0, 0, 4.5), (w - 5, d - 3, 6.0), "stone")


ARCH = {"campanile": campanile, "cathedral": cathedral, "keep": keep, "star_fort": star_fort, "manueline": manueline, "mosque": mosque,
        "pagoda": pagoda, "tenshu": tenshu, "stupa": stupa, "gopuram": gopuram, "baroque": baroque, "steeple": steeple, "onion": onion,
        "trade_fort": trade_fort, "longhouse": longhouse, "town_hall": town_hall, "pharos": pharos, "gate": gate, "parthenon": parthenon}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--asset", required=True)
    ap.add_argument("--out", default="build/town")
    ap.add_argument("--preview", action="store_true")
    a = ap.parse_args(argv)
    if not a.asset.endswith(("_landmark_base", "_landmark_full", "_landmark_lod")):
        raise SystemExit("landmark asset must end with _landmark_base, _landmark_full or _landmark_lod")
    port, stage = a.asset.rsplit("_landmark_", 1)
    if port not in PORTS:
        raise SystemExit("unknown port " + port)
    arch, group, params = PORTS[port]
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(port)
    B = LB()
    # _lod = 원경용 단순판(2026-12-22 오너 "제작기 고도화 아이디어 모두 적용" #2): full 과 같은 형태를 만든 뒤 면 수만 줄인다.
    ARCH[arch](B, bld.STYLE[group], params, stage in ("full", "lod"), rng)
    col, height = bld.atlas(group)
    h = lamp.smooth(np.clip(height, -1, 1), 1)
    gy, gx = np.gradient(h * 1.4)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm = nrm / np.linalg.norm(nrm, axis=2, keepdims=True) * 0.5 + 0.5
    tw = h.shape[1] // 4
    rough = np.full_like(h, 0.85)
    metal = np.zeros_like(h)
    metal[tw:, 3 * tw:] = 0.7
    rough[tw:, 3 * tw:] = 0.45
    mr = np.stack([np.ones_like(h), rough, metal], axis=2)
    mat = lamp.make_material("Landmark", lamp.image("lm_base", col), lamp.image("lm_mr", mr, True), lamp.image("lm_normal", nrm, True))
    ob = B.to_object("Landmark", [mat])
    # port-seeded proportion jitter so same-archetype ports differ (width/depth +-8 %, height +-10 %)
    ob.scale = (1 + rng.uniform(-0.08, 0.08), 1 + rng.uniform(-0.08, 0.08), 1 + rng.uniform(-0.1, 0.1))
    bpy.context.view_layer.update()
    glb = out / f"{a.asset}.glb"
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if stage == "lod":   # 실루엣은 유지하고 면만 약 35%로(평평한 벽·지붕을 먼저 합친다)
        dec = ob.modifiers.new("lod", "DECIMATE")
        dec.decimate_type, dec.angle_limit = "DISSOLVE", math.radians(4)
        bpy.ops.object.modifier_apply(modifier="lod")
        if len(ob.data.polygons) > 0:
            dec = ob.modifiers.new("lod2", "DECIMATE")
            dec.ratio = 0.5
            bpy.ops.object.modifier_apply(modifier="lod2")
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_image_format="JPEG",
                              export_jpeg_quality=88, export_yup=True)
    raw = glb.read_bytes()
    doc = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
    tris = sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"])
    problems = []
    if tris > (1200 if stage == "lod" else 3000):
        problems.append(f"triangles {tris} > {1200 if stage == 'lod' else 3000}")
    if len(raw) > 2_000_000:
        problems.append("over 2 MB")
    report = dict(port=port, kind="landmark_" + stage, archetype=arch, asset=f"Town/{a.asset}", style=group, triangles=tris,
                  bytes=len(raw), dimensions=[round(x, 2) for x in ob.dimensions], problems=problems)
    if a.preview:
        bld.preview(out / f"{a.asset}.png", ob)
    (out / f"{a.asset}.json").write_text(json.dumps(report))
    print("VIBE_TOWN=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()

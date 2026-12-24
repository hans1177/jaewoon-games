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
import os
import math
import os
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Quaternion, Vector

# --------------------------------------------------------------------------- species ---
# length in studs (1 stud ~ 0.28 m); profile: (t 0 nose .. 1 tail end, radius / length); hw = height/width of the section.
# eye = (t, height on the side 0..1); colours are sRGB design values.
SPECIES = {
    "zoo_dolphin": dict(length=8.5, profile=[(0, .004), (.03, .014), (.07, .02), (.1, .05), (.16, .085), (.26, .11), (.4, .12), (.58, .095),
                                             (.74, .055), (.86, .03), (.95, .02), (1, .014)],
                        hw=1.05, tail="fluke", fluke=(0.17, 0.08, 0.03), dorsal=(0.46, 0.13, "falcate"), pectoral=(0.27, 0.11, "rounded"),
                        rostrum=0.09, melon=0.12, eye=(0.115, 0.48), back=(84, 94, 110), flank=(146, 154, 168), belly=(226, 228, 232),
                        accent=(150, 160, 176), breach=True),
    "zoo_tuna": dict(length=7.0, profile=[(0, .006), (.04, .05), (.12, .1), (.25, .14), (.4, .15), (.56, .13), (.72, .08), (.84, .035),
                                          (.9, .022), (1, .014)],
                     hw=1.22, tail="lunate", dorsal=(0.33, 0.13, "spiny"), dorsal2=(0.55, 0.11), anal=(0.58, 0.1),
                     pectoral=(0.24, 0.16, "sickle"), finlets=7, keel=True, eye=(0.085, 0.58),
                     back=(18, 34, 84), flank=(164, 174, 190), belly=(232, 234, 238), accent=(232, 192, 48), breach=False),
    "zoo_whale": dict(length=48.0, profile=[(0, .01), (.03, .055), (.1, .1), (.2, .125), (.33, .135), (.48, .12), (.64, .085), (.78, .045),
                                            (.9, .022), (1, .014)],
                      hw=0.92, tail="fluke", fluke=(0.16, 0.07, 0.025), serrated=True, dorsal=(0.66, 0.035, "hump"),
                      pectoral=(0.24, 0.3, "humpback"), flat_head=True, eye=(0.17, 0.4), tubercles=True, grooves=True,
                      back=(28, 30, 36), flank=(40, 42, 48), belly=(214, 214, 210), accent=(228, 228, 224), breach=True),
    "zoo_dugong": dict(length=10.0, profile=[(0, .07), (.04, .085), (.1, .09), (.18, .12), (.32, .15), (.5, .155), (.68, .12), (.82, .07),
                                             (.92, .035), (1, .022)],
                       hw=0.9, tail="fluke", fluke=(0.18, 0.07, 0.0), pectoral=(0.17, 0.09, "paddle"), snout=True, eye=(0.1, 0.62),
                       back=(138, 128, 116), flank=(162, 152, 140), belly=(196, 186, 172), accent=(96, 88, 80), bristles=True,
                       scars=True, breach=False),
    "zoo_stingray": dict(length=7.0, profile=[(0, .01), (.05, .03), (.15, .05), (.3, .055), (.45, .045), (.55, .025), (.6, .012), (1, .006)],
                         hw=1.0, tail="whip", ray=True, disc=(0.29, 0.31), eye=(0.12, 0.92),
                         back=(156, 128, 90), flank=(166, 138, 100), belly=(232, 226, 216), accent=(62, 48, 32), spots=True, breach=False),
}

# [동물 모두 제작 2026-12-22] 같은 몸 설계(like)를 쓰는 종: 형태 수치·색만 다르고 특수 문양·젖음은 원형을 따른다.
FISH = [(0, .006), (.04, .045), (.12, .09), (.25, .12), (.4, .125), (.56, .105), (.72, .065), (.84, .03), (.9, .02), (1, .014)]
DEEP = [(0, .01), (.05, .07), (.14, .15), (.28, .2), (.42, .21), (.58, .17), (.72, .1), (.84, .04), (.9, .024), (1, .016)]
SPECIES.update({
    "am_cod_grand": dict(length=4.2, profile=FISH, hw=1.1, tail="lunate", dorsal=(0.3, 0.07, "falcate"), dorsal2=(0.5, 0.06),
                         anal=(0.55, 0.06), pectoral=(0.24, 0.1, "rounded"), eye=(0.08, 0.6),
                         back=(92, 88, 58), flank=(170, 160, 118), belly=(230, 226, 212), accent=(206, 196, 150), breach=False,
                         scientific="Gadus morhua (Atlantic cod, Grand Banks)"),
    "am_piranha": dict(length=1.3, profile=DEEP, hw=1.3, tail="lunate", dorsal=(0.38, 0.1, "falcate"), anal=(0.6, 0.08),
                       pectoral=(0.24, 0.08, "rounded"), eye=(0.1, 0.62),
                       back=(70, 82, 92), flank=(150, 160, 166), belly=(204, 64, 44), accent=(214, 90, 60), breach=False,
                       scientific="Pygocentrus nattereri (red-bellied piranha)"),
    "pac_great_barrier_fish": dict(length=2.2, profile=DEEP, hw=1.25, tail="lunate", dorsal=(0.3, 0.08, "spiny"), anal=(0.6, 0.07),
                                   pectoral=(0.26, 0.1, "rounded"), eye=(0.1, 0.6),
                                   back=(36, 150, 140), flank=(70, 186, 170), belly=(232, 176, 196), accent=(240, 210, 80), breach=False,
                                   scientific="Scarus ghobban (blue-barred parrotfish, Great Barrier Reef)"),
    "zoo_koi": dict(length=2.4, profile=FISH, hw=1.15, tail="lunate", dorsal=(0.35, 0.08, "falcate"), anal=(0.62, 0.06),
                    pectoral=(0.24, 0.1, "rounded"), eye=(0.08, 0.58),
                    back=(232, 118, 36), flank=(244, 168, 92), belly=(248, 242, 232), accent=(30, 26, 24), breach=False,
                    scientific="Cyprinus rubrofuscus (koi carp)"),
    "pac_humpback": dict(SPECIES["zoo_whale"], like="zoo_whale", scientific="Megaptera novaeangliae (humpback whale, Pacific)"),
    "zoo_blue_whale": dict(SPECIES["zoo_whale"], like="zoo_whale", length=70.0,
                           profile=[(0, .008), (.03, .04), (.1, .075), (.2, .095), (.33, .1), (.48, .09), (.64, .065), (.78, .035),
                                    (.9, .018), (1, .012)],
                           dorsal=(0.78, 0.02, "falcate"), pectoral=(0.22, 0.12, "rounded"), tubercles=False, serrated=False,
                           back=(84, 100, 122), flank=(112, 128, 148), belly=(190, 196, 206), accent=(150, 160, 178),
                           scientific="Balaenoptera musculus (blue whale)"),
    "zoo_manta": dict(SPECIES["zoo_stingray"], like="zoo_stingray", length=10.0, disc=(0.3, 0.55), spots=False,
                      back=(32, 34, 40), flank=(44, 46, 54), belly=(232, 232, 236), accent=(20, 20, 24),
                      scientific="Mobula birostris (giant oceanic manta ray)"),
    "zoo_skate": dict(SPECIES["zoo_stingray"], like="zoo_stingray", length=5.0, disc=(0.3, 0.34),
                      back=(140, 120, 96), flank=(150, 130, 104), belly=(234, 228, 218), accent=(90, 72, 52),
                      scientific="Raja clavata (thornback skate)"),
    "zoo_manatee": dict(SPECIES["zoo_dugong"], like="zoo_dugong", length=11.5, fluke=(0.22, 0.1, 0.0),
                        back=(120, 118, 112), flank=(140, 138, 130), belly=(168, 164, 156),
                        scientific="Trichechus senegalensis (West African manatee)"),
    "am_manatee_carib": dict(SPECIES["zoo_dugong"], like="zoo_dugong", length=11.0, fluke=(0.22, 0.1, 0.0),
                             back=(112, 110, 106), flank=(132, 130, 124), belly=(160, 156, 150),
                             scientific="Trichechus manatus (West Indian manatee)"),
    "zoo_seal": dict(SPECIES["zoo_dugong"], like="zoo_dugong", length=6.0, fluke=(0.14, 0.06, 0.0), pectoral=(0.2, 0.08, "paddle"),
                     back=(96, 100, 106), flank=(150, 152, 150), belly=(196, 192, 182), accent=(60, 62, 66), bristles=True, scars=False,
                     scientific="Phoca vitulina (harbour seal)"),
    "zoo_sea_lion": dict(SPECIES["zoo_dugong"], like="zoo_dugong", length=7.5, fluke=(0.14, 0.06, 0.0), pectoral=(0.22, 0.12, "paddle"),
                         back=(112, 80, 52), flank=(140, 104, 70), belly=(170, 136, 96), accent=(70, 50, 34), bristles=True, scars=False,
                         scientific="Zalophus californianus (California sea lion)"),
})

RING = 24      # vertices around the body
STATIONS = 44  # rings along the body
BODY_U = 0.86  # atlas u range used by the body; fins use 0.88..1


def girth(profile, t):
    return float(np.interp(t, [p[0] for p in profile], [p[1] for p in profile]))


def ray_halfwidth(sp, t):
    """Diamond disc of a stingray: widest at disc[0], ends at disc[0] + disc[1]."""
    peak, span = sp["disc"]
    L = sp["length"]
    if t <= peak:
        w = (t / peak) ** 0.8
    else:
        w = max(0.0, 1 - (t - peak) / span) ** 1.3
    return 0.42 * L * w


# --------------------------------------------------------------------------- texture ---
def smooth(a, n=2):
    for _ in range(n):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a


def build_texture(sp, res=1024):
    """Atlas: body u 0..BODY_U = around (0 belly, half = back), v 0 nose .. 1 tail; fins at u > 0.88
    (0.88-0.94 dark fins, 0.94-1 light/accent fins, v = chord). Returns (colour, height) arrays."""
    v, ua = np.mgrid[0:res, 0:res] / (res - 1)
    u = np.clip(ua / BODY_U, 0, 1)
    side = np.where(u < 0.5, u, 1 - u)          # 0 belly .. 0.5 back on both sides
    up = 0.5 - 0.5 * np.cos(u * 2 * np.pi)       # 0 belly, 1 back
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(sum(map(ord, sp["name"])))
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    blot = smooth(rng.normal(0, 1, (res, res)), 12)
    blot /= np.abs(blot).max() + 1e-6
    height = 0.15 * fine
    # countershading with an organic, wavy boundary
    edge = 0.52 + 0.05 * np.sin(v * 23 + 1.3) + 0.03 * np.sin(v * 61) + 0.06 * blot
    back_mix = np.clip((up - edge + 0.12) / 0.2, 0, 1)[..., None]
    belly_mix = np.clip((edge - 0.18 - up) / 0.16, 0, 1)[..., None]
    col = c("flank") * (1 - back_mix) + c("back") * back_mix
    col = col * (1 - belly_mix) + c("belly") * belly_mix
    n = sp["name"]
    eye_t, eye_h = sp["eye"]
    eye_side = 0.5 * eye_h                        # side coordinate of the eye
    if n == "zoo_dolphin":
        cape = ((up > 0.78 - 0.08 * np.sin(np.clip((v - 0.12) / 0.5, 0, 1) * np.pi)) & (v > 0.1) & (v < 0.62))[..., None]
        col = col * (1 - cape * 0.45) + c("back") * 0.7 * cape * 0.45
        stripe = (np.abs(side - (eye_side - (v - eye_t) * 0.35)) < 0.012) & (v > eye_t) & (v < 0.3)
        col = np.where(stripe[..., None], c("back"), col)
        blaze = np.clip(1 - np.hypot((v - 0.38) / 0.12, (side - 0.27) / 0.05), 0, 1)[..., None] * 0.35
        col = col * (1 - blaze) + c("accent") * blaze
        mouth = (np.abs(side - 0.22) < 0.006) & (v < 0.09)
        col = np.where(mouth[..., None], c("back") * 0.6, col)
        height -= mouth * 0.8
    if n == "zoo_tuna":
        dots = ((np.sin(v * 160) > 0.86) & (np.sin(side * 220) > 0.4) & (side > 0.22) & (side < 0.34) & (v > 0.2) & (v < 0.8))
        col = np.where(dots[..., None], col * 0.82 + 0.18, col)
        sheen = np.clip(1 - np.abs(side - 0.33) / 0.04, 0, 1)[..., None] * ((v > 0.15) & (v < 0.78))[..., None]
        col = col * (1 - 0.35 * sheen) + np.array([0.55, 0.62, 0.78]) * 0.35 * sheen
        gill = np.abs(np.hypot((v - 0.06) * 2.2, (side - 0.3) * 1.0) - 0.16) < 0.004
        col = np.where(gill[..., None], col * 0.55, col)
        height -= gill * 1.0
    if n == "zoo_whale":
        mottle = ((blot > 0.25) & (up < 0.45))[..., None]
        col = np.where(mottle, c("back") * 0.6 + c("belly") * 0.4, col)
        pleat = ((np.sin(side * 2 * np.pi * 26) > 0.55) & (up < 0.42) & (v > 0.02) & (v < 0.42))
        col = np.where(pleat[..., None], col * 0.72, col)
        height -= pleat * 1.2
        jit = smooth(rng.random((res, res)), 6)
        bumps = (np.hypot((v * 40 + jit * 3) % 1 - 0.5, (side * 34 + jit * 2) % 1 - 0.5) < 0.16) & (v < 0.13) & (up > 0.6) & (rng.random((res, res)) > 0.0)
        height += bumps * 1.5
        col = np.where(bumps[..., None], col * 1.25, col)
    if sp.get("bristles"):
        b = (rng.random((res, res)) > 0.985) & (v < 0.07)
        col = np.where(b[..., None], c("accent") * 0.6, col)
        height += b * 0.8
    if sp.get("scars"):
        for _ in range(10):
            v0, s0, ln, ang = rng.uniform(0.15, 0.8), rng.uniform(0.25, 0.5), rng.uniform(0.03, 0.09), rng.uniform(-1, 1)
            d = np.abs((side - s0) - (v - v0) * ang)
            sc = (d < 0.004) & (np.abs(v - v0) < ln)
            col = np.where(sc[..., None], col * 1.18, col)
            height += sc * 0.6
    if sp.get("bands"):        # 바다뱀: 몸을 감는 검은 고리
        bd = (np.sin(v * 2 * np.pi * sp["bands"]) > 0.35) & (v > 0.06)
        col = np.where(bd[..., None], c("accent"), col)
    if sp.get("blotches"):     # 아나콘다: 등의 검은 타원 반점 두 줄 + 옆줄 고리 반점
        cell = np.hypot(((side * 6) % 1) - 0.5, ((v * 26 + np.floor(side * 6) * 0.5) % 1) - 0.5)
        sp_ = (cell < 0.26 + 0.05 * blot) & (v > 0.06)
        col = np.where(sp_[..., None], c("accent"), col)
        height = height + 0.5 * sp_
    if sp.get("scales"):
        sc = np.hypot(((side * 80) % 1) - 0.5, ((v * 160 + np.floor(side * 80) * 0.5) % 1) - 0.5) < 0.38
        height = height + 0.35 * sc
        col = col * (1 - 0.06 * (~sc)[..., None])
    if n == "zoo_stingray":
        top = (up > 0.32)[..., None]
        col = col * (1 - top) + c("back") * (1 + 0.15 * blot[..., None]) * top
        cell = np.hypot((u * 34) % 1 - 0.5, (v * 22 + np.floor(u * 34) * 0.41) % 1 - 0.5)
        ring = ((cell > 0.18) & (cell < 0.3))[..., None] * top
        col = col * (1 - ring * 0.6) + c("accent") * ring * 0.6
        spine = (np.abs(side - 0.5) < 0.012) & (v > 0.15) & (v < 0.6)
        col = np.where(spine[..., None], col * 0.8, col)
        height += spine * 0.8
        gills = (np.abs(side - 0.07) < 0.025) & (np.sin(v * 220) > 0.6) & (v > 0.13) & (v < 0.24)
        col = np.where(gills[..., None], col * 0.7, col)
        height -= gills * 0.8
    # eye with iris ring and highlight; on stingrays the eye sits on top with a spiracle behind it
    for s_eye in (eye_side, 1 - eye_side):
        uu = s_eye if s_eye < 0.5 else s_eye
        d = np.hypot((u - uu) * 4.0, (v - eye_t) * 9.0)
        col = np.where((d < 0.11)[..., None], c("back") * 0.55, col)
        col = np.where((d < 0.075)[..., None], np.array([0.03, 0.03, 0.035]), col)
        col = np.where((np.hypot((u - uu) * 4.0 + 0.02, (v - eye_t) * 9.0 - 0.025) < 0.018)[..., None], np.array([0.9, 0.9, 0.9]), col)
        height += (d < 0.11) * 0.7
        if n == "zoo_stingray":
            sp_d = np.hypot((u - uu) * 4.0, (v - eye_t - 0.035) * 9.0)
            col = np.where((sp_d < 0.06)[..., None], c("accent") * 0.5, col)
            height -= (sp_d < 0.06) * 0.9
    if n == "zoo_dolphin" or n == "zoo_whale":
        blow = np.hypot((u - 0.5) * 6, (v - (0.13 if n == "zoo_dolphin" else 0.16)) * 10) < (0.03 if n == "zoo_dolphin" else 0.05)
        col = np.where(blow[..., None], c("back") * 0.4, col)
        height -= blow * 1.0
    # fin atlas: dark fins with a lighter trailing edge, light/accent fins
    fin_dark = (ua > 0.88) & (ua <= 0.94)
    fin_lite = ua > 0.94
    trail = np.clip((v - 0.6) / 0.4, 0, 1)[..., None]
    dark = c("back") * (1 - 0.25 * trail) + c("flank") * 0.25 * trail
    lite = c("accent") * (1 - 0.15 * trail) + c("belly") * 0.15 * trail
    col = np.where(fin_dark[..., None], dark, col)
    col = np.where(fin_lite[..., None], lite, col)
    height = np.where(fin_dark | fin_lite, 0.25 * np.sin(u * 300) * (v > 0.3) + 0.1 * fine, height)  # fin rays
    col = col * (1 + 0.035 * fine[..., None])
    return np.clip(col, 0, 1) ** 2.2, height


def image_from_array(name, arr):
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.pixels.foreach_set(np.concatenate([arr, np.ones((h, w, 1))], axis=2).astype(np.float32).ravel())
    img.pack()
    return img


def detail_maps(sp, height, res=512):
    """Roughness/metal map (glTF: G = roughness, B = metal) and a tangent-space normal map from the height field."""
    step = max(1, height.shape[0] // res)
    h = smooth(height[::step, ::step], 1)
    wet = {"zoo_dolphin": 0.26, "zoo_whale": 0.34, "zoo_tuna": 0.22, "zoo_dugong": 0.5, "zoo_stingray": 0.45, "zoo_lobster": 0.3, "zoo_oyster": 0.55, "zoo_giant_panda": 0.8, "zoo_beaver": 0.65, "pred_grey_wolf": 0.83}.get(sp["name"], 0.6 if sp["name"] in BIRDS else 0.4)
    metal = 0.0
    mr = np.stack([np.ones_like(h), np.clip(wet + 0.1 * h, 0.05, 1), np.full_like(h, metal)], axis=2)
    gy, gx = np.gradient(h * 2.5)
    nrm = np.stack([-gx, -gy, np.ones_like(h)], axis=2)
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    return mr, nrm * 0.5 + 0.5


def material(img, mr_img, normal_img):
    m = bpy.data.materials.new("skin")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mr = nt.nodes.new("ShaderNodeTexImage")
    mr.image = mr_img
    mr_img.colorspace_settings.name = "Non-Color"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(mr.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeTexImage")
    nm.image = normal_img
    normal_img.colorspace_settings.name = "Non-Color"
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.6
    nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


# --------------------------------------------------------------------------- body ---
def build_body(sp):
    L = sp["length"]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rings = []
    ray = sp.get("ray")
    centre_z = (0.06 * L) if ray else girth(sp["profile"], 0.4) * L * sp["hw"] + 0.05 * L  # body sits above Root (floor)
    for i in range(STATIONS):
        t = (i / (STATIONS - 1)) ** 0.85  # denser rings at the head
        y = (0.5 - t) * L                 # nose at +Y
        r = max(girth(sp["profile"], t) * L, 0.004 * L)
        ring = []
        for k in range(RING):
            a = -math.pi / 2 + k / RING * 2 * math.pi  # k=0 on the belly, RING/2 on the back
            ca, sa = math.cos(a), math.sin(a)
            if ray:
                w = max(ray_halfwidth(sp, t), r)
                x = w * math.copysign(abs(ca) ** 0.8, ca)
                taper = (1 - abs(ca) ** 1.6) ** 0.6           # thin wing edge, domed centre
                z = r * 0.9 * math.copysign(abs(sa) ** 0.9, sa) * max(taper, 0.08) * (1.25 if sa > 0 else 0.7)
            else:
                p = 2.4
                x = r * math.copysign(abs(ca) ** (2 / p), ca)
                z = r * sp["hw"] * math.copysign(abs(sa) ** (2 / p), sa)
                if sp.get("rostrum") and t < sp["rostrum"]:     # dolphin beak: slim, slightly flattened
                    s = 1 - t / sp["rostrum"]
                    z = z * (1 - 0.25 * s) - s * r * 0.1
                if sp.get("melon") and t < sp["melon"] * 1.5 and sa > 0:  # rounded forehead above the beak
                    bump = max(0.0, 1 - abs(t - sp["melon"]) / (sp["melon"] * 0.6))
                    z += sa * bump * 0.035 * L
                if sp.get("flat_head") and t < 0.3:            # whale: flat rostrum, deep lower jaw
                    s = 1 - t / 0.3
                    z = z * (1 - 0.35 * s) if sa > 0 else z * (1 + 0.25 * s)
                if sp.get("snout") and t < 0.12:               # dugong: downturned muzzle disc
                    s = 1 - t / 0.12
                    z -= s * s * 0.06 * L
                    if sa < -0.3:
                        z *= 1 - 0.3 * s
                if sp.get("keel") and 0.8 < t < 0.96 and abs(ca) > 0.85:  # tuna caudal keels
                    x *= 1 + 0.8 * math.sin((t - 0.8) / 0.16 * math.pi)
                if t > 0.55 and not sp.get("keel"):           # laterally pinched tail stock of mammals
                    pinch = min(1.0, (t - 0.55) / 0.3)
                    x *= 1 - 0.35 * pinch
                    z *= 1 + 0.25 * pinch
            ring.append(bm.verts.new((x, y, centre_z + z)))
        rings.append(ring)
    for i in range(STATIONS - 1):
        for k in range(RING):
            k2 = (k + 1) % RING
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k2 if k2 else RING), (i + 1, k2 if k2 else RING), (i + 1, k)]):
                loop[uv].uv = (kk / RING * BODY_U, ii / (STATIONS - 1))
            f.smooth = True
    for ring, rev in ((rings[0], True), (rings[-1], False)):  # nose and tail caps
        c = bm.verts.new(sum((v.co for v in ring), Vector()) / RING)
        for k in range(RING):
            a, b = ring[k], ring[(k + 1) % RING]
            f = bm.faces.new((c, b, a) if rev else (c, a, b))
            for loop in f.loops:
                loop[uv].uv = (BODY_U * 0.5, 0.005 if rev else 0.995)
            f.smooth = True
    return bm, uv, centre_z


def catmull(points, n):
    """Closed Catmull-Rom curve through 2D control points, resampled to n points."""
    pts = [Vector((p[0], p[1], 0)) for p in points]
    m = len(pts)
    out = []
    for i in range(n):
        f = i / n * m
        k = int(f)
        t = f - k
        p0, p1, p2, p3 = pts[(k - 1) % m], pts[k % m], pts[(k + 1) % m], pts[(k + 2) % m]
        q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)
        out.append((q.x, q.y))
    return out


def foil(bm, uv, origin, ax_c, ax_s, outline, thick, n=14, lite=False, uvbox=None):
    """Lens-shaped fin: outline in (chord, span) units on the axes ax_c / ax_s; thickness peaks inside and
    pinches to a sharp edge. UV on the fin atlas (dark or light strip), v = chord."""
    o, ac, asp = Vector(origin), Vector(ax_c), Vector(ax_s)
    normal = ac.cross(asp).normalized()
    pts = catmull(outline, n)
    cx = sum(p[0] for p in pts) / n
    cy = sum(p[1] for p in pts) / n
    cmin = min(p[0] for p in pts)
    crange = max(p[0] for p in pts) - cmin or 1
    smin = min(p[1] for p in pts)
    srange = max(p[1] for p in pts) - smin or 1
    u0 = 0.945 if lite else 0.885
    to3 = lambda p, off=0.0: o + ac * p[0] + asp * p[1] + normal * off
    uvof = lambda p: (u0 + 0.05 * (p[1] - smin) / srange, (p[0] - cmin) / crange)
    if uvbox:  # explicit atlas box: span -> u, chord -> v
        ua, ub, va, vb = uvbox
        uvof = lambda p: (ua + (ub - ua) * abs(p[1]) / max(abs(smin), abs(smin + srange), 1e-9), va + (vb - va) * (p[0] - cmin) / crange)
    edge = [bm.verts.new(to3(p)) for p in pts]
    faces = []
    for sgn in (1, -1):
        mid_pts = [(cx + (p[0] - cx) * 0.55, cy + (p[1] - cy) * 0.55) for p in pts]
        mid = [bm.verts.new(to3(p, sgn * thick * 0.8)) for p in mid_pts]
        ctr = bm.verts.new(to3((cx, cy), sgn * thick))
        for i in range(n):
            j = (i + 1) % n
            quad = (edge[i], edge[j], mid[j], mid[i]) if sgn > 0 else (edge[i], mid[i], mid[j], edge[j])
            tri = (mid[i], mid[j], ctr) if sgn > 0 else (mid[i], ctr, mid[j])
            pq = (pts[i], pts[j], mid_pts[j], mid_pts[i]) if sgn > 0 else (pts[i], mid_pts[i], mid_pts[j], pts[j])
            pt = (mid_pts[i], mid_pts[j], (cx, cy)) if sgn > 0 else (mid_pts[i], (cx, cy), mid_pts[j])
            for verts, puv in ((quad, pq), (tri, pt)):
                try:
                    f = bm.faces.new(verts)
                except ValueError:
                    continue
                f.smooth = True
                for loop, p in zip(f.loops, puv):
                    loop[uv].uv = uvof(p)
                faces.append(f)
    return faces


X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
BACK = (0, -1, 0)


def add_fins(bm, uv, sp, cz):
    L = sp["length"]
    tail_y = -0.5 * L
    ty = lambda t: (0.5 - t) * L
    top_at = lambda t: cz + girth(sp["profile"], t) * L * sp.get("hw", 1) * 0.92
    if sp["tail"] == "fluke":  # horizontal flukes: swept, with a notch and (whale) serrated trailing edge
        span, chord, notch = sp["fluke"]
        for s in (1, -1):
            o = (0, tail_y + 0.015 * L, cz)
            ser = [(chord * 0.75 + (0.012 if k % 2 else 0) * L / L, span * (0.25 + 0.15 * k)) for k in range(5)] if sp.get("serrated") else []
            outline = [(0, 0.0), (chord * 0.3, span * 0.55), (chord * 0.55, span * 0.95), (chord * 0.85, span * 1.0),
                       *[(c, sp_) for c, sp_ in reversed(ser)], (chord * 0.75, span * 0.45), (chord * 0.6 + notch, 0.02 * span)]
            outline = [(c * L, q * L) for c, q in outline]
            foil(bm, uv, o, BACK, (s, 0, 0), outline if s > 0 else outline[::-1], 0.012 * L, n=14)
    elif sp["tail"] == "lunate":  # tuna: tall crescent
        h = 0.17 * L
        o = (0, tail_y + 0.02 * L, cz)
        outline = [(0, 0), (0.05 * L, 0.4 * h), (0.11 * L, h), (0.09 * L, 0.55 * h), (0.07 * L, 0),
                   (0.09 * L, -0.55 * h), (0.11 * L, -h), (0.05 * L, -0.4 * h)]
        foil(bm, uv, o, BACK, Z, outline, 0.008 * L, n=16)
    elif sp["tail"] == "whip":  # stingray: long tapering tail with a barb
        o = (0, tail_y + 0.42 * L, cz + 0.004 * L)
        outline = [(0, 0.012 * L), (0.45 * L, 0.004 * L), (0.82 * L, 0.0005 * L), (0.82 * L, -0.0005 * L), (0.45 * L, -0.004 * L), (0, -0.012 * L)]
        foil(bm, uv, o, BACK, X, outline, 0.01 * L, n=10)
        foil(bm, uv, (0, tail_y + 0.12 * L, cz + 0.01 * L), BACK, Z,
             [(0, 0), (0.08 * L, 0.012 * L), (0.1 * L, 0.006 * L)], 0.002 * L, n=6, lite=True)
    if sp.get("dorsal"):
        t0, h, kind = sp["dorsal"]
        o = (0, ty(t0) + 0.06 * L, top_at(t0) - 0.01 * L)
        hh = h * L
        if kind == "falcate":
            outline = [(0, 0), (0.06 * L, hh * 0.55), (0.12 * L, hh), (0.13 * L, hh * 0.92), (0.11 * L, hh * 0.45), (0.14 * L, 0)]
        elif kind == "spiny":
            outline = [(0, 0), (0.02 * L, hh), (0.05 * L, hh * 0.7), (0.1 * L, hh * 0.25), (0.14 * L, 0)]
        else:
            outline = [(0, 0), (0.04 * L, hh * 0.6), (0.06 * L, hh), (0.09 * L, hh * 0.5), (0.12 * L, 0)]
        foil(bm, uv, o, BACK, Z, outline, 0.01 * L, n=12)
    if sp.get("dorsal2"):  # tuna second dorsal and anal fins (yellow), plus finlets
        t0, h = sp["dorsal2"]
        foil(bm, uv, (0, ty(t0) + 0.03 * L, top_at(t0) - 0.01 * L), BACK, Z,
             [(0, 0), (0.03 * L, h * L), (0.06 * L, h * L * 0.8), (0.07 * L, 0)], 0.006 * L, n=10, lite=True)
        t1, h1 = sp["anal"]
        bot = cz - girth(sp["profile"], t1) * L * sp["hw"] * 0.92
        foil(bm, uv, (0, ty(t1) + 0.03 * L, bot + 0.01 * L), BACK, (0, 0, -1),
             [(0, 0), (0.03 * L, h1 * L), (0.06 * L, h1 * L * 0.8), (0.07 * L, 0)], 0.006 * L, n=10, lite=True)
        for k in range(sp.get("finlets", 0)):
            t = 0.66 + k * 0.035
            for sgn in (1, -1):
                zz = cz + sgn * girth(sp["profile"], t) * L * sp["hw"] * 0.9
                foil(bm, uv, (0, ty(t), zz), BACK, (0, 0, sgn),
                     [(0, 0), (0.025 * L, 0.03 * L), (0.03 * L, 0)], 0.003 * L, n=4, lite=True)
    if sp.get("pectoral"):
        t0, ln, kind = sp["pectoral"]
        r = girth(sp["profile"], t0) * L
        for s in (1, -1):
            o = (s * r * 0.8, ty(t0) + 0.02 * L, cz - r * 0.35)
            span_ax = Vector((s, -0.35, -0.45)).normalized()
            a = ln * L
            if kind == "humpback":  # very long, scalloped leading edge
                outline = [(0, 0), *[(-0.012 * L * (k % 2), a * (0.15 + 0.14 * k)) for k in range(6)], (0.02 * L, a),
                           (0.045 * L, a * 0.9), (0.06 * L, a * 0.4), (0.07 * L, 0)]
            elif kind == "sickle":
                outline = [(0, 0), (0.03 * L, a * 0.6), (0.09 * L, a), (0.06 * L, a * 0.5), (0.06 * L, 0)]
            elif kind == "paddle":
                outline = [(0, 0), (0.01 * L, a * 0.6), (0.04 * L, a), (0.07 * L, a * 0.8), (0.06 * L, 0)]
            else:
                outline = [(0, 0), (0.02 * L, a * 0.6), (0.06 * L, a), (0.08 * L, a * 0.75), (0.07 * L, 0)]
            if s < 0:
                outline = outline[::-1]
            foil(bm, uv, o, BACK, span_ax, outline, 0.01 * L, n=14 if kind == "humpback" else 12, lite=kind == "humpback")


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


def fill_unweighted(body, arm):
    """Bind any vertex the heat weighting missed (thin barbs, fin tips) fully to its nearest bone."""
    groups = {g.name: g for g in body.vertex_groups}
    segs = [(b.name, arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones if b.name != "Root"]
    for v in body.data.vertices:
        if v.groups and max(g.weight for g in v.groups) >= 1e-3:
            continue
        p = body.matrix_world @ v.co
        best, dist = None, 1e30
        for name, h, t in segs:
            d = t - h
            k = max(0.0, min(1.0, (p - h).dot(d) / max(d.length_squared, 1e-9)))
            dd = (h + d * k - p).length
            if dd < dist:
                best, dist = name, dd
        grp = groups.get(best) or body.vertex_groups.new(name=best)
        groups[best] = grp
        grp.add([v.index], 1.0, "REPLACE")


# --------------------------------------------------------------------------- motion ---
FPS = 30


FOLLOW_PREFIX = ("Tail", "Ear", "Ant", "Primary_", "Fin_", "Neck2", "Neck3")
FOLLOW_LAG = float(os.environ.get("VIBE_FOLLOW_LAG", "1.5"))  # frames per chain link


def _follow_lags(arm):
    """bone -> (lag_frames, gain) for soft secondary parts (tails, ears, antennae, feathers, fins)."""
    out = {}
    for pb in arm.pose.bones:
        if not pb.name.startswith(FOLLOW_PREFIX):
            continue
        depth, p = 1, pb.parent
        while p is not None and p.name.startswith(FOLLOW_PREFIX):
            depth, p = depth + 1, p.parent
        out[pb.name] = (FOLLOW_LAG * depth, min(1.12, 1.0 + 0.04 * depth))
    return out


def key_clip(arm, name, frames, poses, markers=(), loop=True):
    """poses(frame_index) -> {bone: Euler}; keys every frame in `frames`."""
    if arm.animation_data is None:
        arm.animation_data_create()
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    frames = list(frames)
    lag_of = _follow_lags(arm)
    f0, period = frames[0], max(1, frames[-1] - frames[0])
    cache = {}

    def sample(t):
        t = f0 + ((t - f0) % period) if loop else max(f0, t)
        if t not in cache:
            cache[t] = poses(t)
        return cache[t]

    for f in frames:
        rot = sample(f)
        for pb in arm.pose.bones:
            lag = lag_of.get(pb.name)
            if lag:  # follow-through: secondary bones trail their parent and overshoot a little
                e = sample(f - lag[0]).get(pb.name, (0, 0, 0))
                e = tuple(v * lag[1] for v in e)
            else:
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
def preview(path, sp, cz, only=None):
    scene = bpy.context.scene
    # frame the evaluated mesh's bounding box, so claws, wings and tails stay in shot
    deps = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in scene.objects:
        if o.type == "MESH":
            ev = o.evaluated_get(deps)
            pts += [ev.matrix_world @ v.co for v in ev.to_mesh().vertices]
            ev.to_mesh_clear()
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    L = max((hi - lo).x, (hi - lo).y, (hi - lo).z * 1.5) * 0.95
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.lens = 40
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
    scene.render.film_transparent = bool(os.environ.get("VIBE_PREVIEW_ALPHA"))   # 점수기(물체 픽셀만)용 투명 배경
    views = {"": (1.0, 0.75, 0.7), "_side": (1.45, -0.05, 0.08), "_top": (0.35, 0.25, 1.5)}
    if only:
        views = {only: views[""]}
    for suffix, (cx, cy, hz) in views.items():  # three-quarter, side and top views
        cam.location = centre + Vector((cx * L, cy * L, hz * L))
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(path).replace(".png", suffix + ".png")
        bpy.ops.render.render(write_still=True)


# --------------------------------------------------------------------------- birds (FLYER) ---
# length = beak tip to tail tip, span = wing tip to wing tip (studs). Rest pose has spread wings (glide);
# Idle/Walk fold them. Colours: body/belly, back (mantle), head, wing, tip (primaries), tail, beak, legs, iris.
SNAKE = [(0, .006), (.015, .02), (.04, .027), (.07, .024), (.1, .03), (.3, .04), (.55, .042), (.8, .03), (.93, .014), (1, .003)]
SPECIES.update({
    "am_anaconda": dict(length=9.0, profile=SNAKE, hw=1.05, tail="none", eye=(0.03, 0.7),
                        back=(112, 124, 62), flank=(140, 146, 74), belly=(214, 200, 112), accent=(24, 24, 16), blotches=True, scales=True,
                        breach=False, scientific="Eunectes murinus (green anaconda)"),
    "zoo_sea_snake": dict(length=4.0, profile=[(p, r * 0.8) for p, r in SNAKE[:-2]] + [(.93, .022), (1, .02)], hw=1.0, tail="none",
                          eye=(0.03, 0.7), back=(120, 150, 184), flank=(150, 176, 204), belly=(214, 220, 196), accent=(22, 22, 26),
                          bands=26, scales=True, breach=False, scientific="Laticauda colubrina (banded sea krait)"),
})

BIRDS = {
    "zoo_gannet": dict(length=3.4, span=6.4, beak=0.17, hook=0.0, leg=0.13, wing="narrow", foot="webbed",
                       belly=(244, 244, 240), back=(240, 240, 236), head=(240, 214, 140), wing_c=(242, 242, 238),
                       tip=(26, 26, 28), tail=(236, 236, 232), beak_c=(176, 196, 210), legs=(64, 68, 70), iris=(190, 214, 230),
                       face=(40, 44, 48), scientific="Morus bassanus (northern gannet)"),
    "zoo_gull": dict(length=2.3, span=5.0, beak=0.12, hook=0.15, leg=0.16, wing="gull", foot="webbed",
                     belly=(246, 246, 244), back=(170, 178, 190), head=(246, 246, 244), wing_c=(170, 178, 190),
                     tip=(24, 24, 26), tail=(244, 244, 242), beak_c=(238, 196, 58), legs=(228, 170, 160), iris=(238, 220, 120),
                     mirrors=True, gonys=True, scientific="Larus argentatus (European herring gull)"),
    "am_bald_eagle": dict(length=3.1, span=7.0, beak=0.1, hook=0.5, leg=0.17, wing="broad", foot="talon",
                          belly=(104, 74, 48), back=(92, 64, 40), head=(244, 242, 236), wing_c=(98, 68, 44),
                          tip=(62, 44, 30), tail=(242, 240, 234), beak_c=(240, 194, 52), legs=(240, 194, 52), iris=(240, 214, 90),
                          scientific="Haliaeetus leucocephalus (bald eagle)"),
}
BODY_UB = 0.7      # body atlas u range for birds; wings 0.7..0.92 (u = span), extras 0.92..1


def bird_profile(sp):
    b = sp["beak"]
    nk = max(0.45, 1 - 1.6 * sp.get("neck", 0.0))     # 긴 목(학·황새·플라밍고): 목을 가늘게
    return [(0, .004), (b * 0.5, .018 + .01 * sp["hook"]), (b, .035 * sp.get("bill_w", 1.0)), (b + .03, .062), (b + .09, .068 * nk),
            (b + .15, .05 * nk), (b + .21, .07 * (0.5 + 0.5 * nk)), (.42, .13), (.58, .135), (.72, .1), (.8, .05), (.9, .03), (1, .02)]


def bird_centre(sp, t):
    """Height offset of the body centreline (head and neck raised, tail slightly up), in units of length."""
    b = sp["beak"]
    head = (0.14 + sp.get("neck", 0.0)) * max(0.0, min(1.0, (b + 0.3 - t) / 0.18))
    beak_drop = -0.02 * max(0.0, 1 - t / max(b, 1e-3)) * (1 + 2 * sp["hook"])
    tail = 0.03 * max(0.0, (t - 0.78) / 0.22)
    return head + beak_drop + tail


def bird_texture(sp, res=1024):
    v, ua = np.mgrid[0:res, 0:res] / (res - 1)
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(sum(map(ord, sp["name"])))
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    u = np.clip(ua / BODY_UB, 0, 1)
    up = 0.5 - 0.5 * np.cos(u * 2 * np.pi)
    side = np.where(u < 0.5, u, 1 - u)
    b = sp["beak"]
    height = 0.12 * fine
    # body: belly below, mantle above, head colour forward of the neck, beak at the very front
    back_mix = np.clip((up - 0.55) / 0.15, 0, 1)[..., None]
    col = c("belly") * (1 - back_mix) + c("back") * back_mix
    head_mix = np.clip((b + 0.2 - v) / 0.05, 0, 1)[..., None]
    col = col * (1 - head_mix) + c("head") * head_mix
    tail_mix = np.clip((v - 0.8) / 0.05, 0, 1)[..., None]
    col = col * (1 - tail_mix) + c("tail") * tail_mix
    # contour feathers: small overlapping scallops on the body
    scal = np.sin(v * 260 + np.sin(u * 180) * 2) * np.sin(u * 200)
    height += 0.35 * (scal > 0.6) * (v > b + 0.05)
    col = col * (1 - 0.06 * (scal > 0.6)[..., None])
    beak = (v < b)[..., None]
    col = np.where(beak, c("beak_c"), col)
    if sp.get("gonys"):  # red spot on the lower bill
        spot = (np.abs(v - b * 0.3) < 0.012) & (up < 0.25)
        col = np.where(spot[..., None], np.array([0.85, 0.15, 0.1]), col)
    if sp.get("face"):   # gannet: dark bare skin around the eye and along the bill base
        mask = (np.hypot((v - (b + 0.035)) / 0.03, (side - 0.27) / 0.06) < 1) | ((np.abs(v - b) < 0.008) & (up > 0.2))
        col = np.where(mask[..., None], c("face"), col)
    eye_t = b + 0.035
    for s_eye in (0.27, 0.73):
        d = np.hypot((u - s_eye) * 4.0, (v - eye_t) * 11.0)
        col = np.where((d < 0.07)[..., None], c("iris"), col)
        col = np.where((d < 0.035)[..., None], np.array([0.02, 0.02, 0.02]), col)
        col = np.where((np.hypot((u - s_eye) * 4.0 + 0.012, (v - eye_t) * 11.0 - 0.015) < 0.01)[..., None], np.array([0.95, 0.95, 0.95]), col)
        height += (d < 0.07) * 0.6
    height -= (np.abs(v - b) < 0.004) * 0.8  # bill base seam
    # wings: span along u (0 shoulder .. 1 tip), chord along v (0 leading .. 1 trailing)
    wing = (ua >= 0.7) & (ua < 0.92)
    s = np.clip((ua - 0.7) / 0.22, 0, 1)
    tipm = np.clip((s - 0.68) / 0.06, 0, 1)
    if sp["name"] == "am_bald_eagle":
        tipm *= 0.6
    wcol = c("wing_c") * (1 - tipm[..., None]) + c("tip") * tipm[..., None]
    covert = (v < 0.35)[..., None]
    wcol = np.where(covert, wcol * 1.04, wcol)
    if sp.get("mirrors"):  # white spots near the black tips and a white trailing edge
        mir = (np.hypot((s - 0.93) / 0.03, (v - 0.55) / 0.12) < 1) | ((v > 0.86) & (s < 0.7))
        wcol = np.where(mir[..., None], np.array([0.96, 0.96, 0.96]), wcol)
    feather = np.sin(s * 2 * np.pi * (14 + 10 * (s > 0.6))) * (v > 0.4)
    wcol = wcol * (1 - 0.08 * (feather > 0.7)[..., None])
    col = np.where(wing[..., None], wcol, col)
    height = np.where(wing, 0.5 * (feather > 0.7) + 0.2 * (np.abs(v - 0.4) < 0.01) + 0.1 * fine, height)
    # extras: tail fan (v < 0.5), legs and feet (v >= 0.5)
    extra = ua >= 0.92
    ecol = np.where((v < 0.5)[..., None], c("tail") * (1 - 0.1 * (np.sin((ua - 0.92) * 900) > 0.8))[..., None], c("legs"))
    col = np.where(extra[..., None], ecol, col)
    height = np.where(extra, 0.3 * (np.sin(v * 400) > 0.7) * (v >= 0.5) + 0.3 * (np.sin((ua - 0.92) * 900) > 0.8) * (v < 0.5), height)
    col = col * (1 + 0.03 * fine[..., None])
    return np.clip(col, 0, 1) ** 2.2, height


def bird_wing_outline(kind):
    """(chord, span) fractions; leading edge first, then the trailing edge back to the shoulder."""
    if kind == "narrow":   # gannet: long, slim, pointed
        return [(0, 0), (-0.05, 0.3), (-0.02, 0.58), (0.1, 0.82), (0.3, 1.0), (0.42, 0.9), (0.5, 0.75), (0.62, 0.55),
                (0.78, 0.32), (0.92, 0.12), (0.95, 0.0)]
    if kind == "broad":    # eagle: wide planks with splayed primaries ("fingers")
        return [(0, 0), (-0.06, 0.3), (-0.06, 0.55), (0.0, 0.78), (0.15, 0.97), (0.3, 0.9), (0.36, 1.0), (0.5, 0.88),
                (0.56, 0.96), (0.7, 0.82), (0.8, 0.86), (0.92, 0.72), (1.0, 0.5), (1.0, 0.25), (0.95, 0.0)]
    return [(0, 0), (-0.05, 0.3), (-0.03, 0.56), (0.08, 0.8), (0.28, 1.0), (0.42, 0.92), (0.5, 0.82), (0.58, 0.7),
            (0.72, 0.52), (0.86, 0.3), (0.95, 0.1), (0.95, 0.0)]


def build_bird(sp):
    """Bird mesh; returns bm, uv, centre height and a per-vertex part tag list."""
    L = sp["length"]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tags = {}
    prof = bird_profile(sp)
    hip_z = sp["leg"] * L + 0.11 * L        # legs lift the belly off the floor
    cz = hip_z
    ring_n, st_n = 16, 40
    rings = []
    for i in range(st_n):
        t = i / (st_n - 1)
        y = (0.42 - t) * L
        r = max(float(np.interp(t, *zip(*prof))) * L, 0.003 * L)
        hw = 0.55 if t > 0.8 else 1.0
        zc = cz + bird_centre(sp, t) * L
        ring = []
        for k in range(ring_n):
            a = -math.pi / 2 + k / ring_n * 2 * math.pi
            ca, sa = math.cos(a), math.sin(a)
            x = r * (1.25 if t > 0.8 else 1.0) * ca
            z = r * hw * sa
            if t < sp["beak"] and sp["hook"] and sa > 0:   # hooked upper bill
                z += r * 0.4 * sp["hook"] * (1 - t / sp["beak"])
            v = bm.verts.new((x, y, zc + z))
            tags[v] = "body"
            ring.append(v)
        rings.append(ring)
    for i in range(st_n - 1):
        for k in range(ring_n):
            k2 = (k + 1) % ring_n
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k2 if k2 else ring_n), (i + 1, k2 if k2 else ring_n), (i + 1, k)]):
                loop[uv].uv = (kk / ring_n * BODY_UB, ii / (st_n - 1))
            f.smooth = True
    for ring, rev in ((rings[0], True), (rings[-1], False)):
        c = bm.verts.new(sum((v.co for v in ring), Vector()) / ring_n)
        tags[c] = "body"
        for k in range(ring_n):
            a, b = ring[k], ring[(k + 1) % ring_n]
            f = bm.faces.new((c, b, a) if rev else (c, a, b))
            for loop in f.loops:
                loop[uv].uv = (BODY_UB * 0.5, 0.003 if rev else 0.997)
            f.smooth = True

    def tagged(before, tag):
        for v in bm.verts:
            if v not in before:
                tags[v] = tag

    # wings, spread (glide pose)
    r_sh = 0.12 * L
    S = sp["span"] / 2 - r_sh
    C = 0.24 * L * (1.25 if sp["wing"] == "broad" else 0.85 if sp["wing"] == "narrow" else 1.0)
    for s, tag in ((-1, "wingL"), (1, "wingR")):
        before = set(bm.verts)
        o = (s * r_sh * 0.8, (0.42 - 0.36) * L, cz + 0.06 * L)
        outline = [(c * C, q * S) for c, q in bird_wing_outline(sp["wing"])]
        foil(bm, uv, o, (0, -1, 0), (s, 0, 0.04), outline if s > 0 else outline[::-1], 0.012 * L, n=30,
             uvbox=(0.7, 0.92, 0.0, 1.0))
        tagged(before, tag)
    # tail fan
    before = set(bm.verts)
    tl = 0.22 * L
    tw = 0.1 * L * (1.4 if sp["name"] == "am_bald_eagle" else 1.0)
    fan = [(0, -tw * 0.5), (tl * 0.9, -tw), (tl, -tw * 0.5), (tl * 1.02, 0), (tl, tw * 0.5), (tl * 0.9, tw), (0, tw * 0.5)]
    if sp["name"] == "zoo_gannet":
        fan[3] = (tl * 1.2, 0)   # wedge tail
    foil(bm, uv, (0, (0.42 - 0.84) * L, cz + bird_centre(sp, 0.84) * L), (0, -1, 0), (1, 0, 0), fan, 0.006 * L, n=14,
         uvbox=(0.925, 0.995, 0.02, 0.48))
    tagged(before, "tail")
    # legs: tapered tarsus tubes and feet
    for s, tag in ((-1, "legL"), (1, "legR")):
        before = set(bm.verts)
        hx, hy = s * 0.05 * L, (0.42 - 0.56) * L
        top, bot = Vector((hx, hy, cz - 0.05 * L)), Vector((hx, hy + 0.01 * L, 0.025 * L))
        prev = None
        for j in range(4):
            p = top.lerp(bot, j / 3)
            rr = (0.022 if j == 0 else 0.012) * L
            ring = [bm.verts.new(p + Vector((rr * math.cos(a), rr * math.sin(a), 0))) for a in (k * math.pi / 3 for k in range(6))]
            if prev:
                for k in range(6):
                    f = bm.faces.new((prev[k], prev[(k + 1) % 6], ring[(k + 1) % 6], ring[k]))
                    f.smooth = True
                    for loop in f.loops:
                        loop[uv].uv = (0.96, 0.75)
            prev = ring
        if sp["foot"] == "webbed":
            outline = [(0, -0.01 * L), (0.09 * L, -0.06 * L), (0.075 * L, -0.02 * L), (0.1 * L, 0), (0.075 * L, 0.02 * L),
                       (0.09 * L, 0.06 * L), (0, 0.01 * L)]
        else:  # talons: three forward toes and a hind toe
            outline = [(-0.05 * L, 0), (0, -0.012 * L), (0.07 * L, -0.05 * L), (0.02 * L, -0.008 * L), (0.09 * L, 0),
                       (0.02 * L, 0.008 * L), (0.07 * L, 0.05 * L), (0, 0.012 * L)]
        foil(bm, uv, (hx, hy + 0.01 * L, 0.008 * L), (0, 1, 0), (1, 0, 0), outline, 0.008 * L, n=10,
             uvbox=(0.93, 0.99, 0.55, 0.95))
        tagged(before, tag)
    return bm, uv, cz, tags


def build_bird_rig(sp, cz):
    L = sp["length"]
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    P = lambda t: Vector((0, (0.42 - t) * L, cz + bird_centre(sp, t) * L))

    def bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        b.roll = 0
        if parent:
            b.parent = eb[parent]
        return b
    b = sp["beak"]
    bone("Root", (0, 0, 0), (0, 0.05 * L, 0))
    bone("Hips", P(0.66), P(0.54), "Root")
    bone("Spine1", P(0.54), P(0.45), "Hips")
    bone("Spine2", P(0.45), P(0.36), "Spine1")
    bone("Neck1", P(0.36), P(b + 0.17), "Spine2")
    bone("Neck2", P(b + 0.17), P(b + 0.12), "Neck1")
    bone("Neck3", P(b + 0.12), P(b + 0.08), "Neck2")
    bone("Head", P(b + 0.08), P(b), "Neck3")
    bone("Beak", P(b), P(0.0), "Head")
    bone("TailFan", P(0.78), P(1.0) + Vector((0, -0.08 * L, 0)), "Hips")
    r_sh = 0.12 * L
    S = sp["span"] / 2 - r_sh
    for s, side in ((-1, "L"), (1, "R")):
        sh = Vector((s * r_sh * 0.8, (0.42 - 0.36) * L + 0.02 * L, cz + 0.06 * L))
        pts = [sh + Vector((s * S * f, -0.02 * L * f, 0.04 * S * f)) for f in (0.0, 0.35, 0.62, 0.8)]
        bone(f"Wing_{side}1", pts[0], pts[1], "Spine2")
        bone(f"Wing_{side}2", pts[1], pts[2], f"Wing_{side}1")
        bone(f"Wing_{side}3", pts[2], pts[3], f"Wing_{side}2")
        for k, back in enumerate((0.05, 0.12, 0.2)):
            tip = sh + Vector((s * S * (1.0 - 0.05 * k), -back * L - 0.06 * L, 0.04 * S))
            bone(f"Primary_{side}{k + 1}", pts[3], tip, f"Wing_{side}3")
        hx, hy = s * 0.05 * L, (0.42 - 0.56) * L
        bone(f"Leg_{side}_Upper", (hx, hy - 0.02 * L, cz - 0.02 * L), (hx, hy + 0.02 * L, cz - 0.06 * L), "Hips")
        bone(f"Leg_{side}_Lower", (hx, hy + 0.02 * L, cz - 0.06 * L), (hx, hy + 0.01 * L, 0.03 * L), f"Leg_{side}_Upper")
        bone(f"Leg_{side}_Foot", (hx, hy + 0.01 * L, 0.03 * L), (hx, hy + 0.1 * L, 0.01 * L), f"Leg_{side}_Lower")
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def bird_weights(body, arm, tags_by_index):
    """Distance-weighted skinning restricted to the bones of each part, so wings never pull the body."""
    groups = {}
    segs = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
    body_b = ["Hips", "Spine1", "Spine2", "Neck1", "Neck2", "Neck3", "Head", "Beak", "TailFan"]
    parts = {"body": body_b, "tail": ["TailFan"]}
    for side in "LR":
        parts["wing" + side] = ["Spine2", f"Wing_{side}1", f"Wing_{side}2", f"Wing_{side}3",
                                f"Primary_{side}1", f"Primary_{side}2", f"Primary_{side}3"]
        parts["leg" + side] = [f"Leg_{side}_Upper", f"Leg_{side}_Lower", f"Leg_{side}_Foot"]
    for v in body.data.vertices:
        p = body.matrix_world @ v.co
        scored = []
        for name in parts[tags_by_index[v.index]]:
            h, t = segs[name]
            d = t - h
            k = max(0.0, min(1.0, (p - h).dot(d) / max(d.length_squared, 1e-9)))
            scored.append(((h + d * k - p).length, name))
        scored.sort()
        top = scored[:2]
        ws = [1 / (dd * dd + 1e-4) ** 2 for dd, _ in top]
        tot = sum(ws)
        for (dd, name), w in zip(top, ws):
            grp = groups.get(name) or body.vertex_groups.new(name=name)
            groups[name] = grp
            grp.add([v.index], w / tot, "REPLACE")


def world_pose(arm, spec):
    """{bone: [(world axis, degrees), ...]} -> {bone: Euler XYZ in the bone's rest frame}."""
    out = {}
    for name, rots in spec.items():
        if name.startswith("__"):
            out[name] = rots
            continue
        q = Quaternion()
        for axis, deg in rots:
            q = Quaternion(Vector(axis), math.radians(deg)) @ q
        m = arm.data.bones[name].matrix_local.to_3x3()
        local = (m.inverted() @ q.to_matrix() @ m).to_quaternion()
        e = local.to_euler("XYZ")
        out[name] = (e.x, e.y, e.z)
    return out


X3, Y3, Z3 = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def bird_motion(arm, sp):
    L = sp["length"]
    clip = lambda name, frames, fn, markers=(): key_clip(arm, name, frames, lambda f: world_pose(arm, fn(f)), markers)

    def folded(extra=0.0):
        spec = {}
        for side, s in (("L", 1), ("R", -1)):
            # sweep the wing back along the body, then roll it so it hangs flat against the flank
            spec[f"Wing_{side}1"] = [(Z3, s * (86 + extra)), (Y3, s * 38), (X3, 8)]
            spec[f"Wing_{side}2"] = [(Z3, s * 4)]
            spec[f"Wing_{side}3"] = [(Z3, s * 3)]
            for k in range(1, 4):
                spec[f"Primary_{side}{k}"] = [(Z3, -s * (2 * k))]
        return spec

    def flap(ph, amp=55, sweep=0.0):
        spec = {}
        for side, s in (("L", 1), ("R", -1)):
            a = amp * math.sin(ph)
            spec[f"Wing_{side}1"] = [(Y3, s * a), (Z3, s * sweep)]
            spec[f"Wing_{side}2"] = [(Y3, s * 0.4 * amp * math.sin(ph - 0.6))]
            spec[f"Wing_{side}3"] = [(Y3, s * 0.3 * amp * math.sin(ph - 1.1))]
            for k in range(1, 4):
                spec[f"Primary_{side}{k}"] = [(Y3, s * 0.2 * amp * math.sin(ph - 1.4 - 0.2 * k))]
        return spec

    tucked = {f"Leg_{s}_Upper": [(X3, -70)] for s in "LR"}
    tucked.update({f"Leg_{s}_Foot": [(X3, -60)] for s in "LR"})

    def stand(f=0, n=1, breathe=0.0):
        spec = folded()
        spec["Spine1"] = [(X3, breathe * math.sin(2 * math.pi * f / n))]
        return spec

    clip("Idle", range(0, 121, 10), lambda f: {**stand(f, 120, 1.5), "Neck2": [(X3, 2 * math.sin(2 * math.pi * f / 120))]})
    clip("Idle_Look", range(0, 73, 6), lambda f: {**stand(), "Neck3": [(Z3, 40 * math.sin(math.pi * f / 72))],
                                                   "Head": [(Z3, 20 * math.sin(math.pi * f / 72))]})

    def peck(f):
        k = math.sin(math.pi * f / 30)
        return {**stand(), "Neck1": [(X3, -35 * k)], "Neck2": [(X3, -20 * k)], "Head": [(X3, -20 * k)]}
    clip("Peck", range(0, 31, 3), peck, [(15, "Hit")])
    clip("Graze", range(0, 31, 3), peck)

    def walk(f, n, stride=28):
        ph = 2 * math.pi * f / n
        spec = stand()
        spec["Leg_L_Upper"] = [(X3, stride * math.sin(ph))]
        spec["Leg_R_Upper"] = [(X3, -stride * math.sin(ph))]
        spec["Leg_L_Foot"] = [(X3, max(0, 25 * math.sin(ph + 1.2)))]
        spec["Leg_R_Foot"] = [(X3, max(0, -25 * math.sin(ph + 1.2)))]
        spec["Hips"] = [(Y3, 6 * math.sin(ph))]
        spec["Neck1"] = [(X3, 6 * math.sin(2 * ph))]
        spec["__root_loc"] = (0, 0, 0.015 * L * abs(math.sin(ph)))
        return spec
    clip("Walk", range(0, 37, 3), lambda f: walk(f, 36), [(0, "Step"), (18, "Step")])
    clip("Run", range(0, 19, 2), lambda f: {**walk(f, 18, 40), **{k: v for k, v in flap(2 * math.pi * f / 18, 20).items()}},
         [(0, "Step"), (9, "Step")])
    clip("Alert", range(0, 25, 4), lambda f: {**stand(), "Neck1": [(X3, 18 * min(1, f / 8))], "Head": [(X3, -10 * min(1, f / 8))]})
    clip("Flee_Start", range(0, 13, 2), lambda f: {**flap(math.pi / 2 * min(1, f / 6), 60), **tucked,
                                                  "__root_loc": (0, 0, 0.3 * L * (f / 12) ** 2)})

    def threat(f):
        k = math.sin(math.pi * min(1, f / 15) / 2)
        spec = flap(math.pi / 2, 50 * k, sweep=-20 * k)
        spec.update({"Neck1": [(X3, -25 * k)], "Head": [(X3, 15 * k)], "TailFan": [(X3, 20 * k)]})
        return spec
    clip("Threat", range(0, 31, 3), threat)

    def attack(f):  # 0.47 s wind-up, then a fast stab with the bill
        if f < 14:
            k = f / 14
            return {**stand(), "Neck1": [(X3, 25 * k)], "Neck2": [(X3, 15 * k)], "Head": [(X3, -10 * k)]}
        k = min(1, (f - 14) / 4)
        back = max(0.0, 1 - (f - 20) / 10) if f > 20 else 1
        return {**stand(), "Neck1": [(X3, (25 - 70 * k) * back)], "Neck2": [(X3, (15 - 25 * k) * back)],
                "Head": [(X3, (-10 - 15 * k) * back)]}
    clip("Attack", range(0, 31, 2), attack, [(18, "Hit")])
    clip("Hit", range(0, 13, 2), lambda f: {**stand(), "Spine1": [(Y3, 15 * math.sin(math.pi * f / 12))],
                                           "Neck1": [(X3, 20 * math.sin(math.pi * f / 12))]})

    def death(f):
        k = min(1, f / 30)
        spec = flap(math.pi / 2, 30 * k)
        spec["Root"] = [(Y3, 85 * k)]                 # falls onto its side and stays down
        spec["Neck1"] = [(X3, -30 * k)]
        spec.update({k2: [(X3, -40 * k)] for k2 in ("Leg_L_Upper", "Leg_R_Upper")})
        spec["__root_loc"] = (0, 0, -0.05 * L * k)
        return spec
    clip("Death", range(0, 49, 4), death)

    def fly(f, n=18):
        ph = 2 * math.pi * f / n
        spec = {**flap(ph, 55), **tucked}
        spec["Root"] = [(X3, -4 * math.cos(ph))]
        spec["__root_loc"] = (0, 0, 0.6 * L + 0.03 * L * math.cos(ph))
        return spec
    clip("Fly_Flap", range(0, 19, 2), fly, [(4, "WingBeat"), (13, "WingBeat")])
    clip("Fly_Glide", range(0, 61, 10), lambda f: {**flap(0.15 * math.sin(2 * math.pi * f / 60), 20), **tucked,
                                                   "Root": [(Y3, 6 * math.sin(2 * math.pi * f / 60))],
                                                   "__root_loc": (0, 0, 0.6 * L)})
    clip("TakeOff", range(0, 31, 2), lambda f: {**flap(2 * math.pi * f / 10, 60), **(tucked if f > 12 else {}),
                                               "__root_loc": (0, 0.2 * L * (f / 30), 0.6 * L * (f / 30) ** 1.5)}, [(5, "WingBeat"), (15, "WingBeat")])
    clip("Land", range(0, 25, 2), lambda f: {**flap(math.pi / 2, 50 * (1 - f / 24), sweep=-25), **(tucked if f < 12 else {}),
                                            "__root_loc": (0, 0, 0.6 * L * (1 - f / 24) ** 2)}, [(24, "Step")])


# --------------------------------------------------------------------------- crustaceans and shells ---
CRUSTS = {
    "zoo_lobster": dict(length=2.6, back=(34, 46, 84), belly=(206, 186, 128), spots=(222, 206, 150), claw=(40, 54, 96),
                        legs=(60, 84, 130), antenna=(176, 86, 46), joint=(196, 120, 70), plan="arthro",
                        scientific="Homarus gammarus (European lobster)"),
    "zoo_oyster": dict(length=1.2, outer=(176, 160, 146), purple=(112, 86, 112), inner=(236, 232, 226), flesh=(196, 186, 160),
                       plan="shell", scientific="Ostrea edulis (European flat oyster)"),
}


def tube(bm, uv, pts, radii, uvp, sides=6, tag=None, tags=None, cap=True, stable_side=False):
    """Tapered tube along a polyline; uv u fixed column, v along the tube."""
    rings = []
    n = len(pts)
    for i, (p, r) in enumerate(zip(pts, radii)):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        if stable_side:
            # Keep the left/right seam consistent across changed joint angles:
            # d.orthogonal() may otherwise switch axes between neighboring rings.
            side = Vector((1, 0, 0))
            projected = side - d * side.dot(d)
            a = projected.normalized() if projected.length_squared > 1e-8 else d.orthogonal().normalized()
        else:
            a = d.orthogonal().normalized()
        b = d.cross(a).normalized()
        ring = [bm.verts.new(p + (a * math.cos(k * 2 * math.pi / sides) + b * math.sin(k * 2 * math.pi / sides)) * r)
                for k in range(sides)]
        rings.append(ring)
        if tags is not None:
            for v in ring:
                tags[v] = tag
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            f.smooth = True
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)]):
                loop[uv].uv = (uvp[0] + uvp[1] * kk / sides, uvp[2] + uvp[3] * ii / (n - 1))
    if cap:
        c = bm.verts.new(Vector(pts[-1]) + (Vector(pts[-1]) - Vector(pts[-2])).normalized() * radii[-1] * 0.8)
        if tags is not None:
            tags[c] = tag
        for k in range(sides):
            f = bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], c))
            f.smooth = True
            for loop in f.loops:
                loop[uv].uv = (uvp[0] + uvp[1] * 0.5, uvp[2] + uvp[3])
    return rings


def lobster_texture(sp, res=1024):
    v, ua = np.mgrid[0:res, 0:res] / (res - 1)
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(11)
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    blot = smooth(rng.normal(0, 1, (res, res)), 8)
    u = np.clip(ua / 0.7, 0, 1)
    up = 0.5 - 0.5 * np.cos(u * 2 * np.pi)
    mix = np.clip((up - 0.3) / 0.2, 0, 1)[..., None]
    col = c("belly") * (1 - mix) + c("back") * mix
    spots = (rng.random((res, res)) > 0.985)
    spots = smooth(spots.astype(float), 1) > 0.15
    col = np.where((spots & (up > 0.4))[..., None], c("spots"), col)
    col = col * (1 + 0.08 * blot[..., None])
    seg = (v > 0.45) & (np.abs(((v - 0.45) / 0.075) % 1 - 0.0) < 0.06)        # abdomen segment seams
    height = 0.15 * fine - 1.0 * seg
    col = np.where(seg[..., None], col * 0.6, col)
    groove = (np.abs(v - 0.3) < 0.006) | ((v < 0.45) & (np.abs(side_of(u) - 0.42) < 0.005))
    height -= groove * 0.8
    col = np.where(groove[..., None], col * 0.7, col)
    height += 0.4 * ((rng.random((res, res)) > 0.97) & (v < 0.45))      # carapace tubercles
    for s_eye in (0.36, 0.64):
        d = np.hypot((u - s_eye) * 4, (v - 0.04) * 10)
        col = np.where((d < 0.06)[..., None], np.array([0.03, 0.03, 0.04]), col)
    claw = (ua >= 0.7) & (ua < 0.85)
    ccol = c("claw") * (1 + 0.1 * blot[..., None])
    tub = smooth((rng.random((res, res)) > 0.96).astype(float), 1) > 0.2
    ccol = np.where(tub[..., None], c("spots") * 0.9, ccol)
    tipm = np.clip((v - 0.85) / 0.1, 0, 1)[..., None]
    ccol = ccol * (1 - tipm) + c("joint") * tipm
    col = np.where(claw[..., None], ccol, col)
    height = np.where(claw, 0.6 * tub + 0.1 * fine, height)
    rest = ua >= 0.85
    lcol = np.where((v > 0.5)[..., None], c("antenna"), c("legs"))
    jnt = (np.abs((v * 3) % 1 - 0.5) < 0.04) & (v <= 0.5)
    lcol = np.where(jnt[..., None], c("joint"), lcol)
    col = np.where(rest[..., None], lcol, col)
    col = col * (1 + 0.03 * fine[..., None])
    return np.clip(col, 0, 1) ** 2.2, height


def side_of(u):
    return np.where(u < 0.5, u, 1 - u)


def build_lobster(sp):
    L = sp["length"]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tags = {}
    cz = 0.12 * L
    prof = [(0, .012), (.04, .04), (.1, .09), (.25, .125), (.42, .13), (.45, .11), (.6, .1), (.75, .088), (.88, .062), (.94, .045), (1, .025)]
    ring_n, st_n = 18, 40
    rings = []
    for i in range(st_n):
        t = i / (st_n - 1)
        y = (0.45 - t) * L
        r = float(np.interp(t, *zip(*prof))) * L
        if t > 0.45:  # segmented abdomen: slight dips between plates
            r *= 1 - 0.06 * (1 - abs(math.cos(math.pi * ((t - 0.45) / 0.075))))
        zc = cz + (0.02 * L if t < 0.1 else 0) - 0.03 * L * max(0, t - 0.8) / 0.2
        ring = []
        for k in range(ring_n):
            a = -math.pi / 2 + k / ring_n * 2 * math.pi
            ca, sa = math.cos(a), math.sin(a)
            x = r * 1.05 * ca
            z = r * (0.95 if sa > 0 else 0.55) * sa      # flat underside
            vtx = bm.verts.new((x, y, zc + z))
            tags[vtx] = "body"
            ring.append(vtx)
        rings.append(ring)
    for i in range(st_n - 1):
        for k in range(ring_n):
            k2 = (k + 1) % ring_n
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k2 if k2 else ring_n), (i + 1, k2 if k2 else ring_n), (i + 1, k)]):
                loop[uv].uv = (kk / ring_n * 0.7, ii / (st_n - 1))
            f.smooth = True
    for ring, rev in ((rings[0], True), (rings[-1], False)):
        cc = bm.verts.new(sum((v.co for v in ring), Vector()) / ring_n)
        tags[cc] = "body"
        for k in range(ring_n):
            a, b = ring[k], ring[(k + 1) % ring_n]
            f = bm.faces.new((cc, b, a) if rev else (cc, a, b))
            for loop in f.loops:
                loop[uv].uv = (0.35, 0.003 if rev else 0.997)

    def tagged(before, tag):
        for vv in bm.verts:
            if vv not in before:
                tags[vv] = tag
    # tail fan: telson and two uropods per side
    ty = (0.45 - 0.98) * L
    for ang, tag in ((0, "tail"), (-28, "tail"), (28, "tail"), (-55, "tail"), (55, "tail")):
        before = set(bm.verts)
        d = Vector((math.sin(math.radians(ang)), -math.cos(math.radians(ang)), 0))
        sdir = Vector((d.y * -1, d.x, 0)) if ang else Vector((1, 0, 0))
        foil(bm, uv, (0, ty, cz - 0.03 * L), d, sdir if ang else (1, 0, 0),
             [(0, -0.03 * L), (0.14 * L, -0.045 * L), (0.17 * L, 0), (0.14 * L, 0.045 * L), (0, 0.03 * L)], 0.008 * L, n=10,
             uvbox=(0.71, 0.84, 0.1, 0.3))
        tagged(before, tag)
    # walking legs: 4 pairs
    for i in range(4):
        t = 0.2 + i * 0.065
        y = (0.45 - t) * L
        for s, side in ((-1, "L"), (1, "R")):
            p0 = (s * 0.08 * L, y, cz - 0.03 * L)
            p1 = (s * 0.2 * L, y + 0.01 * L, cz + 0.05 * L)
            p2 = (s * 0.3 * L, y - 0.02 * L, cz - 0.04 * L)
            p3 = (s * 0.34 * L, y - 0.03 * L, 0.0)
            tube(bm, uv, [p0, p1, p2, p3], [0.016 * L, 0.013 * L, 0.009 * L, 0.004 * L], (0.86, 0.13, 0.0, 0.5), 6,
                 f"leg{i + 1}{side}", tags)
    # claws: arm, big crusher/cutter hand and movable finger
    for s, side in ((-1, "L"), (1, "R")):
        big = 1.15 if s < 0 else 1.0
        y0 = (0.45 - 0.14) * L
        arm_pts = [(s * 0.08 * L, y0, cz), (s * 0.2 * L, y0 + 0.08 * L, cz + 0.03 * L), (s * 0.24 * L, y0 + 0.2 * L, cz + 0.02 * L)]
        tube(bm, uv, arm_pts, [0.028 * L, 0.032 * L, 0.035 * L], (0.71, 0.13, 0.0, 0.4), 8, f"claw{side}", tags, cap=False)
        hb = Vector(arm_pts[-1])
        hand = [hb + Vector((s * 0.01 * L * k, 0.085 * L * k * big, 0)) for k in range(5)]
        hr = [0.04 * L * big, 0.07 * L * big, 0.075 * L * big, 0.06 * L * big, 0.03 * L * big]
        tube(bm, uv, hand, hr, (0.71, 0.13, 0.4, 0.45), 10, f"claw{side}", tags)
        f0 = hand[2] + Vector((s * 0.03 * L, 0, 0.02 * L))
        finger = [f0 + Vector((s * 0.005 * L * k, 0.07 * L * k * big, 0.005 * L * k)) for k in range(4)]
        tube(bm, uv, finger, [0.03 * L * big, 0.025 * L * big, 0.016 * L, 0.006 * L], (0.71, 0.13, 0.85, 0.15), 8,
             f"pincer{side}", tags)
    # antennae (long) and antennules (short)
    for s, side in ((-1, "L"), (1, "R")):
        base = Vector((s * 0.03 * L, 0.42 * L, cz + 0.03 * L))
        pts = [base + Vector((s * 0.05 * L * k, 0.15 * L * k, 0.04 * L * k * (1 - 0.15 * k))) for k in range(6)]
        tube(bm, uv, pts, [0.01 * L, 0.007 * L, 0.005 * L, 0.004 * L, 0.003 * L, 0.002 * L], (0.86, 0.13, 0.55, 0.45), 5,
             f"ant{side}", tags)
        pts2 = [base + Vector((s * 0.02 * L * k, 0.07 * L * k, 0.03 * L * k)) for k in range(3)]
        tube(bm, uv, pts2, [0.006 * L, 0.004 * L, 0.002 * L], (0.86, 0.13, 0.55, 0.45), 4, f"ant{side}", tags)
    return bm, uv, cz, tags


def build_lobster_rig(sp, cz):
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
    Y = lambda t: (0.45 - t) * L
    bone("Root", (0, 0, 0), (0, 0.05 * L, 0))
    bone("Thorax", (0, Y(0.42), cz), (0, Y(0.12), cz), "Root")
    bone("Head", (0, Y(0.12), cz), (0, Y(0.0), cz + 0.02 * L), "Thorax")
    bone("Abdomen1", (0, Y(0.45), cz), (0, Y(0.62), cz), "Thorax")
    bone("Abdomen2", (0, Y(0.62), cz), (0, Y(0.8), cz - 0.01 * L), "Abdomen1")
    bone("Abdomen3", (0, Y(0.8), cz - 0.01 * L), (0, Y(0.96), cz - 0.03 * L), "Abdomen2")
    bone("TailFan", (0, Y(0.96), cz - 0.03 * L), (0, Y(1.15), cz - 0.03 * L), "Abdomen3")
    for s, side in ((-1, "L"), (1, "R")):
        bone(f"Antenna_{side}", (s * 0.03 * L, 0.42 * L, cz + 0.03 * L), (s * 0.25 * L, 1.15 * L, cz + 0.15 * L), "Head")
        for i in range(4):
            t = 0.2 + i * 0.065
            y = (0.45 - t) * L
            p0 = (s * 0.08 * L, y, cz - 0.03 * L)
            p1 = (s * 0.2 * L, y + 0.01 * L, cz + 0.05 * L)
            p2 = (s * 0.3 * L, y - 0.02 * L, cz - 0.04 * L)
            p3 = (s * 0.34 * L, y - 0.03 * L, 0.0)
            bone(f"Leg{i + 1}_{side}_Upper", p0, p1, "Thorax")
            bone(f"Leg{i + 1}_{side}_Lower", p1, p2, f"Leg{i + 1}_{side}_Upper")
            bone(f"Leg{i + 1}_{side}_Tip", p2, p3, f"Leg{i + 1}_{side}_Lower")
        y0 = (0.45 - 0.14) * L
        bone(f"Claw_{side}", (s * 0.08 * L, y0, cz), (s * 0.24 * L, y0 + 0.2 * L, cz + 0.02 * L), "Thorax")
        bone(f"Hand_{side}", (s * 0.24 * L, y0 + 0.2 * L, cz + 0.02 * L), (s * 0.28 * L, y0 + 0.5 * L, cz + 0.02 * L), f"Claw_{side}")
        bone(f"Pincer_{side}", (s * 0.27 * L, y0 + 0.37 * L, cz + 0.04 * L), (s * 0.29 * L, y0 + 0.58 * L, cz + 0.05 * L), f"Hand_{side}")
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def part_weights(body, arm, tags_by_index, parts):
    groups = {}
    segs = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
    for v in body.data.vertices:
        p = body.matrix_world @ v.co
        scored = []
        for name in parts[tags_by_index[v.index]]:
            h, t = segs[name]
            d = t - h
            k = max(0.0, min(1.0, (p - h).dot(d) / max(d.length_squared, 1e-9)))
            scored.append(((h + d * k - p).length, name))
        scored.sort()
        top = scored[:2]
        ws = [1 / (dd * dd + 1e-4) ** 2 for dd, _ in top]
        tot = sum(ws)
        for (dd, name), w in zip(top, ws):
            grp = groups.get(name) or body.vertex_groups.new(name=name)
            groups[name] = grp
            grp.add([v.index], w / tot, "REPLACE")


def lobster_parts():
    parts = {"body": ["Thorax", "Head", "Abdomen1", "Abdomen2", "Abdomen3"], "tail": ["TailFan", "Abdomen3"]}
    for side in "LR":
        parts["ant" + side] = [f"Antenna_{side}", "Head"]
        parts["claw" + side] = [f"Claw_{side}", f"Hand_{side}"]
        parts["pincer" + side] = [f"Pincer_{side}"]
        for i in range(1, 5):
            parts[f"leg{i}{side}"] = [f"Leg{i}_{side}_Upper", f"Leg{i}_{side}_Lower", f"Leg{i}_{side}_Tip"]
    return parts


def lobster_motion(arm, sp):
    L = sp["length"]
    clip = lambda name, frames, fn, markers=(): key_clip(arm, name, frames, lambda f: world_pose(arm, fn(f)), markers)

    def ant(f, n, amp=10):
        return {f"Antenna_{s}": [(Z3, sg * amp * math.sin(2 * math.pi * f / n + (0 if s == "L" else 1.3))), (X3, 5 * math.sin(2 * math.pi * f / n))]
                for s, sg in (("L", 1), ("R", -1))}

    def claws(raise_=0.0, open_=0.0, spread=0.0):
        spec = {}
        for s, sg in (("L", 1), ("R", -1)):
            spec[f"Claw_{s}"] = [(X3, raise_), (Z3, sg * spread)]
            spec[f"Pincer_{s}"] = [(Z3, -sg * open_)]
        return spec

    def legs(f, n, amp=14):
        spec = {}
        for i in range(1, 5):
            for s, sg in (("L", 1), ("R", -1)):
                ph = 2 * math.pi * f / n + (math.pi if (i + (s == "R")) % 2 else 0)  # alternating tetrapod gait
                spec[f"Leg{i}_{s}_Upper"] = [(Z3, amp * math.sin(ph)), (Y3, sg * 10 * max(0, math.cos(ph)))]
        return spec
    clip("Idle", range(0, 121, 10), lambda f: {**ant(f, 120), **claws(3 * math.sin(2 * math.pi * f / 120), 4)})
    clip("Idle_Look", range(0, 73, 6), lambda f: {**ant(f, 72, 25), "Thorax": [(Z3, 12 * math.sin(math.pi * f / 72))]})
    clip("Sniff", range(0, 49, 4), lambda f: {**ant(f, 24, 30), "Head": [(X3, -6 * math.sin(math.pi * f / 48))]})
    clip("Graze", range(0, 49, 4), lambda f: {**ant(f, 48, 15), **claws(-8 * math.sin(math.pi * f / 48), 10)})
    clip("Walk", range(0, 37, 3), lambda f: {**legs(f, 36), **ant(f, 36), "__root_loc": (0, 0, 0.004 * L * abs(math.sin(4 * math.pi * f / 36)))},
         [(0, "Step"), (18, "Step")])
    clip("Run", range(0, 19, 2), lambda f: {**legs(f, 18, 20), **ant(f, 18)}, [(0, "Step"), (9, "Step")])
    clip("Alert", range(0, 25, 4), lambda f: {**claws(18 * min(1, f / 8), 10 * min(1, f / 8)), **ant(f, 24, 30)})

    def flee(f):  # tail flip: abdomen snaps under and the lobster shoots backwards
        k = math.sin(math.pi * min(1, f / 10))
        return {"Abdomen1": [(X3, -35 * k)], "Abdomen2": [(X3, -45 * k)], "Abdomen3": [(X3, -40 * k)], "TailFan": [(X3, -30 * k)],
                **claws(10 * k, 0, -15 * k), "__root_loc": (0, -0.5 * L * (f / 14), 0.1 * L * k)}
    clip("Flee_Start", range(0, 15, 2), flee, [(4, "Splash")])
    clip("Threat", range(0, 31, 3), lambda f: {**claws(30 * min(1, f / 10), 30 * min(1, f / 10), 20 * min(1, f / 10)), **ant(f, 15, 20)})

    def attack(f):  # 0.5 s wind-up with claws open, then the pinch
        if f < 15:
            k = f / 15
            return claws(25 * k, 35 * k, 25 * k)
        k = min(1, (f - 15) / 3)
        return claws(25 - 30 * k, 35 * (1 - k), 25 - 35 * k)
    clip("Attack", range(0, 31, 2), attack, [(18, "Hit")])
    clip("Hit", range(0, 13, 2), lambda f: {"Thorax": [(Y3, 12 * math.sin(math.pi * f / 12))], **claws(-10 * math.sin(math.pi * f / 12))})

    def death(f):
        k = min(1, f / 30)
        spec = {"Root": [(Y3, 175 * k)], "__root_loc": (0, 0, 0.22 * L * k)}       # flips on its back
        for i in range(1, 5):
            for s, sg in (("L", 1), ("R", -1)):
                spec[f"Leg{i}_{s}_Lower"] = [(Y3, -sg * 40 * k)]
        spec.update(claws(-20 * k, 20 * k))
        return spec
    clip("Death", range(0, 49, 4), death)


def oyster_texture(sp, res=1024):
    v, u = np.mgrid[0:res, 0:res] / (res - 1)
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(5)
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    blot = smooth(rng.normal(0, 1, (res, res)), 10)
    # u < 0.5 outer shell (u = angle, v = radius), 0.5..0.8 inner nacre, > 0.8 flesh
    growth = np.sin(v * 90 + blot * 4)
    outer = c("outer") * (1 + 0.15 * blot[..., None]) * (1 - 0.12 * (growth > 0.5)[..., None])
    outer = np.where((np.sin(u * 2 * np.pi * 14) > 0.7)[..., None] & (v > 0.3)[..., None], outer * 0.82 + c("purple") * 0.18, outer)
    inner = c("inner") * (1 + 0.04 * blot[..., None])
    inner = np.where((v > 0.9)[..., None], c("purple"), inner)
    flesh = c("flesh") * (1 + 0.1 * blot[..., None])
    frill = np.sin(u * 300) > 0.6
    flesh = np.where((frill & (v > 0.8))[..., None], flesh * 0.75, flesh)
    col = np.where((u < 0.5)[..., None], outer, np.where((u < 0.8)[..., None], inner, flesh))
    height = np.where(u < 0.5, 0.8 * (growth > 0.5) + 0.4 * blot, np.where(u < 0.8, 0.05 * fine, 0.4 * frill))
    return np.clip(col * (1 + 0.03 * fine[..., None]), 0, 1) ** 2.2, height


def build_oyster(sp):
    L = sp["length"]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tags = {}
    rad_n, ring_n = 36, 9
    hinge = Vector((0, -0.42 * L, 0.06 * L))

    def shell(lower):
        """Shell as a cupped disc grown from the hinge, outer and inner surfaces joined at a rim."""
        outer, inner = [], []
        for j in range(ring_n + 1):
            rr = j / ring_n
            ro, ri = [], []
            for k in range(rad_n):
                a = k / rad_n * 2 * math.pi
                # tear-drop outline: narrow at the hinge (back), broad at the front
                shape = 0.5 * L * (0.75 + 0.25 * math.sin(a)) * (1 + 0.06 * math.sin(7 * a))
                x = math.cos(a) * shape * rr
                y = math.sin(a) * shape * rr * 1.05 + (0.5 - 0.5 * rr) * 0.0
                ridge = 0.012 * L * (1 + math.sin(14 * a)) * rr       # radial plication
                depth = (0.16 if lower else 0.05) * L * (1 - rr * rr)
                z = (-depth - ridge if lower else depth + ridge) + 0.06 * L
                p = Vector((x, y, z))
                ro.append(bm.verts.new(p + Vector((0, 0, -0.012 * L if lower else 0.012 * L))))
                ri.append(bm.verts.new(p))
            outer.append(ro)
            inner.append(ri)
        tag = "lower" if lower else "upper"
        for ring in outer + inner:
            for vv in ring:
                tags[vv] = tag

        def grid(rings, ua, ub, flip):
            for j in range(ring_n):
                for k in range(rad_n):
                    k2 = (k + 1) % rad_n
                    q = (rings[j][k], rings[j][k2], rings[j + 1][k2], rings[j + 1][k])
                    if j == 0:
                        q = (rings[0][k], rings[1][k2], rings[1][k]) if not flip else (rings[0][k], rings[1][k], rings[1][k2])
                    elif flip:
                        q = q[::-1]
                    try:
                        f = bm.faces.new(q)
                    except ValueError:
                        continue
                    f.smooth = True
                    for loop in f.loops:
                        co = loop.vert.co
                        ang = (math.atan2(co.y, co.x) / (2 * math.pi)) % 1
                        loop[uv].uv = (ua + (ub - ua) * ang, min(0.99, (co.xy.length / (0.5 * L))))
        flip_o = not lower
        grid(outer, 0.0, 0.5, flip_o)
        grid(inner, 0.5, 0.8, not flip_o)
        for k in range(rad_n):  # rim
            k2 = (k + 1) % rad_n
            q = (outer[-1][k], outer[-1][k2], inner[-1][k2], inner[-1][k])
            f = bm.faces.new(q if lower else q[::-1])
            for loop in f.loops:
                loop[uv].uv = (0.65, 0.95)
    shell(True)
    shell(False)
    # flesh (mantle) resting in the lower cup
    before = set(bm.verts)
    rings = []
    for j in range(1, 4):
        rr = j / 4 * 0.8
        ring = []
        for k in range(rad_n):
            a = k / rad_n * 2 * math.pi
            shape = 0.5 * L * (0.75 + 0.25 * math.sin(a))
            ring.append(bm.verts.new((math.cos(a) * shape * rr, math.sin(a) * shape * rr * 1.05,
                                      0.06 * L - 0.16 * L * (1 - rr * rr) * 0.6 + 0.01 * L * math.sin(18 * a) * rr)))
        rings.append(ring)
    centre = bm.verts.new((0, 0, 0.06 * L - 0.16 * L * 0.6 + 0.02 * L))
    for k in range(rad_n):
        f = bm.faces.new((centre, rings[0][k], rings[0][(k + 1) % rad_n]))
        for loop in f.loops:
            loop[uv].uv = (0.9, 0.5)
    for j in range(2):
        for k in range(rad_n):
            k2 = (k + 1) % rad_n
            f = bm.faces.new((rings[j][k], rings[j + 1][k], rings[j + 1][k2], rings[j][k2]))
            f.smooth = True
            for loop in f.loops:
                ang = (math.atan2(loop.vert.co.y, loop.vert.co.x) / (2 * math.pi)) % 1
                loop[uv].uv = (0.8 + 0.2 * ang, 0.5 + 0.4 * (j + 1) / 3)
    for vv in bm.verts:
        if vv not in before:
            tags[vv] = "flesh"
    # the whole oyster sits on its cupped lower valve: lift it so the lowest point touches the floor
    lowest = min(vv.co.z for vv in bm.verts)
    for vv in bm.verts:
        vv.co.z -= lowest
    return bm, uv, 0.06 * L - lowest, tags


def build_oyster_rig(sp, cz):
    L = sp["length"]
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    hy = -0.38 * L
    for name, head, tail, parent in (("Root", (0, 0, 0), (0, 0.05 * L, 0), None),
                                     ("Shell_Lower", (0, hy, cz), (0, 0.4 * L, cz - 0.05 * L), "Root"),
                                     ("Hinge", (0, hy, cz), (0, hy, cz + 0.05 * L), "Shell_Lower"),
                                     ("Shell_Upper", (0, hy, cz), (0, 0.4 * L, cz + 0.03 * L), "Hinge"),
                                     ("Mantle", (0, -0.2 * L, cz - 0.03 * L), (0, 0.3 * L, cz - 0.03 * L), "Shell_Lower")):
        b = eb.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        if parent:
            b.parent = eb[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def oyster_motion(arm, sp):
    clip = lambda name, frames, fn, markers=(): key_clip(arm, name, frames, lambda f: world_pose(arm, fn(f)), markers)
    gape = lambda deg: {"Shell_Upper": [(X3, -deg)], "Mantle": [(Z3, 0.0)]}
    clip("Idle", range(0, 121, 10), lambda f: gape(10 + 3 * math.sin(2 * math.pi * f / 120)))
    clip("Idle_Look", range(0, 73, 6), lambda f: gape(6 + 6 * math.sin(math.pi * f / 72)))
    clip("Graze", range(0, 61, 6), lambda f: {**gape(10), "Mantle": [(X3, 4 * math.sin(2 * math.pi * f / 30))]})   # filter feeding
    clip("Alert", range(0, 13, 2), lambda f: gape(6 * (1 - min(1, f / 4))))
    clip("Threat", range(0, 25, 3), lambda f: gape(0.5 * math.sin(math.pi * f / 6) ** 2))
    clip("Attack", range(0, 25, 2), lambda f: gape(14 * min(1, f / 14) if f < 15 else 14 * max(0, 1 - (f - 15) / 2)), [(16, "Hit")])
    clip("Hit", range(0, 13, 2), lambda f: {"Shell_Lower": [(Y3, 6 * math.sin(math.pi * f / 12))], **gape(0)})
    clip("Death", range(0, 49, 4), lambda f: gape(28 * min(1, f / 40)))
    clip("Walk", range(0, 31, 3), lambda f: gape(6))     # sessile: shared code paths get a still loop
    clip("Run", range(0, 31, 3), lambda f: gape(6))
    clip("Flee_Start", range(0, 13, 2), lambda f: gape(6 * (1 - min(1, f / 3))))


# --------------------------------------------------------------------------- four-legged (QUAD) ---
QUADS = {
    "zoo_giant_panda": dict(length=5.6, height=2.7, leg=0.26, head=0.25, snout=0.07, ears=0.06, tail="stub", girth=0.21,
                            fur=(236, 232, 222), dark=(28, 26, 26), nose=(20, 20, 20), teeth=None, plan="quad",
                            scientific="Ailuropoda melanoleuca (giant panda)"),
    "zoo_beaver": dict(length=3.6, height=1.2, leg=0.12, head=0.2, snout=0.06, ears=0.025, tail="paddle", girth=0.16,
                       fur=(146, 102, 64), dark=(96, 66, 42), nose=(30, 24, 22), teeth=(222, 128, 40), plan="quad",
                       scientific="Castor fiber (Eurasian beaver)"),
}


def quad_texture(sp, res=1024):
    v, ua = np.mgrid[0:res, 0:res] / (res - 1)
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(sum(map(ord, sp["name"])))
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    blot = smooth(rng.normal(0, 1, (res, res)), 10)
    hair = smooth(rng.normal(0, 1, (res, res)), 1) * 0.5 + np.sin(v * 900 + fine * 3) * 0.5   # fur strands along v
    if sp.get("scaly"):   # 파충류: 털 대신 비늘
        hair = (np.hypot((ua * 90) % 1 - 0.5, (v * 70 + np.floor(ua * 90) * 0.5) % 1 - 0.5) < 0.36) * 1.0 - 0.5
    u = np.clip(ua / 0.5, 0, 1)
    up = 0.5 - 0.5 * np.cos(u * 2 * np.pi)
    side = np.where(u < 0.5, u, 1 - u)
    panda = sp["name"] == "zoo_giant_panda"
    # torso (u < 0.5, v 0 neck .. 1 rump)
    tcol = c("fur") * (1 + 0.06 * blot[..., None])
    if panda:   # black shoulder band from the front legs over the back
        band = (v > 0.12) & (v < 0.3 + 0.04 * np.sin(u * 12))
        tcol = np.where(band[..., None], c("dark"), tcol)
    else:
        tcol = tcol * (0.85 + 0.2 * up[..., None])     # beaver: darker back... lighter belly flipped below
        pale = c("belly") * (1 + 0.04 * blot[..., None]) if sp.get("belly") else tcol * 1.15
        tcol = np.where((up < 0.25)[..., None], pale, tcol)
        tcol = tcol * (1 - 0.14 * np.clip((up - 0.88) / 0.12, 0, 1))[..., None]   # [디테일] 등줄기 짙게
        if sp.get("shell"):          # 거북: 등딱지 비늘판(육각) + 이음선, 배는 배딱지 색
            hx = np.hypot((u * 8) % 1 - 0.5, (v * 5 + np.floor(u * 8) * 0.5) % 1 - 0.5)
            seam = hx > 0.46
            shellc = c("shell") * (1 + 0.15 * blot[..., None]) * (1 - 0.25 * hx[..., None])
            shellc = np.where(seam[..., None], c("shell") * 0.45, shellc)
            tcol = np.where((up > 0.3)[..., None], shellc, c("belly") if sp.get("belly") else tcol)
        if sp.get("fore"):           # 들소 갈기·순록 목 흰털: 앞몸 색
            k = np.clip((0.4 - v) / 0.15, 0, 1)[..., None]
            tcol = tcol * (1 - k) + c("fore") * (1 + 0.06 * blot[..., None]) * k
    # head (0.5 <= u < 0.75, v 0 snout .. 1 back of head)
    uh = (ua - 0.5) / 0.25
    sideh = np.where(uh < 0.5, uh, 1 - uh)
    hcol = c("fur") * (1 + 0.05 * blot[..., None])
    if panda:
        patch = np.hypot((v - 0.38) / 0.09, (sideh - 0.31) / 0.06) < 1
        hcol = np.where(patch[..., None], c("dark"), hcol)
    else:
        hcol = hcol * 0.92
    nose = (v < 0.07) & (np.abs(sideh - 0.5) < 0.18)
    hcol = np.where(nose[..., None], c("nose"), hcol)
    eye = np.hypot((v - 0.38) / 0.025, (sideh - 0.31) / 0.018) < 1
    hcol = np.where(eye[..., None], np.array([0.02, 0.02, 0.02]), hcol)
    hl = np.hypot((v - 0.375) / 0.008, (sideh - 0.305) / 0.006) < 1
    hcol = np.where(hl[..., None], np.array([0.9, 0.9, 0.9]), hcol)
    if sp.get("muzzle_c"):          # [디테일] 밝은 주둥이 끝(사슴·순록·낙타)
        mz = np.clip((0.16 - v) / 0.06, 0, 1)[..., None] * ((ua >= 0.5) & (ua < 0.75))[..., None]
        hcol = hcol * (1 - mz) + c("muzzle_c") * mz
    ring_ = (np.abs(np.hypot((v - 0.38) / 0.04, (sideh - 0.31) / 0.03) - 1.0) < 0.3) & ~eye
    hcol = np.where(ring_[..., None], hcol * 0.7, hcol)      # 눈테두리
    mouth = (np.abs(sideh - 0.08) < 0.006) & (v < 0.18)
    hcol = np.where(mouth[..., None], c("nose"), hcol)
    if sp.get("teeth"):
        tooth = (v < 0.05) & (sideh < 0.08)
        hcol = np.where(tooth[..., None], c("teeth"), hcol)
    # limbs, ears (0.75 .. 0.9): dark for the panda, fur for the beaver; feet pads darker
    lcol = np.where(np.full_like(v, panda, dtype=bool)[..., None], c("dark"), c("dark") * 1.1)
    lcol = np.where((v > 0.85)[..., None], c("nose") * 1.3, lcol)
    earz = (ua >= 0.75) & (ua < 0.84) & (v < 0.2)
    if not panda:                   # [디테일] 귀 바깥은 털색(여우처럼 검은 귀등은 ear_c)
        lcol = np.where(earz[..., None], c("ear_c") if sp.get("ear_c") else c("fur") * (1 + 0.05 * blot[..., None]), lcol)
    if sp.get("ear_in"):            # [디테일] 귓속 밝은 털
        inner = (ua >= 0.75) & (ua < 0.8) & (v < 0.2)
        lcol = np.where(inner[..., None], c("ear_in"), lcol)
    if not panda and sp.get("legs_c"):
        lcol = np.where((v <= 0.85)[..., None], c("legs_c") * (1 + 0.05 * blot[..., None]), lcol)
    if sp.get("horn"):
        horn = (ua >= 0.75) & (ua < 0.9) & (v >= 0.2) & (v < 0.25)
        lcol = np.where(horn[..., None], c("horn") * (1 + 0.08 * fine[..., None]), lcol)
    # tail (0.9 .. 1): panda white stub, beaver scaly paddle
    if sp.get("tail_tip"):
        tlcol_tip = (v > 0.8)
    if sp["tail"] == "paddle":
        scale = (np.abs(((v * 40) % 1) - 0.5) < 0.06) | (np.abs((((ua - 0.9) * 400 + np.floor(v * 40) * 0.5) % 1) - 0.5) < 0.06)
        tlcol = np.where(scale[..., None], np.array([0.12, 0.11, 0.11]), np.array([0.2, 0.18, 0.17]))
    else:
        tlcol = c("fur") * np.ones_like(v)[..., None]
        if sp.get("tail_tip"):
            tlcol = np.where(tlcol_tip[..., None], c("tail_tip"), tlcol)
    col = np.where((ua < 0.5)[..., None], tcol, np.where((ua < 0.75)[..., None], hcol, np.where((ua < 0.9)[..., None], lcol, tlcol)))
    # [포식동물 무늬] 줄무늬(호랑이)·꽃무늬(재규어·표범·구름표범)·반점(하이에나·서벌·오셀롯) — 몸통·머리·다리·꼬리 공통 좌표에 그린다
    pat = sp.get("coat")
    if pat:
        ink = c("dark")
        bodyish = ua < 0.9
        if pat == "stripes":
            wave = np.sin(v * 2 * np.pi * sp.get("coat_n", 14) + 2.2 * np.sin(ua * 40) + 3 * blot)
            mark = (wave > 0.72 - 0.25 * (1 - up)) & bodyish & (up > 0.2)
        elif pat in ("rosettes", "clouds"):
            n = sp.get("coat_n", 18)
            jit = smooth(rng.normal(0, 1, (res, res)), 4) * 0.12
            gu, gv = ua * n * 1.6 + jit, v * n + np.floor(ua * n * 1.6) * 0.5 + jit
            d = np.hypot((gu % 1) - 0.5, (gv % 1) - 0.5)
            mark = ((d > (0.24 if pat == "rosettes" else 0.18)) & (d < (0.34 if pat == "rosettes" else 0.42))) & bodyish
        else:   # spots
            n = sp.get("coat_n", 20)
            jit = smooth(rng.normal(0, 1, (res, res)), 4) * 0.15
            d = np.hypot(((ua * n * 1.6 + jit) % 1) - 0.5, ((v * n + np.floor(ua * n * 1.6) * 0.5 + jit) % 1) - 0.5)
            mark = (d < 0.2 + 0.05 * blot) & bodyish & (up > 0.15)
        if pat == "rosettes":
            hcolmask = ((d < 0.24) & bodyish)[..., None]
            col = np.where(hcolmask, col * 0.84, col)
        col = np.where(mark[..., None], ink, col)
    if sp.get("ear_tufts"):     # 스라소니·카라칼: 검은 귀끝 털
        tuft = (ua >= 0.75) & (ua < 0.84) & (v < 0.04)
        col = np.where(tuft[..., None], c("dark"), col)
    furry = (ua < 0.9) & ~nose & ~eye
    col = np.where(furry[..., None], col * (1 + 0.07 * hair[..., None]), col)
    height = np.where(furry, 0.45 * hair, 0.1 * fine)
    if sp["tail"] == "paddle":
        height = np.where(ua >= 0.9, 0.8 * scale, height)
    return np.clip(col, 0, 1) ** 2.2, height


def loft(bm, uv, tags, tag, stations, ring_n, uvbox, cap=(True, True)):
    """stations: list of (centre Vector, rx, rz); rings around Y-ish axis. uvbox = (u0, u1, v0, v1)."""
    rings = []
    for (cen, rx, rz) in stations:
        ring = []
        for k in range(ring_n):
            a = -math.pi / 2 + k / ring_n * 2 * math.pi
            vv = bm.verts.new(cen + Vector((rx * math.cos(a), 0, rz * math.sin(a))))
            tags[vv] = tag
            ring.append(vv)
        rings.append(ring)
    n = len(rings)
    u0, u1, v0, v1 = uvbox
    for i in range(n - 1):
        for k in range(ring_n):
            k2 = (k + 1) % ring_n
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            f.smooth = True
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)]):
                loop[uv].uv = (u0 + (u1 - u0) * kk / ring_n, v0 + (v1 - v0) * ii / (n - 1))
    for idx, rev, on in ((0, True, cap[0]), (n - 1, False, cap[1])):
        if not on:
            continue
        ring = rings[idx]
        cc = bm.verts.new(sum((x.co for x in ring), Vector()) / ring_n)
        tags[cc] = tag
        for k in range(ring_n):
            a, b = ring[k], ring[(k + 1) % ring_n]
            f = bm.faces.new((cc, b, a) if rev else (cc, a, b))
            f.smooth = True
            for loop in f.loops:
                loop[uv].uv = ((u0 + u1) / 2, v0 if rev else v1)
    return rings


def quad_points(sp):
    L, H = sp["length"], sp["height"]
    leg = sp["leg"] * L
    sh_z = leg + sp["girth"] * L * 0.9          # spine height
    return dict(L=L, leg=leg, z=sh_z, neck_y=0.28 * L, rump_y=-0.36 * L, fx=0.11 * L, bx=0.12 * L,
                front_y=0.2 * L, back_y=-0.26 * L)


def foot_length(sp, front):
    L = sp["length"]
    if sp.get("hoof"):                       # 발굽: 짧고 뭉툭
        return 0.035 * L
    return 0.08 * L * (1.6 if (sp["name"] == "zoo_beaver" and not front) else 1)


def build_quad(sp):
    P = quad_points(sp)
    L, z = P["L"], P["z"]
    g = sp["girth"] * L
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tags = {}
    # torso: neck base (front) to rump (back); rounded rump, shoulder hump (panda) or pear shape (beaver)
    beaver = sp["name"] == "zoo_beaver"
    wolf = sp["name"] == "pred_grey_wolf"
    st = []
    n_st = 22   # [디테일] 몸통 고리 18→22
    for i in range(n_st):
        t = i / (n_st - 1)
        y = P["neck_y"] + (P["rump_y"] - P["neck_y"]) * t
        end = max(0.0, (t - 0.8) / 0.2)
        roundoff = math.sqrt(max(0.0, 1 - end * end)) if t < 0.999 else 0.15
        front = 0.72 + 0.28 * min(1.0, t / 0.25) ** 0.6
        if beaver:
            w = (0.7 + 0.45 * t) * front * roundoff
            h = (0.75 + 0.35 * t) * front * roundoff
        else:
            hump = sp.get("shoulder", 0.12) * math.exp(-((t - 0.22) / 0.12) ** 2)
            hump += sp.get("hump", 0.0) * math.exp(-((t - 0.48) / 0.14) ** 2)      # 낙타 혹
            w = (1.0 + 0.08 * math.sin(math.pi * t)) * front * roundoff * sp.get("wide", 1.0)
            h = (0.95 + hump + 0.1 * math.sin(math.pi * t)) * front * roundoff
            if sp.get("shell"):      # 등딱지: 납작한 돔(가장자리까지 둥글게)
                w *= 1.0 + 0.1 * math.sin(math.pi * t)
                h *= 0.78
        sag = -0.08 * g * math.sin(math.pi * t)          # belly sags between the legs
        center_z = z - 0.05 * g * t + sag * 0.3
        if wolf:
            chest = math.exp(-((t - .24) / .22) ** 2)
            waist = math.exp(-((t - .67) / .18) ** 2)
            w *= .90 + .13 * chest - .24 * waist
            h *= .92 + .20 * chest - .26 * waist
            center_z += g * (.11 * waist - .06 * chest)
        st.append((Vector((0, y, center_z)), max(g * w, 0.02 * L), max(g * h, 0.02 * L)))
    loft(bm, uv, tags, "body", st, 22, (0.0, 0.5, 0.0, 1.0))
    # head: rounded skull with a short muzzle
    hl = sp["head"] * L
    hz = z + 0.35 * g + sp.get("neck_up", 0.0) * L
    hy0 = P["neck_y"] + 0.15 * hl + 0.5 * sp.get("neck_up", 0.0) * L
    st = []
    for i in range(12):
        t = i / 11
        y = hy0 + hl * (1 - t)
        snout = sp["snout"] * L
        skull = hl * (0.5 if not beaver else 0.42)
        m = sp.get("muzzle", 0.0)       # 돼지·사슴·여우: 앞쪽 m 구간은 주둥이 굵기 유지(긴 주둥이)
        tt = max(0.0, (t - m) / (1 - m)) if m else t
        r = snout * 0.55 + (skull - snout * 0.55) * min(1, tt / 0.5) ** 0.7
        if t > 0.8:
            r *= math.sqrt(max(0.05, 1 - ((t - 0.8) / 0.2) ** 2))
        rise = 0.12 * hl * min(1, t / 0.45)
        st.append((Vector((0, y, hz + rise)), r * (1.1 if not beaver else 1.0), r * (0.98 if t > 0.35 else 0.78)))
    if wolf:
        # Nose, tapered rostrum, stop, brow, cheek and occiput in UV order.
        profiles = (.12, .17, .21, .25, .35, .43, .46, .46, .42, .35, .23, .10)
        heights = (.085, .105, .12, .14, .20, .29, .38, .41, .38, .32, .23, .10)
        rise = (-.09, -.07, -.055, -.04, .015, .075, .11, .12, .11, .09, .06, .045)
        st = [(Vector((0, hy0 + hl * (1 - i / 11), hz + rise[i] * hl)),
               profiles[i] * hl, heights[i] * hl) for i in range(12)]
    loft(bm, uv, tags, "head", st, 16, (0.5, 0.75, 0.0, 1.0))
    # neck bridge between torso and head
    nb0, nb1 = Vector((0, P["neck_y"] - 0.02 * L, z)), Vector((0, hy0 + 0.05 * hl, hz + 0.05 * hl))
    nr = sp.get("neck_r", 0.38)
    if wolf:
        nb0 = Vector((0, P["neck_y"] - .105 * L, z + .03 * g))
        nb1 = Vector((0, hy0 + .41 * hl, hz + .055 * hl))
        nr = .31
    loft(bm, uv, tags, "neck", [(nb0, g * 0.7, g * 0.7), (nb0.lerp(nb1, 0.5), (g * 0.7 + hl * nr) * 0.45, (g * 0.7 + hl * nr) * 0.5),
                                (nb1, hl * nr, hl * nr)],
         12, (0.0, 0.5, 0.0, 0.08), cap=(wolf, wolf))
    # ears: rounded discs facing forward
    for s, side in ((-1, "L"), (1, "R")):
        er = sp["ears"] * L
        skull = hl * (0.5 if not beaver else 0.42)
        base = Vector((s * skull * 0.62, hy0 + 0.22 * hl, hz + 0.12 * hl + skull * 0.78))
        if wolf:
            base = Vector((s * hl * .24, hy0 + hl * .37, hz + hl * .37))
            tube(bm, uv, [base, base + Vector((s * er * .15, 0, er * .48)),
                           base + Vector((s * er * .24, -er * .18, er * 1.22))],
                 [er * .56, er * .46, er * .07], (0.76, 0.08, 0.0, 0.19), 8, "ear" + side, tags)
            continue
        tall = 1.9 if sp.get("ear_pointed") else 1.0     # 여우·사슴: 세운 긴 귀
        base = base + Vector((0, 0, er * (tall - 1) * 0.6))
        loft(bm, uv, tags, "ear" + side, [(base + Vector((0, 0.012 * L, 0)), er * 0.75, er * 0.7 * tall),
                                          (base, er, er * 0.95 * tall), (base - Vector((0, 0.015 * L, 0)), er * 0.8, er * 0.75 * tall)],
             10, (0.76, 0.84, 0.0, 0.2))
    # [디테일] 눈: 머리 표면에 살짝 튀어나온 안구(텍스처 눈 위치와 같은 자리, 같은 검은 uv)
    m_ = sp.get("muzzle", 0.0)
    te = 0.38
    tt_ = max(0.0, (te - m_) / (1 - m_)) if m_ else te
    skull_e = hl * (0.5 if not beaver else 0.42)
    r_e = sp["snout"] * L * 0.55 + (skull_e - sp["snout"] * L * 0.55) * min(1, tt_ / 0.5) ** 0.7
    ye = hy0 + hl * (1 - te)
    ze = hz + 0.12 * hl * min(1, te / 0.45)
    er_ = max(0.012 * L, r_e * 0.14) * sp.get("eye_size", 1.0)
    for s in (-1, 1):
        ang = math.radians(28)
        if wolf:
            a = te * 11 - 4
            width = hl * (profiles[4] * (1-a) + profiles[5] * a)
            height = hl * (heights[4] * (1-a) + heights[5] * a)
            eye_z = hz + hl * (rise[4] * (1-a) + rise[5] * a)
            cen = Vector((s * width * math.cos(ang), ye, eye_z + height * math.sin(ang)))
        else:
            cen = Vector((s * r_e * 1.05 * math.cos(ang), ye, ze + r_e * 0.95 * math.sin(ang)))
        tube(bm, uv, [cen - Vector((s * er_ * 0.5, 0, 0)), cen, cen + Vector((s * er_ * 0.35, 0, 0))], [er_ * 0.7, er_, er_ * 0.6],
             (0.5 + 0.25 * 0.31 - 0.002, 0.004, 0.378, 0.004), 8, "head", tags)
    HORN_UV = (0.76, 0.13, 0.2, 0.05)
    skull_r = hl * (0.5 if not beaver else 0.42)
    crown = Vector((0, hy0 + 0.3 * hl, hz + 0.12 * hl + skull_r * 0.85))
    if sp.get("antlers"):            # 사슴·순록: 갈래 뿔
        A = sp["antlers"] * L
        for s in (-1, 1):
            b0 = crown + Vector((s * skull_r * 0.35, 0, 0))
            beam = [b0, b0 + Vector((s * 0.25 * A, -0.1 * A, 0.35 * A)), b0 + Vector((s * 0.5 * A, -0.25 * A, 0.7 * A)),
                    b0 + Vector((s * 0.6 * A, -0.15 * A, 1.0 * A))]
            tube(bm, uv, beam, [0.05 * A, 0.04 * A, 0.032 * A, 0.018 * A], HORN_UV, 6, "head", tags)
            for k, f in enumerate((0.25, 0.55, 0.8)):
                base = beam[0].lerp(beam[-1], f) + Vector((0, 0, 0.1 * A * f))
                tube(bm, uv, [base, base + Vector((s * 0.05 * A, 0.22 * A, 0.18 * A + 0.05 * A * k))],
                     [0.025 * A, 0.012 * A], HORN_UV, 5, "head", tags)
            if sp.get("brow"):       # 순록: 이마 앞으로 내민 눈썹가지
                tube(bm, uv, [beam[0], beam[0] + Vector((s * 0.05 * A, 0.3 * A, 0.12 * A))], [0.03 * A, 0.012 * A], HORN_UV, 5, "head", tags)
    if sp.get("horns"):              # 들소: 짧게 휘어 오른 뿔
        Hn = sp["horns"] * L
        for s in (-1, 1):
            b0 = crown + Vector((s * skull_r * 0.6, 0.05 * hl, -0.1 * skull_r))
            tube(bm, uv, [b0, b0 + Vector((s * 0.5 * Hn, 0, 0.1 * Hn)), b0 + Vector((s * 0.8 * Hn, 0.1 * Hn, 0.6 * Hn))],
                 [0.18 * Hn, 0.12 * Hn, 0.03 * Hn], HORN_UV, 7, "head", tags)
    if sp.get("tusks"):              # 멧돼지·바다코끼리: 엄니
        Tk = sp["tusks"] * L
        for s in (-1, 1):
            b0 = Vector((s * 0.035 * L, hy0 + hl * 0.88, hz - 0.08 * hl))
            path = ([b0, b0 + Vector((s * 0.1 * Tk, 0.2 * Tk, -0.6 * Tk)), b0 + Vector((s * 0.05 * Tk, 0.35 * Tk, -1.0 * Tk))]
                    if sp.get("tusk_down") else
                    [b0, b0 + Vector((s * 0.2 * Tk, 0.5 * Tk, 0.25 * Tk)), b0 + Vector((s * 0.3 * Tk, 0.6 * Tk, 0.8 * Tk))])
            tube(bm, uv, path, [0.12 * Tk, 0.08 * Tk, 0.02 * Tk], (0.501, 0.01, 0.0, 0.04), 6, "head", tags)
    # legs: upper, lower, foot
    for front, ly, lx in ((True, P["front_y"], P["fx"]), (False, P["back_y"], P["bx"])):
        for s, side in ((-1, "L"), (1, "R")):
            tag = ("front" if front else "back") + side
            top = Vector((s * lx, ly, z - 0.2 * g))
            knee = Vector((s * lx * 1.05, ly + (0.0 if front else -0.03 * L), P["leg"] * 0.5))
            ankle = Vector((s * lx * 1.05, ly + 0.01 * L, 0.06 * P["leg"] + 0.02 * L))
            rl = g * sp.get("limb", 0.5 if sp["name"] == "zoo_giant_panda" else 0.36)
            mid = top.lerp(knee, 0.5)
            sl = sp.get("slender", 1.0)          # 사슴·낙타: 무릎 아래가 가는 다리
            thigh = 1.0 if sp["name"] in ("zoo_giant_panda", "zoo_beaver") else 1.3   # [디테일] 허벅지·어깨 근육
            upper = [Vector((s * lx * 0.55, ly, z + 0.05 * g)), top, top.lerp(knee, 0.3),   # 첫 고리는 몸통 안(열린 단면 숨김) mid, top.lerp(knee, 0.75), knee,
                     knee.lerp(ankle, 0.5), ankle]
            radii = [rl * 0.9 * thigh, rl * thigh, rl * 0.98 * thigh, rl * 0.85, rl * 0.74, rl * 0.68 * sl ** 0.5,
                     rl * 0.58 * sl, rl * 0.55 * sl]
            if wolf:
                root = Vector((s * lx * .28, ly + (.025 if not front else 0) * L, z + .015 * g))
                upper = [root, top, top.lerp(knee, .42), knee, knee.lerp(ankle, .50), ankle]
                radii = [rl * 1.17, rl * (1.42 if front else 1.63), rl * 1.04,
                         rl * .61, rl * .43, rl * .42]
            tube(bm, uv, upper, radii, (0.76, 0.13, 0.25, 0.55), 10, tag, tags, cap=wolf, stable_side=wolf)
            foot_len = foot_length(sp, front)
            tube(bm, uv, [ankle, Vector((s * lx * 1.05, ly + foot_len * 0.45, 0.03 * L)),
                          Vector((s * lx * 1.05, ly + foot_len, 0.02 * L))],
                 [rl * 0.6 * sl, rl * (0.7 if sp.get("hoof") else 0.62) * sl, rl * (0.55 if sp.get("hoof") else 0.45) * sl],
                 (0.76, 0.13, 0.85, 0.15), 10, tag, tags)
    # tail
    ty = P["rump_y"] - 0.02 * L
    if sp["tail"] == "paddle":   # flat scaly beaver tail
        st = [(Vector((0, ty - 0.02 * L - 0.3 * L * t, z * 0.5 - 0.05 * L * t)), 0.03 * L + 0.07 * L * math.sin(math.pi * min(1, t * 1.1)) ** 0.7,
               0.02 * L) for t in (i / 7 for i in range(8))]
        loft(bm, uv, tags, "tail", st, 10, (0.9, 1.0, 0.0, 1.0))
    elif wolf:
        st = [(Vector((0, ty + .045 * L * (1 - t) ** 3 - .27 * L * t, z - L * (.17 * t + .08 * t * t))),
               (.021 + .034 * math.sin(math.pi * t) ** .8) * L * (1 - .72 * t ** 3),
               (.025 + .029 * math.sin(math.pi * t) ** .8) * L * (1 - .74 * t ** 3))
              for t in (i / 8 for i in range(9))]
        loft(bm, uv, tags, "tail", st, 10, (0.9, 1.0, 0.0, 1.0))
    elif sp["tail"] == "brush":      # 여우·담비: 길고 풍성한 꼬리
        st = [(Vector((0, ty - 0.32 * L * t, z - 0.25 * L * t + 0.05 * L * t * t)),
               0.03 * L + 0.05 * L * math.sin(math.pi * min(1, t * 1.05)) ** 0.6, 0.03 * L + 0.05 * L * math.sin(math.pi * min(1, t * 1.05)) ** 0.6)
              for t in (i / 7 for i in range(8))]
        loft(bm, uv, tags, "tail", st, 10, (0.9, 1.0, 0.0, 1.0))
    elif sp["tail"] == "cat":        # 고양이과·늑대: 긴 꼬리(끝이 살짝 들림)
        st = [(Vector((0, ty - 0.5 * L * t, z - 0.3 * L * t + 0.12 * L * t * t)), 0.03 * L * (1 - 0.35 * t) * sp.get("tail_w", 1.0),
               0.03 * L * (1 - 0.35 * t) * sp.get("tail_w", 1.0)) for t in (i / 9 for i in range(10))]
        loft(bm, uv, tags, "tail", st, 8, (0.9, 1.0, 0.0, 1.0))
    elif sp["tail"] == "lizard":     # 이구아나·카멜레온: 길게 가늘어지는 꼬리(카멜레온은 끝이 말림)
        curl = sp.get("curl", 0.0)
        st = []
        for i in range(10):
            t = i / 9
            ang = curl * max(0.0, (t - 0.5) / 0.5) * 4.0
            st.append((Vector((0, ty - 0.55 * L * t + curl * 0.1 * L * math.sin(ang), z - 0.15 * L * t - curl * 0.1 * L * (1 - math.cos(ang)))),
                       0.045 * L * (1 - 0.9 * t), 0.04 * L * (1 - 0.9 * t)))
        loft(bm, uv, tags, "tail", st, 8, (0.9, 1.0, 0.0, 1.0))
    elif sp["tail"] == "tuft":       # 낙타·들소: 가는 꼬리 끝 술
        st = [(Vector((0, ty - 0.03 * L * t, z - 0.28 * L * t)), 0.015 * L * (1 + 1.3 * max(0, t - 0.75) / 0.25), 0.015 * L * (1 + 1.3 * max(0, t - 0.75) / 0.25))
              for t in (0, 0.3, 0.6, 0.8, 1.0)]
        loft(bm, uv, tags, "tail", st, 8, (0.9, 1.0, 0.0, 1.0))
    else:
        st = [(Vector((0, ty - 0.06 * L * t, z + 0.02 * L - 0.04 * L * t)), 0.04 * L * (1 - 0.6 * t), 0.035 * L * (1 - 0.6 * t))
              for t in (0, 0.5, 1.0)]
        loft(bm, uv, tags, "tail", st, 8, (0.9, 1.0, 0.0, 1.0))
    return bm, uv, z, tags


def build_quad_rig(sp, cz):
    P = quad_points(sp)
    L, z = P["L"], P["z"]
    g = sp["girth"] * L
    hl = sp["head"] * L
    hz = z + 0.35 * g + sp.get("neck_up", 0.0) * L
    hy0 = P["neck_y"] + 0.15 * hl + 0.5 * sp.get("neck_up", 0.0) * L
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
    ys = [P["rump_y"] + 0.05 * L, -0.15 * L, 0.0, 0.14 * L, P["neck_y"]]
    bone("Root", (0, 0, 0), (0, 0.05 * L, 0))
    bone("Hips", (0, ys[0], z), (0, ys[1], z), "Root")
    bone("Spine1", (0, ys[1], z), (0, ys[2], z), "Hips")
    bone("Spine2", (0, ys[2], z), (0, ys[3], z), "Spine1")
    bone("Spine3", (0, ys[3], z), (0, ys[4], z), "Spine2")
    bone("Neck1", (0, ys[4], z), (0, hy0 - 0.05 * hl, (z + hz) / 2 + 0.05 * hl), "Spine3")
    bone("Neck2", (0, hy0 - 0.05 * hl, (z + hz) / 2 + 0.05 * hl), (0, hy0 + 0.2 * hl, hz + 0.1 * hl), "Neck1")
    bone("Head", (0, hy0 + 0.2 * hl, hz + 0.1 * hl), (0, hy0 + hl, hz), "Neck2")
    bone("Jaw", (0, hy0 + 0.35 * hl, hz - 0.15 * hl), (0, hy0 + 0.9 * hl, hz - 0.12 * hl), "Head")
    for s, side in ((-1, "L"), (1, "R")):
        skull = hl * (0.5 if sp["name"] != "zoo_beaver" else 0.42)
        base = (s * skull * 0.62, hy0 + 0.22 * hl, hz + 0.12 * hl + skull * 0.78)
        bone(f"Ear_{side}", base, (base[0] + s * 0.02 * L, base[1], base[2] + sp["ears"] * L * 1.3), "Head")
    ty = P["rump_y"] - 0.02 * L
    tl = {"paddle": 0.32 * L, "brush": 0.4 * L, "tuft": 0.28 * L, "lizard": 0.55 * L, "cat": 0.5 * L}.get(sp["tail"], 0.08 * L)
    tz0 = z * 0.5 if sp["tail"] == "paddle" else z + 0.02 * L
    for k in range(4):
        a = Vector((0, ty - tl * k / 4, tz0 - 0.04 * L * k / 4))
        b2 = Vector((0, ty - tl * (k + 1) / 4, tz0 - 0.04 * L * (k + 1) / 4))
        bone(f"Tail{k + 1}", a, b2, "Hips" if k == 0 else f"Tail{k}")
    for front, ly, lx in ((True, P["front_y"], P["fx"]), (False, P["back_y"], P["bx"])):
        nm = "FrontLeg" if front else "BackLeg"
        for s, side in ((-1, "L"), (1, "R")):
            top = Vector((s * lx, ly, z - 0.2 * g))
            knee = Vector((s * lx * 1.05, ly + (0.0 if front else -0.03 * L), P["leg"] * 0.5))
            ankle = Vector((s * lx * 1.05, ly + 0.01 * L, 0.06 * P["leg"] + 0.02 * L))
            foot_len = foot_length(sp, front)
            toe = Vector((s * lx * 1.05, ly + foot_len * 0.5, 0.025 * L))
            tip = Vector((s * lx * 1.05, ly + foot_len, 0.015 * L))
            bone(f"{nm}_{side}_Upper", top, knee, "Spine3" if front else "Hips")
            bone(f"{nm}_{side}_Lower", knee, ankle, f"{nm}_{side}_Upper")
            bone(f"{nm}_{side}_Foot", ankle, toe, f"{nm}_{side}_Lower")
            bone(f"{nm}_{side}_Toe", toe, tip, f"{nm}_{side}_Foot")
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def quad_parts():
    parts = {"body": ["Hips", "Spine1", "Spine2", "Spine3"], "neck": ["Spine3", "Neck1", "Neck2"],
             "head": ["Head", "Jaw", "Neck2"], "tail": ["Tail1", "Tail2", "Tail3", "Tail4"]}
    for side in "LR":
        parts["ear" + side] = [f"Ear_{side}"]
        parts["front" + side] = [f"FrontLeg_{side}_Upper", f"FrontLeg_{side}_Lower", f"FrontLeg_{side}_Foot", f"FrontLeg_{side}_Toe"]
        parts["back" + side] = [f"BackLeg_{side}_Upper", f"BackLeg_{side}_Lower", f"BackLeg_{side}_Foot", f"BackLeg_{side}_Toe"]
    return parts


def quad_motion(arm, sp):
    L = sp["length"]
    beaver = sp["name"] == "zoo_beaver"
    clip = lambda name, frames, fn, markers=(): key_clip(arm, name, frames, lambda f: world_pose(arm, fn(f)), markers)

    def gait(f, n, amp=24, bob=0.01):
        ph = 2 * math.pi * f / n
        spec = {}
        for nm, off in (("FrontLeg_L", 0), ("BackLeg_R", 0.05), ("FrontLeg_R", math.pi), ("BackLeg_L", math.pi + 0.05)):
            spec[f"{nm}_Upper"] = [(X3, amp * math.sin(ph + off))]
            spec[f"{nm}_Lower"] = [(X3, -max(0.0, amp * 0.8 * math.sin(ph + off + 1.2)))]
            spec[f"{nm}_Foot"] = [(X3, max(0.0, amp * 0.6 * math.sin(ph + off + 2.0)))]
        spec["Spine2"] = [(Z3, 3 * math.sin(ph))]
        spec["Neck1"] = [(X3, 3 * math.sin(2 * ph))]
        spec["Tail1"] = [(Z3, 8 * math.sin(ph))]
        spec["__root_loc"] = (0, 0, bob * L * abs(math.sin(ph)))
        return spec
    clip("Idle", range(0, 121, 10), lambda f: {"Spine2": [(X3, 1.5 * math.sin(2 * math.pi * f / 120))],
                                               "Ear_L": [(Y3, 6 * max(0, math.sin(2 * math.pi * f / 40)) ** 8)],
                                               "Tail1": [(Z3, 4 * math.sin(2 * math.pi * f / 120))]})
    clip("Idle_Look", range(0, 73, 6), lambda f: {"Neck1": [(Z3, 25 * math.sin(math.pi * f / 72))], "Head": [(Z3, 15 * math.sin(math.pi * f / 72))]})

    def graze(f):
        k = math.sin(math.pi * f / 60)
        chew = 6 * max(0, math.sin(2 * math.pi * f / 10)) * k
        return {"Neck1": [(X3, -30 * k)], "Neck2": [(X3, -15 * k)], "Head": [(X3, -10 * k)], "Jaw": [(X3, -chew)]}
    clip("Graze", range(0, 61, 4), graze)
    clip("Sniff", range(0, 37, 3), lambda f: {"Neck1": [(X3, -10)], "Head": [(X3, 4 * math.sin(2 * math.pi * f / 6))]})
    clip("Walk", range(0, 37, 3), lambda f: gait(f, 36), [(0, "Step"), (9, "Step"), (18, "Step"), (27, "Step")])
    clip("Run", range(0, 19, 2), lambda f: gait(f, 18, 34, 0.03), [(0, "Step"), (9, "Step")])
    clip("Gallop", range(0, 19, 2), lambda f: gait(f, 18, 38, 0.04), [(0, "Step"), (9, "Step")])
    clip("Alert", range(0, 25, 4), lambda f: {"Neck1": [(X3, 18 * min(1, f / 8))], "Ear_L": [(X3, 20 * min(1, f / 8))],
                                              "Ear_R": [(X3, 20 * min(1, f / 8))], "Tail1": [(X3, 25 * min(1, f / 8))]})
    clip("Flee_Start", range(0, 13, 2), lambda f: {**gait(f, 12, 40, 0.05), "Neck1": [(X3, -10)],
                                                  "__root_loc": (0, -0.02 * L * f / 12, 0.04 * L * math.sin(math.pi * f / 12))})

    def threat(f):
        k = min(1, f / 10)
        if beaver:   # tail slap on the ground / water
            return {"Tail1": [(X3, 45 * k * math.cos(math.pi * max(0, f - 20) / 10) if f > 20 else 45 * k)], "Neck1": [(X3, 10 * k)]}
        return {"Neck1": [(X3, -15 * k)], "Head": [(X3, 10 * k)], "Jaw": [(X3, -22 * k)],
                "FrontLeg_L_Upper": [(X3, 25 * k)], "Spine3": [(X3, 6 * k)]}
    clip("Threat", range(0, 31, 3), threat, [(25, "Splash")] if beaver else [(6, "Roar")])

    def attack(f):   # 0.47 s wind-up, then a bite (beaver) or a paw swipe (panda)
        if f < 14:
            k = f / 14
            return ({"Neck1": [(X3, 15 * k)], "Jaw": [(X3, -25 * k)]} if beaver else
                    {"FrontLeg_R_Upper": [(X3, 60 * k), (Y3, -20 * k)], "Spine3": [(X3, 10 * k)], "Jaw": [(X3, -15 * k)]})
        k = min(1, (f - 14) / 4)
        back = max(0.0, 1 - (f - 20) / 10) if f > 20 else 1
        return ({"Neck1": [(X3, (15 - 35 * k) * back)], "Jaw": [(X3, -25 * (1 - k) * back)]} if beaver else
                {"FrontLeg_R_Upper": [(X3, (60 - 90 * k) * back), (Y3, (-20 + 40 * k) * back)], "Spine3": [(X3, (10 - 14 * k) * back)]})
    clip("Attack", range(0, 31, 2), attack, [(18, "Hit")])
    clip("Hit", range(0, 13, 2), lambda f: {"Spine2": [(Y3, 10 * math.sin(math.pi * f / 12))], "Neck1": [(X3, 12 * math.sin(math.pi * f / 12))]})

    def death(f):
        k = min(1, f / 36)
        spec = {"Root": [(Y3, 88 * k)], "__root_loc": (0, 0, 0.0)}      # rolls onto its side and stays down
        for nm in ("FrontLeg_L", "FrontLeg_R", "BackLeg_L", "BackLeg_R"):
            spec[f"{nm}_Upper"] = [(X3, 15 * k)]
        spec["Neck1"] = [(X3, -20 * k)]
        return spec
    clip("Death", range(0, 49, 4), death)
    if beaver:
        clip("Swim_Slow", range(0, 37, 3), lambda f: {**gait(f, 36, 18, 0.0), "Tail1": [(X3, 10 * math.sin(2 * math.pi * f / 36))],
                                                      "Tail2": [(X3, 12 * math.sin(2 * math.pi * f / 36 - 0.8))]}, [(0, "Splash")])


# --------------------------------------------------------------------------- chain bodies (CHAIN) ---
# [동물 모두 제작 2026-12-22] 두족류·해파리·해마·해삼·앵무조개: 몸 = 경로를 따라가는 관(tube), 팔·촉수 = 가지 관.
# 경로·반지름은 종별 함수가 L 단위로 만든다. 뼈는 몸 경로 마디(Body1..N, 마지막이 머리)와 가지마다 4마디.
def chain_shape(sp):
    L = sp["length"]
    kind = sp["kind"]
    V = lambda x, y, z: Vector((x * L, y * L, z * L))
    body, limbs = [], []
    if kind in ("octopus", "cuttle"):
        cz = 0.22 if kind == "octopus" else 0.16
        if kind == "octopus":
            prof = [(-0.5, .03, .05), (-0.45, .12, .07), (-0.36, .17, .06), (-0.27, .18, .04), (-0.18, .15, .02), (-0.11, .1, 0),
                    (-0.06, .11, 0), (-0.02, .1, -0.01), (0.02, .07, -0.02)]
        else:
            prof = [(-0.5, .02, 0), (-0.45, .08, 0), (-0.35, .12, 0), (-0.2, .13, 0), (-0.06, .12, 0), (0.02, .09, 0), (0.07, .085, 0),
                    (0.11, .06, 0)]
        body = [(V(0, y, cz + dz), r * L) for y, r, dz in prof]
        n = 8
        ln = sp.get("arm_len", 0.5)
        for i in range(n):
            a = 2 * math.pi * (i + 0.5) / n
            ca, sa = math.cos(a), math.sin(a)
            r0 = (0.06 if kind == "octopus" else 0.05)
            pts, rad = [], []
            for j in range(8):
                s = j / 7
                out = r0 + (0.32 * ln if kind == "octopus" else 0.08 * ln) * s
                fwd = 0.02 + ln * 0.85 * s
                droop = -(cz - 0.02) * min(1, s * 1.6) if kind == "octopus" else -0.03 * s
                curl = 0.06 * ln * math.sin(math.pi * s) * (1 if i % 2 else -1)
                pts.append(V(ca * out + curl * -sa, fwd, cz + sa * out * (0.4 if kind == "octopus" else 1) + droop))
                rad.append(L * (0.035 if kind == "octopus" else 0.022) * (1 - 0.85 * s) + 0.002 * L)
            limbs.append((pts, rad, (-sa, 0, ca)))
        if kind == "cuttle":     # 긴 사냥 촉수 2개
            for s0 in (-1, 1):
                pts = [V(s0 * 0.03, 0.1 + 0.05 * k, cz - 0.01 * k) for k in range(8)]
                limbs.append((pts, [0.012 * L * (1 - 0.5 * k / 7) for k in range(8)], (1, 0, 0)))
            sp["skirt"] = True
    elif kind == "nautilus":
        cz = 0.4
        c0 = V(0, -0.12, cz)
        for k in range(22):
            th = 2 * math.pi * (0.8 + 1.25 * k / 21)
            R = 0.03 * math.exp(0.18 * th)
            body.append((c0 + V(0, -R * math.sin(th), R * math.cos(th)), 0.55 * R * L))
        body.reverse()                                         # 안쪽 고리 → 입구, 입구가 마지막(머리)
        mouth = body[-1][0]
        for i in range(12):
            a = 2 * math.pi * i / 12
            pts = [mouth + V(0.06 * math.cos(a) * (0.4 + k / 5), 0.04 + 0.06 * k, 0.06 * math.sin(a) * (0.4 + k / 5) - 0.01 * k)
                   for k in range(5)]
            limbs.append((pts, [0.016 * L * (1 - 0.7 * k / 4) for k in range(5)], (-math.sin(a), 0, math.cos(a))))
    elif kind == "jelly":         # 고깔해파리: 떠 있는 공기주머니 + 늘어진 촉수
        cz = 0.85
        prof = [(-0.4, .03), (-0.32, .1), (-0.15, .14), (0.05, .15), (0.25, .12), (0.38, .06), (0.42, .02)]
        body = [(V(0, y, cz + 0.06 * math.sin(math.pi * (y + 0.4) / 0.82)), r * L) for y, r in prof]
        for i in range(14):
            y0 = -0.25 + 0.5 * i / 13
            x0 = 0.05 * (1 if i % 2 else -1)
            ln = 0.55 + 0.25 * ((i * 37) % 7) / 7
            pts = [V(x0 + 0.02 * math.sin(k + i), y0 - 0.04 * k / 6, cz - 0.08 - ln * k / 6) for k in range(7)]
            limbs.append((pts, [0.012 * L * (1 - 0.7 * k / 6) for k in range(7)], (0, 1, 0)))
    elif kind == "cucumber":
        cz = 0.1
        body = [(V(0.02 * math.sin(3 * t), -0.5 + t, cz + 0.02 * math.sin(2 * t)), L * (0.02 + 0.1 * math.sin(math.pi * min(1, t * 1.05)) ** 0.5))
                for t in (k / 13 for k in range(14))]
        head = body[-1][0]
        for i in range(8):
            a = 2 * math.pi * i / 8
            pts = [head + V(0.04 * math.cos(a) * k / 3, 0.03 * k, 0.04 * math.sin(a) * k / 3) for k in range(4)]
            limbs.append((pts, [0.012 * L * (1 - 0.6 * k / 3) for k in range(4)], (-math.sin(a), 0, math.cos(a))))
    elif kind == "seahorse":      # 세운 몸: 감긴 꼬리 → 배 → 목 굽음 → 머리, 주둥이는 가지
        path = [(0.0, -0.02, 0.1), (0.06, 0.03, 0.08), (0.06, 0.06, 0.14), (0.0, 0.02, 0.2), (-0.04, -0.03, 0.3), (-0.06, -0.04, 0.45),
                (-0.05, -0.02, 0.58), (0.0, 0.02, 0.68), (0.0, 0.06, 0.76), (0.0, 0.08, 0.84), (0.0, 0.1, 0.9)]
        radii = [0.012, 0.016, 0.02, 0.03, 0.05, 0.085, 0.09, 0.07, 0.05, 0.055, 0.06]
        body = [(V(0, y, z), radii[i] * L) for i, (_, y, z) in enumerate(path)]
        h = body[-1][0]
        limbs.append(([h, h + V(0, 0.07, -0.02), h + V(0, 0.15, -0.04), h + V(0, 0.2, -0.05)], [0.03 * L, 0.018 * L, 0.016 * L, 0.018 * L],
                      (1, 0, 0)))
        crown = body[-1][0]
        limbs.append(([crown, crown + V(0, -0.02, 0.05), crown + V(0, -0.03, 0.08), crown + V(0, -0.03, 0.1)],
                      [0.025 * L, 0.02 * L, 0.012 * L, 0.006 * L], (1, 0, 0)))
        cz = 0.5
    return body, limbs, cz * L


def chain_texture(sp, res=1024):
    v, u = np.mgrid[0:res, 0:res] / (res - 1)
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(sum(map(ord, sp["name"])))
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    blot = smooth(rng.normal(0, 1, (res, res)), 10)
    ub = u / 0.6                                    # 몸: u 0..0.6 = 둘레, v = 꼬리→머리
    up = 0.5 - 0.5 * np.cos(ub * 2 * np.pi)
    body = c("body") * (1 + 0.12 * blot[..., None])
    body = body * (1 - 0.3 * (1 - up))[..., None] + c("belly") * (0.3 * (1 - up))[..., None]
    pat = sp.get("pattern")
    height = 0.2 * fine
    if pat == "spots":
        cell = np.hypot((ub * 16) % 1 - 0.5, (v * 24 + np.floor(ub * 16) * 0.37) % 1 - 0.5)
        dot = cell < 0.2 + 0.06 * blot
        body = np.where(dot[..., None], c("accent"), body)
        height = height + 0.6 * dot
    elif pat == "stripes":                          # 앵무조개 호랑이 줄무늬(입구 쪽은 흰색)
        st = (np.sin(v * 70 + 3 * np.sin(ub * 6)) > 0.2) & (v < 0.75)
        body = np.where(st[..., None], c("accent"), body)
    elif pat == "zebra":                            # 갑오징어 등 얼룩
        st = np.sin(ub * 60 + 8 * blot) > 0.5
        body = np.where((st & (up > 0.5))[..., None], body * 0.7 + c("accent") * 0.3, body)
    elif pat == "papillae":
        cell = np.hypot((ub * 22) % 1 - 0.5, (v * 30 + np.floor(ub * 22) * 0.5) % 1 - 0.5)
        dot = (cell < 0.22) & (up > 0.35)
        body = np.where(dot[..., None], c("accent"), body)
        height = height + 1.0 * dot
    elif pat == "rings":                            # 해마 몸 마디
        rg = np.abs(((v * 34) % 1) - 0.5) < 0.08
        body = np.where(rg[..., None], body * 0.75, body)
        height = height + 0.8 * rg
    body = np.where((u < 0.6)[..., None], body, 0)
    ul = (u - 0.6) / 0.37                           # 가지: u 0.6..0.97
    limb = c("limb") * (1 + 0.1 * blot[..., None])
    if sp.get("suckers"):
        sk = (ul < 0.35) & (np.hypot(((ul * 6) % 1) - 0.5, ((v * 40) % 1) - 0.5) < 0.3)
        limb = np.where(sk[..., None], c("sucker"), limb)
        height = np.where((u >= 0.6) & (u < 0.97), 0.7 * sk, height)
    col = np.where((u < 0.6)[..., None], body, np.where((u < 0.97)[..., None], limb, np.array(sp.get("eye_c", (0.02, 0.02, 0.02)))))
    return np.clip(col, 0, 1) ** 2.2, height


def tube_x(bm, uv, pts, radii, uvp, sides, tag, tags):
    """tube()와 같지만 고리 기준축을 X에 고정(평행 이동) — YZ 평면의 나선·S자 몸이 꼬이지 않는다."""
    rings = []
    n = len(pts)
    for i, (p, r) in enumerate(zip(pts, radii)):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        a = Vector((1, 0, 0)) - d * d.x
        a = a.normalized() if a.length > 1e-4 else d.orthogonal().normalized()
        b = d.cross(a).normalized()
        ring = [bm.verts.new(p + (a * math.cos(k * 2 * math.pi / sides) + b * math.sin(k * 2 * math.pi / sides)) * r) for k in range(sides)]
        for v in ring:
            tags[v] = tag
        rings.append(ring)
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            f.smooth = True
            for loop, (ii, kk) in zip(f.loops, [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)]):
                loop[uv].uv = (uvp[0] + uvp[1] * kk / sides, uvp[2] + uvp[3] * ii / (n - 1))
    for idx, sgn in ((0, -1), (n - 1, 1)):
        ring = rings[idx]
        nb_ = Vector(pts[idx]) + (Vector(pts[idx]) - Vector(pts[idx - sgn])).normalized() * radii[idx] * 0.6
        c = bm.verts.new(nb_)
        tags[c] = tag
        for k in range(sides):
            a_, b_ = ring[k], ring[(k + 1) % sides]
            f = bm.faces.new((c, b_, a_) if sgn < 0 else (c, a_, b_))
            f.smooth = True
            for loop in f.loops:
                loop[uv].uv = (uvp[0] + uvp[1] * 0.5, uvp[2] + (0 if sgn < 0 else uvp[3]))
    return rings


def build_chain(sp):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tags = {}
    body, limbs, cz = chain_shape(sp)
    n_res = sp.get("res", 0)
    if n_res > len(body):         # 몸 경로를 촘촘하게(선형 보간) — 작은 종도 삼각형 하한을 채우고 곡선이 매끄럽게
        fine_b = []
        for k in range(n_res):
            x = k * (len(body) - 1) / (n_res - 1)
            i = min(int(x), len(body) - 2)
            f = x - i
            fine_b.append((body[i][0].lerp(body[i + 1][0], f), body[i][1] * (1 - f) + body[i + 1][1] * f))
        body = fine_b
    tube_x(bm, uv, [p for p, _ in body], [r for _, r in body], (0.0, 0.6, 0.0, 1.0), sp.get("sides", 14), "body", tags)
    for i, (pts, rad, _) in enumerate(limbs):
        tube(bm, uv, pts, rad, (0.6, 0.37, 0.0, 1.0), 6, f"limb{i}", tags)
    if sp.get("eyes"):          # 눈: 머리 양옆의 작은 캡슐
        k = max(0, len(body) - 1 - sp["eyes"])
        p, r = body[k]
        for s in (-1, 1):
            e = p + Vector((s * r * 0.9, 0, r * 0.25))
            tube(bm, uv, [e - Vector((s * r * 0.12, 0, 0)), e + Vector((s * r * 0.12, 0, 0))], [r * 0.22, r * 0.2],
                 (0.975, 0.02, 0.4, 0.2), 8, "head", tags)
    if sp.get("skirt"):         # 갑오징어 지느러미 치마
        for s in (-1, 1):
            outline = [(0, 0)] + [(sp["length"] * 0.45 * k / 8, sp["length"] * 0.05 * math.sin(math.pi * k / 8) + 0.004 * sp["length"]) for k in range(9)] + [(sp["length"] * 0.45, 0)]
            o = body[1][0] + Vector((s * body[3][1] * 0.95, 0, 0))
            before = set(bm.verts)
            foil(bm, uv, o, (0, 1, 0), (s, 0, 0), outline if s > 0 else outline[::-1], 0.004 * sp["length"], n=10, lite=True,
                 uvbox=(0.62, 0.95, 0.0, 0.3))
            for vv in bm.verts:
                if vv not in before:
                    tags[vv] = "body"
    sp["_chain"] = (body, limbs)
    return bm, uv, cz, tags


def build_chain_rig(sp, cz):
    body, limbs = sp["_chain"]
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        if (b.tail - b.head).length < 1e-4:
            b.tail = b.head + Vector((0, 0.01, 0))
        if parent:
            b.parent = eb[parent]
    L = sp["length"]
    bone("Root", (0, 0, 0), (0, 0.05 * L, 0))
    nb = min(6, len(body) - 1)
    idx = [round(k * (len(body) - 1) / nb) for k in range(nb + 1)]
    names = []
    for k in range(nb):
        nm = "Head" if k == nb - 1 else f"Body{k + 1}"
        bone(nm, body[idx[k]][0], body[idx[k + 1]][0], names[-1] if names else "Root")
        names.append(nm)
    sp["_body_bones"] = names
    for i, (pts, _, _) in enumerate(limbs):
        m = len(pts) - 1
        cut = [round(k * m / 3) for k in range(4)] if m >= 3 else list(range(m + 1))
        prev = "Head"
        for k in range(len(cut) - 1):
            bone(f"Limb{i}_{k + 1}", pts[cut[k]], pts[cut[k + 1]], prev)
            prev = f"Limb{i}_{k + 1}"
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def chain_parts(sp):
    body, limbs = sp["_chain"]
    bb = sp["_body_bones"]
    parts = {"body": bb, "head": ["Head"]}
    for i, (pts, _, _) in enumerate(limbs):
        n = min(3, len(pts) - 1)
        parts[f"limb{i}"] = [f"Limb{i}_{k + 1}" for k in range(n)] + ["Head"]
    return parts


def chain_motion(arm, sp):
    body, limbs = sp["_chain"]
    bb = sp["_body_bones"]
    kind = sp["kind"]
    clip = lambda name, frames, fn, markers=(): key_clip(arm, name, frames, lambda f: world_pose(arm, fn(f)), markers)
    nl = len(limbs)

    def limbs_pose(f, n, amp, spread=0.0, phase=0.7):
        spec = {}
        for i, (pts, _, ax) in enumerate(limbs):
            for k in range(min(3, len(pts) - 1)):
                ph = 2 * math.pi * f / n - k * phase + i * 0.6
                spec[f"Limb{i}_{k + 1}"] = [(ax, amp * math.sin(ph) + spread * (1 if k == 0 else 0.4))]
        return spec

    def body_wave(f, n, amp, axis=Z3):
        return {b: [(axis, amp * math.sin(2 * math.pi * f / n - k * 0.8))] for k, b in enumerate(bb)}
    sway_axis = X3 if kind in ("seahorse", "jelly") else Z3
    clip("Idle", range(0, 121, 10), lambda f: {**limbs_pose(f, 120, 8), **body_wave(f, 120, 2, sway_axis)})
    clip("Idle_Look", range(0, 73, 6), lambda f: {**limbs_pose(f, 72, 6), "Head": [(Z3, 20 * math.sin(math.pi * f / 72))]})
    clip("Alert", range(0, 25, 4), lambda f: {**limbs_pose(0, 24, 0, -18 * min(1, f / 8)), "Head": [(X3, 6 * min(1, f / 8))]})
    clip("Swim_Slow", range(0, 49, 4), lambda f: {**limbs_pose(f, 48, 16, 0, 0.5), **body_wave(f, 48, 4, sway_axis)})
    clip("Walk", range(0, 37, 3), lambda f: {**limbs_pose(f, 36, 14), **body_wave(f, 36, 3, sway_axis)}, [(0, "Step"), (18, "Step")])
    clip("Run", range(0, 19, 2), lambda f: {**limbs_pose(f, 18, 20, 0, 0.4), **body_wave(f, 18, 5, sway_axis)}, [(0, "Step"), (9, "Step")])

    def jet(f):   # 수축(팔 모음) → 뻗기 + 앞으로 튀어나감
        k = math.sin(math.pi * min(1, f / 12))
        return {**limbs_pose(0, 12, 0, -25 * k), "__root_loc": (0, -0.15 * sp["length"] * f / 12, 0)}
    clip("Flee_Start", range(0, 13, 2), jet)
    clip("Threat", range(0, 31, 3), lambda f: {**limbs_pose(f, 10, 5, 35 * min(1, f / 10)), "Head": [(X3, 8 * min(1, f / 10))]},
         [(6, "Roar")])

    def attack(f):
        if f < 14:
            return limbs_pose(0, 14, 0, 30 * f / 14)
        k = min(1, (f - 14) / 4)
        back = max(0.0, 1 - (f - 20) / 10) if f > 20 else 1
        return limbs_pose(0, 14, 0, (30 - 60 * k) * back)
    clip("Attack", range(0, 31, 2), attack, [(18, "Hit")])
    clip("Hit", range(0, 13, 2), lambda f: {**body_wave(f, 12, 10, Y3), **limbs_pose(f, 12, 12)})

    def death(f):
        k = min(1, f / 36)
        spec = limbs_pose(0, 36, 0, 20 * k)
        spec["Root"] = [(Y3, (80 if kind in ("octopus", "cuttle", "seahorse") else 10) * k)]
        return spec
    clip("Death", range(0, 49, 4), death)


# [동물 모두 제작 2026-12-22] 새·갑각·조개·네발 원형에 종 추가(사냥·조업·동물원 후보 포함).
def _bird(length, span, beak, hook, leg, wing, foot, belly, back, head, wing_c, tip, tail, beak_c, legs, iris, sci, **kw):
    return dict(length=length, span=span, beak=beak, hook=hook, leg=leg, wing=wing, foot=foot, belly=belly, back=back, head=head,
                wing_c=wing_c, tip=tip, tail=tail, beak_c=beak_c, legs=legs, iris=iris, scientific=sci, **kw)


BIRDS.update({
    "zoo_crane": _bird(3.0, 6.6, .15, 0, .42, "broad", "talon", (176, 180, 186), (158, 162, 170), (36, 36, 40), (166, 170, 176),
                       (30, 30, 32), (70, 70, 74), (196, 186, 150), (44, 44, 48), (200, 120, 40), "Grus grus (common crane)", neck=.22),
    "zoo_stork": _bird(3.0, 6.4, .2, 0, .4, "broad", "talon", (244, 244, 240), (240, 240, 236), (244, 244, 240), (240, 240, 236),
                       (24, 24, 26), (240, 240, 236), (214, 50, 40), (214, 70, 56), (60, 50, 40), "Ciconia ciconia (white stork)", neck=.16),
    "zoo_flamingo": _bird(3.2, 5.6, .12, .55, .52, "broad", "webbed", (244, 156, 170), (240, 140, 156), (246, 170, 182), (232, 96, 120),
                          (22, 22, 24), (240, 150, 164), (236, 214, 210), (226, 112, 130), (236, 210, 80),
                          "Phoenicopterus roseus (greater flamingo)", neck=.3),
    "zoo_flamingo_lake": _bird(2.6, 5.0, .1, .65, .5, "broad", "webbed", (236, 120, 146), (230, 108, 136), (236, 128, 150), (214, 70, 104),
                               (22, 22, 24), (232, 118, 142), (120, 30, 40), (210, 80, 104), (200, 60, 40),
                               "Phoeniconaias minor (lesser flamingo)", neck=.3),
    "zoo_lagoon_birds": _bird(2.0, 4.0, .16, 0, .38, "broad", "talon", (246, 246, 244), (244, 244, 242), (246, 246, 244), (244, 244, 242),
                              (236, 236, 234), (244, 244, 242), (30, 30, 32), (30, 30, 32), (236, 210, 80),
                              "Egretta garzetta (little egret, lagoon flock)", neck=.2),
    "zoo_pelican": _bird(4.0, 7.6, .3, .1, .14, "broad", "webbed", (246, 244, 240), (238, 236, 232), (246, 244, 240), (236, 234, 230),
                         (26, 26, 28), (240, 238, 234), (244, 176, 70), (236, 150, 80), (60, 40, 30),
                         "Pelecanus onocrotalus (great white pelican)", bill_w=1.7, neck=.06),
    "zoo_puffin": _bird(1.4, 2.6, .1, .3, .12, "narrow", "webbed", (246, 246, 244), (26, 26, 30), (226, 226, 222), (28, 28, 32),
                        (20, 20, 24), (26, 26, 30), (236, 96, 40), (240, 120, 50), (60, 40, 30), "Fratercula arctica (Atlantic puffin)",
                        bill_w=1.8),
    "zoo_tern": _bird(1.7, 3.8, .12, 0, .1, "gull", "webbed", (246, 246, 244), (196, 202, 210), (24, 24, 26), (200, 206, 214),
                      (60, 62, 66), (240, 240, 238), (220, 40, 36), (220, 60, 50), (30, 30, 32), "Sterna hirundo (common tern)"),
    "zoo_cormorant": _bird(3.0, 5.0, .13, .35, .12, "broad", "webbed", (34, 36, 34), (40, 46, 40), (30, 32, 30), (44, 48, 42),
                           (20, 22, 20), (26, 28, 26), (226, 190, 70), (24, 24, 24), (50, 160, 110), "Phalacrocorax carbo (great cormorant)",
                           neck=.1),
    "zoo_eider": _bird(2.2, 3.8, .11, 0, .1, "gull", "webbed", (30, 30, 32), (244, 242, 236), (238, 236, 230), (240, 238, 232),
                       (26, 26, 28), (28, 28, 30), (170, 190, 150), (120, 130, 110), (60, 40, 30), "Somateria mollissima (common eider)",
                       bill_w=1.4),
    "zoo_frigatebird": _bird(3.6, 9.2, .17, .6, .06, "narrow", "talon", (28, 28, 32), (30, 30, 36), (28, 28, 32), (32, 32, 38),
                             (18, 18, 22), (24, 24, 28), (150, 150, 156), (60, 50, 50), (40, 30, 30),
                             "Fregata magnificens (magnificent frigatebird)"),
    "zoo_parrot": _bird(1.6, 2.4, .08, .9, .1, "broad", "talon", (214, 36, 32), (210, 34, 30), (222, 40, 34), (40, 90, 196),
                        (30, 60, 170), (206, 40, 36), (236, 232, 220), (80, 80, 86), (240, 220, 120), "Ara macao (scarlet macaw)"),
    "zoo_bird_paradise": _bird(1.3, 2.2, .1, .3, .1, "broad", "talon", (110, 64, 36), (120, 70, 40), (236, 210, 70), (126, 76, 44),
                               (90, 52, 30), (246, 214, 90), (150, 190, 200), (90, 90, 110), (236, 220, 120),
                               "Paradisaea apoda (greater bird-of-paradise)"),
})

CRUSTS.update({
    "am_lobster_spiny": dict(CRUSTS["zoo_lobster"], like="zoo_lobster", length=2.4, back=(150, 70, 40), belly=(222, 190, 140),
                             spots=(240, 226, 170), claw=(160, 80, 46), legs=(190, 120, 70), antenna=(200, 110, 60),
                             scientific="Panulirus argus (Caribbean spiny lobster)"),
    "zoo_lobster_blue": dict(CRUSTS["zoo_lobster"], like="zoo_lobster", back=(30, 70, 150), belly=(150, 180, 210), spots=(120, 170, 220),
                             claw=(36, 84, 170), legs=(60, 110, 190), antenna=(80, 120, 200),
                             scientific="Homarus gammarus, rare blue morph"),
    "zoo_pearl_oyster": dict(CRUSTS["zoo_oyster"], like="zoo_oyster", length=1.4, outer=(120, 108, 92), purple=(80, 96, 110),
                             inner=(236, 234, 240), flesh=(200, 190, 170), scientific="Pinctada margaritifera (black-lip pearl oyster)"),
    "zoo_giant_clam": dict(CRUSTS["zoo_oyster"], like="zoo_oyster", length=3.6, outer=(214, 208, 196), purple=(170, 160, 150),
                           inner=(240, 238, 232), flesh=(40, 120, 150), scientific="Tridacna gigas (giant clam)"),
})


def _quad(length, leg, head, snout, ears, tail_kind, girth, fur, dark, nose, sci, **kw):
    d = dict(length=length, height=0, leg=leg, head=head, snout=snout, ears=ears, tail=tail_kind, girth=girth, fur=fur, dark=dark,
             nose=nose, teeth=None, plan="quad", scientific=sci)
    d.update(kw)     # 묶음 기본값(CAT·DOG 등)의 tail 등은 키워드가 이긴다
    return d


QUADS.update({
    "zoo_camel": _quad(5.6, .36, .17, .07, .02, "tuft", .13, (196, 160, 110), (150, 116, 76), (70, 52, 40),
                       "Camelus dromedarius (dromedary)", slender=.75, muzzle_c=(222, 200, 160), ear_in=(214, 190, 150), ear_pointed=True, muzzle=.3, hump=.6, neck_up=.2, neck_r=.3, limb=.3, belly=(214, 188, 140),
                       legs_c=(186, 152, 104), tail_tip=(110, 84, 56)),
    "zoo_reindeer": _quad(4.2, .3, .18, .06, .035, "stub", .13, (116, 98, 80), (70, 58, 48), (40, 34, 30),
                          "Rangifer tarandus (reindeer)", limb=.3, slender=.75, hoof=True, muzzle_c=(70, 60, 52), ear_in=(200, 190, 176), muzzle=.3, ear_pointed=True, neck_up=.1, antlers=.32, brow=True, fore=(226, 220, 206),
                          belly=(214, 208, 194), horn=(184, 160, 124), legs_c=(96, 82, 68)),
    "pac_sea_otter": _quad(2.6, .08, .2, .05, .015, "brush", .12, (86, 62, 44), (60, 44, 32), (30, 26, 24),
                           "Enhydra lutris (sea otter)", fore=(196, 176, 146), belly=(110, 84, 62), limb=.4),
    "am_red_deer": _quad(4.6, .32, .2, .07, .04, "stub", .13, (146, 92, 56), (90, 60, 40), (40, 32, 28),
                         "Cervus elaphus (red deer)", limb=.27, slender=.7, hoof=True, muzzle_c=(60, 46, 38), ear_in=(220, 200, 176), muzzle=.32, ear_pointed=True, neck_up=.12, antlers=.36, belly=(210, 186, 150), horn=(170, 140, 100),
                         legs_c=(120, 80, 50), fore=(120, 80, 52)),
    "am_wild_boar": _quad(3.2, .17, .27, .1, .04, "stub", .17, (74, 62, 52), (44, 38, 32), (50, 40, 38),
                          "Sus scrofa (wild boar)", hoof=True, slender=.85, muzzle=.45, shoulder=.28, tusks=.11, teeth=(236, 228, 210), legs_c=(44, 38, 32), limb=.32),
    "am_sable": _quad(1.6, .12, .2, .06, .045, "brush", .1, (62, 44, 32), (40, 28, 22), (24, 20, 18),
                      "Martes zibellina (sable)", ear_in=(170, 130, 80), muzzle=.25, ear_pointed=True, fore=(170, 130, 80), legs_c=(44, 32, 24)),
    "am_red_fox": _quad(2.0, .18, .22, .09, .06, "brush", .11, (200, 102, 42), (40, 30, 26), (30, 24, 22),
                        "Vulpes vulpes (red fox)", muzzle_c=(240, 236, 228), ear_c=(36, 28, 24), ear_in=(240, 232, 220), limb=.3, slender=.8, muzzle=.4, ear_pointed=True, belly=(238, 232, 222), legs_c=(46, 34, 28), tail_tip=(242, 240, 234)),
})




CHAINS = {
    "zoo_octopus": dict(plan="chain", kind="octopus", length=3.0, arm_len=0.55, body=(176, 84, 60), belly=(214, 150, 120),
                        accent=(120, 50, 40), limb=(190, 100, 74), sucker=(236, 206, 186), pattern="spots", suckers=True, eyes=2,
                        scientific="Octopus vulgaris (common octopus)"),
    "zoo_cuttlefish": dict(plan="chain", kind="cuttle", length=2.4, arm_len=0.3, body=(150, 120, 96), belly=(222, 210, 190),
                           accent=(70, 54, 44), limb=(170, 140, 110), sucker=(226, 210, 190), pattern="zebra", suckers=True, eyes=2,
                           scientific="Sepia officinalis (common cuttlefish)"),
    "zoo_nautilus": dict(plan="chain", kind="nautilus", length=1.6, body=(238, 230, 214), belly=(244, 238, 226), accent=(150, 80, 50),
                         limb=(214, 170, 140), sucker=(214, 170, 140), pattern="stripes", eyes=0,
                         scientific="Nautilus pompilius (chambered nautilus)"),
    "am_manowar_jelly": dict(plan="chain", kind="jelly", length=2.2, body=(150, 140, 220), belly=(200, 170, 230), accent=(230, 120, 200),
                             limb=(90, 110, 200), sucker=(90, 110, 200), pattern=None, eyes=0,
                             scientific="Physalia physalis (Portuguese man o' war)"),
    "zoo_sea_cucumber": dict(plan="chain", kind="cucumber", length=1.8, body=(96, 70, 52), belly=(150, 120, 90), accent=(60, 40, 30),
                             limb=(200, 180, 150), sucker=(200, 180, 150), pattern="papillae", eyes=0, res=30, sides=18,
                             scientific="Holothuria scabra (sandfish sea cucumber, trepang)"),
    "zoo_seahorse": dict(plan="chain", kind="seahorse", length=1.2, body=(214, 160, 60), belly=(236, 200, 110), accent=(160, 110, 40),
                         limb=(214, 160, 60), sucker=(214, 160, 60), pattern="rings", eyes=1, res=30, sides=18,
                         scientific="Hippocampus hippocampus (short-snouted seahorse)"),
}

QUADS.update({
    "zoo_sea_turtle": _quad(3.4, .05, .17, .05, .004, "stub", .13, (150, 146, 110), (110, 104, 80), (50, 46, 40),
                            "Chelonia mydas (green sea turtle)", muzzle=.2, wide=1.6, shell=(150, 120, 74), belly=(232, 220, 170),
                            legs_c=(150, 146, 110), limb=.55, scaly=True),
    "pac_giant_tortoise": _quad(4.0, .1, .14, .05, .004, "stub", .16, (130, 124, 110), (96, 90, 80), (50, 48, 44),
                                "Chelonoidis niger (Galapagos giant tortoise)", muzzle=.2, wide=1.4, shoulder=.35, shell=(120, 112, 96),
                                belly=(140, 128, 100), legs_c=(130, 124, 110), limb=.6, neck_up=.06, scaly=True),
    "am_iguana": _quad(3.0, .09, .17, .05, .006, "lizard", .07, (96, 140, 70), (60, 90, 50), (50, 60, 40),
                       "Iguana iguana (green iguana)", muzzle=.25, belly=(170, 190, 120), legs_c=(90, 120, 66), shoulder=.05, scaly=True),
    "zoo_chameleon": _quad(1.6, .14, .2, .04, .006, "lizard", .09, (110, 170, 70), (70, 120, 50), (60, 80, 40),
                           "Furcifer pardalis (panther chameleon)", muzzle=.1, curl=1.0, belly=(230, 200, 90), legs_c=(100, 150, 70),
                           shoulder=.2, scaly=True),
})




# [몹 지시서 REGIONAL_PREDATOR_BRIEF 실제 포식동물] Monsters/pred_<종> — 카드 id를 새로 만들지 않는다(지시서), 관찰·현장 조우용 몬스터 원본.
CAT = dict(tail="cat", muzzle=.18, ear_pointed=True, slender=.85, limb=.32)
DOG = dict(tail="brush", muzzle=.42, ear_pointed=True, slender=.8, limb=.28)
BEAR = dict(tail="stub", muzzle=.32, shoulder=.28, limb=.5)
CROC = dict(tail="lizard", muzzle=.62, wide=1.35, scaly=True, limb=.5, eye_size=1.4)
MUST = dict(tail="brush", muzzle=.25, ear_pointed=False, limb=.34)
_PRED_QUADS = {
    "pred_grey_wolf": _quad(4.0, .27, .22, .08, .055, "brush", .11, (128, 122, 112), (60, 56, 52), (24, 22, 20), "Canis lupus (grey wolf)",
                            **dict(DOG, belly=(206, 200, 188), muzzle_c=(220, 214, 200), fore=(150, 142, 128))),
    "pred_iberian_lynx": _quad(2.6, .26, .2, .05, .06, "stub", .11, (184, 140, 92), (40, 32, 26), (40, 30, 26), "Lynx pardinus (Iberian lynx)",
                               **dict(CAT, tail="stub", coat="spots", coat_n=26, ear_tufts=True, belly=(232, 222, 200))),
    "pred_clouded_leopard": _quad(3.2, .18, .2, .055, .035, "cat", .11, (176, 150, 110), (52, 44, 36), (40, 32, 28),
                                  "Neofelis diardi (Sunda clouded leopard)", **dict(CAT, coat="clouds", coat_n=9, tail_w=1.3, belly=(214, 204, 180))),
    "pred_spotted_hyena": _quad(3.4, .26, .24, .07, .045, "stub", .14, (176, 150, 108), (52, 42, 32), (30, 24, 22),
                                "Crocuta crocuta (spotted hyena)", **dict(DOG, tail="tuft", shoulder=.3, coat="spots", coat_n=14, ear_pointed=False)),
    "pred_brown_bear": _quad(4.6, .22, .2, .07, .035, "stub", .2, (110, 78, 50), (70, 50, 34), (30, 24, 20), "Ursus arctos (coastal brown bear)",
                             **dict(BEAR, belly=(96, 68, 44))),
    "pred_dingo": _quad(3.2, .26, .22, .075, .055, "brush", .1, (206, 150, 82), (60, 44, 30), (30, 24, 20), "Canis dingo (dingo)",
                        **dict(DOG, belly=(240, 226, 196), tail_tip=(246, 240, 228), muzzle_c=(236, 220, 190))),
    "pred_wolverine": _quad(2.4, .14, .2, .06, .03, "brush", .13, (70, 50, 36), (40, 30, 24), (24, 20, 18), "Gulo gulo (wolverine)",
                            **dict(MUST, fore=(66, 48, 34), belly=(64, 46, 34))),
    "pred_golden_jackal": _quad(2.6, .26, .21, .07, .06, "brush", .09, (190, 150, 96), (70, 56, 40), (30, 24, 20), "Canis aureus (golden jackal)",
                                **dict(DOG, belly=(232, 218, 190))),
    "pred_wildcat": _quad(1.8, .2, .2, .045, .05, "cat", .1, (150, 136, 112), (50, 44, 38), (40, 32, 30), "Felis silvestris (European wildcat)",
                          **dict(CAT, coat="stripes", coat_n=10, tail_w=1.5, belly=(210, 196, 170))),
    "pred_pine_marten": _quad(1.6, .12, .2, .06, .05, "brush", .1, (110, 74, 44), (60, 40, 26), (24, 20, 18), "Martes martes (pine marten)",
                              **dict(MUST, ear_pointed=True, fore=(232, 196, 110))),
    "pred_least_weasel": _quad(0.9, .1, .2, .05, .04, "brush", .08, (150, 100, 56), (80, 54, 32), (24, 20, 18), "Mustela nivalis (least weasel)",
                               **dict(MUST, belly=(244, 238, 226), tail_w=0.6)),
    "pred_snow_leopard": _quad(3.2, .2, .2, .05, .035, "cat", .11, (210, 206, 196), (70, 70, 72), (60, 54, 52), "Panthera uncia (snow leopard)",
                               **dict(CAT, coat="rosettes", coat_n=16, tail_w=1.6, belly=(236, 234, 228))),
    "pred_dhole": _quad(2.8, .25, .21, .07, .05, "brush", .1, (184, 92, 44), (50, 36, 28), (30, 24, 20), "Cuon alpinus (dhole)",
                        **dict(DOG, belly=(232, 210, 180), tail_tip=(40, 30, 26))),
    "pred_leopard_cat": _quad(1.6, .2, .2, .045, .05, "cat", .09, (196, 160, 104), (40, 32, 26), (40, 30, 26),
                              "Prionailurus bengalensis (leopard cat)", **dict(CAT, coat="spots", coat_n=22, belly=(236, 228, 210))),
    "pred_sloth_bear": _quad(3.6, .2, .2, .07, .04, "stub", .18, (36, 32, 30), (24, 22, 20), (170, 150, 130), "Melursus ursinus (sloth bear)",
                             **dict(BEAR, muzzle_c=(190, 170, 150), fore=(30, 28, 26))),
    "pred_arabian_leopard": _quad(3.2, .22, .2, .05, .04, "cat", .1, (214, 186, 140), (52, 42, 34), (40, 32, 28),
                                  "Panthera pardus nimr (Arabian leopard)", **dict(CAT, coat="rosettes", coat_n=22, belly=(240, 232, 214))),
    "pred_african_wild_dog": _quad(3.0, .28, .21, .07, .075, "brush", .1, (140, 110, 70), (30, 26, 22), (24, 20, 18),
                                   "Lycaon pictus (African wild dog)", **dict(DOG, coat="clouds", coat_n=6, tail_tip=(244, 240, 230))),
    "pred_serval": _quad(2.4, .33, .17, .045, .075, "cat", .09, (212, 170, 96), (30, 26, 22), (40, 30, 26), "Leptailurus serval (serval)",
                         **dict(CAT, coat="spots", coat_n=16, tail_w=0.9, belly=(240, 230, 206))),
    "pred_caracal": _quad(2.4, .27, .19, .045, .07, "cat", .1, (184, 120, 70), (30, 26, 22), (40, 30, 26), "Caracal caracal (caracal)",
                          **dict(CAT, ear_tufts=True, tail_w=0.9, belly=(236, 226, 206))),
    "pred_honey_badger": _quad(2.0, .12, .2, .06, .02, "stub", .13, (40, 36, 34), (30, 28, 26), (24, 22, 20), "Mellivora capensis (honey badger)",
                               **dict(MUST, tail="stub", fore=(226, 222, 212))),
    "pred_puma": _quad(3.6, .24, .19, .05, .04, "cat", .11, (180, 140, 98), (60, 48, 38), (40, 32, 28), "Puma concolor (puma)",
                       **dict(CAT, tail_w=1.3, belly=(232, 220, 200), muzzle_c=(236, 228, 214))),
    "pred_black_bear": _quad(3.8, .22, .2, .07, .04, "stub", .18, (36, 32, 30), (26, 24, 22), (30, 24, 20), "Ursus americanus (American black bear)",
                             **dict(BEAR, shoulder=.1, muzzle_c=(170, 140, 104))),
    "pred_coyote": _quad(2.8, .27, .21, .07, .06, "brush", .09, (160, 134, 104), (70, 60, 50), (30, 24, 20), "Canis latrans (coyote)",
                         **dict(DOG, belly=(226, 214, 192), tail_tip=(40, 34, 30))),
    "pred_american_badger": _quad(2.2, .1, .2, .06, .025, "stub", .14, (140, 126, 110), (50, 44, 40), (24, 20, 18), "Taxidea taxus (American badger)",
                                  **dict(MUST, tail="stub", wide=1.3, muzzle_c=(240, 236, 228))),
    "pred_river_otter": _quad(2.6, .08, .18, .05, .015, "lizard", .09, (96, 70, 48), (60, 44, 32), (24, 20, 18), "Lontra canadensis (North American river otter)",
                              **dict(MUST, belly=(150, 120, 92), muzzle_c=(170, 150, 126))),
    "pred_ocelot": _quad(2.2, .2, .19, .045, .045, "cat", .1, (200, 160, 100), (36, 30, 24), (40, 30, 26), "Leopardus pardalis (ocelot)",
                         **dict(CAT, coat="clouds", coat_n=12, belly=(240, 232, 214))),
    "pred_giant_otter": _quad(3.6, .08, .18, .05, .015, "lizard", .1, (86, 62, 44), (52, 38, 28), (24, 20, 18), "Pteronura brasiliensis (giant otter)",
                              **dict(MUST, fore=(220, 200, 170))),
    "pred_bush_dog": _quad(1.8, .12, .22, .06, .035, "stub", .11, (120, 78, 44), (60, 40, 26), (24, 20, 18), "Speothos venaticus (bush dog)",
                           **dict(DOG, tail="stub", ear_pointed=False, fore=(190, 140, 84))),
    "pred_culpeo": _quad(2.6, .25, .22, .08, .06, "brush", .09, (176, 120, 76), (60, 54, 50), (30, 24, 20), "Lycalopex culpaeus (culpeo)",
                         **dict(DOG, belly=(226, 210, 186), tail_tip=(40, 34, 30), fore=(150, 140, 130))),
    "pred_spotted_quoll": _quad(1.6, .12, .22, .06, .05, "cat", .09, (110, 70, 46), (240, 236, 228), (40, 30, 26),
                                "Dasyurus maculatus (spotted-tailed quoll)", **dict(CAT, coat="spots", coat_n=12, muzzle=.35, tail_w=0.8)),
    "pred_nile_crocodile": _quad(8.0, .07, .28, .05, .004, "lizard", .09, (96, 100, 66), (60, 62, 44), (40, 40, 30),
                                 "Crocodylus niloticus (Nile crocodile)", **dict(CROC, belly=(206, 196, 150))),
    "pred_american_alligator": _quad(7.0, .07, .27, .06, .004, "lizard", .09, (52, 56, 46), (30, 32, 28), (30, 30, 26),
                                     "Alligator mississippiensis (American alligator)", **dict(CROC, belly=(190, 186, 160))),
    "pred_saltwater_crocodile": _quad(9.0, .07, .28, .05, .004, "lizard", .09, (110, 108, 76), (66, 64, 46), (40, 40, 30),
                                      "Crocodylus porosus (saltwater crocodile)", **dict(CROC, belly=(214, 206, 168))),
    "pred_black_caiman": _quad(7.0, .07, .27, .055, .004, "lizard", .09, (40, 40, 36), (24, 24, 22), (24, 24, 22),
                               "Melanosuchus niger (black caiman)", **dict(CROC, belly=(180, 174, 140), coat="stripes", coat_n=8)),
}
for _k, _v in _PRED_QUADS.items():
    _v.setdefault("legs_c", tuple(int(c * 0.9) for c in _v["fur"]))   # 다리는 털색 기본(검은 다리 방지)
QUADS.update(_PRED_QUADS)
BIRDS.update({
    "pred_harpy_eagle": _bird(3.2, 6.4, .1, .7, .2, "broad", "talon", (238, 236, 230), (60, 62, 66), (150, 152, 156), (64, 66, 70),
                              (30, 30, 34), (70, 72, 76), (40, 40, 44), (226, 190, 70), (120, 80, 40), "Harpia harpyja (harpy eagle)"),
    "pred_eagle_owl": _bird(2.4, 5.0, .06, .7, .14, "broad", "talon", (196, 146, 84), (120, 84, 50), (150, 104, 62), (126, 88, 54),
                            (70, 50, 32), (120, 84, 50), (40, 36, 32), (200, 170, 120), (240, 130, 30), "Bubo bubo (Eurasian eagle-owl)"),
    "pred_secretary_bird": _bird(3.0, 6.6, .08, .6, .5, "broad", "talon", (236, 236, 232), (180, 184, 188), (200, 204, 208), (170, 174, 178),
                                 (24, 24, 26), (30, 30, 32), (60, 60, 64), (230, 160, 110), (90, 70, 50),
                                 "Sagittarius serpentarius (secretarybird)", neck=.12),
    "pred_wedge_tailed_eagle": _bird(3.2, 7.2, .1, .6, .18, "broad", "talon", (60, 46, 34), (50, 38, 28), (70, 54, 40), (54, 42, 30),
                                     (30, 24, 20), (60, 46, 34), (226, 214, 190), (226, 214, 190), (120, 80, 40), "Aquila audax (wedge-tailed eagle)"),
})
SPECIES.update({
    "pred_southern_african_python": dict(SPECIES["am_anaconda"], like="am_anaconda", length=7.0, back=(120, 100, 70), flank=(150, 128, 92),
                                         belly=(220, 206, 170), accent=(50, 36, 24), scientific="Python natalensis (southern African rock python)"),
    "pred_eastern_brown_snake": dict(SPECIES["am_anaconda"], like="zoo_sea_snake", length=3.0, blotches=False, back=(130, 96, 60),
                                     flank=(150, 112, 72), belly=(214, 196, 150), accent=(90, 64, 40), scientific="Pseudonaja textilis (eastern brown snake)"),
    "pred_longfin_eel": dict(SPECIES["am_anaconda"], like="zoo_sea_snake", length=3.0, blotches=False, back=(60, 64, 46), flank=(90, 92, 70),
                             belly=(190, 186, 160), accent=(40, 40, 30), scientific="Anguilla dieffenbachii (New Zealand longfin eel)"),
    "pred_australian_fur_seal": dict(SPECIES["zoo_seal"], like="zoo_dugong", length=7.0, back=(90, 76, 60), flank=(116, 98, 78),
                                     belly=(150, 130, 104), scientific="Arctocephalus pusillus doriferus (Australian fur seal)"),
})


# --------------------------------------------------------------------------- six-legged insects (HEXA) ---
# [거대 곤충 보스 지시서 docs/discoveries/GIANT_INSECT_BOSSES.md] Root → Thorax → Head / Abdomen, 독립 다리 3쌍(대퇴·경절·부절),
# 더듬이 1쌍, 필요한 형만 큰턱·날개. 범용 ARTHRO(4쌍)나 새 깃 채널을 복사하지 않는다. Monsters/insect_<형> 만(정상 크기 곤충 금지).
def hexa_layout(sp):
    L = sp["length"]
    hl, tl, al = sp["head"] * L, sp["thorax"] * L, sp["abdomen"] * L
    total = hl + tl + al
    y_head1 = total / 2
    y_head0 = y_head1 - hl
    y_th0 = y_head0 - tl
    y_ab1 = y_th0 - (sp.get("waist", 0.0) * L)
    y_ab0 = y_ab1 - al
    cz = sp["stance"] * L
    return dict(L=L, hl=hl, tl=tl, al=al, yh1=y_head1, yh0=y_head0, yt0=y_th0, ya1=y_ab1, ya0=y_ab0, cz=cz)


def hexa_legs(sp, P):
    """six legs: [(side, pair, coxa, knee, foot, toe)]"""
    L, cz = P["L"], P["cz"]
    tr = sp["thorax_r"] * L
    out = []
    for pair in range(3):
        y = P["yh0"] - P["tl"] * (0.2 + 0.32 * pair)
        fem, tib = sp["legs"][pair]
        spread = sp.get("spread", 1.0)
        for s in (-1, 1):
            coxa = Vector((s * tr * 0.7, y, cz - tr * 0.4))
            if pair == 0 and sp.get("raptorial"):     # 사마귀 앞다리: 앞으로 들어 접은 낫
                knee = coxa + Vector((s * 0.05 * L, fem * L * 0.75, fem * L * 0.55))
                foot = knee + Vector((s * 0.02 * L, -tib * L * 0.35, -tib * L * 0.8))
                toe = foot + Vector((0, 0.04 * L, 0.03 * L))
            else:
                fwd = (0.6, 0.0, -0.55)[pair] * fem * L
                knee = coxa + Vector((s * fem * L * 0.75 * spread, fwd, fem * L * (0.5 if not sp.get("jumper") or pair < 2 else 0.85)))
                if sp.get("jumper") and pair == 2:    # 메뚜기 뒷다리: 높게 접힌 무릎, 뒤로 뻗은 경절
                    foot = Vector((s * (tr + fem * L * 0.5), knee.y - tib * L * 0.85, 0.03 * L))
                else:
                    foot = Vector((s * (tr * 0.7 + (fem * 0.75 * spread + tib * 0.45) * L), knee.y + fwd * 0.4, 0.02 * L))
                toe = foot + Vector((s * 0.05 * L, (0.05, 0.02, -0.05)[pair] * L, -0.015 * L))
            out.append((s, pair, coxa, knee, foot, toe))
    return out


def hexa_texture(sp, res=1024):
    v, u = np.mgrid[0:res, 0:res] / (res - 1)
    c = lambda k: np.array(sp[k], dtype=float) / 255.0
    rng = np.random.default_rng(sum(map(ord, sp["name"])))
    fine = smooth(rng.normal(0, 1, (res, res)), 1)
    blot = smooth(rng.normal(0, 1, (res, res)), 8)
    ub = u / 0.5
    up = 0.5 - 0.5 * np.cos(ub * 2 * np.pi)
    body = c("body") * (1 + 0.1 * blot[..., None])
    body = body * (1 - 0.35 * (1 - up))[..., None] + c("belly") * (0.35 * (1 - up))[..., None]
    height = 0.15 * fine
    seg = np.abs(((v * sp.get("segments", 14)) % 1) - 0.5) > 0.44      # 마디 경계
    body = np.where((seg & (v > 0.4))[..., None], body * 0.7, body)
    height = height - 0.6 * (seg & (v > 0.4))
    if sp.get("bands"):        # 말벌·반딧불이 띠
        band = (np.floor(v * sp.get("segments", 14)) % 2 == 0) & (v > 0.45)
        body = np.where(band[..., None], c("accent"), body)
    if sp.get("glow"):         # 반딧불이 배 끝 발광
        body = np.where((v > 0.88)[..., None], c("accent") * 1.0, body)
    if sp.get("sheen"):        # 딱지날개 금속 광택 줄
        streak = (np.abs(((ub * 10) % 1) - 0.5) < 0.05) & (up > 0.5) & (v > 0.4)
        body = np.where(streak[..., None], body * 1.35 + 0.05, body)
        height = height + 0.4 * streak
    if sp.get("spots"):
        cell = np.hypot((ub * 10) % 1 - 0.5, (v * 16 + np.floor(ub * 10) * 0.5) % 1 - 0.5)
        body = np.where(((cell < 0.18) & (up > 0.4))[..., None], c("accent"), body)
    limb = c("legs_c") * (1 + 0.1 * blot[..., None])
    spines = (np.abs(((v * 30) % 1) - 0.5) < 0.08)
    limb = np.where(spines[..., None], limb * 0.6, limb)
    wing = c("wing") * (1 + 0.04 * fine[..., None])
    vein = (np.abs(((u * 60) % 1) - 0.5) < 0.06) | (np.abs(((v * 24 + np.sin(u * 20)) % 1) - 0.5) < 0.05)
    wing = np.where(vein[..., None], c("vein"), wing)
    col = np.where((u < 0.5)[..., None], body, np.where((u < 0.7)[..., None], limb, np.where((u < 0.97)[..., None], wing, c("eye_c"))))
    height = np.where(u < 0.5, height, np.where(u < 0.7, 0.4 * spines, np.where(u < 0.97, 0.5 * vein, 0.1)))
    return np.clip(col, 0, 1) ** 2.2, height


def build_hexa(sp):
    P = hexa_layout(sp)
    L, cz = P["L"], P["cz"]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tags = {}
    hr, tr, ar = sp["head_r"] * L, sp["thorax_r"] * L, sp["abd_r"] * L
    flat = sp.get("flat", 1.0)
    # head
    st = []
    for i in range(8):
        t = i / 7
        y = P["yh1"] - P["hl"] * t
        r = hr * math.sqrt(max(0.04, 1 - (2 * t - 1) ** 2)) * (1.0 + 0.1 * t)
        st.append((Vector((0, y, cz + 0.15 * hr * t)), r * sp.get("head_w", 1.0), r * 0.85))
    loft(bm, uv, tags, "head", st, 14, (0.0, 0.5, 0.0, 0.15))
    # thorax (mantis: thin prothorax neck)
    st = []
    pron = sp.get("pronotum", 0.0)
    for i in range(10):
        t = i / 9
        y = P["yh0"] - P["tl"] * t
        thin = 0.45 if (pron and t < pron) else 1.0
        r = tr * thin * (0.75 + 0.25 * math.sin(math.pi * min(1, t * 1.2)))
        st.append((Vector((0, y, cz)), r * flat, r))
    loft(bm, uv, tags, "thorax", st, 14, (0.0, 0.5, 0.15, 0.4))
    if sp.get("waist"):     # 개미·말벌 잘록 허리(마디)
        loft(bm, uv, tags, "abdomen", [(Vector((0, P["yt0"], cz)), tr * 0.25, tr * 0.25),
                                       (Vector((0, (P["yt0"] + P["ya1"]) / 2, cz + 0.02 * L)), tr * 0.35, tr * 0.4),
                                       (Vector((0, P["ya1"], cz)), tr * 0.22, tr * 0.22)], 8, (0.0, 0.5, 0.38, 0.42))
    # abdomen (lift = held up/curved, e.g. dragonfly long thin straight; antlion wide flat)
    st = []
    n_ab = 14
    for i in range(n_ab):
        t = i / (n_ab - 1)
        y = P["ya1"] - P["al"] * t
        prof = math.sin(math.pi * min(1.0, 0.15 + t * 0.95)) ** sp.get("abd_shape", 0.6)
        r = max(ar * prof, 0.012 * L)
        z = cz + sp.get("abd_lift", 0.0) * L * t * t
        st.append((Vector((0, y, z)), r * sp.get("abd_w", 1.0), r * sp.get("abd_h", 1.0)))
    loft(bm, uv, tags, "abdomen", st, 14, (0.0, 0.5, 0.42, 1.0))
    # eyes
    ey = P["yh1"] - P["hl"] * 0.35
    er = hr * sp.get("eye_r", 0.35)
    for s in (-1, 1):
        cen = Vector((s * hr * sp.get("head_w", 1.0) * 0.85, ey, cz + hr * 0.25))
        tube(bm, uv, [cen - Vector((s * er * 0.6, 0, 0)), cen, cen + Vector((s * er * 0.5, 0, 0))], [er * 0.7, er, er * 0.6],
             (0.975, 0.02, 0.4, 0.2), 10, "head", tags)
    # legs
    for s, pair, coxa, knee, foot, toe in hexa_legs(sp, P):
        tag = ("legL" if s < 0 else "legR") + str(pair)
        lr = sp.get("leg_r", 0.022) * L * (1.4 if (pair == 2 and sp.get("jumper")) else 1.0)
        tube(bm, uv, [coxa, coxa.lerp(knee, 0.5), knee], [lr * 1.2, lr * 1.3, lr], (0.5, 0.2, 0.0, 0.33), 6, tag, tags, cap=False)
        tube(bm, uv, [knee, knee.lerp(foot, 0.5), foot], [lr, lr * 0.8, lr * 0.6], (0.5, 0.2, 0.33, 0.33), 6, tag, tags, cap=False)
        tube(bm, uv, [foot, toe], [lr * 0.6, lr * 0.3], (0.5, 0.2, 0.66, 0.34), 5, tag, tags)
    # antennae
    base_y = P["yh1"] - P["hl"] * 0.15
    an = sp.get("antenna", 0.3) * L
    for s in (-1, 1):
        b0 = Vector((s * hr * 0.35, base_y, cz + hr * 0.6))
        mid = b0 + (Vector((s * 0.1 * an, 0.15 * an, 0.45 * an)) if sp.get("elbow") else Vector((s * 0.15 * an, 0.45 * an, 0.3 * an)))
        tip = mid + (Vector((s * 0.1 * an, 0.5 * an, -0.1 * an)) if sp.get("elbow") else Vector((s * 0.2 * an, 0.45 * an, 0.15 * an)))
        tube(bm, uv, [b0, mid, tip], [0.012 * L, 0.009 * L, 0.005 * L], (0.5, 0.2, 0.0, 1.0), 5, "antL" if s < 0 else "antR", tags)
    # mandibles
    md = sp.get("mandible", 0.0) * L
    if md:
        for s in (-1, 1):
            b0 = Vector((s * hr * 0.3, P["yh1"] - 0.02 * L, cz - hr * 0.2))
            pts = [b0, b0 + Vector((s * 0.35 * md, 0.5 * md, 0.05 * md)), b0 + Vector((s * 0.2 * md, 0.9 * md, 0.1 * md)),
                   b0 + Vector((-s * 0.15 * md, 1.05 * md, 0.08 * md))]
            tube(bm, uv, pts, [0.05 * md + 0.01 * L, 0.06 * md, 0.045 * md, 0.012 * L], (0.5, 0.2, 0.0, 1.0), 6, "mandL" if s < 0 else "mandR", tags)
    # wings
    wings = sp.get("wings")
    if wings:
        wl = sp.get("wing_len", 0.5) * L
        for k, (wy, wscale) in enumerate(((P["yh0"] - P["tl"] * 0.45, 1.0), (P["yh0"] - P["tl"] * 0.8, 0.9))[: (2 if wings != "one" else 1)]):
            for s in (-1, 1):
                before = set(bm.verts)
                if sp.get("wing_rest") == "spread":
                    o = (s * tr * 0.6, wy, cz + tr * 0.6)
                    outline = [(0, -0.04 * wl), (0.05 * wl, 0.4 * wl), (0.04 * wl, 0.95 * wl), (-0.03 * wl, 1.0 * wl), (-0.09 * wl, 0.6 * wl),
                               (-0.08 * wl, 0.1 * wl)]
                    outline = [(cc * wscale, ss * wscale) for cc, ss in outline]
                    foil(bm, uv, o, (0, 1, 0), (s, 0, 0.05), outline if s > 0 else outline[::-1], 0.004 * L, n=12, lite=True,
                         uvbox=(0.72, 0.96, 0.0, 1.0))
                else:   # folded tent over the abdomen
                    o = (s * tr * 0.3, wy, cz + tr * 0.75)
                    outline = [(0, 0), (-0.3 * wl, 0.18 * wl), (-0.95 * wl, 0.22 * wl), (-1.05 * wl, 0.12 * wl), (-0.6 * wl, 0.02 * wl)]
                    outline = [(cc * wscale, ss * wscale) for cc, ss in outline]
                    foil(bm, uv, o, (0, 1, 0), (s, 0, -0.55), outline if s > 0 else outline[::-1], 0.004 * L, n=12, lite=True,
                         uvbox=(0.72, 0.96, 0.0, 1.0))
                for vv in bm.verts:
                    if vv not in before:
                        tags[vv] = ("wingL" if s < 0 else "wingR") + ("f" if k == 0 else "h")
    sp["_hexa"] = P
    return bm, uv, cz, tags


def build_hexa_rig(sp, cz):
    P = sp["_hexa"]
    L = P["L"]
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        if (b.tail - b.head).length < 1e-4:
            b.tail = b.head + Vector((0, 0.01, 0))
        if parent:
            b.parent = eb[parent]
    bone("Root", (0, 0, 0), (0, 0.05 * L, 0))
    bone("Thorax", (0, P["yt0"], cz), (0, P["yh0"], cz), "Root")
    bone("Head", (0, P["yh0"], cz), (0, P["yh1"], cz), "Thorax")
    am = (P["ya1"] + P["ya0"]) / 2
    bone("Abdomen1", (0, P["yt0"], cz), (0, am, cz + sp.get("abd_lift", 0) * L * 0.25), "Thorax")
    bone("Abdomen2", (0, am, cz + sp.get("abd_lift", 0) * L * 0.25), (0, P["ya0"], cz + sp.get("abd_lift", 0) * L), "Abdomen1")
    for s, pair, coxa, knee, foot, toe in hexa_legs(sp, P):
        side = "L" if s < 0 else "R"
        bone(f"Leg{side}{pair}_Femur", coxa, knee, "Thorax")
        bone(f"Leg{side}{pair}_Tibia", knee, foot, f"Leg{side}{pair}_Femur")
        bone(f"Leg{side}{pair}_Tarsus", foot, toe, f"Leg{side}{pair}_Tibia")
    hr = sp["head_r"] * L
    base_y = P["yh1"] - P["hl"] * 0.15
    an = sp.get("antenna", 0.3) * L
    for s, side in ((-1, "L"), (1, "R")):
        b0 = Vector((s * hr * 0.35, base_y, cz + hr * 0.6))
        mid = b0 + (Vector((s * 0.1 * an, 0.15 * an, 0.45 * an)) if sp.get("elbow") else Vector((s * 0.15 * an, 0.45 * an, 0.3 * an)))
        tip = mid + (Vector((s * 0.1 * an, 0.5 * an, -0.1 * an)) if sp.get("elbow") else Vector((s * 0.2 * an, 0.45 * an, 0.15 * an)))
        bone(f"Ant{side}1", b0, mid, "Head")
        bone(f"Ant{side}2", mid, tip, f"Ant{side}1")
        md = sp.get("mandible", 0.0) * L
        if md:
            m0 = Vector((s * hr * 0.3, P["yh1"] - 0.02 * L, cz - hr * 0.2))
            bone(f"Mandible{side}", m0, m0 + Vector((s * 0.2 * md, 0.9 * md, 0.1 * md)), "Head")
        if sp.get("wings"):
            tr = sp["thorax_r"] * L
            for k, wy in enumerate((P["yh0"] - P["tl"] * 0.45, P["yh0"] - P["tl"] * 0.8)[: (2 if sp["wings"] != "one" else 1)]):
                w0 = Vector((s * tr * 0.5, wy, cz + tr * 0.7))
                w1 = w0 + (Vector((s * 0.5 * sp.get("wing_len", 0.5) * L, 0, 0)) if sp.get("wing_rest") == "spread"
                           else Vector((s * 0.1 * L, -0.4 * sp.get("wing_len", 0.5) * L, 0)))
                bone(f"Wing{side}{'f' if k == 0 else 'h'}", w0, w1, "Thorax")
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def hexa_parts(sp):
    parts = {"head": ["Head"], "thorax": ["Thorax"], "abdomen": ["Abdomen1", "Abdomen2"]}
    for side in "LR":
        for pair in range(3):
            parts[f"leg{side}{pair}"] = [f"Leg{side}{pair}_Femur", f"Leg{side}{pair}_Tibia", f"Leg{side}{pair}_Tarsus"]
        parts["ant" + side] = [f"Ant{side}1", f"Ant{side}2"]
        parts["mand" + side] = [f"Mandible{side}"] if sp.get("mandible") else ["Head"]
        for k in "fh":
            parts[f"wing{side}{k}"] = [f"Wing{side}{k}"] if sp.get("wings") else ["Thorax"]
    return parts


def hexa_motion(arm, sp):
    L = sp["length"]
    names = {b.name for b in arm.data.bones}
    clip = lambda name, frames, fn, markers=(): key_clip(arm, name, frames, lambda f: world_pose(arm, {k: v for k, v in fn(f).items()
                                                                                                    if k.startswith("__") or k in names}), markers)
    A = {("L", 0), ("R", 1), ("L", 2)}     # 삼각 보행 묶음

    def gait(f, n, amp=22, back=False):
        spec = {}
        for side, s in (("L", -1), ("R", 1)):
            for pair in range(3):
                ph = 2 * math.pi * f / n + (0 if (side, pair) in A else math.pi)
                swing = amp * math.sin(ph) * (-1 if back else 1)
                lift = max(0.0, math.cos(ph)) * amp * 0.7
                spec[f"Leg{side}{pair}_Femur"] = [(Z3, swing * -s), (Y3, -s * lift)]
                spec[f"Leg{side}{pair}_Tibia"] = [(Y3, s * lift * 0.5)]
        spec["Abdomen1"] = [(Z3, 2 * math.sin(2 * math.pi * f / n))]
        spec["AntL1"] = [(X3, 6 * math.sin(2 * math.pi * f / n))]
        spec["AntR1"] = [(X3, -6 * math.sin(2 * math.pi * f / n))]
        return spec

    def raise_front(k, mand=0.0):
        spec = {"Thorax": [(X3, -14 * k)], "Head": [(X3, -6 * k)], "LegL0_Femur": [(Y3, 30 * k)], "LegR0_Femur": [(Y3, -30 * k)],
                "AntL1": [(X3, -15 * k)], "AntR1": [(X3, -15 * k)],
                "MandibleL": [(Z3, -mand)], "MandibleR": [(Z3, mand)], "WingLf": [(Y3, 10 * k)], "WingRf": [(Y3, -10 * k)]}
        return spec
    clip("Idle", range(0, 121, 10), lambda f: {"Abdomen1": [(X3, 2 * math.sin(2 * math.pi * f / 60))],
                                               "AntL1": [(X3, 8 * math.sin(2 * math.pi * f / 40)), (Z3, 5 * math.sin(2 * math.pi * f / 70))],
                                               "AntR1": [(X3, 8 * math.sin(2 * math.pi * f / 40 + 1)), (Z3, -5 * math.sin(2 * math.pi * f / 70))]})
    clip("Idle_Look", range(0, 73, 6), lambda f: {"Head": [(Z3, 20 * math.sin(math.pi * f / 72))], "Thorax": [(Z3, 6 * math.sin(math.pi * f / 72))]})
    clip("Walk", range(0, 37, 3), lambda f: gait(f, 36), [(0, "Step"), (18, "Step")])
    clip("Run", range(0, 19, 2), lambda f: gait(f, 18, 30), [(0, "Step"), (9, "Step")])
    clip("Retreat", range(0, 37, 3), lambda f: {**gait(f, 36, 22, back=True), "__root_loc": (0, -0.1 * L * f / 36, 0)})
    clip("Alert", range(0, 25, 4), lambda f: raise_front(min(1, f / 10), 15 * min(1, f / 10)))
    clip("Threat", range(0, 31, 3), lambda f: {**raise_front(1.0, 25 * abs(math.sin(math.pi * f / 10))),
                                               "Abdomen1": [(X3, -10 * math.sin(math.pi * f / 30))]}, [(6, "Roar")])
    clip("Anticipation", range(0, 25, 3), lambda f: {**raise_front(min(1, f / 12) * 1.3, 35 * min(1, f / 12)),
                                                     "__root_loc": (0, -0.06 * L * min(1, f / 12), -0.03 * L * min(1, f / 12))})

    def strike(f, n=12):
        k = min(1, f / 4)
        spec = raise_front(1.3 * (1 - k), 35 * (1 - k))
        spec["Thorax"] = [(X3, 18 * k)]
        spec["LegL0_Femur"] = [(Z3, 40 * k), (Y3, 10 * (1 - k))]
        spec["LegR0_Femur"] = [(Z3, -40 * k), (Y3, -10 * (1 - k))]
        spec["__root_loc"] = (0, 0.14 * L * k, 0)
        return spec
    clip("Commit", range(0, 13, 2), strike, [(4, "Hit")])
    clip("Contact", range(0, 13, 2), lambda f: strike(12))
    clip("Recover", range(0, 25, 3), lambda f: {**{k: [(ax, d * (1 - f / 24)) for ax, d in v] for k, v in strike(12).items() if not k.startswith("__")},
                                                "__root_loc": (0, 0.14 * L * (1 - f / 24), 0)})
    clip("Stagger", range(0, 25, 3), lambda f: {"Thorax": [(Y3, 14 * math.sin(math.pi * f / 6) * (1 - f / 24))],
                                                "Head": [(Z3, 10 * math.sin(math.pi * f / 4))], **{f"Leg{s}{p}_Femur": [(Y3, 12 * math.sin(math.pi * f / 5))] for s in "LR" for p in range(3)}})

    def attack(f):
        if f < 14:
            return {**raise_front(min(1, f / 10) * 1.3, 35 * min(1, f / 10)), "__root_loc": (0, -0.05 * L * min(1, f / 10), 0)}
        if f < 22:
            return strike(f - 14)
        return {**{k: [(ax, d * max(0.0, 1 - (f - 22) / 14)) for ax, d in v] for k, v in strike(12).items() if not k.startswith("__")},
                "__root_loc": (0, 0.14 * L * max(0.0, 1 - (f - 22) / 14), 0)}
    clip("Attack", range(0, 37, 2), attack, [(18, "Hit")])
    clip("Hit", range(0, 13, 2), lambda f: {"Thorax": [(X3, -10 * math.sin(math.pi * f / 12))], "Abdomen1": [(X3, 8 * math.sin(math.pi * f / 12))]})
    clip("Flee_Start", range(0, 13, 2), lambda f: {**gait(f, 12, 34, back=True), "__root_loc": (0, -0.08 * L * f / 12, 0)})

    def death(f):
        k = min(1, f / 30)
        spec = {"Root": [(Y3, 175 * k)], "__root_loc": (0, 0, sp["stance"] * L * 1.6 * math.sin(math.pi * min(1, k)) * 0.4 + 0.0)}
        for side, s in (("L", -1), ("R", 1)):
            for p in range(3):
                spec[f"Leg{side}{p}_Femur"] = [(Y3, s * 35 * k)]
                spec[f"Leg{side}{p}_Tibia"] = [(Y3, s * 50 * k)]
        return spec
    clip("Death", range(0, 49, 4), death)
    if sp.get("wings"):
        flap = lambda f, a=45: {"WingLf": [(Y3, a * math.sin(2 * math.pi * f / 4))], "WingRf": [(Y3, -a * math.sin(2 * math.pi * f / 4))],
                                "WingLh": [(Y3, a * math.sin(2 * math.pi * f / 4 + 1.2))], "WingRh": [(Y3, -a * math.sin(2 * math.pi * f / 4 + 1.2))]}
        clip("Takeoff", range(0, 25, 2), lambda f: {**flap(f), "__root_loc": (0, 0, 0.25 * L * (f / 24) ** 2)})
        clip("Flight", range(0, 25, 2), lambda f: {**flap(f), "__root_loc": (0, 0, 0.25 * L + 0.02 * L * math.sin(2 * math.pi * f / 24))})
        clip("Land", range(0, 25, 2), lambda f: {**flap(f, 45 * (1 - f / 24)), "__root_loc": (0, 0, 0.25 * L * (1 - f / 24) ** 2)})
    if sp.get("burrow"):
        clip("Emerge", range(0, 31, 3), lambda f: {"__root_loc": (0, 0, -0.35 * L * (1 - f / 30)), "Thorax": [(X3, -10 * math.sin(math.pi * f / 30))]})
        clip("Withdraw", range(0, 31, 3), lambda f: {"__root_loc": (0, 0, -0.35 * L * f / 30)})


def _insect(length, head, thorax, abdomen, head_r, thorax_r, abd_r, stance, legs, body, belly, legs_c, wing, vein, accent, sci, **kw):
    d = dict(plan="hexa", length=length, head=head, thorax=thorax, abdomen=abdomen, head_r=head_r, thorax_r=thorax_r, abd_r=abd_r,
             stance=stance, legs=legs, body=body, belly=belly, wing=wing, vein=vein, accent=accent, eye_c=(24, 22, 20),
             scientific=sci)
    d["legs"] = legs   # 다리 치수(색은 legs_c)
    d["legs_c"] = legs_c
    d.update(kw)
    return d


INSECTS = {
    "insect_mantis": _insect(9.0, .1, .38, .52, .07, .045, .07, .16, [(.2, .2), (.12, .15), (.14, .18)], (96, 132, 70), (150, 170, 110),
                             (110, 140, 80), (180, 200, 150), (110, 130, 90), (150, 110, 70), "Mantodea (giant mantis motif)",
                             raptorial=True, pronotum=0.55, head_w=1.5, eye_r=0.45, antenna=0.2, wings="two", wing_rest="folded", wing_len=0.45,
                             abd_shape=0.8, segments=10),
    "insect_stag_beetle": _insect(8.0, .18, .22, .6, .09, .14, .16, .14, [(.14, .14), (.14, .15), (.15, .16)], (92, 40, 28), (60, 30, 22),
                                  (50, 28, 22), (90, 60, 40), (40, 24, 18), (120, 60, 40), "Lucanus cervus (stag beetle motif)",
                                  mandible=0.32, antenna=0.12, elbow=True, sheen=True, abd_w=1.15, abd_h=0.75, abd_shape=0.4, segments=6),
    "insect_ground_beetle": _insect(7.0, .14, .22, .64, .07, .12, .15, .16, [(.17, .2), (.18, .22), (.2, .25)], (30, 30, 46), (24, 24, 30),
                                    (26, 26, 32), (60, 60, 80), (20, 20, 30), (110, 60, 160), "Carabidae (ground beetle motif)",
                                    mandible=0.1, antenna=0.3, sheen=True, abd_w=1.1, abd_h=0.7, abd_shape=0.45, segments=8),
    "insect_paper_wasp": _insect(7.5, .14, .26, .48, .08, .09, .1, .17, [(.14, .16), (.15, .18), (.17, .2)], (40, 34, 28), (220, 180, 40),
                                 (210, 170, 40), (200, 190, 160), (90, 80, 60), (230, 190, 40), "Polistes (paper wasp motif)",
                                 bands=True, waist=0.08, antenna=0.25, elbow=True, wings="two", wing_rest="folded", wing_len=0.5,
                                 mandible=0.05, segments=8),
    "insect_dragonfly": _insect(10.0, .08, .2, .72, .07, .06, .03, .1, [(.06, .07), (.07, .08), (.08, .09)], (40, 110, 150), (90, 150, 170),
                                (50, 50, 50), (210, 230, 240), (80, 100, 110), (230, 200, 60), "Anisoptera (dragonfly motif)",
                                eye_r=0.7, head_w=1.3, antenna=0.04, wings="two", wing_rest="spread", wing_len=0.55, abd_shape=0.2, segments=10),
    "insect_locust": _insect(8.0, .14, .3, .56, .08, .08, .07, .14, [(.12, .13), (.13, .14), (.32, .34)], (140, 120, 60), (180, 160, 90),
                             (150, 120, 60), (180, 160, 110), (110, 90, 60), (120, 80, 40), "Acrididae (locust motif)",
                             jumper=True, antenna=0.2, wings="two", wing_rest="folded", wing_len=0.6, spots=True, segments=10),
    "insect_worker_ant": _insect(7.0, .22, .3, .4, .1, .07, .12, .18, [(.2, .22), (.22, .24), (.24, .26)], (120, 46, 30), (90, 36, 26),
                                 (100, 40, 28), (180, 160, 140), (60, 30, 20), (140, 60, 40), "Formicidae (worker ant motif)",
                                 waist=0.08, elbow=True, antenna=0.3, mandible=0.12, segments=6),
    "insect_stick_insect": _insect(11.0, .06, .34, .6, .04, .03, .03, .14, [(.22, .24), (.2, .22), (.24, .26)], (110, 100, 70),
                                   (140, 130, 100), (110, 100, 70), (150, 140, 110), (90, 80, 60), (90, 70, 50), "Phasmatodea (stick insect motif)",
                                   antenna=0.4, leg_r=0.01, abd_shape=0.15, segments=14, spread=1.3),
    "insect_antlion_larva": _insect(6.0, .18, .18, .64, .1, .1, .22, .09, [(.1, .1), (.1, .11), (.11, .12)], (150, 120, 80), (120, 96, 66),
                                    (130, 100, 70), (150, 130, 100), (110, 90, 60), (90, 70, 50), "Myrmeleontidae larva (antlion motif)",
                                    mandible=0.35, antenna=0.05, abd_w=1.5, abd_h=0.65, abd_shape=0.5, burrow=True, spots=True, segments=8),
    "insect_cicada": _insect(7.0, .16, .3, .54, .12, .13, .13, .14, [(.1, .1), (.11, .12), (.12, .13)], (60, 70, 50), (130, 120, 90),
                             (70, 70, 50), (200, 210, 200), (60, 70, 50), (40, 160, 90), "Cicadidae (cicada motif)",
                             head_w=1.5, eye_r=0.4, antenna=0.05, wings="two", wing_rest="folded", wing_len=0.75, segments=8),
    "insect_firefly": _insect(6.0, .14, .26, .6, .07, .08, .08, .14, [(.12, .13), (.13, .14), (.14, .15)], (40, 36, 34), (200, 130, 70),
                              (40, 36, 34), (60, 56, 50), (30, 28, 26), (250, 240, 120), "Lampyridae (firefly motif)",
                              antenna=0.22, glow=True, wings="two", wing_rest="folded", wing_len=0.55, segments=8),
    "insect_termite_soldier": _insect(6.5, .3, .2, .5, .12, .07, .11, .14, [(.12, .13), (.13, .14), (.14, .15)], (200, 120, 50),
                                      (236, 226, 200), (220, 200, 170), (230, 220, 200), (190, 170, 140), (170, 90, 40),
                                      "Termitidae soldier (termite motif)", mandible=0.28, antenna=0.15, head_w=1.1, abd_shape=0.5, segments=8),
}


# --------------------------------------------------------------------------- main ---
def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--species", required=True, choices=sorted(SPECIES) + sorted(BIRDS) + sorted(CRUSTS) + sorted(QUADS) + sorted(CHAINS) + sorted(INSECTS))
    ap.add_argument("--out", default="build/animals")
    ap.add_argument("--preview", action="store_true")
    a = ap.parse_args(argv)
    bird = a.species in BIRDS
    crust = (CRUSTS.get(a.species) or QUADS.get(a.species) or CHAINS.get(a.species) or INSECTS.get(a.species) or {}).get("plan")  # arthro|shell|quad|chain|hexa|None
    base = (BIRDS if bird else CRUSTS if a.species in CRUSTS else QUADS if crust == "quad" else CHAINS if crust == "chain"
            else INSECTS if crust == "hexa" else SPECIES)[a.species]
    sp = dict(base, name=base.get("like", a.species))   # like: 원형 종의 문양·젖음 규칙을 그대로 쓴다
    # [바이브 자율 튜닝] AI 없이 점수로 고른 수치(tools/vibe_tuned/animal.json)와 시험용 VIBE_TUNE(JSON)을 얹는다.
    try:
        tuned = json.loads((Path(__file__).resolve().parent / "vibe_tuned" / "animal.json").read_text()).get(a.species, {})
    except (OSError, ValueError):
        tuned = {}
    for k, v in {**tuned.get("params", {}), **json.loads(os.environ.get("VIBE_TUNE") or "{}")}.items():
        if k in sp and isinstance(sp[k], (int, float)) and not isinstance(sp[k], bool) and isinstance(v, (int, float)):
            sp[k] = v
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS

    if bird or crust:
        bm, uv, cz, tags = (build_bird if bird else build_lobster if crust == "arthro" else build_quad if crust == "quad"
                            else build_chain if crust == "chain" else build_hexa if crust == "hexa" else build_oyster)(sp)
        bm.verts.index_update()
        tags_by_index = {v.index: tags[v] for v in bm.verts}
    else:
        bm, uv, cz = build_body(sp)
        add_fins(bm, uv, sp, cz)
    me = bpy.data.meshes.new(a.species)
    bm.to_mesh(me)
    bm.free()
    body = bpy.data.objects.new(a.species, me)
    scene.collection.objects.link(body)
    skin, height = (bird_texture if bird else lobster_texture if crust == "arthro" else quad_texture if crust == "quad"
                    else chain_texture if crust == "chain" else hexa_texture if crust == "hexa" else oyster_texture if crust else build_texture)(sp)
    mr_arr, n_arr = detail_maps(sp, height)
    body.data.materials.append(material(image_from_array(a.species + "_skin", skin),
                                        image_from_array(a.species + "_mr", mr_arr), image_from_array(a.species + "_normal", n_arr)))

    arm = (build_bird_rig if bird else build_lobster_rig if crust == "arthro" else build_quad_rig if crust == "quad"
           else build_chain_rig if crust == "chain" else build_hexa_rig if crust == "hexa" else build_oyster_rig if crust else build_rig)(sp, cz)
    for o in scene.objects:
        o.select_set(False)
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    if bird:
        bpy.ops.object.parent_set(type="ARMATURE")
        bird_weights(body, arm, tags_by_index)
        bird_motion(arm, sp)
    elif crust:
        bpy.ops.object.parent_set(type="ARMATURE")
        parts = lobster_parts() if crust == "arthro" else quad_parts() if crust == "quad" else chain_parts(sp) if crust == "chain" else hexa_parts(sp) if crust == "hexa" else {"lower": ["Shell_Lower"], "upper": ["Shell_Upper"],
                                                             "flesh": ["Mantle", "Shell_Lower"]}
        part_weights(body, arm, tags_by_index, parts)
        (lobster_motion if crust == "arthro" else quad_motion if crust == "quad" else chain_motion if crust == "chain"
         else hexa_motion if crust == "hexa" else oyster_motion)(arm, sp)
    else:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        fill_unweighted(body, arm)
        add_motion(arm, sp)

    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    unweighted = sum(1 for v in body.data.vertices if not v.groups or max(g.weight for g in v.groups) < 1e-3)
    glb = out / f"{a.species}.glb"
    for o in scene.objects:
        o.select_set(o in (body, arm))
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_image_format="JPEG", export_jpeg_quality=90)
    # measure the exported file itself: these are the numbers the registrar checks
    raw = glb.read_bytes()
    doc = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
    tris = 0
    mapped = True
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            tris += doc["accessors"][prim["indices"]]["count"] // 3
            mat = doc["materials"][prim["material"]]
            pbr = mat.get("pbrMetallicRoughness", {})
            mapped &= ("baseColorTexture" in pbr and "metallicRoughnessTexture" in pbr and "normalTexture" in mat
                       and all(k in prim["attributes"] for k in ("JOINTS_0", "WEIGHTS_0", "TEXCOORD_0")))
    report = dict(species=a.species, length=sp["length"], triangles=tris, bones=len(doc["skins"][0]["joints"]),
                  clips=sorted(c["name"] for c in doc["animations"]), unweightedVertices=unweighted,
                  bytes=len(raw), fullyMapped=mapped, images=len(doc.get("images", [])), scientific=sp.get("scientific"))
    problems = []
    if not 1000 <= tris <= 3000:
        problems.append(f"triangles {tris} outside 1000-3000")
    if len(arm.data.bones) > 50:
        problems.append("more than 50 bones")
    if not mapped:
        problems.append("missing base colour / metal-roughness / normal maps or skin attributes")
    if len(raw) > 5_000_000:
        problems.append("over 5 MB")
    if unweighted:
        problems.append(f"{unweighted} unweighted vertices")
    need = {"Idle", "Idle_Look", "Alert", "Flee_Start", "Threat", "Attack", "Hit", "Death", "Walk", "Run"}
    need |= {"Peck", "Fly_Flap"} if bird else {"Sniff"} if crust == "arthro" else {"Graze", "Gallop"} if crust == "quad" else {"Swim_Slow"} if crust == "chain" else (
        {"Anticipation", "Commit", "Contact", "Recover", "Stagger", "Retreat"} | ({"Takeoff", "Flight", "Land"} if sp.get("wings") else set())
        | ({"Emerge", "Withdraw"} if sp.get("burrow") else set())) if crust == "hexa" else set() if crust else {"Swim_Slow"}
    if not need <= set(report["clips"]):
        problems.append("missing clips " + ",".join(sorted(need - set(report["clips"]))))
    report["problems"] = problems
    if a.preview:
        arm.animation_data.action = None  # rest pose: the exporter can leave the last clip (Death) applied
        for pb in arm.pose.bones:
            pb.rotation_euler = (0, 0, 0)
            pb.location = (0, 0, 0)
        bpy.context.scene.frame_set(1)
        preview(out / f"{a.species}.png", sp, cz)
        if bird or crust == "shell":  # also show the standing pose (folded wings / open shell)
            idle = bpy.data.actions["Idle"]
            arm.animation_data.action = idle
            bpy.context.scene.frame_set(1)
            preview(out / f"{a.species}.png", sp, cz, only="_idle")
    (out / f"{a.species}.json").write_text(json.dumps(report))
    print("VIBE_ANIMAL=" + json.dumps(report, separators=(",", ":")))
    if problems:
        sys.exit(1)


main()

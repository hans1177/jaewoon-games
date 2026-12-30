#!/usr/bin/env python3
"""무료 CC0 사진 재질(Poly Haven)을 게임용 묶음으로 굽는다.
 mat_color.png : 4x4칸(한 칸 512). 평균색을 빼서 회색 중심으로 맞춘 '무늬만' 사진 → 나라별 벽 색을 그대로 입힐 수 있다.
 mat_normal.png: RG=요철, B=거칠기.   sky_*.webp: 사진 하늘(수평선 위쪽만).   leaf_*.png: 잎 무더기(직접 그림).
사용: python3 -I tools/photo_materials.py <재질폴더> <하늘폴더> <출력폴더>"""
import sys, math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
T, H, O = map(Path, sys.argv[1:4]); S = 512
LAYERS = ["beige_wall_001", "BRICK", "raw_plank_wall", "grey_roof_tiles_02", "clay_roof_tiles_02", "thatch_roof_angled", "old_stone_wall", "cobblestone_floor_04",
          "aerial_grass_rock", "cliff_side", "coast_sand_01", "mossy_stone_wall", "leafy_grass", "roof_slates_02", "rough_linen", "medieval_wood"]
KEEP = {8: .6, 12: .8, 7: .6, 11: .6}          # 색 변화를 얼마나 남길지(이끼·풀은 남긴다)
col, nor = Image.new("RGB", (S*4, S*4)), Image.new("RGB", (S*4, S*4))
for i, n in enumerate(LAYERS):
    if n == "BRICK": n = next(p.name[:-9] for p in sorted(T.glob("*brick*_diff.jpg")))
    d = np.asarray(Image.open(T/f"{n}_diff.jpg").convert("RGB").resize((S, S), Image.LANCZOS), np.float32) / 255
    lin = d ** 2.2; g = lin.mean(2, keepdims=True)
    k = KEEP.get(i, .35)
    m = (g / g.mean()) * (1 - k) + (lin / lin.mean((0, 1))) * k
    if i in (0, 14): m = 1 + (m - 1) * 2.2                               # 회벽·천은 무늬가 약해서 키운다
    out = np.clip(m * .5, 0, 1) ** (1 / 2.2)
    x, y = i % 4 * S, i // 4 * S
    col.paste(Image.fromarray((out * 255).astype("uint8")), (x, y))
    nn = np.asarray(Image.open(T/f"{n}_nor_gl.jpg").convert("RGB").resize((S, S), Image.LANCZOS)).copy()
    nn[..., 2] = np.asarray(Image.open(T/f"{n}_rough.jpg").convert("L").resize((S, S), Image.LANCZOS))
    nor.paste(Image.fromarray(nn), (x, y))
O.mkdir(parents=True, exist_ok=True)
col.save(O/"mat_color.webp", quality=88); nor.save(O/"mat_normal.webp", quality=88)
for name, src in {"fair": "kloppenheim_06_puresky", "sunny": "kloofendal_48d_partly_cloudy_puresky", "rain": "kloofendal_overcast_puresky", "dusk": "belfast_sunset_puresky"}.items():
    im = Image.open(H/f"{src}.png").convert("RGB")
    im.filter(ImageFilter.ModeFilter(5)).save(O/f"sky_{name}.webp", quality=84)      # 붓으로 찍은 듯 살짝 뭉갬
rng = random.Random(7)
def leaf(kind):
    N = 1024; im = Image.new("RGBA", (N, N), (70, 96, 44, 0)); dr = ImageDraw.Draw(im); L = []
    for _ in range({"round": 980, "pine": 420, "cypress": 1300}[kind]):
        a, r = rng.random() * math.tau, (math.sqrt(rng.random()) if kind != "round" else rng.random() ** .72) * N * .47
        if kind == "cypress": x, y = N/2 + math.cos(a) * r * .8, N/2 + math.sin(a) * r
        else: x, y = N/2 + math.cos(a) * r, N/2 + math.sin(a) * r * .82
        L.append((rng.random(), x, y))
    for z, x, y in sorted(L):
        b = .42 + .62 * z + .16 * (1 - y / N); v = rng.uniform(-10, 10)
        if kind == "pine":
            t = rng.uniform(-.5, .5) + (math.pi if x < N/2 else 0); ln = rng.uniform(60, 110)
            for q in range(26):
                f = q / 25; bx, by = x + math.cos(t) * ln * f, y + math.sin(t) * ln * f
                for sd in (-1, 1):
                    e = t + sd * .9; w = 26 * (1 - f * .5)
                    dr.line((bx, by, bx + math.cos(e) * w, by + math.sin(e) * w), fill=(int((62+v)*b), int((92+v)*b), int(56*b), 255), width=3)
        else:
            s = rng.uniform(13, 26) if kind == "round" else rng.uniform(8, 16); t = rng.random() * math.tau if kind == "round" else rng.uniform(-2.1, -1.0)
            c, n = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
            pts = [(x + c[0]*s*u + n[0]*s*w, y + c[1]*s*u + n[1]*s*w) for u, w in ((-1, 0), (-.3, .45), (.4, .38), (1.1, 0), (.4, -.38), (-.3, -.45))]
            g = (int((104+v)*b), int((132+v)*b), int(58*b), 255) if kind == "round" else (int((66+v)*b), int((92+v)*b), int(48*b), 255)
            dr.polygon(pts, fill=g); dr.line((pts[0], pts[3]), fill=tuple(min(255, int(q*1.25)) for q in g[:3]) + (255,), width=1)
    return im.resize((512, 512), Image.LANCZOS)
def frond():
    N = 1024; im = Image.new("RGBA", (N, N), (80, 110, 48, 0)); dr = ImageDraw.Draw(im)
    for q in range(90):
        f = q / 89; x = 20 + f * 960; w = N * .40 * math.sin(math.pi * min(1, .12 + f * .88)) ** .7
        for sd in (-1, 1):
            b = rng.uniform(.7, 1.1); e = x + w * .55
            dr.polygon([(x - 6, N/2), (x + 9, N/2), (min(e, N - 4), N/2 + sd * w)], fill=(int(98*b), int(134*b), int(56*b), 255))
    dr.line((0, N/2, N - 30, N/2), fill=(150, 138, 84, 255), width=11)
    return im.resize((512, 512), Image.LANCZOS)
def strokes(kind):
    N = 1024; im = Image.new("RGBA", (N, N), {"spruce": (40, 62, 44, 0), "bamboo": (96, 130, 60, 0), "fern": (58, 96, 44, 0), "grass": (128, 136, 72, 0)}[kind]); dr = ImageDraw.Draw(im)
    def blade(x, y, t, ln, w, c, bend=0.):
        L, Rr = [], []
        for q in range(9):
            f = q / 8; a = t + bend * f; x += math.cos(a) * ln / 8; y += math.sin(a) * ln / 8; ww = w * math.sin(math.pi * (.12 + .88 * f)) * .5
            L.append((x - math.sin(a) * ww, y + math.cos(a) * ww)); Rr.append((x + math.sin(a) * ww, y - math.cos(a) * ww))
        dr.polygon(L + Rr[::-1], fill=c)
    if kind == "spruce":                                     # 가운데 가지에서 아래로 늘어진 바늘잎
        for _ in range(900):
            f = rng.random(); sd = rng.choice((-1, 1)); x = N/2 + sd * f * N * .46; y = N * .22 + f * f * N * .30 + rng.uniform(-20, 90) * (1 - f * .6); b = rng.uniform(.55, 1.2)
            blade(x, y, math.pi/2 + sd * rng.uniform(-.9, .2), rng.uniform(70, 190) * (1 - f * .55), 13, (int(58*b), int(86*b), int(60*b), 255))
    elif kind == "bamboo":
        for _ in range(520):
            b = rng.uniform(.6, 1.2); r = math.sqrt(rng.random()) * N * .40; a = rng.random() * math.tau
            blade(N/2 + math.cos(a) * r, N/2 + math.sin(a) * r * .9, math.pi/2 + rng.uniform(-1.1, 1.1), rng.uniform(70, 130), 20, (int(116*b), int(148*b), int(66*b), 255), rng.uniform(-.4, .4))
    elif kind == "fern":                                     # 바나나·고사리 같은 넓은 잎
        for k in range(17):
            t = -math.pi + math.pi * (k + .5) / 17 + rng.uniform(-.08, .08); b = rng.uniform(.6, 1.2); ln = rng.uniform(420, 620)
            blade(N/2, N * .93, t, ln, rng.uniform(80, 130), (int(72*b), int(116*b), int(50*b), 255), (.9 if math.cos(t) > 0 else -.9) * rng.uniform(.4, 1.))
            blade(N/2, N * .93, t, ln * .97, 7, (int(130*b), int(158*b), int(84*b), 255), 0)
    else:
        for _ in range(260):
            x = N/2 + rng.uniform(-.40, .40) * N; b = rng.uniform(.6, 1.15); blade(x, N * .99, -math.pi/2 + rng.uniform(-.35, .35), rng.uniform(300, 820), 15, (int(142*b), int(150*b), int(78*b), 255), rng.uniform(-.6, .6))
    return im.resize((512, 512), Image.LANCZOS)
def fern():                                                   # 깃꼴 고사리: 한 포기에서 부챗살로 퍼진 잎줄기
    N = 1024; im = Image.new("RGBA", (N, N), (64, 92, 44, 0)); dr = ImageDraw.Draw(im)
    for k in range(11):
        t = -math.pi + math.pi * (k + .5) / 11 + rng.uniform(-.1, .1); x, y = N/2, N * .97; ln = rng.uniform(.62, .92) * N * (.62 if abs(math.cos(t)) > .8 else .9); bd = (.8 if math.cos(t) > 0 else -.8) * rng.uniform(.5, 1.1); b = rng.uniform(.65, 1.15)
        for q in range(46):
            f = q / 45; a = t + bd * f; x += math.cos(a) * ln / 46; y += math.sin(a) * ln / 46; w = 92 * math.sin(math.pi * min(1, .10 + f * .92)) ** .8
            for sd in (-1, 1):
                e = a + sd * 1.15; px, py = x + math.cos(e) * w, y + math.sin(e) * w
                dr.polygon([(x - math.cos(a)*5, y - math.sin(a)*5), (x + math.cos(a)*7, y + math.sin(a)*7), (px, py)], fill=(int((86 + 22*f)*b), int((124 + 14*f)*b), int(56*b), 255))
            dr.ellipse((x-3, y-3, x+3, y+3), fill=(int(110*b), int(120*b), int(62*b), 255))
    return im.resize((512, 512), Image.LANCZOS)
def herbs():                                                  # 들풀: 이삭·잎 넓은 풀·작은 흰 꽃이 섞인 포기
    N = 1024; im = strokes("grass").resize((N, N)); im.putalpha(im.getchannel("A").point(lambda v: v if v > 128 else 0)); dr = ImageDraw.Draw(im)
    for _ in range(26):
        x = N/2 + rng.uniform(-.38, .38) * N; top = rng.uniform(.10, .45) * N; b = rng.uniform(.7, 1.1); tx = x + rng.uniform(-70, 70)
        dr.line((x, N, tx, top), fill=(int(120*b), int(128*b), int(66*b), 255), width=5)
        for q in range(14):
            f = q / 14; yy = top + f * 130; xx = tx + (x - tx) * f * .1
            dr.ellipse((xx - 11, yy - 8, xx + 11, yy + 8), fill=(int(186*b), int(166*b), int(104*b), 255))
    return im.resize((512, 512), Image.LANCZOS)
A = Image.new("RGBA", (2048, 1536))
for i, im in enumerate([leaf("round"), leaf("pine"), leaf("cypress"), frond()] + [strokes(k) for k in ("spruce", "bamboo", "fern", "grass")] + [fern(), herbs()]): A.paste(im, (i % 4 * 512, i // 4 * 512))
A.save(O/"leaves.png")
# 외부에서 온 모델(배·노점·광장)에 입힐 낱장: 무늬만(회색) + 요철
for name, i, n in (("wood", 2, "raw_plank_wall"), ("stone", 6, "old_stone_wall"), ("plaster", 0, "beige_wall_001"), ("cloth", 14, "rough_linen")):
    x, y = i % 4 * S, i // 4 * S
    col.crop((x, y, x + S, y + S)).save(O/f"one_{name}.webp", quality=84)
    Image.open(T/f"{n}_nor_gl.jpg").convert("RGB").resize((S, S), Image.LANCZOS).save(O/f"one_{name}_n.webp", quality=84)
# 물거품 레이스(이어 붙는 무늬): 물방울 셀 경계 + 뭉침. R=레이스 G=굵은 뭉침
def foam_tile(N=512):
    r = np.random.default_rng(3); yy, xx = np.mgrid[0:N, 0:N] / N; out = np.zeros((N, N))
    def tile(k, oct_=4):
        v = np.zeros((N, N)); a = 1.
        for o in range(oct_):
            g = r.random((k, k)); g = np.pad(g, ((0, 1), (0, 1)), "wrap"); u = xx * k; w = yy * k; i, j = w.astype(int), u.astype(int); fu, fw = u - j, w - i; fu = fu*fu*(3-2*fu); fw = fw*fw*(3-2*fw)
            v += a * ((g[i, j]*(1-fu)+g[i, j+1]*fu)*(1-fw) + (g[i+1, j]*(1-fu)+g[i+1, j+1]*fu)*fw); a *= .5; k *= 2
        return (v - v.min()) / (v.max() - v.min())
    wx, wy = tile(4) * .10, tile(4) * .10
    for n, w in ((70, .55), (260, .45)):
        P = r.random((n, 2)); d1 = np.full((N, N), 9.); d2 = d1.copy()
        for px, py in P:
            dx = np.abs((xx + wx - px + .5) % 1 - .5); dy = np.abs((yy + wy - py + .5) % 1 - .5); d = np.hypot(dx, dy)
            m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); d1 = np.where(m, d, d1)
        out += w * np.exp(-(d2 - d1) * math.sqrt(n) * 4.2)
    big = tile(3, 5); lace = np.clip(out * (.45 + .9 * big), 0, 1)
    return Image.fromarray((np.dstack([lace, big, np.zeros_like(big)]) * 255).astype("uint8"))
foam_tile().save(O/"foam.webp", quality=88)

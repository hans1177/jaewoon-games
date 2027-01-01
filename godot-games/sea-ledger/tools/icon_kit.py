#!/usr/bin/env python3
"""아이콘 제작기: 단순 도형(층마다 재질 이름)을 주면 재질·입체 조명·외곽선·그림자를 입혀 한 벌로 굽는다. 외부 그림·AI 아님.
층 순서 = 아래→위. 재질: gold silver iron wood dark leather paper red blue green cloth skin glass
python3 tools/icon_kit.py [이름...] → assets/ui/icons3d/*.png(128px)  (rsvg-convert, numpy, scipy, Pillow 필요)"""
import subprocess, sys, io
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
O = Path(__file__).resolve().parent.parent/"assets/ui/icons3d"; O.mkdir(parents=True, exist_ok=True); N = 384
# 색, 금속성, 볼록한 두께, 무늬 세기
MAT = {"gold": ((236, 178, 62), .9, 1.0, .05), "silver": ((196, 204, 212), .9, 1.0, .05), "iron": ((104, 112, 122), .7, .9, .14), "wood": ((158, 100, 52), .1, .7, .30), "dark": ((66, 42, 26), .1, .6, .20),
       "leather": ((130, 68, 36), .2, .9, .22), "paper": ((255, 238, 200), 0, .35, .06), "red": ((186, 44, 36), .35, .9, .08), "blue": ((44, 92, 158), .35, .9, .08), "green": ((70, 128, 62), .25, .9, .14),
       "cloth": ((238, 226, 198), 0, .8, .14), "skin": ((226, 170, 128), 0, 1.0, .04), "glass": ((96, 168, 184), .9, 1.0, .02)}
S = 'fill="none" stroke="#000" stroke-linecap="round" stroke-linejoin="round" stroke-width='
def ring(cx, cy, r, w): return f'<circle cx="{cx}" cy="{cy}" r="{r}" {S}"{w}"/>'
def line(d, w): return f'<path d="{d}" {S}"{w}"/>'
def poly(d): return f'<path d="{d}"/>'
def disc(cx, cy, r, ry=None): return f'<ellipse cx="{cx}" cy="{cy}" rx="{r}" ry="{ry or r}"/>'
def rect(x, y, w, h, r=1): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"/>'
ICON = {
 "coin": [("gold", disc(40, 44, 17)), ("gold", ring(40, 44, 12.5, 2)), ("gold", disc(24, 25, 18)), ("gold", ring(24, 25, 13, 2)), ("gold", poly("M24 15l3 7 7 .6-5.4 4.8 1.7 7.2L24 31l-6.300 3.600 1.700-7.200L14 22.600l7-.6z"))],
 "personal_items": [("dark", line("M10 20C10 4 54 4 54 20", 5)), ("leather", poly("M9 18Q32 12 55 18L58 50Q58 57 50 58H14Q6 57 6 50Z")), ("blue", poly("M12 19Q32 14 52 19L51 36Q32 45 13 36Z")), ("leather", line("M18 18v31M46 18v31", 4.6)), ("gold", line("M12 40Q32 48 52 40", 1.7)), ("gold", rect(25, 28, 14, 18, 3)), ("dark", rect(28, 31, 8, 11, 2)), ("gold", rect(30.5, 32, 3, 9, 1)), ("gold", disc(18, 49, 2.2) + disc(46, 49, 2.2))],  # 선원 개인 휴대 가방 (화물/보급과 구별)
 "crate": [("wood", rect(8, 12, 48, 42, 2)), ("dark", rect(12, 24.5, 40, 1.6) + rect(12, 38.5, 40, 1.6)), ("wood", line("M14 50L50 16", 6.5)), ("wood", rect(6, 9, 52, 8, 1.5) + rect(6, 48, 52, 8, 1.5) + rect(6, 9, 8, 47, 1.5) + rect(50, 9, 8, 47, 1.5)), ("iron", "".join(disc(x, y, 1.7) for x in (10, 54) for y in (13, 52)))],
 "hull": [("wood", poly("M32 5l23 8v18c0 14-10 22-23 28C19 53 9 45 9 31V13z")), ("blue", poly("M32 10.500l18 6.200V31c0 11-8 17.500-18 22.300z")), ("red", poly("M32 10.500L14 16.700V31c0 11 8 17.500 18 22.300z")), ("gold", line("M32 5l23 8v18c0 14-10 22-23 28C19 53 9 45 9 31V13z", 4)), ("gold", rect(30, 15, 4, 32, 1) + rect(18, 25, 28, 4, 1))],
 "crew": [("blue", poly("M8 58c0-14 10-20 24-20s24 6 24 20z")), ("cloth", poly("M24 39l8 9 8-9-3-4H27z")), ("skin", disc(32, 26, 11.5, 13)), ("dark", disc(27.600, 27, 1.500) + disc(36.400, 27, 1.500)), ("dark", poly("M23 31c3 2 6 1 9 1s6 1 9-1c0 6-4 9-9 9s-9-3-9-9z")), ("dark", poly("M20 22c0-9 5-14 12-14s12 5 12 14c-3-4-6-5-12-5s-9 1-12 5z")), ("leather", poly("M12 18c6-3 9-3 10-8 1-5 5-6 10-6s9 1 10 6c1 5 4 5 10 8-6 3-13 3-20 3s-14 0-20-3z")), ("gold", rect(22, 14, 20, 2.6, 1))],
 "food": [("wood", poly("M14 9h36c5 8 7 15 7 23s-2 15-7 23H14c-5-8-7-15-7-23s2-15 7-23z")), ("dark", line("M22 10c-2 14-2 30 0 44M32 9v46M42 10c2 14 2 30 0 44", 1.3)), ("iron", line("M10.500 18h43M10.500 46h43", 5)), ("iron", line("M8 32h48", 3)), ("gold", disc(32, 32, 5))],
 "day": [("leather", rect(8, 10, 48, 48, 4)), ("paper", rect(11.5, 22, 41, 32, 2)), ("red", rect(8, 10, 48, 12, 3)), ("gold", line("M20 6v10M44 6v10", 4.5)), ("dark", "".join(rect(17 + i*8.3, 28 + j*8, 4.6, 4.2, 1) for i in range(4) for j in range(3) if (i, j) != (2, 1))), ("red", disc(35.9, 38, 4.6))],
 "trade": [("gold", line("M32 11v42", 5)), ("gold", poly("M18 58c2-6 7-7 14-7s12 1 14 7z")), ("gold", line("M9 18c8-4 15 2 23-3 8 5 15-1 23 3", 4)), ("gold", disc(32, 9, 4.6)), ("silver", line("M12 19L5 38M12 19l7 19M52 19l-7 19M52 19l7 19", 1.6)), ("gold", poly("M2 37h20c0 7-4 10-10 10S2 44 2 37zM42 37h20c0 7-4 10-10 10s-10-3-10-10z")), ("red", disc(12, 35, 5, 3.4)), ("green", disc(52, 35, 5, 3.4))],
 "quest": [("paper", poly("M13 11h34c4 0 5 3 5 6v32H18V18c0-4-2-7-5-7z")), ("dark", line("M25 21h20M25 28h20M25 35h13", 2)), ("wood", poly("M8 17c0-4 2-7 5.500-7S19 13 19 17v3H8zM18 48h39c0 6-2 9-6 9H24c-4 0-6-4-6-9z")), ("red", disc(45, 41, 7.5)), ("red", ring(45, 41, 4.4, 1.6)), ("red", poly("M41 47l-2 11 6-3.500 6 3.500-2-11z"))],
 "ship": [("wood", line("M32 6v38", 3)), ("cloth", poly("M34.500 9c11 5 16 13 16 25H34.500z")), ("cloth", poly("M29 13c-9 5-14 12-15 21h15z")), ("red", poly("M32 3l11 3.500-11 3.500z")), ("wood", poly("M5 40l8 2.500h36l10-5.500c-1 9-6 18-12 20H17C10 54 6 48 5 40z")), ("gold", line("M8 43.500l6 2h35l8-4", 2.4)), ("blue", line("M4 58c5-4 9-4 14 0s9 4 14 0 9-4 14 0 9 4 14 0", 3.6))],
 "port": [("gold", ring(32, 11, 5.5, 4)), ("iron", line("M32 18v38", 6)), ("wood", rect(16, 21, 32, 6, 3)), ("iron", line("M9 38c1 12 11 18 23 18s22-6 23-18", 6)), ("iron", poly("M2 42l7-12 9 10zM62 42l-7-12-9 10z")), ("gold", disc(16, 24, 3.4) + disc(48, 24, 3.4))],
 "map": [("paper", poly("M5 13l18-6v44L5 57z")), ("paper", poly("M23 7l18 6v44l-18-6z")), ("paper", poly("M41 13l18-6v44l-18 6z")), ("green", poly("M9 20c5-2 8 1 10 4s-1 8-5 9-6-3-7-6zM44 34c4-3 9-3 11 0s0 9-5 11-9-6-6-11z")), ("blue", line("M26 16c4 2 9 1 12 5", 2.4)), ("red", line("M15 45l5-3M25 40l5 2M35 42l4-6M42 30l4-5", 2.6)), ("red", line("M47 16l7 7M54 16l-7 7", 3.4))],
 "book": [("leather", poly("M3 13c10-4 21-3 29 4 8-7 19-8 29-4v42c-10-3-21-2-29 4-8-6-19-7-29-4z")), ("paper", poly("M7 12c9-3 18-1 24 5v37c-7-5-15-6-24-4z")), ("paper", poly("M57 12c-9-3-18-1-24 5v37c7-5 15-6 24-4z")), ("dark", line("M12 21c5-1 10 0 14 3M12 28c5-1 10 0 14 3M12 35c5-1 10 0 14 3M52 21c-5-1-10 0-14 3M52 28c-5-1-10 0-14 3", 1.7)), ("red", poly("M41 9h7v25l-3.500-4-3.500 4z")), ("gold", poly("M3 13l8-2-8 9zM61 13l-8-2 8 9zM3 55l8-2-8-7zM61 55l-8-2 8-7z"))],
 "swords": [("silver", poly("M7 5l7 1 31 33-5 5L8 12z")), ("silver", poly("M57 5l-7 1-31 33 5 5 32-32z")), ("gold", line("M34 49l16-16M30 49L14 33", 5)), ("leather", line("M46 46l8 8M18 46l-8 8", 6.5)), ("gold", disc(56, 57, 4.6) + disc(8, 57, 4.6))],
 "speed": [("leather", line("M20 50c-12-3-16-17-6-24s26-3 27 8-14 16-20 9 3-14 9-9", 5)), ("leather", line("M20 50c9 4 20 2 26-5", 5)), ("cloth", disc(41, 47, 4.6) + disc(24, 51.500, 4.600) + disc(9.500, 36, 4.600)), ("wood", poly("M40 30c2-13 11-21 23-22 0 13-6 23-17 28z")), ("iron", line("M46 44l1-9", 2.6)), ("gold", disc(48, 28, 2.6))],   # 배 속도를 재던 매듭줄과 나무판
 "compass": [("gold", disc(32, 34, 27)), ("gold", ring(32, 6, 3.6, 2.8)), ("paper", disc(32, 34, 21.5)), ("dark", line("M32 15.500v3M32 49.500v3M13.500 34h3M47.500 34h3", 2.4)), ("dark", poly("M32 34l-9-9 4 9-4 9zM32 34l9-9-4 9 4 9z")), ("red", poly("M32 15l5 19H27z")), ("blue", poly("M32 53l5-19H27z")), ("gold", disc(32, 34, 3.4))],
 "flag": [("wood", line("M13 5v54", 4.6)), ("gold", disc(13, 5, 4.2)), ("blue", poly("M15 9c14-6 22 6 40 0-4 8-4 17 0 25-18 6-26-6-40 0z")), ("cloth", poly("M15 17c14-6 22 6 37.500.5-1 3-1.300 6-.8 9C37 32 29 20 15 26z"))],
 "talk": [("paper", poly("M8 8h48c3 0 4 2 4 4v26c0 3-1 5-4 5H34L20 57l2-14H8c-3 0-4-2-4-5V12c0-2 1-4 4-4z")), ("dark", line("M14 19h36M14 26h36M14 33h22", 2.8)), ("red", disc(49, 38, 6)), ("red", ring(49, 38, 3.4, 1.400))],
 "find": [("wood", line("M43 43l14 14", 9)), ("gold", line("M40 40l5 5", 8)), ("glass", disc(26, 26, 18)), ("gold", ring(26, 26, 19, 5.5)), ("cloth", line("M15 24c1-6 5-9 10-10", 2.6))],
 "close": [("red", disc(32, 32, 27)), ("gold", ring(32, 32, 26, 4)), ("cloth", line("M22 22l20 20M42 22L22 42", 7))],
 "star": [("gold", poly("M32 4l8.300 17.800 19.500 2.300-14.400 13.300 3.800 19.200L32 47l-17.200 9.600 3.800-19.200L4.200 24.100l19.500-2.300z")), ("gold", poly("M32 14l5 11 12 1.400-9 8.200 2.400 11.900L32 40.600l-10.400 5.900L24 34.600l-9-8.200L27 25z"))],
 "lock": [("iron", line("M19 30V20a13 13 0 0 1 26 0v10", 7)), ("gold", rect(10, 28, 44, 31, 5)), ("gold", rect(14, 32, 36, 23, 3)), ("dark", disc(32, 41, 4.6) + poly("M30 42h4l2 9h-8z"))],
 "leaf": [("green", poly("M8 54C2 26 22 6 58 6c1 34-16 54-42 46z")), ("dark", line("M8 58C18 40 32 26 48 16", 2.6)), ("dark", line("M20 42l-2-14M30 32l-1-13M24 38l15 1M34 28l13 1", 1.8))],
 "paw": [("leather", disc(32, 42, 15, 12.5)), ("leather", disc(12, 29, 6.5, 8) + disc(25, 16, 7, 9) + disc(40, 16, 7, 9) + disc(52, 29, 6.5, 8))],
 "gem": [("glass", poly("M16 10h32l13 16-29 32L3 26z")), ("cloth", poly("M16 10l7 16H3zM48 10l-7 16h20z")), ("blue", poly("M23 26h18L32 57z")), ("dark", line("M3 26h58M16 10l7 16 9 31 9-31 7-16M23 26l9-16 9 16", 1.3))],
 "urn": [("gold", line("M18 22C6 20 6 36 17 38M46 22c12-2 12 14 1 16", 4.4)), ("leather", poly("M23 14h18c0 6 11 10 11 22 0 10-8 15-12 19H24c-4-4-12-9-12-19 0-12 11-16 11-22z")), ("gold", rect(20, 8, 24, 6, 2) + rect(21, 54, 22, 5, 2)), ("dark", line("M14 34h36M17 42h30", 2)), ("gold", line("M18 38l4-3 4 3 4-3 4 3 4-3 4 3 4-3", 1.8))],
 "column": [("paper", rect(8, 6, 48, 7, 1.5) + rect(6, 52, 52, 7, 1.5)), ("paper", poly("M14 13h36l-5 6H19z")), ("paper", rect(18, 19, 28, 33, 1)), ("dark", line("M24 21v29M29.300 21v29M34.700 21v29M40 21v29", 1.6)), ("green", poly("M44 52c-2-9 4-10 2-18 7 3 10 11 5 18z"))],
 "flask": [("glass", poly("M25 6h14v17l15 27c2 5-1 8-6 8H16c-5 0-8-3-6-8l15-27z")), ("red", poly("M18 38h28l7 13c1 4-1 6-5 6H16c-4 0-6-2-5-6z")), ("gold", rect(22, 4, 20, 5, 2)), ("cloth", disc(26, 47, 2.6) + disc(36, 44, 2) + disc(33, 51, 1.8))],
 "cloud": [("cloth", poly("M16 42C4 42 3 27 14 26 15 13 34 11 38 22c12-4 20 8 14 17-2 3-6 3-9 3z")), ("blue", line("M18 48l-4 9M31 48l-4 9M44 48l-4 9", 4))],
 "mask": [("gold", poly("M8 10c16 6 32 6 48 0 3 24-6 44-24 50C14 54 5 34 8 10z")), ("dark", poly("M15 25c5-4 11-3 13 2-4 4-10 4-13-2zM49 25c-5-4-11-3-13 2 4 4 10 4 13-2zM22 43c7 4 13 4 20 0-3 8-17 8-20 0z")), ("red", line("M32 13v8M20 14l2 6M44 14l-2 6", 3))],
 "wind": [("cloth", line("M5 24h32c12 0 12-17 1-16-5 0-7 5-5 8", 5.5)), ("glass", line("M5 35h46c12 0 11 17 0 16-5-1-6-5-4-8", 5.5)), ("cloth", line("M9 46h21c9 0 9 13 1 12-4 0-5-3-4-6", 5))],
}
rng = np.random.default_rng(11)
def raster(frag, n=N):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{n}" height="{n}" viewBox="-4 -4 72 72">{frag}</svg>'
    return np.asarray(Image.open(io.BytesIO(subprocess.run(["rsvg-convert"], input=svg.encode(), capture_output=True, check=True).stdout)).convert("RGBA").getchannel("A"), np.float32)/255
GRAIN = nd.gaussian_filter(rng.random((N, N)), (1.2, 14)); GRAIN = (GRAIN-GRAIN.mean())/GRAIN.std(); SPECK = nd.gaussian_filter(rng.random((N, N)), 2.2); SPECK = (SPECK-SPECK.mean())/SPECK.std()
ENV = lambda ny, nx: np.clip(.5 - .75*ny - .25*nx, 0, 1)            # 위는 하늘빛·아래는 어두운 바닥이 비치는 가짜 반사
def shade(mask, mat):
    col, metal, thick, tex = MAT[mat]; col = np.array(col, np.float32)/255
    d = nd.distance_transform_edt(mask > .5); R = 15*thick; h = np.sqrt(np.clip(1-(1-np.clip(d/R, 0, 1))**2, 0, 1))*R           # 가장자리만 둥근 판
    h = nd.gaussian_filter(h, 1.6) + (GRAIN if mat in ("wood", "dark") else SPECK)*tex*1.4
    gy, gx = np.gradient(h); nz = 1/np.sqrt(gx*gx+gy*gy+1); nx, ny = -gx*nz, -gy*nz
    L = np.array((-.46, -.62, .64)); L /= np.linalg.norm(L); dif = np.clip(nx*L[0]+ny*L[1]+nz*L[2], 0, 1); H = L+np.array((0, 0, 1)); H /= np.linalg.norm(H); sp = np.clip(nx*H[0]+ny*H[1]+nz*H[2], 0, 1)
    t = np.linspace(1.10, .82, N)[:, None]; base = col[None, None]*(1+((GRAIN if mat in ("wood", "dark") else SPECK)*tex*.35))[..., None]
    out = base*((.34+.86*dif)*t)[..., None]
    if metal > .3: e = ENV(ny, nx); band = nd.gaussian_filter((np.abs(((e*2.2)%1)-.5)*2), 1); out = out*(1-.45*metal) + base*(.35+1.15*e*band+.25)[..., None]*.55*metal*1.25
    out += (sp**(46 if metal > .3 else 18)*(.75*metal+.10))[..., None]*np.array((1, .97, .88))
    return np.clip(out, 0, 1)
def make(name):
    rgb = np.zeros((N, N, 3), np.float32); A = np.zeros((N, N), np.float32)
    for mat, frag in ICON[name]:
        m = raster(frag)
        ao = nd.gaussian_filter(m, 7); ao = np.roll(ao, (5, 3), (0, 1))*(1-m)*A; rgb *= (1-.55*ao)[..., None]                    # 윗층이 아랫층에 드리운 그늘
        ed = np.clip(nd.maximum_filter(m, 5)-m, 0, 1)*A; rgb = rgb*(1-.62*ed)[..., None]
        rgb = rgb*(1-m)[..., None] + shade(m, mat)*m[..., None]; A = np.maximum(A, m)
    out = nd.gaussian_filter(nd.maximum_filter(A, 13), 1.2)                                                                       # 짙은 외곽선 → 어떤 바탕에서도 또렷
    line_c = np.array((.13, .07, .03)); full = rgb*A[..., None] + line_c*(1-A)[..., None]; a = np.maximum(A, out)
    sh = np.roll(nd.gaussian_filter(out, 7), 9, 0)*.5; fa = a+sh*(1-a); c = (full*a[..., None])/np.maximum(fa, 1e-4)[..., None]
    im = Image.fromarray((np.dstack([np.clip(c, 0, 1), fa])*255).astype("uint8"), "RGBA").resize((128, 128), Image.LANCZOS); im.save(O/f"{name}.png", optimize=True)
if __name__ == "__main__":
    L = sys.argv[1:] or list(ICON)
    for n in L: make(n)
    print("ICON_KIT", len(L))

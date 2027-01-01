#!/usr/bin/env python3
"""버튼·판·초상 테두리 한 벌을 직접 그려 굽는다(외부 그림·AI 아님). 글자가 놓일 가운데는 비워 두고 장식은 모서리·테두리에만.
python3 tools/ui_kit.py → assets/ui/kit/*.png (2배 크기 9분할, 여백 24)"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
O = Path(__file__).resolve().parent.parent/"assets/ui/kit"; O.mkdir(parents=True, exist_ok=True)
S = 4; W, H = 128, 96
rng = np.random.default_rng(5)
def mask(x0, y0, x1, y1, r, cut=0):
    m = Image.new("L", (W*S, H*S)); d = ImageDraw.Draw(m)
    if cut:                                                  # 귀퉁이를 오목하게 파낸 명패 모양
        d.rectangle((x0*S, y0*S, x1*S, y1*S), fill=255)
        for cx, cy in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)): d.ellipse(((cx-cut)*S, (cy-cut)*S, (cx+cut)*S, (cy+cut)*S), fill=0)
    else: d.rounded_rectangle((x0*S, y0*S, x1*S, y1*S), r*S, fill=255)
    return m
def ramp(top, bot, noise=0., gloss=0.):
    t = np.linspace(0, 1, H*S)[:, None, None]; a = np.array(top)[None, None]*(1-t) + np.array(bot)[None, None]*t
    a = np.repeat(a, W*S, 1).astype(np.float32)
    if noise:
        n = Image.fromarray((rng.random((H, W)) * 255).astype("uint8")).resize((W*S, H*S), Image.BICUBIC).filter(ImageFilter.GaussianBlur(3)); a += ((np.asarray(n, np.float32)/255 - .5) * noise)[..., None]
    if gloss: a[:int(H*S*.46)] += gloss
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8")).convert("RGBA")
def put(base, img, m): base.paste(img, (0, 0), m)
GOLD = ((250, 222, 146), (150, 96, 30))
def button(name, top, bot, rim=GOLD, down=False, shadow=True):
    im = Image.new("RGBA", (W*S, H*S)); dy = 3 if down else 0; y0, y1 = 5 + dy, 86 + dy
    if shadow and not down:
        sh = Image.new("RGBA", im.size, (20, 9, 2, 0)); sh.putalpha(mask(5, 11, 123, 92, 8, 9).filter(ImageFilter.GaussianBlur(3.2*S)).point(lambda v: int(v*.62))); im.alpha_composite(sh)
    put(im, ramp((92, 52, 16), (58, 30, 8)), mask(4, y0+(0 if down else 4), 124, y1+(0 if down else 4), 8, 9))       # 아래로 보이는 옆면
    put(im, ramp((70, 38, 12), (46, 24, 8)), mask(4, y0-1, 124, y1+1, 8, 9))
    put(im, ramp(*rim), mask(5.5, y0+.5, 122.5, y1-.5, 8, 9))
    put(im, ramp((60, 32, 10), (96, 58, 20)), mask(9, y0+4, 119, y1-4, 6, 9))
    put(im, ramp(top, bot, 12, 0 if down else 9), mask(10.4, y0+5.4, 117.6, y1-5.4, 6, 9))
    d = ImageDraw.Draw(im)                                                                                       # 안쪽 가는 금선
    g = Image.new("L", im.size); q = ImageDraw.Draw(g); q.bitmap((0, 0), mask(14, y0+9, 114, y1-9, 5, 9), fill=150); inner = mask(15, y0+10, 113, y1-10, 5, 9); g.paste(0, (0, 0), inner)
    put(im, ramp(*rim), g)
    for cx in (9.5, 118.5):
        for cy in (y0+4.5, y1-4.5): d.ellipse(((cx-2.4)*S, (cy-2.4)*S, (cx+2.4)*S, (cy+2.4)*S), fill=(196, 142, 58, 255), outline=(78, 44, 12, 255), width=S)
    im.resize((W, H), Image.LANCZOS).save(O/f"{name}.png")
for n, t, b in (("gold", (206, 128, 40), (146, 76, 16)), ("ink", (58, 88, 132), (28, 46, 78)), ("paper", (252, 240, 210), (226, 200, 152)), ("grey", (142, 134, 122), (106, 98, 88))):
    rim = GOLD if n != "grey" else ((190, 182, 166), (112, 104, 92))
    button(n, t, b, rim); button(n+"_down", tuple(int(v*.84) for v in t), tuple(int(v*.84) for v in b), rim, True)
# 항해 정보판: 짙은 가죽 + 금테
im = Image.new("RGBA", (W*S, H*S)); sh = Image.new("RGBA", im.size, (0, 0, 0, 0)); sh.putalpha(mask(5, 8, 123, 92, 10).filter(ImageFilter.GaussianBlur(3*S)).point(lambda v: int(v*.55))); im.alpha_composite(sh)
put(im, ramp(*GOLD), mask(4, 4, 124, 88, 10)); put(im, ramp((44, 26, 12), (34, 19, 8)), mask(6, 6, 122, 86, 8.5)); put(im, ramp((70, 43, 24), (46, 27, 14), 16), mask(7.5, 7.5, 120.5, 84.5, 7.5))
g = Image.new("L", im.size); g.paste(110, (0, 0), mask(11, 11, 117, 81, 5)); g.paste(0, (0, 0), mask(12, 12, 116, 80, 4.4)); put(im, ramp(*GOLD), g)
im.resize((W, H), Image.LANCZOS).save(O/"plate.png")
# 의뢰·목록 카드: 밝은 종이 + 왼쪽 띠 자리
im = Image.new("RGBA", (W*S, H*S)); sh = Image.new("RGBA", im.size, (60, 34, 12, 0)); sh.putalpha(mask(4, 7, 124, 92, 7).filter(ImageFilter.GaussianBlur(2.6*S)).point(lambda v: int(v*.45))); im.alpha_composite(sh)
put(im, ramp((190, 142, 78), (150, 104, 52)), mask(4, 4, 124, 89, 7)); put(im, ramp((254, 246, 224), (246, 230, 194), 8), mask(5.3, 5.3, 122.7, 87.7, 6))
im.resize((W, H), Image.LANCZOS).save(O/"card.png")
# 둥근 초상 테두리(가운데 뚫림)
N = 160; im = Image.new("RGBA", (N*S, N*S)); d = ImageDraw.Draw(im); c = N*S/2
for r, col in ((78, (58, 32, 10)), (76, None), (66, (70, 40, 12)), (64, (0, 0, 0, 0))):
    if col is None:
        t = np.linspace(0, 1, N*S)[:, None, None]; a = (np.array(GOLD[0])*(1-t) + np.array(GOLD[1])*t).repeat(N*S, 1).astype("uint8"); m = Image.new("L", im.size); ImageDraw.Draw(m).ellipse((c-r*S, c-r*S, c+r*S, c+r*S), fill=255); im.paste(Image.fromarray(a).convert("RGBA"), (0, 0), m)
    else:
        m = Image.new("L", im.size); ImageDraw.Draw(m).ellipse((c-r*S, c-r*S, c+r*S, c+r*S), fill=255); im.paste(col, (0, 0), m)
import math
for i in range(24):
    a = math.tau*i/24; x, y = c + math.cos(a)*71*S, c + math.sin(a)*71*S; ImageDraw.Draw(im).ellipse((x-1.8*S, y-1.8*S, x+1.8*S, y+1.8*S), fill=(120, 74, 22, 255))
im.resize((N, N), Image.LANCZOS).save(O/"ring.png")
for p in list(O.glob("*.png")):                               # 작은 버튼·폰용 반 크기(테두리가 글자 자리를 안 뺏게)
    if p.stem != "ring" and not p.stem.endswith("_s"): i = Image.open(p); i.resize((W//2, H//2), Image.LANCZOS).save(O/f"{p.stem}_s.png")
print(sorted(p.name for p in O.glob("*.png")))

#!/usr/bin/env python3
"""1517년 무렵 나라 표식 깃발(원판 Flags.luau·StartFlags.luau 고증을 따름). 천의 결·주름·바랜 자리·꿰맨 장대 자락까지 직접 그림. 외부 그림·AI 생성 아님.
근거가 없는 곳은 무늬를 지어내지 않고 민무늬 천으로 둔다."""
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets/ui/flags'); os.makedirs(OUT, exist_ok=True)
W, H, S = 480, 320, 3; w, h = W * S, H * S
IV, RED, GOLD, BLUE, DK = (240, 233, 214), (168, 32, 38), (222, 172, 52), (30, 62, 128), (54, 34, 22)

def new(c): return Image.new('RGB', (w, h), c)
def R(d, x, y, a, b, c): d.rectangle([x * w, y * h, (x + a) * w, (y + b) * h], fill=c)
def P(d, pts, c): d.polygon([(x * w, y * h) for x, y in pts], fill=c)

def cross(bg, c, cx=.5, t=.17):
    im = new(bg); d = ImageDraw.Draw(im); R(d, 0, .5 - t * .75, 1, t * 1.5, c); R(d, cx - t / 2, 0, t, 1, c); return im

def lys(d, cx, cy, s, c, e=(120, 84, 20)):
    """백합: 가운데 창잎, 양옆 말린 잎, 허리 띠, 아래 세 갈래"""
    def pt(pts): return [(cx + x * s, cy + y * s) for x, y in pts]
    curve = lambda a, b, cc, dd, n=14: [((1-t)**3*a[0]+3*(1-t)**2*t*b[0]+3*(1-t)*t*t*cc[0]+t**3*dd[0], (1-t)**3*a[1]+3*(1-t)**2*t*b[1]+3*(1-t)*t*t*cc[1]+t**3*dd[1]) for t in np.linspace(0, 1, n)]
    mid = curve((0, -1), (.34, -.55), (.3, -.1), (.1, .2)) + curve((-.1, .2), (-.3, -.1), (-.34, -.55), (0, -1))
    d.polygon(pt(mid), fill=c, outline=e)
    for m in (1, -1):
        side = curve((.12, .2), (.2, -.35), (.55, -.75), (.85, -.35)) + curve((.85, -.35), (.95, -.05), (.7, .12), (.6, -.06)) + curve((.6, -.06), (.62, -.3), (.36, -.12), (.3, .2))
        d.polygon(pt([(m * x, y) for x, y in side]), fill=c, outline=e)
        foot = curve((.05, .34), (.12, .6), (.3, .72), (.5, .6)) + curve((.5, .6), (.36, .56), (.28, .44), (.24, .34))
        d.polygon(pt([(m * x, y) for x, y in foot]), fill=c, outline=e)
    d.polygon(pt([(-.09, .34), (.09, .34), (.0, .92)]), fill=c, outline=e)
    d.rounded_rectangle([cx - .36 * s, cy + .18 * s, cx + .36 * s, cy + .35 * s], radius=int(.06 * s), fill=c, outline=e, width=3)

def crown(d, cx, cy, s, c, e=(120, 84, 20)):
    pts = [(-.8, .3), (-.95, -.35), (-.55, -.02), (-.38, -.62), (-.12, -.08), (0, -.8), (.12, -.08), (.38, -.62), (.55, -.02), (.95, -.35), (.8, .3)]
    d.polygon([(cx + x * s, cy + y * s) for x, y in pts], fill=c, outline=e)
    for x, y in [(-.95, -.4), (-.38, -.68), (0, -.86), (.38, -.68), (.95, -.4)]:
        r = .1 * s; d.ellipse([cx + x * s - r, cy + y * s - r, cx + x * s + r, cy + y * s + r], fill=c, outline=e, width=2)
    d.rounded_rectangle([cx - .84 * s, cy + .28 * s, cx + .84 * s, cy + .52 * s], radius=int(.08 * s), fill=c, outline=e, width=3)
    for i, x in enumerate((-.5, 0, .5)):
        r = .08 * s; d.ellipse([cx + x * s - r, cy + .4 * s - r, cx + x * s + r, cy + .4 * s + r], fill=[RED, BLUE, RED][i])

def pattee(d, cx, cy, s, c):
    """그리스도 기사단 십자: 끝이 곧게 벌어진 십자와 그 안의 흰 십자"""
    for layer in (0, 1):
      for k in range(4):
        a = k * math.pi / 2; ca, sa = math.cos(a), math.sin(a)
        for pts, col in (([(.15, 0), (.17, -.62), (.38, -.70), (.38, -1), (-.38, -1), (-.38, -.70), (-.17, -.62), (-.15, 0)], c), ([(.055, .06), (.055, -.80), (-.055, -.80), (-.055, .06)], IV))[layer:layer + 1]:
            d.polygon([(cx + (x * ca - y * sa) * s, cy + (x * sa + y * ca) * s) for x, y in pts], fill=col)

def lion(im):
    """성 마르코의 날개 사자: 옆모습, 후광, 앞발 아래 펼친 책"""
    d = ImageDraw.Draw(im); X = lambda x: (.18 + x * .64) * w; Y = lambda y: (.10 + y * .80) * h; e = (112, 74, 16); g2 = (190, 138, 34)
    def pg(pts, c=GOLD): d.polygon([(X(x), Y(y)) for x, y in pts], fill=c, outline=e)
    def smooth(pts, c=GOLD):
        q = []; n = len(pts)
        for i in range(n):
            p0, p1, p2, p3 = [np.array(pts[(i + k) % n]) for k in (-1, 0, 1, 2)]
            for t in np.linspace(0, 1, 9)[:-1]: q.append(tuple(.5 * ((2 * p1) + (-p0 + p2) * t + (2*p0 - 5*p1 + 4*p2 - p3) * t*t + (-p0 + 3*p1 - 3*p2 + p3) * t**3)))
        pg(q, c)
    for x in (.70, .80):   # 뒤쪽 다리
        smooth([(x, .58), (x + .09, .60), (x + .07, .76), (x + .05, .88), (x + .10, .94), (x - .02, .95), (x - .01, .80)], g2)
    smooth([(.92, .50), (1.0, .38), (1.02, .20), (.95, .13), (.90, .20), (.96, .24), (.93, .38), (.86, .48)])   # 꼬리
    smooth([(.30, .42), (.50, .40), (.72, .42), (.90, .48), (.93, .62), (.84, .72), (.66, .68), (.48, .70), (.34, .66), (.26, .54)])   # 몸통
    smooth([(.82, .58), (.95, .60), (.92, .74), (.95, .88), (1.0, .94), (.87, .95), (.85, .80)])
    smooth([(.40, .60), (.50, .62), (.47, .78), (.49, .90), (.53, .94), (.40, .95), (.40, .80)], g2)
    for i in range(7):   # 날개: 겹친 깃 일곱 장
        t = i / 6; a = -1.95 + t * 1.25; L = .62 - .20 * t; bx, by = .50 + .10 * t, .47
        tip = (bx + math.cos(a) * L * .72, by + math.sin(a) * L * .84); n = (-math.sin(a) * .045, math.cos(a) * .06)
        smooth([(bx - .02, by), (bx + math.cos(a) * L * .3 + n[0], by + math.sin(a) * L * .4 + n[1]), (tip[0] + n[0] * .5, tip[1] + n[1] * .5), tip, (tip[0] - n[0], tip[1] - n[1]), (bx + math.cos(a) * L * .3 - n[0], by + math.sin(a) * L * .4 - n[1])], GOLD if i % 2 == 0 else g2)
    d.ellipse([X(.05), Y(.10), X(.37), Y(.50)], outline=GOLD, width=S * 4)   # 후광
    for k in range(13):   # 갈기
        a = k / 13 * math.tau; smooth([(.23 + math.cos(a - .3) * .08, .31 + math.sin(a - .3) * .11), (.23 + math.cos(a) * .165, .32 + math.sin(a) * .205), (.23 + math.cos(a + .3) * .08, .31 + math.sin(a + .3) * .11)], g2 if k % 2 else GOLD)
    smooth([(.14, .22), (.23, .18), (.31, .24), (.32, .36), (.24, .43), (.15, .41), (.09, .36), (.10, .29)])   # 얼굴
    pg([(.09, .33), (.16, .335), (.10, .365)], e); d.ellipse([X(.165), Y(.27), X(.195), Y(.305)], fill=(60, 30, 10))
    smooth([(.24, .18), (.27, .11), (.31, .20)]); smooth([(.30, .52), (.38, .60), (.28, .70), (.20, .74), (.12, .73), (.14, .68), (.24, .62)])   # 귀, 들어 올린 앞발
    pg([(-.02, .74), (.13, .70), (.13, .95), (-.02, .98)], IV); pg([(.13, .70), (.29, .74), (.29, .98), (.13, .95)], IV)   # 책
    for i in range(4):
        y = .78 + i * .045
        for a, b, s0, s1 in ((.005, .11, .0, -.025), (.155, .27, -.02, .01)): d.line([X(a), Y(y + s0), X(b), Y(y + s1)], fill=(110, 80, 50), width=S)
    return im

def saltire():
    im = new(IV); d = ImageDraw.Draw(im)
    for m in (1, -1):   # 부르고뉴 십자: 가지를 쳐낸 통나무 두 개
        a = math.atan2(h * .92, w * .94) * m; L = math.hypot(w, h) * .485; t = h * .052
        up, dn = [], []
        for i in range(57):
            u = -1 + 2 * i / 56; k = (i % 8); k2 = (i + 4) % 8
            up.append((u * L, -t - (t * 1.1 if k == 0 else (t * .55 if k == 1 else 0)))); dn.append((u * L, t + (t * 1.1 if k2 == 0 else (t * .55 if k2 == 1 else 0))))
        pts = up + dn[::-1]; d.polygon([(w / 2 + x * math.cos(a) - y * math.sin(a), h / 2 + x * math.sin(a) + y * math.cos(a)) for x, y in pts], fill=RED)
    return im

def amsterdam():
    im = new(RED); d = ImageDraw.Draw(im); R(d, .36, 0, .28, 1, (24, 22, 24))
    for i in range(3):
        cx, cy, r, t = w / 2, h * (.19 + i * .31), h * .105, h * .028
        for m in (1, -1): d.polygon([(cx - r - t, cy - m * r), (cx - r + t, cy - m * r), (cx + r + t, cy + m * r), (cx + r - t, cy + m * r)], fill=IV)
    return im

F = {}
F['england'] = cross(IV, RED); F['netherlands'] = amsterdam()
im = new(BLUE); d = ImageDraw.Draw(im)
for x, y in ((.32, .30), (.68, .30), (.5, .70)): lys(d, x * w, y * h, h * .20, GOLD)
F['france'] = im
im = new(IV); pattee(ImageDraw.Draw(im), w / 2, h / 2, h * .42, RED); F['portugal'] = im
F['spain'] = saltire(); F['venice'] = lion(new((140, 26, 34))); F['denmark'] = cross((172, 34, 40), IV, .37, .13)
im = new((36, 78, 140)); d = ImageDraw.Draw(im)
for x, y in ((.30, .31), (.70, .31), (.5, .72)): crown(d, x * w, y * h, h * .17, GOLD)
F['sweden'] = im
F['ottoman'] = new((132, 22, 30)); F['swahili'] = new((164, 60, 44)); F['malabar'] = new((178, 112, 50)); F['china'] = new((198, 146, 52)); F['korea'] = new((236, 230, 214)); F['new_spain'] = new((150, 122, 82))
im = new(IV); d = ImageDraw.Draw(im); y0 = .5   # 아시카가 두 줄 인(丸に二つ引)
d.ellipse([w / 2 - h * .33, h * .17, w / 2 + h * .33, h * .83], outline=DK, width=int(h * .035))
for y in (.36, .54): d.rectangle([w / 2 - h * .26, y * h, w / 2 + h * .26, (y + .10) * h], fill=DK)
F['japan'] = im

rng = np.random.default_rng(1517); yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
for n, (k, im) in enumerate(F.items()):
    a = np.asarray(im.resize((W, H), Image.LANCZOS)).astype(np.float32) / 255
    ph = n * .9; u = xx / W
    amp = 9 * u ** .7
    dy = amp * np.sin(u * 8.5 + ph + yy / H * .8); sl = np.cos(u * 8.5 + ph + yy / H * .8) * (.35 + .65 * u)   # 바람에 진 주름(장대 쪽은 팽팽)
    pad = 14; sy = np.clip((yy - pad - dy * .9) / (H - 2 * pad) * H, -5, H + 5); inside = (sy >= 0) & (sy <= H - 1) & (xx < W - 8 - 4 * np.sin(yy * .021 + ph))
    si = np.clip(sy, 0, H - 1).astype(int); c = a[si, xx.astype(int)]
    weave = 1 + .045 * np.sin(xx * 2.1) * np.sin(sy * 2.1) + rng.normal(0, .018, (H, W)); blot = np.asarray(Image.fromarray((rng.random((8, 12)) * 255).astype('uint8')).resize((W, H), Image.BICUBIC)).astype(np.float32) / 255
    shade = 1 + .30 * sl - .10 * (1 - np.abs(sl)); c = c * (shade * weave)[..., None]; c = c * (.90 + .14 * blot)[..., None]
    age = np.clip(1.5 * np.maximum(np.abs(u - .5) * 2, np.abs(sy / H - .5) * 2) ** 6, 0, 1)[..., None]; c = c * (1 - .22 * age) + np.array([.42, .32, .2]) * .10 * age
    hem = (xx < 13); c[hem] = np.array([.82, .76, .62]) * (shade * weave)[hem][..., None] * .9
    st = ((xx > 10) & (xx < 12) & ((yy % 9) < 5)) | (((sy < 5) | (sy > H - 6)) & ((xx % 9) < 5) & (sy.astype(int) % 5 == 3)); c[st] *= .62
    al = Image.fromarray((inside * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(.7))
    o = Image.fromarray((np.clip(c, 0, 1) * 255).astype('uint8')).convert('RGBA'); o.putalpha(al)
    o.save(f'{OUT}/{k}.png', optimize=True)
print('FLAGS', len(F))

#!/usr/bin/env python3
"""항구 진짜 지형(data/port_relief.json): 항구 좌표 둘레의 실제 고도 자료에서 언덕과 해안을 뽑는다. 오너 2026-12-27 16:04 "랜덤인가 고증인가".
쓰는 법: python3 tools/port_relief.py 임시폴더 [미리보기.png]. 자료: Terrain Tiles(Mapzen/AWS 공개 자료, terrarium). 출처 표기는 assets/ASSET_SOURCES.md.
바다가 보이는 쪽을 스스로 찾아 부두 앞을 바다로 돌리고, 가로 5.2km × 깊이 4km 를 41×25 칸으로 줄인다. 지금의 땅이라 1517년 뒤 메운 땅·깎인 언덕은 다를 수 있다."""
import base64, json, math, os, sys, time, urllib.request
import numpy as np
from PIL import Image
from scipy import ndimage as nd
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T = sys.argv[1]; os.makedirs(T, exist_ok=True); Z = 12
G = json.load(open(P + '/data/ports.json'))['Ports']; NX, NZ, WX, WZ = 41, 25, 5200.0, 4000.0
FIX = json.load(open(P + '/data/catalog/항구_옛자리.json')) if os.path.exists(P + '/data/catalog/항구_옛자리.json') else {}
def tile(x, y):
    f = f'{T}/{x}_{y}.png'
    if not os.path.exists(f):
        for i in range(4):
            try: open(f, 'wb').write(urllib.request.urlopen(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{Z}/{x}/{y}.png', timeout=30).read()); break
            except Exception: time.sleep(1 + 2 * i)
    a = np.asarray(Image.open(f).convert('RGB')).astype(np.float32); return a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
def area(lat, lon):   # 항구 둘레를 미터 격자(50m)로. 위가 북쪽
    n = 2 ** Z; fx = (lon + 180) / 360 * n; fy = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n; m = 40075016.7 * math.cos(math.radians(lat)) / n / 256
    r = int(math.ceil(7600 / m / 256)); cx, cy = int(fx), int(fy)
    big = np.vstack([np.hstack([tile((cx + i) % n, cy + j) for i in range(-r, r + 1)]) for j in range(-r, r + 1)])
    px, py = (fx - cx + r) * 256, (fy - cy + r) * 256; g = np.arange(-7000, 7001, 50) / m; yy, xx = np.meshgrid(g, g, indexing='ij')
    return nd.map_coordinates(nd.gaussian_filter(big, 25 / m), [py + yy, px + xx], order=1, mode='nearest')
def main(show=''):
    out, odd, pics, thin = {}, [], [], []
    for p, v in G.items():
        lat, lon = FIX.get(p, [v['lat'], v['lon']])[:2]; H = area(lat, lon); c = 140
        sea = H <= 0.6; lab, k = nd.label(sea); size = nd.sum(sea, lab, range(1, k + 1)) if k else []; sea = np.isin(lab, [i + 1 for i, s in enumerate(size) if s > 60]); river = False
        if sea.sum() < 200:   # 강 항구: 둘레에서 가장 낮은 물길을 물로 본다
            river = True; low = nd.minimum_filter(H, 9); sea = (H <= np.percentile(H[c - 60:c + 61, c - 60:c + 61], 6) + 1.0) & (H <= low + 1.5); lab, k = nd.label(nd.binary_dilation(sea)); size = nd.sum(sea, lab, range(1, k + 1)); sea = lab == (1 + int(np.argmax(size)))
        d, (iy, ix) = nd.distance_transform_edt(~sea, return_indices=True); far = d[c, c] * 50
        oy, ox = (iy[c, c], ix[c, c]) if not sea[c, c] else (c, c)
        if sea[c, c]: d2, (iy2, ix2) = nd.distance_transform_edt(sea, return_indices=True); oy, ox = iy2[c, c], ix2[c, c]
        best, th = -9, 0.0
        for a in np.arange(0, 2 * math.pi, math.pi / 24):   # 바다 쪽
            dx, dy = math.sin(a), -math.cos(a); s = 0.0
            for r_ in range(3, 34, 3):
                for w in (-0.5, 0, 0.5):
                    ex, ey = math.sin(a + w), -math.cos(a + w); X, Y = int(ox + ex * r_), int(oy + ey * r_); U, V = int(ox - ex * r_), int(oy - ey * r_)
                    if 0 <= X < 281 and 0 <= Y < 281: s += sea[Y, X] * (1.4 if w == 0 else 0.8)
                    if 0 <= U < 281 and 0 <= V < 281: s += (not sea[V, U]) * (1.2 if w == 0 else 0.6)
            if s > best: best, th = s, a
        sx, sy = math.sin(th), -math.cos(th); rx, ry = -sy, sx   # s = 바다, r = 부두에서 바다를 볼 때 오른쪽이 아니라 화면 오른쪽(바다에서 뭍을 볼 때)
        rx, ry = sy, -sx
        gx = np.linspace(-WX / 2, WX / 2, NX) / 50; gz = np.linspace(-WZ * 0.08, WZ * 0.92, NZ) / 50; zz, xx = np.meshgrid(gz, gx, indexing='ij')
        Y, X = oy + ry * xx - sy * zz, ox + rx * xx - sx * zz
        h = nd.map_coordinates(nd.gaussian_filter(np.where(sea, 0, np.maximum(H, 1.0)), 1.2), [Y, X], order=1, mode='nearest'); w = nd.map_coordinates(sea.astype(float), [Y, X], order=1, mode='nearest')
        base = float(np.percentile(h[2:8, 12:29], 10)) if river else 0.0; h = np.clip(h - base, 0, None)
        q = np.where(w > 0.5, 0, np.clip(np.round(4 * np.sqrt(h)) + 1, 1, 255)).astype(np.uint8)   # 0 = 물, 그 밖 = 4√m + 1
        out[p] = {'g': base64.b64encode(q.tobytes()).decode(), 'max': int(h.max()), 'deg': int(round(math.degrees(th))) % 360, 'river': river}
        if (q[4:14, 12:29] > 0).mean() < 0.55: thin.append(v['name']); del out[p]; continue   # 너무 낮아 물로 잡힌 삼각주: 예전 지형(landforms.json)을 쓴다
        if far > 3000: odd.append((v['name'], int(far)))
        pics.append((v['name'], q, out[p]))
    json.dump({'note': __doc__, 'nx': NX, 'nz': NZ, 'wx': WX, 'wz': WZ, 'ports': out}, open(P + '/data/port_relief.json', 'w'), ensure_ascii=False, separators=(',', ':'))
    print(len(out), '강 항구', [G[p]['name'] for p in out if out[p]['river']], '바다가 먼 곳', odd, '예전 지형', thin)
    if show:
        from PIL import ImageDraw, ImageFont
        W = Image.new('RGB', (13 * 170 + 10, 14 * 128 + 10), (24, 18, 12)); D = ImageDraw.Draw(W); F = ImageFont.truetype(P + '/assets/fonts/' + next(f for f in sorted(os.listdir(P + '/assets/fonts')) if f.endswith(('.ttf', '.otf')) and 'KR' in f), 15)
        for i, (n, q, o) in enumerate(pics):
            hm = np.where(q == 0, 0, ((q - 1) / 4.0) ** 2); hh = nd.zoom(hm, 4, order=1); wt = nd.zoom((q == 0).astype(float), 4, order=1) > 0.5
            gy, gxx = np.gradient(hh); sh = np.clip(0.75 + (gxx + gy) * 0.03, 0.35, 1.2); t = np.clip(hh / 260, 0, 1)[..., None]
            c = (np.array([106, 134, 70]) * (1 - t) + np.array([176, 150, 110]) * t) * sh[..., None]; c[wt] = (52, 98, 120); im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)[::-1])
            x, y = 8 + (i % 13) * 170, 6 + (i // 13) * 128; W.paste(im, (x, y)); D.text((x + 2, y + 101), f"{n} {o['max']}m{' 강' if o['river'] else ''}", (240, 220, 180), font=F)
        W.save(show)
main(sys.argv[2] if len(sys.argv) > 2 else '')

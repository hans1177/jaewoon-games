#!/usr/bin/env python3
"""세계 해도 원화(event_chart_world, 로블록스판과 같은 그림) 위에 항구 181곳을 자동으로 놓는다.
1) 원화의 육지(베이지)/바다(청록) 색을 나눠 실제 해안선(Natural Earth 110m)과 겹침이 최대인 경위도→그림 변환을 찾는다(fit).
2) 그림이 손그림이라 생기는 지역 오차는 REGION_SHIFT 로 보정하고, 마지막에 가장 가까운 해안 픽셀에 붙인다.
사용: python3 chart_fit.py <event_chart_world.jpg> <land.json> <ports.json> <fit.json> <출력 chart_ports.json>"""
import json, sys
import numpy as np
from PIL import Image, ImageFilter
from numpy.lib.stride_tricks import sliding_window_view

art, _land, ports_json, fit_json, out_path = sys.argv[1:6]
f = json.load(open(fit_json))
# 손그림 오차: 일본 열도는 그림에서 동쪽으로 더 떨어져 있다(눈검사)
REGION_SHIFT = [(lambda lon, lat: lon > 127 and 24 < lat < 46, (0.03, 0.0))]
img = Image.open(art).convert('RGB'); W, H = img.size
a = np.asarray(img.filter(ImageFilter.MedianFilter(5))).astype(int)
R, G, B = a[..., 0], a[..., 1], a[..., 2]
land = (R > G + 5) & (R > B + 25) & (R > 150)
sea = ((B > R) | (G > R)) & ~land
coast = land & sliding_window_view(np.pad(sea, 3), (7, 7)).any(axis=(2, 3))
ys, xs = np.nonzero(coast)
P = json.load(open(ports_json))['Ports']
out = {}
for pid, p in P.items():
    u = f['x0'] + (p['lon'] + 180) * f['sx']; v = f['y0'] - p['lat'] * f['sy']
    for cond, (du, dv) in REGION_SHIFT:
        if cond(p['lon'], p['lat']):
            u += du; v += dv
    x, y = u * W, v * H
    d2 = (xs - x) ** 2 + (ys - y) ** 2; i = int(d2.argmin())
    if d2[i] ** 0.5 <= 60:
        x, y = float(xs[i]), float(ys[i])
    out[pid] = [round(x / W, 5), round(y / H, 5)]
json.dump({"note": "세계 해도 원화 위 항구 위치(가로·세로 비율 0~1). tools/chart_fit.py 가 만든다. 거리·항해일 계산은 경위도 그대로.",
           "fit": f, "ports": out}, open(out_path, 'w'), ensure_ascii=False)
print('CHART_PORTS', len(out))

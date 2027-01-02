#!/usr/bin/env python3
"""해도 음영(assets/ui/chart/chart_relief.webp): 실제 고도·수심(Terrain Tiles, Mapzen/AWS 공개 자료)으로 산맥 그늘과 바다 깊이를 만든다(오너 "해도: 실제 수심·산맥 음영").
 python3 tools/chart_relief.py <타일 폴더>   (4단계 타일 x 0~15, y 1~11 을 받아 둔 곳)
 R 산그늘(0.5=평지) · G 땅 높이 · B 바다 깊이. 메르카토르라 해도와 자리가 그대로 맞는다."""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
Y0, Y1 = 0.1122594, 0.7096004
def t(x, y):
    a = np.asarray(Image.open(f"{sys.argv[1]}/{x}_{y}.png").convert("RGB")).astype(np.float32)
    return a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
H = np.vstack([np.hstack([t(x, y) for x in range(16)]) for y in range(1, 12)])
top = int(round(Y0 * 4096)) - 256
H = H[top:top + int(round((Y1 - Y0) * 4096))]
land = np.clip(nd.gaussian_filter(H, 0.7), 0, None)
shade = 0
for s, w in ((0.8, 0.6), (2.6, 0.4)):   # 가까운 골과 큰 산줄기
    g = nd.gaussian_filter(land, s, mode="wrap")
    dy, dx = np.gradient(g)
    v = (-dx - dy) / (260.0 / s ** 0.35)      # 왼쪽 위에서 드는 빛
    shade = shade + w * np.tanh(v)
R = np.clip(0.5 + 0.5 * shade, 0, 1)
G = np.clip(land / 5200.0, 0, 1) ** 0.6
B = np.clip(nd.gaussian_filter(-H, 1.2) / 6200.0, 0, 1) ** 0.75
Image.fromarray((np.stack([R, G, B], -1) * 255).astype(np.uint8)).save(os.path.dirname(os.path.abspath(__file__)) + "/../assets/ui/chart/chart_relief.webp", quality=88, method=6)
print(H.shape, H.min(), H.max())

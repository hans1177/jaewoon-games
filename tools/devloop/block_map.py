#!/usr/bin/env python3
"""길 막힘 지도 (바이브 엔진 v6 월드 · 2026-11-29).

항구 장면이 남기는 NpcRouteBlockedAt(막힌 주민 자리 x,z 목록)를 위에서 내려다본 사진(studio_shots 'top' 각도:
카메라 (-100,330,1) → (-100,0,0), 시야 60도) 위에 빨간 점으로 찍는다.
사용: block_map.py <위에서 본 사진.jpg> "<x,z;x,z;…>" [--out 지도.png]
"""
import math
import sys

from PIL import Image, ImageDraw

CAM = (-100.0, 330.0, 1.0)
LOOK = (-100.0, 0.0, 0.0)
FOV = 60.0


def project(x, z, w, h):
    # 카메라는 거의 수직으로 내려다본다: 화면 가로 = 월드 -Z? studio 'top' 은 위(+Y)가 화면 위가 되도록 LookVector -Y, Up=+X 근사
    depth = CAM[1]
    half = math.tan(math.radians(FOV / 2)) * depth  # 화면 세로 절반이 덮는 월드 거리
    sx = w / 2 + (z - CAM[2]) / half * (h / 2)
    sy = h / 2 - (x - CAM[0]) / half * (h / 2)
    return sx, sy


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    im = Image.open(argv[0]).convert("RGB")
    d = ImageDraw.Draw(im)
    pts = [tuple(map(float, p.split(","))) for p in argv[1].split(";") if "," in p]
    for x, z in pts:
        sx, sy = project(x, z, im.width, im.height)
        d.ellipse([sx - 7, sy - 7, sx + 7, sy + 7], outline=(255, 40, 40), width=3)
    d.text((8, 8), f"막힌 주민 {len(pts)}명", fill=(255, 230, 120))
    out = argv[argv.index("--out") + 1] if "--out" in argv else "block_map.png"
    im.save(out)
    print(f"길 막힘 지도: {len(pts)}점 → {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

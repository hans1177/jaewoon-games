#!/usr/bin/env python3
"""교역품 3D 제작부 자동 채점(바이브가 스스로 고르기): 새 정면 썸네일 vs 원판 원화, 지금 게임 썸네일 vs 원화.
모양(알파 겹침 IoU)과 색(겹친 곳 평균 색 차이)을 0~1 점수로. 새 점수가 지금보다 높거나 같으면 [채택], 아니면 [기존 유지].
python3 goods3d_score.py <새 thumbs 폴더> <원화 폴더> <게임 goods3d_ai 폴더> <out.json>"""
import json, os, sys
import numpy as np
from PIL import Image

new_dir, art_dir, cur_dir, out = sys.argv[1:5]
CASK = {'beer': 'oak_cask_barley', 'sake': 'oak_cask_rice', 'wine': 'oak_cask_grape', 'rum': 'oak_cask_cane',
        'p_aged_beer': 'oak_cask_barley_reserve', 'p_vintage_wine': 'oak_cask_grape_reserve', 'p_sake': 'oak_cask_rice',
        'p_sugar_rum': 'oak_cask_cane', 'p_beer': 'oak_cask_maize', 'p_wine': 'oak_cask_dried_fruit'}


def norm(p, s=96):
    im = Image.open(p).convert('RGBA'); a = np.array(im)[:, :, 3]
    ys, xs = np.where(a > 16)
    if len(xs) == 0:
        return None
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    side = max(x1 - x0, y1 - y0); cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    c = Image.new('RGBA', (side, side)); c.paste(im.crop((cx - side // 2, cy - side // 2, cx - side // 2 + side, cy - side // 2 + side)), (0, 0))
    return np.array(c.resize((s, s), Image.LANCZOS)).astype(np.float32) / 255.0


def score(p, art):
    if p is None or not os.path.isfile(p):
        return None
    m = norm(p)
    if m is None:
        return 0.0
    ma, mb = art[:, :, 3] > 0.5, m[:, :, 3] > 0.5
    iou = (ma & mb).sum() / max(1, (ma | mb).sum())
    both = ma & mb
    col = 1 - float(np.abs(art[both, :3] - m[both, :3]).mean()) if both.any() else 0
    return round(0.5 * iou + 0.5 * col, 4)


res = {}
for f in sorted(os.listdir(new_dir)):
    if not f.endswith('.png'):
        continue
    gid = f[:-4]; ap = os.path.join(art_dir, CASK.get(gid, gid) + '.png')
    if not os.path.isfile(ap):
        continue
    art = norm(ap)
    n = score(os.path.join(new_dir, f), art); c = score(os.path.join(cur_dir, f), art)
    res[gid] = {'new': n, 'current': c, 'verdict': '채택' if c is None or (n or 0) >= c else '기존 유지'}
json.dump(res, open(out, 'w'), ensure_ascii=False, indent=1)
a = sum(1 for v in res.values() if v['verdict'] == '채택')
print(f'GOODS3D_SCORE adopt={a} keep={len(res) - a} total={len(res)}')

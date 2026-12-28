#!/usr/bin/env python3
"""캐릭터 시트 자동 채점(무료, 숫자로): 여러 장 뽑아 제일 나은 것을 고르는 '초안 → 선택 → 본판' 방식에 쓴다.
세 사람(앞·옆·뒤)이 떨어져 서 있나 / 머리부터 발까지 다 나왔나 / 키가 서로 같나 / 배경이 깨끗한가 / 흐리지 않은가 / 7등신에 가까운 몸 비율인가.
얼굴·손·옷 고증·노출은 여기서 판단하지 못한다(노출 검사와 사람 눈검수는 그대로).
python3 char_sheet_score.py <png...>"""
import sys
import numpy as np
from PIL import Image


def score(path):
    im = Image.open(path).convert('RGB'); im = im.resize((384, max(1, int(384 * im.height / im.width))), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32); H, W, _ = a.shape
    edge = np.concatenate([a[:6].reshape(-1, 3), a[:, :6].reshape(-1, 3), a[:, -6:].reshape(-1, 3)])
    bg = np.median(edge, 0); noise = float(np.abs(edge - bg).mean())
    fg = np.abs(a - bg).max(2) > max(34, noise * 3)
    col = fg.mean(0) > 0.03
    runs, s = [], None
    for x in range(W + 1):
        on = x < W and col[x]
        if on and s is None:
            s = x
        elif not on and s is not None:
            if x - s > W * 0.05:
                runs.append((s, x))
            s = None
    box = []
    for x0, x1 in runs:
        ys = np.where(fg[:, x0:x1].sum(1) > 2)[0]
        if len(ys) and ys.max() - ys.min() > H * 0.4:
            box.append((x0, x1, int(ys.min()), int(ys.max())))
    r = {'figures': len(box)}
    r['count'] = {3: 1.0, 2: 0.45, 4: 0.45}.get(len(box), 0.0)
    r['whole'] = float(np.mean([(b[2] > H * 0.012) and (b[3] < H * 0.988) for b in box])) if box else 0.0
    h = [b[3] - b[2] for b in box]
    r['same_height'] = float(np.clip(1 - (max(h) - min(h)) / max(h) * 5, 0, 1)) if len(h) > 1 else 0.0
    r['clean_bg'] = float(np.clip(1 - noise / 22, 0, 1))
    g = a.mean(2); lap = np.abs(4 * g[1:-1, 1:-1] - g[:-2, 1:-1] - g[2:, 1:-1] - g[1:-1, :-2] - g[1:-1, 2:])
    m = fg[1:-1, 1:-1]; r['sharp'] = float(np.clip((lap[m].mean() if m.any() else 0) / 28, 0, 1))
    w = np.median([(b[1] - b[0]) / max(1, b[3] - b[2]) for b in box]) if box else 1
    r['slim'] = float(np.clip(1 - max(0, w - 0.48) * 4, 0, 1))
    r['total'] = round(0.34 * r['count'] + 0.22 * r['whole'] + 0.12 * r['same_height'] + 0.12 * r['clean_bg'] + 0.10 * r['sharp'] + 0.10 * r['slim'], 4)
    return {k: (round(v, 3) if isinstance(v, float) else v) for k, v in r.items()}


if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p.split('/')[-1], score(p))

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


def creature_score(png):
    """동물 베이크용 상단 측면과 하단 두 칸 검사. 방향·해부학 최종 승인과 구분한다."""
    import numpy as np
    from PIL import Image
    try:
        with Image.open(png) as im:
            if im.format != 'PNG' or im.size != (512, 512):
                return 0., ['resolution']
            rgba = np.asarray(im.convert('RGBA'))
    except (OSError, ValueError):
        return 0., ['decode']
    if rgba[:, :, 3].min() != 255:
        return 0., ['alpha']
    a = rgba[:, :, :3].astype(np.float32)
    edge = np.vstack((a[:5], a[-5:], a[:, :5].transpose(1, 0, 2), a[:, -5:].transpose(1, 0, 2)))
    bg = np.median(edge, axis=(0, 1))
    fg = np.abs(a - bg).max(2) > 38
    reasons, panels, heights, detail = [], [], [], []
    if bg.min() < 145 or np.abs(edge - bg).mean() > 12:
        reasons.append('background')
    for name, rows, cols in [('side', slice(256), slice(None)),
                             ('front', slice(256, None), slice(256)),
                             ('rear', slice(256, None), slice(256, None))]:
        m = fg[rows, cols]
        y, x = np.where(m)
        if m.mean() < .055 or m.mean() > .72:
            reasons.append(name + '_coverage')
            continue
        if any(b.sum() >= 6 for b in (m[:3], m[-3:], m[:, :3], m[:, -3:])):
            reasons.append(name + '_clipped')
        w, h = int(np.ptp(x)) + 1, int(np.ptp(y)) + 1
        if h < 115 or w < m.shape[1] * .18:
            reasons.append(name + '_size')
        heights.append(h)
        g = a[rows, cols].mean(2)
        lap = np.abs(4*g[1:-1,1:-1] - g[:-2,1:-1] - g[2:,1:-1] - g[1:-1,:-2] - g[1:-1,2:])
        inner = m[1:-1,1:-1] & m[:-2,1:-1] & m[2:,1:-1] & m[1:-1,:-2] & m[1:-1,2:]
        sharp = float(lap[inner].mean()) if inner.any() else 0.
        if sharp < 3:
            reasons.append(name + '_blur')
        detail.append(min(1., sharp / 22))
        crop = g[y.min():y.max()+1, x.min():x.max()+1]
        panels.append(np.asarray(Image.fromarray(crop).resize((64, 64))))
    if len(panels) == 3:
        if min(heights) < .70 * max(heights):
            reasons.append('scale')
        for i, panel in enumerate(panels):
            for other in panels[:i]:
                if min(np.abs(panel - v).mean() for v in (other, other[:, ::-1])) < 7:
                    reasons.append('duplicate')
    if reasons:
        return 0., sorted(set(reasons))
    return round(.5 * min(heights) / max(heights) + .5 * min(detail), 4), []


def avian_sheet_score(png):
    """Numeric layout intake only: side-left, front-upper-right, dorsal-lower-right.
    Does not identify species, prove viewing direction, or approve a bake.
    """
    try:
        with Image.open(png) as im:
            if im.format != 'PNG' or im.size != (768, 512):
                return 0., ['avian_resolution']
            rgba = np.asarray(im.convert('RGBA'))
    except (OSError, ValueError):
        return 0., ['decode']
    if rgba[:, :, 3].min() != 255:
        return 0., ['alpha']
    a = rgba[:, :, :3].astype(np.float32)
    edge = np.concatenate((a[:5].reshape(-1, 3), a[-5:].reshape(-1, 3),
                           a[:, :5].reshape(-1, 3), a[:, -5:].reshape(-1, 3)))
    bg = np.median(edge, axis=0)
    fg = np.abs(a - bg).max(2) > 35
    reasons, panels, detail = [], [], []
    if bg.min() < 145 or np.abs(edge-bg).mean() > 12:
        reasons.append('background')
    # Match the native avian recipe's expected arrangement, rather than the
    # quadruped top-side/bottom-front/bottom-rear layout.
    for name, rows, cols in [('side', slice(None), slice(384)),
                             ('front', slice(256), slice(384,None)),
                             ('dorsal', slice(256,None), slice(384,None))]:
        m = fg[rows, cols]
        y, x = np.where(m)
        if m.mean() < .055 or m.mean() > .72:
            reasons.append(name+'_coverage')
            continue
        if any(b.sum() >= 6 for b in (m[:3], m[-3:], m[:, :3], m[:, -3:])):
            reasons.append(name+'_clipped')
        if int(np.ptp(x))+1 < m.shape[1]*.18 or int(np.ptp(y))+1 < m.shape[0]*.22:
            reasons.append(name+'_size')
        if name == 'side' and x.min() >= a.shape[1]*.15:
            reasons.append('side_position')
        if name == 'front' and y.min() >= a.shape[0]*.20:
            reasons.append('front_position')
        g = a[rows, cols].mean(2)
        lap = np.abs(4*g[1:-1,1:-1] - g[:-2,1:-1] - g[2:,1:-1] - g[1:-1,:-2] - g[1:-1,2:])
        inner = m[1:-1,1:-1] & m[:-2,1:-1] & m[2:,1:-1] & m[1:-1,:-2] & m[1:-1,2:]
        sharp = float(lap[inner].mean()) if inner.any() else 0.
        if sharp < 3: reasons.append(name+'_blur')
        detail.append(min(1.,sharp/22))
        crop = g[y.min():y.max()+1,x.min():x.max()+1]
        panels.append(np.asarray(Image.fromarray(crop).resize((64,64))))
    for i,panel in enumerate(panels):
        for other in panels[:i]:
            if min(np.abs(panel-v).mean() for v in (other,other[:,::-1])) < 7:
                reasons.append('duplicate')
    # Cheap bounded major-component count on a quarter-resolution silhouette.
    # This is an intake heuristic, not native geometry or view recognition.
    small = np.asarray(Image.fromarray(fg.astype('uint8')*255).resize((192,128), Image.Resampling.NEAREST)).copy()>0
    seen = np.zeros(small.shape, dtype=bool); major = 0; h,w=small.shape
    for yy,xx in zip(*np.where(small)):
        if seen[yy,xx]: continue
        stack=[(yy,xx)];seen[yy,xx]=True;count=0
        while stack:
            y,x=stack.pop();count+=1
            for ny,nx in ((y-1,x),(y+1,x),(y,x-1),(y,x+1)):
                if 0<=ny<h and 0<=nx<w and small[ny,nx] and not seen[ny,nx]:
                    seen[ny,nx]=True;stack.append((ny,nx))
        if count>h*w*.025:major+=1
    if major!=3: reasons.append('three_major_components')
    if reasons: return 0., sorted(set(reasons))
    return round(.5+.5*min(detail),4), []


if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p.split('/')[-1], score(p))

#!/usr/bin/env python3
"""교역품 3D 재제작(2026-12-26 오너 "교역품 허접한 거 많다, 원화 보고 제작하면 되지 않나?").
원판 512px 상품 원화 한 장 → 무료 공개 모델 TripoSR(MIT, Stability AI·Tripo AI)로 3D 메시(정점 색) → GLB.
빌드 서버 CPU 에서 돈다(유료·키 없음). 결과는 검수용 묶음으로만 내고, 사람이 고른 것만 게임에 넣는다.

사용: python3 goods3d_gen.py <TripoSR 폴더> <원화 폴더> <출력 폴더> [상품 id ...]
  상품 id 를 안 주면 data/goods3d_queue.json 의 순서대로(SHARD/SHARDS 환경변수로 나눠 돌림).
각 상품: out/<id>.glb, out/<id>.json(원화 sha256·모델·설정·삼각형 수·걸린 시간).
선택: GOODS3D_SOURCE_MODE=rgb_white GOODS3D_MATTE_REVIEW=검수표.json; 새 원화 직행 ID, 미검수는 HOLD.
"""
import hashlib, json, os, sys, time

tsr_dir, art_dir, out_dir = sys.argv[1], sys.argv[2], sys.argv[3]
ids = sys.argv[4:]
SOURCE_MODE = os.environ.get('GOODS3D_SOURCE_MODE', 'legacy_alpha')
if SOURCE_MODE not in ('legacy_alpha', 'rgb_white'):
    raise ValueError('Unknown GOODS3D_SOURCE_MODE: ' + SOURCE_MODE)
# Opt-in only: new RGB sources require explicit per-image reviewed matte receipts.
# Legacy default does not import or execute the new adapter.
if SOURCE_MODE == 'rgb_white':
    from goods3d_source import resolve_art, prepared_rgba, MatteHold
    review_path = os.environ.get('GOODS3D_MATTE_REVIEW', '')
    MATTE_REVIEW = json.load(open(review_path, encoding='utf-8')) if review_path else {}
    if not isinstance(MATTE_REVIEW, dict):
        raise ValueError('GOODS3D_MATTE_REVIEW must map exact goods IDs to reviewed receipts')
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, tsr_dir)
os.makedirs(out_dir, exist_ok=True)

import types
# 원화는 이미 배경이 투명(알파)이라 배경 지우기(rembg)는 안 쓴다 → 무거운 의존성 대신 빈 모듈
sys.modules.setdefault('rembg', types.ModuleType('rembg'))
import numpy as np
import torch
from PIL import Image
from tsr.system import TSR
from tsr.utils import resize_foreground

MC_RES = int(os.environ.get('GOODS3D_MC', '256'))   # 표면 해상도(높을수록 세밀, 느림)
FG = float(os.environ.get('GOODS3D_FG', '0.85'))
MAX_TRIS = int(os.environ.get('GOODS3D_MAX_TRIS', '10000'))  # 게임용 예산(vibe_stages town_prop 보다 작게)

if not ids:
    # 다시 만들 것만(GOODS3D_IDS, 예: 보류분) 또는 전체 대기열 → SHARD/SHARDS 로 나눔
    env_ids = os.environ.get('GOODS3D_IDS', '').replace(',', ' ').split()
    q = env_ids or json.load(open(os.path.join(proj, 'data/goods3d_queue.json')))
    shard, shards = int(os.environ.get('SHARD', '0')), int(os.environ.get('SHARDS', '1'))
    ids = [g for i, g in enumerate(q) if i % shards == shard]

torch.set_num_threads(max(1, os.cpu_count() or 1))
if SOURCE_MODE == 'legacy_alpha':
    model = TSR.from_pretrained('stabilityai/TripoSR', config_name='config.yaml', weight_name='model.ckpt')
    model.renderer.set_chunk_size(8192)
    model.to('cpu')
else:
    model = None  # an unreviewed RGB batch must HOLD without loading the model


def art_key(gid):
    """원판 GoodIcon 규칙과 같은 원화 이름(술은 통 원화). good_icon.gd 와 같은 표."""
    cask = {'beer': 'oak_cask_barley', 'sake': 'oak_cask_rice', 'wine': 'oak_cask_grape', 'rum': 'oak_cask_cane',
            'p_aged_beer': 'oak_cask_barley_reserve', 'p_vintage_wine': 'oak_cask_grape_reserve', 'p_sake': 'oak_cask_rice',
            'p_sugar_rum': 'oak_cask_cane', 'p_beer': 'oak_cask_maize', 'p_wine': 'oak_cask_dried_fruit'}
    return cask.get(gid, gid)


def decimate(mesh, limit):
    """삼각형을 limit 까지 줄이고, 줄이며 사라진 정점 색은 원래 메시의 가장 가까운 정점 색으로 다시 칠한다."""
    if len(mesh.faces) <= limit:
        return mesh
    import trimesh
    from scipy.spatial import cKDTree
    try:
        small = mesh.simplify_quadric_decimation(face_count=limit)
    except TypeError:
        small = mesh.simplify_quadric_decimation(limit)
    cols = np.asarray(mesh.visual.vertex_colors)
    _, idx = cKDTree(mesh.vertices).query(small.vertices)
    small.visual = trimesh.visual.ColorVisuals(small, vertex_colors=cols[idx])
    return small


STRIP = os.environ.get('GOODS3D_STRIP', '1') == '1'
PROJECT = os.environ.get('GOODS3D_PROJECT', '1') == '1'
SMOOTH = int(os.environ.get('GOODS3D_SMOOTH', '6'))


def project_art(mesh, rgba):
    """원화 선명하게 입히기: TripoSR 입력 카메라(+x 쪽, 거리 1.9, 실측 배율 1.25)로 정점을 원화에 투영해
    앞을 보는 정점은 원화 색을 그대로(정면일수록 강하게), 옆·뒤는 모델이 만든 색 유지. 실측: 후추 정면 색 오차 0.15."""
    import math
    V = np.asarray(mesh.vertices); Nn = np.asarray(mesh.vertex_normals)
    C = np.asarray(mesh.visual.vertex_colors).astype(np.float32)
    H, W = rgba.shape[:2]; d = 1.9; f = 1.25 * 0.5 * H / math.tan(math.radians(20))
    to_cam = np.array([d, 0, 0]) - V
    cosv = (to_cam * Nn).sum(1) / np.maximum(np.linalg.norm(to_cam, axis=1), 1e-6)
    dep = np.maximum(d - V[:, 0], 1e-3)
    u = (W / 2 + f * V[:, 1] / dep).astype(int); v = (H / 2 - f * V[:, 2] / dep).astype(int)
    ok = (cosv > 0.25) & (u >= 0) & (u < W) & (v >= 0) & (v < H)
    px = np.zeros((len(V), 4), np.float32); px[ok] = rgba[v[ok], u[ok]]
    ok &= px[:, 3] > 0.9
    # 가려진 정점(앞에 다른 면이 있음) 거르기: 같은 화소에서 카메라에 가장 가까운 깊이 근처만
    key = v * W + u; zbuf = {}
    for i in np.where(ok)[0]:
        k = key[i]; zbuf[k] = min(zbuf.get(k, 9.0), dep[i])
    near = np.array([ok[i] and dep[i] <= zbuf.get(key[i], 9.0) + 0.04 for i in range(len(V))])
    w = np.clip((cosv - 0.25) / 0.35, 0, 1) * near
    C[:, :3] = C[:, :3] * (1 - w[:, None]) + px[:, :3] * 255.0 * w[:, None]
    import trimesh
    mesh.visual = trimesh.visual.ColorVisuals(mesh, vertex_colors=np.clip(C, 0, 255).astype(np.uint8))
    return mesh, int(near.sum())


def strip_backdrop(mesh):
    """원화 뒤 회색 바탕(0.5)이 바닥 판으로 굳은 면을 지운다: 아래쪽의 채도 낮은 회색 면 → 제거,
    남은 것 중 가장 큰 덩어리만. 납작한 판은 면이 촘촘해 전체의 절반을 넘기도 함 → 90% 넘을 때만 보류."""
    import trimesh
    c = np.asarray(mesh.visual.vertex_colors)[:, :3].astype(np.float32) / 255.0
    fc = c[mesh.faces].mean(axis=1)
    mx, mn = fc.max(axis=1), fc.min(axis=1)
    sat = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    # 바닥 판은 아래쪽(TripoSR z 위 좌표에서 아래 18%)에만 생긴다 → 회색 상품(철·은)의 몸통은 건드리지 않음
    zc = mesh.vertices[mesh.faces][:, :, 2].mean(axis=1)
    z0, z1 = mesh.vertices[:, 2].min(), mesh.vertices[:, 2].max()
    low = zc < z0 + 0.18 * max(z1 - z0, 1e-6)
    gray = low & (sat < 0.15) & (mx > 0.15) & (mx < 0.75)
    if gray.mean() > 0.9 or not gray.any():   # 거의 전부가 바닥 판이면 판단 보류(원래대로)
        return mesh, 0
    keep = mesh.submesh([np.where(~gray)[0]], append=True)
    parts = keep.split(only_watertight=False)
    if len(parts) > 1:
        keep = max(parts, key=lambda m: len(m.faces))
    return keep, int(gray.sum())


def sil_score(mesh, rgba, n=128):
    """원화와 얼마나 닮았나(0~1): 정면 투영 실루엣 IoU 0.6 + 앞면 투영 색 일치 0.4. 사람이 보던 '판이 붙었다/모양 깨졌다'를 숫자로."""
    import math
    V = np.asarray(mesh.vertices); H, W = rgba.shape[:2]; d = 1.9; f = 1.25 * 0.5 * H / math.tan(math.radians(20))
    dep = np.maximum(d - V[:, 0], 1e-3)
    u = W / 2 + f * V[:, 1] / dep; v = H / 2 - f * V[:, 2] / dep
    grid = np.zeros((n, n), bool)
    ui = np.clip((u / W * n).astype(int), 0, n - 1); vi = np.clip((v / H * n).astype(int), 0, n - 1)
    grid[vi, ui] = True
    from scipy.ndimage import binary_closing, binary_fill_holes
    grid = binary_fill_holes(binary_closing(grid, iterations=2))
    al = np.array(Image.fromarray((rgba[:, :, 3] * 255).astype(np.uint8)).resize((n, n))) > 127
    iou = (grid & al).sum() / max(1, (grid | al).sum())
    C = np.asarray(mesh.visual.vertex_colors)[:, :3].astype(np.float32) / 255.0
    ok = (u >= 0) & (u < W) & (v >= 0) & (v < H)
    px = rgba[v[ok].astype(int), u[ok].astype(int)]
    m = px[:, 3] > 0.9
    col = 1 - float(np.abs(px[m, :3] - C[ok][m]).mean()) if m.any() else 0.0
    return round(0.6 * float(iou) + 0.4 * col, 4), round(float(iou), 4)


TEX = int(os.environ.get('GOODS3D_TEX', '1024'))   # 0 = 텍스처 없이 정점 색(예전 방식)


# 재질 느낌(타 엔진의 '스마트 재질' 방식): 원화 색은 그대로, 빛 받는 성질만 상품 종류별로
GLOSSY = ('glass', 'porcelain', 'gem', 'amber', 'pearl', 'lacquer', 'jade', 'ivory', 'coral', 'mirror', 'faience', 'enamel')
SATIN = ('silk', 'gold', 'silver', 'copper', 'tin', 'iron', 'steel', 'brass', 'wine', 'oil', 'honey', 'wax', 'leather')
MATTE = ('wool', 'cotton', 'cloth', 'linen', 'flour', 'rice', 'wheat', 'salt', 'sugar', 'feather', 'fur', 'paper', 'coal')


def roughness_of(gid):
    for keys, v in ((GLOSSY, 0.28), (SATIN, 0.5), (MATTE, 0.97)):
        if any(k in gid for k in keys):
            return v
    return 0.8


# 세밀 지시: AI 가 뒷면 재질을 잘못 짚는 상품만 '원화의 이 자리 재질로 뒤를 덮어라'를 적는다(원화 그림 테두리 기준 0~1 좌표)
_hp = os.path.join(proj, 'data/goods3d_hints.json')
HINTS = json.load(open(_hp)) if os.path.isfile(_hp) else {}


def hint_patch(rgba, blur, at):
    ys, xs = np.where(rgba[:, :, 3] > 0.5); H, W = rgba.shape[:2]; n = max(24, W // 14)
    x = int(np.clip(xs.min() + at[0] * np.ptp(xs) - n / 2, 0, W - n)); y = int(np.clip(ys.min() + at[1] * np.ptp(ys) - n / 2, 0, H - n))
    b = blur[y:y + n, x:x + n]
    from scipy.ndimage import gaussian_filter
    q = rgba[y:y + n, x:x + n, :3]; lo = np.stack([gaussian_filter(q[:, :, k], 2.5, mode='reflect') for k in range(3)], 2)
    return np.clip(q - lo, -0.12, 0.12), b.mean((0, 1))   # 주름 그림자는 빼고 올 무늬만(반복 줄무늬 방지)


def best_patch(rgba, blur, target):
    """뒷면 바탕색과 가장 비슷하고 고른 원화 조각의 세밀한 무늬(원화 - 흐린 원화)만 돌려준다. 없으면 None."""
    H, W = rgba.shape[:2]; n = max(24, W // 11); best = None
    for y in range(0, H - n, n // 2):
        for x in range(0, W - n, n // 2):
            if rgba[y:y + n, x:x + n, 3].min() < 0.95:
                continue
            b = blur[y:y + n, x:x + n]
            c = float(np.abs(b.mean((0, 1)) - target).mean() + 0.8 * b.std((0, 1)).mean())
            if best is None or c < best[0]:
                best = (c, x, y)
    if best is None or best[0] > 0.22:
        return None
    _, x, y = best
    return np.clip(rgba[y:y + n, x:x + n, :3] - blur[y:y + n, x:x + n], -0.25, 0.25)


def bake_texture(low, high, rgba, size, rough=0.85, hint=None):
    """한계 돌파: 정점 색 대신 그림 파일(텍스처)로. xatlas(MIT)로 펼침 좌표(UV)를 만들고 텍셀마다 3D 위치를 구해
    ① 원화 정면에서 보이는 곳 = 원화 화소 그대로(정점 개수와 상관없이 원화 해상도), ② 나머지 = 고해상도 메시(줄이기 전)의 가장 가까운 정점 색.
    TripoSR 입력 카메라(+x, 거리 1.9, 실측 배율 1.25) 기준. 숫자·규칙 없음(그림만)."""
    import math, xatlas, trimesh
    from scipy.spatial import cKDTree
    vmap, faces, uvs = xatlas.parametrize(np.asarray(low.vertices, np.float32), np.asarray(low.faces, np.uint32))
    V = np.asarray(low.vertices)[vmap]; N = np.asarray(low.vertex_normals)[vmap]
    H, W = rgba.shape[:2]; d = 1.9; f = 1.25 * 0.5 * H / math.tan(math.radians(20))
    # 원화 쪽에서 본 깊이 지도(가려짐 판정)
    # 뒷면 묘사용: 원화의 큰 색 흐름(흐린 판)과 세밀한 무늬를 나눠 둔다
    from scipy.ndimage import gaussian_filter
    al = rgba[:, :, 3:4]; sg = max(W, H) / 40.0
    blur = np.stack([gaussian_filter(rgba[:, :, k] * al[:, :, 0], sg) for k in range(3)], 2) / np.maximum(gaussian_filter(al[:, :, 0], sg), 1e-3)[:, :, None]
    zs = 256; zbuf = np.full((zs, zs), 9.0)
    dep = d - V[:, 0]; pu = (W / 2 + f * V[:, 1] / np.maximum(dep, 1e-3)) / W * zs; pv = (H / 2 - f * V[:, 2] / np.maximum(dep, 1e-3)) / H * zs
    for tri in faces:
        xs, ys = pu[tri], pv[tri]
        x0, x1 = int(max(0, np.floor(xs.min()))), int(min(zs - 1, np.ceil(xs.max())))
        y0, y1 = int(max(0, np.floor(ys.min()))), int(min(zs - 1, np.ceil(ys.max())))
        if x1 < x0 or y1 < y0:
            continue
        zbuf[y0:y1 + 1, x0:x1 + 1] = np.minimum(zbuf[y0:y1 + 1, x0:x1 + 1], dep[tri].min())
    tex = np.zeros((size, size, 3), np.float32); filled = np.zeros((size, size), bool)
    hv = np.asarray(high.vertices); hc = np.asarray(high.visual.vertex_colors)[:, :3].astype(np.float32) / 255.0
    tree = cKDTree(hv)
    # 뒷면 바탕: 모델이 추정한 색은 줄무늬처럼 얼룩져 있어 이웃 평균으로 고르게 편다
    hs = hc.copy(); nb = tree.query(hv, k=48)[1]
    for _ in range(4):
        hs = hs[nb].mean(1)
    hn = np.asarray(high.vertex_normals); back = hn[:, 0] < -0.3
    patch = best_patch(rgba, blur, np.median(hs[back], 0) if back.any() else hs.mean(0))
    if hint:
        patch, tone = hint_patch(rgba, blur, hint)
        lum = hs.mean(1, keepdims=True); lum = lum / max(1e-3, float(np.median(lum)))   # 원래 명암은 조금 남김
        hs = np.clip(tone * np.clip(lum, 0.6, 1.25) ** 0.5, 0, 1)
    U = uvs * (size - 1)
    for tri in faces:
        a, b, c = U[tri]
        x0, x1 = int(np.floor(min(a[0], b[0], c[0]))), int(np.ceil(max(a[0], b[0], c[0])))
        y0, y1 = int(np.floor(min(a[1], b[1], c[1]))), int(np.ceil(max(a[1], b[1], c[1])))
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        px = np.stack([gx.ravel() + 0.5, gy.ravel() + 0.5], 1)
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12:
            continue
        w0 = ((b[1] - c[1]) * (px[:, 0] - c[0]) + (c[0] - b[0]) * (px[:, 1] - c[1])) / den
        w1 = ((c[1] - a[1]) * (px[:, 0] - c[0]) + (a[0] - c[0]) * (px[:, 1] - c[1])) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not m.any():
            continue
        W3 = np.stack([w0[m], w1[m], w2[m]], 1)
        P = W3 @ V[tri]; Nn = W3 @ N[tri]
        col = hc[tree.query(P)[1]]
        dp = d - P[:, 0]
        uu = W / 2 + f * P[:, 1] / np.maximum(dp, 1e-3); vv = H / 2 - f * P[:, 2] / np.maximum(dp, 1e-3)
        to = np.stack([d - P[:, 0], -P[:, 1], -P[:, 2]], 1)
        cosv = (to * Nn).sum(1) / np.maximum(np.linalg.norm(to, axis=1) * np.linalg.norm(Nn, axis=1), 1e-6)
        ok = (cosv > 0.2) & (uu >= 0) & (uu < W) & (vv >= 0) & (vv < H)
        zi = np.clip((vv / H * zs).astype(int), 0, zs - 1); zj = np.clip((uu / W * zs).astype(int), 0, zs - 1)
        ok &= dp <= zbuf[zi, zj] + 0.03
        art = rgba[np.clip(vv.astype(int), 0, H - 1), np.clip(uu.astype(int), 0, W - 1)]
        ok &= art[:, 3] > 0.9
        wgt = (np.clip((cosv - 0.2) / 0.3, 0, 1) * ok)[:, None]
        # 원화에서 보이지 않는 곳: 고르게 편 색 + 원화에서 가장 비슷한 재질 조각(삼베 올·비단 결)의 세밀한 무늬
        hid = np.clip((0.35 - cosv) / 0.3, 0, 1); hid = np.where(dp > zbuf[zi, zj] + 0.03, 1.0, hid)[:, None]
        base = hs[tree.query(P)[1]]
        if patch is not None:
            n = patch.shape[0]; k = f / d   # 원화와 같은 크기로 이어 붙임(거울 반복 → 이음매 없음)
            fold = lambda q: np.abs((q.astype(int) % (2 * n)) - n + 0.5).astype(int).clip(0, n - 1)
            flat = np.abs(Nn[:, 1]) > np.abs(Nn[:, 0])
            base = base + patch[fold(P[:, 2] * k + 4096), fold(np.where(flat, P[:, 0], P[:, 1]) * k + 4096)]
        col = col * (1 - hid) + np.clip(base, 0, 1) * hid
        # 뒷면·옆면: 같은 자리의 원화 무늬를 거울처럼 비춰 넣되, 모델이 추정한 색과 비슷한 곳에만
        # (도자기·보석·천은 무늬가 이어지고, 자루 뒤에 후추 알이 찍히는 식의 엉뚱한 그림은 색이 달라 걸러짐)
        vi, ui = np.clip(vv.astype(int), 0, H - 1), np.clip(uu.astype(int), 0, W - 1)
        low_c = blur[vi, ui]; diff = np.abs(low_c - col).mean(1) + (0.12 if hint else 0)
        side = np.abs(Nn[:, 0]) / np.maximum(np.linalg.norm(Nn, axis=1), 1e-6)
        mw = np.clip((0.22 - diff) / 0.12, 0, 1) * np.clip((side - 0.15) / 0.35, 0, 1) * (art[:, 3] > 0.9)
        col = np.clip(col * (1 - mw[:, None]) + (art[:, :3] * 0.8 + (col + art[:, :3] - low_c) * 0.2) * mw[:, None], 0, 1)
        col = col * (1 - wgt) + art[:, :3] * wgt
        xs, ys = px[m, 0].astype(int), px[m, 1].astype(int)
        inb = (xs >= 0) & (xs < size) & (ys >= 0) & (ys < size)
        tex[size - 1 - ys[inb], xs[inb]] = col[inb]; filled[size - 1 - ys[inb], xs[inb]] = True
    # 경계 번짐 막기: 빈 텍셀을 이웃 색으로 몇 번 채움
    from scipy.ndimage import binary_dilation, distance_transform_edt
    idx = distance_transform_edt(~filled, return_distances=False, return_indices=True)
    tex = tex[idx[0], idx[1]]
    img = Image.fromarray((np.clip(tex, 0, 1) * 255).astype(np.uint8))
    import io   # JPEG 로 넣어 용량을 줄인다(PNG 는 하나에 1.4MB → 110종이면 150MB)
    buf = io.BytesIO(); img.save(buf, 'JPEG', quality=88); buf.seek(0); img = Image.open(buf); img.load()
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=img, metallicFactor=0.0, roughnessFactor=rough)
    out = trimesh.Trimesh(vertices=V, faces=faces, vertex_normals=N, process=False)
    out.visual = trimesh.visual.TextureVisuals(uv=uvs, material=mat)
    return out


# 바이브 스스로 고르기: 기본 설정이 원화와 덜 닮으면(TUNE_BELOW 미만) 다른 설정 후보를 더 만들어 가장 닮은 것을 고른다.
# 지난번에 이긴 설정(data/goods3d_params.json)이 있으면 그것부터 — 결과가 쌓일수록 첫 시도가 맞는다(학습).
TUNE_BELOW = float(os.environ.get('GOODS3D_TUNE_BELOW', '0.80'))
CANDS = [{'fg': FG, 'strip': STRIP}, {'fg': 0.75, 'strip': True}, {'fg': 0.95, 'strip': True}, {'fg': FG, 'strip': False}]
_pp = os.path.join(proj, 'data/goods3d_params.json')
PRIOR = json.load(open(_pp)) if os.path.isfile(_pp) else {}


def input_rgba(src, cand, prepared=None):
    # Both inference and bake use this exact resize path; legacy expression unchanged.
    im = resize_foreground(Image.open(src).convert('RGBA') if prepared is None else prepared.copy(), cand['fg'])
    return np.array(im).astype(np.float32) / 255.0


def build(gid, src, cand, prepared=None):
    rgba = input_rgba(src, cand, prepared)
    a = rgba[:, :, :3] * rgba[:, :, 3:4] + (1 - rgba[:, :, 3:4]) * 0.5
    with torch.no_grad():
        codes = model([Image.fromarray((a * 255.0).astype(np.uint8))], device='cpu')
    mesh = model.extract_mesh(codes, True, resolution=MC_RES)[0]
    info = {'tris_raw': len(mesh.faces), 'backdrop_faces_removed': 0, 'art_projected_vertices': 0}
    if prepared is not None:
        info['input_rgba_sha256'] = hashlib.sha256(rgba.tobytes()).hexdigest()
    # Legacy strip keeps only largest part; explicit RGB mode never runs it.
    if cand['strip'] and prepared is None:
        mesh, info['backdrop_faces_removed'] = strip_backdrop(mesh)
    if SMOOTH > 0:   # 울퉁불퉁한 표면 결 줄이기(Taubin: 부피 줄어듦 없이)
        import trimesh
        trimesh.smoothing.filter_taubin(mesh, iterations=SMOOTH)
    if PROJECT:
        mesh, info['art_projected_vertices'] = project_art(mesh, rgba)
    info['score'], info['iou'] = sil_score(mesh, rgba)
    return mesh, info


done = []
for gid in ids:
    prepared, source_meta = None, None
    src = os.path.join(art_dir, art_key(gid) + '.png') if SOURCE_MODE == 'legacy_alpha' else str(resolve_art(art_dir, gid, art_key, SOURCE_MODE))
    if not os.path.isfile(src):
        print('GOODS3D_NO_ART', gid); continue
    if SOURCE_MODE == 'rgb_white':
        try:
            prepared, source_meta = prepared_rgba(src, SOURCE_MODE, MATTE_REVIEW.get(gid))
        except (MatteHold, OSError, ValueError) as e:
            print('GOODS3D_MATTE_HOLD', gid, str(e), flush=True); continue
        if model is None:
            model = TSR.from_pretrained('stabilityai/TripoSR', config_name='config.yaml', weight_name='model.ckpt')
            model.renderer.set_chunk_size(8192)
            model.to('cpu')
    t0 = time.time()
    if SOURCE_MODE == 'legacy_alpha':
        order = ([PRIOR[gid]] if gid in PRIOR else []) + [c for c in CANDS if c != PRIOR.get(gid)]
    else:
        # Legacy tuning receipts were evaluated on different alpha source/strip semantics.
        # Do not reuse them or drop detached ingredients via largest-mesh filtering.
        order = [{'fg': x, 'strip': False} for x in dict.fromkeys([FG, 0.75, 0.95])]
    tried = []; best = None
    for k, cand in enumerate(order):
        mesh, info = build(gid, src, cand, prepared)
        tried.append({'id': f"fg{cand['fg']}-strip{int(bool(cand['strip']))}", 'params': cand, 'score': info['score'], 'iou': info['iou']})
        if best is None or info['score'] > best[1]['score']:
            best = (mesh, info, cand)
        if info['score'] >= TUNE_BELOW:
            break
    mesh, info, cand = best
    if source_meta is not None and hashlib.sha256(open(src, 'rb').read()).hexdigest() != source_meta['source_sha256']:
        print('GOODS3D_MATTE_HOLD', gid, 'RGB source changed during inference', flush=True); continue
    high = mesh.copy()
    mesh = decimate(mesh, MAX_TRIS)
    if TEX > 0:
        if prepared is not None:
            art_rgba = input_rgba(src, cand, prepared)
            bake_sha = hashlib.sha256(art_rgba.tobytes()).hexdigest()
            if bake_sha != info['input_rgba_sha256']:
                print('GOODS3D_MATTE_HOLD', gid, 'RGB inference/bake input mismatch', flush=True); continue
            info['bake_input_rgba_sha256'] = bake_sha
        try:
            if prepared is None:
                art_rgba = input_rgba(src, cand, prepared)
            mesh = bake_texture(mesh, high, art_rgba, TEX, roughness_of(gid), HINTS.get(gid, {}).get('back'))
            info['roughness'] = roughness_of(gid)
            info['texture'] = TEX
        except Exception as e:   # 굽기 실패하면 정점 색 그대로(기록)
            info['texture_error'] = f'{type(e).__name__}: {e}'[:200]
    # TripoSR 좌표(z 위) → glTF(y 위)
    mesh.apply_transform(np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], dtype=float))
    mesh.export(os.path.join(out_dir, gid + '.glb'))
    meta = {'good': gid, 'art': os.path.basename(src), 'art_sha256': hashlib.sha256(open(src, 'rb').read()).hexdigest(),
            'model': 'stabilityai/TripoSR (MIT)', 'mc_resolution': MC_RES, 'smooth': SMOOTH, 'tris': len(mesh.faces),
            'chosen': cand, 'candidates': tried, 'used_prior': gid in PRIOR if SOURCE_MODE == 'legacy_alpha' else False, **info,
            'seconds': round(time.time() - t0, 1),
            'license_note': 'AI 생성 3D(원판 PROJECT_ORIGINAL_ART 원화 기반) — ASSET_SOURCES·Steam AI 공개 대상'}
    if source_meta is not None:
        meta.update(source_meta)
    json.dump(meta, open(os.path.join(out_dir, gid + '.json'), 'w'), ensure_ascii=False, indent=1)
    done.append(gid)
    print('GOODS3D_OK', gid, meta['tris'], meta['score'], len(tried), meta['seconds'], flush=True)
print('GOODS3D_DONE', len(done), '/', len(ids))

#!/usr/bin/env python3
"""교역품 3D 재제작(2026-12-26 오너 "교역품 허접한 거 많다, 원화 보고 제작하면 되지 않나?").
원판 512px 상품 원화 한 장 → 무료 공개 모델 TripoSR(MIT, Stability AI·Tripo AI)로 3D 메시(정점 색) → GLB.
빌드 서버 CPU 에서 돈다(유료·키 없음). 결과는 검수용 묶음으로만 내고, 사람이 고른 것만 게임에 넣는다.

사용: python3 goods3d_gen.py <TripoSR 폴더> <원화 폴더> <출력 폴더> [상품 id ...]
  상품 id 를 안 주면 data/goods3d_queue.json 의 순서대로(SHARD/SHARDS 환경변수로 나눠 돌림).
각 상품: out/<id>.glb, out/<id>.json(원화 sha256·모델·설정·삼각형 수·걸린 시간).
"""
import hashlib, json, os, sys, time

tsr_dir, art_dir, out_dir = sys.argv[1], sys.argv[2], sys.argv[3]
ids = sys.argv[4:]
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
MAX_TRIS = int(os.environ.get('GOODS3D_MAX_TRIS', '6000'))  # 게임용 예산(vibe_stages town_prop 보다 작게)

if not ids:
    q = json.load(open(os.path.join(proj, 'data/goods3d_queue.json')))
    shard, shards = int(os.environ.get('SHARD', '0')), int(os.environ.get('SHARDS', '1'))
    ids = [g for i, g in enumerate(q) if i % shards == shard]

torch.set_num_threads(max(1, os.cpu_count() or 1))
model = TSR.from_pretrained('stabilityai/TripoSR', config_name='config.yaml', weight_name='model.ckpt')
model.renderer.set_chunk_size(8192)
model.to('cpu')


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


done = []
for gid in ids:
    src = os.path.join(art_dir, art_key(gid) + '.png')
    if not os.path.isfile(src):
        print('GOODS3D_NO_ART', gid); continue
    t0 = time.time()
    im = Image.open(src).convert('RGBA')
    im = resize_foreground(im, FG)
    a = np.array(im).astype(np.float32) / 255.0
    a = a[:, :, :3] * a[:, :, 3:4] + (1 - a[:, :, 3:4]) * 0.5
    img = Image.fromarray((a * 255.0).astype(np.uint8))
    with torch.no_grad():
        codes = model([img], device='cpu')
    mesh = model.extract_mesh(codes, True, resolution=MC_RES)[0]
    raw = len(mesh.faces)
    mesh = decimate(mesh, MAX_TRIS)
    # TripoSR 좌표(z 위) → glTF(y 위)
    mesh.apply_transform(np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], dtype=float))
    out = os.path.join(out_dir, gid + '.glb')
    mesh.export(out)
    meta = {'good': gid, 'art': os.path.basename(src), 'art_sha256': hashlib.sha256(open(src, 'rb').read()).hexdigest(),
            'model': 'stabilityai/TripoSR (MIT)', 'mc_resolution': MC_RES, 'foreground': FG,
            'tris_raw': raw, 'tris': len(mesh.faces), 'seconds': round(time.time() - t0, 1),
            'license_note': 'AI 생성 3D(원판 PROJECT_ORIGINAL_ART 원화 기반) — ASSET_SOURCES·Steam AI 공개 대상'}
    json.dump(meta, open(os.path.join(out_dir, gid + '.json'), 'w'), ensure_ascii=False, indent=1)
    done.append(gid)
    print('GOODS3D_OK', gid, meta['tris'], meta['seconds'], flush=True)
print('GOODS3D_DONE', len(done), '/', len(ids))

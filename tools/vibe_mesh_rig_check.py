#!/usr/bin/env python3
"""메시·리깅 실측 검사(모든 제작부 공용, 기록만 — 통과·실패를 바꾸지 않음).
python3 tools/vibe_mesh_rig_check.py <GLB 폴더 또는 파일...> [--out=결과.jsonl]
메시: 찌부러진 삼각형, 앞뒤가 엇갈린 면, 열린 모서리(구멍), 떠 있는 조각, 텍스처 해상도, 파일 크기
리깅: 가중치 합 오류·가중치 없는 정점 + 뼈마다 ±45° 돌려 실제로 변형해 본 뒤 늘어난 모서리 비율(1.8배 이상 또는 0.4배 이하)
      = 움직일 때 살이 찢어지거나 뭉개지는 정도. 가장 나쁜 뼈 이름도 남긴다.
주의: 자기 몸·옷 관통은 여기서 재지 않는다(별도 검사 필요)."""
import glob, json, os, struct, sys
import numpy as np

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def load(path):
    b = open(path, 'rb').read()
    if b[:4] != b'glTF':
        raise ValueError('GLB 아님')
    n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); return g, b[20 + n + 8:]


def acc(g, bn, i):
    a = g['accessors'][i]; dt = np.dtype(CT[a['componentType']]); k = NC[a['type']]
    if 'bufferView' not in a or 'sparse' in a:
        raise ValueError('지원 안 하는 accessor')
    v = g['bufferViews'][a['bufferView']]; off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    st = v.get('byteStride', dt.itemsize * k)
    raw = np.frombuffer(bn, np.uint8, count=st * (a['count'] - 1) + dt.itemsize * k, offset=off)
    out = np.lib.stride_tricks.as_strided(raw, (a['count'], dt.itemsize * k), (st, 1)).copy().view(dt).reshape(a['count'], k)
    if a.get('normalized'):
        out = out.astype(np.float32) / np.iinfo(dt).max
    return out


def quat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def local(nd):
    if 'matrix' in nd:
        return np.array(nd['matrix'], float).reshape(4, 4).T
    m = np.eye(4); m[:3, :3] = quat(nd.get('rotation', [0, 0, 0, 1])) * np.array(nd.get('scale', [1, 1, 1]), float)
    m[:3, 3] = nd.get('translation', [0, 0, 0]); return m


def world(g, extra=None):
    out = [None] * len(g['nodes']); kids = {c for n in g['nodes'] for c in n.get('children', [])}
    st = [(i, np.eye(4)) for i in range(len(g['nodes'])) if i not in kids]
    while st:
        i, p = st.pop(); m = p @ local(g['nodes'][i])
        if extra and i in extra:
            m = m @ extra[i]
        out[i] = m; st += [(c, m) for c in g['nodes'][i].get('children', [])]
    return out


def check(path):
    g, bn = load(path); r = {'path': path, 'bytes': os.path.getsize(path)}
    P, F, base = [], [], 0; rigs = []
    for ni, nd in enumerate(g.get('nodes', [])):
        if 'mesh' not in nd:
            continue
        for pr in g['meshes'][nd['mesh']]['primitives']:
            if pr.get('mode', 4) != 4:
                continue
            at = pr['attributes']; v = acc(g, bn, at['POSITION']).astype(float)
            f = (acc(g, bn, pr['indices']).ravel().astype(np.int64) if 'indices' in pr else np.arange(len(v))).reshape(-1, 3)
            P.append(v); F.append(f + base); base += len(v)
            if 'skin' in nd and 'JOINTS_0' in at:
                rigs.append((v, f, acc(g, bn, at['JOINTS_0']).astype(int), acc(g, bn, at['WEIGHTS_0']).astype(float), g['skins'][nd['skin']]))
    if not P:
        raise ValueError('메시 없음')
    P, F = np.concatenate(P), np.concatenate(F); size = float(np.linalg.norm(np.ptp(P, 0))) or 1.0
    # 펼침 좌표 때문에 갈라진 정점은 위치로 합쳐서 본다(가짜 구멍 방지)
    _, w = np.unique(np.round(P / size, 5), axis=0, return_inverse=True); T = w.ravel()[F]
    a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    r['tris'] = len(F); r['degenerate_pct'] = round(100 * float((area < 1e-10 * size * size).mean()), 2)
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); S = np.sort(E, 1)
    fwd = E[:, 0] < E[:, 1]; _, inv, cnt = np.unique(S, axis=0, return_inverse=True, return_counts=True)
    dirs = np.bincount(inv.ravel(), weights=np.where(fwd, 1, -1))
    r['open_edge_pct'] = round(100 * float((cnt == 1).mean()), 2)
    r['flipped_edge_pct'] = round(100 * float(((cnt == 2) & (dirs != 0)).mean()), 2)
    par = np.arange(T.max() + 1)
    while True:   # 떠 있는 조각 세기: 이웃 중 작은 번호로 모은다
        q = par.copy(); np.minimum.at(q, S[:, 0], par[S[:, 1]]); np.minimum.at(q, S[:, 1], par[S[:, 0]]); q = q[q]
        if (q == par).all():
            break
        par = q
    parts = np.unique(par[T[:, 0]], return_counts=True)[1]
    r['pieces'] = len(parts); r['small_pieces'] = int((parts < 0.01 * len(T)).sum())
    r['textures'] = len(g.get('images', []))
    if rigs:
        rest = world(g); worst = (0.0, ''); bad_w = none_w = tot = 0; ratios = []
        for v, f, J, W, sk in rigs:
            sm = W.sum(1); tot += len(v); none_w += int((sm < 1e-4).sum()); bad_w += int((np.abs(sm - 1) > 0.02).sum())
            W = W / np.maximum(sm, 1e-6)[:, None]; js = sk['joints']
            ib = acc(g, bn, sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float) if 'inverseBindMatrices' in sk else np.tile(np.eye(4), (len(js), 1, 1))
            H = np.c_[v, np.ones(len(v))]
            def skin(ws):
                M = np.stack([ws[j] @ ib[k] for k, j in enumerate(js)])
                return np.einsum('vk,vkij,vj->vi', W, M[J], H)[:, :3]
            ed = np.unique(np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1), axis=0)
            p0 = skin(rest); L0 = np.linalg.norm(p0[ed[:, 0]] - p0[ed[:, 1]], axis=1); keep = L0 > 1e-4 * (np.linalg.norm(np.ptp(p0, 0)) or 1)
            if keep.sum() < 50:   # 눈·이빨 같은 아주 작은 조각은 모서리 몇 개로 비율이 튀어서 뺀다
                continue
            used = np.unique(J[W > 0.05])
            for k in used:
                for ax in (0, 2):
                    for s in (-1, 1):
                        t = s * np.pi / 4; q = [0, 0, 0, np.cos(t / 2)]; q[ax] = np.sin(t / 2); e = np.eye(4); e[:3, :3] = quat(q)
                        p1 = skin(world(g, {js[k]: e})); L = np.linalg.norm(p1[ed[:, 0]] - p1[ed[:, 1]], axis=1)
                        x = L[keep] / L0[keep]; b_ = 100 * float(((x > 1.8) | (x < 0.4)).mean()); ratios.append(b_)
                        if b_ > worst[0]:
                            worst = (b_, g['nodes'][js[k]].get('name', str(js[k])))
        r.update({'joints': len(rigs[0][4]['joints']), 'weight_sum_bad_pct': round(100 * bad_w / tot, 2), 'unweighted_pct': round(100 * none_w / tot, 2),
                  'poses': len(ratios), 'stretch_avg_pct': round(float(np.mean(ratios)), 2) if ratios else None,
                  'stretch_worst_pct': round(worst[0], 2), 'stretch_worst_bone': worst[1]})
    return r


def main():
    out = next((a[6:] for a in sys.argv[1:] if a.startswith('--out=')), None); fs = []
    for a in sys.argv[1:]:
        if not a.startswith('--'):
            fs += sorted(glob.glob(os.path.join(a, '*.glb'))) if os.path.isdir(a) else [a]
    rows = []
    for f in fs:
        try:
            rows.append(check(f))
        except Exception as e:
            rows.append({'path': f, 'error': f'{type(e).__name__}: {e}'[:160]})
    if out:
        open(out, 'w').write(''.join(json.dumps(r, ensure_ascii=False) + '\n' for r in rows))
    ok = [r for r in rows if 'error' not in r]
    md = lambda k: round(float(np.median([r[k] for r in ok if r.get(k) is not None])), 2) if any(r.get(k) is not None for r in ok) else None
    print('VIBE_MESH_RIG=' + json.dumps({'total': len(rows), 'unreadable': len(rows) - len(ok), 'rigged': sum('joints' in r for r in ok),
          'median': {k: md(k) for k in ('tris', 'bytes', 'degenerate_pct', 'open_edge_pct', 'flipped_edge_pct', 'small_pieces', 'stretch_avg_pct', 'stretch_worst_pct')}}, ensure_ascii=False))
    for r in sorted([r for r in ok if 'joints' in r], key=lambda r: -r['stretch_worst_pct'])[:5]:
        print('  리깅', os.path.basename(r['path']), f"최악 {r['stretch_worst_pct']}% ({r['stretch_worst_bone']}) 평균 {r['stretch_avg_pct']}% 가중치오류 {r['weight_sum_bad_pct']}%")


main()

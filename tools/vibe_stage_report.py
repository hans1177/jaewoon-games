#!/usr/bin/env python3
"""바이브 제작기 8단계 보고서 — glb_check.gd 실측(jsonl)을 tools/vibe_stages.json 기준으로 단계별 통과/부족 표로 묶는다.
사용: python3 tools/vibe_stage_report.py <godot-check.jsonl> <종류: animal|town_prop|field_backdrop|character>
출력: 마크다운 표(Step Summary 용) + 마지막 줄 VIBE_STAGES={...}. 종료코드는 항상 0(차단 아님, 기록만).
"""
import json, os, sys

def judge(r, k):
    """한 GLB 의 단계별 결과: {단계: (상태, 이유)}. 상태 = 통과 / 부족 / 해당없음 / 대기."""
    out = {}
    if r.get('meshes', 0) == 0 and r.get('ok'):
        # 메시 없는 뼈대·동작 클립: 형상~가중치는 해당없음, 동작·엔진만 본다
        for s in ('shape', 'topology', 'uv_pbr', 'rig', 'weights'):
            out[s] = ('해당없음', '동작 클립')
        out['motion'] = ('통과', f"동작 {len(r.get('anims', []))}개") if r.get('anims') else ('부족', '동작 없음')
        out['render'] = ('해당없음', '')
        out['engine'] = ('통과', '고도 4.3 열림')
        return out
    tris, size = r.get('tris', 0), max(r.get('size', [0, 0, 0]) or [0])
    lo, hi = k.get('size_m', [0, 1e9])
    why = []
    if tris > k.get('tri_max', 1e12):
        why.append(f"삼각형 {tris}>{k['tri_max']}")
    if r.get('meshes', 0) and not (lo <= size <= hi):
        why.append(f'크기 {size}m 범위 밖 {lo}~{hi}')
    out['shape'] = ('부족', ', '.join(why)) if why else ('통과', f'{tris}삼각형·{size}m')
    deg = r.get('degenerate', 0)
    out['topology'] = ('부족', f'넓이 0 삼각형 {deg}') if deg > max(10, tris * 0.01) else ('통과', f'퇴화 {deg}')
    why = []
    if k.get('need_uv') and r.get('uv', 0) < 1.0:
        why.append(f"UV {int(r.get('uv', 0) * 100)}%")
    if r.get('normals', 1.0) < 1.0:
        why.append(f"법선 {int(r.get('normals', 0) * 100)}%")
    for ch in k.get('need_pbr', []):
        if not r.get('pbr', {}).get(ch):
            why.append(f'{ch} 텍스처 없음')
    if r.get('tex_max', 0) > k.get('tex_max', 1e9):
        why.append(f"텍스처 {r['tex_max']}px>{k['tex_max']}")
    out['uv_pbr'] = ('부족', ', '.join(why)) if why else ('통과', f"UV {int(r.get('uv', 0) * 100)}%·텍스처 {r.get('tex_max', 0)}px")
    if k.get('need_rig'):
        b = r.get('bones', 0)
        out['rig'] = ('통과', f'뼈 {b}') if b >= k.get('bones_min', 1) else ('부족', f"뼈 {b}<{k.get('bones_min', 1)}")
        mi, uw = r.get('max_influence', 0), r.get('unweighted', 0)
        if r.get('skinned_verts', 0) == 0:
            out['weights'] = ('부족', '스킨 가중치 없음')
        elif mi > k.get('max_influence', 4) or uw > 0:
            out['weights'] = ('부족', f'정점당 영향 {mi}·무가중 {uw}')
        else:
            out['weights'] = ('통과', f'영향 ≤{mi}')
        names = [a.lower() for a in r.get('anims', [])]
        miss = [m for m in k.get('need_motion', []) if not any(m in a for a in names)]
        out['motion'] = ('부족', '없는 동작 ' + '·'.join(miss)) if miss else ('통과', f'동작 {len(names)}개')
    else:
        for s in ('rig', 'weights', 'motion'):
            out[s] = ('해당없음', '')
    out['render'] = ('대기', '사람 눈 검수 기준 대기(GPT)')
    out['engine'] = ('통과', '고도 4.3 열림') if r.get('ok') else ('부족', r.get('error') or '열기 실패')
    return out

def main():
    path, kind = sys.argv[1], sys.argv[2]
    cfg = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'vibe_stages.json')))
    k = cfg['kinds'].get(kind)
    if not k or not os.path.exists(path):
        print('VIBE_STAGES=' + json.dumps({'kind': kind, 'total': 0, 'note': '종류 또는 결과 없음'}, ensure_ascii=False))
        return 0
    rows = [json.loads(l) for l in open(path) if l.strip()]
    stages = cfg['stages']
    gaps = {s['id']: 0 for s in stages}
    lines = [f"### 바이브 제작기 8단계 · {k['name']} ({len(rows)}개)", '', '| 자산 | ' + ' | '.join(s['name'] for s in stages) + ' |', '|' + '---|' * (len(stages) + 1)]
    mark = {'통과': '✅', '부족': '❌', '해당없음': '–', '대기': '⏳'}
    for r in rows:
        j = judge(r, k)
        for s in stages:
            if j[s['id']][0] == '부족':
                gaps[s['id']] += 1
        cells = [f"{mark[j[s['id']][0]]} {j[s['id']][1]}".strip() for s in stages]
        lines.append(f"| {os.path.basename(r.get('path', '?'))} | " + ' | '.join(cells) + ' |')
    weak = [s['name'] for s in stages if gaps[s['id']] > 0]
    lines += ['', '**부족한 단계:** ' + (', '.join(f"{s['name']} {gaps[s['id']]}개" for s in stages if gaps[s['id']]) or '없음')]
    print('\n'.join(lines))
    print('VIBE_STAGES=' + json.dumps({'kind': kind, 'total': len(rows), 'gaps': {k2: v for k2, v in gaps.items() if v}, 'weak': weak}, ensure_ascii=False))
    return 0

if __name__ == '__main__':
    sys.exit(main())

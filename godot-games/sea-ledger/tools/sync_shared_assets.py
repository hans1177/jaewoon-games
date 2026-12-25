#!/usr/bin/env python3
"""공용 원본 자산을 로블록스판 폴더에서 고도 프로젝트 assets/shared/ 로 복사한다(빌드·로컬 공통, git 에는 안 올림).
압축(meshopt)·양자화 GLB 는 고도 4.3 이 못 여니 node+glb_godot_ready.mjs 로 풀어서 넣는다(없으면 경고).
사용: python3 sync_shared_assets.py <저장소 루트>"""
import json, os, shutil, struct, subprocess, sys

root = sys.argv[1]
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
man = json.load(open(os.path.join(proj, 'asset_manifest.json')))

need_fix, copied, missing = 0, 0, []
def required(p):
    d = open(p, 'rb').read(4096 * 64)
    if d[:4] != b'glTF': return []
    n = struct.unpack_from('<I', d, 12)[0]
    try: return json.loads(open(p, 'rb').read()[20:20 + n]).get('extensionsRequired', [])
    except Exception: return []
jobs = [(g, k) for g in ('town', 'naval') for k in man.get(g, [])]
for group, k in jobs:
    src = os.path.join(root, 'roblox-games/mare-essentia/assets', group)
    dst = os.path.join(proj, 'assets/shared', group); os.makedirs(dst, exist_ok=True)
    s = os.path.join(src, k + '.glb'); t = os.path.join(dst, k + '.glb')
    if not os.path.isfile(s):
        # 희소 체크아웃(빌드 서버)이면 원본 파일이 디스크에 없다 → git 객체에서 꺼낸다(같은 커밋, 같은 해시)
        rel = os.path.relpath(s, root)
        r = subprocess.run(['git', '-C', root, 'show', 'HEAD:' + rel], capture_output=True)
        if r.returncode != 0:
            missing.append(k); continue
        tmp = os.path.join(dst, '.' + k + '.src.glb'); open(tmp, 'wb').write(r.stdout); s = tmp
    if os.path.isfile(t) and os.path.getmtime(t) >= os.path.getmtime(s) and not s.endswith('.src.glb'):
        continue
    if set(required(s)) & {'EXT_meshopt_compression', 'KHR_mesh_quantization'}:
        r = subprocess.run(['node', os.path.join(proj, 'tools/glb_godot_ready.mjs'), s, t], capture_output=True, text=True)
        need_fix += 1
        if r.returncode != 0:
            print('GODOT_READY_FAILED', k, r.stderr[-200:]); continue
    else:
        shutil.copy2(s, t)
    copied += 1
    if s.endswith('.src.glb'):
        os.remove(s)
print(f'SHARED_SYNC copied={copied} converted={need_fix} missing={len(missing)} {missing[:5]}')

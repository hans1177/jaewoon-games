#!/usr/bin/env python3
"""공용 원본 자산을 로블록스판 폴더에서 고도 프로젝트 assets/shared/ 로 복사한다(빌드·로컬 공통, git 에는 안 올림).
압축(meshopt)·양자화 GLB 는 고도 4.3 이 못 여니 node+glb_godot_ready.mjs 로 풀어서 넣는다(없으면 경고).
사용: python3 sync_shared_assets.py <저장소 루트>"""
import io, json, os, shutil, struct, subprocess, sys

# 웹·폰 용량: 건물 GLB 안의 그림을 최대 MAX_TEX 픽셀로 줄인다(모양·재질은 그대로, 원본 파일은 건드리지 않음).
MAX_TEX = int(os.environ.get('SEA_LEDGER_MAX_TEX', '256'))

def shrink_glb(src, dst):
    try:
        from pygltflib import GLTF2
        from PIL import Image
    except ImportError:
        # 조용히 넘어가면 웹 빌드가 다시 커진다 → 빌드에서 바로 보이게 실패
        sys.exit('SHRINK_DEPS_MISSING: pip install pygltflib Pillow')
    g = GLTF2.load_binary(src)
    if not g.images or len(g.buffers) != 1:
        shutil.copy2(src, dst); return False
    blob = g.binary_blob() or b''
    repl = {}
    for im in g.images:
        if im.bufferView is None:
            continue
        bv = g.bufferViews[im.bufferView]
        data = blob[bv.byteOffset or 0:(bv.byteOffset or 0) + bv.byteLength]
        try:
            pic = Image.open(io.BytesIO(data)); pic.load()
        except Exception:
            continue
        if max(pic.size) <= MAX_TEX:
            continue
        k = MAX_TEX / max(pic.size)
        pic = pic.resize((max(1, int(pic.width * k)), max(1, int(pic.height * k))), Image.LANCZOS)
        out = io.BytesIO()
        if (im.mimeType or '').endswith('png'):
            pic.save(out, 'PNG', optimize=True)
        else:
            pic.convert('RGB').save(out, 'JPEG', quality=88)
        repl[im.bufferView] = out.getvalue()
    if not repl:
        shutil.copy2(src, dst); return False
    new = bytearray()
    for i, bv in enumerate(g.bufferViews):
        data = repl.get(i) or blob[bv.byteOffset or 0:(bv.byteOffset or 0) + bv.byteLength]
        while len(new) % 4:
            new.append(0)
        bv.byteOffset = len(new); bv.byteLength = len(data); new += data
    g.buffers[0].byteLength = len(new)
    g.set_binary_blob(bytes(new))
    g.save_binary(dst)
    return True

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
# 교역품 3D(팝업에서 실제로 돌아가는 모델, 2026-12-26 오너 "교역품 3D 아닌 거 같다"): data/goods3d.json 의 Cargo 모델
_g3 = os.path.join(proj, 'data/goods3d.json')
if os.path.isfile(_g3):
    jobs += [('cargo', k) for k in sorted(set(json.load(open(_g3)).values()))]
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
        shrink_glb(s, t)
    copied += 1
    if s.endswith('.src.glb'):
        os.remove(s)
# 교역품 큰 원화(2026-12-26 오너 "상세 선택 시 원화 크게, 팝업"): 로블록스판 assets/goods/*.png(512px)를 그대로 assets/shared/goods_hd/ 로.
# 고도판 assets/goods/ 는 128px 목록용, 이건 팝업용. 희소 체크아웃이면 git 객체에서 꺼낸다.
hd_src = 'roblox-games/mare-essentia/assets/goods'
hd_dst = os.path.join(proj, 'assets/shared/goods_hd'); os.makedirs(hd_dst, exist_ok=True)
r = subprocess.run(['git', '-C', root, 'ls-tree', '--name-only', 'HEAD', hd_src + '/'], capture_output=True, text=True)
names = [os.path.basename(x) for x in r.stdout.split() if x.endswith('.png')] if r.returncode == 0 else []
if not names and os.path.isdir(os.path.join(root, hd_src)):
    names = [f for f in os.listdir(os.path.join(root, hd_src)) if f.endswith('.png')]
hd = 0
for n in names:
    t = os.path.join(hd_dst, n)
    if os.path.isfile(t):
        continue
    s_ = os.path.join(root, hd_src, n)
    if os.path.isfile(s_):
        shutil.copy2(s_, t)
    else:
        r = subprocess.run(['git', '-C', root, 'show', 'HEAD:' + hd_src + '/' + n], capture_output=True)
        if r.returncode != 0:
            continue
        open(t, 'wb').write(r.stdout)
    # 웹·폰 용량: 팝업 크기(최대 288px)로 줄인다
    try:
        from PIL import Image
        im = Image.open(t); im.load()
        if max(im.size) > 288:
            im.resize((288, 288), Image.LANCZOS).save(t, optimize=True)
    except Exception:
        pass
    hd += 1
print(f'SHARED_SYNC copied={copied} converted={need_fix} missing={len(missing)} {missing[:5]} goods_hd={hd}')

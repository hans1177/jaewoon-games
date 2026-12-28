#!/usr/bin/env python3
"""공용 원본 자산을 로블록스판 폴더에서 고도 프로젝트 assets/shared/ 로 복사한다(빌드·로컬 공통, git 에는 안 올림).
압축(meshopt)·양자화 GLB 는 고도 4.3 이 못 여니 node+glb_godot_ready.mjs 로 풀어서 넣는다(없으면 경고).
사용: python3 sync_shared_assets.py <저장소 루트>"""
import hashlib, io, json, os, re, shutil, struct, subprocess, sys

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

# Existing registrar/manifest receipts are the only authority for processed shared revisions.
# Do not infer approval from a filename, a HOLD file, or a higher revision number alone.
MARE = 'roblox-games/mare-essentia'
KINDS = {'town': 'Town', 'naval': 'Naval', 'cargo': 'Cargo'}
_refine_cache = {}

def repo_bytes(rel):
    path = os.path.join(root, rel)
    if os.path.isfile(path):
        with open(path, 'rb') as f: return f.read()
    r = subprocess.run(['git', '-C', root, 'show', 'HEAD:' + rel], capture_output=True)
    return r.stdout if r.returncode == 0 else None

def repo_json(rel):
    # A working-tree approval edited without a committed receipt has no authority.
    r = subprocess.run(['git', '-C', root, 'show', 'HEAD:' + rel], capture_output=True)
    try: return json.loads(r.stdout) if r.returncode == 0 else None
    except (ValueError, TypeError): return None

def refine_context(group):
    if group in _refine_cache: return _refine_cache[group]
    _refine_cache[group] = None
    manifest = repo_json(f'{MARE}/assets/{group}/vibe-refine-manifest.json')
    if not isinstance(manifest, dict) or manifest.get('tool') != 'tools/vibe_refine.py': return None
    reg = repo_json(f'{MARE}/assets-registered.json')
    block = repo_json(f'{MARE}/permanent-blocklist.json')
    quality = repo_json(f'{MARE}/asset-quality-review.json')
    road = repo_json('company-learning/platform-release-roadmap.json')
    if not all(isinstance(x, dict) for x in (reg, block, quality, road)): return None
    try:
        safety = road['livingMotionVisualQualityContract']['assetAdaptation']['contentSafety']
        if safety['enabled'] is not True: return None
        denied_keys = {x['key'] for x in block['assets']} | set(quality.get('reject', {}))
        denied_keys.update(k for names in quality.get('fix', {}).values() for k in names)
        denied_hashes = {x['sha256'] for x in block['assets']}
        denied_paths = {x.get('source', '') for x in block['assets']}
        denied_ids = {str(x.get('oldAssetId', '')) for x in block['assets']}
        for x in safety['blockedAssets']:
            denied_hashes.update(x.get('sha256', []))
            denied_paths.update(x.get('sourcePaths', []))
            denied_ids.update(map(str, x.get('assetIds', [])))
        reg = reg['assets']
        if not isinstance(reg, dict) or not isinstance(manifest.get('files'), list): return None
    except (KeyError, TypeError, AttributeError): return None
    ctx = (manifest['files'], reg, denied_keys, denied_hashes, denied_paths, denied_ids)
    _refine_cache[group] = ctx
    return ctx

def approved_refine(group, name):
    ctx = refine_context(group)
    if ctx is None: return None
    rows, reg, denied_keys, denied_hashes, denied_paths, denied_ids = ctx
    kind = KINDS[group]
    base_key = f'{kind}/{name}'
    def registered(stem, raw, exact):
        key, rel = f'{kind}/{stem}', f'{MARE}/assets/{group}/{stem}.glb'
        rec = reg.get(key, {})
        digest = hashlib.sha256(raw).hexdigest()
        return (isinstance(rec, dict) and rec.get('assetType') == 'Model'
                and rec.get('usePermissionGranted') is True and str(rec.get('assetId', '')).isdigit()
                and rec.get('source') == rel and key not in denied_keys
                and rel not in denied_paths and digest not in denied_hashes
                and str(rec.get('assetId')) not in denied_ids
                and (rec.get('sourceSha256') == digest if exact else rec.get('sourceSha256', digest) == digest))
    if not any(isinstance(x, dict) and x.get('revisionOf') == base_key for x in rows): return None
    base = repo_bytes(f'{MARE}/assets/{group}/{name}.glb')
    if not base or not registered(name, base, False): return None
    for n in range(9, 1, -1):
        stem = f'{name}_r{n}'; key = f'{kind}/{stem}'
        exact = [x for x in rows if isinstance(x, dict) and x.get('file') == stem + '.glb']
        if len(exact) != 1: continue
        row = exact[0]
        rel = f'{MARE}/assets/{group}/{stem}.glb'
        proof = repo_json(rel + '.license.json')
        if not isinstance(proof, dict) or proof.get('source') != 'vibe-refine': continue
        # The existing registered base and exact source licence both remain mandatory.
        licence = proof.get('license')
        if not all(isinstance(reg.get(k), dict) for k in (base_key, key)): continue
        qa = proof.get('automatedQa', {})
        if (row.get('qa') != 'PASS' or row.get('revisionOf') != base_key
            or proof.get('ownerDirective') != '2026-12-22-vibe-refine-all'
            or proof.get('sourceScript') != 'tools/vibe_refine.py' or proof.get('revisionOf') != base_key
            or not isinstance(qa, dict) or qa.get('result') != 'PASS' or qa.get('rigAndMeshUnchanged') is not True
            or proof.get('derived') is not True or proof.get('commercialUseAllowed') is not True
            or proof.get('derivativesAllowed') is False or not isinstance(licence, str) or not licence
            or re.search(r'\bND\b|NoDeriv', licence, re.I)
            or reg.get(base_key, {}).get('license') != licence
            or reg.get(key, {}).get('license') != licence
            or any('HOLD' in str(proof.get(k, '')).upper() or 'REJECT' in str(proof.get(k, '')).upper()
                   for k in ('registrationStatus', 'reviewStatus', 'status'))
            or not isinstance(proof.get('operations'), list) or not proof['operations']
            or not all(isinstance(op, str) and re.fullmatch(r'color|shrink:[1-9][0-9]*|normal:[1-9][0-9]*', op) for op in proof['operations'])
            or proof.get('operations') != row.get('operations')
            or proof.get('workflowRun') != row.get('workflowRun')): continue
        parent_name = proof.get('refinedFrom')
        parents = [name] + [f'{name}_r{i}' for i in range(2, n)]
        parent = next((x for x in parents if parent_name == x + '.glb'), None)
        if parent is None: continue
        parent_raw = base if parent == name else repo_bytes(f'{MARE}/assets/{group}/{parent}.glb')
        if (not parent_raw or not registered(parent, parent_raw, parent != name)
            or hashlib.sha256(parent_raw).hexdigest() != proof.get('originalSha256')
            or reg.get(f'{kind}/{parent}', {}).get('license') != licence): continue
        raw = repo_bytes(rel)
        if not raw or raw[:4] != b'glTF' or len(raw) > 20_000_000: continue
        digest = hashlib.sha256(raw).hexdigest()
        git_blob = hashlib.sha1(b'blob ' + str(len(raw)).encode() + b'\0' + raw).hexdigest()
        if (not registered(stem, raw, True) or proof.get('sourceSha256') != digest
            or proof.get('sourceGitBlobSha1') != git_blob or proof.get('bytes') != len(raw)
            or qa.get('bytes') != len(raw) or row.get('sha256') != digest
            or row.get('gitBlobSha1') != git_blob or row.get('bytes') != len(raw)): continue
        return stem, raw
    return None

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
def sync_model(s, t, k):
    global need_fix
    if set(required(s)) & {'EXT_meshopt_compression', 'KHR_mesh_quantization'}:
        r = subprocess.run(['node', os.path.join(proj, 'tools/glb_godot_ready.mjs'), s, t], capture_output=True, text=True)
        need_fix += 1
        if r.returncode != 0:
            print('GODOT_READY_FAILED', k, r.stderr[-200:]); return False
    else:
        shrink_glb(s, t)
    return True

for group, k in jobs:
    src = os.path.join(root, 'roblox-games/mare-essentia/assets', group)
    dst = os.path.join(proj, 'assets/shared', group); os.makedirs(dst, exist_ok=True)
    s = os.path.join(src, k + '.glb'); t = os.path.join(dst, k + '.glb')
    # Stable game key; original source is never overwritten. Hidden marker forces rollback if a prior approval disappears.
    marker = os.path.join(dst, '.' + k + '.refine-source')
    try:
        selected = approved_refine(group, k)
    except (OSError, ValueError, TypeError, AttributeError, KeyError):
        # A malformed or unavailable approval record cannot select a revision.
        selected = None
    if selected:
        stem, raw = selected
        tmp = os.path.join(dst, '.' + k + '.refine.src.glb')
        prepared = os.path.join(dst, '.' + k + '.refine.out.glb')
        try:
            with open(tmp, 'wb') as f: f.write(raw)
            if sync_model(tmp, prepared, stem):
                with open(marker, 'w') as f: f.write(stem)
                os.replace(prepared, t)
                print('SHARED_REFINE_SELECTED', group, k, stem)
                copied += 1
                continue
        except Exception as e:
            print('SHARED_REFINE_CONVERSION_FALLBACK', group, stem, type(e).__name__)
        finally:
            for temp in (tmp, prepared):
                if os.path.isfile(temp): os.remove(temp)
    if not os.path.isfile(s):
        # 희소 체크아웃(빌드 서버)이면 원본 파일이 디스크에 없다 → git 객체에서 꺼낸다(같은 커밋, 같은 해시)
        rel = os.path.relpath(s, root)
        r = subprocess.run(['git', '-C', root, 'show', 'HEAD:' + rel], capture_output=True)
        if r.returncode != 0:
            if os.path.isfile(marker):
                if os.path.isfile(t): os.remove(t)
                os.remove(marker)
            missing.append(k); continue
        tmp = os.path.join(dst, '.' + k + '.src.glb'); open(tmp, 'wb').write(r.stdout); s = tmp
    if os.path.isfile(t) and os.path.getmtime(t) >= os.path.getmtime(s) and not s.endswith('.src.glb') and not os.path.isfile(marker):
        continue
    if not sync_model(s, t, k):
        if os.path.isfile(marker):
            if os.path.isfile(t): os.remove(t)
            os.remove(marker)
        continue
    copied += 1
    if os.path.isfile(marker): os.remove(marker)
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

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

# Godot-native approval is separate from the optional Roblox registered bridge.
# It accepts only committed, source-authorized bytes with an exact Godot import and
# visual review receipt. The central rejection/repair set remains authoritative.
GODOT_RECEIPTS = 'godot-games/sea-ledger/data/native_vibe_receipts.json'
_native_receipts = None

def committed_bytes(rel):
    r = subprocess.run(['git', '-C', root, 'show', 'HEAD:' + rel], capture_output=True)
    return r.stdout if r.returncode == 0 else None

def byte_identity(raw):
    return (hashlib.sha256(raw).hexdigest(),
            hashlib.sha1(b'blob ' + str(len(raw)).encode() + b'\0' + raw).hexdigest(), len(raw))

_native_active = None

def godot_native_active_keys():
    """Current visible runtime bindings only; do not treat the shared shelf as usage.
    Town houses and plaza kits are intentionally excluded: PortCity generates houses
    and main._build_port hides the legacy plaza. No new placements are inferred.
    The same result is available to the producer without copying or processing assets.
    """
    global _native_active
    if _native_active is not None: return _native_active
    _native_active = set()
    cm = repo_json('godot-games/sea-ledger/asset_manifest.json')
    kits = repo_json('godot-games/sea-ledger/data/port_kits.json')
    catalog = repo_json('godot-games/sea-ledger/data/ports.json')
    goods = repo_json('godot-games/sea-ledger/data/goods3d.json')
    if not all(isinstance(x, dict) for x in (cm, kits, catalog)): return _native_active
    ports = catalog.get('Ports', {})
    catalog_goods = catalog.get('Goods', {})
    kit_rows = kits.get('kits', {})
    if not isinstance(ports, dict) or not isinstance(catalog_goods, dict) or not isinstance(kit_rows, dict): return _native_active
    if not isinstance(cm.get('town', []), list) or not isinstance(cm.get('naval', []), list): return _native_active
    main = (committed_bytes('godot-games/sea-ledger/scripts/main.gd') or b'').decode('utf-8', errors='replace')
    # main._build_port: only landmark from the legacy town kit is visibly placed.
    if '_place(T % kit.landmark' in main and not re.search(r'landmark\.visible\s*=\s*false', main):
        for pid, kit in kit_rows.items():
            if pid not in ports or not isinstance(kit, dict): continue
            name = kit.get('landmark')
            if isinstance(name, str) and name in cm.get('town', []): _native_active.add(('town', name))
    # main._build_port / _refresh_port_growth existing visible naval props.
    for name, call in (('dock-side', 'N % "dock-side"'), ('crate', 'res://assets/shared/naval/crate.glb'),
                       ('buoy', 'res://assets/shared/naval/buoy.glb')):
        if name in cm.get('naval', []) and call in main: _native_active.add(('naval', name))
    # Current GoodIcon.model_path prefers the native adopted model (including KIN
    # aliases). Shared Cargo is active only if at least one actual good falls back.
    icon = (committed_bytes('godot-games/sea-ledger/scripts/good_icon.gd') or b'').decode('utf-8', errors='replace')
    kin = re.search(r'const KIN := (\{[\s\S]*?\})', icon)
    if isinstance(goods, dict) and kin and 'res://assets/shared/cargo/%s.glb' in icon:
        try: aliases = json.loads(kin.group(1))
        except (ValueError, TypeError): aliases = None
        ls = subprocess.run(['git', '-C', root, 'ls-tree', '-r', '--name-only', 'HEAD',
                             'godot-games/sea-ledger/assets/goods3d_glb/'], capture_output=True, text=True)
        if isinstance(aliases, dict) and ls.returncode == 0:
            made = {os.path.basename(p)[:-4] for p in ls.stdout.splitlines() if p.endswith('.glb')}
            for gid, name in goods.items():
                if gid in catalog_goods and gid not in made and aliases.get(gid, gid) not in made and isinstance(name, str):
                    _native_active.add(('cargo', name))
    return _native_active

# Producer can consume the exact same active route, with no build, registration,
# file copy, or new asset placement. Future semantic bindings require audited code here.
if '--godot-native-active' in sys.argv[2:]:
    keys = [f'{g}/{n}' for g, n in sorted(godot_native_active_keys())]
    review = repo_json(GODOT_RECEIPTS) or {}
    entries = review.get('entries', {}) if isinstance(review, dict) else {}
    entries = entries if isinstance(entries, dict) else {}
    # Processing eligibility is current use, minus explicit source/era exclusions.
    # This is not approval to publish; exact licence, source and QA gates still apply.
    process_keys = [k for k in keys if not isinstance(entries.get(k), dict) or entries[k].get('productionAllowed', True) is True]
    print(json.dumps({'scope': 'sea-ledger-current-visible-runtime', 'keys': keys, 'productionKeys': process_keys,
                      'reviewHolds': {k: entries[k].get('reason', '') for k in keys if isinstance(entries.get(k), dict) and entries[k].get('status') == 'HOLD'}}, ensure_ascii=False))
    sys.exit(0)

def approved_native_refine(group, name):
    global _native_receipts
    if _native_receipts is None:
        _native_receipts = repo_json(GODOT_RECEIPTS) or {}
    receipt = _native_receipts
    if not isinstance(receipt, dict) or receipt.get('schema') != 1 or receipt.get('scope') != 'sea-ledger-godot-native':
        return None
    entry = receipt.get('entries', {}).get(f'{group}/{name}', {})
    if not isinstance(entry, dict) or entry.get('status') != 'APPROVED': return None
    if (group, name) not in godot_native_active_keys(): return None
    ctx = refine_context(group)
    if ctx is None: return None
    rows, reg, denied_keys, denied_hashes, denied_paths, denied_ids = ctx
    licence = entry.get('license')
    # The project-owned route requires an explicit original ownership receipt; never
    # infer project ownership from a Vibe revision's PROJECT_ORIGINAL_ART label.
    if licence not in ('CC0-1.0', 'PROJECT_ORIGINAL_ART'): return None
    base_key = f'{KINDS[group]}/{name}'
    base_rel = f'{MARE}/assets/{group}/{name}.glb'
    base = entry.get('base', {})
    chain = entry.get('revisions', [])
    if not isinstance(base, dict) or not isinstance(chain, list) or not chain: return None
    if base.get('path') != base_rel: return None

    def allowed(rel, digest, key, legacy_id=''):
        known_id = str(reg.get(key, {}).get('assetId', '')) if isinstance(reg.get(key), dict) else ''
        return (rel not in denied_paths and digest not in denied_hashes and key not in denied_keys
                and (not known_id or known_id not in denied_ids)
                and (not legacy_id or str(legacy_id) not in denied_ids))

    def read_model(rel, meta, key, legacy_id=''):
        raw = committed_bytes(rel)
        if not raw or raw[:4] != b'glTF' or len(raw) > 20_000_000: return None
        digest, blob, size = byte_identity(raw)
        if ((digest, blob, size) != (meta.get('sha256'), meta.get('gitBlobSha1'), meta.get('bytes'))
                or not allowed(rel, digest, key, legacy_id)): return None
        return raw

    def read_proof(rel, expected):
        raw = committed_bytes(rel + '.license.json')
        if not raw or hashlib.sha256(raw).hexdigest() != expected: return None
        try: data = json.loads(raw)
        except (ValueError, TypeError): return None
        if not isinstance(data, dict) or data.get('license') != licence: return None
        if data.get('commercialUseAllowed') is False or data.get('derivativesAllowed') is False: return None
        if any('HOLD' in str(data.get(k, '')).upper() or 'REJECT' in str(data.get(k, '')).upper()
               for k in ('registrationStatus', 'reviewStatus', 'status')): return None
        visual = data.get('sourceVisualContentReview', {})
        if isinstance(visual, dict) and (visual.get('contentSafe') is False or visual.get('uncertain') is True
                                         or visual.get('visualQuality') is False): return None
        return data

    raw = read_model(base_rel, base, base_key)
    proof = read_proof(base_rel, base.get('proofSha256'))
    if not raw or not proof or proof.get('sha256', proof.get('sourceSha256')) != base.get('sha256'):
        return None
    if proof.get('sourceSha256', base.get('sha256')) != base.get('sha256'): return None
    if not isinstance(proof.get('author'), str) or not proof['author']: return None

    if licence == 'CC0-1.0':
        # Existing source proof is the original licence authority, not an asset ID.
        donors = proof.get('originalFiles', [])
        if not donors and proof.get('derived') is True: return None
        if not isinstance(donors, list) or not proof.get('source'): return None
        for donor in donors:
            if not isinstance(donor, dict) or donor.get('license') != 'CC0-1.0': return None
            rel = donor.get('repositoryPath', '')
            if not isinstance(rel, str) or not re.fullmatch(re.escape(MARE) + r'/assets/[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+\.glb', rel) or '..' in rel: return None
            dk = rel.split('/')[-2].capitalize() + '/' + os.path.basename(rel)[:-4]
            dr = committed_bytes(rel)
            if not dr or dr[:4] != b'glTF': return None
            dh, dg, _ = byte_identity(dr)
            if (dh != donor.get('sha256') or dg != donor.get('gitBlobSha1')
                    or not donor.get('originalUrl') or not donor.get('author')
                    or not allowed(rel, dh, dk, donor.get('assetId', ''))): return None
            donor_proof = committed_bytes(rel + '.license.json')
            if donor_proof:
                try: dp = json.loads(donor_proof)
                except (ValueError, TypeError): return None
                if not isinstance(dp, dict) or dp.get('license') != 'CC0-1.0' or dp.get('commercialUseAllowed') is False or dp.get('derivativesAllowed') is False: return None
                if dp.get('sourceSha256', dp.get('sha256', dh)) != dh: return None
                if any('HOLD' in str(dp.get(k, '')).upper() or 'REJECT' in str(dp.get(k, '')).upper() for k in ('registrationStatus', 'reviewStatus', 'status')): return None
    else:
        # A committed original ownership proof must exist before any Vibe processing.
        # This is deliberately not inferred from the Roblox registry or a revision label.
        own = proof.get('originalOwnershipEvidence', {})
        opath = own.get('repositoryPath', '') if isinstance(own, dict) else ''
        if not isinstance(opath, str) or not opath.startswith('godot-games/sea-ledger/') or '..' in opath: return None
        oraw = committed_bytes(opath)
        if not oraw or hashlib.sha256(oraw).hexdigest() != own.get('sha256'): return None
        try: owner = json.loads(oraw)
        except (ValueError, TypeError): return None
        if (proof.get('projectOriginal') is not True or proof.get('derived') is not False
                or proof.get('commercialUseAllowed') is not True or proof.get('derivativesAllowed') is not True
                or not isinstance(owner, dict) or owner.get('scope') != 'sea-ledger-original-ownership'
                or owner.get('sourcePath') != base_rel or owner.get('sourceSha256') != base.get('sha256')
                or owner.get('license') != licence or owner.get('ownerAuthorized') is not True
                or not owner.get('owner') or owner.get('commercialUseAllowed') is not True
                or owner.get('derivativesAllowed') is not True): return None

    original_author = proof['author']
    previous, previous_sha, previous_n = name, base['sha256'], 1
    for revision in chain:
        if not isinstance(revision, dict): return None
        stem = revision.get('stem', '')
        match = re.fullmatch(re.escape(name) + r'_r([2-9][0-9]*|1[0-9]+)', stem) if isinstance(stem, str) else None
        if not match or int(match.group(1)) <= previous_n: return None
        rel = f'{MARE}/assets/{group}/{stem}.glb'
        key = f'{KINDS[group]}/{stem}'
        if revision.get('path') != rel: return None
        raw = read_model(rel, revision, key)
        proof = read_proof(rel, revision.get('proofSha256'))
        exact = [x for x in rows if isinstance(x, dict) and x.get('file') == stem + '.glb']
        if not raw or not proof or len(exact) != 1: return None
        row = exact[0]
        qa = proof.get('automatedQa', {})
        ops = proof.get('operations')
        if (proof.get('source') != 'vibe-refine' or proof.get('derived') is not True
                or proof.get('sourceScript') != 'tools/vibe_refine.py' or proof.get('revisionOf') != base_key
                or proof.get('ownerDirective') != '2026-12-22-vibe-refine-all'
                or proof.get('author') != original_author
                or not isinstance(proof.get('original'), dict) or proof['original'].get('license') != licence
                or proof['original'].get('author') != original_author
                or proof.get('refinedFrom') != previous + '.glb' or proof.get('originalSha256') != previous_sha
                or proof.get('commercialUseAllowed') is not True
                or not isinstance(qa, dict) or qa.get('result') != 'PASS' or qa.get('rigAndMeshUnchanged') is not True
                or not isinstance(ops, list) or not ops or not all(isinstance(op,str) and re.fullmatch(r'color|shrink:[1-9][0-9]*|normal:[1-9][0-9]*', op) for op in ops)
                or proof.get('operations') != row.get('operations') or proof.get('workflowRun') != row.get('workflowRun')
                or row.get('qa') != 'PASS' or row.get('revisionOf') != base_key
                or (proof.get('sourceSha256'), proof.get('sourceGitBlobSha1'), proof.get('bytes')) != (revision['sha256'], revision['gitBlobSha1'], revision['bytes'])
                or (row.get('sha256'), row.get('gitBlobSha1'), row.get('bytes')) != (revision['sha256'], revision['gitBlobSha1'], revision['bytes'])
                or qa.get('bytes') != revision['bytes']): return None
        previous, previous_sha, previous_n = stem, revision['sha256'], int(match.group(1))

    qa = entry.get('nativeQa', {})
    # The result must be reviewed at the exact stable application path and actual
    # prepared output, not merely a model preview or a Vibe automated PASS.
    if (not isinstance(qa, dict) or qa.get('engine') != 'Godot 4.3'
            or qa.get('engineVersion') != '4.3.stable.official.77dcf97d8'
            or qa.get('result') != 'PASS' or qa.get('visual') != 'PASS' or qa.get('placement') != 'PASS'
            or qa.get('reviewedSourceSha256') != previous_sha or qa.get('maxTexture') != MAX_TEX
            or qa.get('stablePath') != f'res://assets/shared/{group}/{name}.glb'
            or not re.fullmatch(r'[0-9a-f]{64}', str(qa.get('preparedSha256', '')))
            or not isinstance(qa.get('evidence'), dict)): return None

    def evidence_bytes(meta):
        if not isinstance(meta, dict): return None
        path = meta.get('path', '')
        if not isinstance(path, str) or not path.startswith('godot-games/sea-ledger/') or '..' in path: return None
        data = committed_bytes(path)
        if not data or hashlib.sha256(data).hexdigest() != meta.get('sha256'): return None
        return data

    proof_raw = evidence_bytes(qa['evidence'].get('report'))
    if not proof_raw: return None
    try: review = json.loads(proof_raw)
    except (ValueError, TypeError): return None
    if not isinstance(review, dict) or any(review.get(k) != qa.get(k) for k in (
            'engine', 'engineVersion', 'result', 'visual', 'placement', 'reviewedSourceSha256',
            'preparedSha256', 'stablePath', 'maxTexture')): return None
    frames = qa['evidence'].get('frames', [])
    if not isinstance(frames, list) or len(frames) < 2: return None
    modes = set()
    for frame in frames:
        image = evidence_bytes(frame)
        if not image or image[:8] != b'\x89PNG\r\n\x1a\n': return None
        modes.add(frame.get('view'))
    if not {'pc', 'mobile'}.issubset(modes): return None
    return previous, raw, qa['preparedSha256']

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
        with open(marker, 'r') as f: was_native = f.read().startswith('native:')
    except OSError:
        was_native = False
    selected = None
    native_digest = None
    try:
        native = approved_native_refine(group, k)
        if native:
            stem, raw, native_digest = native
            selected = (stem, raw)
    except (OSError, ValueError, TypeError, AttributeError, KeyError):
        # Malformed committed native approval cannot select a revision.
        native_digest = None
    if not selected:
        try:
            selected = approved_refine(group, k)
        except (OSError, ValueError, TypeError, AttributeError, KeyError):
            # A malformed or unavailable registered approval cannot select a revision.
            selected = None
    if selected:
        stem, raw = selected
        tmp = os.path.join(dst, '.' + k + '.refine.src.glb')
        prepared = os.path.join(dst, '.' + k + '.refine.out.glb')
        try:
            with open(tmp, 'wb') as f: f.write(raw)
            if sync_model(tmp, prepared, stem):
                if native_digest is not None:
                    with open(prepared, 'rb') as f: digest = hashlib.sha256(f.read()).hexdigest()
                    if digest != native_digest:
                        raise ValueError('native reviewed output hash mismatch')
                with open(marker, 'w') as f: f.write(('native:' if native_digest else '') + stem)
                os.replace(prepared, t)
                print('GODOT_NATIVE_REFINE_SELECTED' if native_digest else 'SHARED_REFINE_SELECTED', group, k, stem)
                copied += 1
                continue
        except Exception as e:
            print('SHARED_REFINE_CONVERSION_FALLBACK', group, stem, type(e).__name__)
        finally:
            for temp in (tmp, prepared):
                if os.path.isfile(temp): os.remove(temp)
    if was_native or native_digest is not None or not os.path.isfile(s):
        # Revoked or failed native approval rolls back to the committed original,
        # never a dirty working-tree source. Existing registered bridge fallback is unchanged.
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

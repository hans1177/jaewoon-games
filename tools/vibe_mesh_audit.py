# 파일명: tools/vibe_mesh_audit.py
# 캐릭터 .blend/.glb 의 메쉬·리그 품질을 숫자로 검사한다. (Blender 또는 pip bpy 필요)
# 사용: blender --background --python tools/vibe_mesh_audit.py -- --input hero.blend --output audit.json
# 판정은 tools/vibe-mesh-audit.mjs 가 한다. 이 파일은 측정만 한다.
import bpy, sys, json, argparse, math, re, struct, hashlib, os
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument('--input', required=True)
ap.add_argument('--output', required=True)
ap.add_argument('--candidate-output', default=None)
ap.add_argument('--source-preview-dir', default=None)
ap.add_argument('--animal-quality-candidate', action='store_true')
args = ap.parse_args(argv)
if args.source_preview_dir:
    print("MARE_SOURCE_PREVIEW_STAGE IMPORT", flush=True)

held_clothing_evidence = None
if args.input.lower().endswith('.obj'):
    # [주민 보관 원본] 외부 파일 참조를 허용하지 않고, 정확한 보관 메시·색상만 시각 검수.
    # 원본 등록/가공 승인이 아니며 기존 후보 내보내기 경로를 열지 않는다.
    from pathlib import Path
    source = Path(args.input)
    if (not args.source_preview_dir or args.candidate_output or args.animal_quality_candidate
            or source.is_symlink() or not source.is_file()
            or source.parent.name != 'People' or source.parent.parent.name != 'inbox-hold'):
        raise ValueError('HELD_CLOTHING_PREVIEW_ONLY')
    source = source.resolve()
    proof_path = Path(str(source) + '.license.json')
    if proof_path.is_symlink() or not proof_path.is_file() or proof_path.stat().st_size > 100000:
        raise ValueError('HELD_CLOTHING_PROOF_REQUIRED')
    proof = json.loads(proof_path.read_text(encoding='utf8'))
    if (proof.get('license') != 'CC0-1.0' or not proof.get('author') or not proof.get('officialLicenseCatalog')
            or proof.get('sourceAcquisition') != 'HELD_ONLY_REVIEW_REQUIRED'
            or proof.get('registrationStatus') != 'NOT_REGISTERED'):
        raise ValueError('HELD_CLOTHING_PROOF_REQUIRED')
    def held_bytes(name, sha, limit):
        if not isinstance(name, str) or not re.fullmatch(r'[A-Za-z0-9_.-]+', name):
            raise ValueError('HELD_CLOTHING_LOCAL_PATH_REQUIRED')
        local = source.parent / name
        if (local.is_symlink() or not local.is_file() or local.resolve().parent != source.parent
                or not 0 < local.stat().st_size <= limit):
            raise ValueError('HELD_CLOTHING_LOCAL_PATH_REQUIRED')
        raw = local.read_bytes()
        blob = hashlib.sha1(('blob %d\0' % len(raw)).encode() + raw).hexdigest()
        if blob != sha:
            raise ValueError('HELD_CLOTHING_HASH_MISMATCH')
        return local, raw
    members = proof.get('files', [])
    obj_proof = next((row for row in members if row.get('file') == source.name), {})
    _, raw = held_bytes(source.name, obj_proof.get('sourceGitBlobSha1'), 5_000_000)
    # OBJ 의 외부 MTL·명령·파일 포함 기능을 쓰지 않는 실제 보관 원본만 허용.
    for line in raw.decode('utf8').splitlines():
        tokens = line.split()
        if tokens and not tokens[0].startswith('#') and tokens[0] not in ('o', 'g', 'v', 'vt', 'vn', 's', 'f'):
            raise ValueError('HELD_CLOTHING_EXTERNAL_OBJ_DIRECTIVE')
    fit_name = source.stem + '.mhclo'
    fit_proof = next((row for row in members if row.get('file') == fit_name), {})
    _, fit = held_bytes(fit_name, fit_proof.get('sourceGitBlobSha1'), 5_000_000)
    color = proof.get('colorImageCandidate', {})
    texture, pixels = held_bytes(color.get('file'), color.get('sourceGitBlobSha1'), 5_000_000)
    if texture.suffix.lower() != '.jpg' or not pixels.startswith(b'\xff\xd8\xff') or not pixels.endswith(b'\xff\xd9'):
        raise ValueError('HELD_CLOTHING_INVALID_COLOR_IMAGE')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=str(source), forward_axis='NEGATIVE_Z', up_axis='Y')
    image = bpy.data.images.load(str(texture), check_existing=False)
    # Blender 이미지 로딩은 지연 평가된다. 실제 크기와 픽셀을 먼저 읽어 디코딩한다.
    try:
        if min(image.size) <= 0 or not math.isfinite(image.pixels[0]) or not image.has_data:
            raise ValueError('HELD_CLOTHING_INVALID_COLOR_IMAGE')
    except (IndexError, RuntimeError) as exc:
        raise ValueError('HELD_CLOTHING_INVALID_COLOR_IMAGE') from exc
    material = bpy.data.materials.new('HeldClothingColorReview')
    material.use_nodes = True
    nodes = material.node_tree.nodes
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = image
    material.node_tree.links.new(tex.outputs['Color'], nodes.get('Principled BSDF').inputs['Base Color'])
    nodes.active = tex
    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH':
            if not obj.data.uv_layers:
                raise ValueError('HELD_CLOTHING_UV_REQUIRED')
            obj.data.materials.clear()
            obj.data.materials.append(material)
            for poly in obj.data.polygons:
                poly.material_index = 0
    held_clothing_evidence = {'fitSha256': hashlib.sha256(fit).hexdigest(),
                              'colorSha256': hashlib.sha256(pixels).hexdigest(),
                              'colorSize': list(image.size), 'originalMaterialAcquired': False,
                              'r15FitVerified': False, 'nativeRuntimeVerified': False,
                              'registrationApproved': False}
elif args.input.lower().endswith(('.glb', '.gltf')):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=args.input)
else:
    if args.source_preview_dir:
        bpy.ops.wm.open_mainfile(filepath=args.input, use_scripts=False)
    else:
        bpy.ops.wm.open_mainfile(filepath=args.input)

if args.source_preview_dir:
    print("MARE_SOURCE_PREVIEW_STAGE MEASURE", flush=True)
# 저장 시점의 포즈가 아니라 기본 자세(rest)에서 측정한다.
for _a in bpy.data.objects:
    if _a.type == 'ARMATURE':
        _a.data.pose_position = 'REST'
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
imported_meshes = [o for o in bpy.data.objects if o.type == 'MESH']
arms = [o for o in bpy.data.objects if o.type == 'ARMATURE']

# [원본 대조] Blender glTF 임포터가 뼈 표시용 Icosphere(42 정점/80 면)를
# 파일에 없는 별도 메쉬로 생성한다. 이 물체를 원본 결함으로 판정하면
# 독립 메쉬/접지 오검출이 된다. 실제 GLB 씬 메쉬 이름과 개수의 완전 일치,
# 원본 스킨/모션 존재, 비부모/비가중치 조건을 전부 만족할 때만 제외한다.
source_mesh_names = []
source_mesh_count = None
excluded_import_helpers = []
if args.input.lower().endswith('.glb') and arms:
    try:
        from pathlib import Path
        blob = Path(args.input).read_bytes()
        if len(blob) < 28 or len(blob) > 256 * 1024 * 1024:
            raise ValueError('INVALID_GLB_SIZE')
        magic, version, total = struct.unpack_from('<4sII', blob)
        if magic != b'glTF' or version != 2 or total != len(blob):
            raise ValueError('INVALID_GLB_HEADER')
        json_len, json_type = struct.unpack_from('<I4s', blob, 12)
        if json_type != b'JSON' or json_len <= 0 or json_len > len(blob) - 20:
            raise ValueError('INVALID_GLB_JSON_CHUNK')
        doc = json.loads(blob[20:20 + json_len].decode('utf8').rstrip(' \x00'))
        if doc.get('skins') and doc.get('animations') and doc.get('scenes'):
            nodes = doc.get('nodes', [])
            source_mesh_names = [str(n.get('name') or doc['meshes'][n['mesh']].get('name') or '')
                                 for n in nodes if isinstance(n.get('mesh'), int)]
            source_mesh_count = len(source_mesh_names)
            phantom = [o for o in imported_meshes if o.name == 'Icosphere' and
                       len(o.data.vertices) == 42 and len(o.data.polygons) == 80 and
                       o.parent is None and not o.vertex_groups and not o.modifiers and
                       o.data.shape_keys is None]
            real_names = sorted(o.name for o in imported_meshes if o not in phantom)
            if (len(phantom) == 1 and len(imported_meshes) == len(source_mesh_names) + 1 and
                real_names == sorted(source_mesh_names) and
                all(n.get('name') != 'Icosphere' for n in nodes) and
                all(me.get('name') != 'Icosphere' for me in doc.get('meshes', []))):
                excluded_import_helpers = phantom
    except (ValueError, TypeError, KeyError, IndexError, OSError, struct.error):
        # 원본과 동일하다는 증거가 불완전하면 메쉬를 하나도 제외하지 않는다.
        pass
meshes = [o for o in imported_meshes if o not in excluded_import_helpers]
import_helper_evidence = {
    'verified': bool(excluded_import_helpers),
    'sourceMeshNodes': source_mesh_count,
    'importedMeshObjects': len(imported_meshes),
    'excludedImportOnlyMeshes': [o.name for o in excluded_import_helpers],
}


# 기본 UV 구/큐브/원기둥이 만드는 정점·면 수 (bpy.ops.mesh.primitive_* 기본값과 흔한 변형)
PRIMITIVE_SIGNATURES = {(8, 6), (362, 384), (482, 512), (114, 112), (26, 24), (42, 40), (50, 48), (98, 96), (32, 34), (64, 66)}


def world_bbox(obj):
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    pts = [ev.matrix_world @ v.co for v in me.vertices]
    ev.to_mesh_clear()
    if not pts:
        return None
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def gap(a, b):
    # 두 상자 사이 최단 거리(겹치면 0)
    d = 0.0
    for i in range(3):
        d += max(0.0, a[0][i] - b[1][i], b[0][i] - a[1][i]) ** 2
    return math.sqrt(d)


rows, boxes = [], {}
for o in meshes:
    me = o.data
    bb = world_bbox(o)
    if bb:
        boxes[o.name] = bb
    n_groups = len(o.vertex_groups)
    unweighted = 0
    max_infl = 0
    off_norm = 0
    if n_groups:
        for v in me.vertices:
            ws = [g.weight for g in v.groups if g.weight > 1e-6]
            if not ws:
                unweighted += 1
                continue
            max_infl = max(max_infl, len(ws))
            if abs(sum(ws) - 1.0) > 0.02:
                off_norm += 1
    has_armature_mod = any(m.type == 'ARMATURE' for m in o.modifiers)
    bone_parented = o.parent is not None and o.parent.type == 'ARMATURE' and o.parent_type == 'BONE'
    rows.append({
        'name': o.name,
        'vertices': len(me.vertices),
        'faces': len(me.polygons),
        'vertexGroups': n_groups,
        'unweightedVertices': unweighted if n_groups else None,
        'maxInfluences': max_infl,
        'unnormalizedVertices': off_norm,
        'armatureModifier': has_armature_mod,
        'boneParented': bone_parented,
        'shapeKeys': len(me.shape_keys.key_blocks) if me.shape_keys else 0,
        'primitiveLike': (len(me.vertices), len(me.polygons)) in PRIMITIVE_SIGNATURES,
        'materials': len(me.materials),
        # [바닥 원인 증거] 오브젝트별 월드 공간 최저점. 품질 통과 판정에는 사용하지 않는다.
        'minZ': round(bb[0].z, 5) if bb else None,
        'maxZ': round(bb[1].z, 5) if bb else None,
        # 뼈에 묶이지 않은 메쉬: 애니메이션되지 않고 제자리에 남는다
        'orphan': not (has_armature_mod and n_groups) and not bone_parented,
    })

# 전체 키·바닥 접촉
all_lo = Vector((1e9, 1e9, 1e9))
all_hi = Vector((-1e9, -1e9, -1e9))
for lo, hi in boxes.values():
    for i in range(3):
        all_lo[i] = min(all_lo[i], lo[i])
        all_hi[i] = max(all_hi[i], hi[i])
height = max(1e-6, all_hi.z - all_lo.z)

# [접지 증거] 전체 최저점과 실제 리그에 연결된 메쉬 최저점을 분리한다.
# 보조/독립 메쉬가 바닥을 끌어내렸는지 측정할 뿐, 불합격 기준은 절대 완화하지 않는다.
all_bottoms = sorted((box[0].z, name) for name, box in boxes.items())
bound_names = {row['name'] for row in rows if not row['orphan']}
bound_bottoms = sorted((z, name) for z, name in all_bottoms if name in bound_names)
lowest = all_bottoms[0] if all_bottoms else None
bound_lowest = bound_bottoms[0] if bound_bottoms else None
ground_evidence = {
    'lowestMesh': lowest[1] if lowest else None,
    'lowestMeshMinZ': round(lowest[0], 5) if lowest else None,
    'lowestBoundMesh': bound_lowest[1] if bound_lowest else None,
    'lowestBoundMeshMinZ': round(bound_lowest[0], 5) if bound_lowest else None,
    'boundGroundOffsetRatio': round(bound_lowest[0] / height, 4) if bound_lowest else None,
    'orphanMeshesBelowBoundGround': [
        name for z, name in all_bottoms
        if name not in bound_names and bound_lowest and z < bound_lowest[0] - 0.03 * height
    ][:16],
}

# 떠 있는 부품: 가장 가까운 다른 메쉬와의 간격
for r in rows:
    neighbors = sorted(
        (gap(boxes[r['name']], box), name)
        for name, box in boxes.items() if name != r['name']
    ) if r['name'] in boxes else []
    r['nearestGap'] = round(neighbors[0][0], 5) if neighbors else (0.0 if r['name'] in boxes else None)
    r['nearestMesh'] = neighbors[0][1] if neighbors else None
    r['nearestGapRatio'] = round(r['nearestGap'] / height, 5) if r['nearestGap'] is not None else None

# 좌우 대칭: L_/R_ 쌍의 크기와 X 위치가 거울상인지
by_name = {r['name']: r for r in rows}
pairs = []
for n in list(boxes):
    if n.startswith('L_') and ('R_' + n[2:]) in boxes:
        a, b = boxes[n], boxes['R_' + n[2:]]
        da = a[1] - a[0]
        db = b[1] - b[0]
        size_err = max(abs(da[i] - db[i]) / max(da[i], db[i], 1e-6) for i in range(3))
        ca = (a[0] + a[1]) / 2
        cb = (b[0] + b[1]) / 2
        pos_err = abs(ca.x + cb.x) / height  # 중심 X가 서로 반대여야 함 (몸 중심이 x=0 이라고 가정)
        z_err = abs(ca.z - cb.z) / height
        pairs.append({'pair': [n, 'R_' + n[2:]], 'sizeErr': round(size_err, 4), 'posErr': round(pos_err, 4), 'zErr': round(z_err, 4)})

# [실제 모션 채널 검사] 클립 이름만으로 동작 품질을 통과시키지 않는다.
# 구형 F-curve와 신형 Layer/Channelbag 모두 원본 키프레임을 읽기만 한다.
# 이 검사는 정적 곡선 구조 증거이며 엔진 런타임 재생/충돌 성공은 아니다.
acts = []
rig_bones = {bone.name for arm in arms for bone in arm.data.bones}
for action in bpy.data.actions:
    fr = action.frame_range
    curves = []
    try:
        curves = list(getattr(action, 'fcurves', []))
    except (AttributeError, TypeError):
        pass
    if not curves:
        try:
            for layer in getattr(action, 'layers', []):
                for strip in layer.strips:
                    if hasattr(strip, 'channelbags'):
                        for bag in strip.channelbags:
                            curves.extend(list(bag.fcurves))
                    elif hasattr(strip, 'channelbag'):
                        for slot in getattr(action, 'slots', []):
                            bag = strip.channelbag(slot, ensure=False)
                            if bag:
                                curves.extend(list(bag.fcurves))
        except (AttributeError, TypeError, RuntimeError):
            curves = []
    all_keys = bone_curves = valid_bone_curves = moving_bone_curves = invalid_curves = 0
    for curve in curves:
        try:
            keys = list(curve.keyframe_points)
            values = [float(k.co[1]) for k in keys]
            positions = [float(k.co[0]) for k in keys]
            if any(not math.isfinite(x) for x in values + positions):
                invalid_curves += 1
                continue
            all_keys += len(keys)
            target = re.search(r'pose\.bones\["([^"]+)"\]', str(curve.data_path))
            if not target:
                continue
            bone_curves += 1
            if target.group(1) in rig_bones:
                valid_bone_curves += 1
                if len(values) >= 2 and max(values) - min(values) > 1e-4:
                    moving_bone_curves += 1
        except (AttributeError, TypeError, ValueError, OverflowError):
            invalid_curves += 1
    acts.append({
        'name': action.name,
        'frames': [int(fr[0]), int(fr[1])],
        'curvesInspected': bool(curves),
        'curveCount': len(curves),
        'keyframeCount': all_keys,
        'boneCurves': bone_curves,
        'validBoneCurves': valid_bone_curves,
        'movingBoneCurves': moving_bone_curves,
        'invalidCurves': invalid_curves,
    })

result = {
    'input': args.input,
    'bpyVersion': bpy.app.version_string,
    'armatures': [{'name': a.name, 'bones': len(a.data.bones), 'roots': sum(1 for b in a.data.bones if b.parent is None),
                   'boneNames': [b.name for b in a.data.bones]} for a in arms],
    'height': round(height, 4),
    'groundOffsetRatio': round(all_lo.z / height, 4),
    'groundEvidence': ground_evidence,
    'importHelperEvidence': import_helper_evidence,
    'meshes': rows,
    'symmetry': pairs,
    'actions': acts,
    'triangles': sum(sum(max(1, len(p.vertices) - 2) for p in o.data.polygons) for o in meshes),
}
# [실측 안전장치] 원본에 없는 임포터 보조 메쉬는 측정에서만 제외한다.
# 검증되지 않은 실제 GLB 노드를 자동 삭제/재내보내기 하지 않는다.
# 수리 후보를 억지로 만들거나 애니메이션을 잃게 하는 경로는 차단한다.
if args.candidate_output:
    result['candidate'] = {
        'attempted': True, 'created': False,
        'reason': 'IMPORT_ONLY_HELPER_EXCLUDED_NO_SOURCE_REPAIR_NEEDED'
                  if excluded_import_helpers else 'UNSAFE_OR_UNPROVEN_STRAY_MESH',
        'originalPreserved': True,
        'nativeRuntimeVerified': False, 'gameApplied': False,
        'productionPromotionAllowed': False,
    }
# [원본 시각 증거] 별도 검수용 씬에서 실제 원본 메쉬의 여러 방향을 렌더한다.
# 원본/등록 파일을 저장하거나 시각 안전·종 일치·승인 결론을 만들지 않는다.
if args.source_preview_dir:
    from pathlib import Path
    source = Path(args.input).resolve()
    out = Path(args.source_preview_dir).resolve()
    out.mkdir(parents=True, exist_ok=True)
    if not boxes or not meshes or not all(math.isfinite(x) for x in (*all_lo, *all_hi)):
        raise ValueError('SOURCE_PREVIEW_NO_FINITE_MESH')
    # 외부 라이브러리나 임의 파일 참조는 검수 화면을 만들기 전에 차단한다.
    if bpy.data.libraries:
        raise ValueError('SOURCE_PREVIEW_EXTERNAL_LIBRARY')
    # 구형 원본의 화면 참고 사진과 실제 재질 텍스처를 구분한다.
    # 외부 파일은 읽지 않고, 렌더에 연결된 이미지나 사용처가 불명확한 이미지는 계속 차단한다.
    print("MARE_SOURCE_PREVIEW_STAGE TEXTURE", flush=True)
    ignored_reference_images = 0
    restored_texture_references = 0
    image_users = bpy.data.user_map()
    unused_references = []
    for im in bpy.data.images:
        if im.source != 'FILE' or im.packed_file:
            continue
        image_path = Path(bpy.path.abspath(im.filepath)).resolve()
        if image_path.parent == source.parent and image_path.is_file():
            continue
        owners = image_users.get(im, set())
        # ID 사용처가 없는 이미지, 편집기 화면, 렌더되지 않는 이미지 Empty만 제외한다.
        # Texture/Material/NodeTree 등 실제 데이터 사용처는 미사용으로 추정하지 않는다.
        reference_only = all(
            isinstance(owner, bpy.types.Screen)
            or (isinstance(owner, bpy.types.Object) and owner.type == 'EMPTY'
                and owner.data == im)
            for owner in owners
        )
        if not reference_only:
            # 압축 원본과 함께 검증·추출한 같은 폴더의 정확한 파일명만 복원한다.
            # 구형 Blender의 절대경로/Windows 경로를 외부 접근 없이 재연결한다.
            filename = str(im.filepath).replace('\\', '/').rsplit('/', 1)[-1]
            local = source.parent / filename
            suffix = local.suffix.lower()
            if (not re.fullmatch(r'[A-Za-z0-9_. -]+\.(?i:png|jpg|jpeg)', filename)
                    or local.is_symlink() or not local.is_file()
                    or local.resolve().parent != source.parent
                    or not 0 < local.stat().st_size <= 5_000_000):
                raise ValueError('SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE')
            payload = local.read_bytes()
            if not (payload.startswith(b'\x89PNG\r\n\x1a\n') if suffix == '.png'
                    else payload.startswith(b'\xff\xd8\xff') and payload.endswith(b'\xff\xd9')):
                raise ValueError('SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE')
            # 실제 디코딩 성공까지 확인하며 원본 파일에는 저장하지 않는다.
            im.filepath = str(local)
            im.reload()
            if not im.has_data or len(im.size) != 2 or min(im.size) <= 0:
                raise ValueError('SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE')
            restored_texture_references += 1
            continue
        unused_references.append(im)
    # 원본은 저장하지 않으며 검수 프로세스 메모리에서만 참조를 제거한다.
    for im in unused_references:
        bpy.data.images.remove(im, do_unlink=True)
        ignored_reference_images += 1
    scene = bpy.data.scenes.new('SourceReviewEvidence')
    print("MARE_SOURCE_PREVIEW_STAGE SCENE", flush=True)
    for obj in meshes + arms:
        scene.collection.objects.link(obj)
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.render.film_transparent = False
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'TEXTURE'
    scene.display.shading.show_backface_culling = False
    scene.display.shading.show_shadows = True
    scene.display.shading.background_type = 'WORLD'
    scene.world = bpy.data.worlds.new('SourceReviewWorld')
    scene.world.color = (0.16, 0.16, 0.16)
    cam = bpy.data.objects.new('SourceReviewCamera', bpy.data.cameras.new('SourceReviewCamera'))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = 'ORTHO'
    center = (all_lo + all_hi) / 2
    size = max(all_hi[i] - all_lo[i] for i in range(3))
    if not math.isfinite(size) or size <= 0:
        raise ValueError('SOURCE_PREVIEW_EMPTY_BOUNDS')
    # Fit each direction to the full projected source, not the largest world axis.
    # Wide wings or elongated bodies otherwise leave the other views unreadably small.
    # For large scenes use conservative world box corners; no geometry is hidden.
    points = []
    if sum(len(obj.data.vertices) for obj in meshes) <= 100000:
        for obj in meshes:
            evaluated = obj.evaluated_get(dg)
            measured = evaluated.to_mesh()
            try:
                if len(points) + len(measured.vertices) > 100000:
                    points = []
                    break
                points.extend(evaluated.matrix_world @ vertex.co - center for vertex in measured.vertices)
            finally:
                evaluated.to_mesh_clear()
    if not points:
        points = [Vector((x, y, z)) - center for lo, hi in boxes.values()
                  for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    if not points or not all(math.isfinite(value) for point in points for value in point):
        raise ValueError('SOURCE_PREVIEW_NO_FINITE_MESH')
    cam.data.clip_start = max(1e-6, size * 0.001)
    cam.data.clip_end = max(100, size * 20)
    frames = []
    for name, vector in [('front', (1, -2, 1)), ('rear', (-1, 2, 1)), ('side', (2, 0, 0.5))]:
        direction = Vector(vector).normalized()
        rotation = (-direction).to_track_quat('-Z', 'Y')
        right = rotation @ Vector((1, 0, 0))
        up = rotation @ Vector((0, 1, 0))
        screen_x = [point.dot(right) for point in points]
        screen_y = [point.dot(up) for point in points]
        x_lo, x_hi = min(screen_x), max(screen_x)
        y_lo, y_hi = min(screen_y), max(screen_y)
        extent = max(x_hi - x_lo, y_hi - y_lo)
        if not math.isfinite(extent) or extent <= 0:
            raise ValueError('SOURCE_PREVIEW_EMPTY_BOUNDS')
        target = center + right * ((x_lo + x_hi) / 2) + up * ((y_lo + y_hi) / 2)
        cam.data.ortho_scale = extent * 1.22
        cam.location = target + direction * size * 3
        cam.rotation_euler = rotation.to_euler()
        png = out / (name + '.png')
        scene.render.filepath = str(png)
        print("MARE_SOURCE_PREVIEW_STAGE RENDER_" + name.upper(), flush=True)
        bpy.ops.render.render(write_still=True, scene=scene.name)
        data = png.read_bytes()
        if len(data) < 128 or data[:8] != b'\x89PNG\r\n\x1a\n':
            raise ValueError('SOURCE_PREVIEW_INVALID_IMAGE')
        frames.append({'name': png.name, 'sha256': hashlib.sha256(data).hexdigest(), 'bytes': len(data)})
    result['sourcePreview'] = {'sourceSha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                               'frames': frames, 'renderer': 'BLENDER_WORKBENCH_TEXTURE',
                               'ignoredReferenceImages': ignored_reference_images,
                               'restoredTextureReferences': restored_texture_references,
                               'visualQualityApproved': False, 'registrationApproved': False}
    if held_clothing_evidence is not None:
        result['sourcePreview']['heldClothing'] = held_clothing_evidence

# [동물 품질 수리] 원본 렌더 완료 후 별도 후보만 제작한다. 기존 범용 후보 차단은 유지한다.
if args.animal_quality_candidate:
    from pathlib import Path
    candidate = Path(args.candidate_output or '').resolve()
    candidate_safe = bool(args.candidate_output and args.source_preview_dir
                          and candidate.parent == Path(args.source_preview_dir).resolve()
                          and candidate.name == 'quality.glb'
                          and candidate != Path(args.input).resolve()
                          and not candidate.exists())
    repair = {'attempted': True, 'created': False, 'originalPreserved': True,
              'nativeRuntimeVerified': False, 'gameApplied': False,
              'productionPromotionAllowed': False}
    result['candidate'] = repair
    try:
        if not candidate_safe or not args.input.lower().endswith('.glb'):
            raise ValueError('ANIMAL_QUALITY_INPUT_UNSUPPORTED')
        if (not 0 < result['triangles'] <= 3000 or not arms
                or not 0 < sum(len(a.data.bones) for a in arms) <= 50
                or not acts or sorted(source_mesh_names) != sorted(o.name for o in meshes)
                or any(o.data.shape_keys or len(o.data.polygons) == 0 for o in meshes)):
            raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
        if result['triangles'] >= 1000:
            # 모바일 예산 안의 원본은 세분화하지 않는다. UV 경계에서 같은
            # 위치·같은 스킨을 공유하며 방향이 비슷한 노멀만 평균한다.
            # 원본 JSON·정점·UV·인덱스·골격·동작·재질은 바이트 단위로 유지한다.
            import numpy as np
            from collections import defaultdict
            data = Path(args.input).read_bytes()
            if len(data) > 5_000_000 or struct.unpack_from('<4sII', data, 0) != (b'glTF', 2, len(data)):
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            size, tag = struct.unpack_from('<II', data, 12)
            end = 20 + size
            if tag != 0x4e4f534a or size % 4 or end + 8 > len(data):
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            length, tag = struct.unpack_from('<II', data, end)
            if tag != 0x004e4942 or end + 8 + length != len(data):
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            doc = json.loads(data[20:end])
            if (len(doc.get('buffers', [])) != 1 or any('uri' in value for value in doc['buffers'])
                    or not doc.get('meshes') or any('uri' in value for value in doc.get('images', []))):
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            patched = bytearray(data)
            groups_changed = vertices_changed = 0
            primitives = [p for mesh in doc['meshes'] for p in mesh['primitives']]
            # 여러 primitive가 접근자를 공유하면 이음새의 역할이 모호하므로 보류한다.
            if len(primitives) != 1:
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            p = primitives[0]['attributes']
            arrays = {}
            offsets = {}
            for attr, cols in (('POSITION', 3), ('NORMAL', 3), ('JOINTS_0', 4), ('WEIGHTS_0', 4)):
                ac = doc['accessors'][p[attr]]
                view = doc['bufferViews'][ac['bufferView']]
                if ('sparse' in ac or view.get('buffer', 0) != 0 or ac.get('normalized')
                        or ac.get('type') != 'VEC' + str(cols)):
                    raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
                dtype = {5126: '<f4', 5123: '<u2', 5121: 'u1'}.get(ac['componentType'])
                if dtype is None or (attr != 'JOINTS_0' and dtype != '<f4'):
                    raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
                stride = cols * np.dtype(dtype).itemsize
                offset = end + 8 + view.get('byteOffset', 0) + ac.get('byteOffset', 0)
                count = ac['count']
                if (view.get('byteStride', stride) != stride or count <= 0
                        or ac.get('byteOffset', 0) + count * stride > view['byteLength']
                        or offset < end + 8 or offset + count * stride > len(data)):
                    raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
                arrays[attr] = np.frombuffer(data, dtype=dtype, count=count * cols, offset=offset).reshape(count, cols).copy()
                offsets[attr] = (offset, count * stride)
            pos, normal, joints, weights = (arrays[k] for k in ('POSITION', 'NORMAL', 'JOINTS_0', 'WEIGHTS_0'))
            if (len({len(a) for a in arrays.values()}) != 1 or not all(np.isfinite(a).all() for a in arrays.values())
                    or np.max(abs(np.linalg.norm(normal, axis=1) - 1)) > 0.001):
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            # 노멀 범위를 다른 접근자와 공유하는 특수 GLB는 수정하지 않는다.
            no, nb = offsets['NORMAL']
            normal_accessor = p['NORMAL']
            for index, ac in enumerate(doc['accessors']):
                if index == normal_accessor or 'bufferView' not in ac:
                    continue
                view = doc['bufferViews'][ac['bufferView']]
                start = end + 8 + view.get('byteOffset', 0)
                if start < no + nb and start + view['byteLength'] > no:
                    raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            groups = defaultdict(list)
            for index, (v, ji, w) in enumerate(zip(pos, joints, weights)):
                key = (tuple(np.round(v, 6)),
                       tuple(sorted((int(a), round(float(b), 5)) for a, b in zip(ji, w) if b > 1e-6)))
                groups[key].append(index)
            for ids in groups.values():
                if len(ids) < 2:
                    continue
                vec = normal[ids]
                if np.min(vec @ vec.T) < 0.78 or np.max(np.linalg.norm(vec - vec[0], axis=1)) < 1e-5:
                    continue
                mean = vec.mean(axis=0)
                normal[ids] = mean / np.linalg.norm(mean)
                groups_changed += 1
                vertices_changed += len(ids)
            if not groups_changed:
                raise ValueError('ANIMAL_QUALITY_NO_SURFACE_REPAIR')
            if not np.isfinite(normal).all() or np.max(abs(np.linalg.norm(normal, axis=1) - 1)) > 0.001:
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            patched[no:no + nb] = normal.astype('<f4').tobytes()
            if patched[:no] != data[:no] or patched[no + nb:] != data[no + nb:]:
                raise ValueError('ANIMAL_QUALITY_SOURCE_UNSUPPORTED')
            candidate.write_bytes(patched)
            repair.update(created=True, reason='ANIMAL_QUALITY_CANDIDATE_EXPORTED',
                          method='UV_SEAM_NORMAL_CONTINUITY', sourceSha256=result['sourcePreview']['sourceSha256'],
                          sha256=hashlib.sha256(patched).hexdigest(), trianglesBefore=result['triangles'],
                          trianglesAfter=result['triangles'], modifiedMeshes=[meshes[0].name],
                          surfaceMeasurements={'groupsCorrected': groups_changed, 'verticesCorrected': vertices_changed},
                          subdivisionLevels={})
        else:
            # 실제 곡면 개선: 기존 한 단계 우선, 불충분할 때만 최대 두 단계로 재계획.
            # 첫 세분화 이후 모든 면은 사각형이므로 두 번째 단계의 삼각형 수는 4배다.
            # 원본 부품·UV·재질은 유지하며 실물 재검사 전에는 합격하지 않는다.
            predicted = result['triangles']
            selected = []
            for obj in sorted(meshes, key=lambda o: (-len(o.data.polygons), o.name)):
                before = sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)
                after = sum(2 * len(p.vertices) for p in obj.data.polygons)
                if after > before and predicted + after - before <= 3000:
                    selected.append((obj, 1, after))
                    predicted += after - before
            if predicted < 1000:
                # 부족한 원본은 가장 적은 추가 면으로 예산을 충족하는 곡면부터 개선한다.
                for index, (obj, level, after) in sorted(enumerate(selected), key=lambda row: (row[1][2], row[1][0].name)):
                    if predicted >= 1000:
                        break
                    if predicted + 3 * after <= 3000:
                        selected[index] = (obj, 2, after * 4)
                        predicted += 3 * after
            # 삼각형 원본은 Catmull-Clark 한 단계만으로 면이 6배가 된다.
            # 500~750면 단일 메시는 3천 예산을 넘기므로 삼각 격자 4분할로
            # 기존 원본의 연결·재질·UV·스킨 데이터와 곡면을 개선한다.
            # 동일 원본에서만 가공하고 이후 기존 실물/모션 비교 절차를 유지한다.
            triangle_grid = False
            if not selected or predicted < 1000:
                if (not 1000 <= result['triangles'] * 4 <= 3000
                        or any(len(p.vertices) != 3 for o in meshes for p in o.data.polygons)):
                    raise ValueError('ANIMAL_QUALITY_BUDGET_UNREACHABLE')
                selected = [(obj, 1, len(obj.data.polygons) * 4) for obj in meshes]
                triangle_grid = True
            surface_measurements = {}
            for obj, level, _ in selected:
                if triangle_grid:
                    import bmesh
                    bm = bmesh.new()
                    try:
                        bm.from_mesh(obj.data)
                        # 원본 정점·날카로운 실루엣은 고정하고 곡면의 새 정점만 보정한다.
                        # 뿔·부리·지느러미·재질 경계까지 일괄 스무딩하면 종의 특징이 흐려진다.
                        bm.normal_update()
                        from mathutils.kdtree import KDTree
                        original_count = len(bm.verts)
                        edges = list(bm.edges)
                        midpoints = KDTree(len(edges))
                        offsets = []
                        protected = set()
                        longest = 0.0
                        for index, edge in enumerate(edges):
                            a, b = edge.verts
                            delta = b.co - a.co
                            length = delta.length
                            longest = max(longest, length)
                            midpoints.insert((a.co + b.co) * 0.5, index)
                            faces = list(edge.link_faces)
                            sharp = (len(faces) != 2 or not edge.smooth or edge.seam
                                     or not all(f.smooth for f in faces)
                                     or faces[0].material_index != faces[1].material_index
                                     or faces[0].normal.dot(faces[1].normal) < math.cos(math.radians(40)))
                            if sharp or length <= 1e-9:
                                protected.update(edge.verts)
                                offsets.append(None)
                                continue
                            # 양 끝의 접평면을 사용한 곡선 중점. 원본 방향과 얇은 구조를 보존한다.
                            offset = (b.normal * delta.dot(b.normal)
                                      - a.normal * delta.dot(a.normal)) / 8.0
                            if offset.length > length * 0.08:
                                offset = offset.normalized() * (length * 0.08)
                            offsets.append(offset)
                        protected_count = len(protected)
                        midpoints.balance()
                        split = bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1,
                                                          use_grid_fill=True, smooth=0.0)
                        curved = 0
                        # 세분화는 기존 정점 객체 참조를 무효화한다. 새 분할 정점만 사용하고
                        # 중복 위치는 경계 찢어짐 방지를 위해 그대로 둔다.
                        for vertex in split['geom_split']:
                            if not isinstance(vertex, bmesh.types.BMVert):
                                continue
                            matches = midpoints.find_range(vertex.co, max(1e-8, longest * 1e-6))
                            if len(matches) != 1:
                                continue
                            offset = offsets[matches[0][1]]
                            if offset is not None and offset.length > 1e-9:
                                vertex.co += offset
                                curved += 1
                        surface_measurements[obj.name] = {
                            'protectedOriginalVertices': protected_count,
                            'preservedOriginalVertices': original_count,
                            'curvedMidpoints': curved}
                        bm.normal_update()
                        bm.to_mesh(obj.data)
                        obj.data.update()
                    finally:
                        bm.free()
                    continue
                bpy.context.view_layer.objects.active = obj
                obj.select_set(True)
                mod = obj.modifiers.new('MareAnimalSurface', 'SUBSURF')
                mod.subdivision_type = 'CATMULL_CLARK'
                mod.levels = mod.render_levels = level
                # 스킨 변형 전에 기본 메시에서 수리한다.
                while obj.modifiers.find(mod.name) > 0:
                    if 'FINISHED' not in bpy.ops.object.modifier_move_up(modifier=mod.name):
                        raise ValueError('ANIMAL_QUALITY_MODIFIER_ORDER')
                if 'FINISHED' not in bpy.ops.object.modifier_apply(modifier=mod.name):
                    raise ValueError('ANIMAL_QUALITY_MODIFIER_FAILED')
            actual = sum(sum(max(1, len(p.vertices) - 2) for p in o.data.polygons) for o in meshes)
            if not 1000 <= actual <= 3000:
                raise ValueError('ANIMAL_QUALITY_BUDGET_INVALID')
            # 내보내기에서 스킨 가중치가 누락되거나 잘리는 모델은 보류한다.
            for obj in meshes:
                if any(m.type == 'ARMATURE' for m in obj.modifiers):
                    if not obj.vertex_groups:
                        raise ValueError('ANIMAL_QUALITY_WEIGHT_INVALID')
                    for vertex in obj.data.vertices:
                        weights = [g.weight for g in vertex.groups if g.weight > 1e-6]
                        if (not 1 <= len(weights) <= 4 or abs(sum(weights) - 1.0) > 0.02):
                            raise ValueError('ANIMAL_QUALITY_WEIGHT_INVALID')
            # 검수 장면에 원본 메시·리그가 함께 연결되어 있어 전체 장면 내보내기는
            # 관절과 애니메이션을 이중 발행한다. 렌더 완료한 검수 장면만 제거하고
            # 실제 원본 장면의 선택된 모델 및 상위 노드만 내보낸다.
            if bpy.context.scene == scene:
                raise ValueError('ANIMAL_QUALITY_EXPORT_SCOPE_INVALID')
            bpy.data.scenes.remove(scene)
            export_objects = set(meshes + arms)
            for obj in list(export_objects):
                parent = obj.parent
                while parent is not None:
                    export_objects.add(parent)
                    parent = parent.parent
            if any(o.type not in ('MESH', 'ARMATURE', 'EMPTY') or
                   o.name not in bpy.context.view_layer.objects for o in export_objects):
                raise ValueError('ANIMAL_QUALITY_EXPORT_SCOPE_INVALID')
            for obj in bpy.context.view_layer.objects:
                obj.select_set(obj in export_objects)
            for arm in arms:
                arm.data.pose_position = 'POSE'
            bpy.context.view_layer.update()
            if 'FINISHED' not in bpy.ops.export_scene.gltf(filepath=str(candidate), export_format='GLB',
                    use_selection=True, use_active_scene=True,
                    export_skins=True, export_animations=True, export_apply=False):
                raise ValueError('ANIMAL_QUALITY_EXPORT_FAILED')
            if not candidate.is_file() or not 0 < candidate.stat().st_size <= 5_000_000:
                raise ValueError('ANIMAL_QUALITY_EXPORT_SIZE')
            exported_bytes = candidate.read_bytes()
            exported_json_size = struct.unpack_from('<I', exported_bytes, 12)[0]
            exported_doc = json.loads(exported_bytes[20:20 + exported_json_size])
            if len(exported_doc.get('scenes', [])) != 1 or exported_doc.get('cameras'):
                raise ValueError('ANIMAL_QUALITY_EXPORT_SCOPE_INVALID')
            repair.update(created=True, reason='ANIMAL_QUALITY_CANDIDATE_EXPORTED',
                          method=('FEATURE_PRESERVING_TRIANGLE_GRID' if triangle_grid else
                                  'CATMULL_CLARK_BUDGETED_TWO_LEVELS' if any(level == 2 for _, level, _ in selected)
                                  else 'CATMULL_CLARK_BUDGETED_ONE_LEVEL'),
                          sourceSha256=result['sourcePreview']['sourceSha256'],
                          sha256=hashlib.sha256(candidate.read_bytes()).hexdigest(),
                          trianglesBefore=result['triangles'], trianglesAfter=actual,
                          modifiedMeshes=[o.name for o, _, _ in selected],
                          surfaceMeasurements=surface_measurements,
                          subdivisionLevels={o.name: level for o, level, _ in selected})
    except (OSError, RuntimeError, ValueError, TypeError, AttributeError, KeyError) as error:
        if candidate_safe and candidate.is_file():
            candidate.unlink()
        reason = str(error)
        repair['reason'] = reason if re.fullmatch(r'ANIMAL_QUALITY_[A-Z_]+', reason) else 'ANIMAL_QUALITY_CANDIDATE_FAILED'

if args.source_preview_dir:
    print("MARE_SOURCE_PREVIEW_STAGE OUTPUT", flush=True)
with open(args.output, 'w', encoding='utf8') as f:
    json.dump(result, f, ensure_ascii=False, indent=1)
print('VIBE_MESH_AUDIT_MEASURED', len(rows))

#!/usr/bin/env python3
# 파일명: tools/devloop/assets_wanted.py
# 임포트
import csv
import hashlib
import io
import math
import tarfile
import zipfile
import json
import os
import re
import struct
import subprocess
import sys
import tempfile

# 메인: 기존 부족 자산 장부 생성 책임 보존
root = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "roblox-games/mare-essentia"
verify_goods = "--verify-goods" in sys.argv
here = os.path.dirname(os.path.abspath(__file__))
seed_path = os.path.join(root, "assets-wanted.seed.json")
seed = []
if os.path.isfile(seed_path):
    with open(seed_path, encoding="utf-8") as f:
        seed = json.load(f)
# [자동 배치 빈자리] auto_placement_status.py 가 매번 고른 '오늘 만들 것'을 같은 장부 형식으로 합친다.
auto_path = os.path.join(root, "assets-wanted.auto.json")
if os.path.isfile(auto_path):
    with open(auto_path, encoding="utf-8") as f:
        seed = seed + [x for x in json.load(f) if isinstance(x, dict)]
# 게임별 기존 검사기를 호출한다. 정적 참조 결과는 실제 화면 배치 증거가 아니다.
check_path = os.path.join(root, "tools", "devloop", "asset_check.py")
check = subprocess.run([sys.executable, check_path, root],
                       capture_output=True, text=True)
missing = sorted(set(re.findall(r"^\s+(\S+): (\w+/[\w\-\.]+)$", check.stdout, re.M)))
counts = re.search(r"사용 (\d+)종 / 등록 (\d+)종 / 미사용 (\d+)종", check.stdout)
registry_audit = {
    "state": ("STATIC_SCAN_OK" if counts and check.returncode == 0 and not missing
              else "MISSING_REFERENCES" if counts and check.returncode == 1 and missing
              else "SCAN_ERROR"),
    "scope": "STATIC_LITERAL_REFERENCES_ONLY",
    "nativeRuntimeVerified": False,
}
# 기존 검사기의 추가 증거만 읽는다. 동적 후보를 실제 배치 성공으로 간주하지 않는다.
evidence_line = next((line.split("=", 1)[1] for line in check.stdout.splitlines()
                      if line.startswith("MARE_ASSET_REFERENCE_EVIDENCE=")), None)
if counts and evidence_line:
    try:
        evidence = json.loads(evidence_line)
        total = sum(evidence[name] for name in ("literalOrPlacementReferenceCount",
                                               "dynamicPrefixCandidateCount", "unresolvedReferenceCount"))
        if evidence["scope"] != "STATIC_REFERENCE_CANDIDATES_NOT_RUNTIME_PLACEMENT" or total != int(counts[2]):
            raise ValueError("reference evidence count mismatch")
        registry_audit["bindingQueue"] = evidence.pop("bindingQueue", {"state": "UNAVAILABLE"})
        registry_audit["referenceEvidence"] = evidence
    except (ValueError, TypeError, KeyError):
        registry_audit["referenceEvidence"] = None
if registry_audit["state"] == "SCAN_ERROR":
    print("MARE_ASSET_REFERENCE_SCAN_ERROR", check.returncode, file=sys.stderr)
    counts = None
inbox = os.path.join(root, "assets", "inbox")
pending = sorted(os.path.join(d, f) for d, _, files in os.walk(inbox)
                 for f in files if not f.endswith((".md", ".license.json"))) if os.path.isdir(inbox) else []

# 유틸: 원본의 형식·크기만 확인한다. 실제 64px 시각 가독성이나 Studio 렌더를 통과했다고 주장하지 않는다.
def read_json(file):
    with open(file, encoding="utf-8") as handle:
        return json.load(handle)


def png_dimensions(file):
    with open(file, "rb") as f:
        data = f.read(33)
    if (len(data) != 33 or data[:8] != b"\x89PNG\r\n\x1a\n"
            or data[12:16] != b"IHDR" or struct.unpack(">I", data[8:12])[0] != 13):
        return None
    width, height = struct.unpack(">II", data[16:24])
    return [width, height] if 64 <= width <= 2048 and 64 <= height <= 2048 else None


# 메인: 새 그림을 만들지 않고 승인된 교역품 이미지만 기존 등록기와 대조한다.
def trade_goods_practice():
    goal = next((row for row in seed if row.get("id") == "trade-goods-icons-missing"), {})
    goods, excluded = goal.get("goods", []), goal.get("blockedGoods", [])
    if not goods:
        return None, [], None
    if (len(goods) != len(set(goods)) or set(goods) & set(excluded) or
            any(not re.fullmatch("[a-z][a-z0-9_]*", name) for name in goods + excluded)):
        raise RuntimeError("TRADE_GOODS_TARGETS_INVALID")
    policy = read_json("company-learning/platform-release-roadmap.json")
    safety = policy["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]
    if safety.get("enabled") is not True or safety.get("autonomousVibeReview", {}).get("enabled") is not True:
        raise RuntimeError("TRADE_GOODS_SAFETY_NOT_ENABLED")
    forbidden_paths = set()
    forbidden_hashes = set()
    forbidden_ids = set()
    for row in safety["blockedAssets"]:
        forbidden_paths.update(row.get("sourcePaths") or [])
        forbidden_hashes.update(row.get("sha256") or [])
        forbidden_ids.update(str(v) for v in row.get("assetIds") or [])
    approved = read_json(os.path.join(root, "assets", "APPROVED_IMAGES.json"))["approved"]
    registered = read_json(os.path.join(root, "assets-registered.json"))["assets"]
    ports = os.path.join(root, "src", "ReplicatedStorage", "Shared", "Ports.luau")
    with open(ports, encoding="utf-8") as f:
        text = f.read()
    # [교역품 범위] Ports.luau에는 항구·국가도 동일한 id 패턴이 있어 Goods 섹션만 분리한다.
    parts = text.split("local Goods:", 1)
    if len(parts) != 2 or "\nlocal Ports:" not in parts[1]:
        raise RuntimeError("TRADE_GOODS_SOURCE_SECTION_UNVERIFIED")
    goods_source = parts[1].split("\nlocal Ports:", 1)[0]
    game_goods = set(re.findall(r'^\s*([a-z][a-z0-9_]*)\s*=\s*\{\s*id\s*=\s*"\1"',
                            goods_source, re.M))
    rows, errors = [], []
    for good in goods + excluded:
        key = "Goods/" + good
        file = os.path.join(root, "assets", "goods", good + ".png")
        original_sha = None
        dimensions = None
        if os.path.isfile(file):
            with open(file, "rb") as f:
                original_sha = hashlib.file_digest(f, "sha256").hexdigest()
            dimensions = png_dimensions(file)
        row = registered.get(key) or {}
        id = str(row.get("assetId") or "")
        approved_source = original_sha is not None and approved.get(key) == original_sha
        prohibited = (good in excluded or file in forbidden_paths or original_sha in forbidden_hashes
                      or bool(id and id in forbidden_ids))
        in_game = good in game_goods
        if prohibited:
            state = "BLOCKED_BY_POLICY"
            if id and good in excluded:
                errors.append(key + ":PROHIBITED_GOOD_REGISTERED")
        elif not in_game:
            state = "NOT_IN_GAME"
            errors.append(key + ":NOT_IN_GAME")
        elif original_sha is None:
            state = "MISSING_SOURCE"
        elif dimensions is None:
            state = "INVALID_PNG_OR_SIZE"
            errors.append(key + ":INVALID_PNG_OR_SIZE")
        elif not approved_source:
            state = "UNAPPROVED_SOURCE"
            if id:
                errors.append(key + ":REGISTERED_SOURCE_APPROVAL_MISMATCH")
        elif id:
            if (not re.fullmatch("[1-9][0-9]*", id) or row.get("source") != file
                    or row.get("license") not in ("CC0-1.0", "PROJECT_ORIGINAL_ART")):
                state = "REGISTERED_METADATA_MISMATCH"
                errors.append(key + ":REGISTERED_METADATA_MISMATCH")
            else:
                state = "REGISTERED_RIGHTS_CONFIRMED" if row.get("usePermissionGranted") is True else "PERMISSION_PENDING"
        else:
            state = "READY_TO_REGISTER"
        rows.append({
            "id": good, "state": state,
            "assetId": id if state == "REGISTERED_RIGHTS_CONFIRMED" else None,
            "sourceSha256": original_sha if approved_source and not prohibited else None,
            "dimensions": dimensions if not prohibited else None,
            "sourceFingerprintRecorded": bool(original_sha and row.get("sourceSha256") == original_sha),
            "approved": bool(approved_source and not prohibited),
            "nativeStudioDisplayVerified": False,
            "gamePublishedFromPractice": False,
        })
    stats = {
        "targetCount": len(goods), "excludedCount": len(excluded),
        "registeredWithRights": sum(r["state"] == "REGISTERED_RIGHTS_CONFIRMED" for r in rows),
        "readyToRegister": sum(r["state"] == "READY_TO_REGISTER" for r in rows),
        "permissionPending": sum(r["state"] == "PERMISSION_PENDING" for r in rows),
        "blocked": sum(r["state"] == "BLOCKED_BY_POLICY" for r in rows),
        "invalid": len(errors),
    }
    # [교역품 3D 실물 연습] 기존 게임 상품 전체를 기존 모델·권한·원본 GLB와 비교한다.
    # 외형이 같은 상품에만 직접 연결한다. 미완성은 후보/부족으로 두고 게시나 QA PASS로 승격하지 않는다.
    # 실제 3D 항구 진열의 정본은 PortScene.GOOD_MESH이다. UI의 원화 우선 선택과 분리한다.
    shared = os.path.join(root, "src", "ReplicatedStorage", "Shared")
    with open(os.path.join(shared, "PortScene.luau"), encoding="utf-8") as f:
        scene = f.read()
    with open(os.path.join(shared, "AssetIds.luau"), encoding="utf-8") as f:
        asset_ids = f.read()
    mapping_match = re.search(r'local GOOD_MESH = \{(.*?)\n\}', scene, re.S)
    if (not mapping_match or 'setmetatable(GOOD_MESH, { __index = function(_, good)' not in scene
            or 'AssetIds["Cargo/" .. good]' not in scene or 'return { "Cargo", good }' not in scene
            or 'local mesh = GOOD_MESH[good]' not in scene
            or 'importedModel(siteParent, mesh[1], mesh[2]' not in scene):
        raise RuntimeError("TRADE_GOODS_3D_EXISTING_BINDING_MISSING")
    pairs = re.findall(r'\b([a-z][a-z0-9_]*)\s*=\s*\{\s*"Cargo",\s*"([a-z][a-z0-9_-]*)"',
                       mapping_match.group(1))
    source_mappings = dict(pairs)
    if not pairs or len(source_mappings) != len(pairs):
        raise RuntimeError("TRADE_GOODS_3D_DUPLICATE_MAPPING")
    bound_cargo = dict(re.findall(r'\["Cargo/([a-z][a-z0-9_-]*)"\]\s*=\s*([1-9][0-9]*)',
                                  asset_ids))
    # [보호] 기존 승인된 원료 아이콘 및 제한 표현은 3D 모델 자동 교체에서 제외한다.
    visual_restricted = set(excluded) | {"wine", "rum"}
    three_d = []
    for good in sorted(game_goods):
        model_name = source_mappings.get(good, good if good in bound_cargo else None)
        key = "Cargo/" + model_name if model_name else None
        asset = registered.get(key) if key else None
        good_image = registered.get("Goods/" + good)
        source = asset.get("source", "") if isinstance(asset, dict) else ""
        source_path = os.path.normpath(source) if isinstance(source, str) else ""
        expected_prefix = os.path.normpath(os.path.join(root, "assets", "cargo")) + os.sep
        verified_source = (bool(source_path) and source_path.startswith(expected_prefix)
                           and os.path.isfile(source_path) and source_path.endswith(".glb"))
        source_hash = None
        glb_valid = False
        if verified_source:
            with open(source_path, "rb") as f:
                header = f.read(12)
                source_hash = hashlib.sha256(header + f.read()).hexdigest()
            glb_valid = (len(header) == 12 and header[:4] == b"glTF"
                         and struct.unpack("<I", header[4:8])[0] == 2)
        registry_valid = (bool(asset) and bool(re.fullmatch(r"[1-9][0-9]*", str(asset.get("assetId") or "")))
                          and bound_cargo.get(model_name) == str(asset.get("assetId") or "")
                          and asset.get("assetType") == "Model"
                          and asset.get("license") in ("CC0-1.0", "PROJECT_ORIGINAL_ART")
                          and (asset.get("license") != "PROJECT_ORIGINAL_ART"
                               or asset.get("sourceSha256") == source_hash)
                          and asset.get("usePermissionGranted") is True)
        goods_rights = (bool(good_image) and good_image.get("assetType") == "Image"
                        and good_image.get("usePermissionGranted") is True)
        if good in visual_restricted:
            state = "VISUAL_POLICY_RESTRICTED"
        elif not model_name:
            state = "MISSING_EXACT_MODEL"
        elif not registry_valid or not verified_source or not glb_valid or not goods_rights:
            state = "MODEL_OR_RIGHTS_UNVERIFIED"
            errors.append("Cargo/" + model_name + ":3D_SOURCE_OR_RIGHTS_UNVERIFIED")
        else:
            state = "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING"
        three_d.append({
            "id": good, "state": state, "cargoAsset": model_name if state == "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING" else None,
            "assetId": str(asset["assetId"]) if state == "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING" else None,
            "source": source if state == "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING" else None,
            "sourceSha256": source_hash if state == "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING" else None,
            "license": asset.get("license") if state == "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING" else None,
            "nativeRuntimeVerified": False, "visualQualityPass": False,
        })
    counts_3d = {
        "targetCount": len(game_goods), "visualRestricted": sum(x["state"] == "VISUAL_POLICY_RESTRICTED" for x in three_d),
        "registeredSourceChecked": sum(x["state"] == "REGISTERED_SOURCE_CHECKED_RUNTIME_PENDING" for x in three_d),
        "missingExactModel": sum(x["state"] == "MISSING_EXACT_MODEL" for x in three_d),
        "unverified": sum(x["state"] == "MODEL_OR_RIGHTS_UNVERIFIED" for x in three_d),
        "runtimeVerified": 0,
    }
    three_d_audit = {
        "authority": "EXISTING_MARE_ASSET_PIPELINE_PRACTICE_ONLY",
        "method": "EXACT_GOOD_ROLE_REGISTERED_CC0_OR_PROJECT_ORIGINAL_GLB_SOURCE_HASH_UNIVERSE_RIGHTS",
        "autoUpdateTrigger": "EXISTING_ASSET_REGISTER_WORKFLOW_ON_APPROVED_SOURCE_CHANGE",
        "nativeRuntimeVerified": False, "automaticRuntimePromotionAllowed": False,
        "noUnconditionalSelfRequeue": True, "noNewPipeline": True,
        "stats": counts_3d, "goods": three_d,
    }
    return {
        "authority": "EXISTING_MARE_ASSET_PIPELINE_PRACTICE_ONLY",
        "method": "PNG_HEADER_MIN_64PX_APPROVAL_SHA256_LICENSE_REGISTERED_RIGHTS",
        "visualLegibilityMeasured": False, "nativeRuntimeVerified": False,
        "runtimePromotionAllowed": False, "stats": stats, "goods": rows,
    }, errors, three_d_audit



# [원본 내부 검사] 압축을 디스크에 풀지 않고 제한된 멤버만 읽는다.
def inspect_animal_archive(data, filename, target):
    model_extensions = {".glb", ".gltf", ".fbx", ".blend", ".obj"}
    max_member = 5_000_000
    max_total = 30_000_000
    candidates = []
    def safe_name(name):
        parts = name.replace("\\", "/").split("/")
        return (not name.startswith(("/", "\\")) and not re.match(r"^[A-Za-z]:", name)
                and "\\" not in name and all(p not in ("..", "") for p in parts))
    def member(name, size, read):
        if not safe_name(name) or not 0 <= size <= max_member:
            raise ValueError("SOURCE_ARCHIVE_UNSAFE_MEMBER")
        ext = os.path.splitext(name)[1].lower()
        stem = os.path.splitext(os.path.basename(name))[0].lower().replace("-", "_").replace(" ", "_")
        # 파일명은 검수 후보 선별에만 사용하고 종 일치나 시각 승인 증거로 사용하지 않는다.
        if ext not in model_extensions or stem not in (target, target + "_model", target + "_animated"):
            return
        body = read()
        if len(body) != size or not body:
            raise ValueError("SOURCE_ARCHIVE_MEMBER_LENGTH")
        if ext == ".glb":
            if (len(body) < 20 or body[:4] != b"glTF"
                    or struct.unpack("<II", body[4:12]) != (2, len(body))
                    or body[16:20] != b"JSON"
                    or not 0 < struct.unpack("<I", body[12:16])[0] <= len(body)-20):
                raise ValueError("SOURCE_ARCHIVE_INVALID_GLB")
        elif ext == ".blend" and not (body.startswith(b"BLENDER") or body.startswith(b"\x1f\x8b") or body.startswith(b"\x28\xb5\x2f\xfd")):
            raise ValueError("SOURCE_ARCHIVE_INVALID_BLEND")
        elif ext == ".gltf":
            doc = json.loads(body)
            if doc.get("asset", {}).get("version") != "2.0":
                raise ValueError("SOURCE_ARCHIVE_INVALID_GLTF")
        candidates.append({"member": name, "format": ext[1:].upper(),
                           "bytes": len(body), "sha256": hashlib.sha256(body).hexdigest()})
    if filename.endswith(".zip"):
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            items = archive.infolist()
            if len(items) > 512 or sum(i.file_size for i in items) > max_total:
                raise ValueError("SOURCE_ARCHIVE_EXPANSION_LIMIT")
            for info in items:
                mode = (info.external_attr >> 16) & 0o170000
                if mode not in (0, 0o100000, 0o040000) or info.flag_bits & 1:
                    raise ValueError("SOURCE_ARCHIVE_UNSAFE_MEMBER")
                if info.is_dir():
                    if not safe_name(info.filename.rstrip("/")):
                        raise ValueError("SOURCE_ARCHIVE_UNSAFE_MEMBER")
                    continue
                member(info.filename, info.file_size, lambda i=info: archive.read(i))
    else:
        with tarfile.open(fileobj=io.BytesIO(data), mode="r|gz") as archive:
            total = count = 0
            for info in archive:
                count += 1
                total += info.size
                if count > 512 or total > max_total:
                    raise ValueError("SOURCE_ARCHIVE_EXPANSION_LIMIT")
                if not safe_name(info.name.rstrip("/")) or not (info.isdir() or info.isfile()):
                    raise ValueError("SOURCE_ARCHIVE_UNSAFE_MEMBER")
                if info.isfile():
                    member(info.name, info.size, lambda i=info: archive.extractfile(i).read(max_member + 1))
    return sorted(candidates, key=lambda row: row["member"])


# [보관 GLB 원본 품질] 실제 위치 및 인덱스 데이터, 모바일 삼각면·관절 예산을 대조한다.
# 시각 검수·종 판정·로블록스 권한은 이 기하 검사와 별개다.
def inspect_held_animal_glb(data):
    if (len(data) < 28 or data[:4] != b"glTF"
            or struct.unpack_from("<II", data, 4) != (2, len(data))
            or data[16:20] != b"JSON"):
        raise ValueError("GLB_HEADER")
    end = 20 + struct.unpack_from("<I", data, 12)[0]
    if end < 24 or end + 8 > len(data) or data[end+4:end+8] != b"BIN\x00":
        raise ValueError("GLB_CHUNKS")
    if end + 8 + struct.unpack_from("<I", data, end)[0] != len(data):
        raise ValueError("GLB_BINARY_LENGTH")
    model = json.loads(data[20:end])
    binary = memoryview(data)[end+8:]
    buffers = model.get("buffers", [])
    if (model.get("asset", {}).get("version") != "2.0" or len(buffers) != 1
            or buffers[0].get("uri") or not 0 < buffers[0]["byteLength"] <= len(binary)
            or any(image.get("uri") for image in model.get("images", []))):
        raise ValueError("GLB_EXTERNAL_OR_INVALID_BUFFER")

    def accessor(index, allowed_types, shape):
        if type(index) is not int or not 0 <= index < len(model["accessors"]):
            raise ValueError("GLB_ACCESSOR_INDEX")
        a = model["accessors"][index]
        view_index = a["bufferView"]
        if type(view_index) is not int or not 0 <= view_index < len(model["bufferViews"]):
            raise ValueError("GLB_BUFFER_VIEW_INDEX")
        v = model["bufferViews"][view_index]
        typ = a["componentType"]
        count = a["count"]
        if (a.get("sparse") is not None or typ not in allowed_types or a["type"] != shape
                or type(count) is not int or not 0 < count <= 100000 or v.get("buffer") != 0):
            raise ValueError("GLB_UNSUPPORTED_ACCESSOR")
        fmt, component = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}[typ]
        components = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[shape]
        width = component * components
        stride = v.get("byteStride", width)
        offset = a.get("byteOffset", 0)
        start = v.get("byteOffset", 0)
        length = v["byteLength"]
        if (any(type(x) is not int for x in (start, length, stride, offset))
                or min(start, offset) < 0 or length <= 0 or stride < width
                or start + length > buffers[0]["byteLength"]
                or offset + (count-1)*stride + width > length):
            raise ValueError("GLB_ACCESSOR_RANGE")
        return count, (struct.unpack_from("<" + fmt*components,
                                           binary, start+offset+i*stride) for i in range(count))

    triangles = inspected_vertices = 0
    minimum = [math.inf]*3
    maximum = [-math.inf]*3
    for mesh in model["meshes"]:
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                raise ValueError("GLB_NON_TRIANGLE")
            vertices, positions = accessor(primitive["attributes"]["POSITION"], {5126}, "VEC3")
            inspected_vertices += vertices
            if inspected_vertices > 1_000_000:
                raise ValueError("GLB_GEOMETRY_INSPECTION_LIMIT")
            for pos in positions:
                if not all(math.isfinite(x) for x in pos):
                    raise ValueError("GLB_NONFINITE_POSITION")
                for axis, x in enumerate(pos):
                    minimum[axis] = min(minimum[axis], x)
                    maximum[axis] = max(maximum[axis], x)
            if "indices" in primitive:
                count, indices = accessor(primitive["indices"], {5121, 5123, 5125}, "SCALAR")
                if any(i[0] >= vertices for i in indices):
                    raise ValueError("GLB_INDEX_RANGE")
            else:
                count = vertices
            if count % 3:
                raise ValueError("GLB_TRIANGLE_LAYOUT")
            triangles += count//3
            if triangles > 1_000_000:
                raise ValueError("GLB_GEOMETRY_INSPECTION_LIMIT")
    if triangles <= 0 or any(not math.isfinite(x) for x in minimum+maximum) or not any(b>a for a,b in zip(minimum,maximum)):
        raise ValueError("GLB_EMPTY_GEOMETRY")
    skins = model.get("skins", [])
    joint_count = len({joint for skin in skins for joint in skin["joints"]})
    if any(type(joint) is not int or not 0 <= joint < len(model.get("nodes", []))
           for skin in skins for joint in skin["joints"]):
        raise ValueError("GLB_INVALID_JOINT")
    # 실제 스킨 인덱스와 가중치를 검사한다. 정적 메시 및 승인 상태는 변경하지 않는다.
    checked_bindings = set()
    skin_vertices = 0
    for node in model.get("nodes", []):
        if "skin" not in node:
            continue
        skin_index, mesh_index = node["skin"], node.get("mesh")
        if (type(skin_index) is not int or not 0 <= skin_index < len(skins)
                or type(mesh_index) is not int or not 0 <= mesh_index < len(model["meshes"])):
            raise ValueError("GLB_SKIN_BINDING")
        if (mesh_index, skin_index) in checked_bindings:
            continue
        checked_bindings.add((mesh_index, skin_index))
        joints = skins[skin_index]["joints"]
        if not joints or len(set(joints)) != len(joints):
            raise ValueError("GLB_SKIN_JOINTS")
        for primitive in model["meshes"][mesh_index]["primitives"]:
            attrs = primitive["attributes"]
            joint_sets = {key[7:] for key in attrs if key.startswith("JOINTS_")}
            weight_sets = {key[8:] for key in attrs if key.startswith("WEIGHTS_")}
            if ("0" not in joint_sets or joint_sets != weight_sets
                    or len(joint_sets) > 4 or any(not re.fullmatch(r"[0-3]", key) for key in joint_sets)):
                raise ValueError("GLB_SKIN_ATTRIBUTES")
            count = model["accessors"][attrs["POSITION"]]["count"]
            skin_vertices += count * len(joint_sets)
            if skin_vertices > 1_000_000:
                raise ValueError("GLB_SKIN_INSPECTION_LIMIT")
            streams = []
            for key in sorted(joint_sets):
                ji, wi = attrs["JOINTS_" + key], attrs["WEIGHTS_" + key]
                jc, indices = accessor(ji, {5121, 5123}, "VEC4")
                wc, weights = accessor(wi, {5121, 5123, 5126}, "VEC4")
                ja, wa = model["accessors"][ji], model["accessors"][wi]
                typ = wa["componentType"]
                if (jc != count or wc != count or ja.get("normalized", False)
                        or bool(wa.get("normalized", False)) != (typ != 5126)):
                    raise ValueError("GLB_SKIN_ACCESSOR_LAYOUT")
                streams.append((indices, weights, {5121: 255, 5123: 65535, 5126: 1}[typ]))
            for _ in range(count):
                total = 0.0
                for indices, weights, divisor in streams:
                    row_j, row_w = next(indices), next(weights)
                    if any(index >= len(joints) for index in row_j):
                        raise ValueError("GLB_SKIN_JOINT_INDEX")
                    if any(not math.isfinite(w) or not 0 <= w <= divisor for w in row_w):
                        raise ValueError("GLB_SKIN_WEIGHT_VALUE")
                    total += sum(row_w) / divisor
                if abs(total - 1.0) > 0.01:
                    raise ValueError("GLB_SKIN_WEIGHT_SUM")

    animations = model.get("animations", [])
    for clip in animations:
        channels = clip.get("channels", [])
        samplers = clip.get("samplers", [])
        if not channels or not samplers:
            raise ValueError("GLB_EMPTY_ANIMATION")
        for channel in channels:
            target = channel.get("target", {})
            index, node = channel.get("sampler"), target.get("node")
            if (type(index) is not int or not 0 <= index < len(samplers)
                    or type(node) is not int or not 0 <= node < len(model.get("nodes", []))):
                raise ValueError("GLB_ANIMATION_CHANNEL")
        for sampler in samplers:
            if any(type(sampler.get(key)) is not int or not 0 <= sampler[key] < len(model["accessors"])
                   for key in ("input", "output")):
                raise ValueError("GLB_ANIMATION_SAMPLER")
    return {"triangles": triangles, "jointCount": joint_count,
            "animationCount": len(animations),
            "mobileGeometryWithinBudget": 1000 <= triangles <= 3000 and joint_count <= 50,
            "speciesVerified": False, "visualQualityApproved": False}


# [동물 원본 충원] 회사에 이미 확보된 CC0 원본부터 가져온다. 복제 저장하지 않고
# 기존 부족 장부에 실제 원본 경로·해시·검수 대기 상태를 기록한다.
# [원본 복구] 메인에 남아 있는 출처·라이선스·정확한 원본 해시가 모두 맞는 경우만
# 고정 공개 GitHub 원본을 재확보한다. 리다이렉트/인증/임의 외부 호스트/새로운 승인 금지.
def restore_pinned_animal_glb(proof, source):
    import http.client
    pinned = re.fullmatch(
        r"https://(?:raw\.githubusercontent\.com/([\w.-]+)/([\w.-]+)/|"
        r"github\.com/([\w.-]+)/([\w.-]+)/blob/)([a-f0-9]{40})/([\w./%()-]+\.glb)",
        str(proof.get("source", "")))
    if not pinned or os.path.lexists(source):
        raise ValueError("HELD_SOURCE_RESTORE_NOT_PINNED_OR_EXISTS")
    owner, repo = (pinned[1], pinned[2]) if pinned[1] else (pinned[3], pinned[4])
    if any(part in ("", ".", "..") for part in pinned[6].split("/")) or "%" in pinned[6]:
        raise ValueError("HELD_SOURCE_RESTORE_PATH")
    size = proof["bytes"]
    if (proof.get("license") != "CC0-1.0" or proof.get("commercialUseAllowed") is not True
            or type(size) is not int or not 0 < size <= 5_000_000
            or not re.fullmatch(r"[a-f0-9]{64}", str(proof.get("sourceSha256", "")))
            or proof.get("originalSha256") != proof["sourceSha256"]
            or not re.fullmatch(r"[a-f0-9]{40}", str(proof.get("pinnedBlobSha", "")))):
        raise ValueError("HELD_SOURCE_RESTORE_PROVENANCE")
    conn = http.client.HTTPSConnection("raw.githubusercontent.com", timeout=25)
    try:
        conn.request("GET", "/" + "/".join((owner, repo, pinned[5], pinned[6])),
                     headers={"Accept-Encoding": "identity", "User-Agent": "Mare-CC0-source-recovery"})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError("HELD_SOURCE_RESTORE_HTTP")
        data = response.read(size + 1)
    except http.client.HTTPException as error:
        raise ValueError("HELD_SOURCE_RESTORE_HTTP") from error
    finally:
        conn.close()
    if (len(data) != size or hashlib.sha256(data).hexdigest() != proof["sourceSha256"]
            or hashlib.sha1(("blob %d\0" % size).encode() + data).hexdigest() != proof["pinnedBlobSha"]):
        raise ValueError("HELD_SOURCE_RESTORE_HASH")
    geometry = inspect_held_animal_glb(data)
    if proof.get("triangles") != geometry["triangles"]:
        raise ValueError("HELD_SOURCE_RESTORE_GEOMETRY")
    # x 모드: 기존 파일 또는 동시 복구 결과를 덮지 않는다.
    with open(source, "xb") as handle:
        handle.write(data)
    return data


# [제작자 공개 무료 목록] 고정 호스트의 공개 CC0 목록과 실제 원본만 읽는다.
# 원본 외부 버전은 고정되지 않았으므로 관찰 후보로만 보관하고 등록 승인은 생성하지 않는다.
def read_gobkit_free(path, limit, scene=False):
    import http.client
    pack = r"[A-Za-z0-9_-]+" if scene else r"(?:animal[A-Za-z0-9]*|birds[A-Za-z0-9]*)"
    if path != "/api/free" and not re.fullmatch(r"/freebies/" + pack + r"/[A-Za-z0-9_-]+\.glb", path):
        raise ValueError("PUBLISHER_SOURCE_PATH")
    conn = http.client.HTTPSConnection("gobkit.com", timeout=25)
    try:
        conn.request("GET", path, headers={"Accept-Encoding": "identity", "User-Agent": "Mare-CC0-source-discovery"})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError("PUBLISHER_SOURCE_HTTP")
        data = response.read(limit+1)
    except http.client.HTTPException as error:
        raise ValueError("PUBLISHER_SOURCE_HTTP") from error
    finally:
        conn.close()
    if not 0 < len(data) <= limit:
        raise ValueError("PUBLISHER_SOURCE_SIZE")
    return data


def gobkit_animal_sources(manifest, targets, scene=False, excluded_urls=()):
    if manifest.get("schemaVersion") != 2 or not isinstance(manifest.get("packs"), list):
        raise ValueError("PUBLISHER_MANIFEST_SCHEMA")
    listed = set(manifest.get("glbs", [])) - set(excluded_urls)
    selected = {}
    pack_path = r"[A-Za-z0-9_-]+" if scene else r"(?:animal[A-Za-z0-9]*|birds[A-Za-z0-9]*)"
    target_names = {}
    for target in sorted(targets):
        key = target.replace("-", "_") if scene else target.replace("_", "").replace("-", "")
        target_names.setdefault(key, []).append(target)
    for pack in manifest["packs"]:
        for model in pack.get("models", []):
            name = model.get("name", "")
            url = model.get("url", "")
            license_text = model.get("license", "")
            if (not isinstance(name,str) or not re.fullmatch(r"[A-Za-z0-9 _-]{1,80}",name)
                    or not isinstance(url,str)
                    or not re.fullmatch(r"https://gobkit\.com/freebies/" + pack_path + r"/[A-Za-z0-9_-]+\.glb",url)
                    or url not in listed or model.get("format") != "glb"
                    or license_text != "CC0 1.0 (public domain) — free for any use, commercial or personal, no attribution required."):
                continue
            normalized = (re.sub(r"[ -]+", "_", name.lower()) if scene
                          else re.sub(r"[^a-z0-9]", "", name.lower()))
            # 여러 자산 키로 해석되는 제작자 이름은 후보로 고르지 않는다.
            matches = target_names.get(normalized, [])
            if len(matches) != 1:
                continue
            target = matches[0]
            entry = {"name":name,"url":url,"license":license_text}
            if target not in selected or url < selected[target]["url"]:
                selected[target] = entry
    return selected


def resident_refinement_handoff(root, policy, pending, active_ids):
    """Describe existing private wardrobe receipts; never authorize or enqueue anything."""
    block_rig_key = "People/official_hip_to_be_square_hiptobesquare_211e9bb3"
    origin = os.path.join(root, "assets", "inbox-hold", "People", "resident-trial-review.json")
    trial = (policy.get("assetProductionParallelContract", {}).get("companyGraphicsLibrary24h", {})
             .get("promotionRules", {}).get("refinedModelPrivateRegistration", {}))
    scope = trial.get("residentOriginalTrial", {})
    result = {"kind": "READ_ONLY_STATUS", "activeR15RigTarget": block_rig_key,
              "targetJointCount": 52, "nativeFitVerified": False, "state": "NO_EXISTING_SCOPE", "assets": []}
    if (trial.get("automaticPrivateCandidateRegistrationAllowed") is not True or scope.get("authorized") is not True
            or scope.get("gameId") != "mare-essentia" or scope.get("registrationPurpose") != "UNBOUND_PLATFORM_VALIDATION_ONLY"):
        return result
    result["state"] = "EXISTING_PRIVATE_SCOPE"
    try:
        receipt = read_json(origin) if os.path.isfile(origin) and not os.path.islink(origin) else {}
        ready = (receipt.get("scope") == "LOCAL_SOURCE_RENDER_ONLY" and receipt.get("nativeRuntimeVerified") is False
                 and all(type(receipt.get(k)) is int and receipt[k] > 0 for k in ("sourceRun", "sourcePr", "artifactId"))
                 and re.fullmatch(r"[0-9a-f]{40}", str(receipt.get("sourceHead", ""))))
        candidates = {row["name"]: row for row in receipt.get("candidates", [])} if ready else {}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        candidates = {}
    hex64 = lambda x: isinstance(x, str) and re.fullmatch(r"[0-9a-f]{64}", x) is not None
    for key in sorted(set(scope.get("allowedAssetKeys", []))):
        if not re.fullmatch(r"People/(?:outfit_|hair_|acc_)[a-z0-9_]+", key):
            continue
        row = pending.get(key, {})
        candidate = candidates.get(key.split("/", 1)[1], {})
        proof = all(hex64(candidate.get(k)) for k in ("sha256", "qualitySha256", "licenseSha256", "sheetSha256"))
        same = proof and row.get("assetType") == "Model" and all(row.get(k) == candidate.get(v)
                  for k, v in (("sourceSha256", "sha256"), ("qualityReportSha256", "qualitySha256"), ("sheetSha256", "sheetSha256")))
        ident = str(row.get("assetId") or "")
        id_with_rights = bool(same and row.get("usePermissionGranted") is True and re.fullmatch(r"[1-9][0-9]*", ident))
        if id_with_rights and row.get("activeBinding") is False and row.get("registrationStatus") == "REGISTERED_PRIVATE_RUNTIME_QA_PENDING":
            if active_ids.get(key) == ident:
                state = "BOUND_REFERENCE_REVIEW_REQUIRED"
            else:
                state = "REGISTERED_PRIVATE_NO_DUPLICATE"
            next_action = "EXISTING_STUDIO_R15_FIT_AND_MOBILE_QA"
        elif same and row.get("registrationStatus") in ("UPLOAD_REQUEST_RESERVED", "UPLOAD_OPERATION_PENDING",
                                                        "ASSET_ID_ISSUED_PERMISSION_PENDING"):
            state = "IN_FLIGHT_REUSE_OPERATION"
            next_action = "EXISTING_REGISTRAR_RECONCILE"
        elif proof:
            state = "LOCAL_REVIEW_RECEIPT_ONLY"
            next_action = "EXISTING_REGISTRAR_VERIFY_SOURCE_AND_REVIEW"
        else:
            state = "NO_MATCHING_TRUSTED_REVIEW_RECEIPT"
            next_action = "COLLECT_REAL_BEFORE_AFTER_EVIDENCE"
        result["assets"].append({"assetKey": key, "state": state, "nextAction": next_action,
                                 "matchingLocalReviewReceipt": bool(proof), "idAndPermissionReceipt": id_with_rights,
                                 "assetId": ident if id_with_rights else None,
                                 "sourceSha256": row.get("sourceSha256") if same else None,
                                 "activeBindingVerified": False, "nativeFitVerified": False})
    return result


# [항구·전투 원본] 제작 지시서의 정확한 자산 키만 확보 대상으로 사용한다.
def scene_source_targets(registry, progress=None, battle_progress=None):
    docs = os.path.join(root, "docs")
    ports_dir = os.path.join(docs, "ports")
    with open(os.path.join(ports_dir, "README.md"), encoding="utf-8") as handle:
        ports = sorted(set(re.findall(r"^\| \[[^\n]+?\]\(([a-z0-9_]+)\.md\)", handle.read(), re.M)))
    targets = {}
    port_assets = {port: {} for port in ports}
    for port in ports:
        with open(os.path.join(ports_dir, port + ".md"), encoding="utf-8") as handle:
            brief = handle.read()
        pattern = r"^#### " + chr(96) + "(" + re.escape(port) + r"_[a-z0-9_]+)" + chr(96) + r"[^\n]*\n(?:- [^\n]*?· ([1-5])단계\b)?"
        for asset, tier in re.findall(pattern, brief, re.M):
            targets[asset] = "Town"
            port_assets[port][asset] = int(tier) if tier else None
    with open(os.path.join(docs, "port_asset_prompts.csv"), encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle):
            port, asset = row["port_id"], row["asset_id"]
            if port in port_assets and re.fullmatch(re.escape(port) + r"_[a-z0-9_]+", asset):
                targets[asset] = "Town"
                if port_assets[port].get(asset) is None and row.get("tier") in ("1", "2", "3", "4", "5"):
                    port_assets[port][asset] = int(row["tier"])
                else:
                    port_assets[port].setdefault(asset, None)
    battle_docs = os.path.join(docs, "battle_backdrops")
    battle_csv = os.path.join(battle_docs, "backdrop_prompts.csv")
    naval_assets, field_assets = {}, {}
    with open(battle_csv, encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle):
            category, asset = row["category"], row["asset_id"]
            if re.fullmatch(r"[a-z0-9_]+", asset):
                if category in ("naval-near", "naval-mid", "naval-far"):
                    targets[asset] = "Naval"
                    layer = category.removeprefix("naval-")
                    match = re.fullmatch(r"sea_([a-z0-9_]+)_" + layer, asset)
                    if match:
                        naval_assets.setdefault(match.group(1), {})[layer] = asset
                elif category == "field":
                    targets[asset] = "Terrain"
                    match = re.fullmatch(r"field_([a-z0-9_]+)", asset)
                    if match:
                        field_assets[match.group(1)] = asset
    # 주민 외형은 실제 조립 코드와 미등록 자산 참조에서만 가져온다.
    shared = os.path.join(root, "src", "ReplicatedStorage", "Shared")
    with open(os.path.join(shared, "Pose.luau"), encoding="utf-8") as handle:
        for asset in re.findall(r'"((?:hair|outfit|acc)_[a-z0-9_]+)"', handle.read()):
            targets.setdefault(asset, "People")
    # 동적 문화권 키는 정적 문자열 검색에서 빠지므로 기존 복식 정본의 22개 문화권을 수집한다.
    culture_assets = {}
    resident_assets = {}
    resident_priority = []
    outfit_spec = os.path.join(docs, "residents", "OUTFIT_SPEC.md")
    if os.path.isfile(outfit_spec):
        with open(outfit_spec, encoding="utf-8") as handle:
            brief = handle.read()
        cultures = re.findall(r"^\| ([a-z]+)(?:\([^|]*\))? \|", brief, re.M)
        priority_line = next((line for line in brief.splitlines() if line.startswith("**먼저 만들 10개")), "")
        resident_priority = re.findall(r"\x60((?:hair|outfit)_[a-z0-9_]+)\x60", priority_line)
        # [공용 건축] 문화권 22종은 기존 정본, 슬롯 8종은 CULTURE_SET의 실제 표에서 읽는다.
        culture_spec = os.path.join(ports_dir, "CULTURE_SET.md")
        town_slots = []
        if os.path.isfile(culture_spec):
            with open(culture_spec, encoding="utf-8") as handle:
                town_slots = list(dict.fromkeys(re.findall(r"^\| \x60([a-z0-9_]+)\x60 \|", handle.read(), re.M)))
        for culture in sorted(set(cultures)):
            culture_assets[culture] = [culture + "_" + slot for slot in town_slots]
            for asset in culture_assets[culture]:
                targets.setdefault(asset, "Town")
            resident_assets[culture] = ["outfit_" + culture + "_" + slot
                                        for slot in ("vest", "coat", "apron", "guard", "belt", "boot", "cuff", "sash", "stole")]
            resident_assets[culture] += ["outfit_" + culture + "_" + slot + "_" + gender
                                         for slot in ("vest", "coat") for gender in ("male", "female")]
            resident_assets[culture] += ["hair_" + culture + "_" + gender + suffix
                                         for gender in ("male", "female") for suffix in ("", "_old", "_child")]
            for asset in resident_assets[culture]:
                targets.setdefault(asset, "People")
    for _, asset_key in missing:
        kind, _, asset = asset_key.partition("/")
        if kind in ("People", "Outfits", "Monsters", "Animals") and re.fullmatch(r"[a-z0-9_-]+", asset):
            targets.setdefault(asset, kind)

    # [해상 보스] 실제 동적 모델 참조만 수집한다. 지시서 후보 파일명은 아직 게임 ID가 아니다.
    boss_model_keys = {}
    naval_source = os.path.join(shared, "NavalBattle.luau")
    if os.path.isfile(naval_source):
        with open(naval_source, encoding="utf-8") as handle:
            naval_code = handle.read()
        match = re.search(r'opts\.isBoss and \(([^)\n]+)\) and AssetIds\["Monsters/" \.\. id\]', naval_code)
        if match:
            for asset in re.findall(r'id == "([a-z0-9_]+)"', match.group(1)):
                boss_model_keys[asset] = "Monsters"
                targets.setdefault(asset, "Monsters")
        if re.search(r'opts\.bossId == "ghost_ship" then newShip\("ship-ghost"', naval_code):
            boss_model_keys["ship-ghost"] = "Naval"
            targets.setdefault("ship-ghost", "Naval")

    # 공용 R15 동작은 재수집하지 않는다. 직업별 작업 동작과 동물별 리그·클립만 찾는다.
    resident_motion = []
    with open(os.path.join(docs, "residents", "jobs.md"), encoding="utf-8") as handle:
        for job in re.findall(r"^\| [^\n|]+? \(`([a-z0-9_]+)`\)", handle.read(), re.M):
            targets.setdefault(job + "_work", "Motion")
            resident_motion.append(job + "_work")
    for name in ("rig_f", "rig_m"):
        if not os.path.isfile(os.path.join(root, "assets", "people", name + ".glb")):
            targets.setdefault(name, "Rig")

    animal_goal = next((row for row in seed if row.get("id") == "mare-farm-animals"), {})
    species = set(animal_goal.get("missing", [])) | set(animal_goal.get("sourceReady", []))
    with open(os.path.join(docs, "discoveries", "MISSING.md"), encoding="utf-8") as handle:
        species.update(re.findall(r"^- (?:am|pac|zoo)_([a-z0-9_]+) ", handle.read(), re.M))
    species.update(key.split("/", 1)[1] for key in registry if key.startswith(("Animals/", "Monsters/")))
    # 기존 등록된 리그/개선형은 별도 종으로 늘리지 않는다.
    species = {name.removesuffix("-rig").removesuffix("_v2") for name in species}
    motion_actions = ("idle", "idle_look", "walk", "run", "alert", "flee_start", "threat", "attack", "hit", "death")
    animal_motion = {}
    for name in sorted(species):
        if not re.fullmatch(r"[a-z0-9_-]+", name):
            continue
        targets.setdefault(name + "_rig", "Rig")
        for action in motion_actions:
            targets.setdefault(name + "_" + action, "Motion")
        # 실제 등록된 동물 원본에 포함된 리그와 클립을 재사용한다.
        # FBX, LFS 포인터, 검사 실패 등은 원본 부족으로 확정하지 않는다.
        source_rows = []
        for variant in (name + "_v2", name + "-rig", name):
            for group in ("Animals", "Monsters"):
                asset_key = group + "/" + variant
                row = registry.get(asset_key, {})
                if not row.get("assetId"):
                    continue
                source_dir = os.path.join(root, "assets", group.lower())
                source = os.path.join(source_dir, variant + ".glb")
                evidence = {"assetKey": asset_key, "state": "SOURCE_INSPECTION_PENDING", "clips": [], "jointCount": None}
                try:
                    if os.path.islink(source) or not os.path.isfile(source):
                        raise ValueError("SOURCE_UNAVAILABLE")
                    with open(source, "rb") as handle:
                        data = handle.read(20_000_001)
                    if len(data) > 20_000_000:
                        raise ValueError("SOURCE_SIZE")
                    geometry = inspect_held_animal_glb(data)
                    doc = json.loads(data[20:20 + struct.unpack_from("<I", data, 12)[0]])
                    evidence.update(state="GLB_STRUCTURE_INSPECTED", jointCount=geometry["jointCount"],
                                    clips=sorted({clip["name"].lower() for clip in doc.get("animations", [])
                                                  if isinstance(clip.get("name"), str)}))
                except (OSError, ValueError, KeyError, TypeError, struct.error):
                    pass
                source_rows.append(evidence)
        animal_motion[name] = source_rows
    def registered(asset, kind):
        row = registry.get(kind + "/" + asset, {})
        asset_id = str(row.get("assetId") or "")
        return (row.get("assetType") == "Model" and re.fullmatch(r"[1-9][0-9]*", asset_id) is not None
                and row.get("usePermissionGranted") is True)
    outstanding = {asset: kind for asset, kind in targets.items() if not registered(asset, kind)}
    # 등록 영수증, 정적 ID 매핑, 입고 원본을 분리한다. 정적 매핑은 게임 실측 증거가 아니다.
    exact_ids = {}
    ids_file = os.path.join(shared, "AssetIds.luau")
    if os.path.isfile(ids_file):
        with open(ids_file, encoding="utf-8") as handle:
            exact_ids = dict(re.findall(r'\["([^"]+)"\]\s*=\s*([1-9][0-9]*)\s*,', handle.read()))
    ledger_path = os.path.join(root, "assets", "dropbox-imported.json")
    inbox_doc = read_json(ledger_path) if os.path.isfile(ledger_path) else {}
    inbox_rows = inbox_doc.get("files", {}) if isinstance(inbox_doc, dict) else {}
    if not isinstance(inbox_rows, dict):
        inbox_rows = {}
    def model_intake(asset, kind):
        entry = inbox_rows.get(f"/Vibe2Transfer/inbox/{kind}/{asset}.glb", {})
        if (isinstance(entry, dict) and entry.get("status") in ("pending_model_proof", "accepted", "pending_batch_conflict", "recheck")
                and re.fullmatch(r"[a-f0-9]{64}", str(entry.get("sha256", "")))):
            return entry
        return {}
    def exact_model_file(asset, kind):
        for folder in (kind.lower(), f"inbox/{kind}", f"inbox-hold/{kind}"):
            path = os.path.join(root, "assets", folder, asset + ".glb")
            if os.path.isfile(path) and not os.path.islink(path):
                return True
        return False
    for asset, kind in list(outstanding.items()):
        if kind not in ("Town", "Naval", "Terrain"):
            continue
        entry = registry.get(kind + "/" + asset, {})
        if (exact_model_file(asset, kind) or model_intake(asset, kind)
                or (entry.get("assetType") == "Model" and re.fullmatch(r"[1-9][0-9]*", str(entry.get("assetId", ""))))):
            outstanding.pop(asset)
    def model_connection(asset, kind):
        key = kind + "/" + asset
        receipt = registry.get(key, {})
        rid = str(receipt.get("assetId", ""))
        entry = model_intake(asset, kind)
        if registered(asset, kind):
            state = "ID_MAPPED_RUNTIME_UNVERIFIED" if exact_ids.get(key) == rid else "REGISTERED_MAPPING_MISSING_OR_MISMATCH"
        elif receipt.get("assetType") == "Model" and re.fullmatch(r"[1-9][0-9]*", rid):
            state = "REGISTRATION_OR_RIGHTS_PENDING"
        elif entry or exact_model_file(asset, kind):
            state = "EXISTING_SOURCE_REVIEW_OR_REGISTRATION_PENDING"
        else:
            state = "EXACT_SOURCE_NOT_FOUND"
        result = {"assetKey": key, "connectionState": state, "nativeRuntimeVerified": False}
        if entry.get("reason"):
            result["intakeReason"] = entry["reason"]
        return result
    # 공용 시설은 항구별 슬롯 수가 신규 원본 수가 아니다. 주요 도시 시장만 전용 원본도 확보한다.
    from auto_placement_status import MAJOR_PORTS
    shared_facility_slots = ("bld_well", "bld_market_stalls", "bld_mill")
    shared_facility_deferred = 0
    if culture_assets:
        for port, assets in port_assets.items():
            for slot in shared_facility_slots:
                if slot == "bld_market_stalls" and port in MAJOR_PORTS:
                    continue
                asset = port + "_" + slot
                if asset in assets and outstanding.get(asset) == "Town":
                    outstanding.pop(asset)
                    shared_facility_deferred += 1
    if progress is not None:
        progress["sharedFacilityPortSlotsDeferred"] = shared_facility_deferred
        progress["sharedFacilitySourcePolicy"] = "SHARED_FACILITIES_MAJOR_PORT_MARKETS_ONLY"

    # 현황판과 같은 실제 문화권 대체 규칙으로 필수 배치 슬롯의 원본 요청만 중복 제거한다.
    from auto_placement_status import port_cultures, port_supply_targets, source_present
    shared_slot_deferred = 0
    placement_csv = os.path.join(docs, "auto_placement_needed.csv")
    cultures = port_cultures(root)
    if cultures and os.path.isfile(placement_csv):
        with open(placement_csv, encoding="utf-8", newline="") as handle:
            for row in csv.DictReader(handle):
                if row["scene"] != "항구" or row["group"] != "Town" or row["required"] != "필수":
                    continue
                name = row["name"]
                if name not in targets:
                    continue
                keys = port_supply_targets(root, row, registry, cultures)
                if keys == ["Town/" + name]:
                    continue
                if outstanding.pop(name, None) is not None:
                    shared_slot_deferred += 1
                for key in keys:
                    kind, asset = key.split("/", 1)
                    if not registered(asset, kind) and not source_present(root, key):
                        outstanding.setdefault(asset, kind)
    if progress is not None:
        progress["cultureSharedPlacementSlotsDeferred"] = shared_slot_deferred

    # 이미 존재하는 리그/동작은 중복 확보하지 않고, 미검사 원본은 검증 대기로 구분한다.
    motion_rows = []
    for name, sources in animal_motion.items():
        inspected = [row for row in sources if row["state"] == "GLB_STRUCTURE_INSPECTED"]
        clips = {clip for row in inspected if row["jointCount"] > 0 for clip in row["clips"]}
        rig_ready = any(row["jointCount"] > 0 for row in inspected)
        source_pending = any(row["state"] == "SOURCE_INSPECTION_PENDING" for row in sources)
        required = [(name + "_rig", "Rig", rig_ready)] + [
            (name + "_" + action, "Motion", action in clips) for action in motion_actions]
        items = []
        for asset, kind, included in required:
            animation = registry.get("Animations/" + asset, {})
            if included:
                state = "EXISTING_SOURCE_STRUCTURE_RUNTIME_PENDING"
            elif kind == "Motion" and animation.get("assetType") == "Animation" and animation.get("usePermissionGranted") is True and re.fullmatch(r"[1-9][0-9]*", str(animation.get("assetId") or "")):
                state = "REGISTERED_ANIMATION_RUNTIME_PENDING"
            elif source_pending:
                state = "SOURCE_INSPECTION_PENDING"
            elif kind + "/" + asset in registry or animation:
                state = "REGISTRATION_OR_RIGHTS_REPAIR"
            elif any(os.path.lexists(os.path.join(root, "assets", directory, kind, filename))
                     for directory in ("inbox", "inbox-hold") for filename in
                     (asset + ".glb", "gobkit-free-" + asset + ".glb", asset + ".rbxm")):
                state = "SOURCE_PRESENT_REVIEW_REQUIRED"
            else:
                state = "MISSING_ORIGINAL"
            if state != "MISSING_ORIGINAL":
                outstanding.pop(asset, None)
            items.append({"assetKey": kind + "/" + asset, "state": state})
        motion_rows.append({"species": name, "sources": sources, "assets": items})
    if progress is not None:
        states = [item["state"] for row in motion_rows for item in row["assets"]]
        progress["motionImplementation"] = {
            "speciesCount": len(motion_rows), "plannedAnimalSlots": len(states),
            "states": {state: states.count(state) for state in sorted(set(states))},
            "residentWorkTargets": ["Motion/" + asset for asset in resident_motion],
            "nativeRuntimeVerified": False, "animals": motion_rows,
        }
        print("MARE_MOTION_SOURCE_COVERAGE", json.dumps(progress["motionImplementation"]["states"], sort_keys=True))
    # 문화권별 원본 부족과 이미 보유한 원본/등록의 복구를 분리한다.
    # 실제 Studio 장착이나 외형 승인은 이 장부가 대신하지 않는다.
    # 실제 해시가 일치하는 공용 부품만 가공 후보로 제안한다.
    # 원본은 보존하고 지역 복식 완성/등록으로 집계하지 않는다.
    resident_reuse = {}
    reusable = ("vest", "coat", "apron", "guard", "belt", "boot", "cuff", "sash", "stole")
    for name in ["outfit_" + slot for slot in reusable] + ["hair_low_bun"]:
        key = "People/" + name
        if not registered(name, "People"):
            continue
        record = registry[key]
        original = os.path.join(root, "assets", "people", name + ".glb")
        proof_path = original + ".license.json"
        try:
            if any(os.path.islink(p) or not os.path.isfile(p) for p in (original, proof_path)):
                continue
            if not 20 <= os.path.getsize(original) <= 20_000_000:
                continue
            proof = read_json(proof_path)
            with open(original, "rb") as handle:
                data = handle.read()
            digest = hashlib.sha256(data).hexdigest()
            if (data[:4] != b"glTF" or struct.unpack_from("<II", data, 4) != (2, len(data))
                    or proof.get("license") != "CC0-1.0" or not proof.get("author")
                    or not proof.get("source") or record.get("license") != "CC0-1.0"
                    or proof.get("sourceSha256") != digest or record.get("sourceSha256") != digest):
                continue
            # 동일 GLB 구조 검사 재사용. 동물 전용 권장 폴리곤 범위는 주민에 적용하지 않는다.
            geometry = inspect_held_animal_glb(data)
            # 주민 전체 예산과 개별 재사용 원본의 제한을 분리한다.
            if not 0 < geometry["triangles"] <= 10000:
                continue
            resident_reuse[name] = {"sourceAssetKey": key, "sourceSha256": digest,
                                    "sourcePath": "assets/people/" + name + ".glb"}
        except (OSError, ValueError, TypeError, AttributeError, KeyError, IndexError, struct.error):
            continue
    western_reuse = {"brick", "britain", "france", "iberia", "italy", "med", "nordic", "stone"}
    resident_rows = []
    for culture, assets in resident_assets.items():
        items = []
        for asset in assets:
            key = "People/" + asset
            original = os.path.join(root, "assets", "people", asset + ".glb")
            inbox = os.path.join(root, "assets", "inbox", "People", asset + ".glb")
            held = os.path.join(root, "assets", "inbox-hold", "People", "gobkit-free-" + asset + ".glb")
            exact_held = os.path.join(root, "assets", "inbox-hold", "People", asset + ".glb")
            dataset_held = os.path.join(root, "assets", "inbox-hold", "People", "objaverse-free-" + asset + ".glb")
            if registered(asset, "People"):
                state = "REGISTERED_MODEL_RIGHTS"
            elif key in registry:
                state = "REGISTRATION_OR_RIGHTS_REPAIR"
            elif any(os.path.lexists(path) or os.path.lexists(path + ".license.json") for path in (original, inbox, exact_held, held, dataset_held)):
                state = "SOURCE_PRESENT_REVIEW_REQUIRED"
            else:
                state = "MISSING_ORIGINAL"
            if state != "MISSING_ORIGINAL":
                outstanding.pop(asset, None)
            item = {"assetKey": key, "state": state}
            if state == "MISSING_ORIGINAL":
                base = None
                if culture in western_reuse and asset.startswith("outfit_" + culture + "_"):
                    slot = asset.removeprefix("outfit_" + culture + "_").removesuffix("_male").removesuffix("_female")
                    base = "outfit_" + slot
                elif culture in {"korea", "china", "japan"} and asset == "hair_" + culture + "_female":
                    base = "hair_low_bun"
                if base in resident_reuse:
                    item["refinementCandidate"] = {
                        **resident_reuse[base],
                        "state": "SOURCE_HASH_VERIFIED_ADAPTATION_REQUIRED",
                        "requiredChecks": ["HISTORICAL_SHAPE", "BODY_PART_FIT", "JOINT_CLEARANCE",
                                           "FULL_COLOR_MATERIAL", "MOBILE_BUDGET", "NATIVE_VISUAL"],
                        "sourcePreserved": True, "automaticBindingAllowed": False,
                    }
            items.append(item)
        resident_rows.append({"culture": culture, "assets": items})
    if progress is not None:
        resident_states = [item["state"] for row in resident_rows for item in row["assets"]]
        missing_residents = {item["assetKey"].split("/", 1)[1] for row in resident_rows
                             for item in row["assets"] if item["state"] == "MISSING_ORIGINAL"}
        progress["residentAppearance"] = {
            "cultureCount": len(resident_rows), "planned": len(resident_states),
            "registeredModelRights": resident_states.count("REGISTERED_MODEL_RIGHTS"),
            "registrationOrRightsRepair": resident_states.count("REGISTRATION_OR_RIGHTS_REPAIR"),
            "sourcePresentReviewRequired": resident_states.count("SOURCE_PRESENT_REVIEW_REQUIRED"),
            "missingOriginal": resident_states.count("MISSING_ORIGINAL"),
            "refinementCandidateCount": sum("refinementCandidate" in item for row in resident_rows for item in row["assets"]),
            "priorityMissingKeys": ["People/" + asset for asset in dict.fromkeys(resident_priority)
                                    if asset in missing_residents],
            "nativeRuntimeVerified": False, "visualQualityApproved": False, "cultures": resident_rows,
        }
        # [인입 주민 미연결] 논리 착용 슬롯과 별도로 실제 원본 전종을 대조한다.
        # 수염·장신구와 비공개 시험 등록도 누락 없이 구분한다.
        imported_rows, trial, static_ids = [], {}, {}
        scan_state = "NO_IMPORT_LEDGER"
        ledger_path = os.path.join(root, "assets", "dropbox-imported.json")
        if os.path.lexists(ledger_path):
            try:
                pending_path = os.path.join(root, "assets-refined-pending.json")
                ids_path = os.path.join(shared, "AssetIds.luau")
                if any(os.path.islink(p) for p in (ledger_path, pending_path, ids_path)):
                    raise ValueError("RESIDENT_BINDING_LEDGER_SYMLINK")
                imported = read_json(ledger_path)["files"]
                trial = read_json(pending_path)["assets"] if os.path.exists(pending_path) else {}
                if not isinstance(imported, dict) or not isinstance(trial, dict):
                    raise ValueError("RESIDENT_BINDING_LEDGER_SCHEMA")
                with open(ids_path, encoding="utf-8") as handle:
                    static_ids = dict(re.findall(r'\["(People/(?:hair_|outfit_|acc_)[a-z0-9_]+)"\]\s*=\s*([1-9][0-9]*)\s*,', handle.read()))
                for path, record in sorted(imported.items()):
                    match = re.fullmatch(r"/Vibe2Transfer/inbox/People/((?:outfit_|hair_|acc_)[a-z0-9_]+)\.glb", path)
                    if not match or not isinstance(record, dict) or record.get("kind") != "People":
                        continue
                    asset = match[1]
                    if (record.get("status") not in ("pending_model_proof", "pending_review", "accepted", "already_approved")
                            or record.get("file") != asset + ".glb"
                            or not re.fullmatch(r"[0-9a-f]{64}", str(record.get("sha256", "")))):
                        continue
                    key = "People/" + asset
                    original = os.path.join(root, "assets", "people", asset + ".glb")
                    proof_path = original + ".license.json"
                    source_present = os.path.isfile(original) and not os.path.islink(original)
                    proof_present = os.path.isfile(proof_path) and not os.path.islink(proof_path)
                    registered_row = registry.get(key, {})
                    pending_row = trial.get(key, {})
                    if registered(asset, "People") and static_ids.get(key) == str(registered_row["assetId"]):
                        state = "STATIC_ID_LINKED_RUNTIME_PENDING"
                    elif key in registry:
                        state = "REGISTRATION_OR_BINDING_REPAIR"
                    elif key in static_ids:
                        state = "UNVERIFIED_ACTIVE_REFERENCE"
                    elif key in trial:
                        state = ("PRIVATE_REGISTERED_UNBOUND"
                                 if pending_row.get("registrationStatus") == "REGISTERED_PRIVATE_RUNTIME_QA_PENDING"
                                 and pending_row.get("assetType") == "Model"
                                 and pending_row.get("parentSha256") == record["sha256"]
                                 and pending_row.get("activeBinding") is False
                                 and pending_row.get("usePermissionGranted") is True
                                 and re.fullmatch(r"[1-9][0-9]*", str(pending_row.get("assetId", "")))
                                 else "PRIVATE_REGISTRATION_OR_EVIDENCE_PENDING")
                    else:
                        state = "SOURCE_PRESENT_REVIEW_REQUIRED" if source_present else "SOURCE_MISSING_OR_MOVED"
                    # [제작 증빙 동기화] 기존 원본의 실제 해시가 일치할 때만 통과한
                    # 제작 검사를 재사용한다. 실착용 승인이나 등록 권한은 생성하지 않는다.
                    source_verified = False
                    local_passes = []
                    pending_checks = []
                    if source_present and proof_present:
                        try:
                            outer = read_json(proof_path)
                            proof = outer.get("dropboxOriginalProof", outer)
                            size = os.path.getsize(original)
                            if (28 <= size <= 20_000_000 and proof.get("projectOriginal") is True
                                    and proof.get("license") == "PROJECT_ORIGINAL_ART"
                                    and proof.get("source") == "owner-directed-original-resident-appearance"
                                    and proof.get("ownerDirective") == "2026-11-30"
                                    and proof.get("bytes") == size
                                    and proof.get("sourceSha256") == record["sha256"]
                                    and (proof is outer or outer.get("sha256") == record["sha256"])):
                                with open(original, "rb") as handle:
                                    data = handle.read()
                                source_verified = (struct.unpack_from("<4sII", data) == (b"glTF", 2, size)
                                    and hashlib.sha256(data).hexdigest() == record["sha256"]
                                    and hashlib.sha1(("blob %d\0" % size).encode() + data).hexdigest() == proof.get("sourceGitBlobSha1"))
                                if source_verified:
                                    checks = proof.get("localChecks", {})
                                    local_passes = sorted(k for k, val in checks.items()
                                                          if val == "PASS" and k not in ("actualStudioR15Fit", "historicalFit", "visualQualityApproval"))
                                    pending_checks = sorted(k for k, val in checks.items() if val != "PASS")
                        except (OSError, ValueError, TypeError, AttributeError, struct.error):
                            source_verified = False
                            local_passes = []
                            pending_checks = []
                    if state == "PRIVATE_REGISTERED_UNBOUND":
                        next_action = "PRIVATE_RUNTIME_AND_MOBILE_QA"
                    elif state == "STATIC_ID_LINKED_RUNTIME_PENDING":
                        next_action = "EXISTING_RUNTIME_QA"
                    elif state == "SOURCE_PRESENT_REVIEW_REQUIRED" and source_verified and local_passes:
                        next_action = "REUSE_PRODUCTION_CHECKS_REVIEW_REMAINING_ONLY"
                    elif state == "SOURCE_PRESENT_REVIEW_REQUIRED":
                        next_action = "RECONCILE_SOURCE_EVIDENCE"
                    else:
                        next_action = state
                    imported_rows.append({"assetKey": key, "state": state, "recordedSourceSha256": record["sha256"],
                                          "sourcePresent": source_present, "proofPresent": proof_present,
                                          "sourceBytesVerified": source_verified, "productionChecksPassed": local_passes,
                                          "recordedPendingChecks": pending_checks, "nextAction": next_action})
                scan_state = "STATIC_LEDGER_SCAN"
            except (OSError, ValueError, KeyError, TypeError, AttributeError):
                scan_state = "SCAN_ERROR"
                imported_rows = []
        # 확보된 원본을 중복 수급하지 않는다. 등록/장착 승인은 기존 관문에서만 처리한다.
        for item in imported_rows:
            asset = item["assetKey"].split("/", 1)[1]
            if (outstanding.get(asset) == "People"
                    and (item["sourcePresent"] or item["state"] in
                         ("STATIC_ID_LINKED_RUNTIME_PENDING", "REGISTRATION_OR_BINDING_REPAIR",
                          "PRIVATE_REGISTERED_UNBOUND", "PRIVATE_REGISTRATION_OR_EVIDENCE_PENDING"))):
                outstanding.pop(asset, None)
        states = [item["state"] for item in imported_rows]
        progress["residentAppearance"]["importedOriginalBinding"] = {
            "scanState": scan_state, "sourceCount": len(states),
            "withoutVerifiedStaticBinding": sum(state != "STATIC_ID_LINKED_RUNTIME_PENDING" for state in states),
            "states": {state: states.count(state) for state in sorted(set(states))},
            "sourceBytesVerified": bool(imported_rows) and all(row["sourceBytesVerified"] for row in imported_rows),
            "verifiedSourceCount": sum(row["sourceBytesVerified"] for row in imported_rows),
            "productionEvidenceReusableCount": sum(bool(row["productionChecksPassed"]) for row in imported_rows),
            "nextActions": {action: sum(row["nextAction"] == action for row in imported_rows)
                            for action in sorted({row["nextAction"] for row in imported_rows})},
            "nativeRuntimeVerified": False, "assets": imported_rows,
        }
        progress["residentAppearance"]["privateRefinementHandoff"] = resident_refinement_handoff(
            root, read_json("company-learning/platform-release-roadmap.json"), trial, static_ids)
        print("MARE_RESIDENT_IMPORTED_BINDING", json.dumps({
            "scanState": scan_state, "sourceCount": len(states),
            "states": progress["residentAppearance"]["importedOriginalBinding"]["states"],
        }, sort_keys=True))
        print("MARE_RESIDENT_APPEARANCE_COVERAGE", json.dumps({
            key: progress["residentAppearance"][key] for key in
            ("cultureCount", "planned", "registeredModelRights", "registrationOrRightsRepair",
             "sourcePresentReviewRequired", "missingOriginal")
        }, sort_keys=True))
        # 공용 건축은 여러 항구에서 재사용되므로 항구별 고유 슬롯 합계에 중복 합산하지 않는다.
        # 이미 등록된 동일 문화권 건축은 신규 업로드 대신 원본 가공 후보로 먼저 제시한다.
        # 원본 파일, 라이선스 및 등록 원장의 동일 해시가 확인돼야 한다.
        # 항구 고유 경관은 공용화하지 않으며 실제 등록/화면 승인은 기존 절차에 남긴다.
        common_reuse = {
            "britain_house_1": "london_house_1",
            "britain_house_2": "london_house_2",
            "britain_house_3": "london_house_3",
            "britain_street_lamp": "london_street_lamp",
            "creole_house_1": "kingston_house_1",
        }
        common_rows = []
        for culture, assets in culture_assets.items():
            items = []
            for asset in assets:
                candidates = [os.path.join(root, "assets", folder, asset + ".glb")
                              for folder in ("town", "inbox/Town", "inbox-hold/Town")]
                candidates += [os.path.join(root, "assets", "inbox-hold", "Town", prefix + asset + ".glb")
                               for prefix in ("gobkit-free-", "objaverse-free-")]
                state = ("REGISTERED_MODEL_RIGHTS" if registered(asset, "Town") else
                         "HELD_UNVERIFIED" if any(os.path.isfile(candidate) and os.path.isfile(candidate + ".license.json")
                         and not os.path.islink(candidate) and not os.path.islink(candidate + ".license.json")
                         for candidate in candidates) else "MISSING_ORIGINAL")
                if state != "MISSING_ORIGINAL":
                    outstanding.pop(asset, None)
                item = {"assetKey": "Town/" + asset, "state": state}
                base = common_reuse.get(asset)
                if state == "MISSING_ORIGINAL" and base and registered(base, "Town"):
                    record = registry["Town/" + base]
                    original = os.path.join(root, "assets", "town", base + ".glb")
                    proof_path = original + ".license.json"
                    try:
                        if any(os.path.islink(p) or not os.path.isfile(p) for p in (original, proof_path)):
                            raise ValueError("COMMON_SOURCE_UNAVAILABLE")
                        if not 20 <= os.path.getsize(original) <= 20_000_000:
                            raise ValueError("COMMON_SOURCE_SIZE")
                        proof = read_json(proof_path)
                        with open(original, "rb") as handle:
                            data = handle.read(20_000_001)
                        digest = hashlib.sha256(data).hexdigest()
                        if (len(data) > 20_000_000 or proof.get("license") != "CC0-1.0"
                                or not proof.get("author") or not proof.get("source")
                                or record.get("license") != "CC0-1.0"
                                or proof.get("sourceSha256") != digest or record.get("sourceSha256") != digest):
                            raise ValueError("COMMON_SOURCE_PROVENANCE")
                        geometry = inspect_held_animal_glb(data)
                        if geometry["triangles"] <= 0:
                            raise ValueError("COMMON_SOURCE_GEOMETRY")
                        item["refinementCandidate"] = {
                            "sourceAssetKey": "Town/" + base,
                            "sourceSha256": digest,
                            "sourcePath": "assets/town/" + base + ".glb",
                            "state": "SOURCE_HASH_VERIFIED_ADAPTATION_REQUIRED",
                            "requiredChecks": ["HISTORICAL_SHAPE", "FULL_COLOR_MATERIAL", "PIVOT_SCALE",
                                               "NATIVE_VISUAL", "COLLISION", "MOBILE_PERFORMANCE"],
                            "sourcePreserved": True, "automaticBindingAllowed": False,
                        }
                    except (OSError, ValueError, TypeError, AttributeError, KeyError, IndexError, struct.error):
                        pass
                items.append(item)
            common_rows.append({"culture": culture, "assets": items})
        common_states = [item["state"] for row in common_rows for item in row["assets"]]
        progress["cultureCommon"] = {
            "cultureCount": len(common_rows), "planned": len(common_states),
            "registeredModelRights": common_states.count("REGISTERED_MODEL_RIGHTS"),
            "heldUnverified": common_states.count("HELD_UNVERIFIED"),
            "missingOriginal": common_states.count("MISSING_ORIGINAL"),
            "refinementCandidateCount": sum("refinementCandidate" in item for row in common_rows for item in row["assets"]),
            "nativeRuntimeVerified": False, "visualQualityApproved": False, "cultures": common_rows,
        }
        print("MARE_CULTURE_COMMON_COVERAGE", json.dumps({
            key: progress["cultureCommon"][key] for key in
            ("cultureCount", "planned", "registeredModelRights", "heldUnverified", "missingOriginal")
        }, sort_keys=True))
        rows = []
        for port in ports:
            stages = {str(i): {"planned": 0, "registeredModelRights": 0} for i in range(1, 6)}
            stages["unspecified"] = {"planned": 0, "registeredModelRights": 0}
            held = 0
            missing_assets = []
            asset_connections = []
            for asset, tier in sorted(port_assets[port].items(), key=lambda pair: (pair[1] or 6, pair[0])):
                bucket = stages[str(tier) if tier else "unspecified"]
                asset_connections.append({**model_connection(asset, "Town"), "tier": tier})
                bucket["planned"] += 1
                if registered(asset, "Town"):
                    bucket["registeredModelRights"] += 1
                    continue
                path = os.path.join(root, "assets", "inbox-hold", "Town", "gobkit-free-" + asset + ".glb")
                # 존재만으로 라이선스나 승인 성공을 표시하지 않는다.
                dataset_path = os.path.join(root, "assets", "inbox-hold", "Town", "objaverse-free-" + asset + ".glb")
                if model_intake(asset, "Town") or any(os.path.isfile(p) and os.path.isfile(p + ".license.json")
                       and not os.path.islink(p) and not os.path.islink(p + ".license.json")
                       for p in (path, dataset_path, *(os.path.join(root, "assets", folder, asset + ".glb")
                                  for folder in ("town", "inbox/Town", "inbox-hold/Town")))):
                    held += 1
                    outstanding.pop(asset, None)
                else:
                    missing_assets.append({"assetKey": "Town/" + asset, "tier": tier})
            planned = len(port_assets[port])
            rights = sum(v["registeredModelRights"] for v in stages.values())
            rows.append({"portId": port, "planned": planned, "registeredModelRights": rights,
                         "heldUnverified": held, "missingOriginal": len(missing_assets),
                         "stages": stages, "nextMissing": missing_assets[:3], "assetConnections": asset_connections})
        progress.update({"state": "BRIEF_SOURCE_COVERAGE_ONLY",
                         "portCount": len(rows),
                         "planned": sum(row["planned"] for row in rows),
                         "registeredModelRights": sum(row["registeredModelRights"] for row in rows),
                         "heldUnverified": sum(row["heldUnverified"] for row in rows),
                         "missingOriginal": sum(row["missingOriginal"] for row in rows),
                         "nativeRuntimeVerified": False, "visualQualityApproved": False,
                         "ports": rows})
    if battle_progress is not None:
        # [퀘스트·탐험·해전] 제작 지시서의 실제 ID만 사용한다.
        # 등록 권한과 장면 렌더 성공은 서로 다른 증거다.
        def model_status(asset, kind):
            path = os.path.join(root, "assets", "inbox-hold", kind, "gobkit-free-" + asset + ".glb")
            if registered(asset, kind):
                state = "REGISTERED_MODEL_RIGHTS"
            elif (model_intake(asset, kind) or exact_model_file(asset, kind)
                  or re.fullmatch(r"[1-9][0-9]*", str(registry.get(kind + "/" + asset, {}).get("assetId", "")))
                  or (os.path.isfile(path) and os.path.isfile(path + ".license.json")
                      and not os.path.islink(path) and not os.path.islink(path + ".license.json"))):
                state = "HELD_UNVERIFIED"
            else:
                state = "MISSING_ORIGINAL"
            return {**model_connection(asset, kind), "state": state}
        # [보스 제작 상태] 후보와 확정 런타임 참조를 분리해 실제 부족분만 확보한다.
        boss_brief = os.path.join(docs, "BOSS_BRIEF.md")
        boss_rows = []
        if os.path.isfile(boss_brief):
            with open(boss_brief, encoding="utf-8") as handle:
                production = handle.read().partition("### 8-3.")[2].partition("### 8-4.")[0]
            for line in production.splitlines():
                match = re.fullmatch(r"\| ([GH]\d{2}) \| ([^|]+) \| ([^|]+) \| ([^|]+) \| ([^|]+) \|", line)
                if not match:
                    continue
                number, name, family, candidate, feature = (value.strip() for value in match.groups())
                asset_match = re.fullmatch(r"(Monsters|Naval)/([a-z0-9_-]+)\.glb", candidate)
                row = {"briefId": number, "name": name, "family": family, "candidate": candidate,
                       "feature": feature, "state": "COMBINATION_REVIEW_REQUIRED",
                       "runtimeVerified": False}
                if asset_match:
                    kind, asset = asset_match.groups()
                    row["candidateAssetKey"] = kind + "/" + asset
                    row["state"] = "CANDIDATE_KEY_UNCONFIRMED"
                    if boss_model_keys.get(asset) == kind:
                        row.update(model_status(asset, kind))
                if number == "H04" and "ship-ghost" in boss_model_keys:
                    row.update(model_status("ship-ghost", "Naval"))
                boss_rows.append(row)
        battle_progress["bossImplementation"] = {
            "state": "BRIEF_SOURCE_COVERAGE_ONLY",
            "plannedBosses": len(boss_rows),
            "runtimeModelReferences": [model_status(asset, kind) for asset, kind in sorted(boss_model_keys.items())],
            "candidateKeysUnconfirmed": sum(row["state"] == "CANDIDATE_KEY_UNCONFIRMED" for row in boss_rows),
            "combinationReviewRequired": sum(row["state"] == "COMBINATION_REVIEW_REQUIRED" for row in boss_rows),
            "nativeRuntimeVerified": False, "visualQualityApproved": False, "bosses": boss_rows,
        }
        sea_rows = [{"seaId": sea, "layers": {
                         layer: model_status(assets[layer], "Naval") if layer in assets
                         else {"state": "BRIEF_LAYER_UNSPECIFIED"}
                         for layer in ("near", "mid", "far")}}
                    for sea, assets in sorted(naval_assets.items())]
        field_rows = [{"siteId": site, **model_status(asset, "Terrain")}
                      for site, asset in sorted(field_assets.items())]
        quest_rows = []
        with open(os.path.join(battle_docs, "quests.md"), encoding="utf-8") as handle:
            for line in handle:
                match = re.fullmatch(r"\|[^|\n]*\(\x60([a-z0-9_]+)\x60\)\s*\|\s*([^|]+?)\s*\|\s*([^|]+?)\s*\|\s*", line.rstrip("\n"))
                if not match:
                    continue
                quest_id, kind, brief = match.groups()
                refs = sorted(set(re.findall(r"naval/([a-z0-9_]+)\.md", brief)) & set(naval_assets))
                if kind == "field":
                    route = "CURRENT_EXPLORATION_SITE"
                elif kind == "landmark":
                    route = "CURRENT_PORT_LANDMARK"
                elif kind in ("win", "war_clear", "함대전"):
                    route = "CURRENT_BATTLE_SEA"
                else:
                    route = "UNRESOLVED_BRIEF_ROUTE"
                quest_rows.append({"questId": quest_id, "kind": kind, "route": route,
                                   "explicitSeaCandidates": refs,
                                   "runtimeRouteVerified": False})
        states = [v["state"] for row in sea_rows for v in row["layers"].values()
                  if v["state"] != "BRIEF_LAYER_UNSPECIFIED"] + [row["state"] for row in field_rows]
        battle_progress.update({"state": "BRIEF_SOURCE_COVERAGE_ONLY",
                                "seaCount": len(sea_rows), "siteCount": len(field_rows),
                                "questBriefCount": len(quest_rows), "planned": len(states),
                                "registeredModelRights": states.count("REGISTERED_MODEL_RIGHTS"),
                                "heldUnverified": states.count("HELD_UNVERIFIED"),
                                "missingOriginal": states.count("MISSING_ORIGINAL"),
                                "nativeRuntimeVerified": False, "visualQualityApproved": False,
                                "seas": sea_rows, "sites": field_rows, "quests": quest_rows})
        print("MARE_BATTLE_BRIEF_COVERAGE", json.dumps({
            key: battle_progress[key] for key in ("seaCount", "siteCount", "questBriefCount", "planned",
                                                   "registeredModelRights", "heldUnverified", "missingOriginal")},
            sort_keys=True))
    print("MARE_SCENE_SOURCE_TARGETS",
          json.dumps({"ports": len(ports), **{kind: sum(v == kind for v in outstanding.values())
                                            for kind in sorted(set(targets.values()))}}, sort_keys=True))
    return outstanding


# [스튜디오 실측 수요] 기존 지시서·원장에 있는 미등록 원본만 수급 우선순위에 반영한다.
# 검사 오류·로딩 실패·권한 대기를 미제작으로 해석하지 않는다.
def studio_missing_asset_sources(report, registry, scene_targets, game_root):
    if (not isinstance(report, dict)
            or not re.fullmatch(r"[a-f0-9]{40}", str(report.get("sourceRevision", "")))
            or not isinstance(report.get("log"), list)):
        return set()
    result = set()
    messages = [str(row.get("out", "")) for row in report["log"]
                if isinstance(row, dict) and row.get("ctx") in ("Client", "Server")]
    observations = report.get("assetDemandObservations")
    if isinstance(observations, list):
        messages.extend(row for row in observations[:512] if isinstance(row, str))
    for message in messages:
        candidates = []
        for match in re.finditer(
                r"\[QA\] PORT_ASSET_IMPORT_OBSERVED port=([a-z0-9_]+) level=([2-5]) "
                r"unique=\d+ sceneryExpected=(?:\d+|nil) sceneryFailed=(?:\d+|nil) "
                r"missingLandmark=([a-z0-9_]+)(?=\s|$)", message):
            port, level, asset = match.groups()
            expected = port + "_landmark_" + ("full" if int(level) >= 4 else "base")
            if asset == expected:
                candidates.append(("Town", asset))
        candidates.extend(re.findall(
            r"\[QA\] ASSET_SOURCE_DEMAND (Town|Naval|Terrain|Monsters)/([a-z0-9_-]+)(?=\s|$)", message))
        for kind, asset in candidates:
            if scene_targets.get(asset) != kind or kind + "/" + asset in registry:
                continue
            # 이미 반입·보관된 원본은 기존 검수/등록 대상이며 새 수급 우선 대상이 아니다.
            if any(os.path.lexists(os.path.join(game_root, "assets", directory, filename))
                   for directory in (kind.lower(), "inbox/" + kind, "inbox-hold/" + kind)
                   for filename in (asset + ".glb", "gobkit-free-" + asset + ".glb", "objaverse-free-" + asset + ".glb")):
                continue
            result.add(asset)
    return result


# [문화권 원본 수급] 기존 정기 수집기에서 CC0 공개 자료만 찾아 보관한다.
def resident_dataset_identity(entry, uid, author, terms):
    return (isinstance(entry, dict) and entry.get("uid") == uid
            and isinstance(entry.get("user"), dict)
            and entry["user"].get("username") == author
            and isinstance(entry.get("name"), str)
            and bool(re.search(terms, entry["name"], re.I))
            and entry.get("isAgeRestricted") is False)


def collect_resident_objaverse(report, scene_targets, blocked_paths, blocked_hashes, registry, seen):
    import gzip
    import urllib.request
    import urllib.parse
    import urllib.error
    revision = "556637099bf4fa79ea7b239d0d9c328b8a2e9ac8"
    base = "https://huggingface.co/datasets/allenai/objaverse/resolve/" + revision + "/"
    api = "https://api.sketchfab.com/v3/"
    license_uid = "7c23a1ba438d4306920229c12afcb5f9"
    directory = os.path.join(root, "assets", "inbox-hold", "People")
    if os.path.islink(directory) or os.path.islink(os.path.dirname(directory)):
        return
    # 일본 기모노 보관 원본은 재수집하지 않는다. 문화권별 남녀 복식 후보를 구분한다.
    targets = (
        ("outfit_malabar_coat_female", "saree", r"\b(?:saree|sari|mundum neriyathum)\b"),
        ("outfit_malabar_coat_male", "dhoti", r"\b(?:dhoti|mundu)\b"),
        ("outfit_britain_coat_female", "stays dress", r"\b(?:stays|bodice)\b"),
        ("outfit_britain_coat_male", "waistcoat", r"\b(?:waistcoat)\b"),
        ("outfit_wafrica_coat_female", "iro buba", r"\b(?:iro(?: and| &) buba|iro buba|buba dress|yoruba wrapper dress)\b"),
        ("outfit_wafrica_coat_male", "agbada", r"\b(?:agbada)\b"),
        ("outfit_colonial_coat_female", "rebozo", r"\b(?:rebozo)\b"),
        ("outfit_colonial_coat_male", "poncho", r"\b(?:poncho)\b"),
        ("outfit_china_coat_female", "hanfu ruqun", r"\b(?:ruqun|female hanfu|women's hanfu)\b|襦裙|女式汉服|女式漢服"),
        ("outfit_china_coat_male", "changshan", r"\b(?:changshan|changpao|male hanfu|men's hanfu)\b|長衫|长衫|男式汉服|男式漢服"),
        ("outfit_france_coat_female", "robe a la francaise", r"\b(?:robe [aà] la fran[cç]aise)\b"),
        ("outfit_france_coat_male", "justaucorps", r"\b(?:justaucorps)\b"),
        ("outfit_swahili_coat_female", "kanga garment", r"\b(?:kanga garment|kanga dress|khanga)\b"),
        ("outfit_swahili_coat_male", "kanzu", r"\b(?:kanzu)\b"),
        ("outfit_pacific_coat_female", "tapa skirt", r"\b(?:tapa skirt)\b"),
        ("outfit_pacific_coat_male", "tapa loincloth", r"\b(?:tapa loincloth)\b"),
        ("outfit_korea_coat_female", "hanbok chima", r"\b(?:chima|female hanbok|women's hanbok)\b|치마|여자 한복"),
        ("outfit_korea_coat_male", "hanbok durumagi", r"\b(?:durumagi|male hanbok|men's hanbok)\b|두루마기|남자 한복"),
        ("outfit_iberia_coat_female", "spanish historical dress", r"\b(?:spanish historical dress|spanish renaissance dress|mantilla dress|portuguese historical dress)\b"),
        ("outfit_iberia_coat_male", "spanish doublet", r"\b(?:spanish doublet)\b"),
        ("outfit_desert_coat_female", "haik garment", r"\b(?:haik garment|haik veil)\b"),
        ("outfit_desert_coat_male", "djellaba", r"\b(?:djellaba|jellaba)\b"),
        ("outfit_creole_coat_female", "madras dress", r"\b(?:madras dress|creole dress|tignon dress)\b"),
        ("outfit_creole_coat_male", "creole waistcoat", r"\b(?:creole waistcoat)\b"),
        ("outfit_seasia_coat_female", "kebaya", r"\b(?:kebaya)\b"),
        ("outfit_seasia_coat_male", "baju melayu", r"\b(?:baju melayu)\b"),
        ("outfit_italy_coat_female", "italian renaissance dress", r"\b(?:italian renaissance dress)\b"),
        ("outfit_italy_coat_male", "italian doublet", r"\b(?:italian doublet)\b"),
        ("outfit_tropic_coat_female", "mauritian dress", r"\b(?:mauritian dress)\b"),
        ("outfit_tropic_coat_male", "mauritian shirt", r"\b(?:mauritian shirt)\b"),
        ("outfit_ottoman_coat_female", "ferace", r"\b(?:ferace|feradje)\b"),
        ("outfit_ottoman_coat_male", "ottoman kaftan", r"\b(?:ottoman kaftan|ottoman caftan)\b"),
        ("outfit_brick_coat_female", "dutch bonnet dress", r"\b(?:dutch dress|dutch bonnet)\b"),
        ("outfit_brick_coat_male", "dutch doublet", r"\b(?:dutch doublet)\b"),
        ("outfit_hanse_coat_female", "hanseatic dress", r"\b(?:hanseatic dress)\b"),
        ("outfit_hanse_coat_male", "hanseatic tunic", r"\b(?:hanseatic tunic)\b"),
        ("outfit_nordic_coat_female", "nordic apron dress", r"\b(?:nordic apron dress|norse apron dress)\b"),
        ("outfit_nordic_coat_male", "nordic wool tunic", r"\b(?:nordic wool tunic|norse tunic)\b"),
        ("outfit_stone_coat_female", "sarafan", r"\b(?:sarafan)\b"),
        ("outfit_stone_coat_male", "russian kaftan", r"\b(?:russian kaftan|russian caftan)\b"),
        ("outfit_med_coat_female", "mediterranean shawl dress", r"\b(?:mediterranean shawl dress)\b"),
        ("outfit_med_coat_male", "mediterranean linen vest", r"\b(?:mediterranean linen vest)\b"),
    )
    # 기존 5분 수집 주기에서 매번 세 개 검색 슬롯만 순환한다.
    import time
    slot = int(time.time() // 300)
    start = (slot * 3) % len(targets)
    # 같은 등록 키로 국가별·현지 표기 검색어를 교대로 사용한다. 등록 슬롯을 새로 만들지 않는다.
    query_aliases = {
        "outfit_korea_coat_female": ("한복 치마", "female hanbok"),
        "outfit_korea_coat_male": ("조선 두루마기", "male hanbok"),
        "outfit_china_coat_female": ("汉服 襦裙", "female hanfu"),
        "outfit_china_coat_male": ("長衫", "male hanfu"),
        "outfit_malabar_coat_female": ("Indian sari", "mundum neriyathum"),
        "outfit_malabar_coat_male": ("Indian dhoti", "Kerala mundu"),
        "outfit_wafrica_coat_female": ("Nigeria iro and buba",),
        "outfit_wafrica_coat_male": ("Nigeria agbada",),
        "outfit_swahili_coat_female": ("Tanzania kanga dress", "Kenya khanga"),
        "outfit_swahili_coat_male": ("Tanzania kanzu", "Kenya kanzu"),
        "outfit_desert_coat_female": ("Algerian haik garment",),
        "outfit_desert_coat_male": ("Moroccan djellaba",),
        "outfit_colonial_coat_female": ("Mexican rebozo",),
        "outfit_colonial_coat_male": ("Peruvian poncho", "Chilean poncho"),
        "outfit_pacific_coat_female": ("Samoan tapa skirt", "Tongan tapa skirt"),
        "outfit_pacific_coat_male": ("Samoan tapa loincloth", "Tongan tapa loincloth"),
        "outfit_iberia_coat_female": ("portuguese historical dress", "spanish renaissance dress"),
    }
    cycle = slot // ((len(targets) + 2) // 3)
    targets = (targets + targets)[start:start+3]
    # 실제 Studio 수요가 있는 기존 지시서의 이스탄불 경관만 동일 CC0 수집기로 검색한다.
    # 완성 모스크 원본은 공사 중 경관의 가공 후보일 뿐 등록 승인이 아니다.
    town_directory = os.path.join(os.path.dirname(directory), "Town")
    observed = set(report.get("studioSourcePriority", {}).get("missingAssetKeys", []))
    landmark_terms = r"(?=.*(?:mosque|camii|cami|masjid))(?=.*(?:istanbul|ottoman|sultan\s+ahm[ea]d|suleymaniye|blue\s+mosque))"
    landmark_targets = [
        (name, "Istanbul mosque", landmark_terms)
        for name in ("istanbul_landmark_base", "istanbul_landmark_full")
        if "Town/" + name in observed and scene_targets.get(name) == "Town"
        and not os.path.lexists(os.path.join(town_directory, "objaverse-free-" + name + ".glb"))
        and not os.path.lexists(os.path.join(town_directory, "objaverse-free-" + name + ".glb.license.json"))
    ]
    if landmark_targets and not os.path.islink(town_directory):
        landmark = landmark_targets[slot % len(landmark_targets)]
        query_aliases[landmark[0]] = ("Sultan Ahmed Mosque", "Istanbul camii", "Ottoman mosque")
        targets = (landmark,) + targets[:2]
    # [항구 건축 우선] 가구/복장보다 문화권별 실제 건물 원본을 먼저 확보한다.
    # 지역 명칭과 건축 유형을 함께 요구하며 현대·판타지·소품은 제외한다.
    building_queries = (
        ("ottoman", "Ottoman traditional house", r"(?:ottoman|turkish).*?(?:house|mansion|townhouse)|safranbolu"),
        ("seasia", "traditional Thai stilt house", r"(?:thai|malay|indonesian|vietnamese|southeast asian).*?(?:house|dwelling)|rumah adat|rumah panggung"),
        ("desert", "traditional Moroccan riad", r"(?:moroccan|arabian|arabic|omani|yemeni|maghrebi).*?(?:house|riad|dwelling)|\briad\b"),
        ("pacific", "traditional Samoan fale", r"(?:samoan|tongan|tahitian|polynesian|fijian|hawaiian).*?(?:house|hut|fale|dwelling)"),
        ("malabar", "traditional Kerala house", r"(?:kerala|malabar|goan|sri lankan).*?(?:house|dwelling|mansion)|nalukettu"),
        ("swahili", "traditional Swahili house", r"(?:swahili|zanzibar|mombasa|kilwa).*?(?:house|dwelling|mansion)"),
        ("china", "traditional Chinese courtyard house", r"siheyuan|hutong|(?:traditional chinese|chinese traditional|chinese courtyard).*?house|四合院"),
        ("colonial", "Spanish colonial house", r"(?:spanish colonial|portuguese colonial).*?(?:house|townhouse|mansion)"),
        ("creole", "Creole cottage", r"(?:creole|caribbean colonial).*?(?:house|cottage|dwelling)"),
        ("japan", "Japanese machiya house", r"machiya|kominka|\bminka\b|(?:traditional japanese|japanese traditional).*?house|町家|古民家"),
        ("korea", "Korean hanok", r"hanok|(?:traditional korean|korean traditional).*?house|한옥|초가집"),
        ("wafrica", "West African traditional house", r"(?:sahelian|mali|west african).*?(?:house|hut|dwelling)"),
        ("italy", "Venetian Renaissance house", r"(?:venetian|renaissance italian).*?(?:house|palazzo|townhouse)"),
        ("iberia", "traditional Portuguese house", r"(?:iberian|traditional spanish|traditional portuguese).*?(?:house|townhouse)"),
        ("france", "French half timbered house", r"(?:french half.timbered|french renaissance|norman timber.framed).*?(?:house|townhouse)"),
        ("hanse", "Hanseatic brick house", r"(?:hanseatic|north german brick).*?(?:house|townhouse)"),
        ("britain", "Tudor timber house", r"(?:tudor|jacobean|english timber.framed).*?(?:house|townhouse)"),
        ("nordic", "traditional Norwegian timber house", r"(?:swedish|norwegian|danish).*?(?:traditional house|timber house|wooden cottage)"),
        ("stone", "Russian izba house", r"(?:russian traditional|russian log).*?house|\bizba\b"),
        ("brick", "Dutch canal house", r"dutch canal house|dutch gabled house|flemish gabled house"),
        ("med", "traditional Aegean house", r"(?:mediterranean traditional|aegean traditional|traditional aegean).*?(?:house|dwelling)"),
        ("tropic", "Mauritian Creole house", r"(?:mauritian|mauritius creole).*?(?:house|cottage)"),
    )
    building_targets = []
    # 이미 확보된 말리 건축 팩은 먼저 가공한다. 다른 문화권과 같은 원본을 반복 받지 않는다.
    mali_held = report.get("officialSceneSources", {}).get("mali_buildings", {}).get("state") in ("HELD_SOURCE_BYTES_VERIFIED", "EXISTING_SOURCE_REUSE_REQUIRED")
    for culture, query, terms in building_queries:
        if culture == "wafrica" and mali_held:
            continue
        for tier in (1, 2, 3):
            name = culture + "_house_" + str(tier)
            source_path = os.path.join(town_directory, "objaverse-free-" + name + ".glb")
            if scene_targets.get(name) != "Town" or any(os.path.lexists(p) for p in (source_path, source_path+".license.json")):
                continue
            building_targets.append((name, query, r"^(?!.*\b(?:modern|futuristic|fantasy|sci.fi|ai.generated|furniture|miniature|toy|interior only)\b).*?(?:"+terms+")"))
            break
    if building_targets and not os.path.islink(town_directory):
        index_start = (slot * 3) % len(building_targets)
        targets = tuple((building_targets + building_targets)[index_start:index_start+min(3,len(building_targets))])
        print("MARE_BUILDING_DATASET_PRIORITY", ",".join(row[0] for row in targets))
    if report.get("buildingSourceFocus"):
        targets = tuple(row for row in targets if scene_targets.get(row[0]) == "Town")
        if not targets:
            return
    held_uids = set()
    held_hashes = set()
    for held_directory in (directory, town_directory):
        if os.path.islink(held_directory) or not os.path.isdir(held_directory):
            continue
        for filename in sorted(os.listdir(held_directory)):
            if not re.fullmatch(r"objaverse-free-(?:outfit_[a-z]+_coat_(?:male|female)|istanbul_landmark_(?:base|full)|[a-z]+_house_[123])\.glb\.license\.json", filename):
                continue
            held_proof = os.path.join(held_directory, filename)
            held_model = held_proof.removesuffix(".license.json")
            if any(os.path.islink(p) or not os.path.isfile(p) for p in (held_proof, held_model)):
                continue
            try:
                previous = read_json(held_proof)
                if previous.get("sourceAcquisition") in ("OBJAVERSE_RESIDENT_HELD_ONLY", "OBJAVERSE_LANDMARK_HELD_ONLY", "OBJAVERSE_BUILDING_HELD_ONLY"):
                    held_uids.add(previous.get("datasetUid"))
                    held_hashes.add(previous.get("sourceSha256"))
            except (OSError, ValueError, TypeError, AttributeError):
                continue
    class DatasetRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            u = urllib.parse.urlsplit(newurl)
            if (not req.full_url.startswith("https://huggingface.co/") and
                    urllib.parse.urlsplit(req.full_url).hostname not in {"cdn-lfs.huggingface.co","cdn-lfs.hf.co","cdn-lfs-us-1.hf.co","cdn-lfs-eu-1.hf.co","cas-bridge.xethub.hf.co"}):
                raise ValueError("RESIDENT_DATASET_API_REDIRECT")
            if (u.scheme != "https" or u.username or u.password or u.port not in (None, 443)
                    or u.hostname not in {"huggingface.co","cdn-lfs.huggingface.co","cdn-lfs.hf.co",
                                          "cdn-lfs-us-1.hf.co","cdn-lfs-eu-1.hf.co","cas-bridge.xethub.hf.co"}):
                raise ValueError("RESIDENT_DATASET_REDIRECT")
            return super().redirect_request(req, fp, code, msg, headers, newurl)
    opener = urllib.request.build_opener(DatasetRedirect())
    def read_public(url, limit, compressed=False):
        with opener.open(urllib.request.Request(url, headers={"Accept-Encoding":"identity", "User-Agent":"Mare-CC0-source-discovery/1.0"}), timeout=40) as response:
            if response.status != 200:
                raise ValueError("RESIDENT_DATASET_HTTP")
            data = response.read(limit + 1)
        if not 0 < len(data) <= limit:
            raise ValueError("RESIDENT_DATASET_SIZE")
        if compressed:
            with gzip.GzipFile(fileobj=io.BytesIO(data)) as f:
                decoded = f.read(128_000_001)
            if len(decoded) > 128_000_000:
                raise ValueError("RESIDENT_DATASET_METADATA_SIZE")
            return json.loads(decoded), hashlib.sha256(data).hexdigest()
        return data
    index = None
    shards = {}
    search_filters = True
    for name, query, terms in targets:
        if report["downloadAttempts"] >= 3:
            break
        is_landmark = name in ("istanbul_landmark_base", "istanbul_landmark_full")
        is_building = bool(re.fullmatch(r"[a-z]+_house_[123]", name))
        is_town = is_landmark or is_building
        kind = "Town" if is_town else "People"
        target_directory = town_directory if is_town else directory
        rows = report.setdefault("sceneDatasetSources" if is_town else "residentDatasetSources", {})
        source = os.path.join(target_directory, "objaverse-free-" + name + ".glb")
        proof_path = source + ".license.json"
        if scene_targets.get(name) != kind or os.path.islink(target_directory) or any(os.path.lexists(p) or p in blocked_paths for p in (source, proof_path)):
            continue
        rows[name] = "NO_CC0_DATASET_MATCH"
        queries = (query,) + query_aliases.get(name, ())
        offset = (slot if is_landmark else cycle) % len(queries)
        ordered_queries = queries[offset:] + queries[:offset]
        query = ordered_queries[0]
        stage = "SEARCH"
        try:
            # 최초 검색에 결과가 없을 때만 다음 현지명으로 한 번 더 검색한다.
            # 검색 매개변수 400만 1회 복구한다. 상세 권리/원본 검증은 그대로 유지한다.
            hits = []
            for query in ordered_queries[:2]:
                params = {"type":"models","q":query}
                if search_filters:
                    params.update(downloadable="free", licenses=license_uid)
                try:
                    result = json.loads(read_public(api+"search?"+urllib.parse.urlencode(params), 2_000_000))
                except urllib.error.HTTPError as error:
                    if error.code != 400 or not search_filters:
                        raise
                    search_filters = False
                    print("MARE_DATASET_SEARCH_FILTER_RETRY")
                    result = json.loads(read_public(api+"search?"+urllib.parse.urlencode({"type":"models","q":query}), 2_000_000))
                hits = result.get("results", [])
                if not isinstance(hits, list):
                    raise ValueError("RESIDENT_DATASET_SEARCH_SCHEMA")
                if hits:
                    break
            for hit in hits[:10]:
                uid = hit.get("uid", "")
                author = (hit.get("user") or {}).get("username", "")
                if (not re.fullmatch(r"[a-f0-9]{32}", uid) or uid in held_uids
                        or not re.fullmatch(r"[A-Za-z0-9_.-]{1,100}", author)
                        or not isinstance(hit.get("name"), str) or not re.search(terms, hit["name"], re.I)):
                    continue
                stage = "CREATOR_LICENSE_DETAIL"
                detail = json.loads(read_public(api+"models/"+uid, 2_000_000))
                if (not resident_dataset_identity(detail, uid, author, terms)
                        or detail.get("isDownloadable") is not True or detail.get("isAiGenerated") is True
                        or (detail.get("license") or {}).get("uid") != license_uid
                        or (detail.get("license") or {}).get("slug") != "cc0"):
                    continue
                stage = "PINNED_DATASET_INDEX"
                if index is None:
                    index, _ = read_public(base+"object-paths.json.gz", 25_000_000, True)
                member = index.get(uid)
                if not isinstance(member, str) or not re.fullmatch(r"glbs/[0-9]{3}-[0-9]{3}/"+uid+r"\.glb", member):
                    continue
                shard = "metadata/" + member.split("/")[1] + ".json.gz"
                stage = "PINNED_DATASET_METADATA"
                if shard not in shards:
                    shards[shard] = read_public(base+shard, 40_000_000, True)
                metadata, metadata_hash = shards[shard]
                entry = metadata.get(uid)
                if not resident_dataset_identity(entry, uid, author, terms) or entry.get("license") != "cc0":
                    continue
                report["downloadAttempts"] += 1
                stage = "MODEL_DOWNLOAD"
                data = read_public(base+member, 20_000_000)
                stage = "MODEL_VALIDATION"
                digest = hashlib.sha256(data).hexdigest()
                if digest in blocked_hashes or digest in seen or digest in held_hashes or any(row.get("sourceSha256") == digest for row in registry.values()):
                    raise ValueError("RESIDENT_DATASET_DUPLICATE_OR_BLOCKED")
                geometry = inspect_held_animal_glb(data)
                doc = json.loads(data[20:20 + struct.unpack_from("<I", data, 12)[0]])
                proof = {"license":"CC0-1.0","commercialUseAllowed":True,"author":author,
                         "sourcePage":"https://sketchfab.com/3d-models/"+uid,
                         "source":base+member,"sourceAcquisition":("OBJAVERSE_BUILDING_HELD_ONLY" if is_building else "OBJAVERSE_LANDMARK_HELD_ONLY" if is_landmark else "OBJAVERSE_RESIDENT_HELD_ONLY"),
                         "sourceType":"Dataset archived GLB, not verified author upload archive",
                         "datasetRevision":revision,"datasetUid":uid,"metadataSource":base+shard,
                         "metadataSha256":metadata_hash,"metadataLicense":"cc0","publisherLicenseUid":license_uid,
                         "sourceSha256":digest,"originalSha256":digest,
                         "downloadedBlobSha":hashlib.sha1(("blob %d\0"%len(data)).encode()+data).hexdigest(),
                         "bytes":len(data),"triangles":geometry["triangles"],
                         "embeddedImageCount":len(doc.get("images",[])),
                         "candidateTargetIds":[kind+"/"+name],"historicalFitVerified":False,
                         "originalModelHandcraftedVerified":False,"visualQualityApproved":False,
                         "actualRobloxRuntimeVerified":False,"registration":"PENDING_SOURCE_AND_VISUAL_REVIEW"}
                if is_town:
                    proof["regionalAdaptationRequired"] = True
                    proof["sourceMatchMode"] = "HISTORICAL_BUILDING_REFERENCE_ONLY" if is_building else "HISTORICAL_LANDMARK_REFERENCE_ONLY"
                stage = "SOURCE_HOLD_WRITE"
                os.makedirs(target_directory, exist_ok=True)
                with open(source,"xb") as f:
                    f.write(data)
                try:
                    with open(proof_path,"x",encoding="utf-8") as f:
                        json.dump(proof,f,ensure_ascii=False,indent=2)
                        f.write("\n")
                except (OSError,ValueError):
                    os.unlink(source)
                    raise
                seen.add(digest)
                held_uids.add(uid)
                held_hashes.add(digest)
                report["newOriginals"].append(source)
                rows[name] = "HELD_SOURCE_BYTES_VERIFIED"
                print("MARE_BUILDING_DATASET_ORIGINAL_HELD" if is_building else "MARE_LANDMARK_DATASET_ORIGINAL_HELD" if is_landmark else "MARE_RESIDENT_DATASET_ORIGINAL_HELD", name, digest)
                break
        except (OSError,ValueError,TypeError,KeyError,IndexError,AttributeError,struct.error,EOFError) as error:
            rows[name] = "SOURCE_RETRY_OR_UNVERIFIED"
            http_status = error.code if isinstance(error, urllib.error.HTTPError) else None
            # URL, 토큰, 응답 본문 없이 고정 단계/오류 유형만 기존 실행 로그에 기록한다.
            print("MARE_DATASET_SOURCE_FAILURE", json.dumps({"target": name, "stage": stage,
                "errorType": type(error).__name__, "httpStatus": http_status}, sort_keys=True))
            print("MARE_LANDMARK_DATASET_SOURCE_RETRY" if is_landmark else "MARE_RESIDENT_DATASET_SOURCE_RETRY", name)
            if http_status == 400:
                break  # 최소 검색도 거절되면 이번 회차의 공급처 호출을 중단한다.
            if http_status in (429, 503):
                # 같은 공급처를 이번 회차에 반복 호출하지 않는다. Retry-After가 길면
                # 별도 영구 상태가 없는 기존 회차에서도 자동 재개를 보장하지 않는다.
                # 다음 공급처는 기존 animal_source_practice에서 계속 처리한다.
                break
        if rows[name] == "NO_CC0_DATASET_MATCH":
            print("MARE_LANDMARK_DATASET_NO_MATCH" if is_landmark else "MARE_RESIDENT_DATASET_NO_MATCH", name, query)


# [공식 무료 원본 충원] 다중 파일 glTF 원본은 원본 바이트 그대로 묶어 보류한다.
# 기존 5분 확보/저장 절차에서만 호출하며 변환·승인·등록을 주장하지 않는다.
def verify_polyhaven_source_pack(data, proof):
    asset = proof.get("publisherAssetId", "")
    if (asset not in ("wooden_crate_01", "wooden_crate_02", "chinese_stool", "chinese_cabinet", "chinese_console_table", "chinese_armchair", "chinese_screen_panels", "chinese_tea_table", "chinese_commode", "chinese_sofa", "chinese_chandelier", "wooden_lantern_01")
            or proof.get("sourceAcquisition") != "POLYHAVEN_SOURCE_PACK_HELD_ONLY"
            or proof.get("sourcePage") != "https://polyhaven.com/a/" + asset
            or proof.get("licenseEvidenceUrl") != "https://polyhaven.com/license"
            or proof.get("license") != "CC0-1.0" or proof.get("commercialUseAllowed") is not True
            or proof.get("registration") != "PENDING_SOURCE_CONVERSION_AND_VISUAL_REVIEW"
            or any(proof.get(k) is not False for k in ("registrationApproved", "visualQualityApproved", "actualRobloxRuntimeVerified"))
            or not 0 < len(data) <= 20_000_000 or proof.get("bytes") != len(data)
            or proof.get("sourceSha256") != hashlib.sha256(data).hexdigest()):
        raise ValueError("POLYHAVEN_PACK_PROOF")
    members = proof["members"]
    if not isinstance(members, dict) or not 2 <= len(members) <= 16:
        raise ValueError("POLYHAVEN_PACK_MEMBERS")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        names = z.namelist()
        if len(names) != len(set(names)) or set(names) != set(members) or sum(i.file_size for i in z.infolist()) > 19_000_000:
            raise ValueError("POLYHAVEN_PACK_LAYOUT")
        for name, row in members.items():
            if (not re.fullmatch(r"(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_.-]+\.(?:gltf|bin|png|jpg|jpeg)", name)
                    or any(part in ("", ".", "..") for part in name.split("/"))
                    or not re.fullmatch(r"https://dl\.polyhaven\.(?:org|com)/file/ph-assets/Models/[A-Za-z0-9_./-]+", row["url"])
                    or any(part in (".", "..") for part in row["url"].split("/"))
                    or not 0 < row["bytes"] <= 19_000_000 or z.getinfo(name).file_size != row["bytes"]):
                raise ValueError("POLYHAVEN_PACK_MEMBER")
            body = z.read(name)
            if hashlib.sha256(body).hexdigest() != row["sha256"] or hashlib.md5(body).hexdigest() != row["md5"]:
                raise ValueError("POLYHAVEN_PACK_HASH")
        model_name = proof["modelMember"]
        if model_name not in members or "/" in model_name or not model_name.endswith(".gltf"):
            raise ValueError("POLYHAVEN_MODEL_MEMBER")
        model = json.loads(z.read(model_name))
        if model.get("asset", {}).get("version") != "2.0" or not model.get("meshes") or not model.get("buffers"):
            raise ValueError("POLYHAVEN_GLTF")
        for item in model["buffers"] + model.get("images", []):
            uri = item.get("uri")
            if not isinstance(uri, str) or uri not in members or uri == model_name:
                raise ValueError("POLYHAVEN_EXTERNAL_RESOURCE")
    return True


def verify_ambientcg_source_pack(data, proof, material):
    if (material.get("id") != "Wood062" or material.get("license") != "CC0-1.0"
            or material.get("sourceUrl") != "https://ambientcg.com/a/Wood062"
            or material.get("licenseEvidenceUrl") != "https://docs.ambientcg.com/license/"
            or proof.get("sourceAcquisition") != "AMBIENTCG_PINNED_MATERIAL_HELD_ONLY"
            or proof.get("source") != "https://ambientcg.com/get?file=Wood062_1K-PNG.zip"
            or proof.get("sourcePage") != material["sourceUrl"] or proof.get("licenseEvidenceUrl") != material["licenseEvidenceUrl"]
            or proof.get("license") != "CC0-1.0"
            or any(proof.get(k) is not False for k in ("registrationApproved","visualQualityApproved","actualRobloxRuntimeVerified"))
            or not 0 < len(data) <= 32_000_000
            or proof.get("bytes") != len(data) or material["sourceArchiveBytes"] != len(data)
            or proof.get("sourceSha256") != material["sourceArchiveSha256"]
            or hashlib.sha256(data).hexdigest() != material["sourceArchiveSha256"]):
        raise ValueError("AMBIENTCG_PACK_PROOF")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        if len(z.namelist()) != len(set(z.namelist())) or len(z.namelist()) > 32 or sum(i.file_size for i in z.infolist()) > 100_000_000:
            raise ValueError("AMBIENTCG_PACK_LAYOUT")
        if not {"color","normal","roughness"}.issubset(material["maps"]):
            raise ValueError("AMBIENTCG_MAP_MISSING")
        for row in material["maps"].values():
            name = row["sourceArchiveEntry"]
            if not re.fullmatch(r"Wood062_1K-PNG_[A-Za-z]+\.png",name) or not 0 < row["bytes"] <= 16_000_000 or z.getinfo(name).file_size != row["bytes"]:
                raise ValueError("AMBIENTCG_MAP_LAYOUT")
            body=z.read(name)
            if not body.startswith(b"\x89PNG\r\n\x1a\n") or hashlib.sha256(body).hexdigest()!=row["sha256"]:
                raise ValueError("AMBIENTCG_MAP_HASH")
    return True


def verify_mali_building_source_pack(data, proof):
    # 원본은 보류만 한다. 압축을 실행·추출하지 않는다.
    pack_id = proof.get("publisherAssetId")
    allowed = {
        "mali_buildings": ("mali_buildings.zip", "/content/mali-buildings", "m7600"),
        "desert_castle": ("fbx-file-01.zip", "/node/193892", "unForastero"),
        "lowpoly_desert_props": ("lowpoly_desert_props.zip", "/content/lowpoly-desert-props", "iPoly3D"),
        "medieval_village_pack": ("medieval_village_pack_-_dec_2020.zip", "/content/lowpoly-medieval-village-pack", "quaternius"),
        "viking_home": ("VikingHomeLvl1.zip", "/content/viking-village-town-center-level-1", "City Building Game Art"),
        "modular_temple": ("modular_temple_collection.zip", "/content/modular-temple-3d-models", "Keith at Fertile Soil Productions"),
        "harbour_pack": ("3td_Harbor%20Pack.zip", "/content/3td-harbour-pack", "Ron Kapaun"),
    }
    filename, page, author = allowed.get(pack_id, ("", "", ""))
    if (pack_id not in allowed
            or proof.get("sourceAcquisition") != "OPENGAMEART_BUILDING_PACK_HELD_ONLY"
            or proof.get("source") != "https://opengameart.org/sites/default/files/" + filename
            or proof.get("sourcePage") != "https://opengameart.org" + page
            or proof.get("licenseEvidenceUrl") != proof.get("sourcePage")
            or proof.get("author") != author or proof.get("license") != "CC0-1.0"
            or proof.get("commercialUseAllowed") is not True or proof.get("regionalAdaptationRequired") is not True
            or any(proof.get(k) is not False for k in ("registrationApproved", "visualQualityApproved", "actualRobloxRuntimeVerified"))
            or not 0 < len(data) <= 20_000_000 or proof.get("bytes") != len(data)
            or proof.get("sourceSha256") != hashlib.sha256(data).hexdigest()
            or not re.fullmatch(r"[a-f0-9]{64}", proof.get("publisherPageSha256", ""))):
        raise ValueError("MALI_BUILDING_PACK_PROOF")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        rows = z.infolist()
        if not 1 <= len(rows) <= 512 or sum(row.file_size for row in rows) > 100_000_000:
            raise ValueError("MALI_BUILDING_PACK_BUDGET")
        if len({row.filename for row in rows}) != len(rows):
            raise ValueError("MALI_BUILDING_PACK_DUPLICATE")
        hashes = {}
        models = []
        for row in rows:
            name = row.filename
            if (row.flag_bits & 1 or ((row.external_attr >> 16) & 0o170000) not in (0, 0o100000, 0o040000)
                    or chr(92) in name or name.startswith("/") or re.match(r"^[A-Za-z]:", name)
                    or any(part in ("", ".", "..") for part in name.rstrip("/").split("/"))):
                raise ValueError("MALI_BUILDING_PACK_PATH")
            if row.is_dir():
                continue
            ext = name.rsplit(".", 1)[-1].lower()
            if ext not in ("blend", "obj", "mtl", "fbx", "dae", "glb", "gltf", "bin", "png", "jpg", "jpeg", "txt", "pdf"):
                raise ValueError("MALI_BUILDING_PACK_MEMBER_TYPE")
            hashes[name] = hashlib.sha256(z.read(row)).hexdigest()
            if ext in ("blend", "obj", "fbx", "dae", "glb", "gltf") and row.file_size > 0:
                models.append(name)
        if not models or proof.get("memberSha256") != hashes or proof.get("modelMembers") != sorted(models):
            raise ValueError("MALI_BUILDING_PACK_MODELS")
        if pack_id == "modular_temple" and not any(name.lower().endswith(".obj") for name in models):
            raise ValueError("TEMPLE_PACK_NO_OBJ_SOURCE")
        if pack_id == "harbour_pack" and not any(name.lower().endswith(".dae") for name in models):
            raise ValueError("HARBOUR_PACK_NO_DAE_SOURCE")
        if pack_id == "viking_home" and not any(name.lower().endswith(".blend") for name in models):
            raise ValueError("VIKING_PACK_NO_BLEND_SOURCE")
        if pack_id in ("lowpoly_desert_props", "medieval_village_pack") and not any(
                re.search(r"house|building|mosque|dwelling|hut|architecture|palace|riad|tavern|inn|cottage|blacksmith", name, re.I)
                for name in models):
            raise ValueError("DESERT_PACK_NO_IDENTIFIED_BUILDING")
    return True


def verify_generated_wonder_source(data, proof):
    # 외부 무료 생성형 원더는 후보 보류만 허용하며 실측 원본 또는 등록 승인으로 간주하지 않는다.
    allowed = {
        "angkor-wat-temple": ("c730d5abe5bb008f05b0de5136a33b2f5d85b3975de0afde77980bce8538691f", 3938264, 18792, "Terrain/field_angkor_jungle"),
        "parthenon-temple": ("175360ba5aa5fa11100e22b11d36658b30129a7d3ca560f7b8b50c30fa822c92", 2448796, 18992, "Terrain/field_athens_parthenon"),
    }
    slug = proof.get("publisherAssetId")
    if slug not in allowed:
        raise ValueError("WONDER_SOURCE_ID")
    artifact, size, triangles, target = allowed[slug]
    if (proof.get("sourceAcquisition") != "MINT_GENERATED_WONDER_HELD_ONLY"
            or proof.get("author") != "Mint" or proof.get("license") != "CC0-1.0"
            or proof.get("source") != "https://cdn.mint.gg/owned-artifacts/" + artifact
            or proof.get("sourcePage") != "https://mint.gg/free-3d-models/" + slug
            or proof.get("licenseEvidenceUrl") != proof.get("sourcePage")
            or proof.get("candidateTargetIds") != [target]
            or proof.get("aiGenerated") is not True or proof.get("commercialUseAllowed") is not True
            or proof.get("redistributionAllowed") is not True
            or any(proof.get(k) is not False for k in ("registrationApproved", "historicalFitVerified", "visualQualityApproved", "actualRobloxRuntimeVerified"))
            or len(data) != size or proof.get("bytes") != size
            or proof.get("sourceSha256") != hashlib.sha256(data).hexdigest()
            or not re.fullmatch(r"[a-f0-9]{64}", proof.get("publisherPageSha256", ""))):
        raise ValueError("WONDER_SOURCE_PROOF")
    geometry = inspect_held_animal_glb(data)
    if geometry["triangles"] != triangles or geometry["jointCount"] or geometry["animationCount"]:
        raise ValueError("WONDER_SOURCE_GEOMETRY")
    return True


def verify_3dassets_source(data, proof, source_row):
    # 원본 바이트와 공식 메타데이터만 검증한다. 양자화된 메시의 실제 시각/형상 검수는 별도다.
    allowed = {
        "3dassets-balance-scale": ("20814", "trading-post-and-barter-market-balance-scale-d04e210b", 67508, 1372,
                                   ["Town/veracruz_trade_1", "Town/veracruz_workshop_silver"]),
        "3dassets-prickly-pear": ("37097", "greek-island-village-and-harbour-prickly-pear-20255a64", 122584, 1200,
                                  ["Town/veracruz_workshop_cochineal"]),
        "3dassets-sugar-cone": ("21770", "survival-food-and-preservation-sugar-cone-ad4d829a", 10000, 172, ["Town/havana_stall_sugar"]),
    }
    source_id = proof.get("sourceId")
    if source_id not in allowed:
        raise ValueError("MARE_3DASSETS_ID")
    asset_id, slug, size, triangles, targets = allowed[source_id]
    page = "https://3dassets.dev/assets/" + slug
    url = "https://cdn.3dassets.dev/assets/" + asset_id + "/v1/model.glb"
    api = "https://3dassets.dev/api/v1/assets/" + slug
    if (source_row.get("id") != source_id or source_row.get("sourceUrl") != page
            or source_row.get("downloadUrl") != url or source_row.get("licenseEvidenceUrl") != page
            or source_row.get("license") != "CC0-1.0" or source_row.get("creator") != "3D Assets (AI-generated)"
            or "ROBLOX" not in source_row.get("platformTargets", [])
            or any(source_row.get(k) is not True for k in ("aiGenerated", "commercialUseAllowed", "rawRedistributionAllowed", "derivativesAllowed", "freeEditionOnly", "automaticAcquisitionWhenSelected"))
            or any(source_row.get(k) is not False for k in ("paidResourceRequired", "prefetchAllowed", "speculativeDownloadAllowed"))
            or any(source_row.get(k) for k in ("gameUseForbidden", "securityBlocked", "quarantined"))):
        raise ValueError("MARE_3DASSETS_POLICY")
    chosen = proof.get("candidateTargetIds")
    snapshot = proof.get("publisherMetadata")
    if (proof.get("sourceAcquisition") != "3DASSETS_GENERATED_PROP_HELD_ONLY"
            or proof.get("publisherAssetId") != asset_id or proof.get("source") != url
            or proof.get("sourcePage") != page or proof.get("licenseEvidenceUrl") != page
            or proof.get("metadataSource") != api or proof.get("author") != "3D Assets"
            or proof.get("license") != "CC0-1.0" or not isinstance(chosen, list) or not chosen
            or chosen != sorted(set(chosen)) or not set(chosen).issubset(targets)
            or any(proof.get(k) is not True for k in ("aiGenerated", "commercialUseAllowed", "redistributionAllowed", "regionalAdaptationRequired"))
            or any(proof.get(k) is not False for k in ("registrationApproved", "historicalFitVerified", "visualQualityApproved", "actualRobloxRuntimeVerified"))
            or not isinstance(snapshot, str) or not 0 < len(snapshot.encode("utf-8")) <= 64_000
            or proof.get("publisherMetadataSha256") != hashlib.sha256(snapshot.encode("utf-8")).hexdigest()
            or len(data) != size or proof.get("bytes") != size
            or proof.get("sourceSha256") != hashlib.sha256(data).hexdigest()
            or (source_row.get("downloadSha256") and source_row["downloadSha256"] != proof["sourceSha256"])):
        raise ValueError("MARE_3DASSETS_PROOF")
    meta = json.loads(snapshot)["data"]
    stats = meta["stats"]
    if (meta.get("id") != asset_id or meta.get("slug") != slug or meta.get("status") != "published"
            or meta.get("url") != page or meta.get("cdnUrl") != url or meta.get("aiGenerated") is not True
            or meta.get("contributor", {}).get("username") != "3dassets"
            or meta.get("contributor", {}).get("name") != "3D Assets"
            or meta.get("license", {}).get("slug") != "cc0-1.0"
            or meta.get("license", {}).get("url") != "https://creativecommons.org/publicdomain/zero/1.0/"
            or stats.get("fileSize") != size or stats.get("triangles") != triangles
            or stats.get("animations") != [] or not isinstance(meta.get("aiModel"), str)
            or not meta["aiModel"] or proof.get("aiModel") != meta["aiModel"]):
        raise ValueError("MARE_3DASSETS_METADATA")
    if (data[:4] != b"glTF" or struct.unpack_from("<II", data, 4) != (2, len(data)) or data[16:20] != b"JSON"):
        raise ValueError("MARE_3DASSETS_GLB")
    end = 20 + struct.unpack_from("<I", data, 12)[0]
    if (end % 4 or end < 24 or end + 8 > len(data) or data[end+4:end+8] != b"BIN\x00"
            or end + 8 + struct.unpack_from("<I", data, end)[0] != len(data)):
        raise ValueError("MARE_3DASSETS_CHUNKS")
    model = json.loads(data[20:end])
    buffers = model.get("buffers", [])
    if (model.get("asset", {}).get("version") != "2.0" or len(buffers) != 1
            or "uri" in buffers[0] or not 0 < buffers[0]["byteLength"] <= len(data)-end-8
            or len(data)-end-8-buffers[0]["byteLength"] > 3 or model.get("skins") or model.get("animations")
            or not model.get("meshes") or not set(model.get("extensionsRequired", [])).issubset({"KHR_mesh_quantization", "EXT_texture_webp"})):
        raise ValueError("MARE_3DASSETS_BUFFER")
    views = model.get("bufferViews", [])
    for view in views:
        start, length = view.get("byteOffset", 0), view.get("byteLength")
        if (view.get("buffer") != 0 or type(start) is not int or type(length) is not int
                or start < 0 or length <= 0 or start+length > buffers[0]["byteLength"]):
            raise ValueError("MARE_3DASSETS_VIEW")
    if any("uri" in image or type(image.get("bufferView")) is not int or not 0 <= image["bufferView"] < len(views)
           for image in model.get("images", [])):
        raise ValueError("MARE_3DASSETS_EXTERNAL_IMAGE")
    accessors = model.get("accessors", [])
    actual_triangles = 0
    for mesh in model["meshes"]:
        for primitive in mesh["primitives"]:
            position = primitive["attributes"]["POSITION"]
            index = primitive.get("indices", position)
            if (primitive.get("mode", 4) != 4 or type(position) is not int or type(index) is not int
                    or not 0 <= position < len(accessors) or not 0 <= index < len(accessors)):
                raise ValueError("MARE_3DASSETS_PRIMITIVE")
            pos, indices = accessors[position], accessors[index]
            count = indices.get("count")
            if (pos.get("type") != "VEC3" or type(count) is not int or not 0 < count <= 300_000 or count % 3
                    or (index != position and (indices.get("type") != "SCALAR" or indices.get("componentType") not in (5121, 5123, 5125)))):
                raise ValueError("MARE_3DASSETS_TRIANGLES")
            actual_triangles += count//3
    if actual_triangles != triangles or proof.get("triangles") != triangles:
        raise ValueError("MARE_3DASSETS_TRIANGLE_COUNT")
    return True


def collect_official_scene_sources(report, scene_targets, blocked_paths, blocked_hashes, registry, seen):
    # 정확한 항구 창고·시장 소품 수요에 한해서만 제작자 원본을 수급한다.
    targets = sorted("Town/" + key for key, kind in scene_targets.items()
                     if kind == "Town" and re.search(r"_(?:warehouse_stock|bld_warehouse|bld_market_stalls)$", key))
    china_ports = ("amoy", "canton", "guangzhou", "macau", "ningbo", "quanzhou", "shanghai", "fuzhou")
    china_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                           if kind == "Town" and key.startswith(tuple(port + "_" for port in china_ports))
                           and re.search(r"_(?:trade|tavern|scholar|bank|guild|diplomat|harbor)_[123]$", key))
    lantern_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                             if kind == "Town" and re.search(r"_(?:tavern|harbor|trade|guild)_[123]$", key))
    africa_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                            if kind == "Town" and re.fullmatch(r"wafrica_house_[123]", key))
    desert_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                            if kind == "Town" and re.fullmatch(r"desert_house_[123]", key))
    fortress_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                              if kind == "Town" and re.search(r"^(?:tunis|tripoli|muscat|jeddah|aden|algiers|hormuz|bahrain|basra|suez|mocha)_.*(?:fort|castle|defen|tower|wall)", key))
    europe_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                            if kind == "Town" and re.fullmatch(r"(?:britain|france|hanse|london|amsterdam|rouen)_house_[123]", key))
    nordic_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                            if kind == "Town" and re.fullmatch(r"(?:nordic|copenhagen|gothenburg)_house_[123]", key))
    # 사원 부품은 특정 문화권 완성 모델이 아닌 지상전 구조 가공 후보만 확보한다.
    temple_targets = sorted("Terrain/" + key for key, kind in scene_targets.items()
                            if kind == "Terrain" and re.fullmatch(r"field_(?:bangkok_temples|madras_temple|ningbo_temple)", key))
    harbour_targets = sorted("Town/" + key for key, kind in scene_targets.items()
                              if kind == "Town" and re.search(r"_bld_(?:dock|warehouse)$", key))
    # 등록 건축도 증빙에 실제 부족 세부 원본이 남아 있으면 기존 보완 수요로 취급한다.
    detail_targets = {}
    if any(arg.startswith("--source-only-report=") for arg in sys.argv):
        for source_id, details in (
            ("3dassets-balance-scale", (("veracruz_trade_1", "physical merchant balance scale"), ("veracruz_workshop_silver", "Verified scale"))),
            ("3dassets-prickly-pear", (("veracruz_workshop_cochineal", "Exact nopal species"),)),
            ("3dassets-sugar-cone", (("havana_stall_sugar", "Verified sugar loaves"),)),
        ):
            chosen = []
            for target, marker in details:
                key = "Town/" + target
                # 미등록 설탕 가판대의 실제 부족 원본만 수집한다.
                held = source_id == "3dassets-sugar-cone" and not registry.get(key, {}).get("assetId")
                if held and scene_targets.get(target) != "Town":
                    continue
                folder = ("inbox-hold", "Town") if held else ("town",)
                model_path = os.path.join(root, "assets", *folder, target + ".glb")
                proof_path = model_path + ".license.json"
                try:
                    if any(os.path.islink(p) or p in blocked_paths for p in (model_path, proof_path)) or not 0 < os.path.getsize(model_path) <= 20_000_000:
                        continue
                    proof = read_json(proof_path)
                    with open(model_path, "rb") as f:
                        digest = hashlib.sha256(f.read(20_000_001)).hexdigest()
                    candidate = proof.get("externalSourceCandidate", {})
                    bound = (proof.get("derived") is True and proof.get("license") == "CC0-1.0"
                             and proof.get("requiredSubjectDetailsMissing") is True
                             and proof.get("portId") == "havana" and proof.get("modelRole") == "stall_sugar"
                             and proof.get("bytes") == os.path.getsize(model_path)
                             and candidate.get("sourcePage") == "https://3dassets.dev/assets/survival-food-and-preservation-sugar-cone-ad4d829a"
                             and candidate.get("source") == "https://cdn.3dassets.dev/assets/21770/v1/model.glb"
                             and candidate.get("license") == "CC0-1.0"
                             and candidate.get("sourceDownloaded") is False) if held else registry.get(key, {}).get("sourceSha256") == digest
                    if (bound and digest == proof.get("sourceSha256")
                            and digest not in blocked_hashes and any(marker.lower() in s.lower() for s in proof.get("missingRequiredDetails", []) if isinstance(s, str))):
                        chosen.append(key)
                except (OSError, ValueError, TypeError, AttributeError):
                    continue
            if chosen:
                detail_targets[source_id] = sorted(chosen)
    if not (targets or china_targets or lantern_targets or africa_targets or desert_targets or fortress_targets or europe_targets or nordic_targets or temple_targets or harbour_targets or detail_targets):
        return
    sources = report.setdefault("officialSceneSources", {})
    # 이미 확보한 공식 원본은 슬롯·파일명이 바뀌어도 다시 받지 않는다.
    existing_urls = set()
    existing_hashes = set()
    for row in registry.values():
        if not isinstance(row, dict):
            continue
        for field in ("source", "sourceUrl", "sourcePage", "originalUrl"):
            url = row.get(field)
            if isinstance(url, str) and url.startswith("https://"):
                existing_urls.add(url)
        digest = row.get("sourceSha256")
        if isinstance(digest, str) and re.fullmatch(r"[a-f0-9]{64}", digest):
            existing_hashes.add(digest)
    # 기존 승인/보류 모델 및 팩의 출처 증빙을 실제 파일 바이트와 대조한다.
    # 원본 URL이 정확히 같은 경우에만 다운로드 전 재사용 판단; 범용 라이선스 URL은 제외.
    for relative in ("town", "interior", "inbox/Town", "inbox/Interior", "inbox-hold/Town", "inbox-hold/Interior"):
        base_dir = os.path.join(root, "assets", relative)
        if not os.path.isdir(base_dir) or os.path.islink(base_dir):
            continue
        for filename in sorted(os.listdir(base_dir)):
            if not filename.endswith(".license.json"):
                continue
            proof_path = os.path.join(base_dir, filename)
            model_path = proof_path.removesuffix(".license.json")
            if any(os.path.islink(p) or not os.path.isfile(p) or p in blocked_paths for p in (proof_path, model_path)):
                continue
            try:
                proof = read_json(proof_path)
                if proof.get("license") not in ("CC0", "CC0-1.0", "CC0 1.0 Universal"):
                    continue
                urls = {proof.get(key) for key in ("source", "sourcePage", "sourceUrl", "originalUrl")
                        if isinstance(proof.get(key), str)}
                urls = {url for url in urls if (url.startswith("https://polyhaven.com/a/")
                            or url in ("https://opengameart.org/content/mali-buildings",
                                       "https://opengameart.org/sites/default/files/mali_buildings.zip",
                                       "https://opengameart.org/node/193892",
                                       "https://opengameart.org/sites/default/files/fbx-file-01.zip",
                                       "https://opengameart.org/content/lowpoly-desert-props",
                                       "https://opengameart.org/sites/default/files/lowpoly_desert_props.zip",
                                       "https://opengameart.org/content/lowpoly-medieval-village-pack",
                                       "https://opengameart.org/sites/default/files/medieval_village_pack_-_dec_2020.zip",
                                       "https://opengameart.org/content/viking-village-town-center-level-1",
                                       "https://opengameart.org/sites/default/files/VikingHomeLvl1.zip",
                                       "https://opengameart.org/content/modular-temple-3d-models",
                                       "https://opengameart.org/sites/default/files/modular_temple_collection.zip",
                                       "https://opengameart.org/content/3td-harbour-pack",
                                       "https://opengameart.org/sites/default/files/3td_Harbor%20Pack.zip")
                            or url.startswith("https://gobkit.com/freebies/"))}
                digest = proof.get("sourceSha256") or proof.get("sha256")
                if (not urls or not isinstance(digest, str) or not re.fullmatch(r"[a-f0-9]{64}", digest)
                        or digest in blocked_hashes or not 0 < os.path.getsize(model_path) <= 20_000_000):
                    continue
                with open(model_path, "rb") as f:
                    if hashlib.sha256(f.read(20_000_001)).hexdigest() != digest:
                        continue
                existing_urls.update(urls)
                existing_hashes.add(digest)
            except (OSError, ValueError, TypeError, AttributeError):
                continue
    report["officialSourceDedupe"] = {"knownSourceUrls":len(existing_urls), "knownSourceHashes":len(existing_hashes)}
    # 기존 정기 원본 확보에서 한 회차 최대 한 개의 명시된 공방 세부 소품만 수집한다.
    # 공식 JSON과 버전 고정 GLB만 요청하고, 전체 기존 3건 한도와 보류 원장을 공유한다.
    if detail_targets:
        import http.client
        try:
            catalog = read_json("company-asset-library.json")["externalSources"]
        except (OSError, ValueError, KeyError, TypeError):
            catalog = []
        for source_id, asset_id, slug, size, triangles in (
            ("3dassets-balance-scale", "20814", "trading-post-and-barter-market-balance-scale-d04e210b", 67508, 1372),
            ("3dassets-prickly-pear", "37097", "greek-island-village-and-harbour-prickly-pear-20255a64", 122584, 1200),
            ("3dassets-sugar-cone", "21770", "survival-food-and-preservation-sugar-cone-ad4d829a", 10000, 172),
        ):
            if source_id not in detail_targets:
                continue
            directory = os.path.join(root, "assets", "inbox-hold", "Town")
            source = os.path.join(directory, source_id + ".glb")
            proof_path = source + ".license.json"
            page = "https://3dassets.dev/assets/" + slug
            url = "https://cdn.3dassets.dev/assets/" + asset_id + "/v1/model.glb"
            api = "https://3dassets.dev/api/v1/assets/" + slug
            try:
                row = next(x for x in catalog if x.get("id") == source_id)
                if (any(os.path.islink(p) or p in blocked_paths for p in (directory, os.path.dirname(directory), source, proof_path))
                        or row.get("sourceUrl") != page or row.get("downloadUrl") != url or row.get("licenseEvidenceUrl") != page
                        or row.get("license") != "CC0-1.0" or row.get("creator") != "3D Assets (AI-generated)"
                        or "ROBLOX" not in row.get("platformTargets", [])
                        or any(row.get(k) is not True for k in ("aiGenerated", "commercialUseAllowed", "rawRedistributionAllowed", "derivativesAllowed", "freeEditionOnly", "automaticAcquisitionWhenSelected"))
                        or any(row.get(k) is not False for k in ("paidResourceRequired", "prefetchAllowed", "speculativeDownloadAllowed"))
                        or any(row.get(k) for k in ("gameUseForbidden", "securityBlocked", "quarantined"))):
                    raise ValueError("MARE_3DASSETS_POLICY")
                if os.path.lexists(source) or os.path.lexists(proof_path):
                    if os.path.getsize(source) != size:
                        raise ValueError("MARE_3DASSETS_SIZE")
                    with open(source, "rb") as f:
                        data = f.read(size+1)
                    proof = read_json(proof_path)
                    verify_3dassets_source(data, proof, row)
                    if proof["sourceSha256"] in blocked_hashes:
                        raise ValueError("MARE_3DASSETS_BLOCKED")
                else:
                    if page in existing_urls or url in existing_urls or report["downloadAttempts"] >= 3:
                        continue
                    report["downloadAttempts"] += 1
                    responses = []
                    for host, request_path, limit in (("3dassets.dev", "/api/v1/assets/"+slug, 64_000),
                                                       ("cdn.3dassets.dev", "/assets/"+asset_id+"/v1/model.glb", size)):
                        conn = http.client.HTTPSConnection(host, timeout=25)
                        try:
                            conn.request("GET", request_path, headers={"User-Agent":"Mare-CC0-source-discovery/1.0", "Accept-Encoding":"identity"})
                            response = conn.getresponse()
                            if response.status != 200:
                                raise ValueError("MARE_3DASSETS_HTTP")
                            body = response.read(limit+1)
                            if not 0 < len(body) <= limit:
                                raise ValueError("MARE_3DASSETS_BYTES")
                            responses.append(body)
                            if len(responses) == 1:
                                meta = json.loads(body)["data"]
                                if (meta.get("id") != asset_id or meta.get("slug") != slug or meta.get("url") != page
                                        or meta.get("cdnUrl") != url or meta.get("status") != "published" or meta.get("aiGenerated") is not True
                                        or meta.get("license", {}).get("slug") != "cc0-1.0"
                                        or meta.get("license", {}).get("url") != "https://creativecommons.org/publicdomain/zero/1.0/"
                                        or meta.get("contributor", {}).get("username") != "3dassets"
                                        or meta.get("stats", {}).get("fileSize") != size or meta.get("stats", {}).get("triangles") != triangles):
                                    raise ValueError("MARE_3DASSETS_METADATA")
                        finally:
                            conn.close()
                    snapshot, data = responses
                    digest = hashlib.sha256(data).hexdigest()
                    if digest in blocked_hashes or digest in existing_hashes or digest in seen:
                        raise ValueError("MARE_3DASSETS_DUPLICATE_OR_BLOCKED")
                    proof = {"sourceId":source_id,"publisherAssetId":asset_id,"sourceAcquisition":"3DASSETS_GENERATED_PROP_HELD_ONLY",
                             "source":url,"sourcePage":page,"licenseEvidenceUrl":page,"metadataSource":api,
                             "publisherMetadata":snapshot.decode("utf-8"),"publisherMetadataSha256":hashlib.sha256(snapshot).hexdigest(),
                             "author":"3D Assets","license":"CC0-1.0","aiGenerated":True,"aiModel":meta["aiModel"],
                             "commercialUseAllowed":True,"redistributionAllowed":True,"regionalAdaptationRequired":True,
                             "bytes":len(data),"sourceSha256":digest,"triangles":triangles,"candidateTargetIds":detail_targets[source_id],
                             "registrationApproved":False,"historicalFitVerified":False,"visualQualityApproved":False,"actualRobloxRuntimeVerified":False}
                    verify_3dassets_source(data, proof, row)
                    os.makedirs(directory, exist_ok=True)
                    with open(source, "xb") as f:
                        f.write(data)
                    with open(proof_path, "x", encoding="utf-8") as f:
                        json.dump(proof, f, indent=2, ensure_ascii=False)
                        f.write("\n")
                    seen.add(digest)
                    report["newOriginals"].append(source)
                    print("MARE_3DASSETS_ORIGINAL_HELD", source_id, digest)
                    sources[source_id] = {"state":"HELD_SOURCE_BYTES_VERIFIED","source":source,"sourceSha256":digest,
                                          "candidateTargetIds":proof["candidateTargetIds"],"registrationApproved":False}
                    break
                sources[source_id] = {"state":"HELD_SOURCE_BYTES_VERIFIED","source":source,"sourceSha256":proof["sourceSha256"],
                                      "candidateTargetIds":proof["candidateTargetIds"],"registrationApproved":False}
            except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError, StopIteration, struct.error, http.client.HTTPException) as error:
                sources[source_id] = {"state":"SOURCE_RETRY_OR_UNVERIFIED","registrationApproved":False}
                print("MARE_3DASSETS_SOURCE_RETRY", source_id, type(error).__name__)
                # 한 후보의 실패가 다른 명시 수요를 영구 차단하지 않도록 기존 전체 상한 안에서 순환한다.
                continue

    # 공용 ambientCG 원본은 동일 체크아웃에서 검증해 재사용하고 재다운로드하지 않는다.
    # 해당 원본은 재질 후보일 뿐 메시·UV 적용/등록 승인이 아니다.
    manifest = {}
    try:
        path = "assets/roblox/common-materials-v1/manifest.json"
        manifest = json.loads(subprocess.check_output(["git", "show", "HEAD:" + path], timeout=30, stderr=subprocess.DEVNULL))
        material = next(row for row in manifest["materials"] if row["id"] == "Wood062")
        if (material["license"] != "CC0-1.0" or material["sourceFilesUnchanged"] is not True
                or material["licenseEvidenceUrl"] != "https://docs.ambientcg.com/license/"
                or material["sourceUrl"] != "https://ambientcg.com/a/Wood062"
                or not {"color","normal","roughness"}.issubset(material["maps"])):
            raise ValueError("AMBIENTCG_SOURCE_POLICY")
        for channel, row in material["maps"].items():
            file = row["path"]
            if not re.fullmatch(r"assets/roblox/common-materials-v1/sources/Wood062/[A-Za-z0-9_-]+\.png", file) or file in blocked_paths or row["sha256"] in blocked_hashes:
                raise ValueError("AMBIENTCG_SOURCE_PATH")
            size = int(subprocess.check_output(["git", "cat-file", "-s", "HEAD:" + file], timeout=30, stderr=subprocess.DEVNULL))
            if not 0 < size <= 16_000_000 or size != row["bytes"]:
                raise ValueError("AMBIENTCG_SOURCE_SIZE")
            body = subprocess.check_output(["git", "show", "HEAD:" + file], timeout=45, stderr=subprocess.DEVNULL)
            if len(body) != size or not body.startswith(b"\x89PNG\r\n\x1a\n") or hashlib.sha256(body).hexdigest() != row["sha256"]:
                raise ValueError("AMBIENTCG_SOURCE_HASH")
        sources["ambientCG"] = {"state":"EXISTING_SOURCE_MAPS_VERIFIED", "id":"Wood062",
                                "maps":material["maps"], "candidateTargetIds":targets[:12],
                                "registrationApproved":False, "nativeRuntimeVerified":False}
        print("MARE_AMBIENTCG_ORIGINAL_REUSE_VERIFIED Wood062")
    except (OSError, ValueError, KeyError, TypeError, StopIteration, subprocess.SubprocessError):
        sources["ambientCG"] = {"state":"EXISTING_SOURCE_UNAVAILABLE", "registrationApproved":False}
        print("MARE_AMBIENTCG_ORIGINAL_REUSE_UNAVAILABLE")
        # 공용 재질 바이트가 빠진 경우에만 동일 공식 원본 ZIP을 복구한다.
        # 공용 원장의 해시와 크기가 정확히 일치해야 하며, 임의 신규 재질로 바꾸지 않는다.
        if report["downloadAttempts"] < 3:
            material_dir = os.path.join(root, "assets", "inbox-hold", "Materials")
            archive_path = os.path.join(material_dir, "ambientcg-Wood062.zip")
            proof_path = archive_path + ".license.json"
            try:
                import urllib.request
                import urllib.parse
                import urllib.error
                material = next(row for row in manifest["materials"] if row["id"] == "Wood062")
                if (material["license"] != "CC0-1.0"
                        or material["sourceUrl"] != "https://ambientcg.com/a/Wood062"
                        or material["licenseEvidenceUrl"] != "https://docs.ambientcg.com/license/"
                        or material["downloadUrl"] != "https://ambientcg.com/get?file=Wood062_1K-PNG.zip"
                        or not re.fullmatch(r"[a-f0-9]{64}", material["sourceArchiveSha256"])
                        or not 0 < material["sourceArchiveBytes"] <= 32_000_000
                        or material["sourceArchiveSha256"] in blocked_hashes
                        or any(os.path.islink(p) or p in blocked_paths for p in (material_dir,archive_path,proof_path))):
                    raise ValueError("AMBIENTCG_RECOVERY_POLICY")
                if os.path.lexists(archive_path) or os.path.lexists(proof_path):
                    proof = read_json(proof_path)
                    if os.path.getsize(archive_path) != material["sourceArchiveBytes"]:
                        raise ValueError("AMBIENTCG_RECOVERY_SIZE")
                    with open(archive_path,"rb") as f:
                        data = f.read(32_000_001)
                    if not verify_ambientcg_source_pack(data,proof,material):
                        raise ValueError("AMBIENTCG_RECOVERY_PROOF")
                else:
                    report["downloadAttempts"] += 1
                    class MaterialRedirect(urllib.request.HTTPRedirectHandler):
                        def redirect_request(self, req, fp, code, msg, headers, newurl):
                            url = urllib.parse.urlsplit(newurl)
                            if (url.scheme != "https" or url.netloc not in ("ambientcg.com","download.ambientcg.com","cdn.ambientcg.com")
                                    or url.fragment or not url.path.endswith("/Wood062_1K-PNG.zip")):
                                raise ValueError("AMBIENTCG_REDIRECT_REJECTED")
                            return super().redirect_request(req,fp,code,msg,headers,newurl)
                    opener = urllib.request.build_opener(MaterialRedirect())
                    request = urllib.request.Request(material["downloadUrl"],headers={"User-Agent":"Mare-CC0-source-discovery/1.0","Accept-Encoding":"identity"})
                    with opener.open(request,timeout=40) as response:
                        if response.status != 200:
                            raise ValueError("AMBIENTCG_HTTP")
                        data = response.read(material["sourceArchiveBytes"]+1)
                    proof = {"sourceAcquisition":"AMBIENTCG_PINNED_MATERIAL_HELD_ONLY",
                             "source":material["downloadUrl"],"sourcePage":material["sourceUrl"],
                             "licenseEvidenceUrl":material["licenseEvidenceUrl"],"license":"CC0-1.0",
                             "author":"ambientCG","sourceSha256":material["sourceArchiveSha256"],
                             "bytes":material["sourceArchiveBytes"],"registrationApproved":False,
                             "visualQualityApproved":False,"actualRobloxRuntimeVerified":False}
                    verify_ambientcg_source_pack(data,proof,material)
                    os.makedirs(material_dir,exist_ok=True)
                    with open(archive_path,"xb") as f: f.write(data)
                    with open(proof_path,"x",encoding="utf-8") as f:
                        json.dump(proof,f,indent=2); f.write("\n")
                    report["newOriginals"].append(archive_path)
                sources["ambientCG"] = {"state":"HELD_PINNED_MATERIAL_BYTES_VERIFIED","source":archive_path,
                                        "sourceSha256":proof["sourceSha256"],"registrationApproved":False}
                print("MARE_AMBIENTCG_PINNED_ORIGINAL_HELD Wood062")
            except (OSError, ValueError, KeyError, TypeError, NameError, StopIteration, zipfile.BadZipFile):
                print("MARE_AMBIENTCG_PINNED_ORIGINAL_RETRY Wood062")

    import http.client
    import urllib.parse
    def read_public(url, limit):
        parsed = urllib.parse.urlsplit(url)
        if (parsed.scheme != "https" or parsed.netloc not in ("api.polyhaven.com","dl.polyhaven.org","dl.polyhaven.com")
                or parsed.fragment or parsed.query):
            raise ValueError("POLYHAVEN_HOST")
        conn = http.client.HTTPSConnection(parsed.netloc, timeout=25)
        try:
            conn.request("GET", parsed.path, headers={"User-Agent":"Mare-CC0-source-discovery/1.0 (https://github.com/hans1177/jaewoon-games; Poly Haven)", "Accept-Encoding":"identity"})
            response = conn.getresponse()
            if response.status != 200:
                raise ValueError("POLYHAVEN_HTTP_" + str(response.status))
            body = response.read(limit + 1)
            if not 0 < len(body) <= limit:
                raise ValueError("POLYHAVEN_BYTES")
            return body
        finally:
            conn.close()

    directory = os.path.join(root, "assets", "inbox-hold", "Town")
    if os.path.islink(directory) or os.path.islink(os.path.dirname(directory)):
        return
    # 같은 원본은 보관 중이면 검증만 하고 다운로드 한도를 쓰지 않는다.
    # 1회에 하나의 공식 모델 패키지, 기존 전체 회차 3건 상한 공유.
    # 서아프리카 작가의 완성 원본: 기존 3건 한도와 보류 원장만 사용한다.
    # 동일 공식 압축 원본 수집·검증 경로를 추가 문화권에도 재사용한다.
    building_packs = (
        ("mali_buildings", "/content/mali-buildings", "mali_buildings.zip", "m7600", africa_targets),
        ("desert_castle", "/node/193892", "fbx-file-01.zip", "unForastero", fortress_targets),
        ("lowpoly_desert_props", "/content/lowpoly-desert-props", "lowpoly_desert_props.zip", "iPoly3D", desert_targets),
        ("medieval_village_pack", "/content/lowpoly-medieval-village-pack", "medieval_village_pack_-_dec_2020.zip", "quaternius", europe_targets),
        ("viking_home", "/content/viking-village-town-center-level-1", "VikingHomeLvl1.zip", "City Building Game Art", nordic_targets),
        ("modular_temple", "/content/modular-temple-3d-models", "modular_temple_collection.zip", "Keith at Fertile Soil Productions", temple_targets),
        ("harbour_pack", "/content/3td-harbour-pack", "3td_Harbor%20Pack.zip", "Ron Kapaun", harbour_targets),
    )
    for pack_id, page_path, filename, author, pack_targets in building_packs:
        pack_page = "https://opengameart.org" + page_path
        archive_path = "/sites/default/files/" + filename
        pack_url = "https://opengameart.org" + archive_path
        pack_path = os.path.join(directory, "opengameart-" + pack_id + ".zip")
        pack_proof = pack_path + ".license.json"
        if (pack_targets and not any(p in blocked_paths or os.path.islink(p) for p in (pack_path, pack_proof))
                and not any(row.get("source") in (pack_page, pack_url) for row in registry.values() if isinstance(row, dict))):
            try:
                if os.path.lexists(pack_path) or os.path.lexists(pack_proof):
                    if not 0 < os.path.getsize(pack_path) <= 20_000_000:
                        raise ValueError("MALI_BUILDING_PACK_SIZE")
                    with open(pack_path, "rb") as f:
                        data = f.read(20_000_001)
                    proof = read_json(pack_proof)
                    verify_mali_building_source_pack(data, proof)
                    if proof["sourceSha256"] in blocked_hashes or set(proof["memberSha256"].values()) & blocked_hashes:
                        raise ValueError("MALI_BUILDING_PACK_BLOCKED")
                    sources[pack_id] = {"state":"HELD_SOURCE_BYTES_VERIFIED","source":pack_path,
                                                  "sourceSha256":proof["sourceSha256"],"candidateTargetIds":pack_targets,
                                                  "registrationApproved":False}
                elif pack_page in existing_urls or pack_url in existing_urls:
                    sources[pack_id] = {"state":"EXISTING_SOURCE_REUSE_REQUIRED","registrationApproved":False}
                    print("MARE_OFFICIAL_SOURCE_DUPLICATE_SKIP", pack_id)
                elif report["downloadAttempts"] < 3:
                    report["downloadAttempts"] += 1
                    conn = http.client.HTTPSConnection("opengameart.org", timeout=30)
                    try:
                        conn.request("GET", page_path, headers={"User-Agent":"Mare-CC0-source-discovery/1.0","Accept-Encoding":"identity"})
                        response = conn.getresponse()
                        if response.status != 200:
                            raise ValueError("MALI_PUBLISHER_PAGE_HTTP")
                        page = response.read(2_000_001)
                    finally:
                        conn.close()
                    if (not 0 < len(page) <= 2_000_000 or not all(s in page.lower() for s in
                            (author.lower().encode(), b"cc0", b"3d", archive_path.lower().encode()))):
                        raise ValueError("MALI_PUBLISHER_LICENSE_OR_URL")
                    conn = http.client.HTTPSConnection("opengameart.org", timeout=40)
                    try:
                        conn.request("GET", archive_path, headers={"User-Agent":"Mare-CC0-source-discovery/1.0","Accept-Encoding":"identity"})
                        response = conn.getresponse()
                        if response.status != 200:
                            raise ValueError("MALI_SOURCE_HTTP")
                        data = response.read(20_000_001)
                    finally:
                        conn.close()
                    digest = hashlib.sha256(data).hexdigest()
                    if not 0 < len(data) <= 20_000_000 or digest in blocked_hashes or digest in seen or digest in existing_hashes:
                        raise ValueError("MALI_SOURCE_BYTES_OR_DUPLICATE")
                    with zipfile.ZipFile(io.BytesIO(data)) as z:
                        rows = z.infolist()
                        if len(rows) > 512 or sum(row.file_size for row in rows) > 100_000_000:
                            raise ValueError("MALI_BUILDING_PACK_BUDGET")
                        hashes = {row.filename:hashlib.sha256(z.read(row)).hexdigest() for row in rows if not row.is_dir()}
                        models = sorted(row.filename for row in rows if not row.is_dir() and row.file_size > 0
                                        and row.filename.rsplit(".",1)[-1].lower() in ("blend","obj","fbx","dae","glb","gltf"))
                    if set(hashes.values()) & blocked_hashes:
                        raise ValueError("MALI_BUILDING_PACK_BLOCKED")
                    proof = {"publisherAssetId":pack_id,"sourceAcquisition":"OPENGAMEART_BUILDING_PACK_HELD_ONLY",
                             "source":pack_url,"sourcePage":pack_page,"licenseEvidenceUrl":pack_page,
                             "author":author,"license":"CC0-1.0","commercialUseAllowed":True,
                             "publisherPageSha256":hashlib.sha256(page).hexdigest(),"sourceSha256":digest,"bytes":len(data),
                             "memberSha256":hashes,"modelMembers":models,"candidateTargetIds":pack_targets,
                             "regionalAdaptationRequired":True,"registrationApproved":False,
                             "visualQualityApproved":False,"actualRobloxRuntimeVerified":False}
                    verify_mali_building_source_pack(data, proof)
                    os.makedirs(directory, exist_ok=True)
                    with open(pack_path,"xb") as f:
                        f.write(data)
                    with open(pack_proof,"x",encoding="utf-8") as f:
                        json.dump(proof,f,ensure_ascii=False,indent=2)
                        f.write("\n")
                    seen.add(digest)
                    report["newOriginals"].append(pack_path)
                    sources[pack_id] = {"state":"HELD_SOURCE_BYTES_VERIFIED","source":pack_path,
                                                  "sourceSha256":digest,"candidateTargetIds":pack_targets,"registrationApproved":False}
                    print("MARE_OPENGAMEART_BUILDING_ORIGINAL_HELD",pack_id,digest,len(models))
            except (OSError, ValueError, TypeError, KeyError, RuntimeError, http.client.HTTPException, zipfile.BadZipFile) as error:
                sources[pack_id] = {"state":"SOURCE_RETRY_OR_UNVERIFIED","registrationApproved":False}
                print("MARE_OPENGAMEART_BUILDING_SOURCE_RETRY",pack_id,type(error).__name__)

    # 오너 지시: 이미 무료 공개된 생성형 원더만 보류 수집. 유료 생성 호출은 하지 않는다.
    wonder_dir = os.path.join(root, "assets", "inbox-hold", "Terrain")
    wonder_sources = (
        ("angkor-wat-temple", "c730d5abe5bb008f05b0de5136a33b2f5d85b3975de0afde77980bce8538691f", 3938264, "field_angkor_jungle"),
        ("parthenon-temple", "175360ba5aa5fa11100e22b11d36658b30129a7d3ca560f7b8b50c30fa822c92", 2448796, "field_athens_parthenon"),
    )
    for slug, artifact, size, target in wonder_sources:
        if scene_targets.get(target) != "Terrain":
            continue
        source = os.path.join(wonder_dir, "mint-generated-" + slug + ".glb")
        proof_path = source + ".license.json"
        page_url = "https://mint.gg/free-3d-models/" + slug
        source_url = "https://cdn.mint.gg/owned-artifacts/" + artifact
        if any(p in blocked_paths or os.path.islink(p) for p in (os.path.dirname(wonder_dir), wonder_dir, source, proof_path)):
            continue
        try:
            if os.path.lexists(source) or os.path.lexists(proof_path):
                if os.path.getsize(source) != size:
                    raise ValueError("WONDER_SOURCE_SIZE")
                with open(source, "rb") as f:
                    data = f.read(size + 1)
                proof = read_json(proof_path)
                verify_generated_wonder_source(data, proof)
                if proof["sourceSha256"] in blocked_hashes:
                    raise ValueError("WONDER_SOURCE_BLOCKED")
            else:
                if page_url in existing_urls or source_url in existing_urls or report["downloadAttempts"] >= 3:
                    continue
                report["downloadAttempts"] += 1
                responses = []
                for host, path, limit in (("mint.gg", "/free-3d-models/" + slug, 2_000_000),
                                          ("cdn.mint.gg", "/owned-artifacts/" + artifact, size)):
                    conn = http.client.HTTPSConnection(host, timeout=30)
                    try:
                        conn.request("GET", path, headers={"User-Agent":"Mare-CC0-source-discovery/1.0","Accept-Encoding":"identity"})
                        response = conn.getresponse()
                        if response.status != 200:
                            raise ValueError("WONDER_SOURCE_HTTP")
                        body = response.read(limit + 1)
                        if not 0 < len(body) <= limit:
                            raise ValueError("WONDER_SOURCE_SIZE")
                        responses.append(body)
                        if len(responses) == 1 and not all(marker in body.lower() for marker in
                            (b"cc0", b"generated with mint modeler", b"redistribute", artifact.encode())):
                            raise ValueError("WONDER_SOURCE_LICENSE_OR_PROVENANCE")
                    finally:
                        conn.close()
                page, data = responses
                digest = hashlib.sha256(data).hexdigest()
                if digest in blocked_hashes or digest in existing_hashes or digest in seen:
                    raise ValueError("WONDER_SOURCE_DUPLICATE_OR_BLOCKED")
                proof = {"publisherAssetId":slug,"sourceAcquisition":"MINT_GENERATED_WONDER_HELD_ONLY",
                         "source":source_url,"sourcePage":page_url,"licenseEvidenceUrl":page_url,
                         "author":"Mint","license":"CC0-1.0","aiGenerated":True,"commercialUseAllowed":True,
                         "redistributionAllowed":True,"bytes":len(data),"sourceSha256":digest,
                         "publisherPageSha256":hashlib.sha256(page).hexdigest(),"candidateTargetIds":["Terrain/"+target],
                         "registrationApproved":False,"historicalFitVerified":False,"visualQualityApproved":False,
                         "actualRobloxRuntimeVerified":False}
                verify_generated_wonder_source(data, proof)
                os.makedirs(wonder_dir, exist_ok=True)
                with open(source, "xb") as f:
                    f.write(data)
                with open(proof_path, "x", encoding="utf-8") as f:
                    json.dump(proof, f, indent=2)
                    f.write("\n")
                seen.add(digest)
                report["newOriginals"].append(source)
                print("MARE_GENERATED_WONDER_HELD", slug, digest)
            sources[slug] = {"state":"HELD_SOURCE_BYTES_VERIFIED","source":source,"sourceSha256":proof["sourceSha256"],
                             "candidateTargetIds":["Terrain/"+target],"aiGenerated":True,"registrationApproved":False}
        except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error, http.client.HTTPException) as error:
            sources[slug] = {"state":"SOURCE_RETRY_OR_UNVERIFIED","registrationApproved":False}
            print("MARE_GENERATED_WONDER_SOURCE_RETRY", slug, type(error).__name__)

    # 건축 부족 중에는 소품 신규 다운로드를 보류한다. 보관 원본은 그대로 보존한다.
    building_missing = any(kind == "Town" and re.fullmatch(r"[a-z]+_house_[123]", key)
                           for key, kind in scene_targets.items())
    if building_missing:
        print("MARE_BUILDING_PRIORITY_PROP_DOWNLOAD_DEFERRED")
        return
    # 후보는 해당 문화권 시설의 실내 가공 원본이다. 건물 등록으로 계산하지 않는다.
    candidates = [
        ("chinese_stool", china_targets, "Kirill Sannikov"),
        ("chinese_cabinet", china_targets, "Kirill Sannikov"),
        ("chinese_console_table", china_targets, "Kirill Sannikov"),
        ("chinese_armchair", china_targets, "Kirill Sannikov"),
        ("chinese_screen_panels", china_targets, "Kirill Sannikov"),
        ("chinese_tea_table", china_targets, "Kirill Sannikov"),
        ("chinese_commode", china_targets, "Kirill Sannikov"),
        ("chinese_sofa", china_targets, "Kirill Sannikov"),
        ("chinese_chandelier", china_targets, "Kirill Sannikov"),
        ("wooden_lantern_01", lantern_targets, "James Ray Cock"),
        ("wooden_crate_01", targets, "Poly Haven (individual creator verification pending)"),
        ("wooden_crate_02", targets, "Poly Haven (individual creator verification pending)"),
    ]
    import time
    offset = int(time.time() // 300) % len(candidates)
    for asset, asset_targets, author in candidates[offset:] + candidates[:offset]:
        if not asset_targets:
            continue
        source_directory = directory if asset.startswith("wooden_crate_") else os.path.join(root, "assets", "inbox-hold", "Interior")
        if os.path.islink(source_directory):
            continue
        source = os.path.join(source_directory, "polyhaven-free-" + asset + ".zip")
        proof_path = source + ".license.json"
        if any(p in blocked_paths or os.path.islink(p) for p in (source, proof_path)):
            continue
        if os.path.lexists(source) or os.path.lexists(proof_path):
            try:
                proof = read_json(proof_path)
                if os.path.getsize(source) > 20_000_000:
                    raise ValueError("POLYHAVEN_PACK_SIZE")
                with open(source,"rb") as f:
                    data = f.read(20_000_001)
                verify_polyhaven_source_pack(data, proof)
                if proof["publisherAssetId"] != asset or proof["sourceSha256"] in blocked_hashes or any(m["sha256"] in blocked_hashes for m in proof["members"].values()):
                    raise ValueError("POLYHAVEN_BLOCKED")
                sources[asset] = {"state":"HELD_SOURCE_BYTES_VERIFIED", "source":source,
                                  "sourceSha256":proof["sourceSha256"], "candidateTargetIds":asset_targets[:12],
                                  "registrationApproved":False}
            except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile):
                sources[asset] = {"state":"HELD_SOURCE_UNVERIFIED", "registrationApproved":False}
            continue
        if report["downloadAttempts"] >= 3:
            break
        # 기존 저장소/등록 원장에 동일 제작자 원본이 있다면 신규 확보하지 않는다.
        if "https://polyhaven.com/a/" + asset in existing_urls:
            sources[asset] = {"state":"EXISTING_SOURCE_REUSE_REQUIRED","registrationApproved":False}
            print("MARE_OFFICIAL_SOURCE_DUPLICATE_SKIP", asset)
            continue
        report["downloadAttempts"] += 1
        stage = "FILE_CATALOG"
        try:
            raw = read_public("https://api.polyhaven.com/files/" + asset, 2_000_000)
            entry = json.loads(raw)["gltf"]["1k"]["gltf"]
            model_name = entry["url"].rsplit("/",1)[-1]
            files = {model_name:entry, **entry["include"]}
            if not 2 <= len(files) <= 16:
                raise ValueError("POLYHAVEN_INCLUDE_COUNT")
            if sum(row["size"] for row in files.values()) > 19_000_000:
                raise ValueError("POLYHAVEN_PACK_SIZE")
            stage = "SOURCE_BYTES"
            members = {}
            packed = io.BytesIO()
            with zipfile.ZipFile(packed,"w",compression=zipfile.ZIP_DEFLATED) as z:
                for name, row in sorted(files.items()):
                    url, size, md5 = row["url"], row["size"], row["md5"]
                    if (not re.fullmatch(r"(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_.-]+\.(?:gltf|bin|png|jpg|jpeg)",name)
                            or any(part in (".","..","") for part in name.split("/"))
                            or not re.fullmatch(r"https://dl\.polyhaven\.(?:org|com)/file/ph-assets/Models/[A-Za-z0-9_./-]+",url)
                            or any(part in (".","..") for part in url.split("/"))
                            or type(size) is not int or not 0 < size <= 19_000_000
                            or not re.fullmatch(r"[a-fA-F0-9]{32}",md5)):
                        raise ValueError("POLYHAVEN_FILE_METADATA")
                    body = read_public(url,size)
                    digest = hashlib.sha256(body).hexdigest()
                    if len(body) != size or hashlib.md5(body).hexdigest() != md5.lower() or digest in blocked_hashes:
                        raise ValueError("POLYHAVEN_FILE_HASH")
                    z.writestr(name,body)
                    members[name] = {"url":url,"bytes":size,"md5":md5.lower(),"sha256":digest}
            data = packed.getvalue()
            digest = hashlib.sha256(data).hexdigest()
            if digest in blocked_hashes or digest in seen or digest in existing_hashes:
                raise ValueError("POLYHAVEN_PACK_DUPLICATE")
            proof = {"publisherAssetId":asset,"sourceAcquisition":"POLYHAVEN_SOURCE_PACK_HELD_ONLY",
                     "source":"https://polyhaven.com/a/"+asset,"sourcePage":"https://polyhaven.com/a/"+asset,
                     "author":author,
                     "apiCredit":"Powered by Poly Haven","license":"CC0-1.0","commercialUseAllowed":True,
                     "licenseEvidenceUrl":"https://polyhaven.com/license","sourceSha256":digest,"bytes":len(data),
                     "publisherManifestSha256":hashlib.sha256(raw).hexdigest(),"modelMember":model_name,"members":members,
                     "candidateTargetIds":asset_targets[:12],"regionalAdaptationRequired":True,
                     "registration":"PENDING_SOURCE_CONVERSION_AND_VISUAL_REVIEW","registrationApproved":False,
                     "visualQualityApproved":False,"actualRobloxRuntimeVerified":False}
            stage = "PACK_VALIDATION"
            verify_polyhaven_source_pack(data,proof)
            os.makedirs(source_directory,exist_ok=True)
            with open(source,"xb") as f:
                f.write(data)
            with open(proof_path,"x",encoding="utf-8") as f:
                json.dump(proof,f,ensure_ascii=False,indent=2)
                f.write("\n")
            seen.add(digest)
            report["newOriginals"].append(source)
            sources[asset] = {"state":"HELD_SOURCE_BYTES_VERIFIED","source":source,"sourceSha256":digest,
                              "candidateTargetIds":asset_targets[:12],"registrationApproved":False}
            print("MARE_POLYHAVEN_ORIGINAL_HELD",asset,digest)
        except (OSError, ValueError, TypeError, KeyError, AttributeError, http.client.HTTPException, zipfile.BadZipFile) as error:
            sources[asset] = {"state":"SOURCE_RETRY_OR_UNVERIFIED","stage":stage,"registrationApproved":False}
            print("MARE_POLYHAVEN_SOURCE_RETRY",asset,stage,type(error).__name__)
        break


# [공식 모션 원본] 기존 확보 55종과 단검 찌르기를 제외한 고정 원본 후보.
def mesh2motion_motion_sources():
    return {
        "human/kick-front": ("3784d765da9ab028ee668710f66d82517793e829", 60112),
        "dragon/attack": ("d6a386bc4ca91761c6fcd6113821c7b1483c1aef", 93196),
        "horse/turn-right": ("d9142746a923cf6d5ccf4465a89c8fc78ee9be65", 72396),
        "human/attack-ground-pound": ("e9d4c4c7c7e275796a4e6a4c0bbf4a7b604fdba5", 68092),
        "bird/glide": ("e615e2aecf6aa86c2571a68b4a022708f45cdf50", 50760),
        "fox/howl": ("734f8fba2918e0ae8b7f22eed373f71a1ef75602", 53392),
        "human/kick-spin": ("a077ff16bb9ef598b5d32036d2a25b09b7a5a99c", 65620),
        "dragon/fly-flap": ("0f5e835b9b35b849fdcbc410f41151e8a1b21dce", 91036),
        "horse/trot": ("99d812d680f43d86b2566b1dceb1844d1420f27e", 54680),
        "human/fighting-left-jab": ("0e7c7c9ea786a1f311d25613b2eff501fd865c3a", 61024),
        "bird/walk": ("c5cf5763d4551cc0c7747533413d4e8669f9a045", 50332),
        "fox/swim": ("bf4488c92ae1df98086a890d64961bd0e527e420", 49748),
        "human/fighting-right-jab": ("204b74c10b335aa3c229de18c298f46b76a6f7d5", 58632),
        "dragon/fly-glide": ("0c2f7a07fdc2a0c0b5978821ca61a90955879460", 92244),
        "horse/headbut": ("cdcbbcea44543aae6e3971ee20f0922fbdc1031e", 54248),
        "human/punch-cross": ("dddf7ac09f6df1e3219de5053f9d07763537d21f", 60808),
        "dragon/take-off": ("c442d33ebf13d91aedb30c6317b806834b61f6b3", 110412),
        "fox/sit": ("a498fd96c718f6550b6ac690cafedd45abe40ee7", 50272),
        "human/death-a": ("ca9410e2c4715dd2acd95dde19d411a3be4cb3c1", 72068),
        "dragon/land": ("b3400694cf0528bc7d1d41fadc397bd72c2c1cc5", 110080),
        "bird/death": ("f368921999f5fbd6020caa564f40ff2400566aae", 56812),
        "human/death-b": ("6e1a4a5b41c114c332ad9d805d69bee2a64f0858", 64888),
        "dragon/hurt": ("fba011c2b604c3f26d9da0efda9cb2ce02aeb7cc", 90076),
        "horse/death": ("1cc0a51989e159a54adacceeeb111d956a50dcb7", 56752),
        "human/death-spin-rm": ("2b84d87fce3042189db3db1390543cbc90ffc497", 80848),
        "dragon/death": ("9f39763822a6a083130b260e77725f928c7815f4", 106556),
        "fox/death": ("8efd7b83de61b3635e21b4cd6369189cb865a91f", 54740),
        "human/dual-wield-combo": ("b650a838ea3b1c417f4b79ee59b4e778ef0bdff5", 65220),
        "dragon/walk": ("3c1e11809f36170231bfbc557168d1fbf1065426", 89816),
        "fox/sleep": ("5dd08575fe185ddb1a920f9a067c5ca60f59e648", 53936),
        "human/dual-wield-cross-slash": ("c227d68f92200f40058cab71c05f708436390484", 62216),
        "dragon/idle": ("809b97720e620520820d65d0d163169d3831b578", 88880),
        "human/climb-ladder": ("2241c0b6c9d237ec13349c7f0df6ec62bae61d17", 82852),
        "human/climb-wall": ("2f38e63f8d7e2d3190da35bb28f640794c0bf5cb", 71096),
        "human/pick-up": ("229f8880618c2b8dc57fe8604de4bbb4eb990f8d", 64636),
        "human/crouch-walk": ("06ebc2ceee72dcede5ae9b754075f05749a09fbe", 63560),
        "human/chop-tree": ("5783762eb565ab3b90cd96d5742adcb80384ee2a", 61052),
        "human/power-burst": ("39f2a38196e2e28346c6b2cb4e73a3901e32b8fd", 82168),
        "human/levitate-entrance": ("815f3802631209e4347583a4246bbad66c8c6cd9", 60636),
        "human/meditate": ("fe539d9bd2f90e17115a2090034d8d43ab2e664f", 58416),
        "human/bow-pull-hold": ("75ddcc8a707994d179db836e6ed9b3ceb8bdecab", 56348),
        "human/hit-head": ("dfe8313f86be1b292957bf83c59820db3c4971fd", 60372),
        "human/hit-chest": ("bf6a7996badcd82aaa3bd36ceece4cca9f0fba86", 58792),
        # [추가 종별 모션] 기존 확보 및 병합 대기 원본 제외.
        "kaiju/attack": ("eee2c1a0d542bc26f82acec5ac4cbf924e45a29d", 59140),
        "kaiju/death": ("ffe69897bcedaaf72df011377fe8af5f2f337f4f", 71696),
        "kaiju/hit": ("2d06dbf0c1d754632856feb2b5a0f315cb1c43ed", 54872),
        "kaiju/idle": ("d9d9b499b28ac2bfa63f72a4ee8ea0d5a060ea83", 60540),
        "kaiju/roar": ("487696d9690b62f43cc8e3d197b2bc1179675dfd", 78936),
        "kaiju/swim": ("b1e9ebf2dc998728a4705122944f198a2b455cce", 64744),
        "kaiju/tail-attack": ("76729a9b251a1cd3070ce1f006d1913aa49b311a", 66372),
        "kaiju/walk": ("3642bb00824d6e622375b71bfbe14a290b0e0720", 68468),
        "shark/bite": ("0218c40ccd529e395716bc81d733053b2ce68129", 33288),
        "shark/dead-floating": ("b45adbd73ca7952bb028e43b5ff292d9ea11733e", 31428),
        "shark/hit": ("8dc99ad4a058b6b89af3cacc98252c6765d59b60", 29604),
        "shark/idle": ("1a5ab01678af9cf886f5752a7e8341771faf7c25", 31548),
        "shark/swim-vertical": ("e56ce94a0e1dadf8d118c5b5ccefb8b837b04dfb", 33904),
        "snake/coiled": ("75d9b17d566840b04cf46f49747b7e3bfb1f356a", 30608),
        "snake/death": ("c446c4f20cf79e089ffdfc53d24699acb28728be", 30140),
        "snake/hit": ("a5935a62b5178110d99182adae1afe5297e91e66", 27804),
        "snake/idle": ("862bc6fadf0ffcedff5c8ec20cd6a8552cd3c8af", 33272),
        "spider/bite": ("a337e62f05c601556df8f876811aad10f6dcf35b", 51572),
        "spider/eating": ("6fc259314bb7ab9cd51f413de70382eae0eef5e2", 57576),
        "spider/hit": ("9c6ee5998f19bc40a52a6cc04d2314f6d6224e80", 49832),
        "spider/idle": ("29757e8063ad1f9062f4c7d2b02098ee5f259241", 62652),
        "spider/threat-display": ("f226140a45dbb3565a03078d5749bdceaadb171d", 62232),
        # [주민 생활·휴식]
        "human/consume": ("738d97420f0b294f5be8a7aa3054d48aae8890ec", 63132),
        "human/kneel": ("6bb1e41a407754c8a904f6340965b98ae08cc5bc", 64708),
        "human/laytoidle": ("021040c4a4388aef9c12842aa3537119599c4b9c", 67652),
        "human/sleeping": ("320c35e5f2f46af59d09b30fb43a4653973f4c3f", 58340),
        "human/sit-ground-idle": ("9b4cd56cc3a0834e815da8e30dc0621d028e2728", 60444),
        "human/sitting-enter": ("3e54fe61b484dcc2e18ef3c241276f92c8b76acc", 69792),
        "human/sitting-exit": ("29de0b6a2bbc374d7b0c985f18488f6dbeff58bb", 66940),
        "human/sitting-idle": ("4a144b4496ac9db7de4ee72ca0d689ffae6b7e30", 59580),
        "human/pickup-table": ("df988ead47299ede8e5291994912943d45251b44", 59980),
        "human/open-door": ("49a574af1bf52dd60e1f58d76c51695ec221f273", 74556),
        "human/knock": ("6b8b63e2e5721caa470a1a32a37e9554313277c8", 62616),
        "human/interact": ("5bbe10c2b534fbee6e26b050389e80da9b6d05d8", 62060),
        "human/push": ("2963dc37718486496476fbf6019058c91eabb6cd", 66512),
        "human/shovel-dig": ("f64ad60e499edea084eebe58b9507a8a153a8ae8", 67600),
        # [주민 교류·감정]
        "human/angry": ("e370dcd66e413df3c8a0e9b1a3aa8755d56ac8fa", 59040),
        "human/bow": ("35e20151e67fd833ec29bb91d61821cf0907ee5f", 60292),
        "human/clapping": ("3acceec5556502dffad90a774602a16e8b37d270", 61608),
        "human/confused": ("d31c51cf64caa012354e148e8f2ac6676d867f62", 68444),
        "human/dizzy": ("e489ea995dcc94860537e79e218bb74ba1cef7fd", 62984),
        "human/greeting": ("866d4d5eb1d1ffd21705fb4514d5dd94f9581b98", 74420),
        "human/head-nod": ("c08a26dab316d007855878712cb8ca4654824e36", 56680),
        "human/idle-foldarms": ("ff918d2ddbd4b2c23507e4aabdd787c3acf71056", 60384),
        "human/idle-listening": ("af33a7e11ef4b17e2d5057809c5f57b62c547360", 60600),
        "human/reject": ("c99d757b5195214b4126959d1f563050e59b7831", 69380),
        "human/shiver": ("4e09cd06252247e5655d940e2714c5b7bc05148a", 56928),
        "human/sit-ground-crying": ("ad0bedfd85f2e69cd40eb36c2ca9b57c4a6e95dd", 60004),
        "human/sitting-talking": ("130d0ff4cd811f41d3912e472d6f3f8092e733b0", 69964),
        "human/sitting-writing": ("65dc839ba97479e2ab32f0b5179b6e433f319d02", 60896),
        "human/tired-hunched": ("0cc54b2fd403c48ae8efd906dd1d7151be4e6d3e", 58672),
        "human/tired-kneeling": ("c8825ab5baa466b5626811d0442fda1c42b8b0c0", 59016),
        "human/yes": ("a414b008d5e5a9aead92bd3f1deca2d58cc4c0a2", 63532),
        "human/victory-fist-pump": ("7e1befe0ed29a48e19fab64cb2fd7c33ced9d8e4", 66484),
        # [주민 직업·취미]
        "human/idle-lantern": ("3b929fd2efcf7a7137ad8a474117fa0d211f5909", 61264),
        "human/idle-torch": ("b3642020b38bbba5e7396fbb0aab92fb07b12d49", 61148),
        "human/drumming": ("2f1425469a29b9d7930aaecd60572a3504c96a8f", 65516),
        "human/guitar-playing": ("45acb52291190681f4cd4d81289345606b1e6b94", 70188),
        "human/singing": ("501cdde65956bdaad89fc72324f7b6830b39b8ce", 70568),
        "human/dance-simple": ("8ad06eb158315badf7582e1ab3d3a8b51bd003cd", 60148),
        "human/dance-arm-pump": ("ed063c2299786ff8e8cad89a1ea5de9b3a31fc18", 63360),
        "human/dance-charleston": ("cebd6a68a16a53fca7654e33e54c06b13a7cd1ae", 63876),
        "human/dance-body-roll": ("bb6c3a6d0a45e13dd17e4e4543832b277a7c208e", 94392),
        "human/dance-reach-hip": ("b37c36137a0320c46aef1b0edd498e97188f5d96", 74376),
        "human/pray": ("8eb785d0369bb27551723af281769ee4f4fc8c0b", 58340),
        "human/rope-pull": ("1572dad124bd17c78b93f6e2491c8e0ec45756c9", 62748),
        "human/mount-idle": ("d06ba3162c0aa9059786f6e2b330f06b52ebc3a8", 56324),
        # [주민 이동·상태]
        "human/idle-a": ("accbff27c1f92f08d322bb6cb951cae0278fb1c7", 61684),
        "human/idle-subtle": ("0a163dc71ec71ec94f7efc461d27b631480f564f", 60440),
        "human/idle-hurt": ("afb0d802d22459ec971a881b2e4787da2fcd8359", 62908),
        "human/idle-shakeoff": ("1ef7453ecdee800aa9625453a58318d9231f218f", 62420),
        "human/crawl": ("1c36d2335ada9d79380b6d5e0e6763cc42246484", 63844),
        "human/crouch-idle": ("68fb2a5e7e981e0ec2d683bee1f169464788bf73", 66396),
        "human/jog": ("8c9913fc04ccb1de5b20cd00aefb543ee7d7dc62", 59744),
        "human/run-female": ("bc11a49e4c38d18ef5a3e5fb7d834f2244fad7ad", 58912),
        "human/walk-backwards": ("9665be8cb78a283cc1c9fc8da22e1617a134bfea", 60316),
        "human/walk-cautious": ("631059484641dc63e2ce92216fc13ed5238b7f3b", 70720),
        "human/walk-female": ("c9141162ea7ca2a3a7fa56f433949b9aa1b17ecc", 64944),
        "human/walk-formal": ("b744f8fb9a0fe1feb00cd6f6793b79ce8ef5d010", 61740),
        "human/walk-happy": ("fa53db3f9bfa0c16db25f4d34ae9292d12dd9599", 60012),
        "human/walk-injured": ("43cb0ba834e27ed78b61c0271f2a46821fedbbaf", 65016),
        "human/walk-large": ("d264db02884148c1d912f6e1ceac92bd778b7564", 61768),
        "human/walk-relaxed": ("45e996baa83b5840732aa5ce094ca97cc413ae33", 61260),
        "human/walk-stealth": ("be8a85411fc87117ffafa5a9f7e88fc92575b59f", 60724),
        "human/swim-2": ("eda6cdb9340c74b929d231907aeb5f0a10ad1384", 60576),
        "human/swim-fwd": ("78a2479edade333e0172f7a4778c9f09c2cb7d10", 60836),
        "human/swim-idle": ("3e40a5f0233080759822a13798dcf74ce09a20d4", 73028),
        "human/ladder-idle": ("8df07e8afa15a5547dc5cdf65253f3d674d0113d", 61064),
        "human/ledge-climb-up": ("91070be359e7488b0723f0ece9d0217a6520e9b8", 72172),
        "human/ledge-hang": ("24a7b8a3c6758b35a4ca7069ca9b1f685d72ee67", 64932),
        "human/climb-pipe": ("bb654f01aaf3cf6f96038ce6c520130747b730bd", 62920),
        "human/rope-hang": ("a9766925481c26ad05e017d96d223d6ad773fabc", 62712),
        "human/rope-swing": ("366f453e6d7101e8ba6d587dcfd187eef02e528e", 62200),
        # [몬스터 언데드]
        "human/zombie-idle-2": ("a85f3a9b050c15246dda5e2ebf72d0d0bff55133", 68048),
        "human/zombie-idle": ("830f0d586df2ebe787331f17e1049cd22899bc95", 63644),
        "human/zombie-rise": ("d7b6384966fe10311f38ecdf4489b2a9020b15c5", 69740),
        "human/zombie-run": ("1c0183041409cb62ac9deb968672c45907e327e2", 61552),
        "human/zombie-scratch": ("1b5b799df7798a47438818c70907b72b8f0a6de0", 67732),
        "human/zombie-walk-2": ("0beb638850a929779cac250144b30b7474cd14ff", 66840),
        "human/zombie-walk-3": ("04069b1e38a7157f5c711d13c688dc661a52be31", 64200),
        "human/zombie-walk": ("10b626549f8abb45facb2e1d465cab914bdb668f", 61220),
        "human/zombie-yell": ("925582f35ad3018303fff20a56b6aefe862d5205", 82892),
        # [몬스터 인간형 몬스터 전투·이동]
        "human/backflip": ("4c4312816bc1cf621341334e5f84679682dbaaf2", 64276),
        "human/death-c": ("fda6c3a4b8156082d5d42fc892513982075cc7e0", 68596),
        "human/death-d": ("fcb72562e356ca483f3d9565132bea6ab08c4854", 77876),
        "human/fighting-idle": ("91be53822cc3faf143982b08736e1ea80dcfffd5", 61296),
        "human/flying-forward-super": ("229b3cd0b8daff202a802b72a730ad9317b3ff9a", 58476),
        "human/flying-forward": ("89847aef6f253ccb0a46ae259d16d37ff262e9db", 57936),
        "human/freefall": ("ccdd696ceb7a9569749b9542af915036f5cee87e", 61552),
        "human/glide": ("7bb3dc8d27e6fa44c840c31b064cf98632922d7f", 58404),
        "human/idle-shield-break": ("e3c1f5147a699f023db4a4dc80069bba5c3692d1", 59976),
        "human/jump-air": ("542492dd221f3ba5cc0e3a47c7a328f5a682f267", 62592),
        "human/jump-land": ("f81e2e6d66ccd8bb2193107326a102ba416e9039", 65496),
        "human/jump-start": ("03af0dc204899e564593f45cba0dfd38e44fc775", 65416),
        "human/land-three-point": ("172ed4f0287218f9828ccb2ca40e859ce1afd9e0", 64568),
        "human/levitate-idle": ("49ec1e2767de1975a6a77ea13be97331cff94795", 61712),
        "human/melee-hook-rec": ("3b347d48d518bb117e4d1859cdfd4337c507de14", 58244),
        "human/melee-hook": ("d0dd1af435e577d7cb777ef18ed2cbb5da089cc0", 58356),
        "human/power-up": ("614ff24dfa08c841ce1781f06a35aea064f062ed", 58324),
        "human/punch-jab": ("152d0ca6112fb59cd2110f8ddea6466e06b35eaf", 59828),
        "human/roll": ("0ccfc90069522e77c22008b7e9def666c9d3b4e2", 71752),
        "human/slide-exit": ("11ee9d514e9c3c229e1d868e2e2341edad443668", 59644),
        "human/slide-start": ("605d5b1176954b158d8ceee15ebd0ef382bb2a0c", 60212),
        "human/slide": ("46c43d15e3813390d1185d3a222348e1a747d128", 66416),
        "human/sword-attack-air-vertical": ("609f04bde3e0cdfd1ac843e22c1b00afbcf2e97f", 61800),
        "human/two-hand-blast": ("157a205363767c6b839a4dfd00f7ccc8d1299e60", 57908),
        "human/weapon-block": ("1c53fd15c4a597328913ba3394477ba5bcf12b7d", 63204),
        "human/weapon-draw": ("280fdbf88767ded859f68ec0df37a4ed21784ecd", 61504),
        # [몬스터 야수·절지동물]
        "fox/bark": ("4e26ba216a4c8fd66230c328e75dd35dc2c93235", 51844),
        "fox/fall": ("b22478b07a8a67047e871ff21af33fad5dcab6e4", 48936),
        "fox/fetch": ("d54a467323924119805fcb67a2881e1985d54583", 52456),
        "fox/flip": ("8e5201215ae0d87fdd5c70b3f03114788b41a04e", 64572),
        "fox/idle": ("2d0ef965b22d226aef5fe1f0043fc22b8bb0a50b", 51788),
        "fox/scratch-ear": ("a098cbb0ad0d7c06e6e425ce9bc0de70f4b14425", 59048),
        "fox/shake-off": ("2a8b45e409694d9a3d37f9e94d456fbc313971ee", 64952),
        "fox/trot": ("8b7733854feabb43751d68672adcb8686b7e2807", 50396),
        "horse/lay-to-idle": ("3f0def880e0f425c59ba47a67315eb846a44317b", 65044),
        "horse/sleep": ("535de166972a1e1f91a4bd960d4946b23abc4192", 49628),
        "spider/death-2": ("4367bb1cc1373ce934f3dad82254bc7bb918810b", 51312),
    }


# [모션 원본 검증] 원본 전용 GLB는 메시/등록 자산으로 간주하지 않는다.
def mesh2motion_motion_proof(data, key):
    sha, size = mesh2motion_motion_sources()[key]
    revision = "017169ae6f7574d8fa75d893c38c2776386ca40b"
    family, clip = key.split("/")
    if (len(data) != size or hashlib.sha1(("blob %d\0" % size).encode()+data).hexdigest() != sha
            or struct.unpack_from("<4sII", data) != (b"glTF", 2, size)):
        raise ValueError("MESH2MOTION_SOURCE_IDENTITY")
    document, binary_size, offset = None, 0, 12
    while offset < size:
        length, kind = struct.unpack_from("<II", data, offset)
        offset += 8
        if length % 4 or offset + length > size:
            raise ValueError("MESH2MOTION_CHUNK")
        if kind == 0x4E4F534A and document is None and offset == 20:
            document = json.loads(data[offset:offset+length])
        elif kind == 0x004E4942 and not binary_size:
            binary_size = length
        else:
            raise ValueError("MESH2MOTION_CHUNK")
        offset += length
    if not document or not binary_size or offset != size:
        raise ValueError("MESH2MOTION_STRUCTURE")
    nodes, animations, accessors = document["nodes"], document["animations"], document["accessors"]
    if (not nodes or not animations or not accessors or
            any("uri" in b for b in document.get("buffers", [])) or
            any("uri" in img for img in document.get("images", []))):
        raise ValueError("MESH2MOTION_EXTERNAL_OR_EMPTY")
    channels = 0
    for animation in animations:
        if not animation["channels"]:
            raise ValueError("MESH2MOTION_EMPTY_ANIMATION")
        for channel in animation["channels"]:
            target = channel["target"]
            index = channel["sampler"]
            if (type(target.get("node")) is not int or not 0 <= target["node"] < len(nodes)
                    or target.get("path") not in ("translation","rotation","scale","weights")
                    or type(index) is not int or not 0 <= index < len(animation["samplers"])):
                raise ValueError("MESH2MOTION_CHANNEL")
            sampler = animation["samplers"][index]
            if any(type(sampler.get(k)) is not int or not 0 <= sampler[k] < len(accessors)
                   for k in ("input","output")):
                raise ValueError("MESH2MOTION_SAMPLER")
            channels += 1
    digest = hashlib.sha256(data).hexdigest()
    source = "https://github.com/Mesh2Motion/mesh2motion-app/blob/" + revision
    return {"license":"CC0-1.0", "author":"Mesh2Motion project",
            "source":source+"/static/assets/"+family+"/animations/"+clip+".glb",
            "sourcePage":"https://mesh2motion.org/", "licenseSource":source+"/LICENSE-CC0.MD",
            "licenseGitBlobSha":"94ad1fbd6db91a77e2890ebf92c868a1201308a6",
            "sourceSha256":digest,"originalSha256":digest,"pinnedBlobSha":sha,"bytes":size,
            "commercialUseAllowed":True,"modification":"Unmodified upstream animation source, no editing",
            "sourceRigFamily":family,"sourceAnimationName":animations[0].get("name",""),
            "sourceAnimationChannels":channels,"sourceNodeCount":len(nodes),
            "registration":"SOURCE_ONLY_RIG_NOT_UPLOAD_TARGET","registrationApproved":False,
            "speciesVerified":False,"originalModelHandcraftedVerified":False,
            "actualRobloxRuntimeVerified":False,"visualQualityApproved":False,"robloxPublishedVerified":False}


def animal_source_practice():
    goal = next((row for row in seed if row.get("id") == "mare-farm-animals"), None)
    if not goal:
        return None
    registry = read_json(os.path.join(root, "assets-registered.json"))["assets"]
    with open(os.path.join(root, "docs", "discoveries", "MISSING.md"), encoding="utf-8") as handle:
        discovery = re.findall(r"^- ((?:am|pac|zoo)_([a-z0-9_]+)) ", handle.read(), re.M)
    targets = {}
    for name in goal.get("missing", []):
        if not registry.get("Animals/" + name, {}).get("assetId"):
            targets.setdefault(name.replace("-", "_"), []).append("farm:" + name)
    acquired_cards = set()
    for name, row in registry.items():
        if not name.startswith("Animals/") or not row.get("assetId"):
            continue
        model = os.path.join(root, "assets", "animals", name.split("/", 1)[1] + ".glb")
        proof_path = model + ".license.json"
        if os.path.isfile(proof_path):
            proof = read_json(proof_path)
            if (not row.get("sourceSha256") or row.get("sourceSha256") != proof.get("sourceSha256")
                    or row.get("assetType") != "Model" or row.get("usePermissionGranted") is not True):
                continue
            if row.get("license") == "CC0-1.0" and proof.get("discoveryCardId"):
                acquired_cards.add(proof["discoveryCardId"])
            elif (row.get("license") == "PROJECT_ORIGINAL_ART"
                    and proof.get("license") == "PROJECT_ORIGINAL_ART"
                    and proof.get("source") == "owner-directed-original-production"
                    and proof.get("projectOriginal") is True and proof.get("targetAssetKey") == name
                    and proof.get("registrationApproved") is True and proof.get("visualQualityApproved") is True):
                # 이미 승인된 정확한 자체 원본은 외부 원본 재수집 대상으로 세지 않는다.
                # 와피티로 등록된 유럽 엘크는 종 불일치로 계속 보류한다.
                if name == "Animals/zoo_elk" and any(re.search(r"cervus\s+canadensis|wapiti",
                        str(proof.get(field, "")), re.I) for field in ("scientificIdentity", "taxon")):
                    continue
                review = proof.get("sourceVisualContentReview", {})
                if (review.get("reviewScope") == "SOURCE_REGISTRATION_ONLY"
                        and review.get("targetAssetKey") == name
                        and review.get("sourceSha256") == row["sourceSha256"]
                        and review.get("registrationApproved") is True
                        and review.get("subjectMatch") is True and review.get("uncertain") is False):
                    acquired_cards.add(name.split("/", 1)[1])
    for card, name in discovery:
        if card not in acquired_cards:
            targets.setdefault(name, []).append(card)

    report = {"authority": "EXISTING_MARE_ASSET_PIPELINE_PRACTICE_ONLY",
              "method": "COMPANY_ARCHIVE_EXACT_NAME_CC0_AND_PINNED_SOURCE_BYTES",
              "nativeRuntimeVerified": False, "automaticRuntimePromotionAllowed": False,
              "targetCount": len(targets), "candidates": [], "rejected": [],
              "archiveInventoryState": "UNAVAILABLE"}
    if not targets:
        report["archiveInventoryState"] = "NO_MISSING_TARGETS"

    # 기존 sparse checkout에서 빠진 회사 공용 원본도 동일 체크아웃 HEAD에서만 읽는다.
    # 외부 코드를 실행하거나 압축을 풀지 않는다. 선택된 부족 목표만 요청한다.
    def pinned_file(name, max_bytes, lfs_digest=None):
        size = int(subprocess.check_output(
            ["git", "cat-file", "-s", "HEAD:" + name], timeout=30, stderr=subprocess.DEVNULL))
        if not 0 < size <= max_bytes:
            raise ValueError("SOURCE_SIZE_LIMIT")
        data = subprocess.check_output(["git", "show", "HEAD:" + name],
                                       timeout=45, stderr=subprocess.DEVNULL)
        if len(data) != size:
            raise ValueError("SOURCE_SIZE_MISMATCH")
        if lfs_digest is not None:
            pointer = ("version https://git-lfs.github.com/spec/v1\noid sha256:" + lfs_digest
                       + "\nsize " + str(max_bytes) + "\n").encode("ascii")
            if data == pointer:
                data = subprocess.check_output(["git", "lfs", "smudge", "--", name], input=data,
                    env={**os.environ, "GIT_LFS_SKIP_SMUDGE": "0"}, timeout=90, stderr=subprocess.DEVNULL)
            if len(data) != max_bytes or hashlib.sha256(data).hexdigest() != lfs_digest:
                raise ValueError("SOURCE_LFS_BYTES_UNVERIFIED")
        return data

    try:
        safety = read_json("company-learning/platform-release-roadmap.json")[
            "livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]
        if safety.get("enabled") is not True:
            raise ValueError("SOURCE_SAFETY_POLICY_DISABLED")
        blocked_hashes = {h for row in safety["blockedAssets"] for h in (row.get("sha256") or [])}
        blocked_paths = {p for row in safety["blockedAssets"] for p in (row.get("sourcePaths") or [])}
        blocked_ids = {str(i) for row in safety["blockedAssets"] for i in (row.get("assetIds") or [])}
    except (OSError, ValueError, KeyError, TypeError):
        return report

    # 보관 원본은 외부 재검색보다 먼저 확인하되 검수 승인 증거를 생성하지 않는다.
    seen = set()
    restored = []
    restore_attempts = 0
    report["restoredOriginals"] = restored
    hold = os.path.join(root, "assets", "inbox-hold", "Animals")
    wanted_cards = {card: name for name, cards in targets.items() for card in cards}
    if os.path.isdir(hold) and not os.path.islink(hold):
        for name in sorted(os.listdir(hold)):
            if not re.fullmatch(r"[a-zA-Z0-9_-]+\.glb\.license\.json", name):
                continue
            proof_path = os.path.join(hold, name)
            source = proof_path.removesuffix(".license.json")
            try:
                proof = read_json(proof_path)
                if proof.get("source") == "owner-directed-original-production":
                    from dropbox_inbox import check_model_proof
                    asset_name = os.path.basename(source)[:-4]
                    key = "Animals/" + asset_name
                    if (proof.get("publicReviewOwnerDirective") != "2026-12-20"
                            or proof.get("intakeMode") != "OWNER_AUTHORIZED_PUBLIC_REVIEW"
                            or registry.get(key, {}).get("assetId") or os.path.islink(source) or os.path.islink(proof_path)):
                        continue
                    with open(source, "rb") as handle:
                        data = handle.read(5_000_001)
                    with open(proof_path, "rb") as handle:
                        raw = handle.read(256 * 1024 + 1)
                    checked, reason = check_model_proof("Animals", os.path.basename(source), data, raw, transfer_only=True)
                    if not checked or reason or checked != proof:
                        raise ValueError("HELD_PROJECT_ORIGINAL_UNVERIFIED")
                    digest = hashlib.sha256(data).hexdigest()
                    if digest in seen:
                        continue
                    geometry = inspect_held_animal_glb(data)
                    if (geometry["mobileGeometryWithinBudget"] is not True or geometry["triangles"] != proof.get("triangles")
                            or geometry["jointCount"] != proof.get("rigBones", proof.get("jointCount"))
                            or geometry["animationCount"] <= 0):
                        raise ValueError("HELD_PROJECT_ORIGINAL_GEOMETRY_UNVERIFIED")
                    identity = next((value.strip()[:160] for value in
                        (proof.get("scientificIdentity"), proof.get("taxon"))
                        if isinstance(value, str) and value.strip()), asset_name)
                    # ZOOLOGY_ANIMAL_PRODUCTION_GUIDE.md: 북유럽 elk는 무스(Alces alces)다.
                    # 원본 출처의 북미 와피티 표기를 게임 슬롯의 기대 종으로 사용하지 않는다.
                    if asset_name == "zoo_elk":
                        if re.search(r"cervus\s+canadensis|wapiti", identity, re.I):
                            report["rejected"].append({
                                "name": name, "state": "HELD_SOURCE_SPECIES_MISMATCH",
                                "scientificIdentity": identity, "expectedIdentity": "Alces alces",
                                "sourceSha256": digest})
                            continue
                        identity = "European elk / moose (Alces alces)"
                    seen.add(digest)
                    report["candidates"].append({
                        "name": asset_name, "targets": [key], "source": source,
                        "projectOriginal": True, "sourceProvenanceVerified": True,
                        "sourceProofSha256": hashlib.sha256(raw).hexdigest(),
                        "scientificIdentity": identity,
                        "directModel": True, "sourceSha256": digest, "bytes": len(data), "license": proof["license"],
                        "sourceUrl": proof["source"], "geometry": geometry,
                        "modelMembers": [{"member": os.path.basename(source), "format": "GLB",
                                          "bytes": len(data), "sha256": digest}],
                        "speciesVerified": False, "visualQualityApproved": False, "registrationApproved": False,
                        "actualRobloxRuntimeVerified": False, "state": "HELD_GLB_GEOMETRY_VERIFIED_VISUAL_REVIEW_PENDING"})
                    continue
                card = proof.get("discoveryCardId") or proof.get("candidateDiscoveryCardId")
                publisher = proof.get("sourceAcquisition") == "PUBLISHER_FREE_CATALOG_HELD_ONLY"
                if publisher:
                    cards = proof.get("candidateTargetIds",[])
                    if not isinstance(cards,list) or not cards or not all(isinstance(c,str) for c in cards):
                        continue
                    valid_cards = [c for c in cards if c in wanted_cards]
                    if not valid_cards:
                        continue
                    card = valid_cards[0]
                    entry = proof.get("publisherEntry",{})
                    if (proof.get("externalRevisionPinned") is not False
                            or proof.get("sourcePage") != "https://gobkit.com/api/free"
                            or not re.fullmatch(r"[a-f0-9]{64}",str(proof.get("publisherManifestSha256","")))
                            or gobkit_animal_sources({"schemaVersion":2,"glbs":[entry.get("url")],
                                "packs":[{"models":[{**entry,"format":"glb"}]}]},[wanted_cards[card]]) == {}
                            or entry.get("url") != proof.get("source")
                            or any(wanted_cards[c] != wanted_cards[card] for c in valid_cards)):
                        raise ValueError("HELD_PUBLISHER_SOURCE_EVIDENCE")
                    blob_sha = proof.get("downloadedBlobSha","")
                else:
                    valid_cards = [card] if card in wanted_cards else []
                    if not valid_cards:
                        continue
                    blob_sha = proof.get("pinnedBlobSha","")
                digest = proof.get("sourceSha256", "")
                size = proof.get("bytes")
                if (proof.get("license") != "CC0-1.0" or proof.get("commercialUseAllowed") is not True
                        or not proof.get("author") or not str(proof.get("source", "")).startswith("https://")
                        or not str(proof.get("sourcePage", "")).startswith("https://")
                        or not re.fullmatch(r"[a-f0-9]{64}", digest) or proof.get("originalSha256") != digest
                        or not re.fullmatch(r"[a-f0-9]{40}", str(blob_sha))
                        or type(size) is not int or not 0 < size <= 5_000_000
                        or digest in blocked_hashes or source in blocked_paths or os.path.islink(source)
                        or os.path.islink(proof_path)):
                    raise ValueError("HELD_SOURCE_POLICY_OR_PROVENANCE_INVALID")
                if digest in seen:
                    continue
                if any(str(row.get("assetId")) in blocked_ids for row in registry.values()
                       if row.get("sourceSha256") == digest):
                    raise ValueError("HELD_SOURCE_BLOCKED_ASSET_ID")
                # 일반 장부 조회는 읽기 전용. 실제 정기/수동 시각 검사에서만
                # 검증된 출처의 누락 원본을 최대 세 개 복구한다.
                recovered = False
                if (not publisher and not os.path.lexists(source) and restore_attempts < 3
                        and any(arg.startswith("--animal-preview-dir=") for arg in sys.argv)):
                    restore_attempts += 1
                    data = restore_pinned_animal_glb(proof, source)
                    recovered = True
                else:
                    if os.path.getsize(source) != size:
                        raise ValueError("HELD_SOURCE_SIZE_MISMATCH")
                    with open(source, "rb") as handle:
                        data = handle.read(5_000_001)
                if (len(data) != size or hashlib.sha256(data).hexdigest() != digest
                        or hashlib.sha1(("blob %d\0" % size).encode()+data).hexdigest() != blob_sha):
                    raise ValueError("HELD_SOURCE_HASH_MISMATCH")
                geometry = inspect_held_animal_glb(data)
                if proof.get("triangles") != geometry["triangles"]:
                    raise ValueError("HELD_SOURCE_TRIANGLE_EVIDENCE_MISMATCH")
            except (OSError, ValueError, TypeError, KeyError, IndexError, AttributeError, struct.error) as error:
                report["rejected"].append({"name": name, "state": "HELD_SOURCE_UNVERIFIED"})
                continue
            seen.add(digest)
            if recovered:
                restored.append(source)
                print("MARE_ANIMAL_HELD_ORIGINAL_RESTORED", name, digest)
            report["candidates"].append({
                "name": wanted_cards[card], "targets": valid_cards, "source": source,
                "directModel": True,
                "modelMembers": [{"member": os.path.basename(source), "format": "GLB",
                                  "bytes": size, "sha256": digest}],
                "sourceSha256": digest, "bytes": size, "license": proof["license"],
                "sourceUrl": proof["source"], "licenseEvidenceUrl": proof["sourcePage"],
                "geometry": geometry, "speciesVerified": False, "visualQualityApproved": False,
                "registrationApproved": False, "actualRobloxRuntimeVerified": False,
                "state": ("HELD_GLB_GEOMETRY_VERIFIED_VISUAL_REVIEW_PENDING" if geometry["mobileGeometryWithinBudget"]
                          else "HELD_GLB_GEOMETRY_OUTSIDE_MOBILE_BUDGET"),
            })
    try:
        manifest = json.loads(pinned_file("assets/asset-manifest.json", 8_000_000))
        archives = manifest["sharedOriginalArchives"]["packs"]
        if not isinstance(archives, list):
            raise ValueError("SOURCE_ARCHIVE_INVENTORY_SCHEMA")
        report["archiveInventoryState"] = "AVAILABLE"
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        # 공용 보관본 조회 실패만으로 검증된 외부 공급처의 독립 검색을 막지 않는다.
        archives = []
        print("MARE_SOURCE_ARCHIVE_INVENTORY_UNAVAILABLE")
    for pack in archives:
        file = pack.get("file", "")
        shared_blend = file in ("deer-male-rigged.blend", "deer-female-rigged.blend")
        if not shared_blend and not re.fullmatch(r"[a-zA-Z0-9_-]+\.(?:tar\.gz|zip)", file):
            continue
        name = ("deer" if shared_blend else "wolf" if file == "wolf-eagle.zip"
                else re.sub(r"\.(?:tar\.gz|zip)$", "", file).lower().replace("-", "_"))
        if name not in targets:
            continue
        source = pack.get("sourcePath", "")
        digest = pack.get("sha256", "")
        size = pack.get("bytes")
        if (pack.get("licenseDeclared") not in ("CC0", "CC0-1.0")
                or pack.get("sourceOnly") is not True
                or not re.fullmatch(r"assets/external/[a-zA-Z0-9_./-]+", source)
                or any(part in ("", ".", "..") for part in source.split("/"))
                or os.path.basename(source) != file
                or not re.fullmatch(r"[a-f0-9]{64}", digest)
                or type(size) is not int or not 0 < size <= (8_000_000 if shared_blend else 5_000_000)
                or (shared_blend and source != "assets/external/simple-rpg/priority-v1/" + file)
                or not str(pack.get("licenseEvidenceUrl", "")).startswith("https://")
                or not str(pack.get("sourceUrl", "")).startswith("https://")
                or digest in blocked_hashes or source in blocked_paths):
            report["rejected"].append({"name": name, "state": "SOURCE_POLICY_OR_PROVENANCE_INVALID"})
            continue
        if digest in seen:
            continue
        seen.add(digest)
        try:
            data = pinned_file(source, size, digest if shared_blend else None)
            if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
                raise ValueError("SOURCE_HASH_MISMATCH")
            if shared_blend:
                if not data.startswith((b"BLENDER", b"\x1f\x8b", b"\x28\xb5\x2f\xfd")):
                    raise ValueError("SOURCE_ARCHIVE_INVALID_BLEND")
                members = [{"member": file, "format": "BLEND", "bytes": size, "sha256": digest}]
            else:
                if not (data.startswith(b"PK\x03\x04") if file.endswith(".zip") else data.startswith(b"\x1f\x8b")):
                    raise ValueError("SOURCE_ARCHIVE_HEADER_INVALID")
                members = inspect_animal_archive(data, file, name)
        except (OSError, subprocess.SubprocessError, ValueError, TypeError, AttributeError,
                EOFError, zipfile.BadZipFile, tarfile.TarError):
            report["rejected"].append({"name": name, "state": "SOURCE_BYTES_OR_ARCHIVE_UNVERIFIED"})
            continue
        report["candidates"].append({
            "name": name, "targets": sorted(targets[name]), "source": source,
            **({"sharedBlend": True} if shared_blend else {}),
            "sourceSha256": digest, "bytes": size, "license": pack["licenseDeclared"],
            "sourceUrl": pack["sourceUrl"], "licenseEvidenceUrl": pack["licenseEvidenceUrl"],
            "modelMembers": members,
            "state": ("MODEL_MEMBER_BYTES_VERIFIED_SPECIES_VISUAL_REVIEW_PENDING" if members
                      else "ORIGINAL_ARCHIVE_BYTES_VERIFIED_MODEL_MEMBER_UNRESOLVED"),
            "speciesVerified": False, "visualQualityApproved": False,
            "registrationApproved": False, "actualRobloxRuntimeVerified": False,
        })
    # 회사 보관 원본과 기존 게임 원본에서 확보하지 못한 종만 제작자 무료 목록에 요청한다.
    report["newOriginals"] = []
    report["downloadAttempts"] = restore_attempts
    report["publisherSearchState"] = "NOT_REQUESTED"
    # 오너 건축물 우선 수급: 실제 지시서의 미등록 건축 슬롯이 남으면 정기 원본 수집을 건축에 집중한다.
    report["portImplementation"] = {}
    report["battleImplementation"] = {}
    scene_targets = scene_source_targets(registry, report["portImplementation"], report["battleImplementation"])
    source_only = any(arg.startswith("--source-only-report=") for arg in sys.argv)
    building_focus = source_only and any(kind == "Town" and re.search(
        r"_(?:house_[123]|landmark_(?:base|full)|bld_[a-z0-9_]+|(?:trade|tavern|scholar|bank|guild|diplomacy|harbor)_[123]|signature_[123]|workshop_[a-z0-9_]+)$", key)
        for key, kind in scene_targets.items())
    report["buildingSourceFocus"] = building_focus
    if building_focus:
        print("MARE_BUILDING_PRIORITY_MOTION_DOWNLOAD_DEFERRED")
    # 건축 부족분이 없으면 기존 모션 순환 수집을 재개한다. 전체 3건 상한은 유지한다.
    if report["downloadAttempts"] < 3 and source_only and not building_focus:
        import http.client
        import time
        motion_key = None
        try:
            inventory = subprocess.check_output(["git","ls-tree","-r","HEAD"], timeout=45).decode("utf-8")
            library = "\n".join(pinned_file(name, 8_000_000).decode("utf-8").lower() for name in (
                "company-asset-library.json", "assets/asset-license-ledger.json",
                "assets/roblox/common-motion-v1/catalog.json", "assets/shared/humanoid-motion-v1/catalog.json"))
            motion_seen = set(seen)
            for folder in ("Animals","People"):
                directory = os.path.join(os.path.dirname(hold), folder)
                if os.path.isdir(directory) and not os.path.islink(directory):
                    for entry in sorted(os.listdir(directory)):
                        if not entry.endswith(".glb.license.json"):
                            continue
                        evidence = os.path.join(directory, entry)
                        if os.path.islink(evidence) or os.path.islink(evidence.removesuffix(".license.json")):
                            continue
                        if os.path.isfile(evidence.removesuffix(".license.json")):
                            proof = read_json(evidence)
                            if re.fullmatch(r"[a-f0-9]{64}", str(proof.get("sourceSha256",""))):
                                motion_seen.add(proof["sourceSha256"])
            registered = {row.get("sourceSha256") for row in registry.values() if isinstance(row,dict)}
            motion_sources = list(mesh2motion_motion_sources().items())
            # 실패 원본이 다음 회차도 선점하지 않도록 기존 5분 회차 기준 순환.
            cursor = int(time.time() // 300) % len(motion_sources)
            for key, (blob, size) in motion_sources[cursor:] + motion_sources[:cursor]:
                family, clip = key.split("/")
                folder = "People" if family == "human" else "Animals"
                source = os.path.join(os.path.dirname(hold),folder,"mesh2motion-animation-"+family+"-"+clip+".glb")
                proof_path = source+".license.json"
                if (blob in inventory or blob in library or os.path.basename(source) in inventory
                        or os.path.basename(source) in library or os.path.lexists(source)
                        or os.path.lexists(proof_path) or source in blocked_paths or proof_path in blocked_paths
                        or os.path.islink(os.path.dirname(source)) or os.path.islink(os.path.dirname(hold))):
                    continue
                motion_key = key
                # 공식 고정 경로만 요청, 리디렉션/외부 URI 및 과대 파일 금지.
                prefix = "/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/"
                conn = http.client.HTTPSConnection("raw.githubusercontent.com", timeout=25)
                try:
                    conn.request("GET",prefix+"LICENSE-CC0.MD",headers={"Accept-Encoding":"identity","User-Agent":"Mare-CC0-source-discovery"})
                    response = conn.getresponse()
                    license_data = response.read(4097)
                    if (response.status != 200 or not 0 < len(license_data) <= 4096
                            or hashlib.sha1(("blob %d\0" % len(license_data)).encode()+license_data).hexdigest()
                            != "94ad1fbd6db91a77e2890ebf92c868a1201308a6"):
                        raise ValueError("MESH2MOTION_LICENSE")
                finally:
                    conn.close()
                report["downloadAttempts"] += 1
                conn = http.client.HTTPSConnection("raw.githubusercontent.com", timeout=25)
                try:
                    conn.request("GET",prefix+"static/assets/"+family+"/animations/"+clip+".glb",
                                 headers={"Accept-Encoding":"identity","User-Agent":"Mare-CC0-source-discovery"})
                    response = conn.getresponse()
                    if response.status != 200:
                        raise ValueError("MESH2MOTION_HTTP")
                    data = response.read(size+1)
                finally:
                    conn.close()
                proof = mesh2motion_motion_proof(data, key)
                digest = proof["sourceSha256"]
                if digest in blocked_hashes or digest in registered or digest in motion_seen or digest in library:
                    raise ValueError("MESH2MOTION_DUPLICATE_OR_BLOCKED")
                os.makedirs(os.path.dirname(source),exist_ok=True)
                with open(source,"xb") as handle:
                    handle.write(data)
                try:
                    with open(proof_path,"x",encoding="utf-8") as handle:
                        json.dump(proof,handle,ensure_ascii=False,indent=2)
                        handle.write("\n")
                except OSError:
                    os.unlink(source)
                    raise
                seen.add(digest)
                report["newOriginals"].append(source)
                print("MARE_MESH2MOTION_ORIGINAL_HELD",key,digest)
                break
        except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError,
                struct.error, http.client.HTTPException, subprocess.SubprocessError):
            report["rejected"].append({"name":motion_key or "mesh2motion","state":"PINNED_MOTION_SOURCE_RETRY"})
            print("MARE_MESH2MOTION_SOURCE_RETRY",motion_key or "inventory")
    # 일반 자산 등록이나 5분 원본 탐색에서도 앞서 읽은 같은 지시서 장부를 사용한다.
    studio_priority = set()
    studio_file = next((arg.split("=", 1)[1] for arg in sys.argv if arg.startswith("--studio-report=")), "")
    studio_run = next((arg.split("=", 1)[1] for arg in sys.argv if arg.startswith("--studio-run=")), "")
    if studio_file and re.fullmatch(r"[1-9][0-9]{4,14}", studio_run):
        try:
            studio_report = read_json(studio_file)
            studio_priority = studio_missing_asset_sources(studio_report, registry, scene_targets, root)
            report["studioSourcePriority"] = {"runId": studio_run,
                "sourceRevision": studio_report.get("sourceRevision"),
                "missingLandmarkKeys": ["Town/" + asset for asset in sorted(studio_priority)
                                        if scene_targets[asset] == "Town" and re.search(r"_landmark_(?:base|full)$", asset)],
                "missingAssetKeys": [scene_targets[asset] + "/" + asset for asset in sorted(studio_priority)],
                "scope": "OBSERVED_MISSING_SOURCE_CANDIDATE_ONLY",
                "nativeRuntimeVerified": False}
        except (OSError, ValueError, TypeError, AttributeError):
            print("MARE_STUDIO_SOURCE_PRIORITY_UNAVAILABLE")
    print("MARE_STUDIO_SOURCE_PRIORITY_COUNT=" + str(len(studio_priority)))
    # [배경 원본 검수 인계] 기존 보관 파일과 출처를 다시 대조해 기존 렌더 목록에 연결한다.
    # 지역 가공용 부품은 부품 후보로만 표시하며 등록 승인으로 승격하지 않는다.
    report["sceneCandidates"] = []
    # 생성형이라는 이유로 등록 대기열에서 제외하지 않는다. 동일한 출처·렌더·시각 승인 흐름을 사용한다.
    for slug, name in (("angkor-wat-temple", "field_angkor_jungle"), ("parthenon-temple", "field_athens_parthenon")):
        if scene_targets.get(name) != "Terrain":
            continue
        key = "Terrain/" + name
        directory = os.path.join(os.path.dirname(hold), "Terrain")
        source = os.path.join(directory, "mint-generated-" + slug + ".glb")
        proof_path = source + ".license.json"
        if any(p in blocked_paths or os.path.islink(p) for p in (directory, source, proof_path)) or not all(os.path.isfile(p) for p in (source, proof_path)):
            continue
        try:
            proof = read_json(proof_path)
            if not 28 <= os.path.getsize(source) <= 5_000_000:
                raise ValueError("WONDER_SOURCE_SIZE")
            with open(source, "rb") as handle:
                data = handle.read(5_000_001)
            verify_generated_wonder_source(data, proof)
            digest = proof["sourceSha256"]
            row = registry.get(key, {})
            if (digest in blocked_hashes or digest in seen
                    or proof["candidateTargetIds"] != [key]
                    or (row.get("assetId") and (row.get("sourceSha256") != digest
                        or row.get("assetType") != "Model" or str(row["assetId"]) in blocked_ids))
                    or any(k != key and v.get("sourceSha256") == digest for k, v in registry.items() if isinstance(v, dict))):
                raise ValueError("WONDER_SOURCE_CONFLICT")
            geometry = inspect_held_animal_glb(data)
        except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError, struct.error):
            report["rejected"].append({"name":name,"sceneKind":"Terrain","state":"WONDER_SOURCE_UNVERIFIED"})
            continue
        seen.add(digest)
        report["sceneCandidates"].append({
            "name":name,"sceneKind":"Terrain","targets":[key],"source":source,"directModel":True,
            "modelMembers":[{"member":os.path.basename(source),"format":"GLB","bytes":len(data),"sha256":digest}],
            "sourceSha256":digest,"bytes":len(data),"license":proof["license"],
            "sourceUrl":proof["source"],"licenseEvidenceUrl":proof["sourcePage"],"geometry":geometry,
            "aiGenerated":True,"publisherAssetId":slug,"regionalAdaptationRequired":False,
            "sourceProvenanceVerified":True,"visualQualityApproved":False,"registrationApproved":False,
            "actualRobloxRuntimeVerified":False,"state":"HELD_SCENE_SOURCE_VISUAL_REVIEW_PENDING"})
    for kind in ("Town", "Naval", "Terrain"):
        directory = os.path.join(os.path.dirname(hold), kind)
        if not os.path.isdir(directory) or os.path.islink(directory):
            continue
        for filename in sorted(os.listdir(directory)):
            match = re.fullmatch(r"gobkit-free-([a-z0-9_-]+)\.glb\.license\.json", filename)
            if not match or scene_targets.get(match[1]) != kind:
                continue
            name = match[1]
            key = kind + "/" + name
            proof_path = os.path.join(directory, filename)
            source = proof_path.removesuffix(".license.json")
            if any(p in blocked_paths or os.path.islink(p) or not os.path.isfile(p)
                   for p in (source, proof_path)):
                continue
            try:
                proof = read_json(proof_path)
                entry = proof["publisherEntry"]
                digest = proof["sourceSha256"]
                size = proof["bytes"]
                row = registry.get(key, {})
                regional = proof.get("regionalAdaptationRequired") is True
                role = proof.get("sourceRole", "")
                if (proof.get("license") != "CC0-1.0" or proof.get("commercialUseAllowed") is not True
                        or proof.get("sourceAcquisition") != "PUBLISHER_FREE_CATALOG_HELD_ONLY"
                        or proof.get("sourcePage") != "https://gobkit.com/api/free"
                        or not proof.get("author") or proof.get("candidateTargetIds") != [key]
                        or proof.get("externalRevisionPinned") is not False
                        or not re.fullmatch(r"[a-f0-9]{64}", proof.get("publisherManifestSha256", ""))
                        or entry.get("url") != proof.get("source")
                        or entry.get("license") != "CC0 1.0 (public domain) — free for any use, commercial or personal, no attribution required."
                        or not re.fullmatch(r"https://gobkit\.com/freebies/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+\.glb", entry["url"])
                        or not re.fullmatch(r"[A-Za-z0-9 _-]{1,80}", entry["name"])
                        or (regional and (not re.fullmatch(r"[a-z0-9_]+", role) or entry.get("sourceRole") != role
                                          or entry.get("regionalAdaptationRequired") is not True))
                        or (not regional and (entry.get("regionalAdaptationRequired") is True
                            or re.sub(r"[ -]+", "_", entry["name"].lower()) != name.replace("-", "_")))
                        or not re.fullmatch(r"[a-f0-9]{64}", digest) or digest != proof.get("originalSha256")
                        or digest in blocked_hashes or digest in seen
                        or (row.get("assetId") and (row.get("sourceSha256") != digest
                            or row.get("assetType") != "Model" or str(row["assetId"]) in blocked_ids))
                        or type(size) is not int or not 28 <= size <= 5_000_000
                        or os.path.getsize(source) != size):
                    raise ValueError("SCENE_SOURCE_PROVENANCE")
                with open(source, "rb") as handle:
                    data = handle.read(5_000_001)
                if (len(data) != size or hashlib.sha256(data).hexdigest() != digest
                        or hashlib.sha1(("blob %d\0" % size).encode()+data).hexdigest() != proof.get("downloadedBlobSha")):
                    raise ValueError("SCENE_SOURCE_HASH")
                geometry = inspect_held_animal_glb(data)
                if geometry["triangles"] != proof.get("triangles"):
                    raise ValueError("SCENE_SOURCE_GEOMETRY")
            except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError, struct.error):
                report["rejected"].append({"name":name,"sceneKind":kind,"state":"HELD_SCENE_SOURCE_UNVERIFIED"})
                continue
            seen.add(digest)
            report["sceneCandidates"].append({
                "name":name,"sceneKind":kind,"targets":[key],"source":source,"directModel":True,
                "modelMembers":[{"member":os.path.basename(source),"format":"GLB","bytes":size,"sha256":digest}],
                "sourceSha256":digest,"bytes":size,"license":proof["license"],
                "sourceUrl":proof["source"],"licenseEvidenceUrl":proof["sourcePage"],"geometry":geometry,
                "regionalAdaptationRequired":regional,"sourceRole":role,
                "sourceProvenanceVerified": (proof.get("originalModelHandcrafted") is True
                    and proof.get("originalModelHandcraftedVerified") is True
                    and isinstance(proof.get("sourceModelingMethod"), str)
                    and bool(proof["sourceModelingMethod"].strip())),
                "visualQualityApproved":False,"registrationApproved":False,"actualRobloxRuntimeVerified":False,
                "state":"HELD_SCENE_SOURCE_VISUAL_REVIEW_PENDING"})

    if (not any(arg.startswith("--animal-preview-dir=") for arg in sys.argv)
            or os.path.islink(os.path.dirname(hold)) or os.path.islink(hold)):
        return report
    # 기존 원본 처리 우선. 네 회차마다 외부 수급을 계속하고 Studio 누락 복구는 항상 유지한다.
    run_number = os.environ.get("GITHUB_RUN_NUMBER", "")
    if (source_only and run_number.isdecimal() and int(run_number) % 4
            and not studio_priority and not report["downloadAttempts"]
            and any(row.get("modelMembers") and row.get("sourceProvenanceVerified") is True
                    and not row.get("requiredSubjectDetailsMissing") and not row.get("regionalAdaptationRequired")
                    for row in report["candidates"] + report["sceneCandidates"])):
        report["publisherSearchState"] = "DEFERRED_FOR_HELD_SOURCES"
        print("MARE_EXISTING_SOURCES_FIRST")
        return report
    # [공용 건축 원본 인계] 이미 저장된 CC0 팩을 동일 HEAD에서 검증한다.
    # 지역별 모델과 일치하거나 가공·착용·시각 검수가 끝났다는 뜻은 아니다.
    building_sources = {
        "kenney_fantasy-town-kit_2.0.zip": {"port-identity-house", "port-identity-district", "port-identity-plaza", "port-identity-workshop"},
        "kenney-castles.zip": {"port-identity-landmark"},
        "medieval-village-modular.zip": {"port-identity-house", "port-identity-district", "port-identity-workshop"},
    }
    for pack in archives:
        filename = pack.get("file", "")
        if filename not in building_sources:
            continue
        demand_ids = building_sources[filename]
        targets = sorted({"Town/" + key for row in seed if row.get("id") in demand_ids
                          for key in row.get("assets", []) if scene_targets.get(key) == "Town"})[:12]
        if not targets:
            continue
        source, digest, size = pack.get("sourcePath", ""), pack.get("sha256", ""), pack.get("bytes")
        if (pack.get("licenseDeclared") not in ("CC0", "CC0-1.0")
                or pack.get("sourceOnly") is not True
                or not re.fullmatch(r"assets/external/[a-zA-Z0-9_./-]+\.zip", source)
                or any(part in ("", ".", "..") for part in source.split("/"))
                or os.path.basename(source) != filename
                or not re.fullmatch(r"[a-f0-9]{64}", digest)
                or digest in blocked_hashes or source in blocked_paths
                or type(size) is not int or not 0 < size <= 20_000_000
                or not str(pack.get("licenseEvidenceUrl", "")).startswith("https://")
                or not str(pack.get("sourceUrl", "")).startswith("https://")):
            continue
        try:
            data = pinned_file(source, size)
            if len(data) != size or hashlib.sha256(data).hexdigest() != digest or not data.startswith(b"PK\x03\x04"):
                raise ValueError("BUILDING_ARCHIVE_HASH")
            with zipfile.ZipFile(io.BytesIO(data)) as archive:
                members = archive.infolist()
                if len(members) > 4096 or sum(row.file_size for row in members) > 200_000_000:
                    raise ValueError("BUILDING_ARCHIVE_BUDGET")
                if any(row.flag_bits & 1 or ((row.external_attr >> 16) & 0o170000) not in (0, 0o100000, 0o040000)
                       or "\\" in row.filename or row.filename.startswith("/") or re.match(r"^[A-Za-z]:", row.filename)
                       or any(part in ("", ".", "..") for part in row.filename.rstrip("/").split("/")) for row in members):
                    raise ValueError("BUILDING_ARCHIVE_UNSAFE")
                model_count = sum(not row.is_dir() and os.path.splitext(row.filename)[1].lower() in (".obj", ".fbx", ".glb", ".gltf", ".blend")
                                  and row.file_size > 0 for row in members)
                if not model_count:
                    raise ValueError("BUILDING_ARCHIVE_NO_MODEL")
            report.setdefault("officialSceneSources", {})[filename] = {
                "state": "EXISTING_BUILDING_ARCHIVE_BYTES_VERIFIED", "source": source,
                "sourceSha256": digest, "bytes": size, "license": pack["licenseDeclared"],
                "sourceUrl": pack["sourceUrl"], "licenseEvidenceUrl": pack["licenseEvidenceUrl"],
                "modelMemberCount": model_count, "candidateTargetIds": targets,
                "regionalAdaptationRequired": True, "registrationApproved": False,
                "visualQualityApproved": False, "actualRobloxRuntimeVerified": False}
            print("MARE_SHARED_BUILDING_ARCHIVE_REUSE_VERIFIED", filename, model_count)
        except (OSError, subprocess.SubprocessError, ValueError, TypeError, zipfile.BadZipFile):
            print("MARE_SHARED_BUILDING_ARCHIVE_UNVERIFIED", filename)
    collect_official_scene_sources(report, scene_targets, blocked_paths, blocked_hashes, registry, seen)
    collect_resident_objaverse(report, scene_targets, blocked_paths, blocked_hashes, registry, seen)
    # 압축 원본만 확보되고 해당 종의 모델 멤버가 확인되지 않은 경우에는
    # 실물 확보 후보가 아니므로 정확한 다른 무료 원본 검색을 계속한다.
    covered = {row["name"] for row in report["candidates"] if row.get("modelMembers")}
    covered.update(wanted_cards[row["name"]] for row in report["candidates"]
                   if row.get("projectOriginal") is True and row["name"] in wanted_cards)
    missing = sorted(set(targets)-covered)
    if not missing and not scene_targets:
        report["publisherSearchState"] = "NO_MISSING_SOURCE_TARGETS"
        return report
    held_urls = set()
    for kind in ("Town", "Naval", "Terrain", "People", "Outfits", "Monsters", "Rig", "Motion", "Animals"):
        directory = os.path.join(os.path.dirname(hold), kind)
        if not os.path.isdir(directory) or os.path.islink(directory):
            continue
        for filename in sorted(os.listdir(directory)):
            if not filename.endswith(".glb.license.json"):
                continue
            path = os.path.join(directory, filename)
            if os.path.islink(path) or os.path.islink(path.removesuffix(".license.json")):
                continue
            try:
                proof = read_json(path)
                if (proof.get("sourceAcquisition") == "PUBLISHER_FREE_CATALOG_HELD_ONLY"
                        and os.path.isfile(path.removesuffix(".license.json"))):
                    held_urls.add(proof["source"])
            except (OSError, ValueError, KeyError, TypeError):
                continue
    held_urls.update(row.get("source") for row in registry.values() if isinstance(row, dict))
    try:
        manifest_bytes = read_gobkit_free("/api/free", 4_000_000)
        manifest = json.loads(manifest_bytes)
        catalog = gobkit_animal_sources(manifest, missing, excluded_urls=held_urls)
        scene_catalog = gobkit_animal_sources(manifest, scene_targets, scene=True, excluded_urls=held_urls)
    except (OSError,ValueError,TypeError,KeyError,AttributeError) as error:
        report["publisherSearchState"] = "PUBLISHER_CATALOG_RETRY"
        print("MARE_ANIMAL_PUBLISHER_CATALOG_RETRY")
        return report
    common_missing = {item["assetKey"].split("/", 1)[1]
                      for row in report["portImplementation"].get("cultureCommon", {}).get("cultures", [])
                      for item in row["assets"] if item["state"] == "MISSING_ORIGINAL"}
    report["publisherSearchState"] = "PUBLISHER_CATALOG_CHECKED"
    report["publisherExactNameCandidates"] = len(catalog)
    report["scenePublisherExactNameCandidates"] = len(scene_catalog)
    # 항구 전용 이름이 없는 제작자 원본도 지시서의 건물 역할 이름과 정확히 같으면
    # 지역별 가공 전의 원본 후보로만 보관한다. 완성 건물/전용 랜드마크로 승인하지 않는다.
    import time
    slot = int(time.time() // 300)
    role_targets = {}
    for asset, kind in sorted(scene_targets.items()):
        if kind != "Town" or asset in scene_catalog:
            continue
        match = re.fullmatch(r"[a-z0-9_]+_bld_([a-z0-9_]+)", asset)
        if match and match.group(1) not in ("house", "building", "tower", "wall", "gate"):
            role = match.group(1)
            # 제작자 이름의 정확한 시설 동의어만 원본 가공 후보로 사용한다.
            aliases = {"well": ("water_well", "village_well", "covered_well"),
                       "market_stalls": ("market_stall", "market_stand"),
                       "mill": ("grain_mill", "flour_mill", "windmill", "watermill")}
            for name in (role, *aliases.get(role, ())):
                role_targets.setdefault(name, []).append(asset)
        workshop = re.fullmatch(r"[a-z0-9_]+_workshop_([a-z0-9_]+)", asset)
        if workshop:
            goods = workshop.group(1)
            # 특산품 이름이 일치하는 공방만 검색한다. 일반 주택/공방은 대용하지 않는다.
            for name in ("workshop_" + goods, goods + "_workshop"):
                role_targets.setdefault(name, []).append(asset)
    # [자연 부품] 완성 지시서 ID와 제작자 부품명은 다르다. 실제 지시서 본문의 역할만 연결한다.
    # 공통 프롬프트(재질·출처 설명)는 검색에서 제외하고 지역 전용 모델로 승인하지 않는다.
    component_patterns = {
        "bush": r"\b(?:bush(?:es)?|shrubs?|hedgerows?)\b",
        "cliff": r"\bcliffs?\b", "grass": r"\b(?:grass|grassland|grasses)\b",
        "hill": r"\bhills?\b", "hillsand": r"\b(?:sand dunes?|dunes?)\b",
        "mountain": r"\bmountains?\b", "mountainfar": r"\bmountains?\b",
        "reed": r"\breeds?\b", "rock": r"\b(?:rocks?|boulders?|standing stones?)\b",
        "stalactite": r"\bstalactites?\b",
        "treehigh": r"\b(?:trees?|forest|woodland)\b",
        "treemed": r"\b(?:trees?|forest|woodland)\b",
        "treelow": r"\b(?:trees?|forest|woodland)\b",
        "cloud": r"\bclouds?\b",
    }
    component_targets = {role: [] for role in component_patterns}
    for csv_path in (os.path.join(root, "docs", "port_asset_prompts.csv"),
                     os.path.join(root, "docs", "battle_backdrops", "backdrop_prompts.csv")):
        with open(csv_path, encoding="utf-8", newline="") as handle:
            for row in csv.DictReader(handle):
                asset = row["asset_id"]
                if scene_targets.get(asset) not in ("Town", "Naval", "Terrain") or asset in scene_catalog:
                    continue
                body = row.get("prompt_en", "").partition("so colors can be tinted in-engine.")[2]
                if "as derived." in body:
                    body = body.partition("as derived.")[2]
                for role, pattern in component_patterns.items():
                    if re.search(pattern, body, re.I):
                        component_targets[role].append(asset)
    # 문화권 공용 집은 현지 형태가 이름에 명시된 제작자 원본만 후보로 수집한다.
    # 색만 바꾼 유럽식 모델이나 generic house는 매핑하지 않는다.
    culture_house_patterns = {
        "wafrica": r"\b(?:sahelian|sudano[ -]sahelian|mali|west african)\b.*\b(?:house|hut|dwelling)\b",
        "ottoman": r"\b(?:ottoman|turkish)\b.*\b(?:house|townhouse|mansion)\b",
        "seasia": r"\b(?:thai|malay|indonesian|vietnamese|southeast asian)\b.*\b(?:stilt house|traditional house|bamboo house)\b",
        "desert": r"\b(?:arabian|moroccan|arabic|yemeni|omani|maghrebi)\b.*\b(?:house|riad|dwelling)\b",
        "pacific": r"\b(?:samoan|tongan|tahitian|polynesian|fijian|hawaiian)\b.*\b(?:house|hut|fale|dwelling)\b",
        "malabar": r"\b(?:kerala|malabar|goan|sri lankan)\b.*\b(?:house|dwelling)\b",
        "swahili": r"\b(?:swahili|zanzibar|mombasa|kilwa)\b.*\b(?:house|dwelling|mansion)\b",
        "china": r"\b(?:siheyuan|hutong|chinese traditional house|traditional chinese house|chinese courtyard house)\b",
        "colonial": r"\b(?:spanish colonial|portuguese colonial)\b.*\b(?:house|townhouse|mansion)\b",
        "creole": r"\b(?:creole|caribbean colonial)\b.*\b(?:house|cottage|dwelling)\b",
        "japan": r"\b(?:machiya|kominka|minka|traditional japanese house|japanese traditional house)\b",
        "korea": r"\b(?:hanok|traditional korean house|korean traditional house|choga)\b",
        "italy": r"\b(?:venetian|renaissance italian)\b.*\b(?:house|palazzo|townhouse)\b",
        "iberia": r"\b(?:iberian|traditional spanish|traditional portuguese)\b.*\b(?:house|townhouse)\b",
        "france": r"\b(?:french half timbered|french renaissance|norman timber framed)\b.*\b(?:house|townhouse)\b",
        "hanse": r"\b(?:hanseatic|north german brick)\b.*\b(?:house|townhouse)\b",
        "britain": r"\b(?:tudor|jacobean|english timber framed)\b.*\b(?:house|townhouse)\b",
        "nordic": r"\b(?:swedish|norwegian|danish)\b.*\b(?:traditional house|timber house|wooden cottage)\b",
        "stone": r"\b(?:russian traditional|russian log)\b.*\b(?:house|izba)\b",
        "brick": r"\b(?:dutch canal house|dutch gabled house|flemish gabled house)\b",
        "med": r"\b(?:mediterranean traditional|aegean traditional)\b.*\b(?:house|dwelling)\b",
        "tropic": r"\b(?:mauritian|mauritius creole)\b.*\b(?:house|cottage)\b",
    }
    for pack in manifest["packs"]:
        for model in pack.get("models", []):
            name = model.get("name", "")
            if not isinstance(name, str) or re.search(r"\b(?:modern|sci[ -]fi|futuristic|fantasy|ai generated)\b", name, re.I):
                continue
            key = re.sub(r"[ -]+", "_", name.lower())
            if not re.fullmatch(r"[a-z0-9_]+", key):
                continue
            matches = [culture for culture, pattern in culture_house_patterns.items()
                       if re.search(pattern, name.replace("_", " "), re.I)]
            if len(matches) != 1:
                continue
            # 모델 하나를 여러 단계에 중복 다운로드하지 않는다. 미확보 공용 슬롯 하나만 선택.
            culture = matches[0]
            options = [culture + "_house_" + str(tier) for tier in (1, 2, 3)
                       if culture + "_house_" + str(tier) in common_missing]
            if options:
                role_targets.setdefault(key, []).extend(options)
    component_roles = set()
    for pack in manifest["packs"]:
        if pack.get("id") != "gobkit-nature-kit":
            continue
        for model in pack.get("models", []):
            name = model.get("name", "")
            if not isinstance(name, str):
                continue
            key = re.sub(r"[ -]+", "_", name.lower())
            match = re.fullmatch(r"([a-z]+)_[0-9]{3}", key)
            if not match or not component_targets.get(match.group(1)):
                continue
            if not re.fullmatch(r"https://gobkit\.com/freebies/environment/[A-Za-z0-9_-]+\.glb", model.get("url", "")):
                continue
            role_targets[key] = sorted(set(component_targets[match.group(1)]))
            component_roles.add(key)
    role_catalog = gobkit_animal_sources(manifest, role_targets, scene=True)
    chosen_urls = {entry["url"] for entry in scene_catalog.values()} | {entry["url"] for entry in catalog.values()}
    role_candidates = 0
    for role, entry in sorted(role_catalog.items()):
        if entry["url"] in held_urls or entry["url"] in chosen_urls:
            continue
        is_component = role in component_roles
        if is_component and not re.fullmatch(r"https://gobkit\.com/freebies/environment/[A-Za-z0-9_-]+\.glb", entry["url"]):
            continue
        options = []
        for asset in role_targets[role]:
            if asset in scene_catalog:
                continue
            kind = scene_targets[asset]
            candidate = os.path.join(os.path.dirname(hold), kind, "gobkit-free-" + asset + ".glb")
            if os.path.lexists(candidate + ".license.json") or os.path.lexists(candidate) or candidate in blocked_paths:
                continue
            options.append(asset)
        if not options:
            continue
        common_options = [asset for asset in options if asset in common_missing]
        # 공용 원본 우선. 실측 누락 항구는 공용 원본이 없는 다른 역할에 우선권을 준다.
        observed_options = [asset for asset in options if asset in studio_priority]
        options = common_options or observed_options or options
        target = options[slot % len(options)]
        scene_catalog[target] = {**entry, "matchMode": ("BRIEF_SCENE_COMPONENT_CANDIDATE_ONLY" if is_component
                                                        else "BRIEF_BUILDING_ROLE_CANDIDATE_ONLY"),
                                 "sourceRole": role, "regionalAdaptationRequired": True}
        chosen_urls.add(entry["url"])
        role_candidates += 1
    report["scenePublisherRoleCandidates"] = role_candidates
    print("MARE_SCENE_PUBLISHER_SEARCH", json.dumps({
        "exact": report["scenePublisherExactNameCandidates"], "roleCandidates": role_candidates,
        "animalExact": report["publisherExactNameCandidates"]}, sort_keys=True))
    # 실제 역할에 맞는 원본 후보만 최대 세 개 받는다. 지역별 가공과 검수는 별도다.
    import time
    # 5분마다 항구·해전·지상 탐험·동물의 우선순위를 순환한다.
    # 총 다운로드 시도 3건 상한과 기존 검증·보관 경로는 유지한다.
    picks = sorted([(False, name) for name in catalog] + [(True, name) for name in scene_catalog])
    if not picks:
        return report
    from concurrent.futures import ThreadPoolExecutor
    start = slot * 3
    picks = picks[start % len(picks):] + picks[:start % len(picks)]
    # 분야마다 먼저 한 자리를 배정한다. 세 자리에서 밀린 분야는 다음 회차에 먼저 본다.
    fields = ("harbor", "wildlife", "field", "naval", "resident", "motion")
    fields = fields[slot % len(fields):] + fields[:slot % len(fields)]
    field_for_kind = {"Town": "harbor", "People": "resident", "Outfits": "resident",
                      "Naval": "naval", "Terrain": "field", "Rig": "motion", "Motion": "motion"}
    resident_priority_keys = report["portImplementation"].get("residentAppearance", {}).get("priorityMissingKeys", [])
    resident_rank = {key.split("/", 1)[1]: rank for rank, key in enumerate(resident_priority_keys)}
    batch = []
    remaining = 3 - report["downloadAttempts"]
    for scene, name in picks:
        if remaining <= 0:
            break
        kind = scene_targets[name] if scene else "Animals"
        path = os.path.join(os.path.dirname(hold), kind, "gobkit-free-" + name + ".glb")
        proof_path = path + ".license.json"
        if (os.path.islink(os.path.dirname(path)) or os.path.islink(path)
                or path in blocked_paths or proof_path in blocked_paths or os.path.lexists(proof_path)):
            continue
        batch.append((field_for_kind.get(kind, "wildlife"), scene, name))
    batch.sort(key=lambda pair: (fields.index(pair[0]),
                                 resident_rank.get(pair[2], len(resident_rank)) if pair[0] == "resident"
                                 else 0 if pair[1] and pair[2] in common_missing else 1))
    primary, extra = [], []
    selected_fields = set()
    # 확인된 누락 원본에 최대 한 자리 우선 배정하고 나머지는 기존 분야 순환으로 진행한다.
    urgent = next((row for row in batch if row[1] and row[2] in studio_priority), None)
    if urgent and remaining > 0:
        batch.remove(urgent)
        primary.append((urgent[1], urgent[2]))
        selected_fields.add(urgent[0])
    for field, scene, name in batch:
        if field in selected_fields:
            extra.append((scene, name))
        else:
            selected_fields.add(field)
            primary.append((scene, name))
    # 건축 후보가 있으면 해당 회차의 다운로드를 실제 건물부터 채운다.
    building_picks = [(scene, name) for scene, name in primary + extra
                      if scene and scene_targets.get(name) == "Town"
                      and re.search(r"_(?:house_[123]|landmark_(?:base|full)|bld_(?:warehouse|tavern|trade|bank|guild|scholar|shipyard|harbor|well|market_stalls|mill|bakery|smithy|carpenter|pottery|textile)|workshop_[a-z0-9_]+)$", name)
                      and scene_catalog[name].get("matchMode") != "BRIEF_SCENE_COMPONENT_CANDIDATE_ONLY"]
    if building_picks or building_focus:
        primary = sorted(building_picks, key=lambda pair: 0 if pair[1] in common_missing else 1)
        extra = []
    # 같은 제작자 원본으로 다운로드 한도를 중복 소비하지 않는다.
    picks = []
    selected_urls = set(held_urls)
    if remaining <= 0:
        return report
    for scene, name in primary + extra:
        url = (scene_catalog if scene else catalog)[name]["url"]
        source_kind = scene_targets[name] if scene else "Animals"
        candidate = os.path.join(os.path.dirname(hold), source_kind, "gobkit-free-" + name + ".glb")
        if (url in selected_urls or os.path.lexists(candidate) or os.path.lexists(candidate + ".license.json")
                or candidate in blocked_paths or candidate + ".license.json" in blocked_paths
                or os.path.islink(os.path.dirname(candidate))):
            continue
        selected_urls.add(url)
        picks.append((scene, name))
        if len(picks) >= remaining:
            break
    if not picks:
        return report
    # 내려받기만 병렬로 실행하고 파일·증빙·중복 검사 상태는 아래 한 곳에서 갱신한다.
    with ThreadPoolExecutor(max_workers=len(picks)) as workers:
        downloads = {
            (scene, name): workers.submit(read_gobkit_free,
                (scene_catalog if scene else catalog)[name]["url"].removeprefix("https://gobkit.com"),
                5_000_000, scene=scene)
            for scene, name in picks
        }
    for scene, name in picks:
        if report["downloadAttempts"] >= 3:
            break
        entry = (scene_catalog if scene else catalog)[name]
        source_kind = scene_targets[name] if scene else "Animals"
        target_ids = [source_kind + "/" + name] if scene else sorted(targets[name])
        source_dir = os.path.join(os.path.dirname(hold), source_kind)
        source = os.path.join(source_dir, "gobkit-free-" + name + ".glb")
        if os.path.islink(source_dir):
            continue
        proof_path = source+".license.json"
        if (source in blocked_paths or proof_path in blocked_paths
                or os.path.lexists(proof_path) or os.path.islink(source)):
            continue
        report["downloadAttempts"] += 1
        try:
            data = downloads[(scene, name)].result()
            digest = hashlib.sha256(data).hexdigest()
            if (digest in blocked_hashes or digest in seen
                    or any(row.get("sourceSha256")==digest for row in registry.values())):
                raise ValueError("PUBLISHER_SOURCE_DUPLICATE_OR_BLOCKED")
            geometry = inspect_held_animal_glb(data)
            if source_kind in ("Rig", "Motion") and geometry["jointCount"] == 0:
                raise ValueError("PUBLISHER_SOURCE_RIG_REQUIRED")
            if source_kind == "Motion" and geometry["animationCount"] == 0:
                raise ValueError("PUBLISHER_SOURCE_ANIMATION_REQUIRED")
            proof = {"license":"CC0-1.0","commercialUseAllowed":True,"author":"Gobkit / Alsomind Tech Co., Ltd.",
                     "source":entry["url"],"sourcePage":"https://gobkit.com/api/free",
                     "sourceAcquisition":"PUBLISHER_FREE_CATALOG_HELD_ONLY",
                     "publisherEntry":entry,"publisherManifestSha256":hashlib.sha256(manifest_bytes).hexdigest(),
                     "externalRevisionPinned":False,"sourceSha256":digest,"originalSha256":digest,
                     "downloadedBlobSha":hashlib.sha1(("blob %d\0"%len(data)).encode()+data).hexdigest(),
                     "bytes":len(data),"triangles":geometry["triangles"],
                     "jointCount":geometry["jointCount"],"animationCount":geometry["animationCount"],
                     "candidateTargetIds":target_ids,"speciesVerified":False,
                     "originalModelHandcraftedVerified":False,"registration":"PENDING_SOURCE_AND_VISUAL_REVIEW",
                     "actualRobloxRuntimeVerified":False,"visualQualityApproved":False}
            if entry.get("regionalAdaptationRequired") is True:
                proof["sourceMatchMode"] = entry["matchMode"]
                proof["sourceRole"] = entry["sourceRole"]
                proof["regionalAdaptationRequired"] = True
            os.makedirs(source_dir, exist_ok=True)
            if os.path.exists(source):
                with open(source,"rb") as handle:
                    if handle.read(5_000_001)!=data:
                        raise ValueError("PUBLISHER_SOURCE_EXISTING_CONFLICT")
            else:
                with open(source,"xb") as handle:
                    handle.write(data)
            with open(proof_path,"x",encoding="utf8") as handle:
                json.dump(proof,handle,ensure_ascii=False,indent=2)
                handle.write("\n")
        except (OSError,ValueError,TypeError,KeyError,IndexError,AttributeError,struct.error):
            report["rejected"].append({"name":name,"state":"PUBLISHER_SOURCE_UNVERIFIED"})
            print("MARE_ANIMAL_PUBLISHER_SOURCE_RETRY",name)
            continue
        seen.add(digest)
        report["newOriginals"].append(source)
        if scene:
            print("MARE_SCENE_PUBLISHER_ORIGINAL_HELD", target_ids[0], digest)
            if source_kind not in ("Town", "Naval", "Terrain"):
                continue
        report["sceneCandidates" if scene else "candidates"].append({
            **({"sceneKind":source_kind,"regionalAdaptationRequired":entry.get("regionalAdaptationRequired") is True,
                "sourceRole":entry.get("sourceRole", "")} if scene else {}),
            "name":name,"targets":target_ids,"source":source,
            "directModel":True,"modelMembers":[{"member":os.path.basename(source),"format":"GLB",
                "bytes":len(data),"sha256":digest}],"sourceSha256":digest,"bytes":len(data),"license":"CC0-1.0",
            "sourceUrl":entry["url"],"licenseEvidenceUrl":proof["sourcePage"],"geometry":geometry,
            "speciesVerified":False,"visualQualityApproved":False,"registrationApproved":False,
            "actualRobloxRuntimeVerified":False,"state":"HELD_PUBLISHER_GLB_GEOMETRY_VERIFIED_VISUAL_REVIEW_PENDING"})
        if not scene:
            print("MARE_ANIMAL_PUBLISHER_ORIGINAL_HELD",name,digest)
    return report


# [시각 검수 준비] 이미 원본 무결성이 검증된 회사 보관 압축·직접 GLB 모델만 실제 렌더한다.
# 파일명/렌더/형상은 승인이 아니다. 기존 시각 검수 권한을 우회하지 않는다.
def materialize_animal_review_member(data, filename, target, member, dest):
    matches = inspect_animal_archive(data, filename, target)
    if member not in matches or member["format"] not in ("GLB", "BLEND"):
        raise ValueError("SOURCE_PREVIEW_MEMBER_UNVERIFIED")
    name = member["member"]
    # 검증된 아카이브 안의 동일 폴더 텍스처만 원래 파일명으로 복원한다.
    # 다른 디렉터리, 실행 파일, 외부 참조는 여전히 허용하지 않는다.
    folder = os.path.dirname(name)
    def collect(entries, read):
        images = {}
        for entry in entries:
            if os.path.dirname(entry) != folder:
                continue
            ext = os.path.splitext(entry)[1].lower()
            if ext not in (".png", ".jpg", ".jpeg"):
                continue
            base = os.path.basename(entry)
            if not re.fullmatch(r"[a-zA-Z0-9_. -]+\.(?i:png|jpg|jpeg)", base) or base in images:
                raise ValueError("SOURCE_PREVIEW_TEXTURE_NAME")
            image = read(entry)
            valid = (image.startswith(b"\x89PNG\r\n\x1a\n") if ext == ".png"
                     else image.startswith(b"\xff\xd8\xff") and image.endswith(b"\xff\xd9"))
            if not valid or not 0 < len(image) <= 5_000_000:
                raise ValueError("SOURCE_PREVIEW_TEXTURE_INVALID")
            images[base] = image
        if len(images) > 16 or sum(map(len, images.values())) > 15_000_000:
            raise ValueError("SOURCE_PREVIEW_TEXTURE_BUDGET")
        return images
    if filename.endswith(".zip"):
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            body = archive.read(name)
            images = collect([info.filename for info in archive.infolist() if not info.is_dir()], archive.read)
    else:
        with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
            body = archive.extractfile(name).read(5_000_001)
            images = collect([info.name for info in archive.getmembers() if info.isfile()],
                             lambda entry: archive.extractfile(entry).read(5_000_001))
    if len(body) != member["bytes"] or hashlib.sha256(body).hexdigest() != member["sha256"]:
        raise ValueError("SOURCE_PREVIEW_MEMBER_HASH_MISMATCH")
    source = os.path.join(dest, os.path.basename(name))
    with open(source, "wb") as handle:
        handle.write(body)
    for base, image in images.items():
        with open(os.path.join(dest, base), "wb") as handle:
            handle.write(image)
    return source


def render_animal_review_candidates(report, out):
    # 제작 항구 GLB도 기존 장면 후보 장부·렌더 자리에서 검수한다.
    if os.path.abspath(root) == os.path.abspath("roblox-games/mare-essentia"):
        from dropbox_inbox import check_model_proof, blob_sha, MAX_PROOF
        registry = read_json(os.path.join(root, "assets-registered.json"))["assets"]
        ports = os.path.join(root, "docs", "ports")
        port_docs = sorted((f[:-3] for f in os.listdir(ports)
                            if re.fullmatch(r"[a-z0-9_]+\.md", f)), key=len, reverse=True)
        # 공용 문화권도 기존 부족 자산과 동일한 두 정본에서 대상 키를 얻는다.
        culture_brief = os.path.join(ports, "CULTURE_SET.md")
        with open(os.path.join(root, "docs", "residents", "OUTFIT_SPEC.md"), encoding="utf-8") as handle:
            cultures = set(re.findall(r"^\| ([a-z]+)(?:\([^|]*\))? \|", handle.read(), re.M))
        with open(culture_brief, encoding="utf-8") as handle:
            town_slots = set(re.findall(r"^\| \x60([a-z0-9_]+)\x60 \|", handle.read(), re.M))
        culture_names = {culture + "_" + slot for culture in cultures for slot in town_slots}
        # 기존 derivedPortModel 장부는 항구뿐 아니라 정확한 해양 배경 슬롯에도 재사용한다.
        naval_brief = os.path.join(root, "docs", "battle_backdrops", "backdrop_prompts.csv")
        with open(naval_brief, encoding="utf-8-sig", newline="") as handle:
            naval_names = {row["asset_id"] for row in csv.DictReader(handle)
                           if row["category"] in ("naval-near", "naval-mid", "naval-far")
                           and re.fullmatch(r"sea_[a-z0-9_]+_" + row["category"][6:], row["asset_id"])}
        groups = {}
        for kind in ("Town", "Naval"):
            for folder in ("inbox-hold", "inbox"):
                directory = os.path.join(root, "assets", folder, kind)
                if not os.path.isdir(directory) or os.path.realpath(directory) != os.path.abspath(directory):
                    continue
                for fn in sorted(os.listdir(directory)):
                    if re.fullmatch(r"[a-z0-9_]+\.glb", fn):
                        groups.setdefault((kind, fn), []).append(os.path.join(directory, fn))
        scenes = report.setdefault("sceneCandidates", [])
        scenes[:] = [row for row in scenes if row.get("derivedPortModel") is not True]
        for (kind, fn), sources in sorted(groups.items()):
            name = fn[:-4]
            key = kind + "/" + name
            if registry.get(key, {}).get("assetId"):
                continue
            port = next((v for v in port_docs if name.startswith(v + "_")), None)
            common = name in culture_names
            if kind == "Naval":
                if name not in naval_names:
                    continue
                brief_path = naval_brief
            else:
                if not port and not common:
                    continue
                brief_path = culture_brief if common else os.path.join(ports, port + ".md")
            try:
                with open(brief_path, "rb") as handle:
                    brief = handle.read()
                if kind == "Town" and not common and not re.search(r"(?m)^#### " + chr(96) + re.escape(name) + chr(96) + r"(?:\s|$)", brief.decode("utf-8")):
                    continue
                source = sources[0]
                proof_path = source + ".license.json"
                if any(os.path.realpath(v) != os.path.abspath(v) for v in (source, proof_path, brief_path)):
                    continue
                if not 28 <= os.path.getsize(source) <= 5_000_000:
                    continue
                with open(source, "rb") as handle:
                    data = handle.read(5_000_001)
                with open(proof_path, "rb") as handle:
                    raw = handle.read(MAX_PROOF + 1)
                proof = json.loads(raw)
                if (proof.get("refinementVersion")
                        or proof.get("registrationStatus") in ("HOLD_VISUAL_FIT_QA", "BLOCKED")
                        or proof.get("intakeMode") == "PRIVATE_ARCHIVE_ONLY"
                        or (kind == "Naval" and (proof.get("requiredSubjectDetailsMissing") is True
                            or re.match(r"^(?:HOLD|BLOCKED|PENDING|REJECTED)(?:_|$)", str(proof.get("registrationStatus", "")))))):
                    continue
                # 보관/입고의 같은 이름 원본이 다르면 임의 선택 금지.
                conflict = False
                for other in sources[1:]:
                    with open(other, "rb") as handle:
                        other_data = handle.read(5_000_001)
                    with open(other + ".license.json", "rb") as handle:
                        other_proof = handle.read(MAX_PROOF + 1)
                    if other_data != data or other_proof != raw:
                        conflict = True
                if conflict:
                    continue
                if any(subprocess.check_output(["git", "rev-parse", "HEAD:" + file],
                                               text=True, timeout=20, stderr=subprocess.DEVNULL).strip() != blob_sha(payload)
                       for file, payload in ((source, data), (proof_path, raw), (brief_path, brief))):
                    continue
                checked, reason = check_model_proof(kind, fn, data, raw, transfer_only=True)
                if not checked or reason or checked.get("derived") is not True:
                    continue
                digest = hashlib.sha256(data).hexdigest()
                if any(v.get("sourceSha256") == digest and k != key for k, v in registry.items()):
                    continue
                geometry = inspect_held_animal_glb(data)
            except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError, struct.error, subprocess.SubprocessError):
                continue
            scenes.append({"name": name, "sceneKind": kind, "targets": [key], "source": source,
                           "directModel": True, "derivedPortModel": True,
                           "requiredSubjectDetailsMissing": proof.get("requiredSubjectDetailsMissing") is True,
                           "sourceProofSha256": hashlib.sha256(raw).hexdigest(),
                           "portBriefPath": brief_path, "portBriefSha256": hashlib.sha256(brief).hexdigest(),
                           "modelMembers": [{"member": fn, "format": "GLB", "bytes": len(data), "sha256": digest}],
                           "sourceSha256": digest, "bytes": len(data), "license": proof["license"],
                           "sourceUrl": proof["source"], "geometry": geometry,
                           "regionalAdaptationRequired": False, "sourceProvenanceVerified": True,
                           "visualQualityApproved": False, "registrationApproved": False,
                           "actualRobloxRuntimeVerified": False, "state": "HELD_SCENE_SOURCE_VISUAL_REVIEW_PENDING"})
    candidates = [row for row in report["candidates"] + report.get("sceneCandidates", []) if row.get("modelMembers")]
    # 기존 메인 장부의 동일 원본 관찰만 순환 우선순위에 사용한다. 승인이나 현재 렌더 증거로 승격하지 않는다.
    last = {}
    try:
        previous_audit = json.loads(subprocess.check_output(
            ["git", "show", "HEAD:" + os.path.join(root, "assets-wanted.json")],
            timeout=30, stderr=subprocess.DEVNULL))["animalSourcePractice"]
        previous = previous_audit["candidates"] + previous_audit.get("sceneCandidates", [])
        last = previous_audit.get("lastPreviewRun", {})
        if isinstance(last, dict):
            # 과거 실행 요약만 보존하며 신규 다운로드·렌더 승인으로 재사용하지 않는다.
            report["lastPreviewRun"] = last
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
        previous = []
        last = {}
    if not isinstance(last, dict):
        last = {}
    prior = {(r.get("sceneKind"), r.get("name"), r.get("sourceSha256"), r.get("sourceProofSha256"), r.get("portBriefSha256"), tuple(m.get("sha256") for m in r.get("modelMembers", []))): r
             for r in previous if isinstance(r, dict)}
    for row in candidates:
        identity = (row.get("sceneKind"), row["name"], row["sourceSha256"], row.get("sourceProofSha256"), row.get("portBriefSha256"), tuple(m["sha256"] for m in row["modelMembers"]))
        old = prior.get(identity, {})
        # 동일 원본의 최근 렌더·수리 결과는 이력으로만 보존한다.
        # 현재 실행의 sourcePreview/qualityCandidate는 실제 신규 파일 검증에서만 채운다.
        member_hashes = {m["sha256"] for m in row["modelMembers"]}
        for live_key, history_key, valid_states in (
                ("sourcePreview", "lastSourcePreview",
                 ("RENDERED_AWAITING_VISUAL_REVIEW", "RENDER_FAILED_RETRY")),
                ("qualityCandidate", "lastQualityCandidate",
                 ("QUALITY_CANDIDATE_RETRY_REQUIRED", "QUALITY_CANDIDATE_RENDERED_AWAITING_COMPARISON",
                  "FORMAT_CANDIDATE_RENDERED_AWAITING_SOURCE_REVIEW"))):
            latest = old.get(live_key, {})
            historical = old.get(history_key, {})
            for evidence, run_id in ((latest, last.get("runId", "")),
                                     (historical, historical.get("runId", "") if isinstance(historical, dict) else "")):
                if (not isinstance(evidence, dict) or evidence.get("state") not in valid_states
                        or evidence.get("sourceMemberSha256") not in member_hashes
                        or evidence.get("registrationApproved") is not False
                        or evidence.get("visualQualityApproved") is not False
                        or evidence.get("nativeRuntimeVerified", False) is not False
                        or not isinstance(run_id, str) or not re.fullmatch(r"[0-9]{1,20}", run_id)):
                    continue
                # 기록당 한 건만 유지하며 임시 산출물 경로를 현재 파일로 참조하지 않는다.
                record = {k: evidence[k] for k in ("state", "sourceMemberSha256", "triangles",
                          "trianglesBefore", "trianglesAfter", "sha256", "bytes", "failureReason",
                          "frames", "renderer", "originalPreserved",
                          "structureFindings", "structureMeasurement", "nativeImageCheck", "method",
                          "repairedFields", "jointCount", "animationCount", "createdEpoch") if k in evidence}
                record.update(runId=run_id, historicalOnly=True, registrationApproved=False,
                              visualQualityApproved=False, nativeRuntimeVerified=False)
                row[history_key] = record
                break
        observation = old.get("sourceVisualObservation", {})
        if (observation.get("state") in ("SOURCE_VISUAL_RETRY_REQUIRED", "SOURCE_VISUAL_OBSERVED_ONLY",
                "VISUAL_OBSERVATION_UNCERTAIN", "VISUAL_CONTENT_BLOCKED", "VISUAL_IDENTITY_REPAIR_REQUIRED")
                and observation.get("registrationApproved") is False
                and observation.get("visualQualityApproved") is False):
            row["sourceVisualObservation"] = observation
            # 기존 장부의 정확히 동일한 완성품 승인만 보존한다. 새 관찰 실패나 해시 변경은 승인으로 승격하지 않는다.
            approval = old.get("sourceVisualContentReview", {})
            if (row.get("projectOriginal") is True and approval.get("reviewer") == "vibe"
                    and approval.get("method") == "VIBE_AGENT_VISUAL_REVIEW"
                    and approval.get("reviewScope") == "SOURCE_REGISTRATION_ONLY"
                    and approval.get("registrationApproved") is True and approval.get("nativeRuntimeVerified") is False
                    and approval.get("sourceSha256") == row["sourceSha256"] == observation.get("sourceMemberSha256")
                    and approval.get("sourceProofSha256") == row.get("sourceProofSha256") == observation.get("sourceProofSha256")
                    and row.get("targets") == [approval.get("targetAssetKey")] and approval.get("targetAssetKey") == observation.get("targetAssetKey")
                    and observation.get("state") == "SOURCE_VISUAL_OBSERVED_ONLY"
                    and all(approval.get(k) is True and observation.get(k) is True for k in ("subjectMatch", "contentSafe", "silhouetteClear", "visualQuality", "historicalFit"))
                    and approval.get("uncertain") is False and observation.get("uncertain") is False
                    and all(approval.get(k) == observation.get(k) for k in ("frameSha256", "sourceRevision", "responseSha256"))):
                row["sourceVisualContentReview"] = approval
            if (row.get("sceneKind") in ("Town", "Naval", "Terrain")
                    and row.get("regionalAdaptationRequired") is not True
                    and observation.get("state") == "SOURCE_VISUAL_OBSERVED_ONLY"
                    and observation.get("subjectMatch") is True and observation.get("contentSafe") is True
                    and observation.get("silhouetteClear") is True and observation.get("uncertain") is False
                    and approval.get("reviewScope") == "SOURCE_REGISTRATION_ONLY"
                    and approval.get("reviewer") == "vibe" and approval.get("method") == "VIBE_AGENT_VISUAL_REVIEW"
                    and approval.get("registrationApproved") is True and approval.get("nativeRuntimeVerified") is False
                    and approval.get("sourceSha256") == row["sourceSha256"] == observation.get("sourceMemberSha256")
                    and row.get("targets") == [approval.get("targetAssetKey")]
                    and approval.get("targetAssetKey") == observation.get("targetAssetKey")
                    and all(approval.get(k) == observation.get(k) for k in ("sourceRevision", "frameSha256", "responseSha256"))
                    and (row.get("derivedPortModel") is not True or
                         (approval.get("derivedPortModel") is True and approval.get("historicalFit") is True
                          and approval.get("visualQuality") is True and str(approval.get("provider", "")).startswith("local:")
                          and all(approval.get(k) == row.get(k) == observation.get(k)
                                  for k in ("sourceProofSha256", "portBriefSha256", "portBriefPath"))))):
                row["sourceVisualContentReview"] = approval
        # 이전 개선 비교는 기록만 보존하고 현재 파일/렌더 또는 승인으로 사용하지 않는다.
        previous_quality = old.get("qualityCandidate", {})
        comparison = previous_quality.get("comparison") or old.get("lastQualityComparison")
        if (isinstance(comparison, dict) and len(row["modelMembers"]) == 1
                and comparison.get("sourceMemberSha256") == row["modelMembers"][0]["sha256"]
                and comparison.get("registrationApproved") is False
                and comparison.get("visualQualityApproved") is False
                and comparison.get("nativeRuntimeVerified") is False):
            row["lastQualityComparison"] = comparison
        if old.get("priorRenderRetry") is True or old.get("sourcePreview", {}).get("state") == "RENDER_FAILED_RETRY":
            row["priorRenderRetry"] = True
            reason = old.get("sourcePreview", {}).get("failureReason") or old.get("priorRenderFailureReason")
            if isinstance(reason, str) and re.fullmatch(r"SOURCE_PREVIEW_[A-Z_]+", reason):
                row["priorRenderFailureReason"] = reason
        geometry = row.get("geometry", {})
        if row.get("sceneKind") and type(geometry.get("triangles")) is int:
            row["geometryQualityState"] = "SCENE_GEOMETRY_MEASURED"
        elif type(geometry.get("triangles")) is int:
            row["geometryQualityState"] = ("MOBILE_BUDGET_MET" if geometry.get("mobileGeometryWithinBudget") is True
                                           else "SOURCE_GEOMETRY_REPAIR_REQUIRED")
    report["sourcePreviewState"] = "NOT_REQUESTED" if not out else "NO_MODEL_CANDIDATES"
    if not out or not candidates:
        return
    if os.environ.get("MARE_BLENDER_PREFLIGHT_OK") == "false":
        report["sourcePreviewState"] = "BLENDER_PREFLIGHT_RETRY_REQUIRED"
        print("MARE_BLENDER_PREFLIGHT_RETRY_REQUIRED")
        return
    # 현재 렌더 함수에서도 기존 중앙 차단 해시를 직접 읽는다.
    # 다른 함수의 지역 변수나 이전 장부를 안전 정책 대신 사용하지 않는다.
    try:
        safety = read_json("company-learning/platform-release-roadmap.json")[
            "livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]
        if safety.get("enabled") is not True:
            raise ValueError("SOURCE_SAFETY_POLICY_DISABLED")
        blocked_hashes = {h for row in safety["blockedAssets"] for h in (row.get("sha256") or [])}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        report["sourcePreviewState"] = "SOURCE_SAFETY_POLICY_UNVERIFIED"
        return
    import shutil
    blender = shutil.which("blender")
    if not blender:
        report["sourcePreviewState"] = "BLENDER_UNAVAILABLE"
        return
    out = os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    report["sourcePreviewState"] = "RENDER_EVIDENCE_ONLY"
    # 한 번에 세 건씩만 순환하고 원본별 렌더 시간을 제한한다.
    import time
    # 동일 원본과 증빙 대조가 끝난 승인 건은 다시 렌더하지 않는다.
    candidates = [row for row in candidates
                  if row.get("sourceVisualContentReview", {}).get("registrationApproved") is not True]
    if not candidates:
        return
    slot = int(time.time() // 300) * 3
    ordered = candidates[slot % len(candidates):] + candidates[:slot % len(candidates)]
    retry = [row for row in ordered if row.get("priorRenderRetry") or
             row.get("sourceVisualObservation", {}).get("state") == "SOURCE_VISUAL_RETRY_REQUIRED"]
    # 동일 종의 손상된 구형 압축 원본이 반복 검사 자리를 독점하지 않게 한다.
    # 이미 해시·GLB 구조를 검증한 다른 원본이 있으면 먼저 시각 검사한다.
    # 기존 원본 자체의 실패는 별도로 남기고 승인·수리 완료로 표시하지 않는다.
    deferred = []
    for row in list(retry):
        last_format = row.get("lastQualityCandidate", {})
        epoch = last_format.get("createdEpoch")
        if (last_format.get("state") == "FORMAT_CANDIDATE_RENDERED_AWAITING_SOURCE_REVIEW"
                and len(row["modelMembers"]) == 1
                and last_format.get("sourceMemberSha256") == row["modelMembers"][0]["sha256"]
                and type(epoch) in (int, float) and 0 <= time.time() - epoch < 172800):
            retry.remove(row)
            deferred.append(row)
            print("MARE_ANIMAL_FORMAT_CANDIDATE_RECENT", row["name"])
            continue
        if (row.get("directModel") is True
                or row.get("priorRenderFailureReason") != "SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE"):
            continue
        alternatives = [other for other in ordered
                        if other.get("directModel") is True and other["name"] == row["name"]
                        and set(other["targets"]) == set(row["targets"])
                        and other.get("license") == "CC0-1.0"
                        and (other.get("geometry", {}).get("triangles") or 0) > 0
                        and other.get("priorRenderFailureReason") != "SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE"
                        and other.get("sourceVisualObservation", {}).get("state")
                            not in ("VISUAL_CONTENT_BLOCKED", "VISUAL_IDENTITY_REPAIR_REQUIRED")]
        if alternatives:
            replacement = alternatives[0]
            retry.remove(row)
            deferred.append(row)
            # 이번 실행에서 실제로 렌더하지 않은 원본은 신규 실패로 집계하지 않는다.
            # 기존 실패 사유와 재시도 상태는 보존하여 대체 원본이 사라지면 복구 대상으로 돌아간다.
            row["sourcePreview"] = {"state": "DEFERRED_TEXTURE_ALTERNATE",
                                    "failureReason": row["priorRenderFailureReason"],
                                    "registrationApproved": False, "visualQualityApproved": False}
            row["alternateSourceState"] = "VERIFIED_GLB_PRIORITY_ORIGINAL_TEXTURE_UNRESOLVED"
            print("MARE_ANIMAL_TEXTURE_ORIGINAL_DEFERRED", row["name"])
            observation = replacement.get("sourceVisualObservation", {})
            already_observed = (
                observation.get("state") == "SOURCE_VISUAL_OBSERVED_ONLY"
                and len(replacement["modelMembers"]) == 1
                and observation.get("sourceMemberSha256") == replacement["modelMembers"][0]["sha256"]
                and observation.get("contentSafe") is True
                and observation.get("speciesMatch") is True
                and observation.get("uncertain") is False)
            # 검수된 대체 원본은 일반 품질 수리 순환에 맡겨 다른 종의 재시도를 막지 않는다.
            if not already_observed:
                if replacement in retry:
                    retry.remove(replacement)
                retry.insert(0, replacement)
                print("MARE_ANIMAL_TEXTURE_ALTERNATE_PRIORITY", row["name"])
    fresh = [row for row in ordered if not row.get("sourceVisualObservation") and not row.get("priorRenderRetry")]
    preferred = [row for row in fresh if row.get("geometryQualityState") != "SOURCE_GEOMETRY_REPAIR_REQUIRED"]
    # 한 자리만 실제 수리에 배정하고 기존 신규·재시도 순환도 유지한다.
    quality = [row for row in ordered if not row.get("sceneKind") and row.get("directModel") is True
               and len(row["modelMembers"]) == 1 and row["modelMembers"][0]["format"] == "GLB"
               and row.get("lastQualityComparison", {}).get("state") not in (
                   "QUALITY_COMPARISON_OBSERVED_ONLY", "QUALITY_COMPARISON_CONTENT_BLOCKED")
               and row.get("sourceVisualObservation", {}).get("state") == "SOURCE_VISUAL_OBSERVED_ONLY"
               and row["sourceVisualObservation"].get("sourceMemberSha256") == row["modelMembers"][0]["sha256"]
               and row["sourceVisualObservation"].get("contentSafe") is True
               and row["sourceVisualObservation"].get("uncertain") is False
               and ((row.get("license") == "CC0-1.0"
                     and row.get("geometryQualityState") == "SOURCE_GEOMETRY_REPAIR_REQUIRED"
                     and 0 < (row.get("geometry", {}).get("triangles") or 0) < 1000
                     and row["sourceVisualObservation"].get("speciesMatch") is True)
                    or (row.get("projectOriginal") is True
                        and row.get("sourceProvenanceVerified") is True
                        and row.get("license") == "PROJECT_ORIGINAL_ART"
                        and 1000 <= (row.get("geometry", {}).get("triangles") or 0) <= 3000
                        and row.get("sourceVisualContentReview", {}).get("registrationApproved") is not True
                        and row["sourceVisualObservation"].get("subjectMatch") is True
                        and row["sourceVisualObservation"].get("visualQuality") is False
                        and not (row.get("lastQualityCandidate", {}).get("sourceMemberSha256") == row["modelMembers"][0]["sha256"]
                                 and row["lastQualityCandidate"].get("failureReason") in (
                                     "ANIMAL_QUALITY_NO_SURFACE_REPAIR", "ANIMAL_QUALITY_SOURCE_UNSUPPORTED"))))]
    # 실제 GLB 재제작에 성공했지만 무료 검수 한도 등으로 비교가 중단된 원본을 먼저 마무리한다.
    # 과거 성공은 우선순위에만 사용하고 현재 GLB/이미지/권리 검사를 다시 실행한다.
    quality.sort(key=lambda row: (
        not (row.get("lastQualityCandidate", {}).get("state") == "QUALITY_CANDIDATE_RENDERED_AWAITING_COMPARISON"
             and row["lastQualityCandidate"].get("sourceMemberSha256") == row["modelMembers"][0]["sha256"]
             and row.get("lastQualityComparison", {}).get("state") == "QUALITY_COMPARISON_RETRY_REQUIRED"
             and row["lastQualityComparison"].get("sourceMemberSha256") == row["modelMembers"][0]["sha256"]
             and row["lastQualityComparison"].get("candidateSha256") == row["lastQualityCandidate"].get("sha256")),
        int(row.get("lastQualityCandidate", {}).get("runId") or "0")))
    selected = []
    # 기존 3개 검수 자리 중 하나는 배경 누락/재시도 후보에 보장한다.
    pending_scenes = [row for row in ordered if row.get("sceneKind") and
                      # 필수 외형 누락은 보류 장부에 남기되 기존 검수 자리를 소모하지 않는다.
                      not (row.get("derivedPortModel") is True and row.get("requiredSubjectDetailsMissing") is True) and
                      row.get("sourceVisualContentReview", {}).get("registrationApproved") is not True and
                      row.get("sourceVisualObservation", {}).get("state") not in
                      ("VISUAL_CONTENT_BLOCKED", "VISUAL_IDENTITY_REPAIR_REQUIRED") and
                      (row.get("sourceVisualObservation", {}).get("state") != "SOURCE_VISUAL_OBSERVED_ONLY"
                       or (row.get("regionalAdaptationRequired") is not True
                           and row.get("sourceProvenanceVerified") is True))]
    # 실제 등록에 가까운 완성품을 먼저 검수하되 지역 부품도 기존 순환에서 관찰한다.
    pending_scenes.sort(key=lambda row: (row.get("derivedPortModel") is not True,
                                        row.get("regionalAdaptationRequired") is True,
                                        row.get("sourceProvenanceVerified") is not True))
    pending_scene = next(iter(pending_scenes), None)
    if pending_scene is not None:
        selected.append(pending_scene)
    # [무료 한도 복구] 기존 항구 로컬 모델 준비가 실제 확인된 회차에서만
    # 외부 무료 한도에 막혔던 자리 하나를 독립적인 항구 완성품 검수로 돌린다.
    # 전체 3자리, 기존 동물 수리/재시도 1자리 및 모든 시각 승인 조건을 유지한다.
    extra_port_scene = None
    if (last.get("sourceVisualObservationState") == "FREE_VISION_QUOTA_RETRY_REQUIRED"
            and os.environ.get("MARE_DERIVED_PORT_VISION_MODEL") == "qwen3-vl:2b-instruct"
            and pending_scene is not None and pending_scene.get("derivedPortModel") is True):
        eligible = [row for row in pending_scenes if row not in selected and row not in deferred
                    and row.get("sceneKind") in ("Town", "Naval") and row.get("derivedPortModel") is True
                    and row.get("sourceProvenanceVerified") is True
                    and row.get("regionalAdaptationRequired") is not True]
        # 신규·오래 기다린 원본부터. 이전 렌더 기록은 순서에만 사용하고 승인으로 쓰지 않는다.
        eligible.sort(key=lambda row: int(row.get("lastSourcePreview", {}).get("runId") or "0"))
        if eligible:
            extra_port_scene = eligible[0]
            selected.append(extra_port_scene)
            print("MARE_LOCAL_PORT_QUOTA_RECOVERY_SLOT", extra_port_scene["name"])
    reserve_animal = extra_port_scene is not None and any(
        not row.get("sceneKind") and row not in deferred for row in ordered)
    # 동일 원본의 확정 관찰은 승인으로 승격하지 않고 그대로 보존한다.
    # 실제로 한 번 판단한 단일 모델은 새 품질 후보가 없으면 마지막 순환에서 반복 렌더하지 않는다.
    remaining = [row for row in ordered if row.get("sceneKind")
                 or len(row["modelMembers"]) != 1
                 or row.get("sourceVisualObservation", {}).get("sourceMemberSha256") != row["modelMembers"][0]["sha256"]
                 or row.get("sourceVisualObservation", {}).get("state") not in (
                     "SOURCE_VISUAL_OBSERVED_ONLY", "VISUAL_CONTENT_BLOCKED", "VISUAL_IDENTITY_REPAIR_REQUIRED")
                 or len(row.get("sourceVisualObservation", {}).get("frameSha256", [])) != 3
                 or not re.fullmatch(r"[a-f0-9]{64}", str(row.get("sourceVisualObservation", {}).get("responseSha256", "")))]
    # 공개 검수 승인된 오너 제작 원본은 기존 남은 자리를 우선 사용한다.
    project_pending = [row for row in ordered if row.get("projectOriginal") is True
                       and row.get("sourceVisualContentReview", {}).get("registrationApproved") is not True
                       and row.get("sourceVisualObservation", {}).get("state") not in
                           ("VISUAL_CONTENT_BLOCKED", "VISUAL_IDENTITY_REPAIR_REQUIRED")]
    # 먼저 아직 관찰하지 않은 제작 원본을 순환한다. 같은 실패가 신규 원본의
    # 두 자리를 반복 점유하지 않도록 기존 회차 순서는 각 그룹 안에서 유지한다.
    project_pending.sort(key=lambda row: (
        bool(row.get("priorRenderRetry") or row.get("sourceVisualObservation")),
        int(row.get("lastSourcePreview", {}).get("runId") or "0")))
    # 신규 제작 원본이 두 자리를 모두 차지하면 보류 수리가 영구히 밀린다.
    # 기존 3자리 안에서 수리 1자리와 신규 원본을 함께 순환한다.
    # 항구 복구로 동물 자리가 하나뿐이면 마지막 실행이 더 오래된 쪽부터 배정한다.
    first_pools = ((quality, 1), (project_pending, 2))
    if reserve_animal and quality and project_pending:
        repair_run = int(quality[0].get("lastQualityCandidate", {}).get("runId") or "0")
        project_run = int(project_pending[0].get("lastSourcePreview", {}).get("runId") or "0")
        if project_run < repair_run:
            first_pools = ((project_pending, 2), (quality, 1))
    for pool, limit in (*first_pools, (retry, 1), (preferred, 1), (fresh, 3), (retry, 3), (remaining, 3)):
        for row in pool:
            if len(selected) >= 3 or limit <= 0:
                break
            if row.get("sceneKind") and (row not in pending_scenes or reserve_animal):
                continue
            if row.get("projectOriginal") is True and row not in project_pending:
                continue
            if row not in selected and row not in deferred:
                # 같은 동물 슬롯의 서로 다른 원본은 한 실행에서 중복 렌더하지 않는다.
                if not row.get("sceneKind") and any(
                        not other.get("sceneKind") and
                        {key.removeprefix("Animals/") for key in row["targets"]} &
                        {key.removeprefix("Animals/") for key in other["targets"]}
                        for other in selected):
                    continue
                selected.append(row)
                limit -= 1
    quality_selected = next((row for row in selected if row in quality), None)
    # 한 회차 렌더에 12분을 공유한다. 검수 해상도·증빙은 유지하고 남은 원본은 다음 회차로 넘긴다.
    render_deadline = time.monotonic() + 720
    # 독립 원본의 기존 렌더 3자리만 최대 두 작업으로 병렬 처리한다.
    # 같은 산출물 경로를 사용할 수 있거나 실행기가 작으면 기존 순차 방식 유지.
    cpu_count = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else (os.cpu_count() or 1)
    frame_keys = [(row["sourceSha256"][:16], member["sha256"][:16])
                  for row in selected for member in row["modelMembers"]
                  if member["format"] in ("BLEND", "GLB")]
    render_workers = 2 if (cpu_count >= 4 and len(selected) >= 2
                           and len(frame_keys) == len(set(frame_keys)) == len(selected)) else 1
    render_threads = max(1, cpu_count // render_workers)
    thread_args = ["--threads", str(render_threads)] if render_workers > 1 else []
    print("MARE_SOURCE_PREVIEW_WORKERS", render_workers, "SELECTED", len(selected))

    def render_selected(row):
        if render_deadline - time.monotonic() < 120:
            print("MARE_ANIMAL_PREVIEW_BUDGET_DEFERRED", row["name"])
            return
        row.pop("priorRenderRetry", None)
        row.pop("priorRenderFailureReason", None)
        row["sourcePreview"] = {"state": "UNVERIFIED", "registrationApproved": False,
                                "visualQualityApproved": False}
        members = [m for m in row["modelMembers"] if m["format"] in ("BLEND", "GLB")]
        if len(members) != 1:
            return
        member = members[0]
        row["sourcePreview"]["sourceMemberSha256"] = member["sha256"]
        key = row["sourceSha256"][:16] + "-" + member["sha256"][:16]
        frame_dir = os.path.join(out, key)
        try:
            if row.get("directModel") is True:
                if os.path.islink(row["source"]):
                    raise ValueError("SOURCE_PREVIEW_DIRECT_PATH")
                size = os.path.getsize(row["source"])
                if size != row["bytes"] or not 0 < size <= 5_000_000:
                    raise ValueError("SOURCE_PREVIEW_SIZE")
                with open(row["source"], "rb") as handle:
                    data = handle.read(5_000_001)
            elif row.get("sharedBlend") is True:
                # 고정 공용 원본만 허용하고 LFS 포인터는 실제 파일로 읽은 뒤 다시 해시 대조한다.
                name = os.path.basename(row["source"])
                size = row["bytes"]
                if (name not in ("deer-male-rigged.blend", "deer-female-rigged.blend")
                        or row["source"] != "assets/external/simple-rpg/priority-v1/" + name
                        or row["sourceSha256"] in blocked_hashes or row["name"] != "deer"
                        or type(size) is not int or not 0 < size <= 8_000_000
                        or member != {"member": name, "format": "BLEND", "bytes": size, "sha256": row["sourceSha256"]}):
                    raise ValueError("SOURCE_PREVIEW_DIRECT_EVIDENCE")
                data = subprocess.check_output(["git", "show", "HEAD:" + row["source"]],
                                               timeout=45, stderr=subprocess.DEVNULL)
                pointer = ("version https://git-lfs.github.com/spec/v1\noid sha256:" + row["sourceSha256"]
                           + "\nsize " + str(size) + "\n").encode("ascii")
                if data == pointer:
                    data = subprocess.check_output(["git", "lfs", "smudge", "--", row["source"]], input=data,
                        env={**os.environ, "GIT_LFS_SKIP_SMUDGE": "0"}, timeout=90, stderr=subprocess.DEVNULL)
                if not data.startswith((b"BLENDER", b"\x1f\x8b", b"\x28\xb5\x2f\xfd")):
                    raise ValueError("SOURCE_PREVIEW_DIRECT_EVIDENCE")
            else:
                size = int(subprocess.check_output(["git", "cat-file", "-s", "HEAD:" + row["source"]],
                                                  timeout=30, stderr=subprocess.DEVNULL))
                if size != row["bytes"] or not 0 < size <= 5_000_000:
                    raise ValueError("SOURCE_PREVIEW_SIZE")
                data = subprocess.check_output(["git", "show", "HEAD:" + row["source"]],
                                               timeout=45, stderr=subprocess.DEVNULL)
            if len(data) != size or hashlib.sha256(data).hexdigest() != row["sourceSha256"]:
                raise ValueError("SOURCE_PREVIEW_ARCHIVE_HASH")
            with tempfile.TemporaryDirectory(prefix="mare-animal-review-") as temp:
                if row.get("directModel") is True:
                    if (member["sha256"] != row["sourceSha256"] or member["bytes"] != size
                            or member["format"] != "GLB" or member["member"] != os.path.basename(row["source"])):
                        raise ValueError("SOURCE_PREVIEW_DIRECT_EVIDENCE")
                    inspect_held_animal_glb(data)
                    source = os.path.join(temp, "original.glb")
                    with open(source, "xb") as handle:
                        handle.write(data)
                elif row.get("sharedBlend") is True:
                    source = os.path.join(temp, "original.blend")
                    with open(source, "xb") as handle:
                        handle.write(data)
                else:
                    source = materialize_animal_review_member(data, os.path.basename(row["source"]),
                                                              row["name"], member, temp)
                audit_path = os.path.join(temp, "audit.json")
                # 외부 모델을 여는 파서는 자동 스크립트를 실행하지 않고 인증 환경도 넘기지 않는다.
                safe_env = {"PATH": os.environ.get("PATH", ""), "HOME": temp, "TMPDIR": temp,
                            "LANG": "C.UTF-8", "LIBGL_ALWAYS_SOFTWARE": "1"}
                if render_workers > 1:
                    safe_env["LP_NUM_THREADS"] = str(render_threads)
                os.makedirs(frame_dir, exist_ok=True)
                quality_path = os.path.join(frame_dir, "quality.glb")
                repair_args = (["--animal-quality-candidate", "--candidate-output", quality_path]
                               if row is quality_selected else [])
                with tempfile.TemporaryFile() as diagnostic:
                    completed = subprocess.run([blender, "--background", "--factory-startup", "--disable-autoexec", *thread_args,
                                    "--python-exit-code", "1", "--python",
                                    os.path.abspath("tools/vibe_mesh_audit.py"), "--",
                                    "--input", source, "--output", audit_path,
                                    "--source-preview-dir", frame_dir] + repair_args, cwd=temp, env=safe_env,
                                   timeout=min(600, max(1, int(render_deadline - time.monotonic()))),
                                   check=False, stdout=diagnostic, stderr=subprocess.STDOUT)
                    if completed.returncode:
                        # 원본 모델의 임의 텍스트나 경로를 기록하지 않는다. 고정 단계·오류 종류·코드 위치만 남긴다.
                        diagnostic.seek(max(0, diagnostic.tell()-65536))
                        tail = diagnostic.read(65536).decode("utf-8", errors="replace")
                        reasons = ("SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE", "SOURCE_PREVIEW_EXTERNAL_LIBRARY",
                                   "SOURCE_PREVIEW_NO_FINITE_MESH", "SOURCE_PREVIEW_EMPTY_BOUNDS",
                                   "SOURCE_PREVIEW_INVALID_IMAGE")
                        stages = re.findall(r"(?m)^MARE_SOURCE_PREVIEW_STAGE (IMPORT|MEASURE|TEXTURE|SCENE|RENDER_FRONT|RENDER_REAR|RENDER_SIDE|OUTPUT)\s*$", tail)
                        locations = re.findall(r'(?m)^\s*File "[^"\r\n]*/vibe_mesh_audit\.py", line ([0-9]{1,5}),', tail)
                        types = re.findall(r"(?m)^(AttributeError|TypeError|ValueError|RuntimeError|ImportError|ModuleNotFoundError|OSError|NameError|KeyError|MemoryError|SystemError):", tail)
                        gpu = bool(re.search(r"(?i)(EGL_NOT_INITIALIZED|EGL_BAD_[A-Z_]+|failed to create (?:an? )?(?:EGL|OpenGL) context|unable to open a display|GPU context creation failed)", tail))
                        reason = next((reason for reason in reasons if reason in tail), None)
                        if reason is None:
                            reason = ("SOURCE_PREVIEW_GPU_CONTEXT" if gpu else
                                      "SOURCE_PREVIEW_PROCESS_SIGNAL" if completed.returncode < 0 else
                                      "SOURCE_PREVIEW_PYTHON_EXCEPTION" if types else "SOURCE_PREVIEW_BLENDER_FAILED")
                        evidence = {"stage": stages[-1] if stages else "STARTUP",
                                    "exitCode": completed.returncode,
                                    "exceptionType": types[-1] if types else "UNKNOWN",
                                    "scriptLine": int(locations[-1]) if locations else None}
                        row["sourcePreview"]["failureDiagnostic"] = evidence
                        print("MARE_ANIMAL_RENDER_DIAGNOSTIC", row["name"], json.dumps(evidence, sort_keys=True))
                        # 원본 가져오기 실패 중 실제 시간 경계 표기 오류만 원본과 분리해 복구한다.
                        if (evidence["stage"] == "IMPORT" and row.get("projectOriginal") is True
                                and row.get("sourceProvenanceVerified") is True
                                and row.get("directModel") is True and not row.get("sceneKind")
                                and member["format"] == "GLB"
                                and row.get("license") in ("CC0-1.0", "PROJECT_ORIGINAL_ART")):
                            from glb_tool import Glb
                            original = Glb(data)
                            before_binary = original.bin
                            fields = original.repair_animation_time_bounds()
                            if fields:
                                derived = original.to_bytes()
                                digest = hashlib.sha256(derived).hexdigest()
                                geometry = inspect_held_animal_glb(data)
                                if (len(derived) > 5_000_000 or digest == member["sha256"]
                                        or Glb(derived).bin != before_binary
                                        or inspect_held_animal_glb(derived) != geometry):
                                    raise ValueError("SOURCE_PREVIEW_FORMAT_REPAIR_STRUCTURE")
                                with open(quality_path, "xb") as handle:
                                    handle.write(derived)
                                quality_dir = os.path.join(frame_dir, "quality")
                                candidate_audit_path = os.path.join(temp, "quality-audit.json")
                                subprocess.run([blender, "--background", "--factory-startup", "--disable-autoexec", *thread_args,
                                                "--python-exit-code", "1", "--python", os.path.abspath("tools/vibe_mesh_audit.py"),
                                                "--", "--input", quality_path, "--output", candidate_audit_path,
                                                "--source-preview-dir", quality_dir], cwd=temp, env=safe_env,
                                               timeout=min(600, max(1, int(render_deadline - time.monotonic()))),
                                               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                                checked = read_json(candidate_audit_path)
                                candidate_preview = checked["sourcePreview"]
                                frames = candidate_preview["frames"]
                                if (candidate_preview["sourceSha256"] != digest or len(frames) != 3
                                        or {f["name"] for f in frames} != {"front.png", "rear.png", "side.png"}
                                        or checked["triangles"] != geometry["triangles"]
                                        or sum(a["bones"] for a in checked["armatures"]) != geometry["jointCount"]
                                        or len(checked["actions"]) != geometry["animationCount"]):
                                    raise ValueError("SOURCE_PREVIEW_FORMAT_REPAIR_EVIDENCE")
                                for frame in frames:
                                    with open(os.path.join(quality_dir, frame["name"]), "rb") as handle:
                                        blob = handle.read(5_000_001)
                                    if (len(blob) != frame["bytes"] or not 128 <= len(blob) <= 5_000_000
                                            or not blob.startswith(b"\x89PNG\r\n\x1a\n")
                                            or hashlib.sha256(blob).hexdigest() != frame["sha256"]):
                                        raise ValueError("SOURCE_PREVIEW_FORMAT_REPAIR_FRAME")
                                row["qualityCandidate"] = {
                                    "state": "FORMAT_CANDIDATE_RENDERED_AWAITING_SOURCE_REVIEW",
                                    "sourceMemberSha256": member["sha256"], "sha256": digest,
                                    "bytes": len(derived), "method": "ANIMATION_TIME_BOUNDS_ARRAY",
                                    "repairedFields": len(fields), "createdEpoch": int(time.time()),
                                    "trianglesBefore": geometry["triangles"], "trianglesAfter": geometry["triangles"],
                                    "jointCount": geometry["jointCount"], "animationCount": geometry["animationCount"],
                                    "artifactDirectory": key + "/quality", "frames": frames,
                                    "registrationApproved": False, "visualQualityApproved": False,
                                    "nativeRuntimeVerified": False, "originalPreserved": True}
                                row["sourcePreview"].update(state="RENDER_FAILED_RETRY", failureReason=reason)
                                print("MARE_ANIMAL_FORMAT_CANDIDATE_RENDERED", row["name"], len(fields))
                                return
                        raise ValueError(reason)
                audit = read_json(audit_path)
                preview = audit["sourcePreview"]
                if preview["sourceSha256"] != member["sha256"] or len(preview["frames"]) != 3:
                    raise ValueError("SOURCE_PREVIEW_EVIDENCE")
                frames = []
                for frame in preview["frames"]:
                    if frame["name"] not in ("front.png", "rear.png", "side.png"):
                        raise ValueError("SOURCE_PREVIEW_FRAME_NAME")
                    with open(os.path.join(frame_dir, frame["name"]), "rb") as handle:
                        blob = handle.read(5_000_001)
                    if (len(blob) != frame["bytes"] or len(blob) > 5_000_000
                            or hashlib.sha256(blob).hexdigest() != frame["sha256"]
                            or not blob.startswith(b"\x89PNG\r\n\x1a\n")):
                        raise ValueError("SOURCE_PREVIEW_FRAME_HASH")
                    frames.append(frame)
                if len({f["name"] for f in frames}) != 3:
                    raise ValueError("SOURCE_PREVIEW_FRAME_DUPLICATE")
                row["geometryQualityState"] = ("SCENE_GEOMETRY_MEASURED" if row.get("sceneKind") else
                                               "MOBILE_BUDGET_MET" if 1000 <= audit["triangles"] <= 3000
                                               and sum(a["bones"] for a in audit["armatures"]) <= 50
                                               else "SOURCE_GEOMETRY_REPAIR_REQUIRED")
                row["sourcePreview"] = {"state": "RENDERED_AWAITING_VISUAL_REVIEW",
                                        "artifactDirectory": key, "sourceMemberSha256": member["sha256"],
                                        "triangles": audit["triangles"], "frames": frames,
                                        "renderer": preview["renderer"],
                                        "ignoredReferenceImages": preview["ignoredReferenceImages"],
                                        "restoredTextureReferences": preview.get("restoredTextureReferences", 0),
                                        "registrationApproved": False, "visualQualityApproved": False}
                if row.get("sceneKind"):
                    # 기존 자체엔진의 픽셀 검사 재사용. 원작·시대·문화권 의미 판정과 분리한다.
                    try:
                        from studio_report import health, signature, scene_visual_similarity
                        from PIL import Image
                    except ImportError as error:
                        raise ValueError("SOURCE_PREVIEW_NATIVE_IMAGE_DEPENDENCY") from error
                    measurements = []
                    for frame in frames:
                        with Image.open(os.path.join(frame_dir, frame["name"])) as image:
                            if image.format != "PNG" or image.size != (640, 640):
                                raise ValueError("SOURCE_PREVIEW_INVALID_IMAGE")
                            metrics = {}
                            health(image, metrics)
                            hist, layout = signature(image)
                            # 기존 시각 특징을 작은 16진수로 저장한다. 원본 이미지 복제·별도 원장 없음.
                            mean = sum(image.convert("RGB").resize((96, 54)).convert("L").resize((32, 18)).tobytes()) / 576
                            metrics["colorSignature"] = bytes(round(v * 255) for v in hist).hex()
                            metrics["layoutSignature"] = bytes(max(0, min(255, round(v + mean))) for v in layout).hex()
                        measurements.append({"name": frame["name"], "sha256": frame["sha256"], **metrics})
                    empty = all(m["contrast"] < 1 for m in measurements)
                    native = {
                        "state": "EMPTY_RENDER_RETRY" if empty else "MEASURED_NOT_SEMANTIC",
                        "frames": measurements, "semanticVerified": False,
                        "registrationApproved": False}
                    # 같은 원본의 이전 촬영 및 동일 분류 합격 표본을 참고한다.
                    # 이전 실제 승인·원본·응답·3장 해시가 모두 맞는 경우만 합격 비교에 사용한다.
                    references = []
                    for other in previous:
                        if not isinstance(other, dict) or other.get("sceneKind") != row["sceneKind"]:
                            continue
                        source_hash = other.get("sourceSha256")
                        if not isinstance(source_hash, str) or not re.fullmatch(r"[a-f0-9]{64}", source_hash):
                            continue
                        if source_hash in blocked_hashes:
                            continue
                        same = source_hash == row["sourceSha256"] and other.get("name") == row["name"]
                        approval = other.get("sourceVisualContentReview", {})
                        observed = other.get("sourceVisualObservation", {})
                        for old_preview in (other.get("sourcePreview", {}), other.get("lastSourcePreview", {})):
                            old_native = old_preview.get("nativeImageCheck", {})
                            old_frames = old_native.get("frames", [])
                            if (old_preview.get("sourceMemberSha256") != source_hash
                                    or old_native.get("state") != "MEASURED_NOT_SEMANTIC"
                                    or old_native.get("semanticVerified") is not False
                                    or old_native.get("registrationApproved") is not False
                                    or not isinstance(old_frames, list) or len(old_frames) != 3):
                                continue
                            hashes = [f.get("sha256") for f in old_frames if isinstance(f, dict)]
                            if hashes != [f.get("sha256") for f in old_preview.get("frames", [])]:
                                continue
                            accepted = (approval.get("registrationApproved") is True
                                        and approval.get("reviewScope") == "SOURCE_REGISTRATION_ONLY"
                                        and approval.get("reviewer") == "vibe"
                                        and approval.get("sourceSha256") == source_hash
                                        and approval.get("targetAssetKey") == other["sceneKind"] + "/" + other["name"]
                                        and approval.get("frameSha256") == observed.get("frameSha256") == hashes
                                        and approval.get("responseSha256") == observed.get("responseSha256")
                                        and observed.get("state") == "SOURCE_VISUAL_OBSERVED_ONLY"
                                        and observed.get("sourceMemberSha256") == source_hash
                                        and observed.get("contentSafe") is True
                                        and observed.get("subjectMatch") is True
                                        and observed.get("uncertain") is False)
                            if not same and not accepted:
                                continue
                            score = scene_visual_similarity(measurements, old_frames)
                            if score is not None:
                                references.append({"sourceSha256": source_hash, "target": other["sceneKind"] + "/" + other["name"],
                                                   "basis": "SAME_ORIGINAL" if same else "APPROVED_REFERENCE",
                                                   "similarity": score})
                                break
                    native["referenceComparison"] = sorted(references, key=lambda v: (
                        v["basis"] != "SAME_ORIGINAL", -v["similarity"], v["target"]))[:3]
                    native["learningScope"] = "PIXEL_REFERENCE_ONLY"
                    row["sourcePreview"]["nativeImageCheck"] = native
                    if empty:
                        row["sourcePreview"]["state"] = "RENDER_FAILED_RETRY"
                        row["sourcePreview"]["failureReason"] = "SOURCE_PREVIEW_EMPTY_PIXELS"
                    print("MARE_SCENE_NATIVE_IMAGE_CHECK", row["name"], row["sourcePreview"]["nativeImageCheck"]["state"])
                if repair_args:
                    repair = audit.get("candidate", {})
                    quality_evidence = {"state": "QUALITY_CANDIDATE_RETRY_REQUIRED",
                                        "sourceMemberSha256": member["sha256"],
                                        "registrationApproved": False, "visualQualityApproved": False,
                                        "nativeRuntimeVerified": False, "originalPreserved": True}
                    row["qualityCandidate"] = quality_evidence
                    quality_frames_dir = os.path.join(frame_dir, "quality")
                    try:
                        if repair.get("created") is not True:
                            raise ValueError(repair.get("reason", "ANIMAL_QUALITY_CANDIDATE_FAILED"))
                        with open(quality_path, "rb") as handle:
                            derived = handle.read(5_000_001)
                        digest = hashlib.sha256(derived).hexdigest()
                        if (len(derived) > 5_000_000 or digest != repair.get("sha256")
                                or repair.get("sourceSha256") != member["sha256"] or digest == member["sha256"]):
                            raise ValueError("ANIMAL_QUALITY_CANDIDATE_HASH")
                        before_geometry = inspect_held_animal_glb(data)
                        after_geometry = inspect_held_animal_glb(derived)
                        # [실패 원인 분리] 실제 원본·파생 GLB 측정값만 기록한다.
                        # 등록 검사 기준은 완화하지 않고, 다음 수리 단계가 실패한 책임만 찾게 한다.
                        structure_findings = []
                        if after_geometry["mobileGeometryWithinBudget"] is not True:
                            structure_findings.append("MOBILE_BUDGET")
                        if after_geometry["triangles"] != repair["trianglesAfter"]:
                            structure_findings.append("EXPORTED_TRIANGLES")
                        if after_geometry["jointCount"] != before_geometry["jointCount"]:
                            structure_findings.append("JOINT_COUNT")
                        if after_geometry["animationCount"] != before_geometry["animationCount"]:
                            structure_findings.append("ANIMATION_COUNT")
                        if structure_findings:
                            quality_evidence["structureFindings"] = structure_findings
                            quality_evidence["structureMeasurement"] = {
                                "trianglesBefore": before_geometry["triangles"],
                                "trianglesPlanned": repair["trianglesAfter"],
                                "trianglesExported": after_geometry["triangles"],
                                "jointsBefore": before_geometry["jointCount"],
                                "jointsExported": after_geometry["jointCount"],
                                "animationsBefore": before_geometry["animationCount"],
                                "animationsExported": after_geometry["animationCount"]}
                            print("MARE_ANIMAL_QUALITY_STRUCTURE_FAILURE", row["name"],
                                  json.dumps({"findings": structure_findings,
                                              **quality_evidence["structureMeasurement"]}, sort_keys=True))
                            raise ValueError("ANIMAL_QUALITY_CANDIDATE_STRUCTURE")
                        before_doc = json.loads(data[20:20 + struct.unpack_from("<I", data, 12)[0]])
                        after_doc = json.loads(derived[20:20 + struct.unpack_from("<I", derived, 12)[0]])
                        # 다시 내보낼 때 재압축은 허용하지만 재질·이미지·동작의 소실은 허용하지 않는다.
                        for field in ("materials", "images", "textures"):
                            if len(after_doc.get(field, [])) < len(before_doc.get(field, [])):
                                raise ValueError("ANIMAL_QUALITY_CANDIDATE_MATERIAL_LOSS")
                        candidate_audit_path = os.path.join(temp, "quality-audit.json")
                        subprocess.run([blender, "--background", "--factory-startup", "--disable-autoexec", *thread_args,
                                        "--python-exit-code", "1", "--python", os.path.abspath("tools/vibe_mesh_audit.py"),
                                        "--", "--input", quality_path, "--output", candidate_audit_path,
                                        "--source-preview-dir", quality_frames_dir], cwd=temp, env=safe_env,
                                       timeout=min(600, max(1, int(render_deadline - time.monotonic()))),
                                        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                        checked = read_json(candidate_audit_path)
                        if (sorted(sorted(a["boneNames"]) for a in checked["armatures"]) !=
                                sorted(sorted(a["boneNames"]) for a in audit["armatures"])
                                or sorted((a["name"], a["frames"], a["movingBoneCurves"]) for a in checked["actions"]) !=
                                sorted((a["name"], a["frames"], a["movingBoneCurves"]) for a in audit["actions"])
                                or checked["triangles"] != after_geometry["triangles"]
                                or abs(checked["height"] - audit["height"]) > max(0.0001, 0.1 * audit["height"])
                                or abs(checked["groundOffsetRatio"] - audit["groundOffsetRatio"]) > 0.1):
                            raise ValueError("ANIMAL_QUALITY_CANDIDATE_REGRESSION")
                        candidate_preview = checked["sourcePreview"]
                        candidate_frames = candidate_preview["frames"]
                        if (candidate_preview["sourceSha256"] != digest or len(candidate_frames) != 3
                                or {f["name"] for f in candidate_frames} != {"front.png", "rear.png", "side.png"}):
                            raise ValueError("ANIMAL_QUALITY_CANDIDATE_FRAME_EVIDENCE")
                        for frame in candidate_frames:
                            with open(os.path.join(quality_frames_dir, frame["name"]), "rb") as handle:
                                blob = handle.read(5_000_001)
                            if (len(blob) != frame["bytes"] or not 128 <= len(blob) <= 5_000_000
                                    or not blob.startswith(b"\x89PNG\r\n\x1a\n")
                                    or hashlib.sha256(blob).hexdigest() != frame["sha256"]):
                                raise ValueError("ANIMAL_QUALITY_CANDIDATE_FRAME_HASH")
                        quality_evidence.update(state="QUALITY_CANDIDATE_RENDERED_AWAITING_COMPARISON",
                                                sha256=digest, bytes=len(derived), method=repair["method"],
                                                trianglesBefore=before_geometry["triangles"],
                                                trianglesAfter=after_geometry["triangles"],
                                                jointCount=after_geometry["jointCount"],
                                                animationCount=after_geometry["animationCount"],
                                                artifactDirectory=key + "/quality", frames=candidate_frames)
                        print("MARE_ANIMAL_QUALITY_CANDIDATE_RENDERED", row["name"],
                              before_geometry["triangles"], after_geometry["triangles"])
                    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
                        if os.path.isfile(quality_path):
                            os.remove(quality_path)
                        shutil.rmtree(quality_frames_dir, ignore_errors=True)
                        reason = str(error)
                        quality_evidence["failureReason"] = (reason if re.fullmatch(r"ANIMAL_QUALITY_[A-Z_]+", reason)
                                                             else "ANIMAL_QUALITY_CANDIDATE_RECHECK_FAILED")
                        print("MARE_ANIMAL_QUALITY_CANDIDATE_RETRY", row["name"], quality_evidence["failureReason"])
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError,
                tarfile.TarError, zipfile.BadZipFile) as error:
            shutil.rmtree(frame_dir, ignore_errors=True)
            row["sourcePreview"]["state"] = "RENDER_FAILED_RETRY"
            message = str(error)
            reason = (message if re.fullmatch(r"SOURCE_PREVIEW_[A-Z_]+", message)
                      else "SOURCE_PREVIEW_TIMEOUT" if isinstance(error, subprocess.TimeoutExpired)
                      else "SOURCE_PREVIEW_BLENDER_FAILED" if isinstance(error, subprocess.CalledProcessError)
                      else "SOURCE_PREVIEW_UNCLASSIFIED")
            row["sourcePreview"]["failureReason"] = reason
            print("MARE_ANIMAL_PREVIEW_RETRY", row["name"], reason)
    if render_workers == 1:
        for row in selected:
            render_selected(row)
    else:
        from concurrent.futures import ThreadPoolExecutor
        # 한 회차의 결과는 기존 단일 보고서에만 합친다. 각 실행은 별도 임시 경로와 증빙을 사용한다.
        with ThreadPoolExecutor(max_workers=render_workers) as pool:
            for _ in pool.map(render_selected, selected):
                pass
    print("MARE_ANIMAL_SOURCE_PREVIEWS=" + str(sum(
        row.get("sourcePreview", {}).get("state") == "RENDERED_AWAITING_VISUAL_REVIEW" for row in candidates)))


# 원본 수집은 등록 원장·교역품 권한 검사와 분리한다. 기존 함수/3건 상한 그대로 사용.
# 보고서는 이번 실행의 임시 파일로만 인계하며 정식 장부는 아래 기존 경로에서 갱신한다.
source_only_report = next((arg.split("=", 1)[1] for arg in sys.argv
                           if arg.startswith("--source-only-report=")), "")
source_report = next((arg.split("=", 1)[1] for arg in sys.argv
                      if arg.startswith("--source-report=")), "")
if source_only_report:
    if source_report or verify_goods or not any(arg.startswith("--animal-preview-dir=") for arg in sys.argv):
        raise SystemExit("MARE_SOURCE_ONLY_ARGS_INVALID")
    source_result = animal_source_practice()
    if not isinstance(source_result, dict) or "downloadAttempts" not in source_result:
        raise SystemExit("MARE_SOURCE_ONLY_REPORT_UNAVAILABLE")
    with open(source_only_report, "x", encoding="utf-8") as handle:
        json.dump(source_result, handle, ensure_ascii=False)
        handle.write("\n")
    print("MARE_SOURCE_ACQUISITION_ONLY_COMPLETE=" + str(len(source_result.get("newOriginals", []))))
    sys.exit(0)

audit, failures, audit_3d = trade_goods_practice()
if audit_3d:
    goal_3d = next((row for row in seed if row.get("id") == "trade-goods-3d-models"), None)
    if goal_3d:
        goal_3d["status"] = ("registered-models-runtime-qa-pending"
                             if audit_3d["stats"]["missingExactModel"] == 0 and audit_3d["stats"]["unverified"] == 0
                             else "missing-models-auto-practice")
if audit:
    goal = next(x for x in seed if x.get("id") == "trade-goods-icons-missing")
    if audit["stats"]["registeredWithRights"] == audit["stats"]["targetCount"]:
        goal["status"] = "registered-rights-confirmed-game-qa-pending"
    elif audit["stats"]["readyToRegister"] or audit["stats"]["permissionPending"]:
        goal["status"] = "approved-awaiting-registration-or-rights"
    else:
        goal["status"] = "missing-or-review-blocked"
out = {
    "game": os.path.basename(root), "wanted": seed,
    "codeReferencesNotRegistered": [{"file": file, "asset": asset} for file, asset in missing] if counts else None,
    "registryAudit": registry_audit,
    "registry": {"used": int(counts[1]), "registered": int(counts[2]), "unused": int(counts[3])} if counts else None,
    "inboxWaiting": pending,
}
# 기존 음향 부족 목표를 실제 등록 원장과 대조한다. 새 원본이 필요한 경우만 무료 수급 대상으로 남긴다.
audio_goal = next((row for row in seed if row.get("id") == "naval-melee-audio"), None)
if audio_goal and audio_goal.get("requiredAudio"):
    from sound_ledger import audit_audio
    try:
        audio_audit = audit_audio(root, audio_goal["requiredAudio"])
        audio_goal["audioDemand"] = {name: audio_audit["rows"][name]["state"]
                                     for name in audio_goal["requiredAudio"]}
        states = set(audio_goal["audioDemand"].values())
        audio_goal["status"] = ("missing" if "SOURCE_REQUIRED" in states else
                                "registered-runtime-qa-pending" if states == {"REGISTERED_RECEIPT_MATCH_RUNTIME_PENDING"}
                                else "audio-registration-or-rights-repair-pending")
        out["audioAudit"] = audio_audit
    except (OSError, ValueError, KeyError, TypeError) as error:
        audio_goal["status"] = "audio-audit-unverified"
        out["audioAudit"] = {"scope": "STATIC_AUDIO_DEMAND_NOT_RUNTIME_PLAYBACK",
                             "nativeRuntimeVerified": False, "state": "SCAN_ERROR"}
        print("MARE_AUDIO_DEMAND_SCAN_ERROR", type(error).__name__, file=sys.stderr)
if audit:
    out["tradeGoodsPractice"] = audit
if audit_3d:
    out["tradeGoods3DPractice"] = audit_3d
# 원본 확보 단계에서 전달한 이번 회차 보고서를 사용한다. 같은 실행에서 다시 받지 않는다.
animal_audit = read_json(source_report) if source_report else animal_source_practice()
if animal_audit:
    preview_arg = next((arg.split("=", 1)[1] for arg in sys.argv if arg.startswith("--animal-preview-dir=")), "")
    render_animal_review_candidates(animal_audit, preview_arg)
    if preview_arg:
        animal_audit["lastPreviewRun"] = {
            "runId": os.environ.get("GITHUB_RUN_ID", ""),
            "publisherSearchState": animal_audit.get("publisherSearchState"),
            # 직전 탐색의 실측 수요 및 검색 결과만 남긴다. 다음 탐색의 입력으로 재사용하지 않는다.
            "studioSourcePriority": animal_audit.get("studioSourcePriority"),
            "sceneDatasetSources": animal_audit.get("sceneDatasetSources", {}),
            "publisherExactNameCandidates": animal_audit.get("publisherExactNameCandidates", 0),
            "scenePublisherExactNameCandidates": animal_audit.get("scenePublisherExactNameCandidates", 0),
            "scenePublisherRoleCandidates": animal_audit.get("scenePublisherRoleCandidates", 0),
            "downloadAttempts": animal_audit.get("downloadAttempts", 0),
            "newOriginalCount": len(animal_audit.get("newOriginals", [])),
            "sourcePreviewState": animal_audit.get("sourcePreviewState"),
            "sceneRenderedCount": sum(row.get("sourcePreview", {}).get("state") == "RENDERED_AWAITING_VISUAL_REVIEW"
                                      for row in animal_audit.get("sceneCandidates", [])),
            "renderedCount": sum(row.get("sourcePreview", {}).get("state") == "RENDERED_AWAITING_VISUAL_REVIEW"
                                 for row in animal_audit.get("candidates", [])),
            "renderFailures": [{"name": row["name"], "reason": row["sourcePreview"].get("failureReason")}
                               for row in animal_audit.get("candidates", [])
                               if row.get("sourcePreview", {}).get("state") == "RENDER_FAILED_RETRY"][:3],
            "deferredTextureOriginals": [{"name": row["name"], "reason": row["sourcePreview"].get("failureReason")}
                                         for row in animal_audit.get("candidates", [])
                                         if row.get("sourcePreview", {}).get("state") == "DEFERRED_TEXTURE_ALTERNATE"][:3],
            "registrationApproved": False, "nativeRuntimeVerified": False,
        }
    out["animalSourcePractice"] = animal_audit
    print("MARE_ANIMAL_COMPANY_ARCHIVE_CANDIDATES=" + str(len(animal_audit["candidates"])))
    print("MARE_ANIMAL_COMPANY_ARCHIVE_INVENTORY=" + animal_audit["archiveInventoryState"])
with open(os.path.join(root, "assets-wanted.json"), "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, indent=1)
    f.write("\n")
print(f"부족 목표 {len(seed)}건 / 코드의 미등록 참조 {len(missing)}건 / inbox 대기 {len(pending)}건")
if audit:
    for name, value in audit["stats"].items():
        print("TRADE_GOODS_PRACTICE_" + name.upper() + "=" + str(value))
    print("TRADE_GOODS_NATIVE_STUDIO_VERIFIED=NO")
if audit_3d:
    for name, value in audit_3d["stats"].items():
        print("TRADE_GOODS_3D_" + name.upper() + "=" + str(value))
    print("TRADE_GOODS_3D_NATIVE_RUNTIME_VERIFIED=NO")
for item in seed:
    print(f"  [{item['status']}] {item['id']}: {item['purpose']}")
if verify_goods and failures:
    for failure in failures:
        print("TRADE_GOODS_PRACTICE_REJECTED=" + failure, file=sys.stderr)
    sys.exit(1)

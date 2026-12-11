#!/usr/bin/env python3
"""소스가 쓰는 에셋이 모두 등록돼 있는지 검사한다 (없는 에셋은 게임에서 조용히 사라진다).
사용: asset_check.py <게임폴더> [등록파일(기본 assets-registered.json)]  /  실패 시 종료 코드 1"""
import json, re, sys, glob, os, hashlib, struct
root = sys.argv[1] if len(sys.argv) > 1 else "."
reg_path = os.path.join(root, sys.argv[2] if len(sys.argv) > 2 else "assets-registered.json")
reg = json.load(open(reg_path))["assets"]
kinds = sorted({k.split("/")[0] for k in reg})
p1 = re.compile(r'importedModel\([^,\n]+,\s*"(\w+)",\s*"([\w\-\.]+)"')
# 모델 쌍의 세 번째 항목이 다른 모델 그룹 문자열이면 에셋 참조가 아니라 그룹 목록이다.
# 예: { "Terrain", "Town", "Castle" } 는 Terrain/Town 모델이 아니다.
p2 = re.compile(r'\{\s*"(%s)",\s*"([\w\-\.]+)"(?=\s*(?:\}|,\s*(?!\s*")))' % "|".join(kinds))
p3 = re.compile(r'(?:place|addProp|placeModel)\((?:[^,\n"]+,\s*)?"(%s)",\s*"([\w\-\.]+)"' % "|".join(kinds))
p4 = re.compile(r'\b(?:rowOf|one)\(\s*"(%s)",\s*"([\w\-\.]+)"' % "|".join(kinds))
# [참조 증거] 등록 목록 자체는 사용 증거가 아니다. 동적 접두사는 후보로만 기록한다.
literal_key = re.compile(r'["\']((?:%s)/[\w.-]+)["\']' % "|".join(map(re.escape, kinds)))
dynamic_prefix = re.compile(r'\b(?:AssetIds|ids)\s*\[\s*["\']((?:%s)/[\w.-]*)["\']\s*\.\.' % "|".join(map(re.escape, kinds)))
# 기존 배치 함수의 인수도 정적 증거로 분류한다. 임의 배치 또는 실행 성공으로 승격하지 않는다.
prop_reference = re.compile(r'\bprop\(\s*"(%s)",\s*"([\w.-]+)"\s*,' % "|".join(map(re.escape, kinds)))
stack_reference = re.compile(r'\bstack\(\s*"(%s)",\s*\{([^{}]+)\}\s*,' % "|".join(map(re.escape, kinds)))
# PortScene의 기존 제목 아이콘 표 및 조건식의 실제 모델 선택 후보만 추적한다.
title_icon_table = re.compile(r'\blocal\s+TITLE_ICONS\s*=\s*\{(.*?)\n\}', re.S)
title_icon_row = re.compile(r'\{\s*"[^"\n]+"\s*,\s*"(%s)"\s*,\s*"([\w.-]+)"\s*\}' % "|".join(map(re.escape, kinds)))
conditional_model = re.compile(r'\bimportedModel\([^,\n]+,\s*"(%s)"\s*,\s*if\b([^,]+)' % "|".join(map(re.escape, kinds)))
branch_name = re.compile(r'\b(?:then|else)\s*"([\w.-]+)"')
literal_mentions, dynamic_prefixes = set(), set()
used, missing = set(), []
for f in glob.glob(os.path.join(root, "src/**/*.luau"), recursive=True):
    text = open(f, encoding="utf-8").read()
    if os.path.basename(f) != "AssetIds.luau":
        # 주석 전용 줄을 제외한다. 정적 문자열은 실제 사용/배치 성공으로 승격하지 않는다.
        source = "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("--"))
        literal_mentions.update(key for key in literal_key.findall(source) if key in reg)
        dynamic_prefixes.update(dynamic_prefix.findall(source))
        # 확인된 책임 파일의 실제 배치 호출만 추가 분류한다.
        if os.path.basename(f) == "NavalBattle.luau":
            literal_mentions.update(key for k, n in prop_reference.findall(source)
                                    if (key := f"{k}/{n}") in reg)
        if os.path.basename(f) == "PortScene.luau":
            for icons in title_icon_table.findall(source):
                literal_mentions.update(key for k, n in title_icon_row.findall(icons)
                                        if (key := f"{k}/{n}") in reg)
            for kind, choices in conditional_model.findall(source):
                literal_mentions.update(key for n in branch_name.findall(choices)
                                        if (key := f"{kind}/{n}") in reg)
            for kind, parts in stack_reference.findall(source):
                if not re.fullmatch(r'\s*"[\w.-]+"(?:\s*,\s*"[\w.-]+")*\s*,?\s*', parts):
                    continue
                literal_mentions.update(key for n in re.findall(r'"([\w.-]+)"', parts)
                                        if (key := f"{kind}/{n}") in reg)
    for k, n in p1.findall(text) + p2.findall(text) + p3.findall(text) + p4.findall(text):
        used.add(f"{k}/{n}")
        if f"{k}/{n}" not in reg:
            missing.append((os.path.basename(f), f"{k}/{n}"))
# [모델 그룹 검사] 등록된 모델 종류마다 Rojo의 MareAssets 안에 실제 폴더가 있어야 한다.
# 없으면 AssetLoader가 정상 모델도 INVALID_MODEL로 보고하므로 게시 전에 차단한다.
project_path = os.path.join(root, "default.project.json")
with open(project_path, encoding="utf-8") as project_file:
    asset_groups = json.load(project_file)["tree"]["ReplicatedStorage"]["MareAssets"]
required_groups = {key.split("/")[0] for key, record in reg.items() if record.get("assetType") == "Model"}
missing_groups = sorted(required_groups - set(asset_groups))
if missing_groups:
    print("등록 모델의 MareAssets 폴더 없음: " + ", ".join(missing_groups))
    sys.exit(1)
unused = sorted(set(reg) - used)
print(f"사용 {len(used)}종 / 등록 {len(reg)}종 / 미사용 {len(unused)}종")
# 기존 강제 참조 검사는 그대로 유지하고 추가 분류는 진단 전용이다.
known = (used & set(reg)) | literal_mentions
dynamic_candidates = {key for key in reg if key not in known and any(key.startswith(prefix) for prefix in dynamic_prefixes)}
unresolved = set(reg) - known - dynamic_candidates
evidence = {
    "scope": "STATIC_REFERENCE_CANDIDATES_NOT_RUNTIME_PLACEMENT",
    "literalOrPlacementReferenceCount": len(known),
    "dynamicPrefixCandidateCount": len(dynamic_candidates),
    "unresolvedReferenceCount": len(unresolved),
    "unresolvedReferenceKeys": sorted(unresolved),
    "dynamicPrefixes": sorted(dynamic_prefixes),
    "groups": {
        kind: {
            "literalOrPlacementReferenceCount": sum(key.startswith(kind + "/") for key in known),
            "dynamicPrefixCandidateCount": sum(key.startswith(kind + "/") for key in dynamic_candidates),
            "unresolvedReferenceCount": sum(key.startswith(kind + "/") for key in unresolved),
        } for kind in kinds
    },
}
# Diagnostic only: registration alone is not an actual game binding.
ids_path = os.path.join(root, "src", "ReplicatedStorage", "Shared", "AssetIds.luau")
try:
    with open(ids_path, encoding="utf-8") as handle:
        game_ids = dict(re.findall(r'\["([^"]+)"\]\s*=\s*(\d+)', handle.read()))
    queue = {}
    for key, row in sorted(reg.items()):
        if row.get("usePermissionGranted") is not True or not row.get("assetId"):
            action = "REPAIR_REGISTRATION_OR_RIGHTS"
        elif game_ids.get(key) != str(row["assetId"]):
            action = "SYNC_GAME_ID"
        elif key in known:
            action = "STATIC_REFERENCE_FOUND"
        elif key in dynamic_candidates:
            action = "RESOLVE_DYNAMIC_SLOT"
        else:
            action = "FIND_EXISTING_SLOT_OR_KEEP_LIBRARY_ONLY"
        queue.setdefault(action, []).append(key)
    evidence["bindingQueue"] = {
        "state": "STATIC_ONLY", "counts": {key: len(values) for key, values in queue.items()},
        "actions": {key: values for key, values in queue.items() if key != "STATIC_REFERENCE_FOUND"},
    }
except (OSError, TypeError, AttributeError):
    evidence["bindingQueue"] = {"state": "SCAN_ERROR"}
print("MARE_ASSET_REFERENCE_EVIDENCE=" + json.dumps(evidence, sort_keys=True, ensure_ascii=False))
# [기등록 장신구 원본 예산] Studio 없이 실제 GLB 정적 삼각형과 등록 해시를 대조한다.
# 기존 등록물을 자동 삭제하거나 6000 초과를 실제 주민 합격으로 기록하지 않는다.
accessory_rows = []
for key, record in sorted(reg.items()):
    if not re.fullmatch(r"People/(?:acc_|cc0_)[a-z0-9_]+", key):
        continue
    name = key.split("/", 1)[1]
    model_path = os.path.join(root, "assets", "people", name + ".glb")
    row = {"key": key, "state": "UNVERIFIED", "nativeFit": "UNVERIFIED"}
    try:
        with open(model_path, "rb") as model_file:
            raw = model_file.read(20 * 1024 * 1024 + 1)
        if len(raw) < 28 or len(raw) > 20 * 1024 * 1024 or struct.unpack_from("<4sII", raw) != (b"glTF", 2, len(raw)):
            raise ValueError("invalid GLB header")
        size, tag = struct.unpack_from("<II", raw, 12)
        if tag != 0x4e4f534a or size % 4 or 20 + size > len(raw):
            raise ValueError("invalid JSON chunk")
        doc = json.loads(raw[20:20 + size])
        # 기본 장면의 실제 노드 인스턴스별로 센다. 공유 메시의 반복 장착도 별도로 집계한다.
        pending = [(i, frozenset()) for i in doc["scenes"][doc.get("scene", 0)]["nodes"]]
        triangles = 0
        seen = set()
        while pending:
            index, ancestors = pending.pop()
            if type(index) is not int or index < 0 or index in ancestors or index in seen:
                raise ValueError("invalid scene node graph")
            seen.add(index)
            node = doc["nodes"][index]
            pending.extend((child, ancestors | {index}) for child in node.get("children", []))
            if "mesh" not in node:
                continue
            for primitive in doc["meshes"][node["mesh"]]["primitives"]:
                mode = primitive.get("mode", 4)
                accessor_index = primitive.get("indices", primitive["attributes"]["POSITION"])
                count = doc["accessors"][accessor_index]["count"]
                if type(count) is not int or count < 3:
                    raise ValueError("invalid primitive count")
                if mode == 4 and count % 3 == 0:
                    triangles += count // 3
                elif mode in (5, 6):
                    triangles += count - 2
                else:
                    raise ValueError("unsupported primitive topology")
        if not triangles:
            raise ValueError("empty scene")
        with open(model_path + ".license.json", encoding="utf-8") as meta_file:
            meta = json.load(meta_file)
        digest = hashlib.sha256(raw).hexdigest()
        row.update(triangles=triangles, evidenceTriangles=meta.get("triangles"),
                   registryHashMatch=record.get("sourceSha256") == digest,
                   evidenceHashMatch=meta.get("sourceSha256") == digest,
                   usePermissionGranted=record.get("usePermissionGranted") is True)
        if not row["registryHashMatch"] or not row["evidenceHashMatch"] or meta.get("triangles") != triangles:
            row["state"] = "EVIDENCE_MISMATCH"
        elif not row["usePermissionGranted"]:
            row["state"] = "PERMISSION_UNVERIFIED"
        else:
            row["state"] = "SINGLE_ASSET_OVER_RESIDENT_BUDGET" if triangles > 6000 else "STATIC_COUNT_VERIFIED"
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error) as exc:
        row["reason"] = type(exc).__name__ + ": " + str(exc)[:120]
    accessory_rows.append(row)
print("MARE_EXISTING_ACCESSORY_BUDGET=" + json.dumps({
    "scope": "REGISTERED_ACCESSORY_STATIC_GLB_ONLY",
    "residentTriangleBudget": 6000,
    "residentTotalVerified": False,
    "nativeFitVerified": False,
    "assets": accessory_rows,
}, sort_keys=True, ensure_ascii=False))
# [등록 보류 원본 진단] 구형 드롭박스 증빙의 실제 해시 및 재질 선언을 읽기 전용으로 대조한다.
# 정적 선언은 텍스처 품질, 역사 적합성, 착용 검수 또는 등록 승인을 의미하지 않는다.
pending_rows = []
for kind, folder in (("People", "people"), ("Town", "town")):
    for proof_path in sorted(glob.glob(os.path.join(root, "assets", folder, "*.glb.license.json"))):
        name = os.path.basename(proof_path)[:-len(".glb.license.json")]
        if not re.fullmatch(r"[a-z0-9_]+", name):
            continue
        if kind == "People" and not name.startswith(("outfit_", "hair_", "acc_")):
            continue
        key = f"{kind}/{name}"
        try:
            with open(proof_path, encoding="utf-8") as handle:
                proof = json.load(handle)
            if not isinstance(proof, dict):
                continue
            # 직접 제작 정본·복원된 CC0 건축 정본·구형 인입 증빙을 같은 원본 검사에서 대조한다.
            direct = ((kind == "People" and proof.get("license") == "PROJECT_ORIGINAL_ART"
                       and proof.get("source") == "owner-directed-original-resident-appearance")
                      or (kind == "Town" and proof.get("license") == "CC0-1.0"
                          and proof.get("derived") is True
                          and proof.get("productionVerified") is False
                          and str(proof.get("registration", "")).startswith("PENDING_")
                          and proof.get("dropboxIntakeSource") == f"dropbox:/Vibe2Transfer/inbox/{kind}/{name}.glb"))
            legacy = (proof.get("license") == "PROJECT_ORIGINAL_ART"
                      and proof.get("author") == "hans1177 (owner)"
                      and proof.get("source") == f"dropbox:/Vibe2Transfer/inbox/{kind}/{name}.glb"
                      and not proof.get("sourceSha256"))
            if not (direct or legacy):
                continue
        except (OSError, ValueError):
            continue
        row = {"key": key, "registered": key in reg, "state": "UNVERIFIED",
               "visualQualityApproved": False, "nativeFitVerified": False, "registrationApproved": False}
        try:
            with open(proof_path[:-len(".license.json")], "rb") as handle:
                raw = handle.read(20 * 1024 * 1024 + 1)
            if len(raw) > 20 * 1024 * 1024:
                raise ValueError("MODEL_SIZE_LIMIT")
            digest = hashlib.sha256(raw).hexdigest()
            row["sourceHashMatch"] = proof.get("sourceSha256" if direct else "sha256") == digest
            blob = hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()
            # 제작 당시 증빙은 원본과 대조하되 등록·시각·착용 권한으로 해석하지 않는다.
            original = proof if direct else proof.get("dropboxOriginalProof")
            row["originalProofState"] = "MISSING"
            if original is not None:
                identity_ok = (isinstance(original, dict)
                    and original.get("sourceSha256") == digest
                    and original.get("sourceGitBlobSha1") == blob
                    and original.get("bytes") == len(raw)
                    and row["sourceHashMatch"])
                if kind == "People":
                    source_ok = (identity_ok and original.get("license") == "PROJECT_ORIGINAL_ART"
                        and original.get("source") == "owner-directed-original-resident-appearance"
                        and original.get("projectOriginal") is True)
                else:
                    # 건축 파생 원본은 현재 등록된 CC0 부모의 실제 파일과 대조한다.
                    source_ok = (identity_ok and original.get("license") == "CC0-1.0"
                        and original.get("derived") is True and original.get("commercialUseAllowed") is True
                        and original.get("sha256") == digest and bool(original.get("originalFiles"))
                        and isinstance(original.get("originalFiles"), list))
                    for parent in original.get("originalFiles", []) if source_ok else []:
                        if not isinstance(parent, dict):
                            source_ok = False
                            break
                        relative = parent.get("repositoryPath", "")
                        match = re.fullmatch(r"roblox-games/mare-essentia/assets/town/([a-zA-Z0-9_-]+)\.glb", relative) if isinstance(relative, str) else None
                        if not match:
                            source_ok = False
                            break
                        parent_record = reg.get("Town/" + match.group(1), {})
                        parent_path = os.path.join(root, "assets", "town", match.group(1) + ".glb")
                        if os.path.islink(parent_path) or parent.get("license") != "CC0-1.0" or parent_record.get("license") != "CC0-1.0" or parent_record.get("usePermissionGranted") is not True or not parent_record.get("assetId") or str(parent_record["assetId"]) != str(parent.get("registeredAssetId")):
                            source_ok = False
                            break
                        with open(parent_path, "rb") as handle:
                            parent_bytes = handle.read(20 * 1024 * 1024 + 1)
                        if len(parent_bytes) > 20 * 1024 * 1024 or parent.get("sha256") != hashlib.sha256(parent_bytes).hexdigest() or parent.get("gitBlobSha1") != hashlib.sha1(b"blob " + str(len(parent_bytes)).encode() + b"\0" + parent_bytes).hexdigest():
                            source_ok = False
                            break
                row["originalProofState"] = "HASH_VERIFIED" if source_ok else "MISMATCH"
            if not row["sourceHashMatch"]:
                row["state"] = "SOURCE_HASH_MISMATCH"
            else:
                if len(raw) < 28 or struct.unpack_from("<4sII", raw) != (b"glTF", 2, len(raw)):
                    raise ValueError("INVALID_GLB_HEADER")
                size, tag = struct.unpack_from("<II", raw, 12)
                if tag != 0x4e4f534a or size % 4 or 20 + size + 8 > len(raw):
                    raise ValueError("INVALID_GLB_JSON")
                binary_size, binary_tag = struct.unpack_from("<II", raw, 20 + size)
                if binary_tag != 0x004e4942 or binary_size == 0 or binary_size % 4 or 28 + size + binary_size != len(raw):
                    raise ValueError("INVALID_GLB_BINARY")
                doc = json.loads(raw[20:20 + size])
                primitives = [p for mesh in doc["meshes"] for p in mesh["primitives"]]
                materials = doc.get("materials", [])
                if not primitives:
                    raise ValueError("EMPTY_MESH")
                complete = 0
                missing_materials = []
                # [국소 재질 검수] 원본의 실제 메시/재질 이름과 빠진 채널을 기록한다.
                # 정상 채널은 보존 대상이며, 이 목록은 가공 승인이나 등록 승인이 아니다.
                for mesh_index, mesh in enumerate(doc["meshes"]):
                    for primitive_index, primitive in enumerate(mesh["primitives"]):
                        index = primitive.get("material")
                        missing_channels = []
                        if "TEXCOORD_0" not in primitive.get("attributes", {}):
                            missing_channels.append("TEXCOORD_0")
                        if type(index) is not int or not 0 <= index < len(materials):
                            material = {}
                            missing_channels.append("MATERIAL")
                        else:
                            material = materials[index]
                            pbr = material.get("pbrMetallicRoughness", {})
                            maps = (("baseColorTexture", pbr.get("baseColorTexture")),
                                    ("normalTexture", material.get("normalTexture")),
                                    ("metallicRoughnessTexture", pbr.get("metallicRoughnessTexture")))
                            for channel, value in maps:
                                if not (isinstance(value, dict) and type(value.get("index")) is int
                                        and 0 <= value["index"] < len(doc.get("textures", []))):
                                    missing_channels.append(channel)
                        if not missing_channels:
                            complete += 1
                        elif kind == "People":
                            missing_materials.append({"meshIndex": mesh_index, "primitiveIndex": primitive_index,
                                "meshName": str(mesh.get("name", ""))[:120], "materialIndex": index,
                                "materialName": str(material.get("name", ""))[:120],
                                "missingChannels": missing_channels})
                row.update(sourceSha256=digest, sourceGitBlobSha1=blob,
                           bytes=len(raw), primitiveCount=len(primitives), pbrDeclaredPrimitiveCount=complete)
                if kind == "People":
                    row["pbrMissingPrimitives"] = missing_materials
                row["state"] = ("PBR_DECLARATIONS_MISSING" if kind == "People" and complete != len(primitives)
                                else "SOURCE_REVIEW_REQUIRED")
        except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError, struct.error) as exc:
            row["reason"] = str(exc)[:120]
        pending_rows.append(row)
print("MARE_PENDING_DROPBOX_SOURCE_EVIDENCE=" + json.dumps({
    "scope": "READ_ONLY_LEGACY_SOURCE_DIAGNOSTIC_NOT_APPROVAL",
    "assets": pending_rows,
    "counts": {state: sum(row["state"] == state for row in pending_rows)
               for state in sorted({row["state"] for row in pending_rows})},
}, sort_keys=True, ensure_ascii=False))
if missing:
    print("미등록 에셋 참조:")
    for f, a in sorted(set(missing)):
        print(f"  {f}: {a}")
    sys.exit(1)
print("OK: 모든 참조가 등록돼 있음")

#!/usr/bin/env python3
"""에셋 inbox 등록: <게임>/assets/inbox/<종류>/<파일> + <파일>.license.json 을 검사해 assets/<종류>/ 로 옮기고 SOURCES.md 에 기록한다.
사용: register_asset.py <게임폴더(roblox-games/mare-essentia)> [--dry-run] [--kind=Town --prefix=london_]
차단: 라이선스 누락·허용 목록 밖, 출처 URL 없음, 이미 차단된 해시(company-learning/platform-release-roadmap.json), 중복 해시,
      256색(팔레트·저색상) 이미지 — 2026-11-24 오너 지시로 절대 등록 금지(asset_color_check.py)."""
import json, os, sys, shutil, hashlib, glob, struct, re, subprocess, csv
# [강화 자산] 기존 등록기의 미연결 등록 사전검사. 보관 후보를 정식 폴더로 옮기지 않는다.
# 자산번호 발급·사용권 부여·활성 게임 연결은 이 검사에서 수행하거나 주장하지 않는다.
from pathlib import Path

def check_refined_private(game, candidate, target=None, resume=False):
    from glb_tool import Glb, inspect
    from glb_preview import quality_result
    from review_answer import main as review
    repo = Path(__file__).resolve().parents[2]
    game = Path(game).resolve()
    hold = (game / "assets/inbox-hold").resolve()
    p = Path(candidate)
    if p.is_symlink() or p.resolve() == hold or hold not in p.resolve().parents or p.suffix != ".glb":
        raise ValueError("REFINED_PRIVATE_HOLD_PATH_REQUIRED")
    p = p.resolve()
    policy = json.loads((repo / "company-learning/platform-release-roadmap.json").read_text(encoding="utf-8"))
    rule = policy["assetProductionParallelContract"]["companyGraphicsLibrary24h"]["promotionRules"]["refinedModelPrivateRegistration"]
    if not (rule["automaticPrivateCandidateRegistrationAllowed"] is True
            and rule["registrationPurpose"] == "UNBOUND_PLATFORM_VALIDATION_ONLY"
            and rule["existingRegistrar"] == "tools/devloop/register_asset.py"
            and rule["privateValidationTargetOnly"] is False
            and rule["canonicalTargetRegistrationAllowed"] is True
            and rule["canonicalTargetMustMatchExistingGame"] is True
            and rule["registrationLedgerMustRemainSeparateFromActiveBindings"] is True
            and rule["canonicalRegistrationDoesNotAuthorizePublicationOrRuntimeUse"] is True
            and rule["freeExistingRouteOnly"] is True
            and rule["activeProductionBindingBeforeExistingRuntimeAndMobileQaForbidden"] is True
            and rule["originalAssetAndExistingAssetIdsPreserved"] is True):
        raise ValueError("REFINED_PRIVATE_POLICY_NOT_AUTHORIZED")
    # 실제 등록 호출은 이 대상 검증까지 요구한다. 단순 사진/형상 사전검사와 구분한다.
    if target is not None:
        universe, place = target
        valid_id = lambda v: re.fullmatch(r"[1-9][0-9]*", str(v or "")) is not None
        if not valid_id(universe) or not valid_id(place):
            raise ValueError("REFINED_PRIVATE_TARGET_ID_INVALID")
        canonical = json.loads((game / "experience-target.json").read_text(encoding="utf-8"))
        if (canonical.get("gameId") != game.name or not valid_id(canonical.get("universeId"))
                or not valid_id(canonical.get("placeId"))):
            raise ValueError("REFINED_CANONICAL_TARGET_INVALID")
        same_universe = universe == str(canonical["universeId"])
        same_place = place == str(canonical["placeId"])
        if same_universe != same_place:
            raise ValueError("REFINED_PRIVATE_CANONICAL_TARGET_FORBIDDEN")
        canonical_target = same_universe and same_place
        # 운영 장부의 최신 원격 리비전만 신뢰한다. 로컬 임의 JSON 및 과거 장부는 불가.
        ref = "refs/remotes/origin/company-runtime"
        revision = subprocess.check_output(["git", "rev-parse", "--verify", ref], cwd=repo, text=True, timeout=20).strip()
        remote = subprocess.check_output(["git", "ls-remote", "--exit-code", "--heads", "origin", "refs/heads/company-runtime"], cwd=repo, text=True, timeout=30).strip().split()
        if not re.fullmatch(r"[0-9a-f]{40}", revision) or remote != [revision, "refs/heads/company-runtime"]:
            raise ValueError("REFINED_PRIVATE_RUNTIME_LEDGER_STALE")
        queue = json.loads(subprocess.check_output(["git", "show", revision + ":development-queue.json"], cwd=repo, text=True, timeout=20))
        matches = [v for v in queue["items"] if v.get("gameId") == game.name]
        if len(matches) != 1:
            raise ValueError("REFINED_PRIVATE_RUNTIME_GAME_MISSING")
        item = matches[0]
        validation = item.get("robloxValidationTarget") or {}
        publication = item.get("robloxPublicationTarget") or {}
        runtime = item.get("robloxRuntimeCandidateEvidence") or {}
        if canonical_target:
            # 정책 613: 같은 게임 본편의 미연결 자산 등록만 허용. 배포·장착 권한 아님.
            if (publication and (str(publication.get("universeId")) != universe
                    or str(publication.get("placeId")) != place
                    or publication.get("gameId", game.name) != game.name)):
                raise ValueError("REFINED_CANONICAL_PUBLICATION_TARGET_MISMATCH")
            if (universe == str(validation.get("universeId")) or place == str(validation.get("placeId"))):
                raise ValueError("REFINED_CANONICAL_VALIDATION_TARGET_COLLISION")
        else:
            if (validation.get("gameId") != game.name or validation.get("verified") is not True
                    or validation.get("dedicated") is not True or validation.get("shared") is not False
                    or validation.get("internalOnly") is not True or validation.get("publicDiscoveryAllowed") is not False
                    or validation.get("visibilityIntent") != "PRIVATE_OR_RESTRICTED_TEST_EXPERIENCE"
                    or validation.get("bootstrapState") != "PUBLISHED_PRIVATE"
                    or str(validation.get("universeId")) != universe or str(validation.get("placeId")) != place
                    or universe == str(publication.get("universeId")) or place == str(publication.get("placeId"))):
                raise ValueError("REFINED_PRIVATE_VERIFIED_VALIDATION_TARGET_REQUIRED")
            if (runtime.get("published") is not True or runtime.get("validationOnly") is not True
                    or runtime.get("releaseClaim") is not False or runtime.get("canonicalGameTarget") is not False
                    or str(runtime.get("universeId")) != universe or str(runtime.get("placeId")) != place
                    or not valid_id(runtime.get("versionNumber"))
                    or not re.fullmatch(r"[0-9a-f]{40}", str(runtime.get("sourceRevision", "")))
                    or not re.fullmatch(r"sha256:[0-9a-f]{64}", str(runtime.get("artifactIdentity", "")))
                    or runtime["sourceRevision"] != item.get("robloxSourceCommit")
                    or runtime["artifactIdentity"] != item.get("robloxBuildArtifactIdentity")):
                raise ValueError("REFINED_PRIVATE_RUNTIME_TARGET_EVIDENCE_REQUIRED")
        for other in queue["items"]:
            if other is item:
                continue
            for field in ("robloxValidationTarget", "robloxPublicationTarget"):
                row = other.get(field) or {}
                if universe == str(row.get("universeId")) or place == str(row.get("placeId")):
                    raise ValueError("REFINED_PRIVATE_OTHER_GAME_TARGET_FORBIDDEN")
        label = "MODEL_REFINEMENT_CANONICAL_UNBOUND_TARGET_VERIFIED=" if canonical_target else "MODEL_REFINEMENT_PRIVATE_TARGET_LEDGER_VERIFIED="
        print(label + universe + ":" + place + ":" + revision)
    safety = policy["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]
    if safety.get("enabled") is not True:
        raise ValueError("REFINED_PRIVATE_SECURITY_REQUIRED")
    blocked_hashes = {h for row in safety["blockedAssets"] for h in row.get("sha256", [])}
    blocked_paths = {v for row in safety["blockedAssets"] for v in row.get("sourcePaths", [])}
    blocked_ids = {str(v) for row in safety["blockedAssets"] for v in row.get("assetIds", [])}
    proof_path, report_path = (Path(str(p) + suffix) for suffix in (".license.json", ".quality.json"))
    if proof_path.is_symlink() or report_path.is_symlink():
        raise ValueError("REFINED_PRIVATE_PROOF_SYMLINK")
    proof = json.loads(proof_path.read_text(encoding="utf-8"))
    report = json.loads(report_path.read_text(encoding="utf-8"))
    registry = json.loads((game / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    if p.stat().st_size > 20_000_000:
        raise ValueError("REFINED_PRIVATE_SIZE_LIMIT")
    data = p.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    if (digest in blocked_hashes or str(p.relative_to(repo)) in blocked_paths
            or any(v.get("sourceSha256") == digest for v in registry.values())):
        raise ValueError("REFINED_PRIVATE_BLOCKED_OR_DUPLICATE")
    if proof.get("derived") is not True or proof.get("sourceSha256") != digest or report.get("selected") != digest:
        raise ValueError("REFINED_PRIVATE_CANDIDATE_HASH_MISMATCH")
    originals = proof["originalFiles"]
    if not isinstance(originals, list) or len(originals) != 1:
        raise ValueError("REFINED_PRIVATE_EXACT_PARENT_REQUIRED")
    original = originals[0]
    # [선박 통합형] 본편 강화 등록은 모바일 최적화 실물 하나만 허용한다.
    # 기존 일반형과 모바일 원본, 비교용 일반형 후보는 그대로 보존한다.
    unified_key = None
    pending_resume = None
    resident_trial = original["assetKey"].startswith("People/")
    if resident_trial:
        # 중앙정책에서 명시적으로 허용하기 전에는 이 경로로 자산번호를 발급하지 않는다.
        resident_rule = rule.get("residentOriginalTrial", {})
        if (resident_rule.get("authorized") is not True
                or resident_rule.get("registrationPurpose") != "UNBOUND_PLATFORM_VALIDATION_ONLY"
                or resident_rule.get("gameId") != "mare-essentia"
                or re.fullmatch(r"People/(?:outfit|hair|acc)_[a-z0-9_]+", original["assetKey"]) is None
                or original["assetKey"] not in resident_rule.get("allowedAssetKeys", [])):
            raise ValueError("RESIDENT_PRIVATE_POLICY_NOT_AUTHORIZED")
        if (game.name != "mare-essentia" or hold / "People" not in p.parents
                or p.stem != original["assetKey"].split("/", 1)[1]
                or (target is not None and not canonical_target)):
            raise ValueError("RESIDENT_PRIVATE_TARGET_OR_PATH_INVALID")
        if target is not None:
            unified_key = original["assetKey"]
    elif original["assetKey"].startswith("Relics/"):
        name = original["assetKey"].split("/", 1)[1]
        if (game.name != "mare-essentia" or name not in ["weapon-sword","weapon-spear","weapon-cutlass","weapon-doubleaxe","weapon-dagger","weapon-axe","weapon-bow","weapon-hammer","weapon-mace","weapon-crossbow","shield-round","shield-rectangle"]
                or p != hold / "Relics" / (name + "-refined.glb")
                or original["repositoryPath"] != str((game / "assets/relics" / (name + ".glb")).relative_to(repo))
                or proof.get("license") != "CC0-1.0" or proof.get("parentSourceSha256") != original["sha256"]
                or proof.get("sha256") != digest or proof.get("bytes") != len(data)
                or proof.get("visualQualityApproved") is not False or proof.get("registrationApproved") is not False
                or proof.get("nativeRuntimeVerified") is not False or (target is not None and not canonical_target)):
            raise ValueError("REFINED_RELIC_TARGET_OR_PROVENANCE_INVALID")
        if target is not None:
            unified_key = "Relics/" + name + "-refined"
    elif target is not None and canonical_target and (
            "-refit-" in p.stem or "cannon" in proof or "plating" in proof):
        ship, cannon, plating = proof.get("shipBlueprintId"), proof.get("cannon"), proof.get("plating")
        if (not isinstance(ship, str) or not re.fullmatch(r"[a-z0-9_]+", ship)
                or type(plating) is not int or (cannon, plating) not in (("basic", 0), ("culverin", 3))
                or proof.get("variant") != "mobile"
                or p.stem != f"{ship}-refit-{cannon}-p{plating}-mobile"
                or original["assetKey"] != f"Naval/{ship}-v5-mobile"):
            raise ValueError("REFINED_UNIFIED_MOBILE_CANDIDATE_REQUIRED")
        unified_key = f"Naval/{ship}-refit-{cannon}-p{plating}"
    if unified_key is not None:
        if unified_key in registry:
            raise ValueError("REFINED_UNIFIED_ACTIVE_KEY_ALREADY_EXISTS")
        # 미장착 장부는 활성 AssetIds 생성 입력과 분리한다. 이미 발급된 키/해시 재등록 금지.
        pending_path = game / "assets-refined-pending.json"
        if pending_path.is_symlink():
            raise ValueError("REFINED_UNIFIED_PENDING_LEDGER_SYMLINK")
        if pending_path.exists():
            pending = json.loads(pending_path.read_text(encoding="utf-8"))
            if (pending.get("gameId") != game.name or str(pending.get("universeId")) != universe
                    or not isinstance(pending.get("assets"), dict)):
                raise ValueError("REFINED_UNIFIED_PENDING_LEDGER_INVALID")
            existing = pending["assets"].get(unified_key)
            if any(key != unified_key and row.get("sourceSha256") == digest
                   for key, row in pending["assets"].items()):
                raise ValueError("REFINED_UNIFIED_ALREADY_RECORDED")
            if existing is not None:
                if not resume:
                    raise ValueError("REFINED_UNIFIED_ALREADY_RECORDED")
                state = existing.get("registrationStatus")
                op = existing.get("operationPath", "")
                asset_id = str(existing.get("assetId", ""))
                if (existing.get("sourceSha256") != digest
                        or existing.get("source") != str(p.relative_to(repo))
                        or existing.get("parentSha256") != report["sourceSha256"]
                        or existing.get("sheetSha256") != report["reviewEvidence"]["sheetSha256"]
                        or existing.get("qualityReportSha256") != hashlib.sha256(report_path.read_bytes()).hexdigest()
                        or existing.get("reviewSha256") != hashlib.sha256(Path(str(p)+".review/REVIEW.md").read_bytes()).hexdigest()
                        or existing.get("assetType") != "Model"
                        or existing.get("license") != proof.get("license")
                        or existing.get("activeBinding") is not False
                        or existing.get("nativeRuntimeVerified") is not False
                        or existing.get("usePermissionGranted") is not False
                        or state not in ("UPLOAD_OPERATION_PENDING", "ASSET_ID_ISSUED_PERMISSION_PENDING")
                        or not re.fullmatch(r"operations/[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*", op)
                        or (state == "UPLOAD_OPERATION_PENDING" and asset_id)
                        or (state == "ASSET_ID_ISSUED_PERMISSION_PENDING" and
                            (not valid_id(asset_id) or asset_id in blocked_ids
                             or any(str(row.get("assetId")) == asset_id for row in registry.values())
                             or any(key != unified_key and str(row.get("assetId")) == asset_id
                                    for key, row in pending["assets"].items())))):
                    raise ValueError("REFINED_UNIFIED_RESUME_EVIDENCE_INVALID")
                pending_resume = state
    if resume and pending_resume is None:
        raise ValueError("REFINED_UNIFIED_RESUME_RECORD_REQUIRED")
    source = original["repositoryPath"]
    parent = repo / source
    row = registry.get(original["assetKey"])
    if (not parent.is_file() or parent.is_symlink() or game not in parent.resolve().parents
            or source in blocked_paths):
        raise ValueError("REFINED_PRIVATE_PARENT_NOT_APPROVED")
    parent_proof = json.loads(Path(str(parent) + ".license.json").read_text(encoding="utf-8"))
    parent_data = parent.read_bytes()
    parent_hash = hashlib.sha256(parent_data).hexdigest()
    if resident_trial:
        outer = parent_proof
        parent_proof = outer.get("dropboxOriginalProof", {})
        if (row is not None or parent != game / "assets/people" / p.name
                or outer.get("source") != "dropbox:/Vibe2Transfer/inbox/People/" + p.name
                or outer.get("sha256") != parent_hash or outer.get("license") != "PROJECT_ORIGINAL_ART"
                or parent_proof.get("source") != "owner-directed-original-resident-appearance"
                or parent_proof.get("ownerDirective") != "2026-11-30"
                or parent_proof.get("projectOriginal") is not True
                or parent_proof.get("bytes") != len(parent_data)
                or parent_proof.get("sourceGitBlobSha1") != original["gitBlobSha1"]
                or proof.get("ownerDirective") != "2026-11-30"
                or proof.get("visualQualityApproved") is not False
                or proof.get("nativeVisualQa") != "UNVERIFIED" or proof.get("r15FitQa") != "UNVERIFIED"):
            raise ValueError("RESIDENT_PRIVATE_ORIGINAL_PROOF_INVALID")
        # 동일한 기존 제작기를 실행해 후보의 실제 기하·UV·재질·바이트까지 대조한다.
        import tempfile
        from glb_tool import refine_resident_trim
        with tempfile.TemporaryDirectory(dir=hold / "People") as temp:
            rebuilt = Path(temp) / p.name
            refine_resident_trim(str(parent), str(rebuilt), str(game), geometry=p.stem.startswith("outfit_"))
            if rebuilt.read_bytes() != data:
                raise ValueError("RESIDENT_PRIVATE_CANDIDATE_REBUILD_MISMATCH")
    elif (row is None or row.get("source") != source
            or row.get("assetType") != "Model" or row.get("usePermissionGranted") is not True
            or not str(row.get("assetId", "")).isdigit() or int(row["assetId"]) <= 0
            or str(row["assetId"]) in blocked_ids):
        raise ValueError("REFINED_PRIVATE_PARENT_NOT_APPROVED")
    license = proof.get("license")
    related = (original, parent_proof) if resident_trial else (original, row, parent_proof)
    if (license not in ("CC0-1.0", "PROJECT_ORIGINAL_ART")
            or any(v.get("license") != license for v in related)
            or not parent_proof.get("author") or not parent_proof.get("source")
            or proof.get("author") != parent_proof["author"]
            or proof.get("source") != parent_proof["source"]
            or (license == "CC0-1.0" and not str(parent_proof["source"]).startswith("https://"))
            or parent_hash == digest or parent_hash in blocked_hashes
            or parent_hash != original["sha256"] or parent_hash != parent_proof["sourceSha256"]
            or parent_hash != report["sourceSha256"]
            or (row and row.get("sourceSha256") and parent_hash != row["sourceSha256"])
            or original["gitBlobSha1"] != hashlib.sha1(("blob %d\0" % len(parent_data)).encode() + parent_data).hexdigest()):
        raise ValueError("REFINED_PRIVATE_PARENT_RIGHTS_OR_HASH_MISMATCH")
    # 기존 실제 GLB 검사와 내장 데이터 조건을 재실행한다.
    if len(data) < 20 or struct.unpack_from("<4sII", data) != (b"glTF", 2, len(data)):
        raise ValueError("REFINED_PRIVATE_GLB_HEADER_INVALID")
    model = Glb(data)
    if (len(model.j.get("buffers", [])) != 1 or any("uri" in v for v in model.j["buffers"])
            or any("uri" in v or "bufferView" not in v for v in model.j.get("images", []))):
        raise ValueError("REFINED_PRIVATE_EXTERNAL_DATA_FORBIDDEN")
    actual = inspect(str(p), kind="People" if resident_trial else None)
    if actual["fail"] or not actual["tris"] or actual["tris"] != proof["triangles"] or (resident_trial and actual["tris"] > 10000):
        raise ValueError("REFINED_PRIVATE_GEOMETRY_REJECTED")
    attempts = [a for a in report["attempts"] if a.get("candidateSha256") == digest]
    if len(attempts) != 1 or report["decision"] != "NUMERIC_CANDIDATE_ONLY":
        raise ValueError("REFINED_PRIVATE_NUMERIC_SELECTION_MISSING")
    attempt = attempts[0]
    if [v["view"] for v in attempt["views"]] != "front,side,back,left,frontLeft,frontRight,backLeft,backRight,top,highFront,highBack,lowFront".split(","):
        raise ValueError("REFINED_PRIVATE_NUMERIC_ANGLES_INVALID")
    score = quality_result(attempt["views"])
    if (not score["eligible"] or any(attempt.get(k) != v for k, v in score.items())
            or any(proof["visualComparison"].get(k) != score[k] for k in ("meanGain", "worstGain", "minSilhouetteIoU"))):
        raise ValueError("REFINED_PRIVATE_NUMERIC_REJECTED")
    if review([str(p) + ".review", "--check-approved"]) != 0:
        raise ValueError("MODEL_REFINEMENT_VISUAL_FIT_REVIEW_REQUIRED")
    # 기존 승인 파일과 동일한 실제 바이트도 중복으로 간주한다(구형 등록표에 해시 없는 경우 포함).
    for src in (game / "assets").glob("*/*"):
        if src.is_file() and hold not in src.resolve().parents and src.suffix.lower() in (".glb", ".fbx") and hashlib.sha256(src.read_bytes()).hexdigest() == digest:
            raise ValueError("REFINED_PRIVATE_DUPLICATE_SOURCE")
    if unified_key is not None:
        print("MODEL_REFINEMENT_UNIFIED_PREFLIGHT=" + unified_key + ":" + digest)
        if pending_resume:
            print("MODEL_REFINEMENT_UNIFIED_RESUME=" + pending_resume)
    print("MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS; REGISTRATION=UNVERIFIED; NATIVE_QA=UNVERIFIED")

if "--refined-private-check" in sys.argv:
    if (len(sys.argv) not in (4, 7, 8) or sys.argv[2] != "--refined-private-check"
            or (len(sys.argv) >= 7 and sys.argv[4] != "--target")
            or (len(sys.argv) == 8 and sys.argv[7] != "--resume")):
        sys.exit("사용: register_asset.py <게임폴더> --refined-private-check <후보.glb> [--target <Universe ID> <Place ID>]")
    try:
        check_refined_private(sys.argv[1], sys.argv[3], tuple(sys.argv[5:7]) if len(sys.argv) >= 7 else None, len(sys.argv) == 8)
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error, ImportError, RuntimeError, subprocess.SubprocessError) as exc:
        sys.exit("MODEL_REFINEMENT_PRIVATE_PREFLIGHT=REJECTED: " + str(exc))
    sys.exit(0)

args = [a for a in sys.argv[1:] if not a.startswith("--")]
dry = "--dry-run" in sys.argv
root = args[0] if args else "roblox-games/mare-essentia"
kind_filter = next((x.split("=", 1)[1] for x in sys.argv[1:] if x.startswith("--kind=")), None)
prefix_filter = next((x.split("=", 1)[1] for x in sys.argv[1:] if x.startswith("--prefix=")), None)
scoped_london = kind_filter == "Town" and prefix_filter == "london_"
scoped_vegetation = kind_filter == "Terrain" and prefix_filter == "veg_"
scoped_busan = kind_filter == "Town" and prefix_filter in {"busan_landmark_base.glb", "busan_landmark_full.glb", "busan_palace.glb"}
scoped_port = kind_filter == "Town" and "--port-assets" in sys.argv
scoped_animals = (kind_filter == "Animals" and not prefix_filter and "--allow-partial" in sys.argv
                  and os.path.basename(os.path.normpath(root)) == "mare-essentia")
port_names = set()
if scoped_port:
    if prefix_filter or os.path.basename(os.path.normpath(root)) != "mare-essentia":
        sys.exit("MARE_PORT_SCOPE_INVALID")
    with open(os.path.join(root, "docs", "port_asset_prompts.csv"), encoding="utf-8", newline="") as f:
        port_names = {row["asset_id"] + ".glb" for row in csv.DictReader(f)
                      if re.fullmatch(r"[a-z0-9_]+", row["port_id"])
                      and re.fullmatch(r"[a-z0-9_]+", row["asset_id"])
                      and row["asset_id"].startswith(row["port_id"] + "_")}
    for document in sorted(Path(root, "docs", "ports").glob("*.md")):
        if not re.fullmatch(r"[a-z0-9_]+", document.stem): continue
        for name in re.findall(r"^#### `([a-z0-9_]+)`", document.read_text(encoding="utf-8"), re.M):
            if re.fullmatch(re.escape(document.stem) + r"_(?:(?:trade|tavern|harbor|yard|scholar|battle|diplomacy|bank|guild)_[123]|palace|bld_[a-z0-9_]+|house_(?:worker|artisan|merchant|mansion|villa))", name):
                port_names.add(name + ".glb")
    with open(os.path.join(root, "docs", "residents", "OUTFIT_SPEC.md"), encoding="utf-8") as f:
        cultures = set(re.findall(r"^\| ([a-z]+)(?:\([^|]*\))? \|", f.read(), re.M))
    with open(os.path.join(root, "docs", "ports", "CULTURE_SET.md"), encoding="utf-8") as f:
        town_slots = set(re.findall(r"^\| \x60([a-z0-9_]+)\x60 \|", f.read(), re.M))
    common_names = {culture + "_" + slot + ".glb" for culture in cultures for slot in town_slots}
    port_names.update(common_names)
    if not port_names:
        sys.exit("MARE_PORT_SLOTS_EMPTY")
scoped_derived = scoped_london or scoped_busan or scoped_vegetation or scoped_port
# 정식 등록 워크플로만 개별 합격분을 먼저 처리한다. 수동 시험은 계속 엄격 실패한다.
partial = scoped_vegetation or ((scoped_london or scoped_port or scoped_animals) and not dry and "--allow-partial" in sys.argv)
if scoped_derived:
    with open(os.path.join(root, "assets-registered.json"), encoding="utf-8") as f:
        registered = json.load(f)["assets"]
    approved_sources = {v["source"] for v in registered.values() if v.get("license") == "CC0-1.0" and v.get("usePermissionGranted") is True and v.get("source")}
OK = {"CC0-1.0", "CC-BY-3.0", "CC-BY-4.0", "PUBLIC-DOMAIN", "PROJECT_ORIGINAL_ART"}
EXT = {".glb", ".fbx", ".png", ".jpg", ".jpeg"}
blocked = set()
try:
    rm = json.load(open("company-learning/platform-release-roadmap.json", encoding="utf-8"))
    for row in rm["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]["blockedAssets"]:
        blocked |= set(row.get("sha256") or [])
except Exception:
    if scoped_derived:
        raise
def sha(p):
    with open(p, "rb") as f:
        digest = hashlib.sha256()
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(chunk)
        return digest.hexdigest()
# 등록 가능한 후보가 있을 때만 전체 기존 자산 중복 인덱스를 한 번 만든다.
known = None
inbox = os.path.join(root, "assets", "inbox")
animal_hold = os.path.join(root, "assets", "inbox-hold", "Animals")
reviewed_animals = set()
# 공개 검수된 본판 동물 원본은 이전 Dropbox 판본과 해시가 달라도
# 기존 출처 검사에서 정확한 본판 바이트·승인 장부가 확인되면 같은 등록기가 처리한다.
# 이 목록은 처리 순서일 뿐이며 check_model_proof가 실제 승격 권한을 판단한다.
if (scoped_animals and os.path.isdir(animal_hold)
        and os.path.isfile(os.path.join(root, "assets-wanted.json"))
        and os.path.isfile(os.path.join(root, "assets-registered.json"))):
    with open(os.path.join(root, "assets-registered.json"), encoding="utf-8") as handle:
        animal_registry = json.load(handle)["assets"]
    with open(os.path.join(root, "assets-wanted.json"), encoding="utf-8") as handle:
        animal_ledger = json.load(handle)
    registered_animal_hashes = {v.get("sourceSha256") for v in animal_registry.values() if v.get("assetId")}
    for row in animal_ledger.get("animalSourcePractice", {}).get("candidates", []):
        name = row.get("name", "")
        if (isinstance(name, str) and re.fullmatch(r"[a-z0-9_-]+", name)
                and row.get("projectOriginal") is True
                and row.get("sourceVisualContentReview", {}).get("registrationApproved") is True
                and row.get("targets") == ["Animals/" + name]
                and not animal_registry.get("Animals/" + name, {}).get("assetId")
                and row.get("sourceSha256") not in registered_animal_hashes
                and row.get("source") == os.path.join(animal_hold, name + ".glb")):
            reviewed_animals.add(name + ".glb")
done, bad = [], []
kinds = {d for d in os.listdir(inbox) if os.path.isdir(os.path.join(inbox, d))}
if reviewed_animals:
    kinds.add("Animals")
for kind in sorted(kinds):
    if kind_filter and kind != kind_filter: continue
    folder = os.path.join(inbox, kind)
    inbox_names = set(os.listdir(folder)) if os.path.isdir(folder) else set()
    names = inbox_names | reviewed_animals if scoped_animals and kind == "Animals" else inbox_names
    for fn in sorted(names):
        if prefix_filter and not fn.startswith(prefix_filter): continue
        if scoped_port and fn not in port_names and not fn.startswith("london_") and fn not in {"busan_landmark_base.glb", "busan_landmark_full.glb", "busan_palace.glb"}: continue
        from_animal_hold = scoped_animals and kind == "Animals" and fn in reviewed_animals and fn not in inbox_names
        p = os.path.join(animal_hold if from_animal_hold else folder, fn)
        if from_animal_hold and (fn + ".license.json" in inbox_names
                or any(os.path.realpath(q) != os.path.abspath(q) or not os.path.isfile(q)
                       for q in (p, p + ".license.json"))):
            continue
        if fn.endswith(".license.json") or os.path.splitext(fn)[1].lower() not in EXT:
            continue
        meta_p = p + ".license.json"
        why = None
        if not os.path.exists(meta_p): why = "license.json 없음"
        else:
            try:
                with open(meta_p, encoding="utf-8") as meta_file:
                    m = json.load(meta_file)
                if not isinstance(m, dict): raise ValueError("invalid metadata")
            except (ValueError, OSError) as exc:
                if not (scoped_derived or scoped_animals): raise
                why = f"라이선스 증빙 읽기 실패: {type(exc).__name__}"
            if not why:
                # 정식 동물 일괄 승격은 기존 워크플로의 승인된 자체 원본 범위만 유지한다.
                if scoped_animals and (fn.endswith(".glb") is False
                        or m.get("source") != "owner-directed-original-production"
                        or (m.get("registrationStatus") != "APPROVED_SOURCE_VISUAL_FIT"
                            and not (from_animal_hold and m.get("registrationStatus") == "HOLD_VISUAL_FIT_QA"
                                     and m.get("publicReviewOwnerDirective") == "2026-12-20"
                                     and m.get("intakeMode") == "OWNER_AUTHORIZED_PUBLIC_REVIEW"))):
                    continue
                if m.get("license") not in OK: why = f"허용되지 않은 라이선스: {m.get('license')}"
                elif not str(m.get("source", "")).startswith("http") and m.get("license") != "PROJECT_ORIGINAL_ART": why = "출처 URL 없음"
                elif not m.get("author"): why = "제작자(author) 없음"
        if why:
            bad.append((p, why)); continue
        try:
            h = sha(p)
        except OSError as exc:
            if not scoped_animals: raise
            bad.append((p, f"MODEL_SOURCE_READ_FAILED:{type(exc).__name__}"))
            continue
        # 기존 입고 검증 책임 함수로 실제 프로젝트 원본을 검사한다.
        if not why and m.get("source") == "owner-directed-original-production":
            if os.path.basename(os.path.normpath(root)) != "mare-essentia":
                why = "MODEL_PROJECT_ORIGINAL_SCOPE_INVALID"
            else:
                from dropbox_inbox import check_model_proof
                try:
                    with open(p, "rb") as source_file, open(meta_p, "rb") as proof_file:
                        approved, reason = check_model_proof(kind, fn, source_file.read(5_000_001), proof_file.read(256 * 1024 + 1))
                except (OSError, ValueError, TypeError, KeyError, RuntimeError, subprocess.SubprocessError) as exc:
                    if not scoped_animals: raise
                    approved, reason = None, f"MODEL_PROJECT_ORIGINAL_RECHECK_FAILED:{type(exc).__name__}"
                if not approved or reason:
                    why = reason or "MODEL_PROJECT_ORIGINAL_PROOF_INVALID"
                elif any(os.path.lexists(os.path.join(root, "assets", kind.lower(), fn + suffix)) for suffix in ("", ".license.json")):
                    why = "ASSET_DESTINATION_EXISTS"
                elif from_animal_hold:
                    if (approved.get("registrationStatus") != "APPROVED_SOURCE_VISUAL_FIT"
                            or approved.get("registrationApproved") is not True
                            or approved.get("reviewedSha256") != h
                            or approved.get("sourceVisualContentReview", {}).get("targetAssetKey") != "Animals/" + fn[:-4]):
                        why = "MODEL_TRUSTED_REVIEW_REQUIRED"
                    else:
                        m = approved
        # [오너 자체 외형] 복장·헤어·착용 장신구만 자체 원본 예외로 승격한다.
        if not why and m.get("source") == "owner-directed-original-resident-appearance":
            if (os.path.basename(os.path.normpath(root)) != "mare-essentia" or kind != "People"
                    or not re.fullmatch(r"(?:outfit_|hair_|acc_)[a-z0-9_]+\.glb", fn)
                    or m.get("license") != "PROJECT_ORIGINAL_ART"
                    or m.get("projectOriginal") is not True or m.get("ownerDirective") != "2026-11-30"
                    or not m.get("tool") or not m.get("date")
                    or m.get("sourceSha256") != h or m.get("reviewedSha256") != h
                    or m.get("bytes") != os.path.getsize(p)
                    or m.get("visualQualityApproved") is not True
                    or m.get("historicalFitVerified") is not True or m.get("r15FitQa") != "PASS"
                    or m.get("registrationStatus") != "APPROVED_SOURCE_VISUAL_FIT"
                    or m.get("pbrVersion") not in (3, 4, 5)
                    or not all(m.get(k) for k in ("pbrColorMap", "pbrNormalMap", "pbrRoughnessMetallicMap"))):
                why = "RESIDENT_ORIGINAL_APPEARANCE_REVIEW_REQUIRED"
            else:
                with open(p, "rb") as source_file:
                    data = source_file.read()
                if (len(data) < 28 or len(data) > 20_000_000
                        or struct.unpack_from("<4sII", data) != (b"glTF", 2, len(data))
                        or hashlib.sha1(("blob %d\0" % len(data)).encode() + data).hexdigest() != m.get("sourceGitBlobSha1")):
                    why = "RESIDENT_ORIGINAL_APPEARANCE_BINARY_INVALID"
        # [정밀 가공] 보관 후보가 실수로 inbox에 들어가도 미검증 등록을 막는다.
        if not why and (m.get("refinementVersion") or m.get("registrationStatus") == "HOLD_VISUAL_FIT_QA"):
            why = "MODEL_REFINEMENT_VISUAL_FIT_REVIEW_REQUIRED"
        # [재질 출처] 실제 등록기의 기존 CC0 원본·해시 조건을 정식 폴더 승격 전에 검사한다.
        # 오너 원화는 별도 검수 대상이며 이미 등록된 CC0 재질을 덮어쓰지 않는다.
        if not why and kind == "Materials":
            if m.get("license") != "CC0-1.0" or not m.get("sourceSha256") or not m.get("source") or not m.get("author"):
                why = "CC0_MATERIAL_SOURCE_METADATA_REQUIRED"
            elif m["sourceSha256"] != h:
                why = "CC0_MATERIAL_SOURCE_HASH_MISMATCH"
        if not why and h in blocked: why = "차단된 해시"
        if not why:
            if known is None:
                known = {}
                for f in glob.glob(os.path.join(root, "assets", "*", "*")):
                    if os.path.isfile(f) and os.path.splitext(f)[1].lower() in EXT and "/inbox/" not in f:
                        known[sha(f)] = f
            if h in known: why = f"중복(이미 {known[h]})"
        if not why and fn.lower().endswith((".png", ".jpg", ".jpeg")):
            # [256색 금지] 팔레트·감색 그림은 카드 원화·UI 모두 등록 거부
            sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
            from asset_color_check import color_problem
            why = color_problem(p)
        if not why and scoped_derived:
            # [건축·식생 원본] 증빙·해시·GLB 실측을 대조하고 정확한 실패 단계를 기록한다.
            try:
                if scoped_port and fn in common_names:
                    receipt = m.get("sourceVisualContentReview", {})
                    if (m.get("requiredSubjectDetailsMissing") is True or m.get("visualQualityApproved") is not True
                            or m.get("historicalFitVerified") is not True or m.get("reviewedSha256") != h
                            or receipt.get("registrationApproved") is not True or receipt.get("sourceSha256") != h
                            or receipt.get("targetAssetKey") != "Town/" + fn[:-4]):
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                if not fn.endswith(".glb") or m.get("license") != "CC0-1.0":
                    raise ValueError("ASSET_GLB_CC0_REQUIRED")
                if m.get("sha256") != h or m.get("bytes") != os.path.getsize(p):
                    raise ValueError("ASSET_BINARY_HASH_OR_SIZE_MISMATCH")
                with open(p, "rb") as f: data = f.read()
                if len(data) < 20 or struct.unpack_from("<4sII", data) != (b"glTF", 2, m["bytes"]):
                    raise ValueError("ASSET_GLB_HEADER_INVALID")
                if scoped_vegetation and m.get("derived") is False:
                    # 무변형 원본은 고정 미러의 원본 blob 및 라이선스 증빙으로 검증한다.
                    if m.get("commercialUseAllowed") is not True or m.get("sourceLicense") != "https://creativecommons.org/publicdomain/zero/1.0/":
                        raise ValueError("ASSET_CC0_EVIDENCE_INVALID")
                    pinned = re.fullmatch(r"(https://github\.com/[^/]+/[^/]+/blob/[0-9a-f]{40})/.+\.glb", m.get("downloadSource", ""))
                    if not pinned or not str(m.get("mirrorLicenseEvidence", "")).startswith(pinned.group(1) + "/") or not str(m.get("source", "")).startswith("https://"):
                        raise ValueError("ASSET_PINNED_SOURCE_INVALID")
                    if hashlib.sha1(("blob %d\0" % len(data)).encode() + data).hexdigest() != m.get("sourceGitBlobSha1"):
                        raise ValueError("ASSET_SOURCE_BLOB_MISMATCH")
                else:
                    if m.get("derived") is not True or not m.get("originalFiles") or not m.get("modification"):
                        raise ValueError("ASSET_DERIVATION_EVIDENCE_MISSING")
                    for original in m["originalFiles"]:
                        source = original["repositoryPath"]
                        if source not in approved_sources or original.get("license") != "CC0-1.0":
                            raise ValueError("ASSET_ORIGINAL_RIGHTS_UNVERIFIED:" + source)
                        if not str(original.get("originalUrl", "")).startswith("https://"):
                            raise ValueError("ASSET_ORIGINAL_URL_INVALID:" + source)
                        with open(source, "rb") as f: original_data = f.read()
                        if hashlib.sha256(original_data).hexdigest() != original["sha256"] or original["sha256"] in blocked:
                            raise ValueError("ASSET_ORIGINAL_HASH_INVALID:" + source)
                        if hashlib.sha1(("blob %d\0" % len(original_data)).encode() + original_data).hexdigest() != original["gitBlobSha1"]:
                            raise ValueError("ASSET_ORIGINAL_BLOB_MISMATCH:" + source)
                if os.path.exists(os.path.join(root, "assets", kind.lower(), fn)):
                    raise ValueError("ASSET_DESTINATION_EXISTS")
                # 건축과 식생 모두 동일한 실제 GLB 삼각형 수와 증빙 일치를 요구한다.
                # 내부 일률 상한은 두지 않으며 Roblox 런타임 품질 승인과는 구분한다.
                if type(m.get("triangles")) is not int or m["triangles"] <= 0:
                    raise ValueError("ASSET_TRIANGLE_EVIDENCE_INVALID")
                size, tag = struct.unpack_from("<II", data, 12)
                if tag != 0x4e4f534a or 20 + size >= len(data):
                    raise ValueError("ASSET_GLB_JSON_CHUNK_INVALID")
                glb = json.loads(data[20:20+size])
                actual_triangles = 0
                for node in glb["nodes"]:
                    if "mesh" not in node: continue
                    for pr in glb["meshes"][node["mesh"]]["primitives"]:
                        count = glb["accessors"][pr["indices"]]["count"]
                        if pr.get("mode", 4) != 4 or type(count) is not int or count <= 0 or count % 3:
                            raise ValueError("ASSET_TRIANGLE_LAYOUT_INVALID")
                        actual_triangles += count // 3
                if actual_triangles != m["triangles"]:
                    raise ValueError(f"ASSET_TRIANGLE_COUNT_MISMATCH:expected={m['triangles']}:actual={actual_triangles}")
            except (KeyError, OSError, TypeError, ValueError, IndexError, struct.error) as exc:
                why = f"승인 원본·GLB·해시 검증 실패: {type(exc).__name__}: {exc}"
        if why:
            bad.append((p, why)); continue
        dest_dir = os.path.join(root, "assets", kind.lower() if os.path.isdir(os.path.join(root, "assets", kind.lower())) else kind)
        done.append((p, os.path.join(dest_dir, fn), m, h))
        if scoped_derived or scoped_animals: known[h] = p
for p, why in bad: print(f"거부: {p} — {why}")
if scoped_derived and bad and not partial:
    sys.exit(1)
if partial and bad:
    scope = "ANIMAL" if scoped_animals else "PORT" if scoped_port else "LONDON" if scoped_london else "VEGETATION"
    print(f"MARE_{scope}_STAGING_PARTIAL: ready={len(done)} rejected={len(bad)}")
for src, dst, m, h in done:
    print(("[시험] " if dry else "") + f"등록: {src} → {dst}  ({m['license']}, {h[:10]})")
    if dry: continue
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if scoped_animals and os.path.dirname(src) == animal_hold:
        # 기존 보관 원본은 실제 번호·사용권 확인 전에도 잃지 않는다.
        # 정식 등록기의 임시 작업 폴더에 검증된 동일 바이트와 실제 승인 증빙만 복사한다.
        created = []
        try:
            with open(src, "rb") as source, open(dst, "xb") as target:
                created.append(dst)
                shutil.copyfileobj(source, target)
            with open(dst + ".license.json", "x", encoding="utf-8") as target:
                created.append(dst + ".license.json")
                json.dump(m, target, ensure_ascii=False, indent=2)
                target.write("\n")
        except OSError:
            for path in reversed(created):
                os.remove(path)
            raise
        print("MARE_REVIEWED_ANIMAL_MAIN_SOURCE_STAGED", os.path.basename(src), h)
    else:
        shutil.move(src, dst); shutil.move(src + ".license.json", dst + ".license.json")
    # 건축·식생 출처 장부는 실제 번호·사용권 확인 후 기존 승격 단계에서 기록한다.
    if not scoped_derived:
        with open(os.path.join(root, "assets", "SOURCES.md"), "a", encoding="utf-8") as s:
            s.write(f"| `{os.path.basename(os.path.dirname(dst))}/` | {os.path.basename(dst)} | {m.get('author','')} · {m['license']} | {m.get('source','')} |\n")
print(f"등록 {len(done)}건, 거부 {len(bad)}건" + (" (시험 실행)" if dry else "") + ("" if dry or not done else " → 다음: owner-mare-essentia-assets 워크플로로 업로드"))
# 개별 거부분은 inbox에 남고 기존 최종 승격 단계에서 미등록 실패로 기록한다.
sys.exit(1 if bad and not partial else 0)

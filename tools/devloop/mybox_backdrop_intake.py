#!/usr/bin/env python3
"""Archive already-public Mare backdrops on the existing Windows MYBOX drive.

Owner dispatch and trusted main scheduling are intake only, neither publication
nor registration approval. A staging branch contributes bytes, not code.
"""
from array import array
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, Request, build_opener

REPOSITORY = "hans1177/jaewoon-games"
OWNER = "hans1177"
ASSETS = "roblox-games/mare-essentia/assets"
GLB_LIMIT = 20 * 1024**2
SIDECAR_LIMIT = 256 * 1024
GIB = 1024**3
HEX64 = r"[0-9a-f]{64}"
SOURCE_PATH = re.compile(
    rf"{ASSETS}/(?:(?:inbox(?:-hold)?/Terrain|terrain)/(field_[a-z0-9_]{{1,80}})"
    r"|(?:inbox(?:-hold)?/Naval|naval)/(sea_[a-z0-9_]{1,80}_(?:near|mid|far)))\.glb"
)

# The automatic public stage additionally supports Animals. Keep SOURCE_PATH
# and the default parser restricted for manual intake and the Linux registrar.
ANIMAL_STAGE_PATH = re.compile(rf"{ASSETS}/inbox(?:-hold)?/Animals/([a-z0-9][a-z0-9_]{{0,79}})\.glb")


def source_model(path, *, allow_animals=False):
    match = SOURCE_PATH.fullmatch(path)
    if match:
        return ("Terrain", match[1]) if match[1] else ("Naval", match[2])
    match = ANIMAL_STAGE_PATH.fullmatch(path) if allow_animals else None
    return ("Animals", match[1]) if match else None


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def json_object(data):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError("duplicate JSON key")
            result[key] = value
        return result

    value = json.loads(data, object_pairs_hook=unique)
    if not isinstance(value, dict):
        raise ValueError("expected JSON object")
    return value


# Manual HOLD backfill shares the existing owner-only N-drive job. A HOLD file
# or an archive receipt never becomes registerable through this entry point.
HOLD_MODE = "hold-backfill"
HOLD_COUNTS_LIMIT, HOLD_BYTES_LIMIT = 8, 64 * 1024**2
HOLD_ROOT = ASSETS + "/inbox-hold/"
HOLD_FAMILIES = {"Animals", "CardArt", "Icons", "Interior", "Monsters", "Naval",
                 "People", "Portraits", "Relics", "Terrain", "Town", "kaykit-medieval"}
HOLD_SEGMENT = re.compile(r"[A-Za-z0-9][A-Za-z0-9_-]{0,119}")
HOLD_KIT = re.compile(r"Naval/refit-parts/(caravel|galleon|panokseon)/basic-p2/(full|mobile)/[a-z0-9_]+\.glb")
EXCLUDED_PORTRAIT = "comp_xcrew_af_juma"
EXCLUDED_PORTRAIT_HASH = "c606cf074992d4959de5888b6712251fa11a8e459ce01fb98ab90a94437ab8db"
EXCLUDED_PORTRAIT_ID = "118076857067815"


def hold_item(row):
    if not isinstance(row, dict) or set(row) != {"path", "sha256", "licenseSha256"} or not all(
        isinstance(value, str) for value in row.values()
    ):
        raise ValueError("MYBOX_HOLD_ITEM_FIELDS")
    path = row["path"]
    relative = path.removeprefix(HOLD_ROOT)
    dirs, name = relative.split("/")[:-1], relative.split("/")[-1]
    stem, dot, ext = name.rpartition(".")
    parts = dirs + [stem]
    if (relative == path or len(dirs) > 5 or dirs and dirs[0] not in HOLD_FAMILIES
            or not dot or ext.lower() not in {"glb", "png", "jpg", "jpeg"}
            or any(not HOLD_SEGMENT.fullmatch(s) or s.upper() in {"CON", "PRN", "AUX", "NUL",
                   *(f"COM{i}" for i in range(1, 10)), *(f"LPT{i}" for i in range(1, 10))} for s in parts)
            or any(not re.fullmatch(HEX64, row[k]) for k in ("sha256", "licenseSha256"))):
        raise ValueError("MYBOX_HOLD_SOURCE_PATH_OR_HASH")
    return relative, dirs, stem, ext


def hold_safety(raw):
    policy = json_object(raw).get("livingMotionVisualQualityContract", {}).get("assetAdaptation", {}).get("contentSafety", {})
    if policy.get("enabled") is not True or not isinstance(policy.get("blockedAssets"), list):
        raise ValueError("MYBOX_HOLD_SAFETY_POLICY_UNAVAILABLE")
    blocked = {EXCLUDED_PORTRAIT.lower(), EXCLUDED_PORTRAIT_HASH, EXCLUDED_PORTRAIT_ID}
    for row in policy["blockedAssets"]:
        for field in ("sourcePaths", "sha256", "assetIds"):
            values = row.get(field, [])
            if not isinstance(values, list):
                raise ValueError("MYBOX_HOLD_SAFETY_POLICY_UNAVAILABLE")
            blocked.update(str(v).lower() for v in values)
    return blocked


def hold_does_not_match_block(values, blocked):
    # Follow nested lineage in proofs as well as the archived file's own hash.
    stack = list(values)
    while stack:
        value = stack.pop()
        if isinstance(value, dict):
            stack.extend(value.values())
        elif isinstance(value, list):
            stack.extend(value)
        else:
            token = str(value).lower().removeprefix("rbxassetid://")
            if token in blocked or token.split("/")[-1].split(".")[0] == EXCLUDED_PORTRAIT:
                return False
    return True


def hold_media(data, ext):
    extension = ext.lower()
    if extension == "png":
        return len(data) >= 33 and data[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
    if extension in {"jpg", "jpeg"}:
        return len(data) >= 12 and data[:3] == b"\xff\xd8\xff" and data[-2:] == b"\xff\xd9"
    if len(data) < 28 or struct.unpack_from("<4sII", data) != (b"glTF", 2, len(data)):
        return False
    size, label = struct.unpack_from("<I4s", data, 12)
    if label != b"JSON" or size % 4 or not 0 < size <= len(data) - 20:
        return False
    scene = json_object(data[20:20 + size])
    if scene.get("asset", {}).get("version") != "2.0" or any(
        not isinstance(item, dict) or "uri" in item for name in ("buffers", "images") for item in scene.get(name, [])
    ):
        return False
    validate_node_hierarchy(scene)
    return True


def archive_hold_batch(root, raw, read=None, reserve=lambda _size: None):
    read = read_public if read is None else read
    request = json_object(raw)
    if (len(raw) > 8192 or set(request) != {"mode", "commit", "items"} or request["mode"] != HOLD_MODE
            or not isinstance(request["commit"], str) or not re.fullmatch(r"[a-f0-9]{40}", request["commit"])
            or not isinstance(request["items"], list) or not 1 <= len(request["items"]) <= HOLD_COUNTS_LIMIT):
        raise ValueError("MYBOX_HOLD_INPUT")
    items = [(r, hold_item(r)) for r in request["items"]]
    if len({r["path"].lower() for r, _ in items}) != len(items):
        raise ValueError("MYBOX_HOLD_DUPLICATE_PATH")
    commit = request["commit"]
    ref = json_object(read(f"https://api.github.com/repos/{REPOSITORY}/git/ref/heads/main", 65536,
                           "application/vnd.github+json"))
    if ref.get("ref") != "refs/heads/main" or ref.get("object", {}).get("type") != "commit" or ref["object"].get("sha") != commit:
        raise ValueError("MYBOX_INTAKE_SOURCE_REF_CHANGED")
    base = f"https://raw.githubusercontent.com/{REPOSITORY}/{commit}/"
    get = lambda path, limit: read(base + path, limit, "application/octet-stream")
    blocked = hold_safety(get("company-learning/platform-release-roadmap.json", 4 * 1024**2))
    verified_path(root, want_directory=True)
    receipts, held, seen = [], [], set()
    used, reused = 0, 0
    for row, (relative, dirs, stem, ext) in items:
        try:
            path, digest, proof_sha = (row[k] for k in ("path", "sha256", "licenseSha256"))
            ordinary = ASSETS + "/" + ("/".join([dirs[0].lower(), stem + "." + ext]) if dirs else stem + "." + ext)
            kit = HOLD_KIT.fullmatch(relative)
            proof_path = path.rsplit("/", 1)[0] + "/kit.json" if kit else path + ".license.json"
            if not hold_does_not_match_block((path, ordinary, stem, digest, proof_sha, proof_path), blocked):
                raise ValueError("MYBOX_HOLD_MODERATION_EXCLUDED")
            if digest in seen:
                raise ValueError("MYBOX_HOLD_SAME_BYTES_ALREADY_COUNTED")
            proof_bytes = get(proof_path, SIDECAR_LIMIT)
            if sha256(proof_bytes) != proof_sha:
                raise ValueError("MYBOX_HOLD_PROOF_HASH")
            proof = json_object(proof_bytes)
            if not hold_does_not_match_block((proof,), blocked):
                raise ValueError("MYBOX_HOLD_MODERATION_EXCLUDED")
            if kit:
                matching = [part for part in proof.get("parts", []) if part.get("file") == stem + "." + ext]
                if (len(matching) != 1 or matching[0].get("sha256") != digest
                        or proof.get("sourceLicense") != "PROJECT_ORIGINAL_ART"
                        or proof.get("ship") != kit[1] or proof.get("variant") != kit[2]
                        or not all(re.fullmatch(HEX64, proof.get(f, "")) for f in ("sourceSHA256", "baseSHA256"))):
                    raise ValueError("MYBOX_HOLD_KIT_PROVENANCE")
            else:
                hashes = [proof[f] for f in ("sourceSha256", "sha256") if f in proof]
                statuses = " ".join(str(proof.get(k, "")).upper() for k in
                                    ("status", "registration", "registrationStatus", "reviewStatus", "holdReason"))
                if (proof.get("license") not in {"PROJECT_ORIGINAL_ART", "CC0-1.0"}
                        or not all(isinstance(proof.get(f), str) and proof[f].strip() for f in ("author", "source"))
                        or not hashes or any(h != digest for h in hashes)
                        or proof.get("commercialUseAllowed") is False or proof.get("redistributionAllowed") is False
                        or re.search(r"BLOCKED|SANCTION|UNSAFE|DO_NOT_RESUBMIT|REJECTED", statuses)):
                    raise ValueError("MYBOX_HOLD_PROVENANCE")
            remaining = HOLD_BYTES_LIMIT - used
            if remaining <= 0:
                raise ValueError("MYBOX_HOLD_BATCH_BYTES")
            data = get(path, min(remaining, GLB_LIMIT))
            used += len(data)
            if (sha256(data) != digest
                    or any(proof[k] != len(data) for k in ("bytes", "sourceBytes", "sourceSizeBytes") if k in proof)
                    or (proof.get("sourceGitBlobSha1") is not None
                        and proof["sourceGitBlobSha1"] != hashlib.sha1(f"blob {len(data)}\0".encode("ascii") + data).hexdigest())
                    or not hold_media(data, ext)):
                raise ValueError("MYBOX_HOLD_BYTES_OR_FORMAT")
            folder = root
            for segment in ([d.lower() for d in dirs] or ["hold-root"]):
                folder = folder / segment
                folder.mkdir(exist_ok=True)
                verified_path(folder, want_directory=True)
            asset = folder / f"{stem}-{digest[:12]}.{ext}"
            proof_file = asset.with_name(asset.name + f".license-{proof_sha[:12]}.json")
            key = (dirs[0] + "/" + "/".join(dirs[1:] + [stem])) if dirs else stem
            receipt = {
                "schema": 1, "key": key, "repository": REPOSITORY, "sourceCommit": commit, "sourcePath": path,
                "sha256": digest, "licenseSha256": proof_sha, "model": asset.name, "license": proof_file.name,
                "bytes": len(data), "localArchive": "VERIFIED", "cloudSync": "UNVERIFIED", "registration": "NOT_REQUESTED",
            }
            if kit:
                receipt["kitProofPath"] = proof_path
            receipt_bytes = (json.dumps(receipt, sort_keys=True, indent=2) + "\n").encode("utf-8")
            rpath = asset.with_name(asset.name + f".intake-{sha256(receipt_bytes)[:12]}.json")
            files = ((asset, data), (proof_file, proof_bytes), (rpath, receipt_bytes))
            needed = sum(len(payload) for target, payload in files if not existing(target, payload))
            if needed:
                reserve(needed)
            for target, payload in files:
                save_no_replace(target, payload)
            receipts.append(rpath.name)
            reused += needed == 0
            seen.add(digest)
        except HTTPError as error:
            held.append(f"MYBOX_HOLD_SOURCE_HTTP_{error.code}")
            if error.code in (403, 429):
                break
        except (OSError, ValueError, AttributeError, KeyError, TypeError, RecursionError) as error:
            code = str(error)
            held.append(code if re.fullmatch(r"MYBOX_(?:HOLD|INTAKE)_[A-Z_]+", code)
                        else f"MYBOX_HOLD_FAILED_{type(error).__name__}")
    return receipts, held, len(items) - len(receipts) - len(held), reused


def intake_request(raw, *, allow_animals=False):
    if not raw or len(raw) > 2048:
        raise ValueError("MYBOX_INTAKE_INPUT_SIZE")
    request = json_object(raw)
    fields = ("branch", "commit", "path", "sha256", "licenseSha256")
    if set(request) != set(fields) or not all(isinstance(request[k], str) for k in fields):
        raise ValueError("MYBOX_INTAKE_INPUT_FIELDS")
    if (not re.fullmatch(r"main|mare/mybox-stage/[a-z0-9][a-z0-9_-]{0,63}", request["branch"])
            or not re.fullmatch(r"[0-9a-f]{40}", request["commit"])
            or not re.fullmatch(HEX64, request["sha256"])
            or not re.fullmatch(HEX64, request["licenseSha256"])):
        raise ValueError("MYBOX_INTAKE_SOURCE_PIN")
    animal_stage = allow_animals and request["branch"].startswith("mare/mybox-stage/")
    identity = source_model(request["path"], allow_animals=animal_stage)
    if not identity:
        raise ValueError("MYBOX_INTAKE_SOURCE_PATH")
    return request, *identity


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, newurl):
        return None


def read_public(url, limit, accept):
    # The only callers build fixed HTTPS URLs from the already validated input.
    # No token, authenticated CLI, redirect, upstream archive extraction, or HTML.
    headers = {"Accept": accept, "Accept-Encoding": "identity", "User-Agent": "Mare-MYBOX-Intake"}
    with build_opener(NoRedirects()).open(Request(url, headers=headers), timeout=30) as response:
        if response.status != 200:
            raise ValueError("MYBOX_INTAKE_SOURCE_HTTP_STATUS")
        data = response.read(limit + 1)
    if not 0 < len(data) <= limit:
        raise ValueError("MYBOX_INTAKE_SOURCE_SIZE")
    return data


def validate_node_hierarchy(scene):
    # Khronos glTF 2.0 §3.5.2: node links must form disjoint strict trees.
    # This is a bounded, iterative data-format check, not a visual import.
    nodes = scene.get("nodes", [])
    if not isinstance(nodes, list):
        raise ValueError("MYBOX_INTAKE_GLB_NODE_INVALID_LINK")
    parents = array("i", [-1]) * len(nodes)
    for index, node in enumerate(nodes):
        children = node.get("children", []) if isinstance(node, dict) else None
        if not isinstance(children, list):
            raise ValueError("MYBOX_INTAKE_GLB_NODE_INVALID_LINK")
        for child in children:
            if type(child) is not int or not 0 <= child < len(nodes):
                raise ValueError("MYBOX_INTAKE_GLB_NODE_INVALID_LINK")
            if child == index:
                raise ValueError("MYBOX_INTAKE_GLB_NODE_SELF_LINK")
            if parents[child] != -1:
                raise ValueError("MYBOX_INTAKE_GLB_NODE_MULTIPLE_PARENTS")
            parents[child] = index
    # Follow single parent pointers, including nodes unreachable from scenes.
    # 0 = unseen, 1 = current chain, 2 = already verified. No recursion.
    marks = bytearray(len(nodes))
    for index in range(len(nodes)):
        cursor = index
        while cursor != -1 and marks[cursor] == 0:
            marks[cursor] = 1
            cursor = parents[cursor]
        if cursor != -1 and marks[cursor] == 1:
            raise ValueError("MYBOX_INTAKE_GLB_NODE_CYCLE")
        cursor = index
        while cursor != -1 and marks[cursor] == 1:
            marks[cursor] = 2
            cursor = parents[cursor]


def check_animal_proof(request, key, proof, get_blocked):
    if get_blocked is None:
        raise ValueError("MYBOX_INTAKE_ANIMAL_POLICY_UNAVAILABLE")
    # Reuse the established case-insensitive Windows path/reserved-name rule,
    # even when the public pair lives in inbox/ rather than inbox-hold/.
    stem = key.split("/", 1)[1]
    hold_path = f"{HOLD_ROOT}{key}.glb"
    try:
        hold_item({"path": hold_path, "sha256": request["sha256"], "licenseSha256": request["licenseSha256"]})
    except ValueError:
        raise ValueError("MYBOX_INTAKE_ANIMAL_SOURCE_PATH_OR_HASH") from None
    if not hold_does_not_match_block(
        (request["path"], hold_path, ASSETS + f"/animals/{stem}.glb", key, stem,
         request["sha256"], request["licenseSha256"], proof), get_blocked()
    ):
        raise ValueError("MYBOX_INTAKE_ANIMAL_MODERATION_EXCLUDED")
    statuses = " ".join(str(proof.get(k, "")).upper() for k in
                        ("status", "registration", "registrationStatus", "reviewStatus", "holdReason"))
    if (proof.get("targetAssetKey") != key
            or any(proof.get(k) is False for k in ("commercialUseAllowed", "redistributionAllowed",
                                                    "publicationApproved", "publicReleaseApproved", "archiveApproved"))
            or re.search(r"BLOCKED|SANCTION|UNSAFE|DO_NOT_RESUBMIT|REJECTED", statuses)):
        raise ValueError("MYBOX_INTAKE_ANIMAL_PROVENANCE")
    if proof["license"] == "CC0-1.0":
        if not re.fullmatch(r"https://[^\s/]+/[^\s]+", proof["source"]):
            raise ValueError("MYBOX_INTAKE_ANIMAL_PROVENANCE")
        if proof.get("derived") is True or proof.get("modified") is True or proof.get("modification"):
            sources = proof.get("originalFiles")
            if (not isinstance(sources, list) or not 1 <= len(sources) <= 16 or any(
                    not isinstance(row, dict)
                    or row.get("license") != "CC0-1.0"
                    or not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", str(row.get("repository", "")))
                    or not re.fullmatch(r"[0-9a-f]{40}", str(row.get("commit", "")))
                    or not re.fullmatch(r"[0-9a-f]{40}", str(row.get("gitBlobSha1", "")))
                    or not re.fullmatch(HEX64, str(row.get("sha256", "")))
                    or not isinstance(row.get("path"), str) or not row["path"]
                    for row in sources)):
                raise ValueError("MYBOX_INTAKE_ANIMAL_DERIVATIVE_LINEAGE")


def collect(request, key, read=read_public, *, check_node_hierarchy=False, animal_policy=None):
    # Ref lookup on this repository rejects detached or fork-only commit IDs.
    branch = request["branch"]
    ref = json_object(read(
        f"https://api.github.com/repos/{REPOSITORY}/git/ref/heads/{branch}",
        64 * 1024,
        "application/vnd.github+json",
    ))
    target = ref.get("object")
    if (ref.get("ref") != f"refs/heads/{branch}" or not isinstance(target, dict)
            or (target.get("type"), target.get("sha")) != ("commit", request["commit"])):
        raise ValueError("MYBOX_INTAKE_SOURCE_REF_CHANGED")
    url = f"https://raw.githubusercontent.com/{REPOSITORY}/{request['commit']}/{request['path']}"
    proof_bytes = read(url + ".license.json", SIDECAR_LIMIT, "application/octet-stream")
    if sha256(proof_bytes) != request["licenseSha256"]:
        raise ValueError("MYBOX_INTAKE_LICENSE_HASH")
    proof = json_object(proof_bytes)
    recorded_hashes = [proof[field] for field in ("sourceSha256", "sha256") if field in proof]
    if (proof.get("license") not in {"PROJECT_ORIGINAL_ART", "CC0-1.0"}
            or str(proof.get("registrationStatus", "")).upper() == "BLOCKED"
            or not all(isinstance(proof.get(field), str) and proof[field].strip() for field in ("author", "source"))
            or proof.get("targetAssetKey", key) != key
            or not recorded_hashes
            or any(digest != request["sha256"] for digest in recorded_hashes)):
        raise ValueError("MYBOX_INTAKE_SOURCE_PROVENANCE")
    if key.startswith("Animals/"):
        check_animal_proof(request, key, proof, animal_policy)
    model = read(url, GLB_LIMIT, "application/octet-stream")
    if sha256(model) != request["sha256"] or proof.get("bytes", len(model)) != len(model):
        raise ValueError("MYBOX_INTAKE_MODEL_HASH_OR_SIZE")
    if proof.get("sourceGitBlobSha1") is not None:
        blob = hashlib.sha1(f"blob {len(model)}\0".encode("ascii") + model).hexdigest()
        if proof["sourceGitBlobSha1"] != blob:
            raise ValueError("MYBOX_INTAKE_SOURCE_GIT_BLOB")
    if len(model) < 20 or struct.unpack_from("<4sII", model) != (b"glTF", 2, len(model)):
        raise ValueError("MYBOX_INTAKE_GLB_HEADER")
    json_len, chunk_type = struct.unpack_from("<I4s", model, 12)
    if json_len % 4 or chunk_type != b"JSON" or not 0 < json_len <= len(model) - 20:
        raise ValueError("MYBOX_INTAKE_GLB_JSON_CHUNK")
    try:
        scene = json_object(model[20:20 + json_len])
    except (ValueError, RecursionError):
        if check_node_hierarchy:
            raise ValueError("MYBOX_INTAKE_GLB_JSON_INVALID") from None
        raise
    if check_node_hierarchy:
        if not isinstance(scene.get("asset"), dict):
            raise ValueError("MYBOX_INTAKE_GLB_JSON_INVALID")
        for field in ("buffers", "images"):
            rows = scene.get(field, [])
            if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
                raise ValueError("MYBOX_INTAKE_GLB_JSON_INVALID")
    if scene.get("asset", {}).get("version") != "2.0" or any(
        "uri" in item for field in ("buffers", "images") for item in scene.get(field, [])
    ):
        raise ValueError("MYBOX_INTAKE_GLB_NOT_SELF_CONTAINED")
    if check_node_hierarchy:
        validate_node_hierarchy(scene)
    return model, proof_bytes


def verified_path(path, want_directory=False, allow_missing=False):
    try:
        info = path.lstat()
    except FileNotFoundError:
        if allow_missing:
            return None
        raise
    expected = stat.S_ISDIR if want_directory else stat.S_ISREG
    if (not expected(info.st_mode)
            or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT):
        raise ValueError("MYBOX_INTAKE_NONREGULAR_PATH")
    return info


def existing(path, expected):
    info = verified_path(path, allow_missing=True)
    if info is None:
        return False
    if info.st_size != len(expected) or sha256(path.read_bytes()) != sha256(expected):
        raise ValueError("MYBOX_INTAKE_DESTINATION_CONFLICT")
    return True


def save_no_replace(path, content):
    if existing(path, content):
        return
    with tempfile.NamedTemporaryFile(
        dir=path.parent, prefix=path.name + ".upload-", delete=False
    ) as provisional:
        tmp = Path(provisional.name)
    try:
        tmp.write_bytes(content)
        if not existing(tmp, content):
            raise ValueError("MYBOX_INTAKE_TEMP_MISSING")
        try:
            if os.name == "nt":
                tmp.rename(path)  # Windows rename does not replace a competing file.
            else:
                os.link(tmp, path)  # Same no-replace semantics in isolated POSIX runs.
        except FileExistsError:
            pass
        if not existing(path, content):
            raise ValueError("MYBOX_INTAKE_FINAL_MISSING")
    finally:
        tmp.unlink(missing_ok=True)


def archive(root, raw, read=read_public, reserve=lambda _size: None, *, check_node_hierarchy=False, animal_policy=None):
    request, kind, stem = intake_request(raw, allow_animals=animal_policy is not None and check_node_hierarchy)
    key = f"{kind}/{stem}"
    model, proof = collect(request, key, read, check_node_hierarchy=check_node_hierarchy, animal_policy=animal_policy)
    verified_path(root, want_directory=True)
    folder = root / kind.lower()
    folder.mkdir(exist_ok=True)
    verified_path(folder, want_directory=True)
    model_path = folder / f"{stem}-{request['sha256'][:12]}.glb"
    proof_path = model_path.with_name(model_path.name + f".license-{request['licenseSha256'][:12]}.json")
    receipt = {
        "schema": 1, "key": key, "repository": REPOSITORY, "sourceCommit": request["commit"],
        "sourcePath": request["path"], "sha256": request["sha256"], "licenseSha256": request["licenseSha256"],
        "model": model_path.name, "license": proof_path.name, "bytes": len(model),
        "localArchive": "VERIFIED", "cloudSync": "UNVERIFIED", "registration": "NOT_REQUESTED",
    }
    receipt_bytes = (json.dumps(receipt, sort_keys=True, indent=2) + "\n").encode("utf-8")
    receipt_path = model_path.with_name(model_path.name + f".intake-{sha256(receipt_bytes)[:12]}.json")

    # Fail on any existing conflicting file before modifying the pair. A new receipt
    # is committed only after reading and verifying the exact final model and proof.
    files = ((model_path, model), (proof_path, proof), (receipt_path, receipt_bytes))
    needed = sum(len(data) for path, data in files if not existing(path, data))
    if needed:
        reserve(needed)
    for path, data in files:
        save_no_replace(path, data)
    return receipt, receipt_path.name


# A stage branch is an intentional public intake submission by a repository
# writer. Its latest commit may only submit one approved-family original pair.
STAGE_REF = re.compile(r"refs/heads/(mare/mybox-stage/[a-z0-9][a-z0-9_-]{0,63})")
GITHUB_API = f"https://api.github.com/repos/{REPOSITORY}"
GITHUB_JSON = "application/vnd.github+json"
AUTO_SCAN = 8
AUTO_BATCH = 3
AUTO_MAX_REFS = 2048
AUTO_INDEX_LIMIT = 1024**2
# These failures are determined by hash-verified immutable GLB bytes. Network
# errors, moved refs, proof errors and local disk failures are not cached here.
DECLINED_FORMATS = frozenset({
    "MYBOX_INTAKE_GLB_HEADER", "MYBOX_INTAKE_GLB_JSON_CHUNK", "MYBOX_INTAKE_GLB_JSON_INVALID",
    "MYBOX_INTAKE_GLB_NOT_SELF_CONTAINED", "MYBOX_INTAKE_GLB_NODE_INVALID_LINK",
    "MYBOX_INTAKE_GLB_NODE_SELF_LINK", "MYBOX_INTAKE_GLB_NODE_MULTIPLE_PARENTS",
    "MYBOX_INTAKE_GLB_NODE_CYCLE",
})
INTAKE_RECEIPT = re.compile(r"[a-z0-9_]{1,90}-[a-f0-9]{12}\.glb\.intake-[a-f0-9]{12}\.json")


def stage_tips(read):
    data = json.loads(read(GITHUB_API + "/git/matching-refs/heads/mare/mybox-stage/",
                           2 * 1024**2, GITHUB_JSON))
    if not isinstance(data, list) or len(data) > AUTO_MAX_REFS:
        raise ValueError("MYBOX_INTAKE_AUTO_REFS_LIMIT")
    refs = {}
    for row in data:
        if not isinstance(row, dict):
            raise ValueError("MYBOX_INTAKE_AUTO_REFS_RESPONSE")
        match = STAGE_REF.fullmatch(str(row.get("ref", "")))
        if not match:
            continue
        target = row.get("object")
        if (not isinstance(target, dict) or target.get("type") != "commit"
                or not re.fullmatch(r"[a-f0-9]{40}", str(target.get("sha", "")))
                or match[1] in refs):
            raise ValueError("MYBOX_INTAKE_AUTO_REFS_RESPONSE")
        refs[match[1]] = target["sha"]
    return refs


def git_blob_id(data):
    return hashlib.sha1(f"blob {len(data)}\0".encode("ascii") + data).hexdigest()


def stage_pair(root, branch, commit, read, reserve, *, animal_policy=None):
    # Only GitHub's immutable file list is interpreted. Never run a staged
    # script or follow raw_url, blob_url, URLs in sidecars or submodule links.
    meta = json_object(read(f"{GITHUB_API}/commits/{commit}?per_page=4&page=1",
                            1024**2, GITHUB_JSON))
    files, parents = meta.get("files"), meta.get("parents")
    if (meta.get("sha") != commit or not isinstance(parents, list) or len(parents) != 1
            or not isinstance(files, list) or len(files) != 2):
        raise ValueError("MYBOX_INTAKE_AUTO_STAGED_PAIR_REQUIRED")
    entries = {}
    for row in files:
        if (not isinstance(row, dict) or row.get("status") not in {"added", "modified"}
                or not isinstance(row.get("filename"), str)
                or not re.fullmatch(r"[a-f0-9]{40}", str(row.get("sha", "")))):
            raise ValueError("MYBOX_INTAKE_AUTO_STAGED_PAIR_REQUIRED")
        entries[row["filename"]] = row["sha"]
    paths = [path for path in entries if source_model(path, allow_animals=animal_policy is not None)]
    if len(paths) != 1 or paths[0] + ".license.json" not in entries:
        raise ValueError("MYBOX_INTAKE_AUTO_STAGED_PAIR_REQUIRED")
    path = paths[0]
    model_url = f"https://raw.githubusercontent.com/{REPOSITORY}/{commit}/{path}"
    license_url = model_url + ".license.json"
    raw_proof = read(license_url, SIDECAR_LIMIT, "application/octet-stream")
    if git_blob_id(raw_proof) != entries[path + ".license.json"]:
        raise ValueError("MYBOX_INTAKE_AUTO_LICENSE_GIT_BLOB")
    proof = json_object(raw_proof)
    raw = json.dumps({
        "branch": branch, "commit": commit, "path": path,
        "sha256": proof.get("sourceSha256", proof.get("sha256")),
        "licenseSha256": sha256(raw_proof),
    })

    def read_pinned(url, limit, accept):
        if url == license_url:
            return raw_proof
        data = read(url, limit, accept)
        if url == model_url and git_blob_id(data) != entries[path]:
            raise ValueError("MYBOX_INTAKE_AUTO_MODEL_GIT_BLOB")
        return data

    # Manual and automatic callers share the existing ref check, provenance
    # rules, GLB validation, free-space guard, byte readback and receipt writer.
    # Automatic intake declines malformed GLBs before creating any archive
    # files. The explicit manual lane can still preserve the exact raw bytes.
    return archive(root, raw, read=read_pinned, reserve=reserve, check_node_hierarchy=True,
                   animal_policy=animal_policy)


def completed_here(root, marker, commit):
    if (not isinstance(marker, list) or len(marker) != 3 or marker[0] != commit
            or marker[1] not in ("terrain", "naval", "animals") or not isinstance(marker[2], str)
            or not INTAKE_RECEIPT.fullmatch(marker[2])):
        return False
    folder, filename = root / marker[1], marker[2]
    try:
        verified_path(folder, want_directory=True)
        receipt_path = folder / filename
        if verified_path(receipt_path).st_size > 8192:
            return False
        raw = receipt_path.read_bytes()
        rec = json_object(raw)
        identity = source_model(str(rec.get("sourcePath", "")), allow_animals=marker[1] == "animals")
        if not identity:
            return False
        kind, stem = identity
        model_hash, license_hash = rec.get("sha256"), rec.get("licenseSha256")
        if (kind.lower() != marker[1] or rec.get("schema") != 1
                or rec.get("key") != f"{kind}/{stem}" or rec.get("repository") != REPOSITORY
                or rec.get("sourceCommit") != commit or rec.get("localArchive") != "VERIFIED"
                or rec.get("registration") != "NOT_REQUESTED"
                or not isinstance(model_hash, str) or not re.fullmatch(HEX64, model_hash)
                or not isinstance(license_hash, str) or not re.fullmatch(HEX64, license_hash)):
            return False
        model = f"{stem}-{model_hash[:12]}.glb"
        sidecar = f"{model}.license-{license_hash[:12]}.json"
        if (filename != f"{model}.intake-{sha256(raw)[:12]}.json"
                or rec.get("model") != model or rec.get("license") != sidecar):
            return False
        model_size = verified_path(folder / model).st_size
        proof_size = verified_path(folder / sidecar).st_size
        return (0 < model_size <= GLB_LIMIT and model_size == rec.get("bytes")
                and 0 < proof_size <= SIDECAR_LIMIT
                and sha256((folder / model).read_bytes()) == model_hash
                and sha256((folder / sidecar).read_bytes()) == license_hash)
    except (ValueError, TypeError, OSError):
        return False


def save_cursor(path, value):
    # A strictly local queue hint, not a substitute for an intake receipt.
    raw = (json.dumps(value, sort_keys=True) + "\n").encode("ascii")
    if len(raw) > AUTO_INDEX_LIMIT:
        raise ValueError("MYBOX_INTAKE_AUTO_CURSOR_SIZE")
    verified_path(path, allow_missing=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".mybox-intake-auto-",
                                     delete=False) as staged:
        tmp = Path(staged.name)
    try:
        tmp.write_bytes(raw)
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)



# Sweep legacy main HOLD only after the normal source-branch lane is idle.
# Same private cursor, hash receipts and transport; no registration state.
HOLD_AUTO_INTERVAL = 15 * 60
HOLD_AUTO_BATCH = 4
HOLD_AUTO_TREE_LIMIT = 2 * 1024**2
HOLD_AUTO_BUDGET = 64
HOLD_AUTO_BYTES = 32 * 1024**2
HOLD_AUTO_STABLE = {
    "MYBOX_HOLD_MODERATION_EXCLUDED", "MYBOX_HOLD_PROVENANCE", "MYBOX_HOLD_KIT_PROVENANCE",
    "MYBOX_HOLD_PROOF_HASH", "MYBOX_HOLD_BYTES_OR_FORMAT", "MYBOX_INTAKE_GLB_NODE_INVALID_LINK",
    "MYBOX_INTAKE_GLB_NODE_SELF_LINK", "MYBOX_INTAKE_GLB_NODE_CYCLE", "MYBOX_INTAKE_GLB_NODE_MULTIPLE_PARENTS",
}


def legacy_hold_pairs(commit, read):
    # Only main's immutable tracked contents; never accept a staging branch or link.
    listing = json.loads(read(f"https://api.github.com/repos/{REPOSITORY}/contents/{ASSETS}?ref={commit}",
                              HOLD_AUTO_TREE_LIMIT, "application/vnd.github+json"))
    if not isinstance(listing, list):
        raise ValueError("MYBOX_HOLD_AUTO_TREE")
    trees = [x for x in listing if isinstance(x, dict) and x.get("type") == "dir"
             and x.get("path") == HOLD_ROOT.rstrip("/")]
    if len(trees) != 1 or not re.fullmatch(r"[0-9a-f]{40}", trees[0].get("sha", "")):
        raise ValueError("MYBOX_HOLD_AUTO_TREE")
    tree_sha = trees[0]["sha"]
    tree = json_object(read(f"https://api.github.com/repos/{REPOSITORY}/git/trees/{tree_sha}?recursive=1",
                            HOLD_AUTO_TREE_LIMIT, "application/vnd.github+json"))
    if tree.get("sha") != tree_sha or tree.get("truncated") is not False or not isinstance(tree.get("tree"), list):
        raise ValueError("MYBOX_HOLD_AUTO_TREE")
    files = {x["path"]: x["sha"] for x in tree["tree"]
             if isinstance(x, dict) and x.get("type") == "blob" and x.get("mode") == "100644"
             and isinstance(x.get("path"), str) and type(x.get("size")) is int and 0 < x["size"] <= GLB_LIMIT
             and re.fullmatch(r"[0-9a-f]{40}", x.get("sha", ""))}
    pairs = {}
    for relative, blob in files.items():
        path = HOLD_ROOT + relative
        try:
            hold_item({"path": path, "sha256": "0" * 64, "licenseSha256": "0" * 64})
        except ValueError:
            continue
        proof = relative.rsplit("/", 1)[0] + "/kit.json" if HOLD_KIT.fullmatch(relative) else relative + ".license.json"
        if proof in files:
            pairs[relative] = [blob, files[proof], proof]
    return pairs


def legacy_hold_sweep(root, commit, read=read_public, reserve=lambda _size: None):
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("MYBOX_HOLD_AUTO_COMMIT")
    cursor_path = root / ".mybox-intake-auto-v1.json"
    info = verified_path(cursor_path, allow_missing=True)
    if info and info.st_size > AUTO_INDEX_LIMIT:
        raise ValueError("MYBOX_INTAKE_AUTO_CURSOR_SIZE")
    cursor = json_object(cursor_path.read_bytes()) if info else {
        "version": 1, "after": "", "done": {}, "declined": {},
    }
    legacy = cursor.get("legacyHold", {})
    if not isinstance(legacy, dict) or not isinstance(legacy.get("rows", {}), dict):
        raise ValueError("MYBOX_HOLD_AUTO_CURSOR_INVALID")
    started = int(time.time())
    last = legacy.get("lastAttempt", 0)
    if type(last) is not int or last > started:
        raise ValueError("MYBOX_HOLD_AUTO_CURSOR_INVALID")
    if started - last < HOLD_AUTO_INTERVAL or legacy.get("completeRevision") == commit:
        return
    legacy["lastAttempt"] = started
    cursor["legacyHold"] = legacy
    save_cursor(cursor_path, cursor)
    deadline = time.monotonic() + HOLD_AUTO_BUDGET
    cache = {}
    downloaded = 0
    asset_prefix = f"https://raw.githubusercontent.com/{REPOSITORY}/{commit}/{HOLD_ROOT}"

    def cached(url, limit, accept):
        nonlocal downloaded
        if time.monotonic() >= deadline:
            raise ValueError("MYBOX_HOLD_AUTO_BUDGET")
        if url not in cache:
            media = url.startswith(asset_prefix) and not url.endswith(".json")
            if media and downloaded >= HOLD_AUTO_BYTES:
                raise ValueError("MYBOX_HOLD_BATCH_BYTES")
            data = read(url, min(limit, HOLD_AUTO_BYTES - downloaded) if media else limit, accept)
            if media:
                downloaded += len(data)
            elif not url.endswith("/git/ref/heads/main"):
                cache[url] = data
            return data
        data = cache[url]
        if len(data) > limit:
            raise ValueError("MYBOX_INTAKE_SOURCE_SIZE")
        return data

    pairs = legacy_hold_pairs(commit, cached)
    previous = legacy.get("rows", {})
    changes = {path: row for path, row in previous.items() if path in pairs and isinstance(row, list)
               and len(row) == 3 and row[:2] == pairs[path][:2]}
    after = legacy.get("after", "")
    if not isinstance(after, str):
        raise ValueError("MYBOX_HOLD_AUTO_CURSOR_INVALID")
    selected = sorted((p for p in pairs if p not in changes), key=lambda p: (p <= after, p))[:HOLD_AUTO_BATCH]
    verified = stable_holds = paused = 0
    # Finish each exact file independently, so a denied source cannot report
    # somebody else's completion or repeatedly block the first archive slot.
    for path in selected:
        if time.monotonic() >= deadline:
            break
        blob, proof_blob, proof = pairs[path]
        after = path
        try:
            proof_bytes = cached(f"https://raw.githubusercontent.com/{REPOSITORY}/{commit}/{HOLD_ROOT}{proof}",
                                 SIDECAR_LIMIT, "application/octet-stream")
            if git_blob_id(proof_bytes) != proof_blob:
                raise ValueError("MYBOX_HOLD_PROOF_HASH")
            source = json_object(proof_bytes)
            if HOLD_KIT.fullmatch(path):
                entry = [q for q in source.get("parts", []) if q.get("file") == path.rsplit("/", 1)[-1]]
                digest = entry[0].get("sha256") if len(entry) == 1 else None
            else:
                digest = source.get("sourceSha256") or source.get("sha256")
            if not isinstance(digest, str) or not re.fullmatch(HEX64, digest):
                raise ValueError("MYBOX_HOLD_PROVENANCE")
            request = {"mode": HOLD_MODE, "commit": commit, "items": [{
                "path": HOLD_ROOT + path, "sha256": digest, "licenseSha256": sha256(proof_bytes),
            }]}
            def read_pinned(url, limit, accept):
                data = cached(url, limit, accept)
                if url == f"https://raw.githubusercontent.com/{REPOSITORY}/{commit}/{HOLD_ROOT}{path}" and git_blob_id(data) != blob:
                    raise ValueError("MYBOX_HOLD_BYTES_OR_FORMAT")
                return data
            receipts, held, left, _ = archive_hold_batch(root, json.dumps(request), read=read_pinned, reserve=reserve)
            if receipts:
                verified += 1
                changes[path] = [blob, proof_blob, receipts[0]]
                print(f"MYBOX_INTAKE_LOCAL_HASH_VERIFIED={receipts[0]}")
                continue
            code = held[0] if held and not left else "MYBOX_HOLD_AUTO_PENDING"
        except (HTTPError, URLError):
            code = "MYBOX_HOLD_AUTO_NETWORK_PENDING"
        except (ValueError, KeyError, TypeError, AttributeError, RecursionError) as error:
            code = str(error)
        if code in HOLD_AUTO_STABLE:
            stable_holds += 1
            changes[path] = [blob, proof_blob, code]
        else:
            paused += 1
            print("MYBOX_HOLD_AUTO_SOURCE_PENDING")
            break
    legacy.update(after=after, rows=changes, completeRevision=commit if len(pairs) == len(changes) else "")
    if len(json.dumps(cursor).encode("utf-8")) > AUTO_INDEX_LIMIT:
        raise ValueError("MYBOX_INTAKE_AUTO_CURSOR_SIZE")
    save_cursor(cursor_path, cursor)
    print(f"MYBOX_HOLD_AUTO_SWEEP=available:{len(pairs)} verified:{verified} held:{stable_holds} "
          f"pending:{len(pairs)-len(changes)} transient:{paused}")
    print("MYBOX_INTAKE_CLOUD_SYNC=UNVERIFIED")
    print("MYBOX_INTAKE_ROBLOX_REGISTRATION=NOT_REQUESTED")



def auto_sweep(root, read=read_public, reserve=lambda _size: None, *, policy_commit=None):
    # The workflow took this SHA from the trusted main checkout, not the stage.
    # Load lazily once per sweep so legacy routes do not incur a new request.
    blocked = None

    def animal_policy():
        nonlocal blocked
        if blocked is None:
            if not isinstance(policy_commit, str) or not re.fullmatch(r"[a-f0-9]{40}", policy_commit):
                raise ValueError("MYBOX_INTAKE_ANIMAL_POLICY_UNAVAILABLE")
            policy_url = f"https://raw.githubusercontent.com/{REPOSITORY}/{policy_commit}/company-learning/platform-release-roadmap.json"
            policy = read(policy_url, 4 * 1024**2, "application/octet-stream")
            try:
                blocked = hold_safety(policy)
            except (AttributeError, TypeError, ValueError, RecursionError):
                raise ValueError("MYBOX_INTAKE_ANIMAL_POLICY_UNAVAILABLE") from None
        return blocked

    verified_path(root, want_directory=True)
    state_path = root / ".mybox-intake-auto-v1.json"
    info = verified_path(state_path, allow_missing=True)
    previous = {}
    if info is not None:
        if info.st_size > AUTO_INDEX_LIMIT:
            raise ValueError("MYBOX_INTAKE_AUTO_CURSOR_SIZE")
        previous = json_object(state_path.read_bytes())
        if (previous.get("version") != 1 or not isinstance(previous.get("after"), str)
                or not isinstance(previous.get("done"), dict)
                or not isinstance(previous.get("declined", {}), dict)):
            raise ValueError("MYBOX_INTAKE_AUTO_CURSOR_INVALID")
    refs = stage_tips(read)
    after = previous.get("after", "")
    done = {b: r for b, r in previous.get("done", {}).items() if b in refs}
    ordered = sorted(refs, key=lambda b: (b <= after, b))
    declined = {branch: row for branch, row in previous.get("declined", {}).items()
                if branch in refs and isinstance(row, list) and len(row) == 2
                and row[0] == refs[branch] and isinstance(row[1], str) and row[1] in DECLINED_FORMATS}
    results, held, rejected = [], [], []
    checked = skipped = attempted = skipped_declined = 0
    for branch in ordered[:AUTO_SCAN]:
        if attempted >= AUTO_BATCH:
            break
        after = branch
        checked += 1
        commit = refs[branch]
        if branch in declined:
            skipped_declined += 1
            continue
        if completed_here(root, done.get(branch), commit):
            skipped += 1
            continue
        done.pop(branch, None)
        attempted += 1
        try:
            receipt, filename = stage_pair(root, branch, commit, read, reserve, animal_policy=animal_policy)
        except HTTPError as error:
            held.append((branch, f"MYBOX_INTAKE_SOURCE_HTTP_{error.code}"))
            if error.code in (403, 429):
                break  # Do not compound a shared unauthenticated rate limit.
        except URLError:
            held.append((branch, "MYBOX_INTAKE_SOURCE_UNAVAILABLE"))
        except (AttributeError, OSError, RecursionError, TypeError, ValueError) as error:
            reason = str(error)
            if reason in DECLINED_FORMATS:
                declined[branch] = [commit, reason]
                rejected.append((branch, commit, reason))
            else:
                held.append((branch, reason if re.fullmatch(r"MYBOX_INTAKE_[A-Z_]+", reason)
                             else f"MYBOX_INTAKE_FAILED_{type(error).__name__}"))
        else:
            done[branch] = [commit, receipt["key"].split("/", 1)[0].lower(), filename]
            results.append((receipt, filename))
    cursor = {"version": 1, "after": after, "done": done, "declined": declined}
    if "legacyHold" in previous:
        cursor["legacyHold"] = previous["legacyHold"]
    if cursor != previous:
        save_cursor(state_path, cursor)
    return results, held, checked, skipped, rejected, skipped_declined


def report(receipt, name):
    print(f"MYBOX_INTAKE_LOCAL_HASH_VERIFIED={name}")
    print("MYBOX_INTAKE_CLOUD_SYNC=UNVERIFIED")
    print("MYBOX_INTAKE_ROBLOX_REGISTRATION=NOT_REQUESTED")
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
            summary.write(
                f"### MYBOX backdrop intake only\n"
                f"- `{receipt['key']}` · `{receipt['sha256']}`\n"
                f"- Windows drive readback verified (`{name}`); cloud sync unverified.\n"
                "- Roblox registration not requested. Existing approval and main eligibility still apply.\n"
            )



# This opt-in inbox is a private MYBOX folder, not the public staging branch or
# registration-inbox. A producer copies the completed file first, sidecar last.
PRIVATE_MODE = "private-originals"
PRIVATE_QUEUE = "production-inbox"
PRIVATE_ARCHIVE = "private-originals"
PRIVATE_KINDS = (
    "Animals", "CardArt", "Icons", "Interior", "Monsters", "Naval", "People",
    "Portraits", "Terrain", "Town", "Relics", "Cargo", "Castle", "Goods",
    "Materials", "Menu", "Costumes", "Motion", "Audio", "Effects",
)
PRIVATE_EXTENSIONS = frozenset({
    "glb", "gltf", "fbx", "blend", "obj", "png", "jpg", "jpeg", "webp", "tga",
    "svg", "wav", "ogg", "mp3", "flac", "rbxm", "rbxmx", "anim", "json",
})
PRIVATE_FILE = re.compile(r"([a-z0-9][a-z0-9_-]{0,79})\.([a-z0-9]{2,5})")
PRIVATE_PROOF_SUFFIX = ".license.json"
PRIVATE_LIMIT = 64 * 1024**2
PRIVATE_ROUND_BYTES = 128 * 1024**2
PRIVATE_BATCH = 8
PRIVATE_MAX_SCANNED = 2048
PRIVATE_RESERVED = re.compile(r"(?:con|prn|aux|nul|com[0-9]|lpt[0-9])", re.I)


def private_read(path, limit):
    before = verified_path(path)
    if not 0 < before.st_size <= limit:
        raise ValueError("MYBOX_PRIVATE_SIZE")
    with path.open("rb") as stream:
        data = stream.read(limit + 1)
    after = verified_path(path)
    fingerprint = lambda info: (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns)
    if len(data) != before.st_size or fingerprint(before) != fingerprint(after):
        raise ValueError("MYBOX_PRIVATE_UNSTABLE")
    return data


def private_pair(root, kind, proof_path, blocked, reserve, budget):
    filename = proof_path.name.removesuffix(PRIVATE_PROOF_SUFFIX)
    match = PRIVATE_FILE.fullmatch(filename)
    if not match or match[2] not in PRIVATE_EXTENSIONS or PRIVATE_RESERVED.fullmatch(match[1]):
        raise ValueError("MYBOX_PRIVATE_FILENAME")
    stem, ext = match.groups()
    key = f"{kind}/{stem}"
    proof_data = private_read(proof_path, SIDECAR_LIMIT)
    proof = json_object(proof_data)
    dig = proof.get("sourceSha256")
    rights = proof.get("license")
    if (proof.get("targetAssetKey") != key or proof.get("intakeMode") != "PRIVATE_ARCHIVE_ONLY"
            or not isinstance(dig, str) or not re.fullmatch(HEX64, dig)
            or not isinstance(proof.get("author"), str) or not proof["author"].strip()
            or rights not in ("PROJECT_ORIGINAL_ART", "CC0-1.0")
            or type(proof.get("derived")) is not bool
            or (proof["derived"] and not proof.get("originalFiles"))):
        raise ValueError("MYBOX_PRIVATE_PROVENANCE")
    proof_sha = sha256(proof_data)
    if not hold_does_not_match_block((key, filename, dig, proof_sha, proof), blocked):
        raise ValueError("MYBOX_PRIVATE_MODERATION_EXCLUDED")
    source = proof_path.with_name(filename)
    model_now = verified_path(source)
    if not 0 < model_now.st_size <= PRIVATE_LIMIT:
        raise ValueError("MYBOX_PRIVATE_SIZE")
    receipt = {
        "schema": 1, "key": key, "sha256": dig, "licenseSha256": proof_sha,
        "bytes": model_now.st_size, "localArchive": "VERIFIED", "cloudSync": "UNVERIFIED",
        "registration": "NOT_REQUESTED", "published": False,
    }
    receipt_data = (json.dumps(receipt, sort_keys=True, indent=2) + "\n").encode()
    base = root / PRIVATE_ARCHIVE
    folder = base / kind
    for path in (base, folder):
        path.mkdir(exist_ok=True)
        verified_path(path, want_directory=True)
    destination = folder / f"{stem}-{dig[:12]}.{ext}"
    evidence = folder / f"{destination.name}.license-{proof_sha[:12]}.json"
    receipt_path = folder / f"{destination.name}.intake-{sha256(receipt_data)[:12]}.json"
    if (existing(receipt_path, receipt_data) and verified_path(destination, allow_missing=True)
            and verified_path(evidence, allow_missing=True)):
        return "already", 0
    needed = model_now.st_size + len(proof_data) + len(receipt_data)
    if needed > budget:
        return "deferred", 0
    model = private_read(source, PRIVATE_LIMIT)
    if sha256(model) != dig or private_read(proof_path, SIDECAR_LIMIT) != proof_data:
        raise ValueError("MYBOX_PRIVATE_HASH")
    # Common directly importable media get the existing structural check. Other
    # allowlisted authoring formats are opaque archival bytes, never executed.
    if ext in {"glb", "png", "jpg", "jpeg"} and not hold_media(model, ext):
        raise ValueError("MYBOX_PRIVATE_FORMAT")
    reserve(needed)
    for path, data in ((destination, model), (evidence, proof_data), (receipt_path, receipt_data)):
        existing(path, data)  # detect collisions before any write
    for path, data in ((evidence, proof_data), (destination, model)):
        save_no_replace(path, data)
        if not existing(path, data):
            raise ValueError("MYBOX_PRIVATE_READBACK")
    save_no_replace(receipt_path, receipt_data)
    return "saved", needed


def private_sweep(root, blocked, reserve=lambda _size: None):
    totals = dict(saved=0, already=0, held=0, waiting=0, deferred=0)
    queue = root / PRIVATE_QUEUE
    if not verified_path(queue, want_directory=True, allow_missing=True):
        return totals
    # Enumerate only direct evidence files in the opt-in per-kind folders.
    # Walk oldest upload first; prior receipts do not consume the copy quota.
    pending = []
    for kind in PRIVATE_KINDS:
        folder = queue / kind
        if not verified_path(folder, want_directory=True, allow_missing=True):
            continue
        with os.scandir(folder) as files:
            for i, entry in enumerate(files):
                if i == PRIVATE_MAX_SCANNED:
                    totals["deferred"] += 1
                    break
                if entry.name.endswith(PRIVATE_PROOF_SUFFIX) and entry.is_file(follow_symlinks=False):
                    pending.append((entry.stat(follow_symlinks=False).st_mtime_ns, kind, Path(entry.path)))
    budget = PRIVATE_ROUND_BYTES
    deadline = time.monotonic() + 60
    for _stamp, kind, proof in sorted(pending):
        if totals["saved"] >= PRIVATE_BATCH or time.monotonic() >= deadline:
            totals["deferred"] += 1
            break
        try:
            status, used = private_pair(root, kind, proof, blocked, reserve, budget)
            budget -= used
            totals[status] += 1
        except FileNotFoundError:
            totals["waiting"] += 1
        except (ValueError, TypeError, KeyError, AttributeError, OSError, RecursionError):
            totals["held"] += 1
    return totals


def archive_private_from_trusted_checkout(root, reserve):
    policy_path = Path(__file__).resolve().parents[2] / "company-learning" / "platform-release-roadmap.json"
    blocked = hold_safety(private_read(policy_path, 4 * 1024**2))
    results = private_sweep(root, blocked, reserve)
    # Public Actions logs disclose no filenames, keys, hashes, or raw errors.
    print("MYBOX_PRIVATE_ARCHIVE=" + " ".join(f"{key}:{value}" for key, value in results.items()))
    print("MYBOX_PRIVATE_ROBLOX=NOT_REQUESTED")
    return results


def main():
    event = os.environ.get("GITHUB_EVENT_NAME")
    automatic = event == "schedule" and os.environ.get("MYBOX_INTAKE_AUTOMATIC") == "1"
    manual = (event == "workflow_dispatch" and os.environ.get("GITHUB_ACTOR") == OWNER
              and os.environ.get("GITHUB_TRIGGERING_ACTOR") == OWNER)
    if (os.name != "nt" or os.environ.get("GITHUB_REPOSITORY") != REPOSITORY
            or os.environ.get("GITHUB_REF") != "refs/heads/main" or not (manual or automatic)):
        raise ValueError("MYBOX_INTAKE_UNAUTHORIZED_CONTEXT")
    drive = Path("N:/")
    root = drive / "\uac1c\uc778" / "Jaewoon3D" / "mare-essentia"
    for directory in (*reversed(root.parents), root):
        verified_path(directory, want_directory=True)

    def reserve(needed):
        if shutil.disk_usage(drive).free < 2 * GIB + needed or shutil.disk_usage("C:/").free < GIB + needed:
            raise ValueError("MYBOX_INTAKE_SPACE_LOW")

    if manual:
        raw = os.environ.get("MYBOX_INTAKE_REQUEST", "")
        if raw and len(raw) <= 8192 and json_object(raw) == {"mode": PRIVATE_MODE}:
            archive_private_from_trusted_checkout(root, reserve)
            return
        if raw and len(raw) <= 8192 and json_object(raw).get("mode") == HOLD_MODE:
            receipts, held, unattempted, reused = archive_hold_batch(root, raw, reserve=reserve)
            for name in receipts:
                print(f"MYBOX_INTAKE_LOCAL_HASH_VERIFIED={name}")
            for reason in held:
                print(f"MYBOX_HOLD_ITEM_HELD={reason}")
            print(f"MYBOX_HOLD_RESULT=readback:{len(receipts)} reused:{reused} held:{len(held)} unattempted:{unattempted}")
            print("MYBOX_INTAKE_CLOUD_SYNC=UNVERIFIED")
            print("MYBOX_INTAKE_ROBLOX_REGISTRATION=NOT_REQUESTED")
            if held or unattempted:
                raise ValueError("MYBOX_HOLD_BATCH_INCOMPLETE")
        else:
            report(*archive(root, raw, reserve=reserve))
        return
    try:
        archive_private_from_trusted_checkout(root, reserve)
    except (ValueError, TypeError, AttributeError, OSError):
        print("MYBOX_PRIVATE_ARCHIVE_UNAVAILABLE")
    normal_started = time.monotonic()
    results, held, checked, skipped, rejected, skipped_declined = auto_sweep(
        root, reserve=reserve, policy_commit=os.environ.get("GITHUB_SHA")
    )
    for receipt, name in results:
        report(receipt, name)
    for branch, reason in held:
        print(f"MYBOX_INTAKE_AUTO_HELD={branch} {reason}")
    for branch, commit, reason in rejected:
        print(f"MYBOX_INTAKE_AUTO_DECLINED={branch} {commit} {reason}")
    print(f"MYBOX_INTAKE_AUTO_SWEEP=checked:{checked} verified:{len(results)} "
          f"already_verified:{skipped} held:{len(held)} "
          f"declined:{len(rejected)} already_declined:{skipped_declined}")
    if not results and not held and not rejected and time.monotonic() - normal_started <= 90:
        try:
            legacy_hold_sweep(root, os.environ.get("GITHUB_SHA", ""), reserve=reserve)
        except (ValueError, HTTPError, URLError, OSError, KeyError, TypeError, AttributeError, RecursionError):
            print("MYBOX_HOLD_AUTO_DEFERRED")


if __name__ == "__main__":
    try:
        main()
    except HTTPError as error:
        raise SystemExit(f"MYBOX_INTAKE_SOURCE_HTTP_{error.code}") from None
    except URLError:
        raise SystemExit("MYBOX_INTAKE_SOURCE_UNAVAILABLE") from None
    except (ValueError, TypeError, AttributeError, OSError) as error:
        signature = str(error)
        # Source-controlled text and local filenames do not belong in public log errors.
        raise SystemExit(signature if re.fullmatch(r"MYBOX_INTAKE_[A-Z_]+", signature)
                         else f"MYBOX_INTAKE_FAILED_{type(error).__name__}") from None

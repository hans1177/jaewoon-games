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


def intake_request(raw):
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
    match = SOURCE_PATH.fullmatch(request["path"])
    if not match:
        raise ValueError("MYBOX_INTAKE_SOURCE_PATH")
    kind = "Terrain" if match[1] else "Naval"
    return request, kind, match[1] or match[2]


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


def collect(request, key, read=read_public, *, check_node_hierarchy=False):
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


def archive(root, raw, read=read_public, reserve=lambda _size: None, *, check_node_hierarchy=False):
    request, kind, stem = intake_request(raw)
    key = f"{kind}/{stem}"
    model, proof = collect(request, key, read, check_node_hierarchy=check_node_hierarchy)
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


def stage_pair(root, branch, commit, read, reserve):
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
    paths = [path for path in entries if SOURCE_PATH.fullmatch(path)]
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
    return archive(root, raw, read=read_pinned, reserve=reserve, check_node_hierarchy=True)


def completed_here(root, marker, commit):
    if (not isinstance(marker, list) or len(marker) != 3 or marker[0] != commit
            or marker[1] not in ("terrain", "naval") or not isinstance(marker[2], str)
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
        match = SOURCE_PATH.fullmatch(str(rec.get("sourcePath", "")))
        if not match:
            return False
        kind, stem = ("Terrain", match[1]) if match[1] else ("Naval", match[2])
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


def auto_sweep(root, read=read_public, reserve=lambda _size: None):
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
            receipt, filename = stage_pair(root, branch, commit, read, reserve)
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
    results, held, checked, skipped, rejected, skipped_declined = auto_sweep(root, reserve=reserve)
    for receipt, name in results:
        report(receipt, name)
    for branch, reason in held:
        print(f"MYBOX_INTAKE_AUTO_HELD={branch} {reason}")
    for branch, commit, reason in rejected:
        print(f"MYBOX_INTAKE_AUTO_DECLINED={branch} {commit} {reason}")
    print(f"MYBOX_INTAKE_AUTO_SWEEP=checked:{checked} verified:{len(results)} "
          f"already_verified:{skipped} held:{len(held)} "
          f"declined:{len(rejected)} already_declined:{skipped_declined}")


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

#!/usr/bin/env python3
"""Archive one already-public Mare backdrop on the existing Windows MYBOX drive.

The dispatch is an owner's explicit intake request, not approval to publish or
register. Only trusted main runs this script; the source branch contributes bytes.
"""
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


def collect(request, key, read=read_public):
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
    scene = json_object(model[20:20 + json_len])
    if scene.get("asset", {}).get("version") != "2.0" or any(
        "uri" in item for field in ("buffers", "images") for item in scene.get(field, [])
    ):
        raise ValueError("MYBOX_INTAKE_GLB_NOT_SELF_CONTAINED")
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


def archive(root, raw, read=read_public, reserve=lambda _size: None):
    request, kind, stem = intake_request(raw)
    key = f"{kind}/{stem}"
    model, proof = collect(request, key, read)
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


def main():
    if (os.name != "nt" or os.environ.get("GITHUB_REPOSITORY") != REPOSITORY
            or os.environ.get("GITHUB_REF") != "refs/heads/main"
            or os.environ.get("GITHUB_EVENT_NAME") != "workflow_dispatch"
            or os.environ.get("GITHUB_ACTOR") != OWNER
            or os.environ.get("GITHUB_TRIGGERING_ACTOR") != OWNER):
        raise ValueError("MYBOX_INTAKE_UNAUTHORIZED_CONTEXT")
    drive = Path("N:/")
    root = drive / "\uac1c\uc778" / "Jaewoon3D" / "mare-essentia"
    for directory in (*reversed(root.parents), root):
        verified_path(directory, want_directory=True)

    def reserve(needed):
        if shutil.disk_usage(drive).free < 2 * GIB + needed or shutil.disk_usage("C:/").free < GIB + needed:
            raise ValueError("MYBOX_INTAKE_SPACE_LOW")

    receipt, name = archive(root, os.environ.get("MYBOX_INTAKE_REQUEST", ""), reserve=reserve)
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

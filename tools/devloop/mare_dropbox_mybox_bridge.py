#!/usr/bin/env python3
"""Archive exact registered Dropbox originals on the existing Vibe MYBOX host.

Read-only Dropbox API; no delete or move API, no uploads, no registration.
The local receipts are evidence for the existing owner deletion review only.
"""
from collections import Counter
import json
import os
from pathlib import Path
import re
import shutil
import sys
import subprocess
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dropbox_inbox import Dropbox, IMAGE_KINDS, MODEL_KINDS, dropbox_hash
from mybox_backdrop_intake import existing, save_no_replace, sha256, verified_path

INBOX = "/Vibe2Transfer/inbox"
DONE = INBOX + "/_done"
MARE = Path("roblox-games/mare-essentia")
KIND = {name.lower(): name for name in IMAGE_KINDS | MODEL_KINDS}
NAME = re.compile(r"([a-z0-9][a-z0-9_-]{1,60})\.(png|jpg|jpeg|glb)")
ID = re.compile(r"id:[A-Za-z0-9_-]{8,150}")
REV = re.compile(r"[a-f0-9]{8,64}")
HASH = re.compile(r"[a-f0-9]{64}")
ASSET_ID = re.compile(r"[1-9][0-9]{0,15}")
MIB = 1024**2


def fingerprint(row):
    parts = tuple(row.get(k, "") for k in ("id", "rev", "content_hash", "size"))
    if (row.get(".tag") != "file" or not all(isinstance(x, str) and rule.fullmatch(x)
            for x, rule in zip(parts[:3], (ID, REV, HASH)))
            or type(parts[3]) is not int or not 0 < parts[3] <= 25 * MIB):
        raise ValueError("invalid file identity")
    return parts


def candidate(meta, inbox, registry):
    p = meta.get("path_lower", "")
    if not isinstance(p, str):
        return None
    for prefix in (DONE.lower() + "/", INBOX.lower() + "/"):
        if p.startswith(prefix):
            parts = p[len(prefix):].split("/")
            if len(parts) == 2 and parts[0] in KIND:
                break
    else:
        return None
    kind, filename = KIND[parts[0]], parts[1]
    match = NAME.fullmatch(filename)
    if not match or (match[2] == "glb" and kind not in MODEL_KINDS) or (match[2] != "glb" and kind not in IMAGE_KINDS):
        return None
    proof = inbox.get(f"{INBOX}/{kind}/{filename}", {})
    asset = registry.get(f"{kind}/{match[1]}", {})
    digest = proof.get("sha256", "")
    if (proof.get("status") not in {"accepted", "already_approved"}
            or not isinstance(digest, str) or not HASH.fullmatch(digest)
            or proof.get("content_hash") != meta.get("content_hash")
            or asset.get("sourceSha256") != digest
            or asset.get("usePermissionGranted") is not True
            or not ASSET_ID.fullmatch(str(asset.get("assetId", "")))):
        return None
    return kind, filename, digest, str(asset["assetId"])


def folder(parent, name):
    child = parent / name
    child.mkdir(exist_ok=True)
    verified_path(child, want_directory=True)
    return child


def receipt_path(dest, file_id, rev):
    return dest / (sha256((file_id + ":" + rev).encode()) + ".receipt.json")


def receipt_matches(dest, row, info):
    kind, filename, registered_sha, asset_id = info
    file_id, rev, dbhash, size = fingerprint(row)
    receipt = receipt_path(dest, file_id, rev)
    if verified_path(receipt, allow_missing=True) is None:
        return False
    if receipt.stat().st_size > 8192:
        raise ValueError("receipt size")
    prior = json.loads(receipt.read_bytes())
    digest = prior.get("sha256", "")
    if (not isinstance(digest, str) or not HASH.fullmatch(digest)
            or prior.get("registeredSourceSha256", digest) != registered_sha
            or prior.get("bytes") != size or prior.get("assetId") != asset_id
            or prior.get("dropboxContentHash") != dbhash):
        raise ValueError("receipt conflict")
    expected_name = digest[:16] + "-" + filename
    if prior.get("myboxFile") != expected_name:
        raise ValueError("receipt destination mismatch")
    path = dest / expected_name
    info = verified_path(path, allow_missing=True)
    return bool(info and info.st_size == size and sha256(path.read_bytes()) == digest)


def archive_one(db, target, row, info, source_commit):
    kind, filename, registered_sha, asset_id = info
    ident = fingerprint(row)
    file_id, rev, dbhash, size = ident
    before = db.rpc("files/get_metadata", {"path": file_id})
    if fingerprint(before) != ident or before.get("path_lower") != row.get("path_lower"):
        raise ValueError("Dropbox revision changed")
    dest = folder(target, kind)
    if receipt_matches(dest, row, info):
        return "already"
    raw = db.download(file_id, size)
    if len(raw) != size or dropbox_hash(raw) != dbhash:
        raise ValueError("Dropbox original identity mismatch")
    # A Dropbox PNG can be converted to a different JPG for Roblox. The intake
    # revision's Dropbox content hash pins the original; local SHA pins readback.
    original_sha = sha256(raw)
    path = dest / (original_sha[:16] + "-" + filename)
    state = "already" if existing(path, raw) else "copied"
    if state == "copied":
        save_no_replace(path, raw)
    if not existing(path, raw):
        raise ValueError("missing readback")
    after = db.rpc("files/get_metadata", {"path": file_id})
    if fingerprint(after) != ident or after.get("path_lower") != row.get("path_lower"):
        raise ValueError("Dropbox revision changed during copy")
    content = {
        "schema": "mare-dropbox-mybox-receipt/v1", "sourceCommit": source_commit,
        "dropboxPath": after.get("path_display"), "dropboxFileId": file_id, "revision": rev,
        "dropboxContentHash": dbhash, "sha256": original_sha,
        "registeredSourceSha256": registered_sha, "bytes": size, "assetId": asset_id,
        "myboxFile": path.name, "readback": "VERIFIED", "dropboxDeletion": "NOT_REQUESTED",
        "cloudSync": "UNVERIFIED",
    }
    receipt = receipt_path(dest, file_id, rev)
    save_no_replace(receipt, (json.dumps(content, sort_keys=True) + "\n").encode())
    return state


def main():
    if os.name != "nt" or os.environ.get("GITHUB_ACTIONS") == "true":
        raise ValueError("local Windows only")
    checkout = Path(__file__).resolve().parents[2]
    def git(*args):
        return subprocess.run(["git", "-C", str(checkout), *args], capture_output=True,
                              text=True, check=True, timeout=15).stdout.strip()
    origin = git("remote", "get-url", "origin")
    if not re.fullmatch(r"(?:https://github\.com/|git@github\.com:)hans1177/jaewoon-games(?:\.git)?", origin):
        raise ValueError("wrong repository")
    source_commit = git("rev-parse", "HEAD")
    if (git("branch", "--show-current") != "main"
            or source_commit != git("rev-parse", "refs/remotes/origin/main")
            or git("status", "--porcelain", "--untracked-files=no", "--", "tools/devloop",
                   "tools/vibe2-continuous-runner.mjs", "roblox-games/mare-essentia/assets-registered.json",
                   "roblox-games/mare-essentia/assets/dropbox-imported.json")):
        raise ValueError("clean canonical main required")
    drive = Path("N:/")
    root = drive / "개인" / "Jaewoon3D" / "mare-essentia"
    for part in (*reversed(root.parents), root):
        verified_path(part, want_directory=True)
    if shutil.disk_usage(drive).free < 2 * 1024 * MIB + 96 * MIB:
        raise ValueError("N drive space low")
    ledger = json.loads((checkout / MARE / "assets/dropbox-imported.json").read_bytes())["files"]
    registry = json.loads((checkout / MARE / "assets-registered.json").read_bytes())
    if str(registry["universeId"]) != "10792746752":
        raise ValueError("wrong universe")
    db = Dropbox()
    results = Counter()
    target = folder(folder(root, "cleanup-review-private"), "dropbox-registered")
    stop = time.monotonic() + 240
    rows = sorted(db.list(), key=lambda x: (not x.get("path_lower", "").startswith(DONE.lower() + "/"),
                                          x.get("server_modified", ""), x.get("path_lower", "")))
    for row in rows:
        data = candidate(row, ledger, registry["assets"])
        if data is None:
            continue
        try:
            _, _, _, size = fingerprint(row)
            if time.monotonic() >= stop or results["attempted"] >= 16 or results["bytes"] + size > 96 * MIB:
                results["deferred"] += 1
                continue
            # Existing receipts do not consume the transfer budget. Recheck their
            # specific Dropbox revision and N bytes in the private deletion review.
            sub = target / data[0]
            verified_path(sub, want_directory=True, allow_missing=True)
            if sub.is_dir() and receipt_matches(sub, row, data):
                results["recorded"] += 1
                continue
            results["attempted"] += 1
            results["bytes"] += size
            results[archive_one(db, target, row, data, source_commit)] += 1
        except (ValueError, OSError, RuntimeError):
            results["held"] += 1
    print("MARE_DROPBOX_MYBOX_BRIDGE " + json.dumps(dict(results), sort_keys=True) + " deleted:0")


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--watch"]):
        raise SystemExit("Use --watch or no arguments")
    watch = sys.argv[1:] == ["--watch"]
    while True:
        try:
            main()
        except (ValueError, OSError, RuntimeError, KeyError, TypeError, SystemExit, subprocess.SubprocessError):
            print("MARE_DROPBOX_MYBOX_BRIDGE_UNAVAILABLE deleted:0", flush=True)
            if not watch:
                raise SystemExit(1) from None
        if not watch:
            break
        time.sleep(300)

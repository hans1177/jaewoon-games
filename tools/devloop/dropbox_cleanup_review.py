#!/usr/bin/env python3
"""Build a private, read-only Dropbox removal REVIEW on the existing MYBOX machine.

Run from a trusted current main checkout; no Dropbox/Roblox API or write scopes.
Input: already verified read-only evidence, supplied privately by the owner/runners.
A report item is never a deletion approval. This module provides no delete action.
"""
import argparse
from collections import Counter, deque
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

from mybox_n_origin_inventory import MARE, PIN, PROOF_LIMIT, SHA, digest, regular, safe_bytes, strict_object
from mybox_backdrop_intake import PRIVATE_ARCHIVE, PRIVATE_KINDS

INBOX = "/Vibe2Transfer/inbox"
PRIVATE_REVIEW = "cleanup-review-private"
INPUT = "dropbox-cleanup-evidence.json"
OUTPUT = "_mare-dropbox-cleanup-review.json"
FORMAT = "mare-dropbox-cleanup-review/v1"
UNIVERSE = "10792746752"
FILE = re.compile(r"([a-z0-9][a-z0-9_-]{1,60})\.(glb|png|jpg|jpeg)")
FILE_ID = re.compile(r"id:[A-Za-z0-9_-]{8,150}")
REV = re.compile(r"[a-f0-9]{8,64}")
ASSET_ID = re.compile(r"[1-9][0-9]{0,15}")
CODE_PATH = re.compile(r"src/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_.-]+\.luau")
BLOCK = 4 * 1024**2
FILE_LIMIT = 25 * 1024**2
REVIEW_LIMIT = 32
REVIEW_BUDGET = 128 * 1024**2
FRESH = timedelta(minutes=15)


class Hold(ValueError):
    pass


def require(ok, reason):
    if not ok:
        raise Hold(reason)


def fresh_time(raw, now):
    try:
        observed = datetime.fromisoformat(raw.replace("Z", "+00:00"))
        require(timedelta(seconds=-30) <= now - observed <= FRESH, "STALE_METADATA")
        return observed
    except (TypeError, AttributeError, ValueError) as exc:
        if isinstance(exc, Hold):
            raise
        raise Hold("STALE_METADATA") from None


def exact_meta(row):
    require(isinstance(row, dict) and row.get(".tag") == "file", "NOT_EXACT_FILE")
    file_id, rev, content = (row.get(k) for k in ("id", "rev", "content_hash"))
    require(all(isinstance(v, str) and r.fullmatch(v)
                for r, v in ((FILE_ID, file_id), (REV, rev), (SHA, content))), "MISSING_EXACT_DROPBOX_REVISION")
    size = row.get("size")
    require(type(size) is int and 0 < size <= FILE_LIMIT, "SOURCE_SIZE")
    return file_id, rev, content, size


def content_hash(raw):
    # The existing Dropbox importer hashes a concatenation of 4 MiB block digests.
    chain = hashlib.sha256()
    for start in range(0, len(raw), BLOCK):
        chain.update(hashlib.sha256(raw[start:start + BLOCK]).digest())
    return chain.hexdigest()


_LUA_TOKEN = re.compile(
    rb"""--\[(=*)\[.*?\]\1\]|--[^\r\n]*|\[(=*)\[.*?\]\2\]|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`(?:\\.|[^\x60\\])*`|[A-Za-z_]\w*|==|[^\s]""",
    re.S,
)


def direct_consumer(source, key):
    """Check an exact AssetIds read outside comments and string literals."""
    x = key.encode()
    wanted = (b"AssetIds", b"[")
    name = (b'"' + x + b'"', b"'" + x + b"'")
    recent = deque(maxlen=5)

    def matches(tokens):
        return tuple(tokens[:2]) == wanted and tokens[2] in name and tokens[3] == b"]"

    for item in _LUA_TOKEN.finditer(source):
        token = item.group()
        if token.startswith(b"--"):
            continue
        recent.append(token)
        if len(recent) == 5:
            a = list(recent)
            if matches(a) and a[4] != b"=":
                return True
    return len(recent) >= 4 and matches(list(recent)[-4:])


class Catalog:
    """Only the trusted local origin/main tip, never a staging branch or remote action."""

    def __init__(self, root):
        self.root = root
        self.pin = self.git("rev-parse", "--verify", "refs/remotes/origin/main^{commit}").decode().strip()
        require(PIN.fullmatch(self.pin), "CANONICAL_REVISION_UNAVAILABLE")
        self.ledger = strict_object(self.blob(MARE + "/assets/dropbox-imported.json", 8 * 1024**2))["files"]
        registry = strict_object(self.blob(MARE + "/assets-registered.json", 8 * 1024**2))
        require(str(registry.get("universeId")) == UNIVERSE, "WRONG_UNIVERSE")
        self.registered = registry["assets"]
        self.wanted = strict_object(self.blob(MARE + "/assets-wanted.json", 2 * 1024**2))["wanted"]
        self.ids = self.blob(MARE + "/src/ReplicatedStorage/Shared/AssetIds.luau", 4 * 1024**2).splitlines()

    def git(self, *args):
        return subprocess.run(["git", "-C", str(self.root), *args], check=True, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, timeout=12).stdout

    def blob(self, path, limit):
        oid = f"{self.pin}:{path}"
        size = int(self.git("cat-file", "-s", oid))
        require(0 < size <= limit, "CANONICAL_SIZE")
        raw = self.git("cat-file", "blob", oid)
        require(len(raw) == size, "CANONICAL_SIZE")
        return raw

    def has(self, path):
        return subprocess.run(["git", "-C", str(self.root), "cat-file", "-e", f"{self.pin}:{path}"],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=12).returncode == 0

    def confirm(self, key, filename, origin, content, sha, consumer, github_size=None):
        kind, _stem = key.split("/")
        record = self.ledger.get(origin, {})
        accepted_states = ("accepted", "already_approved") if github_size is not None else ("accepted",)
        require(record.get("status") in accepted_states
                and tuple(record.get(x) for x in ("kind", "file", "content_hash", "sha256"))
                == (kind, filename, content, sha), "NOT_EXACT_ACCEPTED_INTAKE")
        require(not any(self.has(f"{MARE}/assets/inbox/{kind}/{_stem}.{ext}")
                        for ext in ("glb", "png", "jpg", "jpeg"))
                and not any(isinstance(w, dict) and w.get("kind") == kind
                            and w.get("id") in (_stem, key, filename) for w in self.wanted), "INTAKE_STILL_ACTIVE")
        item = self.registered.get(key, {})
        asset_id = str(item.get("assetId") or "")
        source = f"{MARE}/assets/{kind.lower()}/{filename}"
        file_type = "Model" if filename.endswith(".glb") else "Image"
        require(ASSET_ID.fullmatch(asset_id) and int(asset_id) <= 9007199254740991
                and item.get("usePermissionGranted") is True
                and (item.get("source"), item.get("sourceSha256"), item.get("assetType")) == (source, sha, file_type),
                "ROBLOX_EXACT_ID_USE_PERMISSION_UNPROVEN")
        source_bytes = self.blob(source, FILE_LIMIT)
        require(digest(source_bytes) == sha, "CANONICAL_SOURCE_BYTES_UNPROVEN")
        if github_size is not None:
            require(len(source_bytes) == github_size and content_hash(source_bytes) == content,
                    "CANONICAL_EXACT_DROPBOX_BYTES_UNPROVEN")
        require(('\t["%s"] = %s,' % (key, asset_id)).encode() in self.ids, "GAME_ID_MAP_UNPROVEN")
        require(isinstance(consumer, str) and CODE_PATH.fullmatch(consumer)
                and consumer != "src/ReplicatedStorage/Shared/AssetIds.luau", "GAME_CONSUMER_UNPROVEN")
        require(direct_consumer(self.blob(f"{MARE}/{consumer}", 2 * 1024**2), key), "GAME_CONSUMER_UNPROVEN")
        return asset_id


def check_archive(root, key, filename, sha, proof_sha, size, dropbox_digest):
    """Use the real private archive path/naming and reread all three local files."""
    kind, stem = key.split("/")
    require(isinstance(proof_sha, str) and SHA.fullmatch(proof_sha), "ARCHIVE_PROOF_MISSING")
    archive_root = root / PRIVATE_ARCHIVE
    folder = archive_root / kind
    regular(archive_root, directory=True)
    regular(folder, directory=True)
    model = folder / f"{stem}-{sha[:12]}{Path(filename).suffix}"
    proof = folder / f"{model.name}.license-{proof_sha[:12]}.json"
    last = {
        "schema": 1, "key": key, "sha256": sha, "licenseSha256": proof_sha, "bytes": size,
        "localArchive": "VERIFIED", "cloudSync": "UNVERIFIED", "registration": "NOT_REQUESTED", "published": False,
    }
    encoded = (json.dumps(last, sort_keys=True, indent=2) + "\n").encode()
    receipt = folder / f"{model.name}.intake-{digest(encoded)[:12]}.json"
    require(safe_bytes(receipt, PROOF_LIMIT) == encoded, "ARCHIVE_RECEIPT_UNPROVEN")
    proof_bytes = safe_bytes(proof, PROOF_LIMIT)
    proof_row = strict_object(proof_bytes)
    require(digest(proof_bytes) == proof_sha and proof_row.get("sourceSha256") == sha
            and proof_row.get("targetAssetKey") == key and proof_row.get("intakeMode") == "PRIVATE_ARCHIVE_ONLY",
            "ARCHIVE_PROVENANCE_UNPROVEN")
    original = safe_bytes(model, FILE_LIMIT)
    require(len(original) == size and digest(original) == sha and content_hash(original) == dropbox_digest,
            "ARCHIVE_EXACT_DROPBOX_BYTES_UNPROVEN")
    return str(model)


def review(root, evidence, catalog, now):
    require(evidence.get("schema") == FORMAT and evidence.get("sourceRevision") == catalog.pin, "EVIDENCE_REVISION")
    capture = fresh_time(evidence.get("capturedAt"), now)
    rows = evidence.get("files")
    require(isinstance(rows, list) and len(rows) <= REVIEW_LIMIT, "EVIDENCE_BATCH")
    ids = Counter(r["current"].get("id") for r in rows if isinstance(r, dict)
                  and isinstance(r.get("current"), dict) and isinstance(r["current"].get("id"), str))
    paths = Counter(r["current"].get("path_lower") for r in rows if isinstance(r, dict)
                    and isinstance(r.get("current"), dict) and isinstance(r["current"].get("path_lower"), str))
    ready, held = [], []
    remaining = REVIEW_BUDGET
    for i, r in enumerate(rows, 1):
        try:
            require(isinstance(r, dict), "MISSING_EVIDENCE")
            original, current = r.get("intake"), r.get("current")
            current_meta = exact_meta(current)
            github_only = r.get("backup") == "GITHUB_MAIN"
            if not github_only or original is not None:
                require(exact_meta(original) == current_meta, "DROPBOX_REVISION_OR_CONTENT_CHANGED")
            file_id, rev, content, size = current_meta
            # Legacy ledger has no Dropbox revision; the GitHub route binds the
            # current exact content hash to the accepted ledger and canonical bytes.
            origin = current.get("path_display") if github_only else original.get("path_display")
            found = re.fullmatch(re.escape(INBOX) + r"/([A-Za-z]+)/([^/]+)", origin or "")
            require(found and found[1] in PRIVATE_KINDS and FILE.fullmatch(found[2]), "NOT_ARCHIVED_SCOPE")
            kind, filename = found.groups()
            key = f"{kind}/{Path(filename).stem}"
            archived = origin if github_only else f"{INBOX}/_done/{kind}/{filename}"
            require(current.get("path_display") == archived and current.get("path_lower") == archived.lower()
                    and (original is None or original.get("path_lower") == origin.lower()), "NOT_ARCHIVED_SCOPE")
            require(not github_only or kind != "Motion", "MOTION_SOURCE_PRESERVED")
            require(ids[file_id] == paths[archived.lower()] == 1, "DUPLICATE_REVIEW_EVIDENCE")
            sharing = r.get("sharing")
            require(isinstance(sharing, dict) and sharing.get("fileId") == file_id
                    and sharing.get("observedAt") == evidence["capturedAt"], "SHARED_OR_UNKNOWN")
            private = sharing.get("state") == "PRIVATE_NO_SHARED_LINKS" and not current.get("sharing_info")
            parent = (current.get("sharing_info") or {}).get("parent_shared_folder_id")
            transfer = (github_only and sharing.get("state") == "OWNER_TRANSFER_NO_DIRECT_SHARES"
                        and isinstance(parent, str) and bool(parent)
                        and sharing.get("parentSharedFolderId") == parent
                        and sharing.get("ownerAuthorized") is True
                        and sharing.get("directShares") == [] and sharing.get("otherConsumers") == [])
            require(private or transfer, "SHARED_OR_UNKNOWN")
            queue = r.get("queue")
            require(isinstance(queue, dict) and queue.get("sourceRevision") == catalog.pin
                    and queue.get("observedAt") == evidence["capturedAt"]
                    and queue.get("assetKey") == key and queue.get("state") == "CLEAR", "QUEUE_ACTIVE_OR_UNVERIFIED")
            sha = r.get("sourceSha256")
            require(isinstance(sha, str) and SHA.fullmatch(sha), "SOURCE_SHA_MISSING")
            require(2 * size <= remaining, "REVIEW_BYTE_BUDGET")
            remaining -= 2 * size
            if github_only:
                asset_id = catalog.confirm(key, filename, origin, content, sha, r.get("gameConsumer"),
                                           github_size=size)
                dest = f"{catalog.pin}:{MARE}/assets/{kind.lower()}/{filename}"
                reason = "EXACT_DROPBOX_CONTENT_ROBLOX_GAME_SOURCE_AND_GITHUB_MAIN"
            else:
                asset_id = catalog.confirm(key, filename, origin, content, sha, r.get("gameConsumer"))
                dest = check_archive(root, key, filename, sha, r.get("archiveLicenseSha256"), size, content)
                reason = "EXACT_DROPBOX_REVISION_ROBLOX_GAME_SOURCE_AND_N_READBACK"
            ready.append({"dropboxPath": archived, "type": "file", "fileId": file_id, "rev": rev,
                          "contentHash": content, "modifiedAt": current.get("server_modified")
                          if isinstance(current.get("server_modified"), str) else None,
                          "sharing": sharing["state"], "archivedCopy": dest, "sourceSha256": sha,
                          "assetKey": key, "assetId": asset_id,
                          "reason": reason,
                          "approvalRequired": True})
        except Hold as exc:
            held.append({"row": i, "reason": str(exc)})
        except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError):
            held.append({"row": i, "reason": "EVIDENCE_READ_OR_PROOF_UNVERIFIED"})
    return {"schema": FORMAT, "canDelete": False, "expiresAt": (capture + FRESH).isoformat(),
            "sourceRevision": catalog.pin, "ownerReview": ready, "held": held}


def save_private(folder, report):
    destination = folder / OUTPUT
    if os.path.lexists(destination):
        regular(destination)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=folder, delete=False) as out:
        temp = Path(out.name)
        try:
            json.dump(report, out, ensure_ascii=False, indent=2)
            out.write("\n")
            out.flush()
            os.fsync(out.fileno())
        except BaseException:
            out.close()
            temp.unlink(missing_ok=True)
            raise
    try:
        os.replace(temp, destination)
    finally:
        temp.unlink(missing_ok=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--mybox-root", type=Path, required=True)
    cli.add_argument("--dry-run", action="store_true", help="Print anonymous counts and do not write any manifest.")
    args = cli.parse_args()
    root = args.mybox_root.absolute()
    folder = root / PRIVATE_REVIEW
    try:
        for part in (*reversed(root.parents), root, folder):
            regular(part, directory=True)
        try:
            evidence = strict_object(safe_bytes(folder / INPUT, 1024**2))
            result = review(root, evidence, Catalog(Path(__file__).resolve().parents[2]), datetime.now(timezone.utc))
        except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError):
            result = {"schema": FORMAT, "canDelete": False, "ownerReview": [],
                      "held": [{"reason": "TRUSTED_INPUT_OR_REVISION_UNVERIFIED"}]}
        if not args.dry_run:
            save_private(folder, result)
        print(f"MARE_DROPBOX_CLEANUP_REVIEW ready:{len(result['ownerReview'])} held:{len(result['held'])} delete:0")
    except (OSError, ValueError):
        print("MARE_DROPBOX_CLEANUP_REVIEW_UNAVAILABLE delete:0")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

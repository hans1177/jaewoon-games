#!/usr/bin/env python3
"""Local N-origin backdrop receipts. This does not stage, upload or register."""
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import tempfile

REPO = "hans1177/jaewoon-games"
MARE = "roblox-games/mare-essentia"
INBOX_NAME = "registration-inbox"
RECEIPT_NAME = "_mare-registration-status.json"
SHA = re.compile(r"[a-f0-9]{64}")
PIN = re.compile(r"[a-f0-9]{40}")
MODEL_LIMIT = 20_000_000
PROOF_LIMIT = 256 * 1024
RECEIPT_LIMIT = 1024 * 1024
# Only the explicit opt-in inbox and two shallow family directories.
FAMILIES = {
    "Terrain": re.compile(r"field_[a-z0-9_]{1,80}\.glb", re.ASCII | re.IGNORECASE),
    "Naval": re.compile(r"sea_[a-z0-9_]{1,80}_(?:near|mid|far)\.glb", re.ASCII | re.IGNORECASE),
}
BATCH = 3
ENTRIES_LIMIT = 512
PROOF_SUFFIX = ".license.json"


def regular(path, directory=False):
    info = path.lstat()
    want = stat.S_ISDIR if directory else stat.S_ISREG
    if not want(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
        raise ValueError("NONREGULAR_SOURCE")
    return info


def fingerprint(info):
    return [info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns]


def safe_bytes(path, limit):
    before = regular(path)
    if not 0 < before.st_size <= limit:
        raise ValueError("SOURCE_SIZE")
    frozen = fingerprint(before)
    with path.open("rb") as handle:
        if fingerprint(os.fstat(handle.fileno())) != frozen:
            raise ValueError("SOURCE_MOVED")
        data = handle.read(limit + 1)
    if len(data) != before.st_size or fingerprint(regular(path)) != frozen:
        raise ValueError("SOURCE_MOVED")
    return data


def strict_object(data):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError("JSON_DUPLICATE_KEY")
            result[key] = value
        return result
    result = json.loads(data, object_pairs_hook=unique)
    if not isinstance(result, dict):
        raise ValueError("JSON_OBJECT")
    return result


def digest(data):
    return hashlib.sha256(data).hexdigest()


def scan_directory(root, kind):
    folder = root / kind
    try:
        regular(folder, directory=True)
    except FileNotFoundError:
        return {}
    labels = {}
    with os.scandir(folder) as entries:
        for i, entry in enumerate(entries):
            if i >= ENTRIES_LIMIT:
                raise ValueError("NAMED_INBOX_FULL")
            name = entry.name
            stem = name[:-len(PROOF_SUFFIX)] if name.lower().endswith(PROOF_SUFFIX) else name
            if FAMILIES[kind].fullmatch(stem):
                labels.setdefault(stem.lower(), []).append(name)
    return {kind + "/" + name[:-4]: (folder, name, labels[name]) for name in labels}


class MainCatalog:
    """Read immutable main Git objects only; never send local names or bytes."""
    def __init__(self, repo_dir, revision):
        self.root, self.revision, self.cache, self.json_cache = repo_dir, revision, {}, {}
        if not PIN.fullmatch(revision) or self.git("rev-parse", "HEAD").decode("ascii").strip() != revision:
            raise ValueError("UNVERIFIED_MAIN_CHECKOUT")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args],
                                       stderr=subprocess.DEVNULL, timeout=15)

    def blob(self, rel, limit):
        # First look locally in the authenticated checkout's Git tree. A
        # private/unmatched name never causes a network lookup.
        entry = self.git("ls-tree", "-z", self.revision, "--", rel)
        if not entry:
            return None
        match = re.fullmatch(rb"100(?:644|755) blob ([a-f0-9]{40})\t" + re.escape(rel.encode("ascii")) + rb"\x00", entry)
        if not match:
            raise ValueError("CANONICAL_NOT_REGULAR")
        oid = match[1].decode("ascii")
        size = int(self.git("cat-file", "-s", oid))
        if not 0 < size <= limit:
            raise ValueError("CANONICAL_SIZE")
        data = self.git("cat-file", "blob", oid)
        if len(data) != size:
            raise ValueError("CANONICAL_READ")
        return data

    def reference(self, filename, limit):
        if filename not in self.cache:
            data = self.blob(filename, limit)
            if data is None:
                raise ValueError("CANONICAL_METADATA_MISSING")
            self.cache[filename] = data
        return self.cache[filename]

    def json_reference(self, filename):
        if filename not in self.json_cache:
            self.json_cache[filename] = strict_object(self.reference(filename, 16 * 1024**2))
        return self.json_cache[filename]

    def match(self, key, source_sha, proof_sha):
        kind, stem = key.split("/")
        file = f"{MARE}/assets/{kind.lower()}/{stem}.glb"
        canonical = self.blob(file, MODEL_LIMIT)
        if canonical is None:
            return {"state": "N_ONLY_NEEDS_AUTHORIZED_INGRESS"}
        if digest(canonical) != source_sha:
            return {"state": "CANONICAL_KEY_SOURCE_CONFLICT"}
        proof = self.blob(file + PROOF_SUFFIX, PROOF_LIMIT)
        if proof is None or digest(proof) != proof_sha:
            return {"state": "CANONICAL_PROVENANCE_UNMATCHED"}
        cache_name = MARE + "/assets/dropbox-imported.json"
        ledger = self.json_reference(cache_name).get("files", {})
        entry = ledger.get(f"/Vibe2Transfer/inbox/{kind}/{stem}.glb", {})
        intake_match = (entry.get("kind"), entry.get("file"), entry.get("status"), entry.get("sha256")) == (
            kind, stem + ".glb", "accepted", source_sha,
        )
        cache_name = MARE + "/assets-registered.json"
        assets = self.json_reference(cache_name).get("assets", {})
        registered = assets.get(key, {})
        row_id = str(registered.get("assetId") or "")
        if row_id:
            if (registered.get("source"), registered.get("sourceSha256"), registered.get("assetType")) != (file, source_sha, "Model"):
                return {"state": "EXISTING_ID_SOURCE_CONFLICT", "intakeRecordMatches": intake_match}
            if not re.fullmatch(r"[1-9][0-9]{0,15}", row_id) or int(row_id) > 9007199254740991:
                return {"state": "EXISTING_ID_SOURCE_CONFLICT", "intakeRecordMatches": intake_match}
            if registered.get("usePermissionGranted") is not True:
                return {"state": "EXISTING_ID_WAITING_USE_RIGHT", "intakeRecordMatches": intake_match}
            runtime = self.reference(MARE + "/src/ReplicatedStorage/Shared/AssetIds.luau", 4 * 1024**2)
            expected = ('\t["%s"] = %s,' % (key, row_id)).encode("ascii")
            in_game_table = expected in runtime.splitlines()
            return {"state": "EXACT_ASSETIDS_MATCH" if in_game_table else "EXISTING_ID_NOT_IN_ASSETIDS",
                    "intakeRecordMatches": intake_match}
        if any(other != key and isinstance(row, dict) and row.get("sourceSha256") == source_sha
               for other, row in assets.items()):
            return {"state": "CANONICAL_DUPLICATE_ASSET_SOURCE", "intakeRecordMatches": intake_match}
        return {"state": "EXACT_MAIN_ACCEPTED_RECORD" if intake_match else "EXACT_MAIN_WAITING_EXISTING_REVIEW",
                "intakeRecordMatches": intake_match}


def local_pair(folder, name):
    glb = safe_bytes(folder / name, MODEL_LIMIT)
    proof_bytes = safe_bytes(folder / (name + PROOF_SUFFIX), PROOF_LIMIT)
    file_hash = digest(glb)
    proof = strict_object(proof_bytes)
    hashes = [proof[k] for k in ("sourceSha256", "sha256") if k in proof]
    key = folder.name + "/" + name[:-4]
    if str(proof.get("registrationStatus", "")).upper().startswith(("BLOCKED", "REJECTED")):
        raise ValueError("LOCAL_PROOF_EXPLICITLY_BLOCKED")
    if (not hashes or any(value != file_hash for value in hashes)
            or not all(isinstance(proof.get(k), str) and proof[k].strip() for k in ("author", "source"))
            or proof.get("license") not in ("PROJECT_ORIGINAL_ART", "CC0-1.0")
            or proof.get("targetAssetKey", key) != key or proof.get("bytes", len(glb)) != len(glb)
            or len(glb) < 20 or glb[:4] != b"glTF" or int.from_bytes(glb[4:8], "little") != 2
            or int.from_bytes(glb[8:12], "little") != len(glb)):
        raise ValueError("LOCAL_PAIR_PROOF_OR_GLB_INVALID")
    return file_hash, digest(proof_bytes)


def save_receipt(path, receipt):
    data = (json.dumps(receipt, sort_keys=True, indent=2) + "\n").encode("ascii")
    if len(data) > RECEIPT_LIMIT:
        raise ValueError("LOCAL_RECEIPT_TOO_LARGE")
    try:
        regular(path)
    except FileNotFoundError:
        pass
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".mare-status-", delete=False) as out:
        temp = Path(out.name)
        out.write(data)
        out.flush()
        os.fsync(out.fileno())
    try:
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def inventory(root, catalog):
    regular(root, directory=True)
    path = root / RECEIPT_NAME
    try:
        prior = strict_object(safe_bytes(path, RECEIPT_LIMIT))
        if (prior.get("schema") != 1 or not isinstance(prior.get("cursor"), str)
                or not isinstance(prior.get("pairs"), dict)):
            raise ValueError("LOCAL_RECEIPT_FORMAT")
    except FileNotFoundError:
        prior = {}
    eligible = {}
    for kind in FAMILIES:
        eligible.update(scan_directory(root, kind))
    after = prior.get("cursor", "")
    rows, observed = {}, {}
    for key, (folder, name, labels) in eligible.items():
        expected = {name, name + PROOF_SUFFIX}
        if len(labels) > 2 or any(label not in expected for label in labels):
            rows[key] = {"state": "AMBIGUOUS_LOCAL_SOURCE"}
        elif set(labels) != expected:
            rows[key] = {"state": "MISSING_LOCAL_PAIR"}
        else:
            try:
                observed[key] = [fingerprint(regular(folder / entry)) for entry in sorted(expected)]
            except (OSError, ValueError):
                rows[key] = {"state": "UNSAFE_OR_CHANGED_LOCAL_SOURCE"}
                continue
            old = prior.get("pairs", {}).get(key)
            if (isinstance(old, dict) and isinstance(old.get("state"), str)
                    and old.get("fingerprints") == observed[key]
                    and old.get("mainCommit") == catalog.revision):
                rows[key] = {k: v for k, v in old.items() if k not in {"duplicateLocalKeys", "duplicateLocalCount"}}
            else:
                rows[key] = {"state": "WAITING_LOCAL_VERIFICATION"}

    attempt = sorted((key for key in observed if rows[key]["state"] == "WAITING_LOCAL_VERIFICATION"),
                     key=lambda key: (key <= after, key))[:BATCH]
    for key in attempt:
        after = key
        folder, name, _ = eligible[key]
        try:
            src_sha, proof_sha = local_pair(folder, name)
            # A producer may still be replacing either file. Never pair across writes.
            if observed[key] != [fingerprint(regular(folder / entry)) for entry in sorted((name, name + PROOF_SUFFIX))]:
                raise ValueError("SOURCE_MOVED")
        except (OSError, RecursionError, TypeError, ValueError) as error:
            state = str(error)
            if state not in {"LOCAL_PROOF_EXPLICITLY_BLOCKED", "LOCAL_PAIR_PROOF_OR_GLB_INVALID", "SOURCE_SIZE"}:
                state = "UNSAFE_OR_CHANGED_LOCAL_SOURCE"
            rows[key] = {"state": state, "fingerprints": observed[key], "mainCommit": catalog.revision}
            continue
        try:
            result = catalog.match(key, src_sha, proof_sha)
        except (OSError, AttributeError, KeyError, RecursionError, TypeError, ValueError, subprocess.SubprocessError):
            # Transient repository availability is not retained as a verified result.
            rows[key] = {"state": "WAITING_LOCAL_VERIFICATION"}
        else:
            rows[key] = {**result, "sha256": src_sha, "licenseSha256": proof_sha,
                         "fingerprints": observed[key], "mainCommit": catalog.revision}

    by_source = {}
    for key, row in rows.items():
        if SHA.fullmatch(str(row.get("sha256", ""))):
            by_source.setdefault(row["sha256"], []).append(key)
    for keys in by_source.values():
        if len(keys) > 1:
            order = sorted(keys)
            for key in keys:
                rows[key]["duplicateLocalKeys"] = [item for item in order[:5] if item != key][:4]
                rows[key]["duplicateLocalCount"] = len(keys) - 1
    receipt = {"schema": 1, "cursor": after, "pairs": rows, "privateLocalOnly": True,
               "externalTransfer": "NOT_REQUESTED", "registration": "NOT_REQUESTED",
               "robloxPublication": "NOT_CHECKED"}
    if receipt != prior:
        save_receipt(path, receipt)
    return receipt


def main():
    if (os.name != "nt" or os.environ.get("GITHUB_REPOSITORY") != REPO
            or os.environ.get("GITHUB_REF") != "refs/heads/main"
            or os.environ.get("MYBOX_N_ORIGIN_INVENTORY") != "1"
            or os.environ.get("GITHUB_EVENT_NAME") != "schedule"):
        raise ValueError("UNAUTHORIZED_CONTEXT")
    root = Path("N:/") / "\uac1c\uc778" / "Jaewoon3D" / "mare-essentia" / INBOX_NAME
    try:
        for parent in (*reversed(root.parents), root):
            regular(parent, directory=True)
    except FileNotFoundError:
        print("MYBOX_N_REGISTRATION_INBOX_NOT_PRESENT")
        return
    receipt = inventory(root, MainCatalog(Path(__file__).parent.parent.parent,
                                         os.environ.get("GITHUB_SHA", "")))
    # Aggregate logs only; N-origin names, paths and hashes are not exported.
    print(f"MYBOX_N_REGISTRATION_LOCAL_RECEIPT={len(receipt['pairs'])} NO_UPLOAD")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RecursionError, TypeError, ValueError, subprocess.SubprocessError) as err:
        name = str(err)
        raise SystemExit("MYBOX_N_REGISTRATION_" + (name if re.fullmatch(r"[A-Z_]+", name)
                         else "FAILED_" + type(err).__name__)) from None

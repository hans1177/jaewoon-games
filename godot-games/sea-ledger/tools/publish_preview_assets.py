#!/usr/bin/env python3
"""Replace existing preview release files without gh's destructive bulk clobber.

The workflow owns the existing release lock and source/version guard. All new
bytes are staged and verified before any old canonical name is changed. Only
the exact old asset IDs renamed by this invocation may be deleted. GitHub has
no atomic name swap; rollback restores names when a promotion cannot finish.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time


class PublishError(RuntimeError):
    pass


class OwnershipError(PublishError):
    pass


class GhError(PublishError):
    def __init__(self, message):
        super().__init__(message)
        status = re.search(r"HTTP (\d{3})\b", message)
        self.status = int(status.group(1)) if status else None

    @property
    def transient(self):
        return self.status is not None and 500 <= self.status <= 599


class Gh:
    def __init__(self, repo, tag):
        self.repo, self.tag = repo, tag

    def call(self, *args):
        p = subprocess.run(["gh", *args], text=True, capture_output=True, check=False)
        if p.returncode:
            # gh masks the workflow credential; do not print commands or env.
            raise GhError((p.stderr or p.stdout or "gh failed").strip()[-800:])
        return p.stdout

    def release(self):
        return json.loads(self.call("api", f"repos/{self.repo}/releases/tags/{self.tag}"))

    def assets(self, release_id):
        pages = json.loads(self.call("api", "--paginate", "--slurp",
                                     f"repos/{self.repo}/releases/{release_id}/assets?per_page=100"))
        return [row for page in pages for row in page]

    def upload(self, path):
        self.call("release", "upload", self.tag, "--repo", self.repo, str(path))

    def rename(self, asset_id, name):
        self.call("api", "-X", "PATCH", f"repos/{self.repo}/releases/assets/{asset_id}", "-f", f"name={name}")

    def delete(self, asset_id):
        self.call("api", "-X", "DELETE", f"repos/{self.repo}/releases/assets/{asset_id}")


def fingerprint(path):
    h = hashlib.sha256()
    size = 0
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(4 * 1024 * 1024), b""):
            h.update(chunk)
            size += len(chunk)
    if not size:
        raise PublishError(f"Empty file: {path.name}")
    return size, "sha256:" + h.hexdigest()


def sig(row):
    return (row["id"], row["size"], row.get("digest"), row.get("state"))


def matches(row, size, digest):
    return bool(row and row.get("state") == "uploaded" and row.get("size") == size and row.get("digest") == digest)


class Publisher:
    def __init__(self, gh, expected_body, run_id, run_attempt, wait=time.sleep):
        self.gh = gh
        self.body = expected_body.rstrip("\n")
        if not (re.fullmatch(r"[1-9][0-9]*", run_id) and re.fullmatch(r"[1-9][0-9]*", run_attempt)):
            raise PublishError("Unknown preview run identity")
        self.prefix = f"sl-preview-{run_id}-{run_attempt}"
        self.release_id = None
        self.wait = wait

    def read(self, fn):
        for attempt in range(3):
            try:
                return fn()
            except GhError as e:
                if not e.transient or attempt == 2:
                    raise
                self.wait(attempt + 1)
            except (OSError, ValueError, KeyError, TypeError) as e:
                raise PublishError("Invalid release response") from e

    def snapshot(self):
        release = self.read(self.gh.release)
        if not isinstance(release, dict):
            raise PublishError("PREVIEW_RELEASE_RESPONSE_INVALID")
        if release.get("tag_name") != self.gh.tag or str(release.get("body") or "").rstrip("\n") != self.body:
            raise OwnershipError("PREVIEW_RELEASE_OWNER_CHANGED")
        rid = release.get("id")
        if not isinstance(rid, int) or rid <= 0 or (self.release_id is not None and self.release_id != rid):
            raise OwnershipError("PREVIEW_RELEASE_ID_CHANGED")
        self.release_id = rid
        rows = self.read(lambda: self.gh.assets(rid))
        if not isinstance(rows, list) or any(not isinstance(a, dict) or
                not isinstance(a.get("id"), int) or a["id"] <= 0 or
                not isinstance(a.get("name"), str) or
                not isinstance(a.get("size"), int) or a["size"] < 0 or
                not isinstance(a.get("state"), str) for a in rows):
            raise PublishError("PREVIEW_ASSET_RESPONSE_INVALID")
        # Never guess which duplicate canonical/staging name denotes our asset.
        if len({a["name"] for a in rows}) != len(rows) or len({a["id"] for a in rows}) != len(rows):
            raise PublishError("PREVIEW_ASSET_IDENTITY_AMBIGUOUS")
        return {row["name"]: row for row in rows}

    @staticmethod
    def by_id(rows, aid):
        return next((a for a in rows.values() if a["id"] == aid), None)

    def reconciled(self, probe, mutate, label):
        """Probe is the authoritative state, not the last HTTP response."""
        for attempt in range(3):
            if probe():
                return
            try:
                mutate()
            except GhError as e:
                if probe():
                    return
                if not e.transient or attempt == 2:
                    raise PublishError(f"{label}: {e}") from e
            else:
                # Never repeat a successful response merely because a list
                # read has not caught up; allow two bounded read-only retries.
                for read_attempt in range(3):
                    if probe():
                        return
                    if read_attempt < 2:
                        self.wait(read_attempt + 1)
                raise PublishError(f"{label}: mutation returned success but identity did not reconcile")
            self.wait(attempt + 1)
        raise PublishError(f"{label}: retry limit")

    def rename(self, row, source, target):
        aid = row["id"]
        expected = sig(row)

        def probe():
            rows = self.snapshot()
            actual = self.by_id(rows, aid)
            if actual is None or sig(actual) != expected:
                raise PublishError(f"Asset identity changed: {aid}")
            if actual["name"] == target:
                return True
            if actual["name"] != source or target in rows:
                raise PublishError(f"Asset name conflict: {source} -> {target}")
            return False

        self.reconciled(probe, lambda: self.gh.rename(aid, target), f"rename {source} -> {target}")

    def delete_exact(self, row, name):
        aid = row["id"]
        expected = sig(row)

        def probe():
            rows = self.snapshot()
            actual = self.by_id(rows, aid)
            if actual is None:
                return True
            if actual["name"] != name or sig(actual) != expected:
                raise PublishError(f"Refusing changed asset deletion: {aid}")
            return False

        self.reconciled(probe, lambda: self.gh.delete(aid), f"delete exact {name}")

    def stage(self, plan, path):
        name = plan["stage"]
        size, digest = plan["size"], plan["digest"]

        def probe():
            row = self.snapshot().get(name)
            if matches(row, size, digest):
                plan["new"] = row
                return True
            if row is not None:
                # GitHub documents a zero-byte "starter" asset on a 502.
                # This is the exact generated name of THIS run, never an old canonical.
                if row.get("state") != "starter" or row.get("size") != 0:
                    raise PublishError(f"Staged asset mismatch; retained for inspection: {name}")
                self.delete_exact(row, name)
            return False

        self.reconciled(probe, lambda: self.gh.upload(path), f"upload {name}")

    def rollback(self, plans):
        # Own exact IDs only. An old asset remains in its backup name if
        # GitHub still refuses restoration; never delete it on this path.
        for plan in reversed(plans):
            old, new = plan.get("old"), plan.get("new")
            if not new:
                continue
            if not old:
                # There is no previous binary to restore: a successful
                # recovery of a missing canonical is safer than removing it.
                continue
            try:
                rows = self.snapshot()
                if not (self.by_id(rows, old["id"]) or {}).get("name") == plan["backup"]:
                    continue
                if (self.by_id(rows, new["id"]) or {}).get("name") == plan["name"]:
                    self.rename(new, plan["name"], plan["stage"])
                self.rename(old, plan["backup"], plan["name"])
                print(f"PREVIEW_ASSET_ROLLBACK_RESTORED {plan['name']}")
            except (PublishError, OSError, ValueError, KeyError, TypeError) as e:
                print(f"PREVIEW_ASSET_ROLLBACK_PENDING {plan['name']} backup_id={old['id']} {e}", file=sys.stderr)

    def cleanup_stages(self, plans):
        for plan in plans:
            new = plan.get("new")
            if not new:
                continue
            try:
                rows = self.snapshot()
                staged = rows.get(plan["stage"])
                if staged is None or sig(staged) != sig(new):
                    continue
                canonical = rows.get(plan["name"])
                old = plan.get("old")
                # Preserve the only verified bytes if the canonical download
                # was already missing or rollback could not restore it.
                if not canonical or canonical.get("state") != "uploaded" or not (
                    (old and sig(canonical) == sig(old)) or
                    matches(canonical, plan["size"], plan["digest"])
                ):
                    print(f"PREVIEW_ASSET_STAGE_RETAINED id={new['id']} no verified canonical", file=sys.stderr)
                    continue
                self.delete_exact(staged, plan["stage"])
            except PublishError as e:
                print(f"PREVIEW_ASSET_STAGE_RETAINED id={new['id']} {e}", file=sys.stderr)

    def publish(self, files):
        rows = self.snapshot()
        names = [p.name for p in files]
        if not names or len(set(names)) != len(names) or any(not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,100}", n) for n in names):
            raise PublishError("Invalid preview asset names")
        plans = []
        expected = {}
        with tempfile.TemporaryDirectory(prefix="sl-preview-stage-", dir=os.environ.get("RUNNER_TEMP")) as td:
            # Hash and upload each file serially. Leave every old download
            # untouched until ALL new bytes have been independently verified.
            try:
                for path in files:
                    size, digest = fingerprint(path)
                    expected[path.name] = (size, digest)
                    old = rows.get(path.name)
                    if matches(old, size, digest):
                        print(f"PREVIEW_ASSET_UNCHANGED {path.name}")
                        continue
                    if old and old.get("state") != "uploaded" and not (old.get("state") == "starter" and old.get("size") == 0):
                        raise PublishError(f"Unknown canonical asset state: {path.name}")
                    plan = {"name": path.name, "stage": f"{self.prefix}-stage-{path.name}",
                            "backup": f"{self.prefix}-backup-{path.name}", "size": size,
                            "digest": digest, "old": old}
                    if plan["backup"] in rows:
                        raise PublishError(f"Backup already present; retained: {plan['backup']}")
                    staged_path = Path(td) / plan["stage"]
                    try:
                        os.link(path.resolve(), staged_path)
                    except OSError:
                        staged_path.symlink_to(path.resolve())
                    plans.append(plan)
                    self.stage(plan, staged_path)
            except (PublishError, OSError, ValueError, KeyError, TypeError):
                self.cleanup_stages(plans)
                raise
            try:
                for plan in plans:
                    rows = self.snapshot()
                    old, new = plan["old"], plan["new"]
                    current = rows.get(plan["name"])
                    if old:
                        if current is None or sig(current) != sig(old):
                            raise PublishError(f"Canonical asset changed: {plan['name']}")
                        self.rename(old, plan["name"], plan["backup"])
                    elif current:
                        raise PublishError(f"Canonical asset appeared: {plan['name']}")
                    self.rename(new, plan["stage"], plan["name"])
                    print(f"PREVIEW_ASSET_PROMOTED {plan['name']}")
                # Verify all requested canonical files, including unchanged ones,
                # before cleaning any of the old backup IDs.
                rows = self.snapshot()
                for path in files:
                    size, digest = expected[path.name]
                    if not matches(rows.get(path.name), size, digest):
                        raise PublishError(f"Final canonical digest mismatch: {path.name}")
            except (PublishError, OSError, ValueError, KeyError, TypeError):
                self.rollback(plans)
                self.cleanup_stages(plans)
                raise
            for plan in plans:
                old = plan["old"]
                if not old:
                    continue
                try:
                    rows = self.snapshot()
                    current = rows.get(plan["name"])
                    if not matches(current, plan["size"], plan["digest"]) or current["id"] != plan["new"]["id"]:
                        raise OwnershipError(f"New canonical changed before cleanup: {plan['name']}")
                    self.delete_exact(old, plan["backup"])
                except OwnershipError:
                    raise
                except PublishError as e:
                    # A verified new canonical exists; retention is preferable
                    # to retrying arbitrary or unrelated release deletions.
                    print(f"PREVIEW_ASSET_BACKUP_RETAINED id={old['id']} {e}", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--expected-body", required=True)
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--run-attempt", required=True)
    parser.add_argument("files", type=Path, nargs="+")
    args = parser.parse_args()
    try:
        Publisher(Gh(args.repo, args.tag), args.expected_body, args.run_id, args.run_attempt).publish(args.files)
    except (PublishError, OSError, ValueError, KeyError) as e:
        print(f"PREVIEW_ASSET_PUBLISH_FAILED {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

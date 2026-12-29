#!/usr/bin/env python3
"""One bounded category candidate inside the existing native_source job.
Species receipts and game registration are deliberately not shared. Initial
supported live category: exact existing project-original gum_arabic profile.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

import vibe_goods_queue as goods_queue
import vibe_native_batch as batch
import vibe_native_job as native
import vibe_native_source_lane as lane

SCHEMA = "sea-ledger-vibe-category-terminal-v1"
NAME = re.compile(r"^vibe-native-category-[0-9a-f]{64}\.json$")
CAP = 8 * 1024 * 1024


def terminal_name(row):
    return "vibe-native-category-" + row["key"] + ".json"


def valid(row, record):
    if (record.get("schema") != SCHEMA or record.get("kind") != "goods_profile"
        or record.get("good") != "gum_arabic" or record.get("status") != "REVIEW_HOLD"
        or any(record.get(k) != row.get(k) for k in
               ("key", "runtime_sha256", "runtime_path", "slot_scope_sha256"))
        or any(record.get(k) is not False for k in
               ("visual_approval", "production_activation", "native_render_verified"))):
        return False
    files = record.get("artifacts", [])
    return (len(files) == 3 and sorted(f.get("kind", "") for f in files)
            == ["candidate", "job_receipt", "profile_receipt"]
            and lane.manifest_valid({**record, "candidate_sha256s": [record["candidate_sha256"]]})
            and sum(f["bytes"] for f in files) <= CAP)


def check_prior(row, assets, repo):
    name = terminal_name(row)
    item = assets.get(name)
    if not item:
        return None
    try:
        if item.get("state") != "uploaded" or not 0 < item["size"] <= 16384:
            raise ValueError("invalid category terminal metadata")
        raw = lane.gh("api", "--header", "Accept: application/octet-stream",
                      "repos/" + repo + "/releases/assets/" + str(item["id"]))
        if len(raw) != item["size"] or "sha256:" + hashlib.sha256(raw).hexdigest() != item["digest"]:
            raise ValueError("category terminal bytes changed")
        doc = json.loads(raw)
        if not valid(row, doc) or any(not lane.matches_remote(assets.get(f["name"], {}), f)
                                      for f in doc["artifacts"]):
            raise ValueError("category terminal/proof mismatch")
        return {"status": "SKIP_PERSISTED_EXACT_CATEGORY", "terminal": name}
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as e:
        return {"status": "HOLD_INVALID_CATEGORY_TERMINAL", "reason": str(e)[:200]}


def run(out, repo):
    out = lane.external(out)
    if repo != os.environ.get("GITHUB_REPOSITORY") or not os.environ.get("GH_TOKEN"):
        raise ValueError("existing authorized source workflow context required")
    commit = lane.git("rev-parse", "HEAD")
    secrets = {k: os.environ.pop(k) for k in ("GH_TOKEN", "GITHUB_TOKEN") if k in os.environ}
    try:
        plan = goods_queue.discover(out / "discovery", commit)
    finally:
        os.environ.update(secrets)
    queued = [r for r in plan["rows"] if r["status"] == "QUEUED_ATTEMPT_ONLY"]
    result = {"discovery": plan["rows"], "production_activation": False}
    if len(queued) != 1 or queued[0]["good"] != "gum_arabic":
        return {**result, "status": "NO_ELIGIBLE_CATEGORY_ATTEMPT"}
    row = queued[0]
    assets = lane.release_inventory(repo)
    prior = check_prior(row, assets, repo)
    if prior:
        return {**result, **prior}
    # Never disclose the workflow token to local producer or its subprocesses.
    env = {k: v for k, v in os.environ.items() if k not in ("GH_TOKEN", "GITHUB_TOKEN")}
    raw = subprocess.check_output([sys.executable, str(native.GAME / "tools/vibe_native_batch.py"),
        "--queue", str(out / "discovery/queue.json"), "--history-dir", str(out / "history"),
        "--workers", "1", "--timeout", "150"], env=env, timeout=180)
    summary = json.loads(raw)
    completed = [e for e in summary.get("results", []) if e.get("event") == "completed" and e.get("key") == row["key"]]
    if len(completed) != 1:
        return {**result, "status": "HOLD_NO_EXACT_CATEGORY_COMPLETION"}
    event = completed[0]
    stage, report = batch.event_receipt(out / "history", event)
    if (report.get("source_commit") != commit or report.get("recipe_family") != "goods_profile"
        or report.get("canonical_good") != row["good"] or report.get("status") != "REVIEW_HOLD"
        or any(report.get(k) != row.get(k) for k in ("runtime_path", "runtime_sha256", "slot_scope_sha256"))
        or not batch.reusable_artifacts(stage, report)):
        return {**result, "status": "HOLD_CATEGORY_OUTPUT_NOT_VERIFIED", "reason": str(report.get("reason", ""))[:260]}
    outputs = report.get("outputs", [])
    if len(outputs) != 1 or outputs[0].get("geometry_unchanged") is not True:
        raise ValueError("exact material-only category output required")
    candidate = outputs[0]
    proof = out / "publish"; proof.mkdir()
    fields = [(Path(event["job_receipt"]).name, event["job_receipt_sha256"], "job_receipt"),
              (report["stage_manifest"], report["stage_manifest_sha256"], "profile_receipt"),
              (candidate["candidate"], candidate["sha256"], "candidate")]
    artifacts = [lane.collect_blob(proof, batch.resolved_file(stage, rel), sha, kind, rel)
                 for rel, sha, kind in fields]
    record = {"schema": SCHEMA, "kind": "goods_profile", "good": row["good"],
              "key": row["key"], "runtime_sha256": row["runtime_sha256"],
              "runtime_path": row["runtime_path"], "slot_scope_sha256": row["slot_scope_sha256"],
              "source_commit": commit, "status": "REVIEW_HOLD",
              "candidate_sha256": candidate["sha256"], "job_receipt_sha256": event["job_receipt_sha256"],
              "artifacts": artifacts, "native_render_verified": False,
              "visual_approval": False, "production_activation": False}
    if not valid(row, record):
        raise ValueError("invalid category receipt")
    pending = []
    for f in artifacts:
        existing = assets.get(f["name"])
        if existing:
            if not lane.matches_remote(existing, f):raise ValueError("immutable category artifact conflict")
        else:pending.append(proof / f["name"])
    if pending:
        lane.gh("release", "upload", lane.TAG, *map(str, pending), "--repo", repo)
    assets = lane.release_inventory(repo)
    if any(not lane.matches_remote(assets.get(f["name"], {}), f) for f in artifacts):
        raise ValueError("category artifact upload not verified")
    marker = proof / terminal_name(row)
    lane.dump(marker, record)
    if marker.name in assets:raise ValueError("unexpected existing immutable category terminal")
    lane.gh("release", "upload", lane.TAG, str(marker), "--repo", repo)
    if (check_prior(row, lane.release_inventory(repo), repo) or {}).get("status") != "SKIP_PERSISTED_EXACT_CATEGORY":
        raise ValueError("category terminal upload not verified")
    return {**result, "status": "CATEGORY_REVIEW_HOLD_PERSISTED", "terminal": marker.name}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--repo", required=True)
    a = p.parse_args()
    print(json.dumps(run(a.out, a.repo), sort_keys=True))


if __name__ == "__main__":
    main()

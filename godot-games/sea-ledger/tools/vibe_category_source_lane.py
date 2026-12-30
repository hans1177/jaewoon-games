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
    kind=row.get("kind","goods_profile")
    good=row.get("good",row.get("species","gum_arabic"))
    allowed=(kind=="goods_profile" and good=="gum_arabic") or (kind=="goods_container_profile" and good=="whale_oil")
    if (not allowed or record.get("schema")!=SCHEMA or record.get("kind")!=kind
        or record.get("good")!=good or record.get("status")!="REVIEW_HOLD"
        or any(record.get(k)!=row.get(k) for k in ("key","runtime_sha256","runtime_path","slot_scope_sha256"))
        or any(record.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):
        return False
    files=record.get("artifacts",[])
    required=["candidate","job_receipt","profile_receipt"]
    hashes=[record.get("candidate_sha256")]
    if kind=="goods_container_profile":
        if (record.get("geometry_unchanged") is not False or any(record.get(k)!=row.get(k) for k in ("source_reference_sha256","source_receipt_sha256"))
            or not all(re.fullmatch(r"[0-9a-f]{64}",record.get(k,"")) for k in ("candidate_sha256","mobile_candidate_sha256","source_reference_sha256","source_receipt_sha256"))):
            return False
        required=["candidate","candidate_mobile","job_receipt","profile_receipt"]
        hashes.append(record["mobile_candidate_sha256"])
        if hashes[0]==hashes[1]:return False
    return (len(files)==len(required) and sorted(f.get("kind","") for f in files)==required
        and (kind!="goods_container_profile" or all(any(f["kind"]==k and f["sha256"]==h for f in files) for k,h in zip(("candidate","candidate_mobile"),hashes)))
        and lane.manifest_valid({**record,"candidate_sha256s":hashes}) and sum(f["bytes"] for f in files)<=CAP)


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
    if len(queued)!=1 or (queued[0]["kind"],queued[0]["good"]) not in (("goods_profile","gum_arabic"),("goods_container_profile","whale_oil")):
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
    if (report.get("source_commit") != commit or report.get("recipe_family") != row["kind"]
        or report.get("canonical_good") != row["good"] or report.get("status") != "REVIEW_HOLD"
        or any(report.get(k) != row.get(k) for k in ("runtime_path", "runtime_sha256", "slot_scope_sha256"))
        or not batch.reusable_artifacts(stage, report)):
        return {**result, "status": "HOLD_CATEGORY_OUTPUT_NOT_VERIFIED", "reason": str(report.get("reason", ""))[:260]}
    outputs=report.get("outputs",[])
    kind=row["kind"];extra={}
    if kind=="goods_profile":
        if len(outputs)!=1 or outputs[0].get("geometry_unchanged") is not True:raise ValueError("exact material-only category output required")
        candidate=outputs[0];selected=[(candidate,"candidate")]
    else:
        if (len(outputs)!=2 or sorted(x.get("lod") for x in outputs)!=["mobile","pc"] or any(x.get("geometry_unchanged") is not False or x.get("source_closed_container_proof") is not True for x in outputs)
            or any(report.get(k)!=row.get(k) for k in ("source_reference_sha256","source_receipt_sha256"))):
            raise ValueError("exact geometry-changing source container output required")
        candidate=next(x for x in outputs if x["lod"]=="pc")
        mobile=next(x for x in outputs if x["lod"]=="mobile")
        selected=[(candidate,"candidate"),(mobile,"candidate_mobile")]
        extra={"geometry_unchanged":False,"mobile_candidate_sha256":mobile["sha256"],
               "source_reference_sha256":row["source_reference_sha256"],"source_receipt_sha256":row["source_receipt_sha256"]}
    proof=out/"publish";proof.mkdir()
    fields=[(Path(event["job_receipt"]).name,event["job_receipt_sha256"],"job_receipt"),
            (report["stage_manifest"],report["stage_manifest_sha256"],"profile_receipt")]
    fields.extend((x["candidate"],x["sha256"],role) for x,role in selected)
    artifacts=[lane.collect_blob(proof,batch.resolved_file(stage,rel),sha,role,rel)
               for rel,sha,role in fields]
    record={"schema":SCHEMA,"kind":kind,"good":row["good"],"key":row["key"],"runtime_sha256":row["runtime_sha256"],
            "runtime_path":row["runtime_path"],"slot_scope_sha256":row["slot_scope_sha256"],"source_commit":commit,"status":"REVIEW_HOLD",
            "candidate_sha256":candidate["sha256"],"job_receipt_sha256":event["job_receipt_sha256"],"artifacts":artifacts,
            "native_render_verified":False,"visual_approval":False,"production_activation":False,**extra}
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

#!/usr/bin/env python3
"""Discover only existing Godot canonical interior profiles for the common Vibe queue.

No geometry, scene placement, source import, registration, approval or scheduler.
The existing interior_stage adapter owns the bounded native producer and history.
"""
import argparse
import json
from pathlib import Path
import subprocess

try:
    from . import vibe_interior_stage as stage
except ImportError:
    import vibe_interior_stage as stage

JOB_SCHEMA = "sea-ledger-godot-vibe-job-v1"
QUEUE_SCHEMA = "sea-ledger-godot-vibe-queue-v1"
RECEIPT_SCHEMA = "sea-ledger-vibe-interior-discovery-v1"
FAMILY = "interiors"
MAX_PROFILES = 3
MAX_SITES = 4096
QUEUE_TOOL = stage.TOOL / "vibe_interior_queue.py"


def _write(path, doc):
    with path.open("x", encoding="utf-8") as stream:
        json.dump(doc, stream, ensure_ascii=False, sort_keys=True, indent=2)
        stream.write("\n")


def plan(repo, source_commit, limit=MAX_PROFILES):
    """Return exact canonical job specs and explicit unsupported site HOLDs.

    All source reads are exact current committed bytes, before any output.
    Unsupported exploration locations are not assumed to be interiors.
    """
    repo = Path(repo).resolve()
    if type(limit) is not int or not 0 <= limit <= MAX_PROFILES:
        raise ValueError("interior discovery limit must be 0..3")
    if source_commit != stage.git(repo, "rev-parse", "HEAD"):
        raise ValueError("interior discovery requires exact current commit")
    if len(stage.PROFILES) != MAX_PROFILES:
        raise ValueError("interior profile scope changed; review discovery recipe")
    paths = (stage.GAME / "data/explore.json", stage.GAME / "data/ports.json",
             QUEUE_TOOL, stage.TOOL / "vibe_interior_adapter.py",
             stage.GAME / "tools/vibe_native_job.py", stage.GAME / "tools/vibe_native_batch.py")
    raws = {}; hashes = {}
    for path in paths:
        raw, digest = stage.committed(repo, source_commit, path)
        raws[path.as_posix()] = raw
        hashes[path.as_posix()] = digest
    sites = json.loads(raws[paths[0].as_posix()]).get("sites")
    ports = json.loads(raws[paths[1].as_posix()]).get("Ports")
    if not isinstance(sites, list) or not 0 < len(sites) <= MAX_SITES or not isinstance(ports, dict):
        raise ValueError("canonical exploration/port catalog schema changed")
    records = {}
    for site in sites:
        if not isinstance(site, dict) or not isinstance(site.get("id"), str) or not site["id"]:
            raise ValueError("invalid canonical site identity")
        if site["id"] in records:
            raise ValueError("duplicate canonical site identity")
        records[site["id"]] = site
    jobs = []; rows = []
    for site_id, expected_port in sorted(stage.PROFILES.items()):
        row = {"family": FAMILY, "site": site_id, "port": expected_port, "status": "HOLD"}
        site = records.get(site_id)
        if site is None or site.get("port") != expected_port or expected_port not in ports:
            row["reason"] = "CANONICAL_SITE_OR_PORT_MISSING_OR_CHANGED"
        elif len(jobs) >= limit:
            row.update(status="DEFERRED", reason="BOUNDED_QUEUE_CAP")
        else:
            try:
                facts, _ = stage.source_identity(repo, source_commit, site_id, "both", False)
                if facts["site_record"] != site or facts["port"] != expected_port:
                    raise ValueError("canonical stage identity changed")
                spec = {"schema": JOB_SCHEMA, "platform": "godot", "kind": "interior_stage",
                        "site": site_id, "lod": "both", "atlas": False}
                name = f"interior_{site_id}.json"
                jobs.append({"job": name, "spec": spec})
                row.update(status="QUEUED_ATTEMPT_ONLY", job=name,
                           source_identity_sha256=stage.sha(stage.canonical(facts)),
                           lods=["pc", "mobile"], material_mode="procedural")
            except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as exc:
                row["reason"] = "EXACT_EXISTING_INTERIOR_RECIPE_UNAVAILABLE: " + str(exc)[:220]
        rows.append(row)
    # Record other canonical sites without classifying their terrain/room type.
    for site_id, site in sorted(records.items()):
        if site_id not in stage.PROFILES:
            rows.append({"family": FAMILY, "site": site_id, "port": site.get("port"),
                         "status": "HOLD", "reason": "NO_EXISTING_CANONICAL_INTERIOR_PROFILE"})
    if stage.git(repo, "rev-parse", "HEAD") != source_commit:
        raise ValueError("source commit changed during interior discovery")
    return jobs, {"schema": RECEIPT_SCHEMA, "source_commit": source_commit, "source_sha256s": hashes,
                  "canonical_sites": len(sites), "supported_profiles": len(stage.PROFILES),
                  "queued": len(jobs), "rows": rows, "production_activation": False,
                  "visual_approval": False, "native_render_verified": False,
                  "existing_placements_unchanged": True}


def discover(run, source_commit, repo, limit=MAX_PROFILES):
    """Category-local hook for an existing external native batch run.

    Returns common queue rows plus full discovery receipt. Does not run workers.
    Filename namespace is disjoint from bird/fish jobs. No overwrite.
    """
    repo = Path(repo).resolve()
    run = Path(run)
    if run.is_symlink() or not run.is_dir() or run.resolve().is_relative_to(repo):
        raise ValueError("existing external native batch run directory required")
    jobs, receipt = plan(repo, source_commit, limit)
    if any((run / job["job"]).exists() or (run / job["job"]).is_symlink() for job in jobs):
        raise ValueError("interior queue already written; do not overwrite")
    for job in jobs:
        _write(run / job["job"], job["spec"])
    return [{"job": job["job"]} for job in jobs], receipt


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[4])
    ap.add_argument("--limit", type=int, choices=range(MAX_PROFILES + 1), default=MAX_PROFILES)
    a = ap.parse_args()
    repo = a.repo.resolve(); out = a.out
    if out.is_symlink() or out.resolve().is_relative_to(repo) or out.exists():
        raise SystemExit("new external queue directory required")
    commit = stage.git(repo, "rev-parse", "HEAD")
    jobs, receipt = plan(repo, commit, a.limit)
    out.mkdir(parents=True, exist_ok=False)
    for job in jobs:
        _write(out / job["job"], job["spec"])
    if jobs:
        _write(out / "queue.json", {"schema": QUEUE_SCHEMA, "jobs": [{"job": job["job"]} for job in jobs]})
    _write(out / "discovery.json", receipt)
    print(json.dumps({"status": "QUEUED_ATTEMPT_ONLY" if jobs else "HOLD",
                      "queued": len(jobs), "canonical_sites": receipt["canonical_sites"],
                      "queue": str(out / "queue.json") if jobs else None,
                      "production_activation": False, "visual_approval": False}, ensure_ascii=False))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Discover exact existing Godot trade-good profile attempts for Vibe's common batch.

Standalone planner only: does not schedule, generate, approve or register assets.
No imported Roblox sources. Unchanged originals remain in their existing slots.
"""
import argparse
import json
from pathlib import Path
import subprocess

import vibe_goods_adapter as goods
import vibe_native_batch as batch
import vibe_native_job as native


def discover(out: Path, source_commit: str):
    out = out.resolve()
    if out.is_relative_to(native.ROOT.resolve()):
        raise ValueError("external staging directory required")
    actual = subprocess.check_output(
        ["git", "-C", str(native.ROOT), "rev-parse", "HEAD"],
        text=True, timeout=10).strip()
    if actual != source_commit:
        raise ValueError("source commit is not exact checkout HEAD")
    out.mkdir(parents=True, exist_ok=False)
    rows, jobs = [], []
    for good in sorted(goods.GOODS):
        row = {"good": good, "kind": goods.KIND, "production_activation": False,
               "visual_approval": False}
        job = {"schema": native.SCHEMA, "platform": "godot",
               "kind": goods.KIND, "good": good}
        name = "goods_" + good + ".json"
        path = out / name
        try:
            key, scope = batch.job_key(job, path, source_commit)
            # Existing specialist proves exact adopted original, direct catalog,
            # Godot runtime resolver, profile source, and committed GLB bytes.
            if (scope.get("good") != good
                or scope.get("runtime_path") != "res://assets/goods3d_glb/" + good + ".glb"):
                raise ValueError("unexpected direct runtime slot")
            row.update(key=key, runtime_sha256=scope["runtime_sha256"],
                       runtime_path=scope["runtime_path"],
                       slot_scope_sha256=scope["slot_scope_sha256"])
            if scope.get("profile") is None:
                row.update(status="NO_CHANGE", reason="NO_EXACT_INSTALLED_REPAIR_PROFILE")
            elif good == "gum_arabic" and scope["profile"] == goods.PROFILE:
                with path.open("x", encoding="utf-8") as f:
                    json.dump(job, f, sort_keys=True, separators=(",", ":"))
                jobs.append({"job": name})
                row.update(status="QUEUED_ATTEMPT_ONLY", reason="EXACT_EXISTING_CARGO_PROFILE")
            else:
                raise ValueError("unreviewed trade-good recipe; no automatic routing")
        except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as e:
            row.update(status="HOLD", reason=str(e)[:260])
        rows.append(row)
    queue = {"schema": batch.QUEUE_SCHEMA, "jobs": jobs}
    # The existing batch rejects empty queues; caller must not invoke it
    # when count is zero. No second queue format or separate worker.
    with (out / "queue.json").open("x", encoding="utf-8") as f:
        json.dump(queue, f, sort_keys=True, separators=(",", ":"))
    result = {"schema": "sea-ledger-vibe-goods-discovery-v1",
              "source_commit": source_commit, "rows": rows, "count": len(jobs),
              "queue": "queue.json", "production_activation": False}
    with (out / "discovery.json").open("x", encoding="utf-8") as f:
        json.dump(result, f, sort_keys=True, separators=(",", ":"))
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--source-commit", required=True)
    a = p.parse_args()
    print(json.dumps(discover(a.out, a.source_commit), sort_keys=True))


if __name__ == "__main__":
    main()

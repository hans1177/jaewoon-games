# Interior specialist registration (source-only proposal)

Stacked on #22709. No shared file modified by this branch. Optional common
Vibe job schema (no new queue/schedule):

```json
{"schema":"sea-ledger-godot-vibe-job-v1","platform":"godot",
 "kind":"interior_stage","site":"antwerp_cabinet","lod":"both","atlas":false}
```

The existing `vibe_interior_adapter.identity(job, jobpath, source_commit)`
and `run(job, jobpath, out, report, key, timeout)` share the native batch adapter
pattern. Verified current committed source, exact canonical site/port/record,
producer hashes, runner version, and existing approved atlas only when requested.
The runner may set the trusted `SEA_LEDGER_GODOT` executable environment variable
(default `godot`); job JSON cannot specify arbitrary paths or commands. A
non-4.3 or unavailable runtime produces a HOLD with no child generation or
asset write. The exact standalone producer is invoked only on the target engine.
Successful output remains a native fixture `REVIEW_HOLD`, never production approval.
Each `outputs` entry contains explicit candidate (.scn), SHA-256, size, LOD,
triangles, boxes and measured texture slots. The existing common
`candidate_records` / `reusable_artifacts` path already verifies relative candidate
bytes and manifest hash; no GLB parsing is used for this category.

## Minimal shared hooks (proposed, not applied)

In `tools/vibe_native_job.py`, `run` after schema check / `kind=job.get("kind")`:

```python
if kind == "interior_stage":
    from interiors import vibe_interior_adapter as interior
    interior.run(job, jobpath, out, report, interior.identity(job, jobpath, report["source_commit"]), timeout)
    return
```

In `tools/vibe_native_batch.py`, `job_key` after constructing `key`, before
the existing `if kind=="active_materials":` chain:

```python
if kind == "interior_stage":
    from interiors import vibe_interior_adapter as interior
    key.update(interior.identity(job, jobpath, source_commit))
elif kind == "active_materials":
    # existing branch unchanged
```

The existing worker fallback calls `native.run`; existing candidate re-use
handles this category without new output routing. In the existing prior-receipt
branch, immediately after successful artifact de-duplication and before the
existing active-slot retry guard, add the following category-local guard (same
history format, no paid retry or new mandatory check):

```python
if key.get("kind") == "interior_stage" and attempts.get(k,0) >= (2 if key.get("target_43") else 1):
    event={"event":"interior_retry_limit","run":run_id,"index":index,"key":k,
           "prior_receipt":previous["job_receipt"],"status":"HOLD",
           "reason":"bounded interior attempts exhausted; wait for changed source/runner"}
    results.append(event);history_append(path,history,event);continue
```

Successful candidate reuse remains first. Missing/wrong target runner is
attempted once per exact identity; a genuine target-engine failure gets at most
two attempts (existing queue re-submission, no infinite self-retry).
Other job kinds and existing workflow/CI are unaffected.

## Actual adapter proof (2026-12-29)

Real Python in the same disposable Git subset-catalog fixture with actual
committed canonical Antwerp record and the exact current native job source
Git blob `b932df4db315270983f6ad3fdb8f1ef23abf0143`.
Installed Godot `4.8.stable.official.6b1d9928d` correctly holds before a child
stage and creates no output. Unknown field, unknown site, non-boolean atlas,
and altered scheduled port identity all refused. Five actual guard checks pass.
#22709 separately proved standalone PC/mobile pack/reload in 4.8; the target
4.3 shared-adapter success path and whole game remain unverified.

## Canonical site discovery (new category-local entrypoint)

The existing common job/batch dispatch hooks described above are now present in
main. This optional category-local entrypoint connects exact committed canonical
site records to those hooks without requiring three hand-written job JSON files:

```sh
python godot-games/sea-ledger/tools/interiors/vibe_interior_queue.py \
  --out /tmp/sea-ledger-interior-queue
python godot-games/sea-ledger/tools/vibe_native_batch.py \
  --queue /tmp/sea-ledger-interior-queue/queue.json \
  --history-dir /tmp/sea-ledger-native-history --workers 1 --timeout 180
```

The new planner validates exact committed exploration and port catalogs, current
producer/adapter/dispatch files, unique canonical site identifiers and existing
profile-to-port mappings. It writes at most three standard `interior_stage` jobs
(both LODs, existing procedural recipe only), in a new external directory.
The optional common discovery caller can call
`discover(run, source_commit, repo, limit=3)`; it returns the standard job rows and
a discovery receipt and never runs a worker. Pass the remaining existing queue
capacity to `limit`. No new scheduler, build step, or worker is introduced; the
existing history and exact recipe deduplication remain authoritative.

Unsupported canonical sites are recorded as
`HOLD / NO_EXISTING_CANONICAL_INTERIOR_PROFILE`. They are **not** inferred to be
interiors; no new placement, model, runtime asset or registration is invented.
The actual gameplay exploration path remains unchanged. A target 4.3 worker and
independent visual/context review are still required before any adoption.

**Actual planner/worker evidence (2026-12-29):** nine existing source/catalog
files matched their exact current Git blobs (pinned main `fd73c932`, later head
`e06af9a5` unchanged for these nine). Committed full exploration and port
catalogs plus exact relevant scripts were materialized in a disposable Git
subset checkout, not the full game. Python CLI discovered 596 unique existing
sites, 181 ports, three canonical supported sites, and 593 other locations held.
Three-job queue, limited two-job queue (one deferred), zero-limit no queue;
dirty source, in-checkout output, existing output and repeated category hook
refused. The exact generated three-job queue was executed through the unchanged
common batch on locally installed Godot 4.8: 3/3 correct target-4.3 HOLDs before
producer invocation, 0 output assets; second identical submission 3/3 existing
bounded retry-limit HOLDs. No visual proof, target-4.3 native stage, active
placement or new registration claimed.

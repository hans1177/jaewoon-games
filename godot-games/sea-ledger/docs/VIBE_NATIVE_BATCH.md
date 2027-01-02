# Parallel Godot-only native asset production & measured recipe memory

This local executable pools actual existing Godot original asset recipes. No Roblox materials/geometry, additional CI gate, paid service, production registration/placement, or automatic visual approval. It does not retrain a model or rewrite project/engine policies.

## Queue and operation

Create a queue JSON containing paths to explicit existing `vibe_native_job.py` input JSON files (see VIBE_NATIVE_JOBS.md). Use genuinely authorized original/CC0 references; each job retains exact original bytes and provenance. Example:

```json
{
  "schema": "sea-ledger-godot-vibe-queue-v1",
  "jobs": [
    {"job": "./mallard_job.json"},
    {"job": "./cod_job.json"}
  ]
}
```

```bash
python godot-games/sea-ledger/tools/vibe_native_batch.py --queue /local/queue.json --history-dir /outside/repo/producer-history --workers 2 --timeout 900
```

- Only 1..4 worker slots, 1..64 explicit jobs, up to 900 seconds for a job (learned two-LOD replay shares the same time budget). Each worker runs the actual recipe; no shell command supplied by arbitrary input.
- Existing active-material job continues to invoke exact current native active-use capture/stager. It cannot add placement, override runtime observation checks, or manufacture a qualifying capture.
- Current independent supported birds: mallard (`wildduck`), Muscovy (`duck`) and exact-reference guineafowl. Fish cod, herring, mackerel invoke the current exact original known-reference fish builder per species (1 inner worker per fish so the outer pool controls concurrency). The fish builder verifies exact previously reviewed bytes, not general unknown anatomy. Unknown species/hidden-surface/volumetric-master requests stay HOLD under current dispatcher unless a real compatible recipe is installed and integrated.
- External staging only. Each run retains per-job originals/candidates/logs and immutable receipt paths. `history.jsonl` is append-only hash chained (sequence, predecessor, event hash), with one exclusive queue lock; corrupt history or stale interrupted lock is not silently rewritten. Keep logs and artifact directory intact. Files are not auto-pruned.
- Job identity is exact source/reference/recipe hash and semantic scope, not filename. Same-request duplicates are skipped only after verifying the prior receipt and actual candidate artifact hashes. Same-queue duplicates resolve after the producing job completes. Duplicate status never means visual approval.
- Each receipt and candidate hash stays separate from production activation (always false). An actual model can still remain HOLD visually or for hidden anatomy.

## Measured learning, not speculative training

The existing avian producer's own bounded retry generates real measured per-attempt receipts. The pool records exact reference, driver and implementation source SHA, failed parameters/issues, and successful candidate SHA. To verify/rebuild a learned candidate, include `"replay_learned":true` on a repeated exact same job. The runner only accepts prior actual validated per-attempt receipts where each known repair reason exactly follows previous real measured issues and a final successful output. It replays the exact successful repair pass/reason with the actual producer, independently re-reads measured receipt/GLB topology/triangle/joints/motions and demands byte-identical output SHA, rather than rerunning known failed parameter. If prior outputs disappear but original immutable learning receipts remain valid, the runner also tries the exact learned replay when possible. Unknown parameters, altered source/reference or master-derived profile cannot borrow a recipe from another version or image; held outcomes cannot become training successes. A version/source change makes a different job identity and starts fresh measurements.

This is deterministic **measured recipe memory**. It is not training neural weights or claiming AI learns invisible anatomy. New missing species still require genuinely implemented species recipes and actual additional reference/visible/hidden review. Existing master-first producer upgrades need separate scoped integration and proof before being called through this learning path; no silently substituting PC/mobile from an unverified master.

## Actual isolated execution

Exact current ninth-batch merged V11 native avian implementation blob `bef553b5286d6c51ed7143cae6e3e4ed70d61a56` and original cod generator blob `bc9b2dfc9ddc85c52ee358767939187b8e2e39ae` executed from independent generated reference sources. Mallard & cod used two outer workers with overlapping real wall-clock execution; cod produced exact reviewed SHA `c17a2b100de20b50e421abe7305566a1968d344a120b778b9af13bdeb6b7145d`, 1,724 triangles, 18 joints. Mallard output PC10,844/mobile4,400 triangles, 58 joints and 14 original clips each; initial repair-pass0 failed measured `clip continuity` in each LOD and actual pass1 succeeded.

An actual learned re-run of the same exact image/source skipped prior failed settings for each LOD, directly executed pass1/reason `clip continuity`, and reproduced exact successful PC SHA `3c2cd65a65b9c7d5d3fc4930f8312401f1d681f02574798acabc91610434c13f` and mobile SHA `11138ed9345685bfe2beeac6275c63b782f97c8157c216194ebe8d2de3dd9441`. Cod duplicate verified and skipped. No extra production placement, fees, or CI. Review-only stage result, not native visual or full game activation proof.

# Existing trade-good Vibe specialist (source-only)

The current game catalogs contain 122 Goods, 122 fallback model map entries and
110+ directly adopted runtime models (prior exact source audit). The existing
TripoSR generator, comparison/scoring, adoption and coach tools already exist.
This does **not** duplicate that pipeline, regenerate trade art, replace the
round display pedestal, or change the shop, economy, game save or placement.

The missing part is automatic dispatch of a known exact original material
repair recipe through the common Vibe receipt/history interface. This opt-in
adapter accepts only the four project originals with adopted exact per-file
metadata/rights currently recognized by `vibe_active_stage.committed_provenance`:
apple, potato, milk, gum_arabic. It requires the direct committed Godot
GoodIcon route, current canonical record/map, exact GLB bytes, source proof,
and recipe identity. It is a source-route proof, not live observation.
Only gum_arabic SHA256 fe3fad97557ed2948b232cc8b85454ffa2d265487f9b19a9edf9e6e6eb715d0b
can dispatch the existing `cargo_material_profile.py` recipe
`gum_arabic_original_v2`. Other exact originals are terminal NO_CHANGE with the
existing batch-compatible manifest; there is no unreviewed blanket recolor.
No Roblox source intake, free model download, paid API, new schedule, or
mandatory CI.

Example existing Vibe job after optional shared registration:

```json
{"schema":"sea-ledger-godot-vibe-job-v1","platform":"godot",
"kind":"goods_profile","good":"gum_arabic"}
```

The adapter invokes only the installed profile, in the existing local subprocess
deadline, external output directory. It independently verifies the unchanged
original BIN prefix/mesh/data arrays/material metadata, exact four semantic
resin base-color image redirections, original texture/view lists, sampler
properties, output receipt SHA/size, all changed embedded image hashes, and
triangle/topology equality. Current static trade-good budget remains 12,000
triangles. All resulting candidates retain REVIEW_HOLD; no visual/commercial
approval or adoption. Output candidate/manifest paths and exact hashes reuse
the common batch's existing deduplication path. NO_CHANGE manifest rows carry
the same runtime path and slot-scope hash. Its existing active-slot retry guard
limits exact failed jobs to two attempts, and accepted unchanged/candidate
receipts are reused first. No new manual queue or editor workflow.

## Actual current-source test (2026-12-29)

Disposable Git test fixture containing only required current source files
retrieved from repo commit `1ec198c7393b36715cf8301b6b8b2f9cd2e78e66`
(the relevant GLB, per-item metadata, canonical catalog, GoodIcon source,
profile and provenance tool blobs matched the current main versions).
No original production files changed.

* Gum source 1,165,736 B, SHA256 fe3fad97557ed2948b232cc8b85454ffa2d265487f9b19a9edf9e6e6eb715d0b.
  Existing recipe through adapter local run 0.932s; candidate 1,415,564 B,
  SHA256 77b4bc341fa4ab0eff15fb64cfa1fd136f4e1ea57cb8f9586ce10ca89983f064.
  Same 8,412 triangles, exact original geometry/UV/normals/indices and binary
  retained, exactly four base-color material changes. **+249,828 bytes**:
  original texture data deliberately preserved, no size optimization.
* Actual existing GLB checker, installed Godot **4.8.stable.official.6b1d9928d**,
  isolated headless GLTFDocument: before/after both pass; 7 meshes and materials,
  8,412 triangles, zero degenerate faces, UV/normals surface coverage 1.0,
  dimensions .82 × .36 × 1.07, PBR albedo/normal/orm 7 each, max texture 256.
  Texture count 21→25, no new geometry. No visual benefit, real device,
  target 4.3 or game test asserted.
* Exact apple original SHA256 a08c344f36745bb0fe4acb360a7fc5b158202b68d0c09607c24794bc7c70e867:
  0.026s terminal retain, no producer output; unknown item input refused.
* Byte-identical embedded image check in four existing project-original GLBs
  found no exact duplicate maps, so lossless duplicate-image compression
  was not implemented or claimed.

Review HOLD: actual material color result exists, but the size increase and
lack of target 4.3 visual improvement evidence preclude game replacement.

## Minimal common hooks (proposal only, not applied)

In `tools/vibe_native_job.py`, after schema check / `kind=job.get("kind")`:

```python
if kind == "goods_profile":
    import vibe_goods_adapter as goods
    goods.run(job, jobpath, out, report, goods.identity(job, jobpath, report["source_commit"]), timeout)
    return
```

In `tools/vibe_native_batch.py`, in the existing `job_key` branch chain:

```python
if kind == "goods_profile":
    import vibe_goods_adapter as goods
    key.update(goods.identity(job, jobpath, source_commit))
elif kind == "active_materials":
    # existing branch unchanged, or insert as elif around existing specialist hooks
```

The existing worker fallback calls native.run. Current common candidate/manifest
verification and slot-scope retry limit already support this receipt; no
extra shared edits needed. Target-engine native visual evaluation, whole game
and activation remain unverified and out of scope. No binary is committed.

# Source-bound recipe lookup — optional review utility

Existing `goods3d_gen.py` legacy PRIOR is keyed by good ID and front-score only. RGB source adapter #22405 correctly disables it. This separate read-only utility lets a future caller **reuse an exact reviewed recipe** without turning front score, prior failures or missing evidence into approval. No producer, model, global history, params/catalog, runtime or CI is changed.

## Current context and record schema

Construct context from the **current actual** approved input, selected producer, model and execution environment, not a stored historical guess:

- `good_id`, `source_sha256`, `mask_sha256` (approved manual mask file bytes SHA256, or SHA256 of exact alpha bytes for an independently approved border preview), `rgba_pixel_sha256` from the source adapter, `matte_method`.
- `producer_git_blob`, `adapter_git_blob` exact Git SHA-1; e.g. reviewed #22405 candidate producer d6d489d83dd37366640eccba3e7603bc588427c2 and adapter 92d100ee1cd5c134b7893cbe181a6c842192c886, only if actually used.
- `model`: exact `id`, weights file SHA256, config file SHA256.
- `generation`: mc_resolution, smooth, max_tris, texture_px, project, SHA256 of actual roughness/profile source and exact hints data. Missing hints should have a deliberately documented canonical empty digest, not an unknown value.
- `packages`: python, pillow, numpy, scipy, torch, trimesh, xatlas versions, actual tsr_source_commit Git SHA. `package_profile_sha256 = digest(packages)` using helper canonical JSON. Any unknown package or source hash means HOLD rather than invent a version.

Record `schema=goods3d_reviewed_recipe_v1`, `context` exact above, `recipe={fg,strip:false}`, `candidate_glb={path,sha256}`, review object with decision, reviewer, kind, engine_version, views, fixture_only. Only explicit `decision=ACCEPT`, named reviewer, kind=actual_native_four_view_192 and fixture_only=false can be considered. Each front/left/rear/right view has explicit decision ACCEPT and separate full PNG and crop192 PNG refs, each {path,sha256}; crop exactly192x192. All files must still exist under supplied evidence root and hash-match, four angles cannot reuse same image. Candidate GLB must have valid header/JSON/BIN and at least one position primitive witness. Human visual inspection and actual native-render attestation are required; file validation cannot itself prove the scene shown was really rendered or commercially acceptable.

Use `python3 recipe_memory.py current_context.json reviewed_records.json /path/to/evidence_root`. The utility only prints REVIEWED with recipe/receipt SHA/candidate SHA or HOLD with reason. It never saves history, generates a model, chooses a winner by score or modifies a game file. Identical canonical receipts deduplicate; exact matching HOLD/FAIL/REJECT blocks that same recipe; conflicting positive recipe/output bytes also HOLD for reviewer judgment. Do not append synthetic positive records or auto-accept a preview.

## Actual negative evidence and optional CPU checks

All eight exact first8 source records remain HOLD (#22405); no reviewed alpha, no model run, no verified actual positive four-view receipt. Prior native cloth PBR (#22389), cinnamon (#22398), beer (#22404) commercial review HOLD likewise must not be reused. The original source receipt blobs/PR heads are listed in receipt.json. Obtain those exact JSON files without edits, under the test filenames, and run `python3 checks.py /path/to/exact_negative_json_dir`. 72 CPU checks passed. Synthetic fixture-only triangle and plain colored PNGs test the schema and guard paths, explicitly not actual render or producer output; default CLI cannot accept them. The optional fixture-only argument exists only for isolated test code.

This PR is deliberately a source-only independent utility, not wired into production producer. Next adoption requires supervisor review and first real verified positive record; none exists here.

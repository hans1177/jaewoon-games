# Sea Ledger Godot-only Vibe jobs

This is an **executable local staging dispatcher**, not a game registration workflow. It does not place anything in the game, modify production assets, write to Roblox, import external geometry/motion, perform paid AI calls, or grant automatic visual approval. It uses real producer recipes rather than fake placeholder outputs. The existing game source and active-use material stage remain authoritative. Existing mandatory deployment checks are unaffected; no new workflow/CI gate is added.

## Run

From the repository checkout:
```bash
python godot-games/sea-ledger/tools/vibe_native_job.py --job /absolute/local/job.json --out /absolute/new/review-directory
```
Output must be a new directory outside the repository. Job paths are relative to its JSON unless absolute. Each recipe logs real command execution. The default 900-second timeout is a hard run budget; avian recipe has at most 3 measured attempts per LOD. Set a smaller `--timeout` when appropriate. The dispatcher writes `job_receipt.json`, source commit and recipe SHA, exact output hashes, and per-LOD metrics. No network dependencies are installed automatically. The Python bird recipe needs the species producer's documented local open-source scientific/image modules; guineafowl needs numpy/scipy/scikit-image/Pillow/fast-simplification. Use a local venv/dependency installation.

### Existing already-visible asset materials

```json
{
  "schema":"sea-ledger-godot-vibe-job-v1",
  "platform":"godot",
  "kind":"active_materials",
  "active_receipt":"actual_runtime_capture.json",
  "active_receipt_sha256":"<exact actual capture SHA256>",
  "soft_normal_review":false
}
```
The existing `vibe_active_stage.py` refuses synthetic, headless fixture or stale-source receipts. The dispatcher cannot override those conditions. Output candidates are material-only review; no game placement. Actual main-game observation is required, not the mere existence of a model file. See VIBE_ACTIVE_USE.md for capture details.

### Explicit missing knowledge production attempt
```json
{
  "schema":"sea-ledger-godot-vibe-job-v1",
  "platform":"godot",
  "kind":"missing_knowledge",
  "species":"wildduck",
  "reference":"approved_three_view.png",
  "reference_sha256":"<exact SHA256>",
  "reference_origin":"generated_original",
  "reference_proof":"<actual source/review record>",
  "reference_review":"approved_for_attempt"
}
```
Only use a genuinely authorized original/user-owned/CC0 source and record the actual source/review record. The dispatcher records intake approval, not assertion of commercial quality. `species` explicitly identifies the missing knowledge subject; no knowledge entry or spawn is created by the dispatcher.

Current executable recipe routes:
- `wildduck` and `duck`: the independent avian CLI `tools/birds/build_birds.py`, both LODs, up to 3 measurable retry attempts. Requires that producer and its companion source be installed. The dispatcher independently re-reads the actual GLB v2 header, triangles, joint count, 6 essential animation names, and SHA. READY means ready **only for native visual review**, not visual pass.
- `guineafowl`: exact independently generated three-view reference SHA `acf13c0708386cc6d3bb9811e1091a0095d7f4a689a920706e48fc68c0029122`; fixed species-specific original SDF/photo-bake recipe V3, both LODs. It is **known visual HOLD**, not a generalized reference parser/retry. Actual isolated Godot4.3 reference checkpoint archived separately, folded feather overlap and casque remain imperfect.
- Any unsupported species/domain, or missing executable/dependencies, stays HOLD with reason. Fish, clothing and additional bird recipes may be attached only once their actual runnable source and truthful output receipts are available. No fallback to a different species or fabricated success.

`READY_FOR_NATIVE_VISUAL_REVIEW` is measured candidate readiness, `REVIEW_HOLD` is held candidate(s), `HOLD` is blocked, and `NO_CHANGE_OR_HOLD` means active stage produced no changes. All receipts record visual_approval=false, native_render_verified=false, production_activation=false. Native Godot visual/animation review is still separate; numerical fit is not artwork judgment. Preserve the original and compare actual native PC/mobile views before promotion through established review.

## Production evidence

A local temporary Git checkout with the actual independent avian producer V10 ran a full mallard job automatically: PC 11,036 tris and mobile 4,496 tris; 58 avian joints and 14 authored animations each; attempt 1 of 0..2 passed producer measurable checks for both (2 attempts per LOD); independently re-parsed GLBs passed budget/motion/hash checks. No native visual or live deployment claimed by this dispatch run. Known unsupported subject, wrong reference hash, Roblox platform and synthetic active-use fixture all returned HOLD. Standalone guineafowl V3 had PC 11,308/mobile 5,290 tris, 40 joints, 14 own clips; still visually HOLD and not activated.

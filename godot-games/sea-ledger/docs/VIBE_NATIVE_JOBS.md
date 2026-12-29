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
- `turkey`: independent galliform **rig recipe only** for the existing canonical hunting slot. Requires exact original side-left/front-upper-right/dorsal-lower-right PNG and approved-for-attempt intake. The existing dispatcher produces a source-bound JSON hierarchy/12 clip recipe in external staging, status REVIEW_HOLD; no GLB, geometry, skinning, source-semantic approval or runtime placement. Batch deduplicates the exact retained source+profile+layout-scorer+catalog+recipe hashes. Do not substitute the waterfowl mesh. The optional `python godot-games/sea-ledger/tools/birds/galliform_turkey.py --structure-proof` checks normalized authoring math only (79 joints, 780 sampled frames, 12 clips; finite transforms, foot targets and nominal root-matched stance). No image needed for that synthetic proof, and no output asset is created. The actual turkey geometry/skin/native adapter and real source proof remain missing.\n- Any unsupported species/domain, or missing executable/dependencies, stays HOLD with reason. Fish, clothing and additional bird recipes may be attached only once their actual runnable source and truthful output receipts are available. No fallback to a different species or fabricated success.

`READY_FOR_NATIVE_VISUAL_REVIEW` is measured candidate readiness, `REVIEW_HOLD` is held candidate(s), `HOLD` is blocked, and `NO_CHANGE_OR_HOLD` means active stage produced no changes. All receipts record visual_approval=false, native_render_verified=false, production_activation=false. Native Godot visual/animation review is still separate; numerical fit is not artwork judgment. Preserve the original and compare actual native PC/mobile views before promotion through established review.

## Production evidence

A local temporary Git checkout with the actual independent avian producer V10 ran a full mallard job automatically: PC 11,036 tris and mobile 4,496 tris; 58 avian joints and 14 authored animations each; attempt 1 of 0..2 passed producer measurable checks for both (2 attempts per LOD); independently re-parsed GLBs passed budget/motion/hash checks. No native visual or live deployment claimed by this dispatch run. Known unsupported subject, wrong reference hash, Roblox platform and synthetic active-use fixture all returned HOLD. Standalone guineafowl V3 had PC 11,308/mobile 5,290 tris, 40 joints, 14 own clips; still visually HOLD and not activated.


## Exact latest V11 and high-detail original limits

The latest tested independent avian source is #22612 commit `7bdae8576a38d3893bcef052462c04cfa83ccf42`; implementation SHA256 `fbb29e7879b35b194e86c3a310ce25a359d75831c464e6178fe229e891c65ab9`, wrapper SHA256 `d6a1e7caddab426d82281202c957487cf7d609fadedeed18fe22d431e452a710`. Dispatcher validates every successful producer-attempt receipt's exact implementation, original reference, species, LOD, output hash and measured issue list. Real latest mallard: PC 10,844/mobile 4,400 triangles, 58 joints and 14 own clips each, 2 attempts per LOD, output hashes `3c2cd65a65b9c7d5d3fc4930f8312401f1d681f02574798acabc91610434c13f` and `11138ed9345685bfe2beeac6275c63b782f97c8157c216194ebe8d2de3dd9441`. No new production claim.
- Original reference bytes retained in staging separate from model outputs; exact source panel bounds and reference-projection/pose/UV/analytic contact metrics preserved in attempt receipts.
- Rest mesh topology measured directly on actual GLB triangles with position quantization 1um. PC welded boundary edges 1080/mobile 572; nonmanifold 0, degenerate faces 0, invalid/missing normals 0 for both. Feather membranes intentionally open. This is edge incidence only; no self-intersection/solid volume/closed body/physical-print validation, no claim of 3D-printable geometry.
- Standard `requested_quality:"game_candidate"` permits real game-model attempts. `requested_quality:"volumetric_master"` currently HOLD explicitly: no measured high-detail master recipe exists. Three views (side/front/dorsal) cannot establish rear or ventral surfaces. Request actual rear/underside images, preserve original, and implement validated multi-view solid/master production before producing derivatives. Do not claim unseen surfaces are accurate. This is tested as an explicit HOLD, not an automatic downgrade.
- No mandatory CI or game release gate added.

## Optional static volumetric master geometry review (original benign animals only)

```bash
python godot-games/sea-ledger/tools/vibe_volume_review.py --asset /local/original-animal-master.glb --domain animal --expected-sha256 <actual-SHA256> --out /local/new-master-review.json
```
For an avian master use `--domain avian`. This optional read-only mesh measurement is not a print instruction, new mandatory CI, or asset generation. It measures actual rest geometry: welded boundaries/nonmanifold edges, degenerate faces, normal values/opposition, oriented edge consistency, connected shell signed volume, and **bounded obvious noncoplanar** triangle-pair intersections. It rejects articulated/morphing or unbaked/instanced mesh transforms as static master candidates. It does not measure physical thickness, infer missing geometry, prove no intersections (coplanar/tangent/shared-contact/nesting not covered), or certify a printer/material. Even a clean static result only earns TOPOLOGY_REVIEW_READY, never physical-print approval or production activation.

Measured local test: closed, outward-oriented tetrahedron 4 triangles, signed volume 1/6 m³, no detected defects = TOPOLOGY_REVIEW_READY; open tetra (3 boundary edges), reversed tetra (−1/6 m³), degenerate face, nonmanifold duplicate (3 edges), and two crossing shells (3 proper triangle-pair hits) all HOLD. Actual latest V11 mallard PC/mobile game meshes both HOLD as static masters: open feather membranes, 1080/572 boundary edges, opposed face normals and proper noncoplanar intersections. Mobile bounded scan completed (12,193 precise candidates, 1082 proper pair hits); PC partial scan stopped at 2,000,000 broad comparisons (16,580 precise candidates, 1288 hits, incomplete). These are geometry diagnostics from the actual GLB, not visual approval or a claim all such overlaps are incorrect in game animation.


## Existing active beast, exact trade-good profile, outfit adoption and repair planning

The previously standalone specialist contracts are now installed in the existing
dispatcher. `active_beast` requires the original full actual main-play observation,
an exact committed Godot model/source/texture/rig bundle and species-specific
recipe identity. The existing dog has a head texture and matching mapping but
its exact original head PNG is absent; the adapter retains the original and
records a precise HOLD. It does not reconstruct an original from the baked
texture or import Roblox assets. Changed reason-specific committed recipes can
make one external candidate only when original sources and local dependencies
are present. The history reuses an exact complete candidate bundle or NO_CHANGE,
retains an exact measured HOLD as HOLD (not success), and refuses an identical
retry, including tampered staged files. A changed source/recipe/runner identity
can be newly scheduled. See `tools/beasts/VIBE_ACTIVE_BEAST.md`.

`goods_profile` is the existing exact project-original GoodIcon route, not an
actual observed play receipt. The current known gum Arabic material profile can
produce a review-only candidate without changing geometry/binary prefix; exact
apple, potato and milk remain NO_CHANGE. It is not a new all-goods generator
or runtime approval. Common history verifies the exact slot/hash and candidate
receipt and retains the existing bounded active retry limit. See
`tools/goods3d/VIBE_GOODS_PROFILE.md` (the hook proposal is now installed).

`tools/people/outfit_adopt.py` is an optional consumer of the existing exact
active_outfit batch receipt. It requires the actual target Godot 4.3 and an
already prepared external disposable project; no actual target-engine adoption
is asserted. It compares exact existing role bindings/pose, keeps original
overlap HOLD and exports an external review-only texture bundle only when the
native comparison succeeds. No new live route or production apply.

`tools/vibe_repair_queue.py` uses the same hash-chained common history and
current explicit candidate queue to create at most one bounded changed-input
repair plan. It does not invent a new model, use a different producer, retry
an unchanged deterministic HOLD or execute a second repair lineage. The caller
must execute the emitted exact standard queue using the existing common worker.
No new scheduler or automatic live activation is introduced. The four modules
are callable; only the beast/goods hooks are added to the common dispatcher.
The optional outfit adoption and repair planner need their exact existing
history/current source/runner inputs; their autonomous scheduling remains
separate from this source-only composition.

## Canonical original folder discovery and source-bound turkey geometry (review only)

The same common worker accepts `--discover --history-dir <external-dir>`.
It scans direct-child `tools/birds/references/*_reference.png` and
`tools/fish/references/*_reference.png` in the current exact committed
checkout, pairs each with exactly one canonical receipt, verifies source
bytes/Git blob/origin and existing specialist route, skips existing exact
runtime models, and emits ordinary bounded jobs automatically. Missing
receipt, unsupported species, uncommitted/tampered input, or ambiguous
authority is HOLD, not a generic fallback or a live game placement.
Existing ledger dedup verifies final and retained review artifacts.
Maximum 256 entries/family, 64 jobs, 4 workers; no new schedule, paid API,
or mandatory check. An original producer must supply the provenance sidecar
automatically. This is the common queue intake, not a new worker.

The canonical turkey original (1536x1024; SHA-256
`1ba8495d0e1ce8c1c9b597989842a73d582f5bef65c1ebf0151c628100fcca24`)
is measured as three distinct components, no destructive half-image crop.
The specialized candidate builds a continuous silhouette loft with source
texture, independently articulated folded feathers, fused skinned leg chains,
79 galliform joints and 12 clips. Both authored LODs stay below current
16k/6k triangle budgets. The actual 4.3 headless pose probe is
`tools/birds/turkey_native_motion.gd` (copy into a disposable fixture project
alongside `turkey.glb` and `turkey_mobile.glb`; execute with the exact official
Godot 4.3). It is not a real renderer or full game. Actual prior native
foot-contact evidence is hash-bound to the exact baseline GLB; one repair
changes only Walking/Running animation sampling 33 -> 97 keys, retains
baseline bytes and records the result. The exact post-repair contact
measurements and visual wing deployment defect remain HOLD. No blind replay.

The current runtime already knows `turkey` in 37 hunting ports and checks
model existence at `res://assets/animals/turkey.glb`; do NOT copy a review
candidate there. The candidate receipt reports that existing mapping only.
The producer never writes game assets, readiness data, or arbitrary spawn
locations. Three views are not a complete reconstruction of the unseen
rear/ventral anatomy. Real mesh flight visuals still fail; specialized
dorsal corrective morph and exact native/render approval are needed before
any registration. The existing 768x512 rig-only route remains unchanged.

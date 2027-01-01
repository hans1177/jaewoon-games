# TripoSR face generation — CPU review adapter

Purpose: generate an **independent** watertight 3D head mesh from a source front view rather than merely projecting colors onto a generic scalp. This is a manual review stage, not game registration, rigging, approved face quality, or a replacement for existing humanoid motion. The single-view model infers hidden shape; it does not verify the source side/back. Original raw artwork remains immutable and local. No external inference API is called.

Upstream model/code: [TripoSR](https://github.com/VAST-AI-Research/TripoSR/tree/107cefdc244c39106fa830359024f6a2f1c78871), MIT; source code commit `107cefdc244c39106fa830359024f6a2f1c78871`. [Weights](https://huggingface.co/stabilityai/TripoSR/tree/5b521936b01fbe1890f6f9baed0254ab6351c04a), MIT, 1,677,246,742 bytes; exact LFS SHA-256 is pinned in adapter. DINO config only (no separate weights): `facebook/dino-vitb16` revision `f205d5d8e640a89a2b8ef0369670dfc37cc07fc2`, `config.json` stored as `dino_config.json`. Prepare the upstream directory from the pinned archive, with `tsr/` intact; no upstream binaries or weights are stored in this repository. Preserve upstream license notices. This adapter checks all upstream Python files and three model/config hashes, then operates offline with tensor-only load. It uses a local scikit-image CPU marching-cubes adapter to avoid a CUDA/torchmcubes build. Input must be a whole, neutral gray source crop. Clipped/ambiguous background sources are held.

Tested environment: Python 3.12, PyTorch 2.6.0+cpu, NumPy 2.3.5, SciPy 1.17.0, Pillow 13.0.0, scikit-image 0.26.0, trimesh 4.0.5, transformers 4.35.2, huggingface-hub 0.36.2, OmegaConf 2.3.0, einops 0.7.0, imageio 2.39.0. The scoped exporter compatibility patch handles NumPy 2.x `ptp` removal. Use an isolated environment; do not modify global dependencies.

Example (from this directory):

```sh
python reconstruct_face.py --source /local/shield_face_neutral_reference.png \
  --source-sha 92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd \
  --crop 0 0 724 724 --upstream /local/TripoSR --weights /local/weights \
  --out /local/shield_face_review --resolution 128 --threads 5
```

`--resolution 256` increases mesh resolution. Identical source/crop/model/code/resolution and verified output/input hashes skip regeneration. A different candidate needs a new output directory. Shape is stored in model coordinates; Blender glTF orientation must be corrected for review or retargeting. No asset approval or API credentials are requested by this tool.

Actual result: independent 128 crop from the approved raw reference produced 17,713 vertices / 35,422 triangles, watertight, exact GLB SHA `cffd3e9c8909f88fc617066e71ee3c6420fade09583b32541d723da8c79bba47`, 24.49s CPU in final portable call. Earlier independent replay verified byte-identical output. 256 exploratory run (same pinned model, cached latent) 73,655 vertices / 147,298 triangles, watertight. Soft-light actual render had real hair locks and clearer silhouette but still visible face texture artifacts; original source texture projected only on evidenced frontal vertices in a separate review trial. **Not commercial quality, not rigged, not game-ready.** Source-oriented atlas, face morphology, retargeting and low-poly near/far variants remain separate work.

## Exact shield profile automatic correction chain

`run_face_pipeline.py` composes the actual geometry adapter, lossless GLB→PLY conversion, automatic iris landmark extraction, Blender UV unwrap/repair, independent C++ triangle raster, source-visible 2048² atlas bake and four-direction actual Blender renders. `shield_face_profile.json` pins the exact proven shield source, generated geometry and landmark receipt. `multiview_stage/auto_bake.py` and sibling tools are included. This exact-profile stage is not yet a generalized unbounded portrait processor. Other sources need a separately validated profile; no silent source substitution.

Use the same isolated Python environment and Blender **4.3.2** plus g++. In the command below, the stage SHA is obtained from the checked-out stage file (the pipeline records every sibling script hash and verifies the recorded bake receipt against them):

```sh
python run_face_pipeline.py --profile shield_face_profile.json \
  --source /local/shield_face_neutral_reference.png \
  --upstream /local/TripoSR --weights /local/weights --out /local/shield_face_auto \
  --bake-stage multiview_stage/auto_bake.py \
  --bake-stage-sha "$(sha256sum multiview_stage/auto_bake.py | cut -d' ' -f1)"
```

An exact 256 CPU geometry call produced the same GLB SHA `43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38` as the prior exploratory run, in 48.87s from model load through geometry export. The PLY material/geometry/face array round trip was byte-exact. Automatic front receipt SHA matched the earlier proof. Portable renderer baseline content is pinned across output directories: only the irrelevant `meshes[].extras.file_path` metadata is excluded from comparison; all JSON fields and binary payload otherwise match. Full composed run automatically reused the verified geometry and landmark cache, built the corrected 2048 atlas and all eight actual same-light before/after images. Final candidate SHA `1a2db1b604f3ab06e4c48c04a30236d004177ffdca9266561224c85668e98169`; atlas overlap 0; 77.82% occupied source coverage; remaining texels use neural color, not invented source texture. Candidate is **HOLD for visible seams and quality**, not game-approved. The second identical invocation returned `PIPELINE_CACHE_HIT` with all 16 artifacts hash checked; no rebake. The proof covers this source only; no claim of general output quality, gameplay activation, approved rig or full autonomous queue.

## Four-view and ear correction successor

`run_face_fourview.py` adds optional exact-source 4-view/ear correction to the same independent geometry and UV preparation. It accepts the opposite-side reference from source-only PR #23519. In a fresh run, pass `--source <primary> --opposite-source <opposite> --upstream <pinned source> --weights <pinned weights> --out <new output>`. The pipeline reconstructs verified raw mesh, front landmarks and UV, and runs the 4-view atlas + local ear correction, without repeating obsolete 3-view material bake. If the exact four-view artifact is already available, use `--raw-mesh-glb <raw> --existing-fourview <fourview> --opposite-source <opposite> --out <new output>` to avoid regeneration. Default renders 3 actual views; optional `--no-render` for artifact-only replay. All stages and receipts are review only and scoped to the exact shield source, not a universal face approval.

Actual same-light 4-view, ear patch, and portable cached-mode execution were individually verified. The root successor wrapper then ran cached mode with these real artifacts, reproduced exact GLB SHA `9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342` and the following call returned FOURVIEW_PIPELINE_CACHE_HIT with exact output hashes. Fresh combined 4-view execution was not re-run following loss of transient UV/weights; previously the separate UV, 4-view, and ear stages ran successfully. The restored cached replay preserves the actual unchanged geometry and source-specific correction. Current candidate remains HOLD for visible contour details; not game registration or approval. The stage files are the exact source and receipts from review commit 985dbc31ac4fe2455bd80a12ff05a5d12c42c286.

## Unified maker, no duplicate face reconstructions

`run_face_maker.py` is the preferred single entry point for the current exact shield source. It selects the current 4-view path only (never rebakes the superseded 3-view texture), uses a source/geometry- and code-addressed cache, and serializes overlapping runs via a Linux flock. It adopts only exact hash-matching restored raw and 4-view models. When possible, adoption creates hardlinks rather than physical duplicate payloads; it verifies hashes on every invocation. New stage code creates a new output identity without changing the shared raw/four-view intermediates. If an exact raw head already exists but 4-view doesn't, the updated four-view route accepts it without reconstructing the head. Fresh geometry is used only when the raw cache is absent. This is an optional review tool for the exact shield profile, not a universal approval/automated game registrator.

Fresh mode: `python run_face_maker.py --source <primary> --opposite-source <opposite> --cache-root <work-cache> --upstream <pinned TripoSR> --weights <weights>`.

Recovery mode: `python run_face_maker.py --opposite-source <opposite> --cache-root <work-cache> --adopt-raw <exact raw GLB> --adopt-fourview <exact fourview GLB> --no-render`. Actual recovery-mode test produced exact ear-corrected SHA `9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342` without geometry or UV rebake. Two restored intermediates reused the same filesystem inodes as the source files (no additional physical model copy). Second call with no adopt arguments returned MAKER_CACHE_HIT, and all retained output hashes matched. Fresh combined path has not been rerun since the transient weight/UV reset. Prior geometry and independent UV/bake/ear proof remain available. No visual/game approval. Later face-smear and UV coverage corrections are separate review stages until their reusable source, receipts and actual visual proof are accepted.

### Optional validated skin/UV cleanup through the same entrypoint

The `--cleanup` option on `run_face_maker.py` runs the source-visible skin surface and 4096 conservative UV coverage stages on the already verified ear-corrected candidate. The current source must be supplied. It can adopt exact existing ear, skin and coverage artifacts with `--adopt-ear`, `--adopt-skin`, and `--adopt-coverage`; all model and archived receipt hashes are pinned. A later invocation without adopt arguments reuses the verified shared cache and stage output. No geometry/UV/ear re-bake is needed when those stages already exist. A fresh cleanup, when required, compiles the verified local raster and chart coverage tools and calls the underlying stages in an isolated output directory.

Actual integrated cache-mode run reproduced best review GLB `0c5865b0112ec3b1fa98d1bc72f3dcea120d6dc35024f2bd1902da4414a099ce`; next call returned CLEANUP_CACHE_HIT and MAKER_CLEANUP_READY. Individual skin and 4096 coverage stages were actually run and byte-replayed by the specialist. Full fresh wrapper not re-run to avoid duplicating these exact outputs. The actual enlarged render removed UV black pinpricks, but face color registration/shadows still HOLD. Rejected brow cosmetic/shape experiments are **not included or routed**. No model binaries, GPU model weights, gameplay, approval or APK changes.

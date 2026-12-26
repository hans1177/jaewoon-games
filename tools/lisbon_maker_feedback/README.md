# Lisbon private maker feedback — advisory-only, not canonical XP

Optional, read-only feedback consumer for the **existing Lisbon source maker**.
No additional queue, workflow, required CI, runtime integration, asset registration,
release authority or learning-credit writes. Existing central Vibe learning
motor and promotion rules are untouched. This is deterministic recipe
avoidance/remeasurement, not model retraining. Existing approved source is not
modified. Source files, raw proof meshes, rendered images, pose arrays and
assets are neither bundled nor uploaded.

## Exact source identity and preflight

The locally authorized 11-file source manifest is digest-pinned and every
original file is hash-checked; no network. The rig signature is the digest of
the measured 65-joint rest-signature declaration in the actual gait script;
the builder/diagnostic must still verify each runtime skeleton, as before.
The exact recipe identifier includes the current builder, gait, sync,
motion-controller, Godot project and measurement code bytes. The asset SHA
alone is **not** adequate: V4b and V4c have the same GLB but different motion
controllers. Recipe, source bundle, rig signature and category must all match
the reviewed advisory package. Hashes detect changes, not authorship; the
caller supplies the trusted, reviewed manifests/receipts and their explicit
digests. No trust is inferred from a caller-generated checksum.

Run optionally before another private generation; with separate paths for
each candidate:

    python3 maker_feedback.py \
      --builder /authorized/current/build.py \
      --gait /authorized/current/godot/gait.gd \
      --sync /authorized/current/godot/sync.gd \
      --motion /authorized/current/godot/verify.gd \
      --project /authorized/current/godot/project.godot \
      --measure /authorized/current/measure.py \
      --source /authorized/original/source \
      --manifest /authorized/source_manifest.json \
      --manifest-sha <reviewed SHA256> \
      --advisory ./motion_advisory.json \
      --advisory-sha <reviewed SHA256> \
      --category LOWER_SKIRT

- Exit 2 = exact prior measured failure or explicit visual rejection:
  avoid the unchanged recipe; revise and remeasure. No claim that another
  recipe for the same GLB fails.
- Exit 0 + REMEASURE_SAMPLED_CANDIDATE = prior narrow numeric result only;
  repeat measurements and independent visual/native review before further use.
- Exit 0 + NO_EXACT_EXPERIENCE = new identity, no reuse; generate and measure.
- Exit 0 + CONFLICT_REMEASURE = conflicting exact records, no reusable verdict.
- Exit 1 = bad/missing/tampered source or receipt; no advice.

The CLI prints structured advisory only. No source modification, no implicit
approval, no automatic equip, no XP, no bypass of current gates.
Visual verdict is separately supplied (HOLD or explicit REJECT); zero sampled
contacts never becomes visual approval. Synthetic rejection tests do not enter
the real advisory package.

## Actual prior results, narrow sample scope

| Candidate | Actual sampled checks | Contact pairs | Final fore/aft width | Worst frame change | Advice |
|---|---:|---:|---:|---:|---|
| V3 | 820 | 0 | 962.314 mm | 27.693 mm | remeasure, HOLD |
| V4 | 820 | 8,933 | 740.481 mm | 19.041 mm | avoid exact recipe |
| V4b | 820 | 83 | 756.393 mm | 31.429 mm | avoid exact controller |
| V4c | 820 | 0 | 756.393 mm | 31.691 mm | remeasure, HOLD |

V4c stopped width 21.4% narrower than V3, with worse worst-frame displacement,
so neither a visual nor a motion quality PASS. All records are HOLD; the V4
and V4b findings are **measured failures**, not fabricated owner verdicts.
V4b/c share exact GLB; separate recipe digests prevent contaminating one with
the other's observed result. Corrected candidate must be remeasured in the
existing maker, with actual visual/native review independently.

## Optional local reproduction

The existing private lowerwear fixture is required. Run `test_maker_feedback.py`
from the adjacent private scratch tree. It binds the exact existing V4c
feedback and independent V3/V4/V4b/V4c receipt SHA256, verifies the actual
source bytes and candidate GLB hashes, extracts bounded measurement summaries,
and exercises the actual CLI on four recipes. It tests mismatched source,
rig, category, recipe, duplicate records, conflicting evidence and synthetic
visual rejection. Output `motion_advisory.json` is only bounded metadata.
No raw source material is retained by the adapter. Tests are optional local
diagnostics, not a newly mandated merge/production gate.

## Optional automatic preflight before a private build

`run_skirt_candidate.py` wraps the same exact recipe preflight and invokes the existing authorized Blender builder only if the advisory does not reject that exact recipe. It takes the same arguments as `maker_feedback.py` plus `--output /absolute/unused_directory` and optionally `--blender`. It does not change the central Vibe motor or user game. It refuses existing output or source directory writes; actual source layout and hash pins are required. The generated receipt remains HOLD and requires fresh actual motion/visual measurement. It does not run a new required CI or automatically grant XP/register an asset.

Actual private runner recheck on the same exact authorized V4b and V4c source plus separate controller:
- V4b: exit 2, no output directory created, exact measured failure (83 contact pairs) avoided before Blender ran.
- V4c: exit 0, the existing Blender4.3.2 maker freshly executed and reproduced GLB SHA `7ce9064fc8c8273daaf04fe5f497af6a70e173329190456e212eca1063917a80`; result explicitly `PRIVATE_GENERATED_HOLD`, no production approval/XP. Although the GLB is identical to V4b, the exact control recipe differs; no failure verdict transferred between them. Re-test actual gait and visual quality.

## Optional native visual feedback (source-only)
The existing motion preflight remains unchanged. After a real isolated Godot renderer capture, run the optional Pillow-backed read-only helper with the exact reviewed record, source and delta archives, and original PNG:

    python3 native_visual_feedback.py --record female_native_review.json --record-sha <reviewed record SHA256> --source-archive <authorized source ZIP> --scene-archive <authorized delta ZIP> --screenshot <authorized original PNG>

The original native Windows 1280x720 measurements are **raster samples, not material albedo or a perceptual score**. Female hair median RGB [101,68,56] (290 sampled pixels), brow [204.5,200,192.5] (36); male hair [75,51,38] (374), brow [84,62,50] (105). Exact source ZIP, delta ZIP, scene member and PNG identities must match. Display-only tint preview requires separate exact override evidence; never confuse it with persisted source. No screenshot, binary or raw asset is in the repository. Use the existing authorized local files; no downloading or new dependency/CI requirement.

Observed material mismatch, angular skirt, fantasy cuff/bracer and dark neck seam produce source-specific work and the next required measurement (same camera/pose color regions, silhouette dimensions, source material/mesh identity, actual motion contacts and native raster comparison). These are reviewed observations, not automatic perceptual judgment. Preserve original source and baseline; any new source or altered capture requires a new independently reviewed record. Actual gameplay, visual approval, canonical XP, publishing and production registration remain outside this helper. Two actual local cases and eight wrong identity/override negatives were verified, no new required checks or workflows.

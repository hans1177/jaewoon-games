# Lisbon 1517 linen coif, V3 (source-only, PRIVATE_HOLD)

This package provides a deterministic **candidate-generation** CLI. It does not register, upload, publish, choose an avatar option, or change any game state. The candidate models a modest linen head covering for the exact female 65-joint head reference used by the prior fit diagnostic. It remains HOLD for historical, artistic, and integration review. No original model, texture from another asset, private posed geometry, binary output, or screenshots are included in this source package.

## Evidence and inputs

The historical reference family is a **plausible** 1517 Lisbon covering, not a reconstruction of an evidenced daily commoner's exact dress. [MNAA's Jorge Afonso-attributed Madre de Deus altarpiece, c. 1515](https://artsandculture.google.com/asset/jesus-christ-appearing-to-the-virgin-mary-part-of-the-madre-de-deus-altarpiece-0095/uAEF3DKBuI_MSg) is a contemporary local religious context, not a street costume survey. [James H. Sweet's historical discussion](https://jameshsweet.com/wp-content/uploads/2019/03/sweet-mutual-misunderstandings.pdf) describes head scarves for women in sixteenth-century Lisbon, with later comparative visual material. Existing owner Portuguese female French-hood variant is independent. No assumption that every woman in Lisbon wore this coif.

The two inputs must already exist in an **authorized private local library**. The generator does not fetch or recreate them. Exact SHA-256 is required, including JSON whitespace:

| Input | Prior diagnostic filename | SHA-256 |
|---|---|---|
| Exact actual Godot 4.3 reference-pose geometry, .38 s | `posed_hair_geometry_private.json` | `cf714a6da1d90593fb319b26064d4b4a3ee8cb74030460cab1f229481a6140b5` |
| Exact reference head-bone transform | `attachment.json` | `a0350b78a944ca39b985e725950d88ee63a7c7e298b52e0d5410ac15a1ded64c` |

The prior fit diagnostic generated those inputs from the converted verified CC0 female source rig; its exact head (`head_f.glb`) had SHA-256 `1fc8a64c89f24bd03bfffa1da37ce55285db3af0da0265ec3653b62eab4397b5`, body (`female_peasant_body.glb`) `ea89a59a425c0916438181f0739bf77546aa1d461ba4b2a8685e11418c9931a6`. Original-source attribution is tracked by the game's existing source ledger. These converted GLBs are context, not extra CLI inputs, and the CLI does not claim to independently certify ownership or recreate prior source extraction. Do not substitute another rig, pose, or reserialized input: it will be rejected.

## Generate locally

Tested in Linux x86_64 with Python 3 and Blender **4.3.2** (bundled NumPy); two Blender CPU threads, factory startup, auto-execution disabled, isolated user/config/cache/temp folders. No network access or paid service needed. Use an already installed, trusted Blender executable. Output parent must exist and not be accessed through a symlink; output directory itself must not exist. Linux tested; no promise of identical output from a different Blender build/platform.

```bash
python3 generate_coif.py \
  --geometry /authorized/reference/posed_hair_geometry_private.json \
  --attachment /authorized/reference/attachment.json \
  --blender /usr/bin/blender \
  --output /private/workspace/new-lisbon-coif-v3
```

Only these source files are needed: `generate_coif.py`, `build_coif.py`, this README. The launcher takes a bounded, read-only exact input snapshot, rejects symlinks/nonregular inputs and hash mismatch before creating output, stages inputs only in an isolated temporary directory, cleans that directory, and never alters source files. It verifies GLB framing, single accessory node/mesh, exactly two embedded PNGs/materials, 3,868 triangles, and exact expected V3 export SHA before copying artifacts into the private fresh output. Wrong Blender version, changed input, collision/count mismatch, changed GLB bytes, or export failure fail closed. It leaves no approved candidate on failure; if the output directory was created then failure can leave a diagnostic log and `FAILED_HOLD`. It never overwrites an existing output directory.

Successful outputs:

- `lisbon_linen_coif_HOLD.glb` — original coif geometry, 937,636 bytes, SHA-256 **137700744dc0c0f8bc2958fb4670b1324d7690ccf8b29e456551d43ac396c1e5**.
- `coif_HOLD.blend` — source geometry, editable. Blender's serialized metadata can differ between output paths/runs; **not byte-deterministic**. GLB is the deterministic primary asset.
- `reference_metrics.json` — single-reference-pose head BVH results (1,944 verts, 3,868 triangles, zero pairs, min signed clearance ~2.99995 mm).
- `manifest.json`, `build.log` — exact hashes, status, build evidence. No private source snapshots included.

Authoring detail: directional profile against actual scalp BVH, radial 44x15 cap drape, sewn turned hem, short crossed nape ties and gathered knot, 0.45mm cloth thickness, original seeded 512px linen diffuse and micro-weave normal map; metallic 0, roughness .85. Head-relative transform is taken from the pinned pose receipt. No head/face mesh masking.

## Verification boundary and previous evidence

Two fresh runs of the packaged **final** CLI (different output directories) matched the actual V3 GLB byte-for-byte. Mutated input, symlink input, and existing output directory were rejected; existing output unchanged. These are local diagnostic runs, not new required CI. The launcher regenerates and checks one exact source pose and GLB structure; it intentionally does not run a Godot/Blender render pipeline with private data.

Prior offline evidence for this exact GLB hash, tested separately using actual Godot 4.3 GLB import and BoneAttachment3D with exact fixture walk poses 0/.15/.38/.6/.9/1.199 s:
- 6/6 actual extracted head-vs-coif BVH tests zero intersection pairs, minimum vertex signed clearance 1.937 mm; 0/1,728 front eye rays blocked; 900/900 upper crown rays hit the coif.
- At .38 s, 0 intersections with original clothed peasant body, arms, legs and feet.
- Actual Blender front/side/back close render of the same fully clothed original source and exact accessory (not integrated game screenshot; no Godot renderer available) showed clear face and connected rear ties. Style is still simple and not commercial signoff.

Those measurements do not certify intermediate poses, facial expressions, other body or face choices, hair/hat combinations, final period-specific Lisbon clothes, historical universal use, mobile rendering or actual in-game use. Keep the asset PRIVATE_HOLD. Obtain user/owner-approved source, exact Lisbon outfit and actual production visual/motion fit, historical/context review, and explicit registry approval before any game wiring. Do not confuse the prior source preview with final product quality.

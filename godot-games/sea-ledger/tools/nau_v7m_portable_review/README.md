# Nau V7M isolated Godot 4.3 material transfer review (HOLD)
This directory is **not a game integration**, not a production replacement, and not a photoreal/commercial certification.
The portable GLB is a source-pinned visual-review candidate, reconstructed from the previously verified V3 split and exact V7M frame deltas. The Godot shader approximates the Blender procedural V7M material; it is not a direct shader export or pixel-equivalent bake. Cycles bevel shading on selected decorative trim is not portable. Source shape/UV and all original anchor transforms remain protected. Only 672 previously identified frame positions and 497 source normals changed, with zero sharing outside the verified frame surface. Body source triangles partition into 13,301 mixed, 409 frames, 1,008 decorative balusters. All 21,654 triangles retained, original embedded albedo and MR bytes unchanged. Three original mizzen meshes lack authored normals; shader derives screen-space geometric normal for selected cloth/spar roles without changing geometry.
 
## Provenance
- Original V3 split: GitHub draft #22291, source SHA256 7c4532ce9c75d25a842f61dcfefac9f0efce72fa309009b9964e81d52e7e4e91.
- V7M Blender candidate SHA256 0e7e235f9fe06151fbc56ab94defa5a729e003cff9ffd7dfd4e30409edcae266.
- V6 geometry reference SHA256 1770428e43ebdd1fcd29fbcd11d0f1466bd7ad18bc9b8605d621a9269a83c4ae.
- Portable GLB SHA256 4852d26e04c983cf515f42e3b932b31473ba32562e2f40a9022d9d64a744b313.
- Poly Haven CC0 textures: https://polyhaven.com/a/wood_planks_grey and https://polyhaven.com/a/rough_linen. Exact map hashes in geometry_receipt.json.
- Source GLB original license metadata declares CC0-1.0. Do not overwrite it.

## Reproduce
For a source-only checkout, run python prepare_review_assets.py first. It downloads only hash-pinned public CC0 source/maps, verifies and reconstructs the local review GLB, and refuses to overwrite different local files. The private ZIP already contains inputs.

With official Godot 4.3 (4.3.stable.official.77dcf97d8):
    godot --headless --path . --audio-driver Dummy -- after
    python verify_native.py
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- before
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- after
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- before shadow
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- after shadow
The fixture deliberately disables GLTF mesh compression using flag 64 (official 4.3 source), to preserve review precision. Native geometry receipt verifies exact triangle order with expected reversed Godot winding; positions tiny float residual <=7.11e-15m, UV difference 0, native normal difference <=.000126 vector length, 17 surfaces; all offsets and identity bases exact. 
The initial actual native V1 screenshot is **rejected**: both baseline and after exhibit shadow acne with harsh lighting, after overly coarse weather. The corrected V2 actual native fixture includes neutral material-only review (same lighting before/after, shadows off) and secondary ordinary shadow-on test. Orthographic vertical span 22.1m matches the Blender 34m horizontal framing at 900x585 aspect. All screenshot output is fixture-only; neither proves live gameplay, mobile performance or wind integration.

V2 neutral inspection visibly transfers wear, seam stitching and patch details. The shadow-on V2 pair still shows severe baseline-and-candidate square-sail shadow banding/acne even with bias adjustment. This remains HOLD; do not disable live shadows to conceal it. Lower-hull weather remains too coarse compared with the Blender candidate. No game or commercial pass. Native visual receipt and private images are retained separately.

## Square cloth shadow diagnosis
Exact source panel mesh has 1,443 triangles in seven connected panels. No exact/coplanar duplicate triangles at millimetre precision, no degenerate faces. All triangles overlap an oppositely wound surface in projection; 3,707 overlap pairs, median coverage 100%, median opposing depth 77.1mm, 398 pairs separated by less than 10mm. Source material doubleSided=true. In the same shadow-enabled Godot fixture, culling only the seven square cloth panels (role 1) removed the repetitive front-side self-shadow pattern while preserving mast/rig cast shadows. Back-view cloth remained visible. Foreground IoU .99993494 front / .99998046 back (17/5 pixel mask XOR). The switch is opt-in and isolated, not enabled by default or in gameplay. Run:

    python shadow_diagnosis.py
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- after shadow cloth_back
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- after shadow back_view
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- after shadow back_view cloth_back

Source topology and visual receipts included, screenshots remain private. This is a targeted review candidate; live wind, mobile renderer, movement and scene-specific shadow behavior still require review.

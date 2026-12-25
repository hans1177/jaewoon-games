# Lisbon 1517 female wool gown V13 — private HOLD

Source-only offline recipe for a measured candidate gown, not an approved costume, runtime animation, registered asset, or historical reconstruction. Does not download or ship inputs, maps, render output or binaries. Run only with authorized private local source files. Use Blender 4.3.2 on the measured Linux environment.

```sh
python3 build_gown.py \
  --source-dir /authorized/normalized-female-65-module-directory \
  --portuguese-original /authorized/portugal-skin-f.glb \
  --output-dir /private/new-empty-path
```

`build_gown.py` verifies the exact SHA256 of the four approved CC0 Quaternius female peasant body/arms/legs/feet modules and exact owner's Portugal female project original (registration-only source, Git blob 3d77b5717c26d0b4cdd7629ca1f0623e1e426309), refuses incorrect sources/symlink source files or preexisting output directory before creation. It calls `sections.py` to measure all original modules, then `gown13.py` to generate the connected waist garment sections. The original source rig/geometry is not overwritten, hidden, or exported as the garment. Candidate is only two new garment meshes with the imported armature and PBR textures generated offline. Outputs/logs are private and HOLD. Exact measured SHA required; any mismatch exits with `FAILED_HOLD`.

Actual independently rerun portable recipe produced identical GLB SHA256 `77af5fafd109911baa1ab3eceab2b4802815222f2bd93dc36ff3c484fa6260df`. Wrong source and preexisting output rejected, original existing output unchanged. 3,128 upper triangles + 2,720 skirt triangles, 65-joint rig, 3 materials/9 1024 embedded maps. Rounded shoulders, tailored panels, 3 mm turned neckline/armhole binding, muted wool with subtle twill normal/color/roughness. The owner Portugal original and Quaternius CC0 donor are pinned in code and are not distributed by this recipe.

Independent private Godot 4.3 measurement of this exact garment used a **separate** 1.2 s gown-aware gait (0.60 m/s) and real modular/skin CPU geometry at 73 samples including the loop endpoint; original gait and game untouched. 73×2×4 = 584 original body-module/garment overlap samples all zero; 80 shared waist seam points every frame, max gap 0 m, zero non-shared upper/skirt contact. This portable recipe performs rest/source extraction and SHA reproduction only, not the actual gait harness or final render. The exact 73-frame receipt was previously inspected; this is not continuous cloth simulation or performance validation. No new mandatory CI.

Visual rendering showed improved material and waist seam, but original fantasy wrist guards, boots and residual broad shoulder/collar styling remain. More historical Lisbon refinement, authentic hands/feet, all combined fit and actual in-game PC/mobile wear are necessary. Do not register or publish. Historical reference family (not exact daily costume recreation): Jorge Afonso's 1515 local altarpiece, Lisbon MNAA and CHAM 1522 elite comparison at https://cham.fcsh.unl.pt/en/projects-detail.php?p=2321 . Preserve the original owner and source license records.

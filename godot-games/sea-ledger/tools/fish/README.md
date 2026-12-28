# Original Godot fish generator

Five independently authored profiles; exact generated side/top/front PNGs committed under references/. No Roblox source/geometry/motion. Original art AI disclosure required.
Dependencies: Python, NumPy, SciPy, Pillow. Optional staging command (no CI, no app replacement/publish):
```sh
python tools/fish/batch_original_fish.py --output /tmp/fish-rebuilt --jobs 5
```
Actual default-reference 5-worker run reproduced all five exact reviewed GLB SHA256s. Numeric repair only deterministic defects, unknown geometry/positive invalid joint weights error rather than invent anatomy. Reviewed body textures and geometry unchanged by reproduction.
New `multiview_infer.py` measures foreground connected components, visible silhouette anchors, actual GLB projection overlap, and bounded top-view fin spread. Tuna accepted 53/80 visible profile anchors, max correction5px, uncertain27 remain anatomy prior. Salmon top overlap .653→.787 from bounded paired fin spread, side unchanged. Source front/top views have differing scales/poses, front overlap remains limited (~.65); no all-view exact claim.
Optional closed-body topology report:
```sh
python tools/fish/body_master_check.py /tmp/fish-rebuilt/salmon/zoo_salmon_original.glb
python tools/fish/multiview_infer.py tools/fish/references/salmon_reference.png /tmp/fish-rebuilt/salmon/zoo_salmon_original.glb
```
Actual body UV seam weld, edge incidence, winding, connectedness and positive signed volume passed for five; separate thin skinned fins/eyes are NOT certified as printable manufacturing model. The review images are actual Blender GLB renders, not gameplay screenshots.
Source references and review directory have .gdignore; all existing Windows/Web/Android export presets exclude tools/*. Earlier actual three-platform pack proof showed runtime fish GLBs present, source refs absent. Existing game aliases remain legacy pending independent species production; the tuna is a representative Atlantic bluefin for current generic tuna kind, not globally exact ecology.

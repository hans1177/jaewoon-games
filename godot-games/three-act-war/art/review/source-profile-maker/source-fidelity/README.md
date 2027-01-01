# Source-view geometry fidelity (optional review)

Owner decision: neutral face first; preserve accepted motion direction. This diagnostic compares only actual existing original and rest GLB data, not newly generated art or a device render. It never registers or approves a character.

Original source SHA a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6; exact V10 SHA cbc9b5b1… and neutral face candidate 504d159c… pinned explicitly. The source head polygons and front eye / profile nose-mouth-chin landmarks are the measured prior neutral face adapter coordinates, not fresh AI-inferred landmarks. The three source camera matrices use the actual V10 recipe x=325+333X, y=610-333Y (glTF), rear x=1218-333X. Side x=750+333Z is the existing lower-armor mapping fixed for both candidates, not physical camera calibration; local V10 head UV and neutral face UV use other calibrations, which cannot establish one physical camera. Source art not guaranteed orthographic.

Run Python 3.12 with NumPy 2.3.5, SciPy 1.17.0, Pillow 13.0.0 (already available in tested isolated environment; no new dependencies vendored). Use exact input paths:
```sh
python source_fidelity.py --source /path/to/shield.png --glb /path/to/v10.glb --profile shield.profile.json --out /tmp/shield-fidelity-v10
python source_fidelity.py --source /path/to/shield.png --glb /path/to/neutral.glb --profile shield.profile.json --out /tmp/shield-fidelity-neutral
```

Actual indexed POSITION triangles produce per-view silhouette overlays and diagnostic depth-buffer visible head mask. The latter separates collar/neck occlusion; it is geometry-only, not shaded visual proof. Transparent or transformed meshes are not assumed supported; input identity chains and exact model SHA checked. Body source mask estimated from neutral backdrop boundaries, largest connected component with holes filled, with thresholds 12/18/24 reported. Original shadow/armor color ambiguity remains. Head trace masks from existing source. Diagnostic color over underlying actual source: green overlap; orange source missed; cyan projection surplus. Direct geometry eye-globe center comparisons do not infer visible pupil or gaze. Profile rightmost row coverage does not recognize semantic nose/lip. Separate feature bands are ROIs, not semantic landmark sets.

Actual run (V10 → neutral face):
- visible head front IoU .88377→.88731, profile .62001→.60533, rear .91732→.91536 under the same fixed projection.
- body front .81470→.81478, side .72876→.72830, rear .81883→.81891 at nominal threshold18. Existing body unchanged; face correction can change body union.
- eye globe centers vs traced source eyes 2.01/1.98→.760/.761px. Under the fixed side mapping rightmost head silhouette at nose row is still 19px short, mouth row 17px, chin row 39px. These are row boundary distances, not proof of physical facial feature geometry, and source side mapping is ambiguous.
- Results indicate specific local alignment improvement but no global appearance improvement claim. Hidden surfaces, actual expression/gaze, material/light fidelity, full motion/device render and commercial suitability remain outside scope.

Receipts retain exact tool/profile/model/source hashes. Generated overlays are local outputs only; their hashes are archived, not duplicate source images or model assets. No changes to game, existing model bytes, central approval or CI.

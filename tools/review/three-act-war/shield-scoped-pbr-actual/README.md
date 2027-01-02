# 삼막전쟁 방패병 V10 실제 소스 재질 후가공 (검토 전용)

사용자가 가공기 실제 실행을 요청하여 기존 방패병 V10의 **재질만** 가공했다. 새로운 전신 형상이나 원화의 바꿔치기는 없고, 얼굴·손·검·방패 등 기존 non-target 11 surface는 변경하지 않았다. 원래 V10의 시각 승인 상태도 바꾸지 않는다.

- Exact V10 input SHA256 cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8. Existing full review source/fixture only.
- Original project source `godot-games/three-act-war/art/characters/shield.png` SHA a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6. `art/review/source-profile-maker/shield_full/shield_v10_repro_source.zip` SHA 1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55.
- Existing source-mask PBR implementation exact review commit 11e6a0e5c97bada880cb7d000a8d2c893ac65263, `tools/review/three-act-war/pbr-stage/material_atlas.py`. This is reviewed optional maker tooling, not new official assets/runtime. Use that exact implementation.

## Actual reproduction layout
 
The following actual scripts were run in a private workspace. Keep input immutable and separate from result folder. To replay their exact paths, create a private directory with structure:
 
```
triwar-retarget-review/shield.glb
pbr-integrated-review/tools/review/three-act-war/pbr-stage/material_atlas.py
shield-pbr-actual/
  shield.png
  source.zip
  material_atlas_v6.py (exact member of source.zip)
  wrapped_material_v10.py (exact member of source.zip)
  process.py
  feather.py
  render.py
  render_feather.py
```
 
Run `python process.py`, `python feather.py` within `shield-pbr-actual` (actual Python 3.12 NumPy/Pillow/SciPy), then Blender4.3.2 `blender -b -t 8 -P render.py`, `blender -b -t 8 -P render_feather.py`. These scripts are standalone actual review evidence. No game files or prior result overwrites. Use a new scratch folder, not source checkout/game assets. PBR module and source archive already exist; no duplicate geometry/texture or proprietary code.
 
## Actual output

See the actual first hard-boundary and final tapered output hashes in the receipt. Final material-only tapered `shield_scope_pbr_feathered.glb` SHA d13b797ce8fa9b52c1450061eea60fa4a1f84333c8b1eb5f0bd652ca9ee6271c. Original 2,568,532B → final 2,735,300B; 20 armor/cloth material surfaces of 31, 17 joints/five clips. BaseColor embedded bytes, original skin/node/animation/mesh geometry/UV accessor and retained material bindings unchanged. Actual Godot4.3 PBR map import confirms 20 surfaces and original 11. No mobile/device raster proof.
 
89,052 source-supported texels of 412,824 scoped UV-covered texels. Explicit source pigment classes as estimates, not measured material properties. Exact original projected wrap trousers tiles each 65536/65536 source reconstruction matches. Other pixels remain flat normal and original roughness/metallic. The first hard-boundary attempt introduced harsh material patches; the final single taper fades **inward** only within each same source chart and material classification, 1–6 px, strength 65%. No unknown region detail. Actual 58,856 nonflat relief texels. Normal/MR PNGs attached to actual GLB, original albedo exact.
 
Real Blender CPU comparison viewed: gentle material contrast differences, slightly clearer gold/steel finish; still small difference. Existing geometry, face and hand defects remain; user's commercial quality goal is HOLD. Full and close-up screenshots delivered separately where available, exact render SHA in receipt. Do not pretend visual/production approval or commercial quality on the basis of this technical proof. Output and images not duplicated in Git. No workflow, runtime, registration, release or policy changes.
 
Policy read at exact main 42242dc6efe91dfaaa4f74b90f0a250f9e6ac872 (same locked version619 central docs).

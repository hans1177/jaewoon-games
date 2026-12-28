# Independent avian image-to-3D producer (Godot only)
This standalone manual producer accepts supplied orthographic image references, does not import any Roblox geometry, rig, animation or external model. No mandatory CI gate or runtime data changes. A measured pass remains a **visual HOLD** until director/owner approval; no animal_ready.json writes.
## Run
```bash
python -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
python build_birds.py /path/to/reference.png --output-dir /path/to/candidates
```
Known exact reference hashes auto-select species: wildduck (b95cffdafa0e2233d82f7e7122766ab9aeb74a715f65d1617c42bb35fd99d571) and wild Muscovy duck (0dbf151bfd6b31a31aaa902e52d7c04edf4a0575bc1515091be33a0adc690a9d). Other references must provide known `--species`; unknown species/image layouts remain explicit HOLD. The duck anatomy adapter supports these two species; **not a claim of arbitrary species classifier or all 15 species implemented**. Additional anatomy-specific adapters can share this interface and receipt format (pheasant, guineafowl, pigeon are separate work).
- Three-panel connected-component detector, validation and normalized measured side/front/dorsal boxes. Real continuous SDF surface, marching cubes and decimation, derived lateral/length proportions. Distinct anatomical web feet/limbs/keratin bill and wing shell, 34 individually hinged feathers, independent skeleton and bind matrices; no stock GLB source.
- Actual reference masked texture projection from side/front/dorsal with xatlas and filled UV padding, fine relief maps. Mallard bill uses keratin hue; dark Muscovy bill uses documented bounded silhouette fallback. Root and spatulate tip derived from source profile, front width measured; anatomy length/centerline caps are explicitly measured/reported, not sold as scientific precision.
- Original 58-joint native rig; 14 clips: Idle, Idle_Look, Walk, Waddle, Run, Peck, Graze, Alert, Fly_Flap, Fly_Glide, Fly_Takeoff, Fly_Land, Flee_Start, Death. Wing shoulder/elbow/wrist phase differences, feather lag, independent feather flex, root pitch and tail stabilization, flight foot retraction. The folded-wing corrective morph is solved in inverse skinned space and animates 1↔0 across takeoff/landing. Ground gait uses sagittal two-link IK stance/swing plus measured retry for continuity. No external motions.
- PC and mobile preserve identical animation/skeleton; mobile uses lower mesh resolution/decimation and fewer per-feather samples, not missing bones. All output filenames end HOLD. Each candidate includes input hash, code/output SHA256, source panel measurements, mesh/clip counts, repair pass, metrics, and issues.
## Automatic reprocessing
Wrapper persists each exact attempt (up to initial+2 retries) with log/receipt and chooses the best measured result; never overwrites previous attempts. Failures are routed by evidence: bill mask thresholds/ring count, fold clearance, UV padding, SDF resolution, mobile budget, C1 swing/stance curve for detected motion discontinuity. Unknown panel/species identity remains HOLD. A measured PASS is `READY_FOR_NATIVE_VISUAL_REVIEW`, never gameplay or production approval.
Measured checks are part of explicit local generation, **not additional repository checks or a merge gate**: core/bill side IoU (measurement frame and post-anatomy correction distinguished), nonroot fold penetration and folded/spread span ratio, UV atlas overlap/coverage/filled padding, triangle budget, adjacent-frame rotation and cyclic seam, analytical contact/swing. Actual native/render tests are separate.
## Native proof (isolated fixture)
Use Godot 4.3 with real renderer e.g. OpenGL compatibility, NOT headless dummy for morph vertex arrays. Copy `native_proof.gd` and `native_screenshot.gd` into a temporary Godot fixture project, alongside the emitted HOLD GLB. 
```
godot --audio-driver Dummy --rendering-method gl_compatibility --path /tmp/bird-fixture --script native_proof.gd -- bird_HOLD.glb wildduck
godot --audio-driver Dummy --rendering-method gl_compatibility --path /tmp/bird-fixture --script native_screenshot.gd -- bird_HOLD.glb review wildduck
```
The neutral fixture captures actual model/animation frames and the 7.2m mobile camera, NOT complete hunt game or released APK. For Muscovy replace species with duck and scale accordingly. Actual game integration, clips in scene, and Android device still require owner acceptance and exact asset review. 
## Evidence
Exact two-input automatic generation shown by the supplied example receipts. Mallard attempt0 Run/Knee_L adjacent angle 46.87°, auto attempt1 C1 support/swing path, reduced run stride and slightly longer period brought max adjacent to39.48°, all measured reasons cleared. Distinct Muscovy input also completed measured checks. No previous failed visual assets promoted. Source-only tool branch; review assets stay private until approval.

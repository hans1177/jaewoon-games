# Optional existing Godot garment fit producer (HOLD)

This is an offline local seam measurement and candidate-offset generator for already-owned Godot meshes. It does not alter original GLBs, runtime wardrobe routing, rig/weights, animations, saves, or any build gate. It emits bounded candidate rest offsets; source and pose digests are recorded.

Capture actual poses in a disposable copy of the Godot project:

```sh
godot --headless --path . --script tools/people/fit_pose_capture.gd -- ottoman body,doublet,doublet_in,caftan,caftan_trim /tmp/fit_poses.json
python3 tools/people/garment_fit.py --people assets/people --poses /tmp/fit_poses.json --output /tmp/fit_candidate
```

Optional --outer, --trim, --under, --component-center-m, --clearance-mm, --cap-mm select an existing local seam relation. Input poses must include those mesh names and the matching skin binding order. Sparse morph targets supported; unsupported interleaved accessor geometry fails explicitly instead of producing unreliable offsets. Only bounded numeric review candidates are emitted.

Current native Godot shape mode is NORMALIZED (0), which stores absolute shape geometry. Any future visual review must apply the identical rest shift to base and every absolute shape target, preserving authored deltas, mesh indices, UV, joint/skin weights and animation. Do not activate candidate offsets automatically.

The previous observed run (see caftan_fit_observation.json) sampled 120 native poses and significantly improved armhole trim, but remaining adjacent cloth tears prevent zero-exposed-triangle verification. More aggressive variants caused worse visual/body clearance. All fit candidates remain HOLD. No screenshots or pose dump are claimed preserved; cloud scratch reset before archival. This portable source was reconstructed from the previously run command source after that reset; re-run in a native fixture is required.

No Roblox assets or external services. No new mandatory checks.

# Original Godot fish generator

Runs only independently authored species profiles, using the exact generated side/top/head reference PNGs preserved in the owner's Library (source SHA in per-model receipt). No Roblox input, no external model or motion.

Dependencies: Python, Pillow, NumPy, SciPy. Optional free CPU staging command:

```sh
python tools/fish/batch_original_fish.py --references /path/to/exact/references --output /tmp/fish-rebuilt --jobs 3
``
Inputs: herring_reference.png, cod_reference.png, mackerel_reference.png. Output staged only, never publishes or overwrites game assets. Actual 3-worker run matched all three exact reviewed GLB SHA256s. A local deterministic repair helper removes degenerate triangles, fixes numeric normals/weight sums and zero-weight invalid joints; rejects unknown positive joint assignments or invalid positions instead of guessing. Synthetic faults repaired 4/4, actual approved models unchanged byte-for-byte. This is production-tool behavior, not a CI or merge gate. Each generator contains measured species-specific anatomical landmarks; arbitrary image-only automatic extraction is NOT yet implemented. Generated source art must be included in AI disclosure. Existing alias fish stay unchanged until independent versions.

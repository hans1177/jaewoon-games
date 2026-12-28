# Original Godot fish generator

Runs only independently authored species profiles, using exact generated side/top/head PNGs committed under references/ and preserved in owner's Library (source SHA in each receipt). No Roblox input/external model or motion.

Dependencies: Python, Pillow, NumPy, SciPy. Optional free CPU staging command, no reference path needed:

```sh
python tools/fish/batch_original_fish.py --output /tmp/fish-rebuilt --jobs 3
``
An explicit --references path remains available but must contain the exact source hashes. Output is staged only, never publishes or overwrites game assets. Actual 3-worker run matched all three reviewed GLB hashes exactly. A local repair helper fixes deterministic numeric defects only (degenerate faces, invalid normals/weight sums, zero-weight invalid joints), rejects unknown positive joint weights or positions instead of inventing anatomy. Synthetic 4/4 repairs, genuine reviewed models unchanged byte-for-byte. No added CI or mandatory merge check.

The reference directory has .gdignore and the existing Windows/Web/Android export presets exclude tools/*. All three Godot4.3 platform PCK export fixtures included the three actual runtime GLBs and contained no source PNG path; zero source PNG import sidecars. Reference art is not runtime content. This is actual export-pack verification, not full APK/device proof.

Species-specific anatomical landmarks are within each generator. Arbitrary image-only automatic extraction is NOT yet implemented. Generated source art must be included in AI disclosure. Alias fish stay unchanged until their independent versions.

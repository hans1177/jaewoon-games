# Original Godot fish generator

Runs only the independently authored profiles, using the exact generated side/top/head reference PNGs preserved in the owner's Library (source SHA is recorded in the per-model receipt). No Roblox input, no external model or motion.

Dependencies already exercised on the free CPU environment: Python, Pillow, NumPy, SciPy.

```sh
python tools/fish/batch_original_fish.py --references /path/to/exact/references --output /tmp/fish-rebuilt --jobs 2
```
Inputs: herring_reference.png, cod_reference.png. Output is staged only, never publishes or overwrites game assets. The actual two-species run matched both exact reviewed GLB SHA256s. Each generator contains species-specific measured anatomical landmarks; arbitrary image-only automatic species extraction is NOT yet implemented. Generated reference art must be included in project AI disclosure. This tool is optional and adds no build or CI requirement. Existing alias fish remain unchanged until their independent species are produced.

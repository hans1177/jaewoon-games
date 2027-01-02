# Lisbon 1517 rowhouse refit (private candidate; exact-source recipe)
This is intentionally source-specific. It accepts the owner's existing private rowhouse GLB only when its SHA-256 is c08ff69039dadbab83c2157506fa85f2e8927e39e89fe5c5aa963ae0b4ddaae5. It is not a generic building model generator and does not authorize redistribution or registration.
Use Python 3.12 / numpy 2.3.5 / SciPy 1.17.0 / Pillow 13.0.0 and Blender 4.3.2:
```
python vibe_lisbon_material_maps.py --out /new/dedicated/material-maps
blender -b --python-exit-code 19 --python vibe_lisbon_facade_refit.py -- --source /owner/private/rowhouse.glb --expected-sha256 c08ff69039dadbab83c2157506fa85f2e8927e39e89fe5c5aa963ae0b4ddaae5 --textures /new/dedicated/material-maps --out /new/dedicated/facade-results --variant all
python vibe_lisbon_facade_optimize.py --input /new/dedicated/facade-results/A_artisan_two_storey.glb --output /new/dedicated/facade-results/A_artisan_two_storey_optimized.glb --size 512
```
Variants: artisan (width .91, clipped upper floor/roof moved), merchant (1.12, shaded shop counter/awning and open adjacent entrance), townhouse (.96 width, stone bands/sill and surround, separate wood colors). All three preserve source party-wall convention and GLB source unchanged. Materials are deterministic authored textures (limewash, limestone, timber, terracotta), no purchased or externally retrieved textures. Source owner rights remain unchanged. Each map material includes albedo/roughness/normal; generated material, not scanned real world or archaeological survey.
Optimization resizes embedded images only, JPEG colors/roughness and PNG normals, preserving every non-image buffer byte, accessor, node, material property. Actual three independent Godot 4.3 headless imports succeeded, no failed audit. Geometry decoding: 0 degenerate triangles/nonfinite normals. Dummy renderer cleanup emitted existing m null warning. Source exact SHA/overwrite checks passed; all 3 unoptimized output SHA repeatable, 30 maps repeatable.
Private quality HOLD pending actual in-game interior/access/collision, lighting/material context, complete mobile performance, historical variant-specific art approval. Offline Blender preview is not a game screen.

Optimizer explicitly rejects overwrite even under optimized Python; repeat generated all three exact optimized bytes. This recipe accepts only the known owner source, does not distribute it, and is not an automatic production gate.

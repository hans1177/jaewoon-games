# Independent repeated caravel geometry-only timing receipt — not a runtime change

Frozen source PR #22674 remains exact head 5501d2c303b71537b629b8c7ea8c2c9ad7529afd. Source caravel eacda27bd2e8c7046d3fa5e2d6f65612f6f99895; candidate f5e68e5bec34a7fcfec9d28b03c3d8ba2b4ccd9e. No source mesh, shader, UI, CI or runtime modifications in this receipt. No new mandatory checks.

Actual Godot4.3.stable.official.77dcf97d8, OpenGL Compatibility, Mesa llvmpipe. Same 1280×720 PC / 800×360 mobile viewport, close camera, existing ship skin, own cloth reduced motion disabled; scene recreated for each mode and warmed 25 post-draw frames. Two exact byte variants preloaded, model scene_file_path set to real caravel identity to activate same shared shader (asserted 31 meshes, exactly one own cloth material with flutter=0). Six pairs each viewport alternate B→C / C→B order inside one renderer, 40 measured post-draw intervals per block. 24 blocks, 960 intervals total, all retained. Same environment/lighting/scale, viewport, no other gameplay or particle fixture. Native process exit completed, no assertion errors. Raw frame intervals are retained; not an FPS benchmark for physical phones or full game.

| Metric | PC original→candidate | Mobile original→candidate |
| --- | --- | --- |
| Pooled frame median ms (240 each) | 115.851→90.6155 | 46.6825→43.58 |
| Pooled p10–p90 ms | 59.6959–177.8285→57.2177–158.6105 | 35.8729–66.773→35.9237–58.2478 |
| Six block median range ms | 59.558–154.7845→58.419–135.2175 | 37.1015–58.2865→40.714–53.6405 |
| Median of paired candidate % changes | -15.0917% | -0.8251% |
| Paired change range | -40.3846% to +0.5940% | -30.1485% to +11.0602% |
| Candidate slower pairs | 2/6 | 3/6 |
| Draw calls every block | 59→59 | 59→59 |
| Primitives every block | 55,696→55,696 | 50,678→50,686 (8 generated LOD triangles) |
| Mesh count / stopped cloth | 31/1→31/1 | 31/1→31/1 |

No consistent timing regression across these repeated isolated samples. Wide variation from shared software-renderer load means **no statistical perf pass or gain claim**, no physical phone proof, and no claim that the earlier single slower sample was wrong. Geometry remains bounded and all runtime material unchanged. This separate receipt lets supervisor judge whether evidence is adequate for incremental preview. Do not alter the frozen PR or auto-merge this evidence-only branch. 

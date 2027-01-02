# Zombie death2 source-derived review — HOLD

Director issue #20742 comments 8312957016 / 8312992832. Exact approved main zombie after #23710, `assets/characters/zombie.glb` Git `2ff24868783c7b73d7564653ac98fbf14aaed0fb` / SHA256 `78643bb264c62490397a07258016b7e72d544d8d1e178eee71e0035ac0fdf93a`. Candidate `zombie_death2.glb` Git `edf731ff6e65ecd698f3b55afb44f52bae961637` / SHA256 `e3ef235a4412b4177df28487b20576591b456bf47855ef6fba46322d3bdbcd26`. No mesh/material/skin/rig/target/accessor/old animation edits: entire original binary prefix and every original JSON asset/animation object verified exact. Only appended death2 accessors/channels. Original source human_m.glb Git `8c4c5315a13498b591b8ce2ca5f348bae2566304` actual `die_front` source includes kneel then forward collapse. Exact main idle pose at .12s blends into it. Read-only main death_clips.py Git `33675b235d3c49abb1cdd0839b9778703ee06de8` contains monotonic PCHIP/source-contact technique but not soften() at inspected revision; running its full entry point would modify unrelated clips. New role-specific smooth timing is explicitly labeled, not a claimed original source animation.

2.4 seconds, 38 rotations, root contact translation, pelvis source motion, three existing corrective garment-weight tracks (no new morph target); max emitted key angular speed 365.55°/s; max 30fps displacement 12.1667°, final .15 second exact pose hold. Exact main structural checker Git ebb0bb488ba6999c9fa3e663bdab3fd605f5c669 PASS (15,926 faces, 1 material, 7 clips, zero gates), actual Godot4.3 playback all 7 clips failures0. Existing source native LOD warning still once; not a newly induced mesh change. Morph-aware actual emitted 120fps floor minimum +3.5mm.

One bounded source contact refinement was attempted: seven small selected world pitch offsets plus blending the original three V6 garment shapes (max combined local morph83.37mm). It lowers terminal head surface 143.9→39.0mm, nearest knee84.9→36.2mm, nearest hand177.1→57.3mm, torso191.6→128.5mm; max local corrected joint pitch5.702°. Initial candidate receipt is retained separately as diagnostic evidence, not another requested clip or shipped GLB.

**Visual HOLD.** Actual nine photos show a recognizably staged kneel and then forward fall, but long skirt hem contacts first, leaving knees/boots visibly floating at kneel (~78–101mm nearest knee across phase) and terminal torso still above physical floor. This is not commercial approval despite technical floor/structure pass. The bounded existing-target correction improves the original result but cannot fully settle the current long garment without a tailored death2 cloth target or larger source pose revision. Per instruction no additional correction, no source asset/mesh edits, no game activation or merge. Supervisor decision needed on this remaining contact quality.

Reproduce locally from exact main source and human_m source:
```
# place approved source at ../zombie-main-fix/zombie_back_weights.glb
# place exact human_m at ../soul-work/input/human_m.glb
python3 zombie_death2.py
python3 ../../character_maker/glbcheck.py zombie_death2.glb --json glbcheck.json
blender -b -P render_death2.py -- --glb zombie_death2.glb --output kneel_views --phase .42
blender -b -P render_death2.py -- --glb zombie_death2.glb --output slump_views --phase .79
blender -b -P render_death2.py -- --glb zombie_death2.glb --output final_views --phase 1.0
```

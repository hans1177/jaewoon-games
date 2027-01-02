# bones V5 — visual quality HOLD

The actual V5 native model is more source-like in silhouette than V4. The concept's layered armor, wide boots and teal drape were reproduced more distinctly using existing exact art, with no redrawing or newly generated original art. Head relief retained; helmet/cheek guards were reworked. Regional front/side proportional comparison: 9/10 closer, mean normalized absolute error 0.05998 → 0.02708 (54.85% reduction); not pose-matched pixel IoU. Same-camera V4/V5 renders and art shown in bones_before_after.jpg.

## Native visual observations, one key frame per listed pose (not continuous collision proof)

| Region | Idle front/side/rear/45 | Walk front/side/rear/45 | Attack front/side/rear/45 | Decision |
|---|---|---|---|---|
| Face/helmet | Cyan eye sockets, cheeks and teeth retained. Helmet guards rounder but plain dome and small brow details still unlike source | Face stable in sampled frame | Front/45 sword projection overlaps face; side clearance appears separate | HOLD exact source helmet relief |
| Neck/scarf | Connected bony neck, teal collar more readable; rear scarf still small and flat | No obvious open head seam in sampled frame | Neck remains attached, no obvious opening | Improved, no full deformation proof |
| Shoulder/chest | Wider layered flare and crown; side/rear plate overlap or small gap where raised shoulder guard joins support shell. Flat texture and angular geometry remain | Shoulder moves with arm, possible collar intersection at side | Raised arms bring pauldrons into chest; overlap visible, no full collision check | HOLD pauldron/body overlap and surface quality |
| Ribs/waist/belt | Rib voids maintained, wider chest plate and brown belt but visible long waist gap; belt should meet tassets more convincingly | Waist gap and ribs persist | Rib gaps clear; armor overlap not solved | HOLD waist assembly |
| Tassets and cloth | Broader 3 layers and torn teal front/rear silhouette, source-like colors. Rear tassets look segmented and shirt-like instead of pointed | Plates move with thighs; when legs cross, local tasset/cloth overlap possible | Bent hips show layered plates but overlap not ruled out | HOLD contact and outer shaping |
| Hands and prop | Original selected 480 left-hand triangles and static fitted right-hand source motion grip unchanged | Prop follows same hand without visible detachment; fingers static | Weapon projects over face, left/right hands close together; no dynamic grip check | HOLD actual finger/weapon intersection |
| Greaves and boots | Wider profile with ankle flare and segmented vamp; still flatter, shorter and more block-shaped than concept. Boots touch in front idle due original pose | Side heel lift plausible in isolated frame; planted contact proof from pose sampling | Foot soles visible in rear/side, no ground defect strongly visible here | HOLD source boot shape and foot–foot interpenetration |
| Sword/head proximity | Approximate nearest-vertex distance only | Same source motion mapping | 101 attack samples min 103.7 mm blade/head, 0 below 15 mm; projected overlap not proof of collision | HOLD robust triangle collision |

## Technical
12,732 triangles reported via GLB and Godot (head 2,688; armor 4,906; body 3,532; hands 1,456; prop 150). Armor above initial 4,000 part-target by 906; overall <15,000, redundant internal ring reduced 408 triangles from preliminary 13,140. Exact original 69 bone names, transforms and inverse binds; 9,234 original rotation samples exact, pelvis translations adjusted only. One 2048 image/material. Ground sampled: idle ~3.98–4.00 mm; walk +1.88–6.66 mm; run -0.57–54.46 mm (original airborne period), attack 3.96–4.09 mm. Native animation file proof is not device gameplay. No runtime/character_maker/arena changes and no subsequent undead units.

Comparison source front/rear & profile image crops vs native idle are similar height but different pose and profile camera side. Visible defects above prevent approval; this is review-only geometry.

Isolated final Godot 4.3 import reported one generated-LOD warning: Ignoring face with non-finite normal in LOD generation. Exact GLB source normals independently all finite and unit length (0.99999994–1.0), minimum triangle double area 4.86e-7 m². Native base mesh and 4 clips pass. Generated LOD quality remains HOLD; no hiding the importer warning.

# bones — visual review HOLD

Actual Blender 4.3.2 imported GLB renders, 12 motion views and 3 face angles. Native Godot 4.3 import has no test failures. The model is not a final commercial-quality visual match.

| Region | Idle front/side/rear/45 | Walk 4 views | Attack 4 views | Assessment |
|---|---|---|---|---|
| Skull, sockets, cheekbones, teeth | Distinct eyes, cheek hollows and teeth; helmet dome angular, side guard projects like a flat plate, source sculpt detail missing | Face remains recognisable; no obvious missing head | Sword projects over face in front/45 but not visibly through skull in side view | HOLD fine sculpt/helmet profile |
| Neck/collar | v4 continuous bony neck reaches skull base; v3 detached vertebra sphere eliminated; scarf remains flat | No obvious open seam in sampled pose | Turned head still attached in sampled pose | Improved, no exhaustive deformation proof |
| Shoulder/chest | Layered shoulder wraps follow arm; chest plate sits over ribs; concept bulk and bevel absent | Shoulder/collar overlap visible, cannot rule out penetration | Raised arms cluster plates near chest; no separation obvious, local overlap not resolved | HOLD clipping and styling |
| Ribcage/waist | Open paired bones and waist gap, no solid skin fill; ribs too evenly spaced | Gaps remain visible side/rear | Ribs visible through pose | Technical appearance but concept mismatch |
| Hip/thigh/cloth | Narrow cloth and tassets, no obvious floating plate in idle | Tassets move with thigh; side overlap near hip and cloth possible | Tassets overlap when bent | HOLD clipping/fabric silhouette |
| Hands/grip | Left exact source hand geometry; static right hand wraps sword; finger thickness inconsistent | Sword attached to hand; open left fingers visible | Near-hand/other-hand overlap in posed attack; no new finger track | HOLD grip fit / wrist intersection |
| Shin/boots | v4 more curved shoe and reduced bright trim, still too flat/simple vs concept | Heel lifted in stride, sole shape differs from source | Feet oriented as source pose; underside visible in some views | HOLD original boot fidelity |
| Sword | Shape from exact bones.png, blade too dark in side compared with art | Moves with same hand without obvious detachment | Minimum sampled vertex distance between sword and head/helmet 89.5 mm (101 samples); projected overlap in front/45 not proof of penetration | HOLD detailed collision, sword material |

The view comparison scales the original crop and native image to approximately same displayed character height; pose and opposite-side view differ, so it is not pixel alignment. Concept has much broader armor, more substantial boots, and deeper bevels; native model has narrower legs, flatter panels, and smaller drape. Surface detail is simplified and render includes sampling noise. This is source-image projected geometry, not a faithful sculpt of every drawn detail.

Nearest-vertex clearance is approximate and can miss triangle overlap. The above visual checks are one frame per listed pose, not exhaustive intersection or continuous motion QA. No runtime or APK integration. No new generation of original artwork. No further undead species until approved.

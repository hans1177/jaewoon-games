## V12 — knight saddle only (supervisor review 8305712310)

Supervisor approved exact cavalry for idle/walk/trot/run and knight eye, only saddle held. Cavalry 90cba695e488189bb342a8d9aaaf1d7fad91f208 unchanged. Knight-only existing seat sculpted into a shallower raised-center, convex-down cross section derived from approved cavalry seat. All 22 side wall locations reduced to 43% of V11 height: 196.8–316.5mm → 84.6–136.1mm. Actual center raised 21.88mm; raised front/rear remain +78.06/+55.89mm. Smooth normals and consistent winding; four previously reversed seat-only triangles corrected, all 588 manifold edges oriented consistently, zero open edges. Entire underside mesh/skin/UV and retained cloth, all other geometry, exact embedded atlas/UV2, approved eye, 39 bones/20 clips/760 original rotations, marker and 20 marker animation tracks exact. True saddle marker remains 28.06mm above actual seated center, native marker tracking max .315mm, 81/81 seating coverage rays. No game activation/merge.

All 99 actual underside vertices, 27 pose nearest cloth clearance before/after exactly unchanged (max13.15mm, max median7.80mm); 27 poses actual rib/blanket/trim/seat triangle intersection zero; all539 ground min/support exact, no additional hover/penetration. Main exact checker PASS (10,971 tris, one material, zero detached/invalid/stretch). Native Godot4.3 actual import/LOD PASS8 knight,9 cavalry, zero warnings/degenerate; deterministic byte-exact independent rerun. Final knight Git 80caef33a741f186118b11bcd21ea6d0aaea23e2 SHA256 63b7ecd018d87300f593592c5ec80e549c88bbf1633da40c9b1951b40f3b3dc4. Actual comparison saddle top/side/45 and nine full movement views rendered with Blender4.3.2 from exact final GLB. Godot4.3 graphical rendering could not initialize a local X11 server (local/unix listeners denied); actual Godot headless import/LOD only, not represented as a Godot screenshot. See actual Xorg log. Final visual approval remains supervisor's decision.

Reproduce in maker workspace using exact V11 input GLB as previous/knight_v11.glb and existing cavalry GLB: knight_saddle_v12.py, knight_saddle_v12_qa.py, knight_saddle_v12_clearance.py, knight_saddle_v12_contact.py, render_knight_saddle_v12.py. Output reports knight_saddle_v12.json, knight_saddle_v12_qa.json, knight_saddle_v12_clearance.json, knight_saddle_v12_contact.json; current knight_glbcheck.json, native_lod_audit.json, native_godot43.json. Prior V11 eye/seat/provenance receipts historical. Actual repository-only review knight_saddle_v12_review.jpg and knight_motion_contact.jpg.

## V11: supervisor knight-only seat and orbital aperture correction

Cavalry FINAL PASS according to supervisor; exact prior Git blob 90cba695e488189bb342a8d9aaaf1d7fad91f208 unchanged. Knight only: closed manifold actual curved concave seat replaces open top, 392 triangles, 588 manifold edges, zero boundary, 81/81 vertical seating surface rays. Center y2.002943m; raised ends form curved seating surface, true saddle marker unchanged and 49.94mm above actual center. Actual 27-pose triangle intersection test: rib cage vs blanket, trim, and seat all zero. Original outer disc removed and actual skull aperture cut, rim follows skull, teal lens 22mm recessed below local cranial surface. Baked teal remains direct GLB material. Godot 4.3 importer ignores glTF emissive UV2 selector; unsafe automatic emissive trial explicitly rejected. Verified optional maker-only knight_eye_emission.gd uses the same atlas with emission_on_uv2, 66 teal UV2 vertices and all other samples black; not installed in game/runtime. Direct GLB intentionally nonemissive. Native game-distance 9 knight views and eye/seat closeups stored for review, no photos sent.

Knight 10,971 triangles, 39 bone names, 20 clips, 760 exact source rotations, all V10 nodes/skins/animation arrays and saddle marker exact; body/hoof/ears/mouth/ribs unchanged. All 539 key/midpoint support heights exact, no additional penetration or hover. Deterministic rerun byte-identical. Reused prior atlas storage rather than appending a duplicate unused image (3.1MB smaller); exact final PNG bytes and all rendered geometry/accessor arrays identical to the first V11 preview package. Native Godot4.3 import and actual LOD8 zero degenerate/invalid/warnings; marker .315mm. Final Git blob d5252f4cb1e3186c1d655c875743c7de1504865c; SHA256 5a3ee076184144d624ee7cd014a7264ffe7ff4b2db32eb446992148ca7b16e44. Technical verification completed; final visual acceptance by supervisor pending. No merge/game activation.

Reproduce with knight_seat_eye.py from exact V10 baseline; knight_seat_eye_qa.py, knight_seat_eye_clearance.py, render_knight_seat_eye.py. Reports output/knight_seat_eye.json, knight_seat_eye_qa.json, knight_seat_eye_clearance.json, knight_emission_native.json, native_godot43.json and native_lod_audit.json; older V10 seat/eye/contact reports historical, not V11 geometry validation.

## Final source correction (Claude supervisor review; V10 technical QA, visual approval pending)

Exact V9 cavalry and original V4 skeletal mount bases. Only the requested three cavalry and five skeletal finishing items changed, no original artwork redraw, no character/runtime/game registration. All code and artifacts stay under mount_maker. Repository-native comparison captures only; not sent as user photos.

Cavalry: 5 actual closed pointed mane locks replace flat curtain (492 faces removed, 420 added, forelock retained). Source-derived continuous four-leg atlas strips remap 2,939 leg faces without changing face positions, normals, weights or existing hoof UV. Tail fuller and rest tip lowered .517→.327m, distal lock width .300→.383m, smoothly swept behind rump. First tail trial had up to31 conservative distal-inside-torso vertices and was rejected. Final distal torso occupancy zero over 24 actual pose samples; 539 keys+midpoints min tail clearance .269m; 539 hoof-min differences exactly0.0m. All V9 32 corrected fore/hind tracks and all other V9 arrays, rig/rest and saddle tack/geometry except hair exact. 11,651 triangles, one texture/material, 39 bones/20 clips, 728 source rotations exact. Final GLB 90cba695e488189bb342a8d9aaaf1d7fad91f208, SHA256 81a6a6a3296a4edefcb4fb840388a983584bbb11ce45ddd8dd1308bac94fc7df.

Skeletal horse: priority blanket/seat outside rib cage solved by measured conservative outer envelope and seat fit to actual old→new cloth surface. Original max triangle intersection pairs blanket318/323/328 and seat120/122/170 idle/walk/run became0/0/0 throughout27 actual posed samples; trim0. Initial radial-only trial rejected, narrower outer envelope tested. Curved seat/welt retained and actual underside nearest cloth edge median max16.66mm, edge max26.26mm. True saddle Node3D moved up138.884mm with its extra20 translation tracks recomputed relative to same spine2; actual original760 source rotation tracks, all source animation arrays, 39 bone names/rest and 20 clips unchanged. This is a marker-only correction to match the raised actual seat, not new source motion. Exact ribs/hoof/ears/mouth geometry retained. Seven articulated cervical vertebrae with dark intersegment gaps, recessed teal eye discs (no black protruding ball), 5 source-colored longer volumetric mane locks, 1.5× leg shaft radial volume and dark source joint material. 10,813 triangles, one texture/material. Final GLB 9179dba9e84f73d2c2b877a400f5b82df7850c9e, SHA256 4ec630aa97eb1c2165845d243752d493ef0d515688a6ed9c0e48435cf361554b. Deterministic individual stage reruns. Actual all539 knight hoof/global support differences0.0m; existing original run penetration remains (no new deeper penetration or hover). Native Godot4.3 MOUNT_NATIVE_PASS; actual marker tracking cavalry0.237mm / knight0.315mm, real LOD9+8 zero warnings/invalid/degenerate; actual bright-gray18 movement views and approved art comparisons saved. Complete hair/rider collision, full commercial appearance and supervisor acceptance not claimed. Existing source skeletal walk/run rotations include known extreme folds, intentionally not retargeted in this appearance-only task; V9 cavalry corrected motions remain exact.

Reproduce final from exact prior models with finish_mounts.py --godot /path/to/Godot4.3 (exact-base guarded; individual stages/native commands executed, wrapper compiled rather than rerun from scratch). Reports cavalry_finish.json, cavalry_finish_qa.json, knight_finish.json, knight_finish_qa.json, knight_rib_clearance.json and retained historical first collision trial. Native Godot4.3/LOD, ground, saddle reports current. Actual review sheets cavalry_final_review.jpg, knight_final_review.jpg and both motion contact grids. No game activation or merge.

## V9: user-identified right hind hoof gait correction (visual review HOLD)

At actual V8 walk .35 side and 45° native captures, far anatomical right hind hoof (screen-right lifted leg) reversed around pastern. Existing exact source motion has the same issue. At matched .350 interpolation: right hind sagittal hock turn 102.83→91.22 degrees, pastern -133.09→+21.07 degrees. At adjacent authored key22 local hpaw X155.74→4.42 degrees. Near planted left hind remains supported. Actual highlighted both user-identified frames and side/rear/45 closeups supplied.

Targeted periodic constrained solve of hip/knee/hock/hpaw left and right, walk/run only (16 new rotation tracks). Actual weighted hoof contact and joint positions used, first fit failed 2 interpolated run contacts so rejected; final fit explicitly optimizes actual interpolated midpoint support. V8 geometry/skin/rest/UV/index/material/texture, pelvis and saddle channels all byte-exact; previous foreleg 16 corrected tracks exact. Total 32 original rotation tracks modified across V5/V9; 728 source rotations exact, other clips exact. 39 bones/20 clips/11,723 triangles/one texture and material. Knight remains blob 7ca1f79076a603dbabd21afb343c1ec54b06cc19.

Final 539 authored keys+midpoints: exact 0.0m forehoof height difference, idle global exact, walk hind planted delta max 1.72mm and global0.91mm. Previously failed run contact -19mm→-0.6mm, -23mm→-1.5mm, +7mm→+10.8mm. Run global grounded delta max21.9mm because previous floor penetration improved (all-phase max28.3mm); no new hover >20mm when previous <15mm or >10mm deeper penetration; all four hoof/body conservative ray occupancy zero. Max adjacent hind rotation key step walk29.20→12.76deg, run55.02→23.50deg, loop gap micro-degrees. Foot swing may differ from source up to .205m due incompatible reverse bends, not exact trajectory. At identified pose severe compression76→33 faces, p05 triangle area .378→.563; walk compression and stretch counts improve both legs, run compression improves but over-double-area counts rise left57→64/right58→61. Therefore full anatomy/visual approval HOLD, not all motion surfaces perfect. No mesh or skin deformation correction beyond retargeting.

Actual Godot4.3 MOUNT_NATIVE_PASS, saddle tracking .237mm, real serialized LOD9+7 zero warnings/invalid/degenerate. Actual Blender 9 full cavalry captures, unchanged knight 9, targeted temporal walk/run. Deterministic individual V9 stage rerun byte exact. Optional maker --hindleg-v9 (implies V8/V7/V6/V5, compiled wrapper not end-to-end rerun). Final cavalry Git blob ecaff8d9b0f89688626f1791982bec9d939e9c1e, SHA256 26b285f73974ccdf14ed4e32ebb9579d602086a7b18c1c5dbaf1af5f58abc9ee. Proof: cavalry_hindleg_identified.jpg, cavalry_hindleg_closeup.jpg, cavalry_hindleg_walk_temporal.jpg, cavalry_hindleg_run_temporal.jpg, cavalry_motion_contact.jpg. Reports hindleg_refine.json, v9_qa.json, v9_allhoof_audit.json and initial failed contact trial (historical). No runtime/game activation, merge or commercial visual approval.

## V8: cavalry continuous sagittal neck contours (visual review HOLD)

User reported V7 neck bulk formed an unnatural lump. V8 smooths actual rest mesh along coherent C2 sagittal profile, corrective field with stationary end anchors at chest and poll, unchanged X/transverse profile. V7 trough near -0.3 and isolated throat hump near +0.2 replaced with continuous descending throatlatch. Actual .05t cross-section finite differences: throat curvature RMS 1.17535→0.28915 (-75.4%), max5.27165→0.98390; positive slope intervals7→1; crest curvature RMS3.09046→1.12724 (-63.5%). Integrated side section +2.05%, exact transverse width (numerical epsilon 2.22e-16 m); substantial V7 neck volume retained. Local max displacement 4.23cm body /4.00cm tack, 704/452 vertices, min local Jacobians .891/.947. Actual brighter matched side/45 idle/walk/run renders show smoother throat; withers mane locks still angular; source-pose and full commercial resemblance not claimed.

V7 hoof geometry unchanged, body below y1.48 and above y2.18 exact. All 539 idle/walk/run key+midpoint forehoof/global height samples exactly equal to V7 (0.0m); conservative torso occupancy0, no new hover or penetration. V7's 16 V5 corrected rotations and all other baseline motion/skin/rest/UV/indices, 39 bones, 20 clips, one embedded 2048 atlas/material and 11,723 triangles unchanged. Knight unchanged exact 7ca1f79076a603dbabd21afb343c1ec54b06cc19. Actual 24 posed bridle distance medians and internal rein max8 unchanged; saddle edge max15.91mm, median max4.36mm, native saddle tracking .237mm. Godot4.3 MOUNT_NATIVE_PASS; actual LOD9+7 zero invalid/degenerate/warnings. Deterministic individual V8 stage rerun byte identical. Optional maker flag --smooth-v8 implies --sagittal-v7, --neck-v6, --foreleg-v5; full wrapper compiled, individual stages actual, wrapper not rerun end-to-end from original base for V8.

Final actual cavalry GLB Git blob cd59b8dcbd910abc3e973dd6589c6aae1fa788c5, SHA256 d79798cfbbb52b95d4967e2526eeabe450ae0532b4a444ed44795006981a93d8. New actual proof: cavalry_neck_smooth_comparison.jpg, cavalry_neck_smooth_motion.jpg, cavalry_neck_contour_plot.png, cavalry_motion_contact.jpg. Technical reports neck_smooth.json, v8_neck_qa.json, v8_forehoof_reaudit.json. V7 hoof and prior revision evidence remain historical. No game activation, merge, or final commercial visual approval.

## V7: cavalry side-neck profile and four hoof-wall shape (visual review HOLD)

User requested thicker **side** neck profile and natural hooves after V6. Only cavalry was changed. The approved side drawing was measured along 20/40/60/80% of annotated lower/upper neck center line at 288.197 px/m torso scale; upper crest is a conservative hand annotation beneath overlapping mane, throat and outer mane raster-measured. V6 sagittal body section depths .322/.305/.283/.261 m became .516/.496/.436/.388 m (source estimated .552/.531/.461/.420 m); exact transverse widths remain .337/.351/.340/.294 m. This is 60/63/54/49% depth growth, not head scaling. Source pose differs and this is not exact silhouette registration. A repeatable bounded station-wise sagittal deformation preserves head and lower body, shoulder/poll and bones; matched native captures show a visibly fuller throat. Mane/tack share the underlying local displacement.

Four hoof walls: fore sole widths .105/.106 → .133/.135 m, hind .069/.071 → .087/.090 m; sole length +24%, upper wall narrows, all rest vertical coordinates exact. Actual hoof shape is improved but not perfectly matching source (existing idle angle and small hind hooves remain). No claim of exact flat contact through airborne phases. V6→V7 posed key+midpoint checks: 539 samples, idle global minimum essentially exact; walk grounded max delta 2.37 mm, run 1.94 mm; no new hover >20 mm or >10 mm deeper penetration and conservative front hoof/body occupancy zero. Existing 16 corrected V5 foreleg rotation tracks and all other V6 nodes, skin, motion arrays, UV, indices and embedded texture unchanged. Cavalry 11,723 triangles; 39 bone names, 20 clips, one texture/material. Knight is exact previous blob 7ca1f79076a603dbabd21afb343c1ec54b06cc19 (10,587 triangles). Reins existing inside-body max8 unchanged; 24 posed bridle median distances identical; actual saddle median max4.25 mm, edge15.91 mm. Native Godot4.3 MOUNT_NATIVE_PASS, saddle tracking max0.237mm, actual serialized LOD 9 cavalry/7 knight, zero invalid indices/degenerates or warnings. Deterministic individual V7 stage rerun byte-exact. Full V7 wrapper compiled but not run from scratch; actual individual stages, native renders and QA executed.

Final cavalry GLB Git blob 2ef499a87811ef892909c85c07fed9df91c65fe8, SHA256 72633e01ea46d2431abd5696cfebdcb20ee00cf57513bce3fcf5e692d669ecfa. Review pages: output/cavalry_sagittal_comparison.jpg, cavalry_sagittal_motion.jpg, cavalry_hoof_comparison.jpg, cavalry_hoof_motion.jpg, cavalry_motion_contact.jpg. Native proof output/neck_sagittal.json, hoof_refine.json, v7_neck_hoof_qa.json, v7_forehoof_reaudit.json, native_godot43.json, native_lod_audit.json, ground_samples.json, saddle_contact.json. Earlier V6 reports retained as historical. New maker flags: run_maker.py --sagittal-v7 (implies --neck-v6 and --foreleg-v5). Visual HOLD until owner/Claude approval. No game registration or merge.

# 삼막전쟁 말 제작기 V6 — 경기병마 목 단면 국소 보강

**TECHNICAL PASS / VISUAL REVIEW HOLD / 해골마 정확히 보존 / 게임·런타임 미연결.** 사용자 요청: 목이 너무 가늘어 보이므로 실제 원화 기준으로 중간 목 근육 볼륨과 하부-어깨 연결을 국소 보강. 기존 V5 앞다리 교정의 애니메이션 및 skin/UV/indices/관절/rest를 유지한다. 해골마 GLB 바이트는 그대로.

## 제작기 재현

```sh
# 전체 생산 파이프라인에 V5 앞다리 + V6 목 보강 선택:
python run_maker.py --repo /path/to/jaewoon-games --godot /path/to/Godot_v4.3 --neck-v6
# exact V5 cavalry를 previous/cavalry_mount.glb에 넣고 기존 knight를 유지한 경우:
python neck_refine.py
python neck_qa.py
python neck_forehoof_audit.py
python audit_native_lods.py --godot /path/to/Godot_v4.3
/path/to/Godot_v4.3 --headless --path . --script native_test.gd
blender -b -t 4 --python render_mounts.py -- cavalry
blender -b -t 4 --python render_neck_comparison.py
python compose_neck.py
blender -b -t 4 --python check_ground.py
python saddle_contact.py
```

V5 exact Git blob `21798accefc5833b1b3c47aac30570b382b3ef68`; V6 `d4238aa9d12657c96a9fcd00953d16b6d66937c3`, SHA256 28ad622a323ed8479a14863b0839e9933f20946c11a0dab7adee6cd864fd8613. Knight `7ca1f79076a603dbabd21afb343c1ec54b06cc19` 유지. 11,723면, 39 관절명, 20 clip, 단일 2048² texture/material. 기존 V5 모든 animation channel/keys(앞다리 교정 16개 포함) 바이트 동일, rest/skin/weights/UV/indices 동일. 기존 head/poll y≥2.18 및 lower body y<1.48 위치/법선 유지. 몸체 neck region 724 정점 및 관련 source_tack neck region 353 정점만 국소 위치/법선 변경. 원화 측정 기반 제한된 비대칭 없는 근육 단면과 mane/rein 표면의 additive body-displacement 적용. 원화나 head/ear를 새로 그리지 않았다.

## 실제 단면 비교

- 원화 정면 mid-neck foreground106px, 동일 torso scale 약288px/m에서 .368m. 실제 목 가운데 neck1/2 수직 단면: front V5 .212→V6 .349m (+65%), sagittal .240→.293m (+22%). lower cut .248→.337m, upper cut .192→.294m. 상부 poll 근접 horizontal y2.15 .276→.282m (+2%); 실제 y1.8 하부 목 .467→.527m(+13%)로 어깨 연결을 과도하게 부풀리지 않았다.
- 실제 idle/walk/run 24 key sample mid-neck body band 폭 .2156…2164→.3513…3527m. neck-rest Jacobian 양수, normal unit, nonzero area. 원화 측면의 perpendicular 단면과 GLB 실제 단면은 해당 landmark 기반 비교이며 원화 정확히 복제했다고 주장하지 않는다.
- V5 front-leg carpus additional weight-only 두 후보를 실제 strain 검사한 결과, run 압축은 줄었지만 walk severe compression/stretched samples가 늘어 **둘 다 거절**. V6는 V5 skin bytes 유지. `carpus_trial_rejection.json`에 실제 비교 수치, rejected 모델은 배포하지 않는다.
- 몸통 내부 rein vertex ray test max 8개 (V5/V6 동일); bridle nearest-surface median gap 15.25…15.67mm (V5/V6 동일). 의도된 접촉과 기존 문제는 남아 있으며 완전 관통 승인 아님. 새로 증가한 점 없음. 안장실측 edge 56×24 max median6.75→4.54mm, max edge17.61→15.91mm, saddle marker .237mm 동일.
- 실제 source/V5/V6 539 key+midpoint forehoof 재검증: V5 대비 각 forehoof 최저값 및 global minimum 모두 0m 차이, torso occupancy L/R0, 새 hover/침투 0. V5 부드러운 gallop steps 값 유지.
- Godot4.3 native source-relative unaffected rotations 0, 실제 LOD 9/7 levels, nonfinite warning 0, bad index 0. 정확한 V6 재실행 GLB/receipt byte-exact. Blender4.3 실제 V6 9 frames 및 V5/V6 closeups·posed neck comparison.
- 상용 원화와 비교하면 목 깊이/갈기 표현의 차이는 남아 있고 V5 carpus 피부 crease 잔존. **상용 visual approval HOLD**. 게임 등록/병합/APK 없음.

### V6 증거
`output/neck_refine.json`, `neck_qa.json`, `v6_forehoof_reaudit.json`, `carpus_trial_rejection.json`; `cavalry_neck_comparison.jpg` source/V5/V6 front/side, `cavalry_neck_pose_compare.jpg` idle/walk/run, `cavalry_motion_contact.jpg` V6 actual9 views. V5 앞다리 close-up/temporal과 quantitative 보고서는 역사적 V5 proof로 아래 보존. 기존 인간 10종 audit와 해골마는 변경하지 않음.

---
# 삼막전쟁 말 제작기 V5 — 경기병마 앞다리 국소 교정

**TECHNICAL PASS / VISUAL REVIEW HOLD / knight 모델 byte-exact / 게임·런타임·APK 미연결.** 기존 V4 제작기 및 원화 5종을 보존한다. 기존 V4의 앞다리 움직임을 실제 Sea Ledger 원본과 비교한 결과, 원본 carpus가 walk 시 −40° 과신전, run 시 ±180° 과접힘, elbow −106°로 접혀 앞발이 몸통 안으로 들어가는 현상이 확인됐다. V5는 경기병마 한 종에만 대응한다.

## 재현 및 제작기 보강

```sh
# 전체 원화 제작기부터 실행할 때:
python run_maker.py --repo /path/to/jaewoon-games --godot /path/to/Godot_v4.3 --foreleg-v5
# 이미 승인된 V4 cavalry를 previous/cavalry_mount.glb에 넣었다면:
python foreleg_refine.py
python foreleg_qa.py --rerun
python motion_smoothness.py
# 4.3 실제 검증과 새 캡처
/path/to/Godot_v4.3 --headless --path . --script native_test.gd
python audit_native_lods.py --godot /path/to/Godot_v4.3
blender -b -t 4 --python render_mounts.py -- cavalry
blender -b -t 4 --python render_foreleg_comparison.py
python compose_foreleg.py
blender -b -t 4 --python check_ground.py
python saddle_contact.py
```

V4 cavalry Git blob `8bc15609d5ff7762202ebb36f69dc8469fb9182e`; V5 `21798accefc5833b1b3c47aac30570b382b3ef68`; knight는 정확히 `7ca1f79076a603dbabd21afb343c1ec54b06cc19` 보존. 11,723면, 1 텍스처/재질, 39 관절명, 20 clip 유지. Rest 위치/skin inverse bind/UV/vertex 위치/정점 인덱스는 V4와 정확히 동일. 몸체 앞발/발목 skin 325 정점 교정, 그중 107 발굽 정점을 forepaw 강체로 가중하고 경계에서 원본 weight로 부드럽게 전환.

- walk/run의 shl·elb·wri·fpaw 양측 8×2 = 16 rotation channels에 실제 source-target IK 및 cyclic phase/가속/회전량 제약을 적용. 원본 rotation 760개 중 744개 byte-exact. idle 및 다른 clip 회전은 그대로. idle/walk/run pelvis translation 및 대응 saddle translation만 원본 최저 발굽 유지 목적으로 재계산. 안장 rotation 및 모든 다른 채널 유지. 달리기 swing 원래 target이 해부학 제한 내 불가능하므로 궤적 정확히 같다고 주장하지 않는다.
- 손목 앞/뒤 제한 −8…135°, 팔꿈치 −40…75°로 한정. run 인접 키 최대 회전 61.44→28.63°; 어깨46.75→23.46°, 팔꿈치61.44→18.37°, 손목45.09→28.63°, 발목16.15→9.95°. 담당 회전 트랙 closure 원래 주기와 동일. 실제 단면/정면 coronal/3D 관절각은 `foreleg_refine.json` 및 `foreleg_qa.json`에서 비교한다.
- 539 temporal samples/model (idle361, walk125, run53 원본 key+midpoint): 포즈된 몸통 삼각형의 양방향 X ray parity 기반 발굽 내부 점수 run original L0/R6, V4 L4/R6, V5 L0/R0; idle/walk 0. 이는 보수적인 몸통 국소 occupancy heuristic이지 전체 자기충돌 물리 검증은 아니다. 숨겨진 발굽이 실제 앞에서 보이는지 8개 시점 실측 캡처에서 확인. 
- 기존 ground phase 대비 20mm 이상 새 hover 0, 10mm 이상 깊은 침투 0. per-forehoof stance 높이 차이 mid-key 최대 walk16.0mm/run11.3mm; global grounded walk2.3mm/run11.3mm. all-phase run 차이23.7mm는 기존 공중 시점. 원본 공중 phase는 유지한다. 원래 source gait의 다른 동작이나 모든 stance의 완전 접지 승인 아님.
- Godot4.3 실제 source-relative unaffected rotation basis max 0, 의도 교정한 회전은 분리 확인. saddle marker 약 .237mm, LOD cavalry9/knight7 levels, zero nonfinite warning/invalid indices. `foreleg_qa.py --rerun` 실제 GLB 및 receipt 바이트 동일.
- 실제 Blender side 8 phases before/after, source/V4/V5 동일 크기의 9 전방 다리 closeups, V5 9 native view shots. source 피부의 급격한 carpus fold crease 및 swing 스타일 차이는 여전히 있으므로 상용 visual HOLD. knight 외형/모델 파일은 변경하지 않았다.

### V5 증거
`output/foreleg_refine.json`, `foreleg_qa.json`, `foreleg_motion_audit.json`은 실제 source/이전/현재 정량. `cavalry_foreleg_closeup.jpg`, `cavalry_run_temporal.jpg`, `cavalry_motion_contact.jpg`, `cavalry_source_vs_actual.jpg`는 실제 Blender 캡처. V4 기반의 원화 투영/geometry maker 기술과 knight proof는 아래 보존. 기존 V4 report의 rotation 760개 exact는 V4 기반에 한정하며 V5은 위 예외 16개를 명시한다.

---
# 삼막전쟁 말 제작기 V4 — 원화 투영·형상 자동화·실제 네이티브 QA

**TECHNICAL PASS / VISUAL REVIEW HOLD / 게임·런타임·APK 미연결.** 승인된 원화 5종과 Sea Ledger 원본 말 GLB의 해시를 검증한다. 기존 character_maker 및 원화는 읽기 전용. V3 보고서/인간 10종 판독은 보존하고 이 독립 폴더만 변경한다.

## 재현 (단일 명령)

```sh
python run_maker.py --repo /path/to/jaewoon-games \
  --godot /path/to/Godot_v4.3-stable_linux.x86_64 \
  --previous /path/to/confirmed-v3-output
python saddle_contact.py
```

이미 입력 5종을 정확히 staging 했다면 --repo 생략. 실제 실행: Python maker → 비율 retarget → 구조 검증 → 독립 재실행 바이트 비교 → Godot 4.3 움직임·안장·실제 editor LOD import → Blender 4.3.2 18 프레임→ 바닥 검사·원화 비교. 실제 전체 실행 exit 0. 원화나 중간 파일을 중복 저장하거나 게임에 등록하지 않는다. --technical-only는 명시적 기술 검토용이며 시각 검수 증거로 취급하지 않는다.

## 제작기 자체 고도화

- `horse_projection.py` : 실제 픽셀에서 수동 지정된 해부학 영역 12개 × 정면/옆/후면 crop 36개를 단일 2048² atlas에 넣는다. 배경·가림 영역은 같은 원화의 최근접 유효 픽셀로 채우고 각 실제 면의 법선에 따라 시점별 UV를 분리한다. 범용 AI 추론이 아니라 승인된 말 원화 family용 결정적 보조기다.
- `horse_style.py` : 닫힌 한쪽 갈기 연속 볼륨·겹친 곡선 락·큰 꼬리 중심+분리 뭉치, 얇고 굵은 관절머리를 가진 곡선 뼈 샤프트, Bevel 견갑판, 실제 골반 개구부. 해골마 갈비뼈 세로 휨을 키우고 앞뒤 길이 차이를 주었다.
- `proportion_retarget.py` : 원화 정면의 발목/발굽 픽셀 폭 비율 기병 .3902/해골 .4340에 따라 하퇴 수축 계수 각각 .3504/.3351 적용. V3 목/다리/골반 rest 비율 유지, 기존 760 회전 채널/키 바이트 그대로. 기존 39 관절명, 20 모션, 원본 BIN prefix 보존. Rest 위치와 inverse bind, 골반 translation 및 saddle 전용 translation/rotation은 재계산한다. 절대 포즈 동일이라고 주장하지 않는다.
- `maker_qa.py` : 실제 사용 정점의 유한값/단위 법선, UV 범위, 면적, triangle limit, semantic face count, 원본 해시, 실제 재실행 동일성을 검사한다. 원래 귀 압축에서 상쇄되던 232개 zero normal을 실제 면 법선으로 복원, remap 미사용 정점을 제거. 살아 있는 말 본체 rump의 미세면 7개(면 두배 면적 1e-6 미만)만 제거하여 native LOD 경고를 해결했다. 두 출력 모두 최종 GLB 바이트 완전 동일 재실행 확인.
- `audit_native_lods.py` + `lod_probe.gd` : 실제 Godot editor import로 생성한 ArrayMesh의 직렬화 LOD 인덱스를 직접 검사한다. 단순 예상 LOD가 아니다.

## 실제 산출

| 모델 | 삼각형 | 골격 | 원본 클립 | atlas/재질 | 원화 투영면 정면/옆/후면 |
|---|---:|---:|---:|---:|---:|
| 기병마 | 11,723 | 39 | 20 | 1/1 | 267 / 515 / 222 |
| 해골마 | 10,587 | 39 | 20 | 1/1 | 1,964 / 3,249 / 1,907 |

해골마의 ribs, pelvis, shoulder, upper/lower_leg, neck_bone, skull, jaw, joint와 hair에 원화 투영. 기병마 본체는 원래 원화 전신 투영을 유지하고 헤어·꼬리의 새 표면에 독립 시점 투영. 실제 마구 원화의 안장/천/고삐는 V3 유지. 모델 tri ≤ 12k, 면적0 면 0개, 단일 텍스처/재질. 동일 스케일 원화 마스크 IoU 기병 .5255→.5240 (소폭 낮아짐), 해골 .3633→.3782 (개선). 원화는 마구 없는 모습이고 모델의 마구가 포함되어 정확한 상용 승인 점수가 아니다. 외형의 세부 원화 차이, 갈기/꼬리 밀도, 해골 목·턱·갈비뼈 표현은 시각 검수 HOLD.

## 실제 네이티브 검증

- Godot4.3 source-relative rotation basis 최대차 0, 39 관절 이름·20 클립 그대로. 안장 Node3D 위치 오차 최대 .237mm, basis 9.56e-6. 원본 발굽 최저량 보존용 골반 보정 최대 idle .371mm, walk 13.213mm, run 87.172mm. Blender 보간 실측 idle −.4mm, walk −.9…4.8mm, run −24…242mm. 원본 달리기의 공중 구간/침투는 남아 있으며 완전 접지 승인 아님.
- 실제 안장 벽면의 하단 모서리 56개와 안장보 140면 최근접 거리(24 시점): 최대 중앙값 기병 6.75mm/해골 10.87mm, 최대 edge 17.61/25.02mm. unsigned 거리이며 라이더 접촉/관통 완전 검증은 아님.
- 실제 Godot4.3 editor LOD 수준 기병 9/해골 7; 실제 index 범위 오류 0, index degenerate 0, nonfinite-normal 경고 0(직전 1). 기병 본체 8785→6119→3059→1529→765; 해골 골격 7444→4832→2416→1208. 소형 mouth는 LOD 없음. 시각 LOD 승인은 별도. Headless test 종료시 dummy renderer mesh null teardown 메시지 1회는 테스트 실패가 아니며 기록은 native JSON 기준이다.
- 실제 Blender4.3.2 밝은 회색 스튜디오 이미지 18장(대기/걷기/달리기 정면/옆/45°). 원화 대 실제 비교 2장 및 V3 대비 고정 스케일 겹침 비교 2장. CPU Blender의 denoiser 미지원으로 실제 16 samples 원본 캡처 그대로 사용했다.

## 증거 파일

`output/cavalry_mount.glb`, `output/knight_mount.glb` 실제 파일. `build_receipt.json`, `structural_validation.json`, `maker_qa.json`, `proportion_retarget.json`, `native_godot43.json`, `native_blender_*.json`, `native_lod_audit.json`, `ground_samples.json`, `saddle_contact.json`, `silhouette_metrics.json` 모두 실제 실행 결과. `*_motion_contact.jpg` 18 실제 캡처; `*_source_vs_actual.jpg` 2 비교; `*_silhouette_same_scale.jpg` 2 동일 스케일 겹침. V2 `revision_metrics.json` 및 인간 10종 판독은 보존. 게임 등록/병합/상용 승인 미실시.

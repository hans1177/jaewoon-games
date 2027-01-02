# Source-view geometry fidelity (optional review)

Owner decision: neutral face first; preserve accepted motion direction. This diagnostic compares only actual existing original and rest GLB data, not newly generated art or a device render. It never registers or approves a character.

Original source SHA a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6; exact V10 SHA cbc9b5b1… and neutral face candidate 504d159c… pinned explicitly. The source head polygons and front eye / profile nose-mouth-chin landmarks are the measured prior neutral face adapter coordinates, not fresh AI-inferred landmarks. The three source camera matrices use the actual V10 recipe x=325+333X, y=610-333Y (glTF), rear x=1218-333X. Side x=750+333Z is the existing lower-armor mapping fixed for both candidates, not physical camera calibration; local V10 head UV and neutral face UV use other calibrations, which cannot establish one physical camera. Source art not guaranteed orthographic.

Run Python 3.12 with NumPy 2.3.5, SciPy 1.17.0, Pillow 13.0.0 (already available in tested isolated environment; no new dependencies vendored). Use exact input paths:
```sh
python source_fidelity.py --source /path/to/shield.png --glb /path/to/v10.glb --profile shield.profile.json --out /tmp/shield-fidelity-v10
python source_fidelity.py --source /path/to/shield.png --glb /path/to/neutral.glb --profile shield.profile.json --out /tmp/shield-fidelity-neutral
```

Actual indexed POSITION triangles produce per-view silhouette overlays and diagnostic depth-buffer visible head mask. The latter separates collar/neck occlusion; it is geometry-only, not shaded visual proof. Transparent or transformed meshes are not assumed supported; input identity chains and exact model SHA checked. Body source mask estimated from neutral backdrop boundaries, largest connected component with holes filled, with thresholds 12/18/24 reported. Original shadow/armor color ambiguity remains. Head trace masks from existing source. Diagnostic color over underlying actual source: green overlap; orange source missed; cyan projection surplus. Direct geometry eye-globe center comparisons do not infer visible pupil or gaze. Profile rightmost row coverage does not recognize semantic nose/lip. Separate feature bands are ROIs, not semantic landmark sets.

Actual run (V10 → neutral face):
- visible head front IoU .88377→.88731, profile .62001→.60533, rear .91732→.91536 under the same fixed projection.
- body front .81470→.81478, side .72876→.72830, rear .81883→.81891 at nominal threshold18. Existing body unchanged; face correction can change body union.
- eye globe centers vs traced source eyes 2.01/1.98→.760/.761px. Under the fixed side mapping rightmost head silhouette at nose row is still 19px short, mouth row 17px, chin row 39px. These are row boundary distances, not proof of physical facial feature geometry, and source side mapping is ambiguous.
- Results indicate specific local alignment improvement but no global appearance improvement claim. Hidden surfaces, actual expression/gaze, material/light fidelity, full motion/device render and commercial suitability remain outside scope.

Receipts retain exact tool/profile/model/source hashes. Generated overlays are local outputs only; their hashes are archived, not duplicate source images or model assets. No changes to game, existing model bytes, central approval or CI.

## 선택형 maker 캐시 연결 (기존 모델 진단 전용)

`run_cached_review.py`는 원래 `source_profile_maker.py`의 `exclusive_output`, `bind_output`, `key`, `dump`, `sha`를 재사용한다. 전신 dispatcher를 변경하면 기존 생산 단계의 exact maker cache key까지 바뀌므로, 이미 만들어진 검토 V10/neutral GLB의 진단만 별도 explicit output identity로 실행한다. 기존 생산기·GLB는 다시 베이크하지 않는다. 이 diagnostic-only lane은 기존 생성/등록의 필수 단계가 아니다.

```sh
python run_cached_review.py --source /path/to/exact/shield.png --glb /path/to/exact/v10.glb --profile shield.profile.json --out /tmp/shield-v10-fidelity-cached
```

같은 명령은 원본·기존 모델·고정 measured profile·tool/maker helper와 dependency 버전 및 10개 출력 파일의 해시가 정확한 경우에만 CACHE_HIT한다. 서로 다른 후보/원본/profile은 별도 출력 폴더를 사용한다. 원래의 production folder에는 진단 결과를 섞지 않는다. `.maker.lock` 및 atomic manifest publication 유지. 유효한 모델/원화가 없거나 pin이 다르면 대체·재구성을 하지 않는다.

### 실제 실행 (2027-01-01, V10 원본 후보)

- 정확한 기존 원화와 V10 GLB로 fresh `source_view_fidelity: BUILT`; 같은 명령 재실행 `CACHE_HIT`, lock 제외 12개 파일(9 overlays + diagnostic receipt + binding + manifest) SHA256 완전 동일. 진단 receipt SHA `d827ae86804d69433366b59cf589f83ea1a9349456226f79a40eafb404c7e205`는 기존 V10 raw diagnostic receipt와 동일. 실제 maker manifest SHA `1f402a12309e320b10a5915f6c33ae40816311722c1b11971da48ef147eb3094`는 [cached-v10-manifest.json](cached-v10-manifest.json)에 보존했다.
- 기존 해골 GLB를 방패 원화와 잘못 넣은 실제 smoke는 exit 2, 출력 폴더 미생성. 새 model/PNG는 repo에 복제하지 않았다.
- 실제 visible head IoU front .88377, side .62001, rear .91732. source geometry의 2D 측정만으로 시각 개선/물성/상용 외형을 승인하지 않는다. 모든 manifest는 visual_approval/game_registration/production_activation=false, HOLD. 새 아트·등록·게임·CI 없음.

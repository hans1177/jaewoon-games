# 방패병 남색 방패 · 상체 전용 동작 보존 (2027-01-02 KST)

사용자 지시: 대기는 `idle_shield`, 방어는 `block_shield`. `shield_guard`는 기본 대기/방어 라우트에서 사용하지 않는다.
이 경로는 기존 `art/.gdignore` 아래의 검토/보존 자료이며 실제 전장에 연결하거나 빌드에 배포하지 않는다.

- `arm_shield_navy_heraldic_native_uv_review.glb`: 실제 승인 방향 남색 장식 방패. 1,968 triangles, 원래 장비 형상 및 UV 보존, 장식 UV와 재질 추가. SHA256 7be8f3b747f846aeab5bbce6424f6b58a9cc68fe66dfbf9785fc293f06abc2fc.
- `shield_idle_block_overlay.json`: 최신 기본 상태별 상체 회전 레이어. idle_shield 313 samples/5.191646s(루프), block_shield 50 samples/0.8s(1회). 11개 spine/left arm 회전만 수정. 정적 기존 장비 손가락 grip은 separate equipped_native_pose.json. source body 69 bones, 132 animations 그대로, root/legs/hand/fingers의 재료와 관절 로컬 동작 보존. 실제 source clip의 상대 상체 이동을 80%/20% 유지하면서 기존 clear block 기준과 섞어 검토했다. 블록 강도/표현의 최종 시각 판정은 미실시.
- `shield_idle_block_review_layer.gd`: 명시된 두 상태만 허용하는 시간 기반 적용 함수. shield_guard 입력은 거부한다. 각각 키와 중간 보간 샘플 기준으로 방패/몸·복장 교차 0. idle 루프 경계도 확인. Godot4.3 실제 363 pose 검사 실패0, shield mount matrix max error 6.8955 µm. Dummy teardown warning 보존. 서로 다른 상태 간 실시간 crossfade는 새로 검증하지 않았다.
- `shield_ready_joint_attack_overlay.json`, `shield_ready_joint_attack_review_layer.gd`, `historical_native_attack_transition.json.gz`: 앞서 확인했던 651키 통합 액션 전체의 원본 보존. 기존 shield_guard 포함된 예전 시연 파일이므로 최신 idle/defense 기본 라우트로 연결하지 않는다. 실제 장비/의상과 동일한 소스로 남겨 별도 이동·달리기·공격 고도화에만 활용한다. #23540 참조.
- `native_idle_block_capture.json.gz`: 최신 바다의 장부 원본 클립의 실제 60Hz 검토 capture. 압축을 풀면 레이어의 source_capture_sha와 일치. `shield_idle_block_receipt.json`과 `native_idle_block_verify.json`에 실제 검사 결과.
- 원본 [human_m.glb](https://github.com/hans1177/jaewoon-games/blob/d9af454616c1ac863c36fd4b9af9c01cd6184065/godot-games/sea-ledger/assets/people/human_m.glb), SHA256 072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661. 기존 동일 모델을 중복 저장하지 않는다. 원본 [arm_shield.glb / arm_mace.glb](https://github.com/hans1177/jaewoon-games/tree/d9af454616c1ac863c36fd4b9af9c01cd6184065/godot-games/sea-ledger/assets/people) 부착 구조와 기존 navy/gold 복장 유지. 이 레이어는 독립 파일이며 standalone full-body GLB가 아니다.

재검증: 정확한 원본 human_m.glb와 equipped/native_pose.json을 인접 `mare-full-source-review/`에 두고, 이 검토 파일을 별도 Godot4.3 project에 복사한 뒤 `gzip -dc native_idle_block_capture.json.gz > native_idle_block_capture.json`, `godot --headless --path . -s verify_idle_block.gd`. 실제 검증 스크립트의 경로는 원래 보존 위치 기준. 새 capture/설계 코드는 이전 고정 원본 실험의 보존용이며 전체 제작 입력을 독립적으로 갖추지 않으면 실행하지 않는다.

승인된 모델 및 레이어를 검토 저장소에 보존하는 작업이다. 기존 본체·게임 코드·워크플로·배포 변경 없음. 전체 상용 품질, 모든 행동/접지/실기기 성능 확인 아님.

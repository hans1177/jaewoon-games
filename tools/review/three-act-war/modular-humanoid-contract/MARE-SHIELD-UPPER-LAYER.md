# 원본69 관절 — 방패 전용 상체 동작 제작 리뷰 레시피

오너 선택: 기존 복장 유지, 방패 전용 동작 제작. 기존 Mare 69관절 132클립, 기존 옷과 방패/철퇴 mount, 기존 #23538 source-native profile을 그대로 유지한다. 새 캐릭터/런타임/보편 승인 아님.

```bash
python -B validate_equipment_upper_layer.py --profile mare-shield-upper-layer.profile.json --body /path/human_m.glb --shield /path/arm_shield.glb --mace /path/arm_mace.glb --decor /path/arm_shield_navy_heraldic_native_uv_review.glb --static /path/equipped/native_pose.json --evidence /path/to/evidence
```

Source-native profile의 정확한 원본, decorative shield 및 wardobe archive 내 equipped/native_pose.json 파일을 준비. 새 profile의 4개 exact ZIP과 실제 통합 영상의 원래 이름/해시를 사용한다. 바이너리/영상/GLB/캡처 재저장 없음.

## 재사용 레시피

1. 해당 장비/복장 조합의 실제 original native capture, 장비 attach, 손가락 기존 grip 초기화, 부위-골격 role을 고정한다. 30 finger rotations는 장착된 기존 grip 초기화이며 raw source animation finger와 동일하다고 가장하지 않는다.
2. 기존 exact capture와 11 allowed torso/left-arm rotation channels에 대한 장비 전용 overlay를 적용한다. root/pelvis/feet/right arm/hand/fingers 및 전 관절 위치·스케일·나머지 회전 불변. apply_reviewed_rotations()는 별도 source pose에 안전하게 회전만 적용하는 재사용 함수이다. 기존 11 역할 이외 채널은 거부. 새로운 장비/캐릭터는 자체 역할·capture·검증 필수. 이 도구는 새 동작의 IK/자동 생성기로 가장하지 않는다.
3. 현재 실제 authoring recipe의 단계는 source guard/block 중앙21키 및 walk(209), 해당 exact prefix 확장 run(400), 공격(651)이다. 원래 단계별 source/overlay/authoring script 해시를 profile이 고정한다. 새 상체 rhythm 0.4 spine / 0.3 left arm, 기존 clean guard frame25, 실제 block·walk·run·attack transitions와 90 attack keys 기반 선택. 기존 source local finger/grip, foot/leg/root 보존.
4. 실제 key/midpoint collision geometry receipts와 native mount/foot/rig verification을 단계별 검사. 현재 651 keys+650 mids에서 샘플된 방패-body/garment pairs0, native failures0; 이 결과는 해당 샘플 범위만이다. 실제 651 key overlay를 독립 in-memory 적용하여 protected locals 정확, foot/pelvis global matrix delta0, shield world mount max error4.805e-6 확인. 기존 central21 원본 키 exact. 우선 기존 native proof 재사용, 새 BVH/Godot/영상 재실행 아님. 기존 dummy mesh cleanup warning 기록.
5. Source captured right hand world path는 torso 영향으로 바뀌며 raw source와 global exact라고 하지 않는다. 기존 mace grasp overlap 원본 및 후보 90 keys 동일 560 peak/50,318 sum, 4 measured frames 모두 right hand/digit dominant, grip prop 제외. 이것을 방패 pairs0과 혼동하거나 완전 grasp 승인으로 표현하지 않는다.

실제 CLI exit0 REVIEW_ONLY_HOLD, changed archive, missing mace archive, run archive 대신 attack archive 교체 모두 exit2. 합성 protected-foot rotation 채널 reject. 원본 발 접지, 장비 모든 동작 접촉, 시각·상용 품질은 미승인. 현재 통합 실제 영상 hash 확인은 rendering 재실행/실기기 승인 아님. 사용자 만족 전 다른 캐릭터, 범용 maker 완료, 게임/CI/runtime/등록/출시 변경 없음.

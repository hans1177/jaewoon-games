# 바다의 장부 원본 69 관절 — 새 방패병 제작 방향 (검토전용)

오너 최신 지시 “이상해 바다장부로해그냥”. 기존 hybrid152 및 이전 실험의 HOLD 증거는 역사 기록으로 유지한다. 현재 방패병은 기존 원본 신체/69관절/132클립을 유지하며 옷과 장비의 시각 변경을 독립 처리하는 방향이다. 이전 계획의 모델 전송 금지와는 다른, 오너가 직접 승인한 원본 사용 검토 범위이며 실제 게임 경로에 복사/활성화하지 않는다.

원본은 Sea Ledger `godot-games/sea-ledger/assets/people/human_m.glb` at d9af4546 (Git blob8c4c5315…, SHA072e0568…), 기존 CC0 body lineage이며 CMU 기존 승인 범위와 UAL CC0 모션 출처는 별도 유지한다. 기존 prop arm_shield, arm_mace도 같은 원본 ref/정확 Git blob과 SHA를 사용. 현재 검토가 라이선스 발급자/저작권을 새로 독립 인증한 것은 아니다.

```bash
python -B validate_mare_source_native.py --profile mare-source-native.profile.json --body /path/human_m.glb --shield /path/arm_shield.glb --mace /path/arm_mace.glb --evidence /path/to/native-evidence
```

새 profile에 명시된 Library 5개 파일의 정확한 원본 이름/해시만 준비. repo에 GLB/원화/영상/ZIP 중복 저장 없음. 실제 3개 원본 GLB Git blob 재계산 일치, 원본222 nodes/152 meshes/69 bones/132 unique clips, neck/wrist/foot 계층 및 wardrobe module membership 확인. BodyLayer와 gait exact native source receipt, 4 original clips 321 pose samples (65 walk/45 run/121 guard/90 shield_2) 모두 stored failures0 검증. 원래 floor/contact/slip 지표 보존; planted frames0이고 floor/공격 slide 문제는 아직 있음. 이 도구는 기존 실제 증거를 읽어서 입증하는 것으로 native나 영상 새 재실행 아님.

- Navy-gold actual wardrobe: source-native voyager 모듈 16개, tint override5, 기존 69/132 그대로. Soldier 신규 갑옷 제작 아님. Static guard actual native bone and prop transform receipt는 cosmetic receipt와 완전히 동일. Shield lowerarm_l, mace hand_r의 기존 local/world attachment 및 finger function 보존.
- 장식방패 실제 1,968 tris original nodes/accessor/bufferView/BIN prefix 그대로. POSITION/NORMAL/indices 동일, 원래 UV0→UV1 보존하고 decor UV를 native 첫 채널로 라우팅. 실제 headless override wood/iron 각각 1024×1024 albedo restore와 mount exact. Source worn shader override 재현/복원은 fixture binding 증거, full game shader/raster 아님.
- 기존 실제 영상은 source-native pose evidence와 함께 retained Library media hash 검증; 기존 navy-gold static render는 Blender CPU/색상 근사, 새 native raster 아님. 동일 원래 방패와 decorative 양쪽에서 옷자락 intersection 보류; guard/attack garment fit, 손/장비 접촉, natural motion/외형과 device raster 승인 미완료. Dummy mesh cleanup warning 기록.
- 현재 exit0 REVIEW_ONLY_HOLD, tamper/missing archive, decorative non-compatible variant, old hybrid152 as body 모두 exit2. 사용자가 충분히 자연스럽다고 판단하기 전 다른 캐릭터, 범용 maker 완성, 게임 등록/활성화 없음. 기존 central 정책/CI/runtime 손대지 않는다.

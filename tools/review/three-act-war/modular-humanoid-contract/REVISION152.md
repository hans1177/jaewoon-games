# 방패병 152 자세 교정 — 별도 exact revision review

기존 full147 profile과 actual receipt는 수정하지 않았다. 이 optional 실행형 review는 exact previous151 GLB (049c1e4d…)와 exact current152 GLB (657e81af…)만 검사한다. 다른 캐릭터나 다른 해시에는 적용하지 않고, 실제 최신151/152 Library 기록을 사용한다. 이미지·GLB·ZIP·동영상 재보관 없음.

```bash
python -B validate_revision152.py --profile shield-full152.profile.json --previous /path/phase_boot_thumb_grounded_review.glb --current /path/lateral_stance_review.glb --evidence /path/to/evidence
```

evidence 폴더에는 profile에 명시된 Library 파일 5개(원래 이름/해시)만 준비한다. 기존147 profile은 동일 디렉터리에 유지한다.

- 실제 exact 151→152 GLB JSON 및 BIN 비교: 151 원래 animation/accessor/bufferView prefix 그대로, 기존 nodes/meshes/skins/materials/images/textures/scene/sampler 그대로. 49채널 새 stance clip에서 여섯 thigh/shin/foot L/R rotation output만 추가 확인. 현재 152 clips, 34 active meshes, 51 joints, inactive legacy meshes 3.
- 151 기존 실제 controller two loops: ready→prepare→approach→attack→recover→ready_return, 각 loop374 samples, 748 native samples failures0, 898 exact mesh pose replay plate triangle pairs max0. Attack max adjacent plate step0.162884m, speed residual remains; dummy renderer shutdown mesh error log도 기록. 실제 Godot4.3 headless evidence 및 offline Blender pose capture video, GPU/device native raster 아님. Video hash는 retained Library media hash이고 summary의 offline capture SHA는 임시 GLB SHA, 동영상 SHA로 혼동하지 않는다.
- 152 stance recovered receipt: walk/run 321 prior measured samples, lateral projected interval overlap26→0, gap -12.259→+5.181mm, exact prior151 clips and 51 joints. 현재 실제 152 model 비교는 독립 실행했으나 152 native stance receipt 자체는 scratch reset 후 기존 관측을 복원한 것이며 fresh native/raster 실행 아님. 이미지 hash만 검증, visual approval 아님.
- 152 새 stance clip의 자동 상태전환 actual runtime/foot support/grip-contact/arm clearance는 새 exact evidence 필요. 151 controller 통과를 152에 재승인하지 않는다. 152 right grip overlap127/127은 실제 접촉의 시각 승인 아님. 사용자 외형·모션이 충분히 자연스러울 때만 다른 캐릭터로 넘어간다. 다음 캐릭터, 전체 범용 maker, 게임 연동 승인 없음.

실제 CLI exit0 REVIEW_ONLY_HOLD. summary byte tamper, stance receipt 누락, 이전151 모델을 현재152로 교체, 이전151 controller zip을 현재152 stance receipt로 교체 모두 exit2. 게임/CI/중앙 정책/등록 변경 없음.

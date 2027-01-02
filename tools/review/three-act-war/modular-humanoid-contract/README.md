# 공통 인간형 제작기: 재사용 계약 / 방패병 실제 리뷰

사용자 방향: 방패병 외형·접촉·액션이 충분히 자연스러워질 때만 다음 캐릭터로 이동. 이 문서나 native PASS가 새 캐릭터 제작 승인 또는 등록 허가를 뜻하지 않는다.

## 공통 설계 (현재 실제 모듈과 연결)

- 원화 폴더의 본체/얼굴/손/헤어/장비 출처, SHA, 사용 목적 및 라이선스를 독립적으로 관리한다. 합성 참조를 실제 3D 복원 완료나 사용 권리로 혼동하지 않는다. 기존 #23523의 exact-source discovery, #23518의 잠금/해시 캐시, #23528의 얼굴/헤어 stage recipe, #23532의 실제 Mare 손 역할 매핑 패턴을 재사용한다. 이들의 현행 핀과 작업 모델은 방패병 전용이다.
- 기준 몸체 하나, 의미 역할(root/hips/spine/neck/head, L/R forearm/wrist/palm, shin/foot, 선택 장비 socket)을 매핑한다. 목 하단과 손목 둘레의 실제 경계 링, 상대 위치/방향과 skin weights/inverse binds, 발바닥과 바닥 접촉 기준을 기록한다. 다른 캐릭터의 절대 길이를 강제하지 않고 자신의 기준 높이에 대해 비율을 기록, 체형/나이/복장별 실제 원화에 맞게 조정한다. 이 도구의 hips-local translation 정상화 비율은 관측값이고 신장 대비 미술 비율 승인 기준이 아니다.
- 얼굴·머리카락·눈/눈썹·양손·신발·몸체·장갑/어깨 등은 독립 mesh role에 연결한다. 교체된 옛 mesh node는 활성 scene에서 제외하고, 미사용 데이터는 별도 용량 개선 단계(같은 결과 보존 확인 뒤)에서 제거한다. 활성 mesh 이름, skin membership와 부모 joint를 검증하되 실제 skin weight/UV/충돌 검증으로 과장하지 않는다.
- 텍스처/UV/material: 목·손목 경계 색/normal/UV chart, 손 피부/손톱, 발목/신발, 옷과 갑옷 경계를 동일한 조명에서 직접 확인한다. 서로 다른 소재/의미 영역을 무분별하게 블렌딩하지 않는다. 실제 모션 후 prop grip과 방패/팔/어깨 clipping, 발 접지, 걷기→달리기→행동 전환을 정확 최종 assembled 모델의 해당 clip별로 확인한다.
- 정확 GLB와 리그·모션 native import/pose proof, 대표 실제 raster/video를 별도 묶는다. 네이티브 headless pose PASS가 미술/디바이스 렌더 승인이 아니다. 현재 평가자의 충분히 자연스러운 외형 및 장비·액션 확인 전에는 HOLD, 다른 캐릭터 적용도 HOLD. 한 캐릭터의 결과를 타 캐릭터에 그대로 재현한다고 약속하지 않는다. 공통 역할 구조는 재사용 가능하나 실제 다른 캐릭터 검증 필요.

## 현재 실행형 리뷰

```bash
python validate_review.py --profile shield-full147.profile.json --glb /path/to/full147_continuous_review.glb --evidence evidence --sources /path/to/references
```

references 폴더에는 기존 원본 `shield.png`, `shield_face_neutral_reference.png`, `shield_hands_neutral_reference.png`의 정확한 바이트만 준비한다. 여기에는 이미지나 GLB를 재보관하지 않았다. 실제 full147 GLB SHA312f3a70… 및 source 3개와 기존 receipt 6개를 읽어 검증했다. Native receipt 자체에 후보 SHA가 없으므로 observed receipt hash와 assembly 증거를 함께 보며, 이 도구가 native를 새로 실행했다는 뜻은 아니다. 기존 146 clips exact, 새 연속 clip 49 channels/4.4667s, 기존 native 샘플 22,338(델타0), 활성 mesh nodes34, 51 unique joints, 3 legacy inactive mesh records. 실제 exact run exit0 REVIEW_ONLY_HOLD, receipt 한 바이트 추가·누락·다른 GLB는 모두 exit2. 현재 profile은 shield 고유 evidence adapter이며 공통 구조 검사만 분리 재사용 가능. 두 번째 실제 캐릭터 검증 전 범용 maker 완료 아님.

게임/CI/중앙 규칙 변경 없음. 소스 라이선스 완전성 및 실제 모든 clip/최종 바닥·접촉·외형은 아직 승인되지 않음.

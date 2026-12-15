# 주민 소매 3종 · 수입 구조 후보 (보류)

이 폴더는 기존 CC0 원본과 같은 피부·소매·손·팔보호대의 형태를 유지하는 소스 후보만 보관합니다. `assets` 자동 입고·Roblox 등록·권한·게임 연결·배포는 변경하지 않습니다. 이 후보를 실제 착용이나 등록 성공으로 세지 않습니다.

## 기존 실물에서 확인된 내용

[49095340736 보고서](https://github.com/hans1177/jaewoon-games/blob/cc343f9234adad03686861f47bc4a8febf51f14a/runs/49095340736/report.json) 8·75단계와 [49096805161 보고서](https://github.com/hans1177/jaewoon-games/blob/76bf99791422afdbaf14c6d82733c7030e8249b2/runs/49096805161/report.json) 75단계에서 기존 등록 실물을 실제로 읽었습니다. [후속 49220586964 실행](https://github.com/hans1177/jaewoon-games/actions/runs/49220586964/job/151421101989)에서 중국 남성과 Nordic 남·여, Colonial 여성의 해당 소매가 `source joint pair missing`으로 실패했습니다.

| 등록 원본 | 원본 몸체의 재질 묶음 | Studio에서 읽은 MeshPart별 Bone |
|---|---:|---|
| 여성 평민 소매 `119141427587574` (비교군, 변경 안 함) | 1 | 51 |
| 남성 평민 소매 `118468524438785` | 2 | 0, 0 |
| 남성 레인저 소매 `106530919132699` | 2 | 0, 0 |
| 여성 레인저 소매 `123093022773623` | 2 + 별도 팔보호대 1 | 0, 0, 0 |

세 원본 13,333정점은 모두 정점당 실제 가중치 1~4개, 양자화 합 255, 0 가중 Root, 유효한 joint 인덱스입니다. 양쪽 어깨/팔꿈치와 척추 가중치는 원본에 있습니다. 따라서 바지 #19333의 5뼈 문제를 소매의 원인으로 볼 근거는 없습니다. 실물에 Bone이 없는 것은 확정이지만 다중 재질 묶음이 그 원인이라는 건 아직 가설입니다. 여성 레인저의 별도 1재질 팔보호대까지 Bone이 없었고 남성 보조 UV·여성 고차 정점색도 서로 다릅니다.

## 후보가 바꾸는 한 가지

몸체에서 두 번째 렌더링 묶음만 같은 부모 아래 명시적인 mesh node로 옮기고, 원본 mesh primitive·재질·스킨·변환 참조를 그대로 둡니다. 첫째 묶음과 여성 레인저 팔보호대는 기존 노드입니다. 3개 후보 모두 원본 GLB 바이너리 덩어리와 SHA-256이 같고, 정점/삼각형/UV/노멀/정점색/가중치/역바인드·뼈대가 그대로입니다. 파일 전체 해시는 JSON 노드 구조 변화 때문에 다릅니다. 합계 18,774삼각형 유지. 가짜 뼈, 대체 옷, 텍스처 재생성, 메인 게임 코드는 없습니다.

[Khronos glTF 스킨 정의](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html#skins) 및 [Roblox 공식 모델링 규격](https://create.roblox.com/docs/art/modeling/specifications#rigging-and-skinning) 기준입니다. 이후 작업이 허용될 때만 [Studio Importer](https://create.roblox.com/docs/studio/importer)에서 Roblox 업로드를 끈 상태로 정상군·기존 원본·후보를 같은 설정으로 비교합니다. 원본과 같은 위치/형상 및 실제 MeshPart별 Bones, 양쪽 어깨·팔꿈치와 손의 움직임을 보지 않고는 입고하지 않습니다. 그 확인은 이번 작업에 포함하지 않습니다.

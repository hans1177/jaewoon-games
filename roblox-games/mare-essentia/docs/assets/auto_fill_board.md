# 자동 채우기 현황판

갱신: 2026-12-21 20:51 UTC · 원본: `docs/auto_placement_needed.csv` (드롭박스 인입 때마다 자동 갱신)

> 배치 슬롯 수와 실제 수급할 고유 자산 수는 별개다. 공용 재사용은 기존 코드의 확인된 대체 경로만 집계하며 Studio 실배치는 미검증이다. 동일 종 등록 원본의 연결·검수 대기는 권한·등록정보 확인에 포함하며 재수급하지 않는다.

| 장면 | 배치 슬롯 | 전용 등록·권한 | 공용 재사용 가능 | 등록 대기 | 권한·정보 확인 | 원본 필요 |
|---|---:|---:|---:|---:|---:|---:|
| 항구 | 3778 | 128 | 518 | 17 | 0 | 3115 |
| 지상 탐험 | 593 | 71 | 0 | 10 | 0 | 512 |
| 해전 | 81 | 81 | 0 | 0 | 0 | 0 |
| 항해 | 0 | 0 | 0 | 0 | 0 | 0 |
| 백과 실물 | 107 | 59 | 0 | 5 | 0 | 43 |

## 실제 고유 자산 수급

| 상태 | 고유 자산 수 |
|---|---:|
| 원본 필요 | 3670 |
| 원본 있음·등록 대기 | 32 |
| 권한·등록정보 확인 | 0 |

## 오늘 만들 것 (상위 10개)

드롭박스 `/Vibe2Transfer/inbox/<그룹>/<파일>` 로 이 이름 그대로 올리면 자동 등록·배치된다. 양식은 각 지시서(`docs/READ_FIRST.md` 3-2절).

| 순위 | 파일 | 장면 | 어디/무엇 | 용도 |
|---|---|---|---|---|
| 1 | `Town/alexandria_landmark_full.glb` | 항구 | alexandria 알렉산드리아 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 2 | `Town/amsterdam_landmark_full.glb` | 항구 | amsterdam 암스테르담 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 3 | `Town/boston_landmark_full.glb` | 항구 | boston 보스턴 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 4 | `Town/calicut_landmark_full.glb` | 항구 | calicut 캘리컷 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 5 | `Town/goa_landmark_full.glb` | 항구 | goa 고아 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 6 | `Town/istanbul_landmark_full.glb` | 항구 | istanbul 이스탄불 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 7 | `Town/malacca_landmark_full.glb` | 항구 | malacca 말라카 | 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개 |
| 8 | `Animals/am_anaconda.glb` | 백과 실물 | am_anaconda 아나콘다 | 탐험 발견물 전용 실물(reptile) · 필요 슬롯 1개 |
| 9 | `Animals/am_cod_grand.glb` | 백과 실물 | am_cod_grand 그랜드뱅크 대구 | 탐험 발견물 전용 실물(fish) · 필요 슬롯 1개 |
| 10 | `Terrain/field_acre_crusader.glb` | 지상 탐험 | acre_crusader 아크레 십자군 성채 (acre) | 탐험지 원경 대표 지형 · 필요 슬롯 1개 |

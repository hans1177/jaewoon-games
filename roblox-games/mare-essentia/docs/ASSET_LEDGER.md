# 자산 장부 요약 (자동 생성: tools/mare_asset_ledger.py)

- 등록 3466개 · 사용 3452개 · 항구 181곳
- 처리: CHECK_RUNTIME 919, KEEP_PUBLIC 4, RETIRE 14, REUPLOAD 2529
- 사용 근거: dynamic 919, name 1086, none 14, port 321, prefix 464, static 662

| 장부번호 | 대분류 | 중분류 | 재등록 | 실행확인 필요 | 공개유지 | 정리(미사용) | 원본없음/검토 |
|---|---|---|---|---|---|---|---|
| ANI-FRM-#### | Animals | 가축·기타 동물 | 17 | 24 | 0 | 0 | 0 |
| ANI-VIB-#### | Animals | 바이브 생성 동물 | 66 | 0 | 0 | 0 | 0 |
| CRD-ETC-#### | CardArt | 기타 카드 | 318 | 102 | 0 | 0 | 0 |
| CRD-EVT-#### | CardArt | 이벤트 카드 | 100 | 0 | 0 | 0 | 0 |
| CRD-LDR-#### | CardArt | 인물 카드 | 13 | 0 | 0 | 0 | 0 |
| CRD-REG-#### | CardArt | 지역 카드 | 243 | 0 | 0 | 0 | 0 |
| CRD-UI-#### | CardArt | UI 장식 | 116 | 45 | 0 | 0 | 0 |
| CRD-ZOO-#### | CardArt | 동물 도감 | 44 | 0 | 0 | 0 | 0 |
| CGO-GEN-#### | Cargo | 일반 | 119 | 54 | 0 | 0 | 0 |
| CAS-GEN-#### | Castle | 일반 | 22 | 0 | 0 | 9 | 0 |
| GDS-GEN-#### | Goods | 일반 | 83 | 33 | 0 | 0 | 0 |
| INT-GEN-#### | Interior | 일반 | 14 | 0 | 0 | 3 | 0 |
| MAT-GEN-#### | Materials | 일반 | 8 | 0 | 0 | 2 | 0 |
| MNU-GEN-#### | Menu | 일반 | 42 | 10 | 0 | 0 | 0 |
| MON-BOS-#### | Monsters | 보스 | 5 | 1 | 0 | 0 | 0 |
| MON-ETC-#### | Monsters | 기타 몹 | 7 | 6 | 0 | 0 | 0 |
| NAV-GEN-#### | Naval | 일반 | 64 | 286 | 0 | 0 | 0 |
| PPL-ACC-#### | People | 장신구 | 77 | 59 | 1 | 0 | 0 |
| PPL-CLO-#### | People | 의상 | 3 | 30 | 2 | 0 | 0 |
| PPL-HAR-#### | People | 헤어 | 27 | 30 | 0 | 0 | 0 |
| PPL-HAT-#### | People | 모자·머리장식 | 18 | 58 | 0 | 0 | 0 |
| PPL-RIG-#### | People | 골격·기본 몸 | 5 | 29 | 1 | 0 | 0 |
| POR-GEN-#### | Portraits | 일반 | 275 | 20 | 0 | 0 | 0 |
| REL-GEN-#### | Relics | 일반 | 36 | 15 | 0 | 0 | 0 |
| TER-CLF-#### | Terrain | 절벽·언덕 | 2 | 0 | 0 | 0 | 0 |
| TER-ETC-#### | Terrain | 기타 지형 | 89 | 20 | 0 | 0 | 0 |
| TER-FLD-#### | Terrain | 필드 원경 | 72 | 0 | 0 | 0 | 0 |
| TER-RCK-#### | Terrain | 바위 | 52 | 0 | 0 | 0 | 0 |
| TER-TRE-#### | Terrain | 나무·식생 | 76 | 13 | 0 | 0 | 0 |
| TWN-BLD-#### | Town | 항구 건물 | 102 | 7 | 0 | 0 | 0 |
| TWN-KEN-#### | Town | 공용 소품(Kenney 등) | 113 | 50 | 0 | 0 | 0 |
| TWN-LMK-#### | Town | 랜드마크 | 12 | 1 | 0 | 0 | 0 |
| TWN-LMP-#### | Town | 가로등 | 26 | 3 | 0 | 0 | 0 |
| TWN-PLZ-#### | Town | 광장 | 20 | 1 | 0 | 0 | 0 |
| TWN-PRP-#### | Town | 마을 소품 | 111 | 22 | 0 | 0 | 0 |
| TWN-STL-#### | Town | 가판대 | 132 | 0 | 0 | 0 | 0 |

- 장부번호는 한 번 정해지면 바뀌지 않는다(새 자산은 분류 끝에 이어 붙음).
- RETIRE는 등록 목록에서만 빼고 원본 파일은 보관한다. 다시 쓰면 같은 장부번호로 재등록.
- 재등록 뒤 newAssetId가 채워지고, oldAssetId는 되돌리기용으로 남긴다.

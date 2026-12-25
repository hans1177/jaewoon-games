# 마레 일반 항해 장비 3D 원본 제작

`Gear.luau`와 `Perk.BuyGear`가 사용하는 6개 장비 ID만 대상이다. `assets-wanted.json`의 `naval-reward-equipment-models` 정확한 Relics 파일명과 일치시켰다.

| 실제 장비 ID | 새 원본 대상 | 삼각면 |
| --- | --- | ---: |
| ledger | Relics/ledger | 1716 |
| medicine_chest | Relics/medicine-chest | 2188 |
| lucky_charm | Relics/lucky-charm | 1280 |
| sextant | Relics/sextant | 1492 |
| brass_telescope | Relics/brass-telescope | 1968 |
| naval_chart | Relics/naval-chart | 984 |

```text
blender -b --python tools/vibe_misc_gear.py -- --out <private-review-directory> --preview
```

외부 메시·이미지를 쓰지 않은 프로젝트 자체 절차 제작물이다. 손으로 들고 다니는 망원경과 가상의 해도이며 장착 조준·공격 모델은 아니다. `--preview`는 결과 GLB를 새 장면에 다시 읽어 그린다. Blender 5.3에서 여섯 개 내보내기/재임포트와 기존 색 손실 검사, 길이 및 정확한 SHA 일치를 확인했다. 모든 출력은 비공개 출처 검수 대기다. 기존 파일이 있으면 덮어쓰지 않는다.

이번 작업은 제작 원본을 만들기 위한 도구만 제공한다. 구입·보상·장착·저장/효과와 Roblox 등록 권한은 바꾸지 않는다. 기존 등록된 육분의 카드 원화, 암스테르담 탐험 배경, 일반 지도와 일기장은 이 장비 모델을 대신하지 않는다. 방어구·무기·획득 정의가 없는 향후 디자인 항목과 화물은 범위 밖이다.

# 기존 보유 원화 우선 재사용 — SEA LEDGER · 1517
2026-12-25, 오너 확인: 기존 보유 원화와 별도 제작분을 구분해 중복 제작하지 않는다. 스팀/안드로이드 Godot 본편을 위한 **후보 자산 명세**이며, 런타임 연결·상점 게시·새 원화 생성 결과가 아니다.

## 실제 보유 원화 우선 후보 4장

정본 `c484e3308cb8e1081d38849b8a6d86ddc228975d`의 파일 blob, 기존 승인표 `APPROVED_IMAGES.json` blob `21cadbac0ac14d945deaeabaad8997a85e5ea29f`의 exact SHA-256, 동일 원본 sidecar의 PROJECT_ORIGINAL_ART 및 오너 표기가 모두 일치. 실제 PNG를 읽어 SHA-256, 해상도, RGB/RGBA와 4장 썸네일 착장·화풍을 대조했다. 4장 모두 몸통 노출은 관찰되지 않았다. 작품별 AI 생성 여부는 현재 sidecar에 명시되지 않아 Steam 공개 기록 준비 전 **확인 필요**(AI 콘텐츠로 보수적으로 취급하고 최종 공개 전 근거 확보). 기존 권리 및 보안 제한을 해제하는 문서가 아니다.

| 원본 (roblox-games/mare-essentia/assets/ 아래) | 기존 승인 SHA-256 | 원본 크기 | 추천 용도 |
|---|---|---|---|
| [cardart/geo_cape_good_hope.png](../../../../roblox-games/mare-essentia/assets/cardart/geo_cape_good_hope.png) | fa3da12816efc66b421848e4784233ded1da440fdb1ddfa1f373833cde43c0af | 1049×1499 RGBA | 항해 지식카드, 바다·빛·회화 스타일 참고 |
| [cardart/geo_gulf_finland.png](../../../../roblox-games/mare-essentia/assets/cardart/geo_gulf_finland.png) | de18cf1a38d37062aebce9a50ca31441c9d6d556f228cfe835d3818cae3651dc | 1049×1499 RGBA | 북유럽 항해 지식카드, 냉색 환경 참고 |
| [portraits/hero_portugal_v2_04.png](../../../../roblox-games/mare-essentia/assets/portraits/hero_portugal_v2_04.png) | 766a732a8ddb345c5cce73fa633e965990b874d4e99c719d5c39276880324a14 | 512×672 RGB | 포르투갈 선장 초상·재질/광원 참고 |
| [portraits/hero_swahili_v2_02.png](../../../../roblox-games/mare-essentia/assets/portraits/hero_swahili_v2_02.png) | e1d49774999101616e20dd7de9d575530b15950b37ce4b0108e5e3911cf3fc39 | 512×672 RGB | 스와힐리 선장 초상·의복 색/개성 참고 |

원본 coastal 카드 2장은 세로 비율이 맞는 카드 슬롯 또는 그림형 정보 화면으로 사용; 가로 배경/Steam 캡슐로 단순 늘리지 않는다. 기존 초상 2장은 전신 디자인 또는 리깅의 proof가 아니므로 **새 7~7.5등신 전/후/측면+표정 시트의 제작 필요성은 그대로** 유지. 소스 일치 Git blob: bf341fcdf93ed5ff66305cd6c499c0df9ab73cd5 / 1e62719a9f2ed7de7db12688c1f2ac70e8bd2ce4 / e4d6a63635134f2bbe1d9cfdf140828951ab228c / 7fa66e532fc6654d142bb946ac026175d452a2f4. 실제 이전 승인 기록은 기존 판본에 대한 승인이지 Godot 게임 실행의 검증은 아니다.

## 기존 자산 후보 규모 (메타데이터, 완료 수치 아님)

main Git tree 17,488 entries(트리 잘림 false)와 기존 승인표 키를 대조. CardArt 승인키 중 SEALED.json 및 nw_01 해당 5건을 제외하고, 유형별 직접 원본 파일명(.png/.jpg/.jpeg/.webp)과 같은 이름의 sidecar 존재를 확인. Menu는 `assets/icons` 경로(필요시 .svg 포함). 동일 키의 복수 형식은 하나로 계산. **아래는 원본 후보 개수, 각 파일 해시·시각·권리·AI 생성·Godot 적용은 아직 검증하지 않은 숫자**.

| 종류 | 기존 승인 키 | 봉인 제외 후 원본 있는 키 | 같은 이름 sidecar 존재 |
|---|---:|---:|---:|
| 지식·배틀·장면 원화(CardArt) | 929 | 924 | 689 |
| 초상 | 348 | 347 | 266 |
| 재질 그림 | 10 | 10 | 10 |
| 상품 그림 | 116 | 116 | 15 |
| 메뉴/아이콘 | 52 | 52 | 8 |
| 합계 | 1455 | 1449 | 988 |

봉인에 올라간 승인키 5건은 무조건 제외. 초상 원본키 1건은 직접 파일명이 확인되지 않음. CardArt 15키는 여러 형식의 파일이 있어 exact 승인 SHA와 해상도로 하나를 고른다. 나머지 sidecar 없는 후보도 권리를 추정해서 사용하지 않음. `ART_EXPOSURE_RULE.md`의 추가 위험 후보와 전체 인물 노출 규칙까지 적용한다. 새 자동 검사·승인 관문을 추가하지 않는다. 이미 보류된 원본·Roblox 전용/라이선스 불명 자산 및 해당 계정의 CDN 파일은 옮기지 않는다.

## 실사용 순서
1. S2 교역 화면: 이미 있는 항구/교역품 그림과 아이콘에서 실제 사용 슬롯 확인 → 정확한 원본 선택 및 출처/AI 여부 확인 → 필요한 파일만 Godot 프로젝트에 동일 원본으로 연결. 최초 화면에는 지도·장부·항구의 필요 자산만 준비해 초기 Android 150MB 목표를 지킨다.
2. S5 주인공: 기존 초상은 초상으로 유지, 새 7~7.5등신 디자인과 움직임에 필요한 복장/메시만 별도 제작. 15국×3계층×2성별 90벌 팔레트·디자인표 재사용하고 R15 메시를 그대로 쓰지 않는다.
3. S6/S7/S8: 서막/지식/동물·배틀 등 실제 등장 슬롯별 기존 원본 우선. `SEALED.json`, `ART_EXPOSURE_RULE.md`, 소스 불명/권리 제한은 제외. 기존 3D 원본 GLB/모션도 exact source/license 기반으로 재사용 후보이며, 현재 184개 animals GLB(중복/후보 포함, 전부 재사용 가능 뜻 아님); 움직임·리타깃·Godot 렌더 확인 필요.
4. 새 생성은 기존 원화의 빈 슬롯·전신 시트·필요한 화면형 원화·새 캡슐 위주. 기존 이미지와 같은 슬롯의 새 제작으로 비용/시간을 낭비하지 않는다.
5. Claude가 실제 게임 UI 슬롯/용도 선택 후, 승인·원본·라이선스 확인된 파일은 source SHA와 실제 대상 파일별 AI 여부를 `ASSET_SOURCES.md`에 남기고 원래 RGB/RGBA 원본을 보존한다. 실제 1280×720 및 800×360 화면 확인을 완료 판정과 구분한다.

이 PR은 후보 목록/근거만 추가한다. 원본을 중복 복제하거나 변경하지 않았으며, AI 원화 새 생성 또는 Godot 적용 완료를 의미하지 않는다. 현재 이미지 생성 429 한도 해제 전 기존 원본을 우선 활용할 수 있다.

참고: `assets/APPROVED_IMAGES.json`, `assets/cardart/SEALED.json` (blob 769767fe3e80777ef136b4f04729c13c6fd652b8), `assets/SOURCES.md` (c043d022c8d30ed3e6a387bdc6fbcbf301c0fc05), `docs/STEAM_GODOT_EDITION.md`, `docs/ART_EXPOSURE_RULE.md`. 원본/권리/검수 상태를 분리하고, 실제 변경은 별도 충돌 없는 PR로 한다.

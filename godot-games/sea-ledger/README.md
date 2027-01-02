# 바다의 장부 (SEA LEDGER · 1517) — Godot 4 스팀판

정본 지시서: `roblox-games/mare-essentia/docs/STEAM_GODOT_EDITION.md`

## 실행
- Godot 4.3 이상으로 이 폴더(`project.godot`)를 연다.
- 조종: W/S 또는 ↑/↓ 속도, A/D 또는 ←/→ 키, E 입항/출항.
- 촬영(자동 확인용): `godot --path . -- --shot=out.png` (150프레임 뒤 저장하고 종료).

## 데이터
- `data/ports.json`: 로블록스판 `Ports.luau`에서 뽑은 항구 181·상품 122·국가 15. `tools/export_data.luau`로 다시 뽑는다. 여기서 숫자를 직접 고치지 않는다.

## 자산
- `assets/`의 GLB는 `roblox-games/mare-essentia/assets/`의 프로젝트 원본·CC0 자산을 복사했다. 출처는 `ASSET_SOURCES.md`.

## 진행
- S0 기반: 프로젝트·데이터 추출 ✔
- S1 첫 장면: 바다 셰이더(게르스트너 3겹)·하늘·항구·카락선 조종·파도 타기·입항 표시 ✔ (`docs/s1_first_scene.png`). 배 질감과 항구 규모는 다음 회차에 다듬는다.

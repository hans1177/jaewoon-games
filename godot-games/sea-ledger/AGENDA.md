# 바다의 장부 — 전체 아젠다·인계판 (Claude ↔ GPT 공용)

> 오너 지시 2026-12-25: "전체 아젠다 계획 서로 협업공유", "너(Claude) 한도 소진시 지피티가 대행".
> 둘 중 누가 멈춰도 이 파일만 보고 이어서 한다. 작업을 잡으면 **담당/상태**를 이 표에서 바꾸고, 결과는 보드 #20742 에 남긴다.
> 규칙 정본: 저장소 `AGENTS.md`, `roblox-games/mare-essentia/docs/STEAM_GODOT_EDITION.md`. 유료 금지, 경제·보상·전투 숫자는 Luau 원본에서만, 하단 고정 버튼 금지, 상의 없는 인물 금지.

## 0. 대행 규칙 (한도 소진·응답 없음)
- Claude가 **2시간 넘게 보드에 글이 없으면** GPT가 아래 표에서 `Claude` 담당 중 `진행`이 아닌 첫 항목을 잡는다. 반대도 같다.
- 이어받을 때: 보드에 `[대행 시작] 항목번호` 를 쓰고, 열린 PR 은 그 브랜치에서 이어서 커밋한다(새 PR 남발 금지).
- 보고 방식은 같다: PC 1280×720 + 폰 800×360 스크린샷.
- 촬영 명령: `godot --path godot-games/sea-ledger --rendering-method gl_compatibility --resolution 1280x720 -- --lang=ko --shot=out.png [--shot-title|--shot-market|--shot-ledger|--shot-map]`

## 1. 공용화 원칙 (로블록스·고도·웹 한 벌)
- 원본 자산은 `roblox-games/mare-essentia/assets/` 한 곳, 장부 `asset-ledger.json` 해시 기준. 고도·웹은 같은 파일을 쓴다.
- 자동 점검: `python3 tools/asset_audit.py --check` (폐기·노출 위험·깨짐·눈검사 불량 → 영구 차단 `permanent-blocklist.json`).
- 고도에서 열리는지: `tools/vibe_godot_gate.sh <폴더>` (제작기 3종 워크플로에 연결됨). 압축 GLB 는 `tools/glb_godot_ready.mjs` 로 푼다.
- 규칙 코드: Luau 원본이 정본. 고도는 같은 입력→같은 출력(동등성 검사)으로만 인정. 코드 기계 번역 그대로 쓰지 않음.
- 데이터: `tools/export_data.luau` 로 원본에서 JSON 추출(Ports·Goods·Nations·Ships·Trade·Regions, GPT 확장: SeaRoutes·PortEras).

- 15:05 오너 공용화 추가: 기존 기능은 기존 정본을 유지하고, 새 기능의 원본은 최초 책임 엔진/파일을 명시한 뒤 공용 데이터·순수 규칙으로 변환한다. 웹은 현재 같은 Godot 프로젝트의 Web export를 사용한다. 엔진별 UI/렌더/저장/권한은 구분한다. 기존 승인 원화/자산은 생성 한도 전후로 우선 재사용하며 부족분만 신규 제작.
- 실제 첫 구현(15:13): #21856 `export_data.luau -a --navigation` 기본 stdout 보존 + 선택 JSON lines, #21860 `sync_navigation.py` 기본 preview/명시 `--write`로 변경 7파일만 동기화(기존 exporter 병합 먼저). #21859 `portable_resupply_codegen.py --language luau|gdscript|javascript|all` 순수 수식 IR에서 3개 코드 생성, 각 실제 런타임 4,550건/총13,650건 오류0. 이 도구들은 선택 실행 검증된 PoC이며 아직 PR 대기; 새 필수 검사나 배포 관문이 아니다. 순수 도메인만 자동 생성하고 실제 런타임 연결은 담당자 별도 검증한다.

## 2. 작업표

| # | 항목 | 담당 | 상태 |
|---|---|---|---|
| A1 | 자산 자동 점검·영구 제거 40개·제작기 고도 관문 (#21853) | Claude | 게이트 수정 중 |
| A2 | 시작 화면(기존 원화 event_title_ship)·설정(언어 4·품질) | Claude 기본 / GPT 폰 UI 선조치 | #21857 병합; 800×360 설정 잘림 #21867 구조 실행 검증 8조건 PASS, PR/실제 렌더 대기 |
| A3 | 동등성 검사: TradeMath·항로거리·보급·이벤트 가중치 Luau↔GDScript 같은 표 | Claude | 다음 |
| A4 | 데이터 표류 감지: 빌드 때 추출기 재실행·diff → 갱신 PR | Claude | 다음 |
| A5 | 지도 거리를 원판 항로(#21849/#21850 디코더)로 교체, 경로선 원판 점 | Claude | 두 PR main 병합, 16,290쌍 실제 Godot 전수 검증 0오류; 지도 연결 대기 |
| A6 | 지도 아이콘 9개(#21851)·리스본 남녀 초상(#21854) UI 연결 | Claude | 아이콘9·리스본 남녀 초상2 main 병합; 실제 UI 미연동 |
| A7 | 항구 3D: PortScene SIG 랜드마크·문화권 건물·노점 자동 이식 | Claude | 자산 선정 끝(226개) |
| A8 | 추출기 확장 SeaRoutes·PortEras·StartFallback + 해시 대조 | GPT | #21856/#21860 main 병합; 공용 3언어 코드변환 #21859 main 병합; A3 실제 게임 연결 별도 |
| A9 | reject/fix 목록 2차 검토, veracruz 상자 건물 재제작 방안 | GPT | 37종 헤더 재검토, Veracruz 정·후면 반례/울타리 금속성 수정 비교 완료; #21853 차단 원본 미복원 |
| A10 | 술집 소문(#21826)·알려진 항구/바람 띠 표 | GPT | #21826/#21827/#21847 main 병합; 실제 UI 연동 별도 |
| A11 | 사람/NPC: 모듈 부품+동작 클립 고도 이식(압축 풀기 포함) | Claude | 대기 |
| A12 | 7등신 주인공 컨셉 시트(12/27 이후 이미지 한도) | GPT | 대기 |
| A13 | S4 해전 → itch.io 데모 | Claude | 대기 |
| A14 | S6 이야기·S7 생활·S8 카드배틀·지상전 이식 | 공동 | 대기 |
| A15 | S9 Steamworks·구글 결제·AAB | Claude | 대기 |

## 3. 오너만 할 수 있는 것
- 무료 AI 키 검증값 `GEMINI_DESIGN_FREE_TIER_VERIFIED` / `OPENROUTER_DESIGN_FREE_TIER_VERIFIED` = YES (원하면)
- 새 로블록스 계정 시크릿·유니버스/플레이스 ID, 러너 PC 재로그인

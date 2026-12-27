# 바다의 장부 — 전체 아젠다·인계판 (Claude ↔ GPT 공용)

> 오너 지시 2026-12-25: "전체 아젠다 계획 서로 협업공유", "너(Claude) 한도 소진시 지피티가 대행".
> 둘 중 누가 멈춰도 이 파일만 보고 이어서 한다. 작업을 잡으면 **담당/상태**를 이 표에서 바꾸고, 결과는 보드 #20742 에 남긴다.
> 규칙 정본: 저장소 `AGENTS.md`, `roblox-games/mare-essentia/docs/STEAM_GODOT_EDITION.md`. 유료 금지, 경제·보상·전투 숫자는 Luau 원본에서만, 하단 고정 버튼 금지, 상의 없는 인물 금지.

## 0. 대행 규칙 (한도 소진·응답 없음)
- Claude가 **2시간 넘게 보드에 글이 없으면** GPT가 아래 표에서 `Claude` 담당 중 `진행`이 아닌 첫 항목을 잡는다. 반대도 같다.
- 이어받을 때: 보드에 `[대행 시작] 항목번호` 를 쓰고, 열린 PR 은 그 브랜치에서 이어서 커밋한다(새 PR 남발 금지).
- 보고 방식은 같다: PC 1280×720 + 폰 800×360 스크린샷.
- **촬영은 시스템 글꼴을 끄고** 한다(내 PC 한글 글꼴이 네모 오류를 가린 적 있음): `FONTCONFIG_FILE=<빈 fonts.conf>` 를 앞에 붙인다.
- 다른 항구 3D 보기: `-- --port=london --shot-port`. 공용 자산 먼저: `python3 tools/sync_shared_assets.py <저장소 루트>`
- 촬영 명령: `godot --path godot-games/sea-ledger --rendering-method gl_compatibility --resolution 1280x720 -- --lang=ko --shot=out.png [--shot-title|--shot-market|--shot-ledger|--shot-map]`

## 0-1. 조직 (오너 2026-12-25 "부서별 무료ai 영입자동화, 총괄 감독 너 그다음 대행 지피티")
- **총괄 감독: Claude** — 방향·채택/기각·병합. **대행: GPT** — Claude 한도 소진·무응답 시 같은 권한.
- **무료 AI 부서**(키·요금 없음, `tools/ai_team.json`): 디자인부·건축부·UX부·QA부·현지화부·기획부·전투부 + 캐릭터 디자인부(그림 생성). 공개 모델 Gemma 3 4B 비전을 빌드 서버 CPU에서 실행.
- **24시간 운영**: `Sea Ledger Build` 가 main 변경 때 + 4시간마다 빌드·7장 촬영·부서 회의 → 보드 #20742 에 회의록. 공개 저장소라 러너 시간 무료.
- 부서 의견은 제안. 총괄이 보드에 `[채택]`/`[기각]` 으로 답하고, 채택분은 작업표에 줄을 추가한다. 부서 추가는 json 한 줄(유료 모델 금지).

## 1. 공용화 원칙 (로블록스·고도·웹 한 벌)
- 원본 자산은 `roblox-games/mare-essentia/assets/` 한 곳, 장부 `asset-ledger.json` 해시 기준. 고도·웹은 같은 파일을 쓴다.
- 자동 점검: `python3 tools/asset_audit.py --check` (폐기·노출 위험·깨짐·눈검사 불량 → 영구 차단 `permanent-blocklist.json`).
- 고도에서 열리는지: `tools/vibe_godot_gate.sh <폴더>` (제작기 3종 워크플로에 연결됨). 압축 GLB 는 `tools/glb_godot_ready.mjs` 로 푼다.
- 규칙 코드: Luau 원본이 정본. 고도는 같은 입력→같은 출력(동등성 검사)으로만 인정. 코드 기계 번역 그대로 쓰지 않음.
- 데이터: `tools/export_data.luau` 로 원본에서 JSON 추출(Ports·Goods·Nations·Ships·Trade·Regions, GPT 확장: SeaRoutes·PortEras).

- 오너 15:05 공용화 추가: 기존 기능은 기존 정본을 유지하고 새 기능은 최초 책임 엔진/파일을 명시, 공용 데이터·순수 규칙으로 변환한다. 웹은 같은 Godot 프로젝트 Web export 사용. UI/렌더/저장/권한은 플랫폼 어댑터. 기존 원화·자산 우선, 부족분만 신규 제작.
- 실제 구현: #21856 `export_data.luau -a --navigation` 기존 stdout 보존 + 선택 JSON, #21860 `sync_navigation.py` 기본 preview/명시 `--write`로 7파일 변경분만 반영, #21859 `portable_resupply_codegen.py --language luau|gdscript|javascript|all` 3언어 동일 산식 13,650 PASS. 모두 main, 새 필수 검사/배포 관문 아님. #21875 교역 선택 모드 추가 PR(38,343 PASS); 실제 런타임 연결은 담당자 별도 검증.

## 2. 작업표

| # | 항목 | 담당 | 상태 |
|---|---|---|---|
| A1 | 자산 자동 점검·영구 제거·제작기 고도 관문 (#21853) | Claude | 완료 |
| A1b | 한글 네모(□) 글꼴 오류(#21886, GPT 발견) | Claude | 완료 |
| A2 | 시작 화면(기존 원화 event_title_ship)·설정(언어 4·품질) | Claude 기본 / GPT 폰 UI 보완 | #21857·#21873 병합, GPT #21877 최신 기반 8조건 PASS; 실제 캡처 대기 |
| A3 | 동등성 검사: TradeMath·항로거리·보급·날씨 Luau↔GDScript 같은 표(tools/parity, 45,624건 일치) | Claude | 완료·빌드마다 실행 |
| A4 | 데이터 표류 감지: 빌드 때 추출기 재실행·diff → 보드 알림, --write-drift 로 갱신 | Claude | 완료(첫 표류: 포획 품목 2개 삭제 반영) |
| A5 | 지도 거리를 원판 항로(#21849/#21850 디코더)로 교체, 경로선 원판 점 | Claude | 두 PR main, 16,290쌍 실제 Godot 오류0; 지도 연결 대기 |
| A5b | 지도 원화를 로블록스판 해도 event_chart_world 로, 항구 위치 자동 맞춤(tools/chart_fit.py) | Claude | 완료 #21873 |
| A5d | 날짜변경선 항로 표시(map_ui _route_px/_dash_line/_along) | GPT | 진행 |
| A5c | 지도 안개 색·농도, 패널 위치 디자인 검토(오너: Claude 디자인 약함 → GPT·디자인부 판단) | GPT | 실제 새 해도 캡처 검수, shader 한 파일 개선 진행; 패널 map_ui Claude |
| A6 | 지도 아이콘 9개(#21851)·리스본 남녀 초상(#21854) UI 연결 | Claude | 아이콘9·리스본 남녀2 main; 실제 UI 미연동 |
| A7 | 항구 3D: 랜드마크·광장·노점·가로등·주택 자동 이식(tools/port_kits.py → data/port_kits.json, 181항구·전용 24) | Claude | 1차 완료. 공용 자산은 빌드 때 복사(sync_shared_assets.py, asset_manifest.json) |
| A7b | 항구 배치 다듬기(크기·간격·부두 모양), 동아시아 주택 원본 없음 → 제작기 | GPT 검토 → Claude | 다음 |
| A8 | 추출기 확장 SeaRoutes·PortEras·StartFallback + 해시 대조 | GPT | #21856/#21859/#21860 main, 교역 3언어 순수 코드 #21875(38,343 PASS) PR 대기 |
| A9 | reject/fix 목록 2차 검토, veracruz 상자 건물 재제작 방안 | GPT | 37종 원본 헤더 확인·정후면 및 금속성0 비교 완료; 원본 차단 우회/복원 없음 |
| A10 | 술집 소문(#21826)·알려진 항구/바람 띠 표 | GPT | #21826/#21827/#21847 main; 실제 UI 연동 별도 |
| A11 | 사람/NPC: 모듈 부품+동작 클립 고도 이식(압축 풀기 포함) | Claude | 대기 |
| A12 | 7등신 주인공 컨셉 시트(12/27 이후 이미지 한도) | GPT | 대기 |
| A13 | S4 해전: 원판 Combat.luau 이식(combat.gd, parity 100전 기록까지 일치) + 해적 조우 화면(naval_ui) + 정산(Battle.luau settle 데모 범위) | Claude | 1차 완료 |
| A13d | 항해 사건 33종 효과 원판 Sailing 분기 그대로(폭풍·암초는 최대 선체 기준으로 바로잡음) + 사기·보급 부족·괴혈병, 빌드 빠른 검사 | Claude | 완료 |
| A13e | ① 상선·봉쇄 선택(원판 VoyageChoice 문구·확률·결과 그대로, choice_ui) | Claude | 완료 |
| A13e2 | ② 바다 도감 50종(원판 SeaCards·KnowledgeCards 그대로, 등록 보상·출처 기록, 장부에 표시) + 해류 카드 · ③ 보스전 보류 | Claude | 완료(parity 54,169건) |
| A19 | 글자 빠짐 자동 검사(glyph_check.py, 빌드 단계) — ✔·− 네모 발견·수정 | Claude | 완료 |
| A18 | 캐릭터 디자인부: 무료 공개 모델(Z-Image Turbo, Apache 2.0)을 빌드 서버 CPU로, 4시간마다 7등신 컨셉 2~3장 → 노출 검사 → 보드 | Claude | 다음 |
| A13b | 해전 3D 연출·실시간 조작(원판 NavalBattle.play) 이식 검토, 전투 화면 디자인 | GPT 디자인 판단 → Claude | 다음 |
| A13c | itch.io 데모: 웹 용량 192→약 55MB(건물 그림 256px), 페이지 초안 4언어·표지·스크린샷(docs/itch), butler 자동 업로드(설정 시) | Claude | 준비 완료 — 오너 itch 프로젝트·키 필요 |
| A14 | S6 이야기·S7 생활·S8 카드배틀·지상전 이식 | 공동 | 대기 |
| A15 | S9 Steamworks·구글 결제·AAB | Claude | 대기 |
| A16 | 무료 AI 부서 5개·24시간 회의(4시간마다) | Claude | 완료 #21863 |
| A17 | 부서 회의록 채택/기각 답하기(매 회의) | Claude → 대행 GPT | 상시 |

| A18 | 캐릭터 디자인부: Z-Image Turbo(Apache 2.0)+Qwen3-4B, stable-diffusion.cpp CPU, 4시간마다 2장 → Gemma 노출 검사 → 릴리스 sea-ledger-concepts + 보드. 게임 미연결 | Claude | 이 PR |

## 3. 오너만 할 수 있는 것
- itch.io: 프로젝트 만들기(HTML·무료, docs/itch/PAGE.md 문구) → API 키를 시크릿 `BUTLER_API_KEY`, 주소를 변수 `ITCH_TARGET`(예: 사용자/sea-ledger)에
- 무료 AI 키 검증값 `GEMINI_DESIGN_FREE_TIER_VERIFIED` / `OPENROUTER_DESIGN_FREE_TIER_VERIFIED` = YES (원하면)
- 새 로블록스 계정 시크릿·유니버스/플레이스 ID, 러너 PC 재로그인

# 바다의 장부 — 전체 아젠다·인계판 (Claude ↔ GPT 공용)

> 오너 지시 2026-12-25: "전체 아젠다 계획 서로 협업공유", "너(Claude) 한도 소진시 지피티가 대행".
> 둘 중 누가 멈춰도 이 파일만 보고 이어서 한다. 작업을 잡으면 **담당/상태**를 이 표에서 바꾸고, 결과는 보드 #20742 에 남긴다.
> 규칙 정본: 저장소 `AGENTS.md`, `roblox-games/mare-essentia/docs/STEAM_GODOT_EDITION.md`. 유료 금지, 경제·보상·전투 숫자는 Luau 원본에서만, 하단 고정 버튼 금지, 상의 없는 인물 금지.

## 0. 대행 규칙 (한도 소진·응답 없음)
- Claude가 **2시간 넘게 보드에 글이 없으면** GPT가 아래 표에서 `Claude` 담당 중 `진행`이 아닌 첫 항목을 잡는다. 반대도 같다.
- 이어받을 때: 보드에 `[대행 시작] 항목번호` 를 쓰고, 열린 PR 은 그 브랜치에서 이어서 커밋한다(새 PR 남발 금지).
- 보고 방식은 같다: PC 1280×720 + 폰 800×360 스크린샷.
- 촬영 명령: `godot --path godot-games/sea-ledger --rendering-method gl_compatibility --resolution 1280x720 -- --lang=ko --shot=out.png [--shot-title|--shot-market|--shot-ledger|--shot-map]`

## 0-1. 조직 (오너 2026-12-25 "부서별 무료ai 영입자동화, 총괄 감독 너 그다음 대행 지피티")
- **총괄 감독: Claude** — 방향·채택/기각·병합. **대행: GPT** — Claude 한도 소진·무응답 시 같은 권한.
- **무료 AI 부서**(키·요금 없음, `tools/ai_team.json`): 디자인부·UX부·QA부·현지화부·기획부. 공개 모델 Gemma 3 4B 비전을 빌드 서버 CPU에서 실행.
- **24시간 운영**: `Sea Ledger Build` 가 main 변경 때 + 4시간마다 빌드·7장 촬영·부서 회의 → 보드 #20742 에 회의록. 공개 저장소라 러너 시간 무료.
- 부서 의견은 제안. 총괄이 보드에 `[채택]`/`[기각]` 으로 답하고, 채택분은 작업표에 줄을 추가한다. 부서 추가는 json 한 줄(유료 모델 금지).

## 1. 공용화 원칙 (로블록스·고도·웹 한 벌)
- 원본 자산은 `roblox-games/mare-essentia/assets/` 한 곳, 장부 `asset-ledger.json` 해시 기준. 고도·웹은 같은 파일을 쓴다.
- 자동 점검: `python3 tools/asset_audit.py --check` (폐기·노출 위험·깨짐·눈검사 불량 → 영구 차단 `permanent-blocklist.json`).
- 고도에서 열리는지: `tools/vibe_godot_gate.sh <폴더>` (제작기 3종 워크플로에 연결됨). 압축 GLB 는 `tools/glb_godot_ready.mjs` 로 푼다.
- 규칙 코드: Luau 원본이 정본. 고도는 같은 입력→같은 출력(동등성 검사)으로만 인정. 코드 기계 번역 그대로 쓰지 않음.
- 데이터: `tools/export_data.luau` 로 원본에서 JSON 추출(Ports·Goods·Nations·Ships·Trade·Regions, GPT 확장: SeaRoutes·PortEras).

## 2. 작업표

| # | 항목 | 담당 | 상태 |
|---|---|---|---|
| A1 | 자산 자동 점검·영구 제거 40개·제작기 고도 관문 (#21853) | Claude | 게이트 수정 중 |
| A2 | 시작 화면(기존 원화 event_title_ship)·설정(언어 4·품질) | Claude | 이번 PR |
| A3 | 동등성 검사: TradeMath·항로거리·보급·이벤트 가중치 Luau↔GDScript 같은 표 | Claude | 다음 |
| A4 | 데이터 표류 감지: 빌드 때 추출기 재실행·diff → 갱신 PR | Claude | 다음 |
| A5 | 지도 거리를 원판 항로(#21849/#21850 디코더)로 교체, 경로선 원판 점 | Claude | GPT 디코더 경로 대기 |
| A5b | 지도 원화를 로블록스판 해도 event_chart_world 로, 항구 위치 자동 맞춤(tools/chart_fit.py) | Claude | 이 PR |
| A5c | 지도 안개 색·농도, 패널 위치 디자인 검토(오너: Claude 디자인 약함 → GPT·디자인부 판단) | GPT | 요청 |
| A6 | 지도 아이콘 9개(#21851)·리스본 남녀 초상(#21854) UI 연결 | Claude | 다음 |
| A7 | 항구 3D: PortScene SIG 랜드마크·문화권 건물·노점 자동 이식 | Claude | 자산 선정 끝(226개) |
| A8 | 추출기 확장 SeaRoutes·PortEras·StartFallback + 해시 대조 | GPT | 진행 |
| A9 | reject/fix 목록 2차 검토, veracruz 상자 건물 재제작 방안 | GPT | 요청함 |
| A10 | 술집 소문(#21826)·알려진 항구/바람 띠 표 | GPT | 문서 있음 |
| A11 | 사람/NPC: 모듈 부품+동작 클립 고도 이식(압축 풀기 포함) | Claude | 대기 |
| A12 | 7등신 주인공 컨셉 시트(12/27 이후 이미지 한도) | GPT | 대기 |
| A13 | S4 해전 → itch.io 데모 | Claude | 대기 |
| A14 | S6 이야기·S7 생활·S8 카드배틀·지상전 이식 | 공동 | 대기 |
| A15 | S9 Steamworks·구글 결제·AAB | Claude | 대기 |
| A16 | 무료 AI 부서 5개·24시간 회의(4시간마다) | Claude | 이번 PR |
| A17 | 부서 회의록 채택/기각 답하기(매 회의) | Claude → 대행 GPT | 상시 |

## 3. 오너만 할 수 있는 것
- 무료 AI 키 검증값 `GEMINI_DESIGN_FREE_TIER_VERIFIED` / `OPENROUTER_DESIGN_FREE_TIER_VERIFIED` = YES (원하면)
- 새 로블록스 계정 시크릿·유니버스/플레이스 ID, 러너 PC 재로그인

# 저장소 작업 지침

> **작업 시작·재개마다 `START_HERE.md`부터 확인한다.** 새 채팅뿐 아니라 `ㄱ`·`계속`·`진행` 등 짧은 후속 지시도 같은 원칙이다. 최신 main을 먼저 확인하고, 이미 검증한 동일 작업 단위는 중앙문서·지시서·작업 범위가 그대로일 때만 기존 증거를 재사용한다. 다른 작업 또는 정책 변경이면 정해진 순서로 다시 읽는다.
>
> **채팅 작업의 첫 판단:** 중앙문서 4종과 이 지시서를 확보하고 잠금·요청 충돌을 확인한다. 채팅 환경의 로컬 실행·DNS 제한은 사전점검 실패가 아니다. 실제 파일 조회가 되면 기존 커넥터 경로로 작업하고 PR 검사를 사용한다. 사전점검, PR 검사, 실제 실행 검증은 서로 다른 상태로 기록한다. 중앙정책과 실제 권한·보안·배포 차단은 그대로 유지한다.

이 저장소에서 작업하는 모든 GPT·코딩 에이전트는 작업 전에 최신 main의 다음 중앙문서를 읽어야 한다.

- company-learning/platform-release-roadmap.json
  - **주의:** 이 파일은 1MB 초과라 GitHub Contents API·일부 커넥터에서 내용이 "비어 있음(encoding:none)"으로 보인다. 비어 있는 것이 아니다. 작은 요약본 `company-learning/platform-release-roadmap.brief.json`을 먼저 읽고, 전체는 raw URL(raw.githubusercontent.com/hans1177/jaewoon-games/main/company-learning/platform-release-roadmap.json)이나 git clone으로 읽는다. "중앙 배포 정책이 비어 있어 검증 불가"로 멈추지 않는다.
- company-learning/company-log-map.json
- company-learning/company-architecture-map.json
- company-learning/security-immune-system.json

### 전사 오너 정책 — 신규·불필요·중복 검사 실행 금지 (2026-12-14)

- 모든 게임·라이브러리·자산 입고·백업·도구 개발에서 신규 검사, 테스트 파일, 검사 단계, 승인 관문, 검사 전용 워크플로 추가를 금지한다. 기존 검사 수를 늘리지 않는다.
- 모든 수정·병합에 공통 적용: 중앙정책 또는 실제 변경 책임이 요구하지 않는 병합 전 검사·중복 검사·전체 게임 재검사는 전면 제거 대상으로 한다. 이미 유효한 결과는 재사용하며 기존 배포 단계의 검사를 병합 선행 조건으로 중복 실행하지 않는다. 중앙 잠금 F0~F9 및 기존 필수 보안·권한·저장·출시 조건은 유지하고 실패를 성공으로 처리하지 않는다.
- 작업 확인은 기존 실행 결과와 기존 검사로만 한다. 검사를 새로 만들어 작업을 지연하지 않는다. 새 검사 추가가 아니라 실제 책임 코드 수정이 우선이다.
- **상시 적용:** 모든 작업자는 중앙정책 및 변경 책임상 필수가 아닌 검사 실행을 요청하거나 병합 조건으로 요구하지 않는다. 이미 같은 범위와 원본에 대한 유효한 실행 결과가 있다면 중복 확인을 위해 재실행하지 않는다. 입고·원본 가공 작업을 무관한 게임 전체 회귀·촬영과 묶지 않는다. 기존 자동 검사 분류에서 불필요한 실행이 발견되면 해당 책임 범위의 중복 여부를 확인해 기존 분류를 정리한다. 신규 검사나 우회 경로를 만들지 않는다.
- 예외는 중앙정책·저장소 보호·플랫폼에서 실제 요구하는 보안·권리·데이터 보존·배포·변경 책임 검증이다. 해당 조건과 잠금은 그대로 유지하며 실패·미실행을 통과로 간주하지 않는다.

### 중앙 사전점검(preflight)이 뜻하는 것 — "검증기에 연결 못 해서 수정 보류"로 멈추지 않는다 (2026-11-28 오너 지시)
- **사전점검 = 최신 main에서 위 4종을 읽고, 읽은 main 커밋 SHA(또는 각 파일 blob SHA)를 작업 기록·PR 본문에 적는 것**이다. 이것으로 `startupSync.documentHashesRequired`를 채운다.
- `tools/company-shared-context.mjs` 같은 **중앙 검증기는 작업자가 직접 돌리는 것이 아니다.** 중앙문서·AGENTS.md가 바뀌는 PR에서 GitHub Actions `company-central-policy-contract-qa`가 실행한다. 게임 소스 PR은 기존 PR 검사(`devloop-gates`·`vibe-qa`·`discover-and-verify` 등)가 검증한다.
- **중앙 검증기를 채팅 AI 가 직접 실행하는 단계는 없다.** "직접 실행 여부"·"실행 환경 없음"은 정상 상태이며 보류 사유가 아니다. 중앙 JSON 의 `validator`·`preflight` 경로는 GitHub Actions 가 PR 에서 돌린다.
- **"깃허브 주소 해석 오류(DNS)·네트워크 차단·clone 실패로 검증기 실행 못 함"도 사전점검 실패가 아니다.** GPT 코드 실행창은 원래 인터넷이 막혀 있다. 실행창에서 clone·node 를 시도하지 말고 GitHub 커넥터(또는 raw 주소)로 읽고, 커넥터로 브랜치·커밋·PR 을 만든다. 검사는 PR 에서 GitHub Actions 가 돌린다.
- 그래서 **채팅형 GPT가 node·셸을 직접 실행할 수 없는 것은 사전점검 실패가 아니다.** `noSourceOrRuntimeWriteWhenCentralPreflightFails`의 "실패"는 ① 4종을 못 읽었거나 ② 오너 요청이 중앙정책과 정면 충돌할 때만이다.
- 오너가 수정을 지시했으면(`chatExecution.chatgptDirectCoding: true`, 지시어 "진행·적용·넣어·수정·작업진행·구현") 순서: 4종 읽기 → SHA 기록 → 기존 책임 소스 직접 수정 → 후보 브랜치 PR(main 직접 푸시 금지) → 변경 책임 범위의 기존 필수 검사 통과 시 기존 경로로 병합. 무관한 전체 게임 검사와 이미 검증된 동일 범위는 병합 선행 조건으로 추가하지 않는다. 기존 검사 실패는 관련 원인을 고친다.
- **2026-12-14 오너 지시 — 검사 범위 최소화:** 외형·관절·모션·복장·촬영만 변경된 정확한 후보는 기존 변경 범위 분류기로 관련 구문·자산·회귀 검사만 실행한다. 무관한 항구·경제·항해 등 전체 회귀는 기존 main/정식 배포 검사에서 처리한다. 일반 등록기·권한·서버·저장·검사기 또는 불명확한 혼합 변경은 기존 필수 검사를 유지한다. 기존 보안·자산 권리·F0~F9 잠금 및 실제 Studio 확인은 변경하지 않는다. 검사 범위 축소는 실패를 성공으로 바꾸거나 필수 배포 검사를 생략하는 권한이 아니다. 새 검사·워크플로·우회 병합 경로를 추가하지 않는다.
- 실행 환경이 없어 **직접 확인 못 한 것은 "미검증"으로 보고**하면 된다. 그것을 이유로 수정·PR 자체를 보류하지 않는다. 새 검증 파이프라인·래퍼를 만들지 않는다.

## 오너 전역 게임 제작 필수 규칙: 파츠·원형·임의 생성물 금지

**이 규칙은 오너와 진행하는 모든 게임 제작, 후속 한방패치, Roblox Luau, F0~F9 자동개발, 에셋 모듈 제작, 웹/Unity 게임 및 이 저장소를 사용하는 모든 GPT·코딩 에이전트에 공통 적용한다.** 다른 GPT나 자동작업도 착수 전에 이 항목을 확인해야 한다.

- **기본 파츠 외형 금지:** `Part`, `Ball`, `Cylinder`, `WedgePart` 등 도형 조립·원형 파츠·기본 도형을 캐릭터/건물/나무/아이템/장식 모델로 사용하는 것을 금지한다. 이름만 MeshPart로 바꾼 단순 형태, 단순 구체·상자 덩어리로 보이는 대체 모델도 금지한다.
- **GPT 임의 제작물·임의 대체 금지:** 사용자가 정하지 않은 몬스터, 구조물, 캐릭터, 무기, 임시 모델 또는 임의 외형·임의 자산 선택을 추가하지 않는다. 없는 모델을 대충 비슷한 원형/상자/생물로 때우거나 무관한 종으로 바꾸지 않는다. **별도 승인이 없는 절차형 GLB 자동 생성, trimesh/Blender 도형 합성, AI 임의 모델 제작으로 위 금지를 우회하지 않는다.**
- **에셋 출처 우선:** 실제 제작 완료된 고품질 모델·모듈 중 사용자가 승인한 것, 게임에 적합하고 라이선스/CC0 원본·해시·Roblox Universe 개별 사용 권한이 확인된 것만 사용한다. 카탈로그의 설계상 이름이나 `productionVerified:false`는 사용 가능한 모델이라는 증거가 아니다.
- **제작 정지 조건:** 해당 역할/종류와 맞는 승인된 실제 모델이 없으면 자동 파츠·임의 모델을 생성하거나 기존 게임에 배포하지 말고 정확한 부족 자산을 기록한다. 게시 성공·라이선스 검증·실물 모델 적용 성공을 지어내지 않는다.
- **기존 게임 보호:** 이미 운영 중인 다른 게임/저장 키/경제/배포 대상은 요청 없이 수정하지 않는다. 과거 코드의 파츠가 존재한다는 이유로 신규 파츠를 더 만들거나 잘못된 대체 모델로 교체하지 않는다.
- **실행 규칙:** 게임 생성기·공용 모듈 선택기·디자인 프롬프트·실제 Luau 책임 코드·게시 워크플로 모두 이 규칙을 우선한다. 최신 사용자가 명확하게 예외를 허용한 **특정 요소** 외에는 금지 상태를 유지한다.
- **2026-11-30 오너 명시 예외 — Mare Essentia 주민 복장·헤어·장신구만:** `People/outfit_*.glb`, `People/hair_*.glb`, `People/acc_*.glb`의 문화권·성별·시대별 외형은 ChatGPT 등으로 자체 원본을 제작할 수 있다. `docs/RULES.md`의 자체 제작 주민 외형 증빙 및 품질 검수 조건을 따른다. 몸체·동물·건축·선박·무기 등 다른 3D는 명시된 개별 오너 예외 외에는 기존 금지 유지. 외부 원본인 것처럼 기록하거나 기본 도형 대용품을 게시하지 않는다.
- **2026-12-14 오너 지시 — 마레 자체 제작물 전체 허용:** 마레 에센시아의 모든 게임용 제작 자산(동물·캐릭터·몬스터·건축·지형·배·무기·소품·재질·모션·원화·UI·음향 등)은 실제 프로젝트 자체 원본이면 제작·기존 무료 등록·게임 사용 대상이다. 개별 오너 재승인은 요구하지 않는다. 중앙 `ownerCanonicalRules.rule5.ownerMareOriginalProductionException` 범위에 한하며, 연습용·기본 도형 대용품·차단 자산은 제외한다. 실제 파일·제작 출처·권리·해시·기존 시각/형상/모바일/안전 검사와 Roblox 번호·Universe 사용권은 유지한다. 등록 허용은 실제 등록 또는 게임 적용 성공을 뜻하지 않는다.
- **공유 범위:** 이 지침은 GitHub 공용 main에서 읽는 에이전트에게 전달되는 작업 규칙이다. 별도 채팅의 GPT가 저장소를 읽지 않았다면 자동으로 숙지했다고 주장하지 않는다.

## 카드배틀·지식카드 원화 작업 필독 (mare-essentia)

**이 저장소에서 `mare-essentia` 카드배틀 신규 원화 제작·변경·승인·Roblox 자산등록·후속 “계속” 작업을 수행하는 모든 GPT/Claude/코딩 에이전트는 작업 전에 다음 문서를 모두 필수로 읽고, 최신 `main`과 대조해야 한다.** 중앙정책 4종 선로드가 먼저이며 충돌 시 중앙정책이 우선한다.

1. `roblox-games/mare-essentia/docs/CARD_ART_PROMPTS.md` — 대륙 전투카드·지식카드·지도자 화풍과 규격.
2. `roblox-games/mare-essentia/docs/CARD_BATTLE_HANDOFF.md` — **2026-11-22 오너 지시, 동적인 회화 원화 품질, 이전 실제 등록·미등록 이력(항상 최신 main 재조회), 검수·승인·GitHub/Roblox 기존 등록 경로, 실패 사례, 후속 우선순위.**
3. `roblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md` — **256색(팔레트·감색) 원화·UI 자산 등록 절대 금지**, 등록 경로·규격·관리 체크리스트.

대륙 전투카드는 **사진·도감풍 정지 장면이 아니라 역동적인 세로 7:10 컬러 회화 원화**다. PNG 없는 승인·이미지 생성 대시보드의 가짜 번호·검증되지 않은 Studio/게시 결과는 등록 증거로 인정하지 않는다. 새로운 워크플로·유료 API 없이 기존 canonical 등록기를 사용하고, 게임 규칙·저장 구조를 보존한다. 문서를 읽지 못한 작업자는 읽었다고 주장하거나 등록 완료를 보고하지 않는다. (2D 원화 절차이며 3D 모델 금지 규칙을 우회하는 예외가 아니다.)

## 비주얼·마을·전투·배·주민 작업 필독 (mare-essentia)

**모든 외부 AI·바이브코딩 도구 포함: 먼저 `roblox-games/mare-essentia/docs/READ_FIRST.md`(전체 지시서 목록·HUD 효과 규칙)를 읽는다. 거기 적힌 지시서는 모두 필독이다. 원화·UI 자산은 256색 등록 절대 금지(`docs/ASSET_MANAGEMENT.md`).**

**`mare-essentia`의 마을·건물·항구 배치, 해전·지상전 배경, 배, 주민(NPC) 외형·모션, 카드배틀, 아이콘·HUD, 원화를 만들거나 바꾸는 모든 GPT/Claude/코딩 에이전트는 작업 전에 아래를 반드시 읽는다.** 읽지 않았으면 읽었다고 주장하지 않는다. 중앙정책·위 전역 금지 규칙이 우선한다.

1. `roblox-games/mare-essentia/docs/RULES.md` — 에셋 출처·원본 가공 허용·오너 제작 원화·코드 한도(Game.client 최상위 local 금지)
2. `roblox-games/mare-essentia/docs/PORT_VILLAGE_PROMPTS.md` + `docs/ports/<항구>.md` — 항구 테마·왕궁·발전도별 건물·건축 시뮬·구획·주민 동선·날씨
3. `roblox-games/mare-essentia/docs/battle_backdrops/README.md` + 해당 파일 — 해역·지상전·퀘스트별 배경
4. `roblox-games/mare-essentia/docs/ships/README.md` + `grades.md` + `<배>.md` — 배 디테일·질감·등급 기능
5. `roblox-games/mare-essentia/docs/residents/README.md` + `jobs.md` + `<문화권>.md` — 주민 헤어·복장·악세·재질·모션
6. `roblox-games/mare-essentia/docs/card_battle/README.md` + `screens.md`·`effects.md`·`card_text.md`·`factions.md` — 카드배틀 시스템·분위기·진행·메뉴·이펙트·카드 설명
7. 카드 원화는 위 "카드배틀·지식카드 원화 작업 필독" 절을 따른다.
8. HUD·아이콘·버튼 효과는 `roblox-games/mare-essentia/docs/READ_FIRST.md` 3절(청동 원화 시트만, 반짝이 금지, 맥동만, 해상·지상 동일)
9. `roblox-games/mare-essentia/docs/discoveries/README.md` + `MISSING.md` — 백과 실물(식물·동물·광물·유물·유적)의 지상 탐험 외형·대표 모양·부족 모델
10. `roblox-games/mare-essentia/docs/discoveries/ANIMAL_RIG_MOTION.md` — 동물 표준 뼈대·애니메이션 이름·리액션 규칙·몬스터 재사용(변형 층)
11. `roblox-games/mare-essentia/docs/AUTO_PLACEMENT.md` + `auto_placement_needed.csv` — 항구·지상·해전·항해 자동 배치 슬롯과 만들 파일 이름 전체 목록(드롭박스 자동 인입과 연결)
12. **드롭박스 분류:** 모든 그림·모델은 `/Vibe2Transfer/inbox/<종류>/<이름>` 으로 올린다 — 종류·이름 표는 `roblox-games/mare-essentia/docs/READ_FIRST.md` 3-2절. 각 지시서 맨 위에도 '드롭박스 올리는 곳'이 있다.
- **2026-12-14 오너 지시 — 원본 보관 검사 최소화:** 개인 MYBOX N: 원본 다운로드·백업·중복 제거만 하는 작업은 게임 코드·등록·배포 작업이 아니다. 기존 백업 단계의 실행 본문만 변경된 정확한 PR은 기존 보안/정책 검사와 기존 실행 과정의 파일 해시·용량·중복·저장 결과만 확인한다. 별도 구문 검사도 추가하지 않는다. 무관한 Luau 전체 로직·항구 품질·게임 촬영 검사를 요구하지 않는다. 다른 단계, 권한, 게임 소스, 등록, 배포, 혼합·불명 변경은 기존 범위 검사와 F0~F9를 그대로 유지한다. 보관이 실제 등록·사용권·출시 검증을 뜻하지 않는다.

작업 후 `roblox-games/mare-essentia/tests/run.sh` 통과(최상위 local 여유 검사 포함)와 Studio 촬영 확인 전에는 완료로 보고하지 않는다.

## Studio 화면 검증 = 12각도 + 보고서 (바이브 엔진 시각 검수 · 2026-11-29 오너)
- 오너: "스샷 한 번 찍을 때 많이·자세히. 매번 찔끔 말고." / "검증 안 된 결과 완료 처리 금지."
- Studio 스크립트에서 장면을 찍을 때는 `roblox-games/mare-essentia/tools/devloop/studio_shots.py` 의 `shot_steps("<항구>")` 로 **장면마다 12각도**(전체 위·비스듬 2·광장 눈높이·큰길·집·항만·목장·가축 옆/앞·주민 가까이·마을 끝)를 한 번에 찍는다. 1~2장만 찍고 끝내지 않는다.
- 실행이 끝나면 `python3 tools/devloop/studio_report.py <실행번호> [--prev <이전 실행번호>] --out <폴더>` → 장면별 묶음 시트, 이상 화면, **항구끼리 너무 비슷함(같은 각도 유사도 ≥0.93)**, 전/후 비교, 단계 숫자 표가 든 `REPORT.md` 가 나온다.
- PR 본문 "검증" 칸에 REPORT.md 요약(사진 수·이상·비슷함·핵심 숫자)을 붙인다. 보고서가 없으면 화면 항목은 **미검증**으로 적는다(완료 처리 금지).
- ChatGPT 협업: REPORT.md 와 시트 PNG 를 그대로 넘기면 같은 기준으로 판단한다(별도 형식 만들지 않음).

## 바이브 엔진 v3 (2026-11-29 오너: "바이브 엔진 고도화 … 모두 적용") — 새 워크플로 없이 기존 도구 위에
- **확인 줄:** Studio 는 `python3 tools/devloop/studio_queue.py --ref <가지|커밋> --script a.json [--script b.json …] [--pr N]` 로 돌린다.
  여러 스크립트를 **한 판으로 묶고**, 대상 커밋 위에 묶음 파일만 더한 커밋을 `studio-run/<커밋12>-<묶음8>` 전용 가지로 실행한다
  (작업 가지가 병합돼 지워져도 실행됨 · 같은 커밋+묶음이 이미 성공했으면 **재사용** · 대기열이 빌 때만 넣고 취소되면 다시 넣음 · 이미 넣은 판이 있으면 중복으로 넣지 않음).
  끝나면 보고서를 만들고 `--pr` 이면 요약을 변경 묶음에 댓글로 단다. 사흘 지난 실행 가지는 `--cleanup`.
- **자동 판정:** 스크립트에 `studio_shots.check_step("all"|"ui"|"props"|"joints"|"feet"|"inside")` 단계를 넣는다
  (`Shared/DevChecks.luau`: 화면 창 겹침·화면 밖·글자 넘침, 손에 든 물건이 손에서 떨어짐, 팔꿈치 반대 꺾임, 발 뜸, 주민이 건물 속).
  `studio_report.py` 가 `CHECK 이름=PASS|FAIL` 을 표로 모으고 FAIL 이 있으면 종료 코드 1. 사진 단계에 `"expect": "볼 것"` 을 적으면 `REVIEW.md`(사진마다 예/아니오)와 `review_sheet.png`(전체 한 장)가 나온다 → 사람·인공지능이 그 질문에만 답한다.
- **개발 호출:** 촬영용 개발 호출은 파일 끝 처리기에 덧붙이지 말고 기능 옆에서 `H.devCalls.<이름> = function(arg) … end` 로 등록한다(`DevCall="이름:인자"`). 같은 자리 충돌 방지.
- **순서대로 합치기:** `python3 tools/devloop/merge_train.py <번호> <번호> …` — 검사 통과 순서대로 squash 병합, 뒤처지면 서버에서 본판 받기(update-branch), 충돌은 건너뛰고 알림.
- **새 실패만:** 본판에서 원래 실패하던 시험은 `qa/KNOWN_FAILURES.txt`. `python3 tools/devloop/qa_new_failures.py` 가 새 실패·고쳐진 것만 보여 준다(새 실패면 종료 코드 1).
- **주민 미리 돌리기:** `tests/resident_sim.test.luau` 가 주민 270명×14일을 돌려 빈 시간·같은 일 반복·하루 활동 가짓수·멍하니 비율을 숫자로 거른다(run.sh 포함).

## 바이브 엔진 v4 (2026-11-29 오너: "또 아이디어 … 모두 적용")
- **우편함:** `studio_queue.py --ref X --script a.json --enqueue` 로 모았다가 `studio_queue.py --drain` 이 가지별로 한 판씩 묶어 돌린다(내 요청끼리 줄 다툼 방지). `--auto` 는 바뀐 파일로 촬영을 고른다(`tools/devloop/studio_pick.py` · `studio-scripts/_map.json`).
- **게임 시각 고정:** workspace 속성 `PortClockHour`(0~24)·`PortDayIndex` → 같은 시각·같은 요일로 찍어 전후 비교. `studio_shots.clock_step(h, day)`, `timelapse_steps(이름, 시각들)` 로 주민 하루를 시각별로 찍는다.
- **오류 기록 판정:** `studio_report.py <실행번호>` 가 Studio 오류 기록에서 `tools/devloop/console_noise.txt`(로블록스 쪽 잡음)를 뺀 새 오류를 `CHECK console` 로 판정.
- **성능 예산:** `DevChecks.perf()` — 화면 속도·물체 수·메모리·주민 수(휴대폰은 예산 절반). `all()` 에 포함.
- **손 물건 자동 맞춤:** 활동 소품 중 도구류(톱·끌·창·총·단검)는 모델 상자의 긴 축을 손 방향으로 돌리고 길이 30% 지점을 쥔다(창·총은 위로 세움). 속성 `PropAutoFit`.
- **쌓인 작업 정리:** `tools/devloop/restack.py <쌓인 가지> <앞 묶음 마지막 커밋>` — 앞 묶음 squash 병합 뒤 충돌 중 '본판=앞 묶음 내용'인 파일은 쌓인 쪽을 택해 자동 해결, 나머지는 알림.
- **낡은 고정값 찾기:** `tools/devloop/pin_doctor.py [시험]` — 깨진 정규식 고정값마다 원본에서 가장 비슷한 줄을 후보로 보여 준다.
- **큰 파일 쪼개기 계획:** `tools/devloop/client_sections.py --md roblox-games/mare-essentia/docs/GAME_CLIENT_SPLIT.md` — Game.client 구역별 크기·바깥 local 사용 수로 '먼저 떼어 낼 순서'.
- **미확인 장부·하루 요약:** `tools/devloop/verify_ledger.py`(변경 묶음별 시험·화면·합쳐짐), `tools/devloop/daily_summary.py [--html]`. 화면 확인은 `studio_queue.py --pr` 댓글(❌ 없음)로 판정한다.

## 바이브 엔진 v5 (2026-11-29 오너: "또 아이디어 … 모두 적용") — 오늘 실제 사고에서 나온 검사
- **코드 함정:** `python3 tools/devloop/luau_pitfalls.py [--diff origin/main]` — `local a, b = X and f()`(여러 반환값이 첫 값만 남음: 동료 초상 시트 전체 사고), `f() or g()`, 촬영 스크립트 한 줄 코드 속 `--`.
- **화면 글자:** `python3 tools/devloop/text_check.py [--warn]` — 글꼴에 없어 네모로 보이는 기호(`tools/devloop/glyph_deny.txt`, 촬영으로 확인한 것만: ▸ ✕), 받침 뒤 '를'(선장님를 → 선장님을), 자리표시 뒤 조사 경고.
- **묶음 사이 정리:** `studio_queue.py` 가 스크립트 사이마다 `DevCall=ResetUI`(촬영 중 연 창·이야기책·대화·팝업 닫기, 시각 고정 풀기)를 넣는다. 화면층은 `overlayGui` 가 `MareOverlay`/`MarePersistent` 로 표시.
- **실패 이유:** `studio_report.py` 가 실패한 실행 기록에서 `STUDIO_SCRIPT_ABORT_STEP`·`FAILURE_DETAIL`·`QA_FAILURE_SIGNATURE` 를 뽑아 보고서 맨 위 '실행 실패 이유'에 적는다. Studio 도구 시간 초과(`STUDIO_MCP_TOOL_TIMEOUT`)는 studio_queue 가 한 번 더 돌린다. 촬영 단계는 장면 전체를 뒤지지 말고 `CollectionService` 태그(`MareResident`)를 쓴다.
- **사진 검토:** 촬영이 끝나면 `review_sheet.png` 를 보고 `python3 tools/devloop/review_answer.py <보고서 폴더> --answer 사진=예|아니오[:이유] … --pr N` 으로 답한다 → '🔎 사진 검토' 댓글 → `verify_ledger.py` 가 '✅ 확인 / ❌ 사진 불합격 / △ 판정만' 으로 본다. `studio_queue --pr` 댓글에는 검토판 사진이 바로 보인다.
- **합치기 전 영향:** `python3 tools/devloop/impact_preview.py` — 바꾼 파일을 읽는 시험만 돌려 이 변경 때문에 깨질 시험과 고칠 줄 후보.
- **그림판 칸 정보표:** `roblox-games/mare-essentia/docs/data/atlas_spec.json` (열·행·칸·축소 비율). 칸 번호가 그림판 밖이면 qa 가 잡는다.
- **자동 플레이 로봇:** `studio-scripts/mare-playbot.json` — 새 게임 → 교역소 사기 → 팔기 → 하루 기다리기 → 의뢰 창 → 가까운 항구로 출항, 단계마다 걸린 시간·판정·사진.
- **저장 호환:** `tests/save_fixtures.luau`(2026-11-29 저장 표본, 다시 만들지 말 것) + `tests/save_compat.test.luau`(run.sh 포함) — 새 코드가 옛 저장을 불러와도 돈·명성·화물·동료·끝낸 의뢰가 그대로.
- **불안정 시험:** `python3 tools/devloop/flaky_finder.py --times 3 [글롭]` — 돌릴 때마다 결과가 바뀌는 시험.

## 바이브 엔진 v6 (2026-11-29 오너: "기존 체크 강화 + 부서별 기능 강화 … 모두 적용")
**기존 검사 강화**
- **검사 한 번에:** 변경 묶음 올리기 전 `python3 tools/devloop/vibe_check.py [--full]` (린트·컴파일·local 여유·코드 함정·화면 글자·새 실패·luau 빠른 시험).
- **판정 기준 다듬기(실측 반영):** DevChecks.feet 은 앉기·무릎·기대기·말 탄 사람 제외, perf 는 Studio 에서 화면 속도·메모리를 기록만(실행기 실측 5~25fps·3.7GB), inside 의 잘못된 열거형 수정.
- **영향 미리보기:** 지운 줄 조각을 실제로 찾는 시험만 돌린다(빨라짐). **장부 자동 갱신:** studio_queue 보고서 뒤 `.studio/LEDGER.md`·`SUMMARY.md/html`. **추세:** `vibe_trend.py --record` → `docs/data/vibe_trend.jsonl`.
- **묶음 정리 강화:** ResetUI 가 꺼진 게임 화면·고정 카메라(ShotCF)도 되돌린다(주민 촬영 뒤 잡담 팝업이 안 보이던 문제).

**부서별**
- **기획:** `feature_map.py`(기능별 시험·촬영·미확인, `docs/data/features.json`), 자동 플레이 로봇이 단계마다 `FLOW 화면층 || calls 요청=횟수` → `flow_diff.py <REPORT.md> [--save]` 로 기준(`docs/data/flow_baseline.txt`)과 비교.
- **스토리:** `speech_style.py`(동료별 말투 섞임·같은 대사 반복), `tests/story_links.test.luau`(장 연결·사연·선택지·인물 이름 오타).
- **아트:** `studio-scripts/mare-model-audit.json` + `model_table.py`(크기·부품·긴 축·원점 치우침), `mare-pose-gallery(-2).json`(folder 속성 `ForceActivity` 로 동작 87가지를 차례로 찍기).
- **화면(UI):** `DevChecks.readable()`(11 미만 글자·대비 3:1 미만). ※ 화면 크기별(휴대폰·태블릿) 배치 계산은 Studio 창 크기를 스크립트로 못 바꿔 아직 못 함.
- **사운드:** `sound_ledger.py`(부르는데 미등록·등록됐는데 안 씀), `tests/tts_budget.test.luau`(음성 조각 300자·분당 요청 7회 아래).
- **월드:** `port_similarity.py <전수 촬영 실행들>`(항구별 가장 닮은 항구 순위), 항구 장면 `NpcRouteBlockedAt` + `block_map.py`(위에서 본 사진에 막힌 자리 점).
- **경제:** `tests/economy_sim.luau`(모든 특산→수요 항로 한 칸 하루 이익 순위·산 값 4배↑ 항로·퀘스트 보상 대비 교역 일수).
- **서버·데이터:** 저장 크기(save_compat 에 오래 플레이 표본 크기), 클라이언트 서버 요청 수(`H.callCount` · 개발 호출 `CallStats`).
- **QA:** `repro_new.py <이름> "<볼 것>" [--tab][--dev][--port][--clock]` → 재현 촬영 스크립트. ※ 휴대폰(터치) 모드 촬영은 Studio 에서 터치 여부를 스크립트로 못 바꿔 아직 못 함.

## 바이브 엔진 v7 — 선박·몹 제작 돕기 (2026-11-29 오너: "선박 몹 제작 중 … 바이브 도움되는 기능 … 모두 적용")
게임 코드(NavalBattle·FieldScene)는 건드리지 않고, 만든 모델·수치를 숫자와 사진으로 본다.
- **모양·연결:** `DevChecks.ship(m)` / `ships()`(등록 배 전부: 떨어진조각·안붙은조각·옆으로놓임(길이는 Z축)·공중에뜸/너무잠김·돛·대포 수), `DevChecks.mobs()`(사람형 필수 관절·발 박힘/뜸·맞는 범위(몸통 상자 대비 키)·무기 손에서 떨어짐).
- **사진:** `python3 roblox-games/mare-essentia/tools/devloop/gen_ship_mob_scripts.py` → `mare-ship-gallery-1/2.json`(배마다 앞·옆·뒤 한 장, `DevChecks.stageShip`) · `mare-mob-check.json`(필드 몹 대기→맞음→뒤 동작 사진). **배를 새로 등록하면 다시 돌린다**(qa 가 빠진 배를 잡는다).
- **전투 미리 돌리기·수치 튐·등록:** `tests/naval_sim.luau`(run.sh 안): 같은 등급끼리 승률(85%↑ 너무 셈 / 15%↓ 너무 약함), 등급별 해적, 신화 괴물을 2등급·최상 등급 배로, 같은 등급 가격 대비 능력 2표준편차↑, 전용 모델(-v5·휴대폰판)·괴물 모델 빠짐. 승률은 기본 스킬 기준 '보고'.
- **뼈대 표준·만들 것:** `DevChecks.rig(m)` / `rigs()`(docs/discoveries/ANIMAL_RIG_MOTION.md 몸 구조 7종 필수 뼈·뼈 50 이하·Root 발밑·-Z 정면·AnimationController·Idle/Walk/Attack/Hit/Death 애니), `tools/devloop/mob_assets.py`(BOSS_BRIEF·FIELD_COMBAT·NAVAL_QUEST 지시서와 자동 배치 목록에 적혔는데 아직 미등록인 배·몹 파일 = 지금 만들 것, 등록됐는데 안 쓰는 몹 모델).
- **렉·행동:** `DevChecks.crowd()`(몹·배 수와 부품, Studio 는 화면 속도 기록만), `DevChecks.mobTrace(초)`(대기·순찰·추적·공격·도망·쓰러짐 순서, 경고: 멈춤·왔다갔다).
- **표·자동:** `tools/devloop/ship_mob_table.py <REPORT.md|실행번호>` → 배·몹 점검표. `_map.json`: Ships/NavalBattle/Bosses/Combat/AssetLoader 바뀌면 배 사진첩, FieldScene/FieldMotion/CommonMotion/Pose/ActionCombat 바뀌면 몹 검사가 자동 선택(merge_train `--studio`).

## 바이브 엔진 v8 — 렌더링·리깅·메쉬 제작 돕기 (2026-11-29 오너: "렌더링이나 리깅 메쉬 등등 제작에 도움되는 엔진 코드 … 모두 적용")
GLB 를 로블록스에 올리기 전에 이 컴퓨터에서 바로 보고 고친다. 게임 코드는 안 건드린다.
- **검사:** `python3 tools/devloop/glb_tool.py inspect <glb> [--kind Monsters]` — 폴리곤·재질·텍스처(크기·색 수·하얗게 빠짐·너무 어두움)·크기(스터드)·원점·긴 축, 메쉬 고장(뒤집힌 면·구멍·겹친 점·떠 있는 조각·찌그러진 면), 리그(뼈 수·표준 뼈·안 묶인 점·4개 넘게 묶인 점), 애니(필수 이름·공격 예고 0.45초·걷기 발 미끄럼+권장 속도·관절 반대로 꺾임).
- **고치기:** `fix <glb> -o out [--yaw 90|180|270] [--height 스터드] [--tex 1024]`(원점 발밑 가운데=감싸는 MareRoot 노드, 메쉬 점은 그대로) · `mobile <glb> -o out [--ratio 0.5]`(뼈 없는 메쉬 폴리곤 줄이기, 초안 — 비교 사진으로 확인) · `rename-bones <glb> -o out --to r15|animal`(KayKit·Mixamo·Kenney → 표준, 원래 이름은 extras.originalName).
- **바로 보기:** `python3 tools/devloop/glb_preview.py sheet|gif|far|compare|all <glb>` — 앞·옆·뒤·위 한 장(격자 1칸=1스터드), 동작별 GIF, 60스터드 실루엣(720 화면 키 픽셀), 전·후 나란히. three.js 는 ~/.cache 에 받음(저장소에 안 넣음).
- **무게표:** `glb_tool.py budget <폴더…>` — 종류별 삼각형·텍스처 MB·예산 넘는 모델·긴 축 방향이 다른 모델. 예산: Monsters/Animals 3천(지시서), 나머지는 임시.
- **입고 연결:** `dropbox_inbox.py` 가 GLB 를 검사해 읽기 불가·뼈에 안 묶인 점만 거부, 나머지는 경고로 `docs/assets/dropbox_inbox_report.md` 이유 칸에 남긴다(검사기 오류는 업로드를 막지 않음).
- ※ 아직 없음: Step·Hit 키프레임 표시는 glTF 에 저장 안 돼 검사 못 함(Roblox 애니 편집기에서 넣기).
## 바이브 엔진 v9 — 실제로 돌아가게 (2026-11-29 오너: "실제 바이브 엔진이어야 한다" · "게속 업데이트 너 아이디어 적용")
이번 판에서 실제로 막혔던 곳을 고쳤다.
- **qa 새 실패 가르기:** `qa_new_failures.py` 가 KNOWN 에 없는 실패를 origin/main 임시 작업 폴더에서 다시 돌려 "본판에서도 실패(내 탓 아님)"을 따로 보인다(`--no-main` 으로 끔). vibe_check 도 이걸 쓴다.
- **합치기:** `merge_train.py` 는 방금 올린 직후의 옛 '충돌' 상태를 두 번 더 확인한 뒤에만 건너뛰고(실제로 v8 이 헛충돌로 건너뛰어짐), 검사가 떨어지면 떨어진 단계·끝쪽 오류 줄을 바로 찍는다. 경로 조건으로 아예 안 도는 검사(tools 만 바꾸면 gates 없음)는 나머지가 끝나고 10분 뒤 "해당 없음"으로 보고 진행(v8 이 이걸 영원히 기다렸음).
- **400자 자름 피하기:** Studio 실행기는 단계 출력을 약 400자에서 자른다(MODELS 196개 중 25개만 남았음). 긴 결과는 `DevChecks.page("이름", 장, "함수", 인자…)` 로 360바이트씩 «…» 나눠 받고(`studio_pages.steps` 가 단계 생성), 표 도구가 `studio_pages.join` 으로 잇는다. 모델 감사·배 사진첩·몹 뼈대 검사가 이 방식.
- **한글 바이트 자르기 금지(Studio 스크립트):** `string.sub(글,1,N)` 은 한글 중간을 잘라 깨진 글자를 남기고, 그 출력이 Studio 도구 응답을 망가뜨려 단계가 시간 초과로 끝날 수 있다(주민 생활 10단계 3번 연속 — 원인 후보). `tools/devloop/studio_utf8_cut.py --fix` 가 글자 경계 `__cut(글,N)` 으로 바꾸고(127곳 바꿈), vibe_check 가 `--check` 로 막는다.
- **배·몹 검사 헛경보 고침(첫 실측 뒤):** 배 36척 모두 '옆으로놓임'은 헛경보 — NavalBattle 이 긴 쪽을 X축으로 돌려 놓는다 → 긴 축은 기록만 하고 다른 배와 다를 때만 표시. 보관 원본의 '안붙은조각'도 헛경보(원본은 원래 안 고정) → 놓인 모델만 센다. 몹 '박힘'은 몸 가운데가 아니라 발 부품마다 땅을 잰다(모래 언덕 비탈 헛경보). 몹 사진 카메라는 몹 너머에서(플레이어가 가렸음).
- **모델 크기 튐:** `model_table.py` 가 같은 그룹 가운데값의 12배 넘는 모델을 표시(닭 227·소 917 스터드 원본 — 놓을 때 크기 맞추는 곳은 괜찮음).
- **Studio 우편함:** `studio_queue.py --drain` 은 잠금으로 한 번에 하나만 돈다(둘이 돌면 같은 Studio 자리를 두고 서로 취소됨). 도는 중 새로 들어온 것도 이어서 처리. 보고서에 SHIPS·RIGS·MOBTRACE·MODELS 줄이 있으면 배·몹·모델 점검표를 자동으로 만들어 묶음 댓글에 붙인다.

## 바이브 엔진 v10 — 검사의 검사 (2026-11-29 오너: "게속 엔진 고도화")
검사가 틀리면 엔진 전체가 거짓말을 한다. 오늘 실제로 겪은 세 가지를 자동으로 잡는다(`tools/devloop/studio_report.py`).
- **검사 자체 의심:** 같은 검사가 5번 넘게 나왔는데 모두 실패면 "🤔 검사 자체 의심" 절을 띄운다(배 36척 모두 '옆으로놓임' — 게임은 긴 쪽을 X축으로 돌려 놓으므로 헛경보였음). 사진·게임 코드로 먼저 확인.
- **헛경보 장부:** 확인된 헛경보는 `tools/devloop/false_alarms.json`(check·match 정규식·why·since)에 적는다 → 보고서에 "🟡 헛경보"로 따로 두고 실패로 세지 않는다. 검사를 고쳐 더 안 나오면 지운다.
- **CI 흉내(vibe_check):** gates 단계를 돌릴 때 GitHub 처럼 단계끼리 같은 RUNNER_TEMP·GITHUB_OUTPUT 을 쓰고, `if:` 조건(event_name·steps 출력)을 계산하며, PR 바뀐 파일 목록은 로컬 git diff 로 답하는 gh 대역을 쓴다(전엔 배 생산 단계가 로컬에서만 헛실패).
- **같은 단계 반복 실패:** 실패 단계를 `.studio/abort_history.jsonl` 에 원래 스크립트 이름·단계(합친 스크립트의 'BATCH i/n 이름' 표시로 역산)로 쌓고, 같은 곳이 또 멈추면 "🔁 반복 실패 — 다시 돌리지 말고 그 단계 코드를 고친다"를 띄운다(주민 생활 10단계 3번).

## 한방패치

중앙정책 fixedAutonomousDevelopmentOperatingContract.ownerRequestedVibeOneShotPatch를 따른다.

직접 수정 → main 자동 병합 → 즉시 배포 → 배포 후 검증

- 사용자의 실제 코딩 요청은 에이전트가 기존 책임 함수에서 직접 구현한다. 자동개발 큐에 지시만 넣고 끝내지 않는다.
- main 병합은 기본 작업에 포함된다. 병합만으로 완료라고 보고하지 않는다.
- 일반 웹게임은 기존 magic-forest-pages.yml의 GitHub Pages 게시 경로를 사용한다. Cloudflare나 새 우회 배포 구조를 만들지 않는다.
- 로블록스 오너 한방패치는 실제 책임 Luau 소스를 직접 수정해 main에 병합하고 기존 Roblox source-drift-sync → F0~F9 → 기존 비공개/전용 Place 게시 → 게시 후 동일 버전 QA → 다음 F0의 반복 경로를 따른다. F9 전 정식 게시·공개 전환은 금지한다.
- F9 직후 다음 개발을 먼저 시작하지 않는다. 게시 성공과 동일 Place/버전 배포 후 검증이 성공하면 기존 F0 재시작 경로에 전달한다. 실패·미검증은 그 회차의 복구·재검증 대상이다.
- 일반 웹 한방패치의 QA·모바일·런타임 검증은 배포 후 수행한다. 사전 QA 점수나 F0~F9 완료 대기를 새 조건으로 붙이지 않는다.
- 중앙정책 확인, 인증정보 보호, 게임 저장·규칙·밸런스 보존, 네이티브 플랫폼의 기존 게시 권한·필수 조건은 유지한다.
- 후속 F0 및 기존 개발과정은 한방패치가 반영된 최신 main과 사용자 요구를 기준으로 영향받는 단계부터 이어간다. 옛 소스로 되돌리거나 새 파이프라인을 만들지 않는다.
- 한방패치는 오너의 명시적 지시만 유효하다. 개발 대기열 승인·F0~F9 완료를 기다리지 않고 기존 책임 소스에서 먼저 수정해 main에 반영한다. 기존 보안·권한 검증은 생략하지 않는다.
- 오너가 **게임 개발중지**를 명령하면 `game-catalog.json`의 `ownerStoppedGameIds`에 정확한 게임 ID를 기록하고 해당 게임에 `ownerDevelopmentStopped:true`, `lifecycleState:OWNER_STOPPED`를 지정한다. 게임 원본·세이브·과거 플레이 버전을 삭제하지 않으며, 설계·예약·복구·출시·홈페이지 타이틀 자동생성에서 격리한다.
- 오너가 그 게임의 개발 재개를 **명시적으로** 지시하기 전에는 자동으로 중지 플래그를 풀거나 다른 게임의 버그 복구 명목으로 재등록하지 않는다. 기존 영구삭제 목록은 그대로 보호한다.
- 실제 배포 리비전과 실행 결과를 확인한다. 검증하지 못한 부분은 미검증으로, 실패는 실패로 보고하고 원인 소스를 직접 수정한다.
- 기존 공용 자산 라이브러리를 먼저 사용한다. 외부 자산은 라이선스·원본·해시를 기록하고 실행 검증 전에는 검증된 게임 자산으로 승격하지 않는다.

상세 작업 기준은 DIRECT_DEV.md를 따른다. 문서와 중앙정책이 충돌하면 최신 사용자 요청과 최신 중앙정책에 맞춰 기존 책임 코드를 정리한다.

- **2026-12-11 오너 명시 등록 승인 — Mare Essentia 직접 제작 몬스터 6종:** `Monsters/boss_g27.glb`, `boss_g32.glb`, `giant_chief.glb`, `jungle_beast.glb`, `ruin_guardian.glb`, `siren.glb`의 승인된 실제 원본 해시에 한해 `PROJECT_ORIGINAL_ART` 및 기존 무료 입고·등록 경로를 사용한다. 제작·등록 승인과 Studio 시각·실제 게임 검증은 구분한다. 자체 제작이라는 이유로 다시 승인 대기로 돌리지 않는다. 기존 해시·차단 목록·GLB·사용권한 검사를 유지하며 다른 자산으로 예외를 확대하지 않는다.

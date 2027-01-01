# 로블록스 AI 활용 지시서 (2026-12-23 · 감독 Claude)

로블록스 공식 AI 도구를 우리 게임(복장·생활 소품·질감·대사)에 쓰는 방법과 담당.
공식 문서를 근거로 한다. 문서에 없는 기능은 "미확인"으로 적고 쓰지 않는다.
루트 `AGENTS.md`, 중앙정책, `docs/ASSET_MANAGEMENT.md`가 이 문서보다 우선한다. 경제·저장·보상·전투 규칙은 바꾸지 않는다.

## 1. 쓸 수 있는 도구 (공식 문서 근거)
| 도구 | 하는 일 | 핵심 제약 | 출처 |
|---|---|---|---|
| `GenerationService:GenerateModelAsync` | 글·이미지 → 질감 입힌 모델 | 입력 `TextPrompt`·`Image`·`Size`·`MaxTriangles`·`GenerateTextures`. 스키마 `Body1`(단일 메시)·`Car5`·사용자 `Groups`. 크기는 근사치 → 생성 후 `ScaleTo`로 맞춤. 실패 시 예외 → `pcall` | [GenerationService](https://create.roblox.com/docs/reference/engine/classes/GenerationService) |
| `GenerationService:GenerateMeshAsync` | 글 → 메시(서버 호출, 클라이언트 `LoadGeneratedMeshAsync`) | 분당 한도 있음(수치 미공개). 결과는 한 번만 불러올 수 있음, 복제 안 됨 | 같음 |
| Studio 어시스턴트·MCP 메시 생성 | 우리 `generate_mesh` 주문 경로 | 기존 `tools/robloxai_*` 파이프라인으로만 사용 | [AI on Roblox](https://create.roblox.com/docs/ai/accelerated-workflows) |
| 질감 생성기(Texture generator) | 메시 형태를 따라 무늬·마모 | 공용 복장 몸판 질감 고도화 후보 | 같음 |
| 재질 생성기(Material generator) | 타일 질감 → `MaterialVariant` | 바닥·벽·돛 같은 넓은 면 | 같음 |
| `AvatarCreationService:AutoSetupAvatarAsync` → `LoadGeneratedAvatarAsync` | 메시 → 리깅·케이지된 `HumanoidDescription` | **입력 메시·텍스처는 경험 소유자(unless1987 또는 같은 그룹) 소유여야 함.** 모자 같은 강체 부착물은 **몸통과 함께** 넣어야 붙음. 레이어드 옷(저고리·치마·도포)은 단독 가능하나 몸통과 함께가 품질↑. 클라이언트 베타 | [베타 공지](https://devforum.roblox.com/t/client-beta-in-experience-accessory-auto-setup/4358192) |
| Auto Setup 입력 규격 | — | A/T 포즈, 정면 -Z, 좌우 대칭, 삼각형 합계 10,742(머리 4,000·팔다리 각 1,248·몸통 1,750), 머리카락·수염 등 부착물 제외, 질감은 1장으로 베이크 | [요구사항](https://create.roblox.com/docs/avatar-setup/auto-setup-requirements) |
| 게임 내 LLM 텍스트 생성 | NPC 대사 | 모든 생성 문장은 `TextService:FilterStringAsync()` 필수 | [AI on Roblox](https://create.roblox.com/docs/ai/accelerated-workflows) |

## 2. 적용 과제 (우선순위 순)
### R1 복장 2단계 — 조선부터 (담당: 수석코치 설계·적용 요청, 감독 판정)
1. **소유자 확인 먼저**: `AssetIds`의 `People/captain_source_joseon_m/f`, `People/acc_korea_*`, `hair_korea_*`가 unless1987(또는 경험 소유 그룹) 소유인지 확인. 소유가 아니면 Auto Setup 입력으로 쓰지 않는다(Q6 'no permission to load asset' 원인 후보).
2. **Q6 재설계**: 몸통 + 레이어드 옷(저고리/도포/치마) 묶음으로 `AutoSetupAvatarAsync`. 모자(갓·삿갓)는 몸통과 함께. 결과는 주민 1명에만 시험 적용 → `mare-wardrobe-fit` 촬영으로 오류 0 확인 후 확대.
3. 다음 나라 순서: 잉글랜드 → 포르투갈 → 오스만 → 명.

### R2 주문 품질 (담당: 수석코치 + 바이브 엔진)
1. 한국 6종 등 모든 로블 AI 주문에 `Size`(스터드)·`MaxTriangles`를 명시한다. 복장 소품은 위 Auto Setup 부위 한도 안에서.
2. 생성 후 크기는 `ScaleTo`로 맞추는 기존 방식 유지(크기 보장 안 됨).
3. 수확기(`tools/robloxai_harvest.mjs`)는 새 주문 결과만 최신 후보로, 실착 검수 전에는 `reviewHold`.

### R3 질감 고도화 (담당: Gemini 시안·수석코치 적용)
- 질감 생성기로 공용 복장 몸판(겉옷·하의) 나라별 무늬 후보 → 256색 금지 등 `ASSET_MANAGEMENT.md` 규격으로 등록.

### R4 대사 (담당: 무료 AI 초안 + 수석코치 고증)
- 기존 `docs/free-ai/resident-speech.json` 경로 유지. 게임 내 실시간 LLM 대사는 필터 필수·비용/한도 확인 전까지 **미적용**(조사만).

### R5 생활 소품 (담당: 로블 AI 자동 입고)
- 조업·사냥·요리·공방·농장 소품 주문에도 `Size`·`MaxTriangles` 명시. 입고 → 연결 → `mare-asset-link-check` 촬영 확인.

## 3. 협업 흐름
1. 수석코치: 과제별 `[적용 요청]`(BEFORE/AFTER 또는 해시 검증 스크립트)을 #20742에 올린다.
2. 감독: 그대로 적용 → 빠른 테스트 → PR → 병합 → Studio 촬영 판정.
3. 무료 AI: `node tools/vibe-brain.mjs --review-studio`로 촬영 1차 판정(최종 판정 아님).
4. 완성된 사진만 오너에게.

## 4. 금지
- 소유하지 않은 자산을 Auto Setup·편집 입력으로 쓰기.
- 생성 결과를 검수 없이 승인 목록(`RobloxAiModels.luau`)에 올리기.
- 유료 경로, 중앙정책·보안 문서 변경, 검사 완화.

# 감독 대행 규약 (Claude 한도 부재 시 수석코치 ChatGPT 대행)
오너 지시 2026-12-23: "너도 한도 부재 시 수석코치가 대행할 수 있게".

## 1. 언제 대행하나 (하트비트)
- 감독 Claude는 30분 점검마다 #20742에 `[감독 하트비트 HH:MM]` 한 줄을 남긴다.
- **마지막 하트비트 후 60분이 지나면** 수석코치(ChatGPT/Dot)가 `[감독 대행 시작 HH:MM]`을 올리고 대행한다.
- Claude가 돌아오면 `[감독 복귀]` → 대행 기록(`docs/supervisor/acting-log.md`)을 읽고 이어받는다. 대행 중 결정은 그대로 유지(되돌릴 땐 이유 한 줄).

## 2. 대행 권한 = 감독과 완전히 같음 (오너 2026-12-23 14:49 "자산 삭제·배포 포함 모두, 너 같은 권한")
- 모든 PR 검토·병합, 담당 배분, Gemini·무료 AI·로블 AI 지휘, Studio 검사 실행, **배포(게시) 실행·배포 대상 결정, 자산 등록·교체·삭제**, 감독 전용 파일 수정까지 전부.
- 판단 기준도 감독과 같음: 작은 PR + 근거(Studio run 번호), 기존 기능 삭제로 검사 통과 금지, 결과는 완료 사진으로 오너에게.

## 3. 감독도 오너 확인을 받는 일 (대행도 똑같이)
- 돈이 드는 유료 서비스 사용, 중앙정책(company-learning/)·보안 문서 자체 변경. (감독도 이 두 가지는 오너에게 먼저 물음 → 대행도 같은 기준)

## 4. 지금 우선순위 = `docs/supervisor/state.md` (감독이 점검마다 갱신)

## 5. 반복 작업 방법
- Studio 촬영: `gh api -X POST repos/hans1177/jaewoon-games/actions/workflows/devloop-studio.yml/dispatches -f ref=main -f inputs[game]=mare-essentia -f inputs[script]=roblox-games/mare-essentia/tools/devloop/studio-scripts/<스크립트>.json`
- 결과: 브랜치 `mare-essentia-studio-frames`의 `runs/<run id>/report.json`, 사진은 아티팩트 `studio-frames-<run id>`.
- 착용 오류 측정: `mare-wardrobe-fit.json`(15국 × 주인공+주민 60) 로그의 `FIT_AUDIT` 수치 → 0 목표.
- 빠른 테스트: `roblox-games/mare-essentia/tests/run.sh`.
- PR 본문 계약: main SHA + 중앙 문서 4개 해시 + `finalDevelopmentLock: LOCKED(흐름 순서만)` + 검증/미검증.
- 오너 보고: **완료 사진만**(중간 오류 표 금지), 한국어 반말 짧게.

## 6. 대행 기록
- `docs/supervisor/acting-log.md`에 `- HH:MM 무엇·PR/run·이유` 한 줄씩. 복귀한 감독이 이것만 읽으면 이어받을 수 있게.

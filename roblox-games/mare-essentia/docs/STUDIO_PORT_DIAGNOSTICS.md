# Mare Studio 항구 점검

1. Studio의 Workspace에서 Boolean 속성 `MareStudioPortDiagnostics = true`를 켠 뒤 평소처럼 **Play**하고 실제 게임에서 항구에 들어간다. Play 중에도 Studio 서버 쪽 Workspace에서 설정할 수 있다. 웹·공개 게임에서는 Studio 가드 직후 돌아간다.
2. 현재 Studio 플레이어의 **PlayerGui → MareStudioPortDiagnostics**에서 항구별 `Outfits`, `Motion`, `Buildings`와 각 `Reason` / `Evidence` 속성을 확인한다. 특정 항구만 볼 때 Workspace 문자열 `MareStudioPortDiagnosticsPort`에 기존 항구 ID(예: `istanbul`)를 쓴다. 도착하지 않았으면 결과 폴더를 꾸며 만들지 않고 루트가 미실행을 표시한다.
3. 이 진단기의 기본 Output은 실패만 알린다. 전체 상태를 출력하려면 `MareStudioPortDiagnosticsVerbose = true`를 선택한다. 기능을 끄면 이 로컬 진단 폴더가 제거된다. 서브시스템 결과는 `PASS`(범위가 명시된 관측), `FAIL`(구체적 이유), `PENDING`(대기/부분), `NOT_RUN`(해당 관측 없음)이다. 루트의 `COMPLETE`는 샘플 종료이지 합격이 아니다.

### 판정 범위

- **복장**: 실제 주민, 의상 슬롯 상태, 렌더 가능한 장착 메시, 머리·신발 표본을 함께 읽는다. 투명 메시·없는 관절·부착 오류는 실패에 포함한다. 거리 생략·대기 중 원본·누락된 표본으로 합격시키지 않는다.
- **모션**: 실제 포트의 동일 주민을 14회 간격 표본으로 읽어 루트 이동, 상대 발·팔 변화, 장착 오차를 확인한다. 기존 외부 촬영 도구의 조명시간 변경 방식과 달리, 이 모드는 `PortClockHour`를 쓰지 않는다. 자동 이동·가짜 애니메이션 재연·시험용 주민 생성 없음. 실제 재생된 구간만 보며 모든 작업·직업·동작에 합격을 주장하지 않는다.
- **건축**: 실제 배치된 모델, 개방 시설의 프롬프트·외곽, 현재 원본/대체 상태, 분리된 지붕·창문·문과 재질 표본을 읽는다. 분리되지 않은 GLB 내부의 문 정렬, 실내 통과, 충돌, 색과 PBR 품질은 자동 합격으로 처리하지 않는다. 미도착 원본과 기다림은 별도 상태다.
- **자동 범위**: 기존 플레이가 실제로 연 항구 한 곳씩. 등록 원본 로더 완료와 실제 시설 교체에 각각 한 번만 다시 읽을 수 있다. 항구 자동 순회, 새 GitHub 워크플로/출시 판단, 플레이어·경제·저장·원격 호출 없음. 별도의 항구 순회 도구는 이 결과를 대신 만들 수 없다.

Roblox 엔진 가드: [RunService.IsStudio](https://create.roblox.com/docs/reference/engine/classes/RunService#IsStudio).

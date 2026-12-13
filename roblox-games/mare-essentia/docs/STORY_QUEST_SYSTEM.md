# 이야기 퀘스트 시스템 (틀)

> **인물 사실 묘사 공통 필수 규칙 (2026-11-28 오너 지시):** 인물이 등장할 때 미남·미녀로 획일화하거나 미화하지 않는다. 나이·직업·생활환경에 맞는 얼굴형, 체형, 피부 결, 주름, 비대칭, 머리와 손, 자연스러운 표정과 자세를 사실적으로 묘사한다. 현대 모델 같은 외모·보정 피부·과장된 미형·문화권 고정관념을 피하고 인물마다 개성을 살린다. 기존 역사 고증·회화 화풍·실존 인물 얼굴 제한을 지키며 인물이 없는 소재에는 사람을 억지로 추가하지 않는다.

기존 판정에 맞는 새 이야기 내용은 `src/ReplicatedStorage/Shared/Quests.luau`에서 추가한다. 새 종류의 선행 근거를 도입할 때는 아래 공통 규격을 먼저 정하고 기존 서버 판정에 연결한다.

| 기능 | 퀘스트 필드 | 동작 |
|---|---|---|
| 연속 | `after = "앞 퀘스트 id"` | 앞 퀘스트 완료 후 보임 (기존) |
| 선택 분기 | `kind = "choice"`, `choices = { {value, label, result?} }`, `choiceKey?` | 일지에 선택 버튼. 한 번만 선택, `stats.storyChoices`에 저장 |
| 분기 조건 | `needChoice = "키=값"` | 그 선택을 한 플레이어에게만 보임 |
| 지도자 대결 | `kind = "duel_leader"`, `leaderId`, `duelFaction?` | 일지 "대결" 버튼 → 그 지도자 덱과 카드 대결. 이기면 `stats.duelWins[leaderId]` +1 |
| 이야기 함대전 | Battle `WARS` 항목에 `questOnly = "퀘스트 id"` + 퀘스트 `kind = "war_clear"`, `warId` | 해당 퀘스트 진행 중에만 작전 목록에 나타남. 완수 시 `stats.warClears[warId]` +1 |
| 해역 함대전 | `kind = "war_clear"`, `regionId` | 해역별 완수 횟수 |
| 지상 퀘스트 | `exploreSite`, `portId` | 기존 현장 탐험 |
| 카드 이야기 | `loreCardId`, `loreText` | 완료하면 그 카드 상세에 "이야기 · 퀘스트명 (가상의 이야기)" 단락 |
| 인물 말풍선 | `speaker`, `speakerRole?`, `line` | 진행 중이면 동료 말풍선 자리에 인물 대사 (닫기 가능) |
| 보상 | `rewardCardId`, `rewardCoins` … | 기존 |

예시 (지중해, 내용은 임시):

```lua
{ id = "q_lamp_1", name = "깨진 등불", summary = "베네치아에서 소문 듣기", kind = "visit", amount = 1, strand = "history",
  speaker = "엘레나", line = "아버지의 등불이 바다에 떠다녔어요.", rewardCoins = 100, rewardFame = 2, rewardXp = 20 },
{ id = "q_lamp_3", name = "두 개의 깃발", summary = "누구를 믿을까", kind = "choice", amount = 1, after = "q_lamp_2",
  choices = { { value = "kasim", label = "카심을 믿는다" }, { value = "mocenigo", label = "감찰관을 믿는다" } }, rewardCoins = 0, rewardFame = 0, rewardXp = 0 },
{ id = "q_lamp_4k", name = "갑판 위의 카드판", summary = "술레이만 덱을 이겨라", kind = "duel_leader", leaderId = "suleiman", amount = 1,
  after = "q_lamp_3", needChoice = "q_lamp_3=kasim", loreCardId = "eu_12", loreText = "…", rewardCoins = 800, rewardFame = 10, rewardXp = 200 },
```

저장은 기존 권한 경계를 따른다. 의뢰 완료는 `state.quests.done`, 이야기 내 선택은 `state.stats.storyChoices`, 역사 선택은 `state.history.seen`, 발견의 최초 경위는 `state.cardOrigins`에 기록한다. 장에서 이 값을 다시 적거나 지급하지 않는다.


## 마레 이야기 장·기존 이벤트 연결 규격 v1

### 메인 이야기와 서브 이야기

- 메인 퀘스트는 동료의 이야기다. 동료가 처한 상황과 원하는 목적에서 시작하고, 동료와 플레이어의 선택이 이후 장과 관계를 바꾼다. 단계 수 상한을 두지 않는다. 동료의 목적이 해결될 때 해당 서사를 마무리하며, 새 상황이나 목적이 생기면 다음 장을 이어갈 수 있다.
- 서브 이야기는 한 편당 3~7단계다. 역사·전설·미스터리·학문 등 소재에 맞춰 진행 방식을 정한다. 교역·전투·탐험·보고는 인물과 사건에서 필요할 때 연결하고, 중간 카드 보상도 실제로 완수한 이야기 단계에 연결한다.
- 주점은 현재 항구의 단서를 제공한다. 술을 사거나 이야기와 소문을 들으면 발견 장소나 의뢰의 시작점을 알 수 있다. 단서는 내 저널에서 이어 읽고, 필요한 경우 현장 조사와 보고를 통해 해당 이야기가 시작된다. 주점 개별 의뢰의 실제 진행은 내 저널의 이야기 상세에 둔다.

### 원칙
- 이야기가 화면의 첫 정보다. 한 장면에 **갈등 → 플레이어가 할 수 있는 한 가지 행동 → 그 행동의 결과**를 남긴다. 지도·원화는 이미 승인된 배치와 길 안내를 유지한다.
- 적용 데이터는 원본 이벤트/의뢰/발견/아이템 ID를 참조한다. 이야기 화면은 탐험·납품·전투·보상 엔진이 아니다.
- 이미 발견한 카드, 기록된 이벤트 선택, 완료 의뢰는 이전 과정 없이 인정한다. 이야기 다시보기, 화면 열기, 임시 미리보기는 지급을 절대로 호출하지 않는다.

### 표준 장 레코드
- `chapterId`: 공개 후 바꾸지 않는 문자열. 예: `london-great-fire/rebuild-register`. 제목·순서나 배열 번호를 저장 식별자로 사용하지 않는다.
- `source`: 하나의 사실 근거. `{ kind="history", eventId="great_fire", choiceIndex=1 }`, 또는 `{ kind="discovery", cardId, siteId }`, `{ kind="quest", questId }`.
- `steps`: 각 노드는 변경하지 않는 `stepId` 및 실제 `questId/eventId/cardId`를 갖는다. `requires` 는 `stepId` 또는 기존 의뢰의 실제 `after/afterAny` 참조다. 직선 1→2가 기본이고 분기는 실제 선행 상태가 확인된 경우에만 표현한다.
- `scene`: 짧은 상황·대사와 결말. 지명·인물·아이템은 정본에서 읽고, 플레이어 참여 창작은 역사적 결과를 바꾸지 않는다. 날짜는 원본 이벤트 연도/월을 사용한다.
- `consequence`: 원래 존재하는 길 열기, 선택 기록, 시세 변화, 명성 등만 표시한다. 실패·보류와 완료를 구분한다.
- `reward`: `{ kind="knowledge"|"battle"|"coins"|"none", targetId?, origin }`. 보상이 연결되지 않으면 없음. 선택창을 다시 열거나 기록을 읽을 때 보상을 새로 계산하지 않는다. 카드 상세는 실제 보유 카드의 정확한 ID로 연다.
- `primaryAction`: 원본 읽기, 실제 지도, 현장, 기존 의뢰 또는 아직 열린 기존 이벤트 선택창 중 하나. 앱은 기존 서버 권한을 재사용하고 위치 이동·선행·비용·승패를 우회하지 않는다.

### 저장 및 경계
- 완료: 기존 `quests.done[questId]`; 지역 목표: 기존 활성 기록의 안정적인 행동 키; 역사: `history.seen[eventId]=choiceIndex`; 도감: `discovered[cardId]` 및 기존 최초 발견 출처.
- 이미 아는 사건의 `history.chronicle`에 `id`, 선택 완료인 경우 `choiceIndex`만 더한다. 아직 알려지지 않은 사건은 현재 연표의 미공개 처리를 유지한다.
- 실제 미결 사건은 현재 `history.pending.id`와 일치할 때만 기존 팝업에 연결한다. 읽기 전용 다시보기는 `HistoryChoose` 미호출. 옛 세이브·이전 시작연도·보유 카드는 리셋하지 않는다.
- 원본 이벤트 선택 처리와 역사 팝업을 그대로 두고, 공용 이야기에서 현재 행동 또는 기록만 한 번 열 수 있게 연결한다.

### 첫 기준 장: 런던 대화재
- 원본 `great_fire`, 1666년 9월. 선택 장면과 역사적 시기·결과는 현재 `HistoryEvents` 그대로.
- `london-great-fire/rebuild-register`, 기존 선택 1: 재건 기금 기록 → 기존 `arch_baroque` 보유 근거 → 건축 기록 보기. 예전 플레이어가 이미 받은 카드를 다시 지급하지 않는다. 이벤트를 직접 겪지 않은 세이브에는 역사 읽기만 제공.
- `london-great-fire/timber-route`, 기존 선택 2: 사건에서 실제 목재 거래 효과와 코인만 먼저 보여 준다. 현행 `q_timber_edinburgh`는 에든버러 납품으로 런던 재건 의뢰가 아니다. 런던에 새 실물 납품을 붙일 때는 고정된 별도 의뢰 ID·포트·수량·일회 보상·선행 근거를 명시하고 기존 납품 처리기를 사용한다. 이 명세가 별도 납품을 구현했다는 뜻은 아니다.

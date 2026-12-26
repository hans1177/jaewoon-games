# 15국 복장 검수 지시서 (ChatGPT용) — 2026-12-25

오너 지시: "복장 15개국 주민 주인공 남녀 체크 받어 지피티한테". Claude가 실제 Studio 화면을 찍고, ChatGPT가 고증·외형을 검수한다. Claude는 검수 결과를 코드(NationAttire.luau 팔레트, Pose 경로)에 반영한다.

## 1. 검수 자료
- 촬영 스크립트: `tools/devloop/studio-scripts/mare-attire-gpt-check-a.json`, `-b.json`, `-c.json` (5개국씩)
- 나라마다 사진 4장:
  - `<나라>-captain-female`
  - `<나라>-captain-male`
  - `<나라>-resident-female`
  - `<나라>-resident-male`
- 대상 15국: england, netherlands, france, portugal, spain, venice, sweden, denmark, ottoman, swahili, malabar, china, korea, japan, new_spain
- 시대 기준: 1517년 전후. 근거는 기존 ChatGPT 고증 [결과 3](#20742)이야.

## 2. 사진마다 확인할 것
1. 시대에 맞는가: 1517년 전후 해당 지역 복식과 맞는지. 후대 복장(18~19세기)이 섞였는지.
2. 나라가 구분되는가: 같은 문화권 나라(스페인·포르투갈, 스웨덴·덴마크 등)끼리 구별되는지.
3. 성별: 남녀 복장·머리·모자가 맞게 나왔는지. 여성인데 수염이 있다든지 하는 오류.
4. 계층: 주민이 평민인지 상인인지 귀족인지 보이는지. 주인공이 너무 초라하거나 과하지 않은지.
5. 외형 결함: 옷이 몸을 뚫는지, 모자가 떠 있는지, 맨몸이나 회색 기본몸이 보이는지, 색이 깨졌는지.
6. 민감 요소: 종교·민족 표현이 희화화되지 않았는지.

## 3. 답변 형식 (꼭 이 표로)
| 나라 | 사진 | 판정(통과/수정/재제작) | 문제 | 고칠 방향(색 HEX·모자 분류 cap/bonnet/plume/wide/none·겉옷 형태) |

- 마지막에 우선순위 상위 5개를 따로 적는다.
- 사진이 안 찍혔거나 주민이 없으면 '촬영누락'으로 적는다. 추측해서 판정하지 않는다.

## 4. 반영 규칙 (Claude)
- 색·모자 분류만 바꾸는 것은 `NationAttire.luau` 팔레트에 바로 반영한다.
- 새 옷 메시가 필요한 '재제작'은 PRODUCTION_CHECKLIST의 복장 항목에 올린다.
- 경제·저장·보상·전투 규칙은 건드리지 않는다.

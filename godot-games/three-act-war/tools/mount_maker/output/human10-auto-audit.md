# 삼막전쟁 인간 10종 자동판독 검토 (읽기 전용)

기준 main `b761ac6dc021cedc9afcfe8fe5103ed5d9c84325`; `auto.py` Git blob `e7b41592acd029d85d628b33db15d5ca5f81685c`, `sheets.py` Git blob `dbc00e382fa8cb85322322aa8eaf76419f315436`. Python 3.13.5, NumPy 2.5.3, OpenCV 5.0.0. 정확한 원화 29 PNG(몸/얼굴/소품, 왕실근위대 별도 얼굴 없음)로 실제 `auto.run` 10회 호출. CLI가 쓰는 recipes 파일은 건드리지 않았고 원화·기존 Python 파일 해시 변동 없음.

## 실제 반환값과 불일치

| 역할 | 의도 | 실제 family / arms | frame | 잘못 읽거나 놓친 값 |
|---|---|---|---:|---|
| 검병 | blade / cutlass | blade / cutlass | 0.998 | 핵심 분류 일치. 자락/깃/팔뚝 등은 기존 검병 recipe의 필드와 동일; 시각 품질 미검증 |
| 창병 | pole / spear | pole / spear | 0.959 | 핵심 분류 일치. 기존 창병 recipe의 부품 필드 일치; 시각 품질 미검증 |
| 방패병 | shield / 방패 전용 | blade / cutlass | 1.079 | shield 부품 자체 누락; sword가 일반 weapon으로 읽힘. 방패 전용 모션 없음 |
| 궁수 | bow / 활 | blade / cutlass | 0.952 | 활을 검으로 분류. 시위·화살통·화살 입력 경로와 활 모션 없음. 여성 체형 전용 필드 없음 |
| 전투사제 | staff / 지팡이 | heavy / warhammer | 0.948 | 지팡이를 망치로 분류; 흰 소매가 steel 0.65로 판독되고 vambrace 추가. 녹갈색 눈이 RGB [142,119,88] 갈색 계열로 반환. 여성 체형 전용 필드 없음 |
| 경기병 | pole / 기마 창 + 말 | pole / spear | 0.952 | 창 무기 분류는 맞지만 말/안장/기승 모션 입력·출력 없음 |
| 기수 | pole / banner | heavy / warhammer | 1.007 | 깃대를 망치로 분류; 깃발 별도 원화 연결 없음 |
| 왕실근위대 | blade / closed helmet | 오류 | — | 독립 얼굴 이미지 없는 정상 닫힌 투구 예외에도 head.png를 강제 읽어 OpenCV empty source 오류 |
| 레온 | blade (기존 recipe; 새 검은 후보) | heavy / warhammer | 1.030 | 검 후보를 망치로 분류; 기존 recipe의 망토 미검출. 파란 눈을 RGB [216,151,112] 피부색 계열로 반환 |
| 성기사 | heavy / warhammer | heavy / warhammer | 1.061 | 핵심 무기 분류 일치. 기존 recipe의 망토 없음; 부품/외형은 별도 검사 필요. 새 망치 첫 시점 검출 bbox 상단 0px, 원화 판독 마진 점검 필요 |

## 판정

- 함수 호출: **10/10 실제 실행**, recipe 반환 9/10, 오류 1/10.
- 역할과 무기 및 모션 family 직접 일치 3/10(검병·창병·성기사); 경기병은 창 분류만 일치, 기승 기능 미지원. 나머지는 역할 오분류 또는 예외 처리 실패.
- 기존 recipe와 부품 차이는 가공 전 참고값이다. 과거 레온/성기사/근위대 recipe가 방패병 본체·얼굴을 재사용하므로 정확한 캐릭터 외형 기준으로 취급하지 않았다.
- `auto.run`은 body/head/단일 prop만 인자로 받는다. 방패·활·화살통·깃발·말·머리 장식의 보충 파일은 자동 소비되지 않는다. 실제 출력의 잘못 읽은 분야를 분류해 감독에게 전달함. 원화 재생성이나 제작기 수정은 하지 않음.
- 전체 9개 성공한 recipe의 체형/프레임/팔뚝/눈동자/정확한 원화해시와 실제 예외/로그는 JSON 원본에 포함. 수치 산출은 2D 파서이며 3D 리깅·품질·게임 등록 합격을 의미하지 않음.

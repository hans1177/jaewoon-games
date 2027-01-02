# 엘프 제작기용 원화 v1 (감독 검수 후보)

공식 기획서 일반 20·정예 10·영웅 5, 별도 리더 3 = 38개 항목을 [SOURCE_INDEX.json](SOURCE_INDEX.json)에 정리했습니다. 현재 감독 1차 지시 4명 전신 정면/우측/후면 실제 원화이며 머리/장비는 별도 작업. source_key와 proposed_source_id는 게임 카드 등록 ID가 아닙니다.

감독 #20742 comment 8311545604 규격 적용: 전신 `art/characters/<id>.png` 및 머리 `<id>_face.png` 3면, 장비 `maker-input/<id>/` 별도 정면/측면. 기존 전신 원본 4개 bytes 그대로 지정 경로에 유지. 동일 그림 중복 저장 금지.

- 숲의 검사(남): [elf_forest_sword.png](../../elf_forest_sword.png)
- 장궁병(여): [elf_longbow.png](../../elf_longbow.png)
- 가시창병(남): [elf_thorn_spear.png](../../elf_thorn_spear.png)
- 숲의 방패병(여): [elf_forest_shield.png](../../elf_forest_shield.png)

1536×1024 RGB, 분리 실루엣·3면 배치·발 기준선 검사 완료. 일부 상단 여백 7~15px 안전 여백 리뷰 필요. 시각상 잘림 없음. 고정 512폭 자르지 말고 receipt의 각 실루엣 XYXY 범위 사용. 실제 `sheets.py` CV2 파싱·head normalize·GLB 결과는 아직 미검증. 감독 확인 전 2차 유닛 시작하지 않음. 2차 후보: 숲의 척후병·단검 암살자·드루이드·달빛사제.

말/짐승/그리핀/대형/정령/요정 등 전문 제작 경로·폼 기준 확인 후 진행. 엘프 리더는 기존 기록 이미지와 동일하다고 주장하지 않고 오너 요청에 따라 신규 원본을 창작. 리더 정령 여왕과 영웅 정령여왕 아리아는 별개.

게임 코드·스킬·수치·카드 등록·모델 활성화·기존 원화 변경 없음.

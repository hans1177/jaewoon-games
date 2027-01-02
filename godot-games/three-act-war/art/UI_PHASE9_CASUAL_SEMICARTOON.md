# 반카툰풍 캐주얼 UI V7
사용자 05:36 반카툰풍과 어울리는 보다 캐주얼 UI 요청. 어두운 금장 중세 프레임을 밝고 둥근 남색·노랑 UI로 정리, 가볍고 읽기 쉬운 카드 프레임/코스트 보석, 기존 시안의 3막/덱/3열 상세/HUD 구성 유지. 전장 및 배경·모델은 Claude 담당, 수정하지 않음.

실제 4.3 재현: V5/V6 CI UI smoke failed. 로컬 공식 Godot4.3.77dcf97d8 다운로드, 원본 V6에서 start Button rect (1020,699) size(248,72), viewport1280x720 밖. 4.3 NotoSansKR vertical minimum으로 세 막 배지가 큰 세로 최소 크기를 만들었음. 배지 압축/아이콘 32px, 전투 시작 버튼 글자 및 header 세로 균형 수정.
실제 공식 Godot4.3 새 결과: DECK_START_BOUNDS (1020,642) 248x66 FIT=true; 26/26 loading·details, 11 portrait top crop, 6 own/opponent lists immutable, 360 ticks/90s, return PASS. 별도 GPU screenshot/Android build pending. 실패한 smoke도 진단용 실제 캡처 실행(실패 시 APK publish 게이트는 그대로). 기존 APK 빌드5 안전 보존.

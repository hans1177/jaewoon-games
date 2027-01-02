# 모바일 APK 서명 검증 및 실화면 V4
05:13 사용자 실제 게임 시작/화면 구성 캡처 요청. 이전 Godot4.3 1280x720 native renderer screenshots, run 53190792168 artifact 18422646158, 4장 실제 확인. 덱 이미지 가운데 crop이 얼굴을 잘랐고 전장 구조가 거칠었음.

- 카드: 유닛 상단 정렬 crop via AtlasTexture, 원화 파일 자체 미변경. 주문 중앙 crop 유지.
- 전장: 중립 바닥 타일 반복률 낮춤, 담장 마감 구분/외부 바닥 추가, 전술 표시 MultiMesh AABB 지정; actual screenshot capture 다음 프레임 대기. 모델 승인/등록 전 실제 유닛 아님.
- 앱 아이콘: 원본 벡터 방패/세 막 모티프, project.godot config/icon.
- 53192616529 실제 Android APK export/align/sign/verify 성공, SDK 최신 apksigner가 "V3.0 Signer: certificate SHA-256 digest:"로 표시해 이전 엄격 prefix 정규식만 실패. 양쪽 공식 출력 형식 지원, 정확 1 signer, 64hex unique 검사 유지. 실제 서명 인증서 값 변경 없음. 이전 APK 미업로드/릴리스 미생성.
- Local Godot4.8 smoke: 26/26 제목·로딩, 11 유닛 머리 crop 검증, 360틱 카메라, 90초, 166 구조 인스턴스, return PASS. 새 Godot4.3 APK 및 GPU 캡처는 자동 CI 확인 전 미확정.

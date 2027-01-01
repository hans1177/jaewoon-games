# 시작/로딩·전장 V3 테스트 빌드

사용자 2027-01-02 04:47~04:49 KST: 시작 화면과 로딩 화면을 포함한 실제 게임 빌드 요청.

- 시작 화면: 신규 원화의 건축 배경, 한글 게임명, 게임 시작, 테스트 버전 표기. 덱에서 메인으로 복귀. 기존 15장 구성·도감·90초 전투 유지.
- 로딩 화면: ResourceLoader.load_threaded_request / get_status / get 기반 실제 26종 카드 원화의 완료 개수 표시. 캐시 재진입, 오류 시 재시도. 가짜 타이머 없음.
- 실제 전장: 뒤 갤러리·석재층과 낮은 전면 몰딩, 따뜻한 직사광 및 차분한 보조광. 모델은 아직 0/20이므로 전술 위치 표시.
- 원본 이미지: art/menu-source/title_original.png, 1672×941 RGB, 2,473,629B, SHA-256 63a1f188fec596e865eaa4d58e3545bc9553c2ea5e3320952393d116627a2b03. Built-in ImageGen original; generated asset, provider/model signed receipt absent. 1600×900 WebP runtime conversion 263,746B.
- 실제 로컬 Godot 4.8 headless: TITLE_AND_LOADING=true LOADED=26/26, CATALOG_DETAIL=26 UNIQUE=26 VERIFIED=true, CAMERA_FRAME_CHECKS=360 PASS=true, RETURN_TO_DECK=true. Windows preset에서 PCK export 후 별도 빈 경로에서 실행 동일 검증 통과. 로컬에는 4.3/Windows·Android 템플릿 없음; 별도 공개 공식 Godot 4.3 CI Windows 및 ARM64 Android 테스트 빌드. 실제 완성 파일/렌더는 CI 결과 확인 전 미완료.
- CI artifact만 생성, 스토어/릴리스 배포 금지. Android CI 임시 debug 서명은 업데이트 호환 보장하지 않음. 기존 게임 및 다른 프로젝트 CI 불변.

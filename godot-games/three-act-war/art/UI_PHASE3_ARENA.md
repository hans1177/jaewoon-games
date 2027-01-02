# 실제 3D 전장 1차 구현 (2027-01-02)

- 승인된 arena UI 시안의 석조 원형 문양·남색/청록 진영, 가로 화면을 실제 Godot Node3D와 SubViewport로 구현. 바닥/중앙 문양/벽/기둥/계단 132개 논리 인스턴스, 정적 구조 MultiMesh 묶음 6개, 바닥 두 장, 카메라와 조명. 실전 시뮬레이션 좌표 x/z와 열린 출전 구역 일치. 환경 외형은 1차이며 GPU 실제 화면 미검증.
- 2장 원화 원본 1254×1254 PNG `art/arena-source/`, 원본 해시 기록: stone bf712e80a2c17fd02cfcb4fc5413d37c2d3a0a93d0e7dc68ea6923ea9f7543f6; medallion c25c5b4199aa823c3c910baf6650d9867f1285c3b45c6873a9bd6ec1a6bc95b8. 1024×1024 RGB WebP(quality90, Lanczos) 런타임 702,518 bytes. ChatGPT generated originals, authenticated exact model receipt unavailable.
- 3막/점수/시간/실제 현재 막 5장 카드, 일시정지 속도 초기화, 최근 이벤트 로그. 배경은 실제 메쉬/텍스처이고 시안 이미지를 UI 배경으로 깔지 않음. 현재 미등록 캐릭터의 원형은 Battle.units 실제 위치 표시(명시된 전술 마커), 가짜 3D 병사가 아님. 게임용 캐릭터 0/20 등록 상태 보존. 사용자 승인된 실제 GLB 등록 전 자동 활성화/림킹 금지. 카드/전투 밸런스 코드 불변.
- Godot4.3 headless 1280×720 `--smoke`: 26/26 카탈로그 상세, 덱 30선택, 전투 90초/3막, 매 4초 테스트 스텝에서 실전 좌표와 마커 개수/좌표 일치, 로그/버튼/카드/viewport 경계, reset 마커 0, 정상 종료; GPU raster 및 실제 휴대폰 측정은 미확인. dummy renderer 오류 제거 후 재실행 오류 없음.

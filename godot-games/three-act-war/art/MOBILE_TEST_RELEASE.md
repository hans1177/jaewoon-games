# 삼막전쟁 모바일 우선 자동 테스트 배포
2027-01-02 KST 사용자: 바다의 장부처럼 고정 다운로드·업데이트, 모바일 APK 우선, Windows는 보류.

- 대상: 기존 package com.jaewoongames.threeactwar (변경하지 않음). Android versionCode는 CI run number로 증가.
- 기존 저장소의 공용 고정 시험용 Android 서명 방식 활용. 비밀의 실제 값은 읽지 않으며 누락되면 빌드 정지; 임시 열쇠로 배포 금지.
- APK 실제 서명 검증, 패키지·버전 검사, CI smoke(시작/로딩 26장·90초)와 SHA-256 체크.
- 최초 CI Android 실패는 setup-android@v3의 오래된 'tools' 패키지 설치 오류. 바다의 장부처럼 hosted runner SDK와 기존 JDK17 사용. Windows 작업은 제거, 모바일 빌드 및 실제 화면 캡처만.
- 태그 three-act-war-latest: 최초 릴리스 성공 전 URL 활성화되지 않음. 고정 APK 주소: https://github.com/hans1177/jaewoon-games/releases/download/three-act-war-latest/ThreeActWar-android-test.apk
- 공개 테스트 prerelease만, 다른 프로젝트 및 스토어 미변경. 고정 URL의 새로운 APK를 받아 설치하도록 지원; 자동 설치/스토어 업데이트는 아님. 인증서/버전/source 비교 및 기존 Sea Ledger 공유 staging/rollback 도구로 이전 파일 보전.
- local YAML/모든 bash 블록 구문 통과. mock fixture 최초 게시 검증, 낮은 버전 건너뛰기, 서명 변경 차단 PASS. 첫 실제 모바일/릴리스 결과는 CI 확인 전 미확정.

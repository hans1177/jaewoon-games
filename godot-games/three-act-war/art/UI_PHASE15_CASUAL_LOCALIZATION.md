# 캐주얼 메뉴·4언어 V13

- 209개 기존 UI/카드 문구의 한국어/영어/일본어/중국어 간체 실제 번역. 시작 화면 언어 선택 및 설정 지속, 현재 덱 보존. 규칙·카드 ID·수치 불변.
- 부드러운 남색 그라데이션, 15px 둥근 메뉴/버튼, 얇은 카드 테두리와 둥근 비용표. 제목 및 버튼은 한글/영문 Jua, 일본어/중국어 Noto Sans 현지 글꼴. 본문은 각 Noto Sans.
- 폰트 출처: [Jua 공식 Google Fonts](https://github.com/google/fonts/tree/main/ofl/jua) SIL OFL 1.1, 원본 SHA256 769677aef240bfc3b9965f2b50748075bff885e6c6992fc591a3fb268279f898, 부분글꼴 SHA256 8dbcd02553bb59ddffe4c230f0df8f343ed169ec3aa9c7954ce706ba491acba8. JUA-OFL.txt 함께 배포.
- Noto JP/SC는 동일 저장소 바다의 장부 OFL 기존 폰트의 397/416코드포인트 부분글꼴. 원본 Git b939736969b57f0457ced4a7ca21faba8562c2fd / 51f97779272f4bd571ff677ab5ee4f7bd7976d65. 기존 OFL.txt 및 LICENSE-OFL.txt 유지. 세 새 폰트 합계 약 516KB.
- 실제 공식 Godot 4.3 4언어 전체 smoke: 209/209, 미지원 글리프0, 카드26, 360카메라/90초/결과/접이식 HUD/복귀 전부 PASS. 실제 언어 버튼 재실행 설정·덱 보존 PASS. CI 네 언어 실제 렌더와 APK 별도 확인.
- 클로드의 전장/3D 제작기와 전투 엔진 변경 없음. 리더·연구소·상점·캠페인은 아직 미구현.

# 한국어 우선 UI 타이포그래피 (2027-01-02)

오너의 APK16 한국어 실제 화면 피드백(“폰트 이상해”)에 따라 기존 둥근 Jua 글꼴의 한국어 사용을 교체한다. 카드 프레임과 색감은 그대로 보존하고 제목·버튼·카드 이름은 Pretendard Bold, 본문과 카드 유형은 Pretendard Medium을 사용한다. 작은 본문(13–16px)은 최대 17px까지 키우고 카드 이름은 18px, 유형은 15px 및 밝은 색으로 정리한다. 기존 영·일·중 폰트와 번역은 보존한다. 한국어 화면 확정 후 다국어 UI를 일괄 보완한다.

## 실제 원본 및 라이선스
공식 [Pretendard v1.3.9](https://github.com/orioncactus/pretendard/tree/v1.3.9/packages/pretendard/dist/public/static) 정적 OTF 원본을 수정 없이 사용했다. 리포지토리의 원본 Git blob과 다운로드 bytes를 검증했다. [SIL OFL 1.1](https://github.com/orioncactus/pretendard/blob/v1.3.9/LICENSE) 전문은 `assets/fonts/PRETENDARD-OFL.txt`로 동봉하고 Android 내보내기에도 포함한다.

| Font | Git blob | SHA-256 |
|---|---|---|
| Medium (1,584,068 B) | 057506983f0a8b0438fc5f24382db64497bf6eae | d39e50e4bb52b4993b6a4eeb821a171254745bd824446af01e1f616b89fface0 |
| Bold (1,576,660 B) | 8e5e30a28b4435359945cf08b261c86d0de8da53 | 2e91915fab54df71cc9598ebf608b2bdb54c6fe3c066ac61dff0bc44fca71cc7 |

Godot 4.3 실제 import 및 한국어 209/209, 누락 글리프 0, 덱/도감 56개 카드 이름·유형 폭/높이 검사, 26종 추천 연계 및 전투 화면/복귀 통과. Android PCK export에서 두 폰트와 OFL 전문 포함 확인. 실제 화면 캡처와 APK 검증은 CI 결과와 별개로 확인한다.

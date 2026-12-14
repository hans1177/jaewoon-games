# 낙타·흰꼬리수리: 기존 원화 2점의 보류 보존

[기존 드롭박스 자동 인입 후보 #18954](https://github.com/hans1177/jaewoon-games/pull/18954)의 정확한 커밋 `6e658bfacdba0852ed5ad7d96f06fe4ab1db2680`에서 **Git 저장본 PNG와 소유자 출처 증빙 두 쌍만** 보존했다. 당시 PR의 다른 188개 경로와 자동 승인표는 가져오지 않는다. 이미 본판에 같은 이미지·같은 해시·같은 보류 파일은 확인되지 않았다. 최근 파일 후보 #19102는 별개의 파란 바닷가재다.

| 기존 도감 키 | 보관 파일·정확한 소스 | 확인 결과 |
|---|---|---|
| `CardArt/zoo_camel` 낙타 | [보류 PNG](../../assets/inbox-hold/CardArt/zoo_camel.png) · 1049×1500 RGBA · SHA-256 `66582a68883c7ac9c711c609c0625f892d92f0de3cc9e528caf52c113a98289d` | 단일 혹 낙타와 짐 안장이 보인다. 테두리에 적·황색 잔여가 보이며 유효 피사체의 오른쪽 여백이 5px뿐이다(알파 200 기준). 기존 Dropbox 인입 행의 원격 콘텐츠 해시는 Git에 저장된 이 PNG의 Dropbox 방식 해시와 다르다. 변환 원인은 단정하지 않는다. |
| `CardArt/zoo_sea_eagle` 흰꼬리수리 | [보류 PNG](../../assets/inbox-hold/CardArt/zoo_sea_eagle.png) · 1049×1499 RGBA · SHA-256 `1f8294b6023282f86801d0057a4b86ae833bfea76ed75c822b6baec48886b7fb` | 밝은 황갈색 머리·갈색 몸·흰 꼬리가 보인다. 날개 주변 적·황색 잔여와 우측 여백 7px(알파 200 기준)은 검수 대상이다. 기존 인입 행의 Dropbox 콘텐츠 해시도 저장 PNG로 재계산한 값과 일치했다. 현재 원격 파일을 읽거나 다시 인입하지 않았다. |

흰꼬리수리는 [RSPB의 흰꼬리수리](https://www.rspb.org.uk/birds-and-wildlife/white-tailed-eagle?i=1)를 기준으로 다시 본다. [미국흰머리수리](https://www.allaboutbirds.org/guide/bald_eagle/id)의 별도 등록 3D 자산 `Animals/discovery_bald_eagle`과 같은 자산이 아니며, 이를 도감 그림의 대체물로 지정하지 않는다. 기존 일러스트의 형태 검토를 최종 종 확인이나 화면 승인으로 처리하지 않았다.

현재 본판 `7d994142614938a38aa816e97f3ef54352c82cee`의 실제 `dropbox_inbox.check_image` 검사에서 형식·컬러·투명도 합격 및 바이트 보존 2/2. PNG와 sidecar의 Git 객체 해시 및 sidecar의 내부 SHA-256이 각각 일치한다. 기존 sidecar의 문구는 당시 자동 인입 기록이지 새 시각 승인·등록 허가가 아니다.

**보류만 한다.** 부족한 여백과 투명 경계는 검수된 별도 수정본으로 해결할 때에만 검토하고, 보존본을 덮어쓰지 않는다. 현행 동물 원화의 정확한 대상·해시·정상 시각 검수 절차를 통과하기 전에는 활성 `assets/cardart/`·`assets/inbox/`·승인표·등록표·런타임 바인딩의 어느 것도 변경하지 않는다. 이번 변경에서 Dropbox 쓰기·Roblox 등록·권한 변경·Studio·게시를 하지 않았다.

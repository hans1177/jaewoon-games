# 세비야 의상 52관절 몸체 맞춤 후보

이 파일은 제작용 GLB이며 등록 대기열, 실행 자산 목록, 게임 코드와 연결하지 않는다. 등록·권한 승인·실제 착용·보행·배포는 미확인이다.

- 원본: `national-v2/garments/spain.glb`, Git blob `a3625f92c7b013775358b6e37f23ee6165205bc7` (현재 게임 등록 ID 70900542964633의 제작 원본). 원본 파일, 등록 ID, 기존 머리와 신발은 변경하지 않았다.
- 피팅 기준: Studio에서 재소환한 `official_hip_to_be_square_hiptobesquare_211e9bb3`의 실제 상·하체 치수와 `AnimationConstraint`의 양쪽 접합점을 이용해 중립 좌표를 재구성했다. 팔은 어깨·팔꿈치·손목, 바지는 골반·무릎·발목에 맞춰 별도로 다시 재단했다. 기존 15개 메시와 재질 할당을 보존했다.
- 의상 범위의 관절 12개를 사용한다. 이는 플레이어의 52관절을 줄이는 변경이 아니다. 팔꿈치와 무릎 주위는 이웃 관절에 연속 가중치를 배분했다. 어깨 장식은 상완에, 손목 장식은 하완에 연결했다. 나머지 관절과 대상을 바꾸지 않았다.
- 가중치와 메시가 포함된 소스 후보일 뿐이다. Roblox용 내·외부 케이지 및 실제 `WrapLayer`는 아직 없으므로, Avatar Setup/Accessory Fitting Tool에서 이 몸체의 `WrapTarget`과 함께 재검수한다. 표준 케이지의 UV나 버텍스 순서를 임의로 바꾸지 않는다. 업로드 없이 Studio 미리보기에서 앞뒤·어깨·소매·무릎 및 재소환/보행을 본 뒤에만 등록과 실행 연결을 검토한다.

참고: [Roblox Layered accessories](https://create.roblox.com/docs/avatar/layered-accessories).

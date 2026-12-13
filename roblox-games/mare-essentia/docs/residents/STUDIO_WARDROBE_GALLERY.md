# 주민 직업별 복장 · Studio 갤러리

## 보는 법

기존 **Devloop Studio Capture**를 수동으로 열고, `game=mare-essentia`, `port_batch=0`, `script=roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-wardrobe-gallery.json`을 입력한다. 기존 Stable Studio `studio-script` 실행기와 같은 스크립트다. 다른 항구·주민 QA 경로 또는 갤러리 때문에 시작되는 자동 실행은 없다.

기본 입장은 런던 5단계, 1700년이다. 직접 Studio Play를 유지하면서 보려면 JSON의 두 번째 항목(`type: luau`)에 있는 `code`를 클라이언트에서 한 번 실행한다. 항구 ID 또는 `nagasaki@5@1700`처럼 `항구@발전도@연도`를 입력하고 **항구 열기**를 누른다. 시설은 게임과 같은 `Facilities.has`로 고르고, 실제 `PortScene.build`에서 나온 R15만 읽는다. 이 입력은 검수용 장면이며 실 플레이어가 해당 발전 상태나 고용을 가지고 있다는 뜻은 아니다. 확인을 끝내면 Studio Play를 종료한다.

1. 목록은 직접 역할 먼저, 일과 세부직업 다음이다. 직업 옆 숫자는 현재 항구에서 관찰된 맞춤형 수다. `미관찰`은 장소·시대·발전·스폰 조건이 충족되지 않았거나 소환 안 된 경우이며, 검수 통과가 아니다.
2. **전신 정면**을 누르면 현재 배치된 주민을 정면에서 따라간다. `〈` / `〉`로 같은 직업의 다른 맞춤형을 본다. 체형·성별·시대·지역·기후·실제 착용 메시가 다르면 분리되며, 이름 또는 색만 다른 복제는 새 맞춤형으로 세지 않는다.
3. **실제 작업 ↗**는 같은 직업·맞춤형의 실제 일과를 3/4 시점으로 본다. 할당된 작업 종류와 정해진 시간 안에 여러 팔/손 관절 변화가 들어와야 `work_frame`이다. 작업 중이 아니면 측면 근거만 남기고 `work_not_observed`로 표시한다. 예를 들어 직업 태그가 붙는 것만으로 모션 증거가 되지 않는다.
4. 메시가 늦게 장착되면 **새로 고침**한다. 갤러리 단계 로그의 `WARDROBE_EVIDENCE`는 자동 두 컷의 실제 상태(직업·프로필·발·장착 슬롯)를 기록한다. 클라이언트에서 `print(_G.MareWardrobeGallery.manifest())` 하면 현재 항구의 모든 관찰 맞춤형과 전체 미관찰 키를 내보낼 수 있다.

## 현재 소스 원장: 95행 (실제 Studio 촬영 완료 수 아님)

- 항구 코드에서 직접 배치하는 역할 39개. 이 수에는 랜드마크 안내, 지역 공사 역할, 왕실 경기병 등 연출 역할도 들어 있으며 경제 고용 직종 39개라는 뜻은 아니다.
- `ResidentLife.SUBJOBS`의 세부직업 56개는 9개 상위 직군의 복장을 공유한다. 상점 빵 굽는 사람(`merchant/baker`)과 공방 독립 제빵사(`baker`)처럼 이름이 비슷한 실제 경로도 별도다. 직업 표시명은 반드시 상위 직군에 한해 찾아 상대 직군으로 잘못 분류하지 않는다.
- 착장 가족은 아래의 소스 배정이다. 직업별 실제 복장은 지역·시대·직무 조건과 인입 상태에 따라 다르며, 같은 가족은 이름이 다르다고 고유복으로 세지 않는다. 스킨/신발/모자가 바뀌지 않는다면 다른 직업에도 같은 물리적 복장 서명이 남는다.

| 소스 착장 가족 | 직접 역할 |
|---|---|
| 장인복 | `baker`, `carpenter`, `construction_carpenter`, `construction_foreman`, `craftsman`, `industry_artisan`, `shipwright`, `smith`, `tailor` |
| 관리복 | `banker`, `clerk`, `merchant`, `official`, `royal_administrator`, `royal_archivist`, `royal_court_officer`, `royal_messenger`, `royal_scholar`, `royal_scribe`, `royal_servant`, `teacher` |
| 공유 성직복 / 동아시아 관리복 분기 | `clergy` |
| 노동복 | `construction_mason`, `construction_porter`, `construction_worker`, `docker`, `farmer`, `herder`, `laborer`, `royal_gardener`, `royal_stablehand` |
| 선원복 | `fisher`, `sailor` |
| 경비복 | `guard`, `royal_ceremonial_guard`, `royal_gate_guard`, `royal_guard` |
| 일반 시민 기본복 | `landmark` |
| 동료 베이스 | `royal_light_cavalry` |

| 세부직업 상위 직군 | 행 |
|---|---:|
| 상인 (`merchant`) | 8 |
| 장인 (`craftsman`) | 10 |
| 농부 (`farmer`) | 6 |
| 어부 (`fisher`) | 4 |
| 선원 (`sailor`) | 6 |
| 노동자 (`laborer`) | 6 |
| 경비병 (`guard`) | 4 |
| 관리 (`official`) | 5 |
| 성직자 (`clergy`) | 7 |

## 합격으로 집계하지 않는 것

- **맨발 미구현**: [직업 지시서](jobs.md)에서 일부 선원의 맨발을, [주민 지시서](README.md)에서 일부 노동자·빈민의 맨발을 요구한다. 현재 `Pose.createR15`의 기본 발은 가죽 계열이며, 신발이 안 붙은 발은 맨발 승인이 아니다. 실제 양쪽 메시, 한쪽 누락, 표시 속성과 실물 불일치, 가죽 기본발, 근거 부족을 따로 기록한다.
- **관통/부착 세부**: 전신 촬영 구도는 몸·양손·양발·실제 머리쓰개 투영과 항구 가림을 확인한다. 이것은 몸-옷 메시의 실제 교차나 패턴 품질 판정이 아니다. 3/4 작업 화면에서 소매-팔꿈치, 허리·치마-무릎, 정강이-신발, 머리·모자-얼굴 관통을 눈으로 확인한다. 승인된 원본이 늦거나 양쪽 발이 다르면 빈칸을 남긴다.
- **실제 직업과 지역 상태**: 이 갤러리는 현재 소환된 사람을 직접 본다. 소스 목록 95행을 보인다고 95행 또는 항구 전체의 수십 가지 착장이 찍혔다는 뜻이 아니다. 아직 도달하지 못한 작업/시설/지역은 실 촬영 전 미확인이다. 전 항구 건축·주민 전수 검사는 별도 시나리오를 사용한다.

근거: `src/ReplicatedStorage/Shared/PortScene.luau` 배치/직무, `ResidentLife.luau` 세부직업과 실제 일과, `Pose.luau` 승인 메시 착장. [카메라 투영](https://create.roblox.com/docs/reference/engine/classes/Camera#WorldToViewportPoint), [Studio 렌더 작성](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToRenderStep) 및 [관절 변형](https://create.roblox.com/docs/reference/engine/classes/AnimationConstraint#Transform)은 기존 Roblox API만 사용한다.

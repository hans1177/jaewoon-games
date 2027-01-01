# 유럽·지중해 실제 Studio 촬영

기존 `mare-europe.json`(항구 6곳, 거리/상공)이나 전체 QA 및 스냅샷 수를 바꾸지 않는다. 이 프로필의 기준은 `Regions.of(port).id == "europe"`이다. `europe-video-plan.json`은 소스 고정본에 그 기준을 적용한 74항구, 22개 묶음이다. 대륙 지리학의 유럽으로 오인하지 않도록 마지막 동지중해 및 북아프리카 묶음을 별도 표기한다.

## 첫 묶음: 런던과 플리머스, 같은 영상

`studio-scripts/mare-europe-video-britain-first.json` 하나가 두 항구의 발전 단계 1~6을 차례로 직접 로드한다. 항구·직업마다 Studio를 다시 실행하지 않는다. 기존 메인 브랜치의 `Devloop Studio Capture` 수동 `script` 입력에 전체 경로를 전달하고 `port_batch=0`, `video_only=false`, `candidate_ref`는 비워 둔다. `video_only=true`는 새 프로필의 카메라 명령을 실행하지 않는다. 기존 연속 MP4 증거와 12개 전경 스틸만 사용한다.

- **복장:** 1단계의 현재 실제 주민을 전부 같은 공터에 먼저 세우고 세 명씩 전신 정면과 사선을 따라간다. 2~6단계에서 실제 발생한 추가 변형도 같은 방식으로 기록한다. 크기/장비를 다시 입히지 않고 원래 모델을 복제하며, 복제한 관절은 원본 모델에서 관찰된 자세만 따라간다. `CLOTHES`가 직업·보조직업·성별·프로필·장착원본 키·알려진 Roblox ID·실제 관측 수를 남긴다. `RECURRENT_OUTFIT`는 다음 단계에 다시 나온 조합의 기록이다. 베이크된 옷은 신체의 옷/재질/색·worn Mesh ID를 함께 구분한다. 확률/다른 계절과 밤에만 나오는 미소환 조합을 촬영했다고 표시하지 않는다. 실제 장착이 비어 있거나 소스 상태가 누락인 경우 표기하되 새 옷·새 대체품을 만들지 않는다. 
- **건축:** 같은 녹화에서 실제 열려 있는 교역소·주점·도서관·항만청·은행·길드·서재·전투·외교·조선소·왕궁의 자리와 실물 장면을 읽는다. 정면(입구), 옆면/상향 사선(창호·지붕·재질)을 순서대로 보여준다. 실제 경제·건설 필지와 표식이 있는 랜드마크도 이어진다. 주택은 실제 물리 배치에서 확인된 원본/외형 이름 단위로 대표를 찍고 반복 수를 남긴다. 좌표/직접 인스턴스 증거가 없으면 빈 건물 대신 다른 건물을 찍지 않는다. 로블록스 등록 원본을 실제 건물로 착각하지 않도록 `EXACT_PORT_ORIGINAL`·`REGISTERED_BUT_NOT_PLACED`·`DEDICATED_ORIGINAL_UNREGISTERED` 등을 구분한다. 내부와 실제 입장 동작은 의도적으로 제외된다.
- **결과:** 파일을 생성한 것·스크립트 입력을 넣은 것·실제 화면/영상이 도착한 것은 별개다. 개별 소환/외관 누락은 표시하고 다음 대상을 계속 촬영한다. 계획의 회차당 최대 180명/168외관을 넘기는 미촬영 항목은 별도 오류로 남아 전체 통과로 보고하지 않는다. Startup/Studio transport/camera failure를 성공으로 바꾸지 않는다.

다음 묶음은 기존 Studio 실행기를 그대로 쓰는 JSON으로 내보낸다.

```sh
node roblox-games/mare-essentia/tools/devloop/generate_europe_video.cjs france_atlantic roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-europe-video-france-atlantic.json
```

나머지 묶음을 모두 동시에 Windows 러너에 넣지 않는다. 첫 영상 및 길이에서 근접 프레임을 확인한 뒤 다음 묶음을 고르고, 기존 워크플로의 50분 한계가 맞지 않는 큰 묶음만 항구 사이에서 나눈다. 직업·복장별 단일 촬영 분할은 하지 않는다.

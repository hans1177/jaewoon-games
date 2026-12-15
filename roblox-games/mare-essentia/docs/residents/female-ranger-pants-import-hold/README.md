# 여성 레인저 바지 · 네 가중 뼈 원본 후보 (보류)

이 폴더는 원본 진단 및 수입 후보만 보관합니다. `assets` 입고 경로, 기존 Roblox ID, 사용권, 게임, 검사 또는 공개 상태를 바꾸지 않습니다. 후보에는 Roblox ID가 없으며 현행 플레이스용이 아닙니다.

- Studio [49095340736 상세 보고서](https://github.com/hans1177/jaewoon-games/blob/cc343f9234adad03686861f47bc4a8febf51f14a/runs/49095340736/report.json) 및 [49096805161 상세 보고서](https://github.com/hans1177/jaewoon-games/blob/76bf99791422afdbaf14c6d82733c7030e8249b2/runs/49096805161/report.json)의 209단계에서 등록 실물 `108485734659615`는 `root → pelvis → thigh_l/thigh_r` 네 Bone만 보고했습니다. 양쪽 `calf`가 없고, [49220586964 실제 실행](https://github.com/hans1177/jaewoon-games/actions/runs/49220586964/job/151421101989)의 Nordic/Colonial 여성 두 경우 모두 첫 미연결 `LeftUpperLeg`에서 중단됐습니다. R15 무릎을 임의로 만들거나 착용 성공으로 기록하지 않습니다.
- 원본 GLB에는 양쪽 실제 calf 가중치가 있습니다(왼쪽 194, 오른쪽 177). 원본 685정점 중 정확히 6개에는 다섯 뼈의 가중치가 있습니다. 이는 [Roblox 공식 모델링 규격](https://create.roblox.com/docs/art/modeling/specifications#rigging-and-skinning)의 정점당 최대 네 뼈를 초과하지만, 기존 실물 수입에서 calf가 빠진 세부 원인이 이것 하나라고 확정할 수는 없습니다.
- 이 후보는 그 6정점에서 가장 낮은 실제 thigh 영향만 버리고(최대 4/255) 기존 네 가중치의 합을 255로 정규화합니다. 왼쪽과 오른쪽 calf의 정점 수는 각각 194와 177로 유지됩니다. 1,204삼각형·685정점의 위치/인덱스, UV, 노멀, 색, 재질, 65개 기존 스켈레톤 노드·역바인드가 변하지 않습니다. 바뀐 이진 가중치 바이트 11개와 정점 번호는 `source-proof.json`에 있습니다.
- 나중에 허용된 Studio 내부에서 기존 원본과 후보를 비교할 때 양측 실제 thigh → calf, 양쪽 R15 무릎/발목, 서기/걷기·무릎 굽히기의 실제 옷 움직임을 확인해야 합니다. 오래된 실물 대체 및 등록·출시를 승인하는 문서는 아닙니다.

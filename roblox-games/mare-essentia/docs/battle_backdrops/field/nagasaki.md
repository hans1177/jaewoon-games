# 나가사키 (`nagasaki`) — 지상전·탐험 배경

- 문화권 일본 · 기후 temperate_south · 지역 `far_east` · 근처 해역 `east_china`
- 식생: olive, cypress, umbrella pine, maquis shrubs · 땅: ochre earth, limestone · 분위기: 강한 햇빛·건조 · 파티클: 먼지·꽃가루·매미 소리
- 적 복장: wokou-style pirates / bandits with straw hats, spears and swords
- 원경: 일본 양식 마을/항구 실루엣(나가사키), 상징물 `docs/ports/nagasaki.md` 참고

## 탐험 지점별 배경

| 지점 | 지형 | 근경 | 중경 | 원경 |
|---|---|---|---|---|
| 데지마 (`nagasaki_dejima`) | plains — open grassland | standing stones, 풀·돌(ochre earth, limestone) | standing stones, hedgerows, lone trees, sheep, farm walls (olive, cypress, umbrella pine, maquis shrubs) | 나가사키 실루엣·산/해안 |
| 쿠로시오 항로 (`nagasaki_kuroshio`) | 해안 육상 관찰 원경(연출용) | 낮은 해변 받침, 작은 바위와 황토길 두 구간 | 소나무 실루엣, 대나무 무리, 낮은 덤불 | 높이가 다른 절벽과 비대칭 곶 윤곽 |
| 은광 산지 (`silver_mine`) | mountain — mountain and volcano | steep rocks, 풀·돌(ochre earth, limestone) | steep rocks, snow line or lava rock, mountain path, cairns (olive, cypress, umbrella pine, maquis shrubs) | 나가사키 실루엣·산/해안 |
| 나가사키 일대 조사 17 (`survey_16`) | plains — open grassland | standing stones, 풀·돌(ochre earth, limestone) | standing stones, hedgerows, lone trees, sheep, farm walls (olive, cypress, umbrella pine, maquis shrubs) | 나가사키 실루엣·산/해안 |
| 나가사키 무기고 (`nagasaki_armory`) | plains — open grassland | standing stones, 풀·돌(ochre earth, limestone) | standing stones, hedgerows, lone trees, sheep, farm walls (olive, cypress, umbrella pine, maquis shrubs) | 나가사키 실루엣·산/해안 |

## 쿠로시오 원본 확인

- 나가사키의 레벨 3 탐험 지점 `nagasaki_kuroshio`가 요청하는 배경 키는 `Terrain/field_nagasaki_kuroshio`다. 이 행에는 다른 평야 예시의 선돌·생울타리·양·농장 외형을 재사용하지 않는다. 해류를 바라보는 육상 장식 원경이며, 항해 수면·플레이어 통행 바닥·충돌이나 실제 지형 측량을 대체하지 않는다.
- [기존 보류 원본](../../../assets/inbox-hold/Terrain/field_nagasaki_kuroshio.glb) · [출처표](../../../assets/inbox-hold/Terrain/field_nagasaki_kuroshio.glb.license.json) · [수정·로컬 검수 #19361](https://github.com/hans1177/jaewoon-games/pull/19361). SHA-256 `6fdbae3740d85116702aee287c794b3645a7961d07ab35c1bddcfa2f04a08e12`의 100,168바이트 GLB와 해당 CC0 출처표가 [Dropbox 인입 장부 #19448](https://github.com/hans1177/jaewoon-games/pull/19448)의 둘과 일치한다. 이전의 다중 부모 파일이나 별도 재제작본으로 바꾸지 않는다.
- 같은 GLB를 Blender 4.3.2에서 재수입·정면/사선 검토했다. 2,422삼각면과 단일 장면 계층, 황토길 접지 표본 452/452 및 식생 밑동 7/7을 확인했다. 이는 로컬 제작 원본의 검수다. Dropbox 기록은 `MODEL_TRUSTED_REVIEW_REQUIRED`이고 원본은 `HOLD_SOURCE_REVIEW`다. Roblox 번호·사용권·게임 장면 반영·Studio는 이 증빙으로 인정하지 않는다.

## 공통 지시

- 나무·덤불: 단색 금지, 잎·줄기·그늘 색 구분 + 기후 색.
- 지형 높낮이: 전투 원 바깥에 언덕·절벽으로 테두리(평평한 바닥만 금지).
- 빛: 측광 그림자, 원경만 안개. 날씨 파티클 모바일 절반.

# Mare Essentia V5 함대 외형·개조 빌드

- 함종 36개. 기존 고유 선체와 돛 형상을 바탕으로 정밀 외판, 갑판, 로프와 조타부를 재가공한다.
- 기본, 목재 보강, 구리 피복, 철판 장갑이 각각 별도 메시다. 좁은 노선·갈대선·아웃리거는 원형을 유지하고 별도 결구 부품으로 강화한다.
- 게임용 포 형상은 기존 슬롯이 있는 23척만 바꾼다. 원본에 슬롯이 없는 13척에는 새 포를 임의로 붙이지 않는다. 현 단계에서는 기존 능력치/선박 저장값을 바꾸지 않는다.
- PC/모바일 형상 포함 1,440개 조합 파일의 해시·삼각형 수는 fleet-refit-source-manifest.json 참조. 같은 외형을 유지하는 조합은 별도 신규 Roblox 모델로 중복 등록할 필요가 없다.
- Blender 비교 이미지는 기존 원본과 직접 가공한 2단계 개조 GLB의 형상과 색상 비교다. Studio 사진도 PBR 최종검수도 아니다.
- 재생성: Python 3, numpy 2.3.5, trimesh 4.11.1, Pillow 12.3.0, scipy 1.16.3. 저장소에서 python tools/mare-ship-fleet-build.py --output /tmp/mare-fleet --jobs 4. 소량 재현은 --ship geobukseon 등으로 범위를 좁힌다.
- V5 36척의 2단계 개조 원본 GLB 72개(PC 36, 모바일 36)는 입고 후보 폴더에 있다. 초기 세 척은 `refits/<함종>/`, 나머지는 `refits/models/`와 `refits/models_mobile/`을 참조한다. 등록·권한·Studio 실행이 확인되기 전에는 AssetIds에 임의 번호를 만들지 않는다.
- 항구·해전·조선소 카드의 기존 실물 선택기에 모바일 exact refit을 연결했다. 등록 모델 이름은 <ship>-refit-<cannon>-p<level> 또는 경량판 접미사 -mobile이다. 없는 조합은 기존 선박으로 돌아간다.
- 36척은 V5 제작 대상 범위다. 별도 레거시·증기선은 이 신규 GLB 목록에 포함되지 않는다.

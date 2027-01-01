# 해골검병 — 비활성 제작 검토 기록 (2027-01-01)

**HOLD / 오너 외형 불합격. 게임 자산으로 등록 금지.** 이 폴더는 기존 art/.gdignore 아래에 있는 작업 보존본이다. res://assets/characters/bones.glb가 아니며 실제 전장에 연결되지 않는다. main·게임 로직·등록기·빌드·APK를 변경하지 않는다.

- 실제 확인된 경량 후보 하나: bones_stocky_mobile_validated.glb (14,463 삼각형, 19골격, 5모션, 2,636,876바이트). Godot 4.3 실제 격리 로더 확인, 시각 품질·다중 유닛 성능 불합격/미확인.
- 최신 소스 조각 방식과 실제 렌더: make_bones_sculpt.py, sculpt/, bones_sculpt_preview.png. 최신 78,230 삼각형 GLB는 중복 저장하지 않는다. 실제 외형은 여전히 오너 목표 미달.
- 정확한 원본·CC0 출처·SHA·검증 범위: receipt.json. 상용 승인·실제 게임 연결·부활 모션·성능 증명 없음.

## 로컬 재현 (수동 선택 실행, 기존 자동 제작/등록 경로를 변경하지 않음)

별도 비어 있는 개발 폴더에서 이 검토 소스만 복사한다. 기존 art/characters/bones.png의 정확한 원본을 작업 폴더 bones.png로 복사하고 SHA-256을 receipt.json과 비교한다. 공식 Blender Human Base Meshes v1.4.1의 CC0 배포본(Blender 공식 demo files의 라이선스 표기)을 receipt.json의 공식 URL에서 별도로 확보하고, 아카이브 50,643,039 바이트 및 SHA와 공식 .blend 멤버 SHA를 비교한 뒤 source_profile/human_base_meshes_bundle.blend로 둔다. 최신 온라인 개별 5.2 파일을 사용하지 않는다. 원본 번들은 용량 때문에 이 저장소에 복제하지 않는다.

Python NumPy/SciPy/Pillow, Blender 4.3.2에서 이전 실제 작업 순서를 수동으로: source_profile/extract_anatomy.py를 공식 .blend에서 실행하여 실제 해부학 컬렉션 원본 메시를 추출한다. prepare_projected_materials.py로 stocky 후보의 atlas를 원화에서 만들고, 보존된 blade.png를 사용한다. Blender 백그라운드에서 make_bones_stocky.py와 make_bones_stocky_mobile.py를 실행한 후 source_profile/repair_exact_degenerate.py로 실제 단일 퇴화 인덱스 삼각형만 제거한다. 별도 최신 조각 후보는 Python sculpt/derive_source_features.py 다음 Blender make_bones_sculpt.py이다. 다른 게임 모델·무단 외부 자산을 사용하지 않는다. 환경 차이에 따른 재현 해시 차이는 별도 기록해야 하며 최종 품질을 보증하지 않는다.

이 자료는 실패한 검토 후보의 재현 보존에 한하며 신규 CI, 검증 관문, 자동 재실행 조건 또는 신규 등록 권한이 아니다.

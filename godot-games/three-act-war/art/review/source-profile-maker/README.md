# 삼막전쟁 원화 프로파일 제작기 (검토 전용)

바다의 장부의 원화 측정→메시→재질→스킨→LOD 방법을 독립 적용한다.
이 도구는 새 모델 등록기나 중앙 검사/배포 워크플로가 아니다. 기존 게임과 art/characters 원화는 변경하지 않는다.
현재 지원하는 어댑터는 삼면도의 직접 측정된 닫힌 볼륨 단일 부품, `helmet_profile_assembly` 곡면 조립품, `layered_armor_profile` 이중 곡면 갑옷 판, [명시적 방패병 V10 전신 원화 프로파일](SHIELD_FULL_PROFILE.md)이다. 미지원 부품/전신 가족은 도형 대체 없이 오류로 남긴다.
`bones_crown.profile.json`는 기존 2027-01-01 실제 원화 왕관 프로파일에 있는 마스크 좌표를 그대로 분리한 것.
이 왕관 프로파일은 해골 전신·다른 유닛, 임의 장비, 전체 모션/리깅, 생산 승인 등을 지원하지 않는다. 방패병 전신은 별도 고정 원화 프로파일만 검토 제작 가능하다.

## 실행
Python 3.12, NumPy, Pillow, SciPy. 이 검토 전용 디렉터리에서:

```sh
python source_profile_maker.py --source ../../characters/bones.png --profile bones_crown.profile.json --out /tmp/triwar-bones-crown-review
```

(경로를 사용할 환경에 맞게 변경한다. 원본과 프로파일의 SHA/크기는 일치해야 한다.)
하나의 명시적 형상 프로파일에서 PC와 모바일을 각각 생성하고 실제 source UV RGB를 PNG로 투영한다.
기하(전면/측면/후면 절단 윤곽과 PCHIP), 재질(base color / 금속·거칠기는 수동 추정값), 스킨(head 단일 rigid joint)·GLB 내보내기를 분리한다.
기하 및 재질 어댑터는 분리되어 있고 아래 MIT xatlas/meshoptimizer 연동은 실제 실행되었다. 왕관 단일 부품 자체는 전신 해부학/관절이 아니다. 별도 고정 방패병 전신 프로파일은 아래 독립 경로를 사용한다.
같은 원본·프로파일·코드·스테이지 입력·결과 SHA가 일치할 때만 해당 게이트 없는 제조 단계를 skip한다.
원본 픽셀과 일치하는 외곽 IoU는 기술적인 지표일 뿐 3D 실루엣/재질/예술 품질을 의미하지 않는다.

## 실제 실행 결과 (2027-01-01)
- 1회차: 6/6 단계 BUILT.
- 2회차: 6/6 CACHE_HIT; manifest 포함 생성물 7개 SHA-256 모두 일치. `manifest.json`은 정확한 출력 해시 증거.
- Godot 4.3.stable.official.77dcf97d8의 실제 GLTFDocument.append_from_file/generate_scene 실행.
  두 LOD 모두 1 mesh / 1 Skeleton3D / 1 head joint / 1 skin / 실제 albedo texture.
- PC 1,536 tris, 모바일 640 tris(-58.3%); 관측된 전면/측면/후면 IoU는 각각
  PC 0.9855495 / 0.9863525 / 0.9532823, 모바일 0.9826413 / 0.9825729 / 0.9519205.
- 실제 캐릭터 전신, 애니메이션, 숨은 면, 화면/품질, 기기 성능 및 출시 미확인. **VISUAL_HOLD / game_registration=false**.
- 이전 사용자 거절된 결과는 승인되지 않았다. 파일 생성/임포트는 상용품질 확정이 아니다.

검토용 산출 파일은 호출자의 output 폴더에만 만들어지며 게임과 빌드에 노출하지 않는다.
원본, 제조 파일/프로파일, 출력 해시를 재현성의 근거로 사용한다. 추가 필수 검사나 새 CI/승인 관문은 없음.

## 2차 고도화: 실제 MIT 소스 연동 (2027-01-01)

공식 [xatlas](https://github.com/jpcy/xatlas/tree/f700c7790aaa030e794b52ba7791a05c085faf0c) f700c779… 및 [meshoptimizer v1.3](https://github.com/zeux/meshoptimizer/tree/9e1f07b159d3cb777f1c67ed31fc11fd117986f4) 9e1f07b…의 실제 C++ 원본과 각각 MIT 라이선스 파일을 동일 브랜치에 그대로 보존했다. 독립 검토 커밋 c146dd2e3bccc8c0fcacafcebc571ed345b14b80 및 8069aa73a16fc957f7bd6dcc3537f5f40b3cb662 파일의 Git blob 그대로 추가; 제작기에 임의 대용품을 넣지 않는다. 게임 실행 코드에서는 호출하지 않는다.

저장소 루트에서 로컬 CPU 빌드 및 **선택** 실행:

```sh
X=tools/review/three-act-war/xatlas-stage
M=godot-games/three-act-war/tools/meshoptimizer_review
P=godot-games/three-act-war/art/review/source-profile-maker
c++ -std=c++17 -O2 -pthread -I"$X/vendor/xatlas" "$X/xatlas_stage.cpp" "$X/vendor/xatlas/xatlas.cpp" -o /tmp/xatlas_stage
python "$M/build_meshoptimizer.py" --output /tmp/libmeshoptimizer_v1_3_verified.so
python "$P/source_profile_maker.py" --source godot-games/three-act-war/art/characters/bones.png \
  --profile "$P/bones_crown.profile.json" --out /tmp/triwar-combined-review \
  --xatlas-bin /tmp/xatlas_stage --meshopt-script "$M/optimize_skinned_glb.py" \
  --meshopt-library /tmp/libmeshoptimizer_v1_3_verified.so
```

기존 독립 검증된 Debian c++ 14.2 xatlas 실행 파일 SHA는 그대로 허용한다. 다른 컴파일 환경에서는 아래의 고정 원본/래퍼 해시 검증 빌더와 실제 로컬 빌드 receipt를 사용한다. 임의 다른 바이너리를 승인하지 않는다.
meshoptimizer는 실제 upstream_pin 및 빌드 receipt와 실행 바이너리의 해시를 확인한다.
xatlas가 요청됐는데 실패하면 다음 최적화 단계도 HOLD; 기존 결과를 실패한 새로운 결과처럼 사용하지 않는다.
두 도구의 사용은 선택 사항이며 신규 승인 관문이 아니다.

합친 명령을 2번 실제 실행했다.
- 1회차 14/14 BUILT, 2회차 14/14 CACHE_HIT, 21개 결과 파일 SHA256 동일. 정확한 출력 해시: `combined-manifest.json`.
- PC/mobile xatlas 6/5 charts, 972×1004/1064×916, 교차 chart 충돌·strict overlap·UV 퇴화 0.
- 실제 보이는 원화에서 지원된 texels PC 89.3%, 모바일 95.5%; 나머지는 동일 원화 마스크의 중간색, 가려진 원화 디테일 복원 주장 아님.
- xref 원본 삼각형 순서/위치/법선 보존, 단일 rigid head skin 유지. 실제 xatlas 출력 및 실제 meshoptimizer 출력 4종이 Godot 4.3에서 import/generate_scene 성공 (각각 mesh1, skin1, skeleton1, head joint1, 실제 albedo texture).
- UV atlas 적용 후 최적화 PC 444,972→434,364B, 모바일 394,824→390,040B, 삼각형 1536/640 유지. 정확한 전체 속성/스킨/텍스처 보존. 본 계산은 소프트웨어 LRU proxy이며 FPS/실기기 측정 아님.
- xatlas atlas가 기존 ring-UV atlas보다 크므로 모바일 텍스처 메모리 목표 최적화는 아직 미완료. 선택 도구 결과는 `game_registration=false`, `visual_approval=false` 유지.
- 독립 upstream 검토 예시는 실제 helmet static UV와 shield 17-bone 5 clip 모델의 실제 보존 검증이지만, 이 maker의 crown은 전신 캐릭터가 아니다. 상용 외형 및 motion 승인 아님.

원본 리뷰 산출물, 이전 승인/보류 상태, 게임, 워크플로, 배포, APK 모두 변경 없음. 바이너리/결과 GLB를 이 저장소에 중복 저장하지 않았다.

## 3차 고도화: 동시 제작 안전성 및 이동 가능한 xatlas 빌드

각 결과 폴더는 한 `asset_id + component + source_sha256`에 영구 귀속된다.
같은 원화에서 다른 부품을 동시에 만들 경우 **각 부품별 별도 출력 폴더**를 준다.
같은 부품의 프로파일 개정은 허용하되 동일 결과 캐시로 가장하지 않는다.
한 폴더에 두 작업을 동시에 실행하면 Linux CPU 로컬 파일 잠금으로 하나만 쓰고 나머지는 BUSY_OUTPUT (exit 75)을 돌려준다. 전역 직렬화 없음; 서로 다른 폴더 작업은 독립 병렬 처리 가능.
원본 또는 다른 부품의 출력은 덮어쓰지 않는다. 기존 정확한 manifest를 가진 예전 작업 폴더는 동일 identity일 때만 binding.json을 만든다.
출력 stage 파일 해시 및 identity가 모두 맞는 경우에만 skip, JSON manifest는 fsync 후 동일 파일시스템에서 atomic rename한다. 재시작 후 불완전 파일은 cache hit가 아니다. 기존 GPU/게임 등록 정책에는 영향 없음.

다른 컴파일 경로의 xatlas 선택 실행:
```sh
X=tools/review/three-act-war/xatlas-stage
M=godot-games/three-act-war/tools/meshoptimizer_review
P=godot-games/three-act-war/art/review/source-profile-maker
python "$P/verified_xatlas_build.py" --source-root "$X" --output /tmp/xatlas_verified_stage
python "$M/build_meshoptimizer.py" --output /tmp/libmeshoptimizer_v1_3_verified.so
python "$P/source_profile_maker.py" --source godot-games/three-act-war/art/characters/bones.png \
 --profile "$P/bones_crown.profile.json" --out /tmp/triwar-bones-crown-parallel-review \
 --xatlas-bin /tmp/xatlas_verified_stage --xatlas-source-root "$X" \
 --xatlas-build-receipt /tmp/xatlas_verified_stage.build.json \
 --meshopt-script "$M/optimize_skinned_glb.py" --meshopt-library /tmp/libmeshoptimizer_v1_3_verified.so
```

빌더의 5개 원본/래퍼 SHA256, 라이선스, 실제 바이너리 SHA, 빌더 자체 SHA 및 실행 컴파일러 기록을 다시 확인한다. 이 receipt는 로컬 빌드 증거이지 외부 서명 증명이나 제품 품질 승인이 아니다.
기존 정확 실행 바이너리 SHA d1fdcd4a… 대신 동일 고정 소스로 실제 별도 빌드한 바이너리 SHA 6d11e0cc…를 검증하고 전체 생산 명령을 실행했다.

### 실제 실행 결과 (2027-01-01)

- 같은 새 폴더 동시 CLI 2개: 종료코드 [0,75], 승자 14 BUILT, 나머지 BUSY_OUTPUT.
- 같은 profile 재실행 14 CACHE_HIT, binding.json 포함 22개 결과 파일 SHA 동일.
- 동일 원화 SHA + 다른 부품 identity: exit 2 OUTPUT_IDENTITY_CONFLICT, 모든 결과 파일의 SHA 그대로.
- 의도적으로 잘린 pc.geometry.json 복구: 정확히 해당 1단계 BUILT, 나머지 13 CACHE_HIT, 전체 출력 22개 파일의 SHA 원래대로. 같은 컴포넌트의 변경된 프로파일 개정은 별도 실제 실행으로 성공 확인.
- 실제 새 portable xatlas 빌드와 기존 pinned meshopt 조합의 PC/mobile xatlas/optimized GLB 4종 Godot4.3 실제 import 성공, 기존 triangle/skin/albedo 증거 동일.
- `parallel-manifest.json`과 `evidence/parallel-safety-receipt.json`, build receipt가 최신 실제 코드 증거. 이전 `manifest.json`, `combined-manifest.json`은 해당 과거 커밋의 실행 기록.
- 전신 품질, 애니메이션, 등록 및 APK 모두 HOLD. 새 필수 테스트/CI/중앙정책/스케줄러 없음.

## 4차 고도화: 원화 삼면도 기준 독립 곡면 갑옷 부품 제작기

`helmet_profile_assembly`는 상단 왕관만이 아니라 실제 해골검병 원화의 **6개 곡면 판**(dome/rear neck skirt/left cheek/right cheek/front visor/sagittal crest)을 명시적 source profile에서 로프트한다.
기존 marching-tetra visual hull의 블록/줄무늬 문제를 반복하지 않고 PCHIP 단면, 각도별 굽은 림, 닫힌 겉·속면 및 두께, 측면 곡선과 숨은 crest 접합을 사용한다.
원화에 보이는 정면/측면/후면 마스크·외곽 치수의 근거와 관측되지 않은 안쪽 두께/접합의 근사값을 구분한다.
서로 다른 물체를 임의 primitive로 바꾸지 않는다. 원화 SHA가 맞지 않거나 지원되지 않는 프로파일은 거부한다.
원화에서 실제 숨은 면을 복원했다고 주장하지 않는다. 헬멧은 완성 캐릭터가 아니며 VISUAL_HOLD.

현재 메이커에서 위 검증된 xatlas/meshopt 빌드를 사용하여 `--profile "$P/bones_helmet.profile.json"`으로 지정하고 **다른 identity 출력 폴더**, 예: `--out /tmp/triwar-bones-helmet-review`를 준다. 기존 crown 결과를 덮어쓰지 않는다.
실제 모듈러 부품에는 기존 단면 ring UV 대체품이 없으므로 명시적인 검증된 xatlas가 필요한 제작 어댑터이다. 이는 새 CI/승인 관문이 아닌 제작기 기능.
실제 GLB를 동일한 기존 헬멧 카메라/조명으로 렌더하고 싶으면:
```sh
blender -b -P "$P/render_assembly.py" -- /tmp/triwar-bones-helmet-review/pc.meshopt.glb /tmp/triwar-bones-helmet-review/render
```

### 실제 제작·렌더 결과 (2027-01-01)
- PC 6 parts 11,308 tris, mobile 6 parts 5,612 tris. 각 부품 boundary/nonmanifold/degenerate triangles 0 (조립품 전신 관절/겹침 판정 아님).
- source silhouette raw PC front/side/rear .52953/.81368/.90805; 원본의 skull occlusion 영역을 제외한 관찰 영역 PC front .85833. 두 수치를 모두 남긴다. Standalone 헬멧 뒤판이 전면 개구부 너머로 보이므로 raw metric 낮음.
- 실제 xatlas source baseColor projection; 숨은 안쪽 면은 원화 underside 중간색, source support에서 제외. PC/mobile source-supported texels 약57.3%, strict overlap/cross chart conflicts/UV degenerate 0.
- 실제 같은 CLI 10 BUILT→10 CACHE_HIT, 18개 결과 SHA256 동일. Godot4.3 native xatlas/meshopt 4종 모두 1 mesh, 1 skeleton, 1 rigid head joint, skin, texture 및 11308/5612 triangles 실제 import.
- 실제 기존 crown 경로를 한번 교체 코드로 실행; 기존 6개 GLB(PC/mobile 기본·xatlas·meshopt) 전부 바이트 완전 동일.
- 같은 카메라 실제 최적화 GLB Blender render를 직접 확인: 기존 블록형/줄무늬 hull과 달리 둥근 매끄러운 dome, 볼·목 보호판과 crest·visor를 별도 입체로 만들었다. 숨은 crest 하단 seating, 내부 색 허위 투영 제거. 그러나 측면 목 부분 원화 색 누출·픽셀 경계 거침이 남아 **상용 품질 HOLD**. 실제 렌더 및 모델 SHA: `evidence/helmet-visual-receipt.json`. `helmet-manifest.json`에 제작 증거. 이전 GLB와 PNG는 중복 저장하지 않고 정확히 재현 가능.
- 원래 게임 자산, 게임 연결/서버/배포 상태 전혀 변경하지 않았다.

## 5차 통합: 어댑터 경로 유지

동일 CLI의 원화 해시·출력 폴더별 귀속/잠금 및 stage 캐시를 유지하며 왕관·헬멧·방패병 전신 세 경로를 구분한다. 전신 방패는 자체 정확 UV 경로를 사용하므로 generic xatlas를 적용하지 않는다. 각 증거는 이전 개별 어댑터 커밋의 실제 실행 기록이며 통합 이후 전신 및 게임 품질 승인을 의미하지 않는다. 통합으로 dispatcher SHA가 바뀐 경우 단일 부품 stage는 이전 캐시를 그대로 사용하지 않는다. 방패병의 고정 reference stage는 출력 파일 SHA가 전부 일치할 때만 재사용된다.

## 6차 고도화: 실제 원화 기준 재사용 가능한 이중 곡면 갑옷 판

`layered_armor_profile` 제작 어댑터는 좌우 (원화 정면 x 방향) 단면 앵커에서 전면/후면 가장자리 높이와 폭, 곡률 및 두께를 각각 PCHIP 보간한다. 얇은 금속 판 표면을 먼저 추정, 실제 굽은 외면과 안쪽 면·둘레를 연결하여 개별 폐곡면 판을 만든다. 구체/상자 대체 형태나 반복 voxel remesh가 아니다. 독립 plate 두께/숨은 영역 및 몸체 착용점은 원화 비가시 추정으로 남긴다.

실제 해골검병 원화의 정면 화면 오른쪽 / 후면 화면 왼쪽 **단일 어깨**에서 상부 pauldron과 하부 lame을 분리한 `bones_pauldron.profile.json`을 제공한다. 단일 측면도와 숨겨진 반대면은 대칭/깊이 가정의 한계로 기록한다. 자동으로 다른 반대편이나 전신을 승인하지 않는다.
위 실제 제작기 명령에 `--profile "$P/bones_pauldron.profile.json" --out /tmp/triwar-bones-pauldron-review`를 사용한다. 동일 xatlas/meshopt 옵션과 source hash, 별도 부품 output identity/lock/cache 유지.
실제 내보낸 GLB를 별도 비교하려면:
```sh
blender -b -P "$P/render_pauldron.py" -- /tmp/triwar-bones-pauldron-review/pc.meshopt.glb /tmp/triwar-bones-pauldron-review/render
```

### 실제 검토 결과 (2027-01-01)
- PC 2 plates, 3,832 tris / mobile 2 plates, 1,528 tris. 각 plate boundary/nonmanifold/degenerate0. 실제 면 두께 및 상·하 판 별도이며 해부학적 부착 검수는 아님.
- 실제 mask raw IoU PC front .87401, side .69591, rear .80964; 특히 side fit 부족 판정. 실제 source-supported texels 약57.0%, strict UV overlap/cross chart conflicts/degenerate0. 숨은 내부면은 색 fallback으로 별도 표시.
- actual combined CLI 10 stages built→10 cache hits, 18개 파일 exact SHA 동일. 실제 Godot4.3 GLTFDocument에서 xatlas 및 최적화 4종 1 mesh/skeleton/skin/rigid upper_arm.L joint/texture, 실제 tri counts 동일.
- 기존 helmet GLB 4종을 교체된 dispatcher로 실제 명령 실행하여 바이트 완전 동일 확인.
- actual optimized shoulder GLB same studio render 직접 확인. 두껍고 둥근 곡면 상부와 하부 분리 구현, source metal pigment/edge/rivet가 보이나 원화 측면 profile·하부 lame 실제 몸체 연결·거친 색경계 미흡: **HOLD**. `pauldron-manifest.json` 및 `evidence/pauldron-visual-receipt.json`에 정확 provenance/model/screens SHA. 무관한 다른 게임/전신/등록/배포 변경 없음.

## 별도 선택형 검토 도구

PBR 소스 마스크 재질 추정은 `tools/review/three-act-war/pbr-stage/README.md`, MToon은 `godot-games/three-act-war/tools/mtoon_review/README.md` 참조. MToon은 독립 검토 도구이며 PBR은 아래 명시적 선택 단계로 이 제작기에 연결되었다. PBR은 계층별 추정값과 숨은 면의 flat fallback, MToon은 실제 native material binding까지만 증거를 보유하며 raster/device 시각은 HOLD. 어깨 판과 몸체/팔의 착용 교차는 검증되지 않았고 상용 승인·등록·APK 반영은 하지 않는다.

## 7차 고도화: 기존 원화 xatlas→PBR 재질 자동 제작 연결 (검토 전용)

기존 실제 원화/형상/UV/스킨/기본 색상 GLB를 바꾸지 않으며, source-mask PBR은 명시적으로 요청된 경우에만 제작한다. 원화에 보이는 RGB에서 추정한 작은 relief 및 재질 클래스 기반 roughness/metalness로 **실측 PBR 맵이 아니다**. 가려진 표면/미지원 texels는 평면 normal, 선언된 클래스의 roughness/metalness 또는 중립 fallback을 사용한다. 재질 경계와 UV chart 밖에서 pigment를 채우지 않는다. 기존 full-humanoid의 authored maps 대체 경로는 지원하지 않는다.

기존 검증된 xatlas 및 선택적인 meshopt 명령에 아래 인자를 추가한다:

```sh
--pbr-classes "$P/bones_crown.pbr-classes.json"
```

`bones_crown.pbr-classes.json`은 원화 왕관의 실제 단일 role 0 steel용이다. 다른 profile에는 실제 source geometry의 명시적인 face_material role ID와 의미에 맞는 클래스 파일을 사용한다. 기본 단일 crown에 없는 inner/edge 등 클래스를 임의로 배정하지 않는다. 이미 수작업한 normal/MR이나 다중 atlas GLB는 이 단일 atlas 단계로 덮지 않는다.

기존 maker 단계 후 `source_mask_layout`은 실제 xatlas raster UV의 chart/material ID, 원화 픽셀 지원 여부, 점유/유효 masks를 보존하고 baseColor PNG 바이트가 그대로인지 확인한다. `source_mask_pbr`이 normal/MR PNG와 `.pbr.glb`를 독립 출력하며 기존 `.xatlas.glb`/baseColor를 변경하지 않는다. 동일 source, profile, tool, class, layout 및 결과 해시일 때 모두 cache hit. meshopt를 선택하면 `.pbr.meshopt.glb`라는 별도 이름으로 실제 PBR 결과를 최적화한다. PBR 요청이 실패하면 해당 최적화도 HOLD, 이전 GLB를 새 성공 결과처럼 사용하지 않는다.

실제 crown PC/mobile 제작:
- 기존 xatlas 본체(1536/640 triangles, rigid head joint 1) + 실제 원화 재질. PC source-supported 510071/571074, mobile 539723/565386. 미지원/숨은 영역의 flat normal 실제 PC 465817/mobile 434901 pixels. mesh/node/skin/accessor 및 embedded baseColor 완전 동일; GLB 기존 BIN prefix도 그대로.
- 기존 baseColor-only route를 별도 실행했을 때 두 `.xatlas.glb` 바이트 동일. PBR 선택 16 단계 BUILT→16 CACHE_HIT, lock 제외 28개 파일 SHA256 동일.
- 실제 Godot 4.3 두 LOD 모두 1 mesh, 1 head joint, 1536/640 triangles, albedo+normal+roughness+metallic texture 바인딩 확인. 실제 MIT meshoptimizer도 적용하여 PBR GLB 전 속성·스킨·이미지 exact, 18단계 cache hit, native 4.3 PBR optimized 결과 두 LOD 동일 확인.
- 맵 크기 PC 972×1004, mobile 1064×916은 추가 texture memory 소비. 원본 baseColor-only PC444972/mobile394824 B → PBR PC1044160/mobile993532 B. Mobile PBR meshopt 988748 B. 60–80 유닛 실기기 비용/프레임은 미측정; 상용 외형/전체 모델/등록/배포는 HOLD.

실행 및 upstream receipt는 `evidence/source-mask-pbr-integration.json` 참조. 새 CI/등록기/게임 자산 없음.

### 선택 모바일 material map 용량 절감

위 PBR 실행에 `--pbr-mobile-half`를 명시하면 모바일의 normal과 MR만 보수적인 절반 크기 area resampling을 수행한다. **albedo/UV/형상·스킨과 PC 및 이전 full PBR 결과는 그대로** 유지한다. 한 낮은 해상도 UV texel의 실제 source footprint 전체가 동일 chart/role 및 source-supported인 경우만 normal 평균 후 정규화한다. 혼합/미지원 footprint는 flat normal과 중립 MR fallback (동일 valid chart/role은 선언된 class MR 평균)으로 유지한다. 해당 옵션 없이 기존 전체 크기 경로를 사용한다. 모바일 후속 meshopt가 요청되면 `.pbr.half.meshopt.glb` 별도 출력; 실패 시 HOLD.

실제 원화 crown의 동일 mobile geometry, baseColor:
- Normal/MR 1064×916→532×458: 각 map pixel −75%. 133768 source-supported footprints, 109888 flat unsupported. Map PNG 합계598418→166671B; 실제 PBR GLB993532→561780B(−43.5%), 실제 meshopt988748→557000B(−43.7%). PC 및 기존 full PBR GLB SHA 동일.
- 실제 Godot4.3 half/half+meshopt 두 GLB albedo 원래 크기·normal/MR 절반 크기, 640 triangles/1 joint native material import 성공. MIT 최적화 전체 속성·스킨·이미지 exact.
- 19 단계 BUILT→19 CACHE_HIT, lock 제외 38 파일 exact SHA. Actual same-camera Blender4.3.2 Cycles CPU 560×560 48 samples의 full-vs-half 렌더 평균 절대 RGB 차이0.125/255, p95 1/255 (배경 포함). 작은 crown fixture의 동일 렌더에 한함. 새 캐릭터 외형, 상용 품질, 전체 전장 FPS/기기 성능 증명이 아님.
- `evidence/pbr-mobile-half-integration.json`: 실제 GLB와 두 렌더 SHA 및 native evidence. 결과 모델/이미지 중복 저장하지 않음.

새 CI, runtime, 등록 또는 배포 변경 없음.

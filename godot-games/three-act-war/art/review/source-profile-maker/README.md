# 삼막전쟁 원화 프로파일 제작기 (검토 전용)

바다의 장부의 원화 측정→메시→재질→스킨→LOD 방법을 독립 적용한다.
이 도구는 새 모델 등록기나 중앙 검사/배포 워크플로가 아니다. 기존 게임과 art/characters 원화는 변경하지 않는다.
현재 지원하는 어댑터는 삼면도의 직접 측정된 닫힌 볼륨 단일 부품이다. 미지원 부품은 도형 대체 없이 오류로 남긴다.
`bones_crown.profile.json`는 기존 2027-01-01 실제 원화 왕관 프로파일에 있는 마스크 좌표를 그대로 분리한 것.
해골 전신·방패병·다른 유닛, 임의 장비, 전체 모션/리깅, 생산 승인 등은 아직 지원하지 않는다.

## 실행
Python 3.12, NumPy, Pillow, SciPy. 이 검토 전용 디렉터리에서:

```sh
python source_profile_maker.py --source ../../characters/bones.png --profile bones_crown.profile.json --out /tmp/triwar-bones-crown-review
```

(경로를 사용할 환경에 맞게 변경한다. 원본과 프로파일의 SHA/크기는 일치해야 한다.)
하나의 명시적 형상 프로파일에서 PC와 모바일을 각각 생성하고 실제 source UV RGB를 PNG로 투영한다.
기하(전면/측면/후면 절단 윤곽과 PCHIP), 재질(base color / 금속·거칠기는 수동 추정값), 스킨(head 단일 rigid joint)·GLB 내보내기를 분리한다.
기하 및 재질 어댑터는 분리되어 있고 아래 MIT xatlas/meshoptimizer 연동은 실제 실행되었다. 전신 해부학/관절 제작기 연결은 아직 미완료.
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

xatlas 실행 파일은 현재 실제 독립 검증된 Debian c++ 14.2 빌드 SHA(문서/코드에 기록)와 동일한 경우만 사용한다.
컴파일러 변경으로 바이너리가 다를 때 기존 증거를 재사용하지 않고 HOLD한다.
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

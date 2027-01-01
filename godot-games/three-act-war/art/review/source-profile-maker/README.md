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
기하 및 재질 어댑터는 향후 검증된 독립 CC0/MIT 소스 조합, 실제 해부학 및 관절 가중치, xatlas UV, meshoptimizer 최적화 등을 연결할 수 있도록 분리했으나, 현재 연결됐다고 주장하지 않는다.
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

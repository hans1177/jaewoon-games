# Ordered neutral-face review (optional)

기존 중립 얼굴의 원본/GLB/atlas/XAT/UVAT 정확한 SHA를 확인하고, 기존 제작기 잠금/출력 바인딩/캐시를 사용한다. 새 원화 생성·모델 베이크·실게임 등록과 별도이다.

```bash
python -B run_review.py --source shield.png --glb neutral.glb --atlas face_source_atlas.png --xat face.xat --uvat face.uvat --out /tmp/neutral-review
````

이전 정확한 source-owner audit 폴더가 남아 있으면 `--retained-support PATH`로 고정 관측 receipt와 4개 NPZ의 해시를 검증하고 재사용한다. 없으면 실제 audit CLI를 실행한다. 최초 실행은 기존 fidelity CLI를 호출하고, 재실행은 독립적인 두 단계 캐시를 검증한다. 현재 실제 검증은 retained 경로만 실행했다. 새로운 output 디렉터리에서 fresh-owner 경로의 별도 실행은 아직 하지 않았다.

실제 중립 V10 모델에서 최초 fidelity BUILT, source-owner RETAINED_EXACT_OBSERVED, 다음 두 단계 CACHE_HIT. 기존 raw fidelity receipt와 바이트 동일. 전면 4,752 raw visible support; 두 측면 가설의 공통 안전 피부 overlap 0. 측면 대응과 눈/눈썹/입술 front ownership 불충분으로 OpenCV stage는 BLOCKED_HOLD. 머티리얼이나 모델을 수정하지 않는다. 이 결과는 상용 외형 승인, 실게임 시각 QA, 신규 제작 완료가 아니다. `observed-neutral-review.json`은 실제 두 실행 및 최종 manifest 기록이다. 새 승인 기준이나 중앙 CI에 연결하지 않는다.

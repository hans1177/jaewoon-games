# 152 자세 교정 — 실제 자동 동작 증거 후속 검증

기존 full147 및 151→152 posture 리뷰 영수증/프로필/실행기는 그대로 보관한다. 이제 exact 152 (657e81af…)의 별도 실제 native controller 증거가 확보되어 이전 gap을 좁혔다. 이전 151 증거를 152에 잘못 붙이지 않는다.

```bash
python -B validate_auto_revision152.py --profile shield-full152-auto.profile.json --previous /path/phase_boot_thumb_grounded_review.glb --current /path/lateral_stance_review.glb --previous-evidence /path/to/previous-evidence --latest-evidence /path/to/latest-evidence
```

기존 REVISION152.md에 명시된 원래 Library 파일과, 신규 profile에 기재한 auto-stance-review-evidence.zip 및 auto-stance-summary.json의 원래 bytes 사용. ZIP, 이미지, 영상, GLB를 repo에 다시 보관하지 않는다. 이 successor는 이전 exact 151→152 lineage 검사 재사용 후 최신 archive SHA와 모든 member SHA 검증, 실제 retained 748 native rows의 상태 순서 두 번, 898 pose replay, comparison rows 집계, 그리고 실제 151/152 49개 트랙의 native local pose 차이를 독립 재계산한다. 최신 engine 자체를 재실행하거나 mesh collision solver/raster를 재실행한 것이 아니라 기존 실제 증거를 검증하는 review이다.

- 748 native samples(2회 순환), failures0; mesh pose replay898, sampled plate/body triangle pairs max0; floor min 약 -1.784mm. Approaching projected lateral gap negative sample 24→0, minimum -11.325→+6.168mm. 151/152 retained poses 독립 비교 결과 변화 트랙7 (six leg rotations + runtime hips translation); attack/ready/ready-return/recover exact zero delta. Prepare 미세 변화 남음.
- Native dummy mesh shutdown error log 있음; source attack fast residual 유지. 152 자체 native controller gap는 실제 샘플 기준으로 해소했지만 최신152 raster/video 없음. 이전151 실제 영상과 기존152 stance 비교 이미지는 각각 해당 범위만. sampled plate/body pair0 ≠ 전체 clip/미술/손 grip 승인.
- 실제 CLI exit0 REVIEW_ONLY_HOLD, summary byte tamper, prior151 archive substitution and missing archive all exit2. 최신 모델의 얼굴/목/손/신발 외형, grip 접촉·방패/팔 clearance, 자연스러운 전투/시각 품질 확인이 더 필요하다.
- 사용자 방향대로 방패병 만족 전 다른 캐릭터를 진행하지 않는다. 범용 maker 승인, 게임 연결, 중앙 CI/런타임/정책 변경 없음.

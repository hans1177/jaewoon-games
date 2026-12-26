# 사람 만들기 도구 (전부 무료·공개 원본)
1. 빈 작업 폴더에 `m2/`(github makehumancommunity/mpfb2, 자산 CC0), `a/`(files.makehumancommunity.org 의 CC0 묶음: makehuman_system_assets·pants01·shirts01·shoes01·hair01·bodyparts05·suits02), `cmu/`(github una-dinosauria/cmu-mocap 의 bvh), `fab/`(Poly Haven CC0 옷감 1k)를 둔다.
2. `python3 human.py m <game>/assets/people` · `python3 human.py f …` → `human_*.glb`(몸·옷·머리·장신구·모션), `gait.json`
3. `python3 arms.py <game>/assets/people` → 무기·도구, `python3 tex.py <game>` → 그림
4. 검수 사진: `godot --path . -s tools/people/shot.gd -- body|face|wear|asia|nations|moves 파일.png`

## 의상 규격(GPT·다른 제작자용)
- 뼈대: MPFB `game_engine` 53본, 쉬는 자세의 모든 뼈 회전 = 0(이동만), 단위 m, 바닥 y=0, 앞 +Z. 이름·부모·좌표는 glb 그대로.
- 옷 정점은 몸 세모에 묶는다(`Maker.bind`) → 얼굴·체형 블렌드셰이프와 뼈 무게가 자동으로 따라온다. 그래서 체형별 옷을 따로 만들 필요가 없다. OBJ 를 주면 `m.add(이름, 정점(dm), uv, 면)` 한 줄로 입혀진다.
- 칸: doublet(윗옷) · 겉옷(jerkin/coat/caftan + *_skirt 자락) · hose/wide(바지) · 신발 · hat_* · 장신구. `scripts/human.gd` 의 CLOTH·HATS·ACC 표에 한 줄 더하면 게임에 나온다.
- 체형 조절: thin/heavy/strong 0..1, 키 0.93..1.07, 얼굴 14항목 -1..1, age 0..1, asian/african 0..1.
- 자락은 `cloth_sway` 셰이더(uv 세로 = 허리에서 거리)로 흔들리고 옷감마다 세기가 다르다. 윗옷은 항상 입는다(맨몸 그림·면은 게임에 없다).

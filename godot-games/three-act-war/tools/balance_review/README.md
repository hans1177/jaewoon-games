# 삼막전쟁 연계·밸런스 기준선 (검수 전용)

현재 main a4082287d20d0ed18529135ddb2b653f2c738c67 의 cards.gd 및 battle.gd 바이트 동일 원본을 isolated project에서 실제 Godot 4.8 headless 실행. 기본 덱 구성 고정, Fisher–Yates+Cards.validate 합법 순서만 1,000전. Seed 20270102. 인간 151/1000 (15.1%, Wilson 95% 13.0–17.5%), 언데드 849/1000, 무승부0; 인간/언데드 비용79/81. 초기부터 막별 평균 격차 확대. 전체 카드풀/동일비용/리더 시스템 및 Godot 4.3 대상 테스트 미실행. 기존 감독의 200전 18%와 비슷하지만 직접 동일 seed 실험 아님.

재현: 해당 commit에서 scripts/{cards,battle,simulate}.gd 를 /tmp/triwar_balance_check/scripts/에 원본 그대로 복사하고, minimal project.godot (config_version=5; application config/name="Triwar isolated baseline"; rendering renderer/rendering_method="gl_compatibility")로 구성. 이 baseline.gd를 scripts/baseline.gd로 복사 후 XDG_DATA_HOME/CONFIG_HOME/CACHE_HOME을 scratch writable 폴더로 두고 godot --headless --path /tmp/triwar_balance_check -s res://scripts/baseline.gd. 1000 rows output /tmp/triwar_balance_check/baseline_rows.json 재현. receipt.json에 exact source/hash/result.

후속 감독 합의: 기본 상성+공용/종족 특수+리더에 소수 병과 연계를 추가하는 B안. 동일비용·동일 seed A/B 비교, 유효 여러 덱, 막별 결과, 독립 검증 이후만 activation. 현재 수치/규칙 미변경.

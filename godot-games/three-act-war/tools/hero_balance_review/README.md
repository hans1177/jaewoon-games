# 영웅 8장 전용 오프라인 검토 (게임 미연결)

감독 #20742/8314295248 및 공식 GAME_DESIGN.md §4 명단에 근거. 기준 소스 `f9671ce05368f02fabf4a192f33b89582d443e8f`: cards.gd Git bb0c8751915473bd96043a9bcb5fe7751a0db022, battle.gd Git d00ce5076bd2b0c61105f742c7cc8f8e77f412ca, simulate.gd Git 775511dcb639ddc538cc8eb567de634c7f2fd30c. Godot 4.3.stable.official.77dcf97d8 실제 headless 실행. 기존 26개 카드 행, 90초/3막, 편성 규칙, 특수 주문, 영혼 및 부활 규칙 모두 그대로; 추가 영웅만 별도 실험. 현재 메인은 레온·모르덴 고유 연계 발동이 없으며 기존 command 오라/기본 역할만 존재. 이전 #23686 별도 리더·연계 후보는 미활성이므로 이번 실험에 넣지 않았다.

## 제안 능력: 발동·상한·대응

| 영웅(원화 파일 ID) | 비용/역할 | 초기 실험 HP/공격/거리/간격 | 발동 계약(후보, 출시 수치 아님) |
|---|---:|---|---|
| 성녀 엘리시아 `elysia` |9/heal|225/28/8m/1.6s|일반 단일 치유 유지 + 8초마다 부상자 최대3×28HP, 독 1대상 정화(유효 대상 없으면 발동 보류); 환자 전부 사거리 밖이면 기존 일반 이동속도로 가장 가까운 부상자 쪽 이동. 최대 체력 초과 금지.|
| 대마법사 아르덴 `arden`|10/ranged|205/34/6.5m/1.5s|공격 3회마다 불(대상 추가28)+얼음(대상 이동속도 35%↓ 4초)+번개(3.5m 안 대상 외 최대2명 22/14.3) 순환. 피해/느려짐/튐은 한 번씩, 재귀 없음.|
| 철벽장군 발렌 `valen`|9/tank|320/31/1.3m/1.3s|4m 내 최소2명, 자신 포함 가까운 3명에 보호막22, 6초마다 유효 때 발동. 기존 막 상한60, 직접공격 방패 흡수 때 2.4m 이내 공격자에게 공격×0.8 반격, 1초에 한 번·전체8회, 반격 재귀 없음.|
| 왕국수호자 카일 `kyle`|9/tank|305/35/1.3m/1.2s|치명 피해 최초 1회 체력1, 2초 동안 피해(독 포함) 면역. 종료 시 가까운 2.4m 적 1명 공격×2 반격. 원래 부활 규칙과 무관, 한 경기 전체 1회.|
| 대리치 네크론 `nechron`|10/command|295/37/5m/1.5s|본인이 살아 있는 동안 원래 아군 사망2명마다 1체 정예 해골 소환, 전체 최대2체. **정예 해골 카드 미등록**이라 기존 bones 1체 HP×1.4/ATK×1.3 산술 proxy, 시체·영혼 미생성. 보정 후 proxy HP/ATK 모두×1.15; 실제 정예 등록 시 HOLD 재검증.|
| 역병군주 베르모스 `vermos`|9/plague|275/38/5m/1.6s|기존 독 5DPS·4초 적용, 자신의 독이 남은 적 사망 시 본인 살아있고 3m 내 비감염자 1명에게 독 4초. 경기 최대2회, 신규 감염에 재확산 표식 없음. 정화(기존 cleanse)·만료 시 표식 삭제.|
| 망령룡 카르모스 `karmoth`|10/soul|345/38/4m/1.4s|본인이 살아 있는 동안 원본 전장 사망(양 진영; 부활된 병력 제외)마다 공격 +7%, 최대5겹/+35%, 경기 전체 상한. 비행·숨결 판정은 현 엔진 미구현이므로 제외.|
| 죽음의 여왕 모르티아 `mortia`|9/command|290/37/3m/1.4s|원래 아군 사망 효과 하나를 한 번 더(현 엔진에서 실제 효과는 영혼+1뿐). 최대 추가5영혼, 기존 영혼20 상한, 추가 시체·부활·재귀 없음. 미래 사망 효과 8종 연계는 구현 뒤 별도 재검증.|

능력 전부 후보 검토. 기존 command 역할은 인간만 오라가 있고 신규 undead command는 동일 기본 행동; 별도 리더·보류 연계나 숨은 종족 보정하지 않았다. Elysia와 Nechron 영문 ID는 원화 #23707의 실제 경로 `elysia`, `nechron`로 정렬. 보정 초기 출력의 내부 별칭 ellysia/necron은 집계에서 정규화했다. 정예 소환 수치 proxy를 메인 자산/새 카드로 등록하지 않는다.

## 시험 방식

- 200 calibration: seed20270103, 기존 기본 덱 15장 순서만 Fisher–Yates 및 원본 validate로 합법 순서 채택. 후보 모두 초기 수치. 네크론만 +6.0%p → 위 제한적 proxy 하향. 그 외 신규 영웅 파라미터 고정.
- 1,000 holdout: seed20270102(기존 #23686 기준1,000전 재현, 보정용과 독립). 양 faction 원래 Leon/Morden 슬롯 정확 1장만 신규 영웅 교체. 상대·기존 14장·카드 순서 고정, 기준 결과 한 번을 8 후보 모두 공유. 8×125 deterministic chunks; baseline 1,000 + 후보 8,000 = 실제 9,000전. 보정 200+1,600=1,800전. 기존 기본 덱 비용 H79/U81, 비용9 후보의 빈 1점은 채우지 않아 비용 동일 시험은 아님.
- 기존 메인 simulate.gd 통과, 후보 코드에 신규 영웅 없이 10쌍 원본 result/events exact, 계약 fixture 26개 통과. 검수 전용 테스트이며 CI/합격 관문 추가 없음. 모든 후보 90초·3막·30회 deploy·유닛≤80·영혼0~20·능력 상한 검사: holdout 실패0. 실제 최대 동시 병력33.
- 신뢰구간은 paired Bernoulli difference (후보 승리 지표−같은 seed 기존 승리 지표), sample variance에서 1.96×SE. 승률 각각 Wilson 95%. 무승부는 승리 아님(실제 본 실험0). 다중비교 보정 없음, 개발 시뮬의 불확실성만 표시. 아래 CI가 ±5 안에 완전히 들면 이 구성에서는 더 강한 증거. 별도 실제 플레이 및 전체 덱 카드풀 검증 필요.

## 1,000쌍 결과 (각 후보 1,000전)

기존 인간 151/1000 (15.1%), 언데드 849/1000 (84.9%) **그대로**. 기존 #23686의 기본 편성 불균형을 새 영웅으로 몰래 상쇄하지 않았다. 같은 종족 Leon/Morden 대비 비교만 한다.

| 영웅 | 자기 종족 승/1000 | Δ%p | paired 95% CI (%p) | 1/2/3막 투입 별 Δ%p | 판정 |
|---|---:|---:|---|---|---|
| 엘리시아 |197|+4.6|2.74~6.46|+13.74/+1.62/−0.95|점 추정 OK, CI·1막 HOLD|
| 아르덴 |176|+2.5|0.70~4.30|+7.67/+0.54/−0.32|CI OK, 초반 우위 점검|
| 발렌 |199|+4.8|3.01~6.59|+10.54/+4.32/−0.32|점 추정 OK, CI·1막 HOLD|
| 카일 |151|0.0|−1.52~1.52|+1.92/−1.35/−0.32|CI OK|
| 네크론 |893|+4.4|2.74~6.06|+6.73/+3.13/+3.26|점 추정 OK, CI·정예 proxy HOLD|
| 베르모스 |863|+1.4|−0.17~2.97|+3.80/+1.71/−1.63|CI OK|
| 카르모스 |877|+2.8|1.17~4.43|+4.97/+1.99/+1.30|CI OK, 비행 제외|
| 모르티아 |851|+0.2|−1.32~1.72|+3.22/−0.85/−1.95|CI OK, 현 영혼효과만|

8/8 점 추정 ±5pp, 5/8 CI도 이 범위 안. 1막 강세는 플레이 전략성의 일부일 수 있으므로 무조건 막지 않되, 상대 대응/덱 변형에서 재검증. 조건부 다음 후보(실행하지 않음): 엘리시아 28→22 AoE, 발렌 22→18 shield, 네크론 실제 정예 스탯/발동 딜레이 및 사망 순환 검토. 본 PR에서는 더 튜닝하지 않음. 승률/평균만으로 공정성·실게임 승인 주장 금지. `receipt.json`에 매 경기 cap 집계, 각 영웅 능력 발동 확인 건수, 세 막 투입별 짝지은 전적, chunk exact SHA 및 CI; `paired_outcomes.json`에 200×8, 1000×8 모든 paired winner/막 결과를 복원 가능한 고정9자리 문자열로 보관.

## 재현

현재 원본 스냅샷을 변경하지 않는 임시 Godot project에서 repo exact pinned main의 `scripts/{cards,battle,simulate}.gd`를 복사하고, 이 경로의 `cards_heroes.gd,battle_heroes.gd,hero_compare.gd,hero_contract.gd`도 임시 프로젝트 scripts/에 복사. 최소 project.godot: config_version=5, [application] config/name="Hero Balance Review", [rendering] renderer/rendering_method="gl_compatibility". 공식 Godot4.3 사용.

```bash
godot --headless --path /path/to/isolated-project -s res://scripts/simulate.gd
godot --headless --path /path/to/isolated-project -s res://scripts/hero_contract.gd
godot --headless --path /path/to/isolated-project -s res://scripts/hero_compare.gd -- smoke_final 10 20270102 all 1.0 0 '{"nechron":{"elite_hp_factor":1.15,"elite_dmg_factor":1.15}}'
for i in 0 40 80 120 160; do
  godot --headless --path /path/to/isolated-project -s res://scripts/hero_compare.gd -- pilot 40 20270103 all 1.0 "$i"
done
for i in 0 125 250 375 500 625 750 875; do
  godot --headless --path /path/to/isolated-project -s res://scripts/hero_compare.gd -- holdout 125 20270102 all 1.0 "$i" '{"nechron":{"elite_hp_factor":1.15,"elite_dmg_factor":1.15}}'
done
python3 aggregate.py /path/to/isolated-project
```

원본 pilot은 내부 영문 별칭과 raw 행의 점수 필드가 없던 버전에서 실행했으므로 반복 시 pilot 원본 JSON SHA는 달라질 수 있음(전적/능력/seed 의미 동일, raw proof hash는 실제 당시 값); holdout fixture SHA는 deterministic. `.gdignore`로 실게임 import에서 제외; no project/runtime/card data/기존 규칙/액션 변경. 감독 검수 전 메인 적용하지 않음.

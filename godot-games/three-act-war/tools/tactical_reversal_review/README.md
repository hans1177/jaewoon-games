# Tactical reversal review (scratch only)

Source-only isolated Godot 4.3 diagnostic. Exact upstream `#23756 c36f1e82615dd47c7579c3d6a91d608f17ed06b5`: battle_base.gd blob d9dbab332922bedbc8fec0142988fc8b7a887461; cards.gd 5d375f473f32e7694a5387c1b81381d8437a5f1b; cards_original.gd bb0c8751915473bd96043a9bcb5fe7751a0db022; counter_compare.gd cacad9f2a30281b7b08f2d637fdbfe76fecde81b. No production rules, card prices or stats change. `.gdignore` excludes this directory from native app. Copy to separate scratch without .gdignore. Godot fixed official 4.3 release. Raw native ZIP SHA256 dd002c5f119bdb681299044846333ff7475e91573f12ec4f3e9ffec0a3dfab1c; aggregate JSON SHA256 72a76f5f960bf15237a78694cbe61fe68d2817bff838ec8e6d84dded06382051.

Reproduction:
```sh
G=/path/to/Godot_v4.3-stable_linux.x86_64
"$G" --headless --path . -s scripts/tactical_contract.gd
# Earlier cap test / exploratory globally gated area: exact separately retained full90 profile
cp scripts/battle.gd scripts/battle_targeted_backup.gd
cp scripts/battle_full90.gd scripts/battle.gd
for seed in 20270118 20270119; do
 "$G" --headless --path . -s scripts/tactical_compare_full90.gd -- area 200 "$seed" '[13,15]'
 "$G" --headless --path . -s scripts/tactical_compare_full90.gd -- revive 200 "$seed" '[0,3,6]'
done
cp scripts/battle_targeted_backup.gd scripts/battle.gd
for seed in 20270118 20270119; do
 "$G" --headless --path . -s scripts/tactical_compare.gd -- area_targeted 200 "$seed" '[13,15]'
 "$G" --headless --path . -s scripts/tactical_compare.gd -- sequence 200 "$seed" '[0,4,8]'
 # Original partial run returns 1 from JSON numeric typed-array parity comparison only.
 "$G" --headless --path . -s scripts/sequence_more.gd -- 200 "$seed" '[0,4,8]' || true
 "$G" --headless --path . -s scripts/sequence_more_repair.gd -- 200 "$seed" '[0,4,8]'
 "$G" --headless --path . -s scripts/fixture_audit.gd -- 200 "$seed" '[0,4,8]'
done
python3 aggregate.py
```
Or extract native_raw_outcomes.zip and rerun aggregator directly. Raw outcomes are evidence, not game assets. Repaired output preserves all 197 original valid rows per cell and canonical-compared reruns for only the 3 skipped rows. README/report note that older cap active event counts include full90, but actual contested revive counts derived from exact per-act and victory always based on lock2. Current candidate gate only applies selected replacement card and side, unaffected all other spells.

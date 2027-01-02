# A/B/C direct cross-faction review (bounded, diagnostic only)

Authority: #23756 c36f1e82615dd47c7579c3d6a91d608f17ed06b5; existing #23763 750ee6c844d2e1a27b62976b7754fbb98fd78796. Read-only original battle_base.gd (d9dbab332922bedbc8fec0142988fc8b7a887461) and cards.gd (5d375f473f32e7694a5387c1b81381d8437a5f1b). Actual Godot 4.3.stable.official.77dcf97d8 executable SHA256 6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd. No runtime, card cost, base stats, leader effects, or production changes.

Existing A/B/C greedy legal orders (A minimizes act3 cost; B act2; C act1). Cost is NOT actual fighting power and does not force intended loss. Same human / undead 15-card multiset independently kept unchanged, legal 5 cards per act, same cost and same faction leader, existing fixture SHA for each of three concept pairs exactly matches prior repaired #23763. Same-faction mirrors are HOLD: source begin explicitly requires human side 0, undead side 1, faction-specific leaders. Do not bypass validation or treat opposite faction as mere seat swap. Instead we tested each strategy both as human and undead against the other strategy, preserving own faction fixtures. This balances strategy allocation across factions, not geometric seat bias independently. Native engine deterministic; seeds 20270118/20270119 generate distinct decks, 200 per cell per seed. 6 directed pairings × 3 concept pairs × 400 = 7,200 battles. Five initial14 legal equal-cost spell-to-spell comparisons × 400 paired fixtures × 2 = 4,000 battles, no unit replacement. Native contract failures 0 across 11,200 battles, 2-win lock used, visual-only third ignored for paths/activation. No draws observed in A/B/C.

| Concept | A vs B | A vs C | B vs C |
|---|---:|---:|---:|
| Wall/revive |31.375% [28.649,34.101]|16.500% [14.066,18.934]|32.125% [29.395,34.855]|
| Charge/summon |37.625% [34.717,40.533]|27.875% [24.864,30.886]|34.125% [31.321,36.929]|
| Holy/plague |36.000% [32.930,39.070]|26.500% [23.560,29.440]|34.375% [31.579,37.171]|

First named strategy wins / 800 battles per cell; 95% normal approximate intervals cluster each two-orientation pair into one observation. Not a universal faction estimate or nominal gameplay gate. Across 2,400 battles for each comparison, path counts for each strategy:

| comparison | strategy | wins | 2:0 | 1+3 | 2+3 |
|---|---|---:|---:|---:|---:|
|A/B|A|840|609|125|106|
|A/B|B|1560|1092|6|462|
|A/C|A|567|365|42|160|
|A/C|C|1833|1764|10|59|
|B/C|B|805|439|8|358|
|B/C|C|1595|1526|31|38|

All paths exist, but B's intended 1+3 is rare and C's actual wins are overwhelmingly 2:0, not late comeback. Prior exact fixture audit shows cheaper act placement often gives larger multi-unit troops and HP. Thus cost-minimizing sequence by itself is a poor proxy for deliberate sacrifice. Recommend concept-aware ordering later rather than forced loss, stats, fatigue, or blanket prices. Reversal route exists; imperfect balance is not a prototype blocker per owner.

Same-cost special ↔ special (all cost 5, original approved initial14, changed exactly one legal slot, other positions/opponent/leader/cost unchanged):
| Off→on | off win% | on win% | paired delta pp [95% CI] |
|---|---:|---:|---:|
| Undead mist→plague_spread |57.0|54.25|-2.75 [-4.982,-0.518]|
| Undead mist→bone_prison |57.75|56.0|-1.75 [-4.386,0.886]|
| Human bless→fire |50.25|51.0|+0.75 [-1.981,3.481]|
| Undead mist→earthquake |43.0|40.75|-2.25 [-4.973,0.473]|
| Human bless→arrow_rain |59.0|55.25|-3.75 [-6.074,-1.426]|

Not all official cards/effects are available in initial14. No invented alternatives or changes. No +10–15pp advantage found under these fixture concepts. Keep cheap-card/strong-deck cost adjustment for later based on actual play rather than endless calibration. Results are observational, not release gates.

Reproduce: unzip prior native_raw_outcomes.zip into project root to obtain sequence_more_repaired_{seed}.json. With Godot 4.3 at project path execute
```
for s in 20270118 20270119; do
 for m in abc special; do
  godot --headless --path . --script scripts/head_to_head.gd -- 200 "$s" "$m" > "head_to_head_${m}_${s}.log" 2>&1
 done
done
```
Place exact Godot executable at Godot_v4.3-stable_linux.x86_64 for hash receipt, run python3 head_to_head_summary.py. Existing original archive and files remain unchanged. New raw ZIP SHA256 3cbe89c91e46f2cbae55f0949aa0799c10540cb337f9bc4beb1a992323e8e8f9; summary SHA256 314d5a2410d44c9cc7fce402269572a93a8ed0454b2382ec8963251d9e0fd776. All individual rows include exact per-strategy decks, outcomes, contested act paths and cast counts, canonical fixture hash.

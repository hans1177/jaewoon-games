# Opt-in local native Vibe session runner

This developer command composes the existing native observer and asset manager (#22640) in one bounded operation. It is not a daemon, normal game startup hook, new release gate, or automatic visual approval. It never creates placements, changes a player's save, overwrites a game asset, registers Roblox assets or calls paid services.

Use the current exact Godot 4.3 executable and committed game checkout with assets prepared by the existing release setup and imported. A disposable profile and existing GameState.no_save flag protect player data. The runner starts the existing actual main interactively and records actual visible source meshes/material surfaces; use normal existing game controls to visit the ports/living activities to be observed. A bounded observer duration stops the native process cleanly; if it times out, fails, or lacks observation, nothing is processed. Normal title/map/wardrobe/modal UI and disabled root 3D remain excluded. Existing Quiet.live root viewport gameplay (port walk, manual helm, fishing) can be observed when no explicit covering UI; conservative frustum visibility still cannot prove individual pixel occlusion.

```sh
python godot-games/sea-ledger/tools/vibe_native_run.py \
  --godot /local/Godot_v4.3 --history-dir /outside/repo/vibe-history \
  --seconds 120 --workers 2 --max-slots 8 --timeout 120 --cycles 2
```

Use `--capture-only` to record observations only, or `--receipt /local/active_capture.json` instead of `--godot` to consume an existing actual interactive receipt. `--dry` invokes only the existing manager inventory. Existing exact original fish references may be passed with `--fish-references`; optional existing material soft-normal review with `--soft-normal-review`.

Each manager cycle uses the existing per-slot batch, exact source/recipe identity, append-only history and bounded attempts. Cycles stop on success/no pending slots, refusal, or the configured cycle cap; deferred slots can be picked next cycle. At most 12 cycles, 1–4 workers, 1–64 slots and 1–900s per-job timeout. This is an opt-in repeatable command, suitable for a separately authorized scheduler; it does **not** install or promise a 24-hour service. Default 8 slots/2 workers/120s/job keeps each cycle bounded and leaves CPU room for game development. CPU/GPU quality is not traded for speed.

Existing debug scene screenshots are explicitly review-only:
```sh
python godot-games/sea-ledger/tools/vibe_native_run.py \
  --godot /local/Godot_v4.3 --history-dir /outside/repo/vibe-history \
  --review-scenario port --seconds 120
```
`port`, `fish-deck`, `fish-haul` are existing game debug routes, no new models or placements. The observer now labels any existing shot/port/gallery/test argument as `native_main_scenario`, not `native_main_play`. Those receipts cannot pass the existing active stage; no convenient developer scenario is disguised as actual gameplay. If a screenshot is actually produced by the existing scene it is hashed in the session receipt. Interactive receipts are still required for active processing.

Each external session keeps native capture, logs, original receipt, actual current source/engine, observation counts/bytes, elapsed wall time and optional measured sampled process-tree RSS upper bound (not unique memory, not GPU RAM). Existing batch event timing gives actual peak concurrent worker overlap and per-job elapsed time; candidate byte sizes, mesh statistics where supported, source/quality result and immutable receipt IDs are preserved. Missing measurements remain missing; no commercial quality or physical-device FPS is inferred. No active capture or 24h execution is claimed solely by source creation.

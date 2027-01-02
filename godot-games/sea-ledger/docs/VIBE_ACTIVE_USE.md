# Godot-only active-use Vibe staging (developer opt-in)

**Do not run the Roblox producer to decide what Godot uses.** This path does not place any asset, rewrite an existing model, register/export a Roblox asset, change a save, add a build check, or activate a staged model. Unobserved, hidden, ambiguous, rejected, or unsupported items are held. The existing Godot shared-native sync/review path remains separate.

## Existing runtime bindings audited

- `scripts/main.gd` builds the world from the current port kit, places existing shared town/naval objects and Growth offsets. `asset_manifest.json` is package inventory, not proof of a visible model. A hidden legacy plaza, unused house, or future landmark is not eligible.
- `scripts/human.gd` instantiates `assets/people/human_{m,f}.glb`; each body has clothing/appearance meshes, some hidden. Capture records only visible mesh source surfaces, not every wardrobe mesh. Attachments and weapons are outside this visual-material pilot.
- `scripts/good_icon.gd` resolves the actual good selection: dedicated Godot `goods3d_glb` first (including existing city liquor aliases), shared cargo fallback only when that model does not exist. `scripts/model_view.gd` shows an actual rotating 3D instance in a visible SubViewportContainer. A catalogue row or 2D thumbnail is not proof.
- `scripts/beast.gd`, `scripts/hunt_view.gd`, and `scripts/fishing_view.gd` instantiate current selected animal models. Camera-visible native meshes are observed; historical, rejected, or merely present files are not inferred.
- Ships, character rig, clothing, cargo, animals and visible landmarks are captured from existing actual GLB scene paths at runtime, not guessed from filenames or source registrations. Procedural geometry with no GLB source is reported un-attributed and never fabricated into an asset.
- The separate `sync_shared_assets.py --godot-native-active` and committed `data/native_vibe_receipts.json` route controls legacy generated shared GLBs. This tool records any shared runtime observation but reports its exact native receipt status; even an APPROVED shared model stays managed by sync, never a second activation path. Existing HOLD records do not become PASS.

## Run a real native observation

Run from a clean checkout with existing assets imported and exact Godot 4.3. Use a disposable OS user-data profile (on Linux `XDG_DATA_HOME=$(mktemp -d)`), not a real player's profile. Main-game no-save mode is set before loading. Start the game normally, use the existing screens/ports you want to inspect, and then close it. Do not create a new placement or open an unused asset for approval.

```sh
commit=$(git rev-parse HEAD)
receipt=/tmp/sea-ledger-active-$commit.json
XDG_DATA_HOME=$(mktemp -d) godot --path godot-games/sea-ledger \
  --script res://tools/vibe_active_capture.gd -- \
  --source-commit="$commit" --active-use-receipt="$receipt"
```

Capture runs only when explicitly requested; normal game/build startup has no observer. The receipt contains active visible GLB path, exact raw bytes SHA256 and size, observed source node/surface/material names, and engine/commit scope. It samples native camera frustum and UI visibility; this is conservative and **not pixel-level occlusion proof**. Full-screen world overlays are excluded; a visible item preview SubViewport is supported. Missing raw bytes (e.g. export-only package), un-attributed procedural meshes, hidden controls, and offscreen models are not eligible. The optional explicit fixture mode is never accepted by production staging.

## Automatic review-only processing

```sh
python godot-games/sea-ledger/tools/vibe_active_stage.py \
  --receipt "$receipt" --out /tmp/sea-ledger-vibe-stage-$commit --dry
```

Remove `--dry` only to write new candidate GLBs and a manifest into that **new external** review folder; the game checkout is never edited. Exact Git checkout/observed source SHA and known original licence evidence are mandatory. Direct approved project-original goods currently apple, potato, milk and gum_arabic have exact adopted sidecar SHA and source-document evidence. Direct humanoid, ship and beast paths retain explicit original source documentation; other goods/animal/ogre files are held pending per-file original licence/review evidence. Existing shared generated assets stay with the native shared gate above. No permission is invented from a filename or Vibe output.

Only exact visible original source materials are eligible. Runtime overrides, ambiguous node/material identities, or materials also assigned to unobserved/hidden nodes are held. The processor reuses only neutral GLB image helpers from existing Vibe code; Godot preserves original glTF material factors, unlike Roblox color-factor handling. It can reduce oversized base textures to 2048px. An optional `--soft-normal-review` on eligible goods/ships derives a subtle normal only if the original has none, and remains REVIEW_ONLY. Existing normals, geometry, nodes, mesh topology, skinning, animations, accessors, original buffer views and entire original binary are verified unchanged. A compliant existing material is NO_CHANGE rather than an invented improvement.

Result statuses: HOLD (missing/unknown identity, rights, hidden or no exact visible material), NO_CHANGE, or REVIEW_ONLY (candidate only). Never use this manifest to replace a runtime resource automatically; actual Godot in-context before/after PC/mobile visual review and exact source receipt are required for adoption through a separate reviewed integration. No new assets/placements are generated by this work.

## Verification evidence (developer fixture, not live game)

Exact current adopted Apple GLB (source SHA256 `a08c344f36745bb0fe4acb360a7fc5b158202b68d0c09607c24794bc7c70e867`) loaded using current exact `GoodIcon.model_path("apple")` and `model_view.gd` in Godot 4.3 native X11. Visible, hidden and offscreen copies: 3 samples, exactly 6 source meshes ×3 =18 observations; hidden and offscreen contributed none, 6 procedural pedestal observations excluded. Six source materials mapped exactly, existing Apple is NO_CHANGE (no unnecessary processing). Synthetic missing-normal test on an isolated copy produced review candidate with identical geometry/accessors/binary prefix; shared-with-hidden material and wrong material-name cases excluded; 4 out-of-scope paths rejected; fixture receipt rejected by CLI. No game asset, real save, registration, production manifest, or actual device build changed.

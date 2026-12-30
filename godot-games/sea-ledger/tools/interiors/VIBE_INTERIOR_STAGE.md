# Optional Vibe canonical interior staging adapter

The existing `interior_producer.gd` is unchanged. This adds the missing bounded,
single-site, noninteractive producer entry point. The active game, site catalog,
placements, save data, rewards, runtime build, CI, and schedules are unchanged.
Only three previously authored profiles are eligible: Lisbon navigators' room,
Antwerp cabinet, Falun mine. The exact current `data/explore.json` ID/port and
committed source blobs must match; no new sites or arbitrary input geometry.
Optional `--atlas` reuses the established exact CC0 game atlas hashes and rights
documentation; default remains procedural.

From a committed game checkout, for one external staging directory:
```sh
python3 godot-games/sea-ledger/tools/interiors/vibe_interior_stage.py \
  --site antwerp_cabinet --lod both --out /tmp/sea_antwerp_stage --timeout 120
```

The fixed local Godot executable creates each requested LOD through the existing
producer, checks current aisle/floor/wall/door evidence, packs a standalone
script-free compressed PackedScene, reloads it, verifies mesh arrays, collision
geometry, material scalar and readable texture data hashes, and saves one receipt
with exact source and candidate SHA-256. External dependencies are refused.
The shared 1–300 second budget stops only its own child process on timeout.
No network, paid model, scene activation, new content placement, or automatic
visual approval. A successful stage is `REVIEW_HOLD`, not a production asset.

The receipt and candidates stay in the requested external directory; no binary
is added to Git. Repeating the same request with the same stage path and source
identity reuses verified candidate bytes, no new Godot execution. Unrelated catalog
content changes do not invalidate an otherwise identical canonical record;
the full committed catalog digest is still recorded/proven on each run. Dirty
source, changed site, invalid atlas, missing/altered candidate, incomplete or
failed stage are held without overwriting. A future changed recipe or explicit
retry uses a new stage path. No additional scheduled run or mandatory check.

## Actual bounded fixture evidence (2026-12-29)

Installed Godot **4.8.stable.official.6b1d9928d**, headless isolated fixture.
Exact existing producer Git blob
`ee4cb2ffbf2fd3016acb6cce2005abdb84e85e02`, exact existing project settings, and
the three canonical site records copied from main into a **subset catalog in a
disposable Git repository** (not a whole game or source-commit attestation).
Antwerp cabinet, procedural mode, PC and mobile packed then reloaded:
- PC: 5,232 triangles, 12 meshes, 30 collision boxes, 12 material scalars,
  30/30 readable texture slots identical; packed 16,154,888 bytes.
- Mobile: 3,600 triangles, same mesh/material/texture-slot/collision coverage;
  packed 4,057,370 bytes.
- Both: 100 aisle samples clear, 67 supported props, wall/floor hit and door
  clear before/after, zero external dependencies, exact full fingerprint equality.
- Duplicate same key reuses candidate SHA-256 (both); unrelated committed
  catalog change reuses same key; dirty catalog and wrong site/port fail before
  creating output. Four guard scenarios passed on real CLI.
- Observed candidate SHA-256 PC
  `f9ddd5f5eafd1182b69f6d774dfd1b8d33d891202972ebf7441b6aef37e78d3c`,
  mobile `c176ad6b7ff8a1df3949f5465912f3e1501928f509bf000b7386b6b4cc983751`.
  Packed output digests may vary by engine/serialization instance; the cache
  verifies the exact retained bytes and native fingerprint, not an invented
  cross-engine reproducibility claim.

The existing producer's prior 4.3 source-only proof remains unchanged. This
new pack/reload adapter is not yet run on 4.3 or with atlas mode, real rendering,
Android, actual port exploration, or gameplay. No visual/commercial claim.
The standalone entry point can be registered later by the common Vibe dispatcher
without changing existing use of interiors; no schedule was added here.

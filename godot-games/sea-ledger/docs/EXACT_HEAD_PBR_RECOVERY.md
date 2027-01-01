# Exact CC0 head material recovery (opt-in candidate, V1)

This is a standalone Godot 4.3 utility, not game integration, an avatar approval, or a new asset. Only the exact female and male owner-ledger head GLBs are supported. No source asset bytes accompany this proposal. Do not include this helper in a public export until approved raw asset paths, source ledger and render testing are reviewed.

## Source/rights

- Owner's existing source ledger: `hans1177/jaewoon-games:roblox-games/mare-essentia/assets/SOURCES.md`, blob `c043d022c8d30ed3e6a387bdc6fbcbf301c0fc05`. `assets/people/head_f.glb` and `head_m.glb` are listed with Quaternius Universal Base Characters CC0-1.0. Owner intake commit `1642375c57603e63254d4e822a4570287bd2ffdd` (#13253) lists the exact upstream URLs for both files in their historical sidecars.
- Pinned source conversion: [Yourssugar/A.C.EON commit 007983760f3a7490e3c37eecebf1043193284e89](https://github.com/Yourssugar/A.C.EON/tree/007983760f3a7490e3c37eecebf1043193284e89/games/aceonium/assets/char). Both GLB Git blobs match the owner ledger (female `c6bbfda3b7adc07e962789406813bba7fabca965`; male `833278b78b88e1098fe25c3a38bafb528b45478a`).
- Source license [LICENSE.txt](https://github.com/Yourssugar/A.C.EON/blob/007983760f3a7490e3c37eecebf1043193284e89/games/aceonium/assets/char/LICENSE.txt), blob `d5625275ef3536a092760a5761e2b0af7768f573`, explicitly covers these CC0 model, textures and animations and texture-less GLB/WebP split. [Official Quaternius pack](https://quaternius.com/packs/universalbasecharacters.html).
- Exact [avatar.js](https://github.com/Yourssugar/A.C.EON/blob/007983760f3a7490e3c37eecebf1043193284e89/games/aceonium/js/avatar.js), blob `0e99cef89901ef295fc1bc9f3f983d6a44503dad`, maps material names to texture families, roughness green channel, and optional original tint palette. `sizes.json` blob `87ab0c491be2f9c12434686a478f205296897cfc` corroborates all 12 exact WebP source byte sizes. The helper pins each raw SHA256. These are exact upstream converted 2K maps (eyes 256), not a claim to possess the original raw artist 4K maps.
- No visual appearance customizations beyond recovered source maps. Original shader/scalars are retained. Default keeps existing source material color unchanged, and the optional explicit source-palette flag enables only the pinned source default tint, not an arbitrary new skin/hair color.

## Manifest contract

Application-controlled configuration only. The helper accepts exact raw paths within res://approved_cc0/ only (no absolute paths or traversal). **Never pass paths gathered from an avatar UI, untrusted user input, network messages, or arbitrary user files.** For integration, an approved intake process would populate a fixed, build-controlled allowed directory including exact files; verify each file against the pinned SHA before export. Resource paths below illustrate a private fixture; they are not currently installed game paths. Raw GLBs and WebPs must be retained and exported deliberately if using this path-based method; ordinary Godot imported-resource-only export is not sufficient. Missing raw data fails closed.

Female:
```gdscript
var manifest = {
 "gender": "female",
 "source_commit": "007983760f3a7490e3c37eecebf1043193284e89",
 "original_path": "res://approved_cc0/original/head_f.glb",
 "prepared_path": "res://approved_cc0/prepared/head_f.glb",
 "maps": {
  "shf_color": "res://approved_cc0/maps/shf_color_2k.webp",
  "shf_normal": "res://approved_cc0/maps/shf_normal_2k.webp",
  "shf_rough": "res://approved_cc0/maps/shf_rough_2k.webp",
  "hair2_color": "res://approved_cc0/maps/hair2_color_2k.webp",
  "hair2_normal": "res://approved_cc0/maps/hair2_normal_2k.webp",
  "eye_color": "res://approved_cc0/maps/eye_color_2k.webp",
  "eye_normal": "res://approved_cc0/maps/eye_normal_2k.webp"
 }
}
var result = ExactHeadPbrRecovery.new().load_recovered_head(manifest)
# Only after result.ok does caller own detached Node.
# Caller must free it or add it to tree; no existing avatar is replaced by helper.
```

Male: set gender to `male`; both filenames `head_m.glb`; replace all `shf_*` with `shm_*` and `hair2_*` with `hair1_*`; eye maps identical. The exact female/male imported material names and original/prepared source SHA and runtime geometry fingerprint are in `SOURCE_HEADS`. A prepared GLB is the exact privately measured normalized-short POSITION/NORMAL conversion of the original required for Godot 4.3; no original BIN byte changed, no skin/mesh topology/UV/animation changes. Different conversion outputs fail closed. No alternate skeleton is retargeted.

## Actual validation and limitations

- Official Godot 4.3.stable Linux exact import build `77dcf97d82cbfe4e4615475fa52ca03da645dbd8`; do not assume binary layout/import signature applies to other versions/platforms.
- Actual fixture 182/0 checks: both genders, default and source-palette variants, exact 3 surfaces and role maps, source untouched, duplicated per-instance material, no shader scalar changes, dimensions and channels, after override import digest, altered-bone-rest digest mismatch, wrong and missing original/prepared source, unknown gender/revision, missing manifest, missing/wrong map for every role, extra role.
- Instrumentation in a separately copied debug script localized all four dummy-headless `mesh_get_surface_count` warnings to fixture cleanup (BEGIN_FREE/END_FREE), after successful source import and override steps. Not a claim of engine-console error free or real GPU/game rendering. No game launch, wear, registration, release, male-body rebind, hair attachment or historical production approval.
- The earlier before/after image was offline Blender using exact Godot sampled geometry and pinned source texture/palette. This helper does not recreate that image or install any hair.

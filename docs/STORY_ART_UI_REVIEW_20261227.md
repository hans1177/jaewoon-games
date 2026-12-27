# Story art A/B/C UI review handoff — 2026-12-27

**Review only.** This document and the sibling `STORY_ART_UI_REVIEW_20261227.patch` are inert documentation; they make **no changes to game runtime files**. Do not merge the patch into active code until supervisor approval and the validation below. See collaboration board #20742 comment 8111193705.

## Exact pinned source and candidate

| File | Original Git blob | Candidate Git blob |
|---|---|---|
| `godot-games/sea-ledger/scripts/story_scene.gd` | `287991a36ee9192db82042b7a0a0380e9a245602` | `50a5714bf4987cf4ab917fe2cfb39218fe728b82` |
| `godot-games/sea-ledger/scripts/post_ui.gd` | `5bba4b2854b985f2a6a8509a18a6c44421e24bee` | `e4a39f762260c591ed365e1a1af86d2a6583cf17` |

Both original blobs were fetched from current main and confirmed unchanged on the review branch. The patch is a unified diff of their **complete exact source files**, not a fixture script. Original StoryScene card reward path and all static story factories (including debt/history/event) retained; full PostUI quest, work, family, note paths retained unchanged. No mock state, synthetic data, fake card functions, or test harness appears in the diff. Applied in a private two-file temporary tree: `git apply --check` successful, `git apply` successful; byte-for-byte comparison with both reconstructed candidates and candidate Git hashes above passed. This is a static patch-application check, not a compile of the full game.

Before a supervisor-approved application, verify:
```sh
git hash-object godot-games/sea-ledger/scripts/story_scene.gd
git hash-object godot-games/sea-ledger/scripts/post_ui.gd
git apply --check docs/STORY_ART_UI_REVIEW_20261227.patch
# Only in a separate reviewed implementation branch, after checking the exact input hashes:
git apply docs/STORY_ART_UI_REVIEW_20261227.patch
```
If either blob changed, review/rebase manually; do not force apply. No CI or merge policy changes.

## Scope

- A: `opening_ui.gd` blob `b4b393eb6593f8302e4143d617cc955767046f51`, exact `family_spec` 254–264 already references dawn + six holds (#22340). Choice prompt reserve, mobile icon-choice row height 44→52 logical, bottom anchored panel, chosen family's icon displayed in a small framed detail after selection rather than enlarging all six. Existing option index, choose callback and result story pages preserved. The selected detail is only an existing `res://assets/house/hold_` icon.
- Shared B/A scene: preserve .52-height illustration-safe early text panel; long text reads via explicit paging/scroll before continuing. For final text-only page use max(existing, 36% of viewport) panel to leave art visible and avoid button eating body; if still overflowing, final button disabled until bottom. Mouse wheel/touch-drag handlers; page hint localized in all four languages; no body shrink. Remove old choice child immediately before deferred freeing to restore panel minimum size. Existing face, mood, art, audio and story callback retained.
- C: `_paper` checks father-only `sel.k == "f"` and `ResourceLoader.exists("res://assets/letters/paper.webp")` before original tier art path/fallback. No other mail types' paper altered. Father watercolor 80→104 logical mobile only; father response buttons 42→52 logical mobile only. Original text, reply IDs, flags and save logic untouched.

## Actual isolated engineering evidence

Godot 4.8 stable compatibility renderer llvmpipe. Existing full UISkin `e932180f43dea53eccc37e51e3b463e7e7815675`, exact i18n `1ae8cf4e91c36a25b71082edfce8a6808f764d5c`, actual fonts, exact JSON/text/asset bytes, exact relevant production scene methods. Isolated mock state, Sfx, and unexercised card path; draft translations #22324/#22328/#22330 rather than asserting current main translations. Rendering fixture included a separate draft post box background; it is not included in this patch. Full game and native Android/PC builds not run. Physical phone resolution simulation 800×360, project canvas-items expand and main content scale 1.7 yielding 941×423 logical, physical 0.85 logical pixels. Desktop 1280×720. 21/21 A/C draft WebP Git blobs checked byte-identical against #22340 head 07f7040c, #22344 head 6fdd096f, #22335 head 719de95a. A hands/letter sketches retain real alpha. Dawn and paper fully opaque.

| Check | Baseline / observed | Candidate |
|---|---|---|
| A 6 choices, 4 locales × PC/phone | phone 44 logical (37.4 physical px), EN PC prompt body34/content40 | 8/8 screen layouts, 48 controls; mobile 52 logical (44.2 physical px), prompt full 40/40 PC, 27/27 phone |
| A selected icon detail | only 72/40 logical icon cap PC/phone | actual result page detail 180 logical desktop, 160 logical/136 physical phone, frame bottom restored |
| A English dawn | PC body117/content160, phone66/108, latter unread text hidden | actual page step scroll43 PC /42 phone, story index remains 0 until read; Korean scroll3 PC/15 phone |
| B last text pages | board isolated baseline 14/14 content > visible body | 20/20 selected sample tests reach all text, final gate and panel bounds. Fisher_0/noble_2 across KO/EN/JA/ZH and both sizes; merchant_2/noble_0 EN across both. Worst EN noble_2 phone remaining scroll22: disabled Keep at 1/2 → one page step, same chapter, Keep enabled at 2/2. Corrected indicator rerender PASS. |
| C paper/illustration path | new paper not referenced by current post UI, generic fallback | 13 letters ×4 locales ×2 layout branches ×3 resource assertions=312/312 PASS (sketch exact, father paper exact, non-father fallback). Actual F5 renders 8/8 across four locales/sizes; sketch104 logical, reply52 logical phone. |
| Actual representative contrast | font colors vs rendered background samples, not every pixel | p05 cream/dark plate13.39:1; ink/new paper PC10.54:1, phone10.62:1 |
| Patch apply | exact full source original blobs | exact patch dry apply and candidate byte match |

Private actual rendered screenshots preserved for owner review (not a published build): Korean choice PC/phone, English framed selected compass PC/phone, English PC and Korean phone father letter, English phone dawn before/after pagination, English phone B Keep disabled/enabled. Parent already has Library IDs; no private file links or raw environment paths in this repository.

## Remaining validation before production

1. Supervisor approval for actual A/B/C art and 4-language translation PR sequence; merge dependency art/translation drafts in controlled order. This review draft does not merge them.
2. Apply in an isolated full-game implementation branch and run actual game in target Godot 4.3 Windows/Android/Web. Existing actual 4.8 samples are not full-game proof. Check portrait and non-art story formats, long generic choice prompts, reward path, first/last page progression and keyboard/controller interactions. No new mandatory CI.
3. Explicitly verify actual input-device emulation (project enables mouse-to-touch, device touch may also synthesize mouse events), touch drag and click-release deduplication, direct native scrollbar thumb changes updating final gate, and accessibility focus of both chosen and final buttons. The 20/20 B checks call the actual scene's paging method in fixture; they are not physical touch-device tests. Prior focused 4.3 input experiment verified wheel/touch paging but not this full game integration. If direct scrollbar/emulated duplicates are found, connect scroll-value update to gated-state refresh without switching pages and filter emulated duplicate events before enabling production. Do not count this review patch as resolving those unverified paths.
4. Check very small mobile layouts (<800×360), long translations and exceptional story branch choices; 44px physical target established for the tested 0.85 scale only. For narrow scaling recompute target minimum from actual scale. End-page 36% panel applies to no-face final pages; verify other formats where art is absent before merge.
5. On actual multilingual UI, migrate the local `MORE` dictionary into existing UI CSV only if supervisor prefers centralized localization, keeping the same visible strings; ensure future source changes do not remove gating. No source, runtime, CI, economics, rules, save data, or published build changed by this draft.

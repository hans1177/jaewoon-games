# Market popup mobile layout — HOLD, baseline reproduced, candidate not yet rendered

Source ddf9a35269b6 release market_ui.gd blob 28c99cf3ca4bc140231511e2459f7406245b0f32; current main d130a9046671e1a3323156e81a5128685a690513 market_ui blob 9d9d3c904dedf0e273f897c510ee487744efbccc. Both exact _popup and _detail_into method bodies identical. Fixture extracted the exact two methods and helpers, actual release UISkin (e93218...), L (1ae8cf...), GoodIcon(366311...), model_view(551f46...), ports data(167b054...), goods_info_i18n(b1d1bd...), ui.csv(27db346...), glossary(e7741df...), fonts, button skins, frame and actual selected fallback PNGs, no unavailable shared 3D build models. GameState price/quantity/cargo explicitly synthetic transaction-free; not a full game/actual phone device.

Godot 4.3 stable official 77dcf97d8, real Xorg/Mesa llvmpipe renderer; 800×360, actual current main mobile content_scale_factor=1.7, logical viewport 941×423. Native baseline EXIT0.
| Locale | Actual selected source item | Out-of-bounds buttons |
|---|---|---|
| ko | b_venice_fine_glass | Haggle rect x255.64 y387.69 w624 h52 (bottom 439.69 >423) |
| en | b_bordeaux_vintage_wine | Haggle x255.64 y412.69 w624 h52 (bottom464.69) |
| ja | b_london_cloth_wool | Sell x794.64 y290.69 w215 h60 (right1009.64 >941); Haggle x255.64 y387.69 w754 h52 |
| zh_CN | p_marble_carving | Haggle x255.64 y387.69 w624 h52 |

28 baseline buttons measured, five beyond viewport. Original mobile quantity and buy/sell share HBox (minimum 624 logical px; JA grows754), no scrolling detail. All seven button native minimum physical heights >=44 in this fixture; issue is visibility, not minimum touch size. Godot warned CSV translation importer expected4 locales at HR_NATION_TIP (runtime custom CSV reader still loaded tested keys) and llvmpipe VSync unavailable. Do not interpret as candidate tests.

Proposed narrow patch in market_ui.gd: existing mobile parchment UISkin page (less margin), wrap product title, separate facts scroll from fixed title/close and fixed quantity/haggle and buy/sell rows. Prices/owned/basis/discount before description; preserve actual labels/localization, existing quantity bounds and callbacks, buy/sell/haggle rules, market scroll reset, PC layout branch. No economy/data/assets/CI changes.

HOLD: candidate native process creation failed with exec-server transport disconnected / recovery timed out45s; environment offline. No candidate screen or passed test. Before merging supervisor must rerun same 4 locales PC1280×720 and mobile800×360, check all7 controls entirely onscreen and physical >=44, no overlaps/clip, description scroll and callback behavior including disabled haggle/locked goods and larger totals. Confirm desktop pixel/layout unchanged and full game integration. No claim of finished UI.

## Recovery and scoped native PASS (14:48 KST)

The previous HOLD was resolved for this specific fixture after cloud reset: official Godot4.3 ZIP checksum verified (SHA512 fd52bb4ba8acc30ca5accd1c566d470ad7282f891ccc0995dfafabcf92bcf76280ce182bf9d80ebd885f3ed2165d01e1fc3f2928436b15498dfbd98656c2a45a), executable SHA256 6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd. Recovered the actual release source UI methods, fonts, 4 selected fallback images, button skins/frame, source-derived exact 24 UI translation keys and 4 commodity names, exact 4 commodity records and relevant produces/demands for all 181 ports. Full original CSV/raw source failed after retries; selected subset preserves those exact tested values. Original baseline metrics exactly reproduced. No candidate source change after draft b9c31ac27d174278905fbf024130306b39eb3347: candidate market_ui.gd blob052b25eefd9e0bd9f2b7bee1bfef9a7e18f4e96f.

| Size | Before | After | Min physical button width or height | Overlap |
|---|---|---|---|---|
| 800×360 | 23/28 inside | 28/28 inside | 44.25532 px both | 0 both |
| 1280×720 | 28/28 inside | 28/28 inside | 52px both | 0 both |

4 invocations EXIT0, 16 actual raster screenshots. PC before/after RGB pixel difference bounding box None in all 4 locales. All 16 paired synthetic buy/sell call payloads equal at both sizes, Japanese requested3 buy3/sell2 (owned2), others buy3/sell3. No state mutation because fixture intercepts calls; full economy remains untouched. Candidate action rows and price/basis/discount visibly accessible at initial scroll (actual scrollbar visible); scroll gestures/end-position and locked/disabled cases not exhaustively exercised in this run. No full game, published build, mobile device or 3D cargo integration verification.

Actual native screenshots: KO before libfile_92494bf399cc8191aa54e52c646d86a5 / after libfile_26f86657ed3c81919612c26aafd646e8; JA before libfile_050c5d323db08191b336c44df38d2cc0 / after libfile_1a7d647fada88191a1b0d11ce38623cd; EN before libfile_7589172ac0ac8191aa8830d2374653e1 / after libfile_1154970ee4888191b329bda53c523f81; ZH before libfile_cfc922100ae481919a484d53bb416f7b / after libfile_0db7d9db3b9481918961b62baadb2cdb. PC KO before libfile_aa26b792597881919cdecb9b09781474 / after libfile_785e196554408191bf8917311446a3ed. Metrics phone before libfile_c5c41405972c81919b17f6ab3c4d8f68 / after libfile_aaeb6bc8cd5c81918e617c29dbb1c5fd; PC before libfile_b073d4c71e388191b4e3eadfc35f5b7c / after libfile_b5cc436ab3808191b061d8b6fcb75f28. Fixture driver libfile_efacaa9f99588191a49e92d9476b5a4e.

Supervisor review and full game integration remain HOLD. No source merge or new CI.

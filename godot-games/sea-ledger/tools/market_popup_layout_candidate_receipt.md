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

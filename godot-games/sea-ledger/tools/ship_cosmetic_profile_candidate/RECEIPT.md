# Non-functional ship appearance profile candidate — review only

Pinned main 99a5444d5a25a6116676bb5cffcfa92bb3f59c0c. This is a source-only, read-only review recipe, not a game feature or implemented visual change. No new save key, game rules, live asset, CI, or runtime script changes.

## Exact coverage
- 51 ship catalog requests; the existing model selection map resolves 42 import IDs (nine catalog substitutions). All 42 GLB import metadata resource paths exist; this does not establish 42 distinct binaries or current runtime viability.
- Previous source role manifest draft #22289 head 1d2310211cfe35038bd2e36695904a024bdecf25, blob 19faac84375db825f3d66d491d5b9baf8970da97. All 18 distinct source GLB blobs still match pinned main exactly. Only 14 are among current resolved model IDs, covering 23 of 51 requests. 110 named hull/deck/rope/cloth candidate surfaces. Other 28 resolved/request IDs are HOLD.
- ship_feel.gd a3e6e0b7410eebb742bc0e36756973458c1a3b73; main.gd 2a73abb1bccceeee788a2a0375af5010b32cd8ab; ship_paint.gd f821c239b27a8e5a6ca01dd8132f19a3874ca142. Existing sailing appearance construction is keyed on current ship ID with default skin values. No independent persisted cosmetic appearance was found. Existing battle decorative visuals are not changed.
- Default is as_original/no operations. Explicit restored or voyage_worn review choices return deterministic surface treatment intent only if exact source GLB hash matches. Mixed, unreviewed, inactive, ornamental, flags and unknown surfaces are preserved. A source hash mismatch or unknown model fails closed. No automatic fallback overrides. The plan changes neither geometry nor materials itself.

## Verification
104 local read-only checks passed, exact downloaded current Caravel/Carrack/Nau GLBs. Their candidate node, mesh, primitive and material identity matched actual default scene reachability. Caravel 8, Carrack 9, Nau 2 reviewed surfaces; alias frigate resolves to Carrack without claiming distinct art. Deterministic cache and distinct explicit profiles verified; default all 51 no operations; exact source unchanged. See test_receipt.json. No runtime model rendering, visual quality, game refit, integration, or commercial completion claim.

Use locally: python ship_cosmetic_profile.py caravel --source /path/to/caravel.glb --profile voyage_worn

Next safe review: supervisor selects an actual named surface treatment, verifies native rendered appearance with the exact model and separate unchanged game state, then decides on integration.
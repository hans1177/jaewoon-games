# Godot native cargo material profiles (review-only)

```bash
python godot-games/sea-ledger/tools/goods3d/cargo_material_profile.py --profile gum_arabic_original_v2 --source /local/exact/gum_arabic.glb --out /outside-repo/new-review-directory
```
The fixed profile validates exact existing Godot cargo source SHA fe3fad97557ed2948b232cc8b85454ffa2d265487f9b19a9edf9e6e6eb715d0b, four explicit author resin material names, and preserves all geometry, UVs, existing normal/roughness maps, material names, scene and original binary bytes. Only appends 4 base-color texture images from existing texture data (muted varied amber rather than bright artificial orange), leaving original source untouched. Unknown source/profile stays HOLD. Not a blanket recolor or new placement. No third-party geometry, no new CI, no automatic activation. Dependencies NumPy/Pillow.

Actual isolated Godot4.3 existing ModelView at 360 and150px compared exact original and candidate using same camera/angle; first paler draft appeared washed out and was rejected, V2 retains warm amber variation and improves fluorescent orange but original faceted basic geometry remains. Commercial review HOLD, not active full game. Source catalog has existing gum_arabic good and native exact model lookup; only isolated actual ModelView proof, not captured full game route. Actual screenshot internal Library review supplied. Future profiles require exact source, material-specific rules, before/after evidence and human visual review; no silent change to current production.

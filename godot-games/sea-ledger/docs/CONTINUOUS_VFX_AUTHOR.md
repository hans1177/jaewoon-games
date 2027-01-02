# Continuous visual effect authoring
This visual-only environment family is complementary to the existing one-shot skill author (shared numeric validation, independent catalogs). No changes to Voyage weather, days, event RNG, movement, rewards, stats, controls, terrain, or weather probabilities.

```sh
python tools/continuous_fx_author.py --list
python tools/continuous_fx_author.py
python tools/continuous_fx_author.py --source my_continuous_effects.json --output data/continuous_fx_presets.json
```

The deterministic schema-1 author supports 1–3 layers per semantic preset. Independently choose shape (streak/veil), procedural alpha texture (rain taper/soft irregular mist), color/opacity, trajectory (fall/drift), emission depth distribution, lifetime/speed, width/height, projected direction, fade windows, desktop/mobile/minimum/reduced counts. Parameters are finite and bounded. Shader animation uses deterministic instance data and GPU vertex animation, one camera-local depth-tested MultiMesh per layer, no per-particle CPU nodes or full-screen postprocessing. Camera frustum parameters update only on meaningful changes. Reduced motion displays a sparse stationary version, with no flash pulse in the existing cinematic lightning. Existing authored lightning sequence/sound is otherwise unchanged.

Actual routes:
- Local harbor and walking/port cinematics use existing day's rain/storm state.
- Manual sailing uses the exact departure weather snapshot already supplied by map UI, including rain and storm, and subtle wind-carried spray under head/tail. Clear/calm show no invented fog or rain.
- Existing battle rain/storm/fog and explicit storm cinematics use their real authored look. The old battle-only tiny CPU rain is replaced by the same renderer; no double emitter.
- Story-specific authored fair scenes retain their own look. Title and 2D map hide these 3D effects. Indoors and other independent viewport activities retain their existing visuals.
- The map's textual forecast and discrete fog event are not changed into a new forecast or an invented sailing encounter.

The prior LocalWeatherVisual only set sky/light/fog/ocean at the port; manual helm called Cinema but never built the separate SeaScene rain. This fixes the missing visible rain route without weather rerolls. It does not introduce snow or windstorm forecast states that do not exist.

Budget at current defaults (desktop/mobile/minimum/reduced): rain 230/128/60/16, storm 307/171/84/18, fog 11/6/3/3, head 6/4/2/1, tail 5/3/1/1. CPU render nodes ≤3. Visibility and density are tested in representative Godot 4.3 Compatibility software-rendered scenes, not a physical Android FPS benchmark or full game screenshot. A native isolated actual main callback fixture verified arrival/port/helm/cinematic/clear/UI transitions; fresh actual shipping APK and full gameplay remain pending. Review image under tools/skill_vfx_review is excluded from export. No new CI gate.

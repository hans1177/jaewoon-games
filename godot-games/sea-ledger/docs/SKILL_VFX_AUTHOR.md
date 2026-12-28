# Godot-native skill VFX authoring

The game already has bespoke visual effects in sea_fx.gd, reveal_fx.gd,
coin_fx.gd, work_view.gd and individual shaders, and independent audio/icon
tools. Those existing routes remain intact. This helper is for visual-only
semantic skill event presets, not a game-state or reward system.

## Generate a preset catalog

```sh
python tools/skill_fx_author.py --list
python tools/skill_fx_author.py
python tools/skill_fx_author.py --source my_visual_presets.json --output data/skill_fx_presets.json
```

The Python standard-library compiler emits a deterministic schema-1 catalog.
Its default source has three real events: `work.plant.contact`, `work.tend.contact`, and `fish.net.haul`. Custom sources
follow the shape of DEFAULT in tools/skill_fx_author.py: event name, actual
minimum/perfect result thresholds, duration, reduced duration, range, rise,
and up to four layers of independently colored leaves, slivers, tapered 3D
droplets or irregular foam fragments. Each layer may use drift, gravity fall,
splash arc or low skim motion. Per-layer
count, perfect extras, scale range, drift/rise factors, mobile/minimum size
multipliers, perfect-only and
reduced-motion counts are authorable. It refuses unsupported shapes and
profiles outside the finite visual budgets (6 minimum / 12 mobile / 24
desktop / 4 reduced max particles). New preset names do not automatically
connect to game actions: attach an authored preset only to its real event.

## Runtime

`SkillVfx.spawn(parent, local_contact_position, preset_id, actual_quality,
mobile, gfx, reduced_motion, seed)` creates a finite, deterministic visual-only
Node3D. Geometry and material are shared. Each layer has one MultiMesh;
there is no node per particle. The node frees itself after its configured
duration. The caller's random-number state is unchanged. No input, reward,
save, audio, damage, technology, or skill-unlock state is touched.

The integrations use existing actual results, not an invented success:

- Farming plant: _judge calculates existing quality, then _effect executes
  after the existing 0.62s hand-contact timer. Successful quality >=0.6 has
  drifting leaves; actual perfect >=1.0 adds restrained gold slivers.
- Crop tending: the existing 0.30s watering contact calls _wet and now
  optionally adds gravity-falling droplets and perfect-only low foam. A
  miss emits no success VFX; existing moisture/crop behavior remains intact.
- Net haul: only after the actual recorded non-final net haul, actual quality
  >=0.5 produces water droplets/skim foam. Perfect increases subtle density;
  a partial/torn net uses its real half-quality, not a perfect reward.
  An empty net emits nothing, the existing final deck reveal stands alone,
  and the separate spear path is unchanged.

Existing dust, splash, crop, HUD, controls, result counters, save and
economy logic remain unchanged. Graphics modes select device density; the
water presets also have bounded small-screen size multipliers. Either
existing reduced-motion setting uses stationary fading accents (no travel
or rotation). The JSON uses the existing data export filter.

## Review

Run the current authored game event rather than a mock unlock. A successful
contact, ordinary success, failed contact, before-contact state, cleanup,
mobile/minimum density, and reduced-motion behavior should be distinguishable.
The isolated actual Godot 4.3 callback fixtures validated the original
plant and watering timing, net complete/partial/torn/empty/final/spear
state equality against the unmodified _haul, and native shape/trajectory
profiles. Software-rendered screenshots used actual rice geometry/shader
and a representative simple water stage. Full live field/ship and real
device FPS remain unverified. This is not a new CI gate.

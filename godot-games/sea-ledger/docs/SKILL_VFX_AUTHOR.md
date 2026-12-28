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
Its default source is one real event, `work.plant.contact`. Custom sources
follow the shape of DEFAULT in tools/skill_fx_author.py: event name, actual
minimum/perfect result thresholds, duration, reduced duration, range, rise,
and up to four layers of independently colored leaves or slivers. Per-layer
count, perfect extras, scale range, drift/rise factors, perfect-only and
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

The first integration is the existing farming plant result: _judge
calculates the existing quality and calls _effect after the existing 0.62s
hand-contact timer. Existing dust/crop animation is unchanged. Successful
quality >=0.6 has drifting leaves; actual perfect >=1.0 adds restrained
gold slivers. A miss emits no success accent. Existing graphics settings
choose density; either existing reduced-motion setting uses static fading
leaf accents (no travel or rotation). It does not change the old dust
behavior or other scenes. The new JSON uses the existing data export filter.

## Review

Run the current authored game event rather than a mock unlock. A successful
contact, ordinary success, failed contact, before-contact state, cleanup,
mobile/minimum density, and reduced-motion behavior should be distinguishable.
The initial isolated Godot 4.3 exact callback fixture validated these
boundaries; software-rendered screenshots were recorded with the actual
rice geometry/shader on a simple test stage. Full live field and real
device FPS remain unverified. This is not a new CI gate.

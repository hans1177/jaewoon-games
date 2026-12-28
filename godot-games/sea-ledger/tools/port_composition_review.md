# Godot Vibe port background composition (developer staging only)

Existing production flow on main:
- `tools/landforms.py` authors regional form/coast/vegetation; `tools/port_relief.py` generates 41×25 compressed modern elevation maps from Terrain Tiles (not exact historical surveys).
- `tools/port_growth.py` derives five development stages from current resources, existing facilities and craft chains; `tools/port_plots.py` deterministically authors the lots, roads, canals, rivers, fields and wells. `PortCity.build` calls native `PortLand`, `PortArch`, `PortTown` and `PortCountry` to assemble the actual city. None of these runtime layouts is replaced.
- `port_kits.py` is legacy shared-source/Roblox-based, not an independent new Godot model producer. Its existing installed kit is audit-only for this work; no new asset reuse.
- `terrain.gdshader` blends existing CC0 photo textures by surface slope, elevation, roads, wet shoreline and snow; the composer retains this shader, its atlas and underlying palette. Material weathering only adjusts the existing strata property in a detached duplicate. No blanket color overlays.
- `port_visual_growth.gd` existing cargo 2–10, buoys 0–4, no regular streetlamp row at 1517, unchanged.

## Use
`python tools/port_composition_inventory.py --output /tmp/port-composition.json` writes source hashes and 181×5 stages; optional `--port lisbon --stage 3`. The command will not overwrite an earlier receipt. It lists canonical facility/zone limits and exact active lots/fields/wells count, never redraws them.

The native `tools/port_terrain_composer.gd` helper accepts an **existing built** `ProceduralCity` node (from the existing runtime, not a fabricated mesh), e.g. `Composer.compose(city, {"relief": 1.08, "slope": 1.4, "weathering": 1.1, "density": 0.85, "brushes": [{"x":120,"z":680,"radius":180,"height":20}]})`.
- Arbitrarily combine up to 24 signed smooth radial strokes in the far landscape. Bounded amplitude, radius and falloff; 1.0 defaults are no sculpt. Existing port's actual form and height mesh remain the foundation; no fixed alternate landscapes.
- Only the exact far mesh footprint/dimensions matches: 2553 low/15921 high vertices. No near coast, hydrology, roads, inhabited lots, stages, collisions, save or economy mutation. Near/far overlap, water cells, and horizon edge blend smoothly to zero.
- Far forest: same existing XZ/tree geometry/transforms, preserve original root clearance by sampling actual triangle surfaces, reject newly unsafe steep/drowned positions; density can only reduce existing instances. No scatter/new placement. Existing shader material, orientation, color and shadows retained. No additional triangles.
- Output is a detached Node3D, not an active replacement. Caller owns cleanup. No game call site, scheduler, CI gate, or auto-approval added.
- Current port data has no cave slot. Cave geometry is not invented; exploration/interior generation separate.
- Terrain composition is deliberately restricted to the safe existing far landscape until near-terrain occupancy, hydrology, path and collision constraints can be exercised in a full native port. The tool does not claim full terrain/architecture generation parity, historical restoration or mobile FPS.

## Evidence
Existing source 181 ports, 161 compressed modern elevation records, 20 fallback. 29,461 lots across five levels; cumulative stage sums 3,898 / 12,200 / 19,505 / 25,782 / 29,461. Actual native fixture runs `Land.far_land` source then composes its returned mesh, tests original immutable, protected area unchanged, tree count no increase, root offset error. This fixture uses an independently supplied seed for testing the native generator, not an actual player-port scene. Full texture atlas/material render and 181 live ports are unverified here.

Godot 4.3 actual 6-port × 2-LOD isolated geometry 12/12 staged; neutral controls 12/12 unchanged, invalid near brush 12/12 held, protected vertices 0 changed, original source geometry unchanged, existing trees not increased and computed root clearance error 0. Source atlas binaries unavailable from this fixture; shader texture loads report missing resources and no real material screenshot was produced. Source data structure 905/905 stage rows, no missing input keys. Existing river records 181, canal records 14.

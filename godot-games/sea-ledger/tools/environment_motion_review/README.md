# Existing environment motion staging (developer-only HOLD)
Base 29206a2893be5b01aa044ea969024a70f4fd6002. Exact native wind already works via wind.gdshaderinc and current
foliage/photo_leaf/photo_tree shaders. stream has two real moving normal samples,
river has flowing noise and slope-dependent foam, surf has lace/radial movement;
sky deliberately static. Ocean is excluded because CPU wave heights and visuals
share time (no changing gameplay). Existing four-vertex photo trees shear their
entire image linearly from fixed base; the new staged UV motion masks trunk/base
and atlas edges and uses position-specific projected phase. It is still a photo
billboard, not physically skeletal tree branches. All texture fetch counts, mesh
and MultiMesh count, source geometry/material/positions, collision/weather unchanged.
Explicit phase can freeze only ambient phase, preserving source grass push.
No runtime caller or production integration. Visual/native temporal proof is pending.
No external assets or paid service.

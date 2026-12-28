# Godot Vibe four-way port composition comparison (source-only, runtime HOLD)

Existing exact reviewed source: far composer #22644, main blob be355e312438333f72026f46ca6295a9aeb63792; near composer #22654 head 38ffc4c10f590f233654c10d7279a503c8e863b7 blob 0c970e6d30b7f3e34e351c6fbcbe05213da5a856. If either producer unavailable, combination stages nothing (near draft not yet main at base b87a772b). No bundled duplicate or shared-queue change. Dynamic developer-only API `stage(port_root,pid,level,{"far": {...}, "near": {...}})` checks canonical layout/current stage, calls both producers with explicit recipe, and returns detached previews and distinct source nodes. Never attaches/hides/replaces a node; no production use, new placements, gate or scheduler.

## Observed actual native proof (first successful run)
Godot4.3 stable, OpenGL gl_compatibility software Mesa llvmpipe, existing source procedural PortCity.build, level3 Lisbon/Amsterdam/Osaka × high1280×720 / low800×360. 24/24 actual rendered screenshots four modes, same camera per port/LOD. Existing source atlas exact earlier #22644/.#22654; fixture sky/camera and no legacy port kit/actual game player. No shader errors observed. Original direct mesh geometry/material identity fingerprints unchanged, source set intersections0, original canonical plot hash unchanged, 72/72 near ground height samples identical. Existing lots 99/112/113 respectively; far protected vertices0, retained tree root clearances unchanged within 7.63e-6m, near source positions/indices/colors and original road mesh preserved. No claim actual phone FPS or photoreal quality.

The following observed metrics are copied from successful native console and measured receipt summary, **not reconstructed raw image data**. Scene producer/offline staging cloud CPU ms, and RenderInfo actual draws/primitives. Four-frame software-render timing is noisy and single-pass, not phone performance.

| Port/LOD | far stage ms | near stage ms | combo stage ms | draw calls O/F/N/B | rendered primitives O/F/N/B | software mean4 ms O/F/N/B |
|---|---:|---:|---:|---|---|---|
| Lisbon high |224.61|149.97|374.65|108/108/108/108|196603/195599/196603/195599|188.4/218.1/212.5/247.2|
| Lisbon low |32.44|96.51|128.99|68/68/68/68|114927/114707/114927/114707|67.8/60.9/63.3/69.4|
| Amsterdam high |228.22|118.26|346.53|97/97/97/97|246345/244549/246345/244549|248.3/242.6/225.2/255.4|
| Amsterdam low |33.31|84.89|118.25|71/71/71/71|165605/165221/165605/165221|73.3/72.7/72.4/79.5|
| Osaka high |216.82|124.74|341.62|115/115/115/115|260872/258272/260872/258272|249.6/253.0/239.2/259.5|
| Osaka low |35.59|82.21|117.83|73/73/73/73|176616/176068/176616/176068|94.9/91.9/92.6/97.5|

No source placement changes, no new draws, combined primitives equal far-only (existing forest reduction) and near-only equals original. **Hold combined runtime**: Lisbon high software mean4 baseline188.4→combined247.2ms (+31.2%); other renderer results modest but not device proof. Additional repeated counterbalanced component/cost and close-camera fixture prepared, not yet completed. Cloud executor disconnected before proof image upload; screenshots were actually rendered and viewed but original scratch bytes not yet recovered, so no fabricated replacement/claim of attached images. Exact source fixture preserved for rerun; user should receive native image only after recovery.

## Recovered second actual native run
Exact official engine, producer Git blob bytes and original texture atlas recovered. New actual 24/24 screenshots rendered again, six four-way comparison sheets + original PNG/JPEG SHA256s now preserved; see rerun_actual_native_receipt.json. No lost scratch images fabricated. Draw/object/primitives and placement invariants agree with first run. Software timings differ (Lisbon high 163.7→169.5ms +3.5%, initial +31.2%; Lisbon low 52.5→57.0ms +8.7%) demonstrating host/single-pass variance. Runtime HOLD remains until repeated cost and physical device review.

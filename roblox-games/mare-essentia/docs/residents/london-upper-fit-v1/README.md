# 런던 주민 상의: 원본 파츠 통합 시험본 (미등록)

London Tier 1 Studio [#4230](https://github.com/hans1177/jaewoon-games/actions/runs/49121819003) later census: 46 residents, 41 pending regional upper slots. This is real runtime symptom evidence, not proof that Roblox imported each signed source node as a separate BasePart. At source, the two approved Britain originals consist of 25 and 24 rigid mesh nodes. Existing Pose intentionally rejects more than 12 mounted BaseParts.

| Candidate | Original → compact source mesh nodes | Same triangles | Byte-identical embedded PBR images |
| --- | ---: | ---: | ---: |
| 남성 조끼 | 25 → 5 | 3,036 | 15 |
| 여성 조끼 | 24 → 5 | 3,136 | 15 |

Identical-material groups only. Vertex-position and UV streams and all triangle indices after accounting for source offsets are checked bit for bit; no vertex welding, silhouette edit, palette changes, simplification, or replaced textures. Material/texture definitions and all embedded color, normal, and metallic/roughness maps are retained exactly. The five resulting mesh nodes retain the five distinct original materials. No skin, cage, or R15 joints were authored: like the originals these are **rigid upper-body vests** intended to follow the existing `UpperTorso` attachment. Shoes, hats, and stalled modular sleeves/legs are outside this source change.

Run `node docs/residents/london-upper-fit-v1/compact.cjs` from the Mare directory to compare exact hashes, vertex streams, indices and image bytes against the existing signed sources. Add `--write` to reproduce the two candidate files. The detailed roster archive, provenance and exact output hashes appear in `source-proof.json`.

**Held:** These two sources are not in the automatic intake, not Roblox-registered, and not referenced by `AssetIds` or `Pose`. Do not substitute either live ID until a scoped authorized registration and real Studio R15 standing/walking fit confirm nonempty material maps, the native rendered part count, torso seam, sleeves and clipping. Keep existing safe fallback if those checks fail.

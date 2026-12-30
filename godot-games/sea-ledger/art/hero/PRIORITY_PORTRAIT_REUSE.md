# Priority 5 nations — existing portrait reuse before generating art

2026-12-25, Godot SEA LEDGER · 1517. Owner directed reuse of available originals until ImageGen quota permits only missing art. This list extends the merged reuse-first inventory [#21812](https://github.com/hans1177/jaewoon-games/pull/21812), not a second inventory of the same work. **Selection is for fictional faces/portrait UI only, not historically certified costume plates, full-body character sheets, meshes, rigs, or proof of game integration.** No files copied or new AI images generated. Claude selects actual slots and handles asset import together with the current provenance ledger.

## Evidence and boundary

- Source snapshot `90d517dbe588bb75d15fd631b9dade0efe402841`, original prefix `roblox-games/mare-essentia/assets/portraits/`; each listed ID means exact filename `<ID>.png` and separate `<ID>.png.license.json`. Source files are owner-original repository images, NOT Roblox CDN downloads. Image approval table `roblox-games/mare-essentia/assets/APPROVED_IMAGES.json`, blob `21cadbac0ac14d945deaeabaad8997a85e5ea29f`, keys `Portraits/<ID>`.
- All 19 actual PNG bytes decoded from exact Git objects; SHA-256 computed and matched with both existing approval and sidecar, all 512×672, RGB8. Each original visually inspected, total 10759440 bytes. All sidecars state `PROJECT_ORIGINAL_ART`, owner authorship, original SHA-256. Old sidecars do not explicitly identify AI use; conservatively retain AI-origin disclosure pending confirmation in existing `ASSET_SOURCES.md` before release, not as a new authorization.
- Source gender selection follows actual current `roblox-games/mare-essentia/src/ServerScriptService/Core.server.luau` (blob `b6058b7d9e9bc2206ca16550f247389e676c4775`, lines 1055–1062) portrait routing, not inferred from appearance: Portugal/England/Korea v2 01–03 F, 04–06 M; Japan/China odd F/even M. Original keys remain separate from new Godot character/body selection. Existing art contains fictional characters; do not name them after real historical figures or repurpose companions/guild identities without matching role.
- `ART_EXPOSURE_RULE.md` (721af0a615898eb79e5c26bab2546eabeb4a120b) applies. Selected full portrait candidates have covered torso observed, no bare chest in frame; two flagged candidates may be used only as a safely cropped face/shoulder UI image, **not their full uncropped portraits**. Crop is a proposed Godot UI framing only and actual screen/exposure review remains pending. No art file altered.
- Source portraits show painterly port scenes across a broader design era; do not infer exact historical buildings, ships, cut, seams, shoes, or official job from the illustration. The 1517 attire sheet remains the design authority (`art/attire/attire_1517.csv`, blob `ced71ee1b4592a45b66aea52be5180ba56e5d2e8`). These close portrait candidates avoid identified obvious anachronistic hair signals, but are not certified historical reconstruction.

## 10 selected portrait slots (9 additional candidates + one existing reference)

| Nation / gender | Exact original ID | Usage | Visual assessment |
|---|---|---|---|
| Portugal F | hero_portugal_v2_01 | Reusable portrait candidate | dark wool cap, high linen collar, blue long sleeves; map in hand; plausible generic Iberian working/merchant portrait, not exact city architecture. |
| Portugal M | hero_portugal_v2_04 | Existing #21812 candidate; reference only | brown cap, linen shirt with high neckline, dark apron; fictional worker/sailcloth association, no new copy. |
| England F | hero_england_v2_02 | Head/shoulder crop candidate only | linen coif, green outer garment and ledger; open collar shows upper neckline; conservative head/shoulder crop with clothed lower frame needed before display; exact front fastenings not dated. |
| England M | hero_england_v2_05 | Reusable portrait candidate | dark wool outer layer, linen neckcloth, no bare torso; sailcloth worker motif; neckcloth and outer cut not exact dating evidence. |
| Joseon F | hero_korea_v2_03 | Head/shoulder crop candidate only | tied hair, muted cream cross-collar and green overlayer; full sleeveless overlayer cut not proven early Joseon, retain facial expression only, no garment blueprint. |
| Joseon M | hero_korea_v2_06 | Reusable portrait candidate | simple dark cloth headband, tied topknot and crossed neckline; no broad late-style gat; fictional dockside face; fastening and garment length not independently proven. |
| Japan F | hero_japan_v2_01 | Reusable portrait candidate | blue cross-wrapped robe and simple cloth sash, hair gathered; no late elaborate coiffure in visible crop; not full Muromachi tailoring proof. |
| Japan M | hero_japan_v2_02 | Reusable portrait candidate | rust-striped cross-wrapped robe, simple tied hair/topknot, garment covers torso; use as non-specific fictional Muromachi port portrait, not Edo clothing proof. |
| Ming F | hero_china_v2_01 | Reusable portrait candidate | blue cross-collar garment, bound hair, no Qing queue; patterned border and dividers are decorative, not a dated garment/instrument certificate. |
| Ming M | hero_china_v2_02 | Reusable portrait candidate | red crossed robe, cloth-tied topknot, no Qing queue; torso covered; scroll rather than hard-coded role. Belt/trim not independently dated. |

Recommended use order: Portugal demo lead (F01 and existing M04); then England, Joseon, Japan, Ming only when nation choice/portrait slot exists. No all-country preload for first demo; actual display dimensions must match the 512×672 source and crop if specified. Preserve original RGB source, no palette reduction. Reuse candidates need no duplicate image generation unless the actual portrait slot is absent or final review rejects it. Do not use these images as substitute for six outfits per country, front/back sheets, 7–7.5 head body/expressions or motion.

## Other nine reviewed variants — reserve or hold, not additional import

| Exact original ID | Reason |
|---|---|
| hero_portugal_v2_02 | Second female ledger expression; no need to duplicate a first portrait slot; retain original as alternative. |
| hero_england_v2_01 | Open collar exposes upper chest; exclude full image pending safer crop/review. |
| hero_england_v2_03 | Deep open collar; exclude full image; hat cut/scene not dated. |
| hero_england_v2_04 | Open collar and round pendant compass casing not verified for 1517; prefer 05. |
| hero_england_v2_06 | Dark merchant-style garment; visible fastenings/wood instrument uncertain; reserve alternate, no duplicate now. |
| hero_korea_v2_01 | Closed torso, but cap and toggle construction not verified for early Joseon; prefer face-only 03. |
| hero_korea_v2_02 | Short red outer jacket silhouette looks later than intended early Joseon; exclude as clothing reference despite existing approval. |
| hero_korea_v2_04 | Apron construction, rolled-up arms and ties not verified for specific 1517 costume; reserve alternative. |
| hero_korea_v2_05 | Head wrapping and wooden rule maker motif uncertain for exact role; reserve alternative, no duplicate now. |

## Exact provenance manifest

The SHA-256 below is recomputed from the actual PNG and equals existing approval and matching owner-original sidecar, not a guessed asset ID. No sealed CardArt source was selected. Parent PR #21812 already covered Portugal M04; repeating its exact reference here is for matching one pair, not a new asset.

| Original basename (prefix above) | Image Git blob | License-sidecar Git blob | Actual SHA-256 |
|---|---|---|---|
| hero_portugal_v2_01.png | `924e62303fe98cc3452a48343525cf9d24ce49ed` | `398899972c05b30520f9be7a77baedc3e57ee3e8` | `1b7e235b02caf328dfc020a9f837b4edd94a34f0a4b3f419383050751e38970e` |
| hero_portugal_v2_04.png | `e4d6a63635134f2bbe1d9cfdf140828951ab228c` | `b0398ca1284df993f48a046de8cd3daf9fbbdbc1` | `766a732a8ddb345c5cce73fa633e965990b874d4e99c719d5c39276880324a14` |
| hero_england_v2_02.png | `32d38f39d21552b33b9769350d1b8511954d8a24` | `b429e983cb43fc73c589d1e485525d300c79fe8b` | `9626e6fda138af081ae4b20bdb4aa4da868aee239458a45727af17463cef4169` |
| hero_england_v2_05.png | `84d39970ae82de8b0884ac77c6f4c5854e8a5fc1` | `1f17965efe16be1e4699b6cb513b934b3a4cf830` | `85bc82a3e7988357208f5b951204f5c8e5401b1c188f616a52133f4fffdca0f3` |
| hero_korea_v2_03.png | `d3fdb1424611088484c019723f8f1c28ce0883cc` | `69e1f2d97e935c9ece2e8ae0fbcee320ae00ec28` | `92692c83e1476398ae06301e9c0e7cc517c78badc1609494044a46ca3ea6b437` |
| hero_korea_v2_06.png | `114998eaa9421ce8d33ea2557deb124b6aaa3ba4` | `b97b23f0ea15bbf9e8befa70e618e693a549117f` | `89aaff8258f6b7c622e6456267b1519993b119fb370e02bbd1f16c27c09b8b5e` |
| hero_japan_v2_01.png | `dffc19651d3abd5bec3994003c73f7c336c0d963` | `cbc025872b950e3a88c124f6a20a1491370bfe68` | `af5072648f50caf901289ba974aeabd101b16619c6cfce6907ef8c6b4317345b` |
| hero_japan_v2_02.png | `7bc2543ebf46b10348ef663b136dbcc763e5e4fc` | `e4868c2bc517177e3aec72db6e43bdc1277d498b` | `dd4f92fc936c2444c58916a928e10634912d2098993672c14e4f66ac7a76f19f` |
| hero_china_v2_01.png | `8d437508f6973f1e18156808c3b668cf70335470` | `9e4529adf148d46243902d4c1b6ae9e79d90ff75` | `538d5b8b48bf1f8c2cf0644ebfb1a861b862be285eb4cf2b803a590ab346dfed` |
| hero_china_v2_02.png | `e2a7b2b09e92684f5f55b410a15a2c45d9c501d3` | `4d499ced8aef0bde8173cb31e020058ba3344ab2` | `9bc0c84aa0cf5583a08e40d16bb8baf09dcc51acf9f12dda5f0b6ad4668e528a` |
| hero_portugal_v2_02.png | `41160380aba72bd69e374bb52d4c8f4eb51673b0` | `d5c608ffc996a92eddce3e4ab8e12676e2d8a724` | `539e86c4a7c3b9367916b61249462a94b3e168dc98edbe08407811f3bc902b79` |
| hero_england_v2_01.png | `1147264d6b92c2fe5bfc187ca95eca17258616ee` | `c406d66299350f2094ddd3a6832ecf7ca2c75527` | `e862e6dd86fc1bc5dc99f9252ff08e4bf00da211dbc59694af43318f62736b9a` |
| hero_england_v2_03.png | `1324f1bb67ac8484409fb59af0e3369fed693f52` | `f9f5ac9be7f58dfacdbe02a21982e010ff89a8ed` | `4c243c7831ea60a886c1471dfe80e38b41788535958afe6323f66a605cd9021e` |
| hero_england_v2_04.png | `f4d6431dfd1d9ae0b1bfd5c81a7591f58efbb3d2` | `f5a160f29831ebca26f1b5c25f3a7abe53aba135` | `afc2c7d902cd1d0aed715b34adfe53f9942320b2bc7751abe53bd401564caa78` |
| hero_england_v2_06.png | `c8674fdf2a217624abe06368c295dfc6d4240f16` | `691b2f18d0bb21bd5249371742e9235c8b63cf25` | `9a70b3b64deb8e2bfd5f21619307d89c453f2f7c3ea328e6fa104c9a5491b7e3` |
| hero_korea_v2_01.png | `68892e97949eaeb0df2cfa23a0b429c3a7e9d32c` | `9e86e714c168278b2bf7b17fd9098588eb52eb71` | `ebe955fe2d3ecad7de4a17107154f7119c0cec2a2e06de7f0d69fc429414326d` |
| hero_korea_v2_02.png | `48ea493de5c6e03fe38424860dd7656b0a9c1668` | `f2fda9e061d37040a2003d9e17c60cfc51e03265` | `d04cd651e0673805150177814476dc12954fb3dbce1c6b5b552e8f50aa720cd3` |
| hero_korea_v2_04.png | `c8c78b1790d4ea5fc071eb73a983839e005deaff` | `dcf68ea7d0513995afdbe2bc4870cef6491b8a73` | `189221c56ce0a202fec7a23caef2496b565d1eb89cd9bcdf126d371f2743d47b` |
| hero_korea_v2_05.png | `d79d9da8241915de0feeeb51b5d9978ca8caca09` | `8aa302a4e423c385be5d4415b8f06b13732305d6` | `163d9edc5c4944a0721e2404270d500467e0e7cc22bb7d4c0897dd8f14f3e098` |

## Next implementation handoff

Claude chooses the actual UI slot and preserves original bytes; existing approved key, byte hash, sidecar and AI-origin status need to be recorded through the existing asset ledger for any resulting file, without duplicating the original source file. Confirm actual display at 1280×720 and 800×360. Historical costume certification and Godot runtime, release, and crop verification remain pending. No current runtime file, 3D resource, approval table, original art, asset ledger, save or store submission changed by this document.

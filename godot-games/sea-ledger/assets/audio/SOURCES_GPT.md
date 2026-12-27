# Sea Ledger — GPT CC0 audio source review

Priority 4, 2026-12-27. **Source-only HOLD; not adopted, connected, mastered or gameplay tested.**
Roblox original `audio/manifest.json` blob `15d65f154dc5906684100758cc93d48a80f5a4b4` already lists gull/waves and broad regional/nation music. Godot `scripts/sfx.gd` blob `c1670ffbb83c289942a89c116052329e90675385` loads existing original procedural WAVs. Director handles original port; this branch does not modify or duplicate it.

## One source-review file

- **File:** `docs/audio_source_review/glass_tap.wav` (unchanged original; directory has `.gdignore` to exclude from Godot asset import).
- **Creator:** Muldoonsamuel55, self-published own recording, 8 July 2024.
- **Individual source/licence:** [GLASS BELL TAPPING SOUND.wav, exact file-page revision](https://commons.wikimedia.org/w/index.php?title=File:GLASS_BELL_TAPPING_SOUND.wav&oldid=1264850188) explicitly [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- **Original:** https://upload.wikimedia.org/wikipedia/commons/f/fa/GLASS_BELL_TAPPING_SOUND.wav
- **Original SHA-1 (Commons, matched):** `f1179780f731b27309048ee7e8934e122f56a221`; **SHA-256:** `41916fd1ef832d039bd965590ba4092b593c4a772eaf2dfcd3ec8df2e708c287`; Git blob `e37730c88ba187c8f68d2fab776c24817f612f0a`.
- **Actual decode:** 112,016 B, PCM16 LE, 44,100 Hz stereo, 27,993 frames (0.634762 s); complete FFmpeg decode without error. Peak −12.05 dBFS, RMS −33.32 dBFS, PCM clipped samples 0. Main transient 0.15–0.30 s, pre-event RMS approximately −48 dBFS. Original unmodified: no gain, trim, resample or re-encoding.
- **Use boundary:** Modern glass fixture tapped by finger, possible generic glass Foley approximation; not historical glassware documentation. Audible background and suitability **not verified by listening**. Do not add to runtime until an independent listener approves.

## Other CC0 recordings, private HOLD — no audio included

| Source | Author / CC0 individual licence | Verified original SHA-256 / actual decode | Hold reason |
|---|---|---|---|
| [Cambodia birds](https://commons.wikimedia.org/w/index.php?title=File:Cambodia_birds.ogg&oldid=846359235) | L. Shyamal, own work, CC0 | `7353eca2110b57edb2b62a339baacaca9785dad907acc30ddede49d691f5b6b0`; 401,824 B; Vorbis stereo 44.1 kHz 38.72 s, Commons SHA-1 `155ae00210f8bf0c5414ebce009a54f98553d6e4` matched | mean −60.2 dBFS / peak −35.9; needs listening/noise-aware gain, regional suitability |
| [Large billed warbler, Wynaad](https://commons.wikimedia.org/w/index.php?title=File:Large_billed_warbler.ogg&oldid=1112897969) | L. Shyamal, own recording, CC0 | `a31842e34fc5847102a32e3048f0b616fadff704c4eb58fdc3714efae84730d6`; 918,973 B; Vorbis stereo 44.1 kHz 87.52 s, Commons SHA-1 `a0e21e1909f214871de0890065118b65715c99c6` matched | mean −55.3 / peak −19.6 dBFS; needs listening/noise-aware gain, season/locality suitability |

No normalized derivatives produced: a gain-only change without checking audible noise would not establish usability.

## Individual CC0 source pages; no file acquired

- [Saw Wood](https://bigsoundbank.com/saw-wood-s0559.html), Joseph SARDIN, actual hand saw; [Anvil #1](https://bigsoundbank.com/anvil-1-s3589.html), Pablo BERGEL; [Horse Walking on a Path](https://bigsoundbank.com/horse-walking-on-a-path-s1854.html), Joseph SARDIN. Creator's individual pages state CC0; download form unavailable in this environment, not downloaded.
- [Bottle clink](https://bigsoundbank.com/bottle-clink-s0487.html); [Walla Group](https://bigsoundbank.com/walla-group-averages-discussions-s0684.html), described 25 people without music; [Small Broth in a Pot](https://bigsoundbank.com/petit-bouillon-dans-une-marmite-s0492.html), boiling, not stirring. CC0-labelled individual pages, acquisition and listening unverified.
- [Weaving-loom shuttle](https://freesound.org/people/Na%C3%AFma/sounds/510266/), Naïma, exact CC0 individual recording, original download requires login; no account/preview workaround.
- [Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds), official CC0 archive download HTTP 403; not acquired.
- [Taiwan bird call](https://commons.wikimedia.org/w/index.php?title=File:Bird_call_with_so-called_separated_chirps.ogg&oldid=945157473), Jidanni, own work CC0; original download timed out.

No qualifying artist-published CC0 regional acoustic instrumental loop ≥60 s verified in this pass; no music fetched. No exact apple-drop or fictional musket effect acquired. Existing wave/gull source listed in Roblox and not duplicated. No gameplay, code, CI, publishing/merge or release changes.

# 런던 주민 복장: 실물 자산과 리그 판정 분리

**상태: 근거 수집용. 게임 복장, 자산등록, 모델 예산, 자동 Studio 일정은 바뀌지 않는다.** 
The [#4230 Windows Studio run](https://github.com/hans1177/jaewoon-games/actions/runs/49121819003) and its [complete archived report](https://github.com/hans1177/jaewoon-games/blob/mare-essentia-studio-frames/runs/49121819003/report.json) identified 46 real London residents. The later result was 506/538 mounted slots, 41 partial residents, and these distinct reports:

| Exact observed slot | Occurrences | Verification still needed |
| --- | ---: | --- |
| `regional_upper_britain:pending` | 41 | The scene loaded 5/5 expected **Town** templates; there was no equivalent People template proof. Inspect the two exact approved Britain vests separately: shelf arrival, native visible parts and the existing 12-part budget. Their signed source GLBs have 25 male / 24 female mesh nodes, but Roblox model part counts were not measured. Existing compact source work is tracked separately in [#19121](https://github.com/hans1177/jaewoon-games/pull/19121). |
| `male_peasant_arms: modular arms source joint pair missing` | 21 | The signed source's visible sleeve primitive has weighted shoulders and elbows on both sides. Check unique names and same-visible-MeshPart hierarchy after native import, not just names anywhere in the source GLB. |
| `male_ranger_arms: modular arms source joint pair missing` | 3 | Same exact test for that source; do not substitute another profession's sleeve or infer another import layout. |
| `female_ranger_arms: modular arms source joint pair missing` | 4 | Check main sleeve and separate bracer MeshParts independently. |
| `female_ranger_legs: modular legs unbound LeftUpperLeg` | 4 | The hip frame was accepted before the later failure. Inspect that MeshPart's exact `thigh_l`, directly nested `calf_l`, usable rest direction, valid bone parent and actual left hip/knee attachments. Exact source weights alone do not show any of those live Roblox rig constraints. |

The independent six-slot observation contained both real shoe slots for all 46; no shoe replacement is proposed. These are per-slot reasons, not additive unique-person counts. Pose's existing clothing constraints were compared between recording commit `83817c0f` and `1b377ff8`; no London fit selector or limb-binder changes between those revisions.

## Existing Studio session only

`inspect.luau` is a Studio **client** command for an already active London PortScene. It is not in the Roblox project, an auto-approval workflow, or a new Studio dispatch. It reads six exact approved `AssetIds` from the existing `MareAssets.People` shelf, and checks up to three relevant real R15 residents per source, preferring those with the matching error. A mismatched ID is not probed. The full `LONDON_R15_SOURCE_AND_JOINT_EVIDENCE` JSON line should be retained from the report rather than the abbreviated log.

* `NOT_REPLICATED_YET` is not an import rejection. Compare later only if the existing loader settles; `MISSING_AFTER_LOADER_SETTLED` is still absence, not a reason to re-register.
* `NATIVE_SOURCE_OVER_12_PARTS` is an actual source-template count on that run. `SOURCE_GEOMETRY_ONLY` and `FRAME_PRECONDITION_ONLY` do **not** establish mounted or walking fit. A named mounted slot is not permission, visual quality, or a clipping verdict.
* For sleeves, compare `uniqueSameMeshPair`, `exact`, and the preserved joint-like names per visible mesh. For the left trouser leg, compare source calf descent and authentic attachment owners before changing a joint resolver.
* The command never clones, inserts, modifies ancestry or attachments, changes the camera, edits the place, or reports a full-fitting pass.

Verification: official Luau 0.739 compiled this complete probe. A local native harness with mocked Roblox objects and the exact existing Pose reader functions distinguished pending/settled absence, an over-budget model, a wrong ID, two separately imported shoulders, a valid hip frame with missing direct calf/knee attachment, and wrong port/server contexts. No new Studio observations or captures were collected by this patch.

# Sea Ledger Godot-only Vibe jobs

This is an **executable local staging dispatcher**, not a game registration workflow. It does not place anything in the game, modify production assets, write to Roblox, import external geometry/motion, perform paid AI calls, or grant automatic visual approval. It uses real producer recipes rather than fake placeholder outputs. The existing game source and active-use material stage remain authoritative. Existing mandatory deployment checks are unaffected; no new workflow/CI gate is added.

## 운영 보존 기준 — 실제 자동 등록 성공 경로 (2026-12-29 오너 지시)

- 기존 Sea Ledger `native_source` 자동 경로는 원화 입고 → 정확한 원본·레시피 식별 → 제작/보정 → 실제 Godot 검증 → 기존 게시자 PR → 병합까지 연결된다. 로컬 스테이징 디스패처와 구분한다.
- 실제 최초 자동 등록은 [#22807](https://github.com/hans1177/jaewoon-games/pull/22807), 메인 `cb0698db0388c378203e3428675a14433fd037fa`에서 돌고래 지식카드 전용 모델로 완료했다. 해당 레지스트리와 증거는 보존한다. 이 사례가 모든 종 또는 조업/사냥 배치의 승인으로 확대되는 것은 아니다.
- 오너 지시: 지금 정상 동작하는 자동 실행·등록 연결을 다른 작업이 임의로 끄거나 대체하거나 수동 작업으로 되돌리지 않는다. 이미 검증 및 등록된 동일 원본·동일 레시피·동일 결과는 재제작/재검사하지 않는다. 변경된 대상은 해당 부분만 기존 경로로 처리한다.
- 기존 등록물/원화/증거·콘텐츠 해시·출처·승인 범위와 현재 권한·보안·배포 조건을 유지한다. 개선은 기존 경로를 보존하는 작은 PR과 정확한 증거로 한다. 새 필수 검사·별도 스케줄러·중복 엔진·무조건 자동 승인·임의 게임 배치를 추가하지 않는다.
- 실제 오너의 별도 변경 지시 없이 자동 실행 일정/게시자/레지스트리 사용 여부를 끄거나 삭제하지 않는다. 이상이 발견되면 기존 협업/검증 경로로 정확한 변경 기록과 원인을 확인하고 보고한다. 이 문서는 저장소 권한 자체를 변경하지 않는다.

### 자산등록기 공동 사용 안내 (GPT·Claude 공통)

- 작업자는 **기존 원화와 등록 여부부터 확인**한다. Godot 원본 경로는 `tools/birds/references/`, `tools/fish/references/`이고, 일반 원화는 `<species>_reference.png` 및 같은 이름의 정확한 출처/해시 영수증을 입고한다. 다면 보강 또는 측면+정면/상면 조합은 해당 기존 전문 제작기의 정확한 원본 경로와 영수증을 사용한다. 기존 원본/등록물 덮어쓰기, Roblox 원본 복사, 신규 종 임의 배치 금지.
- 기존 `.github/workflows/sea-ledger-build.yml`의 `native_source`가 관련 원화/제작기 main 푸시 또는 기존 복구 일정에서 자동으로 시작한다. `vibe_native_source_lane.py`가 현재 exact source/receipt를 계획하고, `vibe_native_batch.py`가 기존 전문 제작기의 `identity/run`을 호출해 PC·모바일 후보와 모션/증거를 만든다. 출처·원본·레시피·결과 해시가 같은 작업은 건너뛰고 변경된 결과만 처리한다.
- 기존 `vibe_native_registration.py`는 실제 Godot4.3 로딩과 정확한 검증 근거를 거쳐 기존 게시자 PR로 등록한다. 성공 사례는 [#22807](https://github.com/hans1177/jaewoon-games/pull/22807)의 돌고래: 자동 3D 모델 파일, `data/native_knowledge_models.json` 등록 행, 정확 등록 증거의 세 파일이 실제 main에 병합됐다. 지식카드 3D의 `knowledge_only/REGISTERED_EXACT`와 제작 후보/HOLD를 구분한다.
- 오너 최신 우선순위: 사냥/조업/전투 배치는 별도로, **우선 게임 자산 파일과 등록 기록**을 기존 등록기를 통해 연결한다. 기술적으로 등록할 수 있는 데이터와 실제 플레이 사용 승인은 분리하며, 미승인 자산을 강제로 등장시키거나 기존 모델을 교체하지 않는다. 자산 전용 등록 경로의 실제 호스트 성공 여부는 해당 PR/등록 증거로 확인한다.
- 2026-12-29 현재 조업의 정확한 개별 어류 모델 11종과 돌고래 지식카드 모델이 실제 파일/등록으로 확인됐다. 해양 후보 5종(바라쿠다·황새치·날치·홍어·진주조개)은 기존 서버가 PC·모바일 GLB 각 1개씩 10개를 실제 보존했으며, 게임 등록은 별도 진행 상태다. 지원하지 않는 종/원화는 HOLD이며 전체 종/분야 등록 완료라고 기록하지 않는다.
- 기존 등록기와 기존 검증만 사용하며, 새 필수 검사·중복 자동화·새 권한·예약 대기·고정 모델 삭제·미검증 등록을 만들지 않는다. 실제 상태 보고는 원화 확보 / 후보 제작 / 실제 Godot 로딩 / 게임 등록 PR·main 병합 / 활성 연결을 구분한다.

## Run

From the repository checkout:
```bash
python godot-games/sea-ledger/tools/vibe_native_job.py --job /absolute/local/job.json --out /absolute/new/review-directory
```
Output must be a new directory outside the repository. Job paths are relative to its JSON unless absolute. Each recipe logs real command execution. The default 900-second timeout is a hard run budget; avian recipe has at most 3 measured attempts per LOD. Set a smaller `--timeout` when appropriate. The dispatcher writes `job_receipt.json`, source commit and recipe SHA, exact output hashes, and per-LOD metrics. No network dependencies are installed automatically. The Python bird recipe needs the species producer's documented local open-source scientific/image modules; guineafowl needs numpy/scipy/scikit-image/Pillow/fast-simplification. Use a local venv/dependency installation.

### Existing already-visible asset materials

```json
{
  "schema":"sea-ledger-godot-vibe-job-v1",
  "platform":"godot",
  "kind":"active_materials",
  "active_receipt":"actual_runtime_capture.json",
  "active_receipt_sha256":"<exact actual capture SHA256>",
  "soft_normal_review":false
}
```
The existing `vibe_active_stage.py` refuses synthetic, headless fixture or stale-source receipts. The dispatcher cannot override those conditions. Output candidates are material-only review; no game placement. Actual main-game observation is required, not the mere existence of a model file. See VIBE_ACTIVE_USE.md for capture details.

### Explicit missing knowledge production attempt
```json
{
  "schema":"sea-ledger-godot-vibe-job-v1",
  "platform":"godot",
  "kind":"missing_knowledge",
  "species":"wildduck",
  "reference":"approved_three_view.png",
  "reference_sha256":"<exact SHA256>",
  "reference_origin":"generated_original",
  "reference_proof":"<actual source/review record>",
  "reference_review":"approved_for_attempt"
}
```
Only use a genuinely authorized original/user-owned/CC0 source and record the actual source/review record. The dispatcher records intake approval, not assertion of commercial quality. `species` explicitly identifies the missing knowledge subject; no knowledge entry or spawn is created by the dispatcher.

Current executable recipe routes:
- `wildduck` and `duck`: the independent avian CLI `tools/birds/build_birds.py`, both LODs, up to 3 measurable retry attempts. Requires that producer and its companion source be installed. The dispatcher independently re-reads the actual GLB v2 header, triangles, joint count, 6 essential animation names, and SHA. READY means ready **only for native visual review**, not visual pass.
- `guineafowl`: exact independently generated three-view reference SHA `acf13c0708386cc6d3bb9811e1091a0095d7f4a689a920706e48fc68c0029122`; fixed species-specific original SDF/photo-bake recipe V3, both LODs. It is **known visual HOLD**, not a generalized reference parser/retry. Actual isolated Godot4.3 reference checkpoint archived separately, folded feather overlap and casque remain imperfect.
- `turkey`: independent galliform **rig recipe only** for the existing canonical hunting slot. Requires exact original side-left/front-upper-right/dorsal-lower-right PNG and approved-for-attempt intake. The existing dispatcher produces a source-bound JSON hierarchy/12 clip recipe in external staging, status REVIEW_HOLD; no GLB, geometry, skinning, source-semantic approval or runtime placement. Batch deduplicates the exact retained source+profile+layout-scorer+catalog+recipe hashes. Do not substitute the waterfowl mesh. The optional `python godot-games/sea-ledger/tools/birds/galliform_turkey.py --structure-proof` checks normalized authoring math only (79 joints, 780 sampled frames, 12 clips; finite transforms, foot targets and nominal root-matched stance). No image needed for that synthetic proof, and no output asset is created. The actual turkey geometry/skin/native adapter and real source proof remain missing.\n- Any unsupported species/domain, or missing executable/dependencies, stays HOLD with reason. Fish, clothing and additional bird recipes may be attached only once their actual runnable source and truthful output receipts are available. No fallback to a different species or fabricated success.

`READY_FOR_NATIVE_VISUAL_REVIEW` is measured candidate readiness, `REVIEW_HOLD` is held candidate(s), `HOLD` is blocked, and `NO_CHANGE_OR_HOLD` means active stage produced no changes. All receipts record visual_approval=false, native_render_verified=false, production_activation=false. Native Godot visual/animation review is still separate; numerical fit is not artwork judgment. Preserve the original and compare actual native PC/mobile views before promotion through established review.

## Production evidence

A local temporary Git checkout with the actual independent avian producer V10 ran a full mallard job automatically: PC 11,036 tris and mobile 4,496 tris; 58 avian joints and 14 authored animations each; attempt 1 of 0..2 passed producer measurable checks for both (2 attempts per LOD); independently re-parsed GLBs passed budget/motion/hash checks. No native visual or live deployment claimed by this dispatch run. Known unsupported subject, wrong reference hash, Roblox platform and synthetic active-use fixture all returned HOLD. Standalone guineafowl V3 had PC 11,308/mobile 5,290 tris, 40 joints, 14 own clips; still visually HOLD and not activated.


## Exact latest V11 and high-detail original limits

The latest tested independent avian source is #22612 commit `7bdae8576a38d3893bcef052462c04cfa83ccf42`; implementation SHA256 `fbb29e7879b35b194e86c3a310ce25a359d75831c464e6178fe229e891c65ab9`, wrapper SHA256 `d6a1e7caddab426d82281202c957487cf7d609fadedeed18fe22d431e452a710`. Dispatcher validates every successful producer-attempt receipt's exact implementation, original reference, species, LOD, output hash and measured issue list. Real latest mallard: PC 10,844/mobile 4,400 triangles, 58 joints and 14 own clips each, 2 attempts per LOD, output hashes `3c2cd65a65b9c7d5d3fc4930f8312401f1d681f02574798acabc91610434c13f` and `11138ed9345685bfe2beeac6275c63b782f97c8157c216194ebe8d2de3dd9441`. No new production claim.
- Original reference bytes retained in staging separate from model outputs; exact source panel bounds and reference-projection/pose/UV/analytic contact metrics preserved in attempt receipts.
- Rest mesh topology measured directly on actual GLB triangles with position quantization 1um. PC welded boundary edges 1080/mobile 572; nonmanifold 0, degenerate faces 0, invalid/missing normals 0 for both. Feather membranes intentionally open. This is edge incidence only; no self-intersection/solid volume/closed body/physical-print validation, no claim of 3D-printable geometry.
- Standard `requested_quality:"game_candidate"` permits real game-model attempts. `requested_quality:"volumetric_master"` currently HOLD explicitly: no measured high-detail master recipe exists. Three views (side/front/dorsal) cannot establish rear or ventral surfaces. Request actual rear/underside images, preserve original, and implement validated multi-view solid/master production before producing derivatives. Do not claim unseen surfaces are accurate. This is tested as an explicit HOLD, not an automatic downgrade.
- No mandatory CI or game release gate added.

## Optional static volumetric master geometry review (original benign animals only)

```bash
python godot-games/sea-ledger/tools/vibe_volume_review.py --asset /local/original-animal-master.glb --domain animal --expected-sha256 <actual-SHA256> --out /local/new-master-review.json
```
For an avian master use `--domain avian`. This optional read-only mesh measurement is not a print instruction, new mandatory CI, or asset generation. It measures actual rest geometry: welded boundaries/nonmanifold edges, degenerate faces, normal values/opposition, oriented edge consistency, connected shell signed volume, and **bounded obvious noncoplanar** triangle-pair intersections. It rejects articulated/morphing or unbaked/instanced mesh transforms as static master candidates. It does not measure physical thickness, infer missing geometry, prove no intersections (coplanar/tangent/shared-contact/nesting not covered), or certify a printer/material. Even a clean static result only earns TOPOLOGY_REVIEW_READY, never physical-print approval or production activation.

Measured local test: closed, outward-oriented tetrahedron 4 triangles, signed volume 1/6 m³, no detected defects = TOPOLOGY_REVIEW_READY; open tetra (3 boundary edges), reversed tetra (−1/6 m³), degenerate face, nonmanifold duplicate (3 edges), and two crossing shells (3 proper triangle-pair hits) all HOLD. Actual latest V11 mallard PC/mobile game meshes both HOLD as static masters: open feather membranes, 1080/572 boundary edges, opposed face normals and proper noncoplanar intersections. Mobile bounded scan completed (12,193 precise candidates, 1082 proper pair hits); PC partial scan stopped at 2,000,000 broad comparisons (16,580 precise candidates, 1288 hits, incomplete). These are geometry diagnostics from the actual GLB, not visual approval or a claim all such overlaps are incorrect in game animation.


## Existing active beast, exact trade-good profile, outfit adoption and repair planning

The previously standalone specialist contracts are now installed in the existing
dispatcher. `active_beast` requires the original full actual main-play observation,
an exact committed Godot model/source/texture/rig bundle and species-specific
recipe identity. The existing dog has a head texture and matching mapping but
its exact original head PNG is absent; the adapter retains the original and
records a precise HOLD. It does not reconstruct an original from the baked
texture or import Roblox assets. Changed reason-specific committed recipes can
make one external candidate only when original sources and local dependencies
are present. The history reuses an exact complete candidate bundle or NO_CHANGE,
retains an exact measured HOLD as HOLD (not success), and refuses an identical
retry, including tampered staged files. A changed source/recipe/runner identity
can be newly scheduled. See `tools/beasts/VIBE_ACTIVE_BEAST.md`.

`goods_profile` is the existing exact project-original GoodIcon route, not an
actual observed play receipt. The current known gum Arabic material profile can
produce a review-only candidate without changing geometry/binary prefix; exact
apple, potato and milk remain NO_CHANGE. It is not a new all-goods generator
or runtime approval. Common history verifies the exact slot/hash and candidate
receipt and retains the existing bounded active retry limit. See
`tools/goods3d/VIBE_GOODS_PROFILE.md` (the hook proposal is now installed).

`tools/people/outfit_adopt.py` is an optional consumer of the existing exact
active_outfit batch receipt. It requires the actual target Godot 4.3 and an
already prepared external disposable project; no actual target-engine adoption
is asserted. It compares exact existing role bindings/pose, keeps original
overlap HOLD and exports an external review-only texture bundle only when the
native comparison succeeds. No new live route or production apply.

`tools/vibe_repair_queue.py` uses the same hash-chained common history and
current explicit candidate queue to create at most one bounded changed-input
repair plan. It does not invent a new model, use a different producer, retry
an unchanged deterministic HOLD or execute a second repair lineage. The caller
must execute the emitted exact standard queue using the existing common worker.
No new scheduler or automatic live activation is introduced. The four modules
are callable; only the beast/goods hooks are added to the common dispatcher.
The optional outfit adoption and repair planner need their exact existing
history/current source/runner inputs; their autonomous scheduling remains
separate from this source-only composition.

## Canonical original discovery, source-specialized native candidate lane

The same common worker accepts `--discover --history-dir <external-dir>`.
It scans direct-child `tools/birds/references/*_reference.png` and
`tools/fish/references/*_reference.png` in the exact committed checkout,
pairs each with one canonical source receipt, checks source SHA/Git blob/origin
and installed specialist, skips existing exact runtime files (including
sparse-checkout Git-tree records), and emits ordinary bounded jobs.
Missing/ambiguous/tampered receipts, unsupported species and absent adapters
are HOLD; no substitute images or arbitrary spawn locations. The existing
ledger dedup verifies all retained candidate and proof artifact hashes.
Maximum 256 entries/family, 64 jobs, 4 workers.

The exact canonical turkey source is 1536x1024, SHA-256
`1ba8495d0e1ce8c1c9b597989842a73d582f5bef65c1ebf0151c628100fcca24`.
It uses source-native component masks, continuous loft and source texture,
direct normal-dependent dorsal projection, articulated folded feathers,
26 primary/covert corrective feathers, 14 corrective tail feathers and two
continuous wing roots. The exact dorsal measured target is inverse-skinned
into one smoothly animated fold/deployment morph. Both authored LODs use
79 joints, 12 clips and four material draws; PC 14,136/mobile 5,440 triangles.
Final actual candidate SHA PC `a8590ae77f9c813b74168da9ee6c791e08a3c436a11c647093f3590706bbcac5`,
mobile `3a3b1e9b467a020385feb2b26fc09eedfc8a45133c53feac3fb1228332387465`.
Actual side/front/dorsal geometric IoU PC .8177/.7393/.8666 and
mobile .8085/.7306/.8627; one major projection component in each view.
The actual measured rest topology has zero boundary/nonmanifold/degenerate/
invalid normal counts, not proof of no self-intersection or printability.
Source dorsal color is projected directly on upper-facing loft surfaces
rather than stretching the side texture.

The existing exact 4.3 headless proof is optional from the common worker
when the known official executable is installed (SHA-256
6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd).
The proof imports both authored LODs with per-asset animation/fps=60,
generate_lods=false and remove_immutable_tracks=false. This removes the prior
Godot automatic-LOD warning and preserves explicit animation reset tracks.
Native morph weights 0 -> 1 -> 0 across takeoff/glide/land;
wingtip span .274 -> 1.218 -> .274 m. The one exact native-contact learning
repair changes Walk/Run 33 -> 97 keys and preserves the baseline candidate.
Actual latest 60Hz stance drift Walk .656 mm, Run .597 mm; toe penetration
1.635/0.627 mm still exceeds the proposed .5mm threshold. Current
`REVIEW_HOLD` is intentional. Native headless technical proof, independent
real model renders and source-mask geometry are not visual production
approval. Hidden ventral/rear anatomy, head/profile and surface quality need
further calibrated review.

Existing turkey hunting mapping already covers 37 ports and runtime loader
checks file existence at `res://assets/animals/turkey.glb`; the stage reports
this target only and does not copy it into the game. Existing 768x512 rig-only
handoff remains unchanged. Independent stingray source specialist shares the
same batch worker with exact committed source/receipt and current recipe/
runner identity. Real combined fixture `--discover --workers 2` produced
turkey and stingray REVIEW_HOLD; second same run verified duplicate
artifacts, and unsupported/receipt-missing/tampered input did not bake.
Ray ventral and real native rendering remain HOLD.

The optional existing Sea Ledger native-source workflow lane is a narrow
main source/recipe diff and existing 15-minute recovery trigger (no new
schedule). It plans exact source+recipe+runner identity without installing
dependencies, reads compact immutable previous HOLD receipts in the existing
Concepts release, downloads the verified official engine only for pending
sources, invokes the same common queue, then stores a compact exact terminal
receipt. A source or maker recipe change creates a new key; a corrupted
terminal is HOLD, not a blind duplicate execution. Missing-source scanner
output in the source lane is a read-only Git tree inventory, not authority to
regenerate original art. The lane's adoption gate refuses even forged positive
flags until an actual independent render/semantic/native verification contract
is installed. It does not copy game files, GLBs, change readiness or invoke a
new publisher for HOLD candidates. Existing approved publisher remains
unchanged. No auto live promotion is claimed.

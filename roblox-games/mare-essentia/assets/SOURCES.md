# Mare Essentia 3D 자산 출처

17~18세기 유럽 항구 교역·항해·탐험 RPG용 실제 3D 모델 원본. 기존 저장소의 검증된 자산을 동일 Git blob으로 복사했으며 원본은 유지했다.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `naval/` | 범선·부두·항구 소품 GLB 11개 | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | 집·문·울타리·나무 OBJ 22개와 MTL 22개 | Tiny Treats · CC0-1.0 | https://github.com/TinyTreats-Game-Assets/Tiny-Treats-Homely-House-1.0 |
| `town/` | 성벽·지붕·장터·우물·길·수목 등 GLB 24개 | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `people/` | 선원·항구 노동자·주민·귀족·경비병·주점 직원·학자역·도시 주민 등 FBX 22개 | Quaternius · CC0-1.0 | https://opengameart.org/content/animated-characters-pack |

원본 위치:
- `web-games/ocean-voyage/assets/`
- `assets/shared/homely-house/`
- `assets/shared/party/` (license.txt, sources.json)
- `assets/roblox/actors/sources/quaternius-characters/FBX/` (manifest.json)

NPC 모델 22개는 모두 LFS 포인터가 아닌 원본 바이너리 Git 객체로 복사했다. 내역: Pirate, Worker, OldClassy, Casual, Soldier, Chef, Doctor, Casual2, Casual3, BlueSoldier 각 남녀. 직업 배치는 화면용 제안이며 실제 NPC의 게임 능력치·세계관 사실관계를 정의하지 않는다.

라이선스: 모든 자산이 CC0-1.0으로 상업적 이용·수정 가능하며 출처는 추적한다. 최종 사용 전에 해당 게임 시대에 맞는 외형·재질 재구성이 필요하다.

**실제 게임 적용 전 단계**: GLB/OBJ/FBX는 GitHub에 확보된 원본이다. Roblox Studio에서 MeshPart로 변환·가져오기, 앵커·충돌·크기 조정, 모델 배치 및 서버/클라이언트 로드 경로 검증을 거쳐야 한다. 이 작업만으로 Roblox 체험의 항구가 표시되거나 게시되는 것은 아니다.

## 2026-11-06 추가 확보: 항구·선박 3D 모델 32개

- 폴더: `naval/`. 원본: Kenney Pirate Kit 2.1, https://kenney.nl/assets/pirate-kit (CC0-1.0, 상업 이용 가능).
- 배·보트·난파선·돛대·대포·화물상자·성문·항구 방벽·잔교·감시탑 등 기존 자산과 Git blob SHA가 중복되지 않는 32개.
- 다운로드 방법: https://github.com/Hidencod/tge-assets 의 `packs/pirate-kit/` GLB 바이너리를 GitHub API로 받아 원본 Blob SHA와 일치하도록 저장.
- **상태:** GLB 바이너리 확보 및 해시 검증 완료. Studio 수입·런타임 로딩·게시 검증과 다름.

## 2026-11-06 추가 확보: 3D 모델 48개

기존 저장소와 모델 SHA가 겹치지 않는 자산만 내려받았다. 원본 바이너리 Git 해시와 크기를 확인했다.

| 폴더 | 수량 | 역할 | 라이선스 및 원본 |
|---|---:|---|---|
| `castle/` | 22 | 성곽·관청·도개교·탑·성벽 | Kenney Castle Kit, CC0-1.0, https://kenney.nl/assets/castle-kit |
| `interior/` | 7 | 서재·주점·길드 실내 가구 | Kenney Furniture Kit, CC0-1.0, https://kenney.nl/assets/furniture-kit |
| `relics/` | 8 | 동전·유물·탐험 장비 | Kenney Mini Dungeon, CC0-1.0, https://kenney.nl/assets/mini-dungeon |
| `terrain/` | 11 | 동굴·폭포·다리·탐험 지형 | Kenney Nature Kit, CC0-1.0, https://kenney.nl/assets/nature-kit |

원본 바이너리: https://github.com/Hidencod/tge-assets/tree/main/packs
이번 추가 확보 합계는 해양 32 + 성곽 22 + 실내 7 + 유물 8 + 지형 11 = **80개**다. 원본 SHA 불일치 0개, 동일 SHA 중복 0개. 게임에 실제 적용하려면 별도 Roblox Studio 모델 수입과 실행 검증이 필요하다.


## 2026-11-06 추가 확보: 기존 저장소 전체 중복 제외 59개

1600~1700년대 항구 교역, 학자·주점 실내, 해양 및 유적 탐험에 필요한 GLB 원본을 추가했다. 모든 모델은 Kenney CC0-1.0(상업 이용·수정 가능)이며, 바이너리 출처는 [Hidencod/tge-assets](https://github.com/Hidencod/tge-assets/tree/main/packs)이다. 저장소 전체 Git blob SHA를 대조했고 이미 존재한 동일 바이너리 5개(`books`, `bookcaseopen`, `desk`, `chair`, `chairdesk`)는 다시 넣지 않았다.

| 범주 | 신규 수량 | 공식 출처 |
|---|---:|---|
| 실내 가구 (`interior/`) | 7 | https://kenney.nl/assets/furniture-kit |
| 교역품·식품 (`cargo/`) | 20 | https://kenney.nl/assets/food-kit |
| 나무·유적·지형 (`terrain/`) | 18 | https://kenney.nl/assets/nature-kit |
| 납골당·촛불·유적 (`terrain/`) | 7 | https://kenney.nl/assets/graveyard-kit |
| 유령선·항구 소품 (`naval/`) | 3 | https://kenney.nl/assets/pirate-kit |
| 유적 구조물 (`terrain/`) | 4 | https://kenney.nl/assets/mini-dungeon |
| **합계** | **59** | **CC0-1.0** |

각 모델은 원본 Git blob SHA와 저장소에 업로드한 바이너리 SHA를 1:1 대조해 일치했다. 총 크기 1,450,976바이트. 기존 80개 신규 확보 모델과 별개다.

| 신규 파일 (assets/ 상대 경로) | 원본 팩 | 원본 및 저장 Git SHA |
|---|---|---|
| `interior/bookcaseopenlow.glb` | `furniture-kit` | `3daa396e11c843a5da87ab6547a279731e6eba58` |
| `interior/bookcaseclosedwide.glb` | `furniture-kit` | `e508f7738fc99a383242c6d0a013351026f6c25e` |
| `interior/coatrackstanding.glb` | `furniture-kit` | `1ea916e1dbe4964c77ecaad7d7893e5231546bc3` |
| `interior/tablecross.glb` | `furniture-kit` | `54b42407d0acd3c793f6e2553d4aec98944d3e6e` |
| `interior/beddouble.glb` | `furniture-kit` | `1b0efacc4dda050a6abc34974cb692010d29b81c` |
| `interior/ruground.glb` | `furniture-kit` | `ed464bca440a58a90319b80195576caaf75e7ab9` |
| `interior/sidetable.glb` | `furniture-kit` | `061724e768063fae18b226fdee0e31ca0a133969` |
| `cargo/cheese.glb` | `food-kit` | `f523d7a6e3885626d4a69c74e81d9363a959c502` |
| `cargo/fish.glb` | `food-kit` | `8997ccb79bc4cfa1b08d22ce5d3567d0921294bd` |
| `cargo/wine-red.glb` | `food-kit` | `6ddd9f2ddfe0d7f1d82d2f2cf4ac8c0d4939fa7c` |
| `cargo/wine-white.glb` | `food-kit` | `149f7a8c316aed123982058a35d70860a49f29eb` |
| `cargo/honey.glb` | `food-kit` | `3970c5ca45b4f5b5bc4f54ad34230a04757ac1b8` |
| `cargo/grapes.glb` | `food-kit` | `9d41038868d54c4708c423fae894f3c07ab0cc5b` |
| `cargo/loaf-round.glb` | `food-kit` | `2c19dc82d807e8ad9411e523ba3eef3f5b024443` |
| `cargo/bread.glb` | `food-kit` | `69dc08551a23995a07adf7eb8c705981c1b68d51` |
| `cargo/meat-raw.glb` | `food-kit` | `c6cb99629071f793bd5110daee3fdb3d74fa9db1` |
| `cargo/mortar-pestle.glb` | `food-kit` | `b68dbfeb3d0a02554c9e7fd310d2f80898b13853` |
| `cargo/mug.glb` | `food-kit` | `b8675756a4703267505cf10a1e5ee8c27cad2394` |
| `cargo/pot-stew.glb` | `food-kit` | `979fed26757f79984effcf7b7e7f70929abde68c` |
| `cargo/mushroom.glb` | `food-kit` | `6103f326994036d80f7b92c41af1ffc46f8fb524` |
| `cargo/apple.glb` | `food-kit` | `ca37b42743688c2f12b5af8032002836ef8b3f68` |
| `cargo/pear.glb` | `food-kit` | `a02024157d51797aa186e5eb3d0933b78a70ec3d` |
| `cargo/onion.glb` | `food-kit` | `54d6574030837c67f4c02243bb27409eb530efa7` |
| `cargo/egg.glb` | `food-kit` | `5b0adebd45851c35febe61ab078f6202887f1559` |
| `cargo/whole-ham.glb` | `food-kit` | `cca4419ff1e5e9861e7dd669bce7cfaa1124a35b` |
| `cargo/glass-wine.glb` | `food-kit` | `c8e9c99469961019631be3a20e2216b0a0fb356a` |
| `cargo/plate.glb` | `food-kit` | `4b0db4357f090fff180fbd3b853df828d1189330` |
| `terrain/tree-pinedefaulta.glb` | `nature-kit` | `f1217a9ee5b1d8f2027d39fe6bd151d20be5ab84` |
| `terrain/tree-oak.glb` | `nature-kit` | `b136723ada4b5574b71f727120ab21fa579bf2fb` |
| `terrain/tree-default-fall.glb` | `nature-kit` | `8a514472fe5a76bb2fe3111b07d8cc8aabc4b747` |
| `terrain/plant-bush.glb` | `nature-kit` | `185be95ecccc59f8edc874587508c44b6a39431b` |
| `terrain/statue-ring.glb` | `nature-kit` | `bd23caa179555b43231d948ba1df469344eaa898` |
| `terrain/statue-obelisk.glb` | `nature-kit` | `656884e6de99216b6fe3a086f5aee30e2fa188ef` |
| `terrain/statue-column.glb` | `nature-kit` | `2d9a5ceef355d101d14b616794250a498724cf4c` |
| `terrain/statue-columndamaged.glb` | `nature-kit` | `429c8307c0c426d5ed556c0ddee894955c8a12fe` |
| `terrain/statue-head.glb` | `nature-kit` | `2a56399bf11c1ab605f52430b6c6d8a2463dfda4` |
| `terrain/cliff-rock.glb` | `nature-kit` | `8f459cb36a34408717b0f94d2decd0c19769cc8d` |
| `terrain/cliff-steps-rock.glb` | `nature-kit` | `0900c6f1ccb1d7caffbc5f168547e53a0cca3422` |
| `terrain/cliff-waterfalltop-rock.glb` | `nature-kit` | `0cac0d2d35f8b146cb63c64cbbb0a4ebc15d9083` |
| `terrain/ground-riverstraight.glb` | `nature-kit` | `07f61bdd1088480952c203c42b8f6244e1b4237c` |
| `terrain/ground-rivercross.glb` | `nature-kit` | `f25cf3b9c1b9e76a1a5e977c94d7f1372121b7c5` |
| `terrain/platform-beach.glb` | `nature-kit` | `022004611a07e047b651e1ce2834961a9a5ba54d` |
| `terrain/hanging-moss.glb` | `nature-kit` | `3bcee23f43a3247699ef6aeb36a13ba6f692de08` |
| `terrain/tent-detailedopen.glb` | `nature-kit` | `2da465c639533893e97a27d975f37cd1066dbf02` |
| `terrain/log-large.glb` | `nature-kit` | `52e362e62522cc0b14d7102b5bdd4216935f5d3b` |
| `terrain/candle.glb` | `graveyard-kit` | `717fcda0b5370b61c20ab4945bdc9189038ebea6` |
| `terrain/candle-multiple.glb` | `graveyard-kit` | `28ccf153b5b09638c7ee3c7830a1516a530c4bfd` |
| `terrain/altar-stone.glb` | `graveyard-kit` | `515adee803cb835346d32e06455795216d7a51bf` |
| `terrain/debris.glb` | `graveyard-kit` | `6b3127e2588cd43da267cf053ee9edb759375f85` |
| `terrain/crypt-large.glb` | `graveyard-kit` | `a81c77835a237ab826be88a684d123b3b43a20cf` |
| `terrain/lantern-candle.glb` | `graveyard-kit` | `c05c1959722b029bdbf626600987ea3411bddcfe` |
| `terrain/pillar-obelisk.glb` | `graveyard-kit` | `3b314e43f82ca6e9ede30d90e1e207a5776f9035` |
| `naval/ship-ghost.glb` | `pirate-kit` | `61a6d57a6ff37c237d1af1b0cf5e72aa1dbabd96` |
| `naval/bottle-large.glb` | `pirate-kit` | `cb8eaf09d69df178cb5010b899ec130ab38c0f66` |
| `naval/flag-high-pennant.glb` | `pirate-kit` | `d98728aa957ebed7744c1feb2a68832cf9900107` |
| `terrain/column.glb` | `mini-dungeon` | `b02503a9148449d579a13b7bd811c859d872b4bd` |
| `terrain/trap.glb` | `mini-dungeon` | `d54094ff7982094d1a8f0664b2f52b23513bcd69` |
| `terrain/wood-structure.glb` | `mini-dungeon` | `a17f12921ad3c9bda33e610de55cba39bd505303` |
| `terrain/wood-support.glb` | `mini-dungeon` | `04ea1715b727af2f29d2ae8e55aeda8d6c24d62c` |

**수입·게시 미확인:** GitHub GLB 확보는 Roblox 체험 내 MeshPart 수입, 게임 장면 표시, 터치·저장·실행 검증이나 게시 성공을 뜻하지 않는다.


## 2026-11-06 항해·항구 심화 모델 44개 (원본·변환 이력)

1600~1700년대 대항해시대풍 항구 장면에서 선박·상업·항구 하역·도시·성곽·탐험에 직접 쓰일 CC0 모델만 선별했다. 중복 판단은 저장소 기존 경로와 Git 바이너리 SHA로 수행했다. 현대식 선박·자동차는 대상에서 제외했다.

| 출처 팩 | 신규 수 | 원본 라이선스 확인 |
|---|---:|---|
| Watercraft Kit | 7 | https://kenney.nl/assets/watercraft-kit |
| Retro Fantasy Kit | 7 | https://kenney.nl/assets/retro-fantasy-kit |
| Fantasy Town Kit | 12 | https://kenney.nl/assets/fantasy-town-kit |
| Castle Kit | 7 | https://kenney.nl/assets/castle-kit |
| Survival Kit | 6 | https://kenney.nl/assets/survival-kit |
| Modular Cave Kit | 5 | https://kenney.nl/assets/modular-cave-kit |
| 합계 | **44** | Kenney · CC0-1.0 (상업 이용 가능) |

원본 보관소: https://github.com/shorepine/kenney/tree/main/3d . 원본 GLB는 `Textures/` 외부 이미지를 참조하는 경우가 있으므로 원본 PNG를 GLB 내부 바이너리에 병합했다. 검증된 원본 Git SHA는 기록하고 결과 GLB는 기존 자산 폴더에만 배치했다. 외부 텍스처가 없는 모델은 원본을 유지한다.

| 자산 파일 (assets/ 상대 경로) | 원본 팩 | 원본 SHA | 변환 후 SHA |
|---|---|---|---|
| `naval/boat-sail-a.glb` | `watercraft` | `9f3ef55ee1c156adef2092a9afb5ad3789c0def6` | `635f1dd7ec4464c9b1c40fe7e1742cbcc5ed836b` |
| `naval/boat-sail-b.glb` | `watercraft` | `c6adaf1f95c5c6e4dc9a79ddc572be592d03b507` | `a84df4760e4383831307be29e8f4d860179d1a80` |
| `naval/boat-fishing-small.glb` | `watercraft` | `b7eb2124bd13de8fcc7494ae2b686277b7c0eb94` | `d2882048cd45795de5cdcedcf303c5f200f34dde` |
| `naval/buoy.glb` | `watercraft` | `82dabeea8174dafc09fbb48a152588856afb52db` | `07466c626cf938ac62fafa36497022552ea67561` |
| `naval/buoy-flag.glb` | `watercraft` | `060d8b28cd4d5d4546da2dce49207f8e5f96e52a` | `bb3124be4259998dca55e90bc5d9cdb2e4094472` |
| `naval/cargo-pile-a.glb` | `watercraft` | `33c4f4c4e515a3d4e615fb32f9ee69d344f6c1ae` | `9d56c9fe7c76f8cc93a6f3c5c964b206ea834a87` |
| `naval/cargo-pile-b.glb` | `watercraft` | `ff6c63831ef30beaa72d84b3b28bc0f9ee8affe7` | `188bb8f405547d1d52ec8dd77c05d549730f7bdc` |
| `naval/dock-corner.glb` | `retro-fantasy` | `e55271744d02e727e7ff89491718691f62b5d950` | `b2d61de3cb92e31db7a76a712278cf38b25dc916` |
| `naval/dock-side.glb` | `retro-fantasy` | `b2daebf8ac9afdff328236f9df6c315558195c5d` | `1109c1345533f13194670817290cf8f3a43d82f8` |
| `naval/pulley-crate.glb` | `retro-fantasy` | `95bf64a3018df0fcd06bf79926c7cbdb9cc4f907` | `9b213f236367bea0f5a06f48947d30489fbc2907` |
| `naval/pulley.glb` | `retro-fantasy` | `7942814af44f8619ef7657b027fabb57138f64fc` | `202a693c4ecaf3fa32783d4e7c42bc7e23aac270` |
| `naval/detail-crate-ropes.glb` | `retro-fantasy` | `38153f8f5e920a02b9e2c60b7a64a2d91d333df8` | `81aaef04c00fa2ca8b9837662b7808025c57c600` |
| `naval/detail-crate-small.glb` | `retro-fantasy` | `7aee620a69b06a4510ff78ec693f370db04a4e47` | `62674c9fb0bdef63189c0c6bdb96dbf00891679e` |
| `naval/ladder.glb` | `retro-fantasy` | `6dd4968d0d38b836785c2e2591a577245246adfa` | `bf80b3aeab292fc54003838d19dbbc7e27282c24` |
| `town/stall-green.glb` | `fantasy-town` | `f2c404cc822ff2699655759313f40414db644575` | `97120efc6a5939f7cb001d4db567efde45054c2e` |
| `town/stall-red.glb` | `fantasy-town` | `8c42e92b7cde4416a9abad62aaca126b3115be4c` | `4a7bbecec6985267879c8a927564db687341b863` |
| `town/stall-bench.glb` | `fantasy-town` | `c3c40b772b7a48a4ee63d6c4276cc174ead87773` | `b6a9b20c0bdbc4689986df19ac9962a80c201a05` |
| `town/stall-stool.glb` | `fantasy-town` | `86226c9419fa46c8575e538b58e08ba765e500bc` | `37c655236e017d5c23e33d184d4248c8fc7a145a` |
| `town/balcony-wall-fence.glb` | `fantasy-town` | `f11e1e56fcc8204c484d150e64f3ea58de40cb7a` | `e64b88eee8eb69023b77b7f2b7eca3083e84431b` |
| `town/balcony-wall.glb` | `fantasy-town` | `5d137c5f534655328b736818f14b7b10a1e053d1` | `01e6de705762ecd48aa60c3a9bb0717084a5300c` |
| `town/chimney-base.glb` | `fantasy-town` | `0599f2170914788685077ac1133e3506368d5381` | `f8c9b7e18cf0670092fe81dfb32898cdcef22b02` |
| `town/chimney-top.glb` | `fantasy-town` | `7e0046fb2d3d5fe06ebae30c9280224fa7dcb583` | `a885ae025ef2c786a3eaf99f75cf435e1fcf6d8e` |
| `town/fountain-square.glb` | `fantasy-town` | `63ba864c03f153c658206f54995461f2f657c150` | `88a3adbeb7509baa0b81068d25ad305cb03de225` |
| `town/roof-high-window.glb` | `fantasy-town` | `f733120c84b81ebe654b4c5e9e92dcb9c3f9136f` | `a439b026848581d4d89f6d5ab9c8427b95185176` |
| `town/wall-detail-cross.glb` | `fantasy-town` | `d1263d7aa36a0951f960464ef6d5b2cd67bc359f` | `0bcf94412c9be3c2025bfa34f35833473eab05da` |
| `town/overhang.glb` | `fantasy-town` | `f9c4a03c9418236ac4a62b29905a7a954adeb755` | `a7884f49f23ee6d3391ed0be6b1bfa334e2f2306` |
| `castle/flag-banner-short.glb` | `castle` | `866e6a4df4d581d67b7ec36ee3ddae7bbfbd8758` | `0d9bd15c549bc8cc2e2a7fef12688cfea46bc19e` |
| `castle/tower-hexagon-top.glb` | `castle` | `b6be4052a30d087dfaaef8e82becf06aebb165f1` | `5ab8d3d8b08fb2c215e87798d84a7f8901b38710` |
| `castle/tower-hexagon-top-wood.glb` | `castle` | `be5026ae4987581d3f3b52ca2ad49cc301f49546` | `defe94397cf7780906c325bb74b00d77fece5f3f` |
| `castle/tower-square-mid-windows.glb` | `castle` | `1cee8fb75fb0a3868e551ec0ba52132659858ab5` | `e86eb6dcd263afc1b289358ca3c0763f68a42832` |
| `castle/tower-square-mid-door.glb` | `castle` | `cddb5eada681ac388b1108835a192c9b62b676db` | `7010ce0b1fe8b831ad804624212b5ed59a857f01` |
| `castle/wall-corner-half-tower.glb` | `castle` | `2e4f83a21442aa5b437db695c010669d809edeae` | `63e4675f4b7fce9d7c1c683b2b58bbee9d00492d` |
| `castle/wall-narrow-wood-fence.glb` | `castle` | `76b6d9a9d83146b2eea0d870ee136751bd614c0b` | `a397159128383a2e9861ac7bcd66b125b878e964` |
| `cargo/barrel-open.glb` | `survival` | `575b549969286c70b373de71c9a30975a1383b63` | `10535836d704e0b42d3fdd8c42f980595225b733` |
| `cargo/bucket.glb` | `survival` | `25cdd1f278c0c55cef4f319f429b1e8f69eb5343` | `e6feb1a202f2b996bdee01f2a5b4c35b66dc4c54` |
| `cargo/resource-wood.glb` | `survival` | `8ccf9b02fc6395eba4530625118f739b48730462` | `8042250eefa1d21084b579becd4c3f28bbf851d0` |
| `cargo/box-open.glb` | `survival` | `2155d3297139335208ce1a7074bbcc5763be67cf` | `c9d63f7b93fe152b7779a429796035bff33e2a25` |
| `cargo/fish-large.glb` | `survival` | `60949555b71d44e42e85e7357b703738fe047c87` | `f86c2c2756fae7e836d802a6d464dcbfde261528` |
| `cargo/chest.glb` | `survival` | `b2ea6da074bcf316201c3cafd08ce46eee98a9c5` | `96079727e7841971f57250381bc4c684c8d35317` |
| `terrain/gate-rock.glb` | `modular-cave` | `4e784f959a00c9ba25a0eb57e0ce9c80b720c329` | `4b6f7957c243c52e712955aeae6b62909d9c26ac` |
| `terrain/gate-overhang.glb` | `modular-cave` | `8697677a002c325db6b0c917ad732d5050a44ff1` | `5665bae52fea2773d8b48710a04c10ef70978292` |
| `terrain/gate-metal-bars.glb` | `modular-cave` | `f150aa6694bb7cc305dd086439d1e21cb3c96ba7` | `fd4cbfd328e0b5911bd01d61fd48b3e60a16424a` |
| `terrain/template-floor-layer-hole.glb` | `modular-cave` | `5b64f27866f0765eeb4a0e058f00d578afc19378` | `59beaa5c2cd0c431f21fbf29da25cc96750b79c0` |
| `terrain/template-wall-stairs.glb` | `modular-cave` | `ca465753ed99a1ea9fd6a13f3a4342918edc9061` | `f32afaf0fcea8bf81d59480c36db8187a7085b2f` |

검증: 원본 SHA 일치 및 변환 결과 GLB 헤더와 파일 길이 일치, 저장소 내 신규 바이너리 중복 0. 신규 파일 **44개**다. 실제 Roblox 자산 ID 등록은 `tools/mare-essentia-upload-assets.mjs`와 기존 수동 워크플로가 담당하며, 승인된 ID를 생성하기 전에는 `assets-registered.json`에 가짜 ID를 넣지 않는다. 엔진 구동·모바일·게시 검증 전에는 게임 적용 완료로 표시하지 않는다.


## 2026-11-06 교역물품 긴급 보강: 저장소 검증 원본 9종

마리 에센시아 교역 화면용 실물 3D 물품을 신규 확보했다. 기존 `fantasy-survival`의 실제 Kenney CC0 GLB 원본 Git 객체를 재사용한다. 파일 자체를 변경하지 않으므로 SHA와 라이선스 증거를 보존한다. Roblox 자산 발급 ID는 기존 `owner-mare-essentia-assets.yml`과 `tools/mare-essentia-upload-assets.mjs`를 통해 실제 등록된 경우에만 기록한다.

| 신규 교역 자산 | 기존 검증 원본 | SHA256 | 공식 라이선스 |
|---|---|---|---|
| `cargo/cabbage.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-cabbage.glb` | `5d008e7ee6e8c6f5d0dd6ed5d7ef48c0b4d760d0cfc14066e54c00c1ae203ad8` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/carrot.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-carrot.glb` | `76d52ef42f985d6bee2b4f6a763e049b008484e528181e1bbca8dda9bbb00f2c` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/corn.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-corn.glb` | `0306694d119f64f779e6c531010ee34f3d80eca2a0a7f32083ad4a7e70b902cf` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/loaf-baguette.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-loaf-baguette.glb` | `0f0ba68e0f6140a48541c6bf2898dea47488a6ab22201d04e2a4b70430f6069b` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/meat-cooked.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-meat-cooked.glb` | `8e8f680dcb5fbf3f439235fe8b6d489ea8ec5f4d546c3cd9dc5c6f73c27ae305` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/pie.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-pie.glb` | `1e4d8b334dcedf7a572ab6f7d17030b30bb7c5799c5ad4580eb2e82641d967e9` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/pumpkin.glb` | `roblox-games/fantasy-survival/assets/village-extra2/food-pumpkin.glb` | `df2ae59e7bfa8649ce66e75956462a13d55969009654e982188c9655aa734d00` | https://kenney.nl/assets/food-kit · CC0-1.0 |
| `cargo/resource-planks.glb` | `roblox-games/fantasy-survival/assets/village-extra2/survival-resource-planks.glb` | `0605b3c34f5f4d6e02e60a48c575044a28611a06c24ce1fad7a9429c37492124` | https://kenney.nl/assets/survival-kit · CC0-1.0 |
| `cargo/resource-stone.glb` | `roblox-games/fantasy-survival/assets/village-extra2/survival-resource-stone.glb` | `76e2e7412a5ccc726852dd74705c4070dbb8bce6768674a474bdde66e56f28aa` | https://kenney.nl/assets/survival-kit · CC0-1.0 |

상태 구분: 저장소 바이너리 확보 및 원본 라이선스 확인은 로블록스 서버 실물 로딩·게시 성공을 의미하지 않는다. 게임 경제의 상품 수·가격·밸런스·저장 구조는 변경하지 않았다.


## 2026-11-06 2차 긴급 교역물품 8종 (원본 바이너리 직접 다운로드)

Kenney Food Kit 2.0 · CC0-1.0, 공식 원본 및 라이선스: https://kenney.nl/assets/food-kit. 바이너리 미러: https://github.com/Hidencod/tge-assets, 소스 리비전 `ea2f2aa1ca8da0898330c97df8a5489976b051d0`. 원본과 저장소 Git Blob SHA 완전 일치. 무역 관련 모델 확보 단계이며 Roblox 게임 경제의 상품 목록은 변경하지 않는다.

| 신규 파일 | 원본 SHA |
|---|---|
| `cargo/bag.glb` | `6aa5459a0135a51aeb771b814985b68516b67559` |
| `cargo/bag-flat.glb` | `d12f4823498076ba9f58dba8ec8484ed3f428e39` |
| `cargo/banana.glb` | `86df90926907e9645b7bca4e3b4d9c04a7baede1` |
| `cargo/beet.glb` | `6ce4cb7366466f04e6734a48223cb01b668527cb` |
| `cargo/bottle-oil.glb` | `09ca2ea87c231a59a4f659213e1d45da89433c1b` |
| `cargo/coconut.glb` | `eb6e810cc029f80cff28d985076e41106be33736` |
| `cargo/cup-coffee.glb` | `37cff52a462ec1c843ba8abe0ac45e0e7905af50` |
| `cargo/cup-tea.glb` | `6a2009a2092053ecc445f6fac0f4df1a1cf856ee` |

로블록스 모델 업로드와 게임 내 외형·텍스처 검증은 별도로 필요하다.


## 2026-11-06 3차 교역 농산물 8종

Kenney Food Kit CC0 (https://kenney.nl/assets/food-kit) 신규 원본 모델, 바이너리 미러 `Hidencod/tge-assets` 고정 리비전 `ea2f2aa1ca8da0898330c97df8a5489976b051d0`. 소스와 대상 Git Blob SHA가 동일하며 `cargo/`에 파일 추가. 실제 Roblox Asset ID 및 게임 표시 성공은 기존 등록 흐름의 결과 확인 전까지 미검증이다.

| 신규 파일 | SHA |
|---|---|
| `cargo/cauliflower.glb` | `71d5a5285fefa7cee6a70464948ce213bfdbbc73` |
| `cargo/cherries.glb` | `6af993dfe8a5d611d8b36d4853cccc99a8286a36` |
| `cargo/eggplant.glb` | `7072b23301dd8bc660b28d3b425ea1cfeefd3328` |
| `cargo/leek.glb` | `1c7cc7e186a00df723f4e4e1a04d32e7144f127c` |
| `cargo/lemon.glb` | `25d5c40f52fc76482ea1076d85f1fab2c2833a2f` |
| `cargo/orange.glb` | `98c6e4b44e020b4e715fefad54c575e81f02c143` |
| `cargo/pineapple.glb` | `f9ce8b314b4e3d37376db7697653493883d28350` |
| `cargo/strawberry.glb` | `1320622041f4c0854ff160126a70d02429084e72` |


## 2026-11-06 4차 교역 해산물·향신료·식량 8종

Kenney Food Kit · CC0-1.0 공식 허용: https://kenney.nl/assets/food-kit. 원본 저장소: https://github.com/Hidencod/tge-assets, 고정 리비전 `ea2f2aa1ca8da0898330c97df8a5489976b051d0`. 아래의 Git Blob SHA로 원본과 저장소 바이너리 동일성을 확인했다. 소금통·후추 분쇄기는 교역소 연출용 소품이며 대량 화물 그 자체는 아니다.

| 신규 파일 | 원본 SHA |
|---|---|
| `cargo/mussel.glb` | `290e382f21a861c1d6195a234e73baed37f71b47` |
| `cargo/mussel-open.glb` | `09702eb91de443ead61eee17333b0056a700d481` |
| `cargo/pepper-mill.glb` | `31055728a7f25a9aa34a7763daaf25cd35f97ab0` |
| `cargo/shaker-salt.glb` | `5279d993aa46427c8a229f17ea05ffb8a580b566` |
| `cargo/radish.glb` | `26bdc90a0c71f868f77c145e2133ff58742df3a6` |
| `cargo/tomato.glb` | `47068b912f517c7aa67cdcfa4c25362134b56fc4` |
| `cargo/meat-ribs.glb` | `0189c968be79815c38f5f361ccbd59e278ec8acc` |
| `cargo/sausage.glb` | `1ab2174d07093b9657b7681b76a60a6c4e4c7c4f` |

미검증: Roblox 실물 모델 업로드/권한/배치/텍스처/모바일 런타임/배포.


## 2026-11-06 교역 원자재·직물·보석·화물 34종

KayKit Resource Bits 1.0, 제작자 Kay Lousberg. CC0-1.0, 상업 이용·수정 허용. 공식 출처: https://kaylousberg.itch.io/resource-bits 및 https://kaylousberg.com/game-assets/resource-bits . 원본 미러: https://github.com/GeorgeQLe/assets-kaykit-3d-props , 고정 리비전 `4376b8becf4218424edaba18c0e43a5989c189f6`. 미러 동봉 `LICENSES/KayKit-CC0-License.txt` 확인. 원본 GLTF+BIN+텍스처 69개와 라이선스 1개의 Git Blob SHA 검증. GLB는 원본 메시·재질·UV를 바꾸지 않고 외부 버퍼와 텍스처만 내장해 패키징했다.

이름이 없는 보석의 광물 종류 및 직물의 섬유 종류는 확정하지 않는다. 항구별 특산품·가격·저장 구조는 변경하지 않는다. Roblox 등록은 기존 `owner-mare-essentia-assets.yml` 및 `mare-essentia-upload-assets.mjs` 사용. 실제 등록 ID·Universe 사용 권한·게임 내 표시 결과 확인 전까지 미검증.

| 파일 | 원본 GLTF Git SHA | 원본 BIN Git SHA | GLB SHA-256 |
|---|---|---|---|
| `cargo/copper-bar.glb` | `62ba03eb45d9f3bab7d37e3a5466749fbdece4c3` | `dd4213281bcd636f92ecd6cf3d5e2161a0ab1d21` | `6e6e3d7a4287860f43dd5f2fe948e5077ddef291dfb05120d1901c2780816dc2` |
| `cargo/copper-bars.glb` | `3b1b595ab692c26e9d6fd4282bae12cb7fb8fe9b` | `137101244d5bfcc87cfc0750aa4693d80ef80734` | `65468366a31b1549c154fd31597d8198a39d0fb1c151fb91ee951ae0afa9bca4` |
| `cargo/copper-nuggets.glb` | `2060ff1f8ce67a809563869a0f59ae9dd92b8b31` | `cf96594265205429f42b01eb1fd4048ae1427b13` | `5bbdde0572d7ae4a850be0408689c8926290407dc60185bb08444480a7fdd90a` |
| `cargo/gold-bar.glb` | `2f19e6c9a05e85248e0e7a36f1fa956689aa69ff` | `52e56cc45dca6b90569b0f18515dee31a1ba2b6e` | `385e7342e94daaf4b0c13cd7d893970c9095f4d41cc71274479c2bcffccb28d4` |
| `cargo/gold-bars.glb` | `8294e75b86d4473645b54d9230eec4957978f4fd` | `6dfdc31d8145b7a6052e73eb94cc2797495cd6ab` | `0454f8d78dda205b0dd23de4be4dc21647550ea9a09ca6b6cad42fc1d19dc93e` |
| `cargo/gold-nuggets.glb` | `8ed7406393b242664b7d5e084a96be26e014a0a3` | `5e878550ccf32bcabd31196dc8ec7a380f0ff51e` | `83e2a9f255b52ec267bb39f3820ba1be7adacd853b0cb334874bf904259ca5b9` |
| `cargo/iron-bar.glb` | `fb11fcda2eaeff16f6df39957f20605bb30df670` | `f960cffc97ecc006516dca6cd2da72256313743c` | `be7b4ee78a37a470ed6cd08deaaadb8df1e406476d7c5d5104762a290cb19693` |
| `cargo/iron-bars.glb` | `6522f0286d5cb3a5e2a0d3e62021ac124f9c1252` | `e30c8686f6c6bcddf60c5e8e9fa10e1b04720403` | `b6c05e0db465b6379952912f4a506da7cd2b2c2d5d9292c768d6cf74d64405ff` |
| `cargo/iron-nuggets.glb` | `d936e84917b1b9eec9e16e69d712496c0aaef156` | `21f0323678c70b4340b1e4dd360ff00c6cacea82` | `c3a77d0ae92201288cd7979c1127b8958d73671d688062b63a113aaa168842aa` |
| `cargo/silver-bar.glb` | `31d1c7551862f74f948b0bd234da22eb0f27f5f5` | `489f0ba637bd550ee640803c9e7f2c0e0c057508` | `c6ca3f618246a3ded65c93611878e60d3d8a25b77c38576e51a83b95eddcf525` |
| `cargo/silver-bars.glb` | `aa17f92ff8596dd6c0a21587d7934303d3175c05` | `c48208008f973c4221b732b650201cae42b0fe97` | `25dca8a8d1dc1235e2e859b0e45fea23662d4f83ff8780a437d5d97aba02805d` |
| `cargo/silver-nuggets.glb` | `fef1a3645862fa71de05aace640900bd9b89a73d` | `e980b4fa657a47e4c369b55fd495d4e0fca7b670` | `166b0e3ccd49bd81b73051034bb24d3c087818a519ef31593673e6ebdd240e20` |
| `cargo/textiles-a.glb` | `b6328eb10fd79e0af4248822ca1dfba9fe10af3a` | `5742c9f7a16665da9ad31661df1c05cd40c8ea6f` | `ce81c2c7c15b73a3b3380eaeac3a32852321945c8d3d6a8b7425a8989eb19bee` |
| `cargo/textiles-b.glb` | `f027aa68c654329da624df0a9424a13b3bf942a4` | `e22d2223f3c39b402416f265b4c83a2d34eb4e43` | `f2fc9d3425946826ed7d5da0e979f06573c43cd6a65b35318f83ab68367ec4e0` |
| `cargo/textiles-c.glb` | `18db3f7fdbbb3bbe014f4ad70757d10a9adf5677` | `7aeca4fbbc19ff8164b2818bfefec116f6c704db` | `2d7a5aa760ba9f6803bba6da1f5eba1585a07c8f8b5383411386bdca7fbe9345` |
| `cargo/textiles-stack-large.glb` | `505b7c6c27f2e2e3c6ad95399c4a44fc62d7d482` | `2144078092c2ae33916c37fd7ac775de0d9a914f` | `a01b0aee6e25bd22a444b841d2597180b7d4790f0c9b0defd40dd8667b86f136` |
| `cargo/textiles-stack-large-colored.glb` | `0bcfd91eadecdb280543c033c453544a7bfbe4cf` | `fc59ce4a46ff39996f4ca0254195dd0f56745706` | `0ec3ba2ca20072155c3d170f0c4f4848df602d10611fe5508a70d92e1ae58a08` |
| `cargo/textiles-stack-small.glb` | `3b83155ac8ca20146b1188a7e49c7387456fb287` | `62976a4c9f50dad3b6105063fab56ab07a0388e9` | `ec57565a62acf4b1d76902561f39500425f9e9d5acdbd2857a061a3d205fd616` |
| `cargo/wood-log-a.glb` | `bed16dd56de2ccea7ae840ece7eaa30c8a4cde3b` | `3462f8a449c6e73b0bb893c40fc3e83c16182e8c` | `7c814dcee624df429aa81828b219c58c1cb18dce49bf737919aef8342e071dd9` |
| `cargo/wood-log-stack.glb` | `2a781efd80d3c717bc5e5a1aab5f09c8f01e18d1` | `fb078a5a53156a19dcd6f253df69b513f2233b3a` | `457874838bb6ec6c0019a7087330b895b704d1ac572700b57077216f2ac43824` |
| `cargo/wood-plank-a.glb` | `b6308fb681f8082683d848fd853c0f16a13505d2` | `896485350d44bc086e69f18a709e0c5a1c40822f` | `cf6f3f72f0359bb926b6d7c060dae2cfbcf772f0ac0551963d64cf97736cbc52` |
| `cargo/wood-planks-stack-small.glb` | `98b3bf8593c9d26a31b2e9205559299faa2a16a0` | `a4a22af0f593543f676b45ddf5567b8c6f4a215d` | `a5deaf27ca5221bf32e35236f75c2d20734ec03f6ca5c3c800501ef952c64a71` |
| `cargo/stone-brick.glb` | `2ee9ea4be57dbd023018a14ea9cc44837a5a69c6` | `0c5cfef320479d2b608fe2ed2ab67fb3f1228301` | `1795e9b294990e94f54ac6f3b5406a2ac7057cfe7a86cb99bb29822c444639c8` |
| `cargo/stone-bricks-stack-small.glb` | `cc0c13efbbcd127c073a66813943e790d98a481a` | `8723d0f56f059449d33a60cab661bb98876d1f9a` | `881d3a6b4b2c86dd0d66c2882fbb93775104f4650eeec03203c60c8fadbecb97` |
| `cargo/parts-cog.glb` | `b6ced1c10f64431274e31d98a8bee6dbdbe82897` | `55041d3412870e244a15df36bb7e5f0a66a55af7` | `c0a02c3d894ae231e3d6f18b65e157a291ac923445287c9143c77b02e0c0ece9` |
| `cargo/parts-pile-small.glb` | `ff5604d340e4d00c0a3fa868284ccc4d78ccec28` | `57e3ff2136ec04bb87a729e3968542199cbb6b88` | `77bf70bb33da6316b8726e65b2aea63db910f231a918320ba2e72e74784adaa3` |
| `cargo/gem-large.glb` | `2f653f9f4bf6d3e8fa1228a7e698ed92c51f6ae5` | `fedb6b6354311ec998ef90d7e791f6ed5d80b099` | `083942d6365accab2dfddb381097a9f57f502269b29470c9c66631bf859f26ad` |
| `cargo/gem-medium.glb` | `0f88ed6a8fb40afe65de2f4c7580853a5a633432` | `0eb08cc52131fb0d016cdfa96d4e52bb261a71d9` | `47dcca396ae4eb7904068cd8842a1211ad828ffbb16210d789b8d287d06b4f05` |
| `cargo/gem-small.glb` | `f9148255bd694e8fd48f829e689ae323ca2d3cd5` | `6c8e87900598651ca2559630632e5126f5790410` | `2ed43c725331a7d26ffec361d5a5579818e2835e9976cf014bdd87cfb3a61cf6` |
| `cargo/gems-sack.glb` | `9b13bd371dfdae856c1441700fbe97c413f2404a` | `b4e9fba27a1efb8ade7ef345cc25bc19ed5b6bbe` | `c0f370505c8cec22c7bb4d8e05f0e935666b69e7860b42bd35954244334d3e8d` |
| `cargo/food-flour.glb` | `e5769fb746e3974871f1df52497c9fa9810cafea` | `bb2a69c4adb6301318c14c8e12d947272613845f` | `a3a7c3a6a9160cc2e71d205b85dea84184f3fb9067e63c1a46a4cccc9747df9d` |
| `cargo/food-barrel-fish.glb` | `8fc4ac8127a99018f41370dd8f6890290b03fa24` | `016b92abea9d726824fa7758c9aeff94a491a08a` | `3f190e1410c001b2f047afcd227fa92deadd5749566c4be63a80bccf1f4a0d54` |
| `cargo/food-basket-a-berries.glb` | `01c244e9265ec9eb31f4ca6ee0891374e61fd068` | `429abfb5b2cd376aeee0ab0b9ee01382fd5a0627` | `7c52e814b8d2b920da1013684a2ba0d5ca2d20d9968ba7fb43f2b6ab845003c5` |
| `cargo/food-crate-large-apples.glb` | `da44ed07390e36b98c3157542d665724431a6912` | `1f9a659851c18788e75666cd34feb6ce670e1a16` | `43e77fc185893c8a3239d56ec5e352b1aeb347a99cc2dc9c92417d9721eb4836` |

공유 텍스처 Git Blob SHA: `b0e6fab6acb6af12a5eb81c50e9a125b39ca8c80`. 원본 라이선스 Git Blob SHA: `0db19d25d701192a4d5dc58860ce161f75f73968`.


## 2026-11-06 메뉴 아이콘 12종

출처: https://game-icons.net/about.html , 원본 저장소 https://github.com/game-icons/icons , 고정 리비전 `82d948812bfe3f269ef8f731dcdb07b08160edc4`. CC BY 3.0, 저작자 Lorc, Delapouite, Lord Berandas. 상업 이용·수정 가능, 저작자 표시 필수. 상태 메뉴에 저작자·출처·라이선스·변경 내용을 표시한다. 원본 실루엣 보존, 투명 배경·황동 색상·512×512 PNG 변환. Roblox Decal 등록·표시 결과 별도 확인.

| 파일 | 원본 | 원본 Git SHA | PNG SHA-256 |
|---|---|---|---|
| `icons/view.png` | `lorc/leather-boot.svg` | `32438660f191785b7f796a1bd4583a3b45f5f024` | `c72e8da52044913348d047e03eb949e6c87f7620c836ca94ea49bed2005118fa` |
| `icons/trade.png` | `lorc/swap-bag.svg` | `f60dbae65165df3a0d875c504c5aaae11d2c57ab` | `b734f67c49eded9e74218f1e99f7476a5a93a8a907417b7f72e2fc3a5d42cdd3` |
| `icons/harbor.png` | `lorc/anchor.svg` | `9d52b18992dde7d9fabd6c0d94eba258047f3d53` | `9eabd7e1abe11fb37539937d76c2b0cdfd86b06b74316cbed071ced1d712ddc3` |
| `icons/route.png` | `lorc/compass.svg` | `82985d65f6a03f47c2398a5c7f567bf4bfa1eab5` | `74370520a2630d9280974e4bad694c4d14bf46bb4bef91a110d4fe3784a90f49` |
| `icons/map.png` | `lorc/treasure-map.svg` | `29a7bc4c52c4931e889753738e1a3d076956f772` | `b2b1ea42f06390b1a377b79d71483aa749b11717c5dc356607d15b2c5150878a` |
| `icons/yard.png` | `delapouite/sailboat.svg` | `698a70a0b9d818649eda28ea912659af82e856a9` | `5bee15b39fee42d509c94d82e4362f0eea25da334078af53b0a08d7444ab40bc` |
| `icons/explore.png` | `lorc/spyglass.svg` | `13342c695e861724a747e393f8162083be7770de` | `0ebb8a02bc6e257534d822d219cd7a6495be991954c33491cccc41624c5e7ea1` |
| `icons/codex.png` | `lorc/book-cover.svg` | `739e94747990a3596e7a915e712a55091cfa7e06` | `86e3653206fc358f147ddc8c99da9e125d1b69e3a411745fe18dbb1aec98eec2` |
| `icons/tech.png` | `lord-berandas/microscope.svg` | `572a249dba5e13ec049716e9345d6bed1a3db3cc` | `f86e4d9b0a64048435f7cdf92c52ec4bd06a2204bee1267e67dd193a1392b452` |
| `icons/quest.png` | `delapouite/scroll-quill.svg` | `7712bda49c0244aa4304355f48c7ecdbc042f245` | `667e088e15f20f8aea319ca5720480cc572e73dfcd380e112817f12cc6f8ff25` |
| `icons/battle.png` | `lorc/crossed-sabres.svg` | `e5250e622ce85de087d54997ba488a8b5f7b4008` | `482381e2617bb6b4cd706677bc9afd0fec44461723c8ebee979eccde47ad4ee8` |
| `icons/status.png` | `delapouite/pirate-hat.svg` | `236c2b4772507c1376034510027fa6200c1a6e9d` | `269bc97cb9ee247d6927835bb8e5bd8799ca85da978fc24ea720a5bebfe3bfdf` |

## 2026-11-06 추가 확보: 3D 교역품·항구·마을 소품 26개

- 목적: 교역품 디테일, 항구의 화물 장식, 탐험 및 생산지 환경 모델 추가.
- 제작 및 권리: Kenney / Creative Commons CC0-1.0. 상업 이용 및 수정 가능. 원본 공식 페이지: https://kenney.nl/assets/food-kit, https://kenney.nl/assets/furniture-kit, https://kenney.nl/assets/nature-kit, https://kenney.nl/assets/pirate-kit.
- 바이너리 경로: https://github.com/Hidencod/tge-assets/tree/main/packs. 메쉬와 재질은 원본 자체 완성 GLB이며 임의 도형 생성물이 아님.
- 검증: 아래 26개 각각의 GitHub 원본 blob SHA와 대상 저장소 새 blob SHA가 일치하고 GLB 매직 헤더 확인됨. 기존 마리 에센시아 자산 및 저장소 전체의 동일 SHA 파일은 제외함.
- 적용 상태: **GitHub 원본 확보 완료. Roblox asset ID 발급, Universe 사용 권한, Studio/런타임 표시 및 게임 게시 여부는 별도 검증 필요**. `tools/mare-essentia-upload-assets.mjs`의 기존 자산 등록 경로가 스캔함.

| 저장소 경로 (assets/ 기준) | 원본 팩 | 원본 Git blob SHA | 바이트 |
|---|---|---|---:|
| `cargo/barrel.glb` | `food-kit` | `936bb5a946f4ac4693ef3c833a15e134205851a6` | 37544 |
| `cargo/bowl.glb` | `food-kit` | `28377e1ceff70380a07f42d097690e313a0fd3ea` | 17080 |
| `cargo/chocolate.glb` | `food-kit` | `a40f0690707b51407d105d7d06f232f5db03236a` | 23396 |
| `cargo/cheese-cut.glb` | `food-kit` | `bd63dbca1440c238cfdabf231475a2f092fba5d1` | 24192 |
| `cargo/croissant.glb` | `food-kit` | `228048f2bc0f1e1f9b966a945294f1051136f174` | 25100 |
| `cargo/fish-bones.glb` | `food-kit` | `efdbeda1ad4aedc3f48caf173f0cb006c992c1e1` | 44808 |
| `cargo/glass.glb` | `food-kit` | `0a4f2f1844b0d0e95b3145f59b5a35ef2f5f505b` | 14956 |
| `cargo/mortar.glb` | `food-kit` | `a99fe6638ed57b35ca1ae42520942b53f0e6a8b1` | 20948 |
| `cargo/plate-dinner.glb` | `food-kit` | `36c3757f3d04fae7120718854c5d1b62c8cbc2d9` | 38644 |
| `cargo/shaker-pepper.glb` | `food-kit` | `4d287a015ad22e63bb516a6a3673efd0e8f89fe9` | 20044 |
| `cargo/turkey.glb` | `food-kit` | `6341e793faf4bd371189028e94b9e5b9367e9fda` | 47864 |
| `cargo/coconut-half.glb` | `food-kit` | `d55c25f04f3ecec3c80e6d533140c72b26c0fa21` | 19056 |
| `cargo/lemon-half.glb` | `food-kit` | `be6290019a74734605ba4a32c94ab0dfcca889d5` | 21024 |
| `interior/tablecrosscloth.glb` | `furniture-kit` | `e55c74e4176ce0129619ee7dd984c58bf4024d1e` | 13852 |
| `interior/rugrounded.glb` | `furniture-kit` | `4827425a7448104a65b9109f8c2fffa53af8c72c` | 10876 |
| `interior/coatrack.glb` | `furniture-kit` | `3cddd8beed819c9553749ccd75a2475b1ca1f7d4` | 9948 |
| `terrain/crop-carrot.glb` | `nature-kit` | `045d5758f5c7ba263a1fb804b324c4429fe73362` | 12664 |
| `terrain/crop-melon.glb` | `nature-kit` | `225d5cf61c626d0bf6343034fc8b457f0787c5d7` | 13328 |
| `terrain/crop-turnip.glb` | `nature-kit` | `ac03d00ea292037d3e2024cb7229e6fd8c88927e` | 14308 |
| `terrain/crops-cornstagec.glb` | `nature-kit` | `3cc31d597809d0ff3b5a6a24d27fb3c52d44c862` | 11960 |
| `terrain/crops-wheatstagea.glb` | `nature-kit` | `7c710d2363c1b1804b5b77fe92e9320dedd39654` | 56228 |
| `terrain/campfire-logs.glb` | `nature-kit` | `bd23b59c1b662eb8e1f8675758fc507e5d7b109d` | 9284 |
| `naval/flag-pirate-high.glb` | `pirate-kit` | `75c2215a7c0fc1554ede772d9129846bf40456a2` | 25312 |
| `naval/grass-plant.glb` | `pirate-kit` | `a095edfb5bf6ff4df197f44d3ab2f055f45ac223` | 24492 |
| `naval/palm-bend.glb` | `pirate-kit` | `e4bba77d41664206bb32bcb353b38f6672426dd1` | 46624 |
| `naval/tower-roof.glb` | `pirate-kit` | `76be3cb9bd4083512d6168d92ff65d67c89dae44` | 21868 |

해당 모델의 실제 개별 로블록스 등록 및 권한이 확인되기 전에는 제작 완료/게시 완료로 간주하지 않는다.



## 2026-11-06 교역품·특산품 그림 전체 36종 및 실물 화물 연결

기존 상품 ID 36종 전부에 전용 512×512 PNG를 연결한다. 상품을 다른 물건의 3D 모델로 표시하던 연결을 제거하고 분류를 나타내는 품목별 그림으로 교체했다. 새 화물·품목·가격·드랍·보상은 만들지 않는다. 아이콘은 상품을 식별하는 UI용 그림이며 정확한 광물/섬유의 실물 3D 인증을 의미하지 않는다. 보유 실물 모델 중 철·목재·직물·생선·치즈·와인·오일·차·커피는 기존 항구 생산품 목록에 따라 부두에 배치한다.

Game-icons 원본 33종: https://game-icons.net/about.html , 고정 리비전 `82d948812bfe3f269ef8f731dcdb07b08160edc4`, CC BY 3.0. Lorc·Delapouite·Skoll 원본 실루엣 보존, 투명 배경·품목별 재질 그라데이션·PNG 변환. 상태 화면 저작자 표시 포함.

사프란: Tiny Speck Glitch CC0 원화, Bart SVG 변환. https://openclipart.org/detail/210622/spice-saffron , 다운로드 https://openclipart.org/download/210622/spice-saffron.svg . 원본 라이선스 https://github.com/tinyspeck/glitch-items/blob/master/README.md , 교차 확인 https://freesvg.org/spice-saffron . 대추야자·건포도: 사용자의 품목별 고퀄리티 제작 요청에 따라 기존 벡터 아이콘 체계에 맞춰 작성한 게임 전용 2D 원화. 외부 자산/검증된 3D 모델이라고 주장하지 않는다. 원본 SVG도 함께 보존한다.

| 파일 | 원본 경로/제작 | 원본 해시 | PNG SHA-256 |
|---|---|---|---|
| `goods/amber.png` | `delapouite/amber-mosquito.svg` | `a7029c419426de146169cc644fa5cc004ab29756` | `a877e6f1ce23507d0e0d3751772ee1be307d8c6216218e881d8b3ca01d00b6f1` |
| `goods/beer.png` | `lorc/beer-stein.svg` | `7f9c5145d4429cd95f1b0fa49cf3054dc3aca282` | `d8f7f47bb64e26fd664c933efc3f967d877791d47cd6e9bc7241b7ae51a76e20` |
| `goods/carpet.png` | `delapouite/red-carpet.svg` | `1a0002d612ee539a800d61721d78c87a77d36c71` | `9fe676f2d9113a747a5c9c25561a10dff96923ef42fdf28ba0a15ff6af38a568` |
| `goods/cheese.png` | `lorc/cheese-wedge.svg` | `a8e8286f2d10e84d21ad1fa5d3e9b53775343aef` | `aa5b130054b6df35b8988f17bd2c1bdf35839ba3334cd5a790387fe89866cd03` |
| `goods/cloth.png` | `delapouite/rolled-cloth.svg` | `94df554744be50f0526a42abc81cb2918a7ea484` | `50dad120c6ecd311ceb3ef1f3d3078c1430042d510b27a8125cfe17eace7e47b` |
| `goods/coal.png` | `delapouite/coal-pile.svg` | `11e232932f2cb87897261b784b14c2123c600c7b` | `ee6c1a4ad20a9c63e951c053b8ff6dfee4da058f2ac7951d9307c6799aed3828` |
| `goods/coffee.png` | `delapouite/coffee-beans.svg` | `a18f376c4fa9a9799713554d8428024dd286154f` | `3b08c23209e927bd62b634dcc1d12ece417ec5455eff5362b049be06abc69bab` |
| `goods/coral.png` | `delapouite/coral.svg` | `207d1beb5c1f8afe3d721c7244bc71368239d84e` | `afc9fc7bc86db735cc79dc2873298a9af2909e99513d9e22b58b904a43c2cb2b` |
| `goods/cotton.png` | `delapouite/cotton-flower.svg` | `07121b977b19fe082fecea01a61868928966da72` | `f04bca862f6c06b778a7e1a5300f1232db8d710b6df793c4e31d4c2fe60c6624` |
| `goods/dates.png` | `PROJECT_ORIGINAL_VECTOR` | `6c297716c3663d0a49e9ffa6b7df0ce6addd6d026f7623d8161b79503e2ef5f7` | `6286d804124223d8825ddc4fd48c6601708552723c6ca8b71949e92c06429948` |
| `goods/fish.png` | `delapouite/fish-bucket.svg` | `d2fcf238e1f2288ec32909bba3540ddf955ec615` | `a3ff8663a1b46a7e4aff32d7b136258efa71614cfe77d95dc19224b1130db97f` |
| `goods/fur.png` | `delapouite/fur-shirt.svg` | `aec7643b78bfc31edaec40f1bcd49b56fd6aeaa5` | `7fb6ea50c938702adba3bfc0ec40a887fc97459832efc3c724a36bfe517ca7ad` |
| `goods/glass.png` | `lorc/glass-shot.svg` | `78de84b784c103e516d197c5a8044667f21aebd7` | `adc79b19da843a4155f2eb255e4cb6d4d5481548ae52823883f5588ecd5350e7` |
| `goods/incense.png` | `lorc/incense.svg` | `93497f033ffbaa0dbf9446ddf5a13ff93cd969d2` | `bd73aa48af06b4a85430280235a520008a805148220dbae4913088057c7b6e29` |
| `goods/iron.png` | `lorc/metal-bar.svg` | `22b3353ea033ab36de2fd3c58eba41fa76cc374b` | `5ea2682b4b7cd2b8fb7f11f91ab15c01a084c869fca6a95a4897ef93f98d2d57` |
| `goods/ivory.png` | `delapouite/ivory-tusks.svg` | `c9aa008aba4ed2f876ab79c0a2baa145ff458d1b` | `60d53b3072c21a133da48934fab447a0ba9ea4cfc1a7c9ea7daafd4bb3b4906c` |
| `goods/leather.png` | `delapouite/animal-hide.svg` | `f790db5952f75300708d836e4ff6a13f83c390f1` | `07772533a568a5e445484ee9cac6843baf293b02d873b65b3249d665639d6c8c` |
| `goods/linen.png` | `delapouite/flax.svg` | `f3615d7db5b57ee7efb9c3787f7e3735d162649b` | `a369c463a02d46e604044eef661689d23d7a2cf8b15d8285e187513fe12936e5` |
| `goods/marble.png` | `lorc/stone-block.svg` | `08c13b99a24a505376e02c021c4debd80e1d46b1` | `97f84dec855fcea784dbd78f8f2fdeca426ad9bdb4316f587bd4d6b4e9bacd23` |
| `goods/olive_oil.png` | `delapouite/olive.svg` | `bbb4f901b1f5e66e835f72ec91e5460d24e705c7` | `6833560fa3a6868d519e554bdf1297586fd874813aa0ab5f78719cfbc83da1d3` |
| `goods/pearls.png` | `delapouite/oyster-pearl.svg` | `faa3c6dc3e3bb3a6fd0ffdcdc5d6ef47b82c22f9` | `76bf61be7471d4415124a19a2fdd4e0a51a9a879f457b9e020a6dd63eaea9cec` |
| `goods/pepper.png` | `skoll/pestle-mortar.svg` | `2760b1393d4190c2c38628a55edffa925472035e` | `adfc6519c11da73eb6db50134e2c58e3773e00b6969cda2c7a504ddb98afb299` |
| `goods/porcelain.png` | `delapouite/porcelain-vase.svg` | `51e82fce8a175b0fe2b6a091ddd2d266af0593a9` | `78290a23eec120ec8a541e47a2a717315d43c3594ee2f559e44773fc9a651ce6` |
| `goods/raisins.png` | `PROJECT_ORIGINAL_VECTOR` | `0c48a5790b606654cdc7f2f9cd5bb186f63ff9971d0050e0e3f6ca0cc52dd9f5` | `fb480707a0c56ab070c5312d32c0d6256da141af49ea552f5663271d9bd23faf` |
| `goods/saffron.png` | `Tiny Speck / Bart / Openclipart 210622` | `3a735a58e15484d241b0ffec01d31cb3006be3ae1526828f8eaee0f0f53c1d2b` | `dabdaa9a41aaba420a1c7c45ff3c28a3a0045c25475c1eb4edfb85d3e36863be` |
| `goods/salt.png` | `lorc/salt-shaker.svg` | `d569eea35621e0297ad4c3779006ac9cfdf6797d` | `6fe921dd185ebc451aaaca3bc79cb2d3383842f9d47b5bd7579a535743e2d9b8` |
| `goods/silk.png` | `delapouite/cloth-jar.svg` | `cca965ba289402607dbb2faba3e752646731192f` | `227ae7119914aa0fb1e760a073c82acf8ec5806054289ae438ceee567eaf098f` |
| `goods/spice.png` | `lorc/cool-spices.svg` | `1208fd1731e4284d34016346f93fc68be67d5d00` | `fce85ea596d50af77aa9640cb97167de69f10e02a6a1d73c717648d21192ddc5` |
| `goods/sugar.png` | `delapouite/powder-bag.svg` | `c487d31556c4c585fe46a4e2837cdc66333c5dde` | `fee9b472e1b67b6a6b8df8e6e47ba8e8fa0a21470d0b4d78dc6a653ae681d127` |
| `goods/tea.png` | `delapouite/teapot-leaves.svg` | `f1cbd06789f5ea8c606bb6b49497d9ab8c1c04ee` | `65542fb0d6de0c8023664c3f02ffd427d8986cecac622060c4d8d2478e9ac39b` |
| `goods/timber.png` | `delapouite/wood-pile.svg` | `fe7cbe03b6a76f81b8e6a8a5cd6b3005461a84ea` | `a23a87a464e76a3f4940a1d92c0133502434ccf8968884a56ae96a92e9c2eb68` |
| `goods/tin.png` | `delapouite/metal-plate.svg` | `9c7993fb176fe88b4b17c929c0238ea2cb20bc38` | `d899d264a0e1b98f6d4a565bc6e82244c8c93fef0c462ad4d23ae7459327b63d` |
| `goods/whale_oil.png` | `skoll/oil-drum.svg` | `50d181e257fb817f4a7b6b4fd2b124a6de8d02a0` | `63c5f04a327f7b2027dedb107d596be0788f36202ae27fdf87b069b8d1332cf5` |
| `goods/wool.png` | `delapouite/wool.svg` | `2d0d52cb6c7f95652cac363c2f22d99f8c63f33d` | `642d8c61c61ec8a14589076ff0860ccdd4eaceccb64e961d34f7dc9d9a9aa290` |




## 2026-11-06 추가 확보: 금속 적재·원광·보석 화물 12종

KayKit Resource Bits 1.0 / Kay Lousberg / CC0-1.0. 공식 출처 https://kaylousberg.itch.io/resource-bits , 원본 미러 https://github.com/GeorgeQLe/assets-kaykit-3d-props , 고정 리비전 `4376b8becf4218424edaba18c0e43a5989c189f6`. 원본 GLTF·BIN 24개와 공유 텍스처 1개 Git SHA 일치 확인. 원본 메시·재질·UV를 변경하지 않고 버퍼와 텍스처만 GLB에 내장했다. 기존 파일명과 중복하지 않는 12종이며 신규 상품·가격·보상 규칙을 만들지 않는다. 모델 원본 확보와 실제 Roblox 등록/개별 사용 권한/게임 배치는 별도 단계다.

| 파일 | 원본 GLTF Git SHA | 원본 BIN Git SHA | GLB SHA-256 |
|---|---|---|---|
| `cargo/copper-bars-stack-large.glb` | `5593072e47a8b07323849da48c8a373f4ffffb8f` | `1c4f881108b922dd320a40480a79954c28557529` | `967dc1e3f235cf2077ed6f0ed50f67c08ed26245ee66a0b2ca08f1b15c2ad1e2` |
| `cargo/gold-bars-stack-large.glb` | `6039f562582993c8146aaef12e88cda508d3dce1` | `298560bb67df92813ce743078880f67a03335d2b` | `6a17926f88e598f7b0bc5c4a5f317161e44f72fda45713fb5b3e2da52b1bda4e` |
| `cargo/iron-bars-stack-large.glb` | `dccb0c2c9f67f9b136f771d5f48ce00f3bcabbcf` | `74cfa733530face980a0bdd64dd5ab6f1536ff09` | `22be1deeb426c172f1596715e159efa913eb364458fabf01900d47f335dd1112` |
| `cargo/silver-bars-stack-large.glb` | `f1ccf2e6df716948fce2d9552981f3fb9262f843` | `d1c0cf7b19dd304c7c51cbf53be29703b953801e` | `978f0d5592b169f3092f386beb2c20ff0531805281b5800be76b963654d6cf6d` |
| `cargo/copper-nugget-large.glb` | `31ff9b6533a63286c19ef2be61c0195e6992e2cf` | `ea10a0160cdb63a11bd87bc45567dbae8340b115` | `e655a113d8ccd4a517fabbb590924621dbe4e01af8777fa6f0af50bb93d643c7` |
| `cargo/gold-nugget-large.glb` | `6e1810f368b7b46a6c8aa15d0cfe028cdc15fdaf` | `0d4196d37e33e0045aeeee2bdd48b0c69d3a7abf` | `583c0a1fefaeaf1a1002b450e426edf1c9e2e9d95bba2000b7a269482acd99d7` |
| `cargo/iron-nugget-large.glb` | `babbac0923225f23180381755e796bdcb86c144d` | `41e8d81ef1f7586bb62ab4c23ca1ab8262547de3` | `72f2a5fdaa757e638688a2334a3c4fd00eb9415f43d42b66e0d9696aee26a8ca` |
| `cargo/silver-nugget-large.glb` | `99c41f6301962dcebe5bd147c4faeeed15e30b8e` | `7da38c5ce114a033e713d404540adcecb77c7720` | `77e5686bcd6b3f01e7a959a0ffac035f53da961b49ccfa67343f51e4f4d4f6b8` |
| `cargo/gems-chest.glb` | `ba43724f7a03d16f206df22569328925f6aa007a` | `6bc450de0a37ad54751e1c754852f9541aab1eba` | `eccf6cdb798db5cfbd002ac2d4654bfdf6743043292bfe244c1138880d08a55b` |
| `cargo/gems-chest-empty.glb` | `6bb4e1c08ae82a62e15812bd216729fd59081101` | `f3499738d3326283c5ff56275058424172f7ef3f` | `5bea5fba04eb59b86f0b9b3033695457f494fab7aced9bd387a3e9637b68d714` |
| `cargo/gems-pile-large.glb` | `bf6a4e60ef5a2b7c75a72399b57764f821b66133` | `d6b4f5a75b747c96d02cb3c8e5695e0c944de8da` | `81cdf4e5eb014cfc2a29ce1f6aacb1c8644dab3935bd37307dc32c25a8e40fbb` |
| `cargo/gems-pile-small.glb` | `962e19e08fc77bc151ad9ce2bb637544fd51c122` | `59981a82ec4c20de3fb1eef76f4c291167fb763d` | `5c17b5815d452f184e4bea1708ee92d28ac0f3343285e5d4f3b4af09a9f33c56` |


## 2026-11-06 항해·연구·조선 도구 16종 추가 확보

KayKit RPG Tools Bits 1.0 / Kay Lousberg / CC0-1.0. 공식 출처 https://kaylousberg.itch.io/rpg-tools-bits . 원본 미러 https://github.com/GeorgeQLe/assets-kaykit-3d-props , 고정 리비전 `4376b8becf4218424edaba18c0e43a5989c189f6`, 원본 하위 경로 `assets/kaykit/rpg-tools-bits-1.0/Assets/gltf/`. 원본 36개 파일의 Git Blob SHA를 확인하고 메시·재질·UV를 보존하며 버퍼·텍스처만 GLB에 내장했다. 기존 relics 파일명과 중복 없음. 로블록스 계정 제재 응답이 확인된 상태이므로 원본 확보/저장과 실제 등록/사용 권한/배치를 구분한다. 신규 게임 규칙·제작법·보상은 추가하지 않는다.

| 파일 | 원본 GLTF Git SHA | 원본 BIN Git SHA | GLB SHA-256 |
|---|---|---|---|
| `relics/map.glb` | `6ef4311fe7ce7c23a689563bd272eec9ce392bb5` | `3f164177802e95a20f68021d4980ad3b1c6e3a96` | `c4e14e14d1c4bf7227131c0f4e4fdcbb01e687afc7b1d2f5456e09bdced8d0d6` |
| `relics/map-rolled.glb` | `a7da7ab4728b72bf97cc0194bc4e503b9992eb6b` | `3615db6661fcb150b59b610023e3303f9cb7ea4e` | `210f21ccd6a0d7a2fd3f1410c9578980a234150ee4d73fada0ce06a0bcf85b21` |
| `relics/compass-base.glb` | `aae3a305e2b3f0bdf3539f0a4e75f3d4694625f9` | `943885bdb15b05e5b235de82a1e2effcb68c505a` | `6218562607b1cade58538a814a135a88cad54ddf6d19bcfb6613c19d6fe68a86` |
| `relics/drafting-compass.glb` | `f2c83f14f8f3b980d8700df315d74ac3366a1678` | `e35d18d7f989d2204b598f3f71315224f188f4e0` | `8173fe34b8cdc3383ccb6212d2b45bdc5662bc2cfb234055f9a767d531fee808` |
| `relics/journal-open.glb` | `2bc8935f2a0d9f881953da6886fdf36e13c3522c` | `7ce61a8e245dc8abfa68d260eba1834c389cc806` | `a9e77e569b15f9fd6d3cb04d414229ca1e19bff1463253a082855d74249fd17e` |
| `relics/journal-closed.glb` | `204088668f200d1d1fd2d61225f506cc6ac5108c` | `a202d8dfeae53164733cf68d007b07e9b6d09f22` | `effe7f517a9dfd4b211f397c56f390b396598383f9afa57b43acaaaf3b71fc32` |
| `relics/magnifying-glass.glb` | `4bd7b4fd16a81ae61d851c842de8ffd777ad4e82` | `211dd02eb430aed6e3533b01df4bac5508eb49b8` | `419bc8f0516824a0b88e39a76b2f0a3bd074d72821aaad4b1106a29c1b28e3db` |
| `relics/blueprint.glb` | `c2ed249e80986d0f5f6155743e07a3c6d0f88775` | `073a2b2ea3c86a2e61fa96b23bcca349892369f0` | `d77d708c09a6f197124314748c6bea2258dba4571f77953bd61dfce22f13c883` |
| `relics/blueprint-stacked.glb` | `e57368d5c8f7eb408c7b0614d9fc54f8f0c30c5d` | `3befa299f859e25da854070555cbf28387211a96` | `369a4c55bc64040b97ee46a5c5635cb8b63e0d0cf5b7920f4def3d990ccf2885` |
| `relics/rope-bundle-a.glb` | `12c877e44925c001dcb7ff1757e828d8241d1411` | `13f6886a262190f1316fe4e13ef15294265cebd4` | `02c2890f3d6a375c6131a25f8544167c24d44373a991b97c6265df54684537e2` |
| `relics/rope-bundle-b.glb` | `2faa81270dafd75944a7d9e9f8b37994f5122b91` | `036a1a9ba0777e5c8c6237eeb1b4d3695db729d4` | `15fabc2a88d95c02a630caddbb48f46b1ad3d01cdad5ef214b282a4c7e469590` |
| `relics/lantern.glb` | `b5122dfc77f9486acc7c22639c99446c4959ebb0` | `04a3ae5eb418d604bd26fd77506d4da39703fe0b` | `42f22ecd2597d795ed96815d5f84b45211f5940a33113af9cc9a59a7e5b3f34c` |
| `relics/hammer.glb` | `49479694d07d925e2a0dcf44395cce54aa7b348e` | `0f78ead27f6f5284883d5b105c377ed9122ee810` | `eaf072acd7daf1047a5dfda8771bd434524bc20c1c1d9a05ce3abaad7f2be460` |
| `relics/handplane.glb` | `e4c2886a04b3ae65e7ee43772ca8feab8c7d09d3` | `ef59ac447cf16d7067e0b32276e6795eb2a8ebd2` | `04b0d1fe8099f1fec099062f75ca276b058eadd2affb3d8e8d692b0190d88b67` |
| `relics/saw.glb` | `446a6a3c90ac15456f7ad2b181497518ce03a9d6` | `62bad658e864338a137cf7f0f8e79e8c037e237f` | `bb254d14e7850ada07173edb8b655285770307db343ada6a3c4455aa8af7eed0` |
| `relics/chisel.glb` | `e8647d7fea0e6c4f3778a621737ef0cb3d59da9a` | `3b4cd13ae353553e6a562f9fb9678f74a9aa4ea1` | `4bd9ede379cfc8642a6d68c8a03ba68ccf33cd22a507d13c48720c6374f72773` |

### 기존 지형 파일의 확인된 규격 위반 수정

원본 지형 35개에서 `scene.nodes`의 최상위 노드가 사용되지 않는 `tmpParent.children`에도 등록된 구조를 확인했다. glTF 2.0은 최상위 노드가 어느 노드의 자식으로도 연결되지 않도록 요구한다: https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html . 기존 업로드 정규화 책임 코드에서 장면 밖 부모의 해당 연결만 분리하고 빈 확장 배열을 제거한다. 실제 정규화 코드로 35개를 대조하여 원본 버퍼(정점·UV 포함), 노드 좌표, 삼각형 인덱스 값의 보존과 루트 구조 수정 확인. 이 결과는 Roblox 가져오기/실행 성공을 뜻하지 않는다. 계정 제재 응답 시 남은 업로드·권한 쓰기를 즉시 중단해 반복 실패 요청을 막는다.

## 2026-11-08 NPC 대화 실사 초상화

- `assets/portraits/merchant.jpg`: 교역소 상인용 게임 전용 신규 생성 초상화(원본 이미지에서 대화 UI에 맞춰 잘라 JPEG로 최적화).
- 권리: 프로젝트 전용 직접 생성 이미지 `PROJECT_ORIGINAL_ART`; 외부 저작물이나 타인의 사진을 사용하지 않음.
- 시각 확인: 피·고어·규제 상품 연출 없음. 게임 자산 등록 전에 해당 이미지 재확인.
- 적용: `Portraits/merchant` 실등록 ID가 `AssetIds.luau`에 생성되면 교역소·상인 이야기 대화·시설 아이콘에 사용. ID 미등록 시 기존 3D 인물 초상을 유지.

## 2026-11-08 시설 및 주인공 초상화 시트

- `assets/portraits/characters.jpg`: 게임 전용으로 제작한 여섯 인물 초상 원화를 이미지 레이아웃만 재배치한 시트(3열×2행; 각 칸 256×336).
- 좌상부터: 교역소 상인(성인 여성), 항만 관리관(장년 남성), 조선 장인(청년 여성), 주점 주인(중년 남성), 서재 학자(청년 남성), 항해가(청년 남성).
- 출처: 게임 제작 대화에서 생성된 초상화. 외부 사진·상업용 자산 재사용 없음. 권리: PROJECT_ORIGINAL_ART.
- 기등록 상인 사진 `merchant.jpg`은 신규 시트 등록 이전의 폴백으로 유지한다.
- 문화권·성별이 맞지 않는 국가 주인공은 전용 시트가 준비될 때까지 기존 국가별 3D 초상을 유지한다.

## 2026-11-08 국가별 주인공 9명 초상화

- `assets/portraits/heroes.jpg`: 3열×3행, 각 칸 256×336의 고유 인물 초상. 선택 화면·항해 프롤로그·에필로그·선장실에 같은 얼굴을 연결한다.
- 1행: 엘리너 렌(기존 조선 장인 초상 원화), 얀 데 흐로트(기존 서재 학자 원화), 마리온 델라크루아(기존 상인 원화).
- 2행: 레일라 하미디(역사 오스만 여성 회화), 아민 살림(잔지바르 스와힐리 남성 역사 사진), 라마 나이르(케랄라 나이르 남성 역사 사진).
- 3행: 사쿠라이 하루카(일본 여성 역사 사진), 디에고 모랄레스(기존 항해가 원화), 이네스 카브랄(기존 상인 초상 원화).
- 원화 출처: 기존 `characters.jpg`, `merchant.jpg` (`PROJECT_ORIGINAL_ART`).
- 역사 자료 출처 및 권리 (`PUBLIC_DOMAIN`, Wikimedia Commons 파일 설명과 저작권 종료 확인):
  - 레일라 대역 이미지: Théodore Ralli, `Young Ottoman Woman` (1879, 작가 1909년 사망), https://commons.wikimedia.org/wiki/File:Young_Ottoman_Woman.jpg
  - 아민 대역 이미지: `A Swahili of Zanzibar` (1920), https://commons.wikimedia.org/wiki/File:A_Swahili_of_Zanzibar.png
  - 라마 대역 이미지: Teodoro Viero, `A man of Malabar` (1785, 작가 1819년 사망, 역사 인물 삽화), https://commons.wikimedia.org/wiki/File:A_man_of_Malabar.jpg
  - 하루카 대역 이미지: Felice Beato, `Felice Beato Courtisane` (1860년대, 작가 1909년 사망), https://commons.wikimedia.org/wiki/File:Felice_Beato_Courtisane.jpg
- 역사 이미지의 실제 인물이 주인공을 연기하거나 해당 국적·시대의 정확한 인물이라는 뜻은 아니다. NPC용 허구 배역 이미지이며, 독립적으로 식별되는 실제 초상임을 밝힌다.
- 외부 자산은 기존 오너 자산 등록 워크플로의 입력을 생성할 때 원본 출처에서 읽고 `heroes.jpg`로 합성하며, 새로운 업로드/게시 파이프라인을 만들지 않는다.


## 2026-11-08 신규 게임 전용 인물 초상화

- `assets/portraits/heroes_new.jpg`: 3열×3행, 총 9개 원화 프레임. 최종 크기 768×1008, 프레임당 256×336. SHA-256: `7d89664973cdc5b7da730d7737d8f4f71b247dbef9c6b8f8029a5ea7932bf4c8`.
- `assets/portraits/npcs_new.jpg`: 3열×2행, 총 6개 원화 프레임. 최종 크기 768×672, 프레임당 256×336. SHA-256: `d366349a8e26592cedce32d76aa0c375f96f61309694ef83fa5e394b278e1e95`.
- 원본: 프로젝트 제작 대화에서 직접 생성한 게임 전용 항해시대 인물 원화. 상업 화보·타인 사진을 전사하지 않은 `PROJECT_ORIGINAL_ART`. 인물의 나이·직업·생활 흔적을 강조하며 1600~1700년대 증기 대체역사와의 일관성을 우선한다.
- 안전 확인: 인물 얼굴·복식 중심 초상 시트이며 피·고어·규제 상품 묘사 없음. 기존 등록 도구의 콘텐츠 차단 정책은 그대로 적용한다.
- 적용: `Portraits/npcs_new` 자산 등록 후 시설·NPC 대화창의 기존 6역할 이미지를 대체한다. `Portraits/heroes_new`는 외형·역할이 맞는 일부 국가 주인공에 한정하며, 맞지 않는 국가는 기존 `heroes` 자산을 유지한다. 신규 ID/게임별 사용 권한/실제 게시 여부는 각기 확인 전까지 미검증이다.

## 2026-11-11 교역품 CC0 원본: 쌀·인디고

원본 제작: OpenFarm 기여자, Open Crop Icons. 전체 이미지 원본은 CC0-1.0으로 공개되며 상업 이용·수정·게임 업로드 가능. 사용 전 시각 검수에서 일반 식물 그림(쌀 이삭·인디고 식물) 외 피·술·담배·실존 인물 없음 확인. 원본 64px PNG. 두 이미지는 각 상품의 재배 식물을 나타내며 곡물 낱알 또는 염료 가공품의 실사 이미지는 아니다.

| 원본 저장 위치 | 원본 파일 | 제작자·라이선스 | 원본 URL | PNG SHA-256 |
|---|---|---|---|---|
| `assets/goods/rice.png` | `rice-64px.png` | OpenFarm 기여자 · CC0-1.0 | https://github.com/openfarmcc/open-crop-icons/blob/5c17291ded7409b4a6a25d2d060667b0a1e3e32f/icons/rice/rice-64px.png | `30f7d91cbe2be2c7fefffdd9c6b35e9a447a704c0054800a1a2ea27b786f642f` |
| `assets/goods/indigo.png` | `indigo-64px.png` | OpenFarm 기여자 · CC0-1.0 | https://github.com/openfarmcc/open-crop-icons/blob/5c17291ded7409b4a6a25d2d060667b0a1e3e32f/icons/indigo/indigo-64px.png | `fba95d8b105a648168ebcd570b7471ebb1367feebcf98513e121582e5d9180c4` |

전용 이미지는 기존 `Goods/<상품 ID>` 조회 경로를 사용한다. Roblox 업로드 자산 ID와 체험 사용 권한 검증 전에는 게임 내 표시를 PASS로 판정하지 않는다.

## 2026-11-11 CC0 항구 배경 7종

제작자: Kenney. 오리지널 배경 GLB 7종. 공식 Kenney 페이지에서 CC0 확인. 원본 그대로 보존, 캐릭터·피·술·담배·로고 없음(원본 썸네일 시각 확인). 상업 이용·수정 허용.

| 저장 경로 | 쓰임 | 원본·라이선스 | 원본 Git SHA |
|---|---|---|---|
| `assets/naval/rocks-sand-a.glb` | 열대 모래 암석 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/pirate-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/rocks-sand-a.glb) | `adcc106a71647d1df305966bf69322a594b95a32` |
| `assets/naval/rocks-sand-b.glb` | 열대 모래 암석 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/pirate-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/rocks-sand-b.glb) | `cbd3a76fa4c7f098aacfded108967f8cc388587c` |
| `assets/naval/rocks-sand-c.glb` | 열대 모래 암석 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/pirate-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/rocks-sand-c.glb) | `6b5c22ebf6409d305d33210f72f5256f2534a92f` |
| `assets/naval/rocks-a.glb` | 북부 암초 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/pirate-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/rocks-a.glb) | `91923f9062623a257426cfaf0da98bf1592facc2` |
| `assets/naval/rocks-b.glb` | 북부 암초 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/pirate-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/rocks-b.glb) | `08868717d77aa6edffaa245b209e269640cbad4b` |
| `assets/naval/patch-sand-foliage.glb` | 열대 해안 수풀 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/pirate-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/patch-sand-foliage.glb) | `8e59ffa6dee87552b616fe1d45c7719c7f850759` |
| `assets/castle/ground-hills.glb` | 북부 배경 언덕 | Kenney CC0-1.0 [공식](https://kenney.nl/assets/castle-kit) · [원본 GLB](https://github.com/Hidencod/tge-assets/blob/main/packs/castle-kit/ground-hills.glb) | `9f068afc5065911194d866a1e0a5251c75a4e951` |

기존 `PortScene`/`AssetIds`/Open Cloud 업로더만 이용. ID가 등록되기 전엔 새 배경 표시를 보류한다. 실제 로블록스 Studio 수입, 런타임, 모바일, 배포는 별도 확인이 필요하다.

## 2026-11-11 건축 랜드마크 CC0 원본 6종

실제 제작자의 원본 CC0 모델만 확보했다. 파일은 기존 `town/`·`castle/` 폴더에 저장해 기존 Roblox 자산 등록 체계를 그대로 사용한다. AI 생성물이나 도형을 조립한 새 모델은 추가하지 않았다. 3D 모델 원본은 저작자 표시 의무 없이 상업 이용·수정이 가능한 CC0-1.0이다.

| 파일 (assets/ 기준) | 제작자 · 건축물 | 공식 CC0 모델 | 검증된 원본 Git blob SHA |
|---|---|---|---|
| `town/church.glb` | CreativeTrio · 유럽풍 교회 | https://poly.pizza/m/GHzPfvoyzX | `f976bc45c59fc42d9362e76f35b30efadc031cd1` |
| `town/bell-tower.glb` | Quaternius · 종탑 | https://poly.pizza/m/ux44tbeQvj | `cb21c1134c157428b6e6289db3d1af6e623cdaf9` |
| `town/windmill.glb` | Quaternius · 풍차 | https://poly.pizza/m/52yaPyaAAG | `58f1d27c27e4405dab0dd9c486b8eeb622cf502a` |
| `town/temple-stone.glb` | Quaternius · 탑형 신전 A | https://poly.pizza/m/CE2Mn7lh6A | `215b0a373be72c4980f39b9253bd5ebfabb30a0a` |
| `town/temple-tower.glb` | Quaternius · 탑형 신전 B | https://poly.pizza/m/v36uJiErXS | `0185f370fc7de6b83b6496aff595e0d09acd5a22` |
| `castle/fortress.glb` | Quaternius · 성채 | https://poly.pizza/m/3r6gq3ow6O | `490d2f06408a82972e03db92ff6203562e63600a` |

바이너리 보관 원본: https://github.com/ivy00johns/petri-dish-of-madness/tree/main/web/public/models/poly (교회·종탑·풍차), https://github.com/cgsdev0/buccaneers-beak/tree/main/Fantasy%20Pack (신전·성채). 두 번째 원본 폴더의 Temple 모델 파일명에는 Poly Pizza의 모델 식별자가 들어 있으므로 해당 공식 CC0 페이지와 직접 일치한다. 저장소에 생성된 Git blob SHA가 원본과 6/6 일치함을 확인했다.

**표현 범위:** 신전 A/B는 실제 불교 탑·힌두 사원이라고 주장하지 않으며, 교회는 대성당을 대신하는 CC0 저폴리 모델이다. 특정 모스크·대성당·불교 탑·힌두 사원 원본은 저작·제작 방식/원본 전송을 검증할 때까지 미확보로 둔다. GitHub 보관은 Roblox 모델 등록·스튜디오 런타임·모바일 표시·체험 게시 성공을 의미하지 않는다.

## 대항해시대 시대복 초상화 99명

- 게임 전용 생성 판화풍 초상화. 외부 사진이나 스캔을 사용하지 않은 창작 원화 `PROJECT_ORIGINAL_ART`. 실존 학자 초상은 회화적 재구성이다.
- 각 칸은 256×336. 위에서 아래로 행을 읽고 각 행은 왼쪽에서 오른쪽으로 읽는다. 주인공·동료·시설은 3열×3행이고 나머지는 4열×3행이다. 등록 해시는 `APPROVED_IMAGES.json`에 기록한다.
- 기존 주인공·동료·시설은 해당 이미지가 등록되면 새 그림을 사용한다. 궁정·군인·지역 교역상·항구 직업·학자 시트는 추가 배역 원화다.
- `portraits/heroes_period.jpg` · 엘리너 렌, 얀 데 흐로트, 마리온 델라크루아 / 레일라 하미디, 아민 살림, 라마 나이르 / 사쿠라이 하루카, 디에고 모랄레스, 이네스 카브랄
- `portraits/crew_facilities.jpg` · 항해사 마르코, 포수 아나, 회계사 얀 / 의사 엘레나, 교역소 상인, 항만청 서기 / 조선 장인, 주점 주인, 서재 학자
- `portraits/crew_nations.jpg` · 조수 윌, 장부원 피터, 시종 로랑 / 도선사 페드루, 대상 상인 카심, 선원 주마 / 후추 농부 쿠티, 사무라이 겐지, 광부 출신 마테오
- `portraits/scholars_a.jpg` · 데카르트, 하위헌스, 보일, 뉴턴 / 레이우엔훅, 파팽, 세이버리, 뉴커먼 / 메리안, 핼리, 라이프니츠, 슬론
- `portraits/court.jpg` · 왕, 왕비, 궁정 집사, 궁정 관리인 / 스웨덴 왕실 서기관, 오스만 궁정 관리, 에도 성 관리, 포르투갈 왕실 전령 / 누에바에스파냐 총독, 프랑스 궁정 회계사, 왕립 사서, 궁정 조리사
- `portraits/soldiers.jpg` · 네덜란드 항만 경비병, 스코틀랜드 보병 노병, 오스만 수비대 하사, 해안 감시대 장교 / 에도 보병, 베네치아 성채 경비병, 포르투갈 해병, 스와힐리 항구 경비병 / 몰타 기사, 프랑스 군사 공병, 스페인 망루 감시병, 발트 성문지기
- `portraits/workers.jpg` · 오슬로 대장장이, 바르셀로나 조선공, 리스본 돛 제작자, 베르겐 생선 장수 / 라로셸 염전 일꾼, 카탈루냐 밧줄 제작자, 콘월 부두 짐꾼, 코르시카 양치기 / 튀니스 발굴 일꾼, 팔레르모 수도사, 트리에스테 세관 서기, 코르푸 사제
- `portraits/market_varied.jpg` · 리스본 감귤 상인, 베네치아 책 상인, 네덜란드 직물상, 오스만 향신료 상인 / 이집트 면화 중개상, 알제 항구 길잡이, 라구사 상인, 리가 목재상 / 말라바르 후추 농부, 서아프리카 소금 상인, 일본 직물상, 누에바에스파냐 약제사
- `portraits/port_varied.jpg` · 포르투갈 항만 책임자, 아일랜드 부두 짐꾼, 발트 여관 주인, 노르웨이 어부 / 안달루시아 조선공, 스웨덴 대장장이, 런던 세관 서기, 베네치아 지도 판각공 / 코르시카 등대지기, 그리스 돛 수선공, 튀니스 선박 통역사, 프랑스 왕실 집사

## 탐험 도감용 갈색 잉크 스케치 24종

- `cardart/heritage_sketch.jpg`: 기자 피라미드, 만리장성, 마추픽추, 스톤헨지 / 페트라, 앙코르와트, 치첸이트사, 라파누이 모아이 / 자이언츠 코즈웨이, 성산일출봉, 카파도키아, 그랜드캐니언.
- `cardart/relic_sketch.jpg`: 로제타석, 그리스 흑회식 암포라, 청동 솥 정, 로마 모자이크 / 그리스 신화 스핑크스 청동상, 엑스칼리버, 걀라르호른, 야마타노오로치 / 암모나이트, 삼엽충, 시조새, 어룡 화석.
- 각 시트 1024×768. 칸당 256×256, 4열×3행. 각 목록의 슬래시는 행 구분, 각 행은 왼쪽부터 읽는다.
- 게임용 직접 생성 스케치 `PROJECT_ORIGINAL_ART`. 기관 사진을 복제하지 않았으며, 유물 표면의 글자나 화석 자세는 도감 삽화용 재구성이다. 신화 속 소재는 전승 삽화로 쓴다.
- 소재 참고: [유네스코 세계유산 목록](https://whc.unesco.org/en/list/), [메트로폴리탄 미술관 그리스 청동 스핑크스](https://www.metmuseum.org/art/collection/search/329999), [스미스소니언 암모나이트](https://www.si.edu/object/ammonite%3Anmnheducation_14537758).

## 실존 학자 200명 초상화

- 1600~1800년 활동기와 겹치는 학자를 모은 갈색 잉크 판화풍 초상화. 출생·사망 연도가 범위 밖인 인물도 해당 기간에 활동했다면 포함했다.
- 인물과 생몰 연도 참고: [세인트앤드루스대 수학사 인명 목록](https://mathshistory.st-andrews.ac.uk/Biographies/chronological/), [트리니티 칼리지 더블린 17~18세기 수학자 전기](https://www.maths.tcd.ie/pub/HistMath/People/RBallHist.html), [루벤대 계몽주의 철학 자료](https://hiw.kuleuven.be/nl/nieuws-agenda/nieuwsbrief/bijlagen/filosofische-wandeling-in-leuven/%40%40download/file/Philosophy%2520in%2520Leuven-DEF.pdf), 게임의 기존 학자 전기.
- 그림은 게임용 직접 생성 원화 `PROJECT_ORIGINAL_ART`. 기록이 알려진 인물은 알려진 외형을 참고하도록 제작했고, 나머지 얼굴과 복식은 당시 모습의 회화적 재구성이다. 그림마다 실제 생전 초상과의 일치 여부는 확인되지 않았다.
- 각 시트 960×1008, 5열×4행. 각 칸 192×252. 왼쪽에서 오른쪽으로 읽고, 슬래시는 다음 행을 뜻한다. 기존 학자의 등장 조건과 도감·대화 데이터는 별도다.

- `portraits/academics_01.jpg` · John Locke (1632–1704), Baruch Spinoza (1632–1677), David Hume (1711–1776), Immanuel Kant (1724–1804), Mary Wollstonecraft (1759–1797) / Anna Maria van Schurman (1607–1678), Giambattista Vico (1668–1744), Jean-Jacques Rousseau (1712–1778), Denis Diderot (1713–1784), Johann Gottfried Herder (1744–1803) / Maria Sibylla Merian (1647–1717), Carl Linnaeus (1707–1778), Hans Sloane (1660–1753), Francesco Redi (1626–1697), Marcello Malpighi (1628–1694) / Wang Zhenyi (1768–1797), Anders Celsius (1701–1744), Émilie du Châtelet (1706–1749), Caroline Herschel (1750–1848), Maria Gaetana Agnesi (1718–1799)
- `portraits/academics_02.jpg` · René Descartes (1596–1650), Pierre de Fermat (1601–1665), Blaise Pascal (1623–1662), Christiaan Huygens (1629–1695), Robert Boyle (1627–1691) / Isaac Newton (1643–1727), Edmond Halley (1656–1742), Robert Hooke (1635–1703), Leonhard Euler (1707–1783), Daniel Bernoulli (1700–1782) / Joseph-Louis Lagrange (1736–1813), Pierre-Simon Laplace (1749–1827), Gabriel Cramer (1704–1752), Benjamin Franklin (1706–1790), Thomas Bayes (1702–1761) / Georges Buffon (1707–1788), Mei Wending (1633–1721), Takebe Katahiro (1664–1739), Laura Bassi (1711–1778), Nicole-Reine Lepaute (1723–1788)
- `portraits/academics_03.jpg` · Gottfried Wilhelm Leibniz (1646–1716), Antonie van Leeuwenhoek (1632–1723), Denis Papin (1647–1713), Seki Takakazu (1642–1708), Joseph Priestley (1733–1804) / Antoine Lavoisier (1743–1794), Maria Margarethe Kirch (1670–1720), Ole Rømer (1644–1710), Johann Faulhaber (1580–1635), Pierre Hérigone (1580–1643) / Claude Gaspar Bachet (1581–1638), Jean-Baptiste Morin (1583–1656), Orazio Grassi (1583–1654), Pierre Vernier (1584–1638), Peter Turner (1586–1652) / Joachim Jungius (1587–1657), Étienne Pascal (1588–1651), Thomas Hobbes (1588–1679), Jean Beaugrand (1590–1640), Pierre Gassendi (1592–1655)
- `portraits/academics_04.jpg` · Pierre Petit (1594–1677), Albert Girard (1595–1632), Henry Gellibrand (1597–1637), Bonaventura Cavalieri (1598–1647), Giovanni Battista Riccioli (1598–1671) / Adriaan Vlacq (1600–1667), Richard Delamain (1600–1644), Gilles Roberval (1602–1675), Jacques de Billy (1602–1679), Frénicle de Bessy (1604–1674) / Juan Caramuel (1606–1682), Maria Cunitz (1607–1664), Giovanni Alfonso Borelli (1608–1679), Jacques Le Tenneur (1610–1660), Jan Stampioen (1610–1653) / John Pell (1611–1685), Antoine Arnauld (1612–1694), Henry More (1614–1687), Frans van Schooten (1615–1660), John Wallis (1616–1703)
- `portraits/academics_05.jpg` · Claude Mylon (1618–1660), Francesco Grimaldi (1618–1663), Michelangelo Ricci (1619–1682), Nicolaus Mercator (1620–1687), William Brouncker (1620–1684) / Adrien Auzout (1622–1691), René de Sluze (1622–1685), Vincenzo Viviani (1622–1703), Stephano degli Angeli (1623–1697), John Collins (1624–1683) / Erasmus Bartholin (1625–1698), Jan de Witt (1625–1672), Pietro Mengoli (1626–1686), Jonas Moore (1627–1679), Isaac Barrow (1630–1677) / Edward Cocker (1631–1676), Henry Coley (1633–1704), Hendrik van Heuraet (1634–1660), William Neile (1637–1670), Nicolas Malebranche (1638–1715)
- `portraits/academics_06.jpg` · Bernard Lamy (1640–1715), Jacques Ozanam (1640–1718), William Sanders (1640–1705), Choi Seok-jeong (1646–1715), Siguenza y Gongora (1645–1700) / Kamalakara (1616–1700), John Flamsteed (1646–1719), Giovanni Ceva (1647–1734), Tommaso Ceva (1648–1737), Jean Le Fèvre (1652–1706) / Michel Rolle (1652–1719), Pierre Varignon (1654–1722), Charles René Reyneau (1656–1728), William Molyneux (1656–1698), David Gregory (1659–1708) / Thomas Fantet de Lagny (1660–1734), Guillaume de l'Hôpital (1661–1704), Louis Carré (1663–1711), Giovanni Saccheri (1667–1733), Johann Bernoulli (1667–1748)
- `portraits/academics_07.jpg` · William Whiston (1667–1752), Leonty Filippovich Magnitsky (1669–1739), Giovanni Domenico Cassini (1625–1712), John Keill (1671–1721), Samuel Clarke (1675–1729) / Jacopo Riccati (1676–1754), Jacques Cassini (1677–1756), Joseph Privat de Molières (1677–1742), Jakob Hermann (1678–1733), Pierre Rémond de Montmort (1678–1719) / John Machin (1680–1751), Mei Juecheng (1681–1763), Giulio Fagnano (1682–1766), Nicholas Saunderson (1682–1739), Giovanni Poleni (1683–1761) / Brook Taylor (1685–1731), Nicolaus (I) Bernoulli (1687–1759), Louis Castel (1688–1757), Roger Paman (1688–1748), Samuel Molyneux (1689–1728)
- `portraits/academics_08.jpg` · James Stirling (1692–1770), Johann Penther (1693–1749), Nicolaus (II) Bernoulli (1695–1726), Colin Maclaurin (1698–1746), Pierre-Louis Moreau de Maupertuis (1698–1759) / Charles-Étienne Camus (1699–1768), Nathaniel Bliss (1700–1764), Charles-Marie de La Condamine (1701–1774), William Emerson (1701–1782), Augustin Hallerstein (1703–1774) / Alexis Fontaine (1704–1771), Johann Castillon (1704–1791), Benjamin Robins (1706–1751), Giordano Riccati (1709–1790), Thomas Fuller (1710–1790) / Thomas Simpson (1710–1761), Ruggero Giuseppe Boscovich (1711–1787), Alexis Clairaut (1713–1765), Jorge Juan (1713–1773), Alexander Wilson (1714–1786)
- `portraits/academics_09.jpg` · Giovanni Fagnano (1715–1797), Jean d'Alembert (1717–1783), István Hatvani (1718–1786), Abraham Kästner (1719–1800), John Landen (1719–1790) / Richard Price (1723–1791), Franz Aepinus (1724–1802), Étienne Montucla (1725–1799), James Hutton (1726–1797), Paolo Frisi (1728–1784) / Charles Bossut (1730–1814), Étienne Bézout (1730–1783), Francis Maseres (1731–1824), David Rittenhouse (1732–1796), Jérôme Lalande (1732–1807) / Naonobu Ajima (1732–1798), Wenceslaus Johann Gustav Karsten (1732–1787), Jean-Charles de Borda (1733–1799), Monteiro da Rocha (1734–1819), Antonio Mario Lorgna (1735–1796)
- `portraits/academics_10.jpg` · Jesse Ramsden (1735–1800), Edward Waring (1736–1798), Johannes Tetens (1736–1807), Charles Hutton (1737–1823), William Herschel (1738–1822) / Anders Lexell (1740–1784), Carl Friedrich Hindenburg (1741–1808), John Wilson (1741–1793), Anastácio da Cunha (1744–1787), Pierre Méchain (1744–1804) / Adrien Quentin Buée (1745–1825), George Atwood (1745–1807), Giuseppe Piazzi (1746–1826), William Trail (1746–1831), Charles Tinseau (1748–1822) / John Playfair (1748–1819), Jean-Baptiste-Joseph Delambre (1749–1822), Samuel Vince (1749–1821), Lorenzo Mascheroni (1750–1800), William Morgan (1750–1833)

## 발견 이벤트 건축물 원화 4장

- `cardart/event_giza.jpg` · [기자 피라미드](https://whc.unesco.org/en/list/86/).
- `cardart/event_great_wall.jpg` · [만리장성](https://whc.unesco.org/en/list/438/).
- `cardart/event_machu_picchu.jpg` · [마추픽추](https://whc.unesco.org/en/list/274/).
- `cardart/event_stonehenge.jpg` · [스톤헨지](https://whc.unesco.org/en/list/373/).
- 모두 1672×941, 가로형 발견 이벤트용 단독 구도. 잉크 선과 옅은 수채 채색을 담은 게임 전용 생성 원화 `PROJECT_ORIGINAL_ART`. 배경 지형과 조명은 회화적 재구성이다.

## 2026-11-11 세계 유적·신비 지형 CC0 원본 30종

원본 제작사 Polygonal Mind(2018~2023)가 CC0로 공개한 3D 모델을 기존 폴더에 확보했다. ToxSam의 원본 FBX→GLB 변환 공개본을 **바이너리 무수정 그대로** 사용한다. 제작자 직접 공개·라이선스: https://github.com/ToxSam/cc0-models-Polygonal-Mind 및 https://github.com/PolygonalMind/initiative-opensource-release (CC0-1.0, 상업적 이용·수정·재배포 가능). AI가 생성하거나 스크립트로 새 기하구조를 조립한 자산은 추가하지 않았다.

| 저장 파일 (assets/ 기준) | 용도 | 제작자 원본 GLB | 원본·저장 Git SHA |
|---|---|---|---|
| `terrain/egypt-obelisk.glb` | 이집트 오벨리스크 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/Obelisk_Art.glb) | `cc6084f93d8d09688521447329e5b28fbf9a4f80` |
| `terrain/egypt-temple-arch-a.glb` | 이집트 신전 아치 A | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/TempleArch01_Art.glb) | `2693560b56e4192bc0e80ca74efc0614b020f13d` |
| `terrain/egypt-temple-arch-b.glb` | 이집트 신전 아치 B | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/TempleArch02_Art.glb) | `55b6de2e059cf4ef791a2c851c6a6374b319b680` |
| `terrain/egypt-column.glb` | 이집트 기둥 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/Column_Art.glb) | `cd61c6be01a2bad9fb3c169ab0a51e1c76cbc856` |
| `terrain/egypt-temple-floor.glb` | 이집트 신전 바닥 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/TempleFloor01_Art.glb) | `4ee2f71d182b6bb79050a60e9c258071cd47868d` |
| `terrain/egypt-temple-door.glb` | 이집트 신전 문 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/Door_Art.glb) | `9fd54dd4498e0d196ff73c11820747225b841cda` |
| `terrain/egypt-temple-wall.glb` | 이집트 신전 벽 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/Wall01_Art.glb) | `571a356427de505949e2e3c4da3f2be78dfd293d` |
| `terrain/egypt-temple-detail.glb` | 이집트 신전 장식 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/tomb-chaser-1/TempleEmbelisher01_Art.glb) | `dd1eebdc5c35661c689903b930d131eae89a3d78` |
| `terrain/mystic-broken-wall.glb` | 고대 파손 벽 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Wall_Broken_01.glb) | `454e754188bddd83d64365d2d4a860f00d1b0ab2` |
| `terrain/mystic-broken-column.glb` | 고대 부서진 기둥 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Column_SmallBroken_01.glb) | `3692003ac9c185526ba067b23a321cb40d75418a` |
| `terrain/mystic-stairs.glb` | 고산 유적 계단 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Platform_Stairs_01.glb) | `5ed1c8cf2faaaac4101248beac857c713559001a` |
| `terrain/mystic-sand-dune.glb` | 모래언덕 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Dune_Sand.glb) | `62e84fb9b8b8d6bac9770f5f9ad5e430ac49716c` |
| `terrain/mystic-crystal-circle.glb` | 신비한 수정 군락 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Crystal_ClusterSurrounded.glb) | `c6165728d5e26044a8cd653db90f984f3c32d848` |
| `terrain/mystic-stone-arch.glb` | 유적 아치 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Arc.glb) | `b732fa4c83511645eb5edcb734b9646a42c111a7` |
| `terrain/mystic-column.glb` | 석조 기둥 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Column_Regular.glb) | `b5778a46dcbad1fa3c1e3ed74eb2479c6a29c0a4` |
| `terrain/mystic-wall-corner.glb` | 파손 벽 모서리 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Wall_CornerBroken.glb) | `b8825a01c5e80715b21ff2de19d9b6aea5ac0551` |
| `terrain/mystic-crystals.glb` | 수정 덩어리 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/crystal-crossroads/Crystal_Cluster.glb) | `ed55b8d726985edbf0a57238105fa268d25e30b4` |
| `terrain/greek-amphitheater.glb` | 그리스풍 원형극장 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Str_Amphitheater_01_Art.glb) | `9d9bf1a175cd69939922408f757a4aec0499db2e` |
| `terrain/greek-ruins-a.glb` | 고전 유적 A | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Str_Ruins_01_Art.glb) | `7718918ca9ce539b4acddb1718eac11de1c4a66f` |
| `terrain/greek-column.glb` | 고전 기둥 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Str_Column_04_Art.glb) | `1b22f04452d98559466388a52df0b1d0b3ba4a46` |
| `terrain/greek-statue.glb` | 고전 조각상 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Statue_greek_01_Art.glb) | `44c132ba56ec0b151f2fdae4e35f49396acedc92` |
| `terrain/greek-ruins-b.glb` | 고전 유적 B | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Str_Ruins_02_Art.glb) | `2dabe3ed029849238960f877ba289cb65a9be1ff` |
| `terrain/greek-ruins-c.glb` | 고전 유적 C | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Str_Ruins_03_Art.glb) | `685369fba0e29d07798d65ca56a51f4d247a9c66` |
| `terrain/land-waterfall.glb` | 폭포 지형 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Water_Fall_01_Art.glb) | `a8fface77486c0a6d0b3013bad3b658f59ee447d` |
| `terrain/land-floating-island.glb` | 부유섬 지형 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/MomusPark/Floating_Island_4_Art.glb) | `8cefa508e7732dc69bd6a5ce466424f9cfab49ec` |
| `town/eastasia-roof.glb` | 동아시아 기와지붕 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/lunar-year/RoomRoof.glb) | `a5e7cdd973e12e6fedef75ed5aee73baa73fa50f` |
| `town/eastasia-stairs.glb` | 동아시아 계단 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/lunar-year/EntranceStairs.glb) | `c15c732cb00ae6e9aca173c672f55c3fb4d0b699` |
| `town/eastasia-base.glb` | 동아시아 건축 기단 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/lunar-year/BuildingBase.glb) | `1c6da7d4fa6a793e0f1cbbeb137a418b756be285` |
| `town/eastasia-column-base.glb` | 동아시아 기둥 기단 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/lunar-year/ColumnBase.glb) | `b637e6d43ef4a7908acb1ebb2255a43fc2ad5c69` |
| `town/eastasia-bell.glb` | 동아시아 종 | [원본](https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/lunar-year/Bell.glb) | `0e5e8ad15934b08e3c520494c2d8d5b63f4690d7` |

**보증 범위:** 30/30개는 GLB 파일 헤더와 Git blob SHA를 소스와 대조했고 일치했다. 이집트 고분/신전풍, 고전 지중해 유적풍, 동아시아 전통 건축풍, 환상 유적 지형을 위한 **독립 모델 부품**이다. 실제 피라미드·마추픽추·스톤헨지·앙코르와트 등 실존 유적을 측량·복원한 모델은 아니므로 실제 문화재 이름으로 등록·표시하지 않는다. 마추픽추풍은 고산 계단·석조 벽 같은 환경구성에만 참고하고, 스톤헨지는 저작자 원본을 직접 확보하기 전까지 미확보다. 고유 퀘스트·보상·진행도·저장값은 변경하지 않는다.

**로블록스 적용 상태:** GitHub 원본 보관과 Roblox 클라우드 모델 등록·게임 런타임 장면 표시·모바일 실행 검증·실제 체험 게시는 분리되며, 자동 등록 성공과 런타임 QA가 확인되기 전에는 게임 내 표현을 완료로 보지 않는다.

## 세계 발견물 스케치와 대형 이벤트 원화

- `cardart/world-catalog.json`에 발견물의 지역, 도감 식별자, 그림 위치를 기록한다. 스케치가 연결된 항목만 제작된 그림이다.
- `world_01.jpg`부터 이어지는 시트는 각각 1000×800, 5열×4행이다. 칸은 200×200이며 왼쪽 위부터 읽는다.
- `event_*.jpg`는 같은 소재를 큰 화면에 표시하기 위한 가로형 독립 원화다. 현재 그림 자산이며 이벤트 애니메이션 연결 상태는 목록에 기록한다.
- 생성 원화 `PROJECT_ORIGINAL_ART`. 고증 참고는 항목별 출처를 확인한다. 살아 있는 사람, 인물 초상, 군중은 발견물 그림에서 제외했다. 모아이는 석상 유적이다. 신화 소재는 전승 삽화다.

## 교역품과 사건 삽화 원본

- 아래 원본은 프로젝트를 위해 생성한 삽화다. 역사 사건 그림은 분위기를 재현한 창작 장면이다.
- 교역품: brazilwood, cocoa, copper, ebony, gems, gold, jade, kauri, logwood, mahogany, maize, palm_oil, pearl_shell, sandalwood, sandalwood_hi, silver.
- 사건 삽화: anglo_dutch_war, bumper_harvest, cape_colony, drought, earthquake, great_fire, plague_wave, storm, volcano.
- 로블록스 게시용 이미지 승인 및 사용 권한 검증은 별도로 기록한다.

### 후속 사건 삽화 원본

- 프로젝트 창작 원화 27장. 역사 사건은 상황을 재현한 창작 장면이다.
- 세계 이벤트: hurricane, monsoon_fail, tsunami, harbor_fire, hard_winter, famine, locusts, shipworm, piracy, trade_boom, calm_seas, new_route, treasure_wreck, fish_shoal, new_plant, canal_opened, royal_charter, festival.
- 역사 사건: principia, zanzibar, lisbon_quake, industrial_start, cook_voyage, boston_tea, harrison_h4, franklin_kite, canton_system.
- 로블록스 게시용 이미지 승인 및 사용 권한 검증은 별도로 기록한다.

## 대항해시대 교류 유물과 항구 상인 원화

- `cardart/world_45.jpg`는 유물·직물·항해 기록 12종의 프로젝트 창작 스케치다. 박물관·백과사전 자료는 형태와 시대를 확인하는 참고 문헌으로 썼다. 항목별 시대와 참고 주소는 `world-catalog.json`에 있다.
- 아래 1600×900 원화의 상인과 선원은 가상 인물이다. 사람 검수와 로블록스 등록 및 이벤트 재생 연결은 대기 상태다.

| 원화 | 장면 | 시대와 배경 참고 |
|---|---|---|
| `event_merchant_coromandel.jpg` | 코로만델 면직물 상인이 무늬와 납품 수량을 확인하는 장면 | [메트로폴리탄 미술관의 코로만델 수출 면직물](https://www.metmuseum.org/art/collection/search/231243) |
| `event_merchant_lamu.jpg` | 스와힐리 항구 라무에서 천을 거래하는 장면 | [유네스코 라무 구시가지](https://whc.unesco.org/en/list/1055/) |
| `event_merchant_naha.jpg` | 류큐 나하에서 옻칠 문서함과 화물을 확인하는 장면 | [스미스소니언의 17세기 나하 문서함](https://collections.si.edu/search/record/ark:/65665/ye3397c57054fa94f81bd3dba926c6f18ef) |

## 세계 유적·항구 도감 원화

- `cardart/world_46.jpg`는 유네스코 세계유산 기록을 참고해 대항해시대에 맞춰 그린 유적·항구 창작 삽화 20종이다. 시대와 참고 주소는 도감 목록에 기록했다.
- `cardart/event_merchant_hoi_an.jpg`는 호이안 투본강의 가상 상인과 화물 거래를 그린 1600×900 창작 원화다. [유네스코 호이안 옛 도시](https://whc.unesco.org/en/list/948/)를 배경 참고 자료로 썼다. 사람 검수·로블록스 등록과 장면 재생 연결은 대기 상태다.
| `portraits/` | person_charles2.png | Jan van der Vaart · PUBLIC-DOMAIN | https://www.nga.gov/artworks/37922-charles-ii |
| `portraits/` | person_cromwell.png | William Faithorne · PUBLIC-DOMAIN | https://www.nga.gov/artworks/40959-oliver-cromwell |
| `portraits/` | person_drake.png | Nicolas de Larmessin IV · PUBLIC-DOMAIN | https://www.nga.gov/artworks/38006-sir-francis-drake |
| `portraits/` | person_elizabeth1.png | Willem de Passe and John Payne · PUBLIC-DOMAIN | https://www.nga.gov/artworks/40594-queen-elizabeth |
| `portraits/` | person_hume.png | Simon Charles Miger after Charles-Nicolas Cochin II · PUBLIC-DOMAIN | https://www.nga.gov/artworks/71513-m-david-hume |
| `portraits/` | person_milton.png | William Faithorne · PUBLIC-DOMAIN | https://www.nga.gov/artworks/58207-john-milton |
| `portraits/` | person_napoleon.png | Jacques-Louis David · PUBLIC-DOMAIN | https://www.nga.gov/artworks/46114-emperor-napoleon-his-study-tuileries |
| `portraits/` | person_peter1.png | Augustin de Saint-Aubin · PUBLIC-DOMAIN | https://www.nga.gov/artworks/70232-peter-great |
| `portraits/` | person_shakespeare.png | Martin Droeshout · PUBLIC-DOMAIN | https://www.nga.gov/artworks/38733-william-shakespeare |
| `portraits/` | person_washington.png | Gilbert Stuart · PUBLIC-DOMAIN | https://www.nga.gov/artworks/127695-george-washington |
| `portraits/` | scholar_franklin.png | Joseph Siffred Duplessis · PUBLIC-DOMAIN | https://www.metmuseum.org/art/collection/search/436236 |
| `portraits/` | scholar_galileo.png | Galgano Cipriani, after Justus Susterman and Raphael Morghen · CC0-1.0 | https://www.si.edu/object/portrait-galileo-galilei-1562-1642:chndm_1931-94-91 |
| `portraits/` | scholar_harvey.png | Unknown engraver · PUBLIC-DOMAIN | https://wellcomecollection.org/works/h72dm4n9 |
| `portraits/` | scholar_johnson.png | James Watson (after Joshua Reynolds) · PUBLIC-DOMAIN | https://www.nga.gov/artworks/10857-samuel-johnson |
| `portraits/` | scholar_rembrandt.png | Rembrandt van Rijn · PUBLIC-DOMAIN | https://www.nga.gov/artworks/9844-self-portrait |
| `portraits/` | scholar_wren.png | S. Coignard · PUBLIC-DOMAIN | https://www.nga.gov/artworks/41157-sir-christopher-wren-architect |

## 시대·항구별 창작 초상화

- `portraits/heroes_1517.jpg` · 기존 가상 주인공 9명의 1517년 복식 원화. 기존과 같은 3열×3행, 칸당 256×336.
- `portraits/npc_north_sea.jpg`, `portraits/npc_east_africa.jpg` · 1700년대 북해·동아프리카 항구의 가상 인물 40명. 5열×4행, 칸당 200×200. 위 두 줄은 교역소, 아래 두 줄은 주점·여관 인물이다.
- 프로젝트 창작 원화. 연도·항구·시설에 맞는 등록 자산이 있을 때 표시한다. 사람 검수와 로블록스 이미지 등록은 대기 상태다.
- `portraits/npc_east_asia.jpg` · 1700년대 동아시아 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/npc_south_asia.jpg` · 1700년대 남아시아 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/npc_southeast_asia.jpg` · 1700년대 동남아시아 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/heroes_color.jpg` · 1700년 이후용 기존 가상 주인공 9명의 채색 원화. 3열×3행, 칸당 256×336.
- `portraits/npc_atlantic_europe.jpg` · 1700년대 유럽 대서양 연안 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/npc_mediterranean.jpg` · 1700년대 지중해 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/npc_red_sea.jpg` · 1700년대 홍해 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/npc_west_africa.jpg` · 1700년대 서아프리카 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
- `portraits/npc_americas.jpg` · 1700년대 아메리카 가상 교역소·주점 인물 20명. 5열×4행, 칸당 200×200.
| `town/` | kenney_banner_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_castle_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_arch_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_border_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_broken_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_corner_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_door_round_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_door_square_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_pole_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_short_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_slanted_pole_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_slanted_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_small_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_triangle_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_window_narrow_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_window_round_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_window_round_long_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_window_round_sill_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_window_square_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_grey_win_sq_sill_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_iron_door_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_lightpost_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_plate_corner_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_plate_curve_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_plate_pavement_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_plate_road_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_plate_sidewalk_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_plate_wood_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_corner_green_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_corner_red_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_in_corner_grn_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_inner_corner_red_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_point_green_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_point_red_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_slant_green_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_slant_red_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_straight_green_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_roof_straight_red_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_shield_green_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_shield_red_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_stairs_stone_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_stairs_wood_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_tree_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_arch_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_border_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_broken_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_corner_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_door_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_door_round_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_door_square_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_pole_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_railing_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_slanted_pole_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_slanted_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_small_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_tiny_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_triangle_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_wall_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_wall_cross_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_wall_double_cross_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_window_narrow_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_window_round_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_window_round_long_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_window_round_sill_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_window_square_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | kenney_wood_win_sq_sill_01.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | quaternius_banner.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_bridge.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_door.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_large_simple_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_large_square_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_lg_sq_tower_brick.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_large_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_pointy_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_simple_tower_bricks.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_simpletower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_small_square_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_sm_sq_tower_brick.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_small_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_tall_wall.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_tall_wall_bricks.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_tall_wall_entrance.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_tower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_tunnel.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_wall.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_wall_bricks.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_wall_entrance.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_wall_entrance_bricks.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_watch_tower_wroof.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_watchtower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_well.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_window_gothic.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | quaternius_window_square.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |


## 2026-11-12 동물·항구 생활 모델 (CC0 원본, 런타임 미검증)

품목별 일치가 확인된 원본만 사용하며, 게임 규칙·경제·저장·기존 자산 ID를 변경하지 않았다. 모델 원본 확보는 Roblox Asset ID 발급·Universe 권한·게임 화면 품질 검증이 아니며, 등록은 기존 업로드 워크플로와 런타임 검사를 따른다. 술 관련 소품은 포함하지 않는다.

농장 동물 6종의 출처는 Quaternius Farm Animal Pack (CC0): https://quaternius.com/packs/farmanimal.html . 바이너리 수급 고정 커밋: https://github.com/MichaelJBaumli/VR-Ag-Demo/tree/8c8ed64b7f6c8d8a4b0768d44490a120cbe5e6f6/VR-Ag-Demo-Godot/assets/Farm%20Animals%20Animated%20by%20Quaternius/FBX . 바이너리 Git SHA는 원본과 동일함을 확인했다. 닭은 기존 Quaternius 공용 원본, 건물·소품은 기존 fantasy-survival Kenney 공용 원본을 복제 없이 재사용한다.

| 파일 | 대상 | 제작자·라이선스 | 라이선스 출처 | SHA-256 |
|---|---|---|---|---|
| `animals/cow.fbx` | 소 | Quaternius · CC0-1.0 | https://quaternius.com/packs/farmanimal.html | `0202789cad8c1debb8ae5b4a47d1a5d2e5f93a0875878bc0b05a80e42ae37e8d` |
| `animals/horse.fbx` | 말 | Quaternius · CC0-1.0 | https://quaternius.com/packs/farmanimal.html | `6db270ddc7591e9a013f96eab445031381fa6d5d68d2feba567f964e0fe68d90` |
| `animals/sheep.fbx` | 양 | Quaternius · CC0-1.0 | https://quaternius.com/packs/farmanimal.html | `4a3fc559cc9f37e3e3f216af1dab30cb411ec9b268eb98676f1d5c18a430d33e` |
| `animals/pig.fbx` | 돼지 | Quaternius · CC0-1.0 | https://quaternius.com/packs/farmanimal.html | `bdf5e149a974ffc2431546f30ea568d7c41f916d7bd87187f1532c45778a9a23` |
| `animals/llama.fbx` | 라마 | Quaternius · CC0-1.0 | https://quaternius.com/packs/farmanimal.html | `3ff44fd03d5793701b228cf88f00e776f89afefdb3de0b226fee807908ae79c9` |
| `animals/dog-pug.fbx` | 개(퍼그) | Quaternius · CC0-1.0 | https://quaternius.com/packs/farmanimal.html | `c05e127a5b10edd059478113f542f691717635b47d7a57317d07e7310a764ff0` |
| `animals/chicken.fbx` | 닭 | Quaternius · CC0-1.0 | https://opengameart.org/content/textured-cute-monster-pack | `e5d51fa328f466fc74290c3fa51d769c9b254d771a4b066dd7947bae899a7794` |
| `town/watermill.glb` | 물레방아 | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit | `38dac94afcf84ea072603f558d96a843d45eea2f64321ad8f31c6a5cbff1b498` |
| `town/wheel.glb` | 수레바퀴 | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit | `9dcffeb5b591f949b8488775592c224a8ba7988d94b0ba205fe5486730c28b30` |
| `town/workbench-anvil.glb` | 모루 작업대 | Kenney · CC0-1.0 | https://kenney.nl/assets/survival-kit | `b92fb534e0f6db92565529a8cc15753fb0ddbf35c3f5bcc718aaabb7d31e4a07` |

추가 확보 필요: 염소·당나귀·고양이·비둘기·낙타·코끼리·살아 있는 칠면조, 어망·어망 건조틀·닻·빨래줄·연·공. `cargo/turkey.glb`는 조리된 요리이므로 살아 있는 칠면조를 대신하지 않는다. 바다 갈매기·기존 밧줄·수레·풍차는 중복 등록하지 않는다.


### 2026-11-12 항구 하역·대장간 확장 2종

사용자 요청에 맞춘 항구 하역 수레와 연마 작업대를 기존 Kenney CC0 원본에서 직접 재사용한다. 실제 게임 화면·Roblox 권한을 검증하기 전에는 제작 품질 완료로 표시하지 않는다.

| 원본 파일 | 용도 | 제작자·라이선스 | 공식 원본 | SHA-256 |
|---|---|---|---|---|
| `town/cart-high.glb` | 항구 하역·마차용 높이 있는 수레 | Kenney Fantasy Town Kit 2.0 · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit | `c9d656399c42e6fb47f406ae31eb637ad0c1bfea45300209f4e2f2c405e94eb6` |
| `town/workbench-grind.glb` | 대장간 공구 연마 작업대 | Kenney Survival Kit · CC0-1.0 | https://kenney.nl/assets/survival-kit | `6da609c418bba7ee8f8402d8f6783fa1d45c3c6391202c31cd4d25a710d37a20` |


### 2026-11-12 시대·지역별 추가 실물 3종 (원본 보존·게임 배치 보류)

*출처 보증*: Kenney Cube Pets 2.0 동봉 `License.txt`는 CC0(개인·상업 이용 가능)를 명시하며, Quaternius 닻의 공개 모델 페이지에도 CC0가 명시된다. 아래 원본은 각각 고정 Git Blob SHA와 신규 Blob SHA 일치를 검증했고 GLB 2.0 메시를 확인했다. 목록은 소유권·원본 검수용이며 **로블록스 업로드·Universe 사용 권한·실제 Studio 화풍/성능 성공을 뜻하지 않는다.**

| 원본 | 대상 | 제작자/무료 권한 | 원본 링크 | 원본 Git Blob | SHA-256 |
|---|---|---|---|---|---|
| `animals/cat.glb` | 고양이 | Kenney Cube Pets 2.0 · CC0-1.0 | https://kenney.nl/assets/cube-pets / [바이너리 출처](https://github.com/mPhpMaster/wavebreak-godot-game/blob/HEAD/assets/kenney/cube-pets/animal-cat.glb) | `91f9b1bccbe0aa4c4c563b298def62b4f8054dcc` | `1e73aaf7d497dd7d2946badf92d189d2333f163e66dced91feb446bc9bdee850` |
| `animals/elephant.glb` | 코끼리 | Kenney Cube Pets 2.0 · CC0-1.0 | https://kenney.nl/assets/cube-pets / [바이너리 출처](https://github.com/mPhpMaster/wavebreak-godot-game/blob/HEAD/assets/kenney/cube-pets/animal-elephant.glb) | `19e27278610ed24d0fa89cd3f2dbbaab4683c3d2` | `0831346fb8ddb8e99e42e3f92fb48858551049dc7ea49e641d90fdfc65e057be` |
| `naval/anchor.glb` | 닻 | Quaternius · CC0-1.0 | https://poly.pizza/m/ejWQny9Gcz / [바이너리 출처](https://github.com/amarnotcool/ABYSS/blob/468cd31632ebf7f7a466713a1dc483d02a965ca2/public/assets/models/anchor.glb) | `7744e423c1f71f16af058a7ecc99ed4cc30239ba` | `f629c05a217c380daf5b04d00e21ac398829eb746f908db4ecefd760c3892dc7` |

**시대 배치 제한:** 고양이는 항구 창고·거리, 코끼리는 인도양/말라바르 지역 장식, 닻은 돛단배 항구에 한정한다. 저다각형 동물의 비례·눈·재질이 기존 게임 화풍에 맞는지는 반드시 실제 화면으로 확인하고, 화면 검증 전 자동 배치하거나 고급 완성품으로 승격하지 않는다. 종교·지역에 따른 돼지 배치도 무차별 자동 적용하지 않는다. 20세기식 기계·현대 어구·주류 소품은 제외한다.


### 2026-11-12 당나귀 원본 정적 메시 등록 (애니메이션 미검증)

Quaternius **Ultimate Animated Animal Pack** 정품 **Donkey.obj / Donkey.mtl**을 고정 원본 리비전 `a3aaca61260eee91a1ffb05904b90b03094d829d`에서 확보했다. CC0 1.0 Universal 원본 License.txt 확인.
원본: https://quaternius.com/packs/ultimateanimatedanimals.html
배포 이력: https://github.com/xxfrigorizxx/The-Legacy-Of-Seroka/tree/a3aaca61260eee91a1ffb05904b90b03094d829d/_tmp_quaternius_animals/OBJ

- `animals/donkey-source.obj`: **원본 Git Blob SHA-1** `31869de9664710b0b035b4441cab17cacf6e3925`, 1,002개 위치, 1,020개 법선, 1,022개 면
- `animals/donkey-source.mtl`: **원본 Git Blob SHA-1** `8637f52251852454564167b8e71839108fa1b5b7`, 원본 8종 재질의 색상
- `animals/donkey.glb`: **형식 변환 결과 Git Blob SHA-1** `408de349a14a3d270441fc61033f09646cdca866`, 148,700바이트 GLB 2.0, 원본 정점/법선과 8재질을 그대로 재구성하고 기존 면을 2,000개 삼각형으로만 나눴다.

기존 오픈 클라우드 업로더는 `.glb`만 모델 등록하고 `.obj/.mtl` 원본은 건드리지 않는다. **애니메이션 0개**인 정적 원본이므로 움직이는 당나귀로 자동 사용하거나 이동 동작을 성공 처리하지 않는다. Roblox Model ID·Universe 권한·실제 마레 에센티아 화면 검증 후에만 게임에서 배치한다.
| `portraits/` | companions_africa.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_americas.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_atlantic.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_east_africa_red_sea.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_faith_buddhist.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_faith_christian.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_faith_indian_ocean.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_indian.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_mediterranean.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_north_atlantic.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_oceania.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_pacific.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `portraits/` | companions_west_africa.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia companion portraits, original fictional artwork |
| `cardart/` | event_chart_caribbean.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_east_asia.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_indian_ocean.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_mediterranean.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_north_sea.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_pacific.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_south_america.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_southeast_asia.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_west_africa.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_west_europe.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `cardart/` | event_chart_world.jpg | Mare Essentia project art · PROJECT_ORIGINAL_ART | https://chatgpt.com/library?file_id=libfile_6020007ca5b48191b681c198101549f3&account_id=personal |
| `icons/` | chart_anchor.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_close.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_compass.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_departure.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_explore.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_folded_map.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_port.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_wonder.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_wonder_pin.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_world.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_zoom_in.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `icons/` | chart_zoom_out.png | Mare Essentia project art · PROJECT_ORIGINAL_ART | Mare Essentia map interface sprite sheet |
| `cargo/` | amber.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/amber.glb.license.json) |
| `cargo/` | ambergris.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/ambergris.glb.license.json) |
| `cargo/` | brazilwood.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/brazilwood.glb.license.json) |
| `cargo/` | camphor.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/camphor.glb.license.json) |
| `cargo/` | carpet.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/carpet.glb.license.json) |
| `cargo/` | cinnamon.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/cinnamon.glb.license.json) |
| `cargo/` | cloves.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/cloves.glb.license.json) |
| `cargo/` | coal.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/coal.glb.license.json) |
| `cargo/` | cochineal.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/cochineal.glb.license.json) |
| `cargo/` | cocoa.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/cocoa.glb.license.json) |
| `cargo/` | coral.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/coral.glb.license.json) |
| `cargo/` | cotton.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/cotton.glb.license.json) |
| `cargo/` | dates.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/dates.glb.license.json) |
| `cargo/` | ebony.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/ebony.glb.license.json) |
| `cargo/` | feathers.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/feathers.glb.license.json) |
| `cargo/` | fur.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/fur.glb.license.json) |
| `cargo/` | ginseng.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/ginseng.glb.license.json) |
| `cargo/` | gold.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/gold.glb.license.json) |
| `cargo/` | guano.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/guano.glb.license.json) |
| `cargo/` | gum_arabic.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/gum_arabic.glb.license.json) |
| `cargo/` | incense.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/incense.glb.license.json) |
| `cargo/` | indigo.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/indigo.glb.license.json) |
| `cargo/` | ivory.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/ivory.glb.license.json) |
| `cargo/` | jade.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/jade.glb.license.json) |
| `cargo/` | kauri.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/kauri.glb.license.json) |
| `cargo/` | lacquer.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/lacquer.glb.license.json) |
| `cargo/` | leather.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/leather.glb.license.json) |
| `cargo/` | linen.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/linen.glb.license.json) |
| `cargo/` | logwood.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/logwood.glb.license.json) |
| `cargo/` | mahogany.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/mahogany.glb.license.json) |
| `cargo/` | marble.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/marble.glb.license.json) |
| `cargo/` | nitrate.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/nitrate.glb.license.json) |
| `cargo/` | nutmeg.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/nutmeg.glb.license.json) |
| `cargo/` | palm_oil.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/palm_oil.glb.license.json) |
| `cargo/` | pearl_shell.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/pearl_shell.glb.license.json) |
| `cargo/` | pearls.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/pearls.glb.license.json) |
| `cargo/` | porcelain.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/porcelain.glb.license.json) |
| `cargo/` | raisins.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/raisins.glb.license.json) |
| `cargo/` | rice.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/rice.glb.license.json) |
| `cargo/` | saffron.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/saffron.glb.license.json) |
| `cargo/` | sandalwood.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/sandalwood.glb.license.json) |
| `cargo/` | sandalwood_hi.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/sandalwood_hi.glb.license.json) |
| `cargo/` | sealskin.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/sealskin.glb.license.json) |
| `cargo/` | silk.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/silk.glb.license.json) |
| `cargo/` | spice.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/spice.glb.license.json) |
| `cargo/` | sugar.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/sugar.glb.license.json) |
| `cargo/` | tin.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/tin.glb.license.json) |
| `cargo/` | vanilla.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/vanilla.glb.license.json) |
| `cargo/` | whale_oil.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/whale_oil.glb.license.json) |
| `cargo/` | wool.glb | Vibe 5.9 owner-directed original · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-12 (SHA256: cargo/wool.glb.license.json) |
| `naval/` | frigate.glb | Vibe 5.9 AI-generated detailed frigate model · PROJECT_ORIGINAL_ART | OWNER_DIRECTED_ORIGINAL_MODEL_2026-11-14 (SHA256: naval/frigate.glb.license.json) |
| `people/` | female_peasant_arms.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_peasant_body.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_peasant_feet.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_peasant_legs.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_ranger_acc_pauldrons.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_ranger_arms.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_ranger_body.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_ranger_feet.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_ranger_head_hood.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | female_ranger_legs.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | hair_beard.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | hair_buns.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | hair_buzzed.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | hair_buzzedfemale.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | hair_long.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | hair_simpleparted.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | head_f.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | head_m.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | male_peasant_arms.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_peasant_body.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_peasant_feet.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_peasant_legs.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_ranger_acc_pauldron.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_ranger_arms.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_ranger_body.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_ranger_feet_boots.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_ranger_head_hood.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | male_ranger_legs.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/modularcharacteroutfitsfantasy.html |
| `people/` | rig_f.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `people/` | rig_m.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/universalbasecharacters.html |
| `portraits/` | townsfolk_01_navigator_f.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_02_apprentice_m.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_03_merchant_wife.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_04_headscarf_f.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_05_cap_sailor.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_06_curly_merchant.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_07_hairpin_f.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_08_strawhat_m.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | townsfolk_09_green_jacket_f.png | AI generated (도구 미상, 사용자 제공 3x3 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_01_captain.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_02_navigator.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_03_sailor.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_04_gunner.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_05_surgeon.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_06_carpenter.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_07_merchant.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_08_banker.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_09_blacksmith.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_10_cleric.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_11_scholar.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_12_official.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_13_fisher.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_14_farmer.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_15_pirate.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_16_interpreter.png | AI generated (도구 미상, 사용자 제공 4x4 시트) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_01_captain_hd.png | AI generated (도구 미상, 사용자 제공 단독 초상) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | job_02_navigator_hd.png | AI generated (도구 미상, 사용자 제공 단독 초상) · PROJECT_ORIGINAL_ART | ai-generated |
| `portraits/` | event_africa_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_africa_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_east_asia_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_europe_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_middle_east_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | jobs_new_world_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_europe_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work_bg_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_east_asia_work_bg_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew2_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_crew_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_europe_med_bg_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_middle_east_work_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_bg_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_new_world_work_bg_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_east_asia_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_01.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_02.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_03.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_04.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_05.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_06.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_07.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_08.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_09.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | clergy_south_asia_mideast_10.png | AI generated (도구 미상, 사용자 제공 5x2 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_africa_work2_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_01.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_02.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_03.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_04.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_05.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_06.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_07.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_08.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_09.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_10.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_11.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_12.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_13.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_14.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_15.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_16.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_17.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_18.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_19.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `portraits/` | event_oceania_work_bg_20.png | AI generated (도구 미상, 사용자 제공 5x4 시트) · PROJECT_ORIGINAL_ART |  |
| `cardart/` | scene_market_east_africa.png | AI generated (도구 미상, 사용자 제공 16:9 장면) · PROJECT_ORIGINAL_ART |  |
| `cardart/` | scene_market_ryukyu_japan.png | AI generated (도구 미상, 사용자 제공 16:9 장면) · PROJECT_ORIGINAL_ART |  |
| `cardart/` | scene_market_south_asia.png | AI generated (도구 미상, 사용자 제공 16:9 장면) · PROJECT_ORIGINAL_ART |  |
| `cardart/` | scene_market_southeast_asia.png | AI generated (도구 미상, 사용자 제공 16:9 장면) · PROJECT_ORIGINAL_ART |  |
| `icons/` | cc0_axe.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_book.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_chest.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_crossbow.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_fireball.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_frostball.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_glove.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_goldcoins.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_helmet.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_no.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_shield.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_shield2.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_sword.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |
| `icons/` | cc0_yes.png | Drummyfish · CC0-1.0 | https://opengameart.org/content/fantasy-rpg-icons |

## 2026-11-15 탐험 전투 버튼 아이콘 2종 (마력숲 등록분과 같은 원본)

출처: https://game-icons.net/about.html . CC BY 3.0. 저작자 Lorc(punch-blast), Darkzaitzev(acrobatic). 상업 이용·수정 가능, 저작자 표시. 마력숲(fantasy-survival)에서 같은 PNG를 이미 쓰고 있으며 원본 해시가 일치한다(`fantasy-survival/CC0-ASSET-REGISTRY.json`).

| 파일 | 원본 | PNG SHA-256 |
|---|---|---|
| `icons/action_fist.png` | `lorc/punch-blast.png` | `cb7479f095304bf908deef0fd836470a9e176344c33fdf1926c5ea91acf15a91` |
| `icons/action_dodge.png` | `darkzaitzev/acrobatic.png` | `3d5f8987d42e8633c62cb576b1daba3efca59e6917b776ae7a24db4976759176` |

## 2026-11-15 전투 이펙트 스프라이트 5종 (공용 VFX 모듈과 같은 원본)

출처: Kenney Particle Pack (https://kenney.nl/assets/particle-pack , OpenGameArt Particle Pack 80 sprites). CC0-1.0, 상업 이용·수정 가능. 원본 목록과 크레딧은 `assets/roblox/common-vfx-v1/sources/license.txt`.

| 파일 | 원본 | PNG SHA-256 |
|---|---|---|
| `icons/vfx_spark.png` | `spark.png` | `4c8429d19fb97165a3702ac7ff7e7b41d292c8fb9956d674db7028243d86c8f3` |
| `icons/vfx_ring.png` | `ring.png` | `697e6fa5948cc35cc779ae0b22995f5b17f0e02746406d05ec8548921e82ad1b` |
| `icons/vfx_slash.png` | `slash.png` | `09d9e92bafef8d20d08f58b181bc3daebbe0396afd90cee3e5c7b1a4dff23e49` |
| `icons/vfx_smoke.png` | `smoke.png` | `288b7a29b659030fe7da333159c641e2325e41e704c05b8c6db1531b59c09897` |
| `icons/vfx_light.png` | `light.png` | `c9e0e947892b87cb71e110e60d85798810142b11aed154542c50b17dc93033b0` |

## CommonMotion.luau
- 출처: assets/roblox/common-motion-v1/RobloxCommonMotion.luau (회사 공용 R15 관절 모션, 마력숲과 같은 원본). 수정 없이 복사. 지상 탐험 전투(FieldScene → FieldMotion)에서 사용.


## 2026-11-16 외부 몬스터·유적 원본

오너 직접 요청: `Monsters/` 모델 + 기존 `Terrain/` 오브젝트를 **실제 원본 모델**로 추가했다. 원본 출처와 Git blob SHA-1은 정확히 일치한다. 원본 저작권은 CC0-1.0이고 모두 무료·상업 이용 가능하다. 저장소 등록은 Roblox 자산 번호 등록이나 실제 플레이/관절 애니메이션 검증을 의미하지 않는다.

| 대상 파일 | 저작자·원본 | 정확히 같은 원본 Git Blob SHA |
|---|---|---|
| `monsters/ghost.glb` | Quaternius Ultimate Monsters · `ilrein/warptracker/public/models/ghost.glb` | `64a689730f9520be17e2628fa861ed9b1930054c` |
| `monsters/demon.glb` | Quaternius Ultimate Monsters · `ilrein/warptracker/public/models/demon.glb` | `683dd91197bf5f4322a101b5853f2949bf3981a5` |
| `monsters/skeleton-warrior.glb` | KayKit Skeletons · 기존 `assets/roblox/actors/native/skeleton-warrior.glb` | `873367097d78a310df17b90f2917296ef5553869` |
| `monsters/skeleton-mage.glb` | KayKit Skeletons · 기존 `assets/roblox/actors/native/skeleton-mage.glb` | `babe93d65956bf3710f34c22fd04d2092ba124e0` |
| `terrain/haunted-pine-crooked.glb` | Kenney Graveyard Kit · `Hidencod/tge-assets/packs/graveyard-kit/pine-crooked.glb` | `5b8fb2e7e789149130e559d748f7f023e01a1341` |
| `terrain/haunted-gravestone-broken.glb` | Kenney Graveyard Kit · `Hidencod/tge-assets/packs/graveyard-kit/gravestone-broken.glb` | `60506cbb28e51c58f365ff892c983eae730f254c` |
| `terrain/haunted-iron-gate.glb` | Kenney Graveyard Kit · `Hidencod/tge-assets/packs/graveyard-kit/fence-gate.glb` | `d47a02a269bbb4ee0253237a9df10ba9c46c4189` |
| `terrain/ruins-pillar-decorated.glb` | KayKit Dungeon Remastered · `KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/addons/kaykit_dungeon_remastered/Assets/gltf/pillar_decorated.gltf.glb` | `7eda56c427e1824bca02b03f1eca93696302a1aa` |
| `terrain/ruins-wall-arched.glb` | KayKit Dungeon Remastered · `KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/addons/kaykit_dungeon_remastered/Assets/gltf/wall_arched.gltf.glb` | `d049ace889b606edb5d638b9996aeb580f095387` |

원저작자/라이선스: https://quaternius.com/packs/ultimatemonsters.html ; https://kenney.nl/assets/graveyard-kit ; https://kaylousberg.itch.io/kaykit-skeletons ; https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0 . 원본 증빙: https://github.com/ilrein/warptracker/blob/main/ASSETS.md ; https://github.com/Hidencod/tge-assets . 유령은 실제 관절 스킨 1개·애니메이션 8개, 악마는 관절 스킨 1개·애니메이션 14개가 GLB 안에 확인되었다. 기존 해골 2종은 기존 `assets/roblox/actors/manifest.json` 검증 기록에 각각 관절 41개·애니메이션 76개로 기재되나, 이 목록은 Roblox 런타임 승인 증거가 아니다.

기존 `owner-mare-essentia-assets.yml`과 `tools/mare-essentia-upload-assets.mjs`로만 자산 번호를 발급한다. 발급·Universe 사용권한·실제 Studio 시각·애니메이션 재생 확인 전에는 기존 전투 스폰/체력/공격력/드랍/저장과 지형을 바꾸지 않는다.

## 2026-11-16 문화권 건축 자연물 원본 3종 (후보 소스)

- 범위: 미개발 필지·목장 주변·랜드마크 조경용 풀 `Grass_Small.obj`, 바위 `Rock_2.obj`, 수풀 `Bush_Small.obj` 및 원본 `.mtl` 3개. 기존 `assets/terrain/`에 저장한다.
- 제작자: Quaternius, *Ultimate Stylized Nature Pack* (2022), **CC0-1.0**. 무료·상업 이용 가능. 공식 라이선스: https://quaternius.com/packs/ultimatestylizednature.html
- 재배포 원본: https://github.com/tilakpatell/tilakverse-assets/tree/main/quaternius/stylized-nature-pack/OBJ
- 원본 Git blob SHA: `Grass_Small.obj=f1353d565c613843426dbe5335ff5faed5512d5d`, `Rock_2.obj=dd00ae412f345afc50d40d3e9772ade57f81df9a`, `Bush_Small.obj=695c4c46b6a3a07bf889ea6c9044c742cb352ba6`.
- `mtllib` 원본 참조와 대소문자를 유지한 원본 `OBJ/MTL` 그대로 보관. 동일 파일과 일치하는 원본을 출처에서 받아 GitHub에 등록했다.
- **상태: 모델 원본 확보 완료.** 로블록스 등록/AssetIds 부여/실제 렌더·모바일 QA/게시 검증 전이므로 게임에서 자동 사용한다고 주장하지 않는다. 기존 `assets/inbox` 등록기에는 `.glb` 또는 `.fbx` 변환, 파일별 `.license.json` 및 정규 업로더 절차가 필요하다.


## 2026-11-16 지역별 지상탐험 실물 모델 11종과 미등록 무기 모델 4종
오너 요청에 따라 기존 등록 책임 흐름에 소스 원본을 추가했다. 정적 파일 원본 Git blob SHA-1은 원 저장소와 일치하며 실물 Roblox 등록·해당 Universe 사용 권한·렌더/동작 검증은 별개다. 아직 승인된 Roblox Asset ID 없는 파일을 등록된 것으로 꾸미지 않는다.

| 추가한 모델 | CC0 원본 소스 | Git blob SHA-1 |
|---|---|---|
| `assets/terrain/arid-cactus-tall.glb` | `Hidencod/tge-assets/packs/nature-kit/cactus-tall.glb` | `7896d4ee7e478b1f8a138f891cdd0e704d33e95e` |
| `assets/terrain/arid-cactus-short.glb` | `Hidencod/tge-assets/packs/nature-kit/cactus-short.glb` | `7567ced4534d27c84885f3a87c3a027db4813380` |
| `assets/terrain/east-bamboo-grove.glb` | `Hidencod/tge-assets/packs/nature-kit/crops-bamboostageb.glb` | `ca556ec07500d1ee8aeaa318074c3d5de870456f` |
| `assets/terrain/tropical-palm-tall.glb` | `Hidencod/tge-assets/packs/nature-kit/tree-palmdetailedtall.glb` | `c6d57b64a52b14f834635904b341c2747d00325d` |
| `assets/terrain/tropical-palm-short.glb` | `Hidencod/tge-assets/packs/nature-kit/tree-palmdetailedshort.glb` | `6bcd1005a39bcde39b5758c1aa10c583023a211a` |
| `assets/terrain/forest-bush-detailed.glb` | `Hidencod/tge-assets/packs/nature-kit/plant-bushdetailed.glb` | `e5279fa53adb3037ae93bbed23a0716322cae79a` |
| `assets/terrain/forest-flower-yellow.glb` | `Hidencod/tge-assets/packs/nature-kit/flower-yellowb.glb` | `c455cb1e89e14299291602609ffd68ca62f2f049` |
| `assets/terrain/forest-flower-purple.glb` | `Hidencod/tge-assets/packs/nature-kit/flower-purpleb.glb` | `3b54cb468724cb56453cb223d6edbf490fde992c` |
| `assets/terrain/river-stone-bank.glb` | `Hidencod/tge-assets/packs/nature-kit/ground-riverrocks.glb` | `79414938bd35db23d41657dba528725131bf198a` |
| `assets/terrain/coast-grass-patch.glb` | `Hidencod/tge-assets/packs/pirate-kit/grass-plant.glb` | `a095edfb5bf6ff4df197f44d3ab2f055f45ac223` |
| `assets/terrain/north-pine-fall.glb` | `Hidencod/tge-assets/packs/graveyard-kit/pine-fall.glb` | `ba83c387d1c21366d416ed72b9699388a5dba31a` |
| `assets/relics/weapon-dagger.glb` | `assets/external/simple-rpg/priority-v1/medieval-weapons/Dagger.glb` | `2d2f3ff09a4c97879384f81ce03bd83ac068ed7c` |
| `assets/relics/weapon-axe.glb` | `assets/external/simple-rpg/priority-v1/medieval-weapons/Axe.glb` | `f3e800ffba303f8f57f0f2511e1aa4026c34558a` |
| `assets/relics/weapon-bow.glb` | `assets/external/simple-rpg/priority-v1/medieval-weapons/Bow_Wooden.glb` | `ed8ba33364cdd631dc3b615c033867ccc144d5be` |
| `assets/relics/weapon-hammer.glb` | `assets/external/simple-rpg/priority-v1/medieval-weapons/Hammer_Small.glb` | `9b6d6ebc4b9b98fc70c48c81c1478614d1e98c0a` |

원저작자: Kenney (Nature Kit, Pirate Kit, Graveyard Kit) / Quaternius (Modular Weapons Pack). 원문 라이선스 CC0-1.0 및 상업 이용 허용: https://kenney.nl/assets/nature-kit , https://kenney.nl/assets/pirate-kit , https://kenney.nl/assets/graveyard-kit , https://quaternius.com/packs/medievalweapons.html . 무기 4종 원본·SHA-256은 기존 `assets/external/simple-rpg/priority-v1/medieval-weapons/manifest.json`에 기록돼 있다.

지상탐험 기존 21개 문화권의 소품 목록에 모델 종류별 테마를 추가하고, 소품 종류당 배치 최대 8개로 제한한다. 등록되지 않은 실제 모델은 생략하고 도형 대체품을 만들지 않는다. 기존 전투·저장·획득·보상·출시 제어는 변경하지 않는다. 단검/도끼/활의 기존 무기 ID에 외형 리소스만 연결하며, 망치는 원본 보관만 하고 철퇴 무기로 억지 대응하지 않는다.


## 2026-11-16 Quaternius OBJ/MTL -> GLB 변환 내역
기존 CC0 원본 3종 OBJ/MTL은 수정하지 않았다. Roblox 자산 등록기가 지원하는 표준 glTF 2.0 GLB로 정점·노멀·UV와 원본 좌표를 유지해 변환했다. 원본 다각형만 삼각분할하고, MTL Kd 한 가지 재질을 PBR 무금속·무광으로 반영했다. 새 형상·텍스처·게임 규칙은 만들거나 변경하지 않았다. 원본과 파생본 Git blob SHA로 변환 계보를 기록하며, 실제 Roblox Asset ID·Universe 권한·Studio 화면·모바일 검증은 별도로 통과해야 한다.

| GLB 파일 | OBJ 원본 SHA | MTL 원본 SHA | 파생본 SHA | 삼각형 |
|---|---|---|---|---|
| `assets/terrain/Grass_Small.glb` | `f1353d565c613843426dbe5335ff5faed5512d5d` | `4dd31e385b05d2a81954cb8c5b0d82972817cf08` | `35efb939b2789f7c8278128a95ffe08b742f8667` | 58 |
| `assets/terrain/Rock_2.glb` | `dd00ae412f345afc50d40d3e9772ade57f81df9a` | `c934862cbcf43b7feacf554da577278e4711412b` | `926a113fe9448118a1e394a6a9f60715d7ede6b9` | 202 |
| `assets/terrain/Bush_Small.glb` | `695c4c46b6a3a07bf889ea6c9044c742cb352ba6` | `ca84370c89b01b44bd4b137f9259166bc9726680` | `267073a1823037cbdf4358d49e013eee3d049965` | 190 |

## 2026-11-17 항구 어업 원본 2종 외부 무료 확보 경로

- `naval/fishing-net.glb`: Frakassets Pixor 제작 어망(612삼각형), https://pixor.art/library/tools/fishing-net/ , CC0-1.0. 원본 다운로드: https://pixor.art/library/files/fishing-net/pixor-library-fishing-net.glb
- `naval/net-floats.glb`: Frakassets Pixor 제작 부표 달린 어망(744삼각형), https://pixor.art/library/pirate/net-floats/ , CC0-1.0. 원본 다운로드: https://pixor.art/library/files/net-floats/pixor-library-net-floats.glb
- 원본 획득은 기존 `tools/mare-essentia-upload-assets.mjs`와 `owner-mare-essentia-assets.yml`만 사용한다. 업로드 시 원본 SHA-256·파일 구조·삼각형 수·라이선스 영수증·Roblox Universe 사용 권한을 확인하고 같은 경로에 기록한다.
- 기록 상태: **선별·획득 코드 연결 완료 / 원본 바이너리·Roblox 등록·Studio 표시·모바일 검증은 실행 결과 확인 전 미완료**. 전용 조선 통신선/정크선 등 역사적 선체로 오인하여 연결하지 않는다.

## 갈레온 원본 모델 저작권 · 실물 검증 대기

- 등록 모델: `assets/naval/galleon-heritage.glb` / 로블록스 자산 `90601277107985` (기존 체험의 사용 권한 확인).
- 원작: **Nautical Galleon** — R-LAB (rakshaan). 원본: https://sketchfab.com/3d-models/nautical-galleon-870b8df2456241269cbc030a101edc50
- 이용 허가: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), 상업적 이용 및 수정 가능하며 저작자 표시 의무.
- 공개 모델 전달 경로: https://github.com/urcraft/ship-in-a-bottle/blob/main/public/models/ATTRIBUTION.md
- 수정 내역: 쇼케이스 전시대 장면 노드 제거. 제작자의 선체·돛·삭구·재질 원형은 유지.
- 원본 SHA256: `46ce904ac54b35d76a8d23bc93d5f79792bcb454a94bca0a64d62d9da89843c5`. 수정본 SHA256: `9875cc17792ad31e2b100e019784651e1910eb2ac31a1833783528e9ad453a22`.
- 최종 게임 화면에서 실제 메시·색상·모바일 성능과 동일 로블록스 버전 시각 검증은 아직 **미확인**. 다른 국가의 다른 함종으로 임의 재사용하지 않는다.


## 2026-11-17 함종별 CC0 원본 바이너리 선다운·개조 6종

원작자 **Kenney**, 상업적 이용·수정 가능 **CC0-1.0**. 3D 원본은 기존 저장소에서 실제 Git 바이너리를 다시 읽고 SHA-256을 검증한 뒤 개조했다. 원본 GLB의 실제 삼각형·메시·바이너리를 보존하고 함종 고유의 덱·돛·삭구·노를 별도 삼각형 메시로 제작했다. 다른 함종이 같은 선박 모델을 잘못 상속하도록 임의 연결하지 않았다.

| 개조본 | 먼저 확보한 원본 | 개조 특징 |
|---|---|---|
| `naval/caravel-custom.glb` | `naval/ship-small.glb` | 세 개의 삼각돛, 선수루, 삭구 |
| `naval/cog-custom.glb` | `naval/ship-small.glb` | 넓은 선체, 사각돛, 높은 선수·선미루 |
| `naval/xebec-custom.glb` | `naval/ship-pirate-medium.glb` | 지중해형 긴 선체, 삼각돛 세 장, 노, 밧줄 |
| `naval/brigantine-custom.glb` | `naval/ship-medium.glb` | 앞 사각돛 두 장, 뒤 사선돛, 붐·현측 난간 |
| `naval/fluyt-custom.glb` | `naval/ship-large.glb` | 폭 넓은 상선 몸통, 높아진 선미, 상선 돛과 선미 창 |
| `naval/pirogue-custom.glb` | `terrain/canoe.glb` | 카누 선체를 길게 개조, 원본 활성 장면 배율 수정, 8개 노·가로대 |

- 선박 원본 공식 출처: https://kenney.nl/assets/pirate-kit / https://kenney.nl/assets/nature-kit
- 각 개조본과 같은 이름의 `.glb.license.json`에 원본 Git SHA, 원본 SHA-256, 개조본 SHA-256, 변경 항목, 검증 여부를 보관한다.
- **등록 번호 검증:** `assets-registered.json`의 자산별 `sourceSha256`과 현재 GLB 해시가 같고 Universe 사용권한이 확인된 경우에만 해당 버전의 모델 등록으로 인정한다. 바뀐 GLB는 기존 등록기에서 새 번호를 발급받고 실패하면 이전 번호를 복원한다.
- **미완료:** 실제 항구·해전 외형 연결, Roblox Studio 실화면 품질, 모바일 성능, 체험 게시. 원본 확보·모델 개조·등록·실제 게임 화면을 혼동하지 않는다.


## 2026-11-17 함종별 원본 선확보 추가 4종

원본 각각의 **실제 Git 바이너리**를 선확보한 뒤 원본 메시·바이너리를 유지하고, 새 돛·밧줄·선체 부속을 더한 각기 다른 개조 모델이다. 출처는 모두 Kenney Pirate Kit (https://kenney.nl/assets/pirate-kit , CC0-1.0, 상업 이용·개조 가능).

| 함종 개조본 | 선확보 원본 | 함종 특징 |
|---|---|---|
| `naval/galley-custom.glb` | `naval/ship-pirate-small.glb` | 지중해 갤리: 양쪽 노 16개, 경사 삼각돛 2개, 전투 갑판 |
| `naval/dhow-custom.glb` | `naval/boat-sail-a.glb` | 인도양 다우: 기울어진 긴 돛대와 커다란 삼각돛, 높은 선미 |
| `naval/prau-custom.glb` | `naval/boat-sail-b.glb` | 동남아 프라우: 한쪽 보조 선체, 교차 빔, 게발 돛 |
| `naval/junk-custom.glb` | `naval/ship-pirate-large.glb` | 동아시아 정크: 가로 살대 돛 2개, 높은 선미 건물, 조타 장식 |

- 각 모델 파일 옆 `.glb.license.json`에 원본 Git blob SHA-1, 원본/개조 SHA-256, 개조 삼각형 수, 변경 설명을 함께 기록한다.
- 원본과 개조본은 기존 자동 자산 등록기 `tools/mare-essentia-upload-assets.mjs`만 사용한다. 자산 등록번호·Universe 사용권한·실제 Studio 외형은 별도 결과를 확인해야 한다.
- **실화면 적용 대기**: 실제 시각 품질·모바일 FPS 검증 없이 항구·해전에 원본 메시를 강제 연결하지 않는다. 게임 규칙·저장 데이터에는 변경 없다.


## 2026-11-17 역사 함종 원본 선확보·개조 추가 4종

Kenney Pirate Kit CC0-1.0 원본을 기존 저장소 Git 바이너리에서 **먼저 읽어 검증**하고, 원본 메시·바이너리를 유지한 채 시대별 고유 형상을 직접 개조했다. 공식 저작권 출처: https://kenney.nl/assets/pirate-kit (상업 이용·수정 허용).

| 개조 GLB | 먼저 확보한 CC0 선체 | 눈에 띄는 개조 |
|---|---|---|
| `naval/carrack-custom.glb` | `naval/ship-large.glb` | 원양 캐랙: 높은 선수루·선미루, 3대 돛대, 사각돛, 돛대 삭구 |
| `naval/baghlah-custom.glb` | `naval/boat-sail-b.glb` | 바글라: 두 삼각돛, 높게 올린 선미루, 항해용 밧줄, 화물 갑판 |
| `naval/sekibune-custom.glb` | `naval/boat-row-small.glb` | 세키부네: 선박 현측 방패벽, 노 12개, 단일 돛대, 전투 갑판 |
| `naval/geobukseon-custom.glb` | `naval/boat-row-large.glb` | 거북선: 둥근 장갑지붕·철제 못, 양쪽 포문, 용머리·노·깃발 |

- 모델별 `.glb.license.json`은 원본 Git blob SHA-1, 원본 및 개조 SHA-256, 개조 삼각형 수와 라이선스를 기록한다. 케니 선체를 바탕으로 한 **게임용 저폴리 재구성**으로서 실제 유물 복원품이나 검증된 고증 모델이라고 주장하지 않는다.
- 기존 등록기와 자동 회귀검사만 사용한다. `assets-registered.json`의 원본 해시, Roblox Universe 사용권한, Studio 실화면, 모바일 런타임, 게임 게시의 완료는 **각각 별도 확인**한다.
- 실제 렌더링 승인 전에는 항구·해전의 기존 안정 모델을 유지한다. 저장 키·능력치·보상·파이프라인 변경 없음.


## 2026-11-17 함종별 CC0 원본 선확보 및 개조 추가 4종 (파타마르·카디르가·코르벳·동인도선)

기존 저장소 `assets/naval/`에 등록된 **Kenney Pirate Kit** 원본 GLB를 GitHub에서 실제 바이너리로 다시 받아, 원본 메시·바이너리를 그대로 보존하면서 함종에 맞게 선체 비율, 돛, 갑판, 노, 대포 장식을 재구성했다. 상업 이용 및 수정 가능한 **CC0-1.0**. 공식 출처: https://kenney.nl/assets/pirate-kit

| 개조 모델 | 선확보 원본 | 핵심 변경 | 추가 삼각형 |
|---|---|---|---:|
| `naval/pattamar-custom.glb` | `naval/boat-sail-a.glb` | 파타마르 특유의 긴 삼각돛 2개, 기울어진 돛대, 선수돛, 해안 상선 갑판 | 728 |
| `naval/kadirga-custom.glb` | `naval/boat-row-large.glb` | 오스만 갤리선: 노 24개, 삼각돛 2개, 선수 돌격 장식, 전투 갑판 | 1,538 |
| `naval/corvette-custom.glb` | `naval/ship-pirate-small.glb` | 코르벳: 좁아진 선체, 사각돛·후방돛, 포문, 긴 선수 장대 | 1,204 |
| `naval/east_indiaman-custom.glb` | `naval/ship-pirate-large.glb` | 동인도선: 큰 화물창, 다중 사각돛, 높은 선미 선실, 측면 포문 2단 | 1,544 |

- 모델 옆의 `.glb.license.json`에 원본 Git SHA-1, 원본·개조본 SHA-256, 추가 메시, 출처를 각각 기록했다. 실제 선박 유물의 복원 모델이 아니라 게임용 저폴리 표현이다.
- 기존 자산 업로드 통로 `tools/mare-essentia-upload-assets.mjs`와 기존 회귀검사만 사용한다. 다른 임시 배포 경로 없음.
- 원본 GLB 검증과 자산 등록번호 확인은 별개다. **Roblox Studio 실화면·모바일 성능·체험 게시** 결과가 확보되기 전에는 항구/해전의 기존 시각 연결을 바꾸지 않는다.
| `relics/` | weapon-bomb.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/piratekit.html |
| `relics/` | weapon-cutlass.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/piratekit.html |
| `relics/` | weapon-doubleaxe.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/piratekit.html |
| `relics/` | weapon-pirate-pistol.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/piratekit.html |

## 2026-11-17 생성 원화 — 교역품 26종 2.5D 아이콘

- 제작: ChatGPT로 직접 제작한 게임용 교역품 단독 원화. 라이브러리 보관 원본에서 512×512 PNG로 최적화하고 실제 알파 0~255·네 모서리 투명·SHA-256을 검증했다.
- 출처: ChatGPT 라이브러리 `mare_goods_register_ready.zip`, `roblox_goods_ready.zip`, `glass_assets.zip`, `goods_wool_coal.zip` 및 각 원본 PNG. 모두 프로젝트 전용 원화(PROJECT_ORIGINAL_ART).
- 중복 원화는 품목마다 하나만 선택. 원화 파일명과 기존 Goods 품목 ID를 유지한다. 올리브는 게임 규칙이나 교역품을 새로 추가하지 않고 자산 등록만 수행한다.
- 기존 `owner-mare-essentia-assets.yml`과 `tools/mare-essentia-upload-assets.mjs`의 Image 등록 경로만 사용한다. 해시 승인: `assets/APPROVED_IMAGES.json`. 발급 자산 번호·체험 사용 권한: `assets-registered.json`. 등록·권한·실제 Studio 시각 검증을 구분한다.
- 게임의 거래 가격·보유량·보상·저장 키와 술 규제 제한을 변경하지 않는다.

| 품목 | 이미지 | 512px 바이트 | SHA-256 | 원본 출처 |
|---|---|---:|---|---|
| `amber` | `assets/goods/amber.png` | 441010 | `d69543990147f7d17127d91f8d3566f75d0165efbac1accee75e6312115eb8e5` | ChatGPT original; source in Library 호박 속에 보존된 곤충 클러스터.png |
| `cloth` | `assets/goods/cloth.png` | 616550 | `bc782769ac27211f1700f354d29b22e9df326fb89ed1f221fd6f6c7c4dc8afe2` | ChatGPT original; transparent master in Library cloth.png |
| `coal` | `assets/goods/coal.png` | 447687 | `5999345f16b92035b6eda05ff27097434f2d5d435e472565619719b183be1479` | ChatGPT original; transparent master in Library goods_wool_coal.zip |
| `cocoa` | `assets/goods/cocoa.png` | 396656 | `fca84bd21a350c435d231117ecdce860a18a934dced9df241bc9cd83772ce539` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `coffee` | `assets/goods/coffee.png` | 410951 | `ad4ff4c5924dcb2bf4066dd230d258cbd649dd5e392d0987f841902ad50db766` | ChatGPT 2.5D original; transparent master in Library mare_goods_register_ready.zip |
| `coral` | `assets/goods/coral.png` | 423746 | `a209c170a34310d7d4b225e84c89470c3b5b7e3b2add1b6b45b96591cc3b98a3` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `dates` | `assets/goods/dates.png` | 446007 | `1a34b064d329464f0d5597087f0bfd29d0c7b113744edd84b798bf0c2ef73fe4` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `fish` | `assets/goods/fish.png` | 563727 | `7c6d127b381f9f588793c99a5d9195557ea8f38036d0e2f2556a2bc88c4a50b6` | ChatGPT original; source in Library 신선한 생선과 얼음 나무 상자.png |
| `fur` | `assets/goods/fur.png` | 605411 | `1f0dc0106087fd1d2112d22b8f15b3c7b3b2fa79636e9783c48038842c59e7b8` | ChatGPT original; source in Library 모피 무역 화물 더미.png |
| `glass` | `assets/goods/glass.png` | 344870 | `9bbca10648b327ba15a85607fb8f15472c411d475ac38ca787688d3a6debc7f7` | ChatGPT original; transparent master in Library glass_assets.zip |
| `gold` | `assets/goods/gold.png` | 375035 | `a9a21bae451bc99e8427a15d341ecd97dc59a8a54c007c79c9650ec83c08be58` | ChatGPT 2.5D original; transparent master in Library mare_goods_register_ready.zip |
| `iron` | `assets/goods/iron.png` | 437288 | `b24e12ab32cfd17442acafca3880ce78126dcfbb88b52f13b1338c53abbc28b7` | ChatGPT original; transparent master in Library iron.png |
| `ivory` | `assets/goods/ivory.png` | 614353 | `1ea155c10c7441321563de162395df032f4bfb2279b1c66620189856552e9c28` | ChatGPT original; source in Library 상아 무역품과 정교한 조각품들.png |
| `olive` | `assets/goods/olive.png` | 290427 | `6ac6829c2a4ad4d0915c50a4ccd8a857cd4fdcf45b9dcff132b655fdaa9aedd6` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `olive_oil` | `assets/goods/olive_oil.png` | 243937 | `caeeeeb1ef358d64e3bc82c59bc5521672ddaa973430eb83ace28c5fdac297e1` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `pearls` | `assets/goods/pearls.png` | 406490 | `09b586647d59dfffa4056a9efd772ee21587869d3767b1c55214017f0c348ee7` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `pepper` | `assets/goods/pepper.png` | 412965 | `07dddb45b4ddf4915917e111a54a3c1d5819a0ee6ae710c84d35ef2c68c20bfd` | ChatGPT 2.5D original; transparent master in Library mare_goods_register_ready.zip |
| `porcelain` | `assets/goods/porcelain.png` | 296810 | `b619ba2d3eef65fbf87fda509f14f7eca2d8c28d7911b5a40d93a46d434f3576` | ChatGPT 2.5D original; transparent master in Library mare_goods_register_ready.zip |
| `saffron` | `assets/goods/saffron.png` | 509532 | `64ddd746be581a8328dc6ed9990a1a4709d95aae9c1f9fc6f29f261373315349` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `salt` | `assets/goods/salt.png` | 563774 | `b4d59bc67a4d2be16663a638af9c51cabf75220d51f571ea787f34c17dd66f5e` | ChatGPT original; transparent master in Library salt.png |
| `silk` | `assets/goods/silk.png` | 345074 | `b73a6d1e2d89f8243b722902b47d9b8f26252562c404a92adfc0e969d5dee338` | ChatGPT 2.5D original; transparent master in Library mare_goods_register_ready.zip |
| `spice` | `assets/goods/spice.png` | 328656 | `808a466a5378809b27c63755c69844bc200b57c5a7b4885325f5622c78965d33` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `sugar` | `assets/goods/sugar.png` | 255180 | `b8d383ec18e37285ea0787c3db21424f9a3dc0c5792987385229f3f449218b24` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `tea` | `assets/goods/tea.png` | 430825 | `3160f8725ca19eb40cdf7e5ddb46a2243a4d1877f5433b7d4a12f21e77be9871` | ChatGPT 2.5D original; transparent master in Library roblox_goods_ready.zip |
| `timber` | `assets/goods/timber.png` | 349595 | `295f531df80159e7f56751b534a424a21742cb1308a9ef74640f15a9c0f2b487` | ChatGPT 2.5D original; transparent master in Library mare_goods_register_ready.zip |
| `wool` | `assets/goods/wool.png` | 433722 | `29078ddc2686f85ec92356dcb47a29ee62483e216e7bd0ff92cf25d75b868b77` | ChatGPT original; transparent master in Library goods_wool_coal.zip |

## 2026-11-18 해상전투 원형 버튼 3종 (프로젝트 자체 원화)

- 원본: 사용자가 직접 선택한 ChatGPT 제작 항해 버튼 4종 시안 중 **배, 대포, 망원경** 3개. 검 아이콘은 사용하지 않음. 생성 시트 SHA-256: `4bc8c651846514490af7e38807f166f4f432225a0ea24a07d4684698ec80e24b`.
- 처리: 각 아이콘을 독립 512×512 투명 PNG로 분리·최적화. 라이선스 `PROJECT_ORIGINAL_ART`. 원본 모서리 알파 0 확인. 기존 `assets/APPROVED_IMAGES.json` 해시 승인 및 `tools/mare-essentia-upload-assets.mjs` Image 등록만 사용.
- 적용: `Menu/naval_skill`=함종 고유 스킬(E), `Menu/naval_fire`=포 사격(Q), `Menu/naval_speed`=가속/순항/정지. 등록 전에는 기존 문자 버튼이 표시되며 기존 전투 판정·쿨타임·가속 단계·저장키 변경 없음.

| 자산 키 | 파일 | SHA-256 | 크기 |
|---|---|---|---|
| `Menu/naval_skill` | `assets/icons/naval_skill.png` | `1ac3baa8fc3d21676e62d2699142ac560d6f69f2cfa3f8c8b9069edc5e8616e2` | 512×512 |
| `Menu/naval_fire` | `assets/icons/naval_fire.png` | `831f3e8eb98346071a141a1e46b7ae6418816b1a283135147896a8003481c811` | 512×512 |
| `Menu/naval_speed` | `assets/icons/naval_speed.png` | `aecdf9d4f72b6ef98becbf9b04f326b97c861178a88c442397a354d577017e98` | 512×512 |

실제 Roblox 자산 번호·Universe 사용 권한·Studio 화면 검증은 등록기 실행 결과와 별도로 확인한다.

## 2026-11-18 지상 탐험 전투 원형 버튼 3종 (프로젝트 자체 원화)

- 사용자 승인 ChatGPT 원화 3종을 각각 독립 512×512 투명 배경 PNG로 저장했다. 네 모서리 알파 0, 개별 SHA-256 검수. 라이선스 `PROJECT_ORIGINAL_ART`.
- `Menu/field_attack`=공격(쌍검), `Menu/field_dodge`=회피(질주), `Menu/field_weapon`=주·보조 무기 교체(도끼/활). 기존 메뉴 원화 승인·Open Cloud Image 등록 통로를 사용한다.
- 3개는 오른쪽 하단 공격→왼쪽 회피→상단 교체 반원형으로 배치한다. 등록 전에는 기존 공용 아이콘 또는 문자 버튼이 남는다.
- 원화 교체 외에 자동강타 5명중, 피해, 무기선택 2개, 회피 무적, 숙련·체력·저장·입력 규칙은 변경하지 않는다.

| 자산 키 | 파일 | SHA-256 | 크기 |
|---|---|---|---|
| `Menu/field_attack` | `assets/icons/field_attack.png` | `3a49dddb976f67a4c0e60d2ab1a0fbc8908430244ce2675276c217df6494af9c` | 512×512 |
| `Menu/field_dodge` | `assets/icons/field_dodge.png` | `27e4f2138be3b10b63a58a2dc0a694283c1408f7460d2c512d59a5565db4027d` | 512×512 |
| `Menu/field_weapon` | `assets/icons/field_weapon.png` | `b27cef0c696dc459ef78d57c9dee8b6618827e7f2610f9416619e4444fbb1b7b` | 512×512 |
| `Menu/field_ultimate` | `assets/icons/field_ultimate.png` | `0593b3f3b0a6daa85bc6dec37b119574859ee5be1a7b802d00c5b643ed75ea64` | 512×512 |

`field_ultimate`는 이 프로젝트의 신규 독립 원화(PROJECT_ORIGINAL_ART). 원본 `assets/icons/src/field_ultimate.svg`에서 512px 투명 PNG로 렌더링한 황동 테두리·석류색 법랑·검 문양이며, 외부 그림이나 기존 전투 버튼의 재착색물을 사용하지 않았다.

로블록스 자산번호·Universe 사용 권한·Studio 표시 여부는 정식 등록/배포 결과로 별도 확인한다.

## 2026-11-18 실제 제작 3D 머리·액세서리 11종

- 기존 머리 GLB 복제가 아닌 독립 제작 GLB 2.0 메시: 머리 6종·액세서리 5종.
- 제작자: Mare Essentia / GPT-6. 프로젝트에서 직접 제작한 기하구조와 원본 PBR 재질. CC0-1.0으로 무상 이용·수정 가능.
- 파일마다 `.glb.license.json`에 원본 Git 바이너리 SHA-1, 정점·삼각형·부분 수 기록. 기존 R15 관절·세이브·전투 및 게임 수치 불변.
- 소스 제작/보관과 Roblox 실제 등록/권한 확인/캐릭터 장착/모바일 화면 검증은 구분해야 한다. 등록이 확인되기 전 임의 자산 ID 연결 금지.

| 3D 원본 | 삼각형 |
|---|---:|
| `people/hair_braided_crown.glb` | 5112 |
| `people/hair_low_bun.glb` | 2536 |
| `people/hair_sailor_ponytail.glb` | 3432 |
| `people/hair_side_braid.glb` | 1864 |
| `people/hair_shoulder_waves.glb` | 5280 |
| `people/hair_court_curls.glb` | 3712 |
| `people/acc_sailor_headband.glb` | 1848 |
| `people/acc_pearl_hairpin.glb` | 1344 |
| `people/acc_ribbon_bow.glb` | 728 |
| `people/acc_feather_hat.glb` | 7696 |
| `people/acc_guild_badge.glb` | 1520 |

## 2026-11-18 직접 제작 정밀 입체 복식 9종

- 기존 R15 인물의 관절·저장·전투를 유지하면서 옷깃·실물 단추·자수·주머니·금속 버클·박음질 등 실루엣을 추가하기 위해 독립 GLB 9종 제작.
- 원본 위치: `assets/people/outfit_*.glb`; 개별 원본 증빙: `outfit_*.glb.license.json`. 제작자 Mare Essentia / GPT-6, 무료 CC0-1.0, 원본 Git 바이너리 SHA-1, 실제 정점·삼각형·부분 개수 기록.
- 16종 직업별 남녀 복식에서 시기(1500~1799년)/서유럽 문화권을 검사하고, 모바일에는 2종·PC에는 4종의 상세 복식 메시만 표시. 동료 출신 국적을 외형 전용 문화권으로 전달.
- 모델 업로드·사용권 확인은 기존 로블록스 자산 등록 경로를 사용. 실제 Studio 착용·부착 크기·관절·모바일 렌더 검증 전에는 품질 인증 미완료.
| `materials/` | Beige Wall 001: Color/NormalGL/Roughness 1K | Dimitrios Savva·Rico Cilliers / CC0 | https://polyhaven.com/a/beige_wall_001 |
| `materials/` | Weathered Brown Planks: Color/NormalGL/Roughness 1K | Dimitrios Savva·Rico Cilliers / CC0 | https://polyhaven.com/a/weathered_brown_planks |
| `materials/` | PavingStones150: Color/NormalGL/Roughness 1K | ambientCG / CC0 | https://ambientcg.com/view?id=PavingStones150 |


## 2026-11-19 ChatGPT 워크 교역품 원화 66종 (프로젝트 자체 원화)

- 원본: 2026-11-18 저녁~11-19 초반 ChatGPT Library Work에서 소유자 지시로 생성한 교역품 PNG. 소유자 직접 게임 사용 승인.
- Git 소스: `assets/goods/<id>.png`, 각각 512×512 RGBA, 완전 투명 알파를 포함. 정식 로블록스 `Image` 자산으로만 등록.
- 권리: `PROJECT_ORIGINAL_ART`; 외부 사진/브랜드/유료 에셋 미사용. 승인 해시는 `assets/APPROVED_IMAGES.json`과 동일.
- 대상: 기존 항구 교역 원품 30종과 기존 생산/지역 브랜드 교역품 36종. 기존 상품 ID/가격/저장 구조는 변경하지 않는다.
- 보류: 주류 묘사 16종 및 기존 상품 ID가 없는 보석 개별 시안 5종. 실물 표시/게임 배포는 로블록스 권한·QA 뒤 확인.

| 교역품 이미지 | SHA-256 |
|---|---|
| `b_amsterdam_aged_cheese.png` | `0dbb3a7e7327bb45a422c0c96c4c1d15c6e8cbee60dfd2abcd2236f0bef39851` |
| `b_batavia_tea_cure.png` | `b41d2965ed19ff385b0f1fc7c65b1ba692e35044b26978646b11d4f6ff6bbaee` |
| `b_busan_ginseng_medicine.png` | `01f194519a7483772a1bf80f90d6c698810605d007f0c9959ca6e74ae443b787` |
| `b_calicut_cloth_cotton.png` | `c6db201151f7c4004408e68f01a86fecb4fa894d8040357448d51020d0202d0d` |
| `b_goa_spice_blend.png` | `82d2656ca1143f3f8da604735ef2425d94151ff663f0556e5cbe4ac76935ae31` |
| `b_london_cloth_wool.png` | `ae3e553296e0a63e9f72dae49e93b655354fa6c2e5b0cc238c226006b94e2250` |
| `b_nagasaki_smelt_copper.png` | `489a1facf0f6a9bf500b0c6b3652e15b4f7bd96c07eb1c5d2a8286b0d12f0640` |
| `b_seville_leather.png` | `94628a4a61be5cfb8b634549eaa0ba826ad75090db066e6cb4e5db3aaa7645a8` |
| `b_venice_fine_glass.png` | `89c6ef9f71579c988ec5c8963787ef8e5a53da636b1ba3a0a3ef2ae1fcb942a9` |
| `brazilwood.png` | `6b524348e3c7d8d38214b4c8620f608be229fd21e98dc6ab3ffc775c7cfa3bc4` |
| `cheese.png` | `129a421df2e52a1e426796ef3dcad2861c3e7fc1165b61a423f954615d952461` |
| `cloth.png` | `ea9ee94411127db9d4a9dfde2d9759dbab17162e331abc55898bac16c3365b27` |
| `coffee.png` | `3566e3477dd0b7daafae9e858b36f7de54922fb5d6bb0a06d82a9a8f08f45c9a` |
| `copper.png` | `3266d6bba4dba36bf930436629117b33617c8a7dcf71033647e5c11034eb3990` |
| `cotton.png` | `5f8fef6c9750dbb28594ae59adced41f0169cba2fbd3ff8a1ef12c4bf7c52f63` |
| `ebony.png` | `778157f7cbf3c0d4cea56c387abc6b1c63e5817ee67c2c7b62b169010c994511` |
| `fish.png` | `ae55b8de4d49f9113d666a7ea3d2d4b5e3774fd927062e936d7a91e050ab75e5` |
| `fur.png` | `2772d6bf6493b2a669f980194e99de7825a53e51a313e58f24f8bf3a7a595d7c` |
| `gems.png` | `30d43e13297a44ad06017a6610511cc795c2566b37fb2eb1e69b945e14da9d80` |
| `ginseng.png` | `7bd23d480fb9529148d2f0a5221c4157ba06f71d931fddaef957e8fb9261a2f0` |
| `glass.png` | `d748cfba8cebd4d662d132b1a8a852989042eab4f212a3bc0dd353e7c45f72fc` |
| `indigo.png` | `62787d2a2afd7eb2dcf90be3fb889e08cc6db1e7646fe1e5404a8712b4a96cf6` |
| `ivory.png` | `a183f17fdd6db6ebeab23daae24ea869978272537a71f891cbc558d334351fc3` |
| `jade.png` | `0842cee328c76f2337bffdf589739cff36d9a76bbcaeb48ff7ced152b94dd9d3` |
| `kauri.png` | `ab24b419bcdd0114632d0905d05206c830e421c243302c7646c7ee7d195a7af6` |
| `leather.png` | `343ff51528c73c5015b166c2f21c551ea28224c3a4c6027186b0aa6d6f21780b` |
| `logwood.png` | `6bc38492e744eb45f1280a1e727a06d816be573eb63b891cb0df461095788881` |
| `mahogany.png` | `6ded7fba64f5fdc508a5a616951a78534ac328cb675d717bcca1a081eb5a9b1f` |
| `maize.png` | `0ab6631904adb763f68ea84f5b0741c80477dd944c9d19387b0d01024bdb04a4` |
| `marble.png` | `67d8b5a73a30568ec1b766becd96909fdabde558021ddbad4c54ab33c26ed564` |
| `p_aged_cheese.png` | `101f3271ea6994c0b45f9a00083ee08f51daade093cb0757395fdd2cd5b280b1` |
| `p_amber_craft.png` | `4524a2c665ef6e8b7b7474ba8d744f1be637a55ce36b9faf0be0cba12b290d40` |
| `p_cloth_cotton.png` | `f9a34cf8dcc1136d16e1d60fdd30f3960a3d028dff0a4c4a0c66b4a2fc2634b6` |
| `p_cloth_wool.png` | `34ef63c892a3c2c99015e940388aac5fe2d7fee5b4f1b16e78dc143816ffe21f` |
| `p_dye.png` | `9e9b2e3a2f0bee7d8d6749cf23ddabd72c17ff4ac0057f1ad97b10907eb00d6e` |
| `p_fertilizer.png` | `798ef7fb10a3d3903810e70d5c117bdf50716e4ff78e4a75eb5040babb60763c` |
| `p_fine_glass.png` | `a3922653e65b1f0f3501851c2555033bbd740a68f29ecbd91e969dca1b5afbec` |
| `p_fine_wood.png` | `132a3e8d99b7460e513cd0ccb8ee7adb956bd372b4ac775073556c1c4a94dc9b` |
| `p_fish_cure.png` | `540b6f2152b6ffb9a2b85741800f3baafab640165635e1b69cc98bb9fb76586e` |
| `p_fur_goods.png` | `0508117ffb41a63c0208e0df1c5d6134df8cc9eb74034905324b44a272db2752` |
| `p_ginseng_medicine.png` | `becd74567fabe169993f7cf68a15a407a12324d3887e73e86f29455dc5453e46` |
| `p_glass.png` | `b95ffbedc9a56202585d283196964edab1b145784a0072f48182061068075d48` |
| `p_gunpowder.png` | `797eee46e624a2ec5240143e759f0015b6c3d3e8f16e546b99c8252ae8050020` |
| `p_ivory_carving.png` | `c5d21e625da5ac815601b0afc4c4589a9c0281d6a16e932e9b90b5d8c68b9729` |
| `p_jewelry.png` | `072a352354b384effba5c5a75405ff75ddc8e9dcc4bf3ca0d3f2f5dd90299090` |
| `p_leather.png` | `ef704aa844f891614535e0c89f2f7452b4ad14d0a353240e1fc1fadb4729b3d0` |
| `p_marble_carving.png` | `ded569cbfaf836eed1fc26afb5d9012a8a73ae44a7de8d2331f0b3cfdbb9b7c3` |
| `p_olive.png` | `208ae6738561e48619545839ac852879397c0645e94b55f2c13ce137152f787e` |
| `p_perfume.png` | `57c7ee24b400e3f54223fda2e8a5c775bf669eaf9babd1cf432dd27c2b35f4ba` |
| `p_resin.png` | `c32037f48024d127ba470e9c5b26a1b3f3fc08d12365dbaf10f0e975bdc6d8b1` |
| `p_silver_coin.png` | `2605f74f08d06b5672eace74cbe53c6acfbd1fcde4bacd348ec5457bcf76112d` |
| `p_smelt_copper.png` | `e92eaee9e9a6a05b6d78468a568225d85cf338231d05003bb0842a312351e79f` |
| `p_smelt_iron.png` | `fc18da7ad50f0e2b0d5b5d565a7c2cda889bda9d58da22a0e3f8c6d74e97bbe9` |
| `p_spice_blend.png` | `d16de6568668a457959e97ac712b00835f6dbd876df30fef7943f089fe7f7610` |
| `p_tea_cure.png` | `5bd1f5e1a32935e9b94b2e2dadef11aef98099a1c25ca32b15b50a71aa0fd61d` |
| `p_timber_plank.png` | `0cb3f0e26e5a08600d29087366428c43ae58e15a756fcb16677727ddc3915fe2` |
| `p_whale_oil.png` | `83a8e4fd0ca503ec07d103cf14543039c4f67aaf13cf27b062a1aff94cb365cd` |
| `palm_oil.png` | `9b46820f462df7d4c6b972b103f6cb9804f48671d581b803cfed5ed95c56acb6` |
| `pearl_shell.png` | `7255f3d25b99ab423e6c69024c8916233167f138c0e574f1cec24ace589c2f1b` |
| `rice.png` | `af0025b8829db2b72e4ddd6534be0b4b4f86bea358b144b1f1fc9e8ac69192b4` |
| `sandalwood.png` | `8ddda83748370e13b1a70041ad0ace5c0eda09ab5f5819f04af92cb7b7cfd88e` |
| `sandalwood_hi.png` | `58a2748494bbaae85673481eabe7e79bce65f7fbd07555063c34ffd16c4cb6ba` |
| `silver.png` | `6d504fb815e5863ad8c9734cf0c087c5f4c8343024ef71dbd3ca454d9bc4c31d` |
| `spice.png` | `559de65e3cc3436a851483911c463a60fc8ccf5e3c6b4a5f0499a44813f4e9ba` |
| `timber.png` | `0765c93f26388e40421a8158fd1c84e59bebd224b78e5ceb6df22d311fca49b7` |
| `wool.png` | `e32e2c7afb61fe3f0fda4a76c6309e68ed8072dd190571b5d9f81ee31f70b446` |


## 2026-11-19 카드배틀 UI 원화 18종

- 출처: 사용자가 오늘 ChatGPT 라이브러리에 제작·보관한 전투 UI 원본(6지역 프레임·고전 버튼·점수판·아이콘·양피지·승무패 장식).
- 작업: 기존 사용자 원화에서 프레임/버튼/점수판/아이콘을 개별 투명 PNG로 분리 및 화면 크기 최적화. 신규 제작이나 외부 구매 없음. 각 해시는 `assets/APPROVED_IMAGES.json`, 등록 파일은 `assets/cardart/ui_*.png`.
- 적용: 기존 `NavalBattle.luau`, `DeckBuilder.luau`, `CardGallery.luau` 화면만 개선. 보상·전투 판정·덱 저장·기존 자산은 보존.
- 로블록스 실제 게시 및 모바일 런타임 표시 검증은 별개로 실시.

## 중립 카드 손오공 원화

- `CardArt/lo_51`: 프로젝트용 ChatGPT 생성 원화 「절벽에 강림한 손오공(1)」. 피·혈흔, 글자, 카드 테두리 없이 단일 장면임을 시각 확인. `PROJECT_ORIGINAL_ART`.
- 원본 PNG SHA-256: `b496d91ffb0710fd45b06ac006e152ddfde72d4aacf857e8e32a0bc7f0457820`. 등록용 1200×900 JPEG SHA-256: `e37e8ff856eba052618d448e26c773b21a01cdc5219b25364bea7db07121fae3`.

## 2026-11-19 전투 카드 원화

- 프로젝트용 ChatGPT 생성 원화. 카드 틀이나 글자가 없는 단일 장면을 시각 검수. `PROJECT_ORIGINAL_ART`.
- `CardArt/eu_36` 잔 다르크. 원본 PNG SHA-256 `1fc95a470493f802a982368b2924e40790a2dbe21281512f65c6be1df10be109`. 등록용 900×1200 JPEG SHA-256 `ee389a479d9e2f9b91a09cb1c71e5a5bf3bdf5332781e91d398e9716f15661ac`.
- `CardArt/ea_43` 도쿠가와 이에야스. 원본 PNG SHA-256 `ed37666de7221183d08d381b50ee8093e9fef06d25cac4fe18acf0d16cd72f72`. 등록용 900×1200 JPEG SHA-256 `9f3a6e9f0654c131ed059749296e886f0ec9fc36d1c07599eadc49b5765ed017`.
- `CardArt/lo_52` 저팔계. 원본 PNG SHA-256 `43210e17f8b5f72dcff9febee8e5139aa88bab41654227ca745d88cb3cf0f47b`. 등록용 1200×900 JPEG SHA-256 `d6bfa871bd7f818fd6d8e5701198d46c1dc4f1de3b529237d6ba70e1e27ad94b`.
- `CardArt/lo_60` 삼장법사. 손오공·저팔계 카드 원화를 시각 참고한 프로젝트용 ChatGPT 생성 원화, `PROJECT_ORIGINAL_ART`. 원본 PNG SHA-256 `3d957d2ce59d984f744974d7e2d3f4d986890628f4b42d1c01ec39283dd6cafd`. 등록용 1200×900 JPEG SHA-256 `07e64a2eda276542fc5c27ffcea1617f3d146ec77a9ead36fa612e0bc26c625e`.

## 해상 작전실

- `ui_ops_chart.png`: 프로젝트용 생성 원화 「촛불빛 제독 책상과 해도」. 화면 글자와 조작 요소를 분리한다.
- `ui_ops_formation.png`, `ui_ops_vault.png`, `ui_ops_depart.png`: 프로젝트용 생성 원화 「황금 테두리 해군 패널 3종」에서 각각 분리한 투명 그림.
- 이용 조건: `PROJECT_ORIGINAL_ART`. 배포용 그림의 해시는 `APPROVED_IMAGES.json`에 기록한다.

- `ui_fleet_table.png`: 자체 생성 해상 함대 편성 배경. 청록색 천과 비스듬한 나무 책상, 왼쪽에서 들어오는 햇빛을 표현했다. `PROJECT_ORIGINAL_ART`. 원본 SHA-256: `e54ca21780477b2d4ce935e13ad1c232a41a266837b83b8cab300a8a9fcccc25`.

- `ui_departure_practice.png`, `ui_departure_duel.png`: 프로젝트용 출항 준비 시안에서 제작한 연습 항구와 대결 함대 원화. `PROJECT_ORIGINAL_ART`. 원본 SHA-256: `7fd63f8267e99ee86962ee9d9c9b2cfd117362bb5790b073e84bb0efaed6d094`.

- `ui_battle_dawn.png`: 카드 전투판용 자체 제작 새벽 바다 원화. `PROJECT_ORIGINAL_ART`. 원본 SHA-256: `a22b1bf46bfe1de17219b0343f97272b48091b80c03ba80db9c511cf083699ef`.

- `ui_card_vault_album.png`: 카드 보관소용 자체 제작 가죽 장부 배경. `PROJECT_ORIGINAL_ART`. 원본 SHA-256: `0416e6eb9723472c742a1be1661c338d2d2d514ea601cf6203b22ffb3b8a38b7`.

## 2026-11-22 지상전 구릉·숲 보강 원본 (추가 3개)

기존 무료 Kenney Nature Kit 2.1(CC0-1.0)에서 기존 내부 폴더에 없는 GLB 세 개를 별도로 확보했다.
원본 공급: https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit (Kenney Nature Kit GLB 자체 포함 메시).
공식 원작·라이선스: https://kenney.nl/assets/nature-kit (CC0 1.0).
원본 Git blob SHA-1과 내부로 복사한 바이너리 blob SHA-1이 동일함을 검증했다.

| 기존 내부 경로 | 원본 Git blob SHA-1 | 목적 |
|---|---|---|
| `assets/terrain/tree-detailed.glb` | `fb9d3a9b6d3b5dac19a6dbfd5c617ae07bab74b6` | 숲 지역 수관·나무 다양화 |
| `assets/terrain/tree-pinedefaultb.glb` | `c0d4020f3ea4453801daca882314ee02cd155f3d` | 북방 소나무 군락 |
| `assets/terrain/rock-largea.glb` | `3df13f56ceaa9da68e02a55e60a6961a33499d42` | 경사·암석 장식 |

원본은 수정하지 않았다. `FieldScene.luau`는 등록된 기존 나무·바위로 우선 렌더링하고,
위 3종은 기존 Open Cloud 등록기가 실물 모델 ID와 사용 권한을 발급한 뒤에만 선택한다.
**내부 Git 확보와 Roblox 업로드/Studio 표시/정식 게시 완료는 별개다.**

## 2026-11-22 추가 확보: 지상전·해상전 실물 입체감 8종

- 공식 팩: Kenney Nature Kit, CC0 1.0 — https://kenney.nl/assets/nature-kit
- 고정 원본 Git 저장소: https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit
- 기존 `assets/terrain/`에 원본 바이너리로 보관. 공개 원본과 내부 Git blob SHA-1 전수 일치(8/8). 원본을 바꾸지 않았고 임시 파츠·새 폴더·유료 에셋 없음.
- 참고 게임: Valheim의 지형별 고저차·생물군계 단차와 Sea of Thieves의 해안 윤곽·포말 깊이감 (게임 파일·시각물 복제 아님).

| 원본 파일 (`assets/terrain/`) | Git blob SHA-1 | 활용 |
|---|---|---|
| `cliff-large-rock.glb` | `0961d9bfdd7b952d152b8280f7d8d81b95828362` | 원거리 절벽 |
| `cliff-blockslope-rock.glb` | `3536237912d55b87a3ccd009ad2aa7b6b4311b96` | 자연 경사면 |
| `cliff-top-rock.glb` | `11b06ca857b860dc94696daff39685405616a88d` | 절벽 상단 단차 |
| `plant-bushdetailed.glb` | `77b9ff8e77d4b0d7a39918c5edb52629a0ea01db` | 숲 하층 관목 |
| `grass-large.glb` | `546a089b2a0e8f6d42ed948bad396e5169ef7c14` | 풀 군락 |
| `rock-tallc.glb` | `8f3c255ad7fab4bde714b71e90cf67733a58aa37` | 높은 바위 |
| `tree-pinetalla-detailed.glb` | `04b215870fabdfb428636dad8514224ab64489bf` | 북방 고목 |
| `ground-pathrocks.glb` | `6a66adf9652b80eb19de76aa6b991d438123dff0` | 암석 산길 |

게임 코드 `FieldScene.luau`는 구릉 윤곽 및 수목·암석·관목 모델의 지면 접지에 사용하고,
`NavalBattle.luau`는 실물 해안 절벽·바다 포말 연출에 사용한다.
Roblox 등록 번호와 Universe 사용 권한은 기존 `owner-mare-essentia-assets.yml`/정식 등록기가 별도로 확인한다.
**GitHub 원본 확보와 Roblox 원본 업로드, Studio 실제 보임 및 최종 게임 게시 증거는 각각 독립 검증 대상이다.**

## 2026-11-22 입체감 3차 자연 원본 10종

- 공식 원작·권리: [Kenney Nature Kit](https://kenney.nl/assets/nature-kit), **CC0 1.0**.
- 원본 Git 경로: [Hidencod/tge-assets Nature Kit](https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit).
- 아래 원본은 `assets/terrain/` 내부에 GLB 바이너리 그대로 확보했다. 외부 원본 Git blob SHA-1과 내부 복사본 해시 10/10 일치.
- 참고 방식: 원신의 전경·중경·원경 구도, 씨 오브 시브즈의 파도 포말·선박 항적·해안 실루엣. 타 게임 에셋 복사 없음.

| `assets/terrain/` 파일 | 원본 Git SHA-1 | 활용 |
|---|---|---|
| `tree-detailed-fall.glb` | `1d39f5584e2ae459c2b812b1cb7f91349dc46de0` | 가을 수관 |
| `tree-oak-dark.glb` | `84a0b4364de35b0c2056aea0d8a1de1b3300e167` | 그늘 숲 |
| `tree-pinetallb-detailed.glb` | `31a663c2bc895b34564ee1bae8699d46cca93231` | 북방 소나무 실루엣 |
| `plant-bushlarge.glb` | `6ca5d5cb789507ee647c969b7bd8e6d2c4526b8b` | 전경 수풀 |
| `rock-talli.glb` | `a8e2a0670e2bd60fdb548cd6684df42af1c8f5b7` | 바위 기둥 |
| `cliff-cornerlarge-rock.glb` | `49300019c18ffdfabd181b674a1c297dc6278c24` | 바다 돌출 해안 |
| `ground-riverrocks.glb` | `fd64e00165a23742a17de9b59832f88fefbd8b1b` | 시냇물 암반 |
| `cliff-waterfall-stone.glb` | `09c790a07b93c09cab0dd34a4e928cc042c79867` | 폭포 절벽 |
| `tree-palmdetailedtall.glb` | `4b8a5138d0cad20ae512c914caa9854df3954b5a` | 열대 야자수 |
| `cliff-blockdiagonal-rock.glb` | `d5573d35456d0d1a545004a9297aa8664c5992e6` | 대각 협곡 경사 |

Roblox 등록은 정식 `owner-mare-essentia-assets.yml`만 사용하며, 자산 ID·체험 사용 권한 검증 후에만 게임에서 사용한다.
원본 확보와 게임 게시·실제 Studio 화면·모바일 성능 검증은 각각 별개다.

## 2026-11-22 입체감 4차 실물 하천·해안·수관 원본 8종

- 공식 제작/사용 허가: **Kenney Nature Kit — CC0 1.0**, https://kenney.nl/assets/nature-kit
- 외부 원본: https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit
- 기존 `assets/terrain/` 폴더에 원본 GLB를 수정하지 않고 저장. 외부/내부 Git 바이너리 blob SHA-1 **8/8 일치**.
- 연출 참고: 개활지-그늘-수면 순의 공간 원근 배치와 선명한 연안 지형 실루엣. 타 게임 에셋 자체는 복제하지 않음.

| `assets/terrain/` 원본 | SHA-1 | 용도 |
|---|---|---|
| `cliff-large-stone.glb` | `e93d0635a9bc566f5a13843f9ef1f9df09c5437c` | 빙하·고지대 밝은 암벽 |
| `cliff-cornerlarge-stone.glb` | `5f73fd650e8c63d9f943a0846c8f805156e8eca3` | 해안 절벽 코너 |
| `ground-riverbendbank.glb` | `3493554fdeeec1c8409478d7e61c0e0338a31556` | 강이 굽이치는 가장자리 |
| `ground-riverside.glb` | `7fb71bbd881c3a1b5c5c540a4c139ef2963877f7` | 습지/호수 물가 |
| `plant-bushsmall.glb` | `de5e7840512f0ca9d465eab5bc7c078bf1d613b0` | 근경 수풀 |
| `grass-leafslarge.glb` | `662b40110f7f45ae508632dce3e8f69e45bd27a9` | 풀잎 군락 |
| `tree-oak-fall.glb` | `b14f0de44be30815bfeb91026f41869160cc22ce` | 가을 참나무 |
| `tree-palmbend.glb` | `f1ce81e92c48c980fca2de9f0605702e415efb30` | 구부러진 열대 야자 |

실제 Roblox 모델 사용은 기존 정식 등록 워크플로가 ID와 Universe 권한을 승인한 다음에만 한다.

## 2026-11-22 입체 지형 4차 CC0 자연 모델 8종

- 원본: [Kenney Nature Kit](https://kenney.nl/assets/nature-kit), CC0 1.0, 유료 또는 출처 불명 없음.
- 검증 원본: [Hidencod Nature Kit](https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit).
- 기존 `assets/terrain/`에 GLB 원본 바이너리 보존. 원본 Git blob SHA-1 / 내부 해시 **8/8 일치**.
- 구현 구도: 근경 풀→중경 나무→원경 능선, 굽은 해안 안쪽 암석과 강기슭. 특정 게임의 모델·이미지 복제 없음.

| 원본 파일 | 원본 Git blob SHA-1 | 용도 |
|---|---|---|
| `terrain/tree-plateau.glb` | `f71ffc832f57211786833401e5e5a980f3b9188e` | 고지 숲 수관 |
| `terrain/tree-pinetallc-detailed.glb` | `db0568ca14d97917aa0c0fccc17f8feddb0e21e4` | 능선 침엽수 |
| `terrain/plant-flattall.glb` | `892506b42f756ce42a0c0d7dbdadd8c29c07ecc0` | 전경 풀 |
| `terrain/cliff-cornerinnerlarge-rock.glb` | `eb7e85430f5a74a1405bfaea14ed1da062a65046` | 해안 안쪽 굴곡 |
| `terrain/cliff-cornertop-rock.glb` | `2d6be6c8feb0c42d697d48d888fd0c45e996865f` | 절벽 위턱 |
| `terrain/ground-riverbendbank.glb` | `3493554fdeeec1c8409478d7e61c0e0338a31556` | 강 굽이 둑 |
| `terrain/rock-largec.glb` | `2cdf83e8a9e681a0b1c6aef4d9933d772d3ebc65` | 해안 큰 암석 |
| `terrain/tree-palmbend.glb` | `f1ce81e92c48c980fca2de9f0605702e415efb30` | 열대 해안 야자수 |

로블록스 실제 Model 업로드/Universe 권한 부여/AssetIds 정합성은 기존 등록 워크플로에서 독립 확인하고, 그 이후 기존 필드·해상전 함수가 해당 자산만 사용한다.

## 2026-11-22 5차 입체 자연 원본 8종

- 공식 원작: [Kenney Nature Kit](https://kenney.nl/assets/nature-kit), CC0 1.0, 상업 이용·변경 허용.
- 원본 보관처: [Hidencod/tge-assets Nature Kit](https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit).
- 아래 GLB는 내부 `assets/terrain/`에 바이트 그대로 복사. 공개 원본 Git blob SHA-1과 내부 Git blob **8/8 일치**. 유료/저작권 불명 모델 없음.
- 발헤임의 생물군계 고저차와 씨 오브 시브즈의 암석 섬 윤곽을 구도 참고만 했고, 게임 파일/그림을 복제하지 않았음.

| 원본 파일 (`assets/terrain/`) | 원본 SHA-1 | 의도 |
|---|---|---|
| `tree-tall.glb` | `183c2bd2b4f8fdaaceb94523bcb233132307287f` | 높은 전경 나무 |
| `tree-thin.glb` | `3e959e80ae2a1cf518036005713bf6067cdfc2bb` | 가느다란 먼 수목 |
| `plant-bushlargetriangle.glb` | `624f5c46e9edd7a7c413ffe621250968be250393` | 사선 수풀 |
| `cliff-diagonal-rock.glb` | `5c02a7c3c6682dce820f68188958a66d6c9295f1` | 사선 절벽 |
| `cliff-cornerinnertop-rock.glb` | `5a39c65292bcf803a53053069b282a13a49a43de` | 협곡 높은 꺾임 |
| `rock-talld.glb` | `1051df6526955c0e9185c3e666fc952ad9d97a9c` | 날카로운 바위 기둥 |
| `ground-pathbend.glb` | `f1f3da1463157dbb3c73ae82e1e386d9fe42e6e9` | 휘어지는 돌길 |
| `tree-tall-fall.glb` | `3851f9d49b5ff496ded56cddef6f23351b6fbc02` | 가을 키 큰 나무 |

모델 사용은 기존 로블록스 등록기의 실제 AssetIds·체험 권한 승인을 받아야 하며 미승인 모델은 대체 도형으로 채우지 않는다.
| `terrain/` | kenney_mushroom_red.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_rock_largeB.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_tree_fat.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_grass_leafs.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_ground_pathCorner.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_ground_riverCorner.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_log_stackLarge.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_mushroom_redGroup.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_mushroom_tanGroup.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_path_stoneCircle.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_plant_bushTriangle.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_rock_largeD.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_rock_smallFlatA.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_rock_tallE.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_stone_largeB.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_stone_smallFlatA.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_stump_old.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_stump_roundDetailed.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_tree_defaultDark.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_tree_palmShort.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |
| `terrain/` | kenney_tree_pinetallD_detailed.glb | Kenney · CC0-1.0 | https://kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip |


## 2026-11-23 지상·해상 배경 3층 원근 CC0 원본 19종

- **실물 원본:** Kenney Nature Kit, 공식 출처 https://kenney.nl/assets/nature-kit (CC0-1.0; 무료 상업 이용 가능).
- **동일 바이너리 확보:** https://github.com/Hidencod/tge-assets/tree/main/packs/nature-kit (자체 텍스처 포함 GLB). 원본 Git blob SHA와 저장소 Git blob SHA가 19종 전부 일치하고 GLB 서명·크기도 검증했다.
- 기존 `assets/terrain/`와 기존 자산 등록기만 사용하며, 미등록 모델은 기존 화면에 강제 적용하지 않는다. 용도는 지상 절벽·언덕·강·흙길·계절 숲, 해상 절벽·섬·원근층이다.
- **정확한 상태: SOURCE_DOWNLOADED_HASH_VERIFIED.** 외부 파일 확보는 Roblox Model 생성, Universe 사용권한, 실제 게임 표시, 게임 게시 또는 모바일 검증 완료를 뜻하지 않는다. 기존 `owner-mare-essentia-assets.yml` → `mare-essentia-upload-assets.mjs`로 자산 ID/게임 권한 확인 후 기존 `AssetIds.luau`에 올라온 자산만 사용한다.

| 보관 파일 | 바이트 | 원본/보관 Git SHA |
|---|---:|---|
| `terrain/cliff-blockcave-rock.glb` | 5432 | `d6e8c3fc146c406f1af16cf35d35cf665bbab1e3` |
| `terrain/cliff-blockhalf-rock.glb` | 2788 | `d62eb0d35fc942b12e504be856e07219be7a81dd` |
| `terrain/cliff-blockslopewalls-rock.glb` | 8900 | `6a2c4c16486c387ad41f7d655527972b55428f2e` |
| `terrain/cliff-cave-stone.glb` | 5484 | `0325f4557bec25dbca12da66ba737de0aedd2488` |
| `terrain/cliff-cornerinnertop-stone.glb` | 7612 | `53c7922ab0b85b5f57393d6a53c8661c182c2568` |
| `terrain/cliff-stepscorner-rock.glb` | 17544 | `2ad3ed8ea2858e2adec6b970cf19479bbfef66f5` |
| `terrain/cliff-topdiagonal-rock.glb` | 6220 | `2c647bce59d89de5d68ad7373afd7533f2bb37ea` |
| `terrain/cliff-waterfalltop-stone.glb` | 7508 | `14f125fc81bb45eb7038d0a5c2769ac1947cf2e4` |
| `terrain/platform-grass.glb` | 12568 | `3c81d0f7307bb4061c35c76a7dc0325608668d2a` |
| `terrain/platform-stone.glb` | 13632 | `be429454801c6e6d72ed1c0d35226606004f1c78` |
| `terrain/ground-pathcorner.glb` | 3532 | `2f9cb73793a2d3ecfd2fe2d98bd037074d28580a` |
| `terrain/ground-pathcross.glb` | 6404 | `8e85f01f30c3f51b32ccc82441360fa623c62725` |
| `terrain/ground-rivertile.glb` | 9120 | `9dcdf254511884d7f2a5b0587663a0fe9fda225b` |
| `terrain/ground-rivercorner.glb` | 4844 | `2ce831b8730c0818f1d915afdb61371d9e5ef768` |
| `terrain/plant-bushtriangle.glb` | 3956 | `ffe8aaa74a968d990a4111be9fbcd4588f570af5` |
| `terrain/grass-leafs.glb` | 4608 | `1b7754f269370a04750fdb1f61beba6d0a9f0741` |
| `terrain/tree-plateau-fall.glb` | 16296 | `e5f7b4eeca1d86157d89f07da63b167bb447b39c` |
| `terrain/tree-detailed-dark.glb` | 31416 | `f078aeeeb9fb3f36501a54d768db3675456bfb60` |
| `terrain/tree-pinetalld-detailed.glb` | 12548 | `58e4fc02f3232c880e3255f485b42c3f5a64b220` |


## 2026-11-23 중세 마을 무료 3D 집·건축물·생활 배경 21종

- **공식 제작자:** Quaternius, Medieval Village Pack, https://quaternius.com/packs/medievalvillage.html
- **라이선스:** CC0-1.0, 개인·상업 이용 무료. https://github.com/trebeljahr/quaternius-showcase/blob/main/LICENSES.md
- **원본 경로:** https://github.com/trebeljahr/quaternius-showcase/tree/main/public/glb/medieval_village_pack
- **원본 무변형 검증:** 각 GLB의 원본 Git blob SHA-1과 저장소 복사 Git blob SHA-1 일치, GLB 서명·길이 일치. 기존 에셋을 덮어쓰지 않고 `town/` 및 `terrain/`에 21종 추가.
- **적용 구분:** 현재 단계는 원본 무료 3D 파일 저장·해시 검증이다. 실제 Roblox 자산 업로드·Universe 사용 권한·게임 배경 배치·게시·모바일 시각 QA는 각기 별도 검증한다. 기존 canonical 등록기만 사용한다.

| 저장 파일 (`assets/` 아래) | 원본 파일 (`medieval_village_pack/`) | 크기(B) | 원본=보관 Git blob SHA-1 |
|---|---|---:|---|
| `town/village-house-1.glb` | `House_1.glb` | 410268 | `b2733641f276a98615436b998d8f0d1c5e68a441` |
| `town/village-house-2.glb` | `House_2.glb` | 509876 | `daaa54f0be323aa63a3d1b54843a2327130c3e8c` |
| `town/village-house-3.glb` | `House_3.glb` | 258580 | `8beb250ade5125a93f9ce2e3a3c6bb3abfe3efec` |
| `town/village-house-4.glb` | `House_4.glb` | 205028 | `74e71b5fd358ef9933e298b4ae6f89d86963505b` |
| `town/village-inn.glb` | `Inn.glb` | 468600 | `773f9184c4c80f20ec37de300b3f7e4106754e83` |
| `town/village-blacksmith.glb` | `Blacksmith.glb` | 670832 | `83917c55b132d8e51e6c2b969911e14c857956a8` |
| `town/village-mill.glb` | `Mill.glb` | 575508 | `bf421e0d3493f6192971a90b25e91969f27c14de` |
| `town/village-sawmill.glb` | `Sawmill.glb` | 309568 | `61bb00a510792562bcad524ab874f8dcd6542b86` |
| `town/village-stable.glb` | `Stable.glb` | 444596 | `0a5d8cf36222f8a579bb44c9402a8f8df1b50da6` |
| `town/village-bell-tower.glb` | `Bell_Tower.glb` | 728440 | `8b3941789f75e5a8e9a960f57b921fe1f7935950` |
| `town/village-gazebo.glb` | `Gazebo.glb` | 51956 | `7d96b269fe1ece33607361c9691ef2453ea56c13` |
| `town/village-well-cc0.glb` | `Well.glb` | 110340 | `80996c09cdb0680e5f62b62535cdb8bbebba700b` |
| `town/village-market-stand-1.glb` | `MarketStand_1.glb` | 84992 | `3894530a8476c5411cb685278eafcaedd90e1249` |
| `town/village-market-stand-2.glb` | `MarketStand_2.glb` | 63640 | `049e04ad14ee535ce134a3e41bccf6e20da79cfa` |
| `terrain/village-path-square.glb` | `Path_Square.glb` | 19928 | `71c67d8443cf992069310ba7a50b055bbb2f6d82` |
| `terrain/village-path-straight.glb` | `Path_Straight.glb` | 38356 | `1fb0e9e5048b770536a7c572fcd7524731acfdd0` |
| `terrain/village-fence.glb` | `Fence.glb` | 12348 | `562e389e169379e55e8a8419646a98a4a2b5af0c` |
| `terrain/village-hay.glb` | `Hay.glb` | 27464 | `f6b0f88222c411fc8369254eb25ca884d4e8090f` |
| `terrain/village-cart.glb` | `Cart.glb` | 108660 | `b69da9a51ecdcdeb8494f178644734459c06555f` |
| `terrain/village-bonfire.glb` | `Bonfire.glb` | 30592 | `b936e46d0a1b43a16d548fc80bf538e02211320a` |
| `terrain/village-stairs.glb` | `Stairs.glb` | 13712 | `67ec6739a5f048e1986d01eafa3e2030b2e53535` |

## 2026-11-23 카리브 3항구 실물 3D 주택 원본 추가

- 제작자: Quaternius, 공식 CC0 Pirate Kit https://quaternius.com/packs/piratekit.html
- 바이너리 출처: https://github.com/Papyszoo/CC0-Public-Domain-Models/tree/main/packs/quaternius-piratekit/models
- 역할: 하바나·킹스턴·나소 16~18세기 카리브 해안 도시 목조 주택. 각기 다른 실물 모델이다. 특정 실존 건축물의 정확한 복제라는 의미는 아니다.
- 기존 PortScene.house()의 원본 주택 슬롯 및 기존 자산 등록기로 연결한다. 게임 규칙/저장 구조는 유지한다.

| 항구 | 기존 원본 파일 | 크기(B) | 삼각형 | Git blob SHA-1 | SHA-256 |
|---|---|---:|---:|---|---|
| havana | environment_house1.glb | 684264 | 11878 | d43a55f1fdba7c194c881d2412855c7117f07323 | 2942a1e9f7c504b132dc509a207051ae18b68bd05de160266f53f7ce4f2a10d4 |
| kingston | environment_house2.glb | 269184 | 4958 | 2c2e57a7bb30d54ecd886e2aa84a81fc8c2d628c | 1280f4c93646828425dcb4ad63b1b30f1b1bf3488a5c8d5590f9ceab63f2df92 |
| nassau | environment_house3.glb | 597872 | 9172 | d7ac5fca3fc23292e6dcb6067ebee93fb995ce6c | b4afef964cf0f7d8e4c6ec41cd7a90d14951ddd789a7352db5b1eb1c498fe3b4 |

- 현재 확인된 단계: SOURCE_DOWNLOADED_HASH_VERIFIED. Roblox 자산 번호/Universe 권한/실제 모바일 표시/게시 결과는 아직 미검증.
| `town/` | london_bld_carpenter.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_chapel.glb | CreativeTrio; Kenney · CC0-1.0 | https://poly.pizza/m/GHzPfvoyzX |
| `town/` | london_bld_house_row.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_market_stalls.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_mill.glb | Quaternius; Kenney · CC0-1.0 | https://github.com/trebeljahr/quaternius-showcase/blob/main/public/glb/medieval_village_pack/House_4.glb |
| `town/` | london_bld_smithy.glb | Quaternius; Kenney (where indicated) · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_watchtower.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | london_bld_well.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_artisan.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_worker.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_street_lamp.glb | Kenney · CC0-1.0 | https://opengameart.org/content/medieval-town-base-3d-assets |
| `town/` | london_tavern_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_trade_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_landmark_base.glb | Quaternius; Kenney · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | london_landmark_full.glb | Quaternius; Kenney · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | london_bld_hut.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_dock_shed.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | london_bld_fort_wall.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | london_bld_lighthouse.glb | Quaternius; Kenney · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | london_house_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_merchant.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_mansion.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_house_villa.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_temple.glb | CreativeTrio; Quaternius · CC0-1.0 | https://poly.pizza/m/GHzPfvoyzX |


## 2026-11-24 런던 시설 원본 가공 추가 2종

승인 CC0 원본 메시·UV·재질 보존. 로블록스 등록 및 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_tavern_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_battle_1.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |


## 2026-11-24 런던 항만·조선소 원본 가공 3종

승인된 CC0 원본 메시·UV·재질 보존. 정식 등록 및 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_harbor_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_harbor_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_yard_1.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | london_battle_1.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | london_harbor_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_harbor_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_tavern_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_yard_1.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |


| `inbox/Town/` | london_trade_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_trade_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 조선소·전투 본부 가공 2종

승인 CC0 원본 메시·UV·재질 보존. 정식 등록 및 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_yard_2.glb | Kenney; Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `inbox/Town/` | london_battle_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_battle_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_yard_2.glb | Kenney; Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/pirate-kit |


## 2026-11-24 런던 항만청·전투 본부 3단계 가공

승인 CC0 원본 메시·UV·재질 보존. 동일 메시 재사용으로 파일 중복 감소. 정식 등록 및 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_battle_3.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `inbox/Town/` | london_harbor_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_battle_3.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | london_harbor_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 밧줄 공장·외곽 주거 가공

승인 CC0 원본 메시·UV·재질 보존. 동일 메시 공유. 정식 등록 및 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_bld_ropewalk.glb | Kenney; Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `inbox/Town/` | london_bld_suburb.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 조선소 3단계 원본 가공

승인된 Kenney CC0 원본 6종의 메시·UV·재질 보존 및 반복 메시 공유. 중앙 수리 선대·양측 부두·창고·도르래 작업대 구성. 정식 등록 및 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_yard_3.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |


## 2026-11-24 런던 학자의 서재 1·2단계 원본 가공

승인된 CC0 원본 주택·정자·책장·책상·책의 메시·UV·재질 보존 및 반복 메시 공유. 정식 등록과 Studio 실물 검증 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_scholar_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_scholar_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 곡물 창고·대형 창고 원본 가공

승인 CC0 원본 주택·석주·계단·화물상자·목조 하역대·도르래·수레의 메시·UV·재질 보존. 반복 메시 공유. Studio 외관·역할 확인 및 정식 등록 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_bld_granary.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_bld_warehouse.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 학당·대형 주점 원본 가공

승인 CC0 원본 건물·종탑·정자·울타리·통의 메시·UV·재질 보존. 반복 메시 공유. Studio 외관·역할 확인 및 정식 등록 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_bld_school.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_tavern_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 세관·은행 1단계 원본 가공

승인 CC0 원본 건물·정자·거래대·화물상자·보물상자의 메시·UV·재질 보존. 반복 메시 공유. Studio 외관·역할 확인 및 정식 등록 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_bld_customs.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_bank_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |


## 2026-11-24 런던 은행 2·3단계 원본 가공

승인 CC0 원본 주택·정자·석벽·철문·보물상자·거래대의 메시·UV·재질 보존. 반복 메시 공유. Studio 외관·역할 확인 및 정식 등록 대기.

| 폴더 | 모델 | 제작자 · 라이선스 | 원본 |
|---|---|---|---|
| `inbox/Town/` | london_bank_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `inbox/Town/` | london_bank_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bank_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bank_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bank_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_arsenal.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | london_bld_customs.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_granary.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_hospital.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_library.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_ropewalk.glb | Kenney; Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | london_bld_school.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_suburb.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_theater.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_town_hall.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_warehouse.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_scholar_1.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_scholar_2.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_tavern_3.glb | Quaternius; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_yard_3.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `animals/` | discovery_seagull.glb | Scott Petrovic (Mesh2Motion) · CC0-1.0 | https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/static/assets/bird/variations/seagull.glb |
| `animals/` | discovery_bald_eagle.glb | Scott Petrovic (Mesh2Motion) · CC0-1.0 | https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/static/assets/bird/variations/eagle.glb |
| `terrain/` | veg_alpine_conifer.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_alpine_cushion.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_alpine_grass.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_autumn_grove.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_bamboo_tall.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_coastal_grass.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_cold_scrub.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_conifer_grove.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_desert_cactus_patch.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_dry_canopy.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_dry_scrub.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_farm_carrot.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_farm_maize.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_farm_pumpkin.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_farm_wheat.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_forest_edge.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_garden_hedge.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_meadow_tufts.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_northern_grove.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_orchard_apple.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_palm_grove.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_rock_crevice_plants.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_rock_moss_mat.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_tropical_understory.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_wall_hanging_moss.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_wetland_grass.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_wildflower_purple.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_wildflower_yellow.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | veg_woodland_understory.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `town/` | greenhouse-source.glb | Frakassets (Pixor) · CC0-1.0 | https://pixor.art/library/files/greenhouse/pixor-library-greenhouse.glb |
| `town/` | clock-tower-source.glb | Frakassets (Pixor) · CC0-1.0 | https://pixor.art/library/files/clock-tower/pixor-library-clock-tower.glb |
| `town/` | scarecrow-source.glb | Frakassets (Pixor) · CC0-1.0 | https://pixor.art/library/files/scarecrow/pixor-library-scarecrow.glb |
| `town/` | bread-oven-source.glb | Frakassets (Pixor) · CC0-1.0 | https://pixor.art/library/files/oven-bread/pixor-library-oven-bread.glb |
| `town/` | stage-curtain-source.glb | Polygonal Mind (ToxSam GLB conversion) · CC0-1.0 | https://raw.githubusercontent.com/ToxSam/cc0-models-Polygonal-Mind/56db2d4088512531a070d0bf3eb9d284d077528d/projects/avatar-show/Stage_Curtain_Invite.glb |
| `animals/` | discovery_panda.glb | Scott Petrovic (Mesh2Motion) · CC0-1.0 | https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/static/assets/fox/variations/panda.glb |
| `animals/` | discovery_whale.glb | Scott Petrovic (Mesh2Motion) · CC0-1.0 | https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/static/assets/shark/variations/whale.glb |
| `town/` | london_bld_bakery.glb | Kenney; Frakassets (Pixor); Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `terrain/` | veg_berry_bush_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_berry_bush_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_birch_autumn.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_birch_bare.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_birch_green.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_birch_snow.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_coconut_palm_3.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_coconut_palm_4.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_fern.glb | Quaternius · CC0-1.0 | https://poly.pizza/m/jqcanvH7D6 |
| `terrain/` | veg_flowering_cactus.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_mossy_stump.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_nature_plant_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_nature_plant_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_nature_plant_3.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_nature_plant_4.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_river_willow_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_river_willow_2.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_water_lily.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `town/` | london_bld_botanic.glb | Kenney; Frakassets (Pixor) · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `town/` | london_bld_exchange.glb | Kenney; Frakassets (Pixor) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_garden.glb | Kenney; Quaternius; Frakassets (Pixor) · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `town/` | london_bld_infirmary.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_guild_2.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_guild_1.glb | Kenney and approved CC0 source authors · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_guild_3.glb | Kenney and approved CC0 source authors · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_bld_guild_row.glb | Kenney and approved CC0 source authors · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `terrain/` | veg_bare_willow_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_beet_mature.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatecrops.html |
| `terrain/` | veg_flowering_cactus_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_lettuce_mature.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatecrops.html |
| `terrain/` | veg_meadow_flowers.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_orange_tree.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatecrops.html |
| `terrain/` | veg_rice_mature.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatecrops.html |
| `terrain/` | veg_short_grass.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_snow_bush_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `terrain/` | veg_snow_pine_1.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/ultimatenature.html |
| `town/` | observatory-dome-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/dome/dome.glb |
| `town/` | london_trade_3.glb | Approved CC0 source authors · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | opera-curtain-double-source.glb | Quaternius · CC0-1.0 | https://raw.githubusercontent.com/trebeljahr/quaternius-showcase/0128ca510d653bb04d6d1e4885bd8890b5050b4f/public/glb/house_interior_pack/Curtains_Double.glb |
| `town/` | opera-curtain-single-source.glb | Quaternius · CC0-1.0 | https://raw.githubusercontent.com/trebeljahr/quaternius-showcase/0128ca510d653bb04d6d1e4885bd8890b5050b4f/public/glb/house_interior_pack/Curtains_Single.glb |
| `town/` | london_bld_opera.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_stall_coal.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_stall_tin.glb | Kenney; Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_stall_wool.glb | Kenney; Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london_workshop_coal.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `town/` | london_bld_tannery.glb | Quaternius; Kay Lousberg; Kenney · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | london_bld_university.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | london-brick-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/brick/brick.glb |
| `town/` | london-building-scaffolding-source.glb | Kay Lousberg · CC0-1.0 | https://kaylousberg.itch.io/kaykit-medieval-hexagon |
| `town/` | london-rope-twist-02-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/rope_twist_02/rope_twist_02.glb |
| `town/` | london-scroll-01-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/scroll_01/scroll_01.glb |
| `town/` | london-wheelbarrow-source.glb | Kay Lousberg · CC0-1.0 | https://kaylousberg.itch.io/kaykit-medieval-hexagon |
| `town/` | london-wood-stake-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_stake/wood_stake.glb |
| `town/` | london-wooden-ladder-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wooden_ladder/wooden_ladder.glb |
| `town/` | london-firewood-01-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/firewood_01/firewood_01.glb |
| `town/` | london-wood-barrel-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `town/` | london-clothes-peg-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/clothes_peg/clothes_peg.glb |
| `town/` | london-noticeboard-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/noticeboard/noticeboard.glb |
| `town/` | london-shovel-01-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/shovel_01/shovel_01.glb |
| `town/` | london-chicken-coop-source.glb | Quaternius; GLB redistribution by Papyszoo · CC0-1.0 | https://raw.githubusercontent.com/Papyszoo/CC0-Public-Domain-Models/77343cac874f06b73d16ad0063339df7c9ca254c/packs/quaternius-farm-buildings/models/chicken_coop/chicken_coop.glb |
| `town/` | london-awning-02-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://thebasemesh.com |
| `town/` | london-column-leg-bench-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/column_leg_bench/column_leg_bench.glb |
| `town/` | london-pick-axe-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/pick_axe/pick_axe.glb |
| `town/` | london-saw-horse-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/saw_horse/saw_horse.glb |
| `town/` | london-wooden-mallet-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wooden_mallet/wooden_mallet.glb |
| `town/` | london-wooden-produce-crate-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wooden_produce_crate/wooden_produce_crate.glb |
| `town/` | london-curved-stone-bench-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/curved_stone_bench/curved_stone_bench.glb |
| `town/` | london-finger-post-sign-01-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/finger_post_sign_01/finger_post_sign_01.glb |
| `town/` | london-flower-pot-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/flower_pot/flower_pot.glb |
| `town/` | london-rustic-wood-hand-basket-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/rustic_wood_hand_basket/rustic_wood_hand_basket.glb |
| `town/` | london-statue-base-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/statue_base/statue_base.glb |
| `town/` | london-architrave-heritage-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/architrave_heritage/architrave_heritage.glb |
| `town/` | london-awning-01-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/awning_01/awning_01.glb |
| `town/` | london-brick-hammer-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/brick_hammer/brick_hammer.glb |
| `town/` | london-brick-trowel-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/brick_trowel/brick_trowel.glb |
| `town/` | london-cartwheel-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/cartwheel/cartwheel.glb |
| `town/` | london-chisel-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/chisel/chisel.glb |
| `town/` | london-english-bond-brick-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london-iron-flambeaux-01-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/iron_flambeaux_01/iron_flambeaux_01.glb |
| `town/` | london-stone-archway-01-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/stone_archway_01/stone_archway_01.glb |
| `town/` | london-stone-archway-02-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/stone_archway_02/stone_archway_02.glb |
| `town/` | london-wall-open-scaffold-source.glb | Kay Lousberg · CC0-1.0 | https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/gltf/wall_open_scaffold.gltf.glb |
| `town/` | london-water-drip-source.glb | The Base Mesh (Tim Steer); M3-org glTF conversion · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/water_drip/water_drip.glb |
| `town/` | london-wooden-gate-01-source.glb | Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://github.com/M3-org/base-meshes/blob/2b944200d24c8a7caf698257a3047619d3ab9268/models/wooden_gate_01/wooden_gate_01.glb |
| `cardart/` | ea_23.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_23.png |
| `cardart/` | ea_25.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_25.png |
| `cardart/` | ea_26.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_26.png |
| `cardart/` | ea_27.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_27.png |
| `cardart/` | ea_28.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_28.png |
| `cardart/` | ea_29.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_29.png |
| `cardart/` | ea_30.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_30.png |
| `cardart/` | history_map.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/history_map.png |
| `cardart/` | ui_frame_southeast_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_southeast_asia.png |
| `cardart/` | history_record.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/history_record.png |
| `cardart/` | ui_frame_middle_east.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_middle_east.png |
| `cardart/` | af_32.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_32.png |
| `cardart/` | eu_20.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_20.png |
| `cardart/` | event_title_parchment.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_title_parchment.png |
| `cardart/` | history_open.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/history_open.png |
| `cardart/` | ui_ops_formation.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_formation.png |
| `cardart/` | eu_28.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_28.png |
| `cardart/` | ui_button_paper.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_button_paper.png |
| `cardart/` | eu_18.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_18.png |
| `cardart/` | event_title_ship.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_title_ship.png |
| `cardart/` | ui_result_win.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_result_win.png |
| `cardart/` | ea_18.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_18.png |
| `cardart/` | ui_score_enemy.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_score_enemy.png |
| `cardart/` | ui_result_loss.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_result_loss.png |
| `cardart/` | nw_32.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/nw_32.png |
| `cardart/` | ui_parchment.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_parchment.png |
| `cardart/` | af_28.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_28.png |
| `cardart/` | ui_icon_victory.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_icon_victory.png |
| `cardart/` | sa_31.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/sa_31.png |
| `cardart/` | ui_departure_duel.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_departure_duel.png |
| `cardart/` | ea_20.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_20.png |
| `cardart/` | ui_icon_shield.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_icon_shield.png |
| `cardart/` | ui_fleet_table.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_fleet_table.png |
| `cardart/` | ui_frame_east_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_east_asia.png |
| `cardart/` | ea_22.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_22.png |
| `inbox-hold/CardArt/` | eu_38.png | hans1177 (owner) · PROJECT_ORIGINAL_ART · 교체 검수 대기 | dropbox:/Vibe2Transfer/inbox/CardArt/eu_38.png |
| `cardart/` | ui_ops_vault.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_vault.png |
| `cardart/` | ui_result_draw.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_result_draw.png |
| `cardart/` | ui_ops_chart.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_chart.png |
| `cardart/` | eu_19.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_19.png |
| `cardart/` | ui_button_ink.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_button_ink.png |
| `cardart/` | ui_departure_practice.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_departure_practice.png |
| `cardart/` | ui_frame_new_world.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_new_world.png |
| `cardart/` | ui_score_player.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_score_player.png |
| `cardart/` | ui_card_vault_album.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_card_vault_album.png |
| `cardart/` | ea_19.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_19.png |
| `inbox-hold/CardArt/` | eu_37.png | hans1177 (owner) · PROJECT_ORIGINAL_ART · 교체 검수 대기 | dropbox:/Vibe2Transfer/inbox/CardArt/eu_37.png |
| `cardart/` | ui_icon_hourglass.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_icon_hourglass.png |
| `cardart/` | ui_ops_depart.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_depart.png |
| `cardart/` | ui_frame_europe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_europe.png |
| `cardart/` | af_30.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_30.png |
| `cardart/` | ui_frame_africa.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_africa.png |
| `cardart/` | ea_21.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_21.png |
| `cardart/` | sa_30.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/sa_30.png |
| `cardart/` | eu_22.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_22.png |
| `materials/` | mat_wall_plaster_beige_bc.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Materials/mat_wall_plaster_beige_bc.png |
| `cardart/` | ea_31.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_31.png |
| `icons/` | field_dodge.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/field_dodge.png |
| `inbox-hold/Icons/` | naval_fire.png | hans1177 (owner) · PROJECT_ORIGINAL_ART · 교체 검수 대기 | dropbox:/Vibe2Transfer/inbox/Icons/naval_fire.png |
| `icons/` | field_weapon_swap.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/field_weapon_swap.png |
| `icons/` | action_dodge.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/action_dodge.png |
| `icons/` | field_weapon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/field_weapon.png |
| `icons/` | vfx_spark.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/vfx_spark.png |
| `icons/` | field_attack.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/field_attack.png |
| `inbox-hold/Icons/` | naval_skill.png | hans1177 (owner) · PROJECT_ORIGINAL_ART · 교체 검수 대기 | dropbox:/Vibe2Transfer/inbox/Icons/naval_skill.png |
| `icons/` | vfx_ring.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/vfx_ring.png |
| `icons/` | parchment_grain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/parchment_grain.png |
| `icons/` | vfx_slash.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/vfx_slash.png |
| `icons/` | action_fist.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/action_fist.png |
| `icons/` | leather_grain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Icons/leather_grain.png |
| `inbox-hold/Icons/` | naval_speed.png | hans1177 (owner) · PROJECT_ORIGINAL_ART · 교체 검수 대기 | dropbox:/Vibe2Transfer/inbox/Icons/naval_speed.png |
| `cardart/` | ea_32.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_32.png |
| `cardart/` | ea_33.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_33.png |
| `cardart/` | ea_34.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_34.png |
| `cardart/` | ea_11.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_11.png |
| `cardart/` | ea_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_02.png |
| `cardart/` | ea_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_06.png |
| `cardart/` | ea_07.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_07.png |
| `cardart/` | me_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_01.png |
| `cardart/` | me_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_02.png |
| `cardart/` | me_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_03.png |
| `cardart/` | me_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_04.png |
| `cardart/` | me_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_05.png |
| `cardart/` | me_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_06.png |
| `cardart/` | story_h_england_1.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/story_h_england_1.png |
| `cardart/` | me_07.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_07.png |
| `cardart/` | story_h_netherlands_1.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/story_h_netherlands_1.png |
| `cardart/` | story_h_france_1.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/story_h_france_1.png |
| `cardart/` | me_08.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_08.png |
| `cardart/` | me_09.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_09.png |
| `cardart/` | me_10.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_10.png |
| `cardart/` | me_11.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_11.png |
| `cardart/` | me_13.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_13.png |
| `cardart/` | menu_yard_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_yard_01.jpg |
| `cardart/` | menu_trade_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_trade_01.jpg |
| `cardart/` | me_14.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_14.png |
| `cardart/` | menu_harbor_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_harbor_01.jpg |
| `cardart/` | menu_explore_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_explore_01.jpg |
| `cardart/` | me_15.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_15.png |
| `cardart/` | menu_route_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_route_01.jpg |
| `cardart/` | me_16.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_16.png |
| `cardart/` | menu_quest_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_quest_01.jpg |
| `cardart/` | me_17.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_17.png |
| `cardart/` | me_18.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_18.png |
| `cardart/` | menu_codex_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_codex_01.jpg |
| `cardart/` | me_19.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_19.png |
| `cardart/` | menu_scholar_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_scholar_01.jpg |
| `cardart/` | menu_tech_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_tech_01.jpg |
| `cardart/` | menu_diplomacy_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_diplomacy_01.jpg |
| `cardart/` | me_20.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_20.png |
| `cardart/` | menu_recruit_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_recruit_01.jpg |
| `animals/` | cat_v2.glb | drummyfish · CC0-1.0 | https://opengameart.org/content/simple-cat |

### 기존 승인 원본 복구 (2026-11-29)
- 드롭박스 자동 반입 이전 Git 원본 `9591bbfb551a580bd9e2fdc5fca468a6ce524010`에서 등록 ID와 기존 승인 기록을 보존한다. 신규 후보 4개는 `inbox-hold`에 원본·라이선스를 함께 보존한다.
- `CardArt/eu_37`: 기존 승인 SHA-256 `09b3aa5dbe1fcb1bb39c6368c8a2f0e1b5c5e47addbb6c844da384738cb45628`, 복구 Git blob `1a6ec63384d0bea30531dffede6b7fe1de11642b`.
- `Menu/naval_skill`: 기존 승인 SHA-256 `1ac3baa8fc3d21676e62d2699142ac560d6f69f2cfa3f8c8b9069edc5e8616e2`, 복구 Git blob `dc806b5290de8ea971ba18ffb295f4f3175f50b6`.
- `Menu/naval_fire`: 기존 승인 SHA-256 `831f3e8eb98346071a141a1e46b7ae6418816b1a283135147896a8003481c811`, 복구 Git blob `45175532af019083ef6fed73ab97467a5d4719d0`.
- `Menu/naval_speed`: 기존 승인 SHA-256 `aecdf9d4f72b6ef98becbf9b04f326b97c861178a88c442397a354d577017e98`, 복구 Git blob `d6035498af7bc71773a81f951a19279e3054ad6e`.

- `CardArt/eu_38`: 기존 승인 SHA-256 `2defeba5784cd9f9bc709248ab4676e060ea20cd3dbd27c34a6f9867906f9da3`, 복구 Git blob `3f946738d14f4d0c1a3a69a2913ed851f3a6f64a` (동일 이전 정상 커밋). 신규 원본 및 라이선스 검수 보류.

## 카드 대전 능력 아이콘

오너가 선택한 디테일판 원본을 잘라 투명 배경 4×4 시트로 배열한 프로젝트 자체 원화다. 원본은 드롭박스 `/Vibe2Transfer/card-icons-detailed.png`에 보관한다.

- `Menu/ui_icon_card_battle_1` · `PROJECT_ORIGINAL_ART` · SHA-256 `bc202aa08a57367960cd7f0a7e2cc93837f10bad7b313f6e6b696b0a8af6c102`.
- `Menu/ui_icon_card_battle_2` · `PROJECT_ORIGINAL_ART` · SHA-256 `72ee737ab81a98784a5e6d9b88b22842b52122fbbc7d1cda5b862c2168237b42`.

- `Menu/ui_frame_leader` · 자체 제작 투명 지도자 카드틀 · `PROJECT_ORIGINAL_ART` · SHA-256 `fd907d7878956afc3ddeb2c8aed934dbb8f6a97d7966ef9c655710824922ee12`.
| `cardart/` | menu_crew_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_crew_01.jpg |
| `cardart/` | menu_status_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_status_01.jpg |
| `cardart/` | menu_battle_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_battle_01.jpg |
| `cardart/` | menu_war_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_war_01.jpg |
| `cardart/` | menu_board_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_board_01.jpg |
| `cardart/` | menu_market_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_market_01.jpg |
| `cardart/` | menu_gwent_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_gwent_01.jpg |
| `cardart/` | menu_map_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_map_01.jpg |
| `cardart/` | bot_oak.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_oak.png |
| `cardart/` | bot_foxglove.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_foxglove.png |
| `cardart/` | ui_menu_icons_3.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_menu_icons_3.png |
| `cardart/` | ui_frame_book.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_book.png |
| `cardart/` | ui_frame_card.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_card.png |
| `cardart/` | ui_frame_chip.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_chip.png |
| `cardart/` | ui_frame_tab_on.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_tab_on.png |
| `cardart/` | ui_frame_tab_off.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_tab_off.png |
| `cardart/` | ui_banner_chapter.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_banner_chapter.png |
| `cardart/` | ui_button_gold.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_button_gold.png |
| `cardart/` | ui_button_green.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_button_green.png |
| `cardart/` | ui_button_grey.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_button_grey.png |
| `cardart/` | ui_haggle_bg.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_bg.png |
| `cardart/` | ui_haggle_scale.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_scale.png |
| `cardart/` | ui_haggle_needle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_needle.png |
| `cardart/` | ui_haggle_merchant_sheet.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_merchant_sheet.png |
| `cardart/` | ui_haggle_coin_real.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_coin_real.png |
| `cardart/` | ui_haggle_coin_edge.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_coin_edge.png |
| `cardart/` | ui_haggle_coin_color.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_coin_color.png |
| `cardart/` | ui_haggle_coin_stamp.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_haggle_coin_stamp.png |
| `cardart/` | event_yellow_fever.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_yellow_fever.jpg |
| `cardart/` | event_smallpox.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_smallpox.jpg |
| `cardart/` | event_scurvy.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_scurvy.jpg |
| `cardart/` | event_blockade.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_blockade.jpg |
| `cardart/` | event_embargo.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_embargo.jpg |
| `cardart/` | event_uprising.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_uprising.jpg |
| `cardart/` | event_regime_change.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_regime_change.jpg |
| `cardart/` | event_bank_crash.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_bank_crash.jpg |
| `cardart/` | event_mutiny.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_mutiny.jpg |
| `cardart/` | event_sunk_cargo.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_sunk_cargo.jpg |
| `cardart/` | event_gold_rush.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_gold_rush.jpg |
| `cardart/` | lo_08.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_08.png |
| `cardart/` | lo_27.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_27.png |
| `cardart/` | lo_29.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_29.png |
| `cardart/` | lo_28.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_28.png |
| `cardart/` | ui_menu_icons_4.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_menu_icons_4.png |
| `cardart/` | leader_tranhungdao.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/leader_tranhungdao.png |
| `cardart/` | lo_09.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_09.png |
| `cardart/` | leader_akbar.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/leader_akbar.png |
| `cardart/` | leader_nobunaga.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/leader_nobunaga.png |
| `cardart/` | leader_charlemagne.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/leader_charlemagne.png |
| `cardart/` | fx_button_ring.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/fx_button_ring.png |
| `cardart/` | fx_button_spark.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/fx_button_spark.png |
| `cardart/` | ui_strip_trade.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_trade.png |
| `cardart/` | ui_strip_route.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_route.png |
| `cardart/` | ui_strip_diplomacy.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_diplomacy.png |
| `cardart/` | ui_strip_yard.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_yard.png |
| `cardart/` | ui_strip_board.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_board.png |
| `cardart/` | ui_strip_battle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_battle.png |
| `cardart/` | ui_strip_scholar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_scholar.png |
| `cardart/` | ui_strip_status.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_strip_status.png |
| `cardart/` | event_silver_fleet.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_silver_fleet.jpg |
| `cardart/` | event_royal_patron.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_royal_patron.jpg |
| `cardart/` | event_peace_treaty.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_peace_treaty.jpg |
| `cardart/` | lo_30.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_30.png |
| `cardart/` | lo_24.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_24.png |
| `cardart/` | lo_14.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_14.png |
| `cardart/` | lo_20.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_20.png |
| `cardart/` | lo_26.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_26.png |
| `cardart/` | leader_hannibal.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/leader_hannibal.png |
| `cardart/` | lo_46.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_46.png |
| `cardart/` | lo_22.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_22.png |
| `cardart/` | lo_07.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_07.png |
| `cardart/` | lo_18.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_18.png |
| `cardart/` | lo_16.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_16.png |
| `cardart/` | lo_23.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_23.png |
| `cardart/` | lo_12.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_12.png |
| `cardart/` | lo_13.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_13.png |
| `cardart/` | lo_11.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_11.png |
| `cardart/` | lo_58.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_58.png |
| `cardart/` | eu_52.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_52.png |
| `cardart/` | eu_53.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_53.png |
| `cardart/` | eu_54.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_54.png |
| `cardart/` | lo_15.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_15.png |
| `cardart/` | lo_17.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_17.png |
| `cardart/` | lo_10.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_10.png |
| `cardart/` | lo_54.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_54.png |
| `cardart/` | lo_55.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_55.png |
| `cardart/` | eu_50.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_50.png |
| `cardart/` | eu_51.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_51.png |
| `cardart/` | eu_56.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_56.png |
| `cardart/` | eu_55.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_55.png |
| `cardart/` | eu_57.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_57.png |
| `cardart/` | eu_58.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_58.png |
| `cardart/` | lo_56.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_56.png |
| `cardart/` | lo_57.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_57.png |
| `cardart/` | lo_48.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_48.png |
| `cardart/` | lo_59.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_59.png |
| `cardart/` | lo_49.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_49.png |
| `cardart/` | lo_50.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_50.png |
| `cardart/` | eu_60.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_60.png |
| `cardart/` | eu_59.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/eu_59.png |
| `cardart/` | lo_47.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_47.png |
| `cardart/` | ui_frame_legend.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_legend.png |
| `cardart/` | ui_frame_team_score.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_team_score.png |
| `cardart/` | ui_frame_pass.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_pass.png |
| `cardart/` | ui_frame_row_score.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_row_score.png |
| `cardart/` | ui_card_back_decks.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_card_back_decks.png |
| `cardart/` | ui_frame_card_detail.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_card_detail.png |
| `cardart/` | ui_frame_card_count.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_card_count.png |
| `cardart/` | ui_frame_collection_europe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_europe.png |
| `cardart/` | ui_frame_collection_southeast_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_southeast_asia.png |
| `cardart/` | ui_frame_collection_east_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_east_asia.png |
| `cardart/` | ui_frame_collection_new_world.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_new_world.png |
| `cardart/` | ui_frame_collection_africa.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_africa.png |
| `cardart/` | ui_frame_collection_middle_east.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_middle_east.png |
| `cardart/` | ui_frame_tier_silver.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_tier_silver.png |
| `cardart/` | ui_frame_tier_gold.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_tier_gold.png |
| `cardart/` | ui_frame_tier_bronze.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_tier_bronze.png |
| `cardart/` | ui_frame_collection_tab.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_tab.png |
| `cardart/` | ui_frame_card_name.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_card_name.png |
| `cardart/` | ui_frame_collection_filter.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_collection_filter.png |
| `cardart/` | ui_frame_ability.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_ability.png |
| `cardart/` | ency_bg_book.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ency_bg_book.png |
| `cardart/` | ui_ops_leader_frame.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_leader_frame.png |
| `cardart/` | ui_ops_status_bar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_status_bar.png |
| `cardart/` | ui_ops_status_plate.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_ops_status_plate.png |
| `cardart/` | lo_18.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_18.png |
| `cardart/` | lo_58.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_58.png |
| `cardart/` | menu_board_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_board_01.jpg |
| `cardart/` | lo_22.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lo_22.png |
| `cardart/` | menu_gwent_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_gwent_01.jpg |
| `cardart/` | menu_map_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_map_01.jpg |
| `cardart/` | menu_market_01.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/menu_market_01.jpg |
| `cardart/` | ui_formation_round.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_formation_round.png |
| `cardart/` | ui_formation_panel.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_formation_panel.png |
| `cardart/` | ui_formation_scroll_track.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_formation_scroll_track.png |
| `cardart/` | ui_formation_scroll_thumb.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_formation_scroll_thumb.png |
| `people/` | outfit_korea_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_korea_vest_male.glb |
| `people/` | outfit_korea_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_korea_vest_female.glb |
| `people/` | outfit_japan_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_japan_vest_male.glb |
| `people/` | outfit_japan_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_japan_vest_female.glb |
| `people/` | outfit_china_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_china_vest_female.glb |
| `people/` | outfit_china_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_china_vest_male.glb |
| `people/` | outfit_ottoman_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_ottoman_vest_male.glb |
| `people/` | outfit_ottoman_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_ottoman_vest_female.glb |
| `people/` | outfit_med_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_med_vest_male.glb |
| `people/` | outfit_med_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_med_vest_female.glb |
| `people/` | outfit_desert_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_desert_vest_male.glb |
| `people/` | outfit_desert_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_desert_vest_female.glb |
| `people/` | outfit_malabar_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_malabar_vest_male.glb |
| `people/` | outfit_malabar_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_malabar_vest_female.glb |
| `people/` | outfit_seasia_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_seasia_vest_male.glb |
| `people/` | outfit_seasia_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_seasia_vest_female.glb |
| `people/` | outfit_swahili_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_swahili_vest_male.glb |
| `people/` | outfit_swahili_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_swahili_vest_female.glb |
| `people/` | outfit_britain_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_britain_vest_male.glb |
| `people/` | outfit_britain_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_britain_vest_female.glb |
| `people/` | outfit_france_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_france_vest_male.glb |
| `people/` | outfit_france_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_france_vest_female.glb |
| `people/` | outfit_italy_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_italy_vest_male.glb |
| `people/` | outfit_italy_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_italy_vest_female.glb |
| `people/` | outfit_iberia_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_iberia_vest_male.glb |
| `people/` | outfit_iberia_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_iberia_vest_female.glb |
| `people/` | outfit_hanse_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_hanse_vest_male.glb |
| `people/` | outfit_hanse_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_hanse_vest_female.glb |
| `people/` | outfit_nordic_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_nordic_vest_male.glb |
| `people/` | outfit_nordic_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_nordic_vest_female.glb |
| `people/` | outfit_wafrica_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_wafrica_vest_male.glb |
| `people/` | outfit_wafrica_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_wafrica_vest_female.glb |
| `people/` | outfit_colonial_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_colonial_vest_female.glb |
| `people/` | outfit_colonial_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_colonial_vest_male.glb |
| `people/` | outfit_creole_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_creole_vest_male.glb |
| `people/` | outfit_creole_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_creole_vest_female.glb |
| `people/` | outfit_brick_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_brick_vest_male.glb |
| `people/` | outfit_brick_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_brick_vest_female.glb |
| `people/` | outfit_stone_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_stone_vest_male.glb |
| `people/` | outfit_stone_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_stone_vest_female.glb |
| `people/` | outfit_pacific_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_pacific_vest_male.glb |
| `people/` | outfit_pacific_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_pacific_vest_female.glb |
| `people/` | outfit_tropic_vest_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_tropic_vest_male.glb |
| `people/` | outfit_tropic_vest_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/outfit_tropic_vest_female.glb |
| `people/` | hair_britain_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_britain_male.glb |
| `people/` | hair_britain_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_britain_female.glb |
| `people/` | hair_china_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_china_female.glb |
| `people/` | hair_desert_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_desert_female.glb |
| `people/` | hair_france_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_france_male.glb |
| `people/` | hair_france_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_france_female.glb |
| `people/` | hair_china_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_china_male.glb |
| `people/` | hair_desert_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_desert_male.glb |
| `people/` | hair_iberia_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_iberia_male.glb |
| `people/` | hair_iberia_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_iberia_female.glb |
| `people/` | hair_italy_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_italy_male.glb |
| `people/` | hair_italy_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_italy_female.glb |
| `people/` | hair_japan_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_japan_male.glb |
| `people/` | hair_japan_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_japan_female.glb |
| `people/` | hair_korea_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_korea_female.glb |
| `people/` | hair_malabar_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_malabar_male.glb |
| `people/` | hair_malabar_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_malabar_female.glb |
| `people/` | hair_med_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_med_male.glb |
| `people/` | hair_ottoman_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_ottoman_male.glb |
| `people/` | hair_ottoman_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_ottoman_female.glb |
| `people/` | hair_seasia_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_seasia_male.glb |
| `people/` | hair_seasia_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_seasia_female.glb |
| `people/` | hair_swahili_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_swahili_female.glb |
| `people/` | hair_wafrica_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_wafrica_male.glb |
| `people/` | hair_wafrica_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_wafrica_female.glb |
| `people/` | hair_korea_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_korea_male.glb |
| `people/` | hair_med_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_med_female.glb |
| `people/` | hair_swahili_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_swahili_male.glb |
| `people/` | hair_hanse_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_hanse_male.glb |
| `people/` | hair_hanse_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_hanse_female.glb |
| `people/` | hair_nordic_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_nordic_male.glb |
| `people/` | hair_nordic_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_nordic_female.glb |
| `people/` | hair_brick_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_brick_male.glb |
| `people/` | hair_brick_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_brick_female.glb |
| `people/` | hair_colonial_male.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_colonial_male.glb |
| `people/` | hair_colonial_female.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_colonial_female.glb |
| `people/` | hair_beard_curly.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_beard_curly.glb |
| `people/` | hair_mustache.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_mustache.glb |
| `people/` | hair_goatee.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_goatee.glb |
| `people/` | hair_beard_long.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_beard_long.glb |
| `people/` | hair_beard_split.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_beard_split.glb |
| `people/` | hair_beard_coiled.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_beard_coiled.glb |
| `people/` | hair_beard_long.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_beard_long.glb |
| `people/` | hair_beard_split.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/hair_beard_split.glb |
| `people/` | acc_korea_gat.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_korea_gat.glb |
| `people/` | acc_korea_sakkat.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_korea_sakkat.glb |
| `people/` | acc_japan_kasa.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_japan_kasa.glb |
| `people/` | acc_china_guanmao.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_china_guanmao.glb |
| `people/` | acc_ottoman_turban.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_ottoman_turban.glb |
| `people/` | acc_desert_headscarf.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_desert_headscarf.glb |
| `people/` | acc_europe_bonnet.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_europe_bonnet.glb |
| `people/` | acc_europe_tricorn.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_europe_tricorn.glb |
| `people/` | acc_swahili_kofia.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_swahili_kofia.glb |
| `people/` | acc_wafrica_gele.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_wafrica_gele.glb |
| `people/` | acc_malabar_turban.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_malabar_turban.glb |
| `people/` | acc_seasia_headcloth.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_seasia_headcloth.glb |
| `people/` | acc_nordic_furhat.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_nordic_furhat.glb |
| `people/` | acc_stone_kokoshnik.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/People/acc_stone_kokoshnik.glb |
| `town/` | wafrica_bld_market_stalls.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_bld_market_stalls.glb |
| `town/` | wafrica_bld_well.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_bld_well.glb |
| `town/` | wafrica_house_1.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_house_1.glb |
| `town/` | wafrica_house_2.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_house_2.glb |
| `town/` | wafrica_house_3.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_house_3.glb |
| `town/` | wafrica_plaza_center.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_plaza_center.glb |
| `town/` | wafrica_street_lamp.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_street_lamp.glb |
| `town/` | wafrica_bld_mill.glb | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Town/wafrica_bld_mill.glb |
| `portraits/` | hero_denmark.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark.png |
| `portraits/` | hero_england.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england.png |
| `portraits/` | hero_netherlands.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands.png |
| `portraits/` | hero_france.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france.png |
| `portraits/` | hero_venice.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice.png |
| `portraits/` | hero_ottoman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman.png |
| `portraits/` | comp_c_halley.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_halley.png |
| `portraits/` | hero_sweden.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden.png |
| `portraits/` | hero_swahili.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili.png |
| `portraits/` | comp_c_merian.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_merian.png |
| `portraits/` | hero_portugal.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal.png |
| `portraits/` | hero_japan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan.png |
| `portraits/` | hero_china.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china.png |
| `portraits/` | hero_spain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain.png |
| `portraits/` | hero_new_spain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain.png |
| `portraits/` | hero_malabar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar.png |
| `portraits/` | hero_korea.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea.png |
| `portraits/` | comp_c_lind.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_lind.png |
| `portraits/` | comp_c_leeuwenhoek.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_leeuwenhoek.png |
| `portraits/` | comp_c_banks.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_banks.png |
| `portraits/` | comp_c_boyle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_boyle.png |
| `portraits/` | comp_c_huygens.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_huygens.png |
| `portraits/` | comp_c_harrison.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_harrison.png |
| `portraits/` | comp_c_newton.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_newton.png |
| `portraits/` | comp_c_linnaeus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_linnaeus.png |
| `portraits/` | comp_c_galileo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_galileo.png |
| `portraits/` | comp_c_wren.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_wren.png |
| `portraits/` | comp_t_monk.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_monk.png |
| `portraits/` | comp_c_franklin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_franklin.png |
| `portraits/` | comp_c_papin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_papin.png |
| `portraits/` | comp_t_bhikkhuni.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_bhikkhuni.png |
| `portraits/` | comp_t_priest.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_priest.png |
| `portraits/` | comp_t_nun.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_nun.png |
| `portraits/` | comp_t_scribe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_scribe.png |
| `portraits/` | comp_t_gunner.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_gunner.png |
| `portraits/` | comp_t_navigator.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_navigator.png |
| `portraits/` | comp_t_surgeon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_surgeon.png |
| `portraits/` | comp_t_mate.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_mate.png |
| `portraits/` | comp_t_pilgrim.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_pilgrim.png |
| `portraits/` | comp_t_purser.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_purser.png |
| `portraits/` | comp_t_helmsman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_helmsman.png |
| `portraits/` | comp_h_england.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_england.png |
| `portraits/` | comp_t_boatswain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_boatswain.png |
| `portraits/` | comp_h_ottoman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_ottoman.png |
| `portraits/` | comp_t_master_gunner.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_master_gunner.png |
| `portraits/` | comp_h_france.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_france.png |
| `portraits/` | comp_h_netherlands.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_netherlands.png |
| `portraits/` | comp_h_swahili.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_swahili.png |
| `portraits/` | comp_h_malabar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_malabar.png |
| `portraits/` | comp_h_new_spain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_new_spain.png |
| `portraits/` | comp_h_japan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_japan.png |
| `portraits/` | comp_h_portugal.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_portugal.png |
| `portraits/` | comp_n_france.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_france.png |
| `portraits/` | comp_n_japan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_japan.png |
| `portraits/` | comp_n_england.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_england.png |
| `portraits/` | comp_n_china.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_china.png |
| `portraits/` | comp_n_portugal.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_portugal.png |
| `portraits/` | comp_n_swahili.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_swahili.png |
| `portraits/` | comp_n_malabar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_malabar.png |
| `portraits/` | comp_n_korea.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_korea.png |
| `portraits/` | comp_n_netherlands.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_netherlands.png |
| `portraits/` | comp_n_spain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_spain.png |
| `portraits/` | comp_n_ottoman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_ottoman.png |
| `portraits/` | comp_n_new_spain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_new_spain.png |
| `cardart/` | ency_map_world.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ency_map_world.png |
| `cardart/` | ency_scale_people.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ency_scale_people.png |
| `cardart/` | ui_cardhub_bg_lost.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_lost.jpg |
| `cardart/` | ui_cardhub_bg_europe.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_europe.jpg |
| `cardart/` | ui_cardhub_bg_east_asia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_east_asia.jpg |
| `cardart/` | ui_cardhub_bg_southeast_asia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_southeast_asia.jpg |
| `cardart/` | ency_tab_sheet.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ency_tab_sheet.png |
| `cardart/` | ui_cardhub_bg_africa.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_africa.jpg |
| `cardart/` | ui_cardhub_bg_middle_east.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_middle_east.jpg |
| `cardart/` | ui_cardhub_bg_new_world.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardhub_bg_new_world.jpg |
| `cardart/` | ui_board_east_asia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_east_asia.jpg |
| `cardart/` | ui_board_middle_east.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_middle_east.jpg |
| `cardart/` | ui_board_southeast_asia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_southeast_asia.jpg |
| `cardart/` | ui_board_new_world.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_new_world.jpg |
| `cardart/` | ui_board_lost.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_lost.jpg |
| `cardart/` | ui_board_africa.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_africa.jpg |
| `cardart/` | ui_board_europe.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_board_europe.jpg |
| `cardart/` | ui_cardback_africa.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_africa.png |
| `cardart/` | ui_cardback_new_world.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_new_world.png |
| `cardart/` | ui_cardback_europe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_europe.png |
| `cardart/` | ui_round_gem_europe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_europe.png |
| `cardart/` | ui_round_gem_east_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_east_asia.png |
| `cardart/` | ui_cardback_east_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_east_asia.png |
| `cardart/` | ui_cardback_lost.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_lost.png |
| `cardart/` | ui_round_gem_middle_east.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_middle_east.png |
| `cardart/` | ui_cardback_middle_east.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_middle_east.png |
| `cardart/` | ui_cardback_southeast_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_cardback_southeast_asia.png |
| `cardart/` | ui_round_gem_new_world.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_new_world.png |
| `cardart/` | ui_round_gem_southeast_asia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_southeast_asia.png |
| `cardart/` | ui_round_gem_africa.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_africa.png |
| `cardart/` | ui_round_gem_lost.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_round_gem_lost.png |
| `cardart/` | ui_rank_badges.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_rank_badges.png |
| `cardart/` | ui_frame_common.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_common.png |
| `cardart/` | ui_frame_artifact.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_artifact.png |
| `cardart/` | ui_frame_rare.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_rare.png |
| `cardart/` | ui_frame_hero.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_hero.png |
| `cardart/` | ui_frame_epic.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_epic.png |
| `cardart/` | ui_frame_special.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_frame_special.png |
| `cardart/` | ui_coin_toss.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_coin_toss.png |
| `cardart/` | ui_chest_epic.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_chest_epic.png |
| `cardart/` | ui_chest_legend.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_chest_legend.png |
| `cardart/` | ui_chest_common.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_chest_common.png |
| `cardart/` | ui_chest_rare.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_chest_rare.png |
| `cardart/` | ui_keyword_icons.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_keyword_icons.png |
| `cardart/` | ui_pass_stamp.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_pass_stamp.png |
| `cardart/` | ui_anchor_vs.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ui_anchor_vs.png |
| `cardart/` | event_fx_port_royal.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_port_royal.jpg |
| `cardart/` | event_scholars_arrive.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_scholars_arrive.jpg |
| `cardart/` | event_fx_edo_fire.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_edo_fire.jpg |
| `cardart/` | event_fx_fuji.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_fuji.jpg |
| `cardart/` | event_fx_calcutta_cyclone.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_calcutta_cyclone.jpg |
| `cardart/` | event_fx_marseille_plague.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_marseille_plague.jpg |
| `cardart/` | event_fx_mocha_boom.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_mocha_boom.jpg |
| `cardart/` | event_fx_nystad.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_nystad.jpg |
| `cardart/` | event_fx_bengal_famine.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_bengal_famine.jpg |
| `cardart/` | event_fx_great_hurricane.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_great_hurricane.jpg |
| `cardart/` | event_fx_venice_plague.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_venice_plague.jpg |
| `cardart/` | event_fx_madras_founded.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_madras_founded.jpg |
| `cardart/` | event_fx_diamantina.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_diamantina.jpg |
| `cardart/` | event_fx_irish_famine.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_irish_famine.jpg |
| `cardart/` | event_fx_huaynaputina.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_huaynaputina.jpg |
| `cardart/` | event_fx_bank_amsterdam.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_bank_amsterdam.jpg |
| `cardart/` | event_fx_calabria_quake.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_calabria_quake.jpg |
| `cardart/` | event_fx_vesuvius.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_vesuvius.jpg |
| `cardart/` | event_fx_chile_quake.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fx_chile_quake.jpg |
| `cardart/` | event_title_ship.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_title_ship.jpg |
| `cardart/` | event_title_parchment.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_title_parchment.jpg |
| `cardart/` | event_title_sea.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_title_sea.jpg |
| `cardart/` | event_boston_tea.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_boston_tea.jpg |
| `cardart/` | event_bumper_harvest.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_bumper_harvest.jpg |
| `cardart/` | event_cook_voyage.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_cook_voyage.jpg |
| `cardart/` | event_canton_system.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_canton_system.jpg |
| `cardart/` | event_fish_shoal.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_fish_shoal.jpg |
| `cardart/` | event_calm_seas.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_calm_seas.jpg |
| `cardart/` | event_canal_opened.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_canal_opened.jpg |
| `cardart/` | event_festival.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_festival.jpg |
| `cardart/` | event_cape_colony.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_cape_colony.jpg |
| `cardart/` | event_hard_winter.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_hard_winter.jpg |
| `cardart/` | event_drought.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_drought.jpg |
| `cardart/` | event_locusts.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_locusts.jpg |
| `cardart/` | event_merchant_hoi_an.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_merchant_hoi_an.jpg |
| `cardart/` | event_lisbon_quake.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_lisbon_quake.jpg |
| `cardart/` | event_petra.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_petra.jpg |
| `cardart/` | event_harbor_fire.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_harbor_fire.jpg |
| `cardart/` | event_merchant_coromandel.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_merchant_coromandel.jpg |
| `cardart/` | event_industrial_start.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_industrial_start.jpg |
| `cardart/` | event_angkor.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_angkor.jpg |
| `cardart/` | event_giza.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_giza.jpg |
| `cardart/` | event_chichen.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chichen.jpg |
| `cardart/` | event_great_wall.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_great_wall.jpg |
| `cardart/` | event_moai.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_moai.jpg |
| `cardart/` | event_machu_picchu.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_machu_picchu.jpg |
| `cardart/` | event_uluru.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_uluru.jpg |
| `cardart/` | event_zimbabwe.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_zimbabwe.jpg |
| `cardart/` | event_stonehenge.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_stonehenge.jpg |
| `cardart/` | event_franklin_kite.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_franklin_kite.jpg |
| `cardart/` | event_ellora_kailasa.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_ellora_kailasa.jpg |
| `cardart/` | event_famine.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_famine.jpg |
| `cardart/` | event_merchant_naha.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_merchant_naha.jpg |
| `cardart/` | event_shipworm.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_shipworm.jpg |
| `cardart/` | event_merchant_lamu.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_merchant_lamu.jpg |
| `cardart/` | event_principia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_principia.jpg |
| `cardart/` | event_new_plant.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_new_plant.jpg |
| `cardart/` | event_royal_charter.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_royal_charter.jpg |
| `cardart/` | event_trade_boom.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_trade_boom.jpg |
| `cardart/` | event_new_route.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_new_route.jpg |
| `cardart/` | event_monsoon_fail.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_monsoon_fail.jpg |
| `cardart/` | event_earthquake.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_earthquake.jpg |
| `cardart/` | event_storm.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_storm.jpg |
| `cardart/` | event_hurricane.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_hurricane.jpg |
| `cardart/` | event_piracy.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_piracy.jpg |
| `cardart/` | event_plague_wave.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_plague_wave.jpg |
| `cardart/` | event_great_fire.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_great_fire.jpg |
| `cardart/` | event_treasure_wreck.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_treasure_wreck.jpg |
| `cardart/` | event_zanzibar.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_zanzibar.jpg |
| `cardart/` | event_tsunami.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_tsunami.jpg |
| `cardart/` | event_anglo_dutch_war.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_anglo_dutch_war.jpg |
| `cardart/` | event_chart_north_sea.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_north_sea.jpg |
| `cardart/` | event_volcano.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_volcano.jpg |
| `cardart/` | event_chart_east_asia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_east_asia.jpg |
| `cardart/` | event_chart_caribbean.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_caribbean.jpg |
| `cardart/` | event_chart_mediterranean.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_mediterranean.jpg |
| `cardart/` | event_chart_indian_ocean.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_indian_ocean.jpg |
| `cardart/` | event_chart_southeast_asia.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_southeast_asia.jpg |
| `cardart/` | event_chart_west_africa.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_west_africa.jpg |
| `cardart/` | event_chart_world.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_world.jpg |
| `cardart/` | event_chart_pacific.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_pacific.jpg |
| `cardart/` | event_chart_south_america.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_south_america.jpg |
| `cardart/` | event_chart_west_europe.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_chart_west_europe.jpg |
| `cardart/` | event_gold_rush.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_gold_rush.jpg |
| `cardart/` | event_silver_fleet.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_silver_fleet.jpg |
| `cardart/` | event_peace_treaty.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_peace_treaty.jpg |
| `cardart/` | event_royal_patron.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_royal_patron.jpg |
| `cardart/` | event_regime_change.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_regime_change.jpg |
| `cardart/` | event_bank_crash.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_bank_crash.jpg |
| `cardart/` | event_sunk_cargo.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_sunk_cargo.jpg |
| `cardart/` | event_yellow_fever.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_yellow_fever.jpg |
| `cardart/` | event_scurvy.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_scurvy.jpg |
| `cardart/` | event_smallpox.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_smallpox.jpg |
| `cardart/` | event_blockade.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_blockade.jpg |
| `cardart/` | event_embargo.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_embargo.jpg |
| `cardart/` | event_uprising.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_uprising.jpg |
| `cardart/` | event_mutiny.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_mutiny.jpg |
| `cardart/` | event_smallpox.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_smallpox.jpg |
| `cardart/` | event_yellow_fever.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/event_yellow_fever.jpg |
| `town/` | london_diplomacy_1.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_diplomacy_2.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_diplomacy_3.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_palace.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_scholar_3.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_construction_stages_1.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_construction_stages_2.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_construction_stages_3.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_construction_stages_4.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_construction_stages_5.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_construction_kit.glb | 등록된 공사 소품 원저자; 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_workshop_tin.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | london_workshop_wool.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | amsterdam_house_2.glb | Kenney; Tim Steer / The Base Mesh (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | amsterdam_house_3.glb | Kenney; Tim Steer / The Base Mesh (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | amsterdam_yard_3.glb | Quaternius; Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | havana_bld_house_row.glb | Quaternius · CC0-1.0 | https://github.com/Papyszoo/CC0-Public-Domain-Models/blob/main/packs/quaternius-piratekit/models/environment_house1/environment_house1.glb |
| `town/` | istanbul_trade_1.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | istanbul_trade_2.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | istanbul_trade_3.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | veracruz_bld_bakery.glb | Kenney; Frakassets (Pixor); Kay Lousberg · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_bathhouse.glb | Kenney and Tim Steer (approved originals); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_carpenter.glb | Kenney; Tim Steer / The Base Mesh; M3-org · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_bld_chapel.glb | Kenney (original); Jaewoon Games (assembly and original detail geometry) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_customs.glb | Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_garden.glb | Kenney; Quaternius; Frakassets (Pixor); Jaewoon Games (derived layout) · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `town/` | veracruz_bld_granary.glb | Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_house_row.glb | Quaternius · CC0-1.0 | https://github.com/Papyszoo/CC0-Public-Domain-Models/blob/main/packs/quaternius-piratekit/models/environment_house1/environment_house1.glb |
| `town/` | veracruz_bld_hut.glb | Kenney (original); Jaewoon Games (assembly and original detail geometry) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_infirmary.glb | Kenney (approved CC0 source); Jaewoon Games (derived architecture) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_ropewalk.glb | Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_bld_school.glb | Kenney and Quaternius (approved originals); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_lighthouse.glb | Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | veracruz_bld_market_stalls.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_smithy.glb | Quaternius and Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | veracruz_bld_mill.glb | Quaternius; Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://poly.pizza/m/52yaPyaAAG |
| `town/` | veracruz_bld_warehouse.glb | Kenney and Tiny Treats (original); Jaewoon Games (assembly) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_temple.glb | Kenney and Quaternius (approved originals); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_watchtower.glb | Kenney (original); Jaewoon Games (assembly) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_bld_hospital.glb | Kenney (approved original chain); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_fort_wall.glb | Kenney; Quaternius; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | london_landmark_full.glb | The Base Mesh·Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | veracruz_bld_library.glb | Kenney; Quaternius; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_arsenal.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_trade_3.glb | Kenney; Frakassets (Pixor); Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_battle_1.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_battle_2.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_battle_3.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_bld_botanic.glb | Kenney; Quaternius; Frakassets (Pixor); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_dock_shed.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_yard_1.glb | Kenney; Tiny Treats; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_yard_2.glb | Kenney; Tiny Treats; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_bank_1.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bank_2.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_trade_1.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_trade_2.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_exchange.glb | Kenney; Frakassets (Pixor); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_tavern_3.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bank_3.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_suburb.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_guild_row.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_town_hall.glb | Kenney and Frakassets (approved originals); Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_theater.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_university.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_bld_well.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | veracruz_construction_kit.glb | Registered construction asset authors; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_construction_stages_1.glb | Registered construction asset authors; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | veracruz_diplomacy_1.glb | Kenney; Quaternius; Frakassets (Pixor); Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_construction_stages_5.glb | Registered construction asset authors; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_mansion.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_merchant.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_diplomacy_2.glb | Kenney; Quaternius; Frakassets (Pixor); Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_diplomacy_3.glb | Kenney; Quaternius; Frakassets (Pixor); Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_harbor_1.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_harbor_2.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_harbor_3.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_1.glb | Kenney; Jaewoon Games (registered modular architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_2.glb | Kenney; Jaewoon Games (registered modular architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_worker.glb | Kenney; Innerscene; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_landmark_base.glb | Kenney; Quaternius; registered construction asset authors; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | veracruz_house_artisan.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_3.glb | Kenney; Jaewoon Games (registered modular architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_house_villa.glb | Kenney; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_landmark_full.glb | Kenney; Quaternius; registered construction asset authors; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/castle-kit |
| `town/` | veracruz_workshop_cochineal.glb | Original CC0 authors; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_workshop_cocoa.glb | Original CC0 authors; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_tavern_2.glb | Kenney; Quaternius; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_scholar_1.glb | Kenney; Quaternius; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_palace.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_scholar_2.glb | Kenney; Quaternius; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_scholar_3.glb | Kenney; Quaternius; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_tavern_1.glb | Kenney; Tim Steer / The Base Mesh; M3-org glTF conversion; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_workshop_silver.glb | Original CC0 authors; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_yard_3.glb | Kenney; Tiny Treats; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | veracruz_workshop_vanilla.glb | Original CC0 authors; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | havana_bld_dock_shed.glb | Kenney; Jaewoon Games (registered-source architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | havana_bld_granary.glb | Kenney; Quaternius; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | havana_bld_market_stalls.glb | Kenney; Jaewoon Games (registered-source architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | havana_bld_warehouse.glb | Kenney; Tiny Treats; Jaewoon Games (registered-source architectural adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | havana_bld_well.glb | Quaternius; Kenney; Jaewoon Games (registered source adaptation) · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | havana_bld_garden.glb | Kenney; Quaternius; Frakassets (Pixor); Jaewoon Games (approved-source adaptation) · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `town/` | havana_bld_mill.glb | Quaternius; Kenney; Jaewoon Games (approved-source adaptation) · CC0-1.0 | https://poly.pizza/m/52yaPyaAAG |
| `town/` | veracruz_construction_stages_2.glb | Registered construction asset authors; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/english_bond_brick/english_bond_brick.glb |
| `town/` | veracruz_construction_stages_3.glb | Registered construction asset authors; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | veracruz_construction_stages_4.glb | Registered construction asset authors; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/fantasy-town-kit |
| `town/` | havana_bld_ropewalk.glb | Kenney; Tim Steer / The Base Mesh; M3-org; Jaewoon Games (registered-source adaptation) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `town/` | lisbon_landmark_full.glb | Quaternius; Tim Steer / The Base Mesh; ambientCG; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | canton_landmark_full.glb | Kenney; Quaternius; Polygonal Mind/ToxSam; ambientCG; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | hamburg_landmark_full.glb | Quaternius; Jaewoon Games (architectural adaptation) · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | gibraltar_landmark_full.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | hoi_an_landmark_full.glb | Polygonal Mind / ToxSam; Kenney · CC0-1.0 | https://github.com/ToxSam/cc0-models-Polygonal-Mind/blob/main/projects/lunar-year/RoomRoof.glb |
| `town/` | britain_bld_market_stalls.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | venice_landmark_full.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | britain_bld_mill.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | britain_plaza_center.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | britain_bld_well.glb | Quaternius · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | britain_street_lamp.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/graveyard-kit |
| `town/` | copenhagen_landmark_full.glb | Quaternius; Tim Steer / The Base Mesh; glTF conversion M3-org · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `town/` | creole_bld_market_stalls.glb | Quaternius; Jaewoon Games · CC0-1.0 | https://quaternius.com/packs/medievalvillage.html |
| `town/` | creole_street_lamp.glb | Kenney; Jaewoon Games · CC0-1.0 | https://kenney.nl/assets/graveyard-kit |

### 2026-12-10 교역품 원화 교체 (오너 지시)

기존 CC-BY-3.0 아이콘의 출처와 해시는 위 이력에 보존. 아래 투명 원화는 새 주체 원본이며 등록된 번호는 새 게임 사용권 확인 전까지 유지.

| 파일 | 출처 | 결과 SHA-256 |
|---|---|---|
| `goods/carpet.png` | PROJECT_ORIGINAL_ART, 오너 지시 ChatGPT 원화 | `4351fd773952cebe999b2968d39a6640d30d4df85987dc317248c5b34e6aad71` |
| `goods/linen.png` | PROJECT_ORIGINAL_ART, 오너 지시 ChatGPT 원화 | `e06c40c0961e8d286612c6d45e24b30107565543e0ed432f744fa39cbf6ef4bf` |
| `goods/tin.png` | PROJECT_ORIGINAL_ART, 오너 지시 ChatGPT 원화 | `0a8d8dba546bfdae77607da0a4acb39cb576c954dd67530430db3cf91c8e9ade` |
| `portraits/` | hero_portugal_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_01.png |
| `portraits/` | hero_portugal_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_02.png |
| `portraits/` | hero_portugal_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_06.png |
| `portraits/` | hero_portugal_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_04.png |
| `portraits/` | hero_portugal_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_03.png |
| `portraits/` | hero_portugal_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_05.png |
| `portraits/` | hero_korea_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea_v2_06.png |
| `portraits/` | hero_korea_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea_v2_03.png |
| `portraits/` | hero_korea_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea_v2_01.png |
| `portraits/` | hero_korea_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea_v2_05.png |
| `portraits/` | hero_korea_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea_v2_02.png |
| `portraits/` | hero_korea_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_korea_v2_04.png |
| `portraits/` | hero_swahili_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili_v2_03.png |
| `portraits/` | hero_swahili_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili_v2_01.png |
| `portraits/` | hero_swahili_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili_v2_05.png |
| `portraits/` | hero_swahili_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili_v2_06.png |
| `portraits/` | hero_swahili_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili_v2_02.png |
| `portraits/` | hero_swahili_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_swahili_v2_04.png |
| `portraits/` | hero_china_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china_v2_01.png |
| `portraits/` | hero_china_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china_v2_03.png |
| `portraits/` | hero_china_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china_v2_04.png |
| `portraits/` | hero_china_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china_v2_05.png |
| `portraits/` | hero_china_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china_v2_06.png |
| `portraits/` | hero_china_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_china_v2_02.png |
| `portraits/` | hero_portugal_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_01.png |
| `portraits/` | hero_portugal_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_02.png |
| `portraits/` | hero_portugal_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_03.png |
| `portraits/` | hero_portugal_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_04.png |
| `portraits/` | hero_portugal_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_05.png |
| `portraits/` | hero_portugal_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_portugal_v2_06.png |
| `portraits/` | hero_japan_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan_v2_01.png |
| `portraits/` | hero_japan_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan_v2_02.png |
| `portraits/` | hero_japan_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan_v2_03.png |
| `portraits/` | hero_japan_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan_v2_04.png |
| `portraits/` | hero_japan_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan_v2_05.png |
| `portraits/` | hero_japan_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_japan_v2_06.png |
| `portraits/` | hero_venice_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice_v2_01.png |
| `portraits/` | hero_venice_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice_v2_02.png |
| `portraits/` | hero_venice_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice_v2_03.png |
| `portraits/` | hero_venice_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice_v2_04.png |
| `portraits/` | hero_venice_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice_v2_05.png |
| `portraits/` | hero_venice_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_venice_v2_06.png |
| `portraits/` | hero_malabar_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar_v2_01.png |
| `portraits/` | hero_malabar_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar_v2_02.png |
| `portraits/` | hero_malabar_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar_v2_03.png |
| `portraits/` | hero_malabar_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar_v2_04.png |
| `portraits/` | hero_malabar_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar_v2_05.png |
| `portraits/` | hero_malabar_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_malabar_v2_06.png |
| `portraits/` | hero_ottoman_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman_v2_01.png |
| `portraits/` | hero_ottoman_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman_v2_04.png |
| `portraits/` | hero_ottoman_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman_v2_06.png |
| `portraits/` | hero_ottoman_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman_v2_02.png |
| `portraits/` | hero_ottoman_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman_v2_05.png |
| `portraits/` | hero_ottoman_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_ottoman_v2_03.png |
| `portraits/` | hero_england_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england_v2_01.png |
| `portraits/` | hero_england_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england_v2_06.png |
| `portraits/` | hero_england_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england_v2_04.png |
| `portraits/` | hero_england_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england_v2_05.png |
| `portraits/` | hero_england_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england_v2_02.png |
| `portraits/` | hero_england_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_england_v2_03.png |
| `portraits/` | hero_netherlands_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands_v2_02.png |
| `portraits/` | hero_netherlands_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands_v2_04.png |
| `portraits/` | hero_netherlands_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands_v2_01.png |
| `portraits/` | hero_netherlands_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands_v2_05.png |
| `portraits/` | hero_netherlands_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands_v2_03.png |
| `portraits/` | hero_netherlands_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_netherlands_v2_06.png |
| `portraits/` | hero_france_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france_v2_01.png |
| `portraits/` | hero_france_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france_v2_03.png |
| `portraits/` | hero_france_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france_v2_02.png |
| `portraits/` | hero_france_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france_v2_04.png |
| `portraits/` | hero_france_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france_v2_06.png |
| `portraits/` | hero_france_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_france_v2_05.png |
| `portraits/` | hero_spain_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain_v2_04.png |
| `portraits/` | hero_spain_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain_v2_02.png |
| `portraits/` | hero_spain_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain_v2_01.png |
| `portraits/` | hero_spain_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain_v2_03.png |
| `portraits/` | hero_spain_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain_v2_06.png |
| `portraits/` | hero_spain_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_spain_v2_05.png |
| `portraits/` | hero_denmark_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark_v2_06.png |
| `portraits/` | hero_denmark_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark_v2_02.png |
| `portraits/` | hero_denmark_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark_v2_03.png |
| `portraits/` | hero_denmark_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark_v2_04.png |
| `portraits/` | hero_denmark_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark_v2_05.png |
| `portraits/` | hero_denmark_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_denmark_v2_01.png |
| `portraits/` | hero_sweden_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden_v2_06.png |
| `portraits/` | hero_sweden_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden_v2_01.png |
| `portraits/` | hero_sweden_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden_v2_05.png |
| `portraits/` | hero_sweden_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden_v2_02.png |
| `portraits/` | hero_sweden_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden_v2_03.png |
| `portraits/` | hero_sweden_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_sweden_v2_04.png |
| `portraits/` | hero_new_spain_v2_02.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain_v2_02.png |
| `portraits/` | hero_new_spain_v2_06.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain_v2_06.png |
| `portraits/` | hero_new_spain_v2_05.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain_v2_05.png |
| `portraits/` | hero_new_spain_v2_01.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain_v2_01.png |
| `portraits/` | hero_new_spain_v2_04.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain_v2_04.png |
| `portraits/` | hero_new_spain_v2_03.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/hero_new_spain_v2_03.png |
| `portraits/` | npc_keeper_painter.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/npc_keeper_painter.png |
| `portraits/` | comp_c_linnaeus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_linnaeus.png |
| `portraits/` | comp_n_england.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_england.png |
| `portraits/` | comp_n_france.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_france.png |
| `portraits/` | comp_c_halley.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_halley.png |
| `portraits/` | comp_n_netherlands.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_netherlands.png |
| `portraits/` | comp_c_merian.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_merian.png |
| `portraits/` | comp_n_ottoman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_n_ottoman.png |
| `portraits/` | comp_c_leeuwenhoek.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_leeuwenhoek.png |
| `portraits/` | comp_c_harrison.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_harrison.png |
| `portraits/` | comp_c_huygens.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_huygens.png |
| `portraits/` | comp_c_franklin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_franklin.png |
| `portraits/` | comp_c_newton.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_newton.png |
| `portraits/` | comp_c_wren.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_wren.png |
| `portraits/` | comp_c_lind.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_lind.png |
| `portraits/` | comp_c_banks.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_banks.png |
| `portraits/` | comp_c_boyle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_boyle.png |
| `portraits/` | comp_c_papin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_papin.png |
| `portraits/` | comp_c_galileo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_c_galileo.png |
| `portraits/` | comp_t_pilgrim.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_pilgrim.png |
| `portraits/` | comp_t_nun.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_nun.png |
| `portraits/` | comp_t_monk.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_monk.png |
| `portraits/` | comp_t_priest.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_priest.png |
| `portraits/` | comp_t_bhikkhuni.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_bhikkhuni.png |
| `portraits/` | comp_t_scribe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_scribe.png |
| `portraits/` | comp_t_gunner.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_gunner.png |
| `portraits/` | comp_t_helmsman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_helmsman.png |
| `portraits/` | comp_t_navigator.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_navigator.png |
| `portraits/` | comp_t_boatswain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_boatswain.png |
| `portraits/` | comp_t_surgeon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_surgeon.png |
| `portraits/` | comp_t_purser.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_purser.png |
| `portraits/` | comp_h_france.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_france.png |
| `portraits/` | comp_h_ottoman.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_ottoman.png |
| `portraits/` | comp_h_england.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_england.png |
| `portraits/` | comp_h_new_spain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_new_spain.png |
| `portraits/` | comp_h_netherlands.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_netherlands.png |
| `portraits/` | comp_h_malabar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_malabar.png |
| `portraits/` | comp_h_swahili.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_swahili.png |
| `portraits/` | comp_h_japan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_japan.png |
| `portraits/` | comp_h_portugal.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_h_portugal.png |
| `portraits/` | comp_t_master_gunner.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_master_gunner.png |
| `portraits/` | comp_t_mate.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/Portraits/comp_t_mate.png |
| `monsters/` | siren.glb | Jaewoon Games (ChatGPT direct original) · PROJECT_ORIGINAL_ART | owner-directed-original-monster |
| `goods/` | oak_cask_grape.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_barley.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_rice.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_cane.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_maize.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_dried_fruit.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_grape_reserve.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_barley_reserve.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_rice_reserve.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_cane_reserve.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_cane_rope_reserve.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |
| `goods/` | oak_cask_cane_handles_reserve.png | Tim Steer / The Base Mesh; glTF conversion M3-org; 2D derivative Mare Essentia · CC0-1.0 | https://raw.githubusercontent.com/M3-org/base-meshes/2b944200d24c8a7caf698257a3047619d3ab9268/models/wood_barrel/wood_barrel.glb |

### 유럽 카드전 실시간 전투력 숫자틀 (v6 승인)

| 키 | 배포용 투명 PNG | 승인 SHA-256 | 크기 |
|---|---|---|---|
| `CardArt/ui_frame_power_europe` | `assets/cardart/ui_frame_power_europe.png` | `a5e51c9eea8dd76bbe995a0533a33014bafedab9719c4b8b553f1749e9e8242f` | 700×1000 |

기존 프로젝트 원본 `assets/cardart/ui_frame_europe.png` (`49affca4414e40d384e7a28bfa843f71fa51d894f0ea50c5a3f3fcd5b06e3d44`)과 신규 인레이 벡터 `assets/cardart/src/europe-inlaid.svg` (`c6134ed66b3bb413795223ff11d3e49bf88a70a7b17d846586cf7d696a08a9af`)에 숫자 홈과 금속 모서리의 깊이·광원을 계산해 원본 테두리와 이어 붙인 PROJECT_ORIGINAL_ART. `assets/cardart/src/compose_europe_power_frame.py`로 같은 PNG SHA-256을 재현한다. 상대적 숫자 자리 중심 X=0.106, Y=0.058. PNG에 숫자·등급 문자는 넣지 않고 게임에서 실제 값을 표시한다. 기존 문화권 원본, 청동·은·금 등급틀, 다른 문화권 시안, 기존 등록번호는 교체하지 않는다. 신규 등록은 무료(`expectedPrice: 0`)만 허용한다.

### 카드전 상세 배치 발동 표식

`CardArt/ui_card_trigger_deploy`는 배치 순간을 뜻하는 128×128 투명 원화(PROJECT_ORIGINAL_ART)다. 카드 면이나 타격 결과를 나타내지 않고 승인된 상세 오른쪽 발동 라벨에만 사용한다. 승인 PNG SHA-256 `63787168d45aa122ea6980be25743b8fb212fb3cf55e67f382e62ad668367df3`; 제작 SVG `assets/cardart/src/ui_card_trigger_deploy.svg` SHA-256 `fdd9609846c39c08db5854bae408afda2b6fe81c7075958a77a6b7c851097b25`. 등록은 `expectedPrice: 0`까지만 허용한다.

### 북미·오세아니아 고해상도 해도 (2026-12-12)

| 등록 키 | 원본 | 원본 SHA-256 |
| --- | --- | --- |
| `CardArt/event_chart_north_america` | `cardart/event_chart_north_america.jpg`, 1920×1080 | `a3dcff446fa30e52a4dfcdb4c1b64f031c7d31c31239b3fe07ce1fbec75d0482` |
| `CardArt/event_chart_oceania` | `cardart/event_chart_oceania.jpg`, 1920×1080 | `533477d223a91f55084c3f2af353afa591b5e1e434966a53052d136378fb9135` |

마레의 테두리·나침반·제호·격자를 새로 조판한 프로젝트 원화(`PROJECT_ORIGINAL_ART`)다. 이전 지도 확대나 생성형 해안 그리기가 아니다. 해안·담수 형태에만 Natural Earth v5.1.2 1:50m 공개 도메인 [land / lakes](https://github.com/nvkelso/natural-earth-vector/tree/v5.1.2/50m_physical) 자료를 사용했다. [배포자의 약관](https://www.naturalearthdata.com/about/terms-of-use/)을 따른다. 배경에는 항구 아이콘을 굽지 않았고, 게임 표시는 `cardart/regional-chart-projection.json`에 기록된 동일 투영과 기존 항구 좌표를 써야 한다. 두 해도는 새 항구·국가·지역을 해금하지 않는다.

등록은 기존 이미지 해시 승인·기존 Roblox 권한 등록 경로를 사용하며 신규 업로드 요청의 `expectedPrice`는 0이다. 자산 번호·체험 권한·실제 사용 여부는 별도 기록한다.

별도 보강: `CardArt/event_chart_cape_indian_ocean` (1920×1080, `085243dcaf5a3ce493d31359d47a5f9e0d8a2ab4b8888d87554a1773b7d705d9`)는 희망봉부터 남서 인도양까지의 실제 지형 전용이다. 동일 Natural Earth v5.1.2 1:50m 공개 도메인 자료·투영 원장·해시 승인 및 정확한 `expectedPrice=0`을 사용한다. 케이프타운·모잠비크·킬와·잔지바르·몸바사·모가디슈·포트루이 7항구 좌표를 대조했으며, 서아프리카·기존 인도양 해도를 교체하지 않는다.
| `cardart/` | zoo_frigatebird.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_frigatebird.png |
| `cardart/` | zoo_giant_clam.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_giant_clam.png |
| `cardart/` | zoo_indian_elephant.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_indian_elephant.png |
| `cardart/` | zoo_koi.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_koi.png |
| `cardart/` | zoo_komodo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_komodo.png |
| `cardart/` | zoo_lagoon_birds.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_lagoon_birds.png |
| `cardart/` | zoo_mahi.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_mahi.png |
| `cardart/` | zoo_manatee.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_manatee.png |
| `cardart/` | zoo_metamorphosis.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_metamorphosis.png |
| `cardart/` | zoo_nautilus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_nautilus.png |
| `cardart/` | zoo_ostrich.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_ostrich.png |
| `cardart/` | zoo_parrot.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_parrot.png |
| `cardart/` | zoo_peacock.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_peacock.png |
| `cardart/` | zoo_pearl_oyster.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_pearl_oyster.png |
| `cardart/` | zoo_pelican.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_pelican.png |
| `cardart/` | zoo_penguin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_penguin.png |
| `cardart/` | zoo_sea_cucumber.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_sea_cucumber.png |
| `cardart/` | zoo_sea_lion.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_sea_lion.png |
| `cardart/` | zoo_sea_snake.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_sea_snake.png |
| `cardart/` | zoo_barracuda.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_barracuda.png |
| `cardart/` | zoo_bird_paradise.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_bird_paradise.png |
| `cardart/` | zoo_blue_whale.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_blue_whale.png |
| `cardart/` | zoo_chameleon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_chameleon.png |
| `cardart/` | zoo_cormorant.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_cormorant.png |
| `cardart/` | zoo_lobster_blue.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_lobster_blue.png |
| `cardart/` | zoo_swordfish.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_swordfish.png |
| `cardart/` | zoo_tern.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_tern.png |
| `cardart/` | am_cod_grand.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_cod_grand.png |
| `cardart/` | am_beaver.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_beaver.png |
| `cardart/` | am_bison.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_bison.png |
| `cardart/` | am_iguana.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_iguana.png |
| `cardart/` | am_jaguar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_jaguar.png |
| `cardart/` | am_toucan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_toucan.png |
| `cardart/` | am_macaw.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_macaw.png |
| `cardart/` | am_anaconda.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_anaconda.png |
| `cardart/` | am_piranha.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_piranha.png |
| `cardart/` | am_sloth.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_sloth.png |
| `cardart/` | am_llama.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_llama.png |
| `cardart/` | am_condor.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_condor.png |
| `cardart/` | am_hummingbird.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_hummingbird.png |
| `cardart/` | am_turtle_green.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_turtle_green.png |
| `cardart/` | am_manowar_jelly.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_manowar_jelly.png |
| `cardart/` | am_lobster_spiny.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_lobster_spiny.png |
| `cardart/` | pac_kangaroo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_kangaroo.png |
| `cardart/` | pac_koala.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_koala.png |
| `cardart/` | pac_kiwi.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_kiwi.png |
| `cardart/` | pac_humpback.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_humpback.png |
| `cardart/` | pac_sea_otter.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_sea_otter.png |
| `cardart/` | pac_platypus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_platypus.png |
| `cardart/` | pac_tasmanian_devil.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_tasmanian_devil.png |
| `cardart/` | pac_birdwing.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_birdwing.png |
| `cardart/` | pac_emu.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_emu.png |
| `cardart/` | pac_giant_tortoise.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_giant_tortoise.png |
| `cardart/` | pac_marine_iguana.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_marine_iguana.png |
| `cardart/` | pac_moa_bones.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_moa_bones.png |
| `cardart/` | pac_great_barrier_fish.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_great_barrier_fish.png |
| `cardart/` | am_moose.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_moose.png |
| `cardart/` | am_manatee_carib.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_manatee_carib.png |
| `cardart/` | am_flamingo_carib.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_flamingo_carib.png |
| `cardart/` | geo_aleutians.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_aleutians.png |
| `cardart/` | geo_amazon_mouth.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_amazon_mouth.png |
| `cardart/` | geo_andes.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_andes.png |
| `cardart/` | geo_atoll.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_atoll.png |
| `cardart/` | geo_aurora.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_aurora.png |
| `cardart/` | geo_azores_high.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_azores_high.png |
| `cardart/` | geo_bahama_banks.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_bahama_banks.png |
| `cardart/` | finance_bill_exchange.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/finance_bill_exchange.png |
| `cardart/` | finance_marine_insurance.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/finance_marine_insurance.png |
| `cardart/` | food_sourdough.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/food_sourdough.png |
| `naval/` | sea_arabian_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_arabian_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_atlantic_islands_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_baltic_far.glb | Kenney; Quaternius; CreativeTrio · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `naval/` | sea_baltic_mid.glb | Kenney; Quaternius (북해 등대 원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_atlantic_islands_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_bengal_far.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `naval/` | sea_bengal_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `terrain/` | field_calicut_pepper.glb | Mare Essentia · Kenney CC0 mesh derivatives · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `terrain/` | field_venice_murano.glb | Mare Essentia · derived from Quaternius and Kenney · CC0-1.0 | https://opengameart.org/content/lowpoly-medieval-buildings |
| `cardart/` | bot_busan_paddy_specimen.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_busan_paddy_specimen.png |
| `cardart/` | lang_ledger.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lang_ledger.png |
| `cardart/` | bot_willow.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_willow.png |
| `cardart/` | relic_ship_log.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_ship_log.png |
| `cardart/` | bot_herbarium.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_herbarium.png |
| `cardart/` | bot_willow_notes.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_willow_notes.png |
| `cardart/` | med_willow_bark.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/med_willow_bark.png |
| `cardart/` | arch_arsenal.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/arch_arsenal.png |
| `cardart/` | relic_arsenal.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_arsenal.png |
| `cardart/` | site_basra_canals.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_basra_canals.png |
| `cardart/` | me_al_jazari_elephant_clock.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_al_jazari_elephant_clock.png |
| `cardart/` | geo_malacca_strait.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_malacca_strait.png |
| `cardart/` | sa_melaka_shared_market.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/sa_melaka_shared_market.png |
| `cardart/` | bot_lotus.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_lotus.png |
| `cardart/` | me_mesopotamian_marsh_habitat.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_mesopotamian_marsh_habitat.png |
| `cardart/` | relic_swahili_door.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_swahili_door.png |
| `cardart/` | af_kilwa_mosque_vaults.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_kilwa_mosque_vaults.png |
| `cardart/` | geo_persian_gulf.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_persian_gulf.png |
| `cardart/` | me_persian_qanat.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_persian_qanat.png |
| `cardart/` | am_maya_stela.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_maya_stela.png |
| `cardart/` | am_maya_venus_tables.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_maya_venus_tables.png |
| `cardart/` | am_obsidian_aztec.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_obsidian_aztec.png |
| `cardart/` | am_chinampa_raised_fields.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_chinampa_raised_fields.png |
| `cardart/` | am_inca_quipu.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_inca_quipu.png |
| `cardart/` | site_machu_picchu.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_machu_picchu.png |
| `cardart/` | am_qhapaq_nan_engineering.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_qhapaq_nan_engineering.png |
| `cardart/` | relic_gold_weights.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_gold_weights.png |
| `cardart/` | site_cape_castle.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_cape_castle.png |
| `cardart/` | af_ahmad_baba_1615.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_ahmad_baba_1615.png |
| `cardart/` | relic_gamelan.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_gamelan.png |
| `cardart/` | sa_borobudur_story_reliefs.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/sa_borobudur_story_reliefs.png |
| `cardart/` | relic_fan.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_fan.png |
| `cardart/` | ea_jikji_movable_type.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_jikji_movable_type.png |
| `cardart/` | ea_hunminjeongeum_haerye.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_hunminjeongeum_haerye.png |
| `cardart/` | bot_ginseng_root.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_ginseng_root.png |
| `cardart/` | ea_donguibogam_1613.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ea_donguibogam_1613.png |
| `cardart/` | relic_astrolabe.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_astrolabe.png |
| `cardart/` | geo_bosphorus.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_bosphorus.png |
| `cardart/` | me_ibn_sina_canon.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/me_ibn_sina_canon.png |
| `cardart/` | site_ayutthaya.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_ayutthaya.png |
| `cardart/` | bot_orchid.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_orchid.png |
| `cardart/` | sa_angkor_water_network.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/sa_angkor_water_network.png |
| `cardart/` | site_goree.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_goree.png |
| `cardart/` | af_timbuktu_important_stars.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_timbuktu_important_stars.png |
| `cardart/` | af_sahel_justice_manuscript.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/af_sahel_justice_manuscript.png |
| `cardart/` | phi_scientific_method.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phi_scientific_method.png |
| `cardart/` | law_code_interpretation.jpg | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/law_code_interpretation.png |
| `cardart/` | geo_sound_survey.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_sound_survey.png |
| `cardart/` | site_copenhagen_castle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_copenhagen_castle.png |
| `cardart/` | geo_skerries.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_skerries.png |
| `cardart/` | geo_sound_survey.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_sound_survey.png |
| `cardart/` | geo_fjord.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_fjord.png |
| `cardart/` | site_copenhagen_castle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_copenhagen_castle.png |
| `cardart/` | site_bryggen.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_bryggen.png |
| `cardart/` | geo_gulf_finland.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_gulf_finland.png |
| `cardart/` | zoo_eider.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_eider.png |
| `cardart/` | geo_skerries.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_skerries.png |
| `cardart/` | min_amber_raw.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_amber_raw.png |
| `cardart/` | zoo_elk.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_elk.png |
| `cardart/` | zoo_puffin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_puffin.png |
| `cardart/` | bot_juniper.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_juniper.png |
| `cardart/` | chem_glass.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/chem_glass.png |
| `cardart/` | bot_cork_oak.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_cork_oak.png |
| `cardart/` | geo_canary_current.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_canary_current.png |
| `cardart/` | geo_mistral.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_mistral.png |
| `cardart/` | bot_citrus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_citrus.png |
| `cardart/` | phy_pendulum.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phy_pendulum.png |
| `cardart/` | arch_harbor_crane.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/arch_harbor_crane.png |
| `cardart/` | phi_rationalism.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phi_rationalism.png |
| `cardart/` | phi_social_contract.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phi_social_contract.png |
| `cardart/` | phi_enlightenment.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phi_enlightenment.png |
| `cardart/` | nav_longitude_problem.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/nav_longitude_problem.png |
| `cardart/` | geo_cape_good_hope.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_cape_good_hope.png |
| `cardart/` | geo_monsoon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_monsoon.png |
| `cardart/` | phy_boyle_law.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phy_boyle_law.png |
| `cardart/` | phy_gravity.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phy_gravity.png |
| `cardart/` | phy_newcomen_engine.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phy_newcomen_engine.png |
| `cardart/` | bot_binomial.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_binomial.png |
| `cardart/` | art_masterpiece.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/art_masterpiece.png |
| `cardart/` | site_brodgar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_brodgar.png |
| `cardart/` | site_carnac.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_carnac.png |
| `cardart/` | site_rouen_cathedral.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_rouen_cathedral.png |
| `cardart/` | site_giants_causeway.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_giants_causeway.png |
| `cardart/` | site_hagia_sophia.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_hagia_sophia.png |
| `cardart/` | site_parthenon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_parthenon.png |
| `cardart/` | site_petra.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_petra.png |
| `cardart/` | site_pharos.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_pharos.png |
| `cardart/` | site_sphinx.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_sphinx.png |
| `cardart/` | site_pyramid.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_pyramid.png |
| `cardart/` | site_stonehenge.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_stonehenge.png |
| `cardart/` | relic_ife_head.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_ife_head.png |
| `cardart/` | site_timbuktu.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_timbuktu.png |
| `cardart/` | relic_benin_bronzes.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_benin_bronzes.png |
| `cardart/` | relic_mansa_musa.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_mansa_musa.png |
| `cardart/` | site_kilwa.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_kilwa.png |
| `cardart/` | relic_kilwa_coins.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_kilwa_coins.png |
| `cardart/` | site_cape_table.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_cape_table.png |
| `cardart/` | site_great_zimbabwe.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_great_zimbabwe.png |
| `cardart/` | site_taj_agra.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_taj_agra.png |
| `cardart/` | site_hampi.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_hampi.png |
| `cardart/` | site_sanchi.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_sanchi.png |
| `cardart/` | relic_iron_pillar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_iron_pillar.png |
| `cardart/` | site_borobudur.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_borobudur.png |
| `cardart/` | site_bagan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_bagan.png |
| `cardart/` | site_malacca_fort.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_malacca_fort.png |
| `cardart/` | site_angkor.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_angkor.png |
| `cardart/` | site_himeji.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_himeji.png |
| `cardart/` | relic_zheng_he_fleet.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_zheng_he_fleet.png |
| `cardart/` | relic_scroll_painting.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_scroll_painting.png |
| `cardart/` | site_forbidden_city.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_forbidden_city.png |
| `cardart/` | site_tenochtitlan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_tenochtitlan.png |
| `cardart/` | site_chichen_itza.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_chichen_itza.png |
| `cardart/` | site_teotihuacan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_teotihuacan.png |
| `cardart/` | geo_tides.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_tides.png |
| `cardart/` | relic_sextant.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_sextant.png |
| `cardart/` | zoo_camel.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_camel.png |
| `cardart/` | zoo_albatross.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_albatross.png |
| `cardart/` | zoo_bengal_tiger.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_bengal_tiger.png |
| `cardart/` | zoo_crab_hermit.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_crab_hermit.png |
| `cardart/` | zoo_arctic_fox.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_arctic_fox.png |
| `cardart/` | zoo_crane.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_crane.png |
| `cardart/` | zoo_flamingo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_flamingo.png |
| `cardart/` | zoo_elephant.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_elephant.png |
| `cardart/` | zoo_cuttlefish.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_cuttlefish.png |
| `cardart/` | zoo_manta.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_manta.png |
| `cardart/` | zoo_flamingo_lake.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_flamingo_lake.png |
| `cardart/` | zoo_hippo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_hippo.png |
| `cardart/` | zoo_octopus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_octopus.png |
| `cardart/` | zoo_skate.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_skate.png |
| `cardart/` | zoo_sea_turtle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_sea_turtle.png |
| `cardart/` | zoo_seahorse.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_seahorse.png |
| `cardart/` | zoo_reindeer.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_reindeer.png |
| `cardart/` | zoo_whale_shark.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_whale_shark.png |
| `cardart/` | relic_viking_ship.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_viking_ship.png |
| `cardart/` | min_swedish_iron.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_swedish_iron.png |
| `cardart/` | site_dejima.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_dejima.png |
| `cardart/` | relic_woodblock.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_woodblock.png |
| `cardart/` | min_garnet.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_garnet.png |
| `cardart/` | min_agate.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_agate.png |
| `cardart/` | site_zanzibar_stone.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_zanzibar_stone.png |
| `cardart/` | am_copper_native.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_copper_native.png |
| `cardart/` | am_limestone_cenote.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_limestone_cenote.png |
| `cardart/` | bot_pepper_vine.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_pepper_vine.png |
| `cardart/` | min_silver_ore.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_silver_ore.png |
| `cardart/` | bot_banyan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_banyan.png |
| `cardart/` | bot_clove_tree.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_clove_tree.png |
| `cardart/` | am_aztec_calendar.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_aztec_calendar.png |
| `cardart/` | min_copper_ingot.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_copper_ingot.png |
| `cardart/` | bot_coconut.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_coconut.png |
| `cardart/` | bot_mangrove.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_mangrove.png |
| `cardart/` | min_falun_copper.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_falun_copper.png |
| `cardart/` | site_cochin_nets.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_cochin_nets.png |
| `cardart/` | geo_harmattan.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_harmattan.png |
| `cardart/` | min_quartz.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_quartz.png |
| `cardart/` | min_amber.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_amber.png |
| `cardart/` | lang_flag_signals.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lang_flag_signals.png |
| `cardart/` | bot_birch.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_birch.png |
| `cardart/` | ast_orion.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ast_orion.png |
| `cardart/` | ship_planks.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ship_planks.png |
| `cardart/` | lang_runes.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lang_runes.png |
| `cardart/` | phy_buoyancy.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phy_buoyancy.png |
| `cardart/` | med_plague_quarantine.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/med_plague_quarantine.png |
| `cardart/` | am_cacao_pod.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_cacao_pod.png |
| `cardart/` | bot_protea.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_protea.png |
| `cardart/` | geo_fuji.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_fuji.png |
| `cardart/` | geo_typhoon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_typhoon.png |
| `cardart/` | pac_taro.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_taro.png |
| `cardart/` | pac_hibiscus.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_hibiscus.png |
| `cardart/` | pac_kauri_tree.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/pac_kauri_tree.png |
| `cardart/` | relic_carthage_coin.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_carthage_coin.png |
| `cardart/` | geo_red_sea.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_red_sea.png |
| `cardart/` | site_persepolis.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_persepolis.png |
| `cardart/` | relic_brahma_statue.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_brahma_statue.png |
| `cardart/` | min_sapphire.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_sapphire.png |
| `cardart/` | site_manila_intramuros.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_manila_intramuros.png |
| `cardart/` | relic_lacquer_box.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_lacquer_box.png |
| `cardart/` | site_shwedagon.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_shwedagon.png |
| `cardart/` | bot_nutmeg_tree.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_nutmeg_tree.png |
| `cardart/` | site_elmina_castle.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_elmina_castle.png |
| `cardart/` | mys_bermuda.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/mys_bermuda.png |
| `cardart/` | mys_sargasso.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/mys_sargasso.png |
| `cardart/` | wx_great_storm.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/wx_great_storm.png |
| `cardart/` | goods_linen.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/goods_linen.png |
| `cardart/` | good_cheese.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_cheese.png |
| `cardart/` | good_wine.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_wine.png |
| `cardart/` | lang_manuscript_reading.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/lang_manuscript_reading.png |
| `cardart/` | good_salt_trade.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_salt_trade.png |
| `cardart/` | good_pepper.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_pepper.png |
| `cardart/` | ast_solar_eclipse.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ast_solar_eclipse.png |
| `cardart/` | good_coffee.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_coffee.png |
| `cardart/` | culture_oral_history.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/culture_oral_history.png |
| `cardart/` | bot_rice_paddy.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_rice_paddy.png |
| `naval/` | sea_biscay_far.glb | Kenney; Quaternius · CC0-1.0 | https://kenney.nl/assets/nature-kit |
| `naval/` | sea_gulf_mexico_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_biscay_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_caribbean_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_east_china_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_channel_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_east_china_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_pacific_south_america_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_iberian_atlantic_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_north_sea_mid.glb | Kenney; Quaternius (북해 등대 원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_iberian_atlantic_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_japan_sea_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_japan_sea_mid.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_malacca_mid.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_malabar_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_north_atlantic_america_far.glb | Kenney · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_west_africa_far.glb | Kenney (원본), 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_spice_islands_far.glb | Kenney (원본), 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_swahili_far.glb | Kenney (원본), 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_med_west_mid.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_red_sea_mid.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_south_china_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_south_pacific_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_spice_islands_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_north_atlantic_america_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_west_africa_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_malabar_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_north_pacific_mid.glb | 개별 원본 표기 참조; 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `naval/` | sea_swahili_mid.glb | Kenney (원본); 재운게임즈 (가공) · CC0-1.0 | https://kenney.nl/assets/pirate-kit |
| `cardart/` | phy_magnetism.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phy_magnetism.png |
| `cardart/` | good_tea.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_tea.png |
| `cardart/` | relic_compass.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_compass.png |
| `cardart/` | good_porcelain.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/good_porcelain.png |
| `cardart/` | am_silver_ore_potosi.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/am_silver_ore_potosi.png |
| `cardart/` | wx_thunderstorm.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/wx_thunderstorm.png |
| `cardart/` | phi_scientific_method.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/phi_scientific_method.png |
| `cardart/` | ast_old_observer.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/ast_old_observer.png |
| `cardart/` | chem_indigo.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/chem_indigo.png |
| `cardart/` | site_pompeii.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/site_pompeii.png |
| `cardart/` | min_vesuvius.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/min_vesuvius.png |
| `cardart/` | bot_new_seeds.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_new_seeds.png |
| `cardart/` | geo_fisherman_tale.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_fisherman_tale.png |
| `cardart/` | geo_dogger_bank.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/geo_dogger_bank.png |
| `cardart/` | zoo_narwhal.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/zoo_narwhal.png |
| `cardart/` | bot_flax.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/bot_flax.png |
| `cardart/` | relic_hansa_seal.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_hansa_seal.png |
| `cardart/` | relic_viking_helm.png | hans1177 (owner) · PROJECT_ORIGINAL_ART | dropbox:/Vibe2Transfer/inbox/CardArt/relic_viking_helm.png |
| `animals/` | goose.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | alpaca.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | guinea_fowl.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | giraffe.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pheasant.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | muscovy_duck.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_emu.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_beaver.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_hippo.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_komodo.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | guinea_pig.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | cheetah.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | hyena.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | deer.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_sloth.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_jaguar.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_walrus.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_whale_shark.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_turtle_green.glb | Mare Essentia / ChatGPT direct original modeling · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | lion.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | leopard.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | brown_bear.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_marine_iguana.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_kangaroo.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_koala.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | reindeer.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | quail.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_sea_eagle.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | water_buffalo.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | yak.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | rhino.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | wolf.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zebra.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_bengal_tiger.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_arctic_fox.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_barracuda.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_flying_fish.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_mackerel.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_mahi.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_orca.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_peacock.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_ostrich.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_polar_bear.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_penguin.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_swordfish.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_squid_giant.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_sperm_whale.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_condor.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_flamingo_carib.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_hummingbird.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_macaw.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_moose.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_toucan.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_kiwi.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_platypus.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_tasmanian_devil.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_cod.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_macaque.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_oryx.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_salmon.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_bison.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_barbary_ape.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_orangutan.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_herring.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_dolphin.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_stingray.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_tuna.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_whale.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_beaver.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_gannet.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | am_bald_eagle.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_giant_panda.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_gull.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_lobster.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_oyster.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_crab_hermit.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_albatross.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_elk.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | camel.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | turkey.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_frigatebird.glb | Mare Essentia project / OpenAI Dot-assisted procedural geometry and motion · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_manatee.glb | Mare Essentia project — original model authored by the OpenAI assistant · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | duck_v2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | goat_v2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | pac_sea_otter.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_dugong.glb | Mare Essentia project — original model authored by the OpenAI assistant · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_flamingo.glb | Mare Essentia project / OpenAI Dot-assisted procedural geometry and motion · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_narwhal.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_pelican.glb | Mare Essentia project / OpenAI Dot-assisted procedural geometry and motion · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `animals/` | zoo_seal.glb | Mare Essentia project (ChatGPT-assisted procedural Blender model, animation and texture) · PROJECT_ORIGINAL_ART | owner-directed-original-production |
| `portraits/` | face_eastasia_f_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_eastasia_f_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_eastasia_m_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_eastasia_m_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_europe_f_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_europe_f_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_europe_m_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_europe_m_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_mideast_f_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_mideast_f_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_mideast_m_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_mideast_m_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_southafrica_f_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_southafrica_f_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_southafrica_m_idle.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `portraits/` | face_southafrica_m_smile.png | Mare Essentia (Claude 감독, 코드로 그린 원본) · PROJECT_ORIGINAL_ART | tools/faces/draw_faces.py |
| `people/` | male_peasant_plain_body.glb | Simple RPG modular armor (CC0) — 수석코치 가공(가슴 돌출 완화·다이아 장식/견갑 제거) · CC0-1.0 | https://github.com/hans1177/jaewoon-games/issues/20742#issuecomment-8009144346 |

| `animals/` | alpaca_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_bald_eagle_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_bison_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_condor_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_flamingo_carib_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_hummingbird_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_jaguar_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_macaw_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_moose_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_sloth_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_toucan_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | am_turtle_green_r2.glb | Mare Essentia / ChatGPT direct original modeling · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `monsters/` | boss_g16_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | boss_g27_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | boss_g32_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | boss_g42_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | boss_g47_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | boss_g48_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | camel_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | cat_v2_r2.glb | drummyfish · CC0-1.0 · 정점색 리비전 r2 | https://opengameart.org/content/simple-cat |
| `animals/` | cheetah_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `monsters/` | demon_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | discovery_seagull_r2.glb | Scott Petrovic (Mesh2Motion) · CC0-1.0 · 정점색 리비전 r2 | https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/static/assets/bird/variations/seagull.glb |
| `animals/` | discovery_whale_r2.glb | Scott Petrovic (Mesh2Motion) · CC0-1.0 · 정점색 리비전 r2 | https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/017169ae6f7574d8fa75d893c38c2776386ca40b/static/assets/shark/variations/whale.glb |
| `animals/` | donkey-rig_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | donkey_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | duck_v2_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `monsters/` | ghost_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | giraffe_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | goat_v2_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | goose_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | guinea_fowl_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | guinea_pig_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | hyena_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | leopard_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | lion_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | muscovy_duck_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pac_emu_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pac_kiwi_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pac_platypus_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pac_sea_otter_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pac_tasmanian_devil_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pheasant_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | pigeon_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | quail_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | reindeer_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | rhino_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `monsters/` | ruin_guardian_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | siren_r2.glb | Jaewoon Games (ChatGPT direct original) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-monster |
| `monsters/` | skeleton-mage_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `monsters/` | skeleton-warrior_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | turkey_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `monsters/` | umibozu_apparition_r2.glb | Mare Essentia project · see original · 정점색 리비전 r2 | derived |
| `animals/` | water_buffalo_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | yak_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zebra_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_albatross_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_barbary_ape_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_barracuda_r2.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_beaver_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_bengal_tiger_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_cod_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_crab_hermit_r2.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_dolphin_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_dugong_r2.glb | Mare Essentia project — original model authored by the OpenAI assistant · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_elk_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_flamingo_r2.glb | Mare Essentia project / OpenAI Dot-assisted procedural geometry and motion · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_flying_fish_r2.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_frigatebird_r2.glb | Mare Essentia project / OpenAI Dot-assisted procedural geometry and motion · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_gannet_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_giant_panda_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_gull_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_herring_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_hippo_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_lobster_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_mackerel_r2.glb | Mare Essentia / ChatGPT · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_mahi_r2.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_manatee_r2.glb | Mare Essentia project — original model authored by the OpenAI assistant · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_narwhal_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_orangutan_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_orca_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_oryx_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_ostrich_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_oyster_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_peacock_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_pelican_r2.glb | Mare Essentia project / OpenAI Dot-assisted procedural geometry and motion · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_penguin_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_salmon_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_sea_eagle_r2.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_seal_r2.glb | Mare Essentia project (ChatGPT-assisted procedural Blender model, animation and texture) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_sperm_whale_r2.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_squid_giant_r2.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_stingray_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_swordfish_r2.glb | Jaewoon Games / ChatGPT original modeling · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_tuna_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_walrus_r2.glb | Mare Essentia project (ChatGPT-assisted original production) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |
| `animals/` | zoo_whale_r2.glb | Mare Essentia project original (vibe animal generator) · PROJECT_ORIGINAL_ART · 정점색 리비전 r2 | owner-directed-original-production |

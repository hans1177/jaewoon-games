# 자산 등록·관리 지시서 (필독)

> **신규·재제작 원화 제재 예방 (2026-12-04 오너 지시):** 인물 원화에는 여성 가슴골이 보이지 않도록 시대에 맞는 불투명 복식으로 가린다. 나체·속옷 노출·선정적 자세 및 구도도 금지한다. 이미 등록된 기존 원화는 추가 재검사·교체하지 않는다. 신규 제작 및 이미 지시된 재제작에만 적용하고 기존 제작·등록 절차와 검사만 사용한다. 별도 검사·승인 단계·등록기 추가 금지. 전투·검술·총격·해전·전쟁은 비잔혹한 역사 회화로 표현하며, 사실적인 혈흔·피 분출·신체 절단·장기 노출·고문·잔혹한 처형 묘사는 금지한다. 무기 충돌·불꽃·먼지·연기·폭발 등 비혈흔 연출로 역동성을 유지한다.

> **인물 사실 묘사 공통 필수 규칙 (2026-11-28 오너 지시):** 인물이 등장할 때 미남·미녀로 획일화하거나 미화하지 않는다. 나이·직업·생활환경에 맞는 얼굴형, 체형, 피부 결, 주름, 비대칭, 머리와 손, 자연스러운 표정과 자세를 사실적으로 묘사한다. 현대 모델 같은 외모·보정 피부·과장된 미형·문화권 고정관념을 피하고 인물마다 개성을 살린다. 기존 역사 고증·회화 화풍·실존 인물 얼굴 제한을 지키며 인물이 없는 소재에는 사람을 억지로 추가하지 않는다.

**ChatGPT·Claude·Codex·바이브코딩 도구 등 누구든 `mare-essentia`에 원화·UI·아이콘·카드·모델 자산을 만들거나 등록·교체할 때 반드시 읽고 그대로 따른다.**
루트 `AGENTS.md` 전역 금지 규칙과 `docs/RULES.md`가 우선한다. 개발 검사·자동 검증기·Studio 점검은 [루트의 현재 개발 정책](../../../AGENTS.md#development-policy)을 따른다. 제작 순서와 슬롯 기록은 [제작 지시서 지도](BRIEF_MAP.md)를 따른다.

## 1. 절대 금지: 256색 자산 (2026-11-24 오너 지시)
- **카드배틀 원화, 지식카드, 지도자, 메뉴 원화, UI 틀, 아이콘 시트 등 모든 이미지 자산은 풀컬러(24비트 RGB / 32비트 RGBA)만 등록한다.**
- 다음은 **등록 금지**:
  - PNG 팔레트 모드(`P`, 8비트 인덱스 색), 1비트 이미지
  - 128×128 이상인데 실제 색이 256개 이하인 그림(감색·디더링·GIF 변환본·"용량 줄이기" 저장본)
- 이미지 생성기·편집기에서 내보낼 때 **"PNG-8 / 256색 / 색상 수 줄이기 / 인덱스 색" 옵션을 끈다.** 용량을 줄이려면 색 수 대신 해상도를 맞춘다.
- 기계 차단:
  - `tools/devloop/register_asset.py` 가 256색 그림을 **거부**한다.
  - `tools/devloop/asset_color_check.py <게임폴더>` 가 **실제 등록 자산 + 등록 대기열(assets/inbox)** 을 검사하고, `tests/run.sh` 에서도 돈다. 등록 안 된 보관본(원본 증거 `src/`, 보류 `inbox-hold/`)은 게임에 안 쓰이므로 제외하지만, 그대로 등록하면 거부된다.
- 옛날에 이미 들어온 256색 자산은 `docs/assets/legacy_256color.txt` 에 **교체 대상**으로만 남아 있다.
  - 이 목록에 새 줄을 **추가하지 않는다**(추가로 통과시키는 것 금지).
  - 풀컬러 원본으로 교체하면 그 줄을 지운다. 교체 우선순위: 카드 원화(`eu_*`, `af_*` 등) → UI 틀(`ui_frame_*`) → 아이콘(`ui_icon_*`).

## 2. 등록 경로 (하나뿐)
1. 파일을 `assets/inbox/<종류>/` 에 넣는다. 종류 예: `CardArt`, `Menu`, `Portraits`, `Town`.
2. 같은 이름 + `.license.json` 을 붙인다: `license`, `author`, `source`(URL 또는 `PROJECT_ORIGINAL_ART`), 원본 가공이면 `derived:true`, `originalFiles`, `modification`.
   - **2026-12-14 오너 지시 — 마레 자체 제작물 전체 허용:** 마레 에센시아의 모든 게임용 제작 자산(동물·캐릭터·몬스터·건축·지형·배·무기·소품·재질·모션·원화·UI·음향 등)은 실제 프로젝트 자체 원본이면 제작·기존 무료 등록·게임 사용 대상이다. 개별 오너 재승인은 요구하지 않는다. 중앙 `ownerCanonicalRules.rule5.ownerMareOriginalProductionException` 범위에 한하며, 연습용·기본 도형 대용품·차단 자산은 제외한다. 실제 파일·제작 출처·권리·해시·기존 시각/형상/모바일/안전 검사와 Roblox 번호·Universe 사용권은 유지한다. 등록 허용은 실제 등록 또는 게임 적용 성공을 뜻하지 않는다.
   - 주민 외형 자체 제작 3D의 기존 전용 검수 규격은 `People/outfit_*.glb`, `People/hair_*.glb`, `People/acc_*.glb`에 한정한다(`RULES.md` 2026-11-30 오너 지시). `PROJECT_ORIGINAL_ART`와 `owner-directed-original-resident-appearance` 출처·실제 검수 증빙을 기록하고, 다른 3D는 위 전체 허용 예외 및 종류별 기존 검수 규격을 따르며 미검수 주민 외형을 승인 처리하지 않는다.
   - 외부 공개 AI 생성 3D 원본은 모든 기존 부족 슬롯에서 허용한다(2026-12-07 오너 지시). 원저자·공식 원본 URL·무료 CC0·상업 이용·재배포 권리·생성 방식·원본 해시를 검증하고 `aiGenerated:true`로 기록한다. 기존 형상·고증·시각·보안·중복·등록 검사를 그대로 적용한다.
3. 기존 자동 입고·등록의 결과와 거부 이유를 확인한다. 자동 흐름에 별도 수동 dry-run을 작업 조건으로 추가하지 않는다. 기존 파일 형식·출처·권리·등록 조건은 유지한다.
4. 실제 등록 → `owner-mare-essentia-assets` 워크플로로 Roblox 업로드 → `AssetIds.luau` 에 ID가 들어온다.
5. 코드는 **`AssetIds["종류/이름"]`으로만** 참조한다. `rbxassetid://숫자`를 코드에 직접 박지 않는다.
- 새 워크플로·유료 API·다른 업로드 경로를 만들지 않는다. 업로드 성공·ID를 지어내지 않는다.

## 2-1. 드롭박스 자동 인입 (오너 자산 · 2026-11-28)
오너가 드롭박스에 올리면 **자동 검사만 통과하면 사람 확인 없이** 등록·배치까지 간다.
- 올리는 곳: `/Vibe2Transfer/inbox/<종류>/<이름>.<확장자>`
  - 그림 종류: `CardArt` · `Icons` · `Portraits` · `Goods` · `Materials` (png/jpg)
  - 모델 종류: `Animals` · `Terrain` · `Relics` · `Town` · `Castle` · `Naval` · `People` · `Monsters` · `Interior` · `Cargo` (**glb 만**, FBX 는 GLB 로 바꿔서)
  - 이름: 소문자·숫자·`_`·`-` 만
- 자동 검사: 이름·형식·크기(그림 128~4096px, 모델 20MB 이하)·**256색 금지**·중복. 대륙 카드(eu_01 등)는 세로 7:10 → 1400×2000 으로 맞춤. 신규 백과 지식카드는 동일 세로 7:10, 1400×2000픽셀 권장, 장면 배경을 끝까지 채운 불투명 32비트 RGBA PNG 원본 유지(최소 1049×1499). 그 밖의 일반 불투명 카드 그림은 기존 JPG 변환 경로 유지(기존 UI PNG 및 아래 백과 전용 PNG 제외).
- 백과 전용 `ency_bg_book.png`(1600×1000), `ency_tab_sheet.png`(1024×1024), `ency_map_world.png`(2048×1024), `ency_scale_people.png`(512×512)는 PNG 원본 유지. 문양 시트·크기 비교 그림은 실제 알파 투명도 필수. 시트는 16칸 모두 그림이 있고 칸별 8% 여백을 충족해야 하며 독립 원본 16종과 합성 시각 검수 후 기존 승인표의 정확한 해시가 있어야 등록한다.
- 흐름: 기존 등록 워크플로(`owner-mare-essentia-assets`)의 정기 실행 또는 기존 지원 이벤트 → Dropbox 인입 검사 → 통과분만 기존 `register_asset.py` 및 자동 인입 후보 PR → 기존 검사 통과 후 main 병합 → 같은 등록기 재호출 → Roblox 번호·Universe 사용 권한 확인 및 `AssetIds` 반영. 실제 게임 연결·배포·Studio 확인은 별도 결과로 기록한다. 실행 시간은 보장하지 않는다.
- 결과: `docs/assets/dropbox_inbox_report.md`(등록·거부 이유), 기록 `assets/dropbox-imported.json`. 드롭박스 쓰기 권한이 있으면 처리한 파일은 `_done/`, 거부는 `_rejected/` 로 옮긴다.
- **이름만 맞추면 게임에 자동 배치**:
  | 올린 이름 | 들어가는 곳 |
  |---|---|
  | 기존과 같은 이름(예: `CardArt/eu_05.png`, `Icons/…`) | 그 그림을 쓰던 자리 그대로 교체 |
  | `CardArt/menu_<메뉴>_<번호>.jpg` (예: `menu_harbor_02`) | 그 메뉴창 원화 배너에 자동으로 섞임 (메뉴: trade·harbor·route·quest·yard·explore·codex …) |
  | `<모델 종류>/<백과 카드 id>.glb` (예: `Animals/zoo_tiger.glb`) | 지상 탐험에서 그 카드의 실물 모델로 바로 쓰임(관찰 기록 현장 대신) |
  | 그 밖의 새 이름 | 등록·`AssetIds` 까지. 화면에 쓰는 자리는 코드에서 연결 필요 |


#### 등록 후 Dropbox 공간 정리: 삭제 후보 검토표만

기존 N드라이브 보관 경로에서는 `_done`으로 이동한 **파일 자체만** 기존 [로컬 검토 도구](../../../tools/devloop/dropbox_cleanup_review.py)의 후보가 된다. 이 경로에서 작업 중인 inbox, `_rejected`, 폴더, 증빙 sidecar, 공유 링크나 공유 폴더가 있거나 확인되지 않은 항목은 정리하지 않는다. 등록 API 응답이 기록된 번호·사용권·정확한 원본 SHA, `AssetIds`와 실제 파일을 쓰는 게임 소스 참조, N드라이브에 재읽기로 검증된 같은 바이트가 **모두** 필요하다. 원본이 변환되어 등록 SHA가 다르거나 동적 연결만 확인된 항목도 이 버전은 보류한다.

**2026-12-15 오너 지시 — GitHub main 원본 보관 예외:** 기존 전송함 `/Vibe2Transfer/inbox/<종류>/<파일>` 안에 남아 있어도 인입 장부가 accepted 또는 already_approved이고, 기존 등록번호·Universe 사용권·AssetIds·실제 게임 소스 참조가 확인되며, 현재 Dropbox 콘텐츠 해시·크기와 main의 동일 파일명 원본 바이트(SHA-256 및 Dropbox 콘텐츠 해시)가 모두 일치하면 N드라이브 중복 사본 없이 정리 후보로 삼는다. 기존 진행 대기열에 남은 항목, 변환·압축본만 있는 항목, 미등록·거부·미분류 파일, 모션, 증빙 및 폴더는 삭제하지 않는다. 오너가 정리를 승인한 기존 전송 공유 폴더는 그 자체만으로 보류하지 않되, 직접 공유·공유 링크·다른 게임/사용자 의존성 또는 오너 권한이 미확인인 파일은 제외한다. 실제 삭제는 검토표에 표시된 정확한 파일 단위의 승인 및 직전 ID·판본·해시 재확인 후 기존 Dropbox 삭제 기능으로만 수행한다. 영구 삭제·새 자동 삭제 작업은 추가하지 않는다.

기존 N드라이브 게임 루트 아래 **오너만 읽는** `cleanup-review-private/`를 만들고 `dropbox-cleanup-evidence.json`을 준비한다. GitHub, 공개 로그, Dropbox 업로드 폴더에는 이 파일이나 결과를 올리지 않는다.

- 루트 JSON: `schema: "mare-dropbox-cleanup-review/v1"`, 판단에 사용한 로컬 최신 `origin/main`의 `sourceRevision`, 같은 회차 UTC `capturedAt`, `files`(최대 32개).
- 각 파일: Dropbox 인입 당시와 현재 `_done`의 메타데이터 `intake`·`current` (각 `.tag`, `id`, `rev`, `content_hash`, `size`, `path_display`, `path_lower`, 현재 `server_modified` 가능). 같은 ID·판본·바이트여야 한다. 현재 링크·상위 폴더를 실제 확인한 `sharing` (`fileId`, `observedAt`, `state: "PRIVATE_NO_SHARED_LINKS"`) 및 현재 진행 큐까지 실제 확인한 `queue` (`sourceRevision`, `assetKey`, `observedAt`, `state: "CLEAR"`)도 같은 회차에 담는다.
- 등록 원본 `sourceSha256`, 기존 N 개인 보관 증빙 `archiveLicenseSha256`, 정본 게임 디렉터리 기준 실제 Luau 참조 경로 `gameConsumer`를 담는다. 번호 발급 장부에 정확한 원본 SHA가 없거나, 구버전 인입 기록에서 Dropbox 판본을 가려낼 수 없으면 추정해서 채우지 않는다.
- GitHub 보관 예외 행은 `backup: "GITHUB_MAIN"`으로 지정한다. `current`는 기존 inbox 안의 현재 파일 ID·판본·콘텐츠 해시·크기를 담는다. 과거 `intake`가 있으면 동일 판본을 확인하고, 구버전 기록에 없으면 생략하여 현재 콘텐츠 해시와 인입 장부 및 실제 main 바이트를 대조한다. `archiveLicenseSha256`은 이 경로에 불필요하다. 전송 공유 폴더는 실제 확인한 `sharing.state: "OWNER_TRANSFER_NO_DIRECT_SHARES"`, `parentSharedFolderId`, `ownerAuthorized: true`, `directShares: []`, `otherConsumers: []`와 기존 관측 시각·파일 ID를 담는다. 미확인 값을 추정해서 채우지 않는다.

신뢰된 게임 저장소에서 `python tools/devloop/dropbox_cleanup_review.py --mybox-root "<기존 N드라이브 마레 루트>"`를 실행한다. `--dry-run`은 파일도 생성하지 않고 건수만 표시한다. 검토표 `_mare-dropbox-cleanup-review.json`은 같은 비공개 폴더에만 기록하며, 보고서가 있어도 삭제 승인이나 Dropbox/Roblox 통신을 하지 않는다. 코드가 확인하는 연결은 정본의 게임 소스이며 배포·실제 재생 증빙이 아니다. 검토표는 최대 15분용이다. 나중에 삭제할 때는 파일 단위로 저장 위치·공유 상태·이유를 보여 주고, 오너의 명시 승인 후 **같은 ID·판본·해시와 사본을 다시 조회**한다.

이 도구는 읽기 전용 증빙이 모이면 검토표를 자동 계산하는 로컬 명령이다. 기존 인입 장부는 Dropbox `rev`/파일 ID를 보존하지 않고, 기존 N 보관 러너는 Dropbox API와 연결되지 않아 실시간 증빙 수집이나 예약 정리를 연결하지 않았다. 현재의 `_done` 이동·등록·보관 흐름은 그대로 두며 GitHub 보관 예외도 동일한 읽기 전용 검토 도구에서 처리한다.

<a id="mybox-intake"></a>

### 로컬 Vibe: 등록 완료 Dropbox 원본 → MYBOX

Windows에서 Dropbox 인증이 이미 구성된 Vibe와 N드라이브가 같은 사용자 세션에서 보일 때 사용한다. 별도 GitHub 예약 작업·검사·권한은 만들지 않는다. 최신 정본과 동기화된 깨끗한 `main`에서:

```powershell
node tools/vibe2-continuous-runner.mjs --mare-dropbox-mybox --watch
```

`--watch`를 빼면 한 번만 실행한다. 5분 간격으로 기존 Dropbox 인입 장부의 승인 기록, Roblox 등록 ID·체험 사용권, 등록용 SHA와 등록대장 연결을 확인한다. Dropbox 원본은 인입 장부와 현재 Dropbox 콘텐츠 해시 및 바이트 길이로 대조한다. Roblox 등록용 변환본과 Dropbox 원본의 SHA가 달라도, Dropbox 원본 자체를 확인해 복사하고 N드라이브에서 별도의 원본 SHA를 다시 검증한다. 미등록·보류·거부·증빙 파일은 옮기지 않는다. 실행당 최대 16개·96MiB를 기존 N드라이브의 `cleanup-review-private/dropbox-registered/` 아래에 덮어쓰기 없이 저장한다. 다시 읽어 SHA를 맞춘 뒤 비공개 영수증을 남긴다. 이 영수증은 N드라이브 로컬 읽기만 뜻하며 MYBOX 클라우드 동기화를 주장하지 않는다.

Dropbox는 읽기만 한다. 재기동 시 같은 파일을 중복 저장하지 않는다. 삭제는 이 명령으로 실행하지 않는다. 기존 파일별 검토·승인, 공유 의존성 확인 및 직전 ID·판본·해시·N드라이브 사본 재확인이 필요하다. 영수증·파일 이름·비밀값은 공개 로그, Git 또는 Dropbox로 보내지 않는다.

### 개인 MYBOX N드라이브 원본 입고 (Linux → 기존 Windows 러너)

이 경로는 **이미 공개 승인된 지상·해상 배경 원본 한 쌍을 보관**하는 절차다. Linux에서 파일과 해시를 준비하면 기존 Windows 러너가 `N:\개인\Jaewoon3D\mare-essentia\` 아래 `terrain/` 또는 `naval/`에 저장한다. Linux에 N드라이브를 직접 연결하거나 Studio를 켤 필요가 없다. **공개 승인은 Roblox 등록 승인이 아니다.** 비공개 첨부나 권리 제한 자료를 이 공개 저장소에 올리지 않는다.


#### 2026-12-20 오너 명시 공개 검수 반입 동물 원본

오너가 현재 Dropbox 동물 70종 원본의 공개 깃허브 반입 및 로블록스 등록 추진을 명시 허용했다. 아래 정확한 키와 SHA-256에 한해 기존 비공개 보관 택을 공개 **검수 대기**로 전환할 수 있다. 69개 해시는 기존 Dropbox 인입 장부의 실제 원본 해시, 거북 1개는 실제 직접 제작 GLB 해시다. 새 바이트·다른 키·권리 불명·실물 검수 실패·차단 후보는 허용하지 않는다. 이 목록은 공개 반입 승인이지 시각·형상·로블록스 등록 승인이나 게임 연결 증거가 아니다. 2026-12-20 후속 부족분 제작·입고 지시에 따라 바라쿠다·고등어 자체 원본 2종의 정확한 해시를 추가했다. 기존 공개 검수 절차와 등록 전 검증은 유지한다. 기존 프로젝트 원본 예외·원본 보존·중복·무료 조건은 유지한다.

2026-12-21 오너 후속 진행 승인: 들소 원본의 glTF 스칼라 접근자 경계값 26개만 배열 형식으로 정정했다. 기존 바이너리 청크(메시·텍스처·스킨·모션)와 키는 동일하며 기존 해시 c3ea944d8b4ac2e452af568e54951af3c06380cc82a1083b75576b7244f57695의 복구본 a46227367263b41c58ae73bc8ff9dcb6b2ab2dceb4e87e624b49328079026317만 공개 검수 대상으로 교체한다. 로블록스 등록·시각 승인·런타임 검증은 별도로 유지한다.

2026-12-21 오너 후속 품질 향상·입고 지시에 따라 오랑우탄과 바바리원숭이의 기존 자체 원본을 형식·해부학 표면·종별 털/얼굴 컬러/노멀/거칠기 아틀라스로 가공한 정확한 두 해시만 공개 검수 대상으로 교체한다. 이전 원본·파생 계보는 증빙과 Git 이력에 보존하며, 시각 검수 및 Roblox 등록·사용권 확인은 기존 절차에서 수행한다.

2026-12-22 오너 명시 승인: 출처와 로컬 실물 확인을 마친 점박이물범·서인도매너티 수정본의 아래 해시만 공개 검수 대상으로 추가한다. Roblox 등록·사용권·게임 적용은 기존 검증으로 별도 확인한다.

2026-12-22 오너 명시 승인: 로컬 실물 확인과 출처 대조를 통과한 퍼핀·큰흰펠리컨·아메리카군함조 수정본의 아래 해시를 공개 검수 대상으로 추가한다. Roblox 등록·사용권·게임 적용은 기존 검증으로 확인한다.

<!-- MARE_OWNER_PUBLIC_ANIMAL_REVIEW_BEGIN -->
- `Animals/zoo_puffin` `c4c78d88405e5fdc8c2666ac2263a34908afa39a41d732575d4f6d3fbccaf209`
- `Animals/zoo_pelican` `2c6f88f6fe1a4166fb73b687c8d61ce426d0d7ac36df69ed1c7e8900d871bf7a`
- `Animals/zoo_frigatebird` `f8a5041ed89e02e84590e2d1bc4d957f6a1761a30d5dfc907f9c84a9715c0d56`
- `Animals/zoo_seal` `72364bf8a7d1306a79cc6649470e95fb616143376e18d4dcf3d4d66530645e9e`
- `Animals/zoo_manatee` `16d3e598451c4ef602d7b60101ed6f89a2fc2aee41730abbaf945e9204ce7c39`
- `Animals/alpaca` `f9dda27fc2be52eff8e8474a25fbffb2376b0164f79f4d2d57ebe75d13b144f5`
- `Animals/am_beaver` `76bb6b35c6721ac3e9464d2fbed847d32a072e6fccb00ffa0d213585da257be9`
- `Animals/am_bison` `a46227367263b41c58ae73bc8ff9dcb6b2ab2dceb4e87e624b49328079026317`
- `Animals/am_condor` `079a0a3598c87d99dfaaa208343ad784f4a80ef8e9fdfc14255f50af33f295ef`
- `Animals/am_flamingo_carib` `70b95a97807f4ff17a70731a16ebb8ad2a42a0fa4436546ac130cc525df95b07`
- `Animals/am_hummingbird` `3898813568e396de51dc2d321848e4f96882e5ad583b107fed669cf1513ad934`
- `Animals/am_jaguar` `bb3f9afe00d1a75c41f66664d83af300f420b026a09b2e5e321239a4ba90358b`
- `Animals/am_macaw` `0a0a13427285895c617a06ad1b406f22ee7a11ec40d82cac50227a8f673313ec`
- `Animals/am_moose` `5e52a85831bf081f669adcf3d4e988dc10934dd1193b64c6f0a6c77bea639104`
- `Animals/am_sloth` `80b2eff9f145f51ff2f8ce6825d487deb0781e38ea462d0b911d936a73ef7a3d`
- `Animals/am_toucan` `cdcc3656af4b13dabd6722dd2964daf94edc9d7eee65994702f3f4accfe784a6`
- `Animals/am_turtle_green` `83f2ed20befffefed6d06e5264130137bce946a7730f3344feefad81622a166b`
- `Animals/brown_bear` `1e05833a4f8f1477440e52dc7cda4c3282be65792cdd1cbf73e69f0c66c4208e`
- `Animals/camel` `47fa7d78144d700e1f3626f7efe39a5b11d3e57fe4dd74437760312985a090c0`
- `Animals/cheetah` `113d5d066d6cd4b81dbe4f4ab8b7dfa7e9b708395623f9d121b7b5cc0d4cd348`
- `Animals/deer` `4a4eec9d29389da2e4ac7a0b2e33b972597c3992cad723e82355e3f01e8702ec`
- `Animals/duck_v2` `f19cdf8560add387a905a2dec7c0026a6a685be956344b4680821e492dc4ba74`
- `Animals/giraffe` `b84c7c8d74ca148fd12e28cbcf4f88ac339163ab98de7f156586a5d1c8f50ec5`
- `Animals/goat_v2` `aff8f6f2866cb3b552fc590d00c365fdc3c3111e8f24081cc5c365b8240b3fdd`
- `Animals/goose` `2acc2fb2d5890f5f1e350a026ca239dafd4bd901535c100983d9f4196a5cc479`
- `Animals/guinea_fowl` `58d23d9a26932a5075990e41c49fc8a3b4ae7959ba5282670d2febe528e54348`
- `Animals/guinea_pig` `609725681aa614823e35a5226870aa5e507dc08dff3d0e61de1a8814f8c79f2d`
- `Animals/hyena` `6db7156c0eb0f3cd464c969d7195ca1269b5e00ddaa075efdb21af3aff83dd63`
- `Animals/leopard` `1f36a4a67592d4964ca464344ceba67b44e512c7eee3aa3da3c8945ec4f2c6b6`
- `Animals/lion` `cc678e9a11728bb8903dba429e63199b256c9caa6aa20784b61131ae5f1085b2`
- `Animals/muscovy_duck` `93789cacc5bd9e7f78ea953a0f8c91cce56a0145ff5c2e9caadeb187518ed701`
- `Animals/pac_emu` `436c471fa1cc55c6a44d5c75f7398a55624e9277cbe4fcd68f48710d311eacf5`
- `Animals/pac_kangaroo` `abf83b09faac95e236d1cf8afec77d3a699cc98f64661e9c91c9044170112286`
- `Animals/pac_kiwi` `4983570df722c35b5164d990d88ffbf25e1d3ab20a3d81b0e1884cc79b88da48`
- `Animals/pac_koala` `8bae3721e8412e38f7c79b4a793d0688e232f095fa9923d1750b23bbc7ab9c49`
- `Animals/pac_marine_iguana` `3b59745c41d4895161db325f15234136053b34d05e5b3e3b1ff31776a5cb33a8`
- `Animals/pac_platypus` `c221f5a1514899b83b3fa9c2e2efa2115438d0f23e02f87f0a78dac71095bfab`
- `Animals/pac_sea_otter` `cdd11172fd12ae50ae5cc63d08ecfa54f3444c6a5138163e5b138042aa6219f6`
- `Animals/pac_tasmanian_devil` `801728729e843f74f0e752ad9e7e611fd80f9556d9fc2472d7b73d60c2a7e60f`
- `Animals/pheasant` `e3bf11c57f1d3d57038f50e2c5df17397b1fa008888532bb7102d14ba8e54bcc`
- `Animals/quail` `8df915be1be0d3cacbda52c63dec3510ad03319e29b38bdac5ade8932b04048c`
- `Animals/reindeer` `087452681d0446049080311fe48eaf9b0d2a56498f38b4216006001a9b4b542c`
- `Animals/rhino` `e1b3cf916e3fb27dee34677bc784f765c650722d14209304982a0087ad41bf21`
- `Animals/turkey` `aade6ade24134d8ff78b5f87fbbae76f538e8f75d31598787ed6792664a1bc59`
- `Animals/water_buffalo` `dcfb126b561774944d5e42157ceee0c3e7ada295758cf4495634c6ca81e10231`
- `Animals/wolf` `fb27a470c100ab8bbe09367969819354348c0476c0c1025ed75e8b407b3ab3a3`
- `Animals/yak` `e85fdb0b43849233b791b712a41906f88f09c692ad4efcebc2618632c45b781c`
- `Animals/zebra` `77b8cad7a48fa2517f8c08eea4b205dfe22cbb850de80d454e8281a98ce4a476`
- `Animals/zoo_albatross` `654f3c5fb4af688ac0363902c9ac40ea94999072d8cb33cfeef0fac0026a812a`
- `Animals/zoo_arctic_fox` `3916ec369d3c3637482e65f6d77104916be57f5a75f1aac89fdcacab26461cd8`
- `Animals/zoo_barbary_ape` `f2b96c98141541c21fd02e4cdd5fef68e8a258bf1c74645a5148c02f716e5362`
- `Animals/zoo_bengal_tiger` `76019c82b7b2a976e863292e4e6bbc00b3657ea9f6ddefb267c04dee4a1aea29`
- `Animals/zoo_cod` `1cebdb983ea2279c055af6e9c0364e2101a0d546765f03903b56de457a8d3621`
- `Animals/zoo_dugong` `0ead3db6edacd66d959b1bfcc757a61e5a133148460540c662c20381101486ab`
- `Animals/zoo_elk` `792ff5244ddf8d44a05db141735041ba226b380aeb3ea2e2b5988c3e383a31ce`
- `Animals/zoo_herring` `5688bacc384001a186a6fd486c245d0d8d8e45425ef050a3f29d168ccf542e99`
- `Animals/zoo_hippo` `654730f9e905a8250ed4779d1185b1876ac9b1e7a4ddba00c9c1038fcf46f657`
- `Animals/zoo_komodo` `f9e2c30e21291da15a943f9ac63002bc36ba06c7814157b0f8534663dbf34d9d`
- `Animals/zoo_macaque` `5b290093db33d56815bc8205795621443bad4a72e253cb68daff70f36d552fc3`
- `Animals/zoo_mahi` `196ea1d9fad55ee677e4e46dca9c287b60eb96e804508136d0281662a4767637`
- `Animals/zoo_narwhal` `f6e03d9c7cd2f13df61a8ca56075b83e18e89bcf68e7b5e74a40fe512c80951a`
- `Animals/zoo_orangutan` `7c937a32c75204c2ec5c3584b404699fb4e911be6b62412ea95405a42edc2563`
- `Animals/zoo_orca` `7b1657d835d0d0ab17ec298a95e73b4196631662508d67b1fbdd13cef682a5db`
- `Animals/zoo_oryx` `30f4fad93464941599eb3c0c3fb78fc06e4e4684591fd5a9a85ef1d6242bb438`
- `Animals/zoo_ostrich` `9413902f5fc082d348f15cda0758128b4661bb980e5b95342968fbd53a3916e7`
- `Animals/zoo_peacock` `e8fa34c267af66b8dc9c0ce66ea9401ecc22ca047e6a234874fff8a9b8ecf437`
- `Animals/zoo_penguin` `a3167d6a75f249a8f0b309a95d979bba6253d2b6a68822c8e090e6739c81044d`
- `Animals/zoo_polar_bear` `cde0bce608c1042350833842a47480afc273f50ea75b8eead23451c3b247a657`
- `Animals/zoo_salmon` `a0ae69679d85acd2862919179c8d6ec356bc297e72c3a8b6dfacbb32df8bfc3e`
- `Animals/zoo_sea_eagle` `b9c2f185ac3336396e18c050505725b4b1aedb797aab24e23c3ea1efe125fc0f`
- `Animals/zoo_sperm_whale` `27cdfb5e296dfdcc26ff4614d7911c339f92f819f02dc58051685388098b5547`
- `Animals/zoo_squid_giant` `966b93b987055f0298310ae441cd04f53748965793d5855e8491bf9b471ccad0`
- `Animals/zoo_swordfish` `739c500b3f4bc53f78551503e31130d2520389a100b2a901221eec36c9ab7c5f`
- `Animals/zoo_walrus` `1ed6d149bfc46e7a68365e12b463f6893a26baafcb2cb76925b17f40ed4e68b7`
- `Animals/zoo_whale_shark` `ef2963e0d9c0f4ba0716751c9f7197c471b9a7bcdc2beb4f996b328c4ed2e5c1`
- `Animals/zoo_barracuda` `0ce124d573940d65efdd14c57b17b2f06a045e3c801693168d8836cd59227349`
- `Animals/zoo_mackerel` `d8f9e763cae8f038dfc94edd60afdc01bac106b07799637b71a31bc4ddbb67d3`
- `Animals/zoo_flying_fish` `3e46bda38e2ceb09320e0d997075b25cf586823cfab9e85d9b455727d3dc031a`
- `Animals/zoo_crab_hermit` `c10759f7f0540a65da32cddd14c060e64d5a882ac467152bd8938217d18f2ade`
- `Animals/zoo_flamingo` `dac936b7b205c15ba71a0bb47b5533fd0164d6b57f9425067b383a795091c0a8`
<!-- MARE_OWNER_PUBLIC_ANIMAL_REVIEW_END -->

2026-12-22 오너 승인: 실물 검수된 홍학·듀공·가축오리·해달의 정확한 개정 해시를 공개 검수 대상으로 지정한다. 이미 공개된 오리너구리 계보는 검증용이며 재등록하지 않는다.

2026-12-22 오너 승인으로 기존 가축 염소 및 일각고래 공개 검수 행을 직접 제작·검증한 수정 해시로 교체한다. 소스 검수·Roblox 등록·권한·게임 확인은 별도다.

2026-12-21 오너 승인: 청어의 기존 자체 원본 표면 이음새 55곳을 보정한 정확한 신규 해시만 공개 검수 대상으로 교체한다. 이미 등록된 원본은 덮어쓰지 않고, 미등록 보류본만 새 원본·출처 쌍으로 교체한다. 과거 원본의 계보는 기존 Git 이력에서 해당 바이트와 증빙을 읽어 확인하며 별도 백업 파일을 만들지 않는다. 다음 목록은 **계보 확인 전용**이며 신규 반입·등록 승인 목록이 아니다.

<!-- MARE_OWNER_ANIMAL_PARENT_HISTORY_BEGIN -->
- `Animals/pac_platypus` `5d1bcf5abbdfdc73cd767c2796e972c99d30db9d170fb75e6b2987eb404b8be2` `07f2bef625bb8b237adb1892575b8e222018ac2f`
- `Animals/zoo_herring` `36671d047b1413fd1dea0cd45c7ce51c710579ab0d97633feb4820cd688785c8` `741540dfd29bcc33ac777d63442481e6ccbece0e`
- `Animals/zoo_salmon` `27ccf366915920ee1382a10927d2e14fa24a29c5a499ea8bf50a89009d372b44` `fcd376cc46ebd74ea82e7cd2622cbc4b6fa2559f`
- `Animals/am_bison` `c3ea944d8b4ac2e452af568e54951af3c06380cc82a1083b75576b7244f57695` `af1085b27819ce56df27aff135d9f8d9eb6f740e`
- `Animals/am_moose` `70dbddd60e7ea0d106683e569974935f04a56ec2159fe94a3406bf5890e6364a` `af1085b27819ce56df27aff135d9f8d9eb6f740e`
- `Animals/pac_tasmanian_devil` `359790703300083763c7eb0cbb041d7262d3c88ee529c264449d115ac563735b` `f5480bd62b51f1058b93d6730024cb9187c2b16b`
- `Animals/zoo_barbary_ape` `ef7bdddcf227d2896678975980c8ac4bb733ed69e2526d4affb49bc8dc6e67c4` `af1085b27819ce56df27aff135d9f8d9eb6f740e`
- `Animals/zoo_crab_hermit` `5d67e6d28618038d18d95f1b986873ec11a9b36ade5ae4908307ef06f314cb42` `b2ddb096e2145dfdfbe7e96536905c848d948b4a`
- `Animals/zoo_elk` `ae99238ef746b6dc4e2585a702b74f2476c83ff8ece8f6b371364d46cc341aa1` `dbeb12f137c8865bf92af42be89989f428b7d757`
- `Animals/camel` `81a05d4f3e5bb9678f9d88d92c03f1231ca852f3d23015538c3e6b92d9670b2d` `e29063f6efcb061f6bf063b3d595ac13cec30406`
- `Animals/turkey` `8dd5950c7481eb22f050f528e8a5c3375d35ecf98400f614ba452e32ade9d7f1` `e29063f6efcb061f6bf063b3d595ac13cec30406`
<!-- MARE_OWNER_ANIMAL_PARENT_HISTORY_END -->

#### 자체 제작 가축 등록 (중앙 619 예외)
- 기존 가축 등록과 위 2026-12-20 오너 공개 검수 허용 목록의 정확한 정본 해시만 동일 기존 등록기에 연결한다. 기본 가축 전용 규격은 `Animals/goat.glb`, `Animals/camel.glb`, `Animals/turkey.glb`에 유지한다. 자체 원본은 `PROJECT_ORIGINAL_ART`, 출처 `owner-directed-original-production`, 오너 지시 날짜 `2026-12-14`, 실제 제작 도구·날짜·대상 키·해시·크기·리그/삼각면 증빙을 기록한다. 외부 입력 없는 자체 원본만 이 경로에 해당한다.
- 기존 `assets/inbox/Animals/`의 검수 완료 쌍만 기존 등록기로 승격한다. 기존 시각검수·동일 원본 해시·본판 증빙·모션·내장 PBR·모바일 규격·차단 목록·번호·권한 확인을 유지한다. 다른 자산 종류까지 구현 완료됐다는 뜻은 아니다.

#### 자동 입고 (기본)

이미 공개 승인을 받은 배경은 기존 저장소의 `mare/mybox-stage/<slug>`에 올리면 별도 버튼 없이 입고 대기열에 들어간다. **하나의 일반 커밋에 정확히 GLB와 같은 이름의 `.glb.license.json` 두 파일만** 넣는다. 기존 지상·해상 경로 및 출처 조건을 그대로 적용한다. 다른 경로, 포크, 삭제·복합 커밋과 임의 URL은 받지 않는다. 증빙에 저자·출처, 공개 사용 라이선스, 원본 SHA-256이 있어야 한다.

가축 등 **공개가 승인된 동물 GLB**도 같은 자동 대기열을 사용한다. 공개 승인된 바이트와 증빙 두 개를 `mare/mybox-stage/<slug>` 최신 단일 커밋의 `assets/inbox/Animals/<소문자_키>.glb` 또는 `assets/inbox-hold/Animals/<소문자_키>.glb`에 배치한다(저장소 기준 두 경로 앞에 `roblox-games/mare-essentia/`를 붙인다). 증빙의 `targetAssetKey`는 `Animals/<소문자_키>`와 같아야 한다. CC0 가공본의 `originalFiles`에는 원본 저장소·커밋·경로·Git blob SHA-1·SHA-256·CC0 라이선스를 기록한다. 중앙 차단 목록은 해당 실행의 신뢰된 main 커밋에서 확인하며, 명시적으로 공개/재배포가 제한된 원본은 보관하지 않는다. 기존 보관 루트의 `animals/`에만 원본과 증빙을 저장한다. 시각·Roblox 검토 대기본을 오너가 이 경로에 의도적으로 제출해 보관해도 그 검토 상태는 바뀌지 않는다. 기존 개별 제작 브랜치, 수동 배경 입고, Linux 등록 경로 및 Roblox 등록은 이 변경의 대상이 아니다.

`main`의 **MYBOX Backdrop Intake Sweep**이 기존 전용 Windows 실행기 큐에서 돌며 예약 주기는 5분이다. GitHub 실행 지연, API 요청 제한, 앞선 대기열에 따라 실제 입고는 더 늦을 수 있다. 한 번에 새 원본 최대 3쌍을 처리하고, 보류된 항목 뒤의 제출도 순서대로 확인한다. 기존 전용 플래그 `MYBOX_DEDICATED_RUNNER=true` 및 온라인 `roblox-mybox-dedicated` 러너가 필요하며 공용 Studio 러너로 대신 실행하지 않는다. 전용 상태나 스케줄 실행 여부는 Actions에서 확인한다.

고정된 커밋의 두 Git blob과 SHA-256을 확인하고 N드라이브에 파일을 다시 읽어 영수증을 남긴다. 이미 검증된 쌍은 중복 복사하지 않고 기존 파일은 덮어쓰지 않는다. 자동 입고는 glTF 노드의 다중 부모·자기 참조·순환 연결을 파일 복사 전에 거절한다. `MYBOX_INTAKE_AUTO_DECLINED`면 해당 커밋에는 완료 영수증을 만들지 않고 재시도하지 않는다. 구조와 증빙 해시를 고친 새 커밋을 올리면 다음에 다시 확인한다. 다른 파일은 계속 처리한다. `MYBOX_INTAKE_AUTO_HELD`는 파일 쌍이 처리되지 않았다는 뜻이지 등록 재시도가 아니다. N드라이브 영수증은 **원본 보관 증빙만**이다. 시각·권리 검수, Roblox 등록, 게임 연결, 배포나 MYBOX 클라우드 동기화를 승인·보장하지 않는다.

#### N드라이브에 직접 넣은 배경 (등록 대조 전용)

지상·해상 배경을 N드라이브에서 등록 상태까지 확인할 때는 일반 보관 폴더와 구분해
`N:\개인\Jaewoon3D\mare-essentia\registration-inbox\Terrain\` 또는 `...\registration-inbox\Naval\`에
정확한 기존 슬롯 이름의 GLB와 같은 이름의 `.glb.license.json`을 **같이** 둔다.
기존 MYBOX 5분 회차에서 신규·수정 원본을 회당 최대 3쌍 확인하고
`registration-inbox\_mare-registration-status.json`에 로컬 결과를 남긴다. 전용 실행기와 대기열이 지연되면 더 걸린다.
다른 개인 폴더, 원본 보관 폴더, 여기에 넣지 않은 파일은 검색하지 않는다.

- `EXACT_MAIN_ACCEPTED_RECORD`: 승인된 기존 인입 기록과 main의 정본·증빙 해시가 일치한다. 이후 등록기 자체 검수·승인·계정 상태를 그대로 적용한다. 이미 발급된 번호는 사용권 및 `AssetIds` 상태를 따로 표시한다. 게임용 ID 표기까지 확인해도 실제 Roblox 배포가 확인된 건 아니다.
- `N_ONLY_NEEDS_AUTHORIZED_INGRESS` / `EXACT_MAIN_WAITING_EXISTING_REVIEW`: N드라이브에만 있거나 기존 승인 기록이 없다. 자동 공개·업로드하지 않는다. 이미 허용된 기존 인입 경로(예: 기존 승인 Dropbox 폴더)에서 권리·시각 검수와 정본 등록이 확인되어야 기존 등록기가 처리한다.
- 이름 대소문자 중복, 원본·증빙 차이, 같은 실물을 다른 키에 넣은 경우는 로컬 영수증에만 표시한다. 이 폴더 감시는 **대조만** 하며 GitHub·Dropbox·Roblox에 N드라이브 파일, 파일명·해시를 전송하거나 등록을 새로 요청하지 않는다.

#### 기존 수동 입고 (즉시 요청이나 이미 공개된 main 원본)

오너가 원본 보존을 명시한 수동 입고에는 새 자동 노드 구조 검사를 적용하지 않는다. 이렇게 보관한 원본도 시각 검수나 등록 승인으로 기록하지 않는다.

1. **Linux에서 원본과 출처를 준비한다.** 오너가 지정한 동일 저장소의 `mare/mybox-stage/<slug>` 브랜치에 이미 공개 승인된 GLB와 `<이름>.glb.license.json`을 나란히 둔다. 이미 공개된 `main` 원본도 쓸 수 있다. `roblox-games/mare-essentia/assets/` 아래 `inbox-hold/Terrain/field_<지점id>.glb` 또는 `inbox-hold/Naval/sea_<해역id>_<near|mid|far>.glb` 형태다. 같은 분류의 `inbox/`, 기존 `terrain/`·`naval/`도 지원한다.
2. **입력 JSON을 만든다.** `mybox_intake`는 `branch`, 그 브랜치의 현재 40자리 커밋 SHA인 `commit`, 모델의 저장소 상대 경로 `path`, GLB 해시 `sha256`, 라이선스 파일 자체의 해시 `licenseSha256`을 받는다. 두 해시는 SHA-256이다. 증빙 파일에는 저자·출처, `PROJECT_ORIGINAL_ART` 또는 `CC0-1.0`, 같은 GLB 해시(`sourceSha256` 또는 `sha256`)를 기록한다. 차단 원본이나 외부 텍스처 참조가 있는 GLB는 받지 않는다(모델 최대 20 MiB, 증빙 최대 256 KiB).
3. **오너의 기존 권한으로 실행한다.** [Actions → Devloop Studio Capture](https://github.com/hans1177/jaewoon-games/actions/workflows/devloop-studio.yml) → **Run workflow** → 실행 브랜치 **`main`** → **`backup_only=true`** + **`mybox_intake` JSON**. 게임은 기본값 `mare-essentia`로 둔다. `candidate_ref`·`script`·`motion_atom`은 비우고 `video_only=false`, `port_batch=0`을 유지한다. **원본 브랜치는 JSON에만 넣는다.**

Linux의 기존 Git 작업 폴더에서 실행한다(`git`, `gh`, `jq` 사용). 오너의 기존 GitHub 인증을 쓰고, 공개 승인·스테이징한 **브랜치와 경로 두 값**을 바꾼다:

```bash
set -euo pipefail
repo=hans1177/jaewoon-games
branch='mare/mybox-stage/replace-me'
path='roblox-games/mare-essentia/assets/inbox-hold/Terrain/field_replace_me.glb'
git fetch --no-tags "https://github.com/$repo.git" "refs/heads/$branch"
commit=$(git rev-parse FETCH_HEAD)
sha256_at() { git cat-file blob "$commit:$1" | sha256sum | cut -d ' ' -f1; }
model_sha=$(sha256_at "$path")
license_sha=$(sha256_at "$path.license.json")
request=$(jq -cn --arg branch "$branch" --arg commit "$commit" --arg path "$path" \
  --arg sha256 "$model_sha" --arg licenseSha256 "$license_sha" \
  '{branch:$branch,commit:$commit,path:$path,sha256:$sha256,licenseSha256:$licenseSha256}')
gh workflow run devloop-studio.yml --repo "$repo" --ref main \
  -f backup_only=true -f "mybox_intake=$request"
```

4. **`mybox_intake` 작업 로그와 영수증으로 확인한다.** 기존 Windows 전용 러너는 원본 브랜치의 스크립트를 실행하지 않고, 고정한 GLB와 증빙만 저장한 뒤 다시 읽어 해시를 비교한다. 같은 바이트는 중복 저장하지 않는다. 브랜치가 이동하거나 기존 파일 내용이 다르면 실패하고 덮어쓰지 않는다.
   - `MYBOX_INTAKE_LOCAL_HASH_VERIFIED=<이름>.glb.intake-<해시>.json`: N드라이브 로컬 읽기 검증 완료. 원본·출처·영수증은 같은 분류 폴더에 있다.
   - `MYBOX_INTAKE_CLOUD_SYNC=UNVERIFIED`: 네이버 클라우드 동기화는 미확인이다.
   - `MYBOX_INTAKE_ROBLOX_REGISTRATION=NOT_REQUESTED`: 새 입고 경로는 Roblox 등록·게임 연결·배포를 요청하지 않는다. 기존 main 자동 등록은 그대로이며 계정과 원본이 기존 승인 조건을 충족할 때만 대상이 된다. **`mybox_intake` 없는 예전 `backup_only`는 등록 요청까지 전달할 수 있다. 계정 제한 중 대체 입고로 쓰거나 등록을 수동 재시도하지 않는다.**

실제 Windows 입고 확인: [북해 중경](https://github.com/hans1177/jaewoon-games/actions/runs/49229273008), [고아 서고츠 산맥](https://github.com/hans1177/jaewoon-games/actions/runs/49229545249). 두 실행에서 N드라이브 로컬 해시가 확인됐고 Studio `capture`는 건너뛰었다. 클라우드 동기화는 미확인, Roblox 등록은 요청하지 않았다.

#### 순수 제작 원본 비공개 입고 (GitHub에 원본 올리지 않음)

- 기존 MYBOX의 `Jaewoon3D/mare-essentia/production-inbox/<종류>/`가 제작 완료 원본용이다. 개인 MYBOX에서 이 폴더를 만들고 기존 전용 러너에서 같은 N드라이브로 보이는지 확인한다. 종류는 원화·아이콘·UI, 지상·해상 배경, 건축·실내, 캐릭터·의상·몬스터·가축, 교역품·유물·재질, 모션·효과·음원을 포함한다. 폴더의 정확한 영문 이름 및 허용 확장자는 `tools/devloop/mybox_backdrop_intake.py`의 `PRIVATE_KINDS`와 `PRIVATE_EXTENSIONS`를 따른다.
- 완성된 파일을 먼저 넣고 같은 이름의 `.license.json`을 마지막에 넣는다. 예: `Animals/camel.glb` + `Animals/camel.glb.license.json`. 증빙에는 `targetAssetKey: "Animals/camel"`, `intakeMode: "PRIVATE_ARCHIVE_ONLY"`, `sourceSha256`, 실제 저자, `license: "PROJECT_ORIGINAL_ART"` 또는 `"CC0-1.0"`, `derived`를 넣는다. 가공본은 `originalFiles`에 계보를 보존한다. 추측으로 출처를 채우지 않는다. 파일당 64 MiB 이하.
- 기존 전용 5분 작업이 원본·증빙을 확인한 뒤 개인 MYBOX의 `private-originals/<종류>/` 쪽에 버전별로 보존한다. 기존 파일에 덮어쓰지 않고 N드라이브에서 다시 읽어 일치해야 개별 입고 영수증을 남긴다. 한 번에 최대 8개/128 MiB, 원본 폴더의 파일은 지우지 않는다. 최신 승인 정책의 차단 항목은 계속 제외한다.
- 예약 지연 때 기존 오너 수동 실행에서 `backup_only=true` + `mybox_intake={"mode":"private-originals"}`를 사용하면 이 보관만 수행한다. `MYBOX_PRIVATE_ARCHIVE=saved:… already:… held:… waiting:… deferred:…`으로 확인한다. 개인 파일명·해시는 공개 로그에 남기지 않는다. 브랜치/공개 저장소 업로드, Dropbox 송신, Roblox 등록 및 배포는 이 경로에서 일어나지 않는다. 클라우드 동기화는 별도로 확인해야 한다.

#### 보류 원본 여러 종: 같은 N드라이브 보관 작업의 수동 묶음 모드

기존 `main`의 오너 수동 실행에서 위와 동일하게 `backup_only=true`를 지정하고, `mybox_intake`에 JSON `{"mode":"hold-backfill","commit":"현재 main의 40자리 SHA","items":[{"path":"기존 inbox-hold 안의 파일 경로","sha256":"원본 SHA-256","licenseSha256":"출처 증빙 파일 자체의 SHA-256"}]}`을 넣는다. 별도 러너·워크플로·토큰을 만들지 않는다. 회차당 원본 최대 8개, 총 원본 64 MiB 이하다. main이 달라지면 옛 요청을 사용하지 않는다.

- GLB/PNG/JPG의 실제 바이트, 정확한 개별 `.license.json` 및 출처를 대조한다. 개조선 3척(카라벨·갤리온·판옥선) 전체/모바일 부품은 각 폴더의 기존 `kit.json`에 동일 파일명·해시가 있을 때만 이 증빙으로 사용한다. 검수용 스크린샷·근거 없는 미러 질감·다른 확장자·권리 유보 자료는 원본 입고 성공으로 치지 않는다.
- 중앙 차단 목록과 오너가 제외한 주마 초상을 경로·해시·출처 계보에서 제외한다. 불확실·형식 오류·증빙 누락은 별도 보류한다. 같은 경로·같은 내용이 이미 있으면 원본을 다시 복제하지 않고 해시로 확인하며, 내용이 다르면 덮어쓰거나 지우지 않는다. 일반 Terrain/Naval 원본의 기존 보관 이름·폴더를 유지한다.
- `MYBOX_HOLD_RESULT`의 `readback`은 실제 N드라이브 파일·증빙 재확인, `reused`는 새 복사 없이 확인, `held`는 보류, `unattempted`는 접근/호출 한도로 미처리다. 네이버 클라우드 동기화·Roblox 등록·게임 반영을 뜻하지 않는다.

같은 전용 러너의 정기 작업은 새 제작 브랜치 입고나 오류를 먼저 다룬다. 그 작업이 비어 있을 때만 최소 15분 간격으로 기존 main 보류 원본을 한 번에 최대 4개/32 MiB까지 자동 검토한다. 현재 공개 main에서 실제 추적된 파일과 증빙만 대상으로 삼고, 상대 경로·원본/증빙 Git blob이 같은 이전 영수증은 다시 복제하지 않는다. 완료할 수 없는 형식·권리·제재 항목은 같은 증빙을 무한 재시도하지 않으며 일시 오류와는 구분한다. 수동 묶음은 그대로 사용할 수 있다. 이 자동 작업도 네이버 동기화와 Roblox 등록을 하지 않는다.

**2026-12-14 원본 목록 기준** (`f8d7bf33364854d76bc6469f9d3bba2fad4dd4a4`): GLB/PNG/JPG 1,005개(서로 다른 Git 바이너리 1,000개), 바로 옆 표준 증빙이 있는 파일 869개. 나머지 136개의 실제 바이트도 대조했다. 선박 부품 50개는 기존 6개 팩 증빙과 일치하지만 본체 6개 등록을 부품 등록으로 계산하지 않는다. 78개는 주민 복장·유물의 검수용 PNG, 4개는 질감 원본 권리가 확인되지 않은 미러 JPG, 4개는 별도 이름의 출처 파일이 있으나 공식 원본과 동등성·등록이 승인되지 않은 동물 GLB다. 136개 중 동일 바이트의 등록 장부 번호는 0개이며, 이 수치로 N드라이브 입고·Roblox 새 등록을 주장하지 않는다.

### 2-2. 직접 제작·가공 자산 입고 절차 (2026-12-02 오너 지시)

- 제작은 ChatGPT 등 작업자가 실제 GLB/원화 파일 자체를 만든다. 원본 검색 결과, 프롬프트, 제작기 코드, GitHub에만 저장한 파일은 Dropbox 입고 증거가 아니다.
- 기존 승인 공용 원본부터 활용하고, 가공 전 원본은 보존한다. `RULES.md`의 원본 출처·외부 공개 AI 생성 3D 원본 허용 및 AI 자체 제작 예외·문화권/시대·풀컬러 재질 규칙을 유지한다. 색상만 바꾼 대용 건물은 금지한다.
- 기존 15개 종류 폴더만 사용한다. `/Vibe2Transfer/inbox/` 아래 Town, Naval, Terrain, Animals, Monsters, Relics, Interior, Cargo, Castle, People, Portraits, Goods, CardArt, Icons, Materials 존재 확인(2026-12-02). 임의 하위 폴더·새 인입 파이프라인·유료 경로 금지.
- 실제 파일 준비 → 기존 형식·크기·해시·출처 검사 → 지정 종류로 입고 → 기존 자동 인입/등록 결과 확인. 라이선스에는 원본 경로·해시·URL·저자·라이선스·가공 여부·가공 내용·결과 해시를 유지한다.
- **2026-12-06 오너 지시: GitHub 제작물 자동 Dropbox 입고를 기본으로 사용한다.** 모델과 정본 증빙 `<이름>.glb.license.json`을 기존 `assets/inbox/<종류>/` 또는 해당 품질 보류 경로에 저장하고 기존 PR 검사·병합을 사용한다. main에 반영된 실제 파일을 기존 `tools/devloop/dropbox_inbox.py::export_produced_models`가 찾아 전송한다. 작업자가 매번 수동 업로드하거나 ZIP·별도 등록기를 만들지 않는다.
- **현재 자동 송신의 실제 구현 범위:** main의 추적된 `assets/inbox/` GLB·증빙 쌍, 항구 지시서 슬롯과 일치하는 가공 `assets/inbox-hold/Town/` GLB·증빙 쌍, 기존 배경 CSV의 정확한 슬롯과 일치하는 `assets/inbox-hold/Naval/` 및 `assets/inbox-hold/Terrain/` 가공 GLB·증빙 쌍. 기존 원경의 `originalSources` 형식은 기존 출처 검사의 정규화 조건을 그대로 적용한다. 개인 MYBOX 보관본을 다시 내려받지 않고 같은 main 원본을 기존 Dropbox 인입 경로로 전송하며, 전송은 등록 승인과 구분한다. 이미 등록번호와 사용 권한이 확인된 항목, 비공개 검수/차단 후보, 증빙 오류·충돌은 제외한다. 다른 보류 종류·이미지의 GitHub→Dropbox 자동 송신까지 구현됐다고 주장하지 않는다. 미지원 항목은 기존 종류별 Dropbox 직접 입고 경로를 사용한다.
- 증빙 먼저, 모델 나중에 전송한다. 원본 증빙을 그대로 보존하고 Dropbox 크기·콘텐츠 해시를 대조한다. 동일 파일은 건너뛰고 중간 실패는 누락 파일만 재시도하며 충돌은 덮어쓰지 않는다. 기존 회당 최대 30개 파일 제한을 유지한다. 시각 검수 대기 자산은 전송만 허용하며 자동 승인이나 Roblox 등록으로 승격하지 않는다.
- 인증은 기존 `DROPBOX_APP_KEY`, `DROPBOX_APP_SECRET`, `DROPBOX_REFRESH_TOKEN`만 사용한다. 장기 갱신 토큰에 `files.content.read`, `files.content.write`, `files.metadata.read`, `files.metadata.write` 등 기존 앱의 필요한 권한을 부여한다. 앱 권한을 변경했으면 OAuth 재동의 및 새 갱신 토큰 발급 후 GitHub Actions 비밀값에 직접 저장한다. 앱 비밀키 변경 시 일치하는 값도 갱신한다. 정상 인증은 반복 변경하지 않고 비밀값은 채팅·로그·문서에 노출하지 않는다.
- 실제 실행 로그 `DROPBOX_EXPORT_PAIR_CONFIRMED`와 `DROPBOX_EXPORT_FILES`로 전송을 확인하고, `DROPBOX_INBOX_CANDIDATE_OPENED` 및 실제 main 병합, `assets-registered.json`의 번호·권한, `AssetIds.luau` 연결, 실제 게임 배포·Studio 검수 결과를 각각 확인한다. `DROPBOX_WRITE_SCOPE_REQUIRED`는 권한 재동의, 토큰 갱신 HTTP 400은 앱 키·비밀키·갱신 토큰 일치 여부, 증빙 오류는 기존 증빙 보완으로 처리한다. 등록기 전체 성공만으로 입고 성공을 판정하지 않는다. 새 검사·워크플로·우회 경로·유료 서비스 금지.
- 실제 복구 증거 (2026-12-06): [등록기 4차 실행](https://github.com/hans1177/jaewoon-games/actions/runs/47623169262/attempts/4)에서 건축물 15종의 모델·증빙 30개 전송 성공, [자동 인입 PR #17397](https://github.com/hans1177/jaewoon-games/pull/17397) main 병합 확인. 증빙 보완 대상 6종, 별도 카드 원본 HTTP 409, 당시 등록 자산 1,914종. 신규 건축물 번호·권한·게임 연결·실제 배포는 미확인. 인증 복구와 개별 자산 등록 완료를 구분한다.

#### 공개 제작 브랜치 원본의 정식 등록 인입

- `mare/mybox-stage/*` 영수증은 N드라이브 보관만 증명한다. Linux 기존 등록 인입은 본판 `assets/inbox-hold/Terrain|Naval/<정확한 키>.glb.license.json`에 **별도로 승인된** 시각·역사·출처 증빙이 있을 때만 공개 제작 브랜치를 읽는다.
- 본판 검수 증빙의 `sourceStage`는 `branch`, `commit`, `path`, `licenseSha256`을 고정한다. 기존 `sourceVisualContentReview`가 그 revision, 원본 증빙 SHA-256, GLB SHA-256, 배경 지시서의 정확한 슬롯을 가리켜야 한다. 제작 브랜치의 승인값이나 N드라이브 영수증은 검수 근거가 아니다. 파일을 수정해 SHA가 달라지면 새 바이트로 검수한다.
- 과거 시각 확인 대기(`HOLD_VISUAL_FIT_QA`)는 동일 원본에 대한 별도 본판 검수로만 풀 수 있다. 망가진 형상, 빠진 필수 외형, 권리 미확인, 그 밖의 보류·제재는 등록하지 않는다. 기존 CC0 출처만 사용하며 프로젝트 원본을 새 예외로 허용하지 않는다.
- 검수 완료한 신규 원본만 기존 인입 PR과 정식 등록기로 넘긴다. 이미 본판에 실물이 있으면 그 정확한 정본을 검수해 기존 제작물 반입 경로를 사용한다. 외부 저장소에 다시 올리거나 브랜치 코드를 실행하지 않는다. 계정 제한·중복 등록 방지·Universe 사용권·게임 연결 조건은 그대로다.

과거 작업 증거 (2026-12-02 당시 상태): `Town/wafrica_bld_market_stalls.glb` 가공 후보, GitHub PR #16627, 169872 bytes, 4200 triangles, SHA-256 `d6198c3049bbb9c624efaf490c00ab014568296cde43026ad76d2ae8f37a4760`. 원본 해시 검증 및 메시 조합 완료; 풀컬러 텍스처·지역 외형·충돌·Studio 미검증. 저장 위치는 `assets/inbox-hold/Town/`이며 Dropbox Town 목록은 비어 있었으므로 입고 및 등록은 미완료다. 당시의 수동 전달 제약은 위 2026-12-06 자동 송신 경로로 지원 범위 내에서 해결한다.

## 3. 품질·규격 체크리스트 (등록 전 모두 확인)
| 항목 | 기준 |
|---|---|
| 색 | 풀컬러 RGB/RGBA. 256색·팔레트 금지 (1절) |
| 해상도 | Roblox는 1024px 넘는 변을 줄인다. 카드 원화 세로 7:10은 **716×1024** 권장. 가로 사건 원화는 1024×576 이상 |
| 아이콘 시트 | 4×4 격자, 칸 크기 균일(768px 시트 = 192px 칸). 투명 배경 RGBA. 청동 컨셉 (`READ_FIRST.md` 3절) |
| 투명도 | 아이콘·UI 틀은 실제 알파 투명도 필수. 신규 백과 지식카드는 시대와 지역에 맞는 장면 배경과 불투명 알파를 사용. 기존 등록 원화는 보존 |
| 색 공간 | sRGB. CMYK·16비트 채널 금지 |
| 파일 | RGBA PNG(아이콘·UI·신규 지식카드) / PNG 또는 고품질 JPG(기타 원화, 품질 90 이상). 파일당 10MB 이하 |
| 이름 | 소문자·숫자·밑줄만. 접두어 규칙 지키기: `eu_`·`af_`(대륙 카드), `event_`(사건), `ui_`(UI), `ui_icon_`(아이콘) |
| 중복 | 같은 그림 재등록 금지(해시 중복은 자동 거부). 비슷한 그림은 기존 자산 재사용 먼저 |
| 내용 | 실존 인물 사진·타사 캐릭터·로고 금지. 글자(문구)를 그림 안에 넣지 않는다(게임이 글자를 얹는다) |

## 4. 관리 방법
- **한 곳 기록:** 출처는 `assets/SOURCES.md`, 등록 목록은 `assets-registered.json`, ID는 `AssetIds.luau`. 세 곳이 서로 맞아야 한다.
- **미사용 정리:** `python3 tools/devloop/asset_check.py roblox-games/mare-essentia` 로 미등록 참조(오류)와 미사용 자산 수를 본다. 미사용 자산은 지우기 전에 오너에게 확인한다.
- **교체할 때:** 같은 키 이름으로 새 파일을 등록하고, 옛 파일·라이선스는 기록을 남긴 채 교체한다. 키 이름을 바꾸면 코드 참조도 같이 바꾼다.
- **원본 보관:** 가공 전 원본은 지우지 않는다. `originalFiles` 에 경로·해시를 적는다.
- **검수:** 등록 후 Studio 촬영으로 실제 화면에서 깨짐(흐림·계단 현상·잘림·색 띠)을 확인하기 전에는 "적용 완료"라고 보고하지 않는다.
- **보고:** 등록 성공, 업로드 성공, 게임 적용, Studio 확인을 따로 적는다. 하나라도 확인 안 됐으면 "미확인"이라고 쓴다.

## 5. 자동 채우기·자동 배치·자동 수정 (2026-11-28 오너 지시, 모두 필독)

| # | 무엇 | 어디 | 사람이 할 일 |
|---|---|---|---|
| 1 | **오늘 만들 것 10개** (항구 4·해전 3·백과 2·지상 1, 항구는 같은 항구의 부족 원본을 우선 묶고 동점이면 남은 원본이 적은 항구부터) | `docs/assets/auto_fill_board.md` | 맨 위부터 이름 그대로 만들어 드롭박스에 올리기 |
| 2 | **무료 원본(CC0) 자동 찾기** — 오늘 목록이 기존 부족 자산 장부에 `auto-slot-…` 로 들어감 | `assets-wanted.auto.json` → `tools/devloop/assets_wanted.py` | 없음 |
| 3 | **문화권 공통 대체** — `<항구>_<슬롯>` 이 없으면 `<문화권>_<슬롯>` (예: `iberia_house_1`) 하나로 그 문화권 항구 전부 채움. **대표 경관(landmark)은 제외**(다른 곳 것 사칭 금지) | `PortScene.cultureSlot` | 문화권 키: britain, china, colonial, creole, desert, france, hanse, iberia, italy, japan, korea, malabar, med, nordic, north, ottoman, pacific, seasia, stone, swahili, tropic, wafrica |
| 4 | **크기·바닥·방향 맞춤** — 배치 함수가 크기를 자리 크기에 맞추고 바닥에 붙임. 예외만 보정표에 `scale`·`yaw`·`y` | `Shared/PlacementOverrides.luau` | 원본은 정면이 -Z, 바닥이 원점 |
| 5 | **겹침·길 피하기** — 이름 규칙 자동 슬롯이 건물·길과 겹치면 6스터드 안에서 비킴 | `PlacementOverrides.avoidOverlap` | 없음 |
| 6 | **지역색** — 문화권 공통 모델을 항구마다 질감 없는 면만 12% 물들임 | `PlacementOverrides.regionTint` | 없음 |
| 7 | **Studio 자동 판정** — 질감 없는 회색 덩어리는 배치 제외, 결과표 남김 | `tools/devloop/placement_autofix.py` + `studio-scripts/asset-autocheck.json` → `docs/assets/asset_autocheck.md` | 표에 뜬 것 다시 만들기 |
| 8 | **모바일 경량** — 부품 300개 넘는 모델은 폰에서 숨김(기존 모델로 대체) | 같은 판정 → `mobileHide` | 가벼운 판(부품 300개 이하) 올리기 |
| 9 | **안 쓰는 자산 찾기** | `docs/assets/unused_assets.md` | **지우기 전 오너 확인** |
| 10 | **채움 현황판** — 장면별 채움 % | `docs/assets/auto_fill_board.md` 위쪽 | 없음 |

- 갱신: `python3 tools/devloop/auto_placement_status.py` (드롭박스 인입 단계에서도 실행). 항구별 슬롯 수와 고유 수급 키는 분리한다. 기존 `PortCultures` 및 `cultureSlot` 경로가 지원하는 동일 문화권의 주택·시설·같은 특산품 공방/가판대만 묶는다. 전용 경관, 시대별 문화권 전환 항구, 기존 등록·보류 원본을 보존하며 공용 후보는 가공·고증·검수 전 등록 완료로 판단하지 않는다.
- 보정표 AUTO 구역은 도구가 다시 쓴다. 사람이 고칠 항목은 AUTO 구역 **밖**에 넣는다.

### 5-1. 부족 원본 자동 충원 — 로블록스 전용 (2026-12-03 오너 지시)

**목표: 부족 자산 인식 → 무료 원본 실물 확보 → 가공·검수 → 기존 등록 → 게임 적용 → Studio 실촬영.** 검색 결과·목록만으로 확보 완료 처리하지 않는다. 중앙정책과 `AGENTS.md`, `RULES.md` 우선. 웹·Unity·다른 플랫폼 변경 금지, 비용 0원, 새 워크플로·병렬 원장·우회 등록기 금지.

#### 원본 공급처 확대 (공식 자료 및 기존 회사 원장 우선)
| 공급처 | 검색·다운로드 방법 | 충원 대상·조건 |
|---|---|---|
| Poly Haven | [공식 API](https://polyhaven.com/our-api), `https://api.polyhaven.com/assets?t=models`, `/files/<id>` | 실물 소품·건축 부품·재질. [API 약관](https://github.com/Poly-Haven/Public-API/blob/master/ToS.md) 준수, 고유 User-Agent, 요청 제한·캐시, 실제 CC0 확인. |
| ambientCG | [공식 API v2](https://docs.ambientcg.com/api/v2/), `https://ambientcg.com/api/v2/full_json`의 공식 파일 링크 | PBR 기본색·노멀·거칠기·금속성 및 적합 모델. 기존 재질 확보기 재사용, 정확한 파일/맵과 권리 확인. |
| Kenney | [공식 목록](https://kenney.nl/assets), 기존 승인 팩의 공식 무료 ZIP | 자연·건물·소품·UI·오디오. 필요한 멤버만 추출, 시대·역할·화풍 불일치 보류. |
| KayKit | [제작자 공식 저장소](https://github.com/KayKit-Game-Assets), 고정 커밋의 무료 팩·LICENSE | 캐릭터·장비·모션. 실제 뼈대·애니메이션·재질 확인, 유료 팩 제외. |
| Quaternius | [공식 팩 목록](https://quaternius.com/), 팩별 무료 공식 다운로드 | 동물·몬스터·캐릭터·모션. [FAQ](https://quaternius.com/faq.html)에 CC0와 QAL 혼재 명시: 해당 무료 파일의 CC0 증빙이 없으면 제외(QAL 포함). |
| GobKit | 기존 공식 `/api/free`와 GLB 다운로드 | 기존 역할·종 일치, 출처·해시 검사 유지. |
| 3DAssets.dev | [공개 검색 API](https://3dassets.dev/docs/api), `GET /api/v1/assets` | 추가 검색 후보만. 서비스 가공 GLB는 제작자 원본과 다르므로 원저자·원본 URL·정확한 무료 CC0·상업 이용 및 재배포 권리·생성 방식 증빙 및 공식 다운로드 경로 확인 전 자동 다운로드·등록 금지. AI 생성 원본도 같은 검사를 통과하면 허용하며 aiGenerated=true로 기록한다. |
| Objaverse | 기존 고정 데이터셋/제작자 대조 | 기존 허용된 주민 외형·랜드마크 후보만. 오류 단계 기록, 검증 실패 시 다른 공급처로 순환. |

- 위 목록은 **충원 구현 지시**이며 새로운 다운로드 연결이 완료되었다는 증거가 아니다. 회사 외부 공급처 정본 `company-asset-library.json#externalSources` 및 기존 `assets/asset-manifest.json`의 허용 범위·다운로드 계약과 먼저 대조한다. 신규 공급처/자산은 중앙 계약과 기존 승인 절차를 충족한 뒤 활성화한다. 카탈로그 전체를 무차별 다운로드하지 않는다.
- 기존 `assets_wanted.py`의 원본 확보 책임과 `owner-mare-essentia-assets.yml` 5분 정기 실행을 직접 보완한다. 기존 공용 라이브러리·저장소·보류 원본을 우선 찾고, 정확한 역할의 완성 원본이 없으면 지시서에 명시된 건물 부품·자연 요소·장비·재질·리그·모션 단위로 찾는다. 무료 공식 목록을 공급처별로 순환하며 기존 회당 신규 실물 다운로드 시도 3건 총상한을 지킨다.
- 후보 0건/검색 오류/다운로드 오류/중복/권리 불명/검수 대기를 구분한다. 실패 공급처에만 제한된 재시도와 백오프를 적용하고 다른 허용 공급처를 진행한다. HTTP 429의 Retry-After를 지키고 유료 전환·키 구매·로그인 우회 금지. 무료 검수 한도 소진 시 기존 로컬 형상·재질 검사를 계속하고 시각 승인만 대기한다.
- 다운로드 전 역할·시대·종·공식 출처·무료 CC0·제작 방식·Roblox 사용권 검증, HTTPS 허용 호스트/리디렉션·크기·압축 경로 검사. 원본 바이트·제작자·파일 URL·라이선스 스냅샷·SHA-256·크기·팩 버전/멤버·대상 슬롯을 기존 원장과 `assets/inbox-hold/<종류>/`의 모델-증빙 쌍에 보존한다. 이미 확보한 URL/해시를 다시 받지 않는다. 원본 파일은 덮어쓰지 않는다.
- 외부 원본을 못 찾으면 승인된 실제 CC0 실물의 부품·재질을 기존 제작기로 가공한다. 마레 자체 생성은 `RULES.md`의 2026-12-14 전체 허용 범위를 따른다. 기본 도형 대체와 권리·품질 미확인 등록은 금지한다. 맞는 원본이 없으면 정확한 부족 상태로 유지한다.
- 가공 후 원본과 결과 해시·가공 이력, 풀컬러 재질·UV·리그·모션·모바일 예산·내용/역사 적합성 검수. 실제 승인 파일만 기존 Dropbox 종류별 인입 또는 기존 검수 보류→등록 경로에 전달하고 `register_asset.py` → Roblox 실제 등록 ID와 Universe 권한 → `AssetIds.luau` → 기존 장면 연결 → Studio 실제 촬영/전후 비교를 검증한다. 기존 저장·전투·보상·등록 키·정상 연결은 변경하지 않는다.
- 기존 장부/실행 로그에서 검색 시도, 공급처별 후보 수, 신규 확보 수, 실패 단계, 중복 제외, 보류·등록·게임 적용·실촬영 수를 확인할 수 있게 한다. 신규 파일 바이트와 증빙이 실제로 존재할 때만 원본 확보로 집계한다. 검사 통과 및 실제 main 병합·Studio 검증 전에는 완료라고 기록하지 않는다.


### 5-2. 바이브 5.9 자체 시각검수 지능 강화 — 2026-12-03 오너 지시

- 목표: 자동확보 → 원본 기반 자동가공 → 자체 수치 검수 → 무료 로컬 의미판독 → 자동승인 → 기존 자동등록 → Studio 실촬영 → 원인별 자동개선. 모든 단계는 기존 책임 함수·정기 등록기·자산/학습 장부를 재사용한다. 별도 큐·등록기·유료 서비스 금지. 웹·주민 작업 제외.
- 자체엔진은 실제 원본/결과의 해시·메시·재질/UV·색·밝기·대비·구도·실루엣 단서·빈 화면/중복/변화량을 측정하고 동일 원본의 전후 사진과 검증된 합격 원본을 비교한다. 점수는 이상 탐지·가공 우선순위에만 사용하며 문화권·시대·정체·내용 안전 승인을 대신하지 않는다.
- 기존 승인/거부 기록과 정확한 원본·촬영 해시를 연결한 표본만 기존 장부에 제한적으로 보존한다. 현재 사진과 과거 승인 증빙을 구별한다. 합격 사진 유사도만으로 새 원본 승인, 의미 검증, 학습 완료를 주장하지 않는다. 데이터·모델 승격은 중앙 검증 계약을 유지한다.
- 무료 로컬 시각 모델을 우선 사용한다. 기존 루프백 연결의 실행 환경·모델 가용성·이미지 입력·실제 응답을 검증한다. 경량 무료 시각 모델(예: 큐웬 2.5 시각형 30억 매개변수)은 기존 승인된 로컬 경로에서만 검토하며 설치·라이선스·성능·실행기 가용성을 확인하기 전 적용 완료로 기록하지 않는다. 무료 호출 제한·로컬 장애 시 자체 측정과 원본 확보는 계속하고 의미 판독·승인은 재시도 상태로 유지한다. 유료 전환·외부 우회 연결 금지.
- 문화권/시대/역사 적합성은 기존 게임의 지역·건축 지시서와 실제 원본/가공 결과 사진으로 판독한다. 원작/권리/정확한 슬롯/시각·내용 안전을 통과한 자산만 바이브가 직접 승인하고 기존 등록기가 자동 인식한다. 불확실/가공 필요/위험 자산은 개선 대상으로 남기며 사진 판독을 허위 합격시키지 않는다.
- 원본/가공본의 재질·메시·형태·실루엣을 보존하면서 실제 불합격 원인에 맞춰 기존 가공기를 보완하고 재촬영한다. 원본 보존, 지역별 단순 색상 복제 금지, 모바일 예산, 기존 등록번호 및 게임 규칙 유지. 실제 메인 반영·등록 권한·게임 실행·실촬영 검증 전 완료 처리 금지.

- **2026-12-11 오너 명시 등록 승인 — Mare Essentia 직접 제작 몬스터 6종:** `Monsters/boss_g27.glb`, `boss_g32.glb`, `giant_chief.glb`, `jungle_beast.glb`, `ruin_guardian.glb`, `siren.glb`의 승인된 실제 원본 해시에 한해 `PROJECT_ORIGINAL_ART` 및 기존 무료 입고·등록 경로를 사용한다. 제작·등록 승인과 Studio 시각·실제 게임 검증은 구분한다. 자체 제작이라는 이유로 다시 승인 대기로 돌리지 않는다. 기존 해시·차단 목록·GLB·사용권한 검사를 유지하며 다른 자산으로 예외를 확대하지 않는다.

### 정확한 야생동물의 등록 → 사용 연결
입고·등록·실물 승인·게임 연결은 각각 별도 상태다. 신규 `Animals/zoo_*, Animals/am_*, Animals/pac_*` 번호는 기존 등록기가 Model, 사용권 및 원본 SHA-256을 확인한 경우에만 `AssetIds`에 넣고 `AnimalRegisteredProof`를 함께 자동 생성·기존 게시 인계에서 대조한다. 만새기·황새치는 각각 정확한 후보 키를 예약하며, 향유고래·대왕오징어는 기존 희귀 관찰의 정확한 종별 키를 유지한다. 기존 현장 승인 장부의 원본 SHA-256/ID와 실제 로드 모델이 맞을 때만 게임 로컬 기능에 연결된다. 사용권이나 등록만으로 현장 검수 또는 포획 보상을 승인하지 않는다. 보류된 자체 제작 원본은 2026-12-20 오너가 공개 검수 허용한 정확한 키·해시에서만 신규 검수 후보가 되며, 기존 중앙 619 원본 권리·실물·시각·모바일 검수와 실제 등록번호·사용권 확인 이전 자동 등록/활성 연결하지 않는다. 실제 포획 provider 및 정산, 지상 사냥 provider는 미연결 상태이며 임의로 생성된 증빙으로 열지 않는다.
